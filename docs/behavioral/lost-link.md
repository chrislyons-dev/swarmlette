[â† Docs](../README.md)

# Behavioral â€" Lost-Link Handling

Comms loss is a normal operating condition, not an error. The gnat handles it locally; the mission node reconciles state when the link recovers.

```mermaid
%%{init: {'theme': 'base', 'themeVariables': {'background': '#ffffff', 'textColor': '#111111', 'primaryTextColor': '#111111', 'secondaryTextColor': '#111111', 'tertiaryTextColor': '#111111', 'lineColor': '#333333', 'mainBkg': '#ffffff', 'secondBkg': '#f5f5f5', 'tertiaryBkg': '#ffffff', 'primaryBorderColor': '#666666', 'clusterBkg': '#ffffff', 'clusterBorder': '#999999'}}}%%
sequenceDiagram
    actor Operator
    participant UI as Operator UI
    participant API as Mission API
    participant Planner as Mission Planner
    participant Gnat as Gnat Agent
    participant AP as Autopilot

    Note over Gnat,AP: MISSION_RUNNING â€" normal operation

    API->>Gnat: heartbeat exchange (periodic)
    Gnat-->>API: heartbeat + telemetry

    Note over API,Gnat: -- Radio link drops --

    API-xGnat: heartbeat timeout â€" no response
    API-->>UI: push state=STALE (drone_id)
    UI-->>Operator: drone shown as stale on map

    Note over Gnat: Lost-link timer starts

    Gnat->>Gnat: continue mission (policy: complete sector)
    Gnat->>AP: continue waypoint execution
    AP-->>Gnat: vehicle state (position, battery)

    alt Battery OK and sector not complete
        Gnat->>Gnat: continue flying assigned sector
    else Battery low OR link lost > RTH threshold
        Gnat->>AP: command RTH
        Gnat->>Gnat: transition â†' RETURN_HOME
    end

    Note over API,Gnat: -- Radio link recovers --

    Gnat-->>API: reconnect + full state report
    API->>Planner: reconcile(drone_id, reported_state)
    Planner->>Planner: update sector completion record
    Planner-->>API: reconciled

    API-->>UI: push state=CURRENT (drone_id, actual_state)
    UI-->>Operator: drone state restored on map

    opt Sector incomplete and drone has battery
        Planner->>API: resume or reassign remaining area
        API->>Gnat: updated mission (remaining waypoints)
    end
```

## Policy notes

The **continue vs. RTH** decision is set per mission before launch. The default is: continue sector for up to 30 s of lost link, then RTH if still disconnected. The gnat acts on whatever policy was uploaded â€" it does not wait for new instructions mid-flight.

Navigation trust takes precedence over lost-link policy. If spoofing is suspected or `NAV_DEGRADED` is active, the gnat should prefer HOLD or controlled LAND over blind RTH unless alternate trusted navigation confirms a safe return corridor.

On reconnect, the gnat sends a full state report. The mission node reconciles that report against what it expected and updates sector completion records. The operator sees the actual outcome, not an assumption.

The UI must show an explicit **STALE** badge from the first missed heartbeat (> 5 s). Operator commands issued against a stale drone are still forwarded â€" the system queues them â€" but the UI makes the uncertainty visible.
