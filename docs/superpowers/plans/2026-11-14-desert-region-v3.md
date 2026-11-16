# Implementation Plan: `desert_region_v3`

**Spec:** [2026-11-14-desert-region-v3-design.md](file:///c:/Github/SE116-PTKNLTGUDTTT/docs/superpowers/specs/2026-11-14-desert-region-v3-design.md)  
**Blender Executable:** `C:\Program Files\Blender Foundation\Blender 5.2\blender.exe`  
**Godot Executable:** `godot` (`C:\Users\thuan_fr3ixwx\.gemini\antigravity\bin\godot.cmd`)

---

## Model Routing Policy (Subagent-Driven Development)
- Main Coordinator: Argon 4 Medium
- Standard Tasks & Reviews (Tasks 1–2, Reviews): `Model: "flash"` (Hydrogen 4 High)
- Complex Tasks (Tasks 3–5): `Model: "pro"` (Hydrogen 4 Extra)

---

## Ordered Tasks

### Task 1: Approved Web Textures, Desert Terrain Shader & Material (`Model: "flash"`)
- **Files:**
  - Copy into `assets/textures/desert/`:
    - `sand_v3.png` (from `.../browser_sandbox/downloads/Sand1.png`)
    - `dirt_cracked_v3.png` (from `.../browser_sandbox/downloads/dirt_1.png`)
    - `sandstone_paving_v3.png` (from `.../browser_sandbox/downloads/Sandstone.png`)
  - Create `assets/shaders/desert_terrain_mesh.gdshader`
  - Create `assets/materials/desert_v3_terrain_material.tres`
  - Create `tests/test_desert_v3_terrain_material.gd`
- **Verify:**
  - `godot --headless --path . -s tests/test_desert_v3_terrain_material.gd` -> exit 0, `ALL DESERT V3 TERRAIN MATERIAL TESTS PASSED`.

### Task 2: Blender 5.2 Low-Poly Flora, Geology & Camp `.glb` Kit (`Model: "flash"`)
- **Files:**
  - Create `assets/models/desert/v3_kit/build_desert_v3_flora_rocks.py`
  - Generate `.glb` models in `assets/models/desert/v3_kit/`:
    `palm_curved.glb`, `palm_twin.glb`, `cactus_saguaro.glb`, `cactus_cluster.glb`, `cactus_prickly.glb`, `agave.glb`, `dead_tree.glb`, `desert_shrub.glb`, `sandstone_boulder.glb`, `sandstone_pillar.glb`, `sandstone_arch.glb`, `ruin_pillar.glb`
  - Update `.tscn` wrappers in `entities/objects/desert/`:
    `palm_tree_3d.tscn`, `cactus_saguaro.tscn`, `cactus_cluster.tscn`, `cactus_prickly.tscn`, `agave_plant.tscn`, `dead_tree.tscn`, `desert_grass.tscn`, `sandstone_boulder.tscn`, `sandstone_pillar.tscn`, `ruin_pillar.tscn`, plus new `sandstone_arch.tscn` and `palm_twin_3d.tscn`
  - Restore `torn_tent_large.tscn`, `torn_tent_small.tscn`, `desert_extinguished_campfire.tscn` to use `assets/models/desert/camp/*.glb`, and guard `tools/desert_asset_builder.gd` so it does not overwrite `.glb`-backed scenes with procedural primitives.
  - Create `tests/test_desert_v3_models.gd`
- **Verify:**
  - Run Blender 5.2 script cleanly (`exit 0`) + Godot import + `godot --headless --path . -s tests/test_desert_v3_models.gd`.

### Task 3: Blender 5.2 Low-Poly Adobe Architecture, Temple & Stepped Pyramid Kit (`Model: "pro"`)
- **Files:**
  - Create `assets/models/desert/v3_kit/build_desert_v3_architecture.py`
  - Generate `.glb` models in `assets/models/desert/v3_kit/`:
    `adobe_house_1f.glb`, `adobe_house_2f.glb`, `adobe_bazaar_shop.glb`, `adobe_gate_tower.glb`, `desert_dry_well.glb`, `ancient_watchtower.glb`, `sandstone_temple.glb`, `purple_ancient_gate.glb`, `pyramid_stepped_shell.glb`
  - Create/update `.tscn` & `.gd` in `entities/objects/desert/`:
    `desert_house_1f.tscn`, `desert_house_2f.tscn`, `desert_bazaar_shop.tscn`, `desert_gate_tower.tscn`, `desert_modular_house.gd`, `desert_dry_well.tscn`, `ancient_watchtower.tscn`, `sandstone_temple.tscn`, `purple_ancient_gate.tscn`, `pyramid_stepped_shell.tscn`
  - Update `tools/desert_asset_builder.gd` guard list to preserve all remodeled `.glb` `.tscn` wrappers.
  - Extend `tests/test_desert_v3_models.gd`.
- **Verify:**
  - Blender 5.2 export + Godot import + `godot --headless --path . -s tests/test_desert_v3_models.gd` -> 100% pass.

### Task 4: `DesertV3Layout` & `DesertV3Builder` — Organic `ForestTerrain`, Dune Waves, Water & Decor (`Model: "pro"`)
- **Files:**
  - Create `tools/desert_v3_layout.gd` (`class_name DesertV3Layout`)
  - Create `tools/desert_v3_decor.gd` (`class_name DesertV3Decor`)
  - Create `tools/desert_v3_builder.gd` (`class_name DesertV3Builder`)
  - Create `tools/build_desert_v3.gd`
  - Generate `levels/desert/desert_region_v3_terrain.res` & `levels/desert/desert_region_v3_decor.scn`
- **Verify:**
  - Run `godot --headless --path . -s tools/build_desert_v3.gd` (or non-headless if MultiMesh requires GL; check and render a top-down debug PNG too!) and verify `desert_region_v3_terrain.res` + height/slope/pit geometry.

### Task 5: Gameplay Population (`quiz_1`/`quiz_2`, 6 Combat Arenas, 4 Weapon-Gated Secrets) & Verification (`Model: "pro"`)
- **Files:**
  - Create `levels/desert/desert_v3_pyramid_gate_controller.gd`
  - Complete gameplay wiring in `tools/desert_v3_builder.gd` & `tools/build_desert_v3.gd` -> saves complete `levels/desert/desert_region_v3.tscn`
  - Create `tests/test_desert_region_v3.gd`
- **Verify:**
  - Run `godot --path . -s tools/build_desert_v3.gd --quit` (OpenGL renderer so MultiMesh + shaders build completely)
  - `godot --headless --path . -s tests/test_desert_region_v3.gd`
  - `godot --headless --path . -s tests/test_rail_quiz_logic.gd`
  - `godot --headless --path . -s tests/test_rail_quiz_scenes.gd`
  - Render OpenGL preview screenshots of `desert_region_v3.tscn` and inspect with `read_file`.
