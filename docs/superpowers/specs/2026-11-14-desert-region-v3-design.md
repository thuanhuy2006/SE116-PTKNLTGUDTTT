# Design Spec: `desert_region_v3` — Organic Non-GridMap Desert Map

**Date:** 2026-11-14  
**Branch:** `feat/desert-map`  
**Target Scene:** `res://levels/desert/desert_region_v3.tscn` (standalone; `desert_region.tscn` and `desert_region_2.tscn` remain untouched)

---

## 1. Goals & Visual Direction

1. **Eliminate `GridMap` Terrain Blockiness:**
   - Replace the 2m `GridMap` tiles of `desert_region` with `ForestTerrain` (`components/terrain/forest_terrain.gd`) + `ForestTerrainData` (`components/terrain/forest_terrain_data.gd`), matching the `forest_v2` architecture (`0.5m` fine grid `FINE = 4`, chunked `ArrayMesh` with `CLIFF_JITTER = 0.2m` + `HeightMapShape3D` Jolt collision).
   - Add gentle multi-octave low-frequency dune undulation (`±0.25m..0.55m`) on open sand (`kind == 0`, away from cliffs, stairs, water, plazas, and recessed quiz pits) so desert dunes flow naturally while preserving ground normals (`fn.y > 0.6`).
2. **Approved Low-Poly Stylized Web Textures:**
   - **Base Sand (`sand_tex`):** `assets/textures/desert/sand_v3.png` (from `Sand1.png`, 2048×2048 CC0 warm golden sand) with macro warm/cool variation to prevent tiling.
   - **Natural Dirt Path (`dirt_tex`, `splat.r`):** `assets/textures/desert/dirt_cracked_v3.png` (from `dirt_1.png`, 512×512 CC0 stylized cracked terracotta clay) for natural trails, canyons, and oasis tracks.
   - **Ancient Sandstone Paving (`paving_tex`, `splat.g`):** `assets/textures/desert/sandstone_paving_v3.png` (from `Sandstone.png`, 1024×1024 sandstone flagstones) for Village Plaza, Temple Courtyard, Ruins Plateau, and Pyramid Approach Avenue.
   - **Moist Sand / Cliff Base Rim (`splat.b`):** Warm darkened wet-sand band bordering water channels, oasis lakes, and cliff bases.
   - **Cliff Faces (`rock_tex`):** `res://assets/textures/cliff_rock.png` triplanar-projected with warm terracotta-sandstone tint (`cliff_tint = Vector3(1.18, 0.90, 0.65)`) + subtle horizontal sedimentary strata.
3. **Lower, Gradual Desert Elevations:**
   - Scale down the extreme `36m–56m` vertical cliff towers of `desert_region` (`h = 18..28`) into natural, gradual desert terraces (`h = -1..7`, `y = 2h + 1`):
     - Water beds: `h = -1` (`y = -1.0m`)
     - Oasis / Village Pond / South River: `h = 0` (`y = 1.0m`)
     - Village Valley / Oasis Camp: `h = 1` (`y = 3.0m`)
     - South Slopes / U-Loop Dunes / Canyon: `h = 2` (`y = 5.0m`)
     - Ruins Plateau (`CaoNguyenTanTich`) & Pyramid Terrace (`ThemKimTuThap`): `h = 3` (`y = 7.0m`), with recessed `Quiz1Pit` / `Quiz2Pit` basins at `y = 5.8m` (`-1.2m` below terrace)
     - Watchtower Hill & North Slopes (`SuonNuiBac`): `h = 4` (`y = 9.0m`)
     - Mountain Lake (`HoNui`): `h = 5` rim (`y = 11.0m`) / `h = 4` water
     - Ancient Sandstone Temple (`DenCoSaThach`): `h = 6` (`y = 13.0m`)
     - Overlook Peak (`DinhVongCanh`): `h = 7` (`y = 15.0m`) — highest natural summit instead of 56m vertical pillars.
   - Pyramid Summit (`pyramid_stepped_shell.tscn` rising `+8.0m` above `ThemKimTuThap` at `y = 7.0m` → `y = 15.0m` flat boss platform).

---

## 2. Right-Sized Map Footprint, Zones, Flow & Waterworks

