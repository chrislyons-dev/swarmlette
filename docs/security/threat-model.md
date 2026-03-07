[â† Docs](../README.md)

# Threat Model

The system cannot be secure if the team cannot agree on what it is protecting, from whom, and under what assumptions. This document defines the practical threat model for the swarm system â€" not an exhaustive universe of theoretical attacks, but the threats most likely to matter in practice for a 2â€"3 drone system operating in the field.

Read this alongside [Security Architecture](./security-architecture.md), [Security Requirements](./security-requirements.md), [Network Topology](../architecture/network-topology.md), and [RF Resilience](../architecture/rf-resilience.md).

---

## Security and Safety Goals

The system should preserve the following properties even under stress or attack.

**Mission control:** only authorized parties can command the swarm; commands cannot be silently modified in transit; stale or replayed commands are rejected; mission ownership and sector assignment remain clear.

**Device integrity:** drones run authorized software and configuration; firmware rollback is blocked or explicitly controlled; compromised devices can be revoked or quarantined.

**Data protection:** stored logs, images, and mission data are protected; credentials are not exposed casually.

**Image trust:** captured imagery and metadata are provenance-bound and integrity-verifiable; low-confidence navigation captures are explicitly labeled and not silently treated as equivalent to trusted captures.

**Operational resilience:** the swarm fails safe when communications degrade; one compromised or faulty drone does not automatically compromise the whole swarm; navigation trust is monitored, not blindly assumed; operators can explain what happened after an incident.

**Human factors:** maintenance access is controlled; mistakes are visible and recoverable; field procedures reduce accidental self-inflicted failures.

---

## What We Are Protecting

**Control authority** â€" the ability to send commands such as ARM, start mission, HOLD, ABORT, RTH, change geofence, or enable maintenance mode. If an attacker controls commands, they effectively hijack behavior.

**Device identity and trust material** â€" per-drone credentials, mission-node credentials, update-signing trust anchors, provisioning records, and revocation status. If identity breaks, trust in the whole system breaks.

**Firmware and configuration integrity** â€" flight software, gnat-agent software, configs, update artifacts, and policy bundles. Malicious or outdated software can bypass communication-layer protections.

**Mission data** â€" sector assignments, waypoints, mission parameters, geofences, mission IDs, and operator intent. Tampering here can change behavior without obvious direct command injection.

**Logs, images, and telemetry history** â€" event logs, mission replay data, image metadata, collected imagery, and fault timelines. These support operations, debugging, and incident response.

**Navigation confidence** â€" GNSS-derived position, heading, timing, sensor consistency, and motion trust. A drone can be manipulated through false position or time information even if command links are encrypted.

---

## Adversaries and Threat Sources

**Casual local attacker:** can observe traffic, attempt Wi-Fi connections, use commodity RF tools, and attempt replay or obvious spoofing. Motivations are curiosity, mischief, or opportunistic interference.

**Determined technical attacker:** can study system behavior, craft malicious traffic, target maintenance workflows, attempt GNSS spoofing or protocol abuse, and potentially pivot from one compromised device. Motivations include theft of capability, sabotage, targeted disruption, or data theft.

**Insider or authorized user gone wrong:** has legitimate access to some systems and understands procedures. May make mistakes or intentionally misuse access â€" negligence and convenience shortcuts are the more common forms.

**Physical thief or device possessor:** obtains a drone, mission node, removable storage, or maintenance laptop. Can inspect storage offline or attempt reflashing or credential extraction.

**Environmental or accidental threat source:** not a malicious attacker, but RF interference, weak GPS reception, operator confusion, wrong config deployment, battery issues, or hardware drift between drones. These often look like attacks until proven otherwise.

---

## Threat Assumptions

**Assumptions that hold:** the first swarm is not operating in a military-grade contested environment; the mission node is the control hub and runs locally on the operator ground station (local containerized services); strong cryptography is available in software even if hardware-backed trust is not universal; field operators can follow disciplined procedures; logs can be collected and reviewed after tests.

**Assumptions that do not hold:** being physically nearby does not make a device trustworthy; internal networks are not safe by default; encrypted transport alone does not prevent hijack; GNSS is not always truthful; one successful test does not mean the system is robust; future upgrades will not arrive cleanly without planning for crypto agility and key lifecycle now.

---

## Threat Scenarios

### T1 â€" Rogue Mission Node Impersonation

An attacker impersonates the mission node and sends valid-looking commands to one or more drones. Impact: direct command hijack, mission disruption, unsafe behavior if accepted.

