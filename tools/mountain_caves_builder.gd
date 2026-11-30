class_name MountainCavesBuilder
extends RefCounted

## Dựng scene Hang Động hợp nhất v6 `res://levels/mountain/mountain_caves.tscn`:
## - 3 Mini-Dungeon Hub & Vòng lặp (5-7 khoang/hang) dùng `MountainMinecartPuzzle` & `MountainForgeLift`,
##   có Checkpoint giữa hang, Arena chính + Arena Tinh Anh + đường tắt vòng về Hub.
## - 4 Hang Phụ mở rộng diện tích +20..25% kèm bãi quái (`ArenaEncounter` / tuần tra).
## - Mở nóc hoàn toàn & tường phía Nam cắt thấp (~1.25m + collider vô hình `SouthCutawayBoundary`).

const TERRAIN_SCRIPT := preload("res://components/terrain/forest_terrain.gd")
const TERRAIN_DATA_SCRIPT := preload("res://components/terrain/forest_terrain_data.gd")
const S_LEVEL := preload("res://scripts/level.gd")
const S_HUD := preload("res://ui/jungle_hud.gd")
const S_PLAYER := preload("res://entities/player_3d/foxy_3d.tscn")
const S_ARENA := preload("res://components/arena_encounter.gd")
const S_KILL := preload("res://components/kill_zone.gd")
const S_LAVA_HAZARD := preload("res://components/hazards/lava_hazard_zone.gd")
const S_CAVE_PORTAL := preload("res://components/mountain_cave_portal.gd")
const S_SEED := preload("res://components/collectible_seed.gd")
const S_AMBER := preload("res://components/pickups/amber_pickup.gd")

const OUTPUT := "res://levels/mountain/mountain_caves.tscn"
const TERRAIN_DATA_PATH := "res://levels/mountain/mountain_caves_terrain.res"
const DEBUG_PNG_PATH := ".superpowers/sdd/2026-11-24-mountain-region/debug_mountain_caves.png"
const TERRAIN_MAT_PATH := "res://assets/materials/mountain_caves_terrain_material.tres"
const LAVA_MAT_PATH := "res://assets/materials/mountain_lava_material.tres"
const WATER_MAT_PATH := "res://assets/materials/flow_water_material.tres"
const EXTERIOR_SCENE_PATH := "res://levels/mountain/mountain_region.tscn"

# Object scenes from CATALOG.md
const CHECKPOINT_SCENE := preload("res://assets/models/checkpoint/checkpoint.tscn")
const CAVE_ARCH_SCENE := preload("res://entities/objects/mountain/mountain_cave_arch.tscn")
const CRACKED_BOULDER_SCENE := preload("res://entities/objects/mountain/mountain_cracked_boulder.tscn")
const HINGED_RAMP_SCENE := preload("res://entities/objects/mountain/mountain_hinged_ramp.tscn")
const CRYSTAL_REFLECTOR_SCENE := preload("res://entities/objects/mountain/crystal_reflector_pillar.tscn")
const CRYSTAL_RECEIVER_SCENE := preload("res://entities/objects/mountain/crystal_receiver_pedestal.tscn")
const RUNE_GATE_SCENE := preload("res://entities/objects/mountain/mountain_rune_gate.tscn")
const RESONANCE_STAKE_SCENE := preload("res://entities/objects/mountain/mountain_resonance_stake.tscn")
const STEPPING_STONE_SCENE := preload("res://entities/objects/mountain/basalt_stepping_stone.tscn")
const MINECART_PUZZLE_SCENE := preload("res://entities/objects/mountain/mountain_minecart_puzzle.tscn")
const FORGE_LIFT_SCENE := preload("res://entities/objects/mountain/mountain_forge_lift.tscn")
const CAVE_TIMBER_FRAME_SCENE := preload("res://entities/objects/mountain/cave_mine_timber_frame.tscn")
const CAVE_WALKWAY_SCENE := preload("res://entities/objects/mountain/cave_wooden_walkway.tscn")
const CAVE_MINECART_SCENE := preload("res://entities/objects/mountain/cave_minecart_set.tscn")
const CAVE_BRAZIER_SCENE := preload("res://entities/objects/mountain/cave_rune_brazier_pillar.tscn")
const CAVE_DAIS_SCENE := preload("res://entities/objects/mountain/cave_stone_dais.tscn")
const CAVE_CRYSTAL_CLUSTER_SCENE := preload("res://entities/objects/mountain/mountain_crystal_cluster.tscn")
const CAVE_BASALT_CLUSTER_SCENE := preload("res://entities/objects/mountain/basalt_column_cluster.tscn")
const SLATE_BOULDER_SCENE := preload("res://entities/objects/mountain/mountain_slate_boulder.tscn")

const HINT_STONE_SCENE := preload("res://entities/objects/desert/desert_hint_stone.tscn")
const WEAPON_WINDMILL_SCENE := preload("res://entities/objects/desert/desert_weapon_windmill.tscn")
const WEAPON_TARGET_SCENE := preload("res://entities/objects/desert/desert_weapon_target.tscn")
const SWORD_SEAL_SCENE := preload("res://entities/objects/desert/desert_sword_seal.tscn")
const WOOD_CHEST_SCENE := preload("res://entities/objects/chests/wood_chest.tscn")
const SILVER_CHEST_SCENE := preload("res://entities/objects/chests/silver_chest.tscn")
const SILVER_CHEST_LOCKED_SCENE := preload("res://entities/objects/chests/silver_chest_locked.tscn")
const GOLD_CHEST_SCENE := preload("res://entities/objects/chests/gold_chest.tscn")
const GOLD_CHEST_LOCKED_SCENE := preload("res://entities/objects/chests/gold_chest_locked.tscn")

const E_LIGHT_A := preload("res://entities/enemies/desert/desert_scarab.gd")
const E_BRUISER := preload("res://entities/enemies/forest/boar.gd")
const E_ARMORED := preload("res://entities/enemies/forest/armored_beetle.gd")
const E_BURROW := preload("res://entities/enemies/desert/desert_scorpion.gd")
const E_RANGED_A := preload("res://entities/enemies/desert/desert_ash_adder.gd")
const E_RANGED_B := preload("res://entities/enemies/desert/desert_sand_lizard.gd")
const E_GOLEM := preload("res://entities/enemies/desert/desert_sandstone_golem.gd")
const E_ELITE_A := preload("res://entities/enemies/forest/rhino_beetle.gd")
const E_ELITE_B := preload("res://entities/enemies/desert/desert_dune_cobra.gd")

const OX := -240.0
const OZ := -160.0
const FS := 0.5
const FW := 961 # 480m
const FD := 641 # 320m
const VOID_Y := -10.0

const K_GROUND := 0
const K_WALL := 1
const K_WATER := 2
const K_LAVA := 4
const K_VOID := 255

## Khoang các hang động v6: [tên, h, cx, cz, rx, rz, seed, jag] (y = 2h + 1)
const CHAMBERS := [
	# --- Hang 1: Hầm Mỏ Đá Cổ (x ~ -160, 6 khoang) ---
	["Mine1_EntryHall", 1, -160.0, -34.0, 7.6, 5.5, 211, 0.13],
	["Mine1_CentralHub", 1, -160.0, -54.0, 13.5, 11.0, 212, 0.14],
	["Mine1_EastArena", 1, -126.0, -54.0, 12.5, 10.5, 213, 0.14],
	["Mine1_CartGallery", 1, -124.0, -76.5, 11.8, 10.5, 214, 0.14],
	["Mine1_EliteChamber", 1, -202.0, -54.0, 12.0, 10.0, 215, 0.15],
	["Mine1_UpperExit", 4, -160.0, -82.0, 10.0, 9.0, 216, 0.13],

	# --- Hang 2: Hang Pha Lê & Lõi Cộng Hưởng (x ~ 0, 7 khoang) ---
	["HangPhaLe_Vestibule", 1, -1.5, -36.5, 10.5, 4.8, 410, 0.12],
	["HangPhaLe_Hub", 1, 4.5, -58.5, 11.5, 14.5, 411, 0.13],
	["Crystal_WestGallery", 1, -22.5, -59.5, 6.2, 13.5, 412, 0.12],
	["Crystal_WestArena", 1, -43.0, -52.0, 12.0, 10.5, 413, 0.14],
	["Crystal_EliteChamber", 1, -63.0, -61.0, 11.5, 9.8, 414, 0.15],
	["Secret03_CrystalNiche", 1, -63.0, -81.5, 8.2, 7.2, 415, 0.14],
	["Crystal_LiftHall", 1, 24.5, -63.0, 7.2, 7.0, 416, 0.12],
	["ResonanceCore_Floor", 5, 36.0, -78.0, 13.0, 10.5, 417, 0.14],

	# --- Hang 3: Hầm Mỏ Dung Nham Lõi Đỉnh (x ~ +155, 6 khoang) ---
	["MagmaMine_Vestibule", 1, 155.0, -34.5, 8.0, 5.2, 510, 0.13],
	["MagmaMine_LavaSouth", 1, 155.0, -44.0, 9.0, 4.5, 511, 0.13],
	["MagmaMine_CentralHub", 1, 155.0, -66.0, 13.5, 11.0, 512, 0.14],
	["MagmaMine_EastArena", 1, 190.0, -66.0, 12.5, 10.5, 513, 0.14],
	["MagmaMine_CartChamber", 1, 190.5, -90.0, 13.8, 10.5, 514, 0.14],
	["MagmaMine_EliteChamber", 1, 119.0, -66.0, 12.5, 10.2, 515, 0.15],
	["MagmaMine_SummitCore", 4, 155.0, -96.0, 12.5, 10.5, 516, 0.14],

	# --- Hang 4: Hầm Thợ Rèn Secret 01 (-165, +72) ---
	["Secret01_Entry", 1, -165.0, 82.0, 8.5, 4.2, 611, 0.13],
	["Secret01_Vault", 1, -165.0, 62.5, 10.8, 9.2, 612, 0.14],

	# --- Hang 5: Hang Nhỏ Thác Nước (-55, +72, +25% diện tích) ---
	["Pocket_Waterfall", 1, -55.0, 70.0, 11.5, 9.8, 621, 0.15],

	# --- Hang 6: Hang Nhỏ Vách Giữa (+55, +72, +25% diện tích) ---
	["Pocket_MidCliff", 1, 55.0, 70.0, 11.4, 9.8, 631, 0.15],

	# --- Hang 7: Hang Nhỏ Sườn Núi Lửa (+165, +72, +25% diện tích) ---
	["Pocket_Volcano", 1, 165.0, 70.0, 11.5, 9.8, 641, 0.15],
]

## Cổng chuyển cảnh hai chiều quay ra MountainRegion
const CAVE_PORTALS := [
	["CavePortal_Mine1_South", -160.0, -27.5, 180.0, "Portal_Mine1_South", "Trở ra Sân Cửa Mỏ 1...", Color(1.0, 0.82, 0.52, 1.0), false, 0.0],
	["CavePortal_Mine1_North", -160.0, -92.0, 0.0, "Portal_Mine1_North", "Lên Cao Nguyên Giữa Núi...", Color(1.0, 0.82, 0.52, 1.0), true, 180.0],
	["CavePortal_Crystal2_South", 0.0, -31.5, 180.0, "Portal_Crystal2_South", "Trở ra Sân Hang Pha Lê...", Color(0.45, 0.92, 1.0, 1.0), false, 0.0],
	["CavePortal_Crystal2_East", 54.0, -78.0, -90.0, "Portal_Crystal2_East", "Bước ra Cao Nguyên Núi Cao!", Color(0.45, 0.92, 1.0, 1.0), true, 90.0],
	["CavePortal_Magma3_South", 155.0, -28.5, 180.0, "Portal_Magma3_South", "Trở ra Cánh Đồng Thiên Thạch...", Color(1.0, 0.52, 0.20, 1.0), false, 0.0],
	["CavePortal_Magma3_East", 174.0, -96.0, -90.0, "Portal_Magma3_East", "Lên Tiền Sảnh Đại Cổng Lò Rèn!", Color(1.0, 0.52, 0.20, 1.0), true, 90.0],
	["CavePortal_Secret01", -165.0, 85.0, 180.0, "Portal_Secret01", "Trở ra Chân Núi Nam...", Color(1.0, 0.78, 0.38, 1.0), false, 0.0],
	["CavePortal_PocketWaterfall", -55.0, 82.0, 180.0, "Portal_PocketWaterfall", "Trở ra Đỉnh Thác Nước...", Color(0.48, 0.95, 0.98, 1.0), false, 0.0],
	["CavePortal_PocketMidCliff", 55.0, 82.0, 180.0, "Portal_PocketMidCliff", "Trở ra Vách Đá Giữa Núi...", Color(0.55, 0.88, 1.0, 1.0), false, 0.0],
	["CavePortal_PocketVolcano", 165.0, 82.0, 180.0, "Portal_PocketVolcano", "Trở ra Sườn Núi Lửa...", Color(1.0, 0.50, 0.22, 1.0), false, 0.0],
]

var _fk := PackedByteArray()
var _fl := PackedInt32Array()
var _fb := PackedInt32Array()
var _fdirt := PackedFloat32Array()
var _fpaving := PackedFloat32Array()
var _fbasalt := PackedFloat32Array()
var _fy := PackedFloat32Array()
var _target_y := PackedFloat32Array()
var _has_target_y := PackedByteArray()
var _is_south_cutaway := PackedByteArray()

var _tdata: ForestTerrainData
var _root: Node3D


