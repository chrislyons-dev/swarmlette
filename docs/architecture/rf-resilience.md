[â† Docs](../README.md)

# RF Resilience

The swarm cannot safely assume that communications and navigation inputs are always available, clean, or truthful. This document covers the failure categories that follow from that, the swarm-specific failure modes that are easy to miss, and what this project should prioritize versus defer.

For link health monitoring and message routing under degraded conditions see [Communications Architecture](./comms-architecture.md). For the lost-link behavioral sequence see [Lost-Link Handling](../behavioral/lost-link.md).

---

## Why swarms are more exposed than single drones

A single drone failure is usually visible and obvious. A swarm can degrade in ways that are not obvious at first:

- one drone silently loses its command link while others continue normally
- one drone has degraded GNSS but reports normal battery and state
- one drone continues executing mission version A while the others received version B
- the operator sees clean telemetry on two drones and assumes full coverage â€" the third went STALE mid-sector

Each of these is individually manageable. The problem is that RF trouble can trigger several simultaneously, and the resulting system-level state is harder to reason about than any individual drone fault. That makes contested RF partly a comms problem, partly a navigation problem, and partly an observability and architecture problem.

---

## Problem categories

### 1. Command and control loss

Commands may arrive late, out of order, or not at all. A swarm that requires continuous fine-grained steering from the mission node will break badly when RF is unreliable.

**Design response:** the mission node sends intent and constraints (preloaded mission + sector assignment), not joystick-style control. Each drone must be able to execute its assigned mission and enforce safety limits without live comms. Safety-critical local policies must not depend on receiving a message.

### 2. Telemetry degradation

Telemetry may become delayed, stale, partial, or misleading â€" particularly when one link appears alive but is dropping frames. The operator may believe the swarm is doing something it is not.

**Design response:** track heartbeat freshness per drone. Mark stale telemetry explicitly with STALE and UNKNOWN states. Distinguish "healthy drone" from "healthy last report" â€" these are not the same thing. The UI must never present a stale position as current. See [Telemetry Flow](../behavioral/telemetry-flow.md) for thresholds (5 s â†' STALE, 30 s â†' UNKNOWN).

### 3. Data-link degradation

Wi-Fi, cellular backhaul, and image transfer paths degrade before or independently of the command radio. Imagery may not arrive in time, remote review may fail, detection results may sync late.

**Design response:** separate control, telemetry, and bulk data planes. Command and telemetry always take priority. A data outage must not affect flight safety or operator understanding of drone state.

### 4. Navigation trust degradation

GNSS can be weak, jammed, spoofed, or subject to multipath reflection. A drone can be misled without ever losing encrypted communications â€" it will fly confidently toward wrong coordinates.

**Design response:** treat navigation confidence as an explicit, first-class state â€" not a hidden sensor detail. Each drone should:

- monitor GNSS quality indicators (fix type, satellite count, HDOP)
- cross-check position against IMU and barometer where practical
- detect implausible jumps or motion that contradicts inertial state
- shift into degraded behavior (hold position, reduce waypoint confidence) when navigation confidence falls below threshold
- surface navigation-confidence state in telemetry so the mission node and operator can see it

Geo-tagged detections are only as accurate as the navigation at the moment of capture. If GNSS confidence was low, the geotag is uncertain â€" the system should record this rather than silently trusting the coordinates.

### Spoof-safe RTH policy

Blind RTH can be unsafe under spoofing. If GNSS is untrusted, "home" may itself be attacker-influenced.

Required response model:

1. **Degraded nav detected**
   - freeze mission progression
   - reject in-flight home updates by default
   - surface `NAV_DEGRADED` to operator immediately
2. **Suspected spoofing**
   - prefer HOLD while confidence recovers
   - continue only under explicit policy
3. **Confirmed spoofing or persistent low confidence**
   - execute controlled LAND unless alternate trusted navigation exists
   - allow bounded RTH only when alternate navigation trust and corridor validation pass

