# HUD asset frames, apertures, and tucked gauges

Status: accepted

The HUD adopts the SVG frames and icons in `assets/ui/` and the `1152 x 648` reference layout. Decision: circular instruments draw their content inside a clipped aperture under a frame texture, the player gauges tuck behind the avatar and fill across their exposed width with a four-stop vertical light gradient and outlined white readout, full highlight triggers at or above maximum (`>=`), weapon slots switch to compact dark backgrounds with light SVG icons and a light active border, the boss frame SVG is extended and bottom-centered without a control footer, and `Foxy3D` passive stacks feed the weapon gauge instead of the ultimate meter. Sizing follows ADR 0009 (dominant-axis sizing with bounds) and component boundaries follow ADR 0004 and ADR 0008; every number below is in canvas units at the `1152 x 648` base canvas.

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

Only `UltimateMeter` and `WeaponGauge` use `highlight_full`; `HealthBar` keeps `highlight_full = false`. `WeaponGauge` previews `20 / 20` matching `Foxy3D.max_passive = 20`, with `full_fill_color = #73B8F0`. `GameHud.weapon_colors` uses Sword `#58ACF0` to match the reference weapon gauge blue.

`GaugeWidget` triggers `highlight_full` when `max_value > 0.0 and value >= max_value` so float dragging in the Inspector previews the full highlight reliably without falsely triggering at `0 / 0`. Every gauge `Fill` renders a scene-authored vertical four-stop light gradient (`Bright`, `Most bright`, `Dim`, `Most dim`, almost black) over the fill only, leaving `DamageFill` flat for contrast during blink and drain, and uses `#FFFFFF` readout text with a dark outline across all four HUD gauges so readouts stay legible across the lower dimmed stop.

## Dark weapon slots, light icons, and compact weapon bar

The four weapon icons (`icon-sword.svg`, `icon-fan.svg`, `icon-gun.svg` including its trigger stroke, `icon-hammer.svg`) are recolored to light `#E8EDF3` silhouettes so `WeaponSlot` can keep a darker, less distracting background while maintaining `>= 10:1` contrast on both icons and the `#E8EDF3` fallback `Name` label:

- `normal_style`: `#252628` fill, `2 px` `#5E646E` border.
- `active_style`: `#34373C` fill, `2 px` `#FFFFFF` border.

Rejected: keeping light `#C5CDD8` and `#E8EDF3` slot backgrounds with dark icons, which proved too bright and distracting during gameplay.

The weapon bar uses compact `48 x 48` slots (`0.074074 * h`) with `8` spacing (`0.012346 * h`, total height `216`), a left margin of `25` (`0.038580 * h`), and a `-30` vertical offset (`offset_y_ratio = -0.046296`), placing the slots across `y = 186..402` clear of the amber counter above and the centered boss bar below.

## Extended centered boss frame and removed control footer

`GameHud` removes `%KeyFooter` (**Control footer**) and its footer exports while preserving `%Hint` (**Hint**) and retaining **Control footer** in `GLOSSARY.md`. Removing the footer clears the bottom edge so the boss health bar centers cleanly without horizontal crowding.

`frame-boss-hp.svg` is re-authored to a `1760 x 136` viewBox. Rendered at `0.5x`, it occupies `880 x 68` anchored bottom-center at a `16` bottom margin (`x = 136..1016`, `y = 564..632` at `1152 x 648`), keeping `Hint` (`y = 531..551`) unobstructed above it. Its aperture is `x = 92..1668`, `y = 64..124` in SVG space, `788 x 30` on screen (+25% taller and ~2.8x wider than the earlier `280 x 24` gauge). Roaring dragon heads occupy `x = 4..100` and `x = 1660..1756`, the skull crest occupies `y = 6..64` above the centered readout, and a claw finial occupies `y = 124..136`. Following ADR 0009, `BossStatusBar` sizes from `apply_viewport_size(vp)` by computing bounded viewport-width span and a suppressed viewport-height cap while preserving the SVG's native aspect ratio so 4:3 (`1152 x 864`) suppresses height instead of overflowing or stretching.

`BossStatusBar` draws its inner `GaugeWidget` inside the aperture behind the frame overlay, with `fill_color = #EB3434`, `shield_fill_color = Color(0.55, 0.6, 0.65)`, `damage_indicator_color = #8B0000`, `text_color = #FFFFFF`, `background_color = #1C1515`, and a transparent track border, because the frame supplies the outer rim. The root stays hidden by default and keeps the two-phase damage blink and drain. Optional passive `boss_title` and `stage_count` / `current_stage` indicators sit in the upper frame rail flanking the central skull crest and stay hidden when empty or `<= 0`, allowing multi-stage bosses such as Pharaoh Khafra to use `GameHud` directly under ADR 0005 without a duplicate `CanvasLayer`.

Rejected:

- Keeping `BossStatusBar` under pure ADR 0001 height-ratio sizing (`1.358 * h` overflows 4:3 canvases horizontally).
- Non-uniformly stretching the earlier `700 x 108` frame horizontally, which distorts the dragon heads and central skull crest.

## Passive stacks feed the weapon gauge

`ui/hud/hud_host.gd` connects `player.passive_changed`, and the initial `passive_stacks` and `max_passive` push in `bind()`, to `hud.set_weapon_resource` instead of `hud.set_ultimate_charge`. `Foxy3D` passive stacks power the weapon Hold and Skill E abilities, so they are a weapon resource, not ultimate charge. `UltimateMeter` stays at `"0 / 100"` until an ultimate charge producer exists. The change is host wiring only; no component reads gameplay state (ADR 0004).

## Consequences

- HUD elements absent from the reference keep their spacing to the nearest HUD element: the amber counter `11.988` below the player cluster, the zone readout `0` below the day and night indicator, and the counter, notification banner, and hint unchanged.
- Editing `frame-boss-hp.svg`, `icon-night.svg`, or the four weapon icon SVGs requires `godotw --headless --path . --import` before headless suites run, so the imported textures match the SVG geometry and colors.
- `aperture_ratio` is a property of each frame asset. A replacement frame SVG must update the ratio in the scene that uses it.
