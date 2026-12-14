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
const HUD_SCENE := preload("res://ui/hud/game_hud.tscn")
const S_HUD_HOST := preload("res://ui/hud/hud_host.gd")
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
const RESONANCE_STAKE_SCENE := preload("res://entities/objects/mountain/mountain_resonance_stake.tscn")
const RUNE_GATE_SCENE := preload("res://entities/objects/mountain/mountain_rune_gate.tscn")
const WIND_FLAME_BRAZIER_SCENE := preload("res://entities/objects/desert/wind_flame_brazier.tscn")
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
const MINING_SCAFFOLD_SCENE := preload("res://entities/objects/mountain/mountain_mining_scaffold.tscn")

const FIRE_BRAZIER_SCENE := preload("res://entities/objects/mountain/mountain_fire_brazier.tscn")
const BARREL_STACK_SCENE := preload("res://entities/objects/desert/desert_barrel_stack.tscn")
const RUINED_CRATES_SCENE := preload("res://entities/objects/desert/desert_ruined_crates.tscn")
const CART_SUPPLIES_SCENE := preload("res://entities/objects/desert/desert_cart_supplies.tscn")
const SUPPLY_PILE_SCENE := preload("res://entities/objects/desert/desert_supply_pile.tscn")
const FERN_SCENE := preload("res://assets/models/jungle/flora/fern.tscn")
const REEDS_SCENE := preload("res://assets/models/jungle/grass/reeds.tscn")
const PEBBLE_A_SCENE := preload("res://assets/models/jungle/rock/pebble_a.tscn")
const PEBBLE_B_SCENE := preload("res://assets/models/jungle/rock/pebble_b.tscn")
const MUSHROOM_AMETHYST_SCENE := preload("res://assets/models/jungle/mushroom/amethyst_deceiver/amethyst_bunch.glb")

const HINT_STONE_SCENE := preload("res://entities/objects/desert/desert_hint_stone.tscn")
const WEAPON_WINDMILL_SCENE := preload("res://entities/objects/desert/desert_weapon_windmill.tscn")
const WEAPON_TARGET_SCENE := preload("res://entities/objects/desert/desert_weapon_target.tscn")
const SWORD_SEAL_SCENE := preload("res://entities/objects/desert/desert_sword_seal.tscn")
const WOOD_CHEST_SCENE := preload("res://entities/objects/chests/wood_chest.tscn")
const SILVER_CHEST_SCENE := preload("res://entities/objects/chests/silver_chest.tscn")
const SILVER_CHEST_LOCKED_SCENE := preload("res://entities/objects/chests/silver_chest_locked.tscn")
const GOLD_CHEST_SCENE := preload("res://entities/objects/chests/gold_chest.tscn")
const GOLD_CHEST_LOCKED_SCENE := preload("res://entities/objects/chests/gold_chest_locked.tscn")

const E_BAT := preload("res://entities/enemies/mountain/mountain_bat.gd")
const E_MOLE := preload("res://entities/enemies/mountain/mountain_mole.gd")
const E_PANGOLIN := preload("res://entities/enemies/mountain/mountain_pangolin.gd")
const E_BEAST := preload("res://entities/enemies/mountain/mountain_crystal_beast.gd")
const E_CRYSTAL_GOLEM := preload("res://entities/enemies/mountain/mountain_crystal_golem.gd")
const E_LAVA_GOLEM := preload("res://entities/enemies/mountain/mountain_lava_golem.gd")
const E_EMBER := preload("res://entities/enemies/mountain/mountain_ember_salamander.gd")
const E_LODESTONE := preload("res://entities/enemies/mountain/mountain_lodestone_mite.gd")
const E_MENHIR := preload("res://entities/enemies/mountain/mountain_menhir_caller.gd")
const E_PRISM_TORTOISE := preload("res://entities/enemies/mountain/mountain_prism_tortoise.gd")
const E_SPIKE_ROLLER := preload("res://entities/enemies/mountain/mountain_spike_roller.gd")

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

	# --- Hang 4: Hầm Thợ Rèn Secret 01 – khu hướng dẫn Búa, 1 cửa duy nhất, đi thẳng lên Bắc ---
	["Secret01_Entry", 1, -165.0, 82.0, 8.5, 4.2, 611, 0.13],
	["Secret01_Arena", 1, -165.0, 58.0, 13.0, 10.5, 613, 0.12],
	["Secret01_Vault", 1, -165.0, 31.0, 9.5, 7.5, 614, 0.13],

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
## Khe có cầu bắc qua (x0, z0, x1, z1 – dung nham Xe Goòng, suối ngầm Mỏ 1): Foxy đi trên cầu nên vách phía nam khe cũng phải cắt thấp
## `BRIDGED_LAVA` mép nam dừng ở z -78: lấn tới -77 là khoét một rãnh dung nham vào mép bắc đấu trường EastArena
const BRIDGED_LAVA := [182.5, -103.0, 198.5, -78.0]
const BRIDGED_STREAM := [-188.5, -60.0, -173.5, -48.0]
const BRIDGED_LAVA_FLOOR_Y := 3.0
var _max_wall_y := PackedFloat32Array()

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
	_max_wall_y.resize(n)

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
	_max_wall_y.fill(INF)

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
	_fill_ground_rect(198.0, -84.0, 204.5, -73.0, 1, true)          # EastArena <-> CartChamber (hoàn toàn trên bờ Đông)
	# Nối liền hành lang vào bãi: mép bãi ở đây chỉ tới x ≈ 198 (z -73), để hở là thành vách cắt thấp + tường vô hình chắn ngang lối
	_fill_ground_rect(196.5, -74.0, 203.5, -68.5, 1, true)
	_fill_ground_rect(198.0, -96.5, 206.0, -82.0, 1, true)          # Bờ Đông CartChamber
	_fill_ground_rect(178.0, -96.5, 183.0, -82.0, 1, true)          # Bờ Tây CartChamber
	_pinch_chokepoint_ew(130.0, 140.5, -66.0, 2.5, 5.5, 1)          # Hang 3: MagmaCave_InnerGate (hành lang Tây)
	_fill_ground_rect(141.5, -76.5, 147.5, -67.5, 1, true)          # Hốc bắn Bia Súng phía Bắc nhánh Tây
	_fill_void_rect(138.5, -77.5, 141.5, -68.5)                     # Vách đá Tây che hốc Bia Súng
	_fill_void_rect(147.5, -77.5, 152.0, -70.0)                     # Vách đá Đông ngăn hốc Bia Súng với Bệ Nâng
	# Nối liền hành lang Tây vào sảnh: mép khoang Hub (đa giác răng cưa) chỉ tới x ≈ 141.5 nên dải x 140.5..142.5
	# thành vách cắt thấp cao +1.2 m kèm tường vô hình SouthRim cao 8.5 m chắn ngang lối (nhánh Tây không đi được).
	_fill_ground_rect(139.5, -68.5, 145.5, -63.5, 1, true)
	# Hố Bệ Nâng Hang 3 (sàn hố y=3m dừng đúng z=-84.0, mép SummitCore y=9m bắt đầu đúng z=-84.5)
	_fill_ground_rect(152.5, -84.0, 157.5, -76.0, 1, true)
	_fill_ground_rect(152.0, -91.0, 158.0, -84.5, 4, true)
	_pinch_chokepoint_ew(164.5, 175.0, -96.0, 2.5, 6.0, 4)          # MagmaExitRuneGate -> Portal Đông

	# --- Hang 4: Secret 01 (Entry → Sảnh Tập → Bãi Thử Búa → cổng → Hầm Kho Báu, ngõ cụt) ---
	_fill_ground_rect(-168.0, 66.0, -162.0, 79.0, 1, true)          # Entry <-> Bãi Thử Búa
	_pinch_chokepoint_ns(-165.0, 37.5, 48.5, 2.5, 6.5, 1)           # Cổ chai Secret01_Gate (Bãi Thử Búa <-> Hầm Kho Báu)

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
	# Hang 1: Suối ngầm Tây (gọn trong hẻm vách) – rộng 15 m: xem ghi chú tầm bay ở khe Xe Goòng bên dưới
	_carve_trench_wall_to_wall(BRIDGED_STREAM[0], BRIDGED_STREAM[1], BRIDGED_STREAM[2], BRIDGED_STREAM[3], K_WATER, 0, 1, -2.0)
	_carve_trench_wall_to_wall(-15.0, -44.2, 12.0, -41.4, K_WATER, 0, 1, -2.0)     # Hang 2: Suối tiền sảnh
	_carve_trench_wall_to_wall(-18.5, -75.0, -3.5, -44.2, K_WATER, 0, 1, -2.5)     # Hang 2: Suối 15m ngăn Hub <-> WestGallery (không thể nhảy vượt)
	_carve_trench_wall_to_wall(144.0, -56.5, 166.0, -44.5, K_LAVA, 0, 1, 0.8)      # Hang 3: Khe dung nham Parkour (12m)
	_carve_trench_wall_to_wall(140.5, -73.0, 149.0, -70.0, K_LAVA, 0, 1, 0.8)      # Hang 3: Khe dung nham 3m trước hốc Bia Súng
	# Hang 3: Khe dung nham trước khu Xe Goòng – bờ Tây tới x 183, bờ Đông từ x 198 → rộng 15 m. Tầm bay xa nhất (chạy +
	# nhảy + lướt đúng nhịp): Kiếm / Búa / Súng ~11,5–12 m, Quạt ~13,5 m → phải hạ Cầu Bản Lề, không cần tường chặn
	_carve_trench_wall_to_wall(BRIDGED_LAVA[0], BRIDGED_LAVA[1], BRIDGED_LAVA[2], BRIDGED_LAVA[3], K_LAVA, 0, 1, 0.8)
	_carve_trench_wall_to_wall(-66.8, 62.5, -61.5, 77.5, K_WATER, 0, 1, -2.0)      # Hang 5: Suối Hang Thác Nước áp vách Tây (gọn trong lòng hang)

	# Giữ 2 mặt bờ cầu cho Hang 3 Parkour & Khe Ray
	_fill_ground_rect(151.0, -46.0, 159.0, -43.5, 1, true)
	_fill_ground_rect(151.0, -58.5, 159.0, -55.5, 1, true)
	_fill_ground_rect(198.0, -96.5, 206.0, -82.0, 1, true)
	_fill_ground_rect(198.0, -84.0, 204.5, -77.0, 1, true)
	_fill_ground_rect(178.0, -96.5, 183.0, -82.0, 1, true)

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

	# Chiếu tia camera từ mọi ô sàn đi được (K_GROUND) về phía Nam (dz = 0.5..10.0m)
	# để mọi vách ngăn/tường phía Nam tự động cắt thấp theo góc nhìn, xóa sạch điểm che Foxy.
	var max_dj := ceili(10.0 / FS)
	for gj in FD:
		for gi in FW:
			var gk := gj * FW + gi
			var gy := _target_y[gk] if _has_target_y[gk] == 1 else _y(src_fl[gk])
			if (src_fk[gk] == K_LAVA or src_fk[gk] == K_WATER) and _in_bridged_gap(_fx(gi), _fz(gj)):
				gy = BRIDGED_LAVA_FLOOR_Y
			elif src_fk[gk] != K_GROUND:
				continue
			for dj in range(1, max_dj + 1):
				var nj := gj + dj
				if nj >= FD:
					break
				var dz := float(dj) * FS
				var di_max := roundi((2.4 + 0.16 * dz) / FS)
				var allowed_y := maxf(gy + 1.25, gy + 1.2558 * dz - 3.6)
				for di in range(-di_max, di_max + 1):
					var ni := gi + di
					if ni < 0 or ni >= FW:
						continue
					var wk := nj * FW + ni
					if _fk[wk] == K_WALL and allowed_y < _max_wall_y[wk]:
						_max_wall_y[wk] = allowed_y

	# Bảo lưu 2 khối vách kết cấu (mũi đá chặn tia Hang 2 & 2 vai cổng Secret 01)
	for j in FD:
		var pz := _fz(j)
		for i in FW:
			var k := j * FW + i
			if _fk[k] != K_WALL:
				continue
			var px := _fx(i)
			if px >= 4.5 and px <= 8.5 and pz >= -60.5 and pz <= -58.5:
				_max_wall_y[k] = maxf(_max_wall_y[k], 8.5)
			elif pz >= 73.0 and pz <= 76.0 and ((px >= -170.0 and px <= -167.2) or (px >= -162.8 and px <= -160.0)):
				_max_wall_y[k] = maxf(_max_wall_y[k], 8.5)
			if _max_wall_y[k] < _y(_fl[k]) + 5.5:
				_is_south_cutaway[k] = 1


