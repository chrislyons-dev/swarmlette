[← Docs](../README.md)

# Operational Playbooks

These playbooks turn security posture into repeatable response steps.

Read this alongside [Threat Model](./threat-model.md), [Security Architecture](./security-architecture.md), and [Data and Control Planes](../architecture/data-control-planes.md).

---

## PB-1 Rogue Mission Node Attempt

### Trigger

- Drone reports failed mutual-auth from unknown mission-node identity.
- Duplicate mission-node identity appears from unexpected endpoint.

### Response

1. Reject session and log identity fingerprint.
2. Quarantine affected drone links until operator review.
3. Confirm active mission-node trust anchor set.
4. Reissue mission-node credentials if compromise is suspected.

---

## PB-2 Replay Storm on Command Channel

### Trigger

- Rising replay-window rejections for high-risk command objects.
- Repeated command IDs/timestamps outside validity windows.

### Response

1. Maintain reject-by-default replay behavior.
2. Increase transport/session monitoring on affected link.
3. Rotate session keys and re-establish mutual-auth channel.
4. Confirm command validity-window policy still enforced.

---

## PB-3 GNSS Anomaly / Spoof Suspicion

### Trigger

- Navigation confidence degradation and impossible-motion flags.
- Divergence between GNSS and inertial/expected motion checks.

### Response

1. Transition drone to configured safe degraded behavior (HOLD/RTH/LAND).
2. Mark operator UI state as degraded with explicit confidence status.
3. Preserve navigation anomaly events for post-mission review.
4. Continue mission only under explicit operator policy override.

---

## PB-4 Compromised Drone Credential

### Trigger

- Identity misuse, duplicate identity events, or confirmed theft/extraction.

### Response

1. Revoke compromised device credential.
2. Quarantine compromised drone from mission sessions.
3. Reprovision identity using onboarding workflow.
4. Review neighboring mission logs for lateral impact.

---

## PB-5 Mission Node Compromise

### Trigger

- Confirmed unauthorized control-path activity on mission node.
- Suspicious update/auth/config events with central blast radius.

### Response

1. Halt high-risk command issuance.
2. Move swarm to safe local policy mode.
3. Rotate mission-node credentials and operator sessions.
4. Re-establish trust with verified mission-node build and keys.
5. Run incident timeline reconstruction from append-oriented logs.

---

## PB-6 Image Provenance or Integrity Anomaly

### Trigger

- Image artifact hash mismatch.
- Metadata rewritten after capture without authorized event chain.
- Capture tagged with low nav-confidence but treated as trusted downstream.

### Response

1. Quarantine affected image artifacts from operational decision paths.
2. Reconstruct provenance from mission ID, drone ID, and capture event logs.
3. Mark confidence status explicitly in operator outputs and exports.
4. If systemic, rotate signing/integrity keys and review capture pipeline controls.

---

## Closure Criteria

An incident is closed only when:

- compromised identities are revoked/reprovisioned,
- trust anchors and sessions are rotated as required,
- affected missions are reconciled,
- and the response timeline is documented with follow-up actions.
