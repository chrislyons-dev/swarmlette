[â† Docs](../README.md)

# Data and Control Planes

## Key principle

The control plane on each drone operates independently of the comms link. When the radio goes down and the data plane stops flowing, the drone's local safety policy continues to run and will take action (RTH, hold) without waiting for instructions from the mission node. This is not a fallback mode â€" it is the designed operating condition.

---

## Planes defined

**Control plane** â€" the decisions and commands that change what the system does: mission upload, ARM, TAKEOFF, HOLD, RESUME, RTH, ABORT, local safety triggers (lost-link timer, low battery, geofence). These messages are small, infrequent, and must not be silently dropped. Missing a control message has a direct safety consequence.

**Data plane** â€" the continuous flow of observability data from the drones to the mission node and on to the operator: telemetry (position, battery, heading, mode), heartbeats, state transition events, fault events, image metadata. These messages are higher-volume and tolerant of loss â€" the system handles missing packets by marking state as STALE rather than acting on missing values.

The two planes share the same encrypted radio/Wi-Fi channel between mission node and drone (C2 connections [4] and [5]). They are separated by message type within the protocol envelope, not by separate physical links.

---

## Interfaces

### Northbound â€" operator to mission node

The operator interacts with the mission node over HTTPS and WebSocket from a browser on the same ground station machine. This interface carries:

- Mission definitions (polygon, altitude, lane spacing, drone count)
- Launch and abort commands
- RTH / hold overrides
- Monitoring subscriptions (telemetry, event timeline)

Trust model: OIDC session token, role-based access control. Commands are human-paced and deliberate. Availability requirement is best-effort â€" an operator cannot issue commands faster than they can reason about the situation.

### Southbound â€" mission node to gnat agents

The mission node communicates with each drone over an encrypted radio or Wi-Fi channel. This interface carries both planes simultaneously:

| Direction              | Content                                                           | Plane   |
| ---------------------- | ----------------------------------------------------------------- | ------- |
| Mission node â†' drone | Mission upload, commands (ARM, TAKEOFF, HOLD, RESUME, RTH, ABORT) | Control |
| Mission node â†' drone | Heartbeat exchange                                                | Control |
| Drone â†' mission node | Mission ack, command ack                                          | Control |
| Drone â†' mission node | Heartbeat, telemetry events                                       | Data    |
| Drone â†' mission node | State transition events, fault events                             | Data    |
| Drone â†' mission node | Image metadata (buffered, async)                                  | Data    |

Trust model: mutual identity verification on session establishment; every message carries `sender_identity`, `message_id`, and `timestamp`; the command handler on the drone rejects replays and unverifiable signatures. Unknown drone identities are rejected at the mission node before any telemetry is accepted.

Availability requirement: the southbound link is assumed intermittent. The gnat must be able to complete its mission and handle all safety conditions without the link present. The mission node must handle link loss gracefully, marking drones STALE at 5 s and UNKNOWN at 30 s rather than assuming last-known state is current.

### Autopilot boundary â€" gnat agent to autopilot

The gnat agent communicates with the autopilot over a local MAVLink connection (serial or USB on the companion computer). This link is always available when the companion computer is running â€" it is not affected by radio link state.

| Direction           | Content                                                        | Plane   |
| ------------------- | -------------------------------------------------------------- | ------- |
| Agent â†' autopilot | Waypoint list, mode commands (ARM, TAKEOFF, RTH, HOLD), DISARM | Control |
| Autopilot â†' agent | HEARTBEAT, GLOBAL_POSITION_INT, SYS_STATUS, BATTERY_STATUS     | Data    |

The local safety policy (lost-link timer, battery threshold, geofence) issues control commands directly to the autopilot adapter when triggered, bypassing the normal command dispatch path. These are the only control plane actions that do not originate from the mission node.

---

## Message taxonomy

### Control plane

| Message                                            | Direction              | Initiator                    | Notes                                                               |
| -------------------------------------------------- | ---------------------- | ---------------------------- | ------------------------------------------------------------------- |
| `MissionUpload`                                    | Mission node â†' drone | Swarm Coordinator            |                                                                     |
| `MissionAck`                                       | Drone â†' mission node | Mission Executor             |                                                                     |
| `Command` (ARM, TAKEOFF, HOLD, RESUME, RTH, ABORT) | Mission node â†' drone | Swarm Coordinator / operator |                                                                     |
| `CommandAck`                                       | Drone â†' mission node | Command Handler              |                                                                     |
| `HeartbeatAck`                                     | Mission node â†' drone | Mission API                  |                                                                     |
| `FORCE_RTH`                                        | Mission node â†' drone | Operator (Tier 1 kill)       | Overrides all mission behavior; single confirmation                 |
| `FORCE_LAND`                                       | Mission node â†' drone | Operator (Tier 2 kill)       | Land at current position; single soft confirmation                  |
| `DISARM`                                           | Mission node â†' drone | Operator (Tier 3 kill)       | Motor cut; object-signed; 10 s validity window; double confirmation |
| Safety trigger (RTH, HOLD)                         | Drone-internal         | Local Safety Policy          |                                                                     |

### Data plane