func _in_bridged_gap(x: float, z: float) -> bool:
	for r: Array in [BRIDGED_LAVA, BRIDGED_STREAM]:
		if x >= r[0] and z >= r[1] and x <= r[2] and z <= r[3]:
			return true
	return false


func _finalize_cave_heights() -> void:
	var wall_noise := FastNoiseLite.new()
	wall_noise.seed = 9055
	wall_noise.frequency = 0.085
	wall_noise.fractal_octaves = 3

	var src_fl := PackedInt32Array(_fl)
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
				var h_tall := floor_y + 8.5 + nval * 1.35
				var max_y := _max_wall_y[k]
				if max_y < INF * 0.5:
					_fy[k] = minf(h_tall, max_y + nval * 0.10)
				else:
					_fy[k] = h_tall

	# Làm mịn nhẹ vách đá để viền cắt thấp chuyển tiếp tự nhiên nhưng vẫn giữ chuẩn sightline
	var buf := PackedFloat32Array(_fy)
	for _pass in 2:
		for j in range(1, FD - 1):
			for i in range(1, FW - 1):
				var k := j * FW + i
				if _fk[k] != K_WALL:
					continue
				var s := 0.0
				var c := 0.0
				for off in [-1, 1, -FW, FW]:
					var nk: int = k + off
					if _fk[nk] == K_WALL:
						s += _fy[nk]
						c += 1.0
				if c > 0.0:
					var sm := 0.55 * _fy[k] + 0.45 * (s / c)
					if _max_wall_y[k] < INF * 0.5:
						sm = minf(sm, _max_wall_y[k] + 0.15)
					buf[k] = sm
		_fy = PackedFloat32Array(buf)


func _paint_cave_splats() -> void:
	# 1. Nền thô đặc trưng từng hang (không tô paving toàn sàn)
	for j in FD:
		for i in FW:
			var k := j * FW + i
			var kk := _fk[k]
			if kk == K_VOID:
				continue
			var px := _fx(i)
			var pz := _fz(j)
			var near_wall := (kk == K_WALL)
			if not near_wall and i > 1 and i < FW - 2 and j > 1 and j < FD - 2:
				for off in [-2, 2, -2 * FW, 2 * FW]:
					if _fk[k + off] == K_WALL:
						near_wall = true
						break
			# Hang 2: đá nền sẫm mát giúp đường lát sáng & tinh thể nổi bật
			if px >= -85.0 and px < 85.0 and pz < 0.0:
				_fbasalt[k] = maxf(_fbasalt[k], 0.42 if near_wall else 0.32)
			# Hang 3: bazan núi lửa + rìa dung nham rực quanh các khe K_LAVA
			elif px >= 85.0 and pz < 0.0:
				_fbasalt[k] = maxf(_fbasalt[k], 0.58)
				if absf(pz + 50.5) <= 7.5 and px >= 142.0 and px <= 168.0:
					_fbasalt[k] = maxf(_fbasalt[k], 0.90)
				if px >= 139.5 and px <= 148.5 and pz >= -75.0 and pz <= -68.5:
					_fbasalt[k] = maxf(_fbasalt[k], 0.90)
				if px >= 186.0 and px <= 193.0 and pz >= -100.0 and pz <= -80.0:
					_fbasalt[k] = maxf(_fbasalt[k], 0.90)
			# Hang 7 (Pocket Volcano): bazan + viền dung nham rìa vách
			elif px >= 120.0 and pz > 0.0:
				_fbasalt[k] = maxf(_fbasalt[k], 0.58)
				if Vector2(px - 165.0, pz - 70.0).length() >= 8.5:
					_fbasalt[k] = maxf(_fbasalt[k], 0.88)
			else:
				if near_wall:
					_fbasalt[k] = maxf(_fbasalt[k], 0.28)

	# 2. Lối đi đá lát sáng rõ dẫn đường xuyên suốt cả 7 hang
	var cave_paths := [
		# Hang 1
		[4.0, [[-160.0, -27.5], [-160.0, -54.0], [-160.0, -68.0]]],
		[3.8, [[-160.0, -54.0], [-142.0, -54.0], [-126.0, -54.0], [-124.0, -66.0], [-124.0, -76.5]]],
		[3.6, [[-160.0, -54.0], [-171.5, -54.0]]],
		[3.6, [[-190.0, -54.0], [-202.0, -54.0], [-210.5, -54.0]]],
		[3.8, [[-160.0, -68.5], [-160.0, -82.0], [-160.0, -92.0]]],
		# Hang 2
		[3.8, [[0.0, -31.5], [0.0, -40.5]]],
		[3.8, [[-1.5, -45.5], [-1.5, -58.5], [6.5, -51.5]]],
		[3.6, [[-1.5, -58.5], [1.5, -68.5], [15.8, -65.5], [24.5, -63.0], [24.5, -68.0]]],
		[3.4, [[0.0, -37.0], [-24.0, -37.0], [-43.0, -42.0], [-43.0, -52.0], [-30.0, -52.0], [-21.5, -51.5], [-21.5, -68.5]]],
		[3.4, [[-43.0, -52.0], [-56.0, -58.0], [-63.0, -61.0], [-63.0, -84.0]]],
		[4.0, [[24.5, -68.5], [28.0, -78.0], [39.5, -78.0], [54.0, -78.0]]],
		# Hang 3
		[3.8, [[155.0, -28.5], [155.0, -43.5]]],
		[3.8, [[155.0, -56.5], [155.0, -66.0], [155.0, -84.0]]],
		[3.6, [[155.0, -66.0], [174.0, -66.0], [190.0, -66.0], [201.2, -78.0], [201.2, -84.5], [199.5, -84.5]]],
		[3.4, [[182.0, -84.5], [179.2, -86.5], [179.2, -94.5]]],
		[3.4, [[155.0, -66.0], [144.5, -66.5]]],
		[3.4, [[144.5, -66.0], [135.5, -66.0], [119.0, -66.0], [112.0, -66.0]]],
		[4.0, [[155.0, -84.5], [155.0, -96.0], [174.0, -96.0]]],
		# Hang 4..7
		[3.6, [[-165.0, 85.0], [-165.0, 58.0], [-165.0, 31.0]]],
		[3.8, [[-55.0, 82.0], [-55.0, 70.5], [-52.5, 62.5]]],
		[3.8, [[55.0, 82.0], [55.0, 70.5], [55.0, 62.5]]],
		[3.8, [[165.0, 82.0], [165.0, 70.5], [165.0, 62.5]]],
	]
	for cp: Array in cave_paths:
		_paint_cave_path(cp[1], float(cp[0]))

	var cave_pads := [
		[-160.0, -54.0, 6.2], [-126.0, -54.0, 6.0], [-202.0, -54.0, 5.5], [-160.0, -82.0, 5.0],
		[4.5, -58.5, 5.5], [-43.0, -52.0, 5.8], [-63.0, -61.0, 5.5], [36.0, -78.0, 6.5],
		[155.0, -66.0, 6.2], [190.0, -66.0, 5.8], [119.0, -66.0, 5.5], [155.0, -96.0, 6.2],
		[-165.0, 58.0, 6.0], [-165.0, 31.0, 4.6], [-52.5, 70.5, 5.2], [55.0, 70.5, 5.2], [165.0, 70.5, 5.2],
	]
	for pd: Array in cave_pads:
		_paint_cave_pad(float(pd[0]), float(pd[1]), float(pd[2]))


func _paint_cave_path(pts: Array, width: float) -> void:
	var r := width * 0.5
	for s in pts.size() - 1:
		var a := Vector2(float(pts[s][0]), float(pts[s][1]))
		var b := Vector2(float(pts[s + 1][0]), float(pts[s + 1][1]))
		var lo := a.min(b) - Vector2(r + 1.0, r + 1.0)
		var hi := a.max(b) + Vector2(r + 1.0, r + 1.0)
		var i0 := maxi(0, floori((lo.x - OX) / FS))
		var i1 := mini(FW - 1, ceili((hi.x - OX) / FS))
		var j0 := maxi(0, floori((lo.y - OZ) / FS))
		var j1 := mini(FD - 1, ceili((hi.y - OZ) / FS))
		for j in range(j0, j1 + 1):
			for i in range(i0, i1 + 1):
				var k := j * FW + i
				if _fk[k] != K_GROUND:
					continue
				var m := Vector2(_fx(i), _fz(j))
				var d := m.distance_to(Geometry2D.get_closest_point_to_segment(m, a, b))
				if d <= r:
					var t := 1.0 - smoothstep(r * 0.65, r, d)
					_fpaving[k] = maxf(_fpaving[k], t)
					_fbasalt[k] = minf(_fbasalt[k], lerpf(_fbasalt[k], 0.14, t))
				elif d <= r + 0.9:
					var dt := 1.0 - smoothstep(r, r + 0.9, d)
					_fdirt[k] = maxf(_fdirt[k], 0.45 * dt)


