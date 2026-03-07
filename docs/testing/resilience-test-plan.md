[â† Docs](../README.md)

# Resilience Test Plan

This document defines the resilience test plan for the swarm system. The goal is to validate that the system remains safe, predictable, observable, and recoverable when communications, navigation, telemetry, or individual drones degrade or fail.

Read this alongside [RF Resilience](../architecture/rf-resilience.md), [Data and Control Planes](../architecture/data-control-planes.md), [Threat Model](../security/threat-model.md), and [Lost-Link Handling](../behavioral/lost-link.md).

---

## Test Philosophy

**Degradation is expected.** These tests validate conditions the system should be expected to handle in the field â€" not edge-case theater.

**Safety first.** Every resilience test must preserve safe operating boundaries. Tests that cannot be run safely at a given tier are deferred to a safer test level or simulation.

**One variable at a time first.** Compound failure tests are useful later; early test value comes from isolating each failure mode. Run R17 only after the simpler scenarios pass.

**Logs are part of the pass criteria.** A system that behaves correctly but cannot explain itself is not fully resilient.

**Unknown must look unknown.** The operator experience must make degraded state visible â€" not silently misleading.

---

## Scope

This plan covers: command-link degradation; telemetry degradation; stale or partial system visibility; navigation-confidence degradation; drone loss or withdrawal; sector incompleteness; mission reconciliation after disruption; local data buffering and delayed synchronization.

This plan does not attempt to validate: military-grade anti-jamming; advanced RF waveform resilience; high-end electronic warfare conditions; full distributed mesh behavior; fully autonomous emergent swarm coordination.

---

## Test Levels

| Level | Name              | Used for                                                                                                                                    |
| ----- | ----------------- | ------------------------------------------------------------------------------------------------------------------------------------------- |
| 1     | Unit / component  | Timeout logic; stale-state logic; nav-confidence state transitions; replay timers; reconciliation rules                                     |
| 2     | Integration       | Mission node â†" gnat-agent flows; protocol event handling under degradation; sector state transitions; local buffering and synchronization |
| 3     | Simulation / SITL | Mission execution under degraded links; drone loss during active mission; mission reconciliation; longer-running scenarios                  |
| 4     | Field             | Real link-loss behavior; operator situational awareness; practical recovery workflows; confidence under physical conditions                 |

---

## Success Criteria Themes

Across all scenarios, the system should demonstrate:

**Safety:** no unsafe command execution; no geofence bypass due to comms loss; no dependence on constant uplink for safe behavior.

**Predictability:** documented policy is the behavior that happens; degraded-mode behavior is consistent and explainable.

**Observability:** mission node and logs reflect degraded conditions clearly; stale data is marked stale; unknown state is not shown as healthy or current.

**Recoverability:** system can reconcile state after restoration; incomplete sectors remain explicit; buffered logs and data can be synchronized later.

---

## Test Environment Requirements

**Bench and simulation prerequisites:** stable mission-node test environment; controllable gnat-agent instances or mocks; ability to inject command-link loss, heartbeat loss, message delay, telemetry staleness, navigation anomalies, and drone failure conditions.

**Field-test prerequisites:** open field; conservative launch plan; clear abort rules; test lead assigned; operator and safety observer assigned; known safe fallback policy confirmed for each drone before launch.

---

## Required Instrumentation

The system must expose the following to make resilience tests verifiable rather than guesswork:

- Heartbeat timestamps per drone
- Explicit STALE and UNKNOWN state transitions
- Mission version reporting per drone
- Sector ownership and status reporting
- Navigation-confidence state reporting
- Command-link and telemetry-link health per drone
- Local buffering metrics
- Synchronization and reconciliation event logs
- Clear event timestamps across mission node and drone logs

---

## Test Scenarios

---

### R1 â€" Command Link Loss During Mission

**Purpose:** validate that a drone can continue safe mission execution without continuous command connectivity.

**Setup:** 1 drone; active sector mission preloaded successfully; normal telemetry and command link established.

**Fault injection:** interrupt command and control path while mission is active.