func build(output := OUTPUT) -> Error:
	print("--- Khởi chạy MountainCavesBuilder.build() (v6 Mini-Dungeons) ---")
	_build_fine()
	_export_diagnostic_png()

	_root = Node3D.new()
	_root.name = "MountainCaves"
	_root.set_script(S_LEVEL)

	_build_environment()
	_build_terrain()
	_build_cave_water_and_lava()
	_build_arches_and_portals()
	_build_south_cutaway_colliders()
	_build_gameplay_and_decor()
	_build_lighting()
	_build_kill_zone()
	_build_player_and_hud()

	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output.get_base_dir()))
	var packed := PackedScene.new()
	var err := packed.pack(_root)
	if err == OK:
		err = ResourceSaver.save(packed, output)
	_root.free()

	if err != OK:
		push_error("Lưu %s thất bại: %s" % [output, error_string(err)])
		return err
	print("✓ Đã dựng thành công %s!" % output)
	return OK


func _build_fine() -> void:
	var n := FW * FD
	_fk.resize(n)
	_fl.resize(n)
	_fb.resize(n)
	_fdirt.resize(n)
	_fpaving.resize(n)
	_fbasalt.resize(n)
	_fy.resize(n)
	_target_y.resize(n)
	_has_target_y.resize(n)
	_is_south_cutaway.resize(n)

	_fk.fill(K_VOID)
	_fl.fill(1)
	_fb.fill(1)
	_fdirt.fill(0.0)
	_fpaving.fill(0.0)
	_fbasalt.fill(0.0)
	_fy.fill(VOID_Y)
	_target_y.fill(0.0)
	_has_target_y.fill(0)
	_is_south_cutaway.fill(0)

	# 1. Khoang các hang động
	for ch: Array in CHAMBERS:
		_stamp_poly(_cave_poly(float(ch[2]), float(ch[3]), float(ch[4]), float(ch[5]), int(ch[6]), float(ch[7])), K_GROUND, int(ch[1]), true)

	# 2. Hành lang nối & nút cổ chai đá (chokepoints)
	# --- Hang 1 ---
	_fill_ground_rect(-163.2, -45.0, -156.8, -38.0, 1, true)        # Entry <-> Hub
	_fill_ground_rect(-148.5, -57.2, -136.5, -50.8, 1, true)        # Hub <-> EastArena
	_fill_ground_rect(-128.5, -69.5, -121.5, -62.5, 1, true)        # EastArena <-> CartGallery
	_pinch_chokepoint_ew(-194.5, -170.5, -54.0, 2.7, 6.0, 1)        # Hang 1: Hẻm suối ngầm Tây (Cầu Bản Lề nối thẳng vào Phòng Tinh Anh)
	# Hố Bệ Nâng Hang 1 (sàn hố y=3m dừng đúng z=-68.0, mép tầng trên y=9m bắt đầu đúng z=-68.5)
	_fill_ground_rect(-162.5, -68.0, -157.5, -63.0, 1, true)
	_fill_ground_rect(-163.0, -75.0, -157.0, -68.5, 4, true)
	_fill_ground_rect(-163.0, -93.0, -157.0, -88.0, 4, true)

	# --- Hang 2 ---
	_fill_ground_rect(-5.5, -45.5, 5.5, -39.5, 1, true)             # Vestibule <-> Hub (qua suối)
	_fill_ground_rect(-26.5, -72.5, 8.5, -45.5, 1, true)            # Nền liên thông Hub <-> WestGallery (sẽ được SuoiNgam_CrystalMid 14m cắt xuyên nước)
	_pinch_chokepoint_ew(-34.0, -11.0, -37.0, 1.35, 5.5, 1)         # Cổ chai Tây từ Vestibule: HiddenTunnel_CrackedWall
	_fill_ground_rect(-46.0, -45.0, -33.0, -35.5, 1, true)          # Nối tới WestArena
	_fill_ground_rect(-35.0, -56.0, -24.0, -48.0, 1, true)          # WestArena <-> WestGallery
	_fill_ground_rect(-58.0, -61.5, -50.5, -54.0, 1, true)          # WestArena <-> EliteChamber
	_pinch_chokepoint_ns(-63.0, -75.5, -68.0, 1.35, 5.5, 1)         # Cổ chai Secret03_CrackedBoulder
	_pinch_chokepoint_ew(12.5, 20.5, -65.5, 2.5, 5.5, 1)            # CrystalCaveVaultGate
	_fill_void_rect(2.5, -61.5, 18.0, -57.5)                        # Mũi đá tự nhiên ngăn giữa P1 (Nam) và Receiver (Bắc)
	# Hố Bệ Nâng Hang 2 (sàn hố y=3m dừng đúng z=-68.0, mép tầng trên y=11m bắt đầu đúng z=-68.5)
	_fill_ground_rect(22.0, -68.0, 27.0, -62.5, 1, true)
	_fill_ground_rect(21.5, -76.0, 28.5, -68.5, 5, true)
	_fill_ground_rect(22.5, -82.0, 32.5, -72.0, 5, true)             # Sảnh nối từ đỉnh thang vào ResonanceCore_Floor
	_pinch_chokepoint_ew(45.0, 55.0, -78.0, 2.5, 6.0, 5)            # CoreExitRuneGate -> Portal Đông

	# --- Hang 3 ---
	_pinch_chokepoint_ns(155.0, -41.5, -37.5, 1.35, 6.5, 1)         # Cổ chai MagmaCave_CrackedBoulder
	_fill_ground_rect(147.0, -57.5, 163.0, -42.5, 1, true)          # Khoang Khe Dung Nham Parkour
	_fill_ground_rect(167.0, -69.5, 179.0, -62.5, 1, true)          # Hub <-> EastArena
	_fill_ground_rect(192.5, -84.0, 198.5, -73.0, 1, true)          # EastArena <-> CartChamber (hoàn toàn trên bờ Đông)
	_fill_ground_rect(192.0, -96.5, 202.0, -82.0, 1, true)          # Bờ Đông CartChamber
	_fill_ground_rect(178.0, -96.5, 187.5, -82.0, 1, true)          # Bờ Tây CartChamber
	_pinch_chokepoint_ew(130.0, 140.5, -66.0, 2.5, 5.5, 1)          # Hang 3: MagmaCave_InnerGate (hành lang Tây)
	_fill_ground_rect(141.5, -76.5, 147.5, -67.5, 1, true)          # Hốc bắn Bia Súng phía Bắc nhánh Tây
	_fill_void_rect(138.5, -77.5, 141.5, -68.5)                     # Vách đá Tây che hốc Bia Súng
	_fill_void_rect(147.5, -77.5, 152.0, -70.0)                     # Vách đá Đông ngăn hốc Bia Súng với Bệ Nâng
	# Hố Bệ Nâng Hang 3 (sàn hố y=3m dừng đúng z=-84.0, mép SummitCore y=9m bắt đầu đúng z=-84.5)
	_fill_ground_rect(152.5, -84.0, 157.5, -76.0, 1, true)
	_fill_ground_rect(152.0, -91.0, 158.0, -84.5, 4, true)
	_pinch_chokepoint_ew(164.5, 175.0, -96.0, 2.5, 6.0, 4)          # MagmaExitRuneGate -> Portal Đông

	# --- Hang 4: Secret 01 ---
	_pinch_chokepoint_ns(-165.0, 70.0, 78.5, 2.5, 6.5, 1)           # Cổ chai Secret01_Gate

	# --- 3 Hang nhỏ (+25% diện tích + cổ cửa vào + bậc thềm rương phía Bắc) ---
	for px_c: float in [-55.0, 55.0, 165.0]:
		_pinch_chokepoint_ns(px_c, 77.5, 83.0, 2.3, 5.5, 1)
	_stamp_poly(_cave_poly(-52.5, 62.5, 5.8, 3.4, 721, 0.10), K_GROUND, 1, true)
	_stamp_poly(_cave_poly(55.0, 62.5, 6.4, 3.4, 731, 0.10), K_GROUND, 1, true)
	_stamp_poly(_cave_poly(165.0, 62.5, 6.4, 3.4, 741, 0.10), K_GROUND, 1, true)
	_set_poly_flat_y(_cave_poly(-52.5, 62.0, 5.8, 3.0, 721, 0.10), 4.2, 1)
	_set_poly_flat_y(_cave_poly(55.0, 62.0, 6.4, 3.0, 731, 0.10), 4.2, 1)
	_set_poly_flat_y(_cave_poly(165.0, 62.0, 6.4, 3.0, 741, 0.10), 4.2, 1)
	_apply_slope("Slope_P5_Step", 4.8, [Vector3(-52.5, 3.0, 67.5), Vector3(-52.5, 4.2, 64.2)])
	_apply_slope("Slope_P6_Step", 5.2, [Vector3(55.0, 3.0, 67.5), Vector3(55.0, 4.2, 64.2)])
	_apply_slope("Slope_P7_Step", 5.2, [Vector3(165.0, 3.0, 67.5), Vector3(165.0, 4.2, 64.2)])

	# 4. Rãnh suối ngầm & khe dung nham ăn XUYÊN VÁCH ĐÁ (đáy suối sâu -2.0m không thể nhảy vượt)
	_carve_trench_wall_to_wall(-179.5, -60.0, -173.5, -48.0, K_WATER, 0, 1, -2.0)   # Hang 1: Suối ngầm Tây (gọn trong hẻm vách)
	_carve_trench_wall_to_wall(-15.0, -44.2, 12.0, -41.4, K_WATER, 0, 1, -2.0)     # Hang 2: Suối tiền sảnh
	_carve_trench_wall_to_wall(-18.5, -75.0, -4.5, -44.2, K_WATER, 0, 1, -2.5)     # Hang 2: Suối 14m ngăn Hub <-> WestGallery (không thể nhảy vượt)
	_carve_trench_wall_to_wall(144.0, -56.5, 166.0, -44.5, K_LAVA, 0, 1, 0.8)      # Hang 3: Khe dung nham Parkour (12m)
	_carve_trench_wall_to_wall(140.5, -73.0, 149.0, -70.0, K_LAVA, 0, 1, 0.8)      # Hang 3: Khe dung nham 3m trước hốc Bia Súng
	_carve_trench_wall_to_wall(187.5, -103.0, 191.5, -77.0, K_LAVA, 0, 1, 0.8)     # Hang 3: Khe dung nham cắt ray Xe Goòng
	_carve_trench_wall_to_wall(-177.0, 67.2, -153.0, 69.8, K_WATER, 0, 1, -2.0)    # Hang 4: Suối Secret 01
	_carve_trench_wall_to_wall(-66.8, 62.5, -61.5, 77.5, K_WATER, 0, 1, -2.0)      # Hang 5: Suối Hang Thác Nước áp vách Tây (gọn trong lòng hang)

	# Giữ 2 mặt bờ cầu cho Hang 3 Parkour & Khe Ray
	_fill_ground_rect(151.0, -46.0, 159.0, -43.5, 1, true)
	_fill_ground_rect(151.0, -58.5, 159.0, -55.5, 1, true)
	_fill_ground_rect(192.0, -96.5, 202.0, -82.0, 1, true)
	_fill_ground_rect(178.0, -96.5, 187.0, -82.0, 1, true)

	# 5. Đá lát & Đá bazan/dung nham đặc trưng cho từng hang
	_paint_cave_splats()

	# 6. Mở rãnh cửa hang phẳng đi vào 10 cổng
	for cp: Array in CAVE_PORTALS:
		var px := float(cp[1])
		var pz := float(cp[2])
		var h_p := 4 if pname_is_h4(String(cp[0])) else (5 if String(cp[0]) == "CavePortal_Crystal2_East" else 1)
		var fwd_rad := deg_to_rad(float(cp[3]))
		var fwd := Vector2(sin(fwd_rad), cos(fwd_rad))
		var perp := Vector2(fwd.y, -fwd.x)
		var i0 := maxi(0, floori((px - 5.0 - OX) / FS))
		var i1 := mini(FW - 1, ceili((px + 5.0 - OX) / FS))
		var j0 := maxi(0, floori((pz - 5.0 - OZ) / FS))
		var j1 := mini(FD - 1, ceili((pz + 5.0 - OZ) / FS))
		for j in range(j0, j1 + 1):
			for i in range(i0, i1 + 1):
				var rel := Vector2(_fx(i) - px, _fz(j) - pz)
				var s := rel.dot(fwd)
				var u := absf(rel.dot(perp))
				if s >= -2.2 and s <= 2.6 and u <= 2.4:
					var k := j * FW + i
					_fk[k] = K_GROUND
					_fl[k] = h_p
					_has_target_y[k] = 0
					_fpaving[k] = 1.0

	# 7. Bao quanh mỗi hang bởi vòng vách đá dày 4.5m (`K_WALL`) và phát hiện Tường Nam cắt thấp
	_build_cave_perimeter_walls()

	# 8. Áp độ cao mặt sàn + vách Bắc/Đông/Tây cao 8.5m + Tường Nam cắt thấp ~1.25m
	_finalize_cave_heights()

	var splat := _build_splat_bytes()
	_tdata = TERRAIN_DATA_SCRIPT.new()
	_tdata.origin = Vector2(OX, OZ)
	_tdata.spacing = FS
	_tdata.width = FW
	_tdata.depth = FD
	_tdata.heights = _fy
	_tdata.splat = splat

	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(TERRAIN_DATA_PATH.get_base_dir()))
	ResourceSaver.save(_tdata, TERRAIN_DATA_PATH, ResourceSaver.FLAG_COMPRESS)
	print("✓ Đã lưu %s" % TERRAIN_DATA_PATH)