func _paint_cave_pad(cx: float, cz: float, radius: float) -> void:
	var i0 := maxi(0, floori((cx - radius - OX) / FS))
	var i1 := mini(FW - 1, ceili((cx + radius - OX) / FS))
	var j0 := maxi(0, floori((cz - radius - OZ) / FS))
	var j1 := mini(FD - 1, ceili((cz + radius - OZ) / FS))
	var c2 := Vector2(cx, cz)
	for j in range(j0, j1 + 1):
		for i in range(i0, i1 + 1):
			var k := j * FW + i
			if _fk[k] != K_GROUND:
				continue
			var d := Vector2(_fx(i), _fz(j)).distance_to(c2)
			if d <= radius:
				var t := 1.0 - smoothstep(radius * 0.72, radius, d)
				_fpaving[k] = maxf(_fpaving[k], t)
				_fbasalt[k] = minf(_fbasalt[k], lerpf(_fbasalt[k], 0.16, t))


func _build_environment() -> void:
	var env_root := _group(_root, "Environment")
	var sun := DirectionalLight3D.new()
	sun.name = "CavernTopLight"
	sun.rotation_degrees = Vector3(-74.0, -20.0, 0.0)
	sun.light_color = Color(0.84, 0.86, 0.96)
	sun.light_energy = 0.44
	sun.shadow_enabled = true
	sun.shadow_opacity = 0.52
	# 2 tầng bóng, 60 m – camera cách Foxy ~21 m, xa hơn không lên hình (4 tầng / 160 m tốn gấp đôi draw call)
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 60.0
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
		["SuoiNgam_Mine1", BRIDGED_STREAM[0], BRIDGED_STREAM[2], BRIDGED_STREAM[1], BRIDGED_STREAM[3], 2.55, 0.85, false],
		["SuoiNgam_HangPhaLe", -15.0, 12.0, -44.5, -41.4, 2.548, 0.85, true],
		["SuoiNgam_CrystalMid", -18.5, -3.5, -75.0, -44.5, 2.55, 0.75, false],
		["SuoiNgam_PocketWF", -66.8, -61.5, 62.5, 77.5, 2.55, 0.50, false],
	]
	for sp: Array in water_specs:
		var mat := water_mat.duplicate() as ShaderMaterial
		mat.set_shader_parameter(&"is_lake", false)
		mat.set_shader_parameter(&"bank_slowdown", 0.0)
		mat.set_shader_parameter(&"flow_speed", float(sp[6]))
		mat.set_shader_parameter(&"depth_scale", 0.85)
		mat.set_shader_parameter(&"foam_depth", 0.14)
		mat.set_shader_parameter(&"clarity", 0.20)
		mat.set_shader_parameter(&"emission_strength", 0.07)
		mat.set_shader_parameter(&"ripple_height", 0.018)
		_add_masked_stream_mesh(fw_grp, String(sp[0]), float(sp[1]), float(sp[2]), float(sp[3]), float(sp[4]), float(sp[5]), mat, bool(sp[7]), K_WATER)

	var lava_grp := _group(_root, "CaveLava")
	var lava_specs := [
		["KheDungNham_Hang3", 144.0, 166.0, -56.5, -44.5, 2.20, 0.55, true],
		["KheDungNham_BiaSung", 140.5, 149.0, -73.0, -70.0, 2.20, 0.35, true],
		["KheDungNham_Ray", BRIDGED_LAVA[0], BRIDGED_LAVA[2], BRIDGED_LAVA[1], BRIDGED_LAVA[3], 2.20, 0.45, false],
	]
	for lsp: Array in lava_specs:
		var lava_mat := (load(LAVA_MAT_PATH) as ShaderMaterial).duplicate() as ShaderMaterial
		lava_mat.set_shader_parameter(&"is_lake", false)
		lava_mat.set_shader_parameter(&"bank_slowdown", 0.0)
		lava_mat.set_shader_parameter(&"flow_speed", float(lsp[6]))
		lava_mat.set_shader_parameter(&"ripple_height", 0.015)
		_add_masked_stream_mesh(lava_grp, String(lsp[0]), float(lsp[1]), float(lsp[2]), float(lsp[3]), float(lsp[4]), float(lsp[5]), lava_mat, bool(lsp[7]), K_LAVA)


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
	_prop(c1, "Mine1_Timber_HubS", CAVE_TIMBER_FRAME_SCENE, _p(-160.0, -42.5), 0.0)
	_prop(c1, "Mine1_Timber_East", CAVE_TIMBER_FRAME_SCENE, _p(-142.5, -54.0), 90.0)
	_prop(c1, "Mine1_Brazier_EntryW", FIRE_BRAZIER_SCENE, _p(-163.2, -30.5), 0.0)
	_prop(c1, "Mine1_Brazier_EntryE", FIRE_BRAZIER_SCENE, _p(-156.8, -30.5), 0.0)
	_prop(c1, "Mine1_Minecart_Entry", CAVE_MINECART_SCENE, _p(-155.5, -36.0), -18.0)
	_prop(c1, "Mine1_Slate_HubNW", SLATE_BOULDER_SCENE, _p(-168.5, -60.5), 30.0, Vector3.ONE * 0.85)
	_chest(c1, "Chest_Mine1Corner", _p(-165.0, -35.5), 20, false, "Rương Góc Hầm Mỏ Cổ", false, [], "", "wood")
	_checkpoint(c1, "CP_Cave1_Hub", _p(-166.5, -54.0))
	_hint_stone(c1, "Hint_Mine1Hub", _p(-156.0, -47.0),
		"Hầm Mỏ Đá Cổ: Tiến sang Đông phóng Xe Goòng mở Bệ Nâng Bánh Răng lên Tầng 3. Nhánh Tây ẩn chứa suối ngầm và Quái Tinh Anh!")

	# Nhánh Đông: Tuần tra -> Arena chính -> Xe Goòng đập Búa + Cổng tắt về Hub
	var m1_patrol := _group(c1, "CorridorPatrol_Mine1")
	_enemy(m1_patrol, E_BAT, _p(-144.0, -54.0, 1.6), -PI * 0.5, true)
	_enemy(m1_patrol, E_PANGOLIN, _p(-140.5, -53.0, 0.05), -PI * 0.5, true)

	var m1_main := _arena(c1, "Arena_Mine1_Main", _p(-126.0, -54.0), 9.2, "Bãi Khai Mỏ Đông")
	var w1_m1m := m1_main.get_node("Wave1")
	_enemy(w1_m1m, E_BAT, Vector3(-2.5, 1.6, -2.0), 0.0, false)
	_enemy(w1_m1m, E_MOLE, Vector3(2.5, 0.05, -2.0), 0.0, false)
	_enemy(w1_m1m, E_SPIKE_ROLLER, Vector3(0.0, 0.05, 2.5), PI, false)
	var w2_m1m := m1_main.get_node("Wave2")
	_enemy(w2_m1m, E_LODESTONE, Vector3(-2.5, 0.05, -1.5), 0.0, false)
	_enemy(w2_m1m, E_BEAST, Vector3(2.5, 0.05, 2.0), PI, false)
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

	# Nhánh Tây: Suối ngầm 15 m + Cầu Bản Lề 2 nhịp (bản lề ở bờ Tây, đứng bờ Đông đập đá chêm) -> Phòng Tinh Anh
	_water_hazard(c1, "WaterHazard_Mine1", Vector3(-181.0, 0.17, -54.0), Vector3(14.2, 4.7, 12.0), _p(-171.5, -54.0))
	var ramp_mine1 := _hinged_ramp(c1, "MountainHingedRamp_SE1", Vector3(-185.1, 3.0, -54.0), -PI * 0.5, Vector3.ONE * 1.3, 9.0, 0.0)
	ramp_mine1.set("announce_camera", false)
	ramp_mine1.set("deck_segments", 2)

	var m1_elite := _arena(c1, "Arena_Mine1_Elite", _p(-202.0, -54.0), 8.5, "Phòng Tinh Anh Hầm Mỏ Cổ", 1)
	var w1_m1e := m1_elite.get_node("Wave1")
	_enemy(w1_m1e, E_CRYSTAL_GOLEM, Vector3(-1.8, 0.05, 0.0), PI * 0.5, false)
	_enemy(w1_m1e, E_MENHIR, Vector3(1.5, 0.05, -2.2), 0.0, false)
	_enemy(w1_m1e, E_BAT, Vector3(1.5, 1.6, 2.2), PI, false)
	_prop(c1, "Mine1_EliteDais", CAVE_DAIS_SCENE, _p(-208.5, -54.0), 0.0)
	_prop(c1, "Mine1_EliteBrazier_N", CAVE_BRAZIER_SCENE, _p(-209.0, -58.5), 0.0)
	_prop(c1, "Mine1_EliteBrazier_S", CAVE_BRAZIER_SCENE, _p(-209.0, -49.5), 0.0)
	var m1_gold := _chest(c1, "Chest_Mine1EliteGold", _p(-210.5, -54.0, 0.10), 45, true, "Kho Báu Tinh Anh Mỏ Đá", true, [], "Hạ Quái Tinh Anh để mở kho báu!", "gold")
	_set_nodepath_array(m1_elite, "reward_gates", [m1_gold])

	# =================================================================
	# HANG 2: HANG PHA LÊ & LÕI CỘNG HƯỞNG (x ~ 0, 7 khoang – câu đố tia pha lê: Quạt xoay trụ dẫn tia vào Bệ Thu)
	# =================================================================
	var c2 := _group(gp, "Cave2_CrystalCore")
	_prop(c2, "HangPhaLe_Timber_West", CAVE_TIMBER_FRAME_SCENE, _p(-28.0, -52.0), 90.0)
	_prop(c2, "HangPhaLe_Walkway_Mid", CAVE_WALKWAY_SCENE, Vector3(0.0, 3.0, -42.8), 0.0, Vector3(1.35, 1.0, 0.78))
	_water_hazard(c2, "WaterHazard_CrystalVestibule", Vector3(-1.5, 0.17, -42.8), Vector3(26.0, 4.7, 2.2), _p(0.0, -38.5))
	_water_hazard(c2, "WaterHazard_CrystalMid", Vector3(-11.0, 0.17, -59.5), Vector3(14.2, 4.7, 30.0), _p(-1.5, -52.0))
	_prop(c2, "HangPhaLe_Minecart", CAVE_MINECART_SCENE, _p(7.5, -36.5), -15.0)
	_prop(c2, "HangPhaLe_Brazier_W", FIRE_BRAZIER_SCENE, _p(-3.2, -33.0), 0.0)
	_prop(c2, "HangPhaLe_Brazier_E", FIRE_BRAZIER_SCENE, _p(3.2, -33.0), 0.0)
	_prop(c2, "HangPhaLe_Crystal_1", CAVE_CRYSTAL_CLUSTER_SCENE, _p(11.5, -48.5), 25.0)
	_prop(c2, "HangPhaLe_Crystal_2", CAVE_CRYSTAL_CLUSTER_SCENE, _p(11.5, -67.5), -35.0)
	_prop(c2, "HangPhaLe_Crystal_3", CAVE_CRYSTAL_CLUSTER_SCENE, _p(0.0, -71.0), 90.0)
	_chest(c2, "Chest_CrystalCorner", _p(9.0, -48.0), 25, false, "Rương Góc Hang Pha Lê", false, [], "", "silver")
	_checkpoint(c2, "CP_Cave2_Hub", _p(-5.5, -36.8))
	_amber(c2, "Amber_CrystalCave_1", _p(-1.5, -65.5), 10)
	_amber(c2, "Amber_CrystalCave_2", _p(10.5, -63.0), 10)

	_hint_stone(c2, "Hint_CrystalCave", _p(3.8, -46.5),
		"Hang Pha Lê: Xoay Trụ #1 hướng Tây qua sông ngầm, rồi đi vòng nhánh Tây qua vách đá nứt để xoay Trụ #2 và #3 dẫn tia sáng về Bệ Thu!")

	# Mạch 3 Trụ Pha Lê: P1 (6.5,-51.5) --W--> P2 (-21.5,-51.5) --N--> P3 (-21.5,-68.5) --E--> Receiver (6.5,-68.5)
	var p1 := CRYSTAL_REFLECTOR_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as StaticBody3D
	p1.name = "CrystalReflectorPillar_1"
	p1.position = _p(6.5, -51.5)
	p1.set("is_emitter", true)
	p1.set("beam_angle_deg", 270.0) # Đông → (1 nhát) Bắc, bị mũi đá (z=-57.5) chắn → (2 nhát) 90.0 Tây
	p1.set("step_angle_deg", 90.0)
	_add(c2, p1)

	var p2 := CRYSTAL_REFLECTOR_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as StaticBody3D
	p2.name = "CrystalReflectorPillar_2"
	p2.position = _p(-21.5, -51.5)
	p2.set("is_emitter", false)
	p2.set("beam_angle_deg", 180.0) # Nam → Đông → (2 nhát) 0.0 Bắc
	p2.set("step_angle_deg", 90.0)
	_add(c2, p2)

	var p3 := CRYSTAL_REFLECTOR_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as StaticBody3D
	p3.name = "CrystalReflectorPillar_3"
	p3.position = _p(-21.5, -68.5)
	p3.set("is_emitter", false)
	p3.set("beam_angle_deg", 90.0) # Tây → Nam → (2 nhát) 270.0 Đông
	p3.set("step_angle_deg", 90.0)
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
	_enemy(w1_cm, E_PANGOLIN, Vector3(-2.5, 0.05, -2.0), 0.0, false)
	_enemy(w1_cm, E_BAT, Vector3(2.5, 1.6, -2.0), 0.0, false)
	_enemy(w1_cm, E_BEAST, Vector3(0.0, 0.05, 2.8), PI, false)
	var w2_cm := cry_main.get_node("Wave2")
	_enemy(w2_cm, E_PRISM_TORTOISE, Vector3(0.0, 0.05, -1.5), 0.0, false)
	_enemy(w2_cm, E_MOLE, Vector3(-2.6, 0.05, 2.0), PI, false)
	var cry_main_chest := _chest(c2, "Chest_CrystalMainSilver", _p(-43.0, -43.5), 30, true, "Rương Sảnh Tây Pha Lê", true, [], "", "silver")
	_set_nodepath_array(cry_main, "reward_gates", [cry_main_chest])

	var cry_patrol := _group(c2, "CorridorPatrol_Crystal")
	_enemy(cry_patrol, E_LODESTONE, _p(-32.0, -56.0, 0.05), PI, true)

	var cry_elite := _arena(c2, "Arena_Crystal_Elite", _p(-63.0, -61.0), 8.5, "Phòng Tinh Anh Hang Pha Lê", 1)
	var w1_ce := cry_elite.get_node("Wave1")
	_enemy(w1_ce, E_CRYSTAL_GOLEM, Vector3(-1.5, 0.05, 0.0), PI * 0.5, false)
	_enemy(w1_ce, E_PRISM_TORTOISE, Vector3(1.5, 0.05, -2.0), 0.0, false)
	_enemy(w1_ce, E_MENHIR, Vector3(1.5, 0.05, 2.0), PI, false)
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

	# Nhánh Đông -> Bệ Nâng Bánh Răng -> Phòng Lõi Cộng Hưởng (y=11m, tia pha lê → cổng ra + rương)
	var c2_lift := _forge_lift(c2, "Crystal_ForgeLift", Vector3(24.5, 2.70, -66.5), 0.0, 7.88, [crystal_rec], false, "Bệ Nâng Pha Lê đang khóa – giải câu đố 3 trụ pha lê trước!")
	c2_lift.set("announce_camera", false)
	_prop(c2, "ResonanceCore_Dais", CAVE_DAIS_SCENE, Vector3(35.0, 11.0, -78.0), 0.0, Vector3(1.5, 1.0, 1.5))
	_prop(c2, "ResonanceCore_Brazier_NW", CAVE_BRAZIER_SCENE, _p(29.0, -84.5), 0.0)
	_prop(c2, "ResonanceCore_Brazier_NE", CAVE_BRAZIER_SCENE, _p(43.0, -84.0), 0.0)
	_prop(c2, "ResonanceCore_Brazier_SW", FIRE_BRAZIER_SCENE, _p(30.5, -70.5), 0.0)
	_prop(c2, "ResonanceCore_Brazier_SE", FIRE_BRAZIER_SCENE, _p(40.5, -71.5), 0.0)
	_prop(c2, "ResonanceCore_Crystal_N", CAVE_CRYSTAL_CLUSTER_SCENE, _p(36.0, -86.0), 15.0)
	_prop(c2, "ResonanceCore_Crystal_S", CAVE_CRYSTAL_CLUSTER_SCENE, _p(43.5, -73.5), -155.0)
	var res_guards := _group(c2, "ResonanceCore_Guards")
	_enemy(res_guards, E_PANGOLIN, _p(32.0, -75.0, 0.05), -PI * 0.25, true)
	_enemy(res_guards, E_BEAST, _p(39.0, -81.0, 0.05), -PI * 0.75, true)

	# Lõi Cộng Hưởng: 2 trụ pha lê, mỗi cú Quạt xoay 90° (chỉ Bắc / Tây / Nam / Đông) – emitter (90° Tây) 2 nhát -> 270° (Đông); reflector (0° Bắc) 2 nhát -> 180° (Nam) vào Bệ Thu
	_hint_stone(c2, "Hint_CoreBeam", _p(27.0, -73.0),
		"Lõi Cộng Hưởng: Đập Búa xoay trụ phát và trụ phản chiếu, dẫn tia sáng vào Bệ Thu để mở cổng ra!")
	var core_emit := CRYSTAL_REFLECTOR_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as StaticBody3D
	core_emit.name = "CoreBeamEmitter"
	core_emit.position = _p(30.5, -82.0, 0.10)
	core_emit.set("is_emitter", true)
	core_emit.set("beam_angle_deg", 90.0)
	core_emit.set("step_angle_deg", 90.0)
	_add(c2, core_emit)
	var core_refl := CRYSTAL_REFLECTOR_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as StaticBody3D
	core_refl.name = "CoreBeamReflector"
	core_refl.position = _p(39.5, -82.0, 0.10)
	core_refl.set("is_emitter", false)
	core_refl.set("beam_angle_deg", 0.0)
	core_refl.set("step_angle_deg", 90.0)
	_add(c2, core_refl)
	var core_recv := CRYSTAL_RECEIVER_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as StaticBody3D
	core_recv.name = "CoreBeamReceiver"
	core_recv.position = _p(39.5, -74.0, 0.10)
	_add(c2, core_recv)

	var core_exit_gate := _rune_gate(c2, "CoreExitRuneGate", _p(48.5, -78.0), PI * 0.5, [core_recv], true)
	core_exit_gate.scale = Vector3(0.85, 0.90, 0.85)
	# Rương đặt giữa bệ đá phát sáng (tâm phòng, ngoài đường tia) – trước đây ở góc Đông Bắc sau trụ cổng ra, khó thấy
	_chest(c2, "Chest_ResonanceCore", _p(35.0, -78.0, 0.10), 40, true, "Kho Báu Lõi Núi", true, [core_recv], "Xoay 2 trụ pha lê bằng Quạt dẫn tia sáng vào Bệ Thu!", "gold")

	# =================================================================
	# HANG 3: HẦM MỎ DUNG NHAM LÕI ĐỈNH (x ~ +155, 6 khoang – chuỗi lửa lò rèn: Quạt truyền lửa nguồn → A → B)
	# =================================================================
	var c3 := _group(gp, "Cave3_MagmaMine")
	_prop(c3, "MagmaCave_Brazier_W", FIRE_BRAZIER_SCENE, _p(152.6, -31.5), 0.0)
	_prop(c3, "MagmaCave_Brazier_E", FIRE_BRAZIER_SCENE, _p(157.4, -31.5), 0.0)
	_prop(c3, "MagmaCave_Timber_East", CAVE_TIMBER_FRAME_SCENE, _p(173.0, -66.0), 90.0)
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
		"Mỏ Dung Nham Lõi Đỉnh: Tiến sang Đông hạ cầu bản lề sang bờ Tây phá đá nứt chặn ray, rồi phóng Xe Goòng mở Bệ Nâng lên Lõi Đỉnh – dùng Quạt phụt lửa từ lò đang cháy để thắp 2 lò rèn mở lối ra. Bắn hạ Bia Súng qua khe dung nham phía Bắc-Tây để mở phòng Tinh Anh!")

	# Nhánh Đông (Bắt buộc): Arena_Magma_Main + Cầu Bản Lề vượt dung nham (z=-84.5) → bờ Tây: Đá Nứt chặn ray + Xe Goòng (ray dọc x=179.2)
	var m3_main := _arena(c3, "Arena_Magma_Main", _p(190.0, -66.0), 9.2, "Lò Đúc Nham Thạch Đông")
	var w1_m3m := m3_main.get_node("Wave1")
	_enemy(w1_m3m, E_EMBER, Vector3(-2.5, 0.05, -2.0), 0.0, false)
	_enemy(w1_m3m, E_BEAST, Vector3(2.5, 0.05, -2.0), 0.0, false)
	_enemy(w1_m3m, E_MOLE, Vector3(0.0, 0.05, 2.5), PI, false)
	var w2_m3m := m3_main.get_node("Wave2")
	_enemy(w2_m3m, E_LAVA_GOLEM, Vector3(0.0, 0.05, -1.8), 0.0, false)
	_enemy(w2_m3m, E_LODESTONE, Vector3(-2.8, 0.05, 2.0), PI, false)
	var m3_main_chest := _chest(c3, "Chest_MagmaMainSilver", _p(198.0, -66.0), 35, true, "Rương Lò Nham Thạch", true, [], "", "silver")
	_set_nodepath_array(m3_main, "reward_gates", [m3_main_chest])

	_prop(c3, "MagmaCave_Timber_Cart", CAVE_TIMBER_FRAME_SCENE, _p(201.2, -78.0), 0.0)
	_lava_hazard(c3, "LavaHazardZone_CaveMagmaRay", Vector3(190.5, 1.35, -90.0), Vector3(15.0, 1.7, 24.0), _p(202.0, -88.0))
	# Cầu bản lề ×1,3, 2 nhịp: bản lề ở mép bờ Tây (x ≈ 183), mặt cầu vươn ~16,1 m tới bờ Đông (x ≈ 199); đá chêm
	# nằm ở bờ Đông (đứng bờ Đông đập Búa), dựng 9° cho đầu cầu tì lên đá chêm.
	var m3_rail_ramp := _hinged_ramp(c3, "Magma_RailRamp", Vector3(186.67, 3.0, -84.5), -PI * 0.5, Vector3.ONE * 1.3, 9.0, 0.0)
	m3_rail_ramp.set("announce_camera", false)
	m3_rail_ramp.set("deck_segments", 2)
	# Đường ray nằm TRỌN trên bờ Tây, chạy lên Bắc (không vắt qua dung nham): qua cầu → đập đá nứt → phóng xe tại chỗ.
	# Đá cách xe 5,6 m: xe bật lùi (2,8 m) dừng ngay trước mặt đá; đá vỡ thì xe chạy 6,75 m vào bệ chốt.
	var m3_track_boulder := _cracked_boulder(c3, "Magma_TrackBoulder", _p(179.2, -93.2), 0.0)
	m3_track_boulder.set("hint_text", "Tảng đá nứt chặn đường ray – đập Búa phá đá để xe goòng chạy qua!")
	var m3_cart := _minecart_puzzle(c3, "Magma_Minecart", Vector3(179.2, 3.0, -87.6), 0.0, 6.75, [m3_track_boulder])
	m3_cart.set("blocked_hint", "Tảng đá nứt phía trước đang chặn ray – hãy phá đá trước!")

	# Nhánh Tây (Phụ): Khe dung nham 3m + Bia Súng -> MagmaCave_InnerGate -> Arena_Magma_Elite
	_lava_hazard(c3, "LavaHazardZone_GunSlot", Vector3(144.5, 1.35, -71.5), Vector3(8.5, 1.7, 2.8), _p(144.5, -66.5))
	var mm_target := _weapon_switch(c3, "MagmaCave_GunTarget", _p(144.5, -74.8), 2, &"Gun", 0.0)
	mm_target.rotation.y = 0.0
	var mm_gate := _rune_gate(c3, "MagmaCave_InnerGate", _p(135.5, -66.0), PI * 0.5, [mm_target], true)
	mm_gate.scale = Vector3(0.85, 0.90, 0.85)
	_prop(c3, "MagmaCave_Timber_West", CAVE_TIMBER_FRAME_SCENE, _p(139.0, -66.0), 90.0)
	_prop(c3, "MagmaCave_DeepDais", CAVE_DAIS_SCENE, _p(114.0, -66.0), 0.0)
	_prop(c3, "MagmaCave_DeepBrazier_N", CAVE_BRAZIER_SCENE, _p(113.0, -70.5), 0.0)
	_prop(c3, "MagmaCave_DeepBrazier_S", CAVE_BRAZIER_SCENE, _p(113.0, -61.5), 0.0)
	var magma_elite := _arena(c3, "Arena_Magma_Elite", _p(119.0, -66.0), 8.5, "Phòng Tinh Anh Mỏ Dung Nham", 1)
	var w1_mme := magma_elite.get_node("Wave1")
	_enemy(w1_mme, E_LAVA_GOLEM, Vector3(-1.5, 0.05, 0.0), PI * 0.5, false)
	_enemy(w1_mme, E_EMBER, Vector3(1.5, 0.05, -2.0), 0.0, false)
	_enemy(w1_mme, E_SPIKE_ROLLER, Vector3(1.5, 0.05, 2.0), PI, false)
	var mm_gold := _chest(c3, "Chest_MagmaEliteGold", _p(112.0, -66.0, 0.10), 45, true, "Kho Báu Tinh Anh Dung Nham", true, [], "", "gold")
	_set_nodepath_array(magma_elite, "reward_gates", [mm_gold])

	# Bệ Nâng lên Lõi Đỉnh (y=3m -> y=9m) + câu đố lò rèn
	var m3_lift := _forge_lift(c3, "Magma_ForgeLift", Vector3(155.0, 2.70, -82.5), 0.0, 5.88, [m3_cart], false, "Bệ Nâng Lõi Đỉnh đang khóa – phóng Xe Goòng ở nhánh Đông để kích hoạt!")
	_prop(c3, "MagmaCore_Dais", CAVE_DAIS_SCENE, Vector3(161.0, 9.0, -100.5), 0.0, Vector3(0.75, 1.0, 0.75))
	# Không đặt lò / chậu lửa trang trí trên sàn câu đố – dễ nhầm với lò WindFlameBrazier tương tác được.
	# Lõi Nhiệt Đỉnh: lửa phụt hình quạt (jet_mode). Source cháy sẵn; 2 trụ đá chắn đường thẳng Source → ForgeA
	# và ForgeA → ForgeB, nên phải vòng qua lò trung gian: Source → Relay1 → ForgeA → Relay2 → ForgeB.
	# Decoy: lò mồi trong tầm của Source, thắp được nhưng không dẫn tới đâu.
	_hint_stone(c3, "Hint_CoreFlame", _p(151.5, -89.5),
		"Lõi Nhiệt Đỉnh: Quạt vào lò đang cháy – lửa phụt theo hướng em nhìn. Trụ đá chắn lửa: tìm lò trung gian để vòng qua!")
	_core_flame(c3, "CoreFlame_Source", 147.5, -100.0, true)
	_core_flame(c3, "CoreFlame_Relay1", 150.5, -104.5)
	var cf_a := _core_flame(c3, "CoreFlame_ForgeA", 153.0, -100.0)
	_core_flame(c3, "CoreFlame_Relay2", 157.0, -101.5)
	var cf_b := _core_flame(c3, "CoreFlame_ForgeB", 157.5, -96.5)
	_core_flame(c3, "CoreFlame_Decoy", 149.0, -94.5)
	_flame_pillar(c3, "CoreFlame_Pillar_1", 150.3, -100.0)   # chắn Source → ForgeA
	_flame_pillar(c3, "CoreFlame_Pillar_2", 155.3, -98.2)    # chắn ForgeA → ForgeB

	var magma_exit_gate := _rune_gate(c3, "MagmaExitRuneGate", _p(168.0, -96.0), PI * 0.5, [cf_a, cf_b], true)
	magma_exit_gate.scale = Vector3(0.85, 0.90, 0.85)
	_chest(c3, "Chest_MagmaCore", _p(161.0, -101.0), 40, true, "Kho Báu Lõi Dung Nham", true, [cf_a, cf_b], "Phụt lửa Quạt thắp cả 2 lò rèn!", "gold")

	# =================================================================
	# HANG 4: HẦM THỢ RÈN SECRET 01 (-165, +72) (+20% & tuần tra bảo vệ)
	# =================================================================
	var c4 := _group(gp, "Cave4_Secret01")
	# Không có checkpoint trong hang: điểm lưu vẫn là checkpoint ngoài sân, ra khỏi hang không bị "lùi" tiến trình
	_prop(c4, "Secret01_Timber_1", CAVE_TIMBER_FRAME_SCENE, _p(-165.0, 72.0), 0.0)
	_prop(c4, "Secret01_Minecart", CAVE_MINECART_SCENE, _pf(-159.0, 81.2, 1.9), -35.0)

	# Bãi Thử Búa (bãi quái duy nhất): quái cơ bản của map Núi lẫn quái khắc chế vũ khí khác (Tê tê cuộn – vảy chặn
	# đòn, Golem pha lê – giáp đá) → phải đổi sang Búa
	_hint_stone(c4, "Hint_Secret01_Hammer", _pf(-170.5, 79.5, 0.9),
		"Tê tê cuộn tròn và Golem pha lê bọc giáp: Kiếm, Quạt, Súng chỉ gây rất ít sát thương. Nhấn 4 cầm Búa – Búa lật ngửa Tê tê và mài vỡ giáp Golem!")
	var s1_arena := _arena(c4, "Arena_Secret01_Hammer", _p(-165.0, 58.0), 9.5, "Bãi Thử Búa")
	var s1_w1 := s1_arena.get_node("Wave1")
	_enemy(s1_w1, E_BAT, Vector3(-3.5, 1.6, -3.0), 0.0, false)
	_enemy(s1_w1, E_BAT, Vector3(3.5, 1.6, -3.0), 0.0, false)
	_enemy(s1_w1, E_PANGOLIN, Vector3(0.0, 0.05, -2.5), 0.0, false)
	var s1_w2 := s1_arena.get_node("Wave2")
	_enemy(s1_w2, E_CRYSTAL_GOLEM, Vector3(0.0, 0.05, -4.0), 0.0, false)
	_enemy(s1_w2, E_PANGOLIN, Vector3(-4.0, 0.05, 1.5), 0.0, false)
	_enemy(s1_w2, E_MOLE, Vector3(4.0, 0.05, 1.5), 0.0, false)
	_prop(c4, "Secret01_Brazier_ArenaW", FIRE_BRAZIER_SCENE, _pf(-175.0, 52.0, 1.1), 0.0)
	_prop(c4, "Secret01_Brazier_ArenaE", FIRE_BRAZIER_SCENE, _pf(-155.0, 52.0, 1.1), 0.0)
	# thắng bãi → cổng đá vào Hầm Kho Báu mở
	var s1_gate := _rune_gate(c4, "Secret01_Gate", _p(-165.0, 43.0), 0.0, [s1_arena], true)
	s1_gate.scale = Vector3(0.85, 0.90, 0.85)

	# Hầm Kho Báu: cụm 3 Cọc Cộng Hưởng (luật của 3 Ấn Ký) – cả 3 cọc sáng cùng lúc thì rương mở
	_hint_stone(c4, "Hint_Secret01_Stakes", _pf(-158.5, 35.5, 0.9),
		"Cọc Cộng Hưởng: đập Búa vào cọc – cọc sáng 6 giây. Làm cả 3 cọc cùng sáng (hoặc giữ chuột tụ lực đập trúng cả 3) để mở rương!")
	var st_a := _resonance_stake(c4, "Secret01_Stake_A", _p(-165.0, 35.4))
	var st_b := _resonance_stake(c4, "Secret01_Stake_B", _p(-167.7, 31.0))
	var st_c := _resonance_stake(c4, "Secret01_Stake_C", _p(-162.3, 31.0))
	var stakes := [st_a, st_b, st_c]
	for s in stakes:
		var others := []
		for o in stakes:
			if o != s:
				others.append(o)
		_set_nodepath_array(s, "latch_partners", others)
	_prop(c4, "Secret01_Dais", CAVE_DAIS_SCENE, _p(-165.0, 26.0), 0.0)
	_prop(c4, "Secret01_Brazier_L", CAVE_BRAZIER_SCENE, _pf(-169.5, 25.5, 1.0), 0.0)
	_prop(c4, "Secret01_Brazier_R", CAVE_BRAZIER_SCENE, _pf(-160.5, 25.5, 1.0), 0.0)
	_chest(c4, "Chest_Secret01", _p(-165.0, 25.5, 0.10), 45, true, "Kho Báu Hầm Thợ Rèn", true, stakes,
		"Làm cả 3 Cọc Cộng Hưởng cùng sáng để mở rương!", "gold")
	_seed(c4, "Seed_Secret01", _p(-162.5, 25.5, 0.10))

	# =================================================================
	# HANG 5: HANG NHỎ THÁC NƯỚC (-55, +72, +25% & Arena canh rương)
	# =================================================================
	var c5 := _group(gp, "Cave5_PocketWaterfall")
	_water_hazard(c5, "WaterHazard_PocketWF", Vector3(-64.2, 0.17, 70.0), Vector3(5.0, 4.7, 14.5), _p(-57.0, 70.0))
	_prop(c5, "PocketWF_Crystal_1", CAVE_CRYSTAL_CLUSTER_SCENE, _p(-46.5, 65.5), 35.0)
	_prop(c5, "PocketWF_Crystal_2", CAVE_CRYSTAL_CLUSTER_SCENE, _p(-58.5, 62.5), -25.0)
	_prop(c5, "PocketWF_Brazier_W", FIRE_BRAZIER_SCENE, _p(-59.8, 74.0), 0.0)
	_prop(c5, "PocketWF_Brazier_E", FIRE_BRAZIER_SCENE, _p(-49.8, 74.0), 0.0)
	_prop(c5, "PocketWF_Slate", SLATE_BOULDER_SCENE, _p(-45.5, 72.0), 15.0, Vector3.ONE * 0.85)
	var wf_arena := _arena(c5, "Arena_PocketWaterfall", _p(-52.5, 70.5), 8.2, "Ổ Quái Hang Thác Nước", 1)
	var w1_wf := wf_arena.get_node("Wave1")
	_enemy(w1_wf, E_BAT, Vector3(-2.4, 1.6, -2.0), 0.0, false)
	_enemy(w1_wf, E_BAT, Vector3(2.4, 1.6, -2.0), 0.0, false)
	_enemy(w1_wf, E_SPIKE_ROLLER, Vector3(-2.0, 0.05, 2.0), PI, false)
	_enemy(w1_wf, E_BEAST, Vector3(2.2, 0.05, 2.2), PI, false)
	var wf_chest := _chest(c5, "Chest_PocketWaterfall", _p(-52.5, 62.5), 35, true, "Rương Hang Thác Nước", true, [], "", "silver")
	_set_nodepath_array(wf_arena, "reward_gates", [wf_chest])
	_amber(c5, "Amber_PocketWF_1", _p(-57.0, 72.0), 10)
	_amber(c5, "Amber_PocketWF_2", _p(-48.0, 72.0), 10)

	# =================================================================
	# HANG 6: HANG NHỎ VÁCH GIỮA (+55, +72, +25% & Arena canh rương)
	# =================================================================
	var c6 := _group(gp, "Cave6_PocketMidCliff")
	_prop(c6, "PocketMC_Minecart", CAVE_MINECART_SCENE, _p(62.5, 72.0), 40.0)
	_prop(c6, "PocketMC_Crystal_1", CAVE_CRYSTAL_CLUSTER_SCENE, _p(46.5, 64.5), -30.0)
	_prop(c6, "PocketMC_Crystal_2", CAVE_CRYSTAL_CLUSTER_SCENE, _p(63.0, 64.0), 40.0)
	_prop(c6, "PocketMC_Brazier_W", FIRE_BRAZIER_SCENE, _p(49.5, 74.0), 0.0)
	_prop(c6, "PocketMC_Brazier_E", FIRE_BRAZIER_SCENE, _p(60.5, 74.0), 0.0)
	var mc_arena := _arena(c6, "Arena_PocketMidCliff", _p(55.0, 70.5), 8.2, "Ổ Quái Hang Vách Giữa")
	var w1_mc := mc_arena.get_node("Wave1")
	_enemy(w1_mc, E_LODESTONE, Vector3(-2.4, 0.05, -2.0), 0.0, false)
	_enemy(w1_mc, E_BAT, Vector3(2.4, 1.6, -2.0), 0.0, false)
	var w2_mc := mc_arena.get_node("Wave2")
	_enemy(w2_mc, E_MENHIR, Vector3(-2.2, 0.05, 2.0), PI, false)
	_enemy(w2_mc, E_MOLE, Vector3(2.2, 0.05, 2.0), PI, false)
	var mc_chest := _chest(c6, "Chest_PocketMidCliff", _p(55.0, 62.5), 35, true, "Rương Hang Vách Giữa", true, [], "", "silver")
	_set_nodepath_array(mc_arena, "reward_gates", [mc_chest])
	_amber(c6, "Amber_PocketMC_1", _p(49.5, 72.0), 10)
	_amber(c6, "Amber_PocketMC_2", _p(60.5, 72.0), 10)

	# =================================================================
	# HANG 7: HANG NHỎ SƯỜN NÚI LỬA (+165, +72, +25% & Arena canh rương)
	# =================================================================
	var c7 := _group(gp, "Cave7_PocketVolcano")
	_prop(c7, "PocketVL_Basalt_W", CAVE_BASALT_CLUSTER_SCENE, _p(158.0, 66.0), 15.0)
	_prop(c7, "PocketVL_Basalt_E", CAVE_BASALT_CLUSTER_SCENE, _p(173.5, 65.0), -25.0)
	_prop(c7, "PocketVL_Brazier_W", FIRE_BRAZIER_SCENE, _p(159.5, 74.0), 0.0)
	_prop(c7, "PocketVL_Brazier_E", FIRE_BRAZIER_SCENE, _p(170.5, 74.0), 0.0)
	var vl_arena := _arena(c7, "Arena_PocketVolcano", _p(165.0, 70.5), 8.2, "Ổ Quái Hang Sườn Núi Lửa")
	var w1_vl := vl_arena.get_node("Wave1")
	_enemy(w1_vl, E_EMBER, Vector3(-2.5, 0.05, -2.0), 0.0, false)
	_enemy(w1_vl, E_BEAST, Vector3(2.5, 0.05, -2.0), 0.0, false)
	var w2_vl := vl_arena.get_node("Wave2")
	_enemy(w2_vl, E_LAVA_GOLEM, Vector3(0.0, 0.05, -1.5), 0.0, false)
	_enemy(w2_vl, E_PANGOLIN, Vector3(0.0, 0.05, 2.5), PI, false)
	var vl_chest := _chest(c7, "Chest_PocketVolcano", _p(165.0, 62.5), 40, true, "Rương Hang Núi Lửa", true, [], "", "gold")
	_set_nodepath_array(vl_arena, "reward_gates", [vl_chest])
	_amber(c7, "Amber_PocketVL_1", _p(159.5, 72.0), 10)
	_amber(c7, "Amber_PocketVL_2", _p(170.5, 72.0), 10)

	_set_owner_recursive(gp, _root)
	_build_cave_decor()