This keeps safety behavior aligned with trust quality instead of assuming every RTH target is valid.

### 5. Operator situational awareness degradation

In degraded RF, the operator may no longer know which drones are connected, which are on current mission state, which sectors are actually covered, or which data is fresh. Operator confusion can become a larger risk than the original RF problem.

**Design response:** the UI and logs must clearly distinguish:

| State                     | Meaning                                                           |
| ------------------------- | ----------------------------------------------------------------- |
| Connected                 | Heartbeat within threshold; telemetry current                     |
| Stale                     | No heartbeat for 5â€"30 s; last known values shown with indicator |
| Unknown                   | No heartbeat > 30 s or never connected; position removed from map |
| Autonomous continuation   | Drone is executing mission without link; local policy active      |
| Local failsafe active     | Lost-link RTH or battery RTH in progress                          |
| Navigation confidence low | GNSS trust below threshold; position and coverage uncertain       |

Always prefer honest uncertainty over false certainty.

---

## Swarm-specific failure modes

These failure modes can occur in a swarm even when every individual drone is behaving correctly by its own local rules.

### Split-brain mission state

One drone is executing mission version A. The mission node and the other drones are on mission version B (updated sector boundaries, changed altitude, reassigned sector). This happens when a mission update reaches some drones and not others during degraded comms.

Consequences: wrong coverage, duplicate coverage, missed areas, operator map that doesn't reflect actual flight.

Mitigations: versioned mission IDs in every message; `MissionAck` required before execution; active mission version visible per drone in the UI; mission node records which version each drone last acknowledged.

### Sector ownership ambiguity

A reassignment command is sent during degraded comms. Either two drones think they own the same sector, or no drone thinks it does. Both produce hard-to-explain mission outcomes.

Mitigation: keep reassignment rules simple. The mission node is the single source of truth for sector assignment. Reassignment only happens when the sending drone has confirmed RTH or completion â€" not optimistically. Under degraded comms, defer reassignment rather than risk ambiguity.

### Healthy drone / unhealthy visibility

The drone is flying safely and executing its sector correctly. The mission node cannot see it well. The operator may issue an unnecessary abort, make wrong reassignment decisions, or lose confidence in the system when there is nothing wrong with the drone.

Mitigation: treat missing telemetry as "visibility degraded," not automatically "drone failed." The link-health table and the STALE/UNKNOWN state chain give the operator the right vocabulary to distinguish these cases. Confirm drone health via the `MissionAck` and `CommandAck` flow rather than relying solely on telemetry stream continuity.

### Unhealthy drone / falsely healthy visibility

A stale last-known-good report makes the operator think the drone is fine. The drone may have faulted, lost navigation, or diverged from its sector.

Mitigation: heartbeat freshness is the primary liveness signal, not telemetry values. A stale heartbeat must trigger STALE state immediately, regardless of how recent the last position report was. "Last heard" and "state at that time" must be recorded and displayed separately.

### Safe local behavior / mission-level incoherence

Each drone individually behaves safely â€" no collisions, no geofence violations, clean landings. But the search mission as a whole no longer makes sense: sectors overlap, were abandoned mid-run, or were never flown. The operator may see all drones land and assume the mission completed.

Mitigation: the mission node must maintain explicit coverage accounting â€" which sectors are complete, which are active, which went unknown during link loss, which need reassignment. Post-mission, the system should produce a coverage report that reflects what was actually confirmed flown versus what was planned.

---

## Coverage confidence vs. planned coverage

Planned coverage and confirmed coverage are different. The mission node tracks sector assignments and completion acks, but a drone that went STALE mid-sector may not have completed its waypoints.

The mission node should maintain a `coverage_confidence` field per sector alongside the `status` field:

| Coverage status | Meaning                                                 |
| --------------- | ------------------------------------------------------- |
| Confirmed       | Drone completed sector and reported back                |
| In progress     | Drone is executing; last telemetry recent               |
| Uncertain       | Drone went STALE mid-sector; extent of coverage unknown |
| Unflown         | Never assigned or never started                         |

