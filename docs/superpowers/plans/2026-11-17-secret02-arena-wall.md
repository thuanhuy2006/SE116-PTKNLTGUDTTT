# Secret02 Curved Arena Wall & Broken-Wall Gun Puzzle Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Replace the oversized `Secret02_FanBuriedOasisVault` terrain mountain in `desert_region_v3` with a modular `4.20m`-tall Blender low-poly curved sandstone arena wall (`Bricks 084`), move `Gate_S02` to the South, place `GunTarget_S02` inside at NW behind a SE broken-wall shooting breach, relocate `Chest_Crossroads` outside left of the South gate, and lower surrounding terrain (`h = 1`) to prevent jump-bypassing.

**Architecture:** Build a 3-piece modular low-poly curved wall kit in Blender 5.2 (`arena_wall_curved`, `arena_wall_broken_corner`, `arena_wall_gate_pillar`) textured with CC0 `Bricks 084` via triplanar `StandardMaterial3D`. Remove `Secret02` from `ENCLOSURES` in `DesertV3Layout`, carve a wide `h = 1` (`y = 3.0m`) buffer separating it from `Crossroads` (`h = 2`), and add a targeted `"bullet_pass_through"` collider exemption in `GunBullet` for the broken-window sill/lintel so `Foxy3D` is blocked while `GunBullet` passes cleanly. **Checkpoint:** Stop after Task 2 to present rendered screenshots of the Blender wall models to the user for visual approval before modifying `desert_region_v3.tscn`.

**Tech Stack:** Blender 5.2 (`--background --python`), Godot 4.6 (`godot --headless`, OpenGL renderer for build/render), GDScript (`DesertV3Layout`, `DesertV3Builder`, `DesertV3Decor`, `DesertV3Gameplay`, `GunBullet`), `ambientCG` `Bricks084` (CC0).

