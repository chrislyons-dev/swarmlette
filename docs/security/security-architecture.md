[â† Docs](../README.md)

# Security Architecture

This document defines the security architecture for the swarm system. The goal is not just to encrypt the link â€" the goal is to reduce the risk of command hijack, unauthorized maintenance access, replay attacks, rogue mission-node impersonation, compromised firmware and configuration, sensitive data exposure, unsafe behavior during communications loss, and navigation manipulation such as GNSS spoofing.

Read this alongside [Threat Model](./threat-model.md), [Security Requirements](./security-requirements.md), [Network Topology](../architecture/network-topology.md), and [Data and Control Planes](../architecture/data-control-planes.md).
Operational response workflows live in [Operational Playbooks](./operational-playbooks.md).

---

## Security Principles

**Mutual authentication everywhere.** No component should trust another component just because it is on the network.

**Encrypt in transit and at rest.** Control data, telemetry, images, logs, credentials, and stored mission material should all be protected.

**Per-device identity.** Each drone is its own security principal. No shared fleet-wide credential.

**Dangerous actions require stronger protection.** Arming, mission start, geofence changes, update installation, and maintenance mode all deserve tighter controls than ordinary telemetry.

**Graceful failure beats blind trust.** If trust weakens or comms fail, the drone should fall back to safe local behavior.

**Crypto agility matters.** Do not hard-wire one algorithm forever. Algorithms should be configurable by profile or version.

**Security is part of operations.** Key rotation, revocation, reprovisioning, and incident response must be real workflows, not future wishes.

---

## Deployment Model (Local-First)

Mission control is local-first: the Mission UI/API/Planner run on the operator ground station/laptop as local containers (Docker), not as a required cloud control plane.

Security implications:

- mission control compromise is a local-host risk first
- field hardening of the operator machine is critical
- reduced dependency on remote cloud trust for command-and-control
- offline/degraded operation is an expected mode, not an exception

---

## Explainability Invariants

Swarmlette must remain legible under nominal and degraded conditions. These invariants make "distributed without mystery" testable.

1. **State-age visibility is explicit.**
   All operator-visible drone state must carry freshness semantics (`FRESH`, `STALE`, `UNKNOWN`) with documented thresholds.

2. **Command lineage is reconstructable.**
   High-risk actions must be traceable from operator intent to authenticated command object to drone-side acceptance or rejection.

3. **Mission ownership remains unambiguous.**
   Sector assignment, mission version, and drone identity must be recoverable from logs after partial failures.

4. **Degraded transitions are observable.**
   Lost-link, nav-confidence drops, and safety-triggered behavior changes must emit explicit events, not implicit silent state.

5. **Post-incident timeline is practical.**
   Logs must support a coherent timeline without requiring privileged hidden context.

---

## Trust Boundaries

Six trust boundaries require explicit authentication and authorization.

