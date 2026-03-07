[â† Docs](../README.md)

# C3 â€" Mission Node Components

```mermaid
%%{init: {'theme': 'base', 'themeVariables': {'background': '#ffffff', 'textColor': '#111111', 'primaryTextColor': '#111111', 'secondaryTextColor': '#111111', 'tertiaryTextColor': '#111111', 'lineColor': '#333333', 'mainBkg': '#ffffff', 'secondBkg': '#f5f5f5', 'tertiaryBkg': '#ffffff', 'primaryBorderColor': '#666666', 'clusterBkg': '#ffffff', 'clusterBorder': '#999999'}}}%%
C4Component
    title Mission Node â€" Components

    Person(operator, "Operator")

    System_Boundary(ui, "Operator UI (TypeScript)") {
        Component(map_view, "Map View", "React component", "Live drone positions, sector overlays, breadcrumb trails")
        Component(mission_editor, "Mission Editor", "React component", "Define polygon, altitude, lane spacing, drone count")
        Component(telemetry_dash, "Telemetry Dashboard", "React component", "Battery, state, signal strength per drone")
        Component(event_timeline, "Event Timeline", "React component", "Ordered log of mission and fault events")
    }

    System_Boundary(api, "Mission API (TypeScript)") {
        Component(http_api, "REST API", "Hono / Express", "Mission CRUD, drone registry, artifact download")
        Component(ws_api, "WebSocket API", "ws", "Live telemetry push to connected UI clients")
        Component(auth_mw, "Auth Middleware", "TypeScript", "Identity verification, session management, role enforcement")
        Component(drone_transport, "Drone Transport Adapter", "TypeScript", "Sends commands to / receives telemetry from gnat agents")
    }

    System_Boundary(planner, "Mission Planner (Python)") {
        Component(sector_gen, "Sector Generator", "Python", "Lawnmower coverage, polygon split into N sectors")
        Component(mission_mgr, "Mission Lifecycle Manager", "Python", "State transitions: draft â†' uploaded â†' running â†' complete / failed")
        Component(swarm_coord, "Swarm Coordinator", "Python", "Sector assignment, drone loss detection, reassignment")
        Component(telemetry_proc, "Telemetry Processor", "Python", "Staleness detection, state aggregation, event emission")
    }

    Rel(operator, map_view, "[1] Monitors live positions and sector progress")
    Rel(operator, mission_editor, "[2] Defines mission area and parameters")
    Rel(map_view, ws_api, "[3] Subscribes to telemetry", "WebSocket")
    Rel(mission_editor, http_api, "[4] Submits mission", "HTTPS")
    Rel(telemetry_dash, ws_api, "[5] Subscribes to per-drone state", "WebSocket")
    Rel(event_timeline, ws_api, "[6] Subscribes to event stream", "WebSocket")
    Rel(http_api, auth_mw, "[7] All requests pass through")
    Rel(http_api, mission_mgr, "[8] Delegates mission operations")
    Rel(ws_api, telemetry_proc, "[9] Receives processed telemetry events")
    Rel(drone_transport, auth_mw, "[10] Validates incoming drone identity")
    Rel(mission_mgr, sector_gen, "[11] Requests sector plan")
    Rel(mission_mgr, swarm_coord, "[12] Triggers drone assignment")
    Rel(swarm_coord, drone_transport, "[13] Sends mission upload and commands")
    Rel(drone_transport, telemetry_proc, "[14] Forwards raw telemetry")
```

## Nodes

### Operator UI

**Map View** â€" renders live drone positions on a map, overlays assigned sectors, and draws breadcrumb trails. The primary situational awareness surface during a mission. Shows STALE badges when telemetry is older than 5 s.

**Mission Editor** â€" lets the operator draw a polygon, set altitude and lane spacing, and choose drone count. Submits the resulting mission definition to the REST API.

**Telemetry Dashboard** â€" shows per-drone status at a glance: battery level, flight state, signal strength. Reads from the same WebSocket stream as the Map View.

**Event Timeline** â€" ordered log of mission events and faults (sector started, drone lost link, sector complete, RTH triggered). Makes the mission history reviewable during and after a flight.

