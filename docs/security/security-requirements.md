[â† Docs](../README.md)

# Security Requirements

This document turns the security architecture and threat model into concrete, testable requirements. Each requirement is implementable, verifiable, and mapped to a phase and threat category.

Read this alongside [Security Architecture](./security-architecture.md) and [Threat Model](./threat-model.md).

---

## Conventions

**Priority labels:** MUST â€" required for minimum acceptable security posture. SHOULD â€" strongly recommended; omission requires justification. MAY â€" optional or later-phase enhancement.

**Requirement groups:**

| Prefix     | Topic                                     |
| ---------- | ----------------------------------------- |
| SEC-ID     | Identity and trust                        |
| SEC-AUTH   | Authentication and authorization          |
| SEC-COMMS  | Communications security                   |
| SEC-CMD    | Command protection                        |
| SEC-DATA   | Data protection                           |
| SEC-UPDATE | Firmware and config update security       |
| SEC-KEY    | Key lifecycle                             |
| SEC-MAINT  | Maintenance security                      |
| SEC-NAV    | Navigation trust                          |
| SEC-LOG    | Logging and audit                         |
| SEC-OPS    | Operational and process requirements      |
| SEC-PQ     | Post-quantum and crypto-agility direction |

---

## Identity and Trust

**SEC-ID-001 â€" Unique device identity** (MUST)
The system shall assign each drone a unique device identity that is not shared with any other drone. Verify by inspecting provisioning records and confirming each drone presents a distinct identity during session establishment.

**SEC-ID-002 â€" Mission node identity** (MUST)
The system shall assign the mission node a unique cryptographic identity distinct from all drone identities. Verify that drones can distinguish mission node identity from drone identities.

**SEC-ID-003 â€" Identity binding** (MUST)
The system shall bind each device identity to a stable drone ID and asset ID record in fleet configuration. Verify by comparing config registry with onboard identity and confirming logs consistently map cryptographic identity to drone ID.

**SEC-ID-004 â€" Trust anchor management** (MUST)
The system shall maintain an explicit trust-anchor set for validating mission node, update signer, and provisioning authority identities. Verify that validation fails for unknown signers and authorities.

**SEC-ID-005 â€" Duplicate identity rejection** (MUST)
The mission node shall reject or quarantine concurrent active sessions that present the same device identity from different endpoints. Verify by simulating a duplicate identity attempt and confirming alert, rejection, or quarantine action.

---

## Authentication and Authorization

**SEC-AUTH-001 â€" Mutual authentication** (MUST)
The system shall require mutual authentication between mission node and each drone before accepting operational commands or trusted telemetry. Verify by attempting connection without valid mission-node credential and confirming drone rejects the session; repeat from the drone side.

**SEC-AUTH-002 â€" Operator authentication** (MUST)
The mission node shall require authenticated operator access before permitting mission control actions. Verify that mission actions are unavailable without a valid login session.

**SEC-AUTH-003 â€" Role separation** (MUST)
The system shall support separate roles for operator, maintainer, mission authority, and update signer. Verify that a single role cannot automatically perform all privileged actions unless explicitly configured.

**SEC-AUTH-004 â€" Least privilege** (SHOULD)
The system should restrict each role to the minimum set of actions required for that role. Verify by reviewing role-to-permission mapping and confirming disallowed actions are rejected cleanly.

**SEC-AUTH-005 â€" Session authorization context** (MUST)
The system shall associate authenticated sessions with an authorization context that determines permitted actions. Verify that commands are checked against role and policy, not only identity.

---

## Communications Security

**SEC-COMMS-001 â€" Encrypted transport** (MUST)
The system shall protect operational communications in transit with authenticated encryption. Applies to: mission node to drone; operator console to mission node; maintenance workstation to drone or mission node. Verify that plaintext operational traffic is not accepted on protected channels.

