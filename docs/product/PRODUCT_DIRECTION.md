# Bite: Product Direction

| | |
|---|---|
| Status | Baseline v1 |
| Last updated | 2026-10-09 |
| Owner | Kushagra Sinha |
| Related | [MVP PRD](MVP_PRD.md), [Initial Findings](../research/INITIAL_FINDINGS.md), [Roadmap](ROADMAP.md), [Mascot Principles](../design/MASCOT_PRINCIPLES.md) |

This document says why Bite exists and what it must always be. It should change rarely. Scope for a specific release lives in the PRD.

## 1. Vision

Bite is an Apple-native nutrition companion that helps people notice what they eat, without guilt.

**Promise:** Point. Confirm. Learn.

- **Point.** Capture or describe a meal in seconds.
- **Confirm.** Bite proposes an honest estimate; the user corrects it quickly.
- **Learn.** Bite remembers corrections and turns logs into calm, useful trends.

## 2. Focus

In priority order:

1. **Mindful nutrition.** Awareness of eating patterns, not restriction.
2. **General trend awareness.** What, when, and how consistently someone eats.
3. **Macro tracking.** Calories, protein, carbohydrates, fat.

Bite is **not** a weight-loss or dieting app. It does not set targets in the MVP, and it never ranks food as good or bad.

## 3. Persona

**Primary: the design-conscious iPhone user.**

- Lives in the Apple ecosystem and values native behavior, privacy, and restraint.
- Notices polish: motion, typography, haptics, transitions.
- Abandons apps that feel cluttered, ad-driven, or guilt-inducing.
- Wants nutrition awareness without the effort of a spreadsheet-style tracker.

The founder is the initial taste benchmark. Friends evaluate the UX through TestFlight.

## 4. Core habit

> Capture or describe a meal right before or after eating, then confirm Bite's estimate in under 15 seconds.

Every product decision should make this loop faster, more trustworthy, or more pleasant.

```mermaid
flowchart LR
    Capture --> Estimate
    Estimate --> Confirm
    Confirm --> Save
    Save --> Learn
    Learn --> Trends
    Trends --> Capture
```

## 5. Product principles

1. **Honest over impressive.** Show confidence and ranges. Never present an estimate as fact.
2. **Correction is a first-class feature.** Editing an estimate must be faster than retaking a photo.
3. **Local-first and private.** Processing happens on the device by default. Photos stay on the device.
4. **Apple-native, Bite-distinct.** Follow the Human Interface Guidelines; earn identity through the mascot, palette, and motion, not custom chrome.
5. **Calm, not compulsive.** No punitive streaks, guilt notifications, or engagement traps.
6. **Every screen has one job.** Dense data is fine; noise is not.
7. **Quality over speed of delivery.** Ship when it is good, not when it is due.

## 6. Non-negotiables

- Every AI estimate is editable before saving.
- Low-confidence results require confirmation.
- Failures are explained in plain language with a way forward.
- Mindful Mode can hide calories everywhere, including widgets, notifications, share cards, and mascot speech.
- HealthKit writes only user-confirmed data, and stays in sync on edit and delete.
- Food is never labeled good, bad, clean, junk, cheat, or unhealthy.
- Reduce Motion and Dynamic Type are fully respected.
- Deleting a meal deletes its photo.

## 7. Anti-goals

- Gamified pressure (streak loss, mascot sadness, "you failed" states).
- Calorie targets or body-weight goals in the MVP.
- Withholding features from users who decline to share sensitive data such as weight.
- Ads, data brokerage, or any use of health data for marketing.
- Promising lab-grade accuracy from a single photo.
- Customization for its own sake. Opinionated defaults beat settings.

## 8. Bite, the mascot

Bite is a warm orange blob with a bite taken out of it. It is the product's personality, not a game character.

**Role.** Every appearance does one of four jobs: orient, explain, reassure, or celebrate.

**Voice.** Always first person.

- Warm, curious, concise.
- Never judgmental, never medical, never distressed by missed logging.
- Never comments negatively on calories, portions, or body weight.
- Respects Mindful Mode: Bite never says a hidden calorie number.

Examples:

- "Hi Kushagra, wondering what you'd like for lunch today?"
- "I'm least certain about the sauce and the rice portion."
- "Bite is a coffeeholic. Help Bite find a freshly brewed espresso." (personality, not a purchase prompt)

