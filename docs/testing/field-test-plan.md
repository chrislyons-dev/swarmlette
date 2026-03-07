[â† Docs](../README.md)

# Field Test Plan

The goal of field testing is to make outdoor flight safe, repeatable, observable, and useful for learning â€" not to demonstrate capability once and move on. Every test should have explicit pass/fail criteria. "It kind of seemed fine" is not a result.

Early field tests focus on single-drone stability first, then 2-drone sector coverage, then 3-drone coordination, then failure handling, then imagery collection for later detection work. Each level must be stable before the next is attempted.

Read this alongside [Resilience Test Plan](./resilience-test-plan.md), [Lost-Link Handling](../behavioral/lost-link.md), and [Kill Switch Escalation](../behavioral/kill-switch.md).

---

## Test Principles

1. **One new variable at a time.** Do not test multi-drone coordination and detection logic and new radios and new altitude policies simultaneously.
2. **Pass/fail beats vibes.** Every test has explicit success criteria before the test runs.
3. **Abort early, learn fast.** If the system behaves unexpectedly, stop and inspect rather than push through.
4. **Log everything.** A test without logs is mostly a story.
5. **Make safety boring.** Good field tests feel controlled, not dramatic.

---

## Test Site Requirements

Use an open outdoor area with clear line of sight, low pedestrian traffic, minimal trees and power lines, enough room for takeoff and landing recovery, and confirmed permission to fly.

**Avoid for early tests:** crowded parks, areas near roads, heavy tree cover, sites with strong RF noise, locations with uncertain legal access, areas with animals or bystanders nearby.

---

## Roles

Every field test assigns these roles explicitly. One person may cover multiple roles in small tests, but **Test Lead** and **Flight Operator** should remain mentally distinct.

**Test Lead** â€" decides whether the test proceeds; calls abort; confirms success and failure criteria; ensures logs are captured.

**Flight Operator** â€" handles arming, takeoff, and landing actions; provides manual intervention if required; monitors vehicle behavior.

**Observer / Safety Spotter** â€" watches airspace and surroundings; tracks drone spacing visually; calls out hazards; helps verify mission behavior.

**Logger** â€" records test start and end times; documents issues; notes environmental conditions; confirms artifacts were saved.

---

## Pre-Test Checklist

**Site:**

- [ ] Flight area visually inspected
- [ ] Weather acceptable
- [ ] Launch and landing area clear
- [ ] Emergency landing zones identified
- [ ] Bystanders clear of test area

**Hardware:**

- [ ] Batteries charged
- [ ] Props secure and inspected
- [ ] Frame inspected
- [ ] GNSS working
- [ ] Radios working
- [ ] Camera functioning (if enabled)
- [ ] Storage available for logs and imagery

**Software:**

- [ ] Correct mission loaded
- [ ] Correct sector assignments loaded
- [ ] Geofence verified
- [ ] Altitude limits verified
- [ ] Lost-link policy verified for this mission
- [ ] Kill switch behavior confirmed (FORCE_RTH, FORCE_LAND, DISARM)
- [ ] Heartbeat visible at mission node
- [ ] Operator UI working

**Team:**

- [ ] Roles assigned
- [ ] Abort phrase agreed
- [ ] Manual override procedure reviewed
- [ ] Expected mission flow reviewed
- [ ] Pass/fail criteria reviewed

---

## Abort Conditions

Any of the following should trigger an immediate abort or hold:

- Unexpected drift
- GNSS instability
- Telemetry loss beyond threshold
- Wrong-sector behavior
- Unsafe spacing between drones
- Battery anomaly
- Geofence violation or near-violation
- Operator uncertainty about vehicle state
- Unexpected people or animals entering the area

> If the team is guessing, stop the test.

---

## Test Data to Capture

Every test records:

- Test ID (format: `TEST-YYYYMMDD-##`, e.g. `TEST-20260306-01`)
- Date, time, and site name
- Weather conditions
- Drone count and identity
- Software and protocol version
- Mission ID and sector plan used
- Battery start and end per drone
- Logs from mission node and each drone
- Imagery metadata if capture was enabled
- Pass/fail result and anomaly notes

---

## Phase 1 â€" Single Drone

### Test 1: Takeoff / Hold / Land

**Purpose:** validate the minimum safe flight loop before any mission pattern is attempted.

**Setup:** 1 drone; simple takeoff to safe altitude; hold; land.

**Pass criteria:** arms successfully; takeoff clean; holds position within acceptable tolerance; lands safely; telemetry visible throughout; no state mismatch between UI and drone.

**Failure examples:** unstable hover; UI showing wrong state; telemetry gaps during hold; unsafe landing behavior.

---

### Test 2: Patterned Sector Flight

**Purpose:** validate waypoint mission execution end-to-end.

**Setup:** 1 drone; 1 sector; lawnmower pattern; imagery optional.

**Pass criteria:** mission uploaded and acknowledged; drone enters MISSION_RUNNING correctly; path follows assigned waypoints; sector completes without manual intervention; mission complete event received; logs captured.

**Suggested metrics:** waypoint completion count; mission duration; max path deviation if available; heartbeat continuity throughout.

---

### Test 3: Lost-Link Behavior

**Purpose:** validate the configured lost-link policy under real radio conditions.

**Setup:** 1 drone; simple mission active; controlled link interruption if safe to do so.

**Pass criteria:** drone follows configured lost-link behavior; event and reason code recorded; operator can understand exactly what happened; drone recovers safely or returns home safely.

