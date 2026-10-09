# ADR-002: Mascot rendering

- Status: Proposed (decided after the Phase 4 prototype comparison)
- Date: 2026-10-09

## Context

Bite must feel like a touchable water balloon on Home and onboarding, and show subtle expressive states elsewhere. It must be premium, accessible, and light on battery and app size.

## Options considered

1. **RealityKit 3D** from Blender via USDZ. Truly volumetric, native, supports gestures and animation. No runtime soft-body physics; water-balloon feel comes from shape keys and spring math. Heavier assets.
2. **Rive 2D.** State machines, touch input, small files, SwiftUI runtime. Not volumetric; third-party dependency.
3. **Custom Metal soft body.** Maximum realism, very high engineering cost.
4. **SceneKit.** Soft-deprecated; rejected.

## Decision (proposed)

- Build the master character in Blender regardless; it can render 2D assets too.
- Prototype the interactive Home mascot in **RealityKit** with shape-key deformation driven by a damped spring.
- Use static renders from the same Blender source for small contextual placements where 3D adds nothing.
- Compare against a Rive prototype only if RealityKit misses the performance budget.
- Reject Metal soft body and SceneKit for the MVP.

## Consequences

- One source of truth (Blender) for every Bite appearance.
- Shape-key quality determines how "physical" Bite feels; this needs iteration.
- Must enforce triangle, texture, and thermal budgets from the start.

## Revisit when

- RealityKit prototype exceeds budgets on the oldest supported device.
- Testers don't perceive the 3D version as more premium than 2D.
