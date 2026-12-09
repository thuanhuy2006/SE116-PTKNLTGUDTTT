class_name DesertRegionBuilder
extends RefCounted

## Dựng màn chơi chính thức vùng Sa Mạc: `res://levels/desert/desert_region.tscn`
## dựa trên sơ đồ 3D "Bản Đồ Hoang Mạc & Cổ Tích" (17 khu vực, 6 tuyến đường nối).
## - Quy mô: 192 × 132 ô GridMap (384 m × 264 m, rộng gấp ~3.66 lần map Rừng).
## - Độ cao địa hình: h = -1 (đáy sông/hồ) đến h = 28 (Đỉnh Vọng Cảnh cao 56 m).
## - Không sử dụng cơ chế Echo.
## - Cơ chế Ngày/Đêm chỉ kích hoạt qua 2 Trụ Nhật Nguyệt (`SunMoonTotem`) tại Hồ Ốc Đảo và Núi Đền.
## - Đại Kim Tự Tháp Khổng Lồ (64m × 56m, cao 24m, đỉnh ở y = 38m) chứa cơ quan tổng hợp cuối cùng,
##   Thang Máy Hoàng Gia đưa lên Đấu Trường Boss Cuối trên Đỉnh Kim Tự Tháp, và Cáp Trượt Cổ Đại dài 96m
##   trượt xuống Cổng Cổ Đại Tím (`LevelGoal`) để sang Map tiếp theo.

const OUTPUT := "res://levels/desert/desert_region.tscn"
const DESERT_LIB := "res://assets/meshlib/desert_library.meshlib"
const PLAYER_SCENE := "res://entities/player/player.tscn"
const SEA_SCENE := "res://entities/objects/sea_water.tscn"
const LOTUS_SCENE := "res://entities/objects/day_night_objects/lotus.tscn"

const DESERT_TREE_SCENE := "res://entities/objects/desert/desert_tree.tscn"
const PALM_SCENE := "res://entities/objects/desert/palm_tree_3d.tscn"
const SAGUARO_SCENE := "res://entities/objects/desert/cactus_saguaro.tscn"
const CLUSTER_SCENE := "res://entities/objects/desert/cactus_cluster.tscn"
const PRICKLY_SCENE := "res://entities/objects/desert/cactus_prickly.tscn"
const AGAVE_SCENE := "res://entities/objects/desert/agave_plant.tscn"
const DEAD_TREE_SCENE := "res://entities/objects/desert/dead_tree.tscn"
const STUMP_SCENE := "res://entities/objects/desert/desert_stump.tscn"
const GRASS_SCENE := "res://entities/objects/desert/desert_grass.tscn"
const TUMBLE_SCENE := "res://entities/objects/desert/tumbleweed.tscn"
const PILLAR_ROCK_SCENE := "res://entities/objects/desert/sandstone_pillar.tscn"
const BOULDER_SCENE := "res://entities/objects/desert/sandstone_boulder.tscn"
const SKULL_SCENE := "res://entities/objects/desert/desert_skull.tscn"
const RUIN_PILLAR_SCENE := "res://entities/objects/desert/ruin_pillar.tscn"

const PYRAMID_STATUE_SCENE := "res://entities/objects/desert/pyramid_statue.tscn"
const PYRAMID_TORCH_SCENE := "res://entities/objects/desert/pyramid_torch.tscn"
const PYRAMID_TRAP_SCENE := "res://entities/objects/desert/pyramid_spike_trap.tscn"
const PYRAMID_CHEST_SCENE := "res://entities/objects/desert/pyramid_chest.tscn"
const PYRAMID_SKELETON_SCENE := "res://entities/objects/desert/pyramid_skeleton.tscn"
const PYRAMID_SARCOPHAGUS_SCENE := "res://entities/objects/desert/pyramid_sarcophagus.tscn"
const PYRAMID_JARS_SCENE := "res://entities/objects/desert/pyramid_canopic_jars.tscn"

const MODULAR_HOUSE_SCENE := "res://entities/objects/desert/desert_modular_house.tscn"
const TORN_TENT_LARGE_SCENE := "res://entities/objects/desert/torn_tent_large.tscn"
const TORN_TENT_SMALL_SCENE := "res://entities/objects/desert/torn_tent_small.tscn"
const DRY_WELL_SCENE := "res://entities/objects/desert/desert_dry_well.tscn"
const RUINED_CRATES_SCENE := "res://entities/objects/desert/desert_ruined_crates.tscn"
const BROKEN_FENCE_SCENE := "res://entities/objects/desert/desert_broken_fence.tscn"
const CAMPFIRE_SCENE := "res://entities/objects/desert/desert_extinguished_campfire.tscn"
const DESTRUCTIBLE_CONTAINER_SCENE := "res://entities/objects/desert/destructible_container.tscn"
const BATTLE_REMAINS_SCENE := "res://entities/objects/desert/desert_battle_remains.tscn"

# Bộ 10 Assets Xe Kéo & Sạp Chợ Sa Mạc (Bazaar & Trading Caravan)
const CART_BARREL_SCENE := "res://entities/objects/desert/desert_cart_barrel.tscn"
const CART_SUPPLIES_SCENE := "res://entities/objects/desert/desert_cart_supplies.tscn"
const CART_EMPTY_SCENE := "res://entities/objects/desert/desert_cart_empty.tscn"
const BARREL_STACK_SCENE := "res://entities/objects/desert/desert_barrel_stack.tscn"
const SUPPLY_PILE_SCENE := "res://entities/objects/desert/desert_supply_pile.tscn"
const POTTERY_GROUP_SCENE := "res://entities/objects/desert/desert_pottery_group.tscn"
const MARKET_STALL_SCENE := "res://entities/objects/desert/desert_market_stall.tscn"
const MARKET_STALL_STOCKED_SCENE := "res://entities/objects/desert/desert_market_stall_stocked.tscn"
const MARKET_STALL_SINGLE_SCENE := "res://entities/objects/desert/desert_market_stall_single.tscn"
const MARKET_CANOPY_SCENE := "res://entities/objects/desert/desert_market_canopy.tscn"

# 15 Assets mới của Bản Đồ Hoang Mạc & Cổ Tích
const WATCHTOWER_SCENE := "res://entities/objects/desert/ancient_watchtower.tscn"
const SUSPENSION_BRIDGE_SCENE := "res://entities/objects/desert/suspension_bridge.tscn"
const STEPPING_STONE_CYAN_SCENE := "res://entities/objects/desert/stepping_stone_cyan.tscn"
const PURPLE_GATE_SCENE := "res://entities/objects/desert/purple_ancient_gate.tscn"
const SANDSTONE_TEMPLE_SCENE := "res://entities/objects/desert/sandstone_temple.tscn"
const ANCIENT_ZIPLINE_SCENE := "res://entities/objects/desert/ancient_zipline.tscn"
const WATERFALL_SCENE := "res://entities/objects/desert/desert_waterfall.tscn"
const BROKEN_PIER_SCENE := "res://entities/objects/desert/broken_wooden_pier.tscn"
const SUN_MOON_TOTEM_SCENE := "res://entities/objects/desert/sun_moon_totem.tscn"
const SOLAR_MIRROR_SCENE := "res://entities/objects/desert/solar_mirror.tscn"
const LIGHT_OBELISK_SCENE := "res://entities/objects/desert/light_obelisk.tscn"
const QUICKSAND_PIT_SCENE := "res://entities/objects/desert/quicksand_pit.tscn"
const SAND_GEYSER_SCENE := "res://entities/objects/desert/sand_geyser.tscn"
const WIND_CHIME_SCENE := "res://entities/objects/desert/wind_chime_totem.tscn"
const HIEROGLYPH_DIAL_SCENE := "res://entities/objects/desert/hieroglyph_dial.tscn"

const S_LEVEL := "res://scripts/level.gd"
const S_CYCLE := "res://scripts/day_night_cylce.gd"
const S_CHECKPOINT := "res://components/checkpoint.gd"
const S_KILL := "res://components/kill_zone.gd"
const S_GOAL := "res://components/level_goal.gd"
const S_HINT := "res://components/puzzle/hint_stone.gd"
const S_SEED := "res://components/collectible_seed.gd"
const S_HUD_HOST := "res://ui/hud/hud_host.gd"
const HUD_SCENE := "res://ui/hud/game_hud.tscn"
const S_SWITCH := "res://components/puzzle/pressure_switch.gd"
const S_GATE := "res://components/puzzle/root_gate.gd"
const S_WHEEL := "res://components/puzzle/water_wheel.gd"
const S_LIFT := "res://components/puzzle/lift_platform.gd"
const S_CRYSTAL := "res://components/puzzle/crystal_beam.gd"
const S_CRUMBLE := "res://components/hazards/crumble_bridge.gd"
const S_PUSH_BOULDER := "res://components/hazards/push_boulder.gd"
const S_PYRAMID_ZONE := "res://components/pyramid_interior_zone.gd"

const ASSET_BUILDER := preload("res://tools/desert_asset_builder.gd")
const DESERT_TREE_SCRIPT := preload("res://entities/objects/desert/desert_tree.gd")

const CELL := 2.0
const W := 192
const D := 132
const BASE_LEVEL := -3
const MARGIN := 3

const WALL_ROT := {"south": 0, "north": 10, "west": 22, "east": 16}
const CORNER_ROT := {Vector2i(1, 1): 0, Vector2i(-1, 1): 22, Vector2i(-1, -1): 10, Vector2i(1, -1): 16}
const DIRS := {"south": Vector2i(0, 1), "north": Vector2i(0, -1), "west": Vector2i(-1, 0), "east": Vector2i(1, 0)}

const KIND_GROUND := 0
const KIND_TREE := 1
const KIND_WATER := 2
const KIND_STAIR := 3

var _kind := {}
var _h := {}
var _stairs := []      # Array of [x, z, low_h]
var _path_cells := {}  # Vector2i -> true
var _rng := RandomNumberGenerator.new()
var _terrain: GridMap
var _terrain2: GridMap
var _lib: MeshLibrary
var _root: Node3D
var _mats := {}


func build(output := OUTPUT, overwrite := true) -> Error:
	if not overwrite and FileAccess.file_exists(ProjectSettings.globalize_path(output)):
		push_warning("File %s đã tồn tại và OVERWRITE = false." % output)
		return ERR_ALREADY_EXISTS

	var ab_err: Error = ASSET_BUILDER.build_all()
	if ab_err != OK:
		return ab_err

	_rng.seed = 20261031
	_design_elevation_map()

	_root = Node3D.new()
	_root.name = "DesertRegion"
	_root.set_script(load(S_LEVEL))

	_build_environment()
	_build_terrain()
	_build_border_flora()
	_build_water_bodies()
	_build_route_markers()
	_build_17_regions_and_puzzles()
	_build_colossal_pyramid_and_zipline()
	_build_editor_notes()
	var gp := _build_global_gameplay()

	# HUD: GameHud (thụ động) + HudHost (phía game, ADR 0005) - HUD legacy đã xóa
	var hud := CanvasLayer.new()
	hud.name = "HUD"
	_add(_root, hud)
	var game_hud: Control = load(HUD_SCENE).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	game_hud.name = "GameHud"
	_add(hud, game_hud)
	var host := Node.new()
	host.name = "HudHost"
	host.set_script(load(S_HUD_HOST))
	host.set("hud", game_hud)
	_add(_root, host)

	var bullets := Node3D.new()
	bullets.name = "Bullets"
	_add(_root, bullets)

	var spawn: Marker3D = gp.get_node("SpawnPoint")
	var player: Node3D = load(PLAYER_SCENE).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	player.name = "Player"
	player.position = spawn.position
	# Tắt HUD Nội Tại dựng sẵn của Foxy3D: gauge thứ hai của cluster đã hiển thị Nội Tại
	player.set("show_passive_hud", false)
	_add(_root, player)

	_root.set("player", player)
	_root.set("spawn_point", spawn)
	# HudHost.player gán SAU khi player được tạo - export kiểu Node sẽ pack thành NodePath.
	host.set("player", player)

	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output.get_base_dir()))
	var packed := PackedScene.new()
	var err := packed.pack(_root)
	if err == OK:
		err = ResourceSaver.save(packed, output)
	_root.free()
	if err != OK:
		push_error("Lưu %s thất bại: %s" % [output, error_string(err)])
		return err
	print("Đã dựng hoàn chỉnh Bản Đồ Hoang Mạc & Cổ Tích: %s (%d × %d ô = %d × %d m)" % [output, W, D, int(W * CELL), int(D * CELL)])
	return OK


# =====================================================================
# 1. Thiết kế Bản đồ Độ cao 192 × 132 ô (h = -1 .. 28, tức 0m .. 56m)
# =====================================================================

