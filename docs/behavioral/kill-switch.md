[â† Docs](../README.md)

# Behavioral â€" Kill Switch Escalation

The swarm has three levels of operator-initiated emergency intervention, escalating from graceful to destructive. Each level has a defined trigger condition, a confirmation model, and an immediate telemetry response from the drone.

---

## The Three Tiers

| Tier | Command      | Effect                                 | Drone state         | When to use                                                                                  |
| ---- | ------------ | -------------------------------------- | ------------------- | -------------------------------------------------------------------------------------------- |
| 1    | `FORCE_RTH`  | Abort mission, return home immediately | â†' `RETURN_HOME`   | Autonomous behavior is wrong but drone is still flyable and the return path is clear         |
| 2    | `FORCE_LAND` | Land immediately at current position   | â†' `FORCE_LANDING` | RTH path is compromised, drone is near a hazard, or moving is worse than landing where it is |
| 3    | `DISARM`     | Cut motors immediately                 | â†' `KILLED`        | Crash is preferable to continued flight; last resort only                                    |

The operator can jump directly to any tier. The system does not auto-escalate â€" that decision requires a human. The UI should present the tiers in order and make the consequences of Tier 3 explicit.

---

## EmergencySnapshot â€" "Last Seen" Message

Whenever a kill command is received and acted on, the drone immediately transmits an `EmergencySnapshot` before changing its behavior. This is the last confirmed report of where the drone was and what it was doing at the moment of intervention.

`EmergencySnapshot` is **Class A â€" Critical**. It is not telemetry. It is treated like a safety command: retransmit until acked by the mission node, even if the link is stressed. For `DISARM` it is transmitted before the motors cut â€" afterward there is no opportunity.

### Payload

```yaml
drone_id: gnat-a
mission_id: mission-123
timestamp: <ISO-8601>
trigger: KILL_TIER_1 | KILL_TIER_2 | KILL_TIER_3
position:
  lat: 51.5074
  lon: -0.1278
  alt_m: 42.0
heading_deg: 270
battery_pct: 68
mission_version: v3
active_sector: sector-b
waypoint_index: 7
flight_state: MISSION_RUNNING
nav_confidence: HIGH | DEGRADED | LOW
link_quality:
  rssi: -74
  loss_rate: 0.02
```

The mission node logs this snapshot as a discrete, queryable record tied to the mission. Post-incident, the operator can reconstruct the drone's last known state before intervention â€" including where it was when the command arrived, which sector it was executing, and what navigation quality it had.

`EmergencySnapshot` is also emitted for locally-triggered safety events (lost-link RTH, low-battery RTH, geofence hold) so the same post-incident model applies regardless of whether the trigger was operator-initiated or autonomous. In those cases, the trigger field uses:

| Trigger value        | Meaning                                    |
| -------------------- | ------------------------------------------ |
| `KILL_TIER_1`        | Operator-issued FORCE_RTH                  |
| `KILL_TIER_2`        | Operator-issued FORCE_LAND                 |
| `KILL_TIER_3`        | Operator-issued DISARM                     |
| `LOCAL_LOST_LINK`    | Lost-link timer expired, local RTH policy  |
| `LOCAL_BATTERY`      | Battery below threshold, local RTH policy  |
| `LOCAL_GEOFENCE`     | Geofence limit reached, local hold or RTH  |
| `LOCAL_NAV_DEGRADED` | Navigation confidence fell below threshold |

---

## Tier 1 â€" FORCE_RTH

```mermaid
%%{init: {'theme': 'base', 'themeVariables': {'background': '#ffffff', 'textColor': '#111111', 'primaryTextColor': '#111111', 'secondaryTextColor': '#111111', 'tertiaryTextColor': '#111111', 'lineColor': '#333333', 'mainBkg': '#ffffff', 'secondBkg': '#f5f5f5', 'tertiaryBkg': '#ffffff', 'primaryBorderColor': '#666666', 'clusterBkg': '#ffffff', 'clusterBorder': '#999999'}}}%%
sequenceDiagram
    actor Operator
    participant UI as Operator UI
    participant API as Mission API
    participant Gnat as Gnat Agent
    participant AP as Autopilot

    Operator->>UI: Force RTH (Tier 1)
    UI->>API: FORCE_RTH (drone_id or broadcast)
    API->>Gnat: Command FORCE_RTH [Class A]

    Gnat->>API: EmergencySnapshot [Class A â€" immediate]
    Note over Gnat: Snapshot sent before behavior changes

    Gnat->>AP: command RTH
    Gnat->>Gnat: transition â†' RETURN_HOME

    Gnat-->>API: CommandAck (FORCE_RTH)
    API-->>UI: push state=RETURN_HOME (drone_id)
    UI-->>Operator: drone shown returning on map

    Note over Gnat,AP: Normal RTH and landing sequence
    Gnat->>AP: LAND at home position
    Gnat->>Gnat: transition â†' LANDING â†' COMPLETE
    Gnat-->>API: StateTransitionEvent (COMPLETE)
```

`FORCE_RTH` overrides all current mission behavior immediately. It does not require a second confirmation step â€" it is considered a safe action. The operator should try this first.

---

## Tier 2 â€" FORCE_LAND