Mitigations: mutual authentication between mission node and each drone; per-device trust anchors; reject commands from unauthenticated nodes; signed high-risk command objects for dangerous actions.

Residual: weak provisioning or trust-anchor handling undermines all of this. Maintenance shortcuts can accidentally trust the wrong node.

---

### T2 â€" Replay of Old Commands

An attacker captures valid traffic and replays old commands such as ARM, RTH, or old mission uploads. Impact: unexpected state changes, mission confusion, unsafe operations if stale commands are accepted.

Mitigations: message IDs; sequence numbers and counters; timestamps or bounded time windows; replay cache on drone and mission node; short-lived mission authorization artifacts.

Residual: poor time synchronization or bad state handling can create replay bugs even without an attacker.

---

### T3 â€" Message Tampering in Transit

Traffic is modified between mission node and drones. Impact: corrupted mission data, false telemetry, stealthy change in operator understanding, potentially unsafe drone behavior.

Mitigations: authenticated encryption in transit; integrity-protected payloads; object-level signatures for sensitive commands; per-session keys; rekey on reconnect and mission transitions.

Residual: implementation mistakes in protocol handling can still allow acceptance of malformed data.

---

### T4 â€" Compromised Drone Credential

An attacker steals or extracts credential material from one drone and uses it to impersonate that drone. Impact: false telemetry, false participation in mission logic, possible pivot into trusted workflows.

Mitigations: unique per-device identity; hardware-backed key storage where feasible; revocation and quarantine workflow; short-lived sessions; no shared credentials across drones.

Residual: if credential theft goes undetected, false identity may look normal at first.

---

### T5 â€" Shared Secret / Fleet-Wide Secret Exposure

A single shared password, key, or maintenance secret is leaked or guessed. Impact: broad compromise, trivial lateral movement, inability to isolate one compromised device.

Mitigations: no single fleet-wide shared control secret; mutual auth with per-device credentials; role-separated credentials; independent rotation of operator and maintenance credentials.

Residual: convenience shortcuts during bring-up are a common source of this exact risk.

---

### T6 â€" Malicious or Unauthorized Firmware Install

An attacker or careless insider installs modified, unsigned, or incorrect firmware or configuration. Impact: stealthy persistent compromise, safety logic bypass, credential theft, false telemetry, later mission hijack.

Mitigations: signed firmware; signed config bundles; update signer allowlist; secure update path; anti-rollback; maintenance role separation; audit all install attempts and outcomes.

Residual: direct hardware reflashing or insecure boot chain can bypass software-level controls.

---

### T7 â€" Firmware Rollback to Known-Vulnerable Version

An attacker installs an older but correctly signed image with a known weakness. Impact: reintroduction of old vulnerabilities, compromise disguised as normal update activity.

Mitigations: anti-rollback policy; monotonic versioning; minimum allowed version enforcement; audit rollback attempts; controlled rollback exceptions only.

Residual: emergency recovery workflows can accidentally create rollback loopholes if poorly designed.

---

### T8 â€" Unauthorized Maintenance Access

An attacker or insider uses a maintenance interface, local shell, debug port, or maintenance mode to change behavior or extract secrets. Impact: credential theft, firmware modification, log tampering, hidden persistent changes.

Mitigations: maintenance mode disabled by default; explicit enable window; strong mutual auth; separate maintenance role; no unaudited direct shell in normal operation; log maintenance entry, exit, and actions; reject maintenance mode while airborne.

Residual: physical possession raises risk sharply if local debug interfaces are left open.

---

### T9 â€" Mission Data Tampering

Sector assignments, waypoints, or geofences are altered before or during use. Impact: drones fly wrong sectors, unsafe routing, confusing coverage gaps, hidden mission corruption.

Mitigations: mission upload validation; authenticated encrypted transport; signed mission authorization artifacts; explicit mission ID and sector ownership tracking; log accepted mission hash or fingerprint.

Residual: operator mistakes can produce similar symptoms â€" observability matters.

---

### T10 â€" Sensitive Data Exposure at Rest

A stolen drone, mission node, SD card, or exported archive reveals logs, images, credentials, or missions. Impact: privacy exposure, mission intelligence leakage, credential compromise, easier follow-on attacks.

Mitigations: encrypted storage; device-bound or wrapped keys; separate protection domains for credentials versus logs versus images; secure export procedures; limit what is stored locally and for how long.

Residual: once a device is physically stolen, weak storage handling becomes very painful very fast.

---

### T11 â€" Telemetry or Log Forgery

