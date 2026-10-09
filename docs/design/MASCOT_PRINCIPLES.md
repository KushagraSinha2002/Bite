# Bite Mascot Principles

| | |
|---|---|
| Status | Baseline v1 |
| Last updated | 2026-10-09 |
| Related | [Product Direction §8](../product/PRODUCT_DIRECTION.md#8-bite-the-mascot), [ADR-002](../decisions/ADR-002-mascot-rendering.md), [Art/Bite3D](../../Art/Bite3D/README.md) |

## 1. Character

Bite is a soft, warm-orange blob with a bite taken out of its top-right edge, large glossy amber eyes, a small open smile, and blush cheeks. It feels like a water balloon: it squishes, wobbles, and settles.

Bite is a companion and witness, never a judge, coach, or pet that suffers.

## 2. The four jobs

Every appearance must do at least one:

1. **Orient:** "Here's where you capture a meal."
2. **Explain:** "I'm least certain about the rice portion."
3. **Reassure:** "No worries, describe it instead."
4. **Celebrate:** a short hop after the first scan.

If an appearance does none of these, remove it.

## 3. Expression and state catalog

| State | Trigger | Motion | Interactive |
|---|---|---|---|
| `idle` | Default | Slow float, periodic blink | Where allowed |
| `greet` | Home appear, onboarding | Small bounce, eyes widen | Yes |
| `curious` | Waiting for capture | Head tilt, eyes track touch | Yes |
| `thinking` | Analysis running | Gentle sway, eyes up | No |
| `scanning` | Capture/analysis screen | Holds magnifying glass, sweep animation | No |
| `joy` | Meal saved | Short hop, squash on landing | No |
| `dance` | First scan, milestone | 2-3 s dance loop, then settle | No |
| `spinJump` | Rare celebration | Spin on vertical axis with jump | No |
| `reassure` | Failure, low confidence | Soft lean in, calm eyes | No |
| `sleepy` | Late night (00:00-04:00) | Heavy blinks, slow breathing | Where allowed |
| `morning` / `afternoon` / `evening` | Time of day | Expression and accessory variants | Where allowed |
| `coffee` | Personality moments | Holding an espresso cup | No |

**Forbidden states:** sad because of missed logging, sick, disappointed, angry, weight change, eating food realistically.

## 4. Interaction model (interactive screens only)

| Gesture | Response |
|---|---|
| Tap | Local dent at the touch point, quick blink, spring back |
| Press and hold | Deeper squash, eyes squint |
| Drag | Body stretches toward the finger, eyes follow, spring home on release |
| Flick | Wobble and settle (no throwing across the screen) |
| Idle touch nearby | Eyes track the finger |

**How it works:** authored shape keys (blend shapes) for dent, squash, stretch, lean, and facial states, blended by a damped spring driven by touch. This produces a water-balloon feel without a soft-body solver. See [ADR-002](../decisions/ADR-002-mascot-rendering.md).

Haptics: light impact on tap, soft continuous feedback on drag, success haptic on `joy`. No sound in the MVP.

## 5. Presence and size by screen

| Screen | Size | Behavior |
|---|---|---|
| Home | Large, top-center | Interactive, greeting bubble above |
| Onboarding | Large, centered | Interactive |
| Account (future) | Medium | Interactive |
| Capture / analysis | Small, bottom-right | `scanning`, non-interactive |
| Confirmation sheet | Small, beside confidence summary | `thinking` → `reassure` or `joy` |
| Diary | Small, in empty states and headers only | Static or subtle |
| Settings, dense forms, Health permissions, analytics | None | — |

## 6. Speech bubble

- Bite-specific bubble shape and color from the design system (not iMessage blue).
- One or two short lines. First person.
- Personalized where possible (name, time of day, recent context).
- Never mentions hidden calories (Mindful Mode).
- Dismisses itself; never blocks interaction.

## 7. Accessibility

- System **Reduce Motion:** Bite shows a static pose matching the current state.
- **Reduce Bite animations** (Settings): stops autonomous movement; touch reactions become minimal.
- Decorative instances are hidden from VoiceOver. Interactive instances expose a label ("Bite, your food companion") and an action.
- Speech bubble text is readable by VoiceOver and supports Dynamic Type.
- No flashing or rapid scale pulses.

## 8. Performance budgets (initial, to be measured)

| Budget | Target |
|---|---|
| Triangles (on-screen mascot) | 15k-35k |
| Textures | 1K default, 2K only for close-ups |
| Lights | One key light plus environment |
| Frame rate | 30 fps idle, 60 fps during touch |
| Rendering | Paused offscreen and in background |
| Asset size | 10-20 MB compressed for all mascot assets |
| Thermals | No warning in a 10-minute session on the oldest supported device |

## 9. Production pipeline

Blender (source, scripts) → USDZ export → Reality Composer Pro validation → RealityKit in the app. Workspace and conventions: [Art/Bite3D](../../Art/Bite3D/README.md).