func pname_is_h4(pname: String) -> bool:
	return pname == "CavePortal_Mine1_North" or pname == "CavePortal_Magma3_East"


func _build_cave_perimeter_walls() -> void:
	var src_fk := PackedByteArray(_fk)
	var src_fl := PackedInt32Array(_fl)
	var wall_reach := 9 # 4.5m
	var r2 := wall_reach * wall_reach
	var best_d2_arr := PackedInt32Array()
	best_d2_arr.resize(FW * FD)
	best_d2_arr.fill(999999)

	# Chỉ xuất phát từ các ô biên tiếp giáp K_VOID (nhanh gấp ~100x so với quét toàn bộ ô K_VOID)
	for j in FD:
		for i in FW:
			var k := j * FW + i
			var nkk := src_fk[k]
			if nkk != K_GROUND and nkk != K_WATER and nkk != K_LAVA:
				continue
			var is_edge := false
			if i == 0 or i == FW - 1 or j == 0 or j == FD - 1:
				is_edge = true
			else:
				for off in [-1, 1, -FW, FW]:
					if src_fk[k + off] == K_VOID:
						is_edge = true
						break
			if not is_edge:
				continue
			var near_h := src_fl[k] if nkk == K_GROUND else _fb[k]
			for dj in range(-wall_reach, wall_reach + 1):
				var nj := j + dj
				if nj < 0 or nj >= FD:
					continue
				for di in range(-wall_reach, wall_reach + 1):
					var ni := i + di
					if ni < 0 or ni >= FW:
						continue
					var nk := nj * FW + ni
					if src_fk[nk] != K_VOID:
						continue
					var d2 := di * di + dj * dj
					if d2 <= r2 and d2 < best_d2_arr[nk]:
						best_d2_arr[nk] = d2
						_fk[nk] = K_WALL
						_fl[nk] = near_h

	for j in FD:
		for i in FW:
			var k := j * FW + i
			if _fk[k] != K_WALL:
				continue
			var ground_north := false
			for dj in range(-18, 0):
				var nj := j + dj
				if nj < 0:
					continue
				for di in range(-8, 9):
					var ni := clampi(i + di, 0, FW - 1)
					var kk := src_fk[nj * FW + ni]
					if kk == K_GROUND or kk == K_WATER or kk == K_LAVA:
						ground_north = true
						break
				if ground_north:
					break
			var ground_south := false
			for dj in range(1, 18):
				var nj := j + dj
				if nj >= FD:
					continue
				for di in range(-4, 5):
					var ni := clampi(i + di, 0, FW - 1)
					var kk := src_fk[nj * FW + ni]
					if kk == K_GROUND or kk == K_WATER or kk == K_LAVA:
						ground_south = true
						break
				if ground_south:
					break
			if ground_north and not ground_south:
				_is_south_cutaway[k] = 1


func _finalize_cave_heights() -> void:
	var wall_noise := FastNoiseLite.new()
	wall_noise.seed = 9055
	wall_noise.frequency = 0.085
	wall_noise.fractal_octaves = 3

	var src_fl := PackedInt32Array(_fl)
	var cut_buf := PackedFloat32Array()
	cut_buf.resize(FW * FD)
	cut_buf.fill(0.0)

	for k in FW * FD:
		cut_buf[k] = 1.0 if _is_south_cutaway[k] == 1 else 0.0
	var smooth_cut := PackedFloat32Array(cut_buf)
	for _pass in 2:
		for j in range(1, FD - 1):
			for i in range(1, FW - 1):
				var k := j * FW + i
				if _fk[k] != K_WALL:
					continue
				var acc := 0.0
				for off in [-1, 1, -FW, FW, -FW - 1, -FW + 1, FW - 1, FW + 1]:
					var nk: int = k + off
					acc += cut_buf[nk] if _fk[nk] == K_WALL else cut_buf[k]
				smooth_cut[k] = 0.45 * cut_buf[k] + 0.55 * (acc / 8.0)
		cut_buf = PackedFloat32Array(smooth_cut)

	for j in FD:
		for i in FW:
			var k := j * FW + i
			var kk := _fk[k]
			if kk == K_VOID:
				_fy[k] = VOID_Y
			elif kk == K_WATER or kk == K_LAVA:
				_fy[k] = _target_y[k] if _has_target_y[k] == 1 else _y(src_fl[k])
			elif kk == K_GROUND:
				_fy[k] = _target_y[k] if _has_target_y[k] == 1 else _y(_fl[k])
			elif kk == K_WALL:
				var floor_y := _y(_fl[k])
				var px := _fx(i)
				var pz := _fz(j)
				var nval := wall_noise.get_noise_2d(px, pz)
				var h_south := floor_y + 1.25 + nval * 0.10
				var h_tall := floor_y + 8.5 + nval * 1.35
				var ct := clampf(cut_buf[k], 0.0, 1.0)
				_fy[k] = lerpf(h_tall, h_south, ct)


func _paint_cave_splats() -> void:
	for j in FD:
		for i in FW:
			var k := j * FW + i
			if _fk[k] == K_VOID:
				continue
			var px := _fx(i)
			var pz := _fz(j)
			# Hang 1: đá lát & đất mỏ
			if px < -85.0 and pz < 0.0:
				_fpaving[k] = maxf(_fpaving[k], 0.72)
				if px > -135.0:
					_fbasalt[k] = maxf(_fbasalt[k], 0.35)
			# Hang 2: đá pha lê mát + sàn cổ ngữ
			elif px >= -85.0 and px < 85.0 and pz < 0.0:
				_fpaving[k] = maxf(_fpaving[k], 0.80)
				_fbasalt[k] = maxf(_fbasalt[k], 0.24)
			# Hang 3: bazan núi lửa + rìa dung nham rực
			elif px >= 85.0 and pz < 0.0:
				_fbasalt[k] = maxf(_fbasalt[k], 0.60)
				if absf(pz + 50.5) <= 7.5 and px >= 142.0 and px <= 168.0:
					_fbasalt[k] = maxf(_fbasalt[k], 0.88)
				if px >= 139.5 and px <= 148.5 and pz >= -75.0 and pz <= -68.5:
					_fbasalt[k] = maxf(_fbasalt[k], 0.88)
				if px >= 186.0 and px <= 193.0 and pz >= -100.0 and pz <= -80.0:
					_fbasalt[k] = maxf(_fbasalt[k], 0.88)
			# Hang 7 (Pocket Volcano): bazan + viền dung nham
			elif px >= 120.0 and pz > 0.0:
				_fbasalt[k] = maxf(_fbasalt[k], 0.60)
				var d_vol := Vector2(px - 165.0, pz - 70.0).length()
				if d_vol >= 8.5:
					_fbasalt[k] = maxf(_fbasalt[k], 0.86)
			else:
				_fpaving[k] = maxf(_fpaving[k], 0.78)


func _build_environment() -> void:
	var env_root := _group(_root, "Environment")
	var sun := DirectionalLight3D.new()
	sun.name = "CavernTopLight"
	sun.rotation_degrees = Vector3(-74.0, -20.0, 0.0)
	sun.light_color = Color(0.84, 0.86, 0.96)
	sun.light_energy = 0.44
	sun.shadow_enabled = true
	sun.shadow_opacity = 0.52
	sun.directional_shadow_max_distance = 160.0
	_add(env_root, sun)

	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.018, 0.020, 0.032)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.28, 0.30, 0.38)
	env.ambient_light_energy = 0.48
	env.fog_enabled = true
	env.fog_light_color = Color(0.06, 0.07, 0.11)
	env.fog_density = 0.0040
	env.glow_enabled = true
	env.glow_hdr_threshold = 1.0
	env.glow_intensity = 0.65

	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = env
	_add(env_root, we)


func _build_terrain() -> void:
	var terrain: Node3D = TERRAIN_SCRIPT.new()
	terrain.name = "Terrain"
	var ext_data := ResourceLoader.load(TERRAIN_DATA_PATH, "", ResourceLoader.CACHE_MODE_REPLACE) as ForestTerrainData
	terrain.data = ext_data if ext_data != null else _tdata
	terrain.material = load(TERRAIN_MAT_PATH)
	terrain.rebuild()
	_add(_root, terrain)


func _build_cave_water_and_lava() -> void:
	var fw_grp := _group(_root, "CaveWater")
	var water_mat := load(WATER_MAT_PATH) as ShaderMaterial
	var water_specs := [
		["SuoiNgam_Mine1", -179.5, -173.5, -60.0, -48.0, 2.55, 0.85, false],
		["SuoiNgam_HangPhaLe", -15.0, 12.0, -44.2, -41.4, 2.55, 0.85, true],
		["SuoiNgam_CrystalMid", -18.5, -4.5, -75.0, -44.2, 2.55, 0.75, false],
		["SuoiNgam_Secret01", -177.0, -153.0, 67.2, 69.8, 2.55, 0.55, true],
		["SuoiNgam_PocketWF", -66.8, -61.5, 62.5, 77.5, 2.55, 0.50, false],
	]
	for sp: Array in water_specs:
		var mat := water_mat.duplicate() as ShaderMaterial
		var w := absf(float(sp[4]) - float(sp[3])) if bool(sp[7]) else absf(float(sp[2]) - float(sp[1]))
		var l := absf(float(sp[2]) - float(sp[1])) if bool(sp[7]) else absf(float(sp[4]) - float(sp[3]))
		mat.set_shader_parameter(&"is_lake", false)
		mat.set_shader_parameter(&"bank_slowdown", 0.0)
		mat.set_shader_parameter(&"width", w)
		mat.set_shader_parameter(&"length_m", l)
		mat.set_shader_parameter(&"flow_speed", float(sp[6]))
		mat.set_shader_parameter(&"depth_scale", 0.85)
		mat.set_shader_parameter(&"foam_depth", 0.14)
		mat.set_shader_parameter(&"clarity", 0.20)
		mat.set_shader_parameter(&"emission_strength", 0.07)
		mat.set_shader_parameter(&"ripple_height", 0.018)
		_add_stream_quad(fw_grp, String(sp[0]), float(sp[1]), float(sp[2]), float(sp[3]), float(sp[4]), float(sp[5]), mat, bool(sp[7]))

	var lava_grp := _group(_root, "CaveLava")
	var lava_specs := [
		["KheDungNham_Hang3", 144.0, 166.0, -56.5, -44.5, 2.20, 0.55, true],
		["KheDungNham_BiaSung", 140.5, 149.0, -73.0, -70.0, 2.20, 0.35, true],
		["KheDungNham_Ray", 187.5, 191.5, -103.0, -77.0, 2.20, 0.45, false],
	]
	for lsp: Array in lava_specs:
		var lava_mat := (load(LAVA_MAT_PATH) as ShaderMaterial).duplicate() as ShaderMaterial
		var lw := absf(float(lsp[4]) - float(lsp[3])) if bool(lsp[7]) else absf(float(lsp[2]) - float(lsp[1]))
		var ll := absf(float(lsp[2]) - float(lsp[1])) if bool(lsp[7]) else absf(float(lsp[4]) - float(lsp[3]))
		lava_mat.set_shader_parameter(&"is_lake", false)
		lava_mat.set_shader_parameter(&"bank_slowdown", 0.0)
		lava_mat.set_shader_parameter(&"width", lw)
		lava_mat.set_shader_parameter(&"length_m", ll)
		lava_mat.set_shader_parameter(&"flow_speed", float(lsp[6]))
		lava_mat.set_shader_parameter(&"ripple_height", 0.015)
		_add_stream_quad(lava_grp, String(lsp[0]), float(lsp[1]), float(lsp[2]), float(lsp[3]), float(lsp[4]), float(lsp[5]), lava_mat, bool(lsp[7]))


func _build_arches_and_portals() -> void:
	var arches := _group(_root, "CaveArches")
	var portals := _group(_root, "CavePortals")
	for cp: Array in CAVE_PORTALS:
		var pname := String(cp[0])
		var px := float(cp[1])
		var pz := float(cp[2])
		var rot_deg := float(cp[3])
		var target_portal := String(cp[4])
		var msg := String(cp[5])
		var glow_col: Color = cp[6]
		var has_arch := bool(cp[7])
		var arch_rot := float(cp[8])
		var py := _terrain_h(px, pz)

		if has_arch:
			var arch := CAVE_ARCH_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
			arch.name = "Arch_%s" % pname
			arch.position = Vector3(px, py, pz)
			arch.rotation.y = deg_to_rad(arch_rot)
			_add(arches, arch)

		var portal: Area3D = S_CAVE_PORTAL.new()
		portal.name = pname
		portal.position = Vector3(px, py, pz)
		portal.rotation.y = deg_to_rad(rot_deg)
		portal.set("target_scene", EXTERIOR_SCENE_PATH)
		portal.set("target_portal", target_portal)
		portal.set("transition_message", msg)
		portal.set("glow_color", glow_col)
		portal.set("arrive_distance", 3.0)
		_add(portals, portal)


func _build_south_cutaway_colliders() -> void:
	var col_root := StaticBody3D.new()
	col_root.name = "SouthCutawayBoundary"
	_add(_root, col_root)

	var strip_idx := 0
	for j in range(1, FD - 1):
		var i := 1
		while i < FW - 1:
			var k := j * FW + i
			var max_adj_y := _south_rim_adj_y(i, j)
			if _fk[k] != K_WALL or _is_south_cutaway[k] != 1 or max_adj_y < -5.0:
				i += 1
				continue
			var i_start := i
			var y_hi := max_adj_y
			while i + 1 < FW - 1:
				var nk := j * FW + (i + 1)
				var ny := _south_rim_adj_y(i + 1, j)
				if _fk[nk] == K_WALL and _is_south_cutaway[nk] == 1 and ny >= -5.0:
					i += 1
					y_hi = maxf(y_hi, ny)
				else:
					break
			var x0 := _fx(i_start)
			var x1 := _fx(i)
			var run_w := (x1 - x0) + FS
			var cs := CollisionShape3D.new()
			cs.name = "SouthRim_%03d" % strip_idx
			strip_idx += 1
			var box := BoxShape3D.new()
			box.size = Vector3(run_w + 0.55, 8.5, 1.1)
			cs.shape = box
			cs.position = Vector3((x0 + x1) * 0.5, y_hi + 4.25, _fz(j))
			_add(col_root, cs)
			i += 1