The operator map should reflect coverage confidence, not just planned sectors. Showing a completed sector overlay when the drone went STALE at waypoint 3 of 12 is misleading.

---

## RF environment types and responses

**Ordinary spectrum crowding** â€" busy Wi-Fi, nearby consumer devices, multiple radios stepping on each other. Likely in early field testing. Response: sensible channel planning, Wi-Fi on 5 GHz where possible, no reliance on Wi-Fi for control.

**Terrain and line-of-sight** â€" trees, ridges, vehicle shielding, antenna orientation errors. One drone may be fine while another is not. Response: conservative field layouts, attention to antenna placement, field logs tied to position and link quality.

**Accidental interference** â€" nearby radios in the same band, noisy power or cabling creating EMI. Many "security-looking" failures are really engineering problems. Response: separate diagnosis of security failures versus RF health failures. Clean wiring and power design. Per-link observability.

**Intentional jamming** â€" broad-band noise or focused denial of a control band. Not the main day-one problem, but graceful degradation should be designed for now: autonomous mission execution, safe local fallback policies, no dependency on constant connectivity.

**GNSS spoofing** â€" false but plausible location or time data. Relevant because the swarm uses sectors, waypoints, and eventually geo-tagged detections. Response: explicit navigation confidence state, cross-check against inertial state, reject blind trust in GNSS output.

---

## Use-case notes: field search

The primary search use case has favorable and risky properties under RF stress.

**Favorable:**

- Search area is small; radio range is not normally the limiting factor
- Sector assignments are made in advance; minimal coordination needed in flight
- Patterned lawnmower flight is deterministic; the drone knows what it should be doing without prompting
- Imagery can be stored locally and synced after landing if the data link drops

**Risky:**

- Geo-tagged detections depend on navigation quality â€" a degraded GPS fix makes detection coordinates unreliable
- Revisit and orbit actions (following up on a detection) depend more on live comms than sector flight does
- If a drone goes STALE mid-sector, the operator may overestimate how much of the search area was actually covered

Practical guidance: continue onboard capture even during comms trouble. Revisit or orbit actions should be conservative if position confidence is degraded. The mission node should surface coverage confidence to the operator so they can judge whether the area needs re-flying.

---

## Resilience standard

A useful design test for any proposed change to mission execution, safety policy, or comms handling:

> If communications disappeared for a meaningful period, would the system still be safe â€" and would the mission still be understandable afterward?

For this project, "safe" means each drone can continue its sector, enforce safety limits, and return or land without instructions. "Understandable afterward" means the mission node can determine what each drone believed it was doing, what mission version it was on, where link degradation occurred, and which sectors are complete, incomplete, or uncertain.

Both conditions must hold. A system that lands safely but leaves the operator unable to assess mission coverage has failed the second half of this standard.

---

## What to defer

These are real problems but not the right problems for a 2â€"3 drone first implementation:

- Military-grade anti-jamming waveforms
- Advanced mesh routing and peer discovery
- Low probability of intercept / low probability of detection techniques
- Per-drone satellite communications
- Dynamic autonomous peer negotiation under active denial
- High-complexity distributed consensus

Design for graceful degradation now. Build redundancy and hardening when field testing reveals specific gaps.

---

## Requirements this implies

- The system shall not require continuous connectivity for safe mission execution.
- Each drone shall execute a defined lost-link policy locally without waiting for instructions.
- The system shall track and display telemetry freshness explicitly; stale data must not be presented as current.
- Each drone shall maintain a navigation-confidence state derived from GNSS quality and inertial cross-check.
- The mission node shall distinguish unknown mission state from failed mission state.
- Bulk data transfer shall not block command or telemetry handling.
- Sector reassignment shall remain simple and deterministic under degraded comms.
- The system shall log link degradation and navigation degradation events as discrete, queryable records.
- Post-mission coverage reports shall reflect confirmed coverage, not just planned coverage.
