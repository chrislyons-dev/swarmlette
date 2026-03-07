[<- Standards](./README.md)

# Style Guide

Purpose: keep Swarmlette docs concise, consistent, and operationally useful.

Scope: this guide covers writing mechanics and document structure.
It does not define security controls, UI design tokens, or broader engineering policy.

Canonical references:

- [Code Style](./code-style.md) for repo-wide writing and code conventions
- [Security Standards](./security-standards.md) for trust/security requirements
- [UI Standards](./ui-standards.md) for UX language, accessibility, and visual behavior

## 1. Core Rules

- Write in plain, technical language.
- Prefer short paragraphs and concrete nouns.
- Use one term per concept (do not rotate synonyms).
- State behavior under degraded conditions, not only healthy-path behavior.
- Separate facts from assumptions or inference.
- Use RFC terms consistently:
  - `must` = required
  - `should` = strong recommendation
  - `may` = optional

## 2. Required Structure for Technical Claims

When a section makes a meaningful system claim, include all of:

1. Mechanism: how it works.
2. Operational value: why it exists.
3. Limits: what it does not guarantee.

Example:

- Weak: `Commands are secure.`
- Better: `Commands are authenticated and replay-protected; this prevents unauthenticated injection but does not prevent all link loss outcomes.`

## 3. Diagrams and Captions

- Keep node and connector labels short.
- Put detail in the text under the diagram.
- Number connectors (`[1]`, `[2]`, etc.) and map each number to a description section.
- Captions describe what the diagram shows and why it matters.

Diagram labels should be scan-friendly:

- Good: `[2] Command + telemetry`
- Avoid: full sentence labels with policy detail

## 4. Error and Status Language

- Describe impact first, then next action.
- Do not imply certainty when state is stale or unknown.
- Avoid theatrical wording.

Pattern:

- `What changed`
- `Operational impact`
- `Next useful action`

## 5. Terminology Baseline

Use these terms consistently:

- `mission node` for local control system
- `operator UI` for browser interface
- `drone` for physical unit
- `node` for identity/participation context
- `sector` for assigned work area
- `stale telemetry` for data past freshness threshold
- `last known state` for most recent trusted view
- `quarantine` for trust-based isolation

## 6. Document Templates

### Feature or Architecture Section

1. What it does
2. Components involved
3. Normal flow
4. Degraded flow
5. Trust implications
6. Limits and trade-offs

### Procedure Section

1. Goal
2. Preconditions
3. Steps
4. Verification
5. Failure modes
6. Recovery/rollback

## 7. Quality Gate (Before Merge)

Check each new or edited section:

- Is the claim testable?
- Are trust boundaries explicit?
- Is degraded behavior explained?
- Is known state separated from inferred state?
- Are connector labels concise, with details below diagrams?
- Are terms consistent with this guide?

If any answer is no, revise before merge.
