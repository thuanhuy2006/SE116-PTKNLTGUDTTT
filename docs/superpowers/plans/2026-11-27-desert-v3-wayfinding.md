# Desert V3 Diegetic Wayfinding & Sword+Fan Main Path Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add 100% diegetic spatial wayfinding to `levels/desert/desert_region_v3.tscn` (distinct Blender signpost arrows and orange-red main-route waymarker banners, plus reactive cave/route torches) while ensuring the entire Desert V3 main progression path is solvable using only **Sword + Fan** (removing the Hammer blocker on `AqueductRotTrough_2` in favor of a Sword seal).

**Architecture:**
1. **3D Diegetic Assets (Blender 5.2 -> Godot `.tscn`):** Author `desert_signpost.glb` (chevron/arrow signpost pointing `+X` at `rot_y = 0`) and `desert_waymarker_banner.glb` (orange-red `(0.88, 0.24, 0.09)` swallowtail banner exclusive to the Main Route) with slim `CylinderShape3D` `StaticBody3D` wrappers preserved by `DesertAssetBuilder`.
2. **Sword-Only Main Path & Reactive Lighting (`AqueductRotatableTrough`, `PyramidTorch`, `DesertV3Gameplay`):** Update `AqueductRotatableTrough.is_jammed()` to treat `is_on == true` (`DesertSwordSeal`) as unjammed, replace `Rot2JamRocks` (Hammer) with `Rot2JamSeal` (`DesertSwordSeal`) at `(-55.80, 1.0, -50.10)`, add backward-compatible `start_lit`/`unlock_sources`/`set_lit()` to `PyramidTorch` (no `CameraFocus`), and invoke `DesertV3Wayfinding` dynamically from `DesertV3Gameplay.build()`.
3. **Wayfinding Placement Module (`DesertV3Wayfinding`):** Place all wayfinding nodes under `Gameplay/Wayfinding` (never `Buildings/`), leaving terrain, `ZONES`, `PATHS`, and `STAIRS` in `DesertV3Layout` untouched, respecting `>= 4.0m` corridor clearance (`>= 4.5m` at the Oasis fork), and wiring shortcut/cave torches to `_aqueduct_cave_wheel` without `CameraFocus`.
4. **Non-Headless Rebuild & Automated Verification:** Rebuild `levels/desert/desert_region_v3.tscn` via `godot --path . -s tools/build_desert_v3.gd --quit` (OpenGL renderer required for `MultiMeshInstance3D` serialization) and verify models, mechanics, wayfinding clearances, and rail quizzes.

**Tech Stack:** Blender 5.2 (`--background --python`), Godot 4.7 (`godot`), GDScript (`DesertV3Gameplay`, `DesertV3Wayfinding`, `AqueductRotatableTrough`, `PyramidTorch`, `DesertAssetBuilder`).

---

## Global Constraints

- **No Terrain Changes:** Do NOT edit terrain geometry, `ZONES`, `PATHS`, or `STAIRS` in `tools/desert_v3_layout.gd`.
- **100% Diegetic (Zero Map / Zero UI):** No minimap, no HUD compass/markers, no floating text popups, and **no `CameraFocus`** on shortcuts or reactive `PyramidTorch` instances.
- **Sword + Fan Solvable Main Path:** The main progression route (Spawn/Village -> Crossroads -> NW Basin Aqueduct -> Upper River Bridge -> Temple/Ruins -> Quiz 1 & Quiz 2 -> Pyramid Gate) must require only **Sword + Fan** (`Rot2JamRocks` replaced by `Rot2JamSeal`). Hammer and Gun remain optional for secret vaults/shortcuts.
- **Scene Hierarchy:** All wayfinding signposts, banners, and wayfinding torches must live under `Gameplay/Wayfinding` (never under `Buildings/`).
- **Corridor Clearance:** Every wayfinding prop must preserve at least `4.0m` clear walkable corridor width (`>= 4.5m` at the Oasis fork) and avoid blocking puzzle sightlines, `Aqueduct` water paths, or `WalkClear` arenas.
- **Language Convention:** All GDScript comments and player-facing Vietnamese strings must be in Vietnamese; all variable, function, and node names must be in English.
- **Non-Headless Rebuild:** Rebuild `levels/desert/desert_region_v3.tscn` without `--headless` (`godot --path . -s tools/build_desert_v3.gd --quit`) so `MultiMeshInstance3D` buffers serialize cleanly into `.scn`.

## Review Focus