**Spec:** [2026-11-17-secret02-arena-wall-design.md](file:///c:/Github/SE116-PTKNLTGUDTTT/docs/superpowers/specs/2026-11-17-secret02-arena-wall-design.md)

## Global Constraints

- Wall height must match `Gate_S02` scaled height at `Secret02`: `4.20m` (`y = 3.0m` ground -> `y = 7.20m` wall top).
- `Foxy3D` collider is `CapsuleShape3D(radius = 0.45m, height = 1.90m)` with single-jump apex `3.0m` (`jump_speed = 12.0`, `gravity = 24.0`, sprint speed `9.9 m/s`).
- `GunBullet` sweeps `SphereShape3D(radius = 0.58m)` at `y ∈ [ground + 0.55m, ground + 1.15m]`; `_has_gun_line_of_sight()` raycasts layer 1 at `y = ground + 1.00m`.
- Only `Secret02_FanBuriedOasisVault` is converted to arena walls; `Secret01`, `Secret03`, `Secret04`, and `NWLockedZone` remain unchanged.
- **User Gate:** After Task 2 (Blender modeling + Godot `.tscn` wrapping + render preview), pause and let the user inspect the wall models before executing Tasks 3–5.

## Review Focus

- Off-center shooting angles through the SE `arena_wall_broken_corner` breach (`width = 2.10m`, `y = 0.75m..2.20m`): verify `_has_gun_line_of_sight()` never locks onto `GunTarget_S02` at an angle where `GunBullet` (`radius = 0.58m`) clips the side pillars (pinned in Task 5).
- `Foxy3D` attempting to walk, dash, or jump through the SE broken-wall opening (`1.45m` tall < `1.90m` capsule height, `0.75m` sill) or squeeze through seams between `Gate_S02`, `arena_wall_gate_pillar`, and `arena_wall_curved` (pinned in Task 5).
- Sprint-jump / dash-jump from `Crossroads` (`h = 2`, `y = 5.0m`) or from atop relocated `Chest_Crossroads` (`y ≈ 3.8m`) toward the `4.20m` wall (`top = 7.20m`) (pinned in Task 3 & Task 5).
- Dune wave / `WALK_CLEAR_CIRCLES` safety outside the SE shooting corner so no dune bump raises `y + 1.00m` into the lintel and no boulder/palm blocks the shot or acts as a jump pad (pinned in Task 3 & Task 5).
- `Hint_AoLangOasis` and `Chest_Crossroads` clearances relative to the South `Gate_S02` walkway (pinned in Task 4 & Task 5).

---

### Task 1: Integrate `Bricks 084` Texture Pack, Wall Material & Bullet Pass-Through Hook

**Files:**
- Create: `assets/textures/desert/bricks_084_albedo.png`
- Create: `assets/textures/desert/bricks_084_normal.png`
- Create: `assets/textures/desert/bricks_084_roughness.png`
- Create: `assets/materials/desert_arena_wall_material.tres`
- Modify: `entities/player_3d/gun_bullet.gd:367-384`
- Create: `tests/test_arena_wall_kit.gd`

**Interfaces:**
- Produces: `res://assets/materials/desert_arena_wall_material.tres` (`StandardMaterial3D` using `bricks_084_albedo.png`, `bricks_084_normal.png`, `bricks_084_roughness.png`, `uv1_triplanar = true`, `cull_mode = CULL_DISABLED`).
- Produces: `GunBullet._is_bullet_blocker(col: Node) -> bool` returning `false` when `col` or an ancestor is in group `"bullet_pass_through"`.

- [ ] **Step 1: Write failing test `tests/test_arena_wall_kit.gd` for material & `bullet_pass_through` behavior**

Create `tests/test_arena_wall_kit.gd` (extending `SceneTree`) asserting:
- `ResourceLoader.exists("res://assets/materials/desert_arena_wall_material.tres")` is `true` and `albedo_texture` is `bricks_084_albedo.png`.
- Instantiating `GunBullet` (`entities/player_3d/gun_bullet.gd`) and calling `_is_bullet_blocker(body)` returns `false` when `body` is a `StaticBody3D` in group `"bullet_pass_through"`, and `true` for a plain `StaticBody3D` named `"WallBody"`.

- [ ] **Step 2: Run test to verify it fails**

Run: `godot --headless --path . -s tests/test_arena_wall_kit.gd`  
Expected: FAIL (`desert_arena_wall_material.tres` missing, `_is_bullet_blocker` returns `true` for `"bullet_pass_through"`).

- [ ] **Step 3: Download `Bricks084` `1K-PNG` from ambientCG and extract maps**

Download `https://ambientcg.com/get?file=Bricks084_1K-PNG.zip` into scratch, extract `Bricks084_1K-PNG_Color.png`, `Bricks084_1K-PNG_NormalGL.png`, and `Bricks084_1K-PNG_Roughness.png` to `assets/textures/desert/bricks_084_albedo.png`, `bricks_084_normal.png`, and `bricks_084_roughness.png`.

- [ ] **Step 4: Create `assets/materials/desert_arena_wall_material.tres`**

Create `StandardMaterial3D` with:
- `albedo_texture = ExtResource("bricks_084_albedo.png")`, `albedo_color = Color(0.95, 0.88, 0.76, 1.0)` (warm sand tint harmonized with `sandstone_paving_v3.png`)
- `normal_enabled = true`, `normal_texture = ExtResource("bricks_084_normal.png")`, `normal_scale = 0.55`
- `roughness_texture = ExtResource("bricks_084_roughness.png")`, `roughness = 0.90`
- `uv1_triplanar = true`, `uv1_world_triplanar = false`, `uv1_scale = Vector3(0.28, 0.28, 0.28)`
- `cull_mode = 2` (disabled, matching `desert_root_gate.tscn`)

- [ ] **Step 5: Add `"bullet_pass_through"` check in `entities/player_3d/gun_bullet.gd:_is_bullet_blocker`**

Inside the `while cur != null:` loop in `_is_bullet_blocker(col: Node) -> bool` (around line 374), return `false` immediately if `cur.is_in_group("bullet_pass_through")` (checked before `bullet_blocker`/`StaticBody3D` fallback).

- [ ] **Step 6: Run test + import to verify pass**

Run: `godot --headless --path . --import` then `godot --headless --path . -s tests/test_arena_wall_kit.gd`  
Expected: PASS (`ALL ARENA WALL KIT TESTS PASSED` or partial pass for Task 1 checks).

- [ ] **Step 7: Commit**

```bash
git add assets/textures/desert/bricks_084_*.png assets/materials/desert_arena_wall_material.tres entities/player_3d/gun_bullet.gd tests/test_arena_wall_kit.gd
git commit -m "feat(desert-v3): add Bricks 084 arena wall material and bullet_pass_through hook"
```

---

### Task 2: Blender 5.2 Curved Arena Wall Kit + Godot `.tscn` Wrappers & Visual Preview (User Gate)

**Files:**
- Create: `assets/models/desert/v3_kit/build_desert_v3_arena_walls.py`
- Create: `assets/models/desert/v3_kit/arena_wall_curved.glb`
- Create: `assets/models/desert/v3_kit/arena_wall_broken_corner.glb`
- Create: `assets/models/desert/v3_kit/arena_wall_gate_pillar.glb`
- Create: `entities/objects/desert/arena_wall_curved.tscn`
- Create: `entities/objects/desert/arena_wall_broken_corner.tscn`
- Create: `entities/objects/desert/arena_wall_gate_pillar.tscn`
- Create: `tools/render_arena_wall_preview.gd`
- Modify: `tools/desert_asset_builder.gd` (add guard list entries if needed)
- Modify: `tests/test_desert_v3_models.gd:6-64`
- Modify: `tests/test_arena_wall_kit.gd`

**Interfaces:**
- Produces:
  - `res://entities/objects/desert/arena_wall_curved.tscn`: `45°` arc segment centered around origin `(0, 0, 0)` at radius `R_mid = 6.30m` (inner radius `5.80m`, outer radius `6.80m`, thickness `1.00m`, height `4.20m`), spanning `angle ∈ [-22.5°, +22.5°]` around `+Z` (or local `-Z` — document exact local convention in script & `.tscn`), with segmented `StaticBody3D` box colliders (`layer = 1`) covering the arc without gaps.
  - `res://entities/objects/desert/arena_wall_broken_corner.tscn`: identical `45°` footprint (`R_mid = 6.30m`, height `4.20m`) with a central jagged low-poly ruined window breach `2.10m` wide × `1.45m` tall (`y = 0.75m .. 2.20m`). Left & right pillar `StaticBody3D` colliders are on layer 1 (normal); the sill (`y = 0.0m .. 0.75m`) and upper lintel (`y = 2.20m .. 4.20m`) `StaticBody3D` colliders are on layer 1 AND in group `"bullet_pass_through"`.
  - `res://entities/objects/desert/arena_wall_gate_pillar.tscn`: `1.30m × 4.20m × 1.25m` sandstone pillar/stub wall (`StaticBody3D` on layer 1) to flank and seal the junction between `Gate_S02` and the curved ring ends.

- [ ] **Step 1: Extend `tests/test_arena_wall_kit.gd` and `tests/test_desert_v3_models.gd` with failing assertions**

In `tests/test_arena_wall_kit.gd`, assert:
- All 3 `.glb` files and 3 `.tscn` scenes exist and load cleanly.
- Each `.tscn` root AABB height is `4.20m ± 0.15m`, uses `desert_arena_wall_material.tres`, and has non-empty `StaticBody3D` `CollisionShape3D`s.
- `arena_wall_broken_corner.tscn` has both normal `StaticBody3D` side pillars (NOT in `"bullet_pass_through"`) and sill/lintel `StaticBody3D` colliders IN `"bullet_pass_through"`, with `~2.10m` horizontal clearance between the left/right pillar colliders and `0.75m..2.20m` vertical clearance.
- A simulated `GunBullet` aimed through the center and at `±0.20m` lateral offset passes through `arena_wall_broken_corner.tscn`, while a `CapsuleShape3D(0.45, 1.90)` at `y = 0.95m` or `y = 1.75m` (jumping) is blocked by the breach colliders.
In `tests/test_desert_v3_models.gd`, add the 3 `.glb`s to `EXPECTED_MODELS` and 3 `.tscn`s to `EXPECTED_SCENES`.

- [ ] **Step 2: Run tests to verify they fail**

Run: `godot --headless --path . -s tests/test_arena_wall_kit.gd`  
Expected: FAIL (models and `.tscn` scenes do not exist yet).

- [ ] **Step 3: Write `assets/models/desert/v3_kit/build_desert_v3_arena_walls.py` and run Blender 5.2**

Follow the Blender 5.2 conventions from `build_desert_v3_architecture.py` (no `use_auto_smooth`, `poly.use_smooth = False`, `export_yup = True`, ground pivot `min_y = 0` in Godot, clean box-projected UVs + `bricks_084_albedo.png` material + dark sandstone plinth/coping trim):
- `arena_wall_curved.glb`: 6-subdivision smooth-stepped `45°` arc (`R_in = 5.80m`, `R_out = 6.80m`), stepped plinth (`y = 0..0.38m`, slightly wider `±0.12m`), main wall body (`y = 0.38..3.88m`, slight inward taper), coping cap (`y = 3.88..4.20m`, `±0.10m` lip) with subtle low-poly stone block variations along top.
- `arena_wall_broken_corner.glb`: Same `45°` arc geometry on left/right wings, carved open in the middle `2.10m` span from `y = 0.75m` to `y = 2.20m` with angled fractured low-poly stone edges, exposed stepped brick blocks around the breach, intact top arch/lintel (`y = 2.20..4.20m`), and low broken rubble sill (`y = 0..0.75m`).
- `arena_wall_gate_pillar.glb`: Robust stepped pillar (`1.30m × 4.20m × 1.25m`) with matching plinth and cap molding to bridge the South `Gate_S02` frame cleanly into the curved wall ends.

Run: `"C:\Program Files\Blender Foundation\Blender 5.2\blender.exe" --background --python assets/models/desert/v3_kit/build_desert_v3_arena_walls.py`  
Expected: Exit 0, exports 3 `.glb` files.

- [ ] **Step 4: Create `.tscn` wrappers in `entities/objects/desert/` & update `tools/desert_asset_builder.gd` guard**

Create `arena_wall_curved.tscn`, `arena_wall_broken_corner.tscn`, and `arena_wall_gate_pillar.tscn` embedding/referencing the `.glb` meshes with `desert_arena_wall_material.tres` applied to main wall surfaces (and matching sandstone dark trim on plinth/cap), plus accurate `StaticBody3D` `CollisionShape3D` boxes:
- `arena_wall_curved.tscn`: 3 rotated `BoxShape3D` segments following the `45°` arc (`y = 0..4.20m`).
- `arena_wall_broken_corner.tscn`: Left & right arc wing `StaticBody3D`s (`y = 0..4.20m`), plus `BreachSillBody` (`y = 0..0.75m`) and `BreachLintelBody` (`y = 2.20..4.20m`) in group `"bullet_pass_through"`.
- `arena_wall_gate_pillar.tscn`: Single `BoxShape3D(1.30, 4.20, 1.25)` centered at `y = 2.10m`.

- [ ] **Step 5: Run model & wall kit tests**

Run:
- `godot --headless --path . --import`
- `godot --headless --path . -s tests/test_arena_wall_kit.gd`
- `godot --headless --path . -s tests/test_desert_v3_models.gd`
Expected: PASS on both suites.

- [ ] **Step 6: Render Godot OpenGL preview images for user inspection & commit Task 2**

Write a tiny preview script `tools/render_arena_wall_preview.gd` that spawns all 3 wall pieces side-by-side AND a mockup ring + `Gate_S02` + `GunTarget_S02` over a flat sand plane, captures 2–3 PNGs into `.superpowers/sdd/2026-11-17-secret02-arena-wall/renders/`, and exits.
Run: `godot --path . -s tools/render_arena_wall_preview.gd --quit`  
Inspect the PNGs with `read_file`, commit Task 2, and **STOP to show the rendered images to the user for approval before starting Task 3**.

```bash
git add assets/models/desert/v3_kit/build_desert_v3_arena_walls.py assets/models/desert/v3_kit/arena_wall_*.glb entities/objects/desert/arena_wall_*.tscn tools/render_arena_wall_preview.gd tools/desert_asset_builder.gd tests/test_desert_v3_models.gd tests/test_arena_wall_kit.gd
git commit -m "feat(desert-v3): build Blender curved arena wall kit and Godot wrappers"
```

---

### Task 3: Rework `Secret02` Terrain, `Crossroads` Buffer & Scatter Clearances

*(Execute only after user approves Task 2 wall model renders.)*

**Files:**
- Modify: `tools/desert_v3_layout.gd:70-85,167-179,206-234,256-310,371-419`
- Modify: `tests/test_desert_v3_layout_and_terrain.gd`

**Interfaces:**
- Produces: Flat `h = 1` (`y = 3.0m`) arena floor and `>= 8.0m` low-ground buffer around `(-4.5, 28.0)`, no `ENCLOSURES` entry for `Secret02_FanBuriedOasisVault`, updated `Crossroads` & `ConCatULoop` bounds (`x <= -14.0` for `h = 2`), expanded `FLAT_PADS` covering the arena + outside SE corner + South gate approach, `WALK_CLEAR_CIRCLES` (`radius = 11.5m`) preventing decor boulders/trees near the outer wall, and `P_Secret02_SouthApproach` path.

- [ ] **Step 1: Add failing layout/terrain assertions in `tests/test_desert_v3_layout_and_terrain.gd`**

Assert:
- `L.ENCLOSURES` does not contain `"Secret02_FanBuriedOasisVault"`.
- Terrain height at `(-4.5, 28.0)` and every sample on rings `r = 6.5m`, `r = 9.5m`, `r = 13.5m` around `(-4.5, 28.0)` (excluding `HoOcDao` water) is `3.0m ± 0.15m` (never `>= 4.5m`, ensuring no `h = 2` jump-launch shelf within `8m` of the `r ≈ 6.3m` wall).
- Outside the SE shooting corner `(2.2, 33.0)`..`(4.5, 34.5)` is flat (`abs(y - 3.0) < 0.08m`).

- [ ] **Step 2: Run layout test to verify it fails**

Run: `godot --headless --path . -s tests/test_desert_v3_layout_and_terrain.gd`  
Expected: FAIL (`Secret02` still has `h_wall = 5` enclosure and `Crossroads` `h = 2` within `11.4m`).

- [ ] **Step 3: Update `tools/desert_v3_layout.gd`**

- Remove the `Secret02_FanBuriedOasisVault` dict from `ENCLOSURES`.
- Adjust `Crossroads` (`[-25, 22, 11, 11, 201]`), `ConCatULoop` (`[-20, 18, 11, 10, 202]`), and `Secret02_Meadow` (`[-3.5, 28.0, 15.0, 13.5, 307]`) + `Secret02_Alcove` (`[-4.5, 28.0, 10.0, 10.0, 304]`) so all terrain within `~14.5m` of `(-4.5, 28.0)` (up to `HoOcDao` shore) is cleanly `h = 1` (`y = 3.0m`).
- Update `FLAT_PADS` around `Secret02` to `Rect2(-14.5, 19.0, 22.0, 20.0)` so the arena floor, SE shooting stance, and South gate approach are completely flat at `y = 3.0m`.
- Update `PATHS`: replace `P_Secret02_Mouth` with `P_Secret02_SouthApproach` connecting `[-1.5, 38.5]` -> `[-4.5, 38.0]` -> `[-4.5, 33.8]` (at `h = 1`, `dirt`), and adjust `P_ConCat_ToCrossroads` / `P_Crossroads_BridgeWest` / `P_CrossroadsCanyon` / `P_WatchtowerAscent_Approach` endpoints if needed for `Crossroads` at `(-25, 22)`.
- Update `WALK_CLEAR_CIRCLES` around `(-4.5, 28.0)` to radius `11.5m` (plus `(-4.5, 36.5)` radius `4.5m` for South gate approach) so no decor rocks/trees spawn beside the wall.

- [ ] **Step 4: Rebuild map terrain/scene temporarily and run `test_desert_v3_layout_and_terrain.gd`**

Run: `godot --path . -s tools/build_desert_v3.gd --quit` then `godot --headless --path . -s tests/test_desert_v3_layout_and_terrain.gd`  
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add tools/desert_v3_layout.gd tests/test_desert_v3_layout_and_terrain.gd
git commit -m "feat(desert-v3): flatten Secret02 terrain and widen h=1 anti-jump buffer from Crossroads"
```

---

### Task 4: Assemble `Secret02` Arena Ring, Move `Gate_S02` South, `GunTarget_S02` NW & `Chest_Crossroads`

**Files:**
- Modify: `tools/desert_v3_gameplay.gd:491,900-910,969-970`
- Rebuild: `levels/desert/desert_region_v3.tscn`, `levels/desert/desert_region_v3_terrain.res`, `levels/desert/desert_region_v3_decor.scn`

**Interfaces:**
- Produces:
  - `Gameplay/SecretAreas/Secret02_FanBuriedOasisVault/ArenaWalls` containing 7 `45°` ring segments centered at `(-4.5, 3.0, 28.0)` (leaving South `45°` arc open for `Gate_S02` + 2 `arena_wall_gate_pillar`s flanking `Gate_S02`), with the **SE** `45°` segment using `arena_wall_broken_corner.tscn`.
  - `Gate_S02` at South (`~(-4.5, 3.0, 34.1)`, `rotation.y = 0.0`, `width = 4.8, height = 4.2`).
  - `GunTarget_S02` inside at NW (`~(-7.5, 3.0, 25.0)`), rotated to face the SE broken corner.
  - `Chest_S02` (`silver_chest`, `start_locked = false`) & `Seed_S02` inside at North (`~(-4.5, 3.0, 23.6)`).
  - `Chest_Crossroads` (`wood`) outside to the left (West) of the South gate, tucked flush against the outer wall (`~(-8.2, 3.0, 33.4)`).
  - `Hint_AoLangOasis` shifted clear of the South gate walkway (`~(-0.5, 3.0, 36.8)`).

- [ ] **Step 1: Implement `Secret02` arena wall ring and relocated objects in `tools/desert_v3_gameplay.gd`**

- Preload `ARENA_WALL_CURVED_SCENE`, `ARENA_WALL_BROKEN_SCENE`, `ARENA_WALL_PILLAR_SCENE`.
- In `_build_secret_areas()` section `# 3. Secret02_FanBuriedOasisVault`:
  - Remove `_enclose_mouth(s02, "Secret02Mouth", ...)` (replaced by the closed Blender wall ring).
  - Instantiate `ArenaWalls` node at `BUILDER.p_at(-4.5, 28.0)`: place 6 `arena_wall_curved.tscn` segments (`N`, `NE`, `E`, `W`, `NW`, `SW`), 1 `arena_wall_broken_corner.tscn` at `SE` (`45°` SE sector), and 2 `arena_wall_gate_pillar.tscn` nodes sealing the South opening edges right into `Gate_S02` at `(-4.5, 3.0, 34.1)`.
  - Place `GunTarget_S02` at `BUILDER.p_at(-7.5, 25.0)` oriented toward the SE breach center.
  - Place `Chest_S02` at `BUILDER.p_at(-4.5, 23.6)` (`rotation.y = 0.0`, facing South) and `Seed_S02` beside it (`BUILDER.p_at(-3.1, 23.6)`).
- In `_build_main_puzzles()` line 491: move `Chest_Crossroads` to `BUILDER.p_at(-8.2, 33.4)` (left of South gate, flush against outer wall) with rotation aligned tangentially to the outer wall.
- In `_build_hint_stones()` line 969: move `Hint_AoLangOasis` to `BUILDER.p_at(-0.5, 36.8)`.

- [ ] **Step 2: Rebuild full `desert_region_v3.tscn`**

Run: `godot --path . -s tools/build_desert_v3.gd --quit`  
Expected: Exit 0, `✓ Đã dựng thành công res://levels/desert/desert_region_v3.tscn!`.

- [ ] **Step 3: Commit**

```bash
git add tools/desert_v3_gameplay.gd levels/desert/desert_region_v3.tscn levels/desert/desert_region_v3_terrain.res levels/desert/desert_region_v3_decor.scn
git commit -m "feat(desert-v3): assemble Secret02 curved arena walls, south gate, and relocated chests"
```

---

### Task 5: End-to-End Verification Tests & In-Engine Visual Inspection

**Files:**
- Modify: `tests/test_desert_region_v3.gd:328-340,472-490,909-916` (plus add physics/gunshot/anti-bypass test for `Secret02`)

- [ ] **Step 1: Update `tests/test_desert_region_v3.gd` for the new `Secret02` arena layout**

- Update `seals` check (line 476): remove `Secret02Mouth_SealWalls` from the old 5-seal mountain mouth list (keep the other 4) and add explicit checks for `Secret02_FanBuriedOasisVault/ArenaWalls` (curved segments + SE broken corner + gate pillars).
- Add `_verify_secret02_arena_puzzle(scene: Node3D)`:
  1. Verify `Gate_S02` is on the South side (`z > 33.0`, `x ≈ -4.5`), `GunTarget_S02` is inside at NW (`x < -5.5, z < 26.5`), `Chest_S02` is inside at North (`z < 25.0`), and `Chest_Crossroads` is outside left of South gate (`x < -7.0, z > 32.0`) clear of the gate path.
  2. Verify `Foxy3D` `_has_gun_line_of_sight(GunTarget_S02)` returns `true` when standing outside the SE broken corner (`~(-0.2, 3.0, 32.3)` or `(0.5, 3.0, 33.0)`), and firing a real `GunBullet` from that position travels through the broken corner, triggers `GunTarget_S02`, and opens `Gate_S02` (`is_open == true`).
  3. Verify `Foxy3D` cannot reach `Chest_S02` via physics ray/shape cast through the SE broken corner or any wall/gate seam, and surrounding terrain within `8m` outside the wall stays at `y ≈ 3.0m` (`< wall_top - 3.5m`).

- [ ] **Step 2: Run all Godot test suites**

Run:
- `godot --headless --path . -s tests/test_arena_wall_kit.gd`
- `godot --headless --path . -s tests/test_desert_v3_models.gd`
- `godot --headless --path . -s tests/test_desert_v3_layout_and_terrain.gd`
- `godot --headless --path . -s tests/test_desert_region_v3.gd`
Expected: 100% PASS across all 4 suites with zero errors.

- [ ] **Step 3: Render in-engine verification screenshots & inspect**

Render top-down and perspective shots of `Secret02` in `desert_region_v3.tscn` (showing the South gate, `Chest_Crossroads` to its left, the SE broken corner revealing `GunTarget_S02` inside, and the low `h = 1` terrain surrounding the arena), inspect with `read_file`, and confirm no floating meshes, seam gaps, or blocked walkways.

- [ ] **Step 4: Commit**

```bash
git add tests/test_desert_region_v3.gd
git commit -m "test(desert-v3): verify Secret02 arena wall gun-through-breach and anti-bypass layout"
```