func _design_elevation_map() -> void:
	_kind.clear()
	_h.clear()
	_stairs.clear()
	_path_cells.clear()

	# Mặc định toàn bộ lưới là KIND_TREE (độ cao sẽ được tự động lan truyền BFS từ ô mặt đất gần nhất)
	for z in range(-MARGIN, D + MARGIN):
		for x in range(-MARGIN, W + MARGIN):
			var c := Vector2i(x, z)
			_kind[c] = KIND_TREE

	# --- NỀN LỤC ĐỊA CHÍNH (h = 1..2) ---
	_fill_rect(6, 6, 185, 124, KIND_GROUND, 1)

	# =================================================================
	# CỤM 1: AO LÀNG (Khu 1) + THUNG LŨNG LÀNG (Khu 2) + SƯỜN NÚI NAM (Khu 5)
	# =================================================================

	# 1A. KHU 1: AO LÀNG (Góc Tây Nam, x: 8..39, z: 90..122, bờ cát h = 1 = 2m)
	# Rìa ngoài bản đồ sẽ tự động nâng lên thành tường 1 block (h = h_bờ + 1) bao quanh toàn bộ map!
	_fill_rect(8, 90, 39, 122, KIND_GROUND, 1)
	# Lòng hồ Ao Làng (x: 11..28, z: 99..118, đáy nước h = -1)
	_fill_rect(11, 99, 28, 118, KIND_WATER, -1)
	# Bo góc Đông Bắc của Ao Làng để dáng hồ tự nhiên như sơ đồ 3D
	_fill_rect(26, 99, 28, 102, KIND_GROUND, 1)
	# Đảo Nhỏ Kho Báu giữa Ao Làng (x: 20..23, z: 109..112, h = 1)
	_fill_rect(20, 109, 23, 112, KIND_GROUND, 1)

	# 1C. KHU 2: THUNG LŨNG LÀNG (Phía Tây, x: 14..56, z: 52..89)
	# - Tiền Thung Lũng / Hạ Làng (z: 76..89, h = 1 = 2m): nối liền mạch từ bờ Bắc Ao Làng
	_fill_rect(15, 76, 56, 89, KIND_GROUND, 1)
	# - Trung Tâm Thung Lũng & Quảng Trường Giếng Cạn (z: 63..75, h = 2 = 4m):
	#   + Phía Tây (x: 15..32) là khu phố nhà đất nung bậc thang
	#   + Phía Đông (x: 33..56) là Quảng Trường Làng & Đấu Trường Quái rộng thoáng
	_fill_rect(15, 63, 56, 75, KIND_GROUND, 2)
	_add_stairs_row(34, 39, 75, 1) # Bậc thang đá rộng 6 ô (12m) từ Hạ Làng (h=1) lên Quảng Trường (h=2)

	# - Thềm đá sườn Tây nhô ra (x: 10..15, z: 68..73, h = 5 = 10m):
	#   Tạo điểm tựa vách núi tự nhiên để xuất phát chuỗi nhảy parkour sang nóc nhà 2 tầng House_MidWest_2F!
	_fill_rect(10, 68, 15, 73, KIND_GROUND, 5)
	_fill_rect(11, 74, 15, 75, KIND_GROUND, 3)
	_add_stairs_row(11, 15, 76, 1) # Bậc thang đá từ Hạ Làng (h=1) lên thềm dốc (h=3)
	_add_stairs_row(11, 15, 74, 3) # Bậc thang đá từ thềm dốc (h=3) lên Thềm Parkour Tây (h=5)

	# - Thượng Làng (z: 52..62, h = 3 = 6m):
	_fill_rect(16, 52, 50, 62, KIND_GROUND, 3)
	_add_stairs_row(34, 37, 62, 2) # Bậc thang đá rộng 4 ô (8m) từ Quảng Trường (h=2) lên Thượng Làng (h=3)

	# - Hạ bậc từ phía Đông Quảng Trường Thung Lũng Làng (x: 15..51, h=2) xuống Đại Lộ Cam (x: 52..72, h=1)
	#   Đặt Cầu Thang Đá hướng Tây (rộng 4 ô: z = 69..72 tại x = 52) nằm ngay chính giữa trục Đại Lộ Cam
	#   để người chơi đi bộ thẳng từ Quảng Trường xuống Đại Lộ Cam (và ngược lại) mà không cần nhảy!
	_fill_rect(52, 63, 59, 75, KIND_GROUND, 1)
	_add_stairs_west(52, 69, 72, 1)

	# 1D. KHU 5: SƯỜN NÚI NAM (Phía Đông Ao Làng, x: 40..70, z: 90..122, đồi bậc thang h = 1 -> 2 -> 3)
	# Thiết kế cầu thang đủ 4 hướng (Tây từ Ao Làng lên, Bắc từ Thung Lũng Làng xuống, Đông sang Sông Nam, Nam lên đồi)
	# để người chơi KHÔNG BAO GIỜ phải nhảy qua dù chỉ 1 block độ cao:
	_fill_rect(40, 90, 70, 122, KIND_GROUND, 1)  # Chân đồi Sườn Núi Nam (h=1, 2m)
	_fill_rect(42, 94, 67, 117, KIND_GROUND, 2)  # Thềm đồi giữa (h=2, 4m)
	_fill_rect(46, 98, 63, 113, KIND_GROUND, 3)  # Đỉnh Sườn Núi Nam (h=3, 6m - Đấu trường & Rương báu)

	# + Cầu thang cánh Tây (từ Ao Làng x=40, h=1 đi sang Đông lên Đỉnh h=3):
	_add_stairs_east(42, 104, 107, 1)            # Bậc 1 hướng Đông: x=41 (h=1) -> x=42..45 (h=2)
	_add_stairs_east(46, 104, 107, 2)            # Bậc 2 hướng Đông: x=45 (h=2) -> x=46..63 (h=3)

	# + Cầu thang cánh Đông (từ Đỉnh h=3 đi sang Đông xuống Sông Nam x=68, h=1):
	_add_stairs_west(64, 104, 107, 2)            # Bậc 1 hướng Tây: x=63 (h=3) <- x=64..67 (h=2)
	_add_stairs_west(68, 104, 107, 1)            # Bậc 2 hướng Tây: x=67 (h=2) <- x=68..70 (h=1)

	# + Cầu thang cánh Bắc (từ đường nối Bắc z=93, h=1 bước về Nam lên Đỉnh h=3):
	_add_stairs_south(52, 55, 93, 1)             # Bậc 1 hướng Nam: z=92 (h=1) -> z=94..97 (h=2)
	_add_stairs_south(52, 55, 97, 2)             # Bậc 2 hướng Nam: z=96 (h=2) -> z=98..113 (h=3)

	# + Cầu thang cánh Nam (từ chân đồi Nam z=118, h=1 bước về Bắc lên Đỉnh h=3):
	_add_stairs_north(52, 55, 117, 1)            # Bậc 1 hướng Bắc: z=118 (h=1) -> z=114..116 (h=2)
	_add_stairs_north(52, 55, 113, 2)            # Bậc 2 hướng Bắc: z=114 (h=2) -> z=98..112 (h=3)

	# =================================================================
	# CỤM 2: KHU 3 [ĐÃ SỬA] CỒN CÁT & KHU 4 [MỚI] THÁP CANH CỔ
	# Thiết kế cấu trúc ĐƯỜNG ĐI VÒNG LẶP 1 CHIỀU (U-Loop One-Way Path):
	# - Cánh Tây (Tuyến Hồng, x: 16..31): Đi LÊN 1 chiều từ Thượng Làng (h=3) -> Tháp Canh Cổ (h=11..12)
	#   nhờ kết hợp Mạch Phun Cát (`ThermalSandGeyser`) bay qua các Gờ Đá 1 Block (đáp xuống thềm sau thấp hơn gờ 1 block nên không thể quay lui).
	# - Vách Núi Ngăn Đôi (x: 32..34, z: 19..51): Sống núi đá sa thạch cao hơn 2 bên, chia tách hoàn toàn đường lên và đường xuống.
	# - Đỉnh Bắc - Tháp Canh Cổ (x: 16..46, z: 6..18): Sân trước (h=11) giải đố 3 Phong Linh mở cổng lên Đài Thượng (h=12), rồi đi sang Cổng Đông.
	# - Cánh Đông (x: 35..48, z: 19..51): Đi XUỐNG 1 chiều qua chuỗi 7 bậc thềm (h = 11 -> 10 -> 9 -> 8 -> 7 -> 6 -> 5 -> 4 -> 3),
	#   mỗi bậc hạ đúng 1 block không có cầu thang (chỉ nhảy xuống được chứ không thể nhảy ngược lên!), nối ra Tuyến Xanh Lam & Thượng Làng.
	# =================================================================

	# 2A. CÁNH TÂY CỒN CÁT - HẺM CÁT ĐI LÊN 1 CHIỀU (x: 16..31, z: 19..51)
	_fill_rect(16, 51, 31, 51, KIND_GROUND, 5)  # Tường chắn cổng vào (h=5), chỉ mở lối tại bậc thang Cổng Bắc Thượng Làng:
	_add_stairs_row(26, 29, 51, 3)              # Bậc thang 4 ô (x: 26..29) qua `VillageNorthGate` từ Thượng Làng (h=3) vào Thềm Tây 1 (h=4)

	_fill_rect(16, 44, 31, 50, KIND_GROUND, 4)  # Thềm Tây 1 (h=4, 8m)
	_fill_rect(16, 43, 31, 43, KIND_GROUND, 7)  # Gờ Đá 1 Chiều #1 (h=7: cao hơn Thềm Tây 2 đúng 1 block để chặn quay lui!)

	_fill_rect(16, 36, 31, 42, KIND_GROUND, 6)  # Thềm Tây 2 - Đấu trường Cồn Cát Tây (h=6, 12m)
	_fill_rect(16, 35, 31, 35, KIND_GROUND, 9)  # Gờ Đá 1 Chiều #2 (h=9: cao hơn Thềm Tây 3 đúng 1 block!)

	_fill_rect(16, 28, 31, 34, KIND_GROUND, 8)  # Thềm Tây 3 (h=8, 16m)
	_fill_rect(16, 27, 31, 27, KIND_GROUND, 11) # Gờ Đá 1 Chiều #3 (h=11: cao hơn Thềm Tây 4 đúng 1 block!)

	_fill_rect(16, 20, 31, 26, KIND_GROUND, 10) # Thềm Tây 4 (h=10, 20m)
	_fill_rect(16, 19, 31, 19, KIND_GROUND, 12) # Gờ Đá 1 Chiều #4 (h=12: cao hơn Sân Tháp Canh h=11 đúng 1 block!)

	# 2B. SỐNG NÚI ĐÁ SA THẠCH NGĂN ĐÔI CÁNH TÂY & CÁNH ĐÔNG (x: 32..34, z: 19..51)
	_fill_rect(32, 43, 34, 51, KIND_GROUND, 6)
	_fill_rect(32, 35, 34, 42, KIND_GROUND, 8)
	_fill_rect(32, 27, 34, 34, KIND_GROUND, 10)
	_fill_rect(32, 19, 34, 26, KIND_GROUND, 12)

	# 2C. KHU 4: [MỚI] THÁP CANH CỔ (Đỉnh Tây Bắc, x: 16..46, z: 6..18, h = 11..12 = 22m - 24m)
	_fill_rect(16, 14, 46, 18, KIND_GROUND, 11) # Sân Trước Tháp Canh Cổ (h=11, nơi đặt 3 Trụ Phong Linh & Đấu trường)
	_fill_rect(16, 6, 46, 13, KIND_GROUND, 12)  # Đài Thượng Tháp Canh Cổ (h=12, cao hơn sân trước 1 block)
	_add_stairs_north(29, 32, 13, 11)           # Cầu thang đá 4 ô lên Đài Thượng (chắn bởi `WatchtowerSanctumGate`)

	# 2D. CÁNH ĐÔNG CỒN CÁT - TRIỀN CÁT ĐI XUỐNG 1 CHIỀU (x: 35..48, z: 19..51)
	# Chuỗi 7 bậc thềm hạ dần từng block một (h = 11 -> 10 -> 9 -> 8 -> 7 -> 6 -> 5 -> 4 -> 3) không có cầu thang,
	# tạo thành đường nhảy xuống 1 chiều rõ ràng từ Đông Tháp Canh Cổ về Tuyến Xanh Lam & Thượng Làng:
	_fill_rect(35, 19, 46, 22, KIND_GROUND, 10) # Bậc Đông 1 (h=10, nhảy 1 block từ Sân Tháp Canh h=11 xuống)
	_fill_rect(35, 23, 46, 26, KIND_GROUND, 9)  # Bậc Đông 2 (h=9)
	_fill_rect(35, 27, 46, 30, KIND_GROUND, 8)  # Bậc Đông 3 (h=8)
	_fill_rect(35, 31, 46, 34, KIND_GROUND, 7)  # Bậc Đông 4 (h=7)
	_fill_rect(35, 35, 47, 38, KIND_GROUND, 6)  # Bậc Đông 5 (h=6)
	_fill_rect(35, 39, 48, 42, KIND_GROUND, 5)  # Bậc Đông 6 (h=5)
	_fill_rect(35, 43, 48, 51, KIND_GROUND, 4)  # Bậc Đông 7 (h=4: rẽ Đông ra Tuyến Xanh Lam hoặc nhảy 1 block về Thượng Làng z=52, h=3!)

	# Thềm cầu thang hướng Tây dọc Tuyến Xanh Lam nối từ Cầu Treo Bắc Hồ Ốc Đảo (x=58, h=1) lên Chân Cồn Cát Đông (x=48, h=4):
	_fill_rect(55, 44, 57, 49, KIND_GROUND, 2)
	_add_stairs_west(58, 45, 48, 1)
	_fill_rect(52, 44, 54, 49, KIND_GROUND, 3)
	_add_stairs_west(55, 45, 48, 2)
	_fill_rect(49, 44, 51, 49, KIND_GROUND, 4)
	_add_stairs_west(52, 45, 48, 3)

	# --- KHU 6: [ĐÃ SỬA] SÔNG NAM (Nam Trung Tâm, x: 72..102, z: 84..124, lòng sông h=-1) ---
	_fill_rect(71, 84, 81, 124, KIND_GROUND, 1)  # Bờ Tây Sông Nam (Tuyến Xanh Lam, h=1)
	_fill_rect(82, 84, 90, 124, KIND_WATER, -1)  # Dòng Sông Nam (rộng 9 ô = 18m)
	# Tại vị trí Cầu Treo Sông Nam (z: 96..100), hai mố cầu nhô ra để lòng sông thu hẹp còn 5 ô (x: 84..88 = 10m),
	# giúp 2 trụ Cầu Treo đứng vững 100% trên đất liền hai bờ!
	_fill_rect(82, 96, 83, 100, KIND_GROUND, 1)
	_fill_rect(89, 96, 91, 100, KIND_GROUND, 1)
	_fill_rect(91, 84, 102, 124, KIND_GROUND, 1) # Bờ Đông Sông Nam (h=1)

	# --- KHU 7: [ĐÃ SỬA] HỒ ỐC ĐẢO (Trung tâm bản đồ, x: 57..113, z: 46..89, bờ h = 1) ---
	_fill_rect(57, 46, 113, 89, KIND_GROUND, 1)
	_fill_rect(74, 52, 98, 80, KIND_WATER, -1)   # Mặt Hồ Ốc Đảo rộng 25×29 ô (50×58 m)
	_fill_rect(82, 62, 90, 70, KIND_GROUND, 1)   # Đảo Cọ Trung Tâm (nơi đặt Trụ Nhật Nguyệt #1)

	# --- KHU 8: [MỚI] CẦU TREO & ĐÁ NHẢY (Eo Bắc Hồ Ốc Đảo, x: 58..105, z: 38..51, bờ h = 1) ---
	_fill_rect(58, 38, 105, 51, KIND_GROUND, 1)
	_fill_rect(78, 38, 94, 51, KIND_WATER, -1)   # Eo nước Bắc Hồ Ốc Đảo (x: 78..94)
	# Mố cầu treo phía Tây Bắc (z: 42..46) thu hẹp kênh Tây hoặc bắc qua kênh nước rộng 5 ô (x: 78..82) lên đảo đá trung gian (x: 83..85):
	_fill_rect(83, 42, 85, 46, KIND_GROUND, 1)   # Bệ đá trung gian đỡ đầu Đông của Cầu Treo (nối sang chuỗi Đá Nhảy Ban Đêm ở x: 86..94!)

	# --- KHU 9: SÔNG BẮC - ĐẠI THÁC 5 TẦNG (Bắc Trung Tâm, x: 72..104, z: 14..37, h = 4 -> 16) ---
	var cascade_tiers := [
		[33, 37, 4],   # Tầng thác 1 (h=4, 8m)
		[28, 32, 7],   # Tầng thác 2 (h=7, 14m)
		[23, 27, 10],  # Tầng thác 3 (h=10, 20m)
		[18, 22, 13],  # Tầng thác 4 (h=13, 26m)
		[14, 17, 16],  # Tầng thác 5 (h=16, 32m)
	]
	for ct in cascade_tiers:
		var z0: int = ct[0]
		var z1: int = ct[1]
		var th: int = ct[2]
		_fill_rect(72, z0, 104, z1, KIND_GROUND, th)
		_fill_rect(83, z0, 89, z1, KIND_GROUND, th - 1) # Lòng suối thác ở giữa

	# --- KHU 10: SƯỜN NÚI BẮC (Đỉnh Bắc, x: 70..106, z: 6..13, h = 18 = 36m) ---
	_fill_rect(70, 6, 106, 13, KIND_GROUND, 18)
	_fill_rect(74, 11, 82, 13, KIND_GROUND, 17)
	_add_stairs_row(76, 79, 13, 16)
	_add_stairs_row(76, 79, 10, 17)

	# --- KHU 11: HỒ NÚI (Đông Bắc, x: 105..139, z: 12..33, bờ h = 17 = 34m) ---
	_fill_rect(105, 12, 139, 33, KIND_GROUND, 17)
	_fill_rect(114, 16, 130, 29, KIND_WATER, 15) # Lòng Hồ Núi trên cao (bờ h=17, đáy h=15)

	# --- KHU 12: [MỚI] THÁC NƯỚC ĐỀN (x: 105..139, z: 34..45, bậc thang từ h = 12 lên h = 17) ---
	_fill_rect(105, 40, 139, 45, KIND_GROUND, 12)
	_fill_rect(105, 34, 139, 39, KIND_GROUND, 15)
	# Hành lang bậc thang dọc Tuyến Đỏ (x: 112..116) nối từ Núi Đền (z=46, h=12) qua Cổng Tím Thác Nước Đền lên Hồ Núi (z=32, h=17):
	_fill_rect(111, 43, 117, 45, KIND_GROUND, 13)
	_add_stairs_north(112, 116, 45, 12)
	_fill_rect(111, 40, 117, 42, KIND_GROUND, 14)
	_add_stairs_north(112, 116, 42, 13)
	_add_stairs_north(112, 116, 39, 14)           # Lên thềm Cổng Tím Thác Nước Đền (z=36..38, h=15)
	_fill_rect(111, 34, 117, 35, KIND_GROUND, 16)
	_add_stairs_north(112, 116, 35, 15)
	_add_stairs_north(112, 116, 33, 16)           # Lên bờ Hồ Núi (z=32, h=17)

	# --- KHU 13: NÚI ĐỀN (Bình nguyên Đông, x: 114..152, z: 46..73, h = 12..13 = 24m - 26m) ---
	_fill_rect(114, 46, 152, 73, KIND_GROUND, 12)
	_fill_rect(122, 50, 144, 65, KIND_GROUND, 13) # Nền Đền Cổ 4 Cột Lớn (h=13, 26m)
	_add_stairs_row(130, 135, 65, 12)
	# Bậc thang từ Đông Bắc Núi Đền (z=46, h=12) lên chân Đỉnh Vọng Cảnh (z=36..45, h=15):
	_fill_rect(141, 43, 147, 45, KIND_GROUND, 13)
	_add_stairs_north(142, 146, 45, 12)
	_fill_rect(141, 40, 147, 42, KIND_GROUND, 14)
	_add_stairs_north(142, 146, 42, 13)
	_add_stairs_north(142, 146, 39, 14)

	# --- KHU 14: [ĐÃ SỬA] ĐỈNH VỌNG CẢNH (Góc Đông Bắc cao nhất, x: 140..184, z: 6..45, leo từ h=15 lên h=28 = 56m!) ---
	_fill_rect(140, 36, 178, 45, KIND_GROUND, 15)
	_fill_rect(142, 28, 180, 35, KIND_GROUND, 19)
	_fill_rect(144, 19, 182, 27, KIND_GROUND, 23)
	_fill_rect(146, 6, 184, 18, KIND_GROUND, 28)  # Đỉnh Vọng Cảnh cao 56 mét!

	# --- KHU 15: CAO NGUYÊN TÀN TÍCH (Đông Nam Hồ Ốc Đảo, x: 102..146, z: 69..108, h = 6..7 = 12m - 14m) ---
	_fill_rect(102, 69, 146, 108, KIND_GROUND, 6)
	# 1) Đại lộ bậc thang hướng Đông ngay trên trục Đại Lộ Cam (z: 69..74) nối từ Bờ Đông Hồ Ốc Đảo (x=101, h=1) lên Cao Nguyên Tàn Tích (x=115, h=6):
	_fill_rect(100, 69, 102, 75, KIND_GROUND, 1)
	_fill_rect(103, 69, 105, 75, KIND_GROUND, 2)
	_add_stairs_east(102, 70, 74, 1)
	_fill_rect(106, 69, 108, 75, KIND_GROUND, 3)
	_add_stairs_east(105, 70, 74, 2)
	_fill_rect(109, 69, 111, 75, KIND_GROUND, 4)
	_add_stairs_east(108, 70, 74, 3)
	_fill_rect(112, 69, 114, 75, KIND_GROUND, 5)
	_add_stairs_east(111, 70, 74, 4)
	_add_stairs_east(114, 70, 74, 5)
	# 2) Thềm bậc thang hướng Bắc nối từ Nam Hồ Ốc Đảo (z=86, h=1) lên Cao Nguyên Tàn Tích (z=73, h=6):
	_fill_rect(102, 86, 112, 96, KIND_GROUND, 1)
	_fill_rect(102, 83, 112, 85, KIND_GROUND, 2)
	_add_stairs_row(106, 109, 85, 1)
	_fill_rect(102, 80, 112, 82, KIND_GROUND, 3)
	_add_stairs_row(106, 109, 82, 2)
	_fill_rect(102, 77, 112, 79, KIND_GROUND, 4)
	_add_stairs_row(106, 109, 79, 3)
	_fill_rect(102, 74, 112, 76, KIND_GROUND, 5)
	_add_stairs_row(106, 109, 76, 4)
	_add_stairs_row(106, 109, 73, 5)
	# 3) Đấu trường Cột Đá Tàn Tích (h=7) có cầu thang 2 đầu Bắc & Nam:
	_fill_rect(116, 80, 138, 100, KIND_GROUND, 7)
	_add_stairs_row(124, 127, 100, 6)
	_add_stairs_south(124, 127, 80, 6)
	# 4) Hành lang bậc thang hướng Đông (z: 63..68, x: 105..122) leo từ Cao Nguyên Tàn Tích (h=6) lên Sân Núi Đền (h=12):
	_fill_rect(105, 63, 107, 68, KIND_GROUND, 6)
	_fill_rect(108, 63, 110, 68, KIND_GROUND, 7)
	_add_stairs_east(107, 64, 67, 6)
	_fill_rect(111, 63, 113, 68, KIND_GROUND, 8)
	_add_stairs_east(110, 64, 67, 7)
	_fill_rect(114, 63, 116, 68, KIND_GROUND, 9)
	_add_stairs_east(113, 64, 67, 8)
	_fill_rect(117, 63, 119, 68, KIND_GROUND, 10)
	_add_stairs_east(116, 64, 67, 9)
	_fill_rect(120, 63, 122, 68, KIND_GROUND, 11)
	_add_stairs_east(119, 64, 67, 10)
	_add_stairs_east(122, 64, 67, 11)

	# --- KHU 16: [ĐÃ SỬA] ĐẠI KIM TỰ THÁP KHỔNG LỒ & ĐẤU TRƯỜNG BOSS (Cực Đông, x: 147..185, z: 46..92, nền h=6 = 12m) ---
	_fill_rect(147, 46, 185, 92, KIND_GROUND, 6)

	# --- KHU 17: [MỚI] QUẢNG TRƯỜNG CÁP TRƯỢT & CỔNG SANG MAP MỚI (Đông Nam, x: 147..185, z: 93..124, h = 3 = 6m) ---
	_fill_rect(147, 93, 185, 124, KIND_GROUND, 3)
	# Thềm bậc thang Bắc-Nam nối từ Quảng trường Cổng Tím (z=99, h=3) leo về phía Bắc (-Z) lên Cao Nguyên Tàn Tích (z=90, h=6):
	_fill_rect(140, 99, 148, 108, KIND_GROUND, 3)
	_fill_rect(140, 96, 148, 98, KIND_GROUND, 4)
	_add_stairs_row(142, 145, 98, 3)
	_fill_rect(140, 93, 148, 95, KIND_GROUND, 5)
	_add_stairs_row(142, 145, 95, 4)
	_fill_rect(140, 90, 148, 92, KIND_GROUND, 6)
	_add_stairs_row(142, 145, 92, 5)

	# --- ĐÁNH DẤU CÁC TUYẾN ĐẠI LỘ LÁT ĐÁ (PATHS) ---
	_mark_path_rect(22, 76, 38, 95)   # Đường nối Bờ Bắc Ao Làng -> Tiền Thung Lũng Làng
	_mark_path_rect(34, 63, 51, 74)   # Đường lát đá Quảng Trường Thung Lũng Làng
	_mark_path_rect(26, 44, 29, 54)   # Tuyến Hồng (Cánh Tây Cồn Cát): Cổng Bắc Thượng Làng -> Thềm Tây 1
	_mark_path_rect(23, 36, 27, 42)   # Tuyến Hồng (Cánh Tây Cồn Cát): Qua Đấu Trường Cồn Cát Tây
	_mark_path_rect(24, 20, 27, 34)   # Tuyến Hồng (Cánh Tây Cồn Cát): Leo lên Sân Tháp Canh Cổ
	_mark_path_rect(24, 15, 42, 17)   # Đường lát đá ngang Sân Trước Tháp Canh Cổ (Tây -> Đông)
	_mark_path_rect(29, 9, 32, 14)    # Đường lên Đài Thượng Tháp Canh Cổ
	_mark_path_rect(39, 19, 43, 51)   # Đường Xuống 1 Chiều (Cánh Đông Cồn Cát): 7 bậc nhảy từ Tháp Canh về Nam
	_mark_path_rect(44, 45, 58, 48)   # Nhánh nối Cánh Đông Cồn Cát -> Tuyến Xanh Lam xuống Cầu Treo & Hồ Ốc Đảo
	_mark_path_rect(52, 70, 72, 73)   # Đại lộ Cam: Thung Lũng Làng -> Hồ Ốc Đảo
	_mark_path_rect(108, 70, 148, 73) # Đại lộ Cam: Cao Nguyên Tàn Tích -> Cổng Đại Kim Tự Tháp
	_mark_path_rect(74, 84, 78, 120)  # Tuyến Xanh Lam: Dọc bờ Tây Sông Nam
	_mark_path_rect(128, 36, 132, 68) # Tuyến Đỏ: Thác Nước Đền -> Núi Đền

	# Áp dụng STAIRS vào _kind và _h
	for s in _stairs:
		var c := Vector2i(s[0], s[1])
		_kind[c] = KIND_STAIR
		_h[c] = s[2]

	# Đảm bảo chỉ các ô KIND_TREE liên thông với biên ngoài cùng (-MARGIN, -MARGIN) mới là rìa map;
	# bất kỳ ô KIND_TREE nào bị kẹt bên trong lòng map sẽ được chuyển thành KIND_GROUND để không tạo tường thừa bên trong!
	var ext_tree: Dictionary = {}
	var ext_q: Array[Vector2i] = [Vector2i(-MARGIN, -MARGIN)]
	ext_tree[Vector2i(-MARGIN, -MARGIN)] = true
	var eqi := 0
	while eqi < ext_q.size():
		var cur_e: Vector2i = ext_q[eqi]
		eqi += 1
		for dd: Vector2i in DIRS.values():
			var nb_e := cur_e + dd
			if _kind.get(nb_e, -1) == KIND_TREE and not ext_tree.has(nb_e):
				ext_tree[nb_e] = true
				ext_q.append(nb_e)
	for c: Vector2i in _kind:
		if _kind[c] == KIND_TREE and not ext_tree.has(c):
			_kind[c] = KIND_GROUND
			_h[c] = 1

	# TẠO TƯỜNG 1 BLOCK BAO QUANH RÌA MAP (thay thế hoàn toàn cây viền):
	# - Mọi ô KIND_TREE tiếp giáp trực tiếp (kể cả chéo 8 hướng) với ô chơi được sẽ có độ cao = max(h_lân_cận, 1) + 1
	#   (tức là luôn cao hơn mặt đất rìa map tối thiểu 1 block = 2.0m để người chơi không thể nhảy qua).
	# - Sau đó lan truyền BFS ra các ô KIND_TREE phía ngoài để tạo thành bờ tường sa thạch liền mạch bao quanh map.
	var q: Array[Vector2i] = []
	for c: Vector2i in _kind:
		if _kind[c] != KIND_TREE:
			continue
		var max_neighbor_h := -999
		for dz in range(-1, 2):
			for dx in range(-1, 2):
				if dx == 0 and dz == 0:
					continue
				var nb := c + Vector2i(dx, dz)
				if _kind.get(nb, KIND_TREE) != KIND_TREE and _h.has(nb):
					var nh := maxi(_h[nb], 1)
					if nh > max_neighbor_h:
						max_neighbor_h = nh
		if max_neighbor_h > -999:
			_h[c] = max_neighbor_h + 1
			q.append(c)

	var qi := 0
	while qi < q.size():
		var cur: Vector2i = q[qi]
		qi += 1
		for dd: Vector2i in DIRS.values():
			var nb := cur + dd
			if _kind.get(nb, -1) == KIND_TREE and not _h.has(nb):
				_h[nb] = _h[cur]
				q.append(nb)
	for c: Vector2i in _kind:
		if not _h.has(c):
			_h[c] = 2