**SEC-COMMS-002 â€" Session freshness** (MUST)
The system shall establish fresh session keys on initial connection and on reconnect. Verify that reconnect causes a new session establishment event.

**SEC-COMMS-003 â€" Rekey boundaries** (SHOULD)
The system should support rekeying on mission boundary events such as mission start and mission end. Verify by inspecting session management design and testing the rekey trigger if implemented.

**SEC-COMMS-004 â€" Replay protection** (MUST)
The system shall protect command and trusted telemetry channels against replay using message IDs, counters or nonces, timestamps, or equivalent bounded-freshness controls. Verify by replaying a previously accepted command and confirming rejection and audit log.

**SEC-COMMS-005 â€" Unknown peer rejection** (MUST)
The system shall reject communications from peers that cannot be authenticated against the configured trust model. Verify by attempting connection from an untrusted credential and confirming rejection and security event.

---

## Command Protection

**SEC-CMD-001 â€" Authenticated commands only** (MUST)
The drone shall reject operational commands received outside an authenticated trusted session. Verify by injecting an unauthenticated command and confirming no action is taken.

**SEC-CMD-002 â€" Authorization checks for commands** (MUST)
The drone shall authorize commands according to local policy before execution, even if the sender is authenticated. Verify by attempting an authenticated but unauthorized command and confirming rejection.

**SEC-CMD-003 â€" High-risk command classification** (MUST)
The system shall classify high-risk commands and apply stronger controls to them. High-risk commands include at minimum: ARM; ABORT; RETURN_HOME override; GEOFENCE_CHANGE; MAINTENANCE_ENABLE; FIRMWARE_INSTALL; DEVICE_REPROVISION. Verify by inspecting command classification and confirming a stronger validation path exists.

**SEC-CMD-004 â€" Signed high-risk command objects** (SHOULD)
The system should support object-level signing for high-risk commands in addition to channel-level protection. Verify by inspecting command object format and testing signed command validation if implemented.

**SEC-CMD-005 â€" Command validity window** (MUST)
The system shall enforce a bounded validity window for high-risk command objects. Verify by submitting an expired high-risk command and confirming rejection.

**SEC-CMD-006 â€" Mission-state-aware command checks** (MUST)
The drone shall check current mission and flight state before executing high-risk commands. Examples: reject maintenance mode while airborne; reject unsafe geofence change during mission unless policy allows it. Verify by testing a command in a disallowed state and confirming rejection and event logging.

---

## Data Protection

**SEC-DATA-001 â€" Encrypted storage on drone** (MUST)
The system shall protect sensitive drone-side stored data at rest, including credentials, mission bundles, logs, and image metadata. Verify that sensitive artifacts are not stored plaintext by default.

**SEC-DATA-002 â€" Encrypted storage on mission node** (MUST)
The system shall protect sensitive mission-node stored data at rest, including missions, logs, images, credentials, and exported artifacts. Verify by inspecting storage configuration for protected storage on sensitive paths.

**SEC-DATA-003 â€" Separated protection domains** (SHOULD)
The system should separate protection for credentials, logs, images, and mission artifacts so compromise of one data class does not automatically expose all others. Verify by reviewing key wrapping and storage layout.

**SEC-DATA-004 â€" Secure export** (SHOULD)
The system should protect exported logs and image archives using encrypted archives or equivalent secured handling. Verify by inspecting the export workflow.

**SEC-DATA-005 â€" Data minimization** (SHOULD)
The system should avoid retaining sensitive artifacts longer than operationally necessary. Verify that a cleanup or archival workflow exists.

---

**SEC-DATA-006 - Image provenance binding** (MUST)
The system shall bind each captured image artifact to mission ID, drone identity, and capture event identity so provenance is auditable. Verify by tracing stored image records to mission/event logs.

**SEC-DATA-007 - Image integrity verification** (MUST)
The system shall persist integrity fingerprints for image payload and associated metadata and detect mutation or mismatch during retrieval/export. Verify by tampering with a stored artifact and confirming detection.

