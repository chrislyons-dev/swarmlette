# Swarmlette — root task runner
# Install: winget install Casey.Just  |  brew install just  |  cargo install just
# Usage: just --list

# List available recipes
default:
    @just --list

# Verify local toolchain versions
bootstrap:
    node --version
    pnpm --version
    uv --version
    cargo --version
    just --version

# ── Formatting ───────────────────────────────────────────────────────────────

# Format all code in place
format:
    pnpm -r --if-present format
    uv run ruff format .
    cargo fmt --all

# Check formatting without modifying files
format-check:
    pnpm -r --if-present format:check
    uv run ruff format --check .
    cargo fmt --all --check

# ── Linting ──────────────────────────────────────────────────────────────────

# Lint all code
lint:
    pnpm -r --if-present lint
    uv run ruff check .
    cargo clippy --all -- -D warnings

# ── Type checking ─────────────────────────────────────────────────────────────

# Type-check all code
typecheck:
    pnpm -r --if-present typecheck
    uv run mypy .

# ── Tests ─────────────────────────────────────────────────────────────────────

# Unit tests (fast, isolated, no hardware)
test-unit:
    pnpm -r --if-present test:unit
    uv run pytest -m "not integration and not e2e and not security and not sitl"
    cargo test

# API / contract tests
test-api:
    pnpm -r --if-present test:api
    uv run pytest -m api

# Integration tests
test-integration:
    pnpm -r --if-present test:integration
    uv run pytest -m integration

# Security negative tests (auth, replay, policy)
test-security:
    pnpm -r --if-present test:security
    uv run pytest -m security

# Playwright E2E smoke tests
test-e2e:
    pnpm -r --if-present test:e2e

# SITL / simulation regression (expensive — use verify-full or nightly CI)
test-sitl:
    uv run pytest -m sitl

# ── Audit ─────────────────────────────────────────────────────────────────────

# Dependency vulnerability audit across all languages
audit:
    pnpm audit
    uv run pip-audit
    cargo audit

# ── Composite gates ───────────────────────────────────────────────────────────

# Full local pre-push gate
verify: format-check lint typecheck test-unit test-api test-integration test-security audit

# Nightly-equivalent gate (adds E2E and SITL)
verify-full: verify test-e2e test-sitl
