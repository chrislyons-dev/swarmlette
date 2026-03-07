[â† Docs](../README.md)

# Behavioral â€" Telemetry Flow

How vehicle data moves from the autopilot to the operator's screen, and how staleness is detected at each hop.

```mermaid
%%{init: {'theme': 'base', 'themeVariables': {'background': '#ffffff', 'textColor': '#111111', 'primaryTextColor': '#111111', 'secondaryTextColor': '#111111', 'tertiaryTextColor': '#111111', 'lineColor': '#333333', 'mainBkg': '#ffffff', 'secondBkg': '#f5f5f5', 'tertiaryBkg': '#ffffff', 'primaryBorderColor': '#666666', 'clusterBkg': '#ffffff', 'clusterBorder': '#999999'}}}%%
sequenceDiagram
    participant AP as Autopilot
    participant Agent as Gnat Agent
    participant Transport as Comms Transport
    participant API as Mission API
    participant Proc as Telemetry Processor
    participant WS as WebSocket API
    participant UI as Operator UI

    loop Every telemetry tick (target: 2 Hz)
        AP->>Agent: vehicle state (MAVLink HEARTBEAT, GLOBAL_POSITION_INT, SYS_STATUS, BATTERY_STATUS)
        Agent->>Agent: aggregate into TelemetryEvent
        Agent->>Agent: attach message_id + timestamp + sender_identity
        Agent->>Transport: send(TelemetryEvent)
        Transport->>API: deliver over encrypted session

        API->>API: verify sender identity + replay check
        API->>Proc: process(TelemetryEvent)

        Proc->>Proc: check message freshness
        Proc->>Proc: update drone state model
        Proc->>Proc: emit DroneTelemetryUpdated event

        Proc->>WS: publish(DroneTelemetryUpdated)
        WS->>UI: push (WebSocket)
        UI->>UI: update map position, battery, state badge
    end

    Note over Proc: If no TelemetryEvent received within stale_threshold:
    Proc->>Proc: mark drone as STALE
    Proc->>WS: publish(DroneStateStale, drone_id)
    WS->>UI: push STALE badge
```

## Staleness thresholds

| Condition                                   | UI display                                    |
| ------------------------------------------- | --------------------------------------------- |
| Heartbeat received within 5 s               | Current â€" normal display                    |
| No heartbeat for 5â€"30 s                   | **STALE** badge, last known values greyed out |
| No heartbeat for > 30 s, or never connected | **UNKNOWN** â€" position removed from map     |

These values (5 s stale, 30 s unknown) are the initial defaults; they are configurable per mission profile. The UI must not display a stale position as current. Every operator action (abort, reassign, RTH) must reflect what the system can actually prove about each drone's state right now.