func _south_rim_adj_y(i: int, j: int) -> float:
	var best := -999.0
	for dj: int in [-1, 0, 1]:
		var nj: int = j + dj
		if nj < 0 or nj >= FD:
			continue
		for di: int in [-1, 0, 1]:
			if di == 0 and dj == 0:
				continue
			var ni: int = i + di
			if ni < 0 or ni >= FW:
				continue
			var nk: int = nj * FW + ni
			var nkk: int = _fk[nk]
			if nkk == K_GROUND or nkk == K_WATER or nkk == K_LAVA:
				best = maxf(best, _fy[nk])
	return best


func _build_gameplay_and_decor() -> void:
	var gp := _group(_root, "Gameplay")

	# =================================================================
	# HANG 1: HẦM MỎ ĐÁ CỔ (x ~ -160, 6 khoang, Hub & Vòng lặp)
	# =================================================================
	var c1 := _group(gp, "Cave1_Mine1")
	_prop(c1, "Mine1_Timber_Entry", CAVE_TIMBER_FRAME_SCENE, _p(-160.0, -32.0), 0.0)
	_prop(c1, "Mine1_Timber_HubS", CAVE_TIMBER_FRAME_SCENE, _p(-160.0, -42.5), 0.0)
	_prop(c1, "Mine1_Brazier_EntryW", CAVE_BRAZIER_SCENE, _p(-163.2, -30.5), 0.0)
	_prop(c1, "Mine1_Brazier_EntryE", CAVE_BRAZIER_SCENE, _p(-156.8, -30.5), 0.0)
	_prop(c1, "Mine1_Minecart_Entry", CAVE_MINECART_SCENE, _p(-155.5, -36.0), -18.0)
	_prop(c1, "Mine1_Slate_HubNW", SLATE_BOULDER_SCENE, _p(-168.5, -60.5), 30.0, Vector3.ONE * 0.85)
	_chest(c1, "Chest_Mine1Corner", _p(-165.0, -35.5), 20, false, "Rương Góc Hầm Mỏ Cổ", false, [], "", "wood")
	_checkpoint(c1, "CP_Cave1_Hub", _p(-166.5, -54.0))
	_hint_stone(c1, "Hint_Mine1Hub", _p(-156.0, -47.0),
		"Hầm Mỏ Đá Cổ: Tiến sang Đông phóng Xe Goòng mở Bệ Nâng Bánh Răng lên Tầng 3. Nhánh Tây ẩn chứa suối ngầm và Quái Tinh Anh!")

	# Nhánh Đông: Tuần tra -> Arena chính -> Xe Goòng đập Búa + Cổng tắt về Hub
	var m1_patrol := _group(c1, "CorridorPatrol_Mine1")
	_enemy(m1_patrol, E_LIGHT_A, _p(-144.0, -54.0, 0.05), -PI * 0.5, true)
	_enemy(m1_patrol, E_ARMORED, _p(-140.5, -53.0, 0.05), -PI * 0.5, true)

	var m1_main := _arena(c1, "Arena_Mine1_Main", _p(-126.0, -54.0), 9.2, "Bãi Khai Mỏ Đông")
	var w1_m1m := m1_main.get_node("Wave1")
	_enemy(w1_m1m, E_LIGHT_A, Vector3(-2.5, 0.05, -2.0), 0.0, false)
	_enemy(w1_m1m, E_LIGHT_A, Vector3(2.5, 0.05, -2.0), 0.0, false)
	_enemy(w1_m1m, E_BRUISER, Vector3(0.0, 0.05, 2.5), PI, false)
	var w2_m1m := m1_main.get_node("Wave2")
	_enemy(w2_m1m, E_ARMORED, Vector3(-2.5, 0.05, -1.5), 0.0, false)
	_enemy(w2_m1m, E_RANGED_B, Vector3(2.5, 0.05, 2.0), PI, false)
	var m1_main_chest := _chest(c1, "Chest_Mine1MainSilver", _p(-117.5, -54.0), 30, true, "Rương Bãi Khai Mỏ", true, [], "", "silver")
	_set_nodepath_array(m1_main, "reward_gates", [m1_main_chest])

	_prop(c1, "Mine1_Timber_CartEntry", CAVE_TIMBER_FRAME_SCENE, _p(-125.0, -66.0), 0.0)
	var m1_track_boulder := _cracked_boulder(c1, "Mine1_TrackBoulder", _p(-124.0, -76.5), PI * 0.5)
	m1_track_boulder.set("hint_text", "Tảng đá nứt chặn đường ray! Dùng Búa đập vỡ trước khi phóng xe goòng.")
	var m1_cart := _minecart_puzzle(c1, "Mine1_Minecart", Vector3(-118.0, 3.0, -76.5), PI * 0.5, 11.0, [m1_track_boulder])
	_amber(c1, "Amber_Mine1_Cart1", _p(-124.0, -83.0), 10)
	_amber(c1, "Amber_Mine1_Cart2", _p(-127.0, -83.0), 10)

	# Bệ nâng trung tâm Hub -> Tầng Trên (y=3m -> y=9m)
	var m1_lift := _forge_lift(c1, "Mine1_ForgeLift", Vector3(-160.0, 2.70, -66.5), 0.0, 5.88, [m1_cart], false, "Bệ Nâng đang khóa – phóng Xe Goòng ở nhánh Đông để kích hoạt!")
	_prop(c1, "Mine1_Timber_Exit", CAVE_TIMBER_FRAME_SCENE, _p(-160.0, -88.5), 0.0)
	_prop(c1, "Mine1_Brazier_ExitW", CAVE_BRAZIER_SCENE, _p(-163.2, -89.5), 0.0)
	_prop(c1, "Mine1_Brazier_ExitE", CAVE_BRAZIER_SCENE, _p(-156.8, -89.5), 0.0)

	# Nhánh Tây: Suối ngầm + Cầu Bản Lề (chắn vượt lén) -> Phòng Tinh Anh
	_water_hazard(c1, "WaterHazard_Mine1", Vector3(-176.5, -0.15, -54.0), Vector3(5.2, 4.0, 12.0), _p(-171.5, -54.0))
	var ramp_mine1 := _hinged_ramp(c1, "MountainHingedRamp_SE1", Vector3(-176.5, 3.0, -54.0), -PI * 0.5, Vector3.ONE * 1.25, 58.0, 0.0)
	ramp_mine1.set("announce_camera", false)
	ramp_mine1.set("chasm_blocker_width", 18.0)

	var m1_elite := _arena(c1, "Arena_Mine1_Elite", _p(-202.0, -54.0), 8.5, "Phòng Tinh Anh Hầm Mỏ Cổ")
	var w1_m1e := m1_elite.get_node("Wave1")
	_enemy(w1_m1e, E_ELITE_A, Vector3(-1.8, 0.05, 0.0), PI * 0.5, false)
	_enemy(w1_m1e, E_BRUISER, Vector3(1.5, 0.05, -2.2), 0.0, false)
	_enemy(w1_m1e, E_LIGHT_A, Vector3(1.5, 0.05, 2.2), PI, false)
	_prop(c1, "Mine1_EliteDais", CAVE_DAIS_SCENE, _p(-208.5, -54.0), 0.0)
	_prop(c1, "Mine1_EliteBrazier_N", CAVE_BRAZIER_SCENE, _p(-209.0, -58.5), 0.0)
	_prop(c1, "Mine1_EliteBrazier_S", CAVE_BRAZIER_SCENE, _p(-209.0, -49.5), 0.0)
	var m1_gold := _chest(c1, "Chest_Mine1EliteGold", _p(-210.5, -54.0, 0.10), 45, true, "Kho Báu Tinh Anh Mỏ Đá", true, [], "Hạ Quái Tinh Anh để mở kho báu!", "gold")
	_set_nodepath_array(m1_elite, "reward_gates", [m1_gold])

	# =================================================================
	# HANG 2: HANG PHA LÊ & LÕI CỘNG HƯỞNG (x ~ 0, 7 khoang, Ấn Ký #2)
	# =================================================================
	var c2 := _group(gp, "Cave2_CrystalCore")
	_prop(c2, "HangPhaLe_Timber_Entry", CAVE_TIMBER_FRAME_SCENE, _p(0.0, -34.5), 0.0)
	_prop(c2, "HangPhaLe_Walkway_Mid", CAVE_WALKWAY_SCENE, Vector3(0.0, 3.0, -42.8), 0.0, Vector3(1.35, 1.0, 0.78))
	_water_hazard(c2, "WaterHazard_CrystalVestibule", Vector3(-1.5, -0.15, -42.8), Vector3(26.0, 4.0, 2.2), _p(0.0, -38.5))
	_water_hazard(c2, "WaterHazard_CrystalMid", Vector3(-11.5, -0.15, -59.5), Vector3(13.2, 4.0, 30.0), _p(-1.5, -52.0))
	_player_chasm_barrier(c2, "ChasmBarrier_CrystalMid", Vector3(-11.5, 4.0, -59.5), Vector3(4.0, 16.0, 32.0))
	_prop(c2, "HangPhaLe_Minecart", CAVE_MINECART_SCENE, _p(7.5, -36.5), -15.0)
	_prop(c2, "HangPhaLe_Brazier_W", CAVE_BRAZIER_SCENE, _p(-3.2, -33.0), 0.0)
	_prop(c2, "HangPhaLe_Brazier_E", CAVE_BRAZIER_SCENE, _p(3.2, -33.0), 0.0)
	_prop(c2, "HangPhaLe_Crystal_1", CAVE_CRYSTAL_CLUSTER_SCENE, _p(11.5, -48.5), 25.0)
	_prop(c2, "HangPhaLe_Crystal_2", CAVE_CRYSTAL_CLUSTER_SCENE, _p(11.5, -67.5), -35.0)
	_prop(c2, "HangPhaLe_Crystal_3", CAVE_CRYSTAL_CLUSTER_SCENE, _p(0.0, -71.0), 90.0)
	_chest(c2, "Chest_CrystalCorner", _p(9.0, -48.0), 25, false, "Rương Góc Hang Pha Lê", false, [], "", "silver")
	_checkpoint(c2, "CP_Cave2_Hub", _p(-1.5, -47.0))
	_amber(c2, "Amber_CrystalCave_1", _p(-1.5, -65.5), 10)
	_amber(c2, "Amber_CrystalCave_2", _p(10.5, -63.0), 10)

	_hint_stone(c2, "Hint_CrystalCave", _p(3.8, -46.5),
		"Hang Pha Lê: Xoay Trụ #1 hướng Tây qua sông 14m, rồi đi vòng nhánh Tây qua vách đá nứt để xoay Trụ #2 và #3 dẫn tia sáng về Bệ Thu!")

	# Mạch 3 Trụ Pha Lê: P1 (6.5,-51.5) --W--> P2 (-21.5,-51.5) --N--> P3 (-21.5,-68.5) --E--> Receiver (6.5,-68.5)
	var p1 := CRYSTAL_REFLECTOR_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as StaticBody3D
	p1.name = "CrystalReflectorPillar_1"
	p1.position = _p(6.5, -51.5)
	p1.set("is_emitter", true)
	p1.set("beam_angle_deg", 0.0) # hướng Bắc bị mũi đá (z=-57.5) chắn; cần 2 nhát Búa xoay về 90.0 (hướng Tây)
	p1.set("step_angle_deg", 45.0)
	_add(c2, p1)

	var p2 := CRYSTAL_REFLECTOR_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as StaticBody3D
	p2.name = "CrystalReflectorPillar_2"
	p2.position = _p(-21.5, -51.5)
	p2.set("is_emitter", false)
	p2.set("beam_angle_deg", 270.0) # cần 2 nhát Búa xoay về 0.0 (hướng Bắc)
	p2.set("step_angle_deg", 45.0)
	_add(c2, p2)

	var p3 := CRYSTAL_REFLECTOR_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as StaticBody3D
	p3.name = "CrystalReflectorPillar_3"
	p3.position = _p(-21.5, -68.5)
	p3.set("is_emitter", false)
	p3.set("beam_angle_deg", 180.0) # cần 2 nhát Búa xoay về 270.0 (hướng Đông)
	p3.set("step_angle_deg", 45.0)
	_add(c2, p3)

	var crystal_rec := CRYSTAL_RECEIVER_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as StaticBody3D
	crystal_rec.name = "CrystalReceiverPedestal"
	crystal_rec.position = _p(6.5, -68.5)
	_add(c2, crystal_rec)

	var cave_gate := _rune_gate(c2, "CrystalCaveVaultGate", _p(15.8, -65.5), PI * 0.5, [crystal_rec], false)
	cave_gate.scale = Vector3(0.85, 0.90, 0.85)

	# Nhánh Tây: Cổ chai Đá Nứt -> Arena_Crystal_Main -> WestGallery (P2, P3) + Elite + Secret03
	_prop(c2, "HiddenTunnel_Timber_1", CAVE_TIMBER_FRAME_SCENE, _p(-15.5, -37.0), 90.0)
	var tunnel_wall := _cracked_boulder(c2, "HiddenTunnel_CrackedWall", _p(-18.5, -37.0), PI * 0.5)
	tunnel_wall.scale = Vector3(1.08, 1.30, 1.08)
	tunnel_wall.set("hint_text", "Vách đá nứt âm thanh rỗng bên kia – dùng Búa phá mở nhánh Tây Hang Pha Lê!")
	_attach_anti_jump_col(tunnel_wall, "AntiJumpCol", Vector3(3.8, 7.5, 1.5), Vector3(0.0, 4.5, 0.0))

	var cry_main := _arena(c2, "Arena_Crystal_Main", _p(-43.0, -52.0), 9.0, "Sảnh Tây Hang Pha Lê")
	var w1_cm := cry_main.get_node("Wave1")
	_enemy(w1_cm, E_ARMORED, Vector3(-2.5, 0.05, -2.0), 0.0, false)
	_enemy(w1_cm, E_LIGHT_A, Vector3(2.5, 0.05, -2.0), 0.0, false)
	_enemy(w1_cm, E_RANGED_A, Vector3(0.0, 0.05, 2.8), PI, false)
	var w2_cm := cry_main.get_node("Wave2")
	_enemy(w2_cm, E_GOLEM, Vector3(0.0, 0.05, -1.5), 0.0, false)
	_enemy(w2_cm, E_BURROW, Vector3(-2.6, 0.05, 2.0), PI, false)
	var cry_main_chest := _chest(c2, "Chest_CrystalMainSilver", _p(-43.0, -43.5), 30, true, "Rương Sảnh Tây Pha Lê", true, [], "", "silver")
	_set_nodepath_array(cry_main, "reward_gates", [cry_main_chest])

	var cry_patrol := _group(c2, "CorridorPatrol_Crystal")
	_enemy(cry_patrol, E_ARMORED, _p(-32.0, -56.0, 0.05), PI, true)

	var cry_elite := _arena(c2, "Arena_Crystal_Elite", _p(-63.0, -61.0), 8.5, "Phòng Tinh Anh Hang Pha Lê")
	var w1_ce := cry_elite.get_node("Wave1")
	_enemy(w1_ce, E_ELITE_B, Vector3(-1.5, 0.05, 0.0), PI * 0.5, false)
	_enemy(w1_ce, E_GOLEM, Vector3(1.5, 0.05, -2.0), 0.0, false)
	_enemy(w1_ce, E_BURROW, Vector3(1.5, 0.05, 2.0), PI, false)
	_prop(c2, "CrystalElite_Dais", CAVE_DAIS_SCENE, _p(-69.0, -61.0), 0.0)
	_prop(c2, "CrystalElite_Brazier_N", CAVE_BRAZIER_SCENE, _p(-69.5, -65.5), 0.0)
	_prop(c2, "CrystalElite_Brazier_S", CAVE_BRAZIER_SCENE, _p(-69.5, -56.5), 0.0)
	var cry_gold := _chest(c2, "Chest_CrystalCaveGold", _p(-71.0, -61.0, 0.10), 45, true, "Kho Báu Tinh Anh Pha Lê", true, [], "", "gold")
	_set_nodepath_array(cry_elite, "reward_gates", [cry_gold])

	var s3_boulder := _cracked_boulder(c2, "Secret03_CrackedBoulder", _p(-63.0, -72.0), 0.0)
	s3_boulder.scale = Vector3(1.05, 1.25, 1.05)
	_attach_anti_jump_col(s3_boulder, "AntiJumpCol", Vector3(3.8, 7.5, 1.5), Vector3(0.0, 4.5, 0.0))
	_prop(c2, "Secret03_Timber", CAVE_TIMBER_FRAME_SCENE, _p(-63.0, -69.8), 0.0)
	var s3_seal := SWORD_SEAL_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as StaticBody3D
	s3_seal.name = "Secret03_SwordSeal"
	s3_seal.position = _p(-63.0, -78.0)
	_add(c2, s3_seal)
	_prop(c2, "Secret03_Brazier_L", CAVE_BRAZIER_SCENE, _p(-66.5, -83.5), 0.0)
	_prop(c2, "Secret03_Brazier_R", CAVE_BRAZIER_SCENE, _p(-59.5, -83.5), 0.0)
	_prop(c2, "Secret03_Crystal_N", CAVE_CRYSTAL_CLUSTER_SCENE, _p(-63.0, -86.5), 0.0)
	_chest(c2, "Chest_Secret03", _p(-63.0, -84.0), 35, true, "Kho Báu Hốc Pha Lê", true, [s3_seal], "Dùng Kiếm chém đứt trụ bùa để mở khóa!", "silver")
	_seed(c2, "Seed_Secret03", _p(-65.0, -84.0))

	# Nhánh Đông -> Bệ Nâng Bánh Răng -> Phòng Lõi Cộng Hưởng (y=11m, Ấn Ký #2)
	var c2_lift := _forge_lift(c2, "Crystal_ForgeLift", Vector3(24.5, 2.70, -66.5), 0.0, 7.88, [crystal_rec], false, "Bệ Nâng Pha Lê đang khóa – giải câu đố 3 trụ pha lê trước!")
	c2_lift.set("announce_camera", false)
	_prop(c2, "ResonanceCore_Dais", CAVE_DAIS_SCENE, Vector3(35.0, 11.0, -78.0), 0.0, Vector3(1.5, 1.0, 1.5))
	_prop(c2, "ResonanceCore_Brazier_NW", CAVE_BRAZIER_SCENE, _p(29.0, -84.5), 0.0)
	_prop(c2, "ResonanceCore_Brazier_NE", CAVE_BRAZIER_SCENE, _p(43.0, -84.0), 0.0)
	_prop(c2, "ResonanceCore_Brazier_SW", CAVE_BRAZIER_SCENE, _p(30.5, -70.5), 0.0)
	_prop(c2, "ResonanceCore_Brazier_SE", CAVE_BRAZIER_SCENE, _p(40.5, -71.5), 0.0)
	_prop(c2, "ResonanceCore_Crystal_N", CAVE_CRYSTAL_CLUSTER_SCENE, _p(36.0, -86.0), 15.0)
	_prop(c2, "ResonanceCore_Crystal_S", CAVE_CRYSTAL_CLUSTER_SCENE, _p(43.5, -73.5), -155.0)
	var res_guards := _group(c2, "ResonanceCore_Guards")
	_enemy(res_guards, E_ARMORED, _p(32.0, -75.0, 0.05), -PI * 0.25, true)
	_enemy(res_guards, E_RANGED_A, _p(39.0, -81.0, 0.05), -PI * 0.75, true)

	_hint_stone(c2, "Hint_CoreResonance", _p(27.0, -73.0),
		"Lõi Cộng Hưởng (Ấn Ký #2): Đứng thẳng hàng hướng Đông và dùng Skill [E] Búa kích hoạt cả 3 Cọc Cộng Hưởng!")
	var core_s1 := _resonance_stake(c2, "CoreResStake_1", _p(30.5, -78.0, 0.10), 8.0)
	var core_s2 := _resonance_stake(c2, "CoreResStake_2", _p(35.0, -78.0, 0.10), 8.0)
	var core_s3 := _resonance_stake(c2, "CoreResStake_3", _p(39.5, -78.0, 0.10), 8.0)
	_link_stake_partners([core_s1, core_s2, core_s3])

	var core_exit_gate := _rune_gate(c2, "CoreExitRuneGate", _p(48.5, -78.0), PI * 0.5, [core_s1, core_s2, core_s3], true)
	core_exit_gate.scale = Vector3(0.85, 0.90, 0.85)
	_chest(c2, "Chest_ResonanceCore", _p(40.5, -83.5), 40, true, "Kho Báu Lõi Núi", true, [core_s1, core_s2, core_s3], "Kích hoạt đồng loạt 3 Cọc Cộng Hưởng bằng Skill [E] Búa!", "gold")

	# =================================================================
	# HANG 3: HẦM MỎ DUNG NHAM LÕI ĐỈNH (x ~ +155, 6 khoang, Ấn Ký #3)
	# =================================================================
	var c3 := _group(gp, "Cave3_MagmaMine")
	_prop(c3, "MagmaCave_Brazier_W", CAVE_BRAZIER_SCENE, _p(152.6, -31.5), 0.0)
	_prop(c3, "MagmaCave_Brazier_E", CAVE_BRAZIER_SCENE, _p(157.4, -31.5), 0.0)
	_prop(c3, "MagmaCave_Timber_1", CAVE_TIMBER_FRAME_SCENE, _p(155.0, -35.5), 0.0)
	var magma_boulder := _cracked_boulder(c3, "MagmaCave_CrackedBoulder", _p(155.0, -39.5), 0.0)
	magma_boulder.scale = Vector3(1.05, 1.25, 1.05)
	_attach_anti_jump_col(magma_boulder, "AntiJumpCol", Vector3(3.8, 7.5, 1.5), Vector3(0.0, 4.5, 0.0))

	# Parkour Đá Bazan vượt KheDungNham_Hang3 (z = -44.5 .. -56.5)
	_stepping_stone(c3, "MagmaCave_StepStone_1", Vector3(155.0, 2.60, -48.5), 0.3)
	_stepping_stone(c3, "MagmaCave_StepStone_2", Vector3(155.0, 2.60, -52.5), -0.4)
	_lava_hazard(c3, "LavaHazardZone_CaveMagma", Vector3(155.0, 1.35, -50.5), Vector3(22.0, 1.7, 9.2), _p(155.0, -43.5))

	# Central Hub (y=3m) + Checkpoint (tránh chắn lối Tây và đường ngắm Bia Súng)
	_prop(c3, "MagmaCave_Basalt_W", CAVE_BASALT_CLUSTER_SCENE, _p(149.0, -59.5), 20.0)
	_prop(c3, "MagmaCave_Basalt_E", CAVE_BASALT_CLUSTER_SCENE, _p(163.0, -61.5), -20.0)
	_prop(c3, "MagmaCave_Minecart", CAVE_MINECART_SCENE, _p(160.5, -70.0), -15.0)
	_chest(c3, "Chest_MagmaCorner", _p(162.5, -71.5), 25, false, "Rương Góc Mỏ Dung Nham", false, [], "", "wood")
	_checkpoint(c3, "CP_Cave3_Hub", _p(149.5, -66.5))
	_amber(c3, "Amber_MagmaCave_1", _p(161.5, -60.5), 10)
	_amber(c3, "Amber_MagmaCave_2", _p(159.0, -72.0), 10)
	_hint_stone(c3, "Hint_MagmaHub", _p(159.5, -63.0),
		"Mỏ Dung Nham Lõi Đỉnh: Tiến sang Đông hạ cầu bản lề sang bờ Tây phá đá nứt chặn ray, rồi phóng Xe Goòng mở Bệ Nâng lên Lõi Đỉnh (Ấn Ký #3). Bắn hạ Bia Súng qua khe dung nham phía Bắc-Tây để mở phòng Tinh Anh!")

	# Nhánh Đông (Bắt buộc): Arena_Magma_Main + Cầu Bản Lề vượt dung nham (z=-84.5) + Đá Nứt chặn ray + Xe Goòng (z=-92.5)
	var m3_main := _arena(c3, "Arena_Magma_Main", _p(190.0, -66.0), 9.2, "Lò Đúc Nham Thạch Đông")
	var w1_m3m := m3_main.get_node("Wave1")
	_enemy(w1_m3m, E_ARMORED, Vector3(-2.5, 0.05, -2.0), 0.0, false)
	_enemy(w1_m3m, E_RANGED_A, Vector3(2.5, 0.05, -2.0), 0.0, false)
	_enemy(w1_m3m, E_BURROW, Vector3(0.0, 0.05, 2.5), PI, false)
	var w2_m3m := m3_main.get_node("Wave2")
	_enemy(w2_m3m, E_GOLEM, Vector3(0.0, 0.05, -1.8), 0.0, false)
	_enemy(w2_m3m, E_RANGED_B, Vector3(-2.8, 0.05, 2.0), PI, false)
	var m3_main_chest := _chest(c3, "Chest_MagmaMainSilver", _p(198.0, -66.0), 35, true, "Rương Lò Nham Thạch", true, [], "", "silver")
	_set_nodepath_array(m3_main, "reward_gates", [m3_main_chest])

	_prop(c3, "MagmaCave_Timber_Cart", CAVE_TIMBER_FRAME_SCENE, _p(195.5, -78.0), 0.0)
	_lava_hazard(c3, "LavaHazardZone_CaveMagmaRay", Vector3(189.5, 1.35, -90.0), Vector3(3.4, 1.7, 24.0), _p(194.5, -84.5))
	var m3_rail_ramp := _hinged_ramp(c3, "Magma_RailRamp", Vector3(189.5, 3.0, -84.5), -PI * 0.5, Vector3.ONE * 1.12, 58.0, 0.0)
	m3_rail_ramp.set("announce_camera", false)
	m3_rail_ramp.set("chasm_blocker_width", 32.0)
	var m3_track_boulder := _cracked_boulder(c3, "Magma_TrackBoulder", _p(185.5, -92.5), PI * 0.5)
	m3_track_boulder.set("hint_text", "Tảng đá nứt ở bờ Tây chặn đường ray – hạ Cầu Bản Lề vượt dung nham sang phá đá trước!")
	var m3_cart := _minecart_puzzle(c3, "Magma_Minecart", Vector3(197.0, 3.0, -92.5), PI * 0.5, 13.0, [m3_track_boulder])
	m3_cart.set("blocked_hint", "Tảng đá nứt ở bờ Tây đang chặn ray – hãy hạ Cầu Bản Lề sang phá đá trước!")

	# Nhánh Tây (Phụ): Khe dung nham 3m + Bia Súng -> MagmaCave_InnerGate -> Arena_Magma_Elite
	_lava_hazard(c3, "LavaHazardZone_GunSlot", Vector3(144.5, 1.35, -71.5), Vector3(8.5, 1.7, 2.8), _p(144.5, -66.5))
	_player_chasm_barrier(c3, "ChasmBarrier_GunSlot", Vector3(144.5, 4.0, -71.5), Vector3(9.0, 16.0, 2.4))
	var mm_target := _weapon_switch(c3, "MagmaCave_GunTarget", _p(144.5, -74.8), 2, &"Gun", 0.0)
	mm_target.rotation.y = 0.0
	var mm_gate := _rune_gate(c3, "MagmaCave_InnerGate", _p(135.5, -66.0), PI * 0.5, [mm_target], true)
	mm_gate.scale = Vector3(0.85, 0.90, 0.85)
	_prop(c3, "MagmaCave_Timber_West", CAVE_TIMBER_FRAME_SCENE, _p(139.0, -66.0), 90.0)
	_prop(c3, "MagmaCave_DeepDais", CAVE_DAIS_SCENE, _p(114.0, -66.0), 0.0)
	_prop(c3, "MagmaCave_DeepBrazier_N", CAVE_BRAZIER_SCENE, _p(113.0, -70.5), 0.0)
	_prop(c3, "MagmaCave_DeepBrazier_S", CAVE_BRAZIER_SCENE, _p(113.0, -61.5), 0.0)
	var magma_elite := _arena(c3, "Arena_Magma_Elite", _p(119.0, -66.0), 8.5, "Phòng Tinh Anh Mỏ Dung Nham")
	var w1_mme := magma_elite.get_node("Wave1")
	_enemy(w1_mme, E_ELITE_A, Vector3(-1.5, 0.05, 0.0), PI * 0.5, false)
	_enemy(w1_mme, E_GOLEM, Vector3(1.5, 0.05, -2.0), 0.0, false)
	_enemy(w1_mme, E_RANGED_B, Vector3(1.5, 0.05, 2.0), PI, false)
	var mm_gold := _chest(c3, "Chest_MagmaEliteGold", _p(112.0, -66.0, 0.10), 45, true, "Kho Báu Tinh Anh Dung Nham", true, [], "", "gold")
	_set_nodepath_array(magma_elite, "reward_gates", [mm_gold])

	# Bệ Nâng lên Lõi Đỉnh (y=3m -> y=9m) + 3 Cọc Ấn Ký #3
	var m3_lift := _forge_lift(c3, "Magma_ForgeLift", Vector3(155.0, 2.70, -82.5), 0.0, 5.88, [m3_cart], false, "Bệ Nâng Lõi Đỉnh đang khóa – phóng Xe Goòng ở nhánh Đông để kích hoạt!")
	_prop(c3, "MagmaCore_Dais", CAVE_DAIS_SCENE, Vector3(155.0, 9.0, -96.0), 0.0, Vector3(1.35, 1.0, 1.35))
	_prop(c3, "MagmaCore_Brazier_NW", CAVE_BRAZIER_SCENE, _p(149.0, -102.0), 0.0)
	_prop(c3, "MagmaCore_Brazier_SW", CAVE_BRAZIER_SCENE, _p(149.0, -90.0), 0.0)
	_hint_stone(c3, "Hint_MagmaCore", _p(149.0, -95.5),
		"Lõi Nhiệt Đỉnh Núi (Ấn Ký #3): Đứng giữa 3 cọc và giữ chuột [Tụ Lực Búa] đập sóng xung kích mở Cổng Lên Đỉnh!")
	var mc_s1 := _resonance_stake(c3, "MagmaCoreStake_1", _p(155.0, -98.2, 0.10), 8.0)
	var mc_s2 := _resonance_stake(c3, "MagmaCoreStake_2", _p(153.1, -94.9, 0.10), 8.0)
	var mc_s3 := _resonance_stake(c3, "MagmaCoreStake_3", _p(156.9, -94.9, 0.10), 8.0)
	_link_stake_partners([mc_s1, mc_s2, mc_s3])

	var magma_exit_gate := _rune_gate(c3, "MagmaExitRuneGate", _p(168.0, -96.0), PI * 0.5, [mc_s1, mc_s2, mc_s3], true)
	magma_exit_gate.scale = Vector3(0.85, 0.90, 0.85)
	_chest(c3, "Chest_MagmaCore", _p(155.0, -103.5), 40, true, "Kho Báu Lõi Dung Nham", true, [mc_s1, mc_s2, mc_s3], "Tụ lực Búa kích hoạt 3 Cọc Cộng Hưởng Lõi Nhiệt!", "gold")

	# =================================================================
	# HANG 4: HẦM THỢ RÈN SECRET 01 (-165, +72) (+20% & tuần tra bảo vệ)
	# =================================================================
	var c4 := _group(gp, "Cave4_Secret01")
	var s1_wind := _weapon_switch(c4, "Secret01_FanWindmill", _p(-170.5, 81.2), 0, &"Fan", 0.0)
	var s1_gate := _rune_gate(c4, "Secret01_Gate", _p(-165.0, 74.5), 0.0, [s1_wind], true)
	s1_gate.scale = Vector3(0.85, 0.90, 0.85)
	_prop(c4, "Secret01_Walkway", CAVE_WALKWAY_SCENE, Vector3(-165.0, 3.0, 68.5), 0.0, Vector3(1.0, 1.0, 0.78))
	_water_hazard(c4, "WaterHazard_Secret01", Vector3(-165.0, -0.15, 68.5), Vector3(23.0, 4.0, 2.0), _p(-165.0, 72.0))
	_prop(c4, "Secret01_Timber_1", CAVE_TIMBER_FRAME_SCENE, _p(-165.0, 79.0), 0.0)
	_prop(c4, "Secret01_Minecart", CAVE_MINECART_SCENE, _p(-159.0, 81.2), -35.0)
	var s1_guards := _group(c4, "Patrol_Secret01")
	_enemy(s1_guards, E_ARMORED, _p(-168.0, 61.5, 0.05), 0.0, true)
	_enemy(s1_guards, E_LIGHT_A, _p(-162.0, 61.5, 0.05), 0.0, true)
	_prop(c4, "Secret01_Dais", CAVE_DAIS_SCENE, _p(-165.0, 56.5), 0.0)
	_prop(c4, "Secret01_Brazier_L", CAVE_BRAZIER_SCENE, _p(-169.0, 56.0), 0.0)
	_prop(c4, "Secret01_Brazier_R", CAVE_BRAZIER_SCENE, _p(-161.0, 56.0), 0.0)
	_chest(c4, "Chest_Secret01", _p(-165.0, 56.0, 0.10), 45, true, "Kho Báu Hầm Thợ Rèn", false, [], "", "gold")
	_seed(c4, "Seed_Secret01", _p(-162.5, 56.0, 0.10))

	# =================================================================
	# HANG 5: HANG NHỎ THÁC NƯỚC (-55, +72, +25% & Arena canh rương)
	# =================================================================
	var c5 := _group(gp, "Cave5_PocketWaterfall")
	_water_hazard(c5, "WaterHazard_PocketWF", Vector3(-64.2, -0.15, 70.0), Vector3(5.0, 4.0, 14.5), _p(-57.0, 70.0))
	_prop(c5, "PocketWF_Timber", CAVE_TIMBER_FRAME_SCENE, _p(-55.0, 79.0), 0.0)
	_prop(c5, "PocketWF_Crystal_1", CAVE_CRYSTAL_CLUSTER_SCENE, _p(-46.5, 65.5), 35.0)
	_prop(c5, "PocketWF_Crystal_2", CAVE_CRYSTAL_CLUSTER_SCENE, _p(-58.5, 62.5), -25.0)
	_prop(c5, "PocketWF_Brazier_W", CAVE_BRAZIER_SCENE, _p(-59.8, 74.0), 0.0)
	_prop(c5, "PocketWF_Brazier_E", CAVE_BRAZIER_SCENE, _p(-49.8, 74.0), 0.0)
	_prop(c5, "PocketWF_Slate", SLATE_BOULDER_SCENE, _p(-45.5, 72.0), 15.0, Vector3.ONE * 0.85)
	var wf_arena := _arena(c5, "Arena_PocketWaterfall", _p(-52.5, 70.5), 8.2, "Ổ Quái Hang Thác Nước")
	var w1_wf := wf_arena.get_node("Wave1")
	_enemy(w1_wf, E_LIGHT_A, Vector3(-2.4, 0.05, -2.0), 0.0, false)
	_enemy(w1_wf, E_LIGHT_A, Vector3(2.4, 0.05, -2.0), 0.0, false)
	_enemy(w1_wf, E_BRUISER, Vector3(-2.0, 0.05, 2.0), PI, false)
	_enemy(w1_wf, E_RANGED_A, Vector3(2.2, 0.05, 2.2), PI, false)
	var wf_chest := _chest(c5, "Chest_PocketWaterfall", _p(-52.5, 62.5), 35, true, "Rương Hang Thác Nước", true, [], "", "silver")
	_set_nodepath_array(wf_arena, "reward_gates", [wf_chest])
	_amber(c5, "Amber_PocketWF_1", _p(-57.0, 72.0), 10)
	_amber(c5, "Amber_PocketWF_2", _p(-48.0, 72.0), 10)

	# =================================================================
	# HANG 6: HANG NHỎ VÁCH GIỮA (+55, +72, +25% & Arena canh rương)
	# =================================================================
	var c6 := _group(gp, "Cave6_PocketMidCliff")
	_prop(c6, "PocketMC_Timber", CAVE_TIMBER_FRAME_SCENE, _p(55.0, 79.0), 0.0)
	_prop(c6, "PocketMC_Minecart", CAVE_MINECART_SCENE, _p(62.5, 72.0), 40.0)
	_prop(c6, "PocketMC_Crystal_1", CAVE_CRYSTAL_CLUSTER_SCENE, _p(46.5, 64.5), -30.0)
	_prop(c6, "PocketMC_Crystal_2", CAVE_CRYSTAL_CLUSTER_SCENE, _p(63.0, 64.0), 40.0)
	_prop(c6, "PocketMC_Brazier_W", CAVE_BRAZIER_SCENE, _p(49.5, 74.0), 0.0)
	_prop(c6, "PocketMC_Brazier_E", CAVE_BRAZIER_SCENE, _p(60.5, 74.0), 0.0)
	var mc_arena := _arena(c6, "Arena_PocketMidCliff", _p(55.0, 70.5), 8.2, "Ổ Quái Hang Vách Giữa")
	var w1_mc := mc_arena.get_node("Wave1")
	_enemy(w1_mc, E_ARMORED, Vector3(-2.4, 0.05, -2.0), 0.0, false)
	_enemy(w1_mc, E_BURROW, Vector3(2.4, 0.05, -2.0), 0.0, false)
	var w2_mc := mc_arena.get_node("Wave2")
	_enemy(w2_mc, E_RANGED_A, Vector3(-2.2, 0.05, 2.0), PI, false)
	_enemy(w2_mc, E_RANGED_B, Vector3(2.2, 0.05, 2.0), PI, false)
	var mc_chest := _chest(c6, "Chest_PocketMidCliff", _p(55.0, 62.5), 35, true, "Rương Hang Vách Giữa", true, [], "", "silver")
	_set_nodepath_array(mc_arena, "reward_gates", [mc_chest])
	_amber(c6, "Amber_PocketMC_1", _p(49.5, 72.0), 10)
	_amber(c6, "Amber_PocketMC_2", _p(60.5, 72.0), 10)

	# =================================================================
	# HANG 7: HANG NHỎ SƯỜN NÚI LỬA (+165, +72, +25% & Arena canh rương)
	# =================================================================
	var c7 := _group(gp, "Cave7_PocketVolcano")
	_prop(c7, "PocketVL_Timber", CAVE_TIMBER_FRAME_SCENE, _p(165.0, 79.0), 0.0)
	_prop(c7, "PocketVL_Basalt_W", CAVE_BASALT_CLUSTER_SCENE, _p(158.0, 66.0), 15.0)
	_prop(c7, "PocketVL_Basalt_E", CAVE_BASALT_CLUSTER_SCENE, _p(173.5, 65.0), -25.0)
	_prop(c7, "PocketVL_Brazier_W", CAVE_BRAZIER_SCENE, _p(159.5, 74.0), 0.0)
	_prop(c7, "PocketVL_Brazier_E", CAVE_BRAZIER_SCENE, _p(170.5, 74.0), 0.0)
	var vl_arena := _arena(c7, "Arena_PocketVolcano", _p(165.0, 70.5), 8.2, "Ổ Quái Hang Sườn Núi Lửa")
	var w1_vl := vl_arena.get_node("Wave1")
	_enemy(w1_vl, E_BURROW, Vector3(-2.5, 0.05, -2.0), 0.0, false)
	_enemy(w1_vl, E_RANGED_A, Vector3(2.5, 0.05, -2.0), 0.0, false)
	var w2_vl := vl_arena.get_node("Wave2")
	_enemy(w2_vl, E_GOLEM, Vector3(0.0, 0.05, -1.5), 0.0, false)
	_enemy(w2_vl, E_ARMORED, Vector3(0.0, 0.05, 2.5), PI, false)
	var vl_chest := _chest(c7, "Chest_PocketVolcano", _p(165.0, 62.5), 40, true, "Rương Hang Núi Lửa", true, [], "", "gold")
	_set_nodepath_array(vl_arena, "reward_gates", [vl_chest])
	_amber(c7, "Amber_PocketVL_1", _p(159.5, 72.0), 10)
	_amber(c7, "Amber_PocketVL_2", _p(170.5, 72.0), 10)

	_set_owner_recursive(gp, _root)