- **Footprint:** `VW = 144, VD = 112` coarse 2m cells (`288m × 224m`, `OX = -144.0, OZ = -112.0` centered around world `(0, 0)`). ~45% tighter than the bloated `384m × 264m` legacy map so walking distances between combat, puzzles, and landmarks feel crisp and intentional.
- **17 Organic `_blob` Zones & Catmull-Rom Curved Waterways:**
  1. `ThungLungLang` (`(-78, 36)`, `h=1`, `kind=1` sandstone plaza core) + `AoLang` (`(-96, 42)`, `h=0` pond)
  2. `SuonNuiNam` (`(-48, 68)`, `h=2`) + Secret Cliff Cave alcove
  3. `SongNam` (curved `FlowWater` stream from `AoLang` → Oasis Lake)
  4. `ConCatULoop` (`(-24, 14)`, `h=2`) → `DoiCatCao` (`(-22, 16)`, `h=3`) → `ThapCanhCo` (`(-22, 16)`, `h=4`)
  5. `HoOcDao` & `OcDaoTrungTam` (`(22, 42)`, `h=1` rim, `h=0` kidney-shaped `FlowWater` oasis lake) + `TraiCuopOcDao` (`(42, 54)`, `h=1`)
  6. `HemNuiCat` (`(-56, -8)` → `(-24, -22)`, `h=2`)
  7. `SongBac` (4-tier stepped `FlowWater` cascade `h=4 -> 3 -> 2 -> 1` joined by `FlowWaterfall`)
  8. `SuonNuiBac` (`(-54, -48)`, `h=4`)
  9. `HoNui` (`(-26, -62)`, `h=5` rim / `h=4` lake)
  10. `NuiDen` & `DenCoSaThach` (`(14, -58)`, `h=6`, sandstone plaza)
  11. `DinhVongCanh` (`(14, -78)`, `h=7`)
  12. `CaoNguyenTanTich` (`(42, -4)`, `h=3`, sandstone paving)
  13. `ThemKimTuThap` (`(88, -4)`, `h=3`, sandstone paving) containing:
      - **`Quiz1Pit`** (North Wing, center `(72, -26)`, `26m × 26m` recessed flat basin at `y = 5.8m`)
      - **`Quiz2Pit`** (South Wing, center `(72, 18)`, `26m × 26m` recessed flat basin at `y = 5.8m`)
  14. `KimTuThap` (`(112, -4)`, `h=3` terrace base with stepped Blender Pyramid Shell rising to `y = 15.0m` summit).

---

## 3. Gameplay Systems: Quests, Puzzles, Combat & Weapon-Gated Secrets

### A. `quiz_1` & `quiz_2` Recessed Pits Unlocking the Pyramid
- Instances `res://levels/desert/rail_puzzle/quiz_1.tscn` (`embedded_mode = true`) in `Quiz1Pit` and `res://levels/desert/rail_puzzle/quiz_2.tscn` (`embedded_mode = true`) in `Quiz2Pit`.
- Aligns both quiz grids cleanly inside their `26m × 26m` sandstone pits with north/south/avenue entry stairs so `Foxy3D` walks seamlessly down to the rails, toggles day/night with `Q` / `SunMoonTotem`, pushes the orb (`T` / Left Click), and resets (`F` / `ResetPedestal`).
- `levels/desert/desert_v3_pyramid_gate_controller.gd` listens to `Quiz1.puzzle_solved` and `Quiz2.puzzle_solved`, lights two flanking signal braziers (`Quiz1SolvedBrazier`, `Quiz2SolvedBrazier`) in front of `PyramidApproachGrandGate` (`PurpleAncientGate`), and unlocks the grand gate once both quizzes are solved.

### B. 6 Active Combat Encounters (`ArenaEncounter` + `ForestEnemy`)
1. `Arena01_SouthValleyPatrol` — Light patrol on village/south slope road (2 desert beetles).
2. `Arena02_DunesCanyonAmbush` (`ArenaEncounter`) — `HemNuiCat` 2 waves (beetles/boar → night wolves/bee), unlocks canyon shortcut gate/chest.
3. `Arena03_OasisBanditCamp` (`ArenaEncounter`) — `TraiCuopOcDao` 2 waves, unlocks Oasis Camp reward chest.
4. `Arena04_TempleCourtyard` (`ArenaEncounter`) — `DenCoSaThach` courtyards (spiders + beetles).
5. `Arena05_RuinsPlateau` (`ArenaEncounter`) — `CaoNguyenTanTich` 2 waves guarding the approach to the Pyramid Terrace.
6. `Arena06_PyramidSummitBoss` (`ArenaEncounter`) — Climax battle atop `pyramid_stepped_shell.tscn` (`y = 15.0m`) with Wave 1 (3 armored beetles + 2 bees) and Wave 2 (Elite Giant Desert Guardian Boar + 2 night wolves), unlocking the final `TreasureChest` and `LevelGoal`.

