[â† Docs](../README.md)

# C3 â€" Gnat Agent Components

The first implementation is Python. The Rust hardened agent (later) replaces the transport and policy layers only â€" mission execution and autopilot integration remain in Python.

```mermaid
%%{init: {'theme': 'base', 'themeVariables': {'background': '#ffffff', 'textColor': '#111111', 'primaryTextColor': '#111111', 'secondaryTextColor': '#111111', 'tertiaryTextColor': '#111111', 'lineColor': '#333333', 'mainBkg': '#ffffff', 'secondBkg': '#f5f5f5', 'tertiaryBkg': '#ffffff', 'primaryBorderColor': '#666666', 'clusterBkg': '#ffffff', 'clusterBorder': '#999999'}}}%%
C4Component
    title Gnat Agent â€" Components

    System_Boundary(agent, "Gnat Agent (Python)") {
        Component(comms_transport, "Comms Transport", "Python", "Encrypted session with mission node â€" send/receive over radio or Wi-Fi")
        Component(cmd_handler, "Command Handler", "Python", "Validates, classifies, and dispatches incoming commands. Rejects replays and unauthorized actions.")
        Component(mission_executor, "Mission Executor", "Python", "Tracks assigned sector, triggers waypoint upload, monitors progress")
        Component(heartbeat, "Heartbeat Publisher", "Python", "Periodic liveness and state report to mission node")
        Component(telemetry_rep, "Telemetry Reporter", "Python", "Aggregates and forwards vehicle state, battery, position, signal")
        Component(image_capture, "Image Capture Handler", "Python", "Triggers camera, attaches GPS/heading metadata, buffers locally")
        Component(safety_policy, "Local Safety Policy", "Python", "Lost-link timer, low-battery RTH, geofence enforcement â€" runs independently of comms")
        Component(autopilot_adapter, "Autopilot Adapter", "Python", "MAVLink interface â€" uploads waypoints, reads vehicle state, arms/disarms")
    }

    System_Ext(mission_node, "Mission Node")
    System_Ext(autopilot, "Autopilot (PX4 / ArduPilot)")

    Rel(comms_transport, mission_node, "[1] Authenticated session", "Encrypted radio / Wi-Fi")
    Rel(comms_transport, cmd_handler, "[2] Delivers inbound messages")
    Rel(cmd_handler, mission_executor, "[3] Dispatches mission commands")
    Rel(cmd_handler, safety_policy, "[4] Delivers state-restricted commands")
    Rel(mission_executor, autopilot_adapter, "[5] Uploads waypoints, monitors progress")
    Rel(heartbeat, comms_transport, "[6] Publishes heartbeat outbound")
    Rel(telemetry_rep, comms_transport, "[7] Publishes telemetry outbound")
    Rel(telemetry_rep, autopilot_adapter, "[8] Reads vehicle state")
    Rel(safety_policy, autopilot_adapter, "[9] Issues RTH / hold on failsafe trigger")
    Rel(image_capture, autopilot_adapter, "[10] Reads position + heading for metadata")
    Rel(autopilot_adapter, autopilot, "[11] Waypoints + vehicle state", "MAVLink / uXRCE-DDS")
```

## Nodes

**Comms Transport** â€" manages the encrypted session with the Mission Node over radio or Wi-Fi. The only component that touches the network link. Routes inbound messages to the Command Handler and carries outbound heartbeats and telemetry. When the link drops, this component detects it and notifies the Safety Policy.

**Command Handler** â€" receives all inbound messages from the Comms Transport. Validates message signatures, checks replay timestamps, classifies command type, and dispatches to the appropriate handler. Rejects anything it cannot verify. The Mission Executor and Safety Policy receive commands only after this gate.

**Mission Executor** â€" tracks the assigned sector and drives waypoint execution. Sends the waypoint sequence to the Autopilot Adapter at mission start, monitors progress (distance to next waypoint, sector completion), and reports state back through the Telemetry Reporter.

**Heartbeat Publisher** â€" sends a periodic liveness and state message to the Mission Node (typically every 1â€"2 s). The Mission Node uses heartbeat absence to determine link status. Runs on its own timer, independent of mission state.

**Telemetry Reporter** â€" reads vehicle state from the Autopilot Adapter (position, battery, heading, flight mode) and forwards structured telemetry frames outbound through the Comms Transport. Runs at approximately 2 Hz during a mission.

**Image Capture Handler** â€" triggers the camera at configured waypoints or intervals, reads position and heading from the Autopilot Adapter to geotag the image metadata, and buffers captures locally for later upload.

**Local Safety Policy** â€" runs independently of the comms link. Enforces: continue sector for up to 30 s during lost link, then RTH; RTH on low battery; geofence enforcement. When a failsafe triggers, it commands the Autopilot Adapter directly. This component does not wait for instructions from the Mission Node.

**Autopilot Adapter** â€" the MAVLink interface to the autopilot firmware. Handles waypoint upload, reads vehicle state (position, battery voltage, flight mode, GPS fix), and sends arm/disarm and mode commands. All autopilot interaction goes through this adapter; no other component touches MAVLink directly.

## Connections

**[1] Comms Transport â†' Mission Node** â€" the primary network link. Encrypted over radio or Wi-Fi. Bidirectional: commands and heartbeat acks flow inbound; heartbeats and telemetry flow outbound. Assumed intermittent.

**[2] Comms Transport â†' Command Handler** â€" inbound messages are passed from the transport layer to the Command Handler after basic frame integrity checks. The Command Handler does the security validation.

**[3] Command Handler â†' Mission Executor** â€" validated mission commands (upload sector, start, hold, resume, abort) are dispatched to the Mission Executor after passing signature and replay checks.

**[4] Command Handler â†' Safety Policy** â€" commands that interact with safety state (RTH override, disarm) pass through the Safety Policy rather than directly to the Autopilot Adapter, so the policy can apply state guards (e.g., block disarm while airborne).

**[5] Mission Executor â†' Autopilot Adapter** â€" the Executor pushes the waypoint sequence to the adapter at mission start and polls for progress (current waypoint index, position against planned sector).

**[6] Heartbeat Publisher â†' Comms Transport** â€" the Heartbeat Publisher pushes outbound heartbeat frames into the Comms Transport on a fixed timer. The transport sends them over the link when it is up.

**[7] Telemetry Reporter â†' Comms Transport** â€" telemetry frames (position, battery, state) are pushed outbound through the transport at approximately 2 Hz.

**[8] Telemetry Reporter â†' Autopilot Adapter** â€" the Reporter reads current vehicle state from the adapter to construct each telemetry frame. Position, battery voltage, heading, and flight mode come from here.

**[9] Safety Policy â†' Autopilot Adapter** â€" when a failsafe condition is met (link lost > 30 s, battery below threshold), the Safety Policy commands the adapter directly to trigger RTH or a hold, bypassing the normal command dispatch path.

**[10] Image Capture Handler â†' Autopilot Adapter** â€" reads current GPS position and heading at the moment of each capture to populate the image geotag metadata. Does not issue flight commands.

**[11] Autopilot Adapter â†' Autopilot** â€" MAVLink (or uXRCE-DDS for PX4 with ROS 2) over a local serial or USB connection. The adapter sends waypoint lists and mode commands; the autopilot sends back vehicle state at its own rate.

## Rust hardening path

When the Rust agent (`gnat-agent/rust/`) matures, it replaces `comms_transport` and `cmd_handler` with a higher-assurance implementation. The Python components above it remain unchanged.