Messages appear in a Bite-specific speech bubble, not a copy of iMessage.

**Presence.**

| Context | Bite behavior |
|---|---|
| Home, onboarding, account | Large, top-center, touch-interactive |
| Scan and analysis | Small, bottom-right, magnifying-glass scanning animation |
| Results and diary | Small expressive reactions (thinking, joy) |
| Dense forms, settings, Health permissions, analytics | Absent or static |

Bite cannot be removed from the product, but users can stop autonomous movement with **Reduce Bite animations**, and Bite becomes static when system Reduce Motion is on.

Details are in [Mascot Principles](../design/MASCOT_PRINCIPLES.md).

## 9. Visual direction

Bite should feel like a first-party Apple app with a warm identity: generous space, system typography, native materials, restrained motion, tactile haptics.

**Palette.** Mandarin keeps the mascot recognizable, plum adds adult depth, and sage handles calm information without implying "healthy green".

| Token | Light | Dark | Use |
|---|---|---|---|
| `background` | `#FFF8F0` | `#121416` | App background |
| `surface` | `#FFFFFF` | `#1B1D20` | Cards, sheets |
| `surfaceMuted` | `#F4EEF2` | `#282329` | Grouped backgrounds |
| `textPrimary` | `#27242B` | `#F7F4EF` | Body and titles |
| `textSecondary` | `#686169` | `#C8C0BC` | Supporting text |
| `brandOrange` | `#E85D24` | `#FF9B54` | Mascot, non-text accents |
| `brandOrangeStrong` | `#C84616` | `#FFB47A` | Controls with text |
| `brandSoft` | `#FFD8BF` | `#4B2C20` | Highlights, selection |
| `plum` | `#7C3E66` | `#D9A5CA` | Secondary accent |
| `sage` | `#2C6E63` | `#88C8BC` | Informational states |
| `divider` | `#E7DDD8` | `#34373A` | Separators |
| `textOnBrand` | `#FFFFFF` | `#27242B` | Labels on `brandOrangeStrong` |
| `prominentFill` | `#C84616` | `#C84616` | Tint of `.glassProminent` buttons |

**Contrast rule.** White text on `#E85D24` is about 3.49:1 and fails for body text. Use `brandOrangeStrong` behind labels, with `textOnBrand` on top: white in light mode (4.83:1), dark text in dark mode (8.78:1), because white on `#FFB47A` fails. System prominent glass buttons always draw white content, so they use `prominentFill`, which stays `#C84616` (4.83:1 with white) in both modes. Color is never the only signal. `BiteDesignSystemTests` checks every text/background pair against WCAG AA (4.5:1) in both modes.

**Macro colors** must stay distinguishable for common color-vision deficiencies, so they use blue, gold, and plum hues rather than red/green. They are labels, not judgments, and always appear next to a text label.

| Token | Light | Dark | Use |
|---|---|---|---|
| `macroCalories` | `#C84616` | `#FFB47A` | Calories (same as `brandOrangeStrong`) |
| `macroProtein` | `#2F6DB5` | `#8DB8F0` | Protein |
| `macroCarbohydrates` | `#946000` | `#F2C46D` | Carbohydrates |
| `macroFat` | `#7C3E66` | `#D9A5CA` | Fat (same as `plum`) |

## 10. Platforms

- **MVP:** iPhone only, on devices that support on-device Apple Intelligence, including iPhone Duo.
- **Enhanced:** LiDAR-equipped Pro models get depth-assisted portions and a "Works best on this iPhone" note.
- **Later:** iPad, Mac, Apple Watch. Layouts and architecture must scale from the start.

## 11. Business direction

- MVP ships to TestFlight only, with no purchases.
- Monetization is decided after the MVP proves the habit.
- When it comes, pricing must be honest: annual total shown, trial terms clear, no hidden paywall at the end of onboarding.

## 12. How we measure success (MVP)

- Median confirm time for a repeat meal is under 15 seconds.
- A tester logs at least one meal on most days in their first two weeks.
- Low-confidence results are corrected rather than abandoned.
- Testers describe Bite as calm and polished, not judgmental or childish.
- Crash-free sessions are at least 99.5%.