- **Sword-only Aqueduct Unjam:** Confirm `AqueductRotTrough_2` starts jammed by `Rot2JamSeal` (`DesertSwordSeal`), rejects Hammer/Fan/Gun hits (`is_jammed() == true`), unjams on Sword slash (`Rot2JamSeal.is_on == true` even though `Rot2JamSeal.visible == true`), and preserves `_unjam_cd` grace so the slash doesn't accidentally rotate the trough.
- **Backward-Compatible `PyramidTorch`:** Confirm existing torches in `PyramidForecourtDecor`, `Puzzle03_TempleTorchHieroglyph`, `AqueductCaveArchway`, `NorthwestBasinExcavation`, and `Secret01` remain `start_lit == true` and `is_lit == true` by default; reactive wayfinding torches with `start_lit = false` remain dark until any node in `unlock_sources` sets `is_on == true`, with zero `CameraFocus` interruption.
- **Corridor & Oasis Fork Clearances:** Verify wayfinding props sit on corridor edges rather than centerlines (`>= 4.0m` clearance; `>= 4.5m` at the Oasis fork) and never occlude `DesertSignpost` directional arrows (`+X` forward at `rot_y = 0`) from the 40-degree camera.
- **Clean Pre-Merge Hook:** `DesertV3Gameplay.build()` loads `res://tools/desert_v3_wayfinding.gd` via `ResourceLoader.exists()` + `ResourceLoader.load()` so `DesertV3Gameplay` compiles cleanly in isolation before branch integration.

## File Structure

- `docs/superpowers/plans/2026-11-27-desert-v3-wayfinding.md` — 5-task implementation plan (this document).
- `assets/models/desert/v3_kit/build_desert_v3_wayfinding.py` — Blender 5.2 generator for `desert_signpost.glb` and `desert_waymarker_banner.glb`.
- `assets/models/desert/v3_kit/desert_signpost.glb`, `assets/models/desert/v3_kit/desert_waymarker_banner.glb` — Exported diegetic props.
- `entities/objects/desert/desert_signpost.tscn`, `entities/objects/desert/desert_waymarker_banner.tscn` — `StaticBody3D` scene wrappers with slim `CylinderShape3D` colliders.
- `tools/desert_asset_builder.gd` — Preserves `desert_signpost.tscn` and `desert_waymarker_banner.tscn` in `GLB_PRESERVED_SCENES`.
- `tests/test_desert_v3_models.gd` — Model & `.tscn` AABB assertions for the wayfinding props.
- `components/puzzle/aqueduct_rotatable_trough.gd` — `is_jammed()` also treats `blocker.get("is_on") == true` as unjammed.
- `entities/objects/desert/pyramid_torch.gd` — Adds `start_lit`, `unlock_sources`, `is_lit`, and `set_lit()`.
- `tools/desert_v3_gameplay.gd` — Tracks `_aqueduct_cave_wheel`, swaps `Rot2JamRocks` -> `Rot2JamSeal`, updates `Hint_NWBasin`, and invokes `DesertV3Wayfinding.build(...)`.
- `tools/desert_v3_wayfinding.gd` — Places diegetic signposts, main-route waymarker banners, and reactive torches under `Gameplay/Wayfinding`.
- `tests/test_desert_region_v3.gd` — Integration tests for `Rot2JamSeal`, `PyramidTorch`, `Gameplay/Wayfinding`, and corridor clearances.
- `levels/desert/desert_region_v3.tscn` (and `.res`/`.scn`) — Rebuilt level scene (non-headless).

---

### Task 1: Blender 5.2 Diegetic Wayfinding Assets & Godot Wrappers

**Files:**
- Create: `assets/models/desert/v3_kit/build_desert_v3_wayfinding.py`
- Create: `assets/models/desert/v3_kit/desert_signpost.glb`
- Create: `assets/models/desert/v3_kit/desert_waymarker_banner.glb`
- Create: `entities/objects/desert/desert_signpost.tscn`
- Create: `entities/objects/desert/desert_waymarker_banner.tscn`
- Modify: `tools/desert_asset_builder.gd` (`GLB_PRESERVED_SCENES`)
- Modify: `tests/test_desert_v3_models.gd`

- [ ] **Step 1: Add failing assertions in `tests/test_desert_v3_models.gd`**
  Add `"desert_signpost.glb"` and `"desert_waymarker_banner.glb"` to `EXPECTED_MODELS`, `"desert_signpost.tscn"` and `"desert_waymarker_banner.tscn"` to `EXPECTED_SCENES`, and AABB size checks (`desert_signpost.glb`: `size.y >= 2.2` and `size.x >= 1.1`; `desert_waymarker_banner.glb`: `size.y >= 2.8`). Run `godot --headless --path . -s tests/test_desert_v3_models.gd` and confirm it fails.
