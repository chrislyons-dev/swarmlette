[â† Docs](../README.md)

# Communications Architecture

For physical topology, link roles, identity, and addressing see [Network Topology](./network-topology.md). For plane definitions, message taxonomy, and the shared-channel invariant see [Data and Control Planes](./data-control-planes.md). This document covers message priority, radio technology choices, link health monitoring, routing logic, and the transport abstraction.

---

## Design philosophy

Build communications capability in this order: **simple â†' reliable â†' observable â†' scalable**.

A system that is understandable during failures is more valuable than one that looks sophisticated on paper. Add redundancy only when the system demonstrates the need for it â€" not in anticipation of problems that may never occur at 2â€"3 drone scale.

---

## Message priority classes

All messages are assigned a priority class. Routing and QoS decisions use this classification.

| Class             | Description                                                    | Examples                                         |
| ----------------- | -------------------------------------------------------------- | ------------------------------------------------ |
| A â€" Critical    | Must get through. Retransmit until acked. Never starved.       | ARM, DISARM, ABORT, HOLD, RTH, MissionUpload     |
| B â€" Operational | Important but tolerates brief delay. Retransmitted on silence. | State transitions, sector progress, HeartbeatAck |
| C â€" Bulk        | High volume, drop-tolerant, deferred when link is stressed.    | Images, logs, diagnostics, higher-rate telemetry |

Routing logic prefers reliability over bandwidth. Class C traffic must never starve Class A or B traffic.

This maps to the message taxonomy in [Data and Control Planes](./data-control-planes.md): control plane messages are Class A or B; data plane messages are B or C depending on urgency.

---

## Radio technologies

### Sub-GHz telemetry radios (primary)

Examples: SiK telemetry radios (Tier 0), RFD900-class radios (Tier 1 and beyond).

Role: primary control plane and primary telemetry plane.

Characteristics:

- Long range and good obstacle penetration relative to Wi-Fi
- Low power draw
- Deterministic, predictable behavior under load
- Low bandwidth â€" not suitable for image transfer or high-rate logging

This is the link that must work during flight. The lost-link policy triggers when this link goes silent.

### Wi-Fi

Role: secondary link for configuration, maintenance, log retrieval, image pull, and diagnostics.

Characteristics:

- High bandwidth
- Short range
- Susceptible to interference in busy RF environments

**Wi-Fi must not be the only flight control link.** It is a convenience and data transfer link. Control and telemetry must continue over the sub-GHz radio if Wi-Fi drops.

### Cellular (LTE / 5G)

Role: mission node backhaul, remote operator access, offsite log upload, telemetry mirroring.

Characteristics:

- Large coverage area
- Good bandwidth
- Dependent on third-party infrastructure; coverage gaps and congestion are real

Cellular connects the mission node outward to remote operators or cloud services. It does not terminate per drone. Drones are not directly reachable via cellular.

### Satellite

Role: remote-area backhaul for the mission node where cellular is unavailable.

Terminates at the mission node only. Per-drone satellite links are not in scope for the current project stage.

### HaLow (802.11ah) â€" future

A future option for the local data link between mission node and drones. Sub-GHz Wi-Fi with longer range than standard 2.4/5 GHz. Would enable image pull and log retrieval at greater distances than standard Wi-Fi while staying below the radio noise floor of sub-GHz command radios. Not required for current tiers.

---

## Communication tiers

| Tier                 | Primary C2                 | Data           | Backhaul                      | Use                                    |
| -------------------- | -------------------------- | -------------- | ----------------------------- | -------------------------------------- |
| 0 â€" Developer      | SiK telemetry              | Wi-Fi          | None                          | Bench bring-up, early drone tests      |
| 1 â€" Fieldworthy    | RFD900                     | Wi-Fi          | Cellular (mission node)       | Repeated field missions                |
| 2 â€" Multi-protocol | RFD900                     | Wi-Fi          | Cellular + optional satellite | Higher-reliability deployments         |
| North Star           | High-reliability telemetry | Wi-Fi or HaLow | Cellular + satellite          | Identity-driven routing, policy engine |

Start at Tier 0. Upgrade when field testing demonstrates a specific gap â€" not in advance.

---

## Link health monitoring

The mission node maintains a per-link health record for each drone connection.

Each link reports:

- heartbeat presence (most important â€" is anything getting through?)
- packet loss rate
- round-trip latency
- signal strength (RSSI) where available

Example health table:

```yaml
gnat-a:
  telemetry_radio: { status: healthy, rssi: -72, loss: 0.01 }
  wifi: { status: degraded, rssi: -88, loss: 0.15 }

gnat-b:
  telemetry_radio: { status: healthy, rssi: -68, loss: 0.00 }
  wifi: { status: offline }
```

Routing decisions consider link health before sending traffic. A degraded radio link should trigger: reduced telemetry rate, suppressed Class C traffic, increased ack timeout for Class A messages. It should not trigger reassignment or abort automatically â€" that decision belongs to the operator or to the safety policy on the drone.

Link health degrades are logged as discrete events, not just reflected in a current-state table.

---

## Message routing rules

| Class             | Primary path    | Secondary / fallback                       | Notes                                           |
| ----------------- | --------------- | ------------------------------------------ | ----------------------------------------------- |
| A â€" Critical    | Telemetry radio | Cellular (if available, mirror only)       | Acked; retransmitted on silence                 |
| B â€" Operational | Telemetry radio | Cellular mirror optional                   | Acked; brief delay tolerable                    |
| C â€" Bulk        | Wi-Fi           | Cellular backhaul (mission node â†' cloud) | Not retransmitted; queued when link unavailable |

Class C transfers are suspended when the radio link shows elevated loss. They resume when link health recovers.

---

## Transport abstraction

Communication interfaces should be abstracted behind a transport layer in both the mission node and the gnat agent. The protocol layer constructs a message and hands it to the transport â€" it does not address a specific radio.

```
transport/
  telemetry_radio   # SiK / RFD / equivalent
  wifi_link         # configuration, data, diagnostics
  cellular_link     # backhaul (mission node only)
```

This abstraction makes link failover and multi-link routing a transport-layer concern rather than a protocol-layer concern. Adding a new link type (HaLow, satellite modem) does not require changes to message construction or mission logic.

The gnat agent's `Comms Transport` component (see [C3 â€" Gnat Agent](./c3-gnat-agent.md)) is the drone-side instance of this abstraction. The mission node's `Drone Transport Adapter` (see [C3 â€" Mission Node](./c3-mission-node.md)) is the ground-side instance.
