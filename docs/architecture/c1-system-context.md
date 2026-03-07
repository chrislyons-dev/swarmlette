[<- Docs](../README.md)

# C1 - System Context

Mission Control runs locally on the operator ground station/laptop as local services (Docker containers), not as a cloud control plane.

The operator plans and monitors a drone mission through Swarmlette. Each gnat (drone) runs an autopilot for hard real-time flight control; Swarmlette sits above it, handling coordination, telemetry, and safety logic.

```mermaid
%%{init: {'theme': 'base', 'themeVariables': {'background': '#ffffff', 'textColor': '#111111', 'primaryTextColor': '#111111', 'secondaryTextColor': '#111111', 'tertiaryTextColor': '#111111', 'lineColor': '#333333', 'mainBkg': '#ffffff', 'secondBkg': '#f5f5f5', 'tertiaryBkg': '#ffffff', 'primaryBorderColor': '#666666', 'clusterBkg': '#ffffff', 'clusterBorder': '#999999'}}}%%
C4Context
    title Swarmlette - System Context

    Person(operator, "Operator", "Plans missions, monitors progress, issues abort/return commands")

    System_Boundary(swarmlette, "Swarmlette") {
        System(mission_node, "Mission Control Node", "Plans sectors, assigns missions, tracks telemetry, provides operator UI")
        System(gnat, "Gnat Agent", "Executes assigned sector mission on each drone's companion computer")
    }

    System_Ext(autopilot, "PX4 / ArduPilot", "Hard real-time flight control - stabilization, motor control, geofence")
    System_Ext(gnss, "GNSS", "GPS positioning for each drone")

    Rel(operator, mission_node, "[1] Operator control", "HTTPS/TLS")
    Rel(mission_node, gnat, "[2] Command + telemetry", "Secure link")
    Rel(gnat, autopilot, "[3] Vehicle control", "MAVLink local")
    Rel(autopilot, gnss, "[4] Position feed", "UART/SPI")
```

## Nodes

**Operator** - the human running the mission from a ground station or laptop. Interacts only with the Mission Control Node; has no direct connection to autopilots.

**Mission Control Node** - the ground-side software system. Handles mission planning, sector assignment, command dispatch, and telemetry aggregation. Runs locally on a laptop or dedicated ground station as Dockerized services; this is the primary deployment model.

**Gnat Agent** - software running on each drone's companion computer (one instance per drone). Executes the assigned sector, enforces local safety policy, and reports state back to the Mission Control Node.

**PX4 / ArduPilot** - the autopilot firmware handling hard real-time flight control: motor mixing, stabilization, geofence enforcement. Swarmlette does not own this layer.

**GNSS** - the GPS receiver on each drone. Position data flows through the autopilot and is read by the Gnat Agent via MAVLink.

## Connections

**[1] Operator -> Mission Control Node** - the operator's only interface to the system. HTTPS over TLS; the operator authenticates with an OIDC session token and all actions are gated by role-based access control. Minimum TLS version and cipher requirements are specified in the [Security Architecture algorithm direction](../security/security-architecture.md#algorithm-direction). Covers mission creation, launch approval, monitoring, and abort/RTH commands.

**[2] Mission Control Node -> Gnat Agent** - the command and telemetry link over encrypted radio or Wi-Fi. Both sides prove identity before the session is established (mutual authentication). The session uses authenticated encryption with fresh per-session keys, rekeyed on reconnect. Every message carries a message ID, counter, and timestamp; replays are rejected by both sides. High-risk commands (DISARM, GEOFENCE_CHANGE) also carry object-level signatures with a bounded validity window. This link is assumed intermittent; the drone must be safe without it.

**[3] Gnat Agent -> Autopilot** - MAVLink (or uXRCE-DDS for PX4 with ROS 2) over a local serial or USB connection on the companion computer. Not network-exposed - there is no external attack surface at this path. The Gnat Agent enforces local safety policy here: dangerous commands are checked against current mission and flight state before being passed to the autopilot.

**[4] Autopilot -> GNSS** - the autopilot reads raw position from the GPS receiver over a hardware bus (UART or SPI). No authentication or encryption. Navigation trust is monitored at the Gnat Agent layer, not at this bus - the agent tracks GNSS quality indicators and cross-checks against inertial state.

## Inspiration Traceability

From [Inspiration](../inspiration.md):

- **The Diamond Age posture**: small autonomous units with shared mission intent, not constant micromanagement.
- **Cryptonomicon posture**: explicit trust boundaries and verified links instead of implicit network trust.

This C1 captures both: mission intent flows from operator to mission node, while each gnat remains locally safety-capable when links degrade.