**Note:** run only after basic single-drone mission stability is confirmed in Test 2.

---

## Phase 2 â€" Two Drones

### Test 4: Static Sector Coverage

**Purpose:** validate early swarm coordination â€" two drones, two sectors.

**Setup:** 2 drones; 2 sectors; optional altitude band separation; controlled launch sequence.

**Pass criteria:** both drones acknowledge mission; both launch in sequence; each remains in assigned sector; no unsafe proximity events; both complete sectors; mission node tracks both correctly.

**Suggested metrics:** sector completion percent; launch timing difference; minimum spacing observed; telemetry continuity per drone.

---

### Test 5: Failure Recovery

**Purpose:** validate incomplete-sector handling when one drone exits the mission.

**Setup:** 2 drones; 2 sectors; one drone intentionally held, returned, or removed in a controlled way.

**Pass criteria:** failed drone state clearly reported; incomplete sector clearly marked; surviving drone finishes current work; reassignment occurs only per intended policy; operator UI shows correct sector ownership.

**Failure examples:** silent sector loss; ambiguous sector ownership; immediate chaotic replanning; unclear operator view.

---

## Phase 3 â€" Three Drones

### Test 6: Static Sector Coverage

**Purpose:** validate stable 3-drone coordination under normal conditions.

**Setup:** 3 drones; 3 sectors; launch in sequence; altitude bands recommended for early runs.

**Pass criteria:** all 3 drones remain in expected state flow; no cross-sector confusion; no unsafe proximity; all sectors complete or explicitly marked incomplete; event timeline is understandable.

---

### Test 7: Recovery Drill

**Purpose:** validate recovery logic under full swarm conditions.

**Setup:** 3 drones; 3 sectors; one drone taken out of mission in a controlled way.

**Pass criteria:** system clearly detects failure; remaining mission coverage remains understandable; reassignment is explicit and logged; no duplicate sector ownership; mission ends in a known state.

---

## Phase 4 â€" Imagery Collection

### Test 8: Geo-Tagged Image Capture Validation

**Purpose:** validate that imagery aligns with mission data before detection work begins.

**Setup:** 1 or 2 drones; sector mission active; image capture enabled at known interval.

**Pass criteria:** images saved; metadata includes timestamp, drone ID, position, and altitude; image IDs align with mission logs; no major metadata gaps.

**Useful checks:** compare image positions to breadcrumb trail; confirm heading and altitude are plausible; confirm capture interval matches expectation.

---

### Test 9: Repeatable Data Collection Run

**Purpose:** produce a clean, repeatable dataset for later detection evaluation.

**Setup:** stable patterned mission; known test field; repeated passes where possible.

**Pass criteria:** repeatable coverage; usable image quality; complete metadata; enough variation in angle, altitude, and lighting to be useful.

---

### Test 10: Offline Candidate Review Workflow

**Purpose:** validate the human review workflow before any live detection integration. Run only after imagery collection is stable.

**Setup:** run a normal imagery collection mission; review frames after mission; manually place candidate markers on map.

**Pass criteria:** candidate review flow is usable; map location workflow is clear; revisit points can be defined cleanly; no confusion about which drone captured which image.

This is the bridge step before real-time detection. If the human workflow is unclear, live detection will add noise faster than value.

---

## Metrics

**Flight metrics:** launch success rate; mission completion rate; RTH success rate; mean mission duration; heartbeat continuity; number of operator interventions.

**Coordination metrics:** sector completion rate; sector overlap incidents; wrong-sector events; minimum spacing incidents; reassignment success rate.

**Data quality metrics:** image count per mission; percent of images with complete metadata; metadata and mission log alignment; blur or unusable image rate.

**Safety metrics:** abort count; geofence warnings; low-battery events; lost-link events; kill switch activations by tier; fault events by type.

---

## Pass/Fail Record Template

```
Test ID:
Date:
Site:
Team:
Mission ID:
Drone count:

Planned objective:
  what was this test supposed to prove?

Result: PASS / FAIL / PARTIAL

What happened:
  short plain-language summary

Evidence:
  log files saved:
  screenshots saved:
  imagery saved:
  event timeline reviewed:

Issues found:

Next action:
  rerun unchanged
  rerun with one modification
  stop and fix before retry
```

---

## Progression Rules

Do not move to the next level until the current level is boring.

1. Single drone hover and hold (Test 1)
2. Single drone waypoint mission (Test 2)
3. Single drone lost-link behavior (Test 3)
4. Two-drone static sectors (Test 4)
5. Two-drone failure drill (Test 5)
6. Three-drone static sectors (Test 6)
7. Three-drone failure drill (Test 7)
8. Imagery collection validation (Test 8)
9. Repeatable dataset collection (Test 9)
10. Offline detection workflow (Test 10)

> Two clean runs in a row beats one exciting run.

---

## Minimum Acceptance Before Detection Work

Before adding live detection, the system should demonstrate:

- Stable 2â€"3 drone sector coverage
- Understandable operator view under normal and degraded conditions
- Clear fault reporting with explicit sector incompleteness
- Reliable mission logs
- Reliable geo-tagged imagery
- Repeatable field execution

---

## Artifacts Per Field Day

Archive at the end of each field day:

```
field-tests/
  YYYY-MM-DD/
    TEST-YYYYMMDD-01/
    TEST-YYYYMMDD-02/
    issues.md
    summary.md
```

Contents per test: test notes; mission definitions; mission node logs; per-drone logs; screenshots; imagery metadata; issue list; next-test plan.
