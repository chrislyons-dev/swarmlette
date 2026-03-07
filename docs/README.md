[â† README](../README.md)

# Docs

## Inspiration

Framing and design intent for the project.

| Document                      | Description                                                                                                                         |
| ----------------------------- | ----------------------------------------------------------------------------------------------------------------------------------- |
| [Inspiration](inspiration.md) | The Diamond Age + Cryptonomicon design posture: small autonomous swarm, explicit trust boundaries, resilient and legible operations |

## Build

What we are building and in what order.

| Document                               | Description                                                                                                               |
| -------------------------------------- | ------------------------------------------------------------------------------------------------------------------------- |
| [MVP Specification](build-plan/mvp.md) | Goals, non-goals, system capabilities by phase, mission workflow, operator UI requirements, success criteria              |
| [Build Plan](build-plan/build-plan.md) | 8 phases with deliverables and rationale, 12 milestones, what to lock in early, what not to overbuild, build health check |

## Architecture

C4 diagrams - system shape from the outside in.

| Diagram                                                           | Description                                                                                                      |
| ----------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------- |
| [C1 â€" System Context](architecture/c1-system-context.md)        | Swarmlette in its environment: operator, local mission control, autopilots, GNSS                                 |
| [C2 â€" Containers](architecture/c2-containers.md)                | Local Docker mission node, gnat agents, protocol schemas                                                         |
| [C3 â€" Mission Node](architecture/c3-mission-node.md)            | Planner, API, and UI components                                                                                  |
| [C3 â€" Gnat Agent](architecture/c3-gnat-agent.md)                | Agent components: execution, safety policy, autopilot adapter                                                    |
| [C3 â€" Protocol](architecture/c3-protocol.md)                    | Shared schema layer and message envelope                                                                         |
| [Data and Control Planes](architecture/data-control-planes.md)    | Plane separation, northbound/southbound interfaces, message taxonomy, shared channel, the key invariant          |
| [Network Topology](architecture/network-topology.md)              | Star topology rationale, link types and roles, identity model, addressing, maintenance topology, topology tiers  |
| [Communications Architecture](architecture/comms-architecture.md) | Message priority classes, radio technology choices, link health monitoring, routing rules, transport abstraction |
| [RF Resilience](architecture/rf-resilience.md)                    | RF failure categories, GNSS trust, swarm-specific failure modes, coverage confidence, resilience standard        |

## Behavioral

Sequence and state diagrams for key runtime flows.

| Diagram                                                  | Description                                                                                      |
| -------------------------------------------------------- | ------------------------------------------------------------------------------------------------ |
| [Mission Launch](behavioral/mission-launch.md)           | Operator input â†' sector planning â†' upload â†' drones executing                               |
| [Drone State Machine](behavioral/drone-state-machine.md) | INIT â†' MISSION_RUNNING â†' COMPLETE / FAULT                                                    |
| [Lost-Link Handling](behavioral/lost-link.md)            | Comms drop â†' local autonomy â†' link recovery â†' reconciliation                               |
| [Kill Switch Escalation](behavioral/kill-switch.md)      | Tiered operator kill: FORCE_RTH â†' FORCE_LAND â†' DISARM; EmergencySnapshot "last seen" message |
| [Telemetry Flow](behavioral/telemetry-flow.md)           | Autopilot â†' gnat agent â†' mission node â†' operator UI                                        |

## Standards

Engineering standards for code style, security, UI, and repo organization.

| Document                                              | Description                                                               |
| ----------------------------------------------------- | ------------------------------------------------------------------------- |
| [Code Style](standards/code-style.md)                 | Language conventions, hard rules, CI, pre-commit, reviewer checklist      |
| [Security Standards](standards/security-standards.md) | API contracts, zero-trust controls, injection defenses, CI security gates |
| [UI Standards](standards/ui-standards.md)             | Responsive design, accessibility, performance targets, telemetry UX       |
| [Monorepo Practices](standards/monorepo-practices.md) | Repo layout, workspace setup, schema strategy, package conventions        |

## Security

Threat model, security architecture, and formal security requirements.

| Document                                                   | Description                                                                                                                                                           |
| ---------------------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| [Threat Model](security/threat-model.md)                   | 18 threat scenarios, adversary types, mitigation mapping, detection and response, first-swarm readiness checklist                                                     |
| [Security Architecture](security/security-architecture.md) | Trust boundaries, local-first deployment model, 7-layer security model, crypto strategy, image trust, key lifecycle, command protection, update chain, security tiers |
| [Security Requirements](security/security-requirements.md) | MUST/SHOULD/MAY requirements across identity, comms, command, data, navigation, and operations                                                                        |
| [Operational Playbooks](security/operational-playbooks.md) | Concrete response workflows for rogue node, replay storm, GNSS anomaly, compromised drone, and mission-node compromise                                                |

## Testing

Test plans for resilience and degraded-condition behavior.

| Document                                                | Description                                                                                                                                                   |
| ------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| [Resilience Test Plan](testing/resilience-test-plan.md) | 17 scenarios (R1-R17), 4 test levels, required instrumentation, progression guidance, field readiness acceptance criteria                                     |
| [Field Test Plan](testing/field-test-plan.md)           | 10 structured field tests across 4 phases (single drone â†' 2-drone â†' 3-drone â†' imagery), roles, checklists, abort conditions, metrics, progression rules |

## Architecture Decision Records

Decisions that shaped the architecture, with context and reasoning preserved.

| ADR                                                | Decision                                                                             |
| -------------------------------------------------- | ------------------------------------------------------------------------------------ |
| [ADR-0001](adr/0001-browser-ui-over-fat-client.md) | Browser-based operator UI over fat Python/Rust/Electron client; Tauri migration cues |