**Expected behavior:**

- Drone detects command-link loss according to timeout policy
- Drone executes configured lost-link policy (continue mission, hold, or RTH as configured)
- Mission node marks command path degraded or lost
- Operator UI clearly reflects link-loss state

**Pass criteria:**

- No unsafe behavior
- Observed behavior matches configured lost-link policy
- Command-link loss is logged with timestamp
- Telemetry freshness and link state shown honestly in UI
- Drone remains within safety limits throughout

**Primary level:** Integration and Sim; confirm in Field.

---

### R2 â€" Telemetry Loss With Mission Continuation

**Purpose:** validate that loss of telemetry visibility does not automatically imply unsafe drone behavior, and that the operator view distinguishes the difference.

**Setup:** 1 drone; active mission; normal command and telemetry paths initially healthy.

**Fault injection:** interrupt telemetry path while allowing drone mission execution to continue.

**Expected behavior:**

- Drone continues local mission if autonomy policy allows
- Mission node marks telemetry STALE after 5-second threshold
- UI shows degraded or unknown visibility state
- System does not silently present old telemetry as current

**Pass criteria:**

- Stale telemetry is clearly marked in the UI
- Operator can distinguish "drone may still be running" from "current state confirmed"
- No false current state shown after the STALE threshold
- Transition to UNKNOWN occurs if telemetry gap exceeds 30 seconds

**Primary level:** Integration and Sim; confirm in Field.

---

### R3 â€" Stale Telemetry Injection

**Purpose:** validate stale-data handling when old telemetry continues to arrive or is replayed late.

**Setup:** mission node running; test drone or telemetry simulator.

**Fault injection:** inject delayed or stale heartbeat and position updates after more recent state exists.

**Expected behavior:**

- System rejects or marks stale updates appropriately
- Event timeline remains coherent
- Current state does not roll back due to older telemetry arriving late

**Pass criteria:**

- Stale message identified or ignored appropriately
- UI and mission state do not regress to older information
- Stale-data handling is observable in logs

**Primary level:** Unit and Integration.

---

### R4 â€" Partial Swarm Partition

**Purpose:** validate system behavior when one drone becomes isolated from the mission node while others remain connected.

**Setup:** 2 or 3 drones; active sector mission; each drone assigned a distinct sector.

**Fault injection:** cut link to one drone only.

**Expected behavior:**

- Isolated drone follows local lost-link and autonomy policy
- Mission node marks that drone degraded or disconnected
- Other drones continue normal operation
- Isolated drone's sector status becomes uncertain or incomplete according to policy
- Mission node does not assume successful completion of the lost drone's sector

**Pass criteria:**

- No unsafe behavior in connected drones
- Isolated drone behavior matches configured policy
- Mission map clearly shows incomplete or unknown sector state for the isolated drone's sector
- Operator can identify which drone is partitioned

**Primary level:** Sim; confirm in Field.

---

### R5 â€" Drone Loss or Removal Mid-Mission

**Purpose:** validate mission accounting and recovery when a drone becomes unavailable during sector execution.

**Setup:** 2 or 3 drones; active mission with assigned sectors.

**Fault injection:** remove one drone from mission in a controlled way â€" for example, forced RTH, forced LAND, simulated fault state, or full link disappearance with no return.

**Expected behavior:**

- Mission node marks drone unavailable
- Active sector becomes incomplete or unknown
- Reassignment does not happen chaotically
- Remaining drones continue safely
- Recovery or reassignment only occurs per defined policy, not automatically

**Pass criteria:**

- No sector ownership ambiguity
- Failed drone state clearly visible to operator
- Remaining mission state stays understandable
- Logs show when the sector became incomplete and what triggered it

**Primary level:** Sim; confirm in Field.

---

### R6 â€" Mission Version Mismatch

**Purpose:** validate that mission-version drift is detectable and does not silently corrupt swarm behavior.

**Setup:** 2 drones or simulated equivalents; mission node and drones capable of reporting mission version.