An attacker injects or alters telemetry to make the operator believe the swarm is behaving differently than it is. Impact: delayed response to problems, false mission success belief, easier concealment of compromise.

Mitigations: authenticated telemetry sessions; identity-bound logging; cross-check telemetry with mission state and local logs; anomaly detection for impossible state transitions.

Residual: if operator tooling trusts one source too much, spoofed telemetry can still mislead.

---

### T12 â€" GNSS Spoofing / Navigation Manipulation

False positioning or timing data is introduced to mislead drones. Impact: path drift, wrong sector coverage, geofence risk, controlled redirection without breaking link crypto.

Mitigations: sensor cross-checks; impossible-motion detection; navigation confidence state; geofence enforcement independent of remote approval; degraded-mode behavior when trust drops; local hold, RTH, or land policy.

Residual: strong spoofing detection is hard â€" some events may look like ordinary GPS weirdness at first.

---

### T13 â€" RF Jamming / Link Denial

Radio links are degraded or denied intentionally or accidentally. Impact: loss of operator visibility, loss of command path, mission interruption, confusion if multiple links behave differently.

Mitigations: local lost-link behavior; multiple comms paths over time; message-class routing; health monitoring per link; reduced dependency on continuous fine-grained control.

Residual: jamming is primarily an availability problem, not a confidentiality or integrity problem â€" managed rather than solved.

---

### T14 â€" Operator Credential Theft

An attacker steals operator credentials or session tokens and uses them to access the mission node. Impact: unauthorized mission control, abuse of monitoring and exported logs, dangerous command issuance.

Mitigations: MFA for operator access as maturity grows; short-lived sessions; least privilege; explicit operator roles; session logging; lockout and revocation path.

Residual: if operator access is too broad, one stolen account can still do too much.

---

### T15 â€" Mission Node Compromise

The mission node itself is compromised through malware, misconfiguration, exposed services, or stolen credentials. Impact: central control collapse, false missions, false telemetry aggregation, log tampering, broad pivot opportunity.

Mitigations: hardening of mission node; strong auth and least privilege; separate roles and credentials; signed high-risk command objects; encrypted storage; audit logging; quarantine workflow; drones enforce local policy rather than blindly obeying everything.

Residual: because the mission node is central, compromise here is one of the highest-impact scenarios.

---

### T16 â€" One Drone Compromises the Swarm Laterally

A compromised gnat tries to impersonate the mission node, attack peers, or poison shared data. Impact: fleet-wide disruption, false telemetry, confusion in mission state, increased blast radius.

Mitigations: no peer trust by default; mission node remains authoritative; per-device credentials; no shared secrets across drones; strict authorization checks; quarantine workflow; controlled maintenance topology.

Residual: future peer-to-peer features increase this risk if introduced carelessly.

---

### T17 â€" Provisioning or Configuration Mistake

A drone is provisioned with the wrong identity, duplicate ID, wrong cert, wrong radio config, or wrong sector defaults. Impact: identity collision, command routing confusion, audit ambiguity, dangerous operator misunderstanding.

Mitigations: formal onboarding process; stable config registry; versioned config; identity verification during bring-up; field checklist confirmation; reject duplicate active identities.

Residual: very likely in early-stage systems unless discipline is built in from the start.

---

### T18 â€" Unsafe Human Shortcut

A developer or operator bypasses auth, reuses credentials, disables checks, or opens direct maintenance access for testing. Impact: undermines security model, creates hidden paths attackers can reuse, turns temporary hacks into permanent risk.

Mitigations: documented bring-up procedures; role separation; audit logging; visible maintenance mode; code review of security bypasses; explicit dev/test profiles instead of silent disabling.

Residual: one of the most realistic threats in early projects.

---

## Threat Summary

| ID  | Threat                          | Main Impact                    | Priority    |
| --- | ------------------------------- | ------------------------------ | ----------- |
| T1  | Rogue mission node              | Command hijack                 | High        |
| T2  | Replay attacks                  | Stale/unsafe commands          | High        |
| T3  | Message tampering               | False control/data             | High        |
| T4  | Compromised drone credential    | Impersonation / pivot          | High        |
| T5  | Shared secret exposure          | Fleet-wide compromise          | High        |
| T6  | Unauthorized firmware install   | Persistent compromise          | High        |
| T7  | Firmware rollback               | Reintroduced weakness          | Medium-High |
| T8  | Unauthorized maintenance access | Hidden control / theft         | High        |
| T9  | Mission data tampering          | Wrong routes / unsafe behavior | High        |
| T10 | Data exposure at rest           | Privacy / intel leak           | Medium-High |
| T11 | Telemetry forgery               | Operator deception             | High        |
| T12 | GNSS spoofing                   | Navigation hijack              | High        |
| T13 | RF jamming / denial             | Availability loss              | Medium-High |
| T14 | Operator credential theft       | Unauthorized mission control   | High        |
| T15 | Mission node compromise         | Central control collapse       | Very High   |
| T16 | Lateral spread from one drone   | Wider compromise               | Medium-High |
| T17 | Provisioning / config mistake   | Identity confusion             | High        |
| T18 | Unsafe human shortcut           | Silent systemic weakness       | High        |

