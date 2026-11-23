# HUD asset frames, apertures, and tucked gauges

Status: accepted

The HUD adopts the SVG frames and icons in `assets/ui/` and the `1152 x 648` reference mockup. Decision: circular instruments draw their content inside a clipped aperture under a frame texture, the player gauges tuck behind the avatar and fill across their exposed width, weapon slots switch to light backgrounds instead of recoloring the icons, the boss frame SVG is re-authored to fit beside the control footer, and `Foxy3D` passive stacks feed the weapon gauge instead of the ultimate meter. Sizes follow ADR 0001 (`ratio = value / 648`) and component boundaries follow ADR 0004; every number below is in canvas units at the `1152 x 648` base canvas.

## Frames and apertures

`CircularFrameWidget` gains `frame_texture: Texture2D`, `aperture_ratio: float`, and `overbleed_ratio: float = 0.01`. The frame draws above `Caption`. `aperture_ratio` stores the transparent opening of the frame SVG as a fraction of its width: `0.640625` (`164 / 256`, `r = 82`) for `frame-player.svg` and `0.6875` (`176 / 256`, `r = 88`) for `frame-day-night.svg`.

When `frame_texture` is set, `Circle`, `Art`, and `Caption` are sized to `(aperture_ratio + overbleed_ratio) * diameter` and centered, inside a circular `Panel` with `clip_children = CLIP_CHILDREN_ONLY`. The extra `1%` tucks the content under the inner rim of the frame so no seam shows between content and frame, and the clip keeps rotating icons inside the aperture. When `frame_texture` is null, the content spans `1.0 * diameter`, as before.

Rejected: sizing the content to the full diameter and relying on the frame to cover the overflow. The frames are circular, so content spanning the full square would show past the frame ring.

## Fallback disc visibility

`Circle`, the fallback color disc, is visible only when the content texture is null (`Circle.visible = (texture == null)`). When a texture is set, `Circle` and `Caption` are hidden and only `Art` and `Frame` render. A disc behind an icon with transparent edges would show as a colored ring inside the aperture, and the fallback exists only for missing content.

The avatar has no Foxy avatar art in `assets/`, so it keeps `texture = null`, the `#E8A0BF` fallback disc, and the `"Foxy"` caption inside `frame-player.svg`.

## Day and night dial

`DayNightIndicator` holds the day and night icons on an internal `DialPivot`, `180 deg` apart, with the pivot `0.375 * diameter` below the aperture center. A phase switch tweens the pivot by `-180 deg` (counter-clockwise): the outgoing icon sweeps left out of the aperture and the incoming icon enters upright from the right. The initial phase and the texture-cleared fallback snap without animation, so a level never opens mid-turn.

`icon-night.svg` has its artwork shifted `-5 px` horizontally in its `128 x 128` space. The shift centers the crescent optically in the aperture; correcting the asset keeps the dial symmetric and avoids a per-icon offset property in the component.

## Tucked staggered player gauges

`GaugeColumn` draws behind `Avatar`, and all three player gauges start at the avatar's horizontal center (`x = 73`). `GaugeWidget` gains a `leading_inset` (`48`, half the avatar diameter) and right-rounded corners (`3`, scaled with viewport height). The hidden left ends sit behind the `frame-player.svg` frame ring across `y = 52..110`, so the gauges read as attached to the avatar with no gap.

| Gauge | Full tucked size | Exposed width (from x = 121) | Exposed right edge |
| --- | --- | --- | --- |
| Health bar | 318 x 20 | 270 x 20 | x = 391 |
| Ultimate meter | 298 x 16 | 250 x 16 | x = 371 |
| Weapon gauge | 278 x 16 | 230 x 16 | x = 351 |

The column starts `27` below the cluster top, with `3` between gauges. The cluster outer rect is `x = 25..391`, `y = 25..121`.

