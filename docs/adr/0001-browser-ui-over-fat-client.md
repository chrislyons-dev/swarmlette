[â† Docs](../README.md)

# ADR-0001: Browser-Based Operator UI Over Fat Client

**Date:** 2026-03-06
**Status:** Accepted

---

## Context

The operator UI needs to display a live map, mission editor, per-drone telemetry, and event timeline. It runs on a laptop or ground station co-located with the Mission API and Mission Planner.

The realistic alternatives were:

- **Browser client** (current) â€" TypeScript/React app served from localhost, communicates with the Mission API over HTTPS/WebSocket.
- **Fat Python client** â€" desktop app (PyQt, tkinter) sharing a process or direct IPC with the Mission Planner.
- **Electron/Tauri** â€" native desktop shell wrapping a WebView; gets browser UI tooling plus native system access.
- **Rust native client** â€" native desktop app using egui, iced, or similar.

## Decision

Use a browser-based TypeScript client for the initial implementation.

## Reasoning

**The browser sandbox is not a meaningful constraint here.** The Mission API runs on the same laptop as the browser. The browser talks to localhost. This is a local application delivered via browser, not a remote web app. The radio transport is owned by the Mission API (Node process), not the browser, so the sandbox limitation on serial port access does not block the architecture.

**Browser UI tooling is the right choice for this surface.** The operator UI is map-heavy and telemetry-heavy. Mapping libraries (Leaflet, deck.gl, Mapbox), reactive state management, and WebSocket integration are all first-class in the browser ecosystem. Python desktop UI libraries (PyQt, tkinter) are not competitive here.

**A fat Python client would not meaningfully reduce system complexity.** The Mission Planner must run as a separate process (Python) from the UI regardless. A Python UI would still need IPC to the planner, replacing HTTP/WebSocket with a different inter-process mechanism â€" not eliminating it. The Node API layer that mediates this is already doing useful work (auth middleware, drone transport adapter, WebSocket fan-out).

**Multiple observers are free.** A browser UI allows a second operator, a safety observer, or a remote monitor to connect to the same ground station without any additional tooling. A fat client would require a separate streaming or remote-desktop solution.

**Rust native UI is not viable.** The Rust UI ecosystem (egui, iced) lacks the map rendering and real-time dashboard components this application needs. It would require building those from scratch.

## Consequences

- The TypeScript/Node API layer is a permanent part of the stack, not temporary scaffolding.
- Radio hardware management (serial port to SiK radio, RFD900, etc.) is the responsibility of the Mission API Node process, not the browser. If low-level radio management needs grow, that complexity is contained in the API layer.
- The UI has no direct MAVLink access. All drone interaction goes through the API.

---

## Migration Cue: When to Reconsider Tauri

Tauri is the preferred migration target if a native shell becomes necessary. It replaces the browser delivery mechanism while keeping the TypeScript/React UI layer intact â€" no UI rewrite required.

Migrate to Tauri when **two or more** of the following conditions are true:

**Radio hardware management outgrows the Node process.** If the ground station needs low-level serial control of the radio link (firmware configuration, packet inspection, multi-adapter management), or if the Node serial library proves too fragile for field conditions, a Tauri app can own the radio hardware directly via a Rust backend.

**The Mission API and UI need to ship as a single installable artifact.** If field deployment requires a one-click installer rather than "run this Node service, then open this browser," Tauri bundles the WebView and backend into a single binary. This is a deployment convenience argument, not an architecture one.

**Offline map tile caching requires filesystem access the browser cannot provide.** If the operator needs to pre-cache large map tile sets for field use without network access, a Tauri app can manage tile storage directly. A browser app can use the Cache API and Service Workers for this, but hitting storage limits becomes a real concern at large tile sets.

**The WebSocket fan-out model proves too slow for the required telemetry rate.** If telemetry needs to run above 10 Hz reliably and the browser WebSocket round-trip (Node â†' WebSocket â†' browser render) introduces unacceptable jitter, a Tauri app eliminates the browser rendering pipeline from the latency path. At 2 Hz (current target), this is not a concern.

**The radio link needs to be managed from within the UI process for latency reasons.** If command latency through the API layer (browser â†' localhost HTTP â†' Node â†' radio) proves too slow for abort or RTH commands in operational conditions, collapsing the Mission API into a Tauri backend sidecar eliminates the HTTP hop.

### Migration path when triggered

1. Keep the TypeScript/React UI components unchanged â€" Tauri wraps a WebView running the same code.
2. Port the radio transport and serial management from the Node API into a Tauri Rust backend (Tauri commands / events).
3. Replace HTTP/WebSocket calls in the UI with Tauri IPC where the latency or hardware access improvement justifies it; leave the rest as-is.
4. The Mission Planner (Python) continues as an external process; the Tauri backend communicates with it over IPC or a local socket.

This migration path is incremental. The UI rewrite cost is near zero. The primary work is porting the Node radio transport to Rust and wiring Tauri IPC.
