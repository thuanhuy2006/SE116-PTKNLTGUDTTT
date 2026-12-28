# HUD sizing by dominant axis and bounds

Status: accepted

Supersedes: ADR-0001

ADR 0001 required every **HUD** element to size strictly as a ratio of viewport height (`ratio * vp.y`). That rule fails for wide-major horizontal components such as the bottom-centered boss health bar: a bar wide enough on 16:9 (`880 px` at `1152 x 648`, ratio `1.358`) computes to `1173 px` on a 4:3 canvas (`1152 x 864`, where `vp.x / vp.y = 1.3333`) and overflows the horizontal screen edges, whereas shrinking its width ratio to fit 4:3 leaves it undersized on 16:9. Meanwhile its vertical height must stay suppressed so it emphasizes boss fights without obstructing the 3D playfield or colliding with **Hint** (`%Hint`).

## Decision

- **Compact corner and edge HUD components** (`PlayerStatusCluster`, `WeaponBar`, `DayNightIndicator`, text readouts, and screen margins) remain sized by viewport-height ratios (`ratio * vp.y`) so their relative vertical footprint stays consistent across aspect ratios.
- **Wide-major horizontal components** (`BossStatusBar`) compute their available bounding box from both viewport axes independently: width is driven by viewport width (`bar_width_viewport_ratio * vp.x`, `768 / 1152` at `648p`, clamped within `vp.x - 2 * margin`), while height is capped independently by a suppressed viewport-height ratio (`bar_height_ratio * vp.y`, `76 / 648` at `648p`). `Frame` uses a shader-driven `ThreeSliceFrame` `TextureRect` (`frame_boss_dragon.png`, `1608 x 300`, `ui/components/three_slice_frame.gdshader`) that preserves native left/right cap aspect ratios while stretching only the plain center rail inside `[max_w, max_h]`, clearing **Hint** above and the `SkillTree` button at bottom-right.
- **Viewport access boundary**: only `GameHud` reads the viewport size; it pushes `apply_viewport_height(vp.y)` to height-driven components, `apply_viewport_size(vp)` to dual-axis components (`BossStatusBar`), and exposes `layout_viewport_size` for `HudHost` to forward `apply_viewport_size(vp)` to passive `HudFeedback` and `DamageNumbers` overlays.
- **Editor preview and stretch transform**: scene preview values stay authored at the `1152 x 648` reference canvas, and Godot's `canvas_items` stretch (`expand` aspect) continues to scale physical pixels for higher-resolution displays. Standalone `@tool` components opened in the editor seed preview dimensions from `display/window/size/viewport_width` and `display/window/size/viewport_height`.

## Considered Options

- **Retaining pure viewport-height ratios (ADR 0001)**: rejected because wide horizontal bars either overflow 4:3 or stay too narrow on 16:9.
- **Fixed canvas pixel dimensions**: rejected because compact corner clusters shrink or bloat disproportionately on non-16:9 aspects.
- **Non-uniform stretching of `assets/ui/frame-boss-hp.svg`**: rejected because it distorts the dragon heads and central skull crest.

## Consequences

- `docs/adr/0001-hud-sizing-by-viewport-height-ratio.md` is superseded by ADR 0009.
- `BossStatusBar` exposes `apply_viewport_size(vp: Vector2)` and sizes within viewport bounds with undistorted **Frame** endcaps via `three_slice_frame.gdshader`.
- Multi-canvas HUD tests (`1152 x 648`, `1920 x 1080`, `1152 x 864`, `1536 x 648`) verify bounded width, suppressed height, undistorted boss **Frame** endcaps, widened unclipped title rail, and zero overlap with **Hint**.
