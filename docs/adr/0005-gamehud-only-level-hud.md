# GameHud + HudHost is the only level HUD

Status: accepted

Every playable level scene (`forest.tscn`, `forest_boss.tscn`, `forest_main.tscn`, `desert_region.tscn`, `desert_region_2.tscn`, `desert_region_v3.tscn`, `pyramid_boss_room.tscn`) runs the same HUD pair: a `CanvasLayer` named `HUD` holding one `ui/hud/game_hud.tscn` instance named `GameHud`, plus a root-sibling `Node` named `HudHost` with `ui/hud/hud_host.gd` and its `hud` and `player` exports assigned. With that swap complete, `ui/jungle_hud.gd` and `ui/forest_hud.gd` and their `.uid` files are deleted; no scene, test or builder references them. The group bridge recorded in ADR 0003 stays: `HudHost` is still the single member of the legacy `"hud"` group and still implements `flash_message`, `show_hint`, `hide_hint`, `add_amber` and `set_boss_shield` with the legacy signatures, because the existing gameplay call sites keep using `call_group("hud", ...)` (57 non-test scripts at the time of writing). It is the only legacy transport left; the legacy implementations it forwarded to no longer exist.

Scene builders under `tools/` emit this wiring themselves (`HUD` CanvasLayer, `GameHud` instance, `HudHost` with both exports), and the `Foxy3D` instance gets `show_passive_hud = false` so the built-in passive demo does not duplicate the cluster's weapon gauge. A rebuild therefore reproduces the migrated scene instead of reverting it. `BossArena.hud` points at the `GameHud` node, not the `CanvasLayer`, so `HudContract` binds the boss signals to the display.

## Consequences

- A new level copies the recipe; there is no second HUD to choose from. The reference wiring is `levels/forest/forest.tscn` and `tests/hud_host_test.tscn`.
- The `HudHost` node header must carry `node_paths=PackedStringArray("hud", "player")`. Without it Godot 4.7 does not resolve the Node-typed exports when the scene is instanced outside the editor, both stay null, `bind()` never runs, and the HUD shows preview values while the level looks fine. This bit two migrations (fixed in `324eb5b`); the builders get the array for free because `PackedScene.pack()` writes `node_paths` for object exports assigned before packing.
- Component scripts under `ui/hud/` remain passive and scanned (ADR 0004); `hud_host.gd` remains the single exempt, game-side file.
- A level whose gameplay still calls `call_group("hud", ...)` must keep a `HudHost`; the group is a name, not a guarantee that anything listens.