- [ ] **Step 2: Author `assets/models/desert/v3_kit/build_desert_v3_wayfinding.py` and export `.glb`s**
  Follow `build_desert_v3_arena_props.py` conventions (`export_yup=True`, flat-shaded, bottom at `z=0` in Blender):
  - `desert_signpost.glb` (~2.6m tall): octagonal sandstone base, dark timber post, bronze collar, bold arrow pointing `+X` at `rot_y = 0` (~1.35m x 0.48m) with bronze/terracotta trim and raised geometric chevron emblem readable from a 40-degree camera without text.
  - `desert_waymarker_banner.glb` (~3.4m tall): low sandstone base, timber pole + crossbar, bright orange-red `(0.88, 0.24, 0.09)` swallowtail cloth banner with gold-bronze trim (exclusive Main Route motif).
  Run `& "C:\Program Files\Blender Foundation\Blender 5.2\blender.exe" --background --python assets\models\desert\v3_kit\build_desert_v3_wayfinding.py`.
- [ ] **Step 3: Import `.glb`s and create `StaticBody3D` `.tscn` wrappers**
  Run `godot --headless --path . --import --quit`. Create `entities/objects/desert/desert_signpost.tscn` (slim `CylinderShape3D` radius `0.28m`) and `entities/objects/desert/desert_waymarker_banner.tscn` (slim `CylinderShape3D` radius `0.25m`).
- [ ] **Step 4: Register scenes in `tools/desert_asset_builder.gd` and run model tests**
  Add both bare filenames and `res://entities/objects/desert/...` paths to `GLB_PRESERVED_SCENES`. Run `godot --headless --path . -s tests/test_desert_v3_models.gd` and confirm `ALL DESERT V3 FLORA, ROCKS AND ARCHITECTURE MODELS PASSED`.
- [ ] **Step 5: Commit Task 1**
  Commit with `feat(desert-v3): add Blender signpost and waymarker banner assets`.

---

### Task 2: Sword-Only Aqueduct Jam, Reactive `PyramidTorch` & Gameplay Hook

**Files:**
- Modify: `components/puzzle/aqueduct_rotatable_trough.gd:387-396`
- Modify: `entities/objects/desert/pyramid_torch.gd`
- Modify: `tools/desert_v3_gameplay.gd`

- [ ] **Step 1: Update `AqueductRotatableTrough.is_jammed()`**
  In `components/puzzle/aqueduct_rotatable_trough.gd`, update `is_jammed()` so `blocker.get("is_on") == true` also returns `false` (alongside `is_destroyed` and `is_blown`), because `DesertSwordSeal` sets `is_on = true` while keeping `visible = true`.
- [ ] **Step 2: Add backward-compatible reactive lighting to `entities/objects/desert/pyramid_torch.gd`**
  Add `@export var start_lit: bool = true`, `@export var unlock_sources: Array[NodePath] = []`, `var is_lit: bool = true`, and `func set_lit(lit: bool) -> void`. Call `set_lit(start_lit)` in `_ready()`, poll `unlock_sources` for `get("is_on") == true` inside `_process()` when `not is_lit` (NO `CameraFocus`), and skip flame flicker when unlit. Existing torches remain lit by default.
- [ ] **Step 3: Update `tools/desert_v3_gameplay.gd`**
  - Add `var _aqueduct_cave_wheel: Node` on `DesertV3Gameplay` and assign `_aqueduct_cave_wheel = cave_wheel` inside `_build_main_puzzles()`.
  - Replace `Rot2JamRocks` (`_blast_rock_pile` requiring Hammer) with `DESERT_SWORD_SEAL_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)` named `"Rot2JamSeal"` at `Vector3(-55.80, 1.0, -50.10)`. Update `rot2`'s `jam_hint` to `"Chân trụ xoay bị dây bùa cổ quấn chặt — hãy dùng Kiếm chém đứt trụ bùa!"` and point `jam_blocker_path` to `rot2_jam`.
  - Update `Hint_NWBasin` replacing `"dọn đá (Búa) & cát (Quạt)"` with `"chém dây bùa (Kiếm) & thổi cát (Quạt)"`.
  - In `build()`, after `_build_secret_areas()` and before `_build_checkpoints()`, dynamically load and invoke `res://tools/desert_v3_wayfinding.gd`:
    `wf_script.new().build(builder, _root, _gp, _aqueduct_cave_wheel)`.
- [ ] **Step 4: Verify compilation and mechanics**
  Run `godot --headless --path . --check-only --quit` and a headless verification script confirming `AqueductRotatableTrough.is_jammed()` respects `DesertSwordSeal.is_on` and `PyramidTorch.set_lit()` / `unlock_sources` work with `start_lit = true` default.