func _build_cave_decor() -> void:
	var dc := _group(_root, "CaveDecor")

	# --- Hang 1: Mỏ Đá Cổ ---
	var d1 := _group(dc, "Decor_Cave1")
	_decor_prop(d1, "Dais_Hub", CAVE_DAIS_SCENE, -160.0, -54.0, 0.0, 1.15)
	_decor_prop(d1, "Scaffold_HubNW", MINING_SCAFFOLD_SCENE, -166.5, -62.5, -20.0, 0.95)
	_decor_prop(d1, "Scaffold_CartN", MINING_SCAFFOLD_SCENE, -124.0, -84.5, 180.0, 0.95)
	_decor_prop(d1, "Crates_HubSE", RUINED_CRATES_SCENE, -151.0, -47.0, 25.0)
	_decor_prop(d1, "Barrels_EastN", BARREL_STACK_SCENE, -126.0, -45.5, 15.0)
	_decor_prop(d1, "CartSup_CartE", CART_SUPPLIES_SCENE, -114.5, -76.5, -90.0)
	_decor_prop(d1, "Brazier_HubW", FIRE_BRAZIER_SCENE, -168.5, -52.0, 0.0)
	_decor_prop(d1, "Brazier_HubN", FIRE_BRAZIER_SCENE, -157.0, -64.0, 0.0)
	_decor_prop(d1, "Brazier_CartN", FIRE_BRAZIER_SCENE, -128.5, -83.5, 0.0)
	_decor_prop(d1, "Fern_Stream1", FERN_SCENE, -172.0, -58.0, 20.0, 1.1)
	_decor_prop(d1, "Fern_Stream2", FERN_SCENE, -191.0, -51.6, -40.0, 1.0)
	_decor_prop(d1, "Pebble_Stream1", PEBBLE_A_SCENE, -172.0, -56.0, 45.0, 1.1)

	# --- Hang 2: Hang Pha Lê & Lõi Cộng Hưởng ---
	var d2 := _group(dc, "Decor_Cave2")
	_decor_prop(d2, "Dais_Hub", CAVE_DAIS_SCENE, 4.5, -58.5, 0.0, 1.15)
	_decor_prop(d2, "Dais_Secret03", CAVE_DAIS_SCENE, -63.0, -81.5, 0.0, 0.95)
	_decor_prop(d2, "Crystal_EntryW", CAVE_CRYSTAL_CLUSTER_SCENE, -9.5, -36.5, 35.0, 1.1)
	_decor_prop(d2, "Crystal_HubNE", CAVE_CRYSTAL_CLUSTER_SCENE, 13.0, -52.5, -20.0, 1.15)
	_decor_prop(d2, "Crystal_WestGalN", CAVE_CRYSTAL_CLUSTER_SCENE, -24.5, -71.0, 25.0, 1.2)
	_decor_prop(d2, "Crystal_WestArenaN", CAVE_CRYSTAL_CLUSTER_SCENE, -48.5, -43.5, -35.0, 1.1)
	_decor_prop(d2, "Crystal_WestArenaNW", CAVE_CRYSTAL_CLUSTER_SCENE, -36.5, -43.0, 50.0, 0.95)
	_decor_prop(d2, "Crystal_EliteN", CAVE_CRYSTAL_CLUSTER_SCENE, -63.0, -52.5, 10.0, 1.15)
	_decor_prop(d2, "Crystal_CoreNE", CAVE_CRYSTAL_CLUSTER_SCENE, 46.0, -85.5, -45.0, 1.2)
	_decor_prop(d2, "Brazier_Tunnel", FIRE_BRAZIER_SCENE, -13.5, -34.5, 0.0)
	_decor_prop(d2, "Brazier_Vault", FIRE_BRAZIER_SCENE, 12.5, -62.5, 0.0)
	_decor_prop(d2, "Brazier_WestGal", FIRE_BRAZIER_SCENE, -19.5, -62.0, 0.0)
	_decor_prop(d2, "Amethyst_Mid1", MUSHROOM_AMETHYST_SCENE, -2.5, -49.5, 10.0, 0.95)
	_decor_prop(d2, "Amethyst_Mid2", MUSHROOM_AMETHYST_SCENE, -2.5, -63.0, 95.0, 0.90)
	_decor_prop(d2, "Amethyst_West", MUSHROOM_AMETHYST_SCENE, -20.0, -56.5, -40.0, 0.95)
	_decor_prop(d2, "Fern_Cry1", FERN_SCENE, -3.0, -47.0, 30.0, 1.0)
	_decor_prop(d2, "Pebble_Cry1", PEBBLE_B_SCENE, 2.5, -46.5, 12.0, 1.1)

	# --- Hang 3: Mỏ Dung Nham Lõi Đỉnh ---
	var d3 := _group(dc, "Decor_Cave3")
	_decor_prop(d3, "Dais_Hub", CAVE_DAIS_SCENE, 155.0, -66.0, 0.0, 1.15)
	_decor_prop(d3, "Basalt_HubNW", CAVE_BASALT_CLUSTER_SCENE, 149.0, -75.0, 45.0, 1.1)
	_decor_prop(d3, "Basalt_EastN", CAVE_BASALT_CLUSTER_SCENE, 188.0, -57.0, -30.0, 1.15)
	_decor_prop(d3, "Basalt_CartW", CAVE_BASALT_CLUSTER_SCENE, 180.5, -97.5, 25.0, 1.15)
	_decor_prop(d3, "Basalt_CoreNE", CAVE_BASALT_CLUSTER_SCENE, 163.5, -104.0, -40.0, 1.2)
	_decor_prop(d3, "Scaffold_HubE", MINING_SCAFFOLD_SCENE, 165.5, -69.0, -90.0, 0.95)
	_decor_prop(d3, "Crates_HubN", RUINED_CRATES_SCENE, 161.0, -74.5, 15.0)
	_decor_prop(d3, "Supply_Cart", SUPPLY_PILE_SCENE, 204.0, -91.0, -35.0)
	_decor_prop(d3, "Brazier_GunSlotW", FIRE_BRAZIER_SCENE, 142.2, -67.5, 0.0)
	_decor_prop(d3, "Brazier_GunSlotE", FIRE_BRAZIER_SCENE, 146.8, -67.5, 0.0)
	_decor_prop(d3, "Brazier_EastEntry", FIRE_BRAZIER_SCENE, 178.0, -62.5, 0.0)
	_decor_prop(d3, "Brazier_ParkourN", FIRE_BRAZIER_SCENE, 152.0, -58.5, 0.0)

	# --- Hang 4..7: Hang Phụ ---
	var d4 := _group(dc, "Decor_Cave4_7")
	# đồ Hầm Thợ Rèn: đặt ở chỗ sàn phẳng gần nhất (_floor_spot) – không lẹm vào vách / đứng trên gờ
	for s01 in [["Cart_S01", CART_SUPPLIES_SCENE, -175.0, 63.0, 35.0, 1.0, 1.7],
			["Barrels_S01", BARREL_STACK_SCENE, -155.0, 63.0, -35.0, 1.0, 1.3],
			["Fern_S01_1", FERN_SCENE, -172.5, 66.0, 15.0, 1.05, 0.8],
			["Fern_S01_2", FERN_SCENE, -158.0, 66.5, -45.0, 1.0, 0.8]]:
		var fs := _floor_spot(float(s01[2]), float(s01[3]), float(s01[6]))
		_decor_prop(d4, String(s01[0]), s01[1], fs.x, fs.y, float(s01[4]), float(s01[5]))

	_decor_prop(d4, "Dais_WF", CAVE_DAIS_SCENE, -52.5, 62.5, 0.0, 0.85)
	_decor_prop(d4, "Brazier_WF_StepW", FIRE_BRAZIER_SCENE, -55.5, 67.0, 0.0)
	_decor_prop(d4, "Brazier_WF_StepE", FIRE_BRAZIER_SCENE, -49.5, 67.0, 0.0)
	_decor_prop(d4, "Reeds_WF_1", REEDS_SCENE, -60.5, 67.5, 10.0, 1.15)
	_decor_prop(d4, "Reeds_WF_2", REEDS_SCENE, -60.5, 73.5, -30.0, 1.1)
	_decor_prop(d4, "Fern_WF_1", FERN_SCENE, -59.5, 70.5, 45.0, 1.05)
	_decor_prop(d4, "Amethyst_WF", MUSHROOM_AMETHYST_SCENE, -58.5, 66.0, 0.0, 0.9)

	_decor_prop(d4, "Dais_MC", CAVE_DAIS_SCENE, 55.0, 62.5, 0.0, 0.85)
	_decor_prop(d4, "Brazier_MC_StepW", FIRE_BRAZIER_SCENE, 51.8, 67.0, 0.0)
	_decor_prop(d4, "Brazier_MC_StepE", FIRE_BRAZIER_SCENE, 58.2, 67.0, 0.0)
	_decor_prop(d4, "Crates_MC", RUINED_CRATES_SCENE, 46.5, 71.5, 25.0)
	_decor_prop(d4, "Supply_MC", SUPPLY_PILE_SCENE, 61.5, 67.5, -35.0)

	_decor_prop(d4, "Dais_VL", CAVE_DAIS_SCENE, 165.0, 62.5, 0.0, 0.85)
	_decor_prop(d4, "Brazier_VL_StepW", FIRE_BRAZIER_SCENE, 161.8, 67.0, 0.0)
	_decor_prop(d4, "Brazier_VL_StepE", FIRE_BRAZIER_SCENE, 168.2, 67.0, 0.0)
	_decor_prop(d4, "Barrels_VL", BARREL_STACK_SCENE, 156.5, 71.5, 20.0)
	_decor_prop(d4, "Slate_VL", SLATE_BOULDER_SCENE, 173.5, 72.0, -30.0, 0.8)

	_set_owner_recursive(dc, _root)