**SEC-DATA-008 - Navigation-confidence capture labeling** (MUST)
The system shall bind navigation-confidence state to image capture records and clearly label low-confidence captures in operator workflows and exports. Verify by simulating degraded GNSS at capture time and confirming low-confidence labeling.

## Update and Software Integrity

**SEC-UPDATE-001 â€" Signed firmware** (MUST)
The system shall verify firmware signatures before installation. Verify by attempting installation of unsigned firmware and confirming rejection.

**SEC-UPDATE-002 â€" Signed configuration bundles** (MUST)
The system shall verify signatures or equivalent integrity controls for privileged configuration bundles before application. Verify by attempting to apply an unsigned or modified config bundle and confirming rejection.

**SEC-UPDATE-003 â€" Signer allowlist** (MUST)
The system shall validate firmware and config updates against an approved signer or authority set. Verify by attempting to install an artifact signed by an untrusted signer and confirming rejection.

**SEC-UPDATE-004 â€" Anti-rollback** (MUST)
The system shall prevent installation of older disallowed versions unless an explicitly authorized rollback workflow is used. Verify by attempting rollback below the minimum allowed version and confirming rejection and log.

**SEC-UPDATE-005 â€" Update audit trail** (MUST)
The system shall log update attempts, signer identity, version information, and outcome. Verify by performing an update attempt and inspecting the resulting audit log.

**SEC-UPDATE-006 â€" Controlled install conditions** (SHOULD)
The system should restrict firmware installation to approved operational states. Examples: not during active flight; not during normal mission execution. Verify by attempting update during a disallowed state and confirming rejection.

---

## Key Lifecycle

**SEC-KEY-001 â€" Per-device keys** (MUST)
The system shall use unique per-device cryptographic keys or credentials for drones. Verify by inspecting provisioning records and confirming no shared device identity key across drones.

**SEC-KEY-002 â€" Session key rotation** (MUST)
The system shall create fresh session keys per session and invalidate old session state when sessions end. Verify that old session replay is rejected after session end.

**SEC-KEY-003 â€" Revocation capability** (MUST)
The system shall provide a mechanism to revoke or quarantine compromised device or operator credentials. Verify by simulating a revocation event and confirming future session rejection or quarantine behavior.

**SEC-KEY-004 â€" Key inventory** (SHOULD)
The system should maintain an inventory of active trust anchors, device credentials, and signer identities. Verify by inspecting the registry or inventory data source.

**SEC-KEY-005 â€" Hardware-backed key storage** (SHOULD)
The system should use hardware-backed key storage where practical for mission node and drone credentials. Verify by inspecting platform-specific key storage usage if implemented.

---

## Maintenance Security

**SEC-MAINT-001 â€" Maintenance mode disabled by default** (MUST)
The system shall keep maintenance mode disabled by default. Verify by inspecting default state after boot or provisioning.

**SEC-MAINT-002 â€" Explicit maintenance enable** (MUST)
The system shall require explicit authenticated authorization to enable maintenance mode. Verify by attempting a maintenance action without the enable step and confirming rejection.

**SEC-MAINT-003 â€" Maintenance mode audit** (MUST)
The system shall log maintenance mode enable, disable, identity, time, and relevant actions taken. Verify by enabling maintenance mode and inspecting audit records.

**SEC-MAINT-004 â€" In-flight maintenance restriction** (MUST)
The system shall reject maintenance mode enable requests while airborne unless a narrowly defined emergency recovery policy explicitly allows them. Verify by attempting to enable maintenance while airborne and confirming rejection.

**SEC-MAINT-005 â€" Controlled direct access** (SHOULD)
Any direct maintenance path to a drone should be time-bounded, authenticated, authorized, and logged. Verify by inspecting the direct maintenance workflow if implemented.

---

## Navigation Trust