The fill maps `0..100%` across the exposed width, from the avatar edge (`x = 121`) to the gauge's right edge, not across the full tucked width. When `value > 0`, the tucked region fills solid; when `value == 0`, it is empty. The `Value` text centers in the exposed width (`cx = 256`, `246`, and `236`). Mapping across the full width would hide the lowest `15%` of every gauge (`48 / 318` for the health bar) behind the avatar, so a nearly empty health bar would look empty.

Rejected: the earlier contract of an equal-height gauge column beside the avatar (column total height equal to the avatar diameter). It does not match the reference layout.

Only `UltimateMeter` uses `highlight_full`, and only `HealthBar` uses the HP red. `GameHud.weapon_colors` moves Sword to `#58ACF0` to match the reference weapon gauge blue.

## Light weapon slots for dark icons

The four weapon icons (`icon-sword.svg`, `icon-fan.svg`, `icon-gun.svg`, `icon-hammer.svg`) are `#0F2544` dark navy silhouettes and stay unmodified. `WeaponSlot` switches to light fills so the icons and the fallback `Name` label (`#0F2544`) keep a contrast of at least `9.5:1`:

- `normal_style`: `#C5CDD8` fill, `2 px` `#888888` border.
- `active_style`: `#E8EDF3` fill, `2 px` `#FFFFFF` border.

Rejected: recoloring the icon SVGs to suit the earlier dark slots. The assets stay as delivered.

The weapon bar uses `64 x 64` slots with `12` spacing (total height `292`), a left margin of `25`, and a `+5` vertical offset, placing the slots across `y = 183..475`.

## Adapted boss frame

`frame-boss-hp.svg` is re-authored from a `960 x 180` viewBox to `700 x 108`. Rendered at `0.5x`, it occupies `350 x 54` anchored bottom-right at a `25` margin (`x = 777..1127`, `y = 569..623`). Its aperture is `x = 70..630`, `y = 52..100` in SVG space, `280 x 24` on screen. Compact dragon heads occupy `x = 4..80` and `x = 620..696`, the skull crest occupies `y = 6..54` above the centered readout, and a claw finial occupies `y = 100..108`.

`BossStatusBar` draws its inner `GaugeWidget` inside the aperture behind the frame overlay, with `fill_color = #EB3434`, `shield_fill_color = Color(0.55, 0.6, 0.65)`, `damage_indicator_color = #8B0000`, `text_color = #FFFFFF`, `background_color = #1C1515`, and a transparent track border, because the frame supplies the outer rim. The root stays hidden by default and keeps the two-phase damage blink and drain.

The control footer wraps (`AUTOWRAP_WORD_SMART`) at `12` font size, `#DDDDDD`, with its right bound `25` left of the boss bar (`x = 25..752`). It keeps the `25` gap to the boss bar and stays `18` below the hint (`y = 531..551`).

Rejected:

- The original `960 x 180` frame at `0.5x` (`480 x 90`) breaks the `25` gap to the control footer.
- 9-slice stretching of the original frame distorts the central skull crest.

## Passive stacks feed the weapon gauge

`ui/hud/hud_host.gd` connects `player.passive_changed`, and the initial `passive_stacks` and `max_passive` push in `bind()`, to `hud.set_weapon_resource` instead of `hud.set_ultimate_charge`. `Foxy3D` passive stacks power the weapon Hold and Skill E abilities, so they are a weapon resource, not ultimate charge. `UltimateMeter` stays at `"0 / 100"` until an ultimate charge producer exists. The change is host wiring only; no component reads gameplay state (ADR 0004).

## Consequences

- HUD elements absent from the reference keep their spacing to the nearest HUD element: the amber counter `11.988` below the player cluster, the zone readout `0` below the day and night indicator, and the counter, notification banner, and hint unchanged.
- Editing `frame-boss-hp.svg` or `icon-night.svg` requires `godotw --headless --path . --import` before headless suites run, so the imported textures match the SVG geometry.
- `aperture_ratio` is a property of each frame asset. A replacement frame SVG must update the ratio in the scene that uses it.