func _decor_prop(parent: Node, prop_name: String, scene: PackedScene, x: float, z: float, rot_y_deg: float = 0.0, sc: float = 1.0) -> Node3D:
	var i := clampi(roundi((x - OX) / FS), 0, FW - 1)
	var j := clampi(roundi((z - OZ) / FS), 0, FD - 1)
	if _fk[j * FW + i] != K_GROUND:
		return null
	var ty := _terrain_h(x, z)
	if ty <= VOID_Y + 0.5:
		return null
	return _prop(parent, prop_name, scene, Vector3(x, ty, z), rot_y_deg, Vector3.ONE * sc)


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
		["L_Mine1_Cart", Vector3(-124.0, 9.0, -76.5), Color(1.0, 0.78, 0.45), 2.2, 24.0],
		["L_C2_WestGal", Vector3(-21.5, 9.0, -59.5), Color(0.45, 0.90, 1.0), 2.3, 24.0],
		["L_C2_Lift", Vector3(24.5, 9.0, -64.0), Color(0.48, 0.92, 1.0), 2.2, 22.0],
		["L_M3_Cart", Vector3(190.5, 9.0, -90.0), Color(1.0, 0.52, 0.22), 2.4, 24.0],
		["L_M3_Parkour", Vector3(155.0, 8.5, -50.5), Color(1.0, 0.48, 0.18), 2.5, 22.0],
		["L_S01", Vector3(-165.0, 8.5, 78.0), Color(1.0, 0.76, 0.42), 2.2, 20.0],
		["L_S01_Arena", Vector3(-165.0, 9.5, 58.0), Color(1.0, 0.72, 0.40), 2.6, 28.0],
		["L_S01_Vault", Vector3(-165.0, 8.5, 31.0), Color(1.0, 0.70, 0.36), 2.4, 22.0],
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
	_add(_root, hud)

	var game_hud: Control = HUD_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	game_hud.name = "GameHud"
	_add(hud, game_hud)

	var host := Node.new()
	host.name = "HudHost"
	host.set_script(S_HUD_HOST)
	host.set("hud", game_hud)
	_add(_root, host)

	var player: Node3D = S_PLAYER.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	player.name = "Player"
	player.position = spawn.position
	player.set("max_health", 100)
	player.set("show_passive_hud", false)
	_add(_root, player)

	_root.set("player", player)
	_root.set("spawn_point", spawn)
	host.set("player", player)


