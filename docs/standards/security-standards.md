[â† Standards](./README.md)

# Security Standards

> Default-deny. Validate at the edge. Least privilege everywhere. Automate the checks.

This document covers API contracts, zero-trust controls, injection prevention, authorization, and CI security gates. It assumes the [Code Style](./code-style.md) doc for typing, validation libraries, and monorepo layout.

---

## 1. API & Protocol Contracts

Every field must have explicit bounds:

- Strings: `minLength`, `maxLength`, `pattern` (anchored â€" avoid catastrophic backtracking).
- Numbers: `minimum` / `maximum`.
- Arrays: `maxItems`.
- Objects: `additionalProperties: false` unless justified.
- IDs must be UUID/ULID format. Pagination capped at `limit <= 100`.
- File uploads: restrict `contentMediaType`, `maxContentLength`, and extension allowlist.

Example (OpenAPI 3.1):

```yaml
components:
  schemas:
    UUIDv4:
      type: string
      minLength: 36
      maxLength: 36
      pattern: "^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$"
    PageQuery:
      type: object
      additionalProperties: false
      properties:
        limit: { type: integer, minimum: 1, maximum: 100, default: 25 }
        cursor: { type: string, maxLength: 128 }
```

Protocol schemas live in `protocol/schemas/` as the single source of truth. Every message envelope carries: `protocol_version`, `message_id`, `timestamp`, `sender_identity`, `mission_id`. Generated Python/TypeScript/Rust bindings are derived from these schemas â€" CI fails if bindings are stale.

**CI gate:** OpenAPI security linter must pass. Fails on missing bounds, unanchored regex, unbounded arrays/strings, or unjustified `additionalProperties: true`.

---

## 2. Zero-Trust Controls

The network is not trusted. Every hop is authenticated and authorized.

- **User to edge:** OIDC with scopes mapped to roles, short TTL tokens, rotation.
- **Service to service:** mTLS or signed JWT. Enforce `aud`, `iss`, `sub`, `exp`, `nbf`. Rotate JWKs.
- **Gnat agent identity:** each drone has a provisioned identity. The mission node verifies identity before accepting any command or telemetry. Unknown or unverifiable identities are rejected, not ignored.
- **Least privilege IAM:** per-service roles scoped to specific data sets and actions.
- **Policy as code:** authorization rules are explicit and centralized. Deny by default.
- **Rate limiting:** per-principal and per-IP, token bucket, exponential backoff on repeated failures.
- **Secrets:** managed store, envelope encryption. No secrets in logs, code, or config files. Secret scanning runs in CI via gitleaks.

---

## 3. Injection & Deserialization Defenses

- **SQL/NoSQL:** parameterized queries only; strict type mapping; whitelist column names.
- **Command/OS:** pass arguments as arrays; normalize and canonicalize paths before use.
- **Templates:** auto-escape by default; no code execution context.
- **JSON/YAML:** safe loaders; disable polymorphic deserialization.
- **Path traversal:** deny `..`; fix a document root; validate extensions and MIME type.
- **SSRF:** default-deny egress; explicit host allowlist; block link-local and metadata IP ranges.
- **XSS/Headers:** CSP, X-Content-Type-Options, Referrer-Policy, X-Frame-Options, SameSite cookies, strict CORS.

Node (Hono/Express) header example:

```ts
import helmet from "helmet";
app.use(
  helmet({
    contentSecurityPolicy: { useDefaults: true },
    referrerPolicy: { policy: "no-referrer" },
  }),
);
```

---

## 4. Transport, Storage, and Key Management

- TLS everywhere. HSTS on any public-facing endpoints.
- At rest: SSE-KMS or equivalent; encrypt sensitive fields before persistence using envelope keys.
- Key rotation is automated; systems support dual-read during rotation windows.
- Backups are encrypted and access-logged.

---

## 5. Authorization Rules

- Every resource check must include: tenant/owner, scope, and data sensitivity.
- Pagination and search results are restricted by principal â€" do not leak cross-tenant counts or IDs.
- Soft deletes are not readable via normal queries. Hard deletes generate an audit record.
- Maintenance commands (e.g., disarm while airborne) are blocked by policy when the vehicle is in flight. These are tested as security-negative cases in CI.

---

## 6. Logging, Audit, and Privacy

- Structured logs (JSON) with correlation IDs on every request and command.
- Log at the edge; do not log inside domain logic.
- Redact PII and secrets at the logger â€" never after the fact.
- Immutable audit trail: who did what, to which entity, when (append-only store).
- Short TTL by default on retained data unless a specific requirement justifies longer retention.

---

## 7. Supply Chain & CI Security

- **SCA:** `pip-audit` (Python), `pnpm audit` (TypeScript), `cargo-audit` (Rust). Fail on high-severity findings unless explicitly allow-listed with a documented reason.
- **SAST:** ruff with security rules (Python), ESLint security rules (TypeScript), `cargo clippy -D warnings` (Rust).
- **Secret scanning:** gitleaks runs as a pre-commit hook on staged files and as a CI step on every PR.
- **SBOM:** generate CycloneDX/SPDX on each release artifact.
- **Signed commits:** strongly recommended; required on `main` branch.

---

## 8. Conventional Commits

Use Conventional Commits for all changes:

```
feat:     new capability
fix:      bug correction
perf:     performance improvement
refactor: no behavior change
docs:     documentation only
chore:    tooling, config, dependencies
test:     tests only
build:    build system changes
ci:       CI workflow changes
```

Breaking changes: use `feat!:` or add `BREAKING CHANGE:` in the footer.

Commitlint is enforced via a pre-commit hook â€" configured in `.pre-commit-config.yaml`, not via Husky.

---

## 9. GitHub Actions â€" CI Security

Every PR triggers:

- `security-tests` â€" negative auth tests, replay rejection, expired cert rejection, maintenance-while-airborne rejection.
- Secret scan step in `quality-python` and `quality-typescript` workflows.
- SCA audit steps in all language-quality workflows.
- Generated-type drift check in `api-contract-tests`.

Nightly `extended-security-regression` runs heavier scenarios: malformed message corpus, protocol boundary fuzzing, larger threat-scenario suite.

Workflow permissions: `contents: read` by default. Elevated permissions are scoped to the specific job that needs them.

---

## 10. Branch Protection

- No direct push to `main`.
- All required PR checks must pass before merge: `quality-python`, `quality-typescript`, `quality-rust`, `api-contract-tests`, `integration-tests`, `playwright-smoke`, `security-tests`.
- At least one reviewer required. CODEOWNERS enforced for protocol schema changes.
- Squash merge; no force-push; auto-delete merged branches.
- Release tags only from green `main`.

---

## 11. Security Done Checklist

Before a PR with security-relevant changes is merged:

- [ ] Schema updated with bounds, anchored regex, `additionalProperties: false`.
- [ ] Edge validation mirrors schema (zod / pydantic).
- [ ] AuthZ checks include identity, scope, resource, and sensitivity.
- [ ] Rate limits applied to the new endpoint or command path.
- [ ] Errors are typed; no sensitive data in error messages.
- [ ] Logs are structured with correlation IDs; PII redacted.
- [ ] Tests: unit + integration; security-negative cases cover the new path.
- [ ] SAST/SCA clean; secret scan passes.
- [ ] Docs updated; rollback path noted.
