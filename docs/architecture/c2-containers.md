[â† Docs](../README.md)

# C2 â€" Containers

Mission Control is local-first: the mission node containers run on the operator ground station/laptop (Docker), not as a required cloud-hosted control stack.

The mission control node runs locally on a laptop or ground station as Docker containers. Each drone carries a companion computer running the gnat agent alongside the autopilot.

```mermaid
%%{init: {'theme': 'base', 'themeVariables': {'background': '#ffffff', 'textColor': '#111111', 'primaryTextColor': '#111111', 'secondaryTextColor': '#111111', 'tertiaryTextColor': '#111111', 'lineColor': '#333333', 'mainBkg': '#ffffff', 'secondBkg': '#f5f5f5', 'tertiaryBkg': '#ffffff', 'primaryBorderColor': '#666666', 'clusterBkg': '#ffffff', 'clusterBorder': '#999999'}}}%%
C4Container
    title Swarmlette â€" Containers

    Person(operator, "Operator")

    System_Boundary(mission_node, "Mission Control Node") {
        Container(ui, "Operator UI", "TypeScript / Browser", "Map view, mission editor, telemetry dashboard, event timeline")
        Container(api, "Mission API", "TypeScript / Node", "HTTP + WebSocket API, auth middleware, drone transport adapter")
        Container(planner, "Mission Planner", "Python", "Sector generation, mission lifecycle, swarm coordination, telemetry processing")
    }

    System_Boundary(gnat_a, "Gnat A â€" Companion Computer") {
        Container(agent_a, "Gnat Agent", "Python", "Mission execution, heartbeat, telemetry reporting, image capture, local safety policy")
        Container(autopilot_a, "Autopilot", "PX4 / ArduPilot", "Hard real-time flight control")
    }

    System_Boundary(gnat_b, "Gnat B â€" Companion Computer") {
        Container(agent_b, "Gnat Agent", "Python", "Mission execution, heartbeat, telemetry reporting, image capture, local safety policy")
        Container(autopilot_b, "Autopilot", "PX4 / ArduPilot", "Hard real-time flight control")
    }

    ContainerDb(schemas, "Protocol Schemas", "JSON Schema / shared", "Canonical message contracts â€" source of truth for all language bindings")

    Rel(operator, ui, "[1] Uses", "HTTPS / TLS")
    Rel(ui, api, "[2] Calls", "HTTPS / WebSocket / TLS â€" OIDC session, RBAC")
    Rel(api, planner, "[3] Delegates mission logic", "In-process / IPC")
    Rel(api, agent_a, "[4] Commands + telemetry (Gnat A)", "Mutual auth, authenticated encryption, replay protection")
    Rel(api, agent_b, "[5] Commands + telemetry (Gnat B)", "Mutual auth, authenticated encryption, replay protection")
    Rel(agent_a, autopilot_a, "[6] Waypoints + vehicle state", "MAVLink â€" local serial, not network-exposed")
    Rel(agent_b, autopilot_b, "[7] Waypoints + vehicle state", "MAVLink â€" local serial, not network-exposed")
    Rel(planner, schemas, "[8] Validates against")
    Rel(agent_a, schemas, "[9] Validates against")
    Rel(agent_b, schemas, "[10] Validates against")
```

## Nodes

**Operator** â€" the human at the ground station. Interacts only with the Operator UI.

**Operator UI** â€" browser-based TypeScript application. Renders the map, mission editor, telemetry dashboard, and event timeline. All state comes from the Mission API via HTTPS and WebSocket.

**Mission API** â€" TypeScript/Node service. The single point of contact for the UI and for drone communication. Handles auth, routes HTTP requests to the Mission Planner, pushes telemetry events to UI clients over WebSocket, and manages the encrypted transport to each Gnat Agent.

**Mission Planner** â€" Python service co-located with the Mission API (in-process or via IPC). Owns mission business logic: sector generation, lifecycle state machine, swarm coordination, and telemetry processing. Does not communicate directly with drones.

**Gnat Agent (A / B)** â€" Python process on each drone's companion computer. Executes the assigned sector, manages the autopilot, reports telemetry and heartbeats, enforces local safety policy when comms drop.

**Autopilot (A / B)** â€" PX4 or ArduPilot firmware on the flight controller. Handles real-time stabilization and motor control. The Gnat Agent commands it but does not replace it.

**Protocol Schemas** â€" JSON Schema definitions in `protocol/schemas/`. Not a running service. Used at build time to generate Python models, TypeScript types, and Rust structs. Shown here because every message-producing component validates against it.

## Connections

**[1] Operator â†' Operator UI** â€" HTTPS over TLS from the operator's browser. The entry point for all human interaction with the system. The UI itself has no authority; it presents the login flow and forwards authenticated requests to the Mission API.

**[2] Operator UI â†' Mission API** â€" HTTPS over TLS for REST calls (mission CRUD, commands) and WebSocket for live telemetry and event push. The operator authenticates with an OIDC session token; the API enforces role-based access control â€" operator, maintainer, and admin roles have different permitted actions.

**[3] Mission API â†' Mission Planner** â€" in-process call or IPC. No network boundary; no transport security required. The API delegates all mission logic to the Planner: sector planning, launch sequencing, drone assignment, and telemetry aggregation. The API does not contain mission logic itself.

**[4] Mission API â†' Gnat Agent A** â€" bidirectional channel over encrypted radio or Wi-Fi. Both sides authenticate before session establishment. The session uses authenticated encryption with fresh per-session keys, rekeyed on reconnect and on mission boundaries. All messages carry message ID, counter, and timestamp; the drone rejects replays. High-risk commands carry additional object-level signatures. The API sends mission uploads, commands, and heartbeat exchanges; the agent sends back telemetry, state reports, and heartbeat responses. Each drone has an independent session.

**[5] Mission API â†' Gnat Agent B** â€" same security model as [4]. Independent session; independent identity verification.

**[6] Gnat Agent A â†' Autopilot A** â€" MAVLink over a local serial or USB connection on the companion computer. Not network-exposed. The agent enforces local safety policy at this boundary â€" commands are checked against current mission state and flight state before being forwarded to the autopilot. All flight control remains inside the autopilot.

**[7] Gnat Agent B â†' Autopilot B** â€" same as [6] for the second drone.

**[8] Mission Planner â†' Protocol Schemas** â€" build-time validation. The Planner uses generated Python models (derived from the schemas) to construct and parse messages. CI fails if the generated models are out of date.

**[9] Gnat Agent A â†' Protocol Schemas** â€" same as [8] for the Python Gnat Agent. Uses the same generated Python models.

**[10] Gnat Agent B â†' Protocol Schemas** â€" same as [9] for the second drone agent.

## Notes

The gnat agent is designed to complete its assigned sector and handle failsafes (low battery, lost link) without the mission node in the loop. The mission node is an observer and planner, not a flight controller.

Protocol schemas are a build-time dependency â€" there is no schema registry running at runtime. A third gnat follows the same pattern as A and B; it's omitted from the diagram to keep it readable.

## Inspiration Traceability

From [Inspiration](../inspiration.md):

- **The Diamond Age posture**: coordination by mission intent and sector ownership, not second-by-second remote steering.
- **Cryptonomicon posture**: container boundaries are trust boundaries, so identity and verification are explicit at every risky link.

This C2 keeps distribution understandable: clear container responsibilities, explicit interfaces, and no hidden central magic.
