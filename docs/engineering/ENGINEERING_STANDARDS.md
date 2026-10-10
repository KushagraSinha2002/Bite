# Engineering Standards

| | |
|---|---|
| Status | Baseline v1 |
| Last updated | 2026-10-09 |
| Related | [Architecture](ARCHITECTURE.md), [ADRs](../decisions/) |

These are the conventions of a mature product team, scaled to a one-person MVP. When a rule slows the MVP down without protecting quality, raise it in an ADR rather than ignoring it.

## 1. Toolchain

- Xcode 27 (Swift 6.4 toolchain), Swift 6 language mode, **strict concurrency checking: complete**.
- Deployment target: **iOS 27.0**. iOS 27 runs on the same iPhones as iOS 26, so no Apple Intelligence device is lost. Apple Intelligence availability is checked at runtime ([ADR-006](../decisions/ADR-006-device-eligibility.md)).
- Concurrency defaults:
  - App target and `BiteDesignSystem`: default actor isolation `MainActor`.
  - `BiteDomain` and `BitePersistence`: `nonisolated` default (library code, per SE-0466).
  - Everywhere: Approachable Concurrency and `MemberImportVisibility` upcoming features.
- iPhone only for the MVP, portrait only until the iPhone Duo layout pass. Universal-ready code: no hardcoded screen sizes or device checks for layout.
- Warnings are errors in every configuration (`SWIFT_TREAT_WARNINGS_AS_ERRORS = YES`, `.treatAllWarnings(as: .error)` in the package).
- Dependencies via Swift Package Manager only. Every third-party package needs an ADR. Phase 0 has none.

## 2. Project structure

Feature-first app target plus one local Swift package for shared layers ([ADR-005](../decisions/ADR-005-modularization.md)). Details in [Architecture](ARCHITECTURE.md).

```text
Bite/                     app target (buildable folder)
  App/                    entry point, composition root, router, root view, preferences, logging
  Features/               one folder per feature (View, ViewModel, feature-local types)
  Shared/                 meal-aware views and formatting used by two or more features
  Mascot/                 mascot views and expression mapping (2D now, RealityKit in Phase 4)
  Resources/              assets, String Catalog, privacy manifest
BiteKit/                  local Swift package
  Sources/BiteDomain/       value types, rules, service and storage protocols (Foundation only)
  Sources/BitePersistence/  SwiftData schema, meal store, photo store, draft store
  Sources/BiteServices/     service implementations: product lookup, label reading, parsing, speech
  Sources/BiteDesignSystem/ tokens, typography, components
  Sources/BiteTestSupport/  builders and fakes, linked only by test targets
  Tests/                    package tests (Swift Testing)
BiteTests/                app unit tests (Swift Testing)
BiteUITests/              critical-flow UI tests (XCUITest)
ci_scripts/               Xcode Cloud scripts
scripts/                  format and lint scripts
```

Import rules:

- `BiteDomain` imports only Foundation.
- `BitePersistence` imports `BiteDomain`, SwiftData, and ImageIO.
- `BiteDesignSystem` imports only SwiftUI.
- `BiteServices` imports `BiteDomain` and Apple frameworks only.
- Only `Bite/App/` may import `BitePersistence` or `BiteServices`. `scripts/lint.sh` fails otherwise.
- `BiteTestSupport` is imported only by test targets. `scripts/lint.sh` fails if the app imports it.

## 3. Swift conventions