func _fill_rect(x0: int, z0: int, x1: int, z1: int, k: int, h_val: int) -> void:
	for z in range(z0, z1 + 1):
		for x in range(x0, x1 + 1):
			var c := Vector2i(x, z)
			_kind[c] = k
			_h[c] = h_val


func _add_stairs_row(x0: int, x1: int, z: int, low_h: int) -> void:
	_add_stairs_north(x0, x1, z, low_h)


## Cầu thang leo về phía BẮC (-Z): ô z+1 có độ cao low_h, ô z-1 có độ cao low_h+1
func _add_stairs_north(x0: int, x1: int, z: int, low_h: int) -> void:
	var idx := 0
	for x in range(x0, x1 + 1):
		var item := "stair_small_left" if idx % 2 == 0 else "stair_small_right"
		_stairs.append([x, z, low_h, item, WALL_ROT["south"]])
		idx += 1


## Cầu thang leo về phía NAM (+Z): ô z-1 có độ cao low_h, ô z+1 có độ cao low_h+1
func _add_stairs_south(x0: int, x1: int, z: int, low_h: int) -> void:
	var idx := 0
	for x in range(x0, x1 + 1):
		var item := "stair_small_right" if idx % 2 == 0 else "stair_small_left"
		_stairs.append([x, z, low_h, item, WALL_ROT["north"]])
		idx += 1


## Cầu thang leo về phía ĐÔNG (+X): ô x-1 có độ cao low_h, ô x+1 có độ cao low_h+1
func _add_stairs_east(x: int, z0: int, z1: int, low_h: int) -> void:
	var idx := 0
	for z in range(z0, z1 + 1):
		var item := "stair_small_left" if idx % 2 == 0 else "stair_small_right"
		_stairs.append([x, z, low_h, item, WALL_ROT["west"]])
		idx += 1


## Cầu thang leo về phía TÂY (-X): ô x+1 có độ cao low_h, ô x-1 có độ cao low_h+1
func _add_stairs_west(x: int, z0: int, z1: int, low_h: int) -> void:
	var idx := 0
	for z in range(z0, z1 + 1):
		var item := "stair_small_right" if idx % 2 == 0 else "stair_small_left"
		_stairs.append([x, z, low_h, item, WALL_ROT["east"]])
		idx += 1


func _mark_path_rect(x0: int, z0: int, x1: int, z1: int) -> void:
	for z in range(z0, z1 + 1):
		for x in range(x0, x1 + 1):
			_path_cells[Vector2i(x, z)] = true


func _height(x: int, z: int) -> int:
	return _h.get(Vector2i(x, z), BASE_LEVEL)


func _y(h: int) -> float:
	return h * CELL + 1.0


func _floor_y(cx: float, cz: float) -> float:
	var c := Vector2i(floori(cx), floori(cz))
	return _y(_h.get(c, 2))


func _p(cx: float, cz: float, dy := 0.0) -> Vector3:
	return Vector3(cx * CELL, _floor_y(cx, cz) + dy, cz * CELL)


# =====================================================================
# 2. Môi trường & Ánh sáng Sa Mạc (Tắt đổi Ngày/Đêm bằng phím bấm tay)
# =====================================================================

func _build_environment() -> void:
	var env_root := _group(_root, "Environment")
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.transform = Transform3D(
		Basis(
			Vector3(0.81915206, 0, 0.57357645),
			Vector3(0.4698463, 0.57357645, -0.6710101),
			Vector3(-0.32898995, 0.81915206, 0.46984634)
		),
		Vector3(0, 65, 0)
	)
	sun.light_color = Color(1.0, 0.94, 0.82)
	sun.light_energy = 0.52
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 135.0
	sun.set_script(load(S_CYCLE))
	sun.set("sun", sun)
	sun.set("current_time", 0.5)
	sun.set("allow_manual_switch", false) # Chỉ đổi Ngày/Đêm khi kích hoạt Trụ Nhật Nguyệt!
	_add(env_root, sun)

	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.26, 0.56, 0.88)
	sky_mat.sky_horizon_color = Color(0.94, 0.83, 0.66)
	sky_mat.ground_horizon_color = Color(0.88, 0.75, 0.55)
	sky_mat.ground_bottom_color = Color(0.62, 0.48, 0.32)

	var sky := Sky.new()
	sky.sky_material = sky_mat

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.55
	env.ambient_light_energy = 0.80
	env.fog_enabled = true
	env.fog_light_color = Color(0.92, 0.80, 0.62)
	env.fog_density = 0.0008

	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = env
	_add(env_root, we)


# =====================================================================
# 3. Địa hình GridMap 3D (192 × 132 ô)
# =====================================================================

func _build_terrain() -> void:
	_lib = load(DESERT_LIB)
	_terrain = _new_gridmap("Terrain")
	_terrain2 = _new_gridmap("TerrainInnerWalls")

	for s in _stairs:
		var item: String = s[3] if s.size() > 3 else ("stair_small_left" if int(s[0]) % 2 == 0 else "stair_small_right")
		var rot: int = int(s[4]) if s.size() > 4 else 0
		_set_cell(_terrain, Vector3i(s[0], s[2] + 1, s[1]), item, rot, true)

	for c: Vector2i in _kind:
		var h: int = _h[c]
		if _path_cells.has(c) and _kind[c] == KIND_GROUND:
			var p_item := _pick(["floor_path_0", "floor_path_1", "floor_path_2"], [50, 25, 25])
			_set_cell(_terrain, Vector3i(c.x, h, c.y), p_item, 0, true)
		else:
			var floor_item := _pick(["floor_ground_0", "floor_ground_1", "floor_ground_2", "floor_ground_3"], [66, 14, 10, 10])
			_set_cell(_terrain, Vector3i(c.x, h, c.y), floor_item, 0, true)

	for c: Vector2i in _kind:
		_walls(c.x, c.y, _h[c])
	for c: Vector2i in _kind:
		_corners(c.x, c.y, _h[c])

	var under := _mesh_node(
		"DesertUnderground",
		_box(Vector3((W + MARGIN * 2) * CELL + 120, 2, (D + MARGIN * 2) * CELL + 120)),
		_mat("underground", Color(0.55, 0.42, 0.25)),
		Vector3(W * 0.5 * CELL, BASE_LEVEL * CELL - 1.0, D * 0.5 * CELL)
	)
	_add(_root, under)


func _new_gridmap(n: String) -> GridMap:
	var g := GridMap.new()
	g.name = n
	g.mesh_library = _lib
	g.cell_size = Vector3(CELL, CELL, CELL)
	g.cell_center_y = false
	_add(_root, g)
	return g


func _walls(x: int, z: int, h: int) -> void:
	for dn in DIRS:
		var d: Vector2i = DIRS[dn]
		var n := _height(x + d.x, z + d.y)
		if n >= h:
			continue
		var bottom := maxi(n + 1, BASE_LEVEL)
		for y in range(h, bottom - 1, -1):
			var pos := Vector3i(x + d.x, y, z + d.y)
			var item := _piece(y, h, bottom)
			if _terrain.get_cell_item(pos) == GridMap.INVALID_CELL_ITEM:
				_set_cell(_terrain, pos, item, WALL_ROT[dn])
			elif _kind.get(Vector2i(pos.x, pos.z), -1) == KIND_STAIR and y == _h[Vector2i(pos.x, pos.z)] + 1:
				continue
			else:
				_set_cell(_terrain2, pos, item, WALL_ROT[dn])


func _corners(x: int, z: int, h: int) -> void:
	for d: Vector2i in CORNER_ROT:
		var a := _height(x + d.x, z)
		var b := _height(x, z + d.y)
		var c := _height(x + d.x, z + d.y)
		if a >= h or b >= h or c >= h:
			continue
		var bottom := maxi(maxi(a, maxi(b, c)) + 1, BASE_LEVEL)
		for y in range(h, bottom - 1, -1):
			_set_cell(_terrain, Vector3i(x + d.x, y, z + d.y), _piece(y, h, bottom) + "_corner", CORNER_ROT[d])


func _piece(y: int, top: int, bottom: int) -> String:
	if top == bottom:
		return "wall_small"
	if y == top:
		return "wall_top"
	if y == bottom:
		return "wall_bottom"
	return "wall_medium"


func _set_cell(g: GridMap, pos: Vector3i, item: String, rot: int, replace := false) -> void:
	var id := _lib.find_item_by_name(item)
	if id < 0:
		return
	if not replace and g.get_cell_item(pos) != GridMap.INVALID_CELL_ITEM:
		return
	g.set_cell_item(pos, id, rot)


# =====================================================================
# 4. Hệ Thống Tường Vô Hình Bao Quanh Rìa Map & Rìa Núi (`DesertBorder`)
#    (Thay thế hoàn toàn cây viền bằng Tường Địa Hình 1 Block + Tường Vô Hình Chắn Nhảy Từ Trên Cao)
# =====================================================================

