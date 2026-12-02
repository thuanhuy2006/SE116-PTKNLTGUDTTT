# Inventory screen: scene-owned book, injected host

Status: accepted

The material inventory overlay (Tab / B) is a fifth flow host next to the HUD and the three menu screens. This ADR records its scene/host split, the injection path, the component registry, pause ownership, and the authored editor preview, so the split survives refactors the way ADR 0004 and ADR 0006 require.

## The scene is the book

`ui/inventory/inventory_ui.tscn` owns the whole visible screen: the dim layer, the book frame, two paper wings with their page stacks, the spine, the 4 x 4 material grid with its 16 `inventory_slot.tscn` instances, the preview box and its `PreviewArtwork`, the description column, the footer hint, the close button, and the page-flip overlay. Sizes, colors, fonts, and visibility are authored there; the script does not restate them.

`ui/inventory/inventory_slot.tscn` owns the slot's full tree: the flat background styleboxes, the inner shadow, the corner markers, and the quantity badge. `InventorySlot` only swaps the exported styleboxes, toggles the selection markers, and draws the artwork the host pushes in.

The book frame is authored with a `scale` that fits the `1152 x 648` reference canvas at its authored offsets, so opening `inventory_ui.tscn` in the editor previews the full book without a `@tool` host. At runtime `_fit_book_to_viewport()` reads the size from `%BookFrame` itself and only re-derives the scale and the centred position; a `BOOK_SIZE` constant in the script is not allowed because it duplicates the scene.

## The host is injected, not part of a level

`GameManager` (`_ensure_inventory_layer`) injects `ui/inventory/inventory_ui.tscn` as `InventoryLayer/InventoryUI` into every `Level`. The scene is authored visible so the editor preview is real; the injected instance is set invisible by the host, and runtime visibility stays host-owned (ADR 0006).

Tab / B is not an Input Map action. `GameManager._unhandled_input` reads the physical key and calls `InventoryUI.toggle()`. The book handles `ui_cancel` itself because it owns the open/closed state.

`InventoryUI` is the fifth flow host:

- it reads `SaveManager` and `GameMaterials` for the live counts,
- it pauses and resumes the scene tree while the book is open,
- it handles Tab / B / `ui_cancel`,
- it plays the click SFX,
- it owns the open/close animation state.

The components under `ui/inventory/` own none of that. The registry in `tests/inventory_parity_autotest.gd` scans all seven component scripts (`InventorySlot`, `PreviewArtwork`, and the five drawing-only siblings) for flow tokens, construction tokens, `.connect(`, `disabled =`, and `get_nodes_in_group`; a new inventory component joins that registry instead of adding an exemption. `InventorySlot` observes its own resize through `NOTIFICATION_RESIZED`; it does not connect `resized`, because no component connects a signal (ADR 0006).

## Pause ownership

The tree pause lives in `InventoryUI` for now: the screen is injected into the `Level` and there is no modal owner above it. `InventoryLayer` runs with `PROCESS_MODE_ALWAYS` so the book keeps animating while the world is paused. The planned pause track extracts pause into a modal owner and `InventoryUI` will then only open, close, and emit `closed`. Until then, do not add another pause writer to the inventory.

## Verification

- `tests/inventory_ui_autotest.gd` covers geometry, authored nodes, selection, sync, pause, click-through, and the open/close animation contract.
- `tests/inventory_parity_autotest.gd` is the guard for this ADR: the component registry scan, the host passivity scan, layout at three canvases, the empty-state `DropLocationBadge.visible` result, a behavioural open/pause/close check, and the scene parity roundtrip (node set, authored values, and `[connection]` blocks) through `PackedScene` + `ResourceSaver`.
- The ResourceSaver roundtrip is the serializer behind an editor save, not a keystroke. Opening both scenes in the GUI editor and pressing **Ctrl+S** remains a manual sign-off; no automated suite claims it.
- The inventory and keybind suites each carry their own small `check()` helper. Consolidating them into a shared test helper is a recorded deferral; this remediation does not expand into a test-framework rewrite.

## Consequences

- The host list in ADR 0006 and the component-folder list in ADR 0004 include `ui/inventory/`.
- `InventoryUI` is exempt from the component scan because it is a host; every other script in `ui/inventory/` is scanned.
- Composition values stay in `inventory_ui.tscn` / `inventory_slot.tscn`; component headers point to the scene instead of repeating sizes, colors, or font sizes.
- The inventory is not part of a level scene, so a level can be opened, saved, and re-saved without the book appearing in its tree.