# =====================================================================
# Terrain & Geometry Helpers
# =====================================================================

func _p(x: float, z: float, dy: float = 0.0) -> Vector3:
	return Vector3(x, _terrain_h(x, z) + dy, z)


## Chỗ sàn phẳng gần (x, z) nhất: tâm ở mặt sàn thấp nhất quanh đó (không đứng trên gờ vách) và cả vòng bán kính
## `clear` không chạm vách (đồ không lẹm vào đá). Tìm theo vòng tròn nở dần ≤ 6 m; không thấy thì giữ chỗ cũ.
func _floor_spot(x: float, z: float, clear: float = 1.2) -> Vector2:
	var floor_y := INF
	for dx in range(-6, 7, 2):
		for dz in range(-6, 7, 2):
			var fh := _terrain_h(x + dx, z + dz)
			if fh > VOID_Y + 0.5:
				floor_y = minf(floor_y, fh)
	var rad := 0.0
	while rad <= 6.0:
		var steps := maxi(1, int(rad * 4.0))
		for k in steps:
			var a := TAU * float(k) / float(steps)
			var cx := x + cos(a) * rad
			var cz := z + sin(a) * rad
			if _flat_disc(cx, cz, clear, floor_y):
				return Vector2(cx, cz)
		rad += 0.5
	return Vector2(x, z)