func _build_border_flora() -> void:
	var border := _group(_root, "DesertBorder")
	var body := StaticBody3D.new()
	body.name = "InvisibleBoundaryWalls"
	_add(border, body)

	# 1. Tường vô hình cao 90m dọc theo toàn bộ lớp tường 1 block ở rìa ngoài bản đồ (min_dist == 1)
	#    Đảm bảo dù người chơi đứng trên đỉnh núi cao (h=15..28) nhảy/lướt xuống cũng không thể vượt qua
	#    tường 1 block của khu vực thấp hơn để rơi ra ngoài rìa map!
	for z in range(-MARGIN, D + MARGIN):
		var run_start := -9999
		for x in range(-MARGIN, W + MARGIN + 1):
			var is_rim := false
			if x < W + MARGIN:
				var c := Vector2i(x, z)
				if _kind.get(c, KIND_TREE) == KIND_TREE:
					for dz in range(-1, 2):
						for dx in range(-1, 2):
							if _kind.get(Vector2i(x + dx, z + dz), KIND_TREE) != KIND_TREE:
								is_rim = true
								break
						if is_rim:
							break
			if is_rim:
				if run_start == -9999:
					run_start = x
			elif run_start != -9999:
				var x0 := float(run_start) * CELL
				var x1 := float(x) * CELL
				_add_invisible_wall_box(
					body,
					"PerimeterWall_Z%d_X%d" % [z, run_start],
					Vector3((x0 + x1) * 0.5, 40.0, (float(z) + 0.5) * CELL),
					Vector3(x1 - x0, 90.0, CELL)
				)
				run_start = -9999

	# 2. Tường vô hình ở RÌA ĐỊA HÌNH NÚI: CHỈ ĐẶT Ở 2 BÊN (Trái / Phải) của các khu núi bậc thang
	#    (Tuyệt đối không đặt các đoạn tường cắt ngang bên trong lòng khu vực),
	#    giúp chặn người chơi nhảy từ tầng bậc cao sang 2 bên để vượt qua tường chặn ở tầng thấp hơn:
	var cliff_side_walls := [
		# [name, x0_cell, z0_cell, x1_cell, z1_cell, y_bottom, y_top]
		# - 2 bên rìa địa hình Cồn Cát & Tháp Canh Cổ (Bên Tây & Bên Đông):
		["SideWall_Dunes_West", 15.0, 6.0, 16.0, 51.0, 0.0, 85.0],
		["SideWall_Dunes_EastLower", 48.0, 37.0, 49.0, 44.0, 0.0, 85.0],
		["SideWall_Dunes_EastUpper", 46.0, 6.0, 47.0, 37.0, 0.0, 85.0],

		# - 2 bên rìa địa hình Sông Bắc - Đại Thác 5 Tầng (Bên Tây & Bên Đông):
		["SideWall_NorthRiver_West", 71.5, 14.0, 72.5, 38.0, 0.0, 85.0],
		["SideWall_NorthRiver_East", 104.0, 14.0, 105.0, 38.0, 0.0, 85.0],

		# - 2 bên rìa địa hình Thác Nước Đền & Hồ Núi (Bên Tây & Bên Đông):
		["SideWall_TempleFalls_West", 105.5, 34.0, 106.5, 46.0, 0.0, 85.0],
		["SideWall_MountainLake_West", 107.5, 12.0, 108.5, 34.0, 0.0, 85.0],
		["SideWall_TempleFalls_East", 136.0, 12.0, 137.0, 45.0, 0.0, 85.0],

		# - 2 bên rìa địa hình Đỉnh Vọng Cảnh (Bên Tây & Bên Đông):
		["SideWall_Lookout_WestLower", 139.5, 28.0, 141.0, 45.0, 0.0, 90.0],
		["SideWall_Lookout_WestUpper", 143.5, 6.0, 145.0, 28.0, 0.0, 90.0],
		["SideWall_Lookout_EastLower", 178.0, 28.0, 180.5, 45.0, 0.0, 90.0],
		["SideWall_Lookout_EastUpper", 182.0, 6.0, 184.5, 28.0, 0.0, 90.0],
	]
	for cw in cliff_side_walls:
		var x0: float = float(cw[1]) * CELL
		var z0: float = float(cw[2]) * CELL
		var x1: float = float(cw[3]) * CELL
		var z1: float = float(cw[4]) * CELL
		var yb: float = float(cw[5])
		var yt: float = float(cw[6])
		_add_invisible_wall_box(
			body,
			cw[0],
			Vector3((x0 + x1) * 0.5, (yb + yt) * 0.5, (z0 + z1) * 0.5),
			Vector3(maxf(x1 - x0, 0.5), yt - yb, maxf(z1 - z0, 0.5))
		)


func _add_invisible_wall_box(parent: StaticBody3D, n: String, center: Vector3, size: Vector3) -> void:
	var cs := CollisionShape3D.new()
	cs.name = n
	cs.shape = _box_shape(size)
	cs.position = center
	_add(parent, cs)


# =====================================================================
# 5. Mặt Nước (Ao Làng, Sông Nam, Hồ Ốc Đảo, Hồ Núi) & Thác Nước
# =====================================================================

func _build_water_bodies() -> void:
	var env := _root.get_node("Environment")
	var sea_scene: PackedScene = load(SEA_SCENE)

	# Tách riêng từng lòng hồ/sông với tọa độ khớp chính xác vào mép trong của tường bờ nước
	# [name, cell_x0, cell_x1, cell_z0, cell_z1, bank_h]
	# Trong GridMap (CELL = 2.0), lòng nước từ ô x0..x1 và z0..z1 có tường bờ nằm trong ô viền ngoài cùng,
	# nên mặt nước trải từ (x0 + 0.35)*CELL đến (x1 + 0.65)*CELL sẽ khít 100% vào lòng hồ, không hở mép và không tràn dưới đất liền!
	var water_zones := [
		["VillagePondWater", 11.0, 28.0, 99.0, 118.0, 1],   # Khu 1: Ao Làng
		["SouthRiverWater", 82.0, 90.0, 84.0, 124.0, 1],    # Khu 6: Sông Nam
		["CentralOasisWater", 74.0, 98.0, 52.0, 80.0, 1],   # Khu 7: Hồ Ốc Đảo
		["NorthStraitWater", 78.0, 94.0, 38.0, 51.0, 1],    # Khu 8: Eo Nước Cầu Treo & Đá Nhảy
		["MountainLakeWater", 114.0, 130.0, 16.0, 29.0, 17],# Khu 11: Hồ Núi trên cao (h=17, 34m)
	]
	for wz in water_zones:
		var sea: Node3D = sea_scene.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
		sea.name = wz[0]
		var x0: float = (float(wz[1]) + 0.35) * CELL
		var x1: float = (float(wz[2]) + 0.65) * CELL
		var z0: float = (float(wz[3]) + 0.35) * CELL
		var z1: float = (float(wz[4]) + 0.65) * CELL
		var bank_h: int = wz[5]
		sea.position = Vector3((x0 + x1) * 0.5, _y(bank_h) - 1.35, (z0 + z1) * 0.5)
		sea.scale = Vector3((x1 - x0) / 200.0, 1.0, (z1 - z0) / 200.0)
		_add(env, sea)

	# 5 Thác Nước ở Sông Bắc (Khu 9) + 2 Thác Nước ở Thác Nước Đền (Khu 12)
	# Đặt khớp chính xác trước mặt tường vách đá hướng Nam (z_cliff + 0.58) và co giãn chiều cao đúng bằng độ chênh địa hình:
	var wf_group := _group(_root, "Waterfalls")
	for ct in [
		# [cx, cz_cliff, y_base, height_m, width_scale]
		[86.5, 38.58, _y(1) - 1.35, _y(3) - (_y(1) - 1.35), 1.35],
		[86.5, 33.58, _y(3), _y(6) - _y(3), 1.20],
		[86.5, 28.58, _y(6), _y(9) - _y(6), 1.20],
		[86.5, 23.58, _y(9), _y(12) - _y(9), 1.20],
		[86.5, 18.58, _y(12), _y(15) - _y(12), 1.20],
		[122.0, 40.58, _y(12), _y(15) - _y(12), 1.25], # Thác Nước Đền tầng dưới (h=15 -> h=12)
		[122.0, 34.58, _y(15), _y(17) - _y(15), 1.15], # Thác Nước Đền tầng trên (h=17 -> h=15)
	]:
		var wf := _place_scene(wf_group, WATERFALL_SCENE, "DesertWaterfall", Vector3(float(ct[0]) * CELL, float(ct[2]), float(ct[1]) * CELL), 0.0, float(ct[4]))
		wf.scale.y = float(ct[3]) / 6.0


# =====================================================================
# 6. Hệ thống Đá Chỉ Đường Theo 6 Tuyến Màu Trên Sơ Đồ
# =====================================================================

func _build_route_markers() -> void:
	var routes := _group(_root, "RouteWaypoints")
	var route_defs := [
		# 1. Tuyến Hồng: Thượng Làng -> Cánh Tây Cồn Cát (Đi Lên 1 Chiều) -> Tháp Canh Cổ
		["PinkRoute_Watchtower", Color(1.0, 0.42, 0.68), [
			Vector2(27.5, 53.0), Vector2(27.5, 47.0), Vector2(24.5, 39.5), Vector2(25.5, 31.5), Vector2(25.5, 23.5), Vector2(25.5, 16.5)
		]],
		# 2. Tuyến Xanh Lam: Sông Nam -> Hồ Ốc Đảo -> Cầu Treo -> Cánh Đông Cồn Cát (Đi Xuống 1 Chiều)
		["BlueRoute_RiverToDunes", Color(0.28, 0.72, 1.0), [
			Vector2(76.0, 116.0), Vector2(76.0, 102.0), Vector2(76.0, 88.0), Vector2(70.0, 56.0), Vector2(60.0, 46.5), Vector2(46.0, 46.5),
			Vector2(41.0, 41.0), Vector2(41.0, 33.0), Vector2(41.0, 25.0), Vector2(41.0, 17.5)
		]],
		# 3. Đại Lộ Cam: Thung Lũng Làng -> Hồ Ốc Đảo -> Cao Nguyên Tàn Tích -> Đại Kim Tự Tháp
		["OrangeHighway_Main", Color(0.95, 0.55, 0.18), [
			Vector2(35.0, 71.0), Vector2(48.0, 71.0), Vector2(62.0, 71.0), Vector2(107.5, 71.0), Vector2(126.0, 71.0), Vector2(144.0, 71.0)
		]],
		# 4. Tuyến Xanh Lá: Hồ Ốc Đảo -> Dọc Sông Bắc
		["GreenRoute_NorthRiver", Color(0.45, 0.88, 0.25), [
			Vector2(94.0, 50.0), Vector2(94.0, 42.0), Vector2(94.0, 34.0), Vector2(94.0, 26.0), Vector2(94.0, 18.0)
		]],
		# 5. Tuyến Đỏ: Thác Nước Đền -> Núi Đền -> Cao Nguyên
		["RedRoute_TempleFalls", Color(0.95, 0.28, 0.26), [
			Vector2(120.0, 35.0), Vector2(124.0, 42.0), Vector2(128.0, 50.0), Vector2(128.0, 66.0)
		]],
		# 6. Tuyến Trắng (Núi Đền -> Đỉnh Vọng Cảnh) & Tuyến Vàng (Trạm Cáp Trượt -> Núi Đền)
		["WhiteRoute_LookoutPeak", Color(0.96, 0.96, 0.98), [
			Vector2(146.0, 48.0), Vector2(152.0, 40.0), Vector2(156.0, 32.0), Vector2(160.0, 24.0), Vector2(164.0, 15.0)
		]],
		["YellowRoute_ZiplineReturn", Color(0.98, 0.84, 0.22), [
			Vector2(160.0, 108.0), Vector2(144.0, 100.0), Vector2(144.0, 88.0), Vector2(138.0, 76.0), Vector2(134.0, 68.0)
		]],
	]
	var post_mesh := CylinderMesh.new()
	post_mesh.top_radius = 0.22
	post_mesh.bottom_radius = 0.28
	post_mesh.height = 0.85

	for rd in route_defs:
		var rgroup := _group(routes, rd[0])
		var m := _mat(rd[0], rd[1], true)
		var pts: Array = rd[2]
		for i in pts.size():
			var pt: Vector2 = pts[i]
			var node := _mesh_node("Marker_%d" % (i + 1), post_mesh, m, _p(pt.x, pt.y, 0.42))
			_add(rgroup, node)


# =====================================================================
# 7. Xây dựng Chi tiết 17 Khu Vực & Hệ thống Cơ quan Giải đố (Không dùng Echo)
# =====================================================================