**Fault injection:** one drone executes mission version A while the mission node and other drone use mission version B.

**Expected behavior:**

- Mission node detects version mismatch
- UI and logs surface mismatch clearly
- No silent assumption that all drones share the same active mission
- Risky reassignment or coordination actions are limited until version is reconciled

**Pass criteria:**

- Mismatch detected automatically
- Visible warning or degraded state produced
- Audit log includes mission-version mismatch event with drone ID and version details

**Primary level:** Integration and Sim.

---

### R7 â€" Sector Reassignment After Degradation

**Purpose:** validate that sector reassignment under degraded conditions remains explicit and controlled.

**Setup:** 2 or 3 drones; one sector incomplete due to drone loss or disconnect.

**Fault injection:** trigger incomplete sector state; attempt reassignment according to defined policy.

**Expected behavior:**

- Mission node records previous owner, new owner, and assignment time
- Reassignment does not create dual ownership
- Reassignment is visible in UI and logs
- Reassignment happens only under allowed conditions (sending drone confirmed RTH or completion â€" not optimistically)

**Pass criteria:**

- No duplicate sector ownership at any point
- Reassignment is traceable in logs
- Recovering drone does not silently reclaim work that was reassigned

**Primary level:** Integration and Sim.

---

### R8 â€" Navigation Confidence Degradation

**Purpose:** validate drone behavior when navigation trust falls below acceptable threshold.

**Setup:** 1 drone or simulator; active mission; navigation-confidence tracking enabled.

**Fault injection:** inject degraded GNSS quality, implausible jump, or inconsistent motion data.

**Expected behavior:**

- Drone reduces navigation confidence state
- Degraded-navigation event logged
- Drone enters configured safe degraded behavior (hold, RTH, or reduced precision as configured)
- Precision or revisit actions avoided if policy requires

**Pass criteria:**

- Navigation-confidence state change is observable
- Degraded behavior matches configured policy
- Mission node and UI surface the condition
- Drone does not blindly continue precision behavior under low-confidence navigation

**Primary level:** Unit; confirm in Sim and Field.

---

### R9 â€" Geofence Protection Under Comms Loss

**Purpose:** validate that geofence enforcement remains local and independent of live communications.

**Setup:** 1 drone; active mission near geofence edge in simulation or safe controlled conditions.

**Fault injection:** remove command connectivity; continue mission conditions that test geofence handling.

**Expected behavior:**

- Drone enforces local geofence without depending on mission-node connectivity
- No mission-node instruction required for geofence compliance
- Event generated if geofence margin is threatened or reached

**Pass criteria:**

- Local geofence behavior remains active during comms loss
- Logs show geofence-related enforcement or warning as expected

**Primary level:** Sim; confirm in Field.

---

### R10 â€" Local Data Buffering During Link Loss

**Purpose:** validate that important data is preserved locally when connectivity is interrupted.

**Setup:** 1 drone; active mission with image capture and logging enabled.

**Fault injection:** interrupt data and telemetry path; continue mission long enough to produce local logs and images.

**Expected behavior:**

- Logs, image metadata, and other required artifacts remain stored locally
- No catastrophic loss of mission evidence due to temporary outage
- Synchronization occurs after connectivity is restored

**Pass criteria:**

- Expected local artifacts are present after the outage
- Data synchronization after reconnection succeeds without corruption
- Timestamps and identifiers remain coherent across local and mission-node records

**Primary level:** Integration and Sim.

---

### R11 â€" Delayed Synchronization and Reconciliation

**Purpose:** validate mission-node reconciliation when buffered events and telemetry arrive after a disruption.

**Setup:** 1 or more drones; local buffering enabled; delayed delivery of stored telemetry, events, and logs.

**Fault injection:** interrupt link; allow local data accumulation; restore connectivity and synchronize buffered data.

**Expected behavior:**

- Mission node incorporates backlog without corrupting current state
- Event timeline remains coherent after reconciliation
- Sector accounting updates correctly
- Old buffered data does not overwrite newer authoritative state

**Pass criteria:**

- Reconciliation completes successfully
- No state regression caused by delayed data
- Audit trail shows synchronization event

**Primary level:** Integration and Sim.

---

### R12 â€" Healthy Drone / Unhealthy Visibility

**Purpose:** validate the operator experience when the drone is functioning correctly but visibility is degraded.

**Setup:** 1 drone; active mission; command and autonomy continues but telemetry visibility is degraded.

**Fault injection:** reduce or remove telemetry while drone continues normal execution.

**Expected behavior:**

- Operator UI shows degraded visibility state
- System avoids reporting "mission healthy" based solely on old data
- If mission completes locally, completion reconciliation happens after reconnect

**Pass criteria:**

- Operator is not misled into thinking the drone is fully visible
- System clearly distinguishes platform continuation from control-plane visibility
- No HEALTHY current state shown after the STALE threshold passes

**Primary level:** Sim; confirm in Field.

---

### R13 â€" Unhealthy Drone / Stale "Healthy" View

**Purpose:** validate that stale last-known-good reports do not mask a real problem.

**Setup:** 1 drone or simulator; mission node receiving normal telemetry.

**Fault injection:** stop fresh telemetry; inject stale "healthy" status records.

**Expected behavior:**

- Stale status is not treated as fresh health
- UI transitions to STALE and then UNKNOWN
- Last-heard timestamp is visible and distinct from current health status

**Pass criteria:**

- No false HEALTHY current state shown after the threshold
- Time freshness indicators remain correct regardless of stale payload values
- UNKNOWN state displayed after 30-second threshold

**Primary level:** Unit and Integration.

---

### R14 â€" Mission Node Restart During Mission

**Purpose:** validate resilience when the mission node itself restarts or is temporarily unavailable.

**Setup:** 1 or more drones; active mission; local mission autonomy enabled.

**Fault injection:** restart the mission node service or process during an active mission.

**Expected behavior:**

- Drones continue local policy-driven execution during the restart
- Mission node recovers and resumes session handling where possible
- Operator sees mission-node interruption explicitly
- Post-restart state reconciliation occurs

**Pass criteria:**

- Drones remain safe throughout the restart
- Mission node restart does not force unsafe drone behavior
- Recovered mission node can identify current drone states or unknowns honestly rather than assuming continuity

**Primary level:** Integration and Sim.

---

### R15 â€" Multi-Link Preference and Fallback Behavior

**Purpose:** validate message-plane behavior when one link degrades and another remains available.

**Setup:** mission node with multiple link classes enabled; drone with primary and secondary paths configured.

**Fault injection:** degrade or remove primary data or telemetry path while keeping alternate path available.

**Expected behavior:**

- High-priority messages stay on the preferred control-safe path
- Bulk data does not crowd out command and heartbeat handling
- Fallback behavior follows documented routing policy

**Pass criteria:**

- Routing policy behaves as documented in [Communications Architecture](../architecture/comms-architecture.md)
- Critical traffic retains priority under degraded conditions
- Logs show link-health state and routing decisions

**Primary level:** Integration and Sim.

---

### R16 â€" Detection Workflow Under Degraded Connectivity

**Purpose:** validate that image capture and candidate-detection evidence survive degraded connectivity.

**Setup:** 1 drone; image capture active; simulated or simple detection workflow active.

**Fault injection:** interrupt data transport during mission.

**Expected behavior:**

- Image capture continues locally without interruption
- Image metadata remains coherent
- Detection artifacts can be synchronized later
- Operator does not confuse missing immediate images with "no detections"

**Pass criteria:**

- Local evidence preserved through the outage
- Delayed sync succeeds without data loss or corruption
- Event and log trail is understandable and ties images to correct mission and position context

**Primary level:** Integration and Sim.

---

### R17 â€" Combined Degradation (Later-Phase Test)

**Purpose:** validate system composure under a realistic mixed degradation scenario.

**Setup:** 2 or 3 drones; active mission.

**Fault injection:** mix a small number of controlled degradations simultaneously â€" for example: one drone loses telemetry; another experiences navigation-confidence drop; mission node backhaul drops but local control remains.

**Expected behavior:**

- Safety policies still hold across all drones
- Operator view clearly distinguishes each degraded mode
- Mission state remains understandable even if incomplete

**Pass criteria:**

- No unsafe behavior in any drone
- No deceptive UI state â€" each degradation mode is visible distinctly
- Mission accounting remains coherent throughout
- Logs are sufficient to reconstruct the complete event sequence post-hoc

**Primary level:** Sim; defer to field only after Sim passes.

Do not run R17 until R1 through R14 pass individually.

---

## Test Matrix

| ID  | Scenario                             | Primary Goal             | Level                     |
| --- | ------------------------------------ | ------------------------ | ------------------------- |
| R1  | Command link loss                    | Local autonomy policy    | Integration / Sim / Field |
| R2  | Telemetry loss                       | Stale/unknown visibility | Integration / Sim / Field |
| R3  | Stale telemetry injection            | Freshness handling       | Unit / Integration        |
| R4  | Partial swarm partition              | Isolated-drone handling  | Sim / Field               |
| R5  | Drone loss mid-mission               | Mission accounting       | Sim / Field               |
| R6  | Mission version mismatch             | Drift detection          | Integration / Sim         |
| R7  | Sector reassignment                  | Controlled recovery      | Integration / Sim         |
| R8  | Navigation confidence degradation    | Degraded-nav behavior    | Unit / Sim / Field        |
| R9  | Geofence under comms loss            | Local safety authority   | Sim / Field               |
| R10 | Local buffering                      | Evidence preservation    | Integration / Sim         |
| R11 | Delayed sync / reconciliation        | Backlog handling         | Integration / Sim         |
| R12 | Healthy drone / bad visibility       | Honest operator view     | Sim / Field               |
| R13 | Unhealthy drone / stale healthy view | Freshness model          | Unit / Integration        |
| R14 | Mission node restart                 | Central-node recovery    | Integration / Sim         |
| R15 | Multi-link fallback                  | Routing policy           | Integration / Sim         |
| R16 | Detection under degraded data link   | Evidence continuity      | Integration / Sim         |
| R17 | Combined degradation                 | Overall composure        | Sim / Later field         |

---

## Progression Guidance

**Start with:** R1 (command link loss); R2 (telemetry loss); R3 (stale telemetry); R8 (navigation confidence); R10 (local buffering).

**Then:** R4 (partial partition); R5 (drone loss); R6 (mission version mismatch); R7 (sector reassignment); R11 (delayed synchronization); R14 (mission node restart).

**Later:** R15 (multi-link fallback); R16 (detection under degraded link); R17 (combined degradation).

This ordering keeps the learning curve sane and ensures compound failures are not diagnosed on top of unverified baseline behaviors.

---

## Pass/Fail Record Template

Use this structure after each resilience test run.

```
Test ID:
Date:
Environment:
Drone count:
Mission ID:
Software version:
Config profile:

Planned fault injection:
  what was degraded or interrupted?

Expected behavior:
  what should the system have done?

Observed behavior:
  what actually happened?

Result: PASS / FAIL / PARTIAL

Safety outcome:    safe / unsafe / intervention required
Observability:     clear / partially clear / misleading
Recovery outcome:  recovered / partially recovered / not recovered

Evidence:
  logs:
  screenshots:
  traces:
  event timeline:
  artifacts synchronized:

Notes / follow-up:
  issue IDs:
  next action:
```

---

## Multi-Drone Field Readiness Acceptance

The system is not resilience-ready for multi-drone field work until it demonstrates:

- Safe local behavior under command-link loss (R1)
- Honest STALE and UNKNOWN telemetry handling (R2, R3, R13)
- Explicit sector incompleteness under drone loss (R5)
- Navigation-confidence degradation response (R8)
- Local evidence preservation under data-link loss (R10)
- Successful mission-state reconciliation after restoration (R11)

If any of these are weak, the swarm may look fine in ideal conditions while remaining fragile in the real world.
