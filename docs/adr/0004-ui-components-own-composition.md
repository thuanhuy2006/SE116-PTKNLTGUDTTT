# UI components own composition, not content or flow

Status: accepted

A UI component under `ui/` owns where an element sits, how it scales, and how it draws a value it was given. It does not own the value's meaning, where the value came from, or the flow that produced it. References to game or menu state belong to a host. The hosts are `ui/hud/hud_host.gd`, `ui/title/title_screen.gd`, `ui/level_select/level_select.gd`, and `ui/options/options_screen.gd` (ADR 0006). `ui/hud/hud_host.gd` is game code and may read `Foxy3D`, `Health`, `DayNight`, and `WeaponHolder` because wiring game state into the HUD is its only job. The menu hosts may read the menu autoloads because wiring the menu flow is their job. The components under `ui/hud/`, `ui/components/`, `ui/title/`, `ui/level_select/`, and `ui/options/` may not. The boundary is an acceptance criterion, not a style preference: the HUD and menu acceptance suites scan the component scripts for gameplay and flow tokens, and the editor preview and standalone tests below are checks that fail when the boundary is crossed.

## Rule 1: A UI component owns composition, never content or flow

A HUD knows where an element sits, how it scales, and how it draws a value it was given. It does not know that the value is health, that the source is `Health.changed`, that `is_night` must be inverted before display, or that a boss entity exists. A HUD component script that contains a group lookup, an autoload reference, an input check, a scene path, or a gameplay node path has crossed the boundary.

The contract is:

- Inputs: scene overrides, exported ratios and colors, node references assigned by the scene, and display values pushed through public setters (`set_player_health(current, max_val)`, ...) or the `bind_event_source(source)` subscription helper.
- Outputs: no domain gameplay events. A display component declares no gameplay signal and emits nothing the host must interpret; presentation is the entire output. The one permitted composition output is `layout_changed`, which carries no payload: a composite emits it when an owner-consumed layout parameter changes, so its owner can re-run its own layout. An interactive component exposes only the intrinsic signals of the control it extends (`BaseButton.pressed` for `TexturedActionButton`), never a domain event of its own.
- Fixed contracts: viewport-height-ratio sizing (ADR 0001), the HP visual standard (colors, damage animation timings), the cluster height relation (gauge column total = avatar diameter), the weapon-slot square ratio, and the boss bar's one-way visibility rules.

The host side (`ui/hud/hud_host.gd`) is game code, not a UI component: it may reference `Foxy3D`, `Health`, `DayNight`, and `WeaponHolder` - that is its job. The menu hosts are flow code in the same way (ADR 0006). The boundary applies to the components under `ui/hud/`, `ui/components/`, `ui/title/`, `ui/level_select/`, and `ui/options/`.

## Rule 2: The scene tree is the specification; the script is an adjustment layer

A HUD that exists only after `_ready()` is not reviewable, not editable, and not testable in the editor. The visible hierarchy - avatar circle, three gauges, four weapon slots, day/night circle, boss bar - must exist in the `.tscn` files and must be visible when a scene is opened. Scripts may calculate sizes from exported ratios, build styleboxes from exported colors, and expose API; they may not create the visible tree.

The legacy pattern in `ui/jungle_hud.gd`, where the entire HUD is assembled in `_ready()` on a `CanvasLayer`, is explicitly not repeated. The objection is to defining UI in code, not to the `CanvasLayer` node when a host scene needs one.

Scene preview values are authored at the base canvas, 1152x648: avatar 71.9928, gauges 180.0144x14.3856, weapon slot 38.4264, boss bar 252.0072, margins 11.988. Those are the same numbers the tool scripts compute at that height, so the authored values and the computed values agree and an editor save of a composite scene produces no diff. They remain the runtime baseline: the component scenes recompute no layout in `_ready` at runtime, and the acceptance suite asserts the authored sizes. The editor preview does recompute, because the components are tool scripts that seed the project viewport height in the editor, so a ratio edit shows immediately. The spec's 1080p numbers survive as conversion notes (`ratio = value / 1080`) and reappear as physical pixels at a 1080p window through the 1.667 canvas scale.

## Consequences

- No HUD component script contains `change_scene`, `quit`, `Input`, `mouse_mode`, pause, save, `get_nodes_in_group`, `DayNight`, `Health`, `current_weapon`, or `tr(`. The acceptance suite scans for these. Hosts are the only exempt files, and ADR 0006 lists them: `hud_host.gd`, `title_screen.gd`, `level_select.gd`, and `options_screen.gd`.
- Every visible element is a scene property, not a constant in a script. Exported colors and ratios mirror the scene's authored preview values.
- Layout numbers are ratios of the viewport height (ADR 0001); scripts convert them to canvas units at runtime.
- Editor preview of the default layout is an acceptance criterion for every scene.
- The HUD is testable standalone: instantiate `game_hud.tscn`, call setters, read the display.
- A new UI component joins the scanned component list (leaves, composites, roots) instead of adding an exemption. A component that needs gameplay data gets a host, not an exception.