func _build_17_regions_and_puzzles() -> void:
	var regions := _group(_root, "Regions")
	var flora := _group(_root, "DesertFlora")
	var arenas := _group(_root, "CombatArenas")

	# -----------------------------------------------------------------
	# CỤM 1 - KHU 1: AO LÀNG (Tây Nam, bờ cát h = 1 = 2m, lòng hồ h = -1)
	# -----------------------------------------------------------------
	var r1 := _group(regions, "R01_AoLang")
	# Cầu tàu gỗ gãy đặt khớp cao độ mặt đất bờ Bắc Ao Làng (y = _y(1) - 0.82 * scale)
	# để mặt ván gỗ ngang bằng mặt đất (y = 3.0m), đầu bờ nằm trên đất liền (z=98) và mũi cầu nhô ra mặt hồ (z=99..101):
	var pier_scale := 1.08
	_place_scene(r1, BROKEN_PIER_SCENE, "VillagePondPier", Vector3(19.5 * CELL, _y(1) - 0.82 * pier_scale, 99.6 * CELL), 0.0, pier_scale)

	# Chuỗi 3 Lá Sen Ngày/Đêm nối từ mũi Cầu Tàu Gỗ dẫn ra Đảo Nhỏ Kho Báu giữa Ao Làng (x: 20..23, z: 109..112)
	# Đặt ở cao độ _y(1) - 0.12 (ngang bằng mặt sàn Cầu Tàu Gỗ và mặt Đảo Nhỏ h=1) để người chơi chỉ cần nhảy ngang,
	# không bao giờ phải nhảy leo qua 1 block độ cao!
	var lotus_ps: PackedScene = load(LOTUS_SCENE)
	for lp in [[19.5, 102.6], [20.5, 105.2], [21.5, 107.6]]:
		var pad: Node3D = lotus_ps.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
		pad.name = "PondLotus_%d_%d" % [int(lp[0]), int(lp[1])]
		pad.position = Vector3(lp[0] * CELL, _y(1) - 0.12, lp[1] * CELL)
		_add(r1, pad)

	# Rương Kho Báu bí mật trên Đảo Nhỏ giữa Ao Làng (cách mép tường đảo >= 1.5 ô)
	_place_scene(r1, PYRAMID_CHEST_SCENE, "PondIslandChest", _p(22.0, 111.0), PI, 1.15)

	# Lều vải đỏ cam du mục & lửa trại tắt ở bãi cát phía Đông Bắc Ao Làng (đúng vị trí chiếc lều đỏ lẻ phía dưới đường Cam trên hình 3D!)
	_place_scene(r1, TORN_TENT_LARGE_SCENE, "NomadWaysideTent", _p(38.5, 86.5), -0.25, 1.12)
	_place_scene(r1, CAMPFIRE_SCENE, "NomadWaysideCampfire", _p(35.5, 87.5), 0.2, 1.05)

	# Đoàn xe kéo du mục dừng chân lấy nước ven Ao Làng (Nomad Caravan Stop):
	_place_scene(r1, CART_BARREL_SCENE, "NomadPondWaterCart", _p(34.5, 89.2), -0.35, 1.05)
	_place_scene(r1, BARREL_STACK_SCENE, "NomadPondBarrelStack", _p(39.5, 89.5), 0.1, 1.05)
	_place_scene(r1, SUPPLY_PILE_SCENE, "NomadPondSupplyPile", _p(33.5, 86.5), 0.25, 1.0)
	_place_scene(r1, POTTERY_GROUP_SCENE, "NomadPondPottery", _p(36.8, 86.0), 0.0, 1.0)

	# Hệ thực vật & đá ven Ao Làng (đặt cách mép vách nước/vách núi tối thiểu 2 ô để không bao giờ xuyên tường)
	for pp in [
		[13.5, 96.0, 0.2, 1.12],
		[28.5, 96.5, 1.5, 1.18],
		[31.5, 106.0, 2.4, 1.08],
		[31.5, 115.0, 0.9, 1.12],
		[14.0, 120.5, 1.8, 1.05],
	]:
		_place_scene(flora, PALM_SCENE, "PondPalm", _p(pp[0], pp[1]), pp[2], pp[3])
	for ag in [[15.5, 96.5, 0.4, 1.0], [27.0, 97.0, 1.2, 1.05], [30.5, 109.0, 2.1, 1.0]]:
		_place_scene(flora, AGAVE_SCENE, "PondAgave", _p(ag[0], ag[1]), ag[2], ag[3])
	for gr in [[16.5, 95.5, 0.1, 1.1], [22.5, 96.5, 1.4, 1.15], [29.5, 102.0, 0.8, 1.1]]:
		_place_scene(flora, GRASS_SCENE, "PondGrass", _p(gr[0], gr[1]), gr[2], gr[3])
	for bd in [[12.5, 94.5, 0.5, 1.05], [33.5, 118.0, 1.7, 1.1]]:
		_place_scene(r1, BOULDER_SCENE, "PondShoreBoulder", _p(bd[0], bd[1]), bd[2], bd[3])

	_mark_combat_arena(arenas, "Arena01_AoLangShore", _p(26.0, 93.0), Vector2(22, 16))

	# -----------------------------------------------------------------
	# CỤM 1 - KHU 2: THUNG LŨNG LÀNG (Tây, đáy bậc thang h=1..3, sườn núi Tây h=3->6->9)
	# -----------------------------------------------------------------
	var r2 := _group(regions, "R02_ThungLungLang")
	# Quần thể 9 tòa nhà đất nung (`DesertModularHouse`) bố trí tập trung bên sườn Tây thung lũng (x: 18..32),
	# có độ cao đa dạng từ 1 tầng (height=2 -> 4m), 2 tầng (height=3 -> 6m) đến Tháp Canh Làng 3 tầng (height=4 -> 8m)
	# tạo nên hình khối bậc thang cam đất đặc trưng y hệt sơ đồ 3D, đồng thời giải phóng hoàn toàn Quảng Trường phía Đông!
	var houses := [
		# [name, cx, cz, yaw, length_cells, depth_cells, height_cells, style_idx]
		# 1. Cụm Nam (Tiền Thung Lũng, h = 1, z: 76..89):
		["House_SouthWest_1F", 20.0, 83.0, 0.0, 4, 3, 2, 0],     # 8×6×4 m
		["House_SouthEast_1F", 28.5, 84.0, 0.0, 3, 2, 2, 0],     # 6×4×4 m
		# 2. Cụm Trung Tâm (Sườn Tây Quảng Trường Giếng Cạn, h = 2, z: 63..75):
		["House_MidWest_2F", 20.0, 70.5, 0.0, 4, 3, 3, 0],       # 8×6×6 m (Nhà lớn 2 tầng tựa sườn núi Tây, nóc y=11m)
		["House_MidNorth_Bazaar", 20.5, 65.0, 0.0, 4, 2, 2, 2],  # 8×4×4 m (Dãy phố chợ cổ)
		["House_MidCenter_1F", 25.0, 69.0, 0.0, 3, 2, 2, 0],     # 6×4×4 m (Nhà 1 tầng chứa Rương Ẩn, nóc y=9m)
		["House_EastGate_Tower", 31.5, 72.5, 0.0, 2, 2, 3, 0],   # 4×4×6 m (Tháp hẹp cao đứng đầu Đại lộ Cam đúng như hình 3D!)
		# 3. Cụm Bắc (Thượng Làng, h = 3, z: 52..62):
		["House_UpperWest_2F", 20.5, 59.5, 0.0, 4, 2, 3, 2],     # 8×4×6 m
		["House_UpperMid_2F", 34.0, 59.0, 0.0, 3, 2, 3, 0],      # 6×4×6 m
		["House_UpperNorth_3F_Tower", 20.5, 54.5, 0.0, 3, 3, 4, 0], # 6×6×8 m (Tòa tháp 3 tầng cao nhất đứng sát bên trái Cổng Tuyến Hồng!)
	]
	for hcfg in houses:
		_place_modular_house(r2, hcfg[0], _p(hcfg[1], hcfg[2]), hcfg[3], hcfg[4], hcfg[5], hcfg[6], hcfg[7])

	# Giếng Cạn Cổ đặt ở phía Bắc Quảng Trường Làng (x=43.0, z=65.5, h=2) để chừa trọn lòng quảng trường & Đại lộ Cam thông thoáng
	_place_scene(r2, DRY_WELL_SCENE, "VillagePlazaWell", _p(43.0, 65.5), 0.15, 1.15)
	# Xe kéo nước và cụm thùng gỗ tích trữ tại Giếng Cạn Cổ:
	_place_scene(r2, CART_BARREL_SCENE, "WellWaterCart", _p(45.5, 66.0), -0.3, 1.05)
	_place_scene(r2, BARREL_STACK_SCENE, "WellBarrelStack", _p(45.8, 63.8), 0.0, 1.05)

	# 1. Rương Kho Báu Ẩn trên nóc nhà 1 tầng House_MidCenter_1F (Parkour từ sườn Tây -> nóc nhà 2 tầng -> nóc 1 tầng)
	_place_scene(r2, PYRAMID_CHEST_SCENE, "VillageRoofSecretChest", _p(25.0, 69.0, 4.0), 0.0, 1.15)
	var pot_roof := _place_scene(r2, DESTRUCTIBLE_CONTAINER_SCENE, "Pot_VillageRoof", _p(25.6, 68.8, 4.0), 0.2, 1.0)
	pot_roof.set("kind", 0) # Kind.CLAY_POT

	# Mõm đá sa thạch gờ nhảy sườn Tây vươn ra nóc nhà 2 tầng House_MidWest_2F (h=5 -> y=11m)
	_place_scene(r2, BOULDER_SCENE, "WestCliffJumpOutcrop", _p(15.5, 70.5), 0.0, 1.25)

	# 2. Hệ thống 4 Cụm Thùng Gỗ & Bình Gốm phá hủy được (DestructibleContainer):
	# Cụm 1 (Hạ Làng): Nép chân bậc thang đá sang bờ Bắc Ao Làng
	var crate_lower := _place_scene(r2, DESTRUCTIBLE_CONTAINER_SCENE, "Crate_LowerVillage", _p(32.5, 83.5), 0.15, 1.05)
	crate_lower.set("kind", 1) # Kind.WOODEN_CRATE
	var pot_lower := _place_scene(r2, DESTRUCTIBLE_CONTAINER_SCENE, "Pot_LowerVillage", _p(33.2, 83.8), -0.3, 0.95)
	pot_lower.set("kind", 0)

	# Cụm 2 (Phố Chợ Cổ Bazaar): Dưới chân hiên chợ sát tường nhà
	var pot_bazaar1 := _place_scene(r2, DESTRUCTIBLE_CONTAINER_SCENE, "Pot_Bazaar_A", _p(24.5, 65.5), 0.4, 1.0)
	pot_bazaar1.set("kind", 0)
	var pot_bazaar2 := _place_scene(r2, DESTRUCTIBLE_CONTAINER_SCENE, "Pot_Bazaar_B", _p(25.0, 64.8), -0.5, 1.1)
	pot_bazaar2.set("kind", 0)

	# Dãy Sạp Chợ Phiên Hoang Mạc & Bến Xe Hàng (Desert Bazaar Stalls & Caravan Carts):
	_place_scene(r2, MARKET_STALL_STOCKED_SCENE, "BazaarStall_Stocked", _p(23.5, 65.5), 0.15, 1.05)
	_place_scene(r2, MARKET_STALL_SCENE, "BazaarStall_Counter", _p(27.2, 65.5), 0.10, 1.05)
	_place_scene(r2, MARKET_STALL_SINGLE_SCENE, "BazaarStall_Single", _p(23.5, 62.6), 0.0, 1.05)
	_place_scene(r2, MARKET_CANOPY_SCENE, "BazaarCanopy_Shade", _p(27.5, 62.6), 0.0, 1.05)
	_place_scene(r2, CART_EMPTY_SCENE, "BazaarCart_Resting", _p(27.5, 62.6), 0.08, 1.0)
	_place_scene(r2, POTTERY_GROUP_SCENE, "BazaarPotteryGroup", _p(25.5, 66.8), 0.0, 1.05)

	# Bến xe hàng thương buôn (Trạm dỡ hàng bên Tháp Cổng Đông House_EastGate_Tower):
	_place_scene(r2, CART_SUPPLIES_SCENE, "DepotSupplyCart", _p(30.2, 70.2), 0.4, 1.05)
	_place_scene(r2, SUPPLY_PILE_SCENE, "DepotSupplyPile", _p(29.5, 72.5), -0.2, 1.05)

	# Cụm 3 (Rìa Đông Bắc Quảng Trường): Góc tường đá dẫn lên Thượng Làng
	var crate_plaza := _place_scene(r2, DESTRUCTIBLE_CONTAINER_SCENE, "Crate_PlazaEast", _p(50.5, 64.0), 0.35, 1.1)
	crate_plaza.set("kind", 1)
	var pot_plaza := _place_scene(r2, DESTRUCTIBLE_CONTAINER_SCENE, "Pot_PlazaEast", _p(51.2, 64.5), -0.2, 0.9)
	pot_plaza.set("kind", 0)

	# 3. Phế tích chiến trường quanh viền Quảng Trường Làng (DesertBattleRemains + Lửa trại tàn + Đá sụp):
	# Lửa trại tàn ở góc Nam Quảng Trường
	_place_scene(r2, CAMPFIRE_SCENE, "VillagePlazaCampfire", _p(42.0, 74.0), 0.1, 1.1)

	# 3 Cụm di tích vũ khí/khiên cắm cát sa mạc kể chuyện chiến trường cổ
	var remains_east := _place_scene(r2, BATTLE_REMAINS_SCENE, "BattleRemains_PlazaEast", _p(50.5, 73.5), -0.4, 1.1)
	remains_east.set("style", 0) # Style.SPEAR_AND_SHIELD
	remains_east.set("random_seed", 101)

	var remains_sw := _place_scene(r2, BATTLE_REMAINS_SCENE, "BattleRemains_PlazaSW", _p(35.0, 74.5), 0.6, 1.15)
	remains_sw.set("style", 1) # Style.TWIN_SPEARS
	remains_sw.set("random_seed", 202)

	var remains_north := _place_scene(r2, BATTLE_REMAINS_SCENE, "BattleRemains_PlazaNorth", _p(46.0, 64.5), 0.2, 1.0)
	remains_north.set("style", 2) # Style.FALLEN_SHIELD
	remains_north.set("random_seed", 303)

	# Khối đá sa thạch sụp đổ cạnh Giếng Cạn Cổ
	_place_scene(r2, BOULDER_SCENE, "WellRuinedBoulder", _p(40.5, 64.8), 0.5, 1.25)

	# Thùng gỗ vỡ & Hàng rào gỗ gãy chỉ đặt gọn gàng sát vách nhà, không cản đường đi hay bãi đánh quái
	for cr in [[24.8, 72.2, 0.3], [24.8, 84.2, -0.2], [31.8, 67.5, 0.4], [24.2, 55.2, 0.1]]:
		_place_scene(r2, RUINED_CRATES_SCENE, "VillageCrates", _p(cr[0], cr[1]), cr[2], 1.0)
	for fc in [[17.5, 87.5, 0.0], [32.5, 84.5, 0.0], [48.5, 64.5, 0.0]]:
		_place_scene(r2, BROKEN_FENCE_SCENE, "VillageFence", _p(fc[0], fc[1]), fc[2], 1.0)
	for sg in [[17.0, 77.5, 0.5, 1.05], [49.5, 78.5, 1.8, 1.1], [48.0, 55.0, 0.9, 1.05]]:
		_place_scene(flora, SAGUARO_SCENE, "VillageSaguaro", _p(sg[0], sg[1]), sg[2], sg[3])

	# Puzzle Khu 2 (Thượng Làng): Kết hợp đẩy Khối Đá Đối Trọng (`PushBoulder`) đè Bệ Cảm Ứng (`PressureSwitch`)
	# + kích hoạt Trụ Phong Linh Đầu Làng (`WindChimeTotem`) để mở Cổng Đá Bắc (`VillageNorthGate` tại x=28.0, z=51.8) dẫn vào Đường 1 Chiều Cồn Cát!
	var village_sw := _make_pressure_switch(r2, "VillageUpperSwitch", _p(34.5, 54.5))
	var village_boulder := _make_push_boulder(r2, "VillageCounterweightBoulder", _p(38.5, 54.5))
	var village_chime := _place_scene(r2, WIND_CHIME_SCENE, "VillageUpperChime", _p(24.5, 53.5), 0.0, 1.08)
	village_chime.set("stay_on", true)
	var village_gate := _make_sandstone_gate(r2, "VillageNorthGate", _p(28.0, 51.8), 8.2, [village_sw, village_chime])
	_mark_combat_arena(arenas, "Arena02_VillagePlaza", _p(42.0, 70.0), Vector2(30, 22))
	_UnusedRef(village_boulder, village_gate)

	# -----------------------------------------------------------------
	# CỤM 2 - KHU 3: [ĐÃ SỬA] CỒN CÁT (Đường Đi Vòng Lặp 1 Chiều: Cánh Tây Đi Lên -> Cánh Đông Đi Xuống)
	# -----------------------------------------------------------------
	var r3 := _group(regions, "R03_ConCat")
	var tree_ps: PackedScene = load(DESERT_TREE_SCENE)

	# 1. Hố Cát Lún (`QuicksandPit`) bố trí lệch bên sườn đường để tạo thử thách né bẫy dọc hành trình 1 chiều:
	for qp in [[20.5, 47.0], [29.0, 39.5], [20.0, 31.5], [38.0, 36.8]]:
		_place_scene(r3, QUICKSAND_PIT_SCENE, "DuneQuicksand", _p(qp[0], qp[1]), 0.0, 1.08)

	# 2. 4 Mạch Phun Cát Nhiệt (`ThermalSandGeyser`) dọc Cánh Tây đưa Foxy bay vọt qua 4 Gờ Đá 1 Chiều (z = 43, 35, 27, 19)
	for gp_cfg in [
		[27.5, 44.8, 15.5, 9.5, 0.0], # Bay qua Gờ Đá #1 (z=43, h=7) đáp xuống Thềm Tây 2 (h=6)
		[23.5, 36.8, 15.5, 9.5, 0.0], # Bay qua Gờ Đá #2 (z=35, h=9) đáp xuống Thềm Tây 3 (h=8)
		[25.5, 28.8, 15.5, 9.5, 0.0], # Bay qua Gờ Đá #3 (z=27, h=11) đáp xuống Thềm Tây 4 (h=10)
		[25.5, 20.8, 15.5, 8.5, 0.0], # Bay qua Gờ Đá #4 (z=19, h=12) đáp vào Sân Tháp Canh Cổ (h=11)
	]:
		var gey := _place_scene(r3, SAND_GEYSER_SCENE, "DuneSandGeyser", _p(gp_cfg[0], gp_cfg[1]), 0.0, 1.15)
		gey.set("always_on", true)
		gey.set("updraft_speed", gp_cfg[2])
		gey.set("lift_height", gp_cfg[3])
		gey.set("phase_offset", gp_cfg[4])

	# 3. Cột đá cổ, Xương rồng & Cây bụi chạy dọc SỐNG NÚI NGĂN ĐÔI (x: 32.5..34.0, z: 19..50)
	#    Tạo bức tường thiên nhiên phân tách rõ rệt Cánh Tây (Đi Lên) và Cánh Đông (Đi Xuống):
	for sp_z in [49.0, 44.5, 40.0, 35.5, 31.0, 26.5, 22.0]:
		_place_scene(r3, PILLAR_ROCK_SCENE, "SpineDivideRock", _p(33.5, sp_z), sp_z * 0.3, 1.18)
	for sp_sg in [[33.2, 47.0, 0.4, 1.12], [33.8, 38.0, 1.6, 1.15], [33.2, 29.0, 0.8, 1.12], [33.8, 20.5, 2.1, 1.1]]:
		_place_scene(flora, SAGUARO_SCENE, "SpineDivideSaguaro", _p(sp_sg[0], sp_sg[1]), sp_sg[2], sp_sg[3])
	for sp_tr in [[33.5, 50.5], [33.5, 42.0], [33.5, 33.5], [33.5, 24.5]]:
		var dt_sp: Node3D = tree_ps.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
		dt_sp.name = "SpineDivideTree_%d" % int(sp_tr[1])
		dt_sp.position = _p(sp_tr[0], sp_tr[1])
		dt_sp.set("size", DESERT_TREE_SCRIPT.Size.MEDIUM)
		_add(flora, dt_sp)

	# 4. Hàng rào gỗ định hướng (`BrokenFence`), Đài lửa & Cây bụi tạo CỔNG PHỄU 1 CHIỀU trên mỗi Gờ Đá Cánh Tây & Bậc Nhảy Cánh Đông:
	# - Hai bên 4 Gờ Đá 1 Chiều ở Cánh Tây (chừa đúng cửa đáp ở giữa cho Mạch Phun Cát):
	for wf in [
		[20.0, 43.5, 0.0], [23.0, 43.5, 0.0], [30.5, 43.5, 0.0],
		[19.0, 35.5, 0.0], [27.5, 35.5, 0.0], [30.5, 35.5, 0.0],
		[19.5, 27.5, 0.0], [22.0, 27.5, 0.0], [29.5, 27.5, 0.0],
		[19.5, 19.5, 0.0], [22.0, 19.5, 0.0], [29.5, 19.5, 0.0],
	]:
		_place_scene(r3, BROKEN_FENCE_SCENE, "WestOneWayLipFence", _p(wf[0], wf[1]), wf[2], 1.05)

	# - Hai bên 7 Bậc Nhảy Xuống 1 Chiều ở Cánh Đông (x: 36..38 bên trái và x: 44.5..46.5 bên phải, chừa máng trượt đá x: 39..43 ở giữa!):
	for ef_z in [22.4, 26.4, 30.4, 34.4, 38.4, 42.4, 51.2]:
		_place_scene(r3, BROKEN_FENCE_SCENE, "EastOneWayStepFenceL", _p(36.8, ef_z), 0.0, 1.05)
		_place_scene(r3, BROKEN_FENCE_SCENE, "EastOneWayStepFenceR", _p(45.2, ef_z), 0.0, 1.05)

	# - Cây bụi sa mạc, Thùng gỗ vỡ, Đá tảng & Xương rồng dọc hai bên hành lang Cánh Tây & Cánh Đông:
	for bush_pt in [
		[18.2, 48.5], [18.2, 41.0], [30.5, 41.0], [18.2, 33.0], [18.2, 24.5],
		[36.2, 20.5], [45.5, 24.5], [36.2, 28.5], [45.5, 32.5], [36.2, 40.5], [36.5, 49.5], [46.5, 49.5],
	]:
		var b_node: Node3D = tree_ps.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
		b_node.name = "DuneGuideBush_%d_%d" % [int(bush_pt[0]), int(bush_pt[1])]
		b_node.position = _p(bush_pt[0], bush_pt[1])
		b_node.set("size", DESERT_TREE_SCRIPT.Size.BUSH)
		_add(flora, b_node)

	for d_sg in [[18.0, 45.5, 0.3, 1.08], [18.0, 38.0, 1.2, 1.1], [18.0, 22.0, 0.7, 1.08], [45.8, 21.0, 1.5, 1.1], [46.2, 36.5, 0.4, 1.08]]:
		_place_scene(flora, SAGUARO_SCENE, "DuneSideSaguaro", _p(d_sg[0], d_sg[1]), d_sg[2], d_sg[3])
	for d_ag in [[29.8, 46.5, 0.5, 1.05], [21.0, 38.5, 1.4, 1.05], [36.5, 25.0, 0.8, 1.05], [44.8, 40.5, 1.9, 1.05]]:
		_place_scene(flora, AGAVE_SCENE, "DuneSideAgave", _p(d_ag[0], d_ag[1]), d_ag[2], d_ag[3])
	for d_bd in [[18.5, 49.8, 0.4, 1.05], [30.2, 30.0, 1.1, 1.08], [45.5, 28.5, 0.6, 1.05]]:
		_place_scene(r3, BOULDER_SCENE, "DuneSideBoulder", _p(d_bd[0], d_bd[1]), d_bd[2], d_bd[3])
	for d_cr in [[29.5, 48.5, 0.2], [19.2, 25.5, -0.3], [36.8, 44.5, 0.4]]:
		_place_scene(r3, RUINED_CRATES_SCENE, "DuneWayCrates", _p(d_cr[0], d_cr[1]), d_cr[2], 1.0)

	# 2 Đài lửa cổ (`PyramidTorch`) đánh dấu Cổng Xuất Phát 1 Chiều ở Cánh Tây và Cửa Rơi 1 Chiều ở đầu Cánh Đông:
	_place_scene(r3, PYRAMID_TORCH_SCENE, "WestAscentStartTorchL", _p(25.2, 50.2), 0.0, 1.15)
	_place_scene(r3, PYRAMID_TORCH_SCENE, "WestAscentStartTorchR", _p(29.8, 50.2), 0.0, 1.15)
	_place_scene(r3, PYRAMID_TORCH_SCENE, "EastDescentStartTorchL", _p(38.2, 18.8), 0.0, 1.15)
	_place_scene(r3, PYRAMID_TORCH_SCENE, "EastDescentStartTorchR", _p(43.8, 18.8), 0.0, 1.15)

	_mark_combat_arena(arenas, "Arena03_SandDunesMid", _p(24.5, 39.5), Vector2(22, 14))

	# -----------------------------------------------------------------
	# CỤM 2 - KHU 4: [MỚI] THÁP CANH CỔ (Đỉnh Tây Bắc, Sân Trước h=11 -> Đài Thượng h=12)
	# -----------------------------------------------------------------
	var r4 := _group(regions, "R04_ThapCanhCo")
	_place_scene(r4, WATCHTOWER_SCENE, "AncientWatchtowerMain", _p(31.0, 9.5), 0.0, 1.25)
	# Puzzle Khu 4: 3 Trụ Phong Linh (`WindChimeTotem`) ở Sân Trước (h=11) mở cổng `WatchtowerSanctumGate` lên Đài Thượng (h=12)
	var chime1 := _place_scene(r4, WIND_CHIME_SCENE, "WatchtowerChime1", _p(21.0, 16.0), 0.0, 1.1)
	var chime2 := _place_scene(r4, WIND_CHIME_SCENE, "WatchtowerChime2", _p(31.0, 17.2), 0.0, 1.1)
	var chime3 := _place_scene(r4, WIND_CHIME_SCENE, "WatchtowerChime3", _p(37.5, 16.0), 0.0, 1.1)
	chime1.set("stay_on", true)
	chime2.set("stay_on", true)
	chime3.set("stay_on", true)
	_make_sandstone_gate(r4, "WatchtowerSanctumGate", _p(31.0, 13.6), 8.2, [chime1, chime2, chime3])
	_place_scene(r4, PYRAMID_CHEST_SCENE, "WatchtowerChest", _p(31.0, 11.8), 0.0, 1.2)

	# Trang trí hàng rào cổ, cột đá, thùng gỗ & thực vật quanh Sân Tháp Canh Cổ để dẫn hướng từ Tây sang Cửa Xuống 1 Chiều phía Đông:
	for wt_fc in [[20.0, 13.8, 0.0], [25.5, 13.8, 0.0], [36.5, 13.8, 0.0], [42.0, 13.8, 0.0]]:
		_place_scene(r4, BROKEN_FENCE_SCENE, "WatchtowerTerraceFence", _p(wt_fc[0], wt_fc[1]), wt_fc[2], 1.05)
	for wt_rk in [[18.5, 9.5, 0.3, 1.2], [43.5, 9.5, -0.4, 1.2]]:
		_place_scene(r4, PILLAR_ROCK_SCENE, "WatchtowerFlankRock", _p(wt_rk[0], wt_rk[1]), wt_rk[2], wt_rk[3])
	for wt_cr in [[19.5, 17.2, 0.2], [43.5, 15.2, -0.3]]:
		_place_scene(r4, RUINED_CRATES_SCENE, "WatchtowerSupplyCrates", _p(wt_cr[0], wt_cr[1]), wt_cr[2], 1.05)

	_mark_combat_arena(arenas, "Arena04_WatchtowerCourtyard", _p(31.0, 16.2), Vector2(28, 12))

	# -----------------------------------------------------------------
	# CỤM 1 - KHU 5: SƯỜN NÚI NAM (Đông Nam Ao Làng, đồi bậc thang h = 1 -> 2 -> 3 -> 4)
	# -----------------------------------------------------------------
	var r5 := _group(regions, "R05_SuonNuiNam")
	# Các cột đá sa thạch, xương rồng Saguaro và Rương Kho Báu trên Đỉnh Đồi Sườn Núi Nam (x: 48..62, z: 100..110, h=4)
	for rk in [[50.5, 102.5, 0.4, 1.15], [59.5, 102.5, 1.2, 1.2], [47.0, 112.0, 0.8, 1.1]]:
		_place_scene(r5, PILLAR_ROCK_SCENE, "SouthSlopeRock", _p(rk[0], rk[1]), rk[2], rk[3])
	for sg in [[44.5, 96.5, 0.5, 1.05], [64.5, 96.5, 1.4, 1.1], [46.5, 116.5, 2.1, 1.05], [63.5, 116.5, 0.9, 1.08]]:
		_place_scene(flora, SAGUARO_SCENE, "SouthSlopeCactus", _p(sg[0], sg[1]), sg[2], sg[3])
	for cl in [[51.0, 108.0, 0.3, 1.05], [59.0, 108.0, 1.7, 1.05]]:
		_place_scene(flora, CLUSTER_SCENE, "SouthSlopeBarrel", _p(cl[0], cl[1]), cl[2], cl[3])
	_place_scene(r5, PYRAMID_CHEST_SCENE, "SouthSlopeSummitChest", _p(55.0, 102.5), 0.0, 1.15)
	_mark_combat_arena(arenas, "Arena05_SouthMountainPass", _p(55.0, 106.0), Vector2(22, 18))

	# -----------------------------------------------------------------
	# KHU 6: [ĐÃ SỬA] SÔNG NAM (Nam Trung Tâm, lòng sông x: 82..90, hai bờ h=1)
	# -----------------------------------------------------------------
	var r6 := _group(regions, "R06_SongNam")
	# Cầu cảng gỗ gãy bờ Tây Sông Nam (nhô từ x=81 ra lòng sông x=82..84, mặt sàn gỗ ngang bằng bờ h=1)
	var sr_pier_scale := 1.08
	_place_scene(r6, BROKEN_PIER_SCENE, "SouthRiverBrokenPier", Vector3(82.6 * CELL, _y(1) - 0.82 * sr_pier_scale, 116.0 * CELL), PI * 0.5, sr_pier_scale)
	# Cầu Treo Sông Nam bắc qua chỗ thu hẹp (x: 84..88 = 10m), tâm tại x = 86.5, scale = 1.45 (dài 11.4m)
	# giúp 2 trụ cầu đứng vững 100% trên hai mố đất liền (x=83 và x=89) ở cao độ _y(1)!
	_place_scene(r6, SUSPENSION_BRIDGE_SCENE, "SouthRiverBridge", Vector3(86.5 * CELL, _y(1) - 0.12, 98.0 * CELL), PI * 0.5, 1.45)
	var sr_wheel := _make_water_wheel(r6, "SouthRiverWaterWheel", _p(80.5, 95.0))
	_make_sandstone_gate(r6, "SouthRiverEastGate", _p(92.5, 98.0), 8.2, [sr_wheel], PI * 0.5)
	_mark_combat_arena(arenas, "Arena06_SouthRiverBank", _p(76.0, 104.0), Vector2(20, 26))

	# -----------------------------------------------------------------
	# KHU 7: [ĐÃ SỬA] HỒ ỐC ĐẢO (Trung tâm bản đồ, h=1 + Trụ Nhật Nguyệt #1)
	# -----------------------------------------------------------------
	var r7 := _group(regions, "R07_HoOcDao")
	# 2 Lều vải du mục đỏ cam lớn ở bờ Tây & Tây Nam đúng như sơ đồ 3D
	_place_scene(r7, TORN_TENT_LARGE_SCENE, "OasisRedTentNorth", _p(66.0, 58.0), 0.35, 1.15)
	_place_scene(r7, TORN_TENT_LARGE_SCENE, "OasisRedTentSouth", _p(62.0, 76.0), -0.25, 1.15)
	_place_scene(r7, TORN_TENT_SMALL_SCENE, "OasisCampTentSmall", _p(66.0, 79.0), 0.15, 1.1)
	_place_scene(r7, CAMPFIRE_SCENE, "OasisCampfire", _p(65.0, 73.0), 0.0, 1.1)
	for op in [[69.0, 62.0], [70.0, 70.0], [84.0, 64.0], [88.0, 68.0], [101.0, 60.0], [101.0, 72.0]]:
		_place_scene(flora, PALM_SCENE, "OasisPalmTree", _p(op[0], op[1]), 0.8, 1.25)

	# TRỤ NHẬT NGUYỆT #1 (`SunMoonTotem`) đặt tại Đảo Cọ Trung Tâm Hồ Ốc Đảo!
	_place_scene(r7, SUN_MOON_TOTEM_SCENE, "OasisSunMoonTotem_1", _p(86.0, 66.0), 0.0, 1.25)

	# Chuỗi Đá Nhảy Ngọc Lam nối từ bờ Tây (x=73) sang Đảo Giữa Hồ (x=82) và sang Bờ Đông (x=99)
	for sx in [75.5, 78.0, 80.5, 92.0, 94.5, 97.0]:
		var st_stone := _place_scene(r7, STEPPING_STONE_CYAN_SCENE, "OasisSteppingStone", Vector3(sx * CELL, _y(1) - 0.15, 66.0 * CELL), 0.0, 1.05)
		st_stone.set("mode", 0) # ALWAYS_ACTIVE để vào đảo kích hoạt Trụ Nhật Nguyệt #1
	_mark_combat_arena(arenas, "Arena07_OasisWestCamp", _p(64.0, 66.0), Vector2(28, 22))

	# -----------------------------------------------------------------
	# KHU 8: [MỚI] CẦU TREO & ĐÁ NHẢY (Eo Bắc Hồ Ốc Đảo, h=1)
	# -----------------------------------------------------------------
	var r8 := _group(regions, "R08_CauTreoVaDaNhay")
	# Cầu Treo Bắc Hồ Ốc Đảo bắc từ Bờ Tây (x=77) sang Đảo Đá Trung Gian (x=83..85), tâm tại x = 80.5, scale = 1.45 (dài 11.4m)
	# giúp cả 2 đầu cầu đều đặt vững chãi trên mặt đất _y(1)!
	_place_scene(r8, SUSPENSION_BRIDGE_SCENE, "NorthOasisSuspensionBridge", Vector3(80.5 * CELL, _y(1) - 0.12, 44.0 * CELL), PI * 0.5, 1.45)
	# Từ Đảo Đá Trung Gian (x=85) sang Bờ Đông (x=95) là chuỗi Đá Nhảy Ngọc Lam trồi lên vào Ban Đêm!
	for pt in [[87.2, 44.0], [89.8, 44.0], [92.4, 44.0]]:
		var night_stone := _place_scene(r8, STEPPING_STONE_CYAN_SCENE, "NightTideStone", Vector3(pt[0] * CELL, _y(1) - 0.1, pt[1] * CELL), 0.0, 1.1)
		night_stone.set("mode", 1) # NIGHT_RISE: Nổi lên khi bật Ban Đêm tại Trụ Nhật Nguyệt #1!
	_make_crumble_bridge(r8, "OasisCrumblePlank1", Vector3(86.0 * CELL, _y(1) - 0.1, 56.0 * CELL))
	_make_crumble_bridge(r8, "OasisCrumblePlank2", Vector3(86.0 * CELL, _y(1) - 0.1, 53.0 * CELL))

	# -----------------------------------------------------------------
	# KHU 9: SÔNG BẮC - ĐẠI THÁC 5 TẦNG (h=4 -> 16 = 8m -> 32m)
	# -----------------------------------------------------------------
	var r9 := _group(regions, "R09_SongBac")
	# Đặt 5 Bệ Đá Ngọc Lam lớn giữa dòng thác đúng như 5 bậc xanh lam trên hình 3D + Mạch Phun Cát/Nước hai bên bờ
	for tier in [
		[86.5, 35.5, 4],
		[86.5, 30.5, 7],
		[86.5, 25.5, 10],
		[86.5, 20.5, 13],
		[86.5, 15.5, 16],
	]:
		_place_scene(r9, STEPPING_STONE_CYAN_SCENE, "NorthRiverCascadeStone", Vector3(tier[0] * CELL, _y(tier[2]) - 0.2, tier[1] * CELL), 0.0, 1.65)
		var gey_r := _place_scene(r9, SAND_GEYSER_SCENE, "CascadeUpdraft", Vector3((tier[0] + 6.0) * CELL, _y(tier[2] - 3), (tier[1] + 2.5) * CELL), 0.0, 1.05)
		gey_r.set("always_on", true)
		gey_r.set("updraft_speed", 14.5)
		gey_r.set("lift_height", 8.5)
	_mark_combat_arena(arenas, "Arena09_NorthRiverTerrace", _p(78.0, 25.0), Vector2(20, 16))

	# -----------------------------------------------------------------
	# KHU 10: SƯỜN NÚI BẮC (Đỉnh Bắc, h=19 = 38m)
	# -----------------------------------------------------------------
	var r10 := _group(regions, "R10_SuonNuiBac")
	var dam_sw1 := _make_pressure_switch(r10, "NorthDamSwitchW", _p(82.0, 9.5))
	var dam_sw2 := _make_pressure_switch(r10, "NorthDamSwitchE", _p(92.0, 9.5))
	_make_push_boulder(r10, "NorthDamBoulderW", _p(79.0, 9.5))
	_make_push_boulder(r10, "NorthDamBoulderE", _p(95.0, 9.5))
	_make_sandstone_gate(r10, "NorthDamEastGate", _p(105.5, 11.0), 8.2, [dam_sw1, dam_sw2], PI * 0.5)
	_place_scene(r10, PYRAMID_CHEST_SCENE, "NorthRidgeChest", _p(87.0, 7.5), 0.0, 1.2)
	_mark_combat_arena(arenas, "Arena10_NorthRidgePlaza", _p(87.0, 10.0), Vector2(30, 22))

	# -----------------------------------------------------------------
	# KHU 11: HỒ NÚI (Đông Bắc, h=17 = 34m) & Chuỗi 6 Đá Nhảy Chéo
	# -----------------------------------------------------------------
	var r11 := _group(regions, "R11_HoNui")
	# Chuỗi 6 viên Đá Nhảy Ngọc Lam chạy chéo qua vịnh Đông Bắc Hồ Ốc Đảo (cùng cao độ _y(1) - 0.12 để nhảy ngang không cần leo block!)
	for diag_i in 6:
		var dx := 88.5 + float(diag_i) * 1.9
		var dz := 60.5 - float(diag_i) * 1.9
		_place_scene(r11, STEPPING_STONE_CYAN_SCENE, "MountainLakeDiagStone", Vector3(dx * CELL, _y(1) - 0.12, dz * CELL), 0.25, 1.15)
	for mp in [[112.0, 18.0], [132.0, 18.0], [122.0, 14.0]]:
		_place_scene(flora, PALM_SCENE, "MountainLakePalm", _p(mp[0], mp[1]), 0.5, 1.1)
	_mark_combat_arena(arenas, "Arena11_MountainLakeNorth", _p(122.0, 14.5), Vector2(24, 20))

	# -----------------------------------------------------------------
	# KHU 12: [MỚI] THÁC NƯỚC ĐỀN & CỔNG ĐÁ CỔ TÍM (h=17 -> 12 = 34m -> 24m)
	# -----------------------------------------------------------------
	var r12 := _group(regions, "R12_ThacNuocDen")
	# Cổng Đá Cổ Màu Tím (`PurpleAncientGate`) đúng vị trí đầu Tuyến Chấm Đỏ trên hình 3D!
	_place_scene(r12, PURPLE_GATE_SCENE, "TempleFallsPurpleGate", _p(114.0, 35.5), 0.15, 1.25)
	var tf_chime1 := _place_scene(r12, WIND_CHIME_SCENE, "FallsChimeW", _p(110.0, 36.5), 0.0, 1.1)
	var tf_chime2 := _place_scene(r12, WIND_CHIME_SCENE, "FallsChimeE", _p(118.0, 36.5), 0.0, 1.1)
	tf_chime1.set("stay_on", true)
	tf_chime2.set("stay_on", true)
	_make_sandstone_gate(r12, "TempleFallsSealGate", _p(114.0, 39.5), 6.5, [tf_chime1, tf_chime2])
	_mark_combat_arena(arenas, "Arena12_TempleFallsTerrace", _p(120.0, 42.0), Vector2(22, 20))

	# -----------------------------------------------------------------
	# KHU 13: NÚI ĐỀN (Bình nguyên Đông, h=12..13 = 24-26m + Trụ Nhật Nguyệt #2 & Trận Gương)
	# -----------------------------------------------------------------
	var r13 := _group(regions, "R13_NuiDen")
	# Ngôi Đền Cổ 4 Cột Lớn màu vàng sáng (`SandstoneTemple`)
	_place_scene(r13, SANDSTONE_TEMPLE_SCENE, "GrandSandstoneTemple", _p(133.0, 56.5), 0.0, 1.35)

	# TRỤ NHẬT NGUYỆT #2 (`SunMoonTotem`) đặt tại Quảng trường Sân Đền!
	_place_scene(r13, SUN_MOON_TOTEM_SCENE, "TempleSunMoonTotem_2", _p(133.0, 67.5), 0.0, 1.25)

	# Hệ thống 4 Gương Phản Chiếu (`SolarMirror`) & 2 Cột Thu Sáng (`LightObelisk`)
	var m_emit_w := _place_scene(r13, SOLAR_MIRROR_SCENE, "TempleMirrorEmitterW", _p(122.0, 67.5), 0.0, 1.15)
	m_emit_w.set("is_emitter", true)
	m_emit_w.set("beam_angle_deg", 180.0) # Bắn về Bắc (-Z)

	var m_relay_nw := _place_scene(r13, SOLAR_MIRROR_SCENE, "TempleMirrorRelayNW", _p(122.0, 50.0), 0.0, 1.15)
	m_relay_nw.set("is_emitter", false)
	m_relay_nw.set("beam_angle_deg", 90.0) # Phản chiếu sang Đông (+X)

	var m_emit_e := _place_scene(r13, SOLAR_MIRROR_SCENE, "TempleMirrorEmitterE", _p(144.0, 50.0), 0.0, 1.15)
	m_emit_e.set("is_emitter", true)
	m_emit_e.set("beam_angle_deg", 0.0)   # Bắn về Nam (+Z)

	var obelisk_solar := _place_scene(r13, LIGHT_OBELISK_SCENE, "SolarObelisk_LookoutGate", _p(138.0, 50.0), 0.0, 1.15)
	obelisk_solar.set("require_night", false)
	obelisk_solar.set("latch_when_lit", true)

	var obelisk_lunar := _place_scene(r13, LIGHT_OBELISK_SCENE, "LunarObelisk_SouthGate", _p(144.0, 67.5), 0.0, 1.15)
	obelisk_lunar.set("require_night", true)
	obelisk_lunar.set("latch_when_lit", true)

	# Cổng Bắc lên Đỉnh Vọng Cảnh (mở bằng Tia Mặt Trời Ban Ngày) & Cổng Tây Nam nối xuống bậc thang Cao Nguyên (mở bằng Tia Ánh Trăng Ban Đêm)
	_make_sandstone_gate(r13, "LookoutAscentGate", _p(144.5, 45.5), 10.0, [obelisk_solar])
	_make_sandstone_gate(r13, "TempleSouthDescentGate", _p(123.2, 66.0), 8.2, [obelisk_lunar], PI * 0.5)
	_mark_combat_arena(arenas, "Arena13_MountainTemplePlaza", _p(133.0, 66.0), Vector2(38, 30))

	# -----------------------------------------------------------------
	# KHU 14: [ĐÃ SỬA] ĐỈNH VỌNG CẢNH (Góc Đông Bắc cao nhất, h=15 -> 28 = 30m -> 56m!)
	# -----------------------------------------------------------------
	var r14 := _group(regions, "R14_DinhVongCanh")
	# Các Mạch Phun Cát Nhiệt cao giúp leo qua 3 tầng vách núi (h15 -> h19 -> h23 -> h28)
	for pk_gey in [
		[154.0, 36.5, 16.5, 10.5],
		[158.0, 28.5, 16.5, 10.5],
		[162.0, 19.5, 18.0, 12.5],
	]:
		var g := _place_scene(r14, SAND_GEYSER_SCENE, "LookoutPeakGeyser", _p(pk_gey[0], pk_gey[1]), 0.0, 1.2)
		g.set("always_on", true)
		g.set("updraft_speed", pk_gey[2])
		g.set("lift_height", pk_gey[3])

	# Điểm Đỏ trên Đỉnh Vọng Cảnh (h=28, cao 56m!): Đài Thiên Văn Cổ Đại + Hạt Mầm Đỉnh Núi
	_place_scene(r14, PURPLE_GATE_SCENE, "LookoutSummitShrine", _p(164.0, 11.0), 0.0, 1.3)
	_place_scene(r14, PYRAMID_CHEST_SCENE, "LookoutSummitChest", _p(164.0, 9.2), 0.0, 1.3)
	_mark_combat_arena(arenas, "Arena14_LookoutSummit", _p(164.0, 13.0), Vector2(28, 28))

	# -----------------------------------------------------------------
	# KHU 15: CAO NGUYÊN TÀN TÍCH (Đông Nam Hồ Ốc Đảo, h=6..7 = 12-14m)
	# -----------------------------------------------------------------
	var r15 := _group(regions, "R15_CaoNguyenTanTich")
	# Bãi cột đá cổ đổ nát đúng như cụm cột vuông phía dưới Núi Đền trên hình 3D
	for rp in [
		[114.0, 82.0], [120.0, 82.0], [126.0, 82.0], [132.0, 82.0], [136.0, 82.0],
		[114.0, 90.0], [122.0, 90.0], [130.0, 90.0], [136.0, 90.0],
		[116.0, 97.0], [124.0, 97.0], [132.0, 97.0],
	]:
		_place_scene(r15, RUIN_PILLAR_SCENE, "PlateauRuinPillar", _p(rp[0], rp[1]), 0.0, 1.25)

	# Puzzle Khu 15: 3 Trụ Xoay Phù Điêu (`HieroglyphDial`) mở Đại Môn dẫn vào Kim Tự Tháp
	var dial1 := _place_scene(r15, HIEROGLYPH_DIAL_SCENE, "RuinsDial_1", _p(120.0, 86.0), 0.0, 1.15)
	var dial2 := _place_scene(r15, HIEROGLYPH_DIAL_SCENE, "RuinsDial_2", _p(125.0, 86.0), 0.0, 1.15)
	var dial3 := _place_scene(r15, HIEROGLYPH_DIAL_SCENE, "RuinsDial_3", _p(130.0, 86.0), 0.0, 1.15)
	dial1.set("target_face", 0)
	dial2.set("target_face", 0)
	dial3.set("target_face", 0)
	_make_sandstone_gate(r15, "PyramidApproachGrandGate", _p(146.5, 72.5), 10.2, [dial1, dial2, dial3], PI * 0.5)

	# Đội thám hiểm bỏ hoang giữa tàn tích: xe chở đồ, thùng hàng và chum gốm cổ
	_place_scene(r15, CART_SUPPLIES_SCENE, "RuinsExpeditionCart", _p(118.0, 93.5), 0.6, 1.05)
	_place_scene(r15, BARREL_STACK_SCENE, "RuinsBarrelStack", _p(120.5, 94.0), -0.2, 1.05)
	_place_scene(r15, POTTERY_GROUP_SCENE, "RuinsPottery", _p(116.5, 93.0), 0.0, 1.0)

	_mark_combat_arena(arenas, "Arena15_RuinsPlateau", _p(125.0, 90.0), Vector2(42, 34))