### C. Main-Path Puzzles (Balanced Length)
1. `Puzzle01_VillageWellSwitch`: `PressureSwitch` (`pressure_switch.gd`) + `PushBoulder` (`push_boulder.gd`) near `AoLang` / `DesertDryWell` → unlocks `RootGate` to village cache chest.
2. `Puzzle02_WatchtowerLightBeam`: Light beam emitter + mirrors at `ThapCanhCo` (`h=4`) unlocking northern terrace gate / reward.
3. `Puzzle03_TempleTorchHieroglyph`: Torch braziers + `HieroglyphDial` at `DenCoSaThach` (`h=6`) opening the passage down toward `CaoNguyenTanTich`.

### D. 4 Metroidvania Weapon-Gated Secret Areas (`SecretAreas`)
Designed to be visible during first exploration and reopened once the player acquires **`Hammer` (Búa)**, **`Fan` (Quạt)**, or **`Gun` (Súng)**:
1. **`Secret01_HammerCliffGrotto`** (Requires `Hammer` — South Slope / `SuonNuiNam`): `BlastRockPile` + `WeaponObstacle` (`Kind.BOULDER`) + `WeaponSwitch` (`Style.STAKE`) blocking a cliff alcove → `TreasureChest` (75 Amber) + `CollectibleSeed` + `AmberPickup`s.
2. **`Secret02_FanBuriedOasisVault`** (Requires `Fan` — `HoOcDao` / `ConCatULoop` rim): `BlowableSandPile` ×2 + `WeaponObstacle` (`Kind.LEAF_PILE`) + `WeaponSwitch` (`Style.WINDMILL`) controlling a `RootGate` → `TreasureChest` (60 Amber) + `CollectibleSeed` + hint stone.
3. **`Secret03_GunLakeTargetIsland`** (Requires `Gun` — across `HoNui` water channel): distant `WeaponObstacle` (`Kind.EYE_SWITCH`) + `WeaponSwitch` (`Style.TARGET`) lowering a `RootGate` to an isolated treasure ledge → `TreasureChest` (100 Amber) + `CollectibleSeed` + `AmberPickup`s.
4. **`Secret04_HammerAndFanRuinsCrypt`** (Requires `Hammer` + `Fan` — north cliff of `CaoNguyenTanTich`): outer `WeaponObstacle` (`Kind.BOULDER`, `Hammer`) + inner `BlowableSandPile` (`Fan`) → `TreasureChest` (120 Amber) + `CollectibleSeed`.

---

## 4. Blender 5.2 Low-Poly 3D Remodel (`.glb` in `assets/models/desert/v3_kit/`)

All remodeled assets are generated deterministically via Blender 5.2 Python scripts (`C:\Program Files\Blender Foundation\Blender 5.2\blender.exe --background --python ...`) with flat-shaded crisp low-poly geometry:
- **Flora:** `palm_curved.glb`, `palm_twin.glb`, `cactus_saguaro.glb`, `cactus_cluster.glb`, `cactus_prickly.glb`, `agave.glb`, `dead_tree.glb`, `desert_shrub.glb`.
- **Rocks & Geology:** `sandstone_boulder.glb` (faceted chiseled rock, replacing stacked spheres), `sandstone_pillar.glb`, `sandstone_arch.glb`, `ruin_pillar.glb`.
- **Village & Structures:** `adobe_house_1f.glb`, `adobe_house_2f.glb`, `adobe_bazaar_shop.glb`, `adobe_gate_tower.glb`, `desert_dry_well.glb`, `ancient_watchtower.glb`. (`DesertModularHouse` also updated to render these low-poly adobe meshes instead of 2×2×2m blocks; Camp assets restored to `assets/models/desert/camp/*.glb`).
- **Monumental Architecture:** `sandstone_temple.glb`, `purple_ancient_gate.glb`, `pyramid_stepped_shell.glb` (4-tier stepped pyramid with corner/edge pillars, side ramps, and a wide walkable western staircase matching the user sketch).