- Follow the [Swift API Design Guidelines](https://www.swift.org/documentation/api-design-guidelines/).
- `@Observable` view models, annotated `@MainActor`. Views stay declarative and free of business logic.
- Value types for domain models; SwiftData `@Model` types live only in the storage layer and map to domain models.
- Dependencies are injected as protocols through initializers or the SwiftUI environment. No singletons outside the composition root.
- `async/await` and structured concurrency. No completion handlers in new code. No `DispatchQueue` unless bridging.
- Plain `throws` by default. Use typed throws only for closed error sets that the UI handles exhaustively (SE-0413 guidance). Errors are mapped to user-facing messages in the feature layer. Never show raw error text.
- No `fatalError` in production paths. Previews and tests may use it.
- No force unwraps or `try!` outside tests and previews.
- Prefer `private` and `fileprivate`; expose the smallest surface.
- Every view has a `#Preview` with representative sample data, in light and dark mode.

## 4. Formatting and linting

- Apple's `swift-format` (bundled with Xcode) is the only formatter and linter. Configuration: `.swift-format` at the repository root.
- Rules beyond the defaults: `NeverForceUnwrap`, `NeverUseForceTry`, `NeverUseImplicitlyUnwrappedOptionals`, `OrderedImports`, `AllPublicDeclarationsHaveDocumentation`.
- Format in Xcode with Editor > Structure > Format File with 'swift-format', or run `scripts/format.sh`.
- `scripts/lint.sh` runs `swift-format lint --strict` plus the import-boundary check. Xcode Cloud runs it in `ci_scripts/ci_post_clone.sh`.
- SwiftLint is not used: it would be a third-party dependency, and `swift-format` covers the rules we need.
- Warnings are errors in every configuration.

## 5. Strings, assets, design system

- All user-facing text lives in String Catalogs. No literal strings in views.
- Colors, spacing, radii, and typography come from `DesignSystem` tokens. No inline hex or magic numbers in feature code.
- SF Symbols first; custom icons in the asset catalog.
- Every new component supports Dynamic Type, dark mode, and VoiceOver before merge.
- Common actions (Save, Discard, Delete, Edit, Try again) use shared String Catalog keys. Sentences specific to one screen get their own keys, so translators have context.

### Shared vs dedicated components

Reuse removes drift; forced reuse creates components nobody can change. These rules decide which one applies.

- **Share by meaning, not by looks.** Two pieces of UI share a component only when they show the same thing for the same reason. Look-alikes with different jobs stay separate.
- **Share logic first.** Calculations, formatting and rules exist once, in `BiteDomain` or a shared formatter, so even dedicated views can't drift apart. Views stay thin.
- **Two real uses.** A component becomes shared only when it has at least two call sites now, never for a guessed future one.
- **Compose, don't configure.** Prefer small pieces combined per screen over one component with many mode flags. If a shared component needs more than two style or mode parameters, or its call sites keep adding special cases, split it.
- **Where things live:**
  - `BiteDesignSystem`: building blocks that know nothing about meals (the lint blocks domain imports there).
  - `Bite/Shared/`: views that understand meals and are used by two or more features.
  - `Bite/Features/<Feature>/`: anything used by one feature only.
- **In review:** every PR either reuses an existing component or says why a new one is dedicated (PR template checklist).

## 6. Testing

| Layer | What | Tool |
|---|---|---|
| Domain and use cases | Logic, nutrition math, confidence rules, tagging | Swift Testing |
| Services | HealthKit sample mapping, storage, deduplication (with fakes) | Swift Testing |
| View models | State transitions per user intent | Swift Testing |
| Critical flows | First scan, save, edit, delete, HealthKit toggle, Mindful Mode | XCUITest |
| Recognition | Accuracy against the weighed-meal benchmark | Evaluations framework (`BiteEvaluations`, `scripts/evaluate.sh`; not in the test plan) |
| Description parsing | Item recall, precision and quantities on `BiteEvaluations/Resources/descriptions.json` | Evaluations framework (`BITE_EVALUATE=descriptions scripts/evaluate.sh`); rerun after changing the parser, its instructions or the catalog's aliases |

Rules:

- Bug fixes include a test that fails before the fix.
- Domain coverage target: 80%. UI coverage is measured by critical flows, not percentage.
- Tests never touch real HealthKit or network; use protocol fakes from `BiteTestSupport` rather than per-file copies.
- Network clients take an injected transport; tests replay recorded responses.

## 7. Accessibility checklist (every PR touching UI)

- [ ] VoiceOver labels, traits, and order.
- [ ] Dynamic Type up to AX5 without clipping critical data.
- [ ] Reduce Motion respected.
- [ ] Contrast meets WCAG AA.
- [ ] Color is never the only signal.
- [ ] Touch targets at least 44×44 pt.

## 8. Privacy and security

- Data stays on the device in the MVP. The one exception is the opt-in Private Cloud Compute second look ([ADR-009](../decisions/ADR-009-recognition-stack.md)): off by default, explained in Settings, and only for low-confidence photos.
- Request permissions in context, with clear purpose strings.
- Strip location metadata from shared images.
- Privacy manifest maintained; App Privacy details reviewed each release.
- No third-party analytics or advertising SDKs.
- Secrets never committed. (No secrets exist in the MVP; this applies once a backend arrives.)

## 9. Performance

- Track cold launch, analysis latency, memory, and energy with Instruments and MetricKit.
- Mascot budgets in [Mascot Principles §8](../design/MASCOT_PRINCIPLES.md#8-performance-budgets-initial-to-be-measured).
- Images are downsampled before display; thumbnails for lists.

## 10. Git workflow

Each roadmap phase is built on its own phase branch and merged into `main` only when the phase is complete.

```mermaid
flowchart LR
    mainBranch[main] -->|"branch at phase start"| phaseBranch["phase/0-foundation"]
    phaseBranch -->|"branch per task"| work["feature/p0-bitekit"]
    work -->|"squash PR"| phaseBranch
    phaseBranch -->|"exit gate, sign-off, merge commit, tag phase-0"| mainBranch
    hotfix["hotfix/name"] -->|"PR"| mainBranch
```

**Branches**

| Branch | Created from | Merges into | Purpose |
|---|---|---|---|
| `main` | | | Always releasable. TestFlight builds come only from here. |
| `phase/<n>-<slug>` | `main` | `main` | One per roadmap phase. |
| `<type>/p<n>-<short-name>` | phase branch | phase branch | One task. |
| `hotfix/<short-name>` | `main` | `main` | Urgent fix to released code. |

- Phase branches: `phase/0-foundation`, `phase/1-capture-confirm`, `phase/2-intelligence`, `phase/3-health-mindful`, `phase/4-bite-mascot` (long-lived, runs alongside the others), `phase/5-polish-testflight`.
- Work branch `<type>` is one of `feature`, `fix`, `chore`, `docs`, `test`, `refactor`. Add the PRD ID when there is one: `feature/p1-cap-5-barcode`.
- Work branches cannot live under `phase/...`: Git cannot hold a branch `phase/0-foundation` and branches beneath it at the same time.

**Merging**

- Work branch into phase branch: squash merge through a PR. The squash commit title follows [Conventional Commits](https://www.conventionalcommits.org/): `feat(capture): add barcode scanning (CAP-5)`.
- Phase branch into `main`: a PR opened only after the phase exit gate passes and the owner signs off. Merge with a **merge commit** (not squash), so each task stays in history and `git log --first-parent main` shows one entry per phase.
- Tag the phase merge commit `phase-<n>`. The phase PR sets `MARKETING_VERSION` to `0.<n + 1>.0`. `1.0.0` is reserved for the App Store launch.
- Hotfixes merge into `main`, then `main` is merged into every open phase branch.
- After each phase merge, merge `main` into any phase branch still open so long-lived branches don't drift.
- Even solo, every change goes through a PR so CI runs and the change is reviewed.
- Do not commit `xcuserdata` or `.xcuserstate` files.

## 11. Pull request template

The template lives in [`.github/pull_request_template.md`](../../.github/pull_request_template.md): What, Why (PRD / ADR), How to test, Screenshots (light, dark, largest Dynamic Type), and a checklist covering branch target, tests, lint, warnings, strings, accessibility, and docs.

## 12. CI

Xcode Cloud (Apple-only tooling, 25 compute hours a month included with the Apple Developer Program):

- **PR workflow:** every pull request into `main` or `phase/*`. `ci_post_clone.sh` runs `scripts/lint.sh`, then the Test action runs the `Bite` test plan on one iPhone simulator.
- **Release workflow:** every push to `main`. Test, then Archive, then TestFlight (Internal Testing).
- Locally: `xcodebuild test -scheme Bite -testPlan Bite -destination 'platform=iOS Simulator,name=<iPhone>'`.

## 13. Documentation

- Product decisions: `docs/product/`.
- Consequential technical decisions: an ADR in `docs/decisions/`.
- Public types in `Domain` and `Services` get doc comments explaining intent and constraints.