func _build_lighting() -> void:
	var lg := _group(_root, "CaveLights")
	var lights := [
		["L_Mine1_Entry", Vector3(-160.0, 8.0, -35.0), Color(1.0, 0.78, 0.48), 2.4, 24.0],
		["L_Mine1_Hub", Vector3(-160.0, 9.5, -54.0), Color(0.98, 0.78, 0.52), 2.8, 30.0],
		["L_Mine1_East", Vector3(-125.0, 9.5, -60.0), Color(1.0, 0.72, 0.40), 2.6, 28.0],
		["L_Mine1_Elite", Vector3(-202.0, 10.5, -54.0), Color(1.0, 0.68, 0.35), 2.6, 26.0],
		["L_Mine1_Exit", Vector3(-160.0, 15.0, -82.0), Color(1.0, 0.80, 0.52), 2.4, 24.0],
		["L_C2_Hub", Vector3(2.0, 9.5, -58.5), Color(0.45, 0.90, 1.0), 2.8, 30.0],
		["L_C2_West", Vector3(-43.0, 9.5, -52.0), Color(0.48, 0.88, 1.0), 2.6, 28.0],
		["L_C2_Elite", Vector3(-63.0, 9.5, -61.0), Color(0.55, 0.85, 1.0), 2.5, 26.0],
		["L_C2_Secret03", Vector3(-63.0, 8.5, -81.0), Color(0.52, 0.92, 1.0), 2.2, 22.0],
		["L_C2_ResCore", Vector3(36.0, 17.0, -78.0), Color(0.48, 0.94, 1.0), 2.8, 28.0],
		["L_M3_Entry", Vector3(155.0, 8.5, -45.0), Color(1.0, 0.52, 0.22), 2.8, 26.0],
		["L_M3_Hub", Vector3(155.0, 9.5, -66.0), Color(1.0, 0.55, 0.24), 2.8, 28.0],
		["L_M3_East", Vector3(190.0, 9.5, -74.0), Color(1.0, 0.50, 0.20), 2.6, 28.0],
		["L_M3_Elite", Vector3(119.0, 9.5, -66.0), Color(1.0, 0.45, 0.18), 2.6, 26.0],
		["L_M3_Summit", Vector3(155.0, 15.0, -96.0), Color(1.0, 0.60, 0.28), 2.6, 26.0],
		["L_S01", Vector3(-165.0, 8.5, 68.0), Color(1.0, 0.76, 0.42), 2.5, 26.0],
		["L_WF", Vector3(-55.0, 8.5, 70.0), Color(0.50, 0.92, 1.0), 2.5, 24.0],
		["L_MC", Vector3(55.0, 8.5, 70.0), Color(0.58, 0.86, 1.0), 2.5, 24.0],
		["L_VL", Vector3(165.0, 8.5, 70.0), Color(1.0, 0.50, 0.22), 2.6, 24.0],
	]
	for ld: Array in lights:
		var ol := OmniLight3D.new()
		ol.name = String(ld[0])
		ol.position = ld[1]
		ol.light_color = ld[2]
		ol.light_energy = float(ld[3])
		ol.omni_range = float(ld[4])
		ol.shadow_enabled = false
		_add(lg, ol)