### Mission API

**REST API** â€" HTTP endpoints for mission CRUD, drone registry management, and artifact download. All requests are gated by the Auth Middleware before any logic runs.

**WebSocket API** â€" server-to-client push channel. Receives processed events from the Telemetry Processor and broadcasts them to all connected UI clients. The UI components subscribe to this to get live state.

**Auth Middleware** â€" verifies operator session tokens (incoming HTTP/WebSocket) and validates drone identity (incoming from the Drone Transport Adapter). Enforces role-based access: only authorized operators can launch or abort missions.

**Drone Transport Adapter** â€" the outbound interface to gnat agents. Manages encrypted sessions, sends mission uploads and commands, receives raw telemetry frames, and passes them into the Telemetry Processor. Abstracts the radio/Wi-Fi transport from the rest of the API.

### Mission Planner

**Sector Generator** â€" takes the mission polygon and parameters (drone count, lane spacing, altitude) and produces N non-overlapping lawnmower-pattern sectors. Called once per mission before upload.

**Mission Lifecycle Manager** â€" owns the mission state machine: `draft â†' validated â†' uploaded â†' running â†' complete / failed`. The REST API delegates all mission operations here. Coordinates the Sector Generator and Swarm Coordinator at launch.

**Swarm Coordinator** â€" assigns sectors to specific drones, tracks which drones are active, detects drone loss, and triggers reassignment of incomplete sectors when a drone drops out or returns early.

**Telemetry Processor** â€" receives raw telemetry from the Drone Transport Adapter, detects staleness (> 5 s = STALE, > 30 s = UNKNOWN), aggregates per-drone state, and emits structured events to the WebSocket API.

## Connections

**[1] Operator â†' Map View** â€" the operator's primary view during a mission. Passive monitoring of drone positions and sector completion.

**[2] Operator â†' Mission Editor** â€" active configuration: drawing the search area, setting flight parameters, confirming drone count.

**[3] Map View â†' WebSocket API** â€" subscribes to the telemetry event stream to receive position and state updates in real time.

**[4] Mission Editor â†' REST API** â€" submits the completed mission definition over HTTPS. The REST API validates, stores, and hands it to the Mission Lifecycle Manager.

**[5] Telemetry Dashboard â†' WebSocket API** â€" same stream as [3], filtered for per-drone state fields (battery, mode, signal).

**[6] Event Timeline â†' WebSocket API** â€" same stream, filtered for discrete events (state transitions, fault triggers, sector completions).

**[7] REST API â†' Auth Middleware** â€" every incoming HTTP request passes through auth before any handler runs. No bypass path.

**[8] REST API â†' Mission Lifecycle Manager** â€" the REST API routes mission operations (create, validate, launch, abort) to the Lifecycle Manager. The API is a thin routing layer; the logic lives in the Planner.

**[9] WebSocket API â†' Telemetry Processor** â€" the WebSocket layer receives processed events from the Processor and fans them out to connected clients. The Processor drives the event stream; the WebSocket layer is a delivery mechanism.

**[10] Drone Transport Adapter â†' Auth Middleware** â€" incoming drone connections are authenticated before any telemetry is accepted or any command is processed. Unknown or invalid drone identities are rejected here.

**[11] Mission Lifecycle Manager â†' Sector Generator** â€" at mission validation time, the Lifecycle Manager requests a sector plan. The Sector Generator returns the per-drone sector assignments.

**[12] Mission Lifecycle Manager â†' Swarm Coordinator** â€" at launch, the Lifecycle Manager hands control to the Swarm Coordinator, which manages the per-drone assignment and tracks completion.

**[13] Swarm Coordinator â†' Drone Transport Adapter** â€" the Coordinator pushes mission uploads and in-flight commands (resume, reassign, abort) through the Transport Adapter to the gnat agents.

**[14] Drone Transport Adapter â†' Telemetry Processor** â€" raw telemetry frames arriving from gnat agents are forwarded to the Processor for staleness detection, aggregation, and event emission.