func _flat_disc(cx: float, cz: float, clear: float, floor_y: float) -> bool:
	if absf(_terrain_h(cx, cz) - floor_y) > 0.06:
		return false
	for ring in [clear * 0.5, clear]:
		for k in 12:
			var a := TAU * float(k) / 12.0
			if absf(_terrain_h(cx + cos(a) * ring, cz + sin(a) * ring) - floor_y) > 0.06:
				return false
	return true


## _p tại chỗ sàn phẳng gần nhất (đồ trang trí sát vách hang)
func _pf(x: float, z: float, clear: float = 1.2, dy: float = 0.0) -> Vector3:
	var s := _floor_spot(x, z, clear)
	return _p(s.x, s.y, dy)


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


func _add_masked_stream_mesh(
	g: Node3D, s_name: String,
	x0: float, x1: float, z0: float, z1: float, y_surf: float,
	mat: ShaderMaterial, flow_along_x: bool, target_kind: int
) -> void:
	var i0_inner := clampi(floori((minf(x0, x1) - OX) / FS), 0, FW - 2)
	var i1_inner := clampi(ceili((maxf(x0, x1) - OX) / FS), i0_inner + 1, FW - 1)
	var j0_inner := clampi(floori((minf(z0, z1) - OZ) / FS), 0, FD - 2)
	var j1_inner := clampi(ceili((maxf(z0, z1) - OZ) / FS), j0_inner + 1, FD - 1)

	var i0 := maxi(0, i0_inner - 1)
	var i1 := mini(FW - 1, i1_inner + 1)
	var j0 := maxi(0, j0_inner - 1)
	var j1 := mini(FD - 1, j1_inner + 1)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var min_x := INF
	var max_x := -INF
	var min_z := INF
	var max_z := -INF
	var origin_x := _fx(i0)
	var origin_z := _fz(j0)
	var quads := 0

	for j in range(j0, j1):
		for i in range(i0, i1):
			var k00 := j * FW + i
			var k10 := k00 + 1
			var k01 := k00 + FW
			var k11 := k01 + 1
			if _fk[k00] == K_VOID or _fk[k10] == K_VOID or _fk[k01] == K_VOID or _fk[k11] == K_VOID:
				continue
			var c00 := _fk[k00] == target_kind
			var c10 := _fk[k10] == target_kind
			var c01 := _fk[k01] == target_kind
			var c11 := _fk[k11] == target_kind
			if not (c00 or c10 or c01 or c11):
				continue
			var in_inner := (i >= i0_inner and i < i1_inner and j >= j0_inner and j < j1_inner)
			if not in_inner:
				if c00 and c10 and c01 and c11:
					continue
				var touches_inner := (
					(c00 and i >= i0_inner and i <= i1_inner and j >= j0_inner and j <= j1_inner)
					or (c10 and (i + 1) >= i0_inner and (i + 1) <= i1_inner and j >= j0_inner and j <= j1_inner)
					or (c01 and i >= i0_inner and i <= i1_inner and (j + 1) >= j0_inner and (j + 1) <= j1_inner)
					or (c11 and (i + 1) >= i0_inner and (i + 1) <= i1_inner and (j + 1) >= j0_inner and (j + 1) <= j1_inner)
				)
				if not touches_inner:
					continue

			var px0 := _fx(i)
			var px1 := _fx(i + 1)
			var pz0 := _fz(j)
			var pz1 := _fz(j + 1)
			min_x = minf(min_x, px0)
			max_x = maxf(max_x, px1)
			min_z = minf(min_z, pz0)
			max_z = maxf(max_z, pz1)
			var p00 := Vector3(px0, y_surf, pz0)
			var p10 := Vector3(px1, y_surf, pz0)
			var p11 := Vector3(px1, y_surf, pz1)
			var p01 := Vector3(px0, y_surf, pz1)
			for tri in [[p00, p10, p11], [p00, p11, p01]]:
				for v: Vector3 in tri:
					st.set_uv(Vector2(v.z - origin_z, v.x - origin_x) if flow_along_x else Vector2(v.x - origin_x, v.z - origin_z))
					st.add_vertex(v)
			quads += 1

	if quads == 0:
		push_warning("Masked stream '%s' has 0 quads inside cave bounds" % s_name)
		return

	st.generate_normals()
	var w := (max_z - min_z) if flow_along_x else (max_x - min_x)
	var l := (max_x - min_x) if flow_along_x else (max_z - min_z)
	mat.set_shader_parameter(&"width", maxf(0.5, w))
	mat.set_shader_parameter(&"length_m", maxf(0.5, l))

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
	hz.set("damage_amount", 0)  # nước không trừ máu, chỉ đưa về checkpoint (dung nham mới trừ)
	hz.set("safe_return_pos", safe_pos)
	hz.set("hazard_message", "Rơi xuống nước – đưa về checkpoint gần nhất!")
	hz.set("prefer_last_safe_pos", false)
	hz.set("return_to_nearest_checkpoint", true)
	hz.set("max_checkpoint_dist", 75.0)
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