1. Operator console â†" mission node
2. Mission node â†" each drone
3. Drone companion computer â†" flight controller
4. Update signer / artifact store â†" drone
5. Maintenance workstation â†" drone
6. Drone and mission node storage â†" physical attacker â€" protected by encryption at rest; see the [Encryption at rest](#encryption-at-rest-by-location) table below

Every boundary has a defined trust model. The drone companion computer to flight controller boundary is local and always available when the companion is running â€" it is not affected by radio link state â€" but commands crossing it should still be consistent with the local safety policy.

### Encryption in transit by path

| Path                              | Transport                        | Authentication                                                     | Confidentiality                                                        | Replay protection                                                                            | Command authorization                                                                                                       | Notes                                                                                                           |
| --------------------------------- | -------------------------------- | ------------------------------------------------------------------ | ---------------------------------------------------------------------- | -------------------------------------------------------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------- | --------------------------------------------------------------------------------------------------------------- |
| Operator â†' Operator UI          | Browser / HTTPS                  | None at transport; UI serves the login flow                        | TLS                                                                    | Session token expiry                                                                         | N/A â€" UI only renders                                                                                                     | Entry point for all human interaction                                                                           |
| Operator UI â†' Mission API       | HTTPS / WebSocket / TLS          | OIDC session token                                                 | TLS                                                                    | Session token; short-lived                                                                   | RBAC per role; operator cannot issue maintainer actions                                                                     | WebSocket carries live telemetry push                                                                           |
| Mission API â†' Gnat Agent        | Encrypted radio or Wi-Fi         | Mutual authentication â€" both sides prove identity before session | Authenticated encryption; fresh per-session keys; rekeyed on reconnect | Message ID + counter + timestamp; replay window on both sides                                | Role + local policy checks; high-risk commands (DISARM, GEOFENCE_CHANGE) require object-level signature and validity window | Assumed intermittent; drone must be safe without this link                                                      |
| Gnat Agent â†' Autopilot          | MAVLink â€" local serial or USB  | None â€" local hardware bus, not network-exposed                   | None                                                                   | Local state checks; agent enforces mission-state policy before passing commands to autopilot | Local safety policy is the authorization layer                                                                              | Internal to companion computer chassis; no external attack surface via this path                                |
| Autopilot â†' GNSS                | UART / SPI â€" hardware bus      | None                                                               | None                                                                   | N/A                                                                                          | N/A                                                                                                                         | Navigation confidence monitored at agent layer, not here; see [RF Resilience](../architecture/rf-resilience.md) |
| Maintenance workstation â†' Drone | Wi-Fi / direct                   | Mutual authentication; maintenance role credential                 | Encrypted session                                                      | Session-bound                                                                                | Maintenance role only; in-flight enable rejected; time-bounded; all actions logged                                          | Disabled by default; must be explicitly enabled and closed before mission                                       |
| Update signer â†' Drone           | Artifact delivery (push or pull) | Signer identity verified against allowlist                         | Artifact integrity via cryptographic hash                              | Anti-rollback: monotonic version; minimum allowed version enforced                           | Signed artifact required; unsigned or out-of-allowlist artifacts rejected                                                   | Audit log records signer, version, and outcome for every attempt                                                |

---

## Identities and Roles

### Core identities

- Fleet Root
- Provisioning / Manufacturer Authority
- Mission Authority
- Mission Node
- Individual Drone
- Operator
- Maintainer
- Update Signer

### Role separation

Different roles must not automatically share the same privileges. The operator can start, hold, abort, and monitor missions. The maintainer can access diagnostics and install approved updates. The mission authority can authorize a mission or sign mission artifacts. The update signer can sign firmware and config bundles. The fleet root anchors trust but should be used rarely.

This separation reduces blast radius if one credential is compromised. An operator compromise should not grant firmware install capability; a maintainer compromise should not grant mission command authority.

---

## The 7-Layer Security Model

Encryption alone is not enough. The system uses layered controls:

1. Device identity â€" each drone is a distinct cryptographic principal
2. Mutual authentication â€" both sides prove identity before exchanging operational data
3. Encrypted transport â€" all operational traffic travels over authenticated encryption
4. Object-level integrity and signatures for sensitive actions
5. Local authorization policy â€" authenticated commands are still checked against policy before execution
6. Safe fallback behavior â€" loss of comms or trust triggers local safety policy, not unsafe continuation
7. Audit and recovery workflows â€" security events are logged; revocation and reprovisioning are real paths

---

## Cryptographic Strategy

### In transit

- Authenticated encrypted sessions for all control and telemetry traffic
- Short-lived session keys
- Rekey on reconnect and on mission boundary events
- Replay protection: unique message IDs, counters or nonces, timestamps, bounded sequence windows

### At rest

See the [Encryption at rest by location](#encryption-at-rest-by-location) table for the full breakdown. Summary:

- Full-disk or volume encryption on drone companion computers and mission node
- Separate wrapped subkeys per data class where practical â€" credential compromise should not expose imagery
- Hardware-backed key storage for credentials where the platform supports it
- Encrypted archives for any exported or offloaded artifacts

### Signatures

Signatures are required for: firmware images; firmware manifests; configuration bundles; high-risk command objects; device identity artifacts; mission authorization artifacts.

### Hashing

Strong hashes for: manifest integrity; audit chains; update validation; artifact fingerprints.

### Image trust (first-class)

Imagery is not automatically trustworthy just because it is captured by a drone. Image trust requires explicit provenance and integrity controls:

- bind image artifacts to mission ID, drone identity, and capture event identity
- bind image metadata to navigation confidence at capture time
- store integrity fingerprints for image payload and metadata
- reject silent metadata rewriting and unaudited post-capture mutation
- surface "low nav-confidence capture" explicitly to operators and downstream consumers

Image trust must be treated as a security domain alongside command trust and firmware trust.

### Algorithm direction

This section is the single source of truth for specific algorithm and version requirements. All other docs name the mechanism (TLS, authenticated encryption, signed artifact) without specifying versions â€" version decisions live here and are updated here as standards evolve. All choices must be configurable by versioned crypto profile rather than hard-coded, so a future update â€" TLS 1.4 becoming baseline, a PQ cipher graduating from hybrid to primary â€" requires changing a profile, not refactoring the protocol layer.

See the [Encryption in transit](#encryption-in-transit-by-path) and [Encryption at rest](#encryption-at-rest-by-location) tables for where each applies.

#### In transit

| Algorithm / Protocol                      | Applies to                                                                            | Notes                                                                  |
| ----------------------------------------- | ------------------------------------------------------------------------------------- | ---------------------------------------------------------------------- |
| TLS 1.3                                   | Operator â†' UI; UI â†' Mission API                                                   | Minimum version; TLS 1.2 fallback not permitted                        |
| AEAD â€" AES-256-GCM or ChaCha20-Poly1305 | Mission API â†" Gnat Agent (radio / Wi-Fi session); Maintenance workstation â†" Drone | Authenticated encryption; fresh per-session keys; rekeyed on reconnect |
| ML-KEM or hybrid KEM                      | All session key establishment                                                         | PQ or PQ-forward profile; negotiated via versioned crypto profile      |
| ML-DSA                                    | High-risk command object signatures; mission authorization artifacts                  | Object-level signing over and above the session                        |
| SHA-384 or stronger                       | Message integrity; audit chains                                                       | â€"                                                                    |

#### At rest

| Algorithm                             | Applies to                                                            | Notes                                                                   |
| ------------------------------------- | --------------------------------------------------------------------- | ----------------------------------------------------------------------- |
| AES-256-class â€" full-disk or volume | Drone filesystem; mission node filesystem                             | Primary at-rest protection layer on both hosts                          |
| AES-256-class â€" key wrap            | Per-data-class subkeys: credentials, logs, imagery                    | Separate wrapped subkeys; credential domain isolated from bulk data     |
| Hardware keystore                     | Drone credential store; mission node credential store                 | TPM / secure element preferred; software-encrypted keystore as fallback |
| ML-DSA                                | Firmware images; manifests; config bundles; device identity artifacts | Signed before storage; verified against allowlist before install        |
| SHA-384 or stronger                   | Artifact fingerprints; audit log integrity chains                     | â€"                                                                     |

---

## Key Hierarchy

```
Fleet Root
   |
   +-- Provisioning / Manufacturer Authority
   |
   +-- Mission Authority
   |
   +-- Update Signing Authority
   |
   +-- Device Identity Certificates / Credentials
```

**Fleet Root:** highest trust anchor; kept offline if possible; used rarely.

**Provisioning Authority:** signs or provisions device identity; used during onboarding and reprovisioning.

**Mission Authority:** authorizes mission-node or mission artifacts; uses shorter-lived credentials.

**Update Signing Authority:** signs firmware and config bundles.

**Device Identity:** unique per drone; never shared across drones.

---

## Key Lifecycle

**Generation:** generate unique identity material per drone; prefer hardware-backed key generation when available.

**Provisioning:** assign device identity during secure bring-up; bind drone ID to credential; record issuance event.

**Rotation:**

- Root and authority keys â€" very infrequent rotation with careful operational ceremony
- Device identity keys â€" rotate on reprovisioning, compromise, or lifecycle change
- Session keys â€" rotate frequently and automatically per session
- Operator and maintenance credentials â€" rotate on normal IAM schedule and immediately on role change

**Revocation:** the system must have a practical way to mark compromised drones, compromised operator credentials, retired drones, and replaced mission nodes. Revocation leads to denied future sessions, quarantine or limited mode if already deployed, and audit event generation.

---

## Device Onboarding

A clean onboarding flow is required. Each step must be completed before the drone is considered provisioned.

1. Assign unique hardware and asset ID
2. Generate or provision device identity
3. Bind identity to drone ID
4. Install baseline trusted software
5. Register device with fleet inventory
6. Verify first mutual-auth session succeeds
7. Record onboarding event

The same process applies to reprovisioning after compromise or repair. A reprovisioned drone should not carry over old credentials or old config state.

---

## Authorization Model

Authentication answers "who are you." Authorization answers "what may you do." A validly authenticated request is not automatically an authorized request.

### Authorization risk buckets

**Low-risk actions:** fetch status; read non-sensitive telemetry; request logs.

**Moderate-risk actions:** upload mission; start mission; HOLD; RTH.

**High-risk actions:** ARM; DISARM in flight; GEOFENCE_CHANGE; MAINTENANCE_ENABLE; FIRMWARE_INSTALL; wipe logs; DEVICE_REPROVISION.

High-risk actions require: signed command objects; short validity windows; explicit role claims; mission-state checks before execution.

---

## Command Security

### Channel-level protection

All commands travel over an authenticated encrypted session.

### Object-level protection

High-risk commands are also signed as standalone objects in addition to channel-level protection. This matters when messages are logged, relayed, retried, or handled across multiple services.

Commands requiring object-level signing: ARM; ABORT; RETURN_HOME override; GEOFENCE_CHANGE; MAINTENANCE_ENABLE; FIRMWARE_INSTALL; DEVICE_REPROVISION.

### Local policy checks

Even a valid signed command is checked against local policy before execution. Examples: reject maintenance mode while airborne; reject dangerous geofence shrink during a mission unless policy explicitly allows it; reject mission from an unauthorized mission authority.

---

## Secure Update Chain

A secure link is not enough if malicious code can run locally.

**Minimum goals:** signed firmware; signed configuration bundles; integrity verification before install; anti-rollback policy; version and signer validation.

**Better posture:** secure boot; measured boot and attestation later; update allowlist by signer and device class.

**Update flow:**

1. Update artifact is signed by authorized signer
2. Drone verifies signer against allowlist
3. Drone verifies version against anti-rollback rules
4. Drone stages the update
5. Drone installs under controlled conditions
6. Drone records audit event including signer identity, version, and outcome

**Anti-rollback:** monotonic version policy; minimum allowed version per component; rollback exceptions only under authorized maintenance workflow; audit every rollback-related event.

---

## Maintenance Security

Maintenance is often the back door. Controls:

- Maintenance role is separate from operator role
- Maintenance mode is disabled by default
- Enable requires explicit authenticated authorization
- No unaudited direct shell in normal operations
- All maintenance actions are logged
- Maintenance mode is rejected while airborne unless a narrowly defined emergency recovery policy explicitly allows it
- Direct maintenance connections must be closed before a mission begins (see [Network Topology](../architecture/network-topology.md))

---

## Encryption at Rest by Location

Physical theft is a realistic threat for any device that goes to the field. Every storage location that contains sensitive material must be protected independently â€" losing a drone should not expose the mission node's secrets, and losing removable media should not expose credentials.

| Location                          | What is stored                                                                               | Sensitivity   | Protection                                                                           | Key model                                                                                   | Notes                                                                                         |
| --------------------------------- | -------------------------------------------------------------------------------------------- | ------------- | ------------------------------------------------------------------------------------ | ------------------------------------------------------------------------------------------- | --------------------------------------------------------------------------------------------- |
| Drone â€" filesystem              | Mission bundles, image cache, telemetry logs, update packages                                | High          | Full-disk or volume encryption                                                       | Device-bound keys; wrapped by device identity material                                      | Physical theft is the primary threat; unencrypted storage makes all other controls irrelevant |
| Drone â€" credential store        | Device identity keys, session state, provisioning material                                   | Critical      | Encrypted; hardware-backed where platform supports it                                | Hardware keystore (TPM / secure element) preferred; software-encrypted keystore as fallback | Compromise of these keys enables identity theft and fleet pivot                               |
| Mission node â€" filesystem       | Mission definitions, telemetry archives, images, logs, certificate material, operator tokens | High          | Full-disk or volume encryption; separate subkeys per data class where practical      | Separate wrapped subkeys for credentials vs logs vs imagery                                 | The most target-rich host in the system; also the most infrastructure-capable                 |
| Mission node â€" credential store | Fleet trust anchors, mission authority credentials, operator session tokens                  | Critical      | Encrypted; access restricted to mission node process; hardware-backed where feasible | Separate key domain from mission data                                                       | Compromise here affects the whole fleet                                                       |
| Exported / removable media        | Logs, imagery, mission archives                                                              | Mediumâ€"High | Encrypted archive before offload or transfer                                         | Export key derived from mission node keys or a dedicated export credential                  | Treat as sensitive regardless of apparent content; do not export plaintext                    |
| Staged update artifacts           | Firmware images, config bundles                                                              | High          | Signed artifacts; integrity verified before install; staging area write-protected    | Verified against signer allowlist before staging                                            | The staging area must not allow unsigned artifact injection even locally                      |
| Audit logs                        | Security events, mission events, command history                                             | Medium        | Append-oriented; tamper-evident where practical; exported with integrity protection  | Tied to drone ID and mission ID; integrity chain where feasible                             | Required for incident reconstruction; must not be silently wipeable                           |

### Separation of protection domains

Credential compromise should not automatically expose imagery. Imagery exposure should not expose credentials. Where full separation is not feasible at Tier 0, the design should at minimum not co-locate credentials and bulk data in a single unprotected store. Wrapped subkeys per data class make it possible to rotate or revoke one domain without affecting others.

---

## Navigation Trust

A drone can be manipulated by false positioning information even if command links are encrypted. GNSS trust is treated as a security and safety concern, not just a flight-quality concern.

Controls: cross-check GNSS with IMU, barometer, and expected motion; flag impossible movement jumps; geofence enforcement is independent of remote approval; degrade mission behavior when navigation confidence falls; local hold, RTH, or land policies when trust drops below threshold.

See [RF Resilience](../architecture/rf-resilience.md) for the full navigation confidence state model.

---

## Communications Loss Behavior

A secure system must not become unsafe when links fail. If mission-node trust or communications degrade:

- Maintain current local policy
- Stop accepting new risky commands if trust cannot be validated
- Continue safe local mission only if policy allows
- Otherwise hold, RTH, or land according to mission profile

The drone never requires cloud or mission-node reachability to remain safe. This is the security expression of the invariant stated in [Data and Control Planes](../architecture/data-control-planes.md).

---

## Audit and Logging

Security-relevant events are logged on both mission node and drone. Required events:

- Device onboarding and reprovisioning
- Session establishment and failure
- Credential rejection
- Revocation and quarantine events
- Mission authorization acceptance and rejection
- High-risk command execution and rejection
- Update install attempts and outcomes
- Anti-rollback rejection
- Maintenance mode enable and disable
- Navigation trust degradation
- GNSS spoof suspicion
- Secure boot or integrity failures if available

Logs are timestamped, tied to drone ID and mission ID, append-oriented where possible, exported securely, and tamper-evident where practical.

---

## Security Tiers

Security capabilities are added in stages as the project matures.

**Tier 0 â€" Good baseline security:**
unique device IDs; mutual auth; encrypted transport; encrypted storage; replay protection; signed firmware and config; basic role separation; security event logs.

**Tier 1 â€" Stronger operational posture:**
hardware-backed key storage where feasible; signed high-risk command objects; practical revocation and quarantine workflow; stronger maintenance controls; anti-rollback enforcement; operator MFA on mission node access.

**Tier 2 â€" PQ-forward posture:**
PQ or hybrid KEM profile for sessions; PQ signatures for firmware, manifests, and device identity artifacts; explicit crypto profile negotiation and versioning; better key inventory and lifecycle tooling.

**North Star:**
secure and measured boot; hardware root of trust; attestation; HSM-backed fleet signing; transparency-style audit for release promotion; stronger navigation integrity cross-checking; formal incident response and key-rotation ceremony.

---

## First-Swarm Security Checklist

Before field operations, the system should be able to demonstrate:

- [ ] Each drone has a unique identity
- [ ] A rogue mission node is rejected
- [ ] Mission-node to drone sessions are encrypted
- [ ] Commands are protected from replay
- [ ] Logs and images are protected at rest
- [ ] Unauthorized firmware is rejected
- [ ] Rollback is blocked or audited
- [ ] A compromised drone can be revoked or quarantined
- [ ] Dangerous commands require stronger controls
- [ ] The drone stays safe if comms fail
- [ ] Navigation trust is monitored, not blindly assumed