- [ ] **Step 5: Commit Task 2**
  Commit with `feat(desert-v3): Sword-only aqueduct jam, reactive PyramidTorch, and wayfinding hook`.

---

### Task 3: `DesertV3Wayfinding` Placement Module (`tools/desert_v3_wayfinding.gd`)

**Files:**
- Create: `tools/desert_v3_wayfinding.gd` (`class_name DesertV3Wayfinding`)

- [ ] **Step 1: Implement `DesertV3Wayfinding.build(builder, root, gp, aqueduct_cave_wheel)`**
  Create a `Wayfinding` group directly under `gp` (`Gameplay/Wayfinding`, NOT `Buildings/`), with Vietnamese comments and English identifiers.
- [ ] **Step 2: Place Main-Route Waymarker Banners (`desert_waymarker_banner.tscn`)**
  Line key progression joints along the Sword+Fan main route (Spawn -> Village Gate -> Crossroads -> NW Basin -> Upper River Bridge -> Temple/Ruins Plateau -> Pyramid Avenue) using the exclusive orange-red swallowtail banner motif.
- [ ] **Step 3: Place Directional Signposts (`desert_signpost.tscn`)**
  Orient `+X` arrow tips toward target forks (Village Exit, Crossroads, Oasis Fork, NW Basin Entry/Exit, Ruins/Pyramid Avenue), placing props on path shoulders so every corridor retains `>= 4.0m` clearance (`>= 4.5m` at the Oasis fork) and arrows remain legible from the 40-degree camera.
- [ ] **Step 4: Wire Diegetic Reactive `PyramidTorch` Guides**
  Place unlit guide torches (`start_lit = false`, `unlock_sources` pointing to `_aqueduct_cave_wheel` / puzzle outputs) along the NW Basin exit/shortcut without any `CameraFocus` or HUD prompt.
- [ ] **Step 5: Commit Task 3**
  Commit `tools/desert_v3_wayfinding.gd`.

---

### Task 4: Rebuild `desert_region_v3.tscn` & Update Integration Tests

**Files:**
- Modify: `tests/test_desert_region_v3.gd`
- Regenerate: `levels/desert/desert_region_v3.tscn` (and terrain/decor outputs if needed)

- [ ] **Step 1: Update `tests/test_desert_region_v3.gd`**
  - Update Cluster 4a assertions from `Rot2JamRocks` (Hammer) to `Rot2JamSeal` (`DesertSwordSeal`, Sword-only unjam + `AqueductRotatableTrough.is_jammed()` + `_unjam_cd`).
  - Add assertions verifying `Gameplay/Wayfinding` exists (and no wayfinding nodes sit under `Buildings/`), `DesertSignpost` / `DesertWaymarkerBanner` counts and positions, reactive `PyramidTorch` `unlock_sources` wiring (no `CameraFocus`), and `>= 4.0m` corridor / `>= 4.5m` Oasis fork clearances.
- [ ] **Step 2: Rebuild `levels/desert/desert_region_v3.tscn` (non-headless)**
  Run `godot --path . -s tools/build_desert_v3.gd --quit` (without `--headless`) so `MultiMeshInstance3D` buffers and `Gameplay/Wayfinding` pack cleanly into `levels/desert/desert_region_v3.tscn`.
- [ ] **Step 3: Run `tests/test_desert_region_v3.gd` and fix any regressions**
  Run `godot --headless --path . -s tests/test_desert_region_v3.gd` and confirm all assertions pass.
- [ ] **Step 4: Commit Task 4**
  Commit updated tests and rebuilt scene.

---

### Task 5: End-to-End Verification & Visual Sightline Check

**Files:**
- Verify only (no new feature edits unless defects are found)

- [ ] **Step 1: Run full relevant headless test suite**
  - `godot --headless --path . --check-only --quit`
  - `godot --headless --path . -s tests/test_desert_v3_models.gd`
  - `godot --headless --path . -s tests/test_desert_region_v3.gd`
  - `godot --headless --path . -s tests/test_rail_quiz_logic.gd`
  - `godot --headless --path . -s tests/test_rail_quiz_scenes.gd`
- [ ] **Step 2: Visual inspection from 40-degree camera**
  Render preview screenshots of key wayfinding forks (Village Gate, Crossroads, Oasis Fork, NW Basin Aqueduct & Cave, Pyramid Avenue) with an OpenGL preview pass and inspect with `read_file` to confirm clear directional arrow silhouettes, zero UI clutter, and unobstructed walkways.
- [ ] **Step 3: Final verification & report**
  Confirm clean `git status` and all tests green after final edit.
