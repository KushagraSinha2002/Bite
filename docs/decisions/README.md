# Architecture Decision Records

Each consequential technical decision gets one file: `ADR-NNN-short-title.md`.

| ADR | Title | Status |
|---|---|---|
| [001](ADR-001-on-device-ai.md) | On-device AI first (amended by ADR-009, ADR-011) | Accepted |
| [002](ADR-002-mascot-rendering.md) | Mascot rendering | Proposed |
| [003](ADR-003-persistence.md) | Local persistence with SwiftData (amended in Phase 0) | Accepted |
| [004](ADR-004-healthkit-sync.md) | HealthKit sample ownership and sync | Accepted |
| [005](ADR-005-modularization.md) | Modularization with a local Swift package (amended in Phase 1) | Accepted |
| [006](ADR-006-device-eligibility.md) | Device eligibility and deployment target | Accepted (capability pending) |
| [007](ADR-007-barcode-database.md) | Barcode product data from Open Food Facts | Accepted |
| [008](ADR-008-capture-stack.md) | Capture stack | Accepted |
| [009](ADR-009-recognition-stack.md) | Recognition stack on iOS 27 (amended by ADR-011) | Accepted |
| [010](ADR-010-nutrition-source.md) | Nutrition composition source | Accepted |
| [011](ADR-011-cloud-recognition.md) | Cloud photo recognition with Gemini | Accepted |

## Template

```markdown
# ADR-NNN: Title

- Status: Proposed | Accepted | Superseded by ADR-XXX
- Date: YYYY-MM-DD

## Context
## Options considered
## Decision
## Consequences
## Revisit when
```