# =====================================================================
# 8. KHU 16 & 17: ĐẠI KIM TỰ THÁP KHỔNG LỒ (64m × 56m, cao 24m, Đỉnh y=38m)
#    + ĐẤU TRƯỜNG BOSS ĐỈNH THÁP + CÁP TRƯỢT CỔ ĐẠI 96m + CỔNG SANG MAP MỚI
# =====================================================================

func _build_colossal_pyramid_and_zipline() -> void:
	# Tâm Đại Kim Tự Tháp tại ô (cx = 166.0, cz = 68.0) trên thềm đá cao h = 6 (base_y = 13.0 m).
	# Kích thước chân đế: rộng 64 m (x: -32..+32), sâu 56 m (z: -28..+28), cao 24 m lên tới Đỉnh (y = 37.0 m)!
	var pyr := _group(_root, "R16_ColossalPyramid")
	var base_y := _y(6)
	var center := Vector3(166.0 * CELL, base_y, 68.0 * CELL)
	pyr.position = center

	var m_sandstone := _mat("pyr_stone", Color(0.92, 0.76, 0.36))
	var m_sandstone_dark := _mat("pyr_stone_dark", Color(0.74, 0.56, 0.26))
	var m_floor := _mat("pyr_floor", Color(0.58, 0.44, 0.25))
	var m_carpet := _mat("pyr_carpet", Color(0.82, 0.60, 0.26))
	var m_gold := _mat("pyr_gold", Color(0.98, 0.82, 0.24))
	var m_cyan := _mat("pyr_cyan", Color(0.24, 0.88, 0.84), true)

	# 1. Kiến trúc cố định tầng hầm mộ & 5 Đại Sảnh Nội Thất (64 × 56 m)
	var struct := StaticBody3D.new()
	struct.name = "PermanentStructure"
	_add(pyr, struct)

	_add(struct, _mesh_node("ColossalFloorSlab", _box(Vector3(64.0, 0.20, 56.0)), m_floor, Vector3(0, 0.10, 0)))
	_add(struct, _mesh_node("GrandAvenueRunner", _box(Vector3(6.8, 0.24, 52.0)), m_carpet, Vector3(0, 0.12, 1.0)))
	_add(struct, _mesh_node("CrossHallRunner", _box(Vector3(56.0, 0.24, 5.6)), m_carpet, Vector3(0, 0.12, 6.0)))

	# Tường bao Bắc, Tây, Đông & Tường thấp phía Nam (chừa Đại Môn rộng 8.4 m ở mặt Nam +Z)
	_add_wall_segment(struct, "NorthOuterWall", Vector3(0, 3.2, -27.4), Vector3(64.0, 6.4, 1.2), m_sandstone_dark)
	_add_wall_segment(struct, "WestOuterWall", Vector3(-31.4, 3.2, 0.0), Vector3(1.2, 6.4, 56.0), m_sandstone)
	_add_wall_segment(struct, "EastOuterWall", Vector3(31.4, 3.2, 0.0), Vector3(1.2, 6.4, 56.0), m_sandstone)
	_add_wall_segment(struct, "SouthLowWallW", Vector3(-18.1, 0.65, 27.4), Vector3(27.8, 1.3, 1.2), m_sandstone, Vector3(27.8, 6.0, 1.2), Vector3(-18.1, 3.0, 27.4))
	_add_wall_segment(struct, "SouthLowWallE", Vector3(18.1, 0.65, 27.4), Vector3(27.8, 1.3, 1.2), m_sandstone, Vector3(27.8, 6.0, 1.2), Vector3(18.1, 3.0, 27.4))

	# Tường ngăn chia lòng Đại Kim Tự Tháp thành 5 Đại Sảnh (Tiền Sảnh, Sảnh Gương Tây, Sảnh Phù Điêu Đông, Đại Điện Bắc & Sảnh Thang Máy Trung Tâm)
	_add_wall_segment(struct, "WestHallPartitionS", Vector3(-12.5, 2.0, 18.0), Vector3(1.0, 4.0, 16.0), m_sandstone_dark)
	_add_wall_segment(struct, "WestHallPartitionN", Vector3(-12.5, 2.0, -14.0), Vector3(1.0, 4.0, 24.0), m_sandstone_dark)
	_add_wall_segment(struct, "EastHallPartitionS", Vector3(12.5, 2.0, 18.0), Vector3(1.0, 4.0, 16.0), m_sandstone_dark)
	_add_wall_segment(struct, "EastHallPartitionN", Vector3(12.5, 2.0, -14.0), Vector3(1.0, 4.0, 24.0), m_sandstone_dark)

	# 2. Vỏ Kim Tự Tháp 10 Tầng Bậc Thang Khổng Lồ (`RoofShell` - tự động Cutaway khi Foxy ở tầng trệt!)
	var roof := _group(pyr, "RoofShell")
	for tier_i in 9:
		var t_ratio := float(tier_i) / 9.0
		var w_tier := lerpf(63.0, 38.0, t_ratio)
		var d_tier := lerpf(55.0, 34.0, t_ratio)
		var y_tier := 6.8 + float(tier_i) * 1.9
		var col_mat := m_sandstone if tier_i % 2 == 0 else m_sandstone_dark
		var mi := _mesh_node("PyramidColossalTier_%d" % (tier_i + 1), _box(Vector3(w_tier, 1.9, d_tier)), col_mat, Vector3(0, y_tier, 0))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_add(roof, mi)

	# 3. ĐẤU TRƯỜNG BOSS CUỐI TRÊN ĐỈNH KIM TỰ THÁP (cố định ở y_local = 23.5 m -> y_global = 38.5 m, rộng 36 × 32 m!)
	var summit := StaticBody3D.new()
	summit.name = "SummitBossArena"
	summit.position = Vector3(0, 23.5, 0)
	_add(pyr, summit)

	# Sàn Đấu Trường Đỉnh Tháp (chừa giếng thang máy 7×7 m ở tâm hoặc để thang máy lấp kín khi lên tới đỉnh)
	_add_wall_segment(summit, "SummitNorthDeck", Vector3(0, 0, -10.5), Vector3(36.0, 0.8, 11.0), m_gold)
	_add_wall_segment(summit, "SummitSouthDeck", Vector3(0, 0, 10.5), Vector3(36.0, 0.8, 11.0), m_gold)
	_add_wall_segment(summit, "SummitWestDeck", Vector3(-11.5, 0, 0), Vector3(13.0, 0.8, 10.0), m_gold)
	_add_wall_segment(summit, "SummitEastDeck", Vector3(11.5, 0, 0), Vector3(13.0, 0.8, 10.0), m_gold)
	_add(summit, _mesh_node("SummitCyanTrim", _box(Vector3(36.6, 0.25, 32.6)), m_cyan, Vector3(0, 0.25, 0)))

	# 4 Tượng Thần Anubis & 4 Đài Lửa Hoàng Gia ở 4 góc Đấu Trường Boss Đỉnh Kim Tự Tháp
	var summit_props := _group(summit, "SummitProps")
	for sc in [
		Vector3(-15.5, 0.4, -13.5), Vector3(15.5, 0.4, -13.5),
		Vector3(-15.5, 0.4, 13.5), Vector3(15.5, 0.4, 13.5),
	]:
		_place_scene(summit_props, PYRAMID_STATUE_SCENE, "SummitCornerGuardian", sc, 0.0, 1.45)
		_place_scene(summit_props, PYRAMID_TORCH_SCENE, "SummitCornerBrazier", sc * 0.82, 0.0, 1.35)

	var boss_marker := Marker3D.new()
	boss_marker.name = "FinalBossSpawnPoint"
	boss_marker.position = Vector3(0, 1.0, -8.5)
	_add(summit, boss_marker)

	# 4. Cơ quan Giải đố Cuối Cùng trong lòng Đại Kim Tự Tháp & THANG MÁY HOÀNG GIA (`RoyalAscensionLift`)
	var in_props := _group(pyr, "InteriorProps")
	_place_scene(in_props, PYRAMID_SARCOPHAGUS_SCENE, "RoyalPharaohSarcophagus", Vector3(0, 0.2, -21.0), PI * 0.5, 1.5)
	for gpos in [Vector3(-7.5, 0, 30.0), Vector3(7.5, 0, 30.0), Vector3(-6.5, 0.2, -21.0), Vector3(6.5, 0.2, -21.0)]:
		_place_scene(in_props, PYRAMID_STATUE_SCENE, "PyramidGuardianStatue", gpos, 0.0, 1.4)

	# Bẫy chông sàn dọc Đại Tiền Sảnh
	for tz in [20.0, 15.0, 10.0]:
		for tx in [-2.2, 2.2]:
			var tr := _place_scene(in_props, PYRAMID_TRAP_SCENE, "GrandHallSpikeTrap", Vector3(tx, 0.2, tz), 0.0, 1.2)
			tr.set("phase_offset", (tx + tz) * 0.15)

	# Giải đố Cánh Tây (Gương Mặt Trời dẫn vào Obelisk Tây) & Cánh Đông (2 Trụ Phù Điêu Anubis)
	var pyr_mirror := _place_scene(in_props, SOLAR_MIRROR_SCENE, "PyramidWestMirror", Vector3(-22.0, 0.2, 6.0), 0.0, 1.2)
	pyr_mirror.set("is_emitter", true)
	pyr_mirror.set("beam_angle_deg", 180.0)
	var pyr_obelisk := _place_scene(in_props, LIGHT_OBELISK_SCENE, "PyramidWestObelisk", Vector3(-22.0, 0.2, -12.0), 0.0, 1.2)
	pyr_obelisk.set("any_time", true)
	pyr_obelisk.set("latch_when_lit", true)

	var pyr_dial1 := _place_scene(in_props, HIEROGLYPH_DIAL_SCENE, "PyramidEastDial1", Vector3(20.0, 0.2, 2.0), 0.0, 1.2)
	var pyr_dial2 := _place_scene(in_props, HIEROGLYPH_DIAL_SCENE, "PyramidEastDial2", Vector3(20.0, 0.2, -8.0), 0.0, 1.2)
	pyr_dial1.set("current_face", 0)
	pyr_dial1.set("target_face", 0)
	pyr_dial2.set("current_face", 0)
	pyr_dial2.set("target_face", 0)

	# Công tắc Trung Tâm Đại Điện kích hoạt Thang Máy Hoàng Gia đưa Foxy lên Đấu Trường Boss Đỉnh Tháp!
	var center_sw := _make_pressure_switch(in_props, "RoyalAscensionSwitch", Vector3(0, 0.2, -5.5))
	var royal_lift := AnimatableBody3D.new()
	royal_lift.name = "RoyalAscensionLift"
	royal_lift.set_script(load(S_LIFT))
	royal_lift.position = Vector3(0, 0.2, 0.0)
	royal_lift.set("rise_height", 23.3)
	royal_lift.set("speed", 6.5)
	royal_lift.set("requires_rider", true)
	royal_lift.set("top_size", Vector2(7.5, 7.5))
	_add(in_props, royal_lift)
	_add(royal_lift, _mesh_node("LiftPlatformSlab", _box(Vector3(7.6, 0.5, 7.6)), m_gold, Vector3.ZERO))
	var lcs := CollisionShape3D.new()
	lcs.name = "CollisionShape3D"
	lcs.shape = _box_shape(Vector3(7.6, 0.5, 7.6))
	_add(royal_lift, lcs)
	royal_lift.set("source", royal_lift.get_path_to(center_sw))

	# Vùng Cutaway chỉ bao quanh tầng trệt (cao 8m), khi Foxy đi thang máy lên đỉnh (y_local = 23.5m) vỏ tháp tự hiện lại!
	var zone := _area("PyramidInteriorZone", S_PYRAMID_ZONE, Vector3(60.0, 8.0, 52.0))
	zone.position = Vector3(0.0, 4.0, 0.0)
	zone.set("indoor_cam_pos", Vector3(0.0, 26.0, 26.0))
	zone.set("indoor_cam_fov", 28.0)
	_add(pyr, zone)
	zone.set("roof_shell_path", zone.get_path_to(roof))
	zone.set("interior_lights_path", zone.get_path_to(in_props))

	# 5. KHU 17: [MỚI] CÁP TRƯỢT CỔ ĐẠI (Dài 96m từ Đỉnh Kim Tự Tháp y=38.5m xuống Quảng trường Cổng Tím y=7m)
	var r17 := _group(_root, "R17_CapTruotCoDai")
	var zip_start := center + Vector3(0.0, 23.9, 15.0)
	var zip_end := _p(166.0, 114.0)
	var zipline := _place_scene(r17, ANCIENT_ZIPLINE_SCENE, "PyramidSummitZipline", zip_start, 0.0, 1.2)
	zipline.set("end_offset", (zip_end - zip_start) / 1.2)
	zipline.set("slide_speed", 22.0)

	# Cổng Cổ Đại Màu Tím ở cuối Cáp Trượt (Đông Nam) – Nơi đi ra ngoài sang Map khác!
	_place_scene(r17, PURPLE_GATE_SCENE, "NextMapExitPurpleGate", _p(166.0, 118.0), 0.0, 1.45)