| Message                                             | Direction              | Rate                                    | Notes                                                                       |
| --------------------------------------------------- | ---------------------- | --------------------------------------- | --------------------------------------------------------------------------- |
| `Heartbeat`                                         | Drone â†' mission node | 1â€"2 Hz                                |                                                                             |
| `TelemetryEvent` (position, battery, heading, mode) | Drone â†' mission node | 2 Hz                                    |                                                                             |
| `StateTransitionEvent`                              | Drone â†' mission node | On transition                           |                                                                             |
| `FaultEvent`                                        | Drone â†' mission node | On fault                                |                                                                             |
| `EmergencySnapshot`                                 | Drone â†' mission node | On kill command or local safety trigger | Class A â€" retransmit until acked; sent before behavior changes; see below |
| `ImageMetadata`                                     | Drone â†' mission node | Async, buffered                         |                                                                             |

#### EmergencySnapshot

`EmergencySnapshot` is the drone's last confirmed report before a kill command executes or a local safety trigger fires. It is classified as **Class A â€" Critical**, not as normal telemetry, and is retransmitted until the mission node acks it. For `DISARM` (Tier 3), it is transmitted before the motors cut.

Trigger values: `KILL_TIER_1` (operator FORCE_RTH), `KILL_TIER_2` (operator FORCE_LAND), `KILL_TIER_3` (operator DISARM), `LOCAL_LOST_LINK`, `LOCAL_BATTERY`, `LOCAL_GEOFENCE`, `LOCAL_NAV_DEGRADED`.

Payload includes: `drone_id`, `mission_id`, `timestamp`, `trigger`, `position` (lat/lon/alt), `heading_deg`, `battery_pct`, `mission_version`, `active_sector`, `waypoint_index`, `flight_state`, `nav_confidence`, `link_quality`.

The mission node records each snapshot as a discrete, queryable event tied to the mission. See [Kill Switch Escalation](../behavioral/kill-switch.md) for the full sequence.

All messages use the shared envelope fields: `protocol_version`, `message_type`, `message_id`, `timestamp`, `sender_identity`, `mission_id`, `payload`, `auth_metadata`. See [C3 â€" Protocol](./c3-protocol.md) for envelope details.

---

## Shared channel and QoS

Commands and telemetry share the radio link. At 2 Hz per drone, the steady-state telemetry volume is modest â€" a few hundred bytes per second per drone at typical MAVLink payload sizes. Commands are smaller and infrequent. Under normal conditions there is no contention.

The risk is during link degradation: a marginal link that is dropping 50% of frames will lose telemetry and commands at the same rate. Telemetry loss is tolerable (STALE badge, last known values). Command loss is not â€" an RTH or abort command that doesn't arrive has a direct safety consequence.

Mitigations in the design:

- **Acknowledge-or-retry on critical commands.** Every safety-critical command (`MissionUpload`, `Command`, `ABORT`) expects an ack within a timeout. The mission node retransmits on silence. Telemetry has no ack and is not retransmitted.
- **Heartbeat rate is lower than telemetry rate.** A 1 Hz heartbeat combined with a 2 Hz telemetry report means not every packet is equally loaded. Reducing telemetry rate under link stress is a configurable option.
- **Telemetry is drop-tolerant by design.** The staleness model (5 s / 30 s) means the system can absorb gaps in the telemetry stream without the mission node taking unsafe action. Commands do not have this tolerance.
- **Safety policy runs locally.** The most time-critical control actions (RTH on link loss, RTH on low battery, geofence hold) fire on the drone without waiting for a command to arrive over the degraded link.

The current design does not implement hard QoS prioritization at the transport layer (e.g., separate queues for control vs. data). If field testing shows command delivery is unreliable under normal operating conditions, transport-layer prioritization is the next mitigation to evaluate.

---

## Explainability Invariants

To keep a distributed swarm understandable under stress, the following must remain true:

1. Operator-visible drone state always includes freshness classification (`FRESH`, `STALE`, `UNKNOWN`) using documented thresholds.
2. Every high-risk command has a traceable lifecycle: issued, authenticated, accepted/rejected, and resulting state transition.
3. Mission version and sector ownership are recoverable from logs after link loss or partial mission completion.
4. Local safety triggers emit explicit events (not silent behavior changes) that can be correlated with telemetry age and link state.

These invariants align with the project posture in [Inspiration](../inspiration.md): distribution without mystery and verifiable behavior under degraded conditions.

---

## The invariant

The drone control plane (Local Safety Policy â†' Autopilot Adapter) forms a closed loop that does not require the radio link. The mission node can go offline, the radio can fail, and the drone will still:

- complete its sector if battery allows and the link was lost recently (< 30 s)
- return home if the link has been lost beyond the configured threshold
- return home immediately on low battery regardless of link state
- enforce geofence constraints regardless of link state

The mission node is an observer and coordinator, not a flight controller. The radio link enables better outcomes (reassignment, abort, operator override) but its absence does not cause unsafe behavior.

This invariant must be preserved in all future changes to the safety policy, command handler, and autopilot adapter. Any change that makes a safety action contingent on receiving a message from the mission node must be reviewed explicitly.
