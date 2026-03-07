[â† Docs](../README.md)

# MVP Specification

Swarmlette is a small autonomous drone swarm capable of coordinated patterned flight over a defined search area. The initial target is 2â€"3 drones performing sector-based coverage of an open field. Later phases introduce image capture and AI-based detection for locating animals or objects of interest.

Early focus is **reliable flight coordination and observability**, not AI autonomy. The system must demonstrate that it can coordinate drones safely, explain what it did, and recover gracefully from drone loss before any detection capability is layered on top.

Read this alongside [Build Plan](./build-plan.md), [Field Test Plan](../testing/field-test-plan.md), and the [architecture docs](../README.md).

---

## Goals

**Primary:**

1. Coordinate 2â€"3 drones flying a patterned search over a defined polygon
2. Divide the search area into non-overlapping sectors assigned one per drone
3. Ensure safe, predictable flight with minimal operator intervention
4. Maintain robust telemetry and observability â€" the operator always knows what state the system is in
5. Gracefully handle loss of one drone mid-mission without aborting the whole mission

**Secondary:**

1. Capture geo-tagged imagery during missions
2. Build a dataset for object detection evaluation
3. Introduce AI candidate detection as a passive layer that does not affect flight safety

---

## Non-Goals (First Build)

The MVP explicitly does not include:

- Fully decentralized swarm control
- Peer-to-peer mesh networking between drones
- AI-driven flight control
- Dynamic task auctions or emergent coordination
- Autonomous decision-making about search targets
- Military-grade RF resilience or anti-jamming

These are deferred â€" not because they are unimportant, but because they add complexity before the core mission loop is proven.

---

## System Capabilities by Phase

### Phase 1A â€" Single Drone

A single drone accepts a sector mission from the mission node, executes a lawnmower waypoint pattern, and reports telemetry throughout. The operator UI shows live position, battery, and mission progress. Lost-link behavior fires correctly when comms drop. The drone returns home safely.

Success: the operator can watch the mission, understand what happened, and explain the outcome from logs.

---

### Phase 1B â€" Two-Drone Swarm

Two drones execute distinct sectors simultaneously. Each drone acknowledges its mission before launch. The mission node tracks both. If one drone loses link or aborts, the other continues its own sector. The operator can see which sectors are complete, active, or incomplete.

Success: two drones, two sectors, no sector ownership confusion, clean post-mission accounting.

---

### Phase 1C â€" Three-Drone Swarm

Three drones execute three sectors. Altitude band separation reduces proximity risk. Failure of one drone mid-mission is handled without disrupting the remaining two. The operator UI remains readable.

Success: stable 3-drone coordination with understandable mission state at all times.

---

### Phase 1D â€" Failure Recovery

Deliberate drone removal during an active mission confirms: incomplete sectors are marked explicitly, reassignment is conservative and deterministic, the operator has a clear picture of what was and was not covered. Post-mission coverage reports reflect confirmed flight, not planned flight.

Success: drone loss during a mission leaves the system in a known, explainable state.

---

### Phase 2 â€" Dataset Collection

Geo-tagged imagery is captured per drone with metadata (timestamp, GPS position, altitude, drone ID, heading). Image capture continues during comms outages and syncs after reconnect. Imagery aligns with mission logs and can be reviewed per sector and per drone.

Success: a clean, repeatable imagery dataset ready for detection experiments.

---

### Phase 3 â€" Detection Integration

A detection model processes imagery and surfaces candidate locations on the operator map. The operator can command a drone revisit for a candidate. Detection results are traceable â€" each candidate links back to the image, drone, mission, and position confidence at capture time.

AI does not control flight in this phase. Detection is a passive overlay; the operator decides what to do with results.

Success: candidate detections appear on the map without affecting flight safety or mission reliability.

---

## Mission Workflow

**Mission definition:** the operator provides a search polygon, flight altitude, lane spacing, speed, and drone count.

**Sector generation:** the mission planner generates a lawnmower coverage pattern, splits the polygon into N sectors, and assigns one sector per drone.

**Launch:** drones take off in sequence. Optional altitude band separation (e.g., 25 m / 30 m / 35 m) reduces proximity risk for early flights.

**Execution:** each drone flies its waypoint pattern and captures imagery. The mission node does not micromanage flight â€" it observes and coordinates, not steers.

**Completion:** sector completion acks flow back to the mission node. Coverage confidence is tracked per sector (Confirmed / In Progress / Uncertain / Unflown). The operator sees a coverage map that reflects confirmed flight, not just planned sectors.

---

## Operator Interface â€" Minimum Features

- Map with live drone positions and breadcrumb trails
- Sector overlay with coverage confidence per sector
- Battery levels per drone
- Mission progress and state per drone (MISSION_RUNNING / HOLD / RETURN_HOME / STALE / UNKNOWN)
- Event log with timestamps
- HOLD / FORCE_RTH / FORCE_LAND commands
- DISARM with double confirmation (see [Kill Switch Escalation](../behavioral/kill-switch.md))

---

## Image Metadata â€" Minimum Fields

```yaml
timestamp: <ISO-8601>
drone_id: gnat-a
mission_id: mission-123
lat: 51.5074
lon: -0.1278
alt_m: 30.0
heading_deg: 180
nav_confidence: HIGH | DEGRADED | LOW
```

Images captured with degraded navigation confidence are flagged â€" their geotags are uncertain and should not be treated as authoritative without review.

---

## MVP Success Criteria

- 2â€"3 drones complete sector coverage without collisions
- Drone loss does not abort the remaining mission
- Telemetry is reliable â€" stale and unknown states are shown honestly, not hidden
- The operator can explain what happened from the mission node logs
- Geo-tagged imagery is collected and aligns with mission records
- The system behaves safely when comms are interrupted

---

## Future Extensions

Deferred until the core mission loop is stable and field-proven:

- Mesh networking and peer-to-peer deconfliction
- Onboard AI inference
- Thermal sensors
- Cooperative search and dynamic task allocation
- Satellite backhaul per drone
- Higher-scale swarms (>3 drones)