```mermaid
%%{init: {'theme': 'base', 'themeVariables': {'background': '#ffffff', 'textColor': '#111111', 'primaryTextColor': '#111111', 'secondaryTextColor': '#111111', 'tertiaryTextColor': '#111111', 'lineColor': '#333333', 'mainBkg': '#ffffff', 'secondBkg': '#f5f5f5', 'tertiaryBkg': '#ffffff', 'primaryBorderColor': '#666666', 'clusterBkg': '#ffffff', 'clusterBorder': '#999999'}}}%%
sequenceDiagram
    actor Operator
    participant UI as Operator UI
    participant API as Mission API
    participant Gnat as Gnat Agent
    participant AP as Autopilot

    Operator->>UI: Force Land (Tier 2)
    UI-->>Operator: warning â€" drone will land at current position
    Operator->>UI: confirm

    UI->>API: FORCE_LAND (drone_id or broadcast)
    API->>Gnat: Command FORCE_LAND [Class A]

    Gnat->>API: EmergencySnapshot [Class A â€" immediate]

    Gnat->>AP: command LAND (current position)
    Gnat->>Gnat: transition â†' FORCE_LANDING

    Gnat-->>API: CommandAck (FORCE_LAND)
    API-->>UI: push state=FORCE_LANDING (drone_id)
    UI-->>Operator: drone shown landing in place

    Gnat->>AP: LAND complete
    Gnat->>Gnat: transition â†' COMPLETE
    Gnat-->>API: StateTransitionEvent (COMPLETE)
```

`FORCE_LAND` requires a single soft confirmation â€" the UI makes clear the drone will land where it is, not at home. This matters if the current position is over water, a road, or people. The operator must judge whether landing here or continuing to home is safer. One confirmation step is sufficient â€" this is still a recoverable action if the landing surface is clear.

---

## Tier 3 â€" DISARM (Motor Kill)

```mermaid
%%{init: {'theme': 'base', 'themeVariables': {'background': '#ffffff', 'textColor': '#111111', 'primaryTextColor': '#111111', 'secondaryTextColor': '#111111', 'tertiaryTextColor': '#111111', 'lineColor': '#333333', 'mainBkg': '#ffffff', 'secondBkg': '#f5f5f5', 'tertiaryBkg': '#ffffff', 'primaryBorderColor': '#666666', 'clusterBkg': '#ffffff', 'clusterBorder': '#999999'}}}%%
sequenceDiagram
    actor Operator
    participant UI as Operator UI
    participant API as Mission API
    participant Gnat as Gnat Agent
    participant AP as Autopilot

    Operator->>UI: DISARM / Motor Kill (Tier 3)
    UI-->>Operator: DANGER â€" drone will fall immediately.\nUse only if crash is safer than continued flight.\nThis action cannot be undone.
    Note over UI: Operator must explicitly confirm\nwithin 10-second window

    Operator->>UI: confirm (explicit acknowledgment)
    UI->>API: DISARM [signed command object, 10s validity]
    API->>Gnat: Command DISARM [Class A, object-signed]

    Gnat->>API: EmergencySnapshot [Class A â€" BEFORE motor cut]
    Note over Gnat: Snapshot is the last transmission.\nSent before disarm executes.

    Gnat->>AP: DISARM (motor cut)
    Gnat->>Gnat: transition â†' KILLED

    Note over Gnat,AP: No further transmissions expected.\nMission node waits for EmergencySnapshot ack.
    API-->>UI: push state=KILLED (drone_id, last_position)
    UI-->>Operator: drone marked KILLED â€" last known position shown
```

### DISARM confirmation model

The `DISARM` command uses the strongest confirmation path in the system:

- **Two-step UI:** the operator reaches a consequences screen before the command is issued. The screen states that the drone will fall immediately and the action cannot be undone.
- **10-second validity window:** the signed command object carries a `valid_until` timestamp. The drone rejects the command if it arrives stale. This prevents a queued DISARM from executing after the situation has changed.
- **Object-level signature:** `DISARM` is signed as a standalone command object in addition to channel-level encryption. The drone verifies the signature and the validity window before acting.
- **Explicit role check:** only the operator role can issue DISARM. A maintainer session cannot.
- **No auto-escalation:** the mission node never auto-issues a DISARM. This command originates only from a human.

### After DISARM

The mission node holds the `KILLED` state for the drone with the `EmergencySnapshot` as the last known record. The operator map shows the last known position. The mission node does not attempt to reassign the drone's sector â€" it marks the sector uncertain and waits for the operator to assess the situation. See [RF Resilience](../architecture/rf-resilience.md) for coverage confidence accounting after an unexpected drone loss.

---

## Broadcast Kill

Any kill tier can be issued as a broadcast to all active drones simultaneously. The UI makes the broadcast scope explicit â€" killing all drones at once is a distinct action from killing one.

Each drone emits its own `EmergencySnapshot` independently. The mission node collects and records all snapshots. For `DISARM` broadcast, the double-confirmation screen shows the count of drones that will be affected.

```
DISARM â€" 3 drones will fall immediately.
This cannot be undone.
```

---

## What the Mission Node Does After a Kill

Regardless of tier:

1. Log the kill command with operator identity, timestamp, tier, and target (drone ID or broadcast).
2. Record each received `EmergencySnapshot` as a discrete mission event.
3. Update the sector coverage confidence for any incomplete sectors to `Uncertain`.
4. Show the operator the last known position for each affected drone on the map.
5. Do not attempt reassignment or continuation planning until the operator explicitly directs it.

Post-incident, the `EmergencySnapshot` records and the kill command log together provide a full account of what happened, what the drone was doing, and what state it was in when intervention occurred.

---

## Kill Commands Are Not Lost-Link Behavior

These are operator-initiated actions. They are distinct from the autonomous lost-link policy the drone applies when the radio goes silent. The lost-link policy is pre-configured per mission and fires locally. A kill command is a deliberate human decision transmitted over the control channel.

If the control channel is down, the kill commands cannot reach the drone â€" which is exactly when the lost-link policy takes over. The two mechanisms complement each other: lost-link handles the case where you cannot reach the drone; kill switches handle the case where you can.
