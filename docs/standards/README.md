[← Docs](../README.md)

# Standards

Engineering standards for Swarmlette. These are the canonical references for how we write code, design APIs, build the UI, and organize the repo.

| Document                                         | Covers                                                                                                                    |
| ------------------------------------------------ | ------------------------------------------------------------------------------------------------------------------------- |
| [code-style.md](./code-style.md)                 | Communication style, hard rules, language conventions, monorepo command surface, CI, pre-commit hooks, reviewer checklist |
| [security-standards.md](./security-standards.md) | API/protocol contracts, zero-trust controls, injection defenses, supply chain, CI security gates                          |
| [ui-standards.md](./ui-standards.md)             | Responsive design, light/dark mode, accessibility, performance targets, telemetry-specific UX, Lighthouse CI              |
| [monorepo-practices.md](./monorepo-practices.md) | Repo layout, workspace setup, protocol schema strategy, package layout conventions                                        |

These documents reference each other where there is overlap. When in doubt about precedence: security-standards wins on anything security-related; code-style wins on everything else.