func _build_kill_zone() -> void:
	var kz: Area3D = S_KILL.new()
	kz.name = "KillZone"
	kz.position = Vector3(0.0, -12.0, 0.0)
	_add(_root, kz)
	var cs := CollisionShape3D.new()
	cs.name = "CollisionShape3D"
	var box := BoxShape3D.new()
	box.size = Vector3(520.0, 4.0, 360.0)
	cs.shape = box
	_add(kz, cs)


func _build_player_and_hud() -> void:
	var spawn := Marker3D.new()
	spawn.name = "SpawnPoint"
	spawn.position = _p(-160.0, -30.5, 0.3)
	_add(_root, spawn)

	var hud := CanvasLayer.new()
	hud.name = "HUD"
	hud.set_script(S_HUD)
	_add(_root, hud)

	var player: Node3D = S_PLAYER.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	player.name = "Player"
	player.position = spawn.position
	player.set("max_health", 100)
	_add(_root, player)

	_root.set("player", player)
	_root.set("spawn_point", spawn)


# =====================================================================
# Terrain & Geometry Helpers
# =====================================================================

func _p(x: float, z: float, dy: float = 0.0) -> Vector3:
	return Vector3(x, _terrain_h(x, z) + dy, z)


func _terrain_h(x: float, z: float) -> float:
	if _tdata != null:
		return _tdata.height_at(x, z)
	return 3.0