# =====================================================================
# 9. Nhãn Ghi Chú 17 Khu Vực trong Godot Editor (`EditorNotes`)
# =====================================================================

func _build_editor_notes() -> void:
	var notes := _group(_root, "EditorNotes")
	var labels := [
		["01. AO LÀNG (h=0..1 | 0-2m)", Vector3(20, 4, 108)],
		["02. THUNG LŨNG LÀNG (Đáy 2-6m | Vách 18m)", Vector3(30, 9, 68)],
		["03. [ĐÃ SỬA] CỒN CÁT (10m -> 24m)", Vector3(30, 20, 38)],
		["04. [MỚI] THÁP CANH CỔ (Nền 30m | Đỉnh 40m)", Vector3(31, 43, 12)],
		["05. SƯỜN NÚI NAM (10-12m)", Vector3(55, 16, 108)],
		["06. [ĐÃ SỬA] SÔNG NAM (0-4m)", Vector3(86, 6, 106)],
		["07. [ĐÃ SỬA] HỒ ỐC ĐẢO (Trụ Ngày/Đêm #1)", Vector3(86, 8, 66)],
		["08. [MỚI] CẦU TREO & ĐÁ NHẢY", Vector3(86, 8, 44)],
		["09. SÔNG BẮC - ĐẠI THÁC 5 TẦNG (6m -> 34m)", Vector3(86, 28, 25)],
		["10. SƯỜN NÚI BẮC (38m)", Vector3(88, 42, 9)],
		["11. HỒ NÚI (34m)", Vector3(122, 38, 22)],
		["12. [MỚI] THÁC NƯỚC ĐỀN (Cổng Tím)", Vector3(116, 36, 36)],
		["13. NÚI ĐỀN (26m | Trụ Ngày/Đêm #2 & Gương)", Vector3(133, 36, 58)],
		["14. [ĐÃ SỬA] ĐỈNH VỌNG CẢNH (Đỉnh Cao 56m!)", Vector3(164, 62, 12)],
		["15. CAO NGUYÊN TÀN TÍCH (12-14m)", Vector3(125, 19, 90)],
		["16. [ĐÃ SỬA] ĐỈNH KIM TỰ THÁP (Đấu Trường Boss 38.5m)", Vector3(166, 45, 68)],
		["17. [MỚI] CÁP TRƯỢT CỔ ĐẠI & CỔNG SANG MAP MỚI", Vector3(166, 14, 116)],
	]
	for lb in labels:
		var l3d := Label3D.new()
		l3d.name = lb[0].substr(0, 2) + "_Label"
		l3d.text = lb[0]
		l3d.position = lb[1] * Vector3(CELL, 1.0, CELL)
		l3d.pixel_size = 0.045
		l3d.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l3d.modulate = Color(1.0, 0.92, 0.45)
		l3d.outline_size = 16
		_add(notes, l3d)


