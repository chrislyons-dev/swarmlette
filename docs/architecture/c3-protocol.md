[â† Docs](../README.md)

# C3 â€" Protocol and Schema Layer

All message contracts are defined once and derived into each language. No component hand-maintains its own protocol model.

```mermaid
%%{init: {'theme': 'base', 'themeVariables': {'background': '#ffffff', 'textColor': '#111111', 'primaryTextColor': '#111111', 'secondaryTextColor': '#111111', 'tertiaryTextColor': '#111111', 'lineColor': '#333333', 'mainBkg': '#ffffff', 'secondBkg': '#f5f5f5', 'tertiaryBkg': '#ffffff', 'primaryBorderColor': '#666666', 'clusterBkg': '#ffffff', 'clusterBorder': '#999999'}}}%%
C4Component
    title Protocol â€" Components

    System_Boundary(protocol, "Protocol (Shared)") {
        Component(schemas, "Canonical Schemas", "JSON Schema", "Mission upload, mission ack, heartbeat, state event, fault event, command envelope, image metadata, auth/session metadata")
        Component(py_models, "Python Models", "Pydantic / dataclasses", "Generated from schemas â€" used by Mission Planner and Gnat Agent")
        Component(ts_types, "TypeScript Types", "Generated .d.ts", "Generated from schemas â€" used by Mission API and Operator UI")
        Component(rs_structs, "Rust Structs", "serde / generated", "Generated from schemas â€" used by hardened Gnat Agent (later)")
    }

    System_Ext(planner, "Mission Planner (Python)")
    System_Ext(gnat_py, "Gnat Agent (Python)")
    System_Ext(api, "Mission API (TypeScript)")
    System_Ext(ui, "Operator UI (TypeScript)")
    System_Ext(gnat_rs, "Gnat Agent (Rust, later)")

    Rel(schemas, py_models, "[1] Generates Python models")
    Rel(schemas, ts_types, "[2] Generates TypeScript types")
    Rel(schemas, rs_structs, "[3] Generates Rust structs")
    Rel(planner, py_models, "[4] Imports")
    Rel(gnat_py, py_models, "[5] Imports")
    Rel(api, ts_types, "[6] Imports")
    Rel(ui, ts_types, "[7] Imports")
    Rel(gnat_rs, rs_structs, "[8] Imports")
```

## Nodes

**Canonical Schemas** â€" JSON Schema definitions in `protocol/schemas/`. These are the single source of truth for every shared message type. No consumer defines its own protocol model; they all import generated bindings derived from here. Changes to a schema trigger regeneration of all bindings and a CI drift check.

**Python Models** â€" generated Pydantic models (or dataclasses) in `protocol/python/`. Gitignored; produced at build time. Used by the Mission Planner and the Python Gnat Agent to construct and validate messages.

**TypeScript Types** â€" generated `.d.ts` type definitions in `protocol/typescript/`. Gitignored; produced at build time. Used by the Mission API and Operator UI for compile-time type safety on all protocol messages.

**Rust Structs** â€" generated serde-annotated structs in `protocol/rust/`. Gitignored; produced at build time. Reserved for the hardened Rust Gnat Agent â€" not used in the initial Python-only implementation.

## Connections

**[1] Canonical Schemas â†' Python Models** â€" the build step reads the JSON Schema definitions and emits Pydantic models (or equivalent). The Mission Planner and Gnat Agent import these rather than defining message types by hand.

**[2] Canonical Schemas â†' TypeScript Types** â€" same generation step produces TypeScript type declarations for the API and UI. Both packages import from `protocol/typescript/` rather than maintaining their own type definitions.

**[3] Canonical Schemas â†' Rust Structs** â€" same generation pipeline, targeting Rust. Reserved for the hardened agent path; not required until Rust development begins.

**[4] Mission Planner â†' Python Models** â€" the Planner imports generated Python models to construct mission uploads, parse mission acks, and validate incoming telemetry frames.

**[5] Gnat Agent (Python) â†' Python Models** â€" the Gnat Agent imports the same generated models to parse inbound commands and construct outbound heartbeat and telemetry messages. Both sides use identical types by construction.

**[6] Mission API â†' TypeScript Types** â€" the API imports generated TypeScript types for request/response bodies and for the messages it sends to and receives from the Drone Transport Adapter.

**[7] Operator UI â†' TypeScript Types** â€" the UI imports the same TypeScript types to handle WebSocket event payloads with full compile-time type safety. No hand-maintained type definitions in UI components.

**[8] Gnat Agent (Rust) â†' Rust Structs** â€" the future Rust agent imports generated serde structs. Same schemas as [4] and [5]; the Rust implementation cannot diverge from the Python implementation by construction.

## Message envelope

Every message in the system carries:

| Field              | Purpose                                                          |
| ------------------ | ---------------------------------------------------------------- |
| `protocol_version` | Schema compatibility check â€" receivers reject unknown versions |
| `message_type`     | Dispatch classification                                          |
| `message_id`       | UUID; idempotency and replay detection                           |
| `timestamp`        | ISO 8601 UTC; freshness window enforcement                       |
| `sender_identity`  | Authenticated source â€" drone ID or node ID                     |
| `mission_id`       | Scope binding â€" rejects messages for wrong mission             |
| `payload`          | Type-specific body                                               |
| `auth_metadata`    | Signature / session token hooks                                  |

## CI enforcement

The `api-contract-tests` workflow regenerates all bindings from `protocol/schemas/` and compares them to the committed outputs in `protocol/python/`, `protocol/typescript/`, and `protocol/rust/`. If they differ, the workflow fails. This means a schema change that is not accompanied by regenerated bindings cannot merge.