func _fx(i: int) -> float:
	return OX + i * FS


func _fz(j: int) -> float:
	return OZ + j * FS


func _y(h: int) -> float:
	return 2.0 * float(h) + 1.0


func _cave_poly(cx: float, cz: float, rx: float, rz: float, seed_val: int, jag: float = 0.14) -> PackedVector2Array:
	var r := RandomNumberGenerator.new()
	r.seed = seed_val * 7919 + 3
	var ph := [r.randf() * TAU, r.randf() * TAU, r.randf() * TAU, r.randf() * TAU]
	var out := PackedVector2Array()
	var n := 56
	for i in n:
		var a := TAU * i / n
		var k := 1.0 + jag * (
			sin(3.0 * a + ph[0]) * 0.45
			+ cos(5.0 * a + ph[1]) * 0.30
			+ sin(7.0 * a + ph[2]) * 0.18
			+ cos(11.0 * a + ph[3]) * 0.12
		)
		out.append(Vector2(cx + cos(a) * rx * k, cz + sin(a) * rz * k))
	return out


func _stamp_poly(poly: PackedVector2Array, kind: int, h: int, paved: bool) -> void:
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for v in poly:
		lo = lo.min(v)
		hi = hi.max(v)
	var i0 := maxi(0, floori((lo.x - OX) / FS))
	var i1 := mini(FW - 1, ceili((hi.x - OX) / FS))
	var j0 := maxi(0, floori((lo.y - OZ) / FS))
	var j1 := mini(FD - 1, ceili((hi.y - OZ) / FS))
	for j in range(j0, j1 + 1):
		for i in range(i0, i1 + 1):
			if Geometry2D.is_point_in_polygon(Vector2(_fx(i), _fz(j)), poly):
				var k := j * FW + i
				_fk[k] = kind
				_fl[k] = h
				_has_target_y[k] = 0
				if paved:
					_fpaving[k] = maxf(_fpaving[k], 0.85)


func _set_poly_flat_y(poly: PackedVector2Array, y_val: float, h_hint: int) -> void:
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for v in poly:
		lo = lo.min(v)
		hi = hi.max(v)
	var i0 := maxi(0, floori((lo.x - OX) / FS))
	var i1 := mini(FW - 1, ceili((hi.x - OX) / FS))
	var j0 := maxi(0, floori((lo.y - OZ) / FS))
	var j1 := mini(FD - 1, ceili((hi.y - OZ) / FS))
	for j in range(j0, j1 + 1):
		for i in range(i0, i1 + 1):
			if Geometry2D.is_point_in_polygon(Vector2(_fx(i), _fz(j)), poly):
				var k := j * FW + i
				_fk[k] = K_GROUND
				_fl[k] = h_hint
				_target_y[k] = y_val
				_has_target_y[k] = 1
				_fpaving[k] = maxf(_fpaving[k], 0.90)


func _fill_ground_rect(x0: float, z0: float, x1: float, z1: float, h: int, paved: bool) -> void:
	var i0 := maxi(0, floori((x0 - OX) / FS))
	var i1 := mini(FW - 1, ceili((x1 - OX) / FS))
	var j0 := maxi(0, floori((z0 - OZ) / FS))
	var j1 := mini(FD - 1, ceili((z1 - OZ) / FS))
	for j in range(j0, j1 + 1):
		for i in range(i0, i1 + 1):
			var k := j * FW + i
			_fk[k] = K_GROUND
			_fl[k] = h
			_has_target_y[k] = 0
			if paved:
				_fpaving[k] = maxf(_fpaving[k], 0.90)


func _fill_void_rect(x0: float, z0: float, x1: float, z1: float) -> void:
	var i0 := maxi(0, floori((x0 - OX) / FS))
	var i1 := mini(FW - 1, ceili((x1 - OX) / FS))
	var j0 := maxi(0, floori((z0 - OZ) / FS))
	var j1 := mini(FD - 1, ceili((z1 - OZ) / FS))
	for j in range(j0, j1 + 1):
		for i in range(i0, i1 + 1):
			var k := j * FW + i
			_fk[k] = K_VOID
			_has_target_y[k] = 0


func _pinch_chokepoint_ew(x0: float, x1: float, cz: float, half_w: float, flank_depth: float, h: int) -> void:
	var i0 := maxi(0, floori((x0 - OX) / FS))
	var i1 := mini(FW - 1, ceili((x1 - OX) / FS))
	var j0 := maxi(0, floori((cz - half_w - flank_depth - OZ) / FS))
	var j1 := mini(FD - 1, ceili((cz + half_w + flank_depth - OZ) / FS))
	for j in range(j0, j1 + 1):
		var pz := _fz(j)
		var dz := absf(pz - cz)
		for i in range(i0, i1 + 1):
			var k := j * FW + i
			if dz <= half_w:
				_fk[k] = K_GROUND
				_fl[k] = h
				_has_target_y[k] = 0
				_fpaving[k] = maxf(_fpaving[k], 0.95)
			elif dz <= half_w + flank_depth:
				_fk[k] = K_VOID
				_has_target_y[k] = 0


func _pinch_chokepoint_ns(cx: float, z0: float, z1: float, half_w: float, flank_depth: float, h: int) -> void:
	var i0 := maxi(0, floori((cx - half_w - flank_depth - OX) / FS))
	var i1 := mini(FW - 1, ceili((cx + half_w + flank_depth - OX) / FS))
	var j0 := maxi(0, floori((z0 - OZ) / FS))
	var j1 := mini(FD - 1, ceili((z1 - OZ) / FS))
	for j in range(j0, j1 + 1):
		for i in range(i0, i1 + 1):
			var dx := absf(_fx(i) - cx)
			var k := j * FW + i
			if dx <= half_w:
				_fk[k] = K_GROUND
				_fl[k] = h
				_has_target_y[k] = 0
				_fpaving[k] = maxf(_fpaving[k], 0.95)
			elif dx <= half_w + flank_depth:
				_fk[k] = K_VOID
				_has_target_y[k] = 0


func _carve_trench_wall_to_wall(x0: float, z0: float, x1: float, z1: float, kind: int, h_bed: int, h_bank: int, custom_bed_y: float = -999.0) -> void:
	var i0 := maxi(0, floori((x0 - OX) / FS))
	var i1 := mini(FW - 1, ceili((x1 - OX) / FS))
	var j0 := maxi(0, floori((z0 - OZ) / FS))
	var j1 := mini(FD - 1, ceili((z1 - OZ) / FS))
	for j in range(j0, j1 + 1):
		for i in range(i0, i1 + 1):
			var k := j * FW + i
			if _fk[k] == K_VOID:
				continue
			_fk[k] = kind
			_fl[k] = h_bed
			_fb[k] = h_bank
			if custom_bed_y > -500.0:
				_target_y[k] = custom_bed_y
				_has_target_y[k] = 1
			else:
				_has_target_y[k] = 0
			if kind == K_LAVA:
				_fbasalt[k] = maxf(_fbasalt[k], 0.88)


func _attach_anti_jump_col(parent: Node3D, col_name: String, world_size: Vector3, world_offset: Vector3, override_scale: Vector3 = Vector3.ZERO) -> void:
	var sc := override_scale if override_scale != Vector3.ZERO else parent.scale
	sc = Vector3(maxf(0.01, sc.x), maxf(0.01, sc.y), maxf(0.01, sc.z))
	var cs := CollisionShape3D.new()
	cs.name = col_name
	var box := BoxShape3D.new()
	box.size = Vector3(world_size.x / sc.x, world_size.y / sc.y, world_size.z / sc.z)
	cs.shape = box
	cs.position = Vector3(world_offset.x / sc.x, world_offset.y / sc.y, world_offset.z / sc.z)
	_add(parent, cs)


func _apply_slope(_slope_name: String, width: float, pts: Array) -> void:
	var r := width * 0.5
	for s in pts.size() - 1:
		var a3: Vector3 = pts[s]
		var b3: Vector3 = pts[s + 1]
		var a2 := Vector2(a3.x, a3.z)
		var b2 := Vector2(b3.x, b3.z)
		var ab := b2 - a2
		var ab_len2 := maxf(0.0001, ab.length_squared())
		var lo := a2.min(b2) - Vector2(r + 1.0, r + 1.0)
		var hi := a2.max(b2) + Vector2(r + 1.0, r + 1.0)
		var i0 := maxi(0, floori((lo.x - OX) / FS))
		var i1 := mini(FW - 1, ceili((hi.x - OX) / FS))
		var j0 := maxi(0, floori((lo.y - OZ) / FS))
		var j1 := mini(FD - 1, ceili((hi.y - OZ) / FS))
		for j in range(j0, j1 + 1):
			for i in range(i0, i1 + 1):
				var m := Vector2(_fx(i), _fz(j))
				var seg_t := clampf((m - a2).dot(ab) / ab_len2, 0.0, 1.0)
				if m.distance_to(a2 + ab * seg_t) <= r:
					var k := j * FW + i
					var y_val := lerpf(a3.y, b3.y, seg_t)
					_fk[k] = K_GROUND
					_target_y[k] = y_val
					_has_target_y[k] = 1
					_fl[k] = roundi((y_val - 1.0) * 0.5)
					_fpaving[k] = 1.0


