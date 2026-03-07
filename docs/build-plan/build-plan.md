[â† Docs](../README.md)

# Build Plan

This document defines the build sequence for the swarmlette project. The goal is to avoid two failure modes: building mission logic on top of naive communications and security assumptions that are expensive to replace later, and overbuilding the hardened end-state before the project can demonstrate basic mission value.

The recommended path is: **shape the secure system first, prove the mission quickly, then harden in layers.**

Read this alongside [MVP Specification](./mvp.md), [Security Architecture](../security/security-architecture.md), [Security Requirements](../security/security-requirements.md), [Resilience Test Plan](../testing/resilience-test-plan.md), and [Field Test Plan](../testing/field-test-plan.md).

---

## Core Strategy

Communications and security are load-bearing concerns â€" they affect device identity, protocol shape, transport assumptions, replay handling, command authorization, maintenance access, logging and audit trust, and operator UI truthfulness. If these are ignored early they get baked into protocol models, APIs, tests, logs, config files, and operator assumptions. Retrofitting them later is expensive.

But full hardening before the first mission proof is also a trap. Spending weeks on PQ handshakes, revocation ceremonies, and full key lifecycle tooling before a single sector mission has been flown is not a good trade.

The right sequence:

1. **Define** the shape of the secure system â€" identity, protocol, transport, command classes, logging
2. **Implement** the smallest viable secure path
3. **Prove** mission behavior on top of that path
4. **Harden** in stages as real field pressure reveals where it matters

That gives the project the right bones without infrastructure-first paralysis.

---

## What to Lock In Early

These decisions are cheap to get right at the start and painful to retrofit later.

**Device and node identity.** Do not improvise identity. Every drone and the mission node has a unique cryptographic identity from day one. No shared fleet secret ever.

**Protocol envelope.** Every message carries protocol version, message type, message ID, timestamp, sender identity, mission ID, payload, and auth metadata hooks. Give messages versioning and freshness room before mission logic hardens around them.

**Transport abstraction.** Mission logic must not care whether the underlying transport is simulated, a SiK radio, Wi-Fi, or a future link. Abstract it now; the mission layer never addresses a specific radio.

**Command classification.** Differentiate ordinary commands from high-risk commands (ARM, FORCE_LAND, DISARM, GEOFENCE_CHANGE) early. See [Kill Switch Escalation](../behavioral/kill-switch.md) and [Security Requirements](../security/security-requirements.md).

**Logging and audit shape.** Define the minimum event record structure â€" auth events, mission events, command acceptance and rejection, stale and degraded state, security-relevant actions â€" before the first mission runs. Logs that were designed after the fact are rarely useful for incident reconstruction.

**Mission, version, and sector identity.** Multi-drone coordination becomes confusing quickly without versioned missions and explicit sector ownership. Define these before adding a second drone.

---

## What Not to Overbuild Early

**Full PQ cryptographic stack.** Be PQ-ready in design â€" abstract the crypto profile, leave room for ML-KEM and ML-DSA â€" but do not let a full PQ production rollout block the first secure single-drone mission.

**Full multi-link redundancy.** Design for it and abstract for it. Do not fully build it before the first secure mission exists.

**Complete update and attestation chain.** Signed artifacts and anti-rollback hooks matter early. Measured boot and deeper attestation can come in Phase 7.

**Dynamic distributed swarm negotiation.** Static sectors and simple deterministic ownership rules are the right first move. Peer-to-peer coordination is deferred.

---

## Phases

---

### Phase 0 â€" Repo and Architecture Skeleton

**Goal:** create the project shape so later implementation does not require structural rewrites.

**Build:**

- Monorepo skeleton with `mission-node/`, `gnat-agent/`, `protocol/` packages
- Root task runner (`just`) with common commands
- Python, TypeScript, and Rust workspace files
- Initial CI quality gates (lint, type check, test)
- Docs folder wired into repo; architecture docs as source of truth
- Shared schema strategy defined

**Deliverables:** runnable repo skeleton; CI passing; three package skeletons; docs structure in place.

**Why now:** structural decisions made here persist. Changing the monorepo layout after packages have dependencies is painful.

---

### Phase 1 â€" Security and Comms Skeleton

**Goal:** define the shape of secure communications before any mission logic hardens around bad assumptions.

**Build:**

_Identity model:_ drone identity, mission node identity, operator, maintainer, and signer roles; config registry mappings; the four identifier fields per drone (`drone_id`, `asset_id`, `hostname`, `cert_subject`).

_Protocol envelope:_ every message has `protocol_version`, `message_type`, `message_id`, `timestamp`, `sender_identity`, `mission_id`, `payload`, and `auth_metadata` hooks. Define this schema in `protocol/` before anything else sends a message.

