[â† Standards](./README.md)

# Code Style

> Say what you mean. Build what you need. Leave it better than you found it.

---

## 1. Communication & Documentation Style

Write like you're pairing over coffee. Short sentences, plain words. Explain **why** before **what**. Use analogies only when they clarify ("bouncer at a club" beats "gatekeeper pattern").

**Good:** "This function breaks when `input` is null." / "The cache stops us from hammering the API."

**Bad:** "One might observe undesirable edge-case behavior." / "We leverage a caching mechanism to optimize API utilization."

Comment intent and invariants, not the obvious. Prefer examples over prose. Link to canonicals instead of duplicating content.

---

## 2. Hard Rules

- **Strongly typed always.** TypeScript: `strict` mode, no `any` (use `unknown` + narrowing). Python: type hints everywhere, `mypy --strict`.
- **Validate all external input.** TypeScript: runtime validation with zod. Python: pydantic (or pydantic-core). Validate at the edge; keep domain models pure.
- **Tests required.** Unit + integration. Coverage >= 80% on changed code.
- **Run the full gauntlet:** format-check â†' lint â†' typecheck â†' tests.
- **Contracts change with docs-in-PR.** Update JSON Schemas and ADRs in the same PR.

---

## 3. Code Principles

- SOLID, DRY, KISS, YAGNI.
- Small functions (cyclomatic complexity <= 10). Composition over inheritance.
- Fail fast with typed errors; log once per failure path.
- Config via env + typed loader (zod/pydantic). No secrets in code or logs.
- Keep domain logic pure and testable; push I/O to adapters/ports.
- Build in thin vertical slices. Each slice should be demo-able, testable, and feedback-ready. Favor depth over breadth.

---

## 4. Language Conventions

### TypeScript / Node

- Enable `strict` and `noUncheckedIndexedAccess`.
- Treat inputs as `unknown`; narrow with zod.
- Avoid floating promises.
- Use discriminated union errors.

### Python

- `mypy --strict`. Avoid `Any`.
- No bare `except`.
- Lint/format: ruff. Tests: pytest + coverage.
- Use context managers; avoid global state.

### Rust

- `cargo clippy -- -D warnings` must be clean.
- No `unwrap()` in library code; use typed error propagation.
- Tests at the module level via `#[cfg(test)]`.

---

## 5. Validation, Error Handling, and Logging

- Validate at every boundary; reject early.
- Return machine-readable error shapes â€" no raw exception messages to callers.
- Log once per failure path with correlation IDs.
- Structured logs (JSON) where practical; log at the edge, not inside domain logic.

---

## 6. Monorepo Pattern

This project uses `just` as the single root command surface across Python (uv), TypeScript (pnpm), and Rust (cargo). No one language ecosystem owns the root.

Three workspace files coexist:

- `pyproject.toml` â€" uv workspace; members: `mission-node/planner-py`, `gnat-agent/python`, `cv/python`, `tools/python`
- `pnpm-workspace.yaml` â€" pnpm workspaces; members: `mission-node/api-ts`, `mission-node/ui-ts`, `tools/ts`
- `Cargo.toml` â€" Cargo workspace; members: `gnat-agent/rust`, `protocol/rust`

Root commands defined in `justfile`:

```
just bootstrap     # verify local toolchain versions
just format        # ruff format + prettier + cargo fmt
just format-check  # check (no writes)
just lint          # ruff check + eslint + cargo clippy
just typecheck     # mypy + tsc --noEmit
just test-unit     # pytest (unit marks) + vitest + cargo test
just test-api      # API/contract tests
just test-integration
just test-security # auth/replay/policy negative tests
just test-e2e      # Playwright smoke
just audit         # pip-audit + pnpm audit + cargo-audit
just verify        # full local pre-push gate
just verify-full   # verify + test-sitl + full E2E (nightly equivalent)
```

`just verify` is the standard pre-push gate. Run it before every push.

---

## 7. Security & API Contracts

Protocol contracts live in `protocol/schemas/`. Every message envelope carries `protocol_version`, `message_id`, `timestamp`, `sender_identity`, and `mission_id`. Generated bindings (Python/TypeScript/Rust) are derived from these schemas â€" not hand-maintained.

Every field in an API or protocol schema must have bounds: `minLength`/`maxLength`, `minimum`/`maximum`, `maxItems`. Use `additionalProperties: false` by default. IDs must be UUID/ULID. Regex patterns must be anchored to avoid catastrophic backtracking.

CI enforces no uncommitted schema drift. If generated types are stale, the `api-contract-tests` workflow fails.

---

## 8. GitHub Actions

Workflows run on every PR:

| Workflow             | Checks                                                          |
| -------------------- | --------------------------------------------------------------- |
| `quality-python`     | ruff format/lint, mypy, pytest unit, bandit, pip-audit          |
| `quality-typescript` | prettier, eslint, tsc --noEmit, vitest, pnpm audit              |
| `quality-rust`       | cargo fmt, clippy -D warnings, cargo test, cargo-audit          |
| `api-contract-tests` | schema validation, generated-type drift, contract tests         |
| `integration-tests`  | mission node â†" gnat-agent wiring, mission lifecycle           |
| `playwright-smoke`   | login, mission creation/launch, telemetry dashboard             |
| `security-tests`     | unauthorized command reject, replay reject, expired cert reject |

Nightly jobs: `sitl-regression`, `multi-drone-sim`, `playwright-full`, `extended-security-regression`.

Branch protection on `main`: all PR workflows must pass; squash merge; at least one review; no direct pushes.

---

## 9. Pre-Commit Hooks

Pre-commit runs fast checks only. Heavy integration suites do not belong here.

Installed hooks (`.pre-commit-config.yaml`):

- `trailing-whitespace`, `end-of-file-fixer`, `check-merge-conflict`, `mixed-line-ending`
- `gitleaks` â€" secret scanning on staged files
- `ruff` â€" Python lint
- `ruff-format` â€" Python format check
- `prettier` â€" TypeScript/JSON/YAML/Markdown format check
- `cargo fmt --check` â€" Rust format check

Install once: `pre-commit install`. After that it runs on every `git commit`.

If a hook rewrites files on first run, `git add` the changes and commit again. Do not use `--no-verify` to bypass hooks without a good reason.

---

## 10. Ownership & Drift Review

Each subsystem has an implicit owner based on the team working in it. When a PR touches protocol schemas, the PR author is responsible for regenerating bindings and confirming no language binding drifts.

Documentation drifts from code when changes go in without updating the corresponding spec. The rule is: if you change a behavioral contract (state machine transitions, message shapes, auth policy), the PR must include the doc update. `docs/` is not a historical archive â€" it reflects current intent.

ADRs (`docs/adr/`) are append-only. Record decisions when they are made, not after.

---

## 11. Reviewer Checklist

Before approving a PR:

- [ ] Types are correct; no `any` / `Any` without justification.
- [ ] External inputs validated at the boundary (zod / pydantic).
- [ ] Errors are typed and machine-readable; no raw exception strings exposed.
- [ ] Tests cover the changed behavior; coverage >= 80% on changed code.
- [ ] Protocol/API contract changes are reflected in `protocol/schemas/` and updated bindings.
- [ ] No secrets or PII in logs, test fixtures, or comments.
- [ ] Docs updated if behavioral contracts changed.
- [ ] `just verify` passes locally.