---

## Priority Risks for the First Swarm

The threats most important to address before the first 2â€"3 drone build:

1. **T15** â€" Mission node compromise: central, high-impact, hard to recover from
2. **T1** â€" Rogue mission node impersonation: undermines the entire control model
3. **T6** â€" Unauthorized firmware or config install: persistent and silent
4. **T2 and T3** â€" Replay and tampering: foundational protocol hygiene
5. **T12** â€" GNSS spoofing and navigation trust: the one attack that bypasses crypto
6. **T17 and T18** â€" Config mistakes and human shortcuts: most likely to happen first
7. **T8** â€" Maintenance abuse: the back door that operational pressure opens
8. **T10** â€" Storage exposure: hardware theft risk is real

---

## Mitigation Mapping

Controls that reduce multiple threats at once.

**Unique per-device identity** â€" reduces T1, T4, T5, T16, T17.

**Mutual authentication** â€" reduces T1, T3, T11, T14, T15.

**Encrypted transport with replay protection** â€" reduces T2, T3, T11.

**Signed firmware and config plus anti-rollback** â€" reduces T6, T7, T18.

**Role separation and maintenance controls** â€" reduces T8, T14, T18.

**Encrypted storage** â€" reduces T10, and limits fallout from T4 and T14.

**Mission node hardening** â€" reduces T14, T15, and indirect risk to the whole fleet.

**Navigation trust monitoring** â€" reduces T12, and improves diagnosis of environmental issues.

**Strong onboarding and config registry** â€" reduces T17, T18, and many operator confusion cases.

---

## Residual Risk Themes

**Availability remains hard.** Link-loss impact can be reduced but not all denial scenarios eliminated.

**Physical compromise is always ugly.** Encryption and secure boot help, but stolen hardware still raises real risk.

**Human shortcuts can bypass elegant design.** Operational discipline matters as much as crypto in early systems.

**Navigation trust is probabilistic.** Spoof detection is not a magic binary switch.

**Mission node remains a crown jewel.** Its blast radius can be reduced, but it is still central to the architecture.

---

## Detection and Response

The threat model covers prevention but also detection and response.

**Detect:** unknown or duplicate identity attempts; repeated failed mutual-auth attempts; replay-window violations; unexpected mission authority; unexpected maintenance enable; update signer mismatch; rollback attempts; anomalous navigation jumps; sudden role or account changes; drone identity appearing on the wrong link or address.

**Respond:** reject and log; quarantine a drone; revoke a credential; force maintenance review; mark mission node untrusted; terminate session and require re-auth; stop accepting high-risk commands; hold, RTH, or land according to policy.

---

## First-Swarm Threat-Readiness Checklist

Before fielding the first swarm:

- [ ] Each drone can reject a rogue mission node
- [ ] Each drone can reject replayed commands
- [ ] Dangerous commands are narrow and auditable
- [ ] Unsigned or rolled-back software is blocked
- [ ] One compromised drone can be isolated
- [ ] Logs and images are protected at rest
- [ ] GNSS anomalies trigger reduced trust behavior
- [ ] Mission-node operator accounts are controlled and logged
- [ ] Maintenance access is explicit and visible
- [ ] Config mistakes can be detected before flight
- [ ] The team can explain what happened after a bad run

---

## Implementation Phases

**Phase 1 (now):** unique device identity; mutual auth; replay protection; encrypted storage; signed firmware and config; anti-rollback hooks; basic mission-node hardening; config registry and onboarding discipline; maintenance controls; audit logging.

**Phase 2 (next):** signed high-risk command objects; revocation and quarantine workflows; operator MFA; hardware-backed key storage where feasible; navigation trust heuristics and alarms.

**Phase 3 (later):** PQ or hybrid session establishment in production path; PQ signature profile rollout; attestation and measured boot; stronger fleet PKI tooling; more formal anomaly detection.