## Lò lửa Quạt chế độ phụt (jet_mode) của câu đố Lõi Nhiệt Đỉnh – không nối `linked_target` / `prerequisite_brazier`.
func _core_flame(parent: Node, node_name: String, x: float, z: float, lit: bool = false) -> StaticBody3D:
	var b := WIND_FLAME_BRAZIER_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as StaticBody3D
	b.name = node_name
	b.position = _p(x, z)
	b.set("jet_mode", true)
	b.set("start_lit", lit)
	_add(parent, b)
	return b


## Trụ đá bazan chắn lửa phụt (layer 1, group `flame_blocker`): Ø ~1,6 m, cao ~3,5 m, 3 cột lục giác ghép.
func _flame_pillar(parent: Node, node_name: String, x: float, z: float) -> StaticBody3D:
	const H := 3.5
	const R := 0.8
	var body := StaticBody3D.new()
	body.name = node_name
	body.position = _p(x, z)
	body.collision_layer = 1
	body.collision_mask = 0
	body.add_to_group("flame_blocker", true)
	_add(parent, body)
	var cs := CollisionShape3D.new()
	cs.name = "Col"
	var cyl := CylinderShape3D.new()
	cyl.radius = R
	cyl.height = H
	cs.shape = cyl
	cs.position.y = H * 0.5
	_add(body, cs)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = load("res://assets/textures/mountain/cooled_basalt_albedo.png") as Texture2D
	mat.albedo_color = Color(0.46, 0.43, 0.42)
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3(0.6, 0.6, 0.6)
	mat.roughness = 0.9
	# [tên, lệch x, lệch z, bán kính, chiều cao, xoay]
	var cols := [
		["ColumnMain", 0.0, 0.0, 0.62, H, 0.0],
		["ColumnSideA", 0.36, 0.14, 0.42, H * 0.74, 0.4],
		["ColumnSideB", -0.26, 0.3, 0.38, H * 0.52, 0.9],
	]
	for c: Array in cols:
		var mi := MeshInstance3D.new()
		mi.name = String(c[0])
		var hexm := CylinderMesh.new()
		hexm.radial_segments = 6
		hexm.rings = 1
		hexm.top_radius = float(c[3]) * 0.92
		hexm.bottom_radius = float(c[3])
		hexm.height = float(c[4])
		hexm.material = mat
		mi.mesh = hexm
		mi.position = Vector3(float(c[1]), float(c[4]) * 0.5, float(c[2]))
		mi.rotation.y = float(c[5])
		_add(body, mi)
	return body


func _resonance_stake(parent: Node, node_name: String, pos: Vector3) -> StaticBody3D:
	var inst := RESONANCE_STAKE_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as StaticBody3D
	inst.name = node_name
	inst.position = pos
	inst.set("reset_time", 6.0)
	_add(parent, inst)
	return inst


func _cracked_boulder(parent: Node, node_name: String, pos: Vector3, yaw: float = 0.0) -> StaticBody3D:
	var inst := CRACKED_BOULDER_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as StaticBody3D
	inst.name = node_name
	inst.position = pos
	inst.rotation.y = yaw
	_add(parent, inst)
	return inst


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


func _arena(parent: Node, arena_name: String, pos: Vector3, radius: float, title: String, wave_count: int = 2) -> Area3D:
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
	if wave_count >= 2:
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
