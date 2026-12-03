# Menu components and hosts

Status: accepted

The menu screens apply ADR 0004: the scene tree is the specification and the script is an adjustment layer. This ADR records the split that the menu migration follows: one flow host per screen, passive scene-authored components, the acceptance scan lists, the overlay preview rule, the child-control signal pattern, and the world map's data-driven exception. It is the contract for the menu migration.

## One flow host per menu screen

Each menu screen has exactly one flow host script, and the existing HUD keeps the same arrangement. The host list is:

- `ui/hud/hud_host.gd` for the HUD
- `ui/title/title_screen.gd` for the title screen (including the Endless Mode entry overlay)
- `ui/level_select/level_select.gd` for the world map
- `ui/options/options_screen.gd` for the settings overlay

Hosts are game and flow code, not components. A host may call the autoloads (`GameManager`, `AudioManager`, `SettingsManager`, `SaveManager`), connect signals, set `disabled`, visibility, focus, and `process_mode`, and handle input. It is the only script allowed to read menu state and to turn a control signal into a game action.

Every permanent UI component script not in that host list is a component. Temporary asset placeholders (`ui/common/forest_silhouette.gd` and `ui/level_select/lock_icon.gd`) are not components and stay outside the registry until the art arrives; they carry a TODO and are not an ADR exception. The menu component folders are `ui/components/`, `ui/title/`, `ui/level_select/`, and `ui/options/`. A component owns composition only: where an element sits, how it scales, and how it draws a value it was given.

## The component scan lists

The acceptance suites scan component scripts for tokens that belong to a host. The menu scan adds the menu autoloads and `InputMap` to the HUD token list. A component script contains none of these:

- Autoload and input-map references: `GameManager`, `AudioManager`, `SettingsManager`, `SaveManager`, `InputMap`
- Flow and process calls: `get_tree`, `change_scene`, `quit`, `mouse_mode`, `paused`, `process_mode`
- Localization: `tr(`
- Input handlers: `_input`, `_unhandled_input`
- State assignment: `disabled =`
- Tree construction: `add_child`, `load(`, `preload(`
- Signal connections: `.connect(`

No component connects a signal. `TitleMenu` applies its fixed layout from its exported values and does not listen to `resized`. The HUD scan keeps its existing token list unchanged.

## Child controls carry the interaction signal

A composite component exposes the child control that the scene assigns to it: `LabeledSlider.slider`, `ToggleRow.button`, `KeybindRow.button`, and `TitleMenu.get_button(name)`. The host connects the child control's intrinsic signal, such as `Range.value_changed`, `BaseButton.pressed`, or `BaseButton.toggled`.

No menu composite declares `value_changed`, `toggled`, or any signal of its own. The interaction signal belongs to the control, and the meaning of the interaction belongs to the host.

## Overlay preview

Overlay scenes are authored visible so that opening the scene in the editor shows the real composition. The host scene instances each overlay with `visible = false`. Runtime visibility is host-owned.

## Disabled, process_mode, and input are host-owned

The host decides disabled state, visibility, focus, `process_mode`, and input handling. It applies them to its own nodes and to the child controls that a composite exposes. A component script never writes `disabled`, never sets `process_mode`, never handles `_input` or `_unhandled_input`, and never chooses which screen or overlay runs.

## Menu text

Static menu text is authored in the scene. Runtime content, such as level names, level states, and setting values, is pushed by the host through public setters. Components do not read the autoloads and do not localize text.

Defect, tracked: `LevelTile` currently owns the "Chưa mở khóa", "Bị chiếm", and "Đã hồi sinh" wording instead of receiving it from the host. The tile is kept as-is temporarily; see the TODO in `ui/level_select/level_tile.gd`.

## World map exception

ADR 0004 Rule 2 says the visible tree exists in the scene. The world map's tile count is data-driven from `GameManager.LEVELS`, so `LevelSelect` gets one narrow exception: the scene authors a preview grid for the configured rows and columns, and the host clears it and instantiates one tile per `GameManager.LEVELS` entry at startup. The preview is editor layout only and is replaced at runtime.

This is the only visible tree built in script in the menu screens. Every other screen authors its full tree, Rule 2 stays intact everywhere else, and the exception does not extend to any component.

## TitleMenu action column

`TitleMenu` keeps the title screen's pre-migration action column: fixed 300x58 buttons at font size 28, column spacing 14, and the old `VBoxContainer` centre anchors. The anchors are 0.5 on both axes with offsets -150..150 horizontally and -60..302 vertically, so the column top sits at half the viewport height minus 60.

The column holds five buttons: `NewGameButton`, `ContinueButton`, `EndlessModeButton`, `SettingsButton`, `ExitButton`. `EndlessModeButton` (Endless Mode, TICKET-01) sits directly under Continue; adding it grew the column by one button and one gap (58 + 14), which is why the bottom offset moved from 230 to 302. The title host opens `EndlessEntryOverlay` (`ui/title/endless_entry_overlay.tscn`), a passive component like `ConfirmOverlay`: the host pushes the record lines and the continue label through setters and owns visibility, disabled, and focus.

The scene authors the button size, font size, and spacing; the exported `button_size` and `button_spacing` reapply them at runtime. There is no viewport-height ratio and no `resized` listener. The 16:9 viewport-height column belonged to the retired prototype, not the title screen.

## Recorded decisions

- Title screen is canonical; paths and classes use title naming.
- The autoloads own the values. The host reads them and passes values to the UI; components never read them.
- `primary_action_button.tscn` and `secondary_action_button.tscn` are two scenes that share the base `TexturedActionButton` script. Styling stays in the component scenes; no new theme resource is introduced.
- The keybind read-only mode is dropped.
- Switching binding rows while waiting restores the previous row's text.
- A retired object's `.gd.uid` file is deleted with it; a `.uid` is never deleted on its own.
- Scene and node identifiers are hand-authored. UIDs added by the editor are accepted churn.