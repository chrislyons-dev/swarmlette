[â† Docs](../README.md)

# Behavioral - Drone State Machine

Each gnat manages its own state locally. The mission node observes but does not drive state transitions - the autopilot and local safety policy do.

```mermaid
%%{init: {'theme': 'base', 'themeVariables': {'background': '#ffffff', 'textColor': '#111111', 'primaryTextColor': '#111111', 'secondaryTextColor': '#111111', 'tertiaryTextColor': '#111111', 'lineColor': '#333333', 'mainBkg': '#ffffff', 'secondBkg': '#f5f5f5', 'tertiaryBkg': '#ffffff', 'primaryBorderColor': '#666666', 'clusterBkg': '#ffffff', 'clusterBorder': '#999999'}}}%%
stateDiagram-v2
    [*] --> INIT

    INIT --> PRE_FLIGHT : system checks pass
    INIT --> FAULT : system check failed

    PRE_FLIGHT --> TAKEOFF : mission uploaded + ARM command received
    PRE_FLIGHT --> FAULT : arming rejected / preflight failure

    TAKEOFF --> MISSION_RUNNING : target altitude reached
    TAKEOFF --> FAULT : climb failure / geofence breach

    MISSION_RUNNING --> HOLD : HOLD command received
    MISSION_RUNNING --> NAV_DEGRADED : nav confidence below threshold
    MISSION_RUNNING --> RETURN_HOME : FORCE_RTH OR low battery OR lost-link timeout
    MISSION_RUNNING --> FORCE_LANDING : FORCE_LAND command received
    MISSION_RUNNING --> KILLED : DISARM command received
    MISSION_RUNNING --> FAULT : critical vehicle fault

    HOLD --> MISSION_RUNNING : RESUME command received
    HOLD --> NAV_DEGRADED : nav confidence below threshold
    HOLD --> RETURN_HOME : FORCE_RTH OR lost-link timeout extended
    HOLD --> FORCE_LANDING : FORCE_LAND command received
    HOLD --> KILLED : DISARM command received

    NAV_DEGRADED --> MISSION_RUNNING : nav confidence restored
    NAV_DEGRADED --> RETURN_HOME : trusted alt-nav available + RTH corridor valid
    NAV_DEGRADED --> FORCE_LANDING : nav confidence remains low or spoofing confirmed
    NAV_DEGRADED --> FAULT : navigation inconsistency persists beyond safety window

    RETURN_HOME --> LANDING : home position reached
    RETURN_HOME --> FORCE_LANDING : FORCE_LAND command received
    RETURN_HOME --> KILLED : DISARM command received
    RETURN_HOME --> FAULT : navigation failure during RTH

    LANDING --> COMPLETE : touchdown confirmed + disarmed
    LANDING --> FAULT : landing failure

    FORCE_LANDING --> COMPLETE : touchdown confirmed
    FORCE_LANDING --> FAULT : landing failure

    FAULT --> [*] : operator resets / drone recovered

    COMPLETE --> [*]
    KILLED --> [*]

    note right of MISSION_RUNNING
        Gnat executes sector waypoints autonomously.
        Telemetry and heartbeat published continuously.
        Local safety policy active at all times.
    end note

    note right of NAV_DEGRADED
        Entered on GNSS/INS disagreement,
        impossible motion, or spoof suspicion.
        Prefer HOLD or controlled LAND over blind RTH.
    end note

    note right of RETURN_HOME
        Triggered locally - does not require
        mission node connectivity.
        Must not use untrusted GNSS home vectors.
    end note

    note right of FORCE_LANDING
        Land at current position immediately.
        EmergencySnapshot sent before descent.
        No sector recovery after landing.
    end note

    note right of KILLED
        Motors cut. EmergencySnapshot sent first.
        Terminal state. Operator recovers drone physically.
        Mission node holds last known position.
    end note
```

## State reporting

The gnat reports its current state in every heartbeat. The mission node marks telemetry as **stale** if no heartbeat is received within the configured window, and **unknown** if the drone has never connected or has been lost beyond the stale threshold.

## Kill states

`FORCE_LANDING` and `KILLED` are entered only via explicit operator kill commands (Tier 2 and Tier 3 respectively). Both are preceded by an `EmergencySnapshot` transmission - the drone's last confirmed position, mission state, and navigation quality before behavior changes. See [Kill Switch Escalation](./kill-switch.md) for the full sequence and confirmation model.

## Navigation spoofing behavior

When navigation trust degrades, the gnat enters `NAV_DEGRADED` before selecting a terminal safety action.

- If an alternate trusted navigation basis exists (for example inertial/vision continuity), the gnat may execute bounded RTH.
- If navigation trust is insufficient, the gnat should HOLD or FORCE_LAND based on local policy.
- In-flight home-position changes are high-risk and must be explicitly authorized; blind home updates are rejected.