# =====================================================================
# 10. Thành phần Gameplay Toàn Cục (SpawnPoint, Checkpoints, Hints, LevelGoal)
# =====================================================================

func _build_global_gameplay() -> Node3D:
	var gp := _group(_root, "Gameplay")

	# Điểm xuất phát bên bờ Bắc Ao Làng (Khu 1)
	var spawn := Marker3D.new()
	spawn.name = "SpawnPoint"
	spawn.position = _p(25.0, 94.0, 0.5)
	_add(gp, spawn)

	# Hệ thống 7 Checkpoint phân bố dọc hành trình 30 phút
	_make_checkpoint(gp, "CP1_ThungLungLang", _p(38.0, 68.0, 2.0))
	_make_checkpoint(gp, "CP2_ThapCanhCo", _p(26.0, 16.5, 2.0))
	_make_checkpoint(gp, "CP3_HoOcDaoHub", _p(68.0, 68.0, 2.0))
	_make_checkpoint(gp, "CP4_SuonNuiBac", _p(82.0, 11.0, 2.0))
	_make_checkpoint(gp, "CP5_NuiDen", _p(128.0, 68.0, 2.0))
	_make_checkpoint(gp, "CP6_DaiKimTuThap", _p(154.0, 72.0, 2.0))
	_make_checkpoint(gp, "CP7_DinhKimTuThapBoss", Vector3(166.0 * CELL, _y(6) + 25.5, 80.0 * CELL))

	# Bia đá hướng dẫn tại các khu vực trọng tâm
	_hint(gp, 23.0, 96.0, "Ao Làng & Thung Lũng Làng · Đi ra Cầu Tàu Gỗ nhảy qua Lá Sen tới Đảo Nhỏ lấy rương báu, hoặc theo đường đá cổ lên Quảng Trường Thung Lũng Làng và Sườn Núi Nam.")
	_hint(gp, 30.0, 56.5, "Cổng Bắc Thượng Làng · Đẩy Khối Đá Đối Trọng vào Bệ Cảm Ứng phía Đông và bắn/quất đuôi rung Trụ Phong Linh bên trái cổng để mở đường 1 chiều lên Cồn Cát & Tháp Canh Cổ!")
	_hint(gp, 29.5, 46.5, "Đường Vòng 1 Chiều Cồn Cát · Dùng Mạch Phun Cát dọc Hẻm Tây để bay vượt qua các gờ đá 1 chiều lên Tháp Canh Cổ, sau đó đi theo các bậc nhảy 1 chiều bên Sườn Đông để xuống Cầu Treo & Hồ Ốc Đảo!")
	_hint(gp, 84.0, 67.5, "Trụ Nhật Nguyệt Hồ Ốc Đảo · Quất đuôi (J) hoặc bấm (E) vào trụ để chuyển Ngày/Đêm, làm nổi chuỗi Đá Nhảy Ngọc Lam vượt qua Cầu Treo phía Bắc!")
	_hint(gp, 131.0, 68.5, "Đại Trận Gương Núi Đền · Quất đuôi (J) xoay các Gương Đồng phản chiếu tia sáng vào Cột Obelisk. Dùng Trụ Nhật Nguyệt để đổi giữa Tia Mặt Trời và Tia Ánh Trăng!")
	_hint(gp, 162.0, 96.0, "Đại Kim Tự Tháp · Vượt qua các đại sảnh cơ quan bên trong để kích hoạt Thang Máy Hoàng Gia ở tâm tháp bay lên Đấu Trường Boss Đỉnh Tháp, rồi trượt Cáp Trượt Cổ Đại ra cổng sang Map tiếp theo!")

	# Hạt mầm sưu tầm tại các đỉnh cao & bí mật
	for sd in [
		["Seed_AoLangIsland", _p(21.5, 110.0)],
		["Seed_Watchtower", _p(31.0, 8.5)],
		["Seed_OasisIsland", _p(86.0, 64.0)],
		["Seed_MountainLake", _p(122.0, 15.0)],
		["Seed_LookoutSummit", _p(164.0, 10.5)],
		["Seed_PyramidSummit", Vector3(166.0 * CELL, _y(6) + 24.5, 68.0 * CELL)],
	]:
		_add(gp, load(S_SEED).make(sd[0], sd[1]))

	# ĐÍCH MÀN CHƠI (`LevelGoal`) đặt tại Cổng Cổ Đại Tím cuối đường Cáp Trượt Cổ Đại (Khu 17) để sang Map mới!
	var goal := _area("NextMapPortalGoal", S_GOAL, Vector3(5.5, 5.5, 5.5))
	goal.position = _p(166.0, 118.0, 2.5)
	_add(gp, goal)
	var core_mesh := SphereMesh.new()
	core_mesh.radius = 1.1
	core_mesh.height = 2.2
	_add(goal, _mesh_node("PortalCore", core_mesh, _mat("portal_core", Color(0.75, 0.32, 1.0), true), Vector3(0, 0.2, 0)))

	var kill := _area("KillZone", S_KILL, Vector3((W + MARGIN * 2) * CELL + 80, 2.0, (D + MARGIN * 2) * CELL + 80))
	kill.position = Vector3(W * 0.5 * CELL, _y(BASE_LEVEL) + 0.5, D * 0.5 * CELL)
	_add(gp, kill)

	return gp


# =====================================================================
# Hàm tạo nhanh các Cơ quan Giải đố & Thành phần Phụ trợ
# =====================================================================

func _make_pressure_switch(parent: Node, n: String, pos: Vector3) -> Area3D:
	var sw := _area(n, S_SWITCH, Vector3(2.2, 0.8, 2.2))
	sw.position = pos
	_add(parent, sw)
	var plate := _mesh_node("Plate", _box(Vector3(1.8, 0.22, 1.8)), _mat("sw_" + n, Color(0.75, 0.58, 0.32)), Vector3(0, 0.11, 0))
	_add(sw, plate)
	sw.set("plate", plate)
	return sw


func _make_push_boulder(parent: Node, n: String, pos: Vector3) -> AnimatableBody3D:
	var b: AnimatableBody3D = load(S_PUSH_BOULDER).make(n, pos)
	_add(parent, b)
	return b


func _make_sandstone_gate(parent: Node, n: String, pos: Vector3, width: float, src_nodes: Array, yaw := 0.0) -> Node3D:
	var gate := Node3D.new()
	gate.name = n
	gate.set_script(load(S_GATE))
	gate.position = pos
	gate.rotation.y = yaw
	gate.set("stay_open", true)
	gate.set("open_depth", 4.2)
	_add(parent, gate)

	var bars := Node3D.new()
	bars.name = "Bars"
	_add(gate, bars)
	_add(bars, _mesh_node("GateSlab", _box(Vector3(width, 3.8, 0.75)), _mat("gate_stone", Color(0.72, 0.52, 0.26)), Vector3(0, 1.9, 0)))

	var body := StaticBody3D.new()
	body.name = "Body"
	_add(gate, body)
	var cs := CollisionShape3D.new()
	cs.name = "CollisionShape3D"
	cs.shape = _box_shape(Vector3(width, 3.8, 0.75))
	cs.position = Vector3(0, 1.9, 0)
	_add(body, cs)

	var paths: Array[NodePath] = []
	for sn: Node in src_nodes:
		paths.append(gate.get_path_to(sn))
	gate.set("sources", paths)
	return gate


func _make_water_wheel(parent: Node, n: String, pos: Vector3) -> StaticBody3D:
	var ww := StaticBody3D.new()
	ww.name = n
	ww.set_script(load(S_WHEEL))
	ww.position = pos
	_add(parent, ww)
	var wheel_vis := _mesh_node("Wheel", _box(Vector3(0.6, 2.6, 2.6)), _mat("ww_wood", Color(0.48, 0.30, 0.15)), Vector3(0, 1.5, 0))
	_add(ww, wheel_vis)
	ww.set("wheel", wheel_vis)
	var cs := CollisionShape3D.new()
	cs.name = "CollisionShape3D"
	cs.shape = _box_shape(Vector3(1.2, 2.8, 2.8))
	cs.position = Vector3(0, 1.4, 0)
	_add(ww, cs)
	return ww


func _make_crumble_bridge(parent: Node, n: String, pos: Vector3) -> StaticBody3D:
	var cb: StaticBody3D = load(S_CRUMBLE).make(n, pos, Vector3(2.4, 0.3, 2.4))
	_add(parent, cb)
	return cb


func _mark_combat_arena(parent: Node, n: String, pos: Vector3, arena_size: Vector2) -> void:
	var m := Marker3D.new()
	m.name = n
	m.position = pos
	m.set_meta("arena_size", arena_size)
	_add(parent, m)


func _place_modular_house(parent: Node, n: String, pos: Vector3, yaw: float,
		len_c: int, dep_c: int, h_c: int, style_idx: int) -> Node3D:
	var ps: PackedScene = load(MODULAR_HOUSE_SCENE)
	var inst: Node3D = ps.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	inst.name = n
	inst.position = pos
	inst.rotation.y = yaw
	inst.set("length_cells", len_c)
	inst.set("depth_cells", dep_c)
	inst.set("height_cells", h_c)
	inst.set("house_style", style_idx)
	inst.call("rebuild_blocks")
	_add(parent, inst)
	return inst


func _add_wall_segment(parent: StaticBody3D, n: String, mesh_pos: Vector3, mesh_size: Vector3, mat: Material,
		col_size := Vector3.ZERO, col_pos := Vector3.ZERO) -> void:
	_add(parent, _mesh_node(n, _box(mesh_size), mat, mesh_pos))
	var cs := CollisionShape3D.new()
	cs.name = n + "_Col"
	cs.shape = _box_shape(mesh_size if col_size == Vector3.ZERO else col_size)
	cs.position = mesh_pos if col_pos == Vector3.ZERO else col_pos
	_add(parent, cs)


func _place_scene(parent: Node, scene_path: String, prefix: String, pos: Vector3, yaw: float, sc: float) -> Node3D:
	var ps: PackedScene = load(scene_path)
	var inst: Node3D = ps.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	inst.name = "%s_%d" % [prefix, parent.get_child_count() + 1]
	inst.position = pos
	inst.rotation.y = yaw
	inst.scale = Vector3(sc, sc, sc)
	_add(parent, inst)
	return inst


func _make_checkpoint(parent: Node, n: String, pos: Vector3) -> void:
	var cp := _area(n, S_CHECKPOINT, Vector3(3.5, 4.5, 3.5))
	cp.position = pos
	_add(parent, cp)
	var stone_mesh := CylinderMesh.new()
	stone_mesh.top_radius = 0.35
	stone_mesh.bottom_radius = 0.50
	stone_mesh.height = 1.4
	var stone_mat := StandardMaterial3D.new()
	stone_mat.albedo_color = Color(0.82, 0.64, 0.36)
	stone_mesh.material = stone_mat
	var stone := _mesh_node("Stone", stone_mesh, null, Vector3(0, -1.3, 0))
	_add(cp, stone)
	cp.set("stone", stone)


func _hint(parent: Node, cx: float, cz: float, text: String) -> void:
	var h := _area("Hint_%d_%d" % [int(cx), int(cz)], S_HINT, Vector3(4.5, 4.5, 4.5))
	h.position = _p(cx, cz, 2.0)
	h.set("text", text)
	_add(parent, h)
	var sm := CylinderMesh.new()
	sm.top_radius = 0.28
	sm.bottom_radius = 0.48
	sm.height = 1.3
	_add(h, _mesh_node("Stone", sm, _mat("hintstone", Color(0.96, 0.80, 0.38), true), Vector3(0, -1.35, 0)))


func _group(parent: Node, n: String) -> Node3D:
	var g := Node3D.new()
	g.name = n
	_add(parent, g)
	return g


func _area(n: String, script_path: String, size: Vector3) -> Area3D:
	var a := Area3D.new()
	a.name = n
	a.set_script(load(script_path))
	var cs := CollisionShape3D.new()
	cs.name = "CollisionShape3D"
	cs.shape = _box_shape(size)
	a.add_child(cs)
	return a


func _mesh_node(n: String, mesh: Mesh, mat: Material, pos: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = n
	mi.mesh = mesh
	mi.position = pos
	mi.rotation = rot
	if mat:
		mi.set_surface_override_material(0, mat)
	return mi


func _mat(key: String, color: Color, glow := false) -> StandardMaterial3D:
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	if glow:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = 0.65
	_mats[key] = m
	return m


func _box(size: Vector3) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = size
	return m


func _box_shape(size: Vector3) -> BoxShape3D:
	var s := BoxShape3D.new()
	s.size = size
	return s


func _pick(names: Array, weights: Array) -> String:
	var total := 0
	for w in weights:
		total += w
	var r := _rng.randi_range(1, total)
	for i in names.size():
		r -= weights[i]
		if r <= 0:
			return names[i]
	return names[0]


func _add(parent: Node, node: Node) -> void:
	if node.get_parent() == null:
		parent.add_child(node)
	_own(node)


func _own(node: Node) -> void:
	if node != _root:
		node.owner = _root
	if node.scene_file_path != "" and node != _root:
		return
	for c in node.get_children():
		_own(c)


func _UnusedRef(_a: Variant, _b: Variant) -> void:
	pass