**SEC-NAV-001 â€" Navigation confidence monitoring** (MUST)
The system shall monitor navigation confidence rather than assuming GNSS-derived state is always trustworthy. Verify by inspecting the state model for a navigation confidence field or equivalent.

**SEC-NAV-002 â€" Sensor cross-checking** (SHOULD)
The system should cross-check GNSS-derived position and time data against available onboard signals such as IMU, barometer, odometry, or expected motion constraints. Verify by inspecting navigation trust logic and reviewing anomaly heuristics.

**SEC-NAV-003 â€" Impossible-motion detection** (SHOULD)
The system should detect implausible motion or location jumps and reduce trust in navigation data when such anomalies occur. Verify by simulating or replaying an anomalous navigation jump and inspecting the resulting state change or alarm.

**SEC-NAV-004 â€" Safe degraded behavior** (MUST)
The drone shall support safe degraded behavior when navigation trust falls below acceptable thresholds â€" for example, HOLD, RTH, LAND, or stop accepting risky commands. Verify by simulating degraded navigation confidence and confirming transition to the configured safe behavior.

**SEC-NAV-005 â€" Geofence enforcement independence** (MUST)
The drone shall enforce geofence limits locally and shall not depend solely on remote approval to remain within safety bounds. Verify by inspecting local enforcement logic and confirming geofence remains active during comms disruption.

---

**SEC-NAV-006 - Spoof-safe RTH gating** (MUST)
The drone shall not execute blind RTH when navigation confidence is below the spoof-safe threshold. Verify by simulating degraded/spoofed GNSS and confirming behavior transitions to HOLD or controlled LAND unless alternate trusted navigation validates a safe return path.

**SEC-NAV-007 - In-flight home update control** (MUST)
The system shall treat in-flight home-position updates as high-risk actions and reject them by default unless explicitly authorized under signed, time-bounded command policy. Verify by attempting unsanctioned in-flight home updates and confirming rejection with audit events.

## Logging and Audit

**SEC-LOG-001 â€" Security event logging** (MUST)
The system shall log security-relevant events on mission node and drone as appropriate. At minimum: authentication success and failure; replay rejection; high-risk command execution and rejection; update attempts and outcomes; maintenance mode changes; revocation and quarantine events; navigation trust degradation; duplicate identity detection. Verify by inspecting logs during test scenarios.

**SEC-LOG-002 â€" Identity-bound logs** (MUST)
Security-relevant logs shall include enough context to tie events to drone ID, mission ID, peer identity, and timestamp. Verify by inspecting representative log records.

**SEC-LOG-003 â€" Append-oriented logging** (SHOULD)
The system should use append-oriented or tamper-evident logging patterns where practical. Verify by inspecting log architecture and integrity protections.

**SEC-LOG-004 â€" Secure log export** (SHOULD)
The system should preserve log integrity and confidentiality during export or archival. Verify by inspecting the export workflow and artifact protections.

---

## Operational Security

**SEC-OPS-001 â€" Secure onboarding workflow** (MUST)
The system shall define and use an onboarding workflow that assigns identity, records trust state, and verifies first secure connectivity for each drone. Verify by inspecting the onboarding checklist or process and confirming a first-connect validation step exists.

**SEC-OPS-002 â€" Config registry** (MUST)
The system shall maintain a registry of drone identities, addressing, and trust-related configuration needed to operate safely. Verify by inspecting the registry and comparing to active devices.

**SEC-OPS-003 â€" Duplicate identity detection before flight** (MUST)
The field-readiness workflow shall include checks for duplicate or inconsistent drone identity or configuration before mission start. Verify by inspecting the pre-flight checklist or automation.

**SEC-OPS-004 â€" Credential handling discipline** (SHOULD)
The project should define handling rules for credential backup, rotation, revocation, and operator and maintainer offboarding. Verify by inspecting a credential handling runbook if available.

**SEC-OPS-005 â€" Security bypass visibility** (MUST)
Any development or test profile that disables a security control shall be explicit, documented, and visible in logs or UI. Verify by inspecting dev and test profile behavior and confirming security bypass is not silent.