_Transport abstraction:_ define the interface that mission logic calls; implementations (simulated, SiK radio, Wi-Fi) are behind it. See [Communications Architecture](../architecture/comms-architecture.md) and [Data and Control Planes](../architecture/data-control-planes.md).

_Freshness and replay model:_ sequence or nonce strategy; timestamp handling; reconnect semantics; duplicate message handling; stale telemetry transition thresholds (5 s â†' STALE, 30 s â†' UNKNOWN).

_Command classification:_ ordinary operational commands; high-risk commands; state-restricted commands. Define which commands require object-level signing and which require mission-state checks.

_Logging and audit shape:_ minimum event record for auth events, mission events, command acceptance and rejection, stale and degraded state, security-relevant actions.

**Deliverables:** protocol schema draft; identity and trust model draft; transport interface defined; command classification documented; event record shape defined; security and comms docs aligned.

**Why before mission logic:** mission logic will immediately depend on all of this. Defining it first means the first line of mission code uses the real protocol, not a placeholder.

---

### Phase 2 â€" Minimal Viable Secure Path

**Goal:** implement the smallest secure end-to-end path that proves the architecture is real, not just documented.

**Build:**

- Mutual authentication between mission node and one drone
- Encrypted transport session
- Mission upload and mission ack
- Heartbeat exchange
- State reporting
- Minimal command set: START, HOLD, ABORT, RTH
- Basic replay rejection
- Basic role and authorization checks
- Identity-bound logs

This phase is intentionally modest. Not the time for full PQ rollout, complete revocation ceremonies, sophisticated multi-link failover, or secure boot.

**Deliverables:**

- Mission node â†" gnat authenticated session working
- First protocol exchange over that session
- Logs proving identity, message IDs, and state
- Negative tests passing: bad identity rejected; replayed message rejected; unauthorized command rejected

**Why this phase matters:** it turns the architecture into a real system boundary. Everything after this builds on a proven secure foundation.

---

### Phase 3 â€" Single-Drone Mission Proof

**Goal:** prove that the mission basics work on top of the secure and comms skeleton.

**Build:**

- Mission planning for one sector
- Drone state machine integration (INIT â†' PRE_FLIGHT â†' TAKEOFF â†' MISSION_RUNNING â†' RETURN_HOME â†' LANDING â†' COMPLETE)
- Single-drone mission upload and execution
- Heartbeat and telemetry visibility
- Lost-link behavior and stale telemetry handling
- Local safety policy hooks (lost-link timer, low-battery RTH, geofence enforcement)
- FORCE_RTH, FORCE_LAND, DISARM kill switch tiers with EmergencySnapshot
- Image metadata capture path

**Deliverables:** one drone executes a sector mission; mission node observes it honestly; local policy handles comms loss safely; tests and logs explain what happened.

Corresponds to [Field Test Plan](../testing/field-test-plan.md) Tests 1â€"3 and [Resilience Test Plan](../testing/resilience-test-plan.md) scenarios R1â€"R3, R8, R10.

**Why now:** this is the first proof that the architecture supports real mission behavior and that the secure path does not get in the way.

---

### Phase 4 â€" First Hardening Pass

**Goal:** strengthen the security-sensitive path before scale makes cleanup harder.

**Build:**

- Stronger command authorization checks
- High-risk command classification enforced in code
- Object-level signing for DISARM and FORCE_LAND (Tier 2 and 3 kill commands)
- DISARM double-confirmation and 10-second validity window
- Encrypted storage for sensitive artifacts on drone and mission node
- Maintenance mode controls (disabled by default, explicit enable, in-flight restriction, audit log)
- Anti-rollback hooks in the update path
- Revocation and quarantine model draft
- STALE and UNKNOWN UI states explicit and tested

**Deliverables:** better command trust boundary; clearer operator truthfulness; stronger local protection against misuse; security negative tests for dangerous paths.

**Why here:** the core flows are real enough to harden meaningfully. Doing this before multi-drone scale means one set of fixes covers all future drones.

---

### Phase 5 â€" Two-Drone Sector Mission

**Goal:** introduce actual swarm behavior while keeping complexity controlled.

**Build:**

- Distinct drone identities with config registry entries for both
- Sector assignment per drone with explicit ownership records
- Mission version tracking â€" every drone reports which version it is executing
- Sector ownership visibility in the operator UI
- Incomplete sector tracking and coverage confidence (Confirmed / In Progress / Uncertain / Unflown)
- Two-drone mission node handling
- Multi-drone operator UI state â€" which drone owns which sector; which are STALE

**Deliverables:** two drones run distinct sectors; mission node tracks both clearly; stale and unknown states remain honest; operator can explain mission outcomes from logs.

Corresponds to Field Test Plan Tests 4â€"5 and Resilience Test Plan scenarios R4â€"R7, R12â€"R13.

