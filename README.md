# <img src="./docs/images/swarmlette_logo.png" alt="" height="56" width="56" style="vertical-align:middle"> **Swarmlette**

Swarmlette is a project about small autonomous swarms built from real parts, real software, and a lot of care.

The spark for it came from _The Diamond Age_ and the idea of many tiny machines doing something bigger together. Not the fantasy version. The practical version. What happens when you take that feeling seriously and try to build a grounded, understandable version of it with commodity drones?

That's what this repo is for.

The first version is intentionally small: a baby swarm of cheap drones — "gnats" for now — that can take a mission, split up the work, and fly it without needing a human to steer every move. The idea is to make them coordinated, safe, and trustworthy, not magical.

A lot of the work here is less glamorous than the inspiration. It's things like:

- how the drones identify and trust each other
- how missions are described and assigned
- what happens when comms drop
- how the system stays honest when telemetry gets stale
- how to keep logs, state, and operator understanding aligned
- how to build something small now without painting the future into a corner

The interesting part of a swarm is not just "many things moving at once." It's whether the system still makes sense when conditions get messy. Whether each node can do useful work on its own. Whether the whole thing degrades gracefully instead of falling apart the second the network gets weird.

So Swarmlette starts small on purpose. Open field. Simple sectors. Local autonomy. Clean protocols. Strong security boundaries. Clear testing. No pretending. No mystery.

---

## Stack

| Layer                           | Language            | Tooling                                    |
| ------------------------------- | ------------------- | ------------------------------------------ |
| Mission planner, gnat agent, CV | Python 3.12+        | uv, ruff, mypy, pytest                     |
| Operator UI, API layer          | TypeScript (strict) | pnpm, eslint, prettier, vitest, playwright |
| Secure comms agent (later)      | Rust                | cargo, clippy                              |
| Flight control                  | PX4 / ArduPilot     | MAVLink / uXRCE-DDS                        |

## Repo layout

```
mission-node/
  planner-py/       # Python: mission planning, sector assignment, swarm coordination
  api-ts/           # TypeScript: HTTP/WebSocket API, auth middleware
  ui-ts/            # TypeScript: operator map, telemetry dashboard, mission editor
gnat-agent/
  python/           # Python: first drone companion-computer agent
  rust/             # Rust: hardened secure comms agent (later)
protocol/
  schemas/          # Canonical message contracts (source of truth)
  python/           # Generated Python models
  typescript/       # Generated TypeScript types
  rust/             # Generated Rust structs
cv/python/          # Image ingest, detection experiments, offline evaluation
tools/              # Developer and operator support scripts
configs/            # Versioned drone, mission, and environment config
test-data/          # Fixtures, protocol payloads, simulated telemetry
docs/               # Architecture, security, and operations documentation
```

## Local bootstrap

Install required tooling:

```bash
# Node + pnpm
node --version   # >= 18
npm install -g pnpm

# Python + uv
# https://docs.astral.sh/uv/getting-started/installation/
uv --version

# Rust
# https://rustup.rs
cargo --version

# just (task runner)
# winget install Casey.Just  |  brew install just  |  cargo install just
just --version

# pre-commit
pip install pre-commit
pre-commit install
```

Then install workspace dependencies:

```bash
pnpm install          # TypeScript packages
uv sync               # Python packages
```

## Daily commands

```bash
just verify           # full local pre-push gate
just format           # format all code
just lint             # lint all code
just typecheck        # type-check all code
just test-unit        # unit tests (Python + TypeScript + Rust)
just test-integration # integration tests
just test-security    # auth/replay/policy negative tests
just test-e2e         # Playwright smoke tests
just audit            # dependency vulnerability audit
just verify-full      # nightly-equivalent (adds SITL + full E2E)
```

Run `just --list` to see all available commands.

## CI

GitHub Actions runs on every PR: `quality-python`, `quality-typescript`, `api-contract-tests`, `integration-tests`, `playwright-smoke`, `security-tests`.

Nightly: `sitl-regression`, `multi-drone-sim`, `playwright-full`, `extended-security-regression`.

## Docs

Architecture diagrams, behavioral specs, engineering standards, and architecture decision records are in [`docs/`](docs/README.md).