---

## Post-Quantum and Crypto Agility

**SEC-PQ-001 â€" Crypto agility** (MUST)
The system shall version or profile its cryptographic choices so algorithms can be changed without redesigning the entire protocol. Verify by inspecting protocol and config design for versioned crypto profile support.

**SEC-PQ-002 â€" PQ-ready key establishment design** (SHOULD)
The system should be designed so PQ or hybrid PQ key-establishment methods can be introduced into session setup without breaking higher-level protocol logic. Verify by inspecting handshake abstraction and crypto profile boundaries.

**SEC-PQ-003 â€" PQ-ready signature design** (SHOULD)
The system should be designed so PQ signature algorithms can be introduced for firmware, manifests, and identity artifacts without redesigning trust workflows. Verify by inspecting signer and verification abstraction and artifact format versioning.

**SEC-PQ-004 â€" No algorithm hard-coding** (MUST)
The system shall avoid baking a single irreversible algorithm assumption into identity, update, or session-establishment workflows. Verify by reviewing artifact formats and protocol negotiation design.

---

## First-Swarm Security Acceptance Criteria

The first swarm is not security-ready until all MUST requirements are met in the following areas:

- Unique device identity (SEC-ID-001)
- Mutual authentication (SEC-AUTH-001)
- Encrypted transport (SEC-COMMS-001)
- Replay protection (SEC-COMMS-004)
- Authenticated and authorized commands (SEC-CMD-001, SEC-CMD-002)
- Signed firmware and config (SEC-UPDATE-001, SEC-UPDATE-002)
- Anti-rollback enforcement (SEC-UPDATE-004)
- Encrypted storage for sensitive artifacts (SEC-DATA-001, SEC-DATA-002)
- Maintenance mode control (SEC-MAINT-001, SEC-MAINT-002)
- Navigation trust monitoring with safe degraded behavior (SEC-NAV-001, SEC-NAV-004)
- Security event logging (SEC-LOG-001)
- Revocation or quarantine capability (SEC-KEY-003)
- Config registry and onboarding discipline (SEC-OPS-001, SEC-OPS-002)

---

## Implementation Phasing

**Phase 1 â€" Minimum secure foundation:** unique identities; mutual auth; encrypted transport; replay protection; signed firmware and config; encrypted storage; maintenance controls; audit logs; onboarding and config registry.

**Phase 2 â€" Stronger operational security:** signed high-risk command objects (SEC-CMD-004); revocation and quarantine workflow (SEC-KEY-003); operator MFA (extension of SEC-AUTH-002); stronger retention and export controls (SEC-DATA-004, SEC-DATA-005); better navigation trust heuristics (SEC-NAV-002, SEC-NAV-003); hardware-backed keys where practical (SEC-KEY-005).

**Phase 3 â€" PQ-forward and advanced hardening:** PQ or hybrid session establishment in production path (SEC-PQ-002); PQ signature profiles for artifacts (SEC-PQ-003); attestation and measured boot; stronger tamper-evident logging (SEC-LOG-003); more formal fleet PKI operations.

---

## Test Mapping

Each requirement maps to one or more test types:

| Requirement                            | Suggested test type                             |
| -------------------------------------- | ----------------------------------------------- |
| SEC-COMMS-004 replay protection        | Protocol negative test                          |
| SEC-UPDATE-001 signed firmware         | Bench update validation test                    |
| SEC-MAINT-004 no in-flight maintenance | Integration or field simulation                 |
| SEC-NAV-004 safe degraded behavior     | Bench or field fault injection                  |
| SEC-CMD-005 command validity window    | Protocol negative test                          |
| SEC-AUTH-001 mutual auth               | Integration â€" reject unauthenticated peer     |
| SEC-UPDATE-003 signer allowlist        | Bench â€" attempt install from untrusted signer |