**Why now:** this is the first meaningful swarm proof and the first place where identity, protocol shape, and observability really pay off. Every architectural decision from Phase 1 is validated here.

---

### Phase 6 â€" Resilience and Recovery

**Goal:** make degraded conditions part of the design, not a surprise encountered in the field.

**Build:**

- Local buffering of logs, telemetry, and image metadata during link loss
- Delayed synchronization and reconciliation after reconnect
- Partial partition handling â€" one drone isolated while others continue
- Sector reassignment rules under degraded comms
- Mission node restart behavior â€" drones continue locally; mission node recovers and reconciles
- Navigation-confidence state on each drone (HIGH / DEGRADED / LOW) with safe degraded behavior
- Degraded-mode UI â€" STALE / UNKNOWN / Autonomous continuation / Navigation confidence low
- Coverage confidence tracking per sector post-mission

**Deliverables:** resilience test scenarios R1â€"R14 passing; mission accounting correct under degraded comms; clear distinction between healthy drone and healthy visibility; evidence preservation during outages.

**Why here:** now that multiple drones are active, degraded behavior is system-critical. Field testing at Phase 5 scale will reveal real degradation patterns to drive this work.

---

### Phase 7 â€" PQ-Forward and Stronger Security

**Goal:** add stronger cryptographic and lifecycle controls without changing the overall architecture.

**Build:**

- Crypto profile versioning in practice â€" each session negotiates a versioned profile
- PQ or hybrid KEM profile support for session establishment (ML-KEM direction)
- PQ signature path for firmware, manifests, and device identity artifacts (ML-DSA direction)
- Revocation and quarantine workflows â€" compromised drone or credential can be revoked and future sessions rejected
- Key inventory â€" active trust anchors, device credentials, and signer identities tracked
- Operator MFA on mission node access
- Stronger maintenance workflows â€" time-bounded direct access, full audit trail
- More formal update pipeline controls

**Deliverables:** PQ-ready session establishment path operational; stronger identity lifecycle; better operational security posture without breaking any protocol or application layer.

**Why later:** by this point the real system shape is known and the parts that actually need hardening are clear from field experience. PQ rollout on a stable, well-understood protocol is far less risky than rolling it into an evolving system.

---

### Phase 8 â€" Detection and Data Plane

**Goal:** layer image-heavy and detection-heavy behavior onto a system that already has trust, transport, and buffering in place.

**Build:**

- Image transfer policy by message class â€" bulk imagery is Class C; it yields to Class A and B
- Local-first capture â€" images are always written locally before any sync attempt
- Delayed sync support â€" images sync after landing or link recovery, not during flight
- Detection result path â€" candidate detections surface on the operator map with trace back to source image, drone, mission, and navigation confidence at capture time
- Revisit and orbit behavior gated by navigation confidence and comms state â€" only issued when position trust is sufficient

**Deliverables:** data plane integrated without harming control plane; mission behavior remains safe when the image path degrades; detections are traceable and trustworthy.

**Why late:** detection depends on identity, transport, buffering, stale and unknown modeling, resilience, and mission semantics â€" all of which should be stable and field-proven before this layer is added.

---

## Milestone Sequence

| Milestone | Content                                                                                      |
| --------- | -------------------------------------------------------------------------------------------- |
| M1        | Repo skeleton; shared schema strategy; CI basics                                             |
| M2        | Identity model; protocol envelope; transport abstraction                                     |
| M3        | Authenticated mission node â†" gnat session; mission upload; heartbeat; hold / abort         |
| M4        | Single-drone simulated mission end-to-end                                                    |
| M5        | Single-drone field mission (Field Tests 1â€"3)                                               |
| M6        | High-risk command controls; encrypted storage; maintenance controls; kill switch tiers       |
| M7        | Two-drone sector mission (Field Tests 4â€"5)                                                 |
| M8        | Resilience features: buffering; reconciliation; degraded-mode UI (Resilience Tests R1â€"R14) |
| M9        | Three-drone sector mission and failure drill (Field Tests 6â€"7)                             |
| M10       | PQ-forward session and signing profile; stronger key lifecycle                               |
| M11       | Imagery collection validation (Field Tests 8â€"9)                                            |
| M12       | Detection and data-plane integration (Field Test 10)                                         |

---

## Health Check

The build order is working if:

- The first mission path already uses the real protocol envelope â€" no placeholder identity or fake message IDs
- Replay and stale message handling exist before multi-drone scale is attempted
- The operator UI already distinguishes CURRENT vs STALE vs UNKNOWN before the second drone is added
- Local safety behavior does not depend on constant mission-node connectivity
- Hardening in Phase 4 and Phase 7 feels like adding depth, not replacing foundations

If hardening requires changing the protocol shape or the identity model, the Phase 0â€"1 work was not thorough enough.
