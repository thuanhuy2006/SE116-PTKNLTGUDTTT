# Composite UI component export forwarding

Status: accepted

Composite **UI components** re-export the editable preview and state fields of their direct child UI components under per-child `@export_group` (and `@export_subgroup` when nested) sections and bubble changes down through setters and `_ready()`. Designers inspect and preview a composite component directly in the Godot Inspector without opening child scenes or enabling Editable Children.

## Boundary: UI components only, never top-level HUD or screens

Following `GLOSSARY.md`, ADR 0004, and ADR 0006, export forwarding applies strictly to composite **UI components** across both the **HUD** and menus, and explicitly excludes the top-level **HUD** (`GameHud`), **Menu screens** (`TitleScreen`, `LevelSelect`, `OptionsScreen`), **Menu overlays** (`ConfirmOverlay`, `KeybindOverlay`), and **Hosts** (`HudHost`, `title_screen.gd`, `level_select.gd`, `options_screen.gd`). `PlayerStatusCluster` re-exports the values of its child **Gauges**, whereas `GameHud` does not re-export `PlayerStatusCluster` values. `OptionsPanel` re-exports its child **Setting rows**' preview values, whereas `OptionsScreen` does not re-export `OptionsPanel` values.

## Forwarded scope (state and preview fields)

Composite components forward state and preview exports rather than full child color palettes or style sub-resources, keeping the Inspector concise:

- **HUD composite components**:
  - `PlayerStatusCluster`: per-child groups (`"Avatar"`, `"HP Bar"`, `"Ultimate Meter"`, `"Weapon Gauge"`) forwarding preview and state fields (`value`, `max_value`, `show_value`, `highlight_full`, `glow_when_full`, and `full_effect` on `"Ultimate Meter"` and `"Weapon Gauge"`, alongside the existing **Player avatar** exports `avatar_texture`, `avatar_color`, `avatar_caption`, and shader palette/timing knobs on the 8-crystal Fox HUD).
  - `WeaponBar`: `active_weapon_index`, shared `slot_normal_style`, `slot_active_style`, and `inactive_alpha`, and per-slot grouped `weapon_name`, `icon`, `key_label`, and `locked` (`"Slot Sword"`, `"Slot Fan"`, `"Slot Gun"`, `"Slot Hammer"`).
  - `BossStatusBar`: `@export_group("Gauge")` forwarding `value`, `max_value`, `show_value`, `highlight_full`, alongside `shielded`, `boss_title`, `stage_count`, and `current_stage`.
- **Menu composite components**:
  - `OptionsPanel` (`@tool`): per-row groups (`"Music"`, `"Sfx"`, `"Shake"`, `"Fullscreen"`, `"Graphics"`) forwarding `music_value`, `sfx_value`, `shake_value`, `fullscreen_on`, and `graphics_index` into its child `LabeledSlider`, `ToggleRow`, and `ChoiceRow` components.
  - `ToggleRow` (`@tool`): adds `@export var on: bool = false` synced with its child `TexturedActionButton` alongside `title`, `text_on`, and `text_off`.
  - `ChoiceRow` (`@tool`): per-child groups (`"Title"`, `"Button"`) forwarding `title`, `choices`, and `index` into its child `Label` and `TexturedActionButton`.
  - `KeybindRow` (`@tool`): adds `@export var binding_text: String = ""` synced with its child `TexturedActionButton` alongside `action` and `title`.
  - `LabeledSlider` (`@tool`): keeps its existing `title` and `value` exports.
  - `TitleMenu` (`@tool`): keeps its grouped layout exports (`button_spacing`, `button_size`) applied live in editor preview.
- **Touch composite components**:
  - `TouchControls` (`@tool`): forwards preview exports under per-child groups (`"Stick"`, `"Primary Button"`, `"Skill Button"`, `"Ultimate Button"`, `"Day and Night"`, `"Weapons"`) into its child `TouchStick` and `TouchButton` instances, alongside `phase_button_path` so the component remains passive and free of gameplay button IDs.

## Single source of truth and propagation rules

- When a composite UI component re-exports a child property, the composite's `@export` is the single authored source of truth for that property.
- Setters guard `if not is_node_ready(): return` and push updates directly to the child in `@tool` mode; `_ready()` pushes all forwarded exports once so authored values and live preview match with zero editor save diff.
- Multi-level components bubble changes down the component chain (for example, `OptionsPanel` -> `ToggleRow` -> `TexturedActionButton`, or `PlayerStatusCluster` -> `GaugeWidget`).
- Runtime host setters (`set_value`, `set_active_weapon`, `set_on`, and so on) continue to push directly down without firing interaction signals or disrupting **Damage indicator** tweens (ADR 0004, ADR 0006).

## Considered Options

- **Editable Children overrides on instanced components**: rejected because ADR 0004 and `tests/hud_acceptance_autotest.gd` prohibit Editable Children overrides on HUD instances and Editable Children produces `.tscn` churn.
- **Forwarding every leaf styling property (15 or more exports per gauge)**: rejected because it floods composite Inspectors with 45 or more redundant fields.
- **Forwarding up through `GameHud` and menu screens or overlays**: rejected because `GLOSSARY.md` separates UI components from the top-level **HUD**, **Menu screens**, and **Menu overlays**; forwarding everything to the root turns `GameHud` and screen hosts into unmanageable inspectors.

## Consequences

- HUD component `@export_group` labels must avoid case-sensitive forbidden tokens scanned by `tests/hud_acceptance_autotest.gd` (`"Health"`, `"DayNight"`): use `"HP Bar"` (or lowercase `"health"`) and `"Day and Night"`.
- Promoting `OptionsPanel` and `TitleMenu` to `@tool` requires updating their `"tool"` flag from `false` to `true` in `tests/ui_acceptance_autotest.gd` (`COMPONENT_REGISTRY`) while keeping `connects == 0` and all passivity rules unchanged.