func _build_splat_bytes() -> PackedByteArray:
	var n := FW * FD
	var out := PackedByteArray()
	out.resize(n * 3)
	for k in n:
		out[k * 3 + 0] = clampi(roundi(clampf(_fdirt[k], 0.0, 1.0) * 255.0), 0, 255)
		out[k * 3 + 1] = clampi(roundi(clampf(_fpaving[k], 0.0, 1.0) * 255.0), 0, 255)
		out[k * 3 + 2] = clampi(roundi(clampf(_fbasalt[k], 0.0, 1.0) * 255.0), 0, 255)
	return out


func _add_stream_quad(
	g: Node3D, s_name: String,
	x0: float, x1: float, z0: float, z1: float, y_surf: float,
	mat: ShaderMaterial, flow_along_x: bool
) -> void:
	var nx := 12
	var nz := 4
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for iz in nz:
		var pz0 := lerpf(z0, z1, float(iz) / float(nz))
		var pz1 := lerpf(z0, z1, float(iz + 1) / float(nz))
		for ix in nx:
			var px0 := lerpf(x0, x1, float(ix) / float(nx))
			var px1 := lerpf(x0, x1, float(ix + 1) / float(nx))
			var p00 := Vector3(px0, y_surf, pz0)
			var p10 := Vector3(px1, y_surf, pz0)
			var p11 := Vector3(px1, y_surf, pz1)
			var p01 := Vector3(px0, y_surf, pz1)
			for tri in [[p00, p10, p11], [p00, p11, p01]]:
				for v: Vector3 in tri:
					st.set_uv(Vector2(v.z - z0, v.x - x0) if flow_along_x else Vector2(v.x - x0, v.z - z0))
					st.add_vertex(v)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = s_name
	mi.mesh = st.commit()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.material_override = mat
	_add(g, mi)


func _export_diagnostic_png() -> void:
	var img := Image.create(FW, FD, false, Image.FORMAT_RGBA8)
	for j in FD:
		for i in FW:
			var k := j * FW + i
			var kind := _fk[k]
			var c: Color
			if kind == K_VOID:
				c = Color(0.05, 0.05, 0.08)
			elif kind == K_WATER:
				c = Color(0.18, 0.62, 0.96)
			elif kind == K_LAVA:
				c = Color(0.98, 0.42, 0.08)
			elif kind == K_WALL:
				c = Color(0.82, 0.55, 0.25) if _is_south_cutaway[k] == 1 else Color(0.32, 0.30, 0.36)
			else:
				var shade := 0.55 + 0.45 * clampf((_fy[k] - 3.0) / 10.0, 0.0, 1.0)
				c = Color(0.42 * shade, 0.48 * shade, 0.56 * shade)
				if _fbasalt[k] > 0.70:
					c = Color(0.55, 0.22, 0.14)
			img.set_pixel(i, j, c)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DEBUG_PNG_PATH.get_base_dir()))
	img.save_png(DEBUG_PNG_PATH)
	print("✓ Đã lưu ảnh chẩn đoán hang: %s" % DEBUG_PNG_PATH)


# =====================================================================
# Gameplay / Object Helpers
# =====================================================================

func _prop(parent: Node, prop_name: String, scene: PackedScene, pos: Vector3, rot_y_deg: float = 0.0, sc: Vector3 = Vector3.ONE) -> Node3D:
	var inst := scene.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
	inst.name = prop_name
	inst.position = pos
	inst.rotation.y = deg_to_rad(rot_y_deg)
	if sc != Vector3.ONE:
		inst.scale = sc
	_add(parent, inst)
	return inst


func _checkpoint(parent: Node, cp_name: String, pos: Vector3) -> Node3D:
	var cp := CHECKPOINT_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
	cp.name = cp_name
	cp.position = pos
	_add(parent, cp)
	return cp


func _stepping_stone(parent: Node, stone_name: String, pos: Vector3, rot_y_rad: float = 0.0) -> StaticBody3D:
	var st := STEPPING_STONE_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as StaticBody3D
	st.name = stone_name
	st.position = pos
	st.rotation.y = rot_y_rad
	_add(parent, st)
	return st


func _lava_hazard(parent: Node, hz_name: String, pos: Vector3, box_size: Vector3, safe_pos: Vector3) -> Area3D:
	var hz := Area3D.new()
	hz.name = hz_name
	hz.position = pos
	hz.set_script(S_LAVA_HAZARD)
	hz.set("damage_amount", 15)
	hz.set("safe_return_pos", safe_pos)
	hz.collision_layer = 0
	hz.collision_mask = 3
	_add(parent, hz)
	var cs := CollisionShape3D.new()
	cs.name = "CollisionShape3D"
	var box := BoxShape3D.new()
	box.size = box_size
	cs.shape = box
	_add(hz, cs)
	return hz


func _water_hazard(parent: Node, hz_name: String, pos: Vector3, box_size: Vector3, safe_pos: Vector3) -> Area3D:
	var hz := Area3D.new()
	hz.name = hz_name
	hz.position = pos
	hz.set_script(S_LAVA_HAZARD)
	hz.set("damage_amount", 5)
	hz.set("safe_return_pos", safe_pos)
	hz.set("hazard_message", "Rơi xuống suối ngầm sâu!")
	hz.set("prefer_last_safe_pos", true)
	hz.collision_layer = 0
	hz.collision_mask = 3
	_add(parent, hz)
	var cs := CollisionShape3D.new()
	cs.name = "CollisionShape3D"
	var box := BoxShape3D.new()
	box.size = box_size
	cs.shape = box
	_add(hz, cs)
	return hz


func _player_chasm_barrier(parent: Node, b_name: String, pos: Vector3, box_size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = b_name
	body.position = pos
	body.collision_layer = 8
	body.collision_mask = 0
	body.add_to_group("bullet_pass_through", true)
	_add(parent, body)
	var cs := CollisionShape3D.new()
	cs.name = "Col"
	var box := BoxShape3D.new()
	box.size = box_size
	cs.shape = box
	_add(body, cs)
	return body


func _minecart_puzzle(parent: Node, node_name: String, pos: Vector3, yaw: float, dist: float, blockers: Array = []) -> Node3D:
	var inst := MINECART_PUZZLE_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
	inst.name = node_name
	inst.position = pos
	inst.rotation.y = yaw
	inst.set("travel_distance", dist)
	_add(parent, inst)
	if not blockers.is_empty():
		_set_nodepath_array(inst, "blocker_nodes", blockers)
	return inst


func _forge_lift(parent: Node, node_name: String, pos: Vector3, yaw: float, rise_h: float, sources: Array, start_open: bool, hint_msg: String) -> Node3D:
	var inst := FORGE_LIFT_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
	inst.name = node_name
	inst.position = pos
	inst.rotation.y = yaw
	inst.set("rise_height", rise_h)
	inst.set("start_unlocked", start_open)
	inst.set("locked_hint", hint_msg)
	_add(parent, inst)
	if not sources.is_empty():
		_set_nodepath_array(inst, "sources", sources)
	return inst


func _cracked_boulder(parent: Node, node_name: String, pos: Vector3, yaw: float = 0.0) -> StaticBody3D:
	var inst := CRACKED_BOULDER_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as StaticBody3D
	inst.name = node_name
	inst.position = pos
	inst.rotation.y = yaw
	_add(parent, inst)
	return inst


func _resonance_stake(parent: Node, node_name: String, pos: Vector3, reset_sec: float) -> StaticBody3D:
	var inst := RESONANCE_STAKE_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as StaticBody3D
	inst.name = node_name
	inst.position = pos
	inst.set("reset_time", reset_sec)
	_add(parent, inst)
	return inst


func _link_stake_partners(stakes: Array) -> void:
	for s in stakes:
		var others := []
		for o in stakes:
			if o != s:
				others.append(o)
		_set_nodepath_array(s, "latch_partners", others)


func _hinged_ramp(parent: Node, node_name: String, pos: Vector3, yaw: float, sc: Vector3, raised_deg: float, dropped_deg: float) -> Node3D:
	var inst := HINGED_RAMP_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
	inst.name = node_name
	inst.position = pos
	inst.rotation.y = yaw
	inst.scale = sc
	inst.set("raised_angle_deg", raised_deg)
	inst.set("dropped_angle_deg", dropped_deg)
	_add(parent, inst)
	return inst


func _rune_gate(parent: Node, node_name: String, pos: Vector3, yaw: float, sources: Array, req_all: bool = true) -> Node3D:
	var g := RUNE_GATE_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
	g.name = node_name
	g.position = pos
	g.rotation.y = yaw
	g.set("require_all", req_all)
	_add(parent, g)
	if not sources.is_empty():
		_set_nodepath_array(g, "sources", sources)
	return g


func _arena(parent: Node, arena_name: String, pos: Vector3, radius: float, title: String) -> Area3D:
	var a: Area3D = S_ARENA.new()
	a.name = arena_name
	a.position = pos
	a.set("title", title)
	_add(parent, a)
	var cs := CollisionShape3D.new()
	cs.name = "TriggerShape"
	var cyl := CylinderShape3D.new()
	cyl.radius = radius
	cyl.height = 8.0
	cs.shape = cyl
	cs.position.y = 4.0
	_add(a, cs)
	var w1 := Node3D.new()
	w1.name = "Wave1"
	_add(a, w1)
	var w2 := Node3D.new()
	w2.name = "Wave2"
	_add(a, w2)
	return a


func _chest(parent: Node, chest_name: String, pos: Vector3, amber: int, heal: bool, label: String, start_locked: bool, unlock_sources: Array, locked_hint: String, chest_tier: String) -> StaticBody3D:
	var sealed := false if chest_tier == "wood" else (start_locked or (not unlock_sources.is_empty()))
	var pck: PackedScene = WOOD_CHEST_SCENE
	if chest_tier == "gold":
		pck = GOLD_CHEST_LOCKED_SCENE if sealed else GOLD_CHEST_SCENE
	elif chest_tier == "silver":
		pck = SILVER_CHEST_LOCKED_SCENE if sealed else SILVER_CHEST_SCENE
	var c := pck.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as StaticBody3D
	c.name = chest_name
	c.position = pos
	c.set("chest_tier", chest_tier)
	c.set("amber", amber)
	c.set("heal", heal)
	c.set("label_text", label)
	c.set("start_locked", sealed)
	c.set("is_locked", sealed)
	if locked_hint != "":
		c.set("locked_hint", locked_hint)
	if c.has_method("_build_visuals"):
		c.call("_build_visuals")
	if c.has_method("_sync_seal_visual"):
		c.call("_sync_seal_visual")
	_add(parent, c)
	if not unlock_sources.is_empty():
		_set_nodepath_array(c, "unlock_sources", unlock_sources)
	return c


func _weapon_switch(parent: Node, switch_name: String, pos: Vector3, style: int, weapon: StringName, on_time: float) -> StaticBody3D:
	var scene: PackedScene = WEAPON_WINDMILL_SCENE if style == 0 else WEAPON_TARGET_SCENE
	var ws := scene.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as StaticBody3D
	ws.name = switch_name
	ws.position = pos
	ws.set("style", style)
	ws.set("weapon", weapon)
	ws.set("on_time", on_time)
	_add(parent, ws)
	return ws


func _seed(parent: Node, seed_name: String, pos: Vector3) -> Area3D:
	var s: Area3D = S_SEED.make(seed_name, pos)
	_add(parent, s)
	return s


func _amber(parent: Node, amber_name: String, pos: Vector3, amount: int) -> Area3D:
	var a: Area3D = S_AMBER.new()
	a.name = amber_name
	a.position = pos
	a.set("amount", amount)
	if a.has_method("_build_visuals"):
		a.call("_build_visuals")
	_add(parent, a)
	return a


func _hint_stone(parent: Node, stone_name: String, pos: Vector3, text: String) -> Area3D:
	var h := HINT_STONE_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Area3D
	h.name = stone_name
	h.position = pos
	h.set("text", text)
	_add(parent, h)
	return h


func _enemy(parent: Node, script_res: Script, pos: Vector3, yaw: float, active: bool) -> Node3D:
	var e: Node3D = script_res.new()
	e.name = "%s_%d" % [script_res.resource_path.get_file().get_basename().to_pascal_case(), parent.get_child_count()]
	e.position = pos
	e.rotation.y = yaw
	e.set("start_active", active)
	_add(parent, e)
	return e


func _group(parent: Node, group_name: String) -> Node3D:
	var g := Node3D.new()
	g.name = group_name
	_add(parent, g)
	return g


func _add(parent: Node, child: Node) -> void:
	parent.add_child(child)
	if _root != null:
		child.owner = _root


func _set_nodepath_array(target: Node, prop: String, nodes: Array) -> void:
	var paths: Array[NodePath] = []
	for n in nodes:
		if n is Node and is_instance_valid(n):
			paths.append(target.get_path_to(n))
	target.set(prop, paths)


func _set_owner_recursive(node: Node, owner_node: Node) -> void:
	for c in node.get_children():
		if c.owner == null:
			c.owner = owner_node
		_set_owner_recursive(c, owner_node)
