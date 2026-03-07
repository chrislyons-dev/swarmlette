[â† Docs](../README.md)

# Behavioral â€" Mission Launch Sequence

From operator input to all gnats executing their sectors.

```mermaid
%%{init: {'theme': 'base', 'themeVariables': {'background': '#ffffff', 'textColor': '#111111', 'primaryTextColor': '#111111', 'secondaryTextColor': '#111111', 'tertiaryTextColor': '#111111', 'lineColor': '#333333', 'mainBkg': '#ffffff', 'secondBkg': '#f5f5f5', 'tertiaryBkg': '#ffffff', 'primaryBorderColor': '#666666', 'clusterBkg': '#ffffff', 'clusterBorder': '#999999'}}}%%
sequenceDiagram
    actor Operator
    participant UI as Operator UI
    participant API as Mission API
    participant Planner as Mission Planner
    participant GnatA as Gnat A
    participant GnatB as Gnat B

    Operator->>UI: Define polygon, altitude, lane spacing
    UI->>API: POST /missions (draft)
    API->>Planner: validate_and_plan(mission)
    Planner->>Planner: generate lawnmower coverage
    Planner->>Planner: split polygon â†' Sector A, Sector B
    Planner-->>API: plan ready (sector assignments)
    API-->>UI: mission draft confirmed

    Operator->>UI: Review sectors, confirm launch
    UI->>API: POST /missions/{id}/launch

    API->>GnatA: upload_mission(sector_A, waypoints)
    API->>GnatB: upload_mission(sector_B, waypoints)
    GnatA-->>API: ack(mission_id, drone_id)
    GnatB-->>API: ack(mission_id, drone_id)

    API->>GnatA: command(ARM + TAKEOFF, alt=25m)
    API->>GnatB: command(ARM + TAKEOFF, alt=30m)

    GnatA-->>API: state(TAKEOFF)
    GnatB-->>API: state(TAKEOFF)

    API-->>UI: push telemetry (WebSocket)
    UI-->>Operator: drones visible on map, state=TAKEOFF

    GnatA->>GnatA: climb â†' MISSION_RUNNING
    GnatB->>GnatB: climb â†' MISSION_RUNNING

    GnatA-->>API: heartbeat + state(MISSION_RUNNING)
    GnatB-->>API: heartbeat + state(MISSION_RUNNING)
    API-->>UI: push telemetry
    UI-->>Operator: sectors showing active coverage
```
