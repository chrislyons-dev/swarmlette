[â† Standards](./README.md)

# Monorepo Practices

> One canonical contract source, not three hand-maintained copies.

This document covers the repo structure, workspace setup, package layout conventions, shared schema strategy, and the principles behind them.

---

## 1. Why a Monorepo

The hard parts of this project cross subsystem boundaries. Protocol schemas, mission contracts, and auth models are shared between the mission node (Python + TypeScript) and the gnat agent (Python, eventually Rust). A monorepo keeps these dependencies explicit and close together.

A polyrepo structure would push schema drift, deployment coordination, and cross-subsystem testing into external glue. For a small team building safety-sensitive software, that cost is not worth it.

---

## 2. Repo Layout

```
mission-node/
  planner-py/     Python: mission planning, sector assignment, swarm coordination
  api-ts/         TypeScript: HTTP/WebSocket API, auth middleware
  ui-ts/          TypeScript: operator map, telemetry dashboard, mission editor
gnat-agent/
  python/         Python: drone companion-computer agent
  rust/           Rust: hardened secure comms agent (reserved for later)
protocol/
  schemas/        Canonical message contracts (source of truth)
  python/         Generated Python models
  typescript/     Generated TypeScript types
  rust/           Generated Rust structs
cv/python/        Image ingest, detection experiments, offline evaluation
tools/
  python/         Python developer and operator support scripts
  ts/             TypeScript developer and operator support scripts
configs/          Versioned drone, mission, and environment config
test-data/        Fixtures, protocol payloads, simulated telemetry
docs/             Architecture, behavioral, standards, ADR documentation
```

Generated bindings (`protocol/python/`, `protocol/typescript/`, `protocol/rust/`) are gitignored. They are regenerated from `protocol/schemas/` at build time.

---

## 3. Three Workspace Files

Three workspace files coexist at the repo root without conflict:

**`pnpm-workspace.yaml`** â€" TypeScript packages:

```yaml
packages:
  - mission-node/api-ts
  - mission-node/ui-ts
  - tools/ts
```

**`pyproject.toml`** â€" Python packages (uv workspace):

```toml
[tool.uv.workspace]
members = ["mission-node/planner-py", "gnat-agent/python", "cv/python", "tools/python"]
```

**`Cargo.toml`** â€" Rust crates:

```toml
[workspace]
members = ["gnat-agent/rust", "protocol/rust"]
resolver = "2"
```

`just` orchestrates all three from a single `justfile` at the root. No one language ecosystem owns the root commands.

---

## 4. Root Commands

All common tasks run from the repo root via `just`. Per-package commands (`pnpm --filter`, `uv run --package`, `cargo -p`) are used for targeted work but are not the daily driver.

```
just bootstrap     # verify node, pnpm, uv, cargo, just versions
just format        # ruff format + prettier + cargo fmt
just format-check  # check only, no writes
just lint          # ruff check + eslint + cargo clippy
just typecheck     # mypy + tsc --noEmit
just test-unit     # pytest (unit) + vitest + cargo test
just test-api      # API/contract tests
just test-integration
just test-security
just test-e2e      # Playwright smoke
just test-sitl     # SITL/simulation (nightly)
just audit         # pip-audit + pnpm audit + cargo-audit
just verify        # full pre-push gate
just verify-full   # verify + sitl + full E2E
```

`just verify` is the pre-push gate. If it passes locally, it should pass in CI.

---

## 5. Protocol Schema Strategy

Protocol schemas in `protocol/schemas/` are the single source of truth for all shared message contracts. Every generated model (Python, TypeScript, Rust) is derived from these schemas.

The reason for this: the mission node and gnat agent must agree on message shapes precisely. Separate hand-maintained models diverge. A schema-first approach makes divergence a build failure instead of a runtime surprise.

CI enforces this via `api-contract-tests`: generated bindings are regenerated and compared against the committed versions. If they differ, the workflow fails. This means the schema and its bindings are always in sync at HEAD.

Every message envelope carries these fields:

| Field              | Purpose                                           |
| ------------------ | ------------------------------------------------- |
| `protocol_version` | Schema version; receivers reject unknown versions |
| `message_id`       | UUID; deduplication and audit                     |
| `timestamp`        | ISO 8601 UTC; replay detection window             |
| `sender_identity`  | Provisioned drone or node identity                |
| `mission_id`       | Active mission scope                              |

---

## 6. Package Layout Conventions

### Python packages

```
src/
  <package_name>/
    models/       typed boundary objects
    services/     core domain logic
    adapters/     MAVLink, storage, etc.
    transport/    protocol send/receive abstractions
    security/     auth/validation helpers
tests/
pyproject.toml
README.md
```

### TypeScript API package (`api-ts`)

```
src/
  app/
  routes/
  services/
  models/
  auth/
  transport/
tests/
package.json
tsconfig.json
```

### TypeScript UI package (`ui-ts`)

```
src/
  app/
  pages/
  components/
  features/
  hooks/
  models/
tests/
package.json
tsconfig.json
```

Keep protocol types in `models/` or imported from the generated bindings in `protocol/typescript/`. Do not bury shared types inside component files.

---

## 7. Configs and Test Data

`configs/` holds versioned drone, mission, and environment configuration. Treat it as code: reviewed, versioned, and validated against schemas where possible. Do not store secrets here.

`test-data/` holds fixtures, simulated telemetry streams, and replay test vectors. Keep it curated â€" it is a testing resource, not a junk drawer.

---

## 8. Adding a New Package

1. Create the directory under the appropriate subsystem folder.
2. Add a minimal `pyproject.toml`, `package.json`, or `Cargo.toml` following the conventions in existing packages.
3. Register it in the appropriate workspace file (`pyproject.toml`, `pnpm-workspace.yaml`, or `Cargo.toml`).
4. Add corresponding `just` recipes if the package introduces new test or build steps.
5. Add a CI workflow step or extend an existing workflow to cover the new package.

Do not add packages without a purpose. Stub packages that do not contain real code add noise without value.

---

## 9. Things to Avoid

- Multiple package managers per language without a documented reason.
- Mixing JavaScript and TypeScript. TypeScript only in this repo.
- Hand-maintaining duplicate protocol shapes in Python, TypeScript, and Rust separately.
- "Temporary" unchecked scripts that accumulate in the root or `tools/`.
- Skipping root commands in favor of tribal-knowledge incantations.
- Adding Rust components before the Python first-pass is working and tested.
- Waiting too long to add tests and CI for a new package â€" the debt compounds fast in a polyglot repo.
