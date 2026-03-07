[â† Docs](../README.md)

# Network Topology

For message plane classification (control vs. data vs. backhaul) and QoS, see [Data and Control Planes](./data-control-planes.md). This document covers physical topology, link types, identity, addressing, and operational modes.

---

## Topology: star

The baseline topology is a star with the mission node at the center.

```
Operator Console
      |
Mission Node
  /   |   \
A     B     C
```

Every drone connects to the mission node and only to the mission node. Drones do not need to know each other's addresses. The mission node is the only component that needs a full view of the swarm.

This is the right starting point for 2â€"3 drones on open-field sector work because:

- routing is trivial â€" all traffic terminates at the mission node
- sector ownership and reassignment logic stays in one place
- debugging is straightforward â€" you know where every message went
- the security policy has one enforcement point per drone link
- no peer discovery, no synchronization issues

Peer-to-peer routing (for local deconfliction, cooperative search, or neighbor awareness) is explicitly deferred. The MVP does not need it and adding it early introduces peer discovery, identity distribution, routing complexity, and debugging pain before the core mission loop is proven. See [Future topology](#future-topology) for when to revisit.

**The operator console connects to the mission node, not directly to individual gnats.** A direct operator-to-gnat path would create a hidden second control plane â€" commands arriving from two sources with potentially different views of mission state. All operator interaction goes through the mission node.

---

## Link types

Each drone may have more than one live connection to the mission node. Each link class has a defined role; they are not interchangeable.

### Telemetry radio (primary)

The primary operational link. Low bandwidth, long range, tolerant of line-of-sight interruptions.

Carries:

- mission upload and command dispatch (control plane)
- heartbeats and state reports (telemetry)
- fault events and state transition events

This is the link that must work during flight. Lost-link policy triggers when this link is silent.

### Wi-Fi (secondary / local)

Higher bandwidth, short range. Used when the drone is nearby â€" pre-flight, post-flight, or within Wi-Fi range during a mission.

Carries:

- configuration push
- image and log retrieval
- diagnostics and higher-rate telemetry
- software updates

Wi-Fi loss during flight has no impact on control or safety. It pauses data transfers; the radio link continues independently.

### Cellular (backhaul â€" mission node only)

Connects the mission node to remote services. Does not terminate per drone.

Carries:

- remote operator access to the mission node
- cloud sync and log export
- remote observability

Cellular connects the mission node outward. Drones are never directly reachable via cellular â€" all remote access goes through the mission node. This keeps the attack surface small and the NAT/firewall story simple.

### Satellite (remote-area backhaul â€" mission node only)

Same role as cellular for environments without cellular coverage. Same rule: terminates at the mission node only.

### Multi-link topology (tier 2 and beyond)

```
Remote Operator
      |
Cellular / Satellite
      |
Mission Node
  /   |   \
R+W  R+W  R+W    (R = radio, W = Wi-Fi)
 |    |    |
 A    B    C
```

When multiple links are active, routing preference should be explicit:

```yaml
gnat-a:
  primary_control: telemetry_radio
  primary_telemetry: telemetry_radio
  primary_data: wifi
  backhaul: cellular # mission node only
```

The mission node maintains this preference per drone and per message class. Fallback behavior on link loss is defined â€" not improvised.

---

## Identity model

Identity confusion is the primary failure mode in multi-drone systems. Each entity has four distinct identifiers that serve different purposes:

| Field          | Purpose                                                              |
| -------------- | -------------------------------------------------------------------- |
| `drone_id`     | Logical identity â€" used in all mission, telemetry, and log records |
| `asset_id`     | Physical asset tracking â€" maps to the hardware unit                |
| `hostname`     | Network name resolution on the local link                            |
| `cert_subject` | Security identity â€" used for mutual TLS and message signing        |

Example drone identity:

```yaml
drone_id: gnat-a
asset_id: GNAT-001
hostname: gnat-a.local
radio_id: radio-a
cert_subject: gnat-a.swarm.local
```

Example mission node identity:

```yaml
node_id: mission-node-1
hostname: mission-node.local
cert_subject: mission-node.swarm.local
```

Rules:

- One logical identity per physical drone. Do not reuse IDs, even after repair or replacement.
- `drone_id` is the key in all mission records, sector assignments, telemetry streams, and logs.
- `cert_subject` is the key in all security policy and authentication decisions.
- These are related but not interchangeable. A drone's Wi-Fi IP can change; its `drone_id` and `cert_subject` should not.

---

## Addressing model

Each drone may have multiple network addresses depending on which links are active:

| Address type         | Example              | Used for                               |
| -------------------- | -------------------- | -------------------------------------- |
| Radio endpoint ID    | `radio-a`            | Addressing on the telemetry radio link |
| Wi-Fi IP             | `192.168.50.11`      | Local network communication over Wi-Fi |
| Hostname             | `gnat-a.local`       | mDNS / local DNS name resolution       |
| Certificate identity | `gnat-a.swarm.local` | TLS and message authentication         |

Keep a single config record per drone that maps all addresses. This prevents "which address was that again?" problems in the field.

### Drone registry (example)

```yaml
drones:
  - drone_id: gnat-a
    asset_id: GNAT-001
    hostname: gnat-a.local
    wifi_ip: 192.168.50.11
    radio_endpoint: radio-a
    cert_subject: gnat-a.swarm.local
    sector_default: sector-a

  - drone_id: gnat-b
    asset_id: GNAT-002
    hostname: gnat-b.local
    wifi_ip: 192.168.50.12
    radio_endpoint: radio-b
    cert_subject: gnat-b.swarm.local
    sector_default: sector-b

mission_node:
  node_id: mission-node-1
  hostname: mission-node.local
  wifi_ip: 192.168.50.2
  cert_subject: mission-node.swarm.local
```

Config records live in `configs/drones/` and `configs/environments/`. Treat them as code: reviewed, versioned, and validated against schemas. Changes to hostnames, IPs, radio IDs, or cert subjects should be tracked, not improvised in the field.

---

## Routing model

All drone traffic terminates at the mission node. Gnat A does not need Gnat B's address. The mission node owns the sector registry, aggregates all telemetry, and decides command destination.

Sector ownership record (example):

```yaml
mission_id: mission-123
sectors:
  - sector_id: sector-a
    assigned_drone_id: gnat-a
    status: active
  - sector_id: sector-b
    assigned_drone_id: gnat-b
    status: active
  - sector_id: sector-c
    assigned_drone_id: gnat-c
    status: pending
```

This record is the source of truth for routing decisions â€" command for sector-a goes to gnat-a, not broadcast. Sector reassignment updates this record, not drone addressing.

---

## Failover behavior

**Radio link degraded** â€" keep control and telemetry on radio as long as it is functional. Reduce non-critical traffic. Do not flood alternate links with bulk data.

**Radio link lost** â€" drone follows its local lost-link policy (continue sector â‰¤ 30 s, then RTH). Mission node marks drone STALE. If the mission node has backhaul, the operator remains connected to the mission node. The drone state visible to the operator degrades honestly rather than showing stale data as current.

**Wi-Fi lost** â€" data transfers pause. No control impact. Mission continues on radio.

**Cellular / satellite lost** â€" remote access disappears. The local mission node remains authoritative and continues operating. No impact on flight.

The topology supports graceful degradation â€" losing a non-primary link never causes unsafe behavior. Only the radio link loss triggers the safety policy on the drone.

---

## Maintenance topology

Maintenance access must be explicit and bounded, not accidental.

**Preferred:**

```
Maintenance Workstation â†' Mission Node â†' Drone
```

All maintenance actions go through the mission node, are authenticated, and are logged.

**Direct mode (controlled conditions only):**

```
Maintenance Workstation â†" Drone
```

Direct access is permitted only when:

- maintenance mode is explicitly enabled on the drone
- the session is authenticated and authorized
- all actions are logged
- the direct session is time-bounded

Do not let temporary direct access become a permanent hidden network path. Direct maintenance connections must be closed before a mission begins.

---

## Topology tiers

**Tier 0 â€" star, radio only**

2â€"3 drones, radio as the only link, no cellular, no peer routing. The first working swarm.

**Tier 1 â€" star with backhaul**

Add Wi-Fi for local data transfers. Add cellular or satellite backhaul at the mission node for remote operator access. Same drone-side structure.

**Tier 2 â€" multi-link star**

Radio + Wi-Fi per drone, cellular/satellite at mission node, explicit routing by message class and link health.

**North star**

Explicit transport abstraction layer, identity-driven routing, controlled maintenance topology, possibly limited peer messaging for deconfliction. Build toward this only after the core mission loop is reliable.

---

## Pre-field readiness checklist

Before field operations:

- [ ] Each drone has a stable, unique `drone_id` and `cert_subject`.
- [ ] Each drone has a config record mapping all addresses (radio, Wi-Fi, hostname, cert).
- [ ] The mission node is the only operational command hub â€" no direct operator-to-gnat paths open.
- [ ] Sector ownership records are initialized for the planned mission.
- [ ] Link preferences are defined per drone per message class.
- [ ] Maintenance topology is closed â€" no open direct sessions.
- [ ] Logs can be tied to a specific drone_id and mission_id.
- [ ] The system has been verified to keep working when the Wi-Fi link disappears.
- [ ] The lost-link policy on each drone has been confirmed with the correct threshold for this mission.
