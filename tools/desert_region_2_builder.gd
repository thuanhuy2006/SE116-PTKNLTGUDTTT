class_name DesertRegion2Builder
extends RefCounted

## Dựng màn chơi Desert 2: `res://levels/desert/desert_region_2.tscn`
## Tuân theo đúng bố cục Isometric đã duyệt:
## - Kích thước: 140 × 80 ô GridMap (CELL = 2.0m => 280m × 160m)
## - Tây Nam (SW): Bãi Spawn ("đường đi") + Foxy3D + đường nối tới Ngã Tư Trung Tâm
## - Ngã Tư 4 nhánh: Tây Nam (Spawn), Tây Bắc (Cổng Khóa -> Khu Vực Khóa),
##   Đông Bắc (Cao Nguyên Quiz 1 & Kim Tự Tháp), Đông Nam (Ốc Đảo & Cao Nguyên Quiz 2)
## - Tây Bắc (NW): Khu Vực Khóa 2 tầng bậc (cam & đỏ) bị chắn bởi Cổng Đá Xám ("cổng khóa")
## - Đông Nam (SE): Hồ Ốc Đảo ("ốc đảo") nước ngọc lam, cọ & Trụ Nhật Nguyệt
## - Đông Bắc (NE): Cao nguyên giật cấp chữ chi có 2 hố Quiz chìm thật ("quiz 1", "quiz 2")
##   và Đại Kim Tự Tháp 3 tầng có trụ góc, cầu thang bậc & Đỉnh Đỏ chứa LevelGoal.

const OUTPUT := "res://levels/desert/desert_region_2.tscn"
const DESERT_LIB := "res://assets/meshlib/desert_library.meshlib"
const PLAYER_SCENE := "res://entities/player_3d/foxy_3d.tscn"
const SEA_SCENE := "res://entities/objects/sea_water.tscn"

const PALM_SCENE := "res://entities/objects/desert/palm_tree_3d.tscn"
const AGAVE_SCENE := "res://entities/objects/desert/agave_plant.tscn"
const GRASS_SCENE := "res://entities/objects/desert/desert_grass.tscn"
const RUIN_PILLAR_SCENE := "res://entities/objects/desert/ruin_pillar.tscn"
const BOULDER_SCENE := "res://entities/objects/desert/sandstone_boulder.tscn"
const PILLAR_ROCK_SCENE := "res://entities/objects/desert/sandstone_pillar.tscn"
const RUINED_CRATES_SCENE := "res://entities/objects/desert/desert_ruined_crates.tscn"
const POTTERY_GROUP_SCENE := "res://entities/objects/desert/desert_pottery_group.tscn"
const BROKEN_PIER_SCENE := "res://entities/objects/desert/broken_wooden_pier.tscn"
const WATCHTOWER_SCENE := "res://entities/objects/desert/ancient_watchtower.tscn"
const PURPLE_GATE_SCENE := "res://entities/objects/desert/purple_ancient_gate.tscn"
const SUN_MOON_TOTEM_SCENE := "res://entities/objects/desert/sun_moon_totem.tscn"
const SOLAR_MIRROR_SCENE := "res://entities/objects/desert/solar_mirror.tscn"
const LIGHT_OBELISK_SCENE := "res://entities/objects/desert/light_obelisk.tscn"
const HIEROGLYPH_DIAL_SCENE := "res://entities/objects/desert/hieroglyph_dial.tscn"
const PYRAMID_TORCH_SCENE := "res://entities/objects/desert/pyramid_torch.tscn"
const PYRAMID_CHEST_SCENE := "res://entities/objects/desert/pyramid_chest.tscn"
const PYRAMID_STATUE_SCENE := "res://entities/objects/desert/pyramid_statue.tscn"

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
const S_PUSH_BOULDER := "res://components/hazards/push_boulder.gd"

const ASSET_BUILDER := preload("res://tools/desert_asset_builder.gd")

const CELL := 2.0
const W := 140
const D := 80
const BASE_LEVEL := -2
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
var _stairs := []      # Array of [x, z, low_h, item, rot]
var _path_cells := {}  # Vector2i -> true
var _pit_cells := {}   # Vector2i -> true
var _rng := RandomNumberGenerator.new()
var _terrain: GridMap
var _terrain2: GridMap
var _lib: MeshLibrary
var _root: Node3D
var _mats := {}


func build(output := OUTPUT, overwrite := true) -> Error:
	if not overwrite and FileAccess.file_exists(ProjectSettings.globalize_path(output)):
		push_warning("File %s đã tồn tại và overwrite = false." % output)
		return ERR_ALREADY_EXISTS

	var ab_err: Error = ASSET_BUILDER.build_all()
	if ab_err != OK:
		return ab_err

	_rng.seed = 20261113
	_design_elevation_map()

	_root = Node3D.new()
	_root.name = "DesertRegion2"
	_root.set_script(load(S_LEVEL))

	_build_environment()
	_build_terrain()
	_build_border_walls()
	_build_water_bodies()
	_build_nw_locked_zone()
	_build_ruins_obstacles()
	_build_plateau_quizzes_and_pyramid()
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
	var player_ps: PackedScene = load(PLAYER_SCENE)
	var player: Node3D = player_ps.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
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
	print("Đã dựng hoàn chỉnh Desert 2: %s (%d × %d ô = %d × %d m)" % [output, W, D, int(W * CELL), int(D * CELL)])
	return OK


# =====================================================================
# Helper chuyển tọa độ từ Isometric Preview (X: -140..140, Z: -80..80) -> ô GridMap (0..140, 0..80)
# =====================================================================

func _iso_x(ix: float) -> int:
	return clampi(roundi((ix + 140.0) * 0.5), 1, W - 2)


func _iso_z(iz: float) -> int:
	return clampi(roundi((iz + 80.0) * 0.5), 1, D - 2)


# =====================================================================
# 1. Thiết kế Bản đồ Độ cao 140 × 80 ô (h = -2 .. 12)
# =====================================================================

func _design_elevation_map() -> void:
	# Nền viền ngoài đảo là KIND_TREE (vực rìa map)
	for z in range(-MARGIN, D + MARGIN):
		for x in range(-MARGIN, W + MARGIN):
			var c := Vector2i(x, z)
			_kind[c] = KIND_TREE
			_h[c] = BASE_LEVEL

	# 1.1 Mặt đất Sa mạc Tầng 1 (h = 2) theo đường bao đảo hữu cơ trên bản vẽ Isometric
	for z in range(2, D - 2):
		for x in range(2, W - 2):
			if _inside_island(x, z):
				var c := Vector2i(x, z)
				_kind[c] = KIND_GROUND
				_h[c] = 2

	# 1.2 Khu Vực Khóa ở Tây Bắc (h = 4 tầng Cam, h = 6 tầng Đỏ)
	for z in range(2, 46):
		for x in range(2, 56):
			var c := Vector2i(x, z)
			if _kind.get(c, KIND_TREE) != KIND_GROUND:
				continue
			# Đường cong biên giữa Khu vực khóa (Tầng Cam) và sa mạc chính
			var d_cam: float = float(x) + float(z) * 1.15
			if d_cam <= 64.0:
				_h[c] = 4
			if d_cam <= 46.0:
				_h[c] = 6

	# 1.3 Hồ Ốc Đảo ở Đông Nam ("ốc đảo": tâm ~ ISO (58, 52) => ô (99, 66))
	var oasis_cx := 99.0
	var oasis_cz := 66.0
	for z in range(56, 76):
		for x in range(84, 114):
			var c := Vector2i(x, z)
			if _kind.get(c, KIND_TREE) != KIND_GROUND:
				continue
			var dx: float = (float(x) - oasis_cx) / 11.5
			var dz: float = (float(z) - oasis_cz) / 6.8
			if dx * dx + dz * dz <= 1.0:
				_kind[c] = KIND_WATER
				_h[c] = 1

	# 1.4 Cao Nguyên Đông Bắc (h = 6, cao hơn nền chính 4 block = 8m) với mặt tiền giật cấp chữ chi
	for z in range(2, 66):
		for x in range(69, W - 2):
			var c := Vector2i(x, z)
			if _kind.get(c, KIND_TREE) != KIND_GROUND:
				continue
			if _inside_ne_plateau(x, z):
				_h[c] = 6

	# 1.5 Hố Sụt Quiz 1 (cánh Tây Bắc Cao Nguyên, lõm xuống h = 4) & Cầu thang lên xuống
	_fill_rect(76, 6, 90, 15, KIND_GROUND, 4)
	# Lối thang leo từ đáy hố Quiz 1 (h=4) lên mặt cao nguyên phía Nam (h=6)
	_build_stair_flight_south(82, 85, 14, 4, 2)

	# 1.6 Hố Sụt Quiz 2 (cánh Đông Nam Cao Nguyên, lõm xuống h = 4) & Cầu thang phía Tây
	_fill_rect(117, 50, 132, 60, KIND_GROUND, 4)
	_build_stair_flight_west(117, 54, 57, 4, 2)

	# 1.7 Kim Tự Tháp 3 Tầng trên Cao Nguyên (L-shape Tier 1 h=8, Tier 2 h=10, Đỉnh h=12)
	# Tier 1 (h = 8): L-shape phía sau-phải
	_fill_rect(98, 4, 135, 25, KIND_GROUND, 8)
	_fill_rect(113, 25, 135, 42, KIND_GROUND, 8)
	# Tier 2 (h = 10): L-shape thu gọn vào trong
	_fill_rect(103, 4, 135, 21, KIND_GROUND, 10)
	_fill_rect(118, 21, 135, 37, KIND_GROUND, 10)
	# Tier 3 / Đỉnh Kim Tự Tháp (h = 12)
	_fill_rect(117, 4, 135, 22, KIND_GROUND, 12)

	# Cầu thang leo Kim Tự Tháp khớp các ramp mặt trước/trái/phải của ảnh duyệt
	# Lên Tier 1 (h=6 -> h=8) từ phía Tây (đáp tại x=98) & phía Nam (đáp tại z=42):
	_build_stair_flight_east(95, 12, 15, 6, 2)
	_build_stair_flight_north(121, 124, 45, 6, 2)
	# Lên Tier 2 (h=8 -> h=10) từ phía Tây (đáp tại x=103) & phía Nam (đáp tại z=37):
	_build_stair_flight_east(100, 12, 15, 8, 2)
	_build_stair_flight_north(121, 124, 40, 8, 2)
	# Lên Đỉnh h=12 (h=10 -> h=12) từ phía Tây (đáp tại x=117) & phía Nam (đáp tại z=22):
	_build_stair_flight_east(114, 12, 15, 10, 2)
	_build_stair_flight_north(123, 126, 25, 10, 2)

	# 1.8 Hai Cầu Thang Chính leo từ Tầng 1 Sa Mạc (h=2) lên Cao Nguyên Đông Bắc (h=6)
	# - Thang 1: Từ nhánh đường Đông Bắc (gần Quiz 1) leo hướng Bắc từ z=37 lên z=30 (4 bậc 2->6)
	_fill_rect(79, 31, 84, 38, KIND_GROUND, 2)
	_build_stair_flight_north(80, 83, 37, 2, 4)
	# - Thang 2: Từ đường Ốc Đảo Đông Nam (gần Quiz 2) leo hướng Bắc từ z=63 lên z=56 (4 bậc 2->6)
	_fill_rect(103, 57, 108, 64, KIND_GROUND, 2)
	_build_stair_flight_north(104, 107, 63, 2, 4)

	# 1.9 Tô màu gạch Đường Đi ("đường đi") tại Bãi Spawn SW, Ngã Tư Trung Tâm & 4 Nhánh
	_mark_path_ellipse(19.0, 58.0, 10.0, 7.0)  # Bãi Spawn SW (-102, 36)
	_mark_path_ellipse(59.0, 42.0, 9.5, 6.0)   # Ngã Tư Hub (-22, 4)

	# Nhánh 1 (Tây Nam): Spawn (19, 58) -> uốn nhẹ qua (38, 50) -> Hub (59, 42)
	_mark_path_curve(Vector2(19, 58), Vector2(39, 50), Vector2(59, 42), 2.8)
	# Nhánh 2 (Tây Bắc): Hub (59, 42) -> (45, 34) -> Cổng Khóa (33, 24)
	_mark_path_curve(Vector2(59, 42), Vector2(45, 34), Vector2(34, 25), 2.4)
	# Nhánh 3 (Đông Bắc): Hub (59, 42) -> (72, 39) -> chân cầu thang Cao Nguyên (81, 38)
	_mark_path_curve(Vector2(59, 42), Vector2(72, 39), Vector2(82, 38), 2.3)
	# Nhánh 4 (Đông Nam): Hub (59, 42) -> (73, 49) -> rẽ ra Ốc Đảo (87, 58) & chân thang Quiz 2 (105, 64)
	_mark_path_curve(Vector2(59, 42), Vector2(73, 49), Vector2(86, 58), 2.4)
	_mark_path_curve(Vector2(86, 58), Vector2(96, 60), Vector2(105, 63), 2.0)

	# Đánh dấu vùng hố Quiz 1 & Quiz 2 để lát sàn nổi bật
	for z in range(6, 16):
		for x in range(76, 91):
			_pit_cells[Vector2i(x, z)] = true
	for z in range(50, 61):
		for x in range(117, 133):
			_pit_cells[Vector2i(x, z)] = true


func _inside_island(x: int, z: int) -> bool:
	# Bao đảo sa mạc khớp hình chiếu nghiêng trên Isometric Preview
	if x < 4 or x > 135 or z < 3 or z > 76:
		return false
	# Cắt góc Tây Bắc nhẹ
	if x + z < 26:
		return false
	# Cắt góc Tây Nam
	if float(x) + float(D - z) < 28.0:
		return false
	# Khúc lượn nhẹ rìa Nam & Đông Nam
	if z > 70 and (x < 34 or x > 122):
		return false
	if (W - x) + (D - z) < 18:
		return false
	return true


func _inside_ne_plateau(x: int, z: int) -> bool:
	# Cao nguyên Đông Bắc có biên mặt tiền giật cấp chữ chi:
	# - Cánh trái (Quiz 1): x = 69..94, mặt tiền tới z = 30
	# - Hốc lõm giữa: x = 95..102, lùi lên tới z = 25
	# - Nhô nhẹ giữa: x = 103..113, tới z = 56
	# - Cánh phải (Quiz 2): x = 114..135, tới z = 63
	if x < 69 or z < 3:
		return false
	if x <= 94:
		return z <= 30
	if x <= 102:
		return z <= 25
	if x <= 113:
		return z <= 56
	return z <= 63


func _carve_sunken_pit(x0: int, z0: int, x1: int, z1: int, floor_h: int) -> void:
	_fill_rect(x0, z0, x1, z1, KIND_GROUND, floor_h)


func _fill_rect(x0: int, z0: int, x1: int, z1: int, k: int, h_val: int) -> void:
	for z in range(z0, z1 + 1):
		for x in range(x0, x1 + 1):
			var c := Vector2i(x, z)
			_kind[c] = k
			_h[c] = h_val


## Xây dãy thang nhiều bậc leo về phía BẮC (-Z): mỗi bậc gồm 1 ô stair (h) + 1 ô chiếu nghỉ (h+1)
func _build_stair_flight_north(x0: int, x1: int, z_start: int, start_h: int, steps: int) -> void:
	var cur_z := z_start
	for s in range(steps):
		var cur_h := start_h + s
		_fill_rect(x0, cur_z, x1, cur_z, KIND_STAIR, cur_h)
		var idx := 0
		for x in range(x0, x1 + 1):
			var item := "stair_small_left" if idx % 2 == 0 else "stair_small_right"
			_stairs.append([x, cur_z, cur_h, item, WALL_ROT["south"]])
			idx += 1
		if s < steps - 1:
			_fill_rect(x0, cur_z - 1, x1, cur_z - 1, KIND_GROUND, cur_h + 1)
		cur_z -= 2


## Xây dãy thang nhiều bậc leo về phía NAM (+Z)
func _build_stair_flight_south(x0: int, x1: int, z_start: int, start_h: int, steps: int) -> void:
	var cur_z := z_start
	for s in range(steps):
		var cur_h := start_h + s
		_fill_rect(x0, cur_z, x1, cur_z, KIND_STAIR, cur_h)
		var idx := 0
		for x in range(x0, x1 + 1):
			var item := "stair_small_right" if idx % 2 == 0 else "stair_small_left"
			_stairs.append([x, cur_z, cur_h, item, WALL_ROT["north"]])
			idx += 1
		if s < steps - 1:
			_fill_rect(x0, cur_z + 1, x1, cur_z + 1, KIND_GROUND, cur_h + 1)
		cur_z += 2


## Xây dãy thang nhiều bậc leo về phía ĐÔNG (+X)
func _build_stair_flight_east(x_start: int, z0: int, z1: int, start_h: int, steps: int) -> void:
	var cur_x := x_start
	for s in range(steps):
		var cur_h := start_h + s
		_fill_rect(cur_x, z0, cur_x, z1, KIND_STAIR, cur_h)
		var idx := 0
		for z in range(z0, z1 + 1):
			var item := "stair_small_left" if idx % 2 == 0 else "stair_small_right"
			_stairs.append([cur_x, z, cur_h, item, WALL_ROT["west"]])
			idx += 1
		if s < steps - 1:
			_fill_rect(cur_x + 1, z0, cur_x + 1, z1, KIND_GROUND, cur_h + 1)
		cur_x += 2


## Xây dãy thang nhiều bậc leo về phía TÂY (-X)
func _build_stair_flight_west(x_start: int, z0: int, z1: int, start_h: int, steps: int) -> void:
	var cur_x := x_start
	for s in range(steps):
		var cur_h := start_h + s
		_fill_rect(cur_x, z0, cur_x, z1, KIND_STAIR, cur_h)
		var idx := 0
		for z in range(z0, z1 + 1):
			var item := "stair_small_right" if idx % 2 == 0 else "stair_small_left"
			_stairs.append([cur_x, z, cur_h, item, WALL_ROT["east"]])
			idx += 1
		if s < steps - 1:
			_fill_rect(cur_x - 1, z0, cur_x - 1, z1, KIND_GROUND, cur_h + 1)
		cur_x -= 2


func _mark_path_ellipse(cx: float, cz: float, rx: float, rz: float) -> void:
	for z in range(floori(cz - rz - 1), ceili(cz + rz + 1)):
		for x in range(floori(cx - rx - 1), ceili(cx + rx + 1)):
			var dx := (float(x) - cx) / rx
			var dz := (float(z) - cz) / rz
			if dx * dx + dz * dz <= 1.0:
				var c := Vector2i(x, z)
				if _kind.get(c, KIND_TREE) == KIND_GROUND:
					_path_cells[c] = true


func _mark_path_curve(p0: Vector2, p1: Vector2, p2: Vector2, radius: float) -> void:
	for i in range(41):
		var t: float = float(i) / 40.0
		var omt: float = 1.0 - t
		var pt: Vector2 = p0 * (omt * omt) + p1 * (2.0 * omt * t) + p2 * (t * t)
		_mark_path_ellipse(pt.x, pt.y, radius, radius)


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
# 2. Môi trường & Ánh sáng Sa Mạc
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
	sun.light_energy = 0.65
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 150.0
	sun.set_script(load(S_CYCLE))
	sun.set("sun", sun)
	sun.set("current_time", 0.5)
	sun.set("allow_manual_switch", false)
	_add(env_root, sun)

	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.28, 0.58, 0.90)
	sky_mat.sky_horizon_color = Color(0.95, 0.84, 0.66)
	sky_mat.ground_horizon_color = Color(0.88, 0.75, 0.55)
	sky_mat.ground_bottom_color = Color(0.62, 0.48, 0.32)

	var sky := Sky.new()
	sky.sky_material = sky_mat

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.55
	env.ambient_light_energy = 0.82
	env.fog_enabled = true
	env.fog_light_color = Color(0.92, 0.80, 0.62)
	env.fog_density = 0.0007

	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = env
	_add(env_root, we)


# =====================================================================
# 3. Địa hình GridMap 3D (140 × 80 ô)
# =====================================================================

func _build_terrain() -> void:
	_lib = load(DESERT_LIB)
	_terrain = _new_gridmap("Terrain")
	_terrain2 = _new_gridmap("TerrainInnerWalls")

	for s in _stairs:
		var item: String = s[3]
		var rot: int = int(s[4])
		_set_cell(_terrain, Vector3i(s[0], s[2] + 1, s[1]), item, rot, true)

	for c: Vector2i in _kind:
		var h: int = _h[c]
		if (_path_cells.has(c) or _pit_cells.has(c)) and _kind[c] == KIND_GROUND:
			var p_item := _pick(["floor_path_0", "floor_path_1", "floor_path_2"], [55, 25, 20])
			_set_cell(_terrain, Vector3i(c.x, h, c.y), p_item, 0, true)
		else:
			var floor_item := _pick(["floor_ground_0", "floor_ground_1", "floor_ground_2", "floor_ground_3"], [68, 12, 10, 10])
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
# 4. Tường Rìa Đảo Vô Hình (`DesertBorder`)
# =====================================================================

func _build_border_walls() -> void:
	var border := _group(_root, "DesertBorder")
	var body := StaticBody3D.new()
	body.name = "InvisibleBoundaryWalls"
	_add(border, body)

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
					Vector3((x0 + x1) * 0.5, 25.0, (float(z) + 0.5) * CELL),
					Vector3(x1 - x0, 60.0, CELL)
				)
				run_start = -9999


func _add_invisible_wall_box(parent: StaticBody3D, n: String, center: Vector3, size: Vector3) -> void:
	var cs := CollisionShape3D.new()
	cs.name = n
	cs.shape = _box_shape(size)
	cs.position = center
	_add(parent, cs)


# =====================================================================
# 5. Mặt Nước & Cảnh Quan Ốc Đảo Đông Nam ("ốc đảo")
# =====================================================================

func _build_water_bodies() -> void:
	var env := _root.get_node("Environment")
	var sea_scene: PackedScene = load(SEA_SCENE)

	var sea: Node3D = sea_scene.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	sea.name = "SE_OasisWater"
	var x0: float = 87.5 * CELL
	var x1: float = 110.5 * CELL
	var z0: float = 59.0 * CELL
	var z1: float = 73.0 * CELL
	sea.position = Vector3((x0 + x1) * 0.5, _y(2) - 1.35, (z0 + z1) * 0.5)
	sea.scale = Vector3((x1 - x0) / 200.0, 1.0, (z1 - z0) / 200.0)
	_add(env, sea)

	var oasis := _group(_root, "SEOasisDecor")
	for palm_pos in [
		Vector2(86.0, 62.0), Vector2(88.0, 71.0), Vector2(96.0, 74.0),
		Vector2(107.0, 73.0), Vector2(113.0, 66.0), Vector2(108.0, 58.0),
		Vector2(93.0, 57.5),
	]:
		_place_scene(oasis, PALM_SCENE, "OasisPalm", _p(palm_pos.x, palm_pos.y), _rng.randf_range(0, TAU), _rng.randf_range(1.0, 1.25))

	for flora_pos in [
		Vector2(87.0, 67.0), Vector2(91.0, 73.5), Vector2(102.0, 74.2),
		Vector2(111.5, 69.0), Vector2(111.0, 61.0), Vector2(97.0, 57.5),
	]:
		_place_scene(oasis, AGAVE_SCENE, "OasisAgave", _p(flora_pos.x, flora_pos.y), _rng.randf_range(0, TAU), 1.1)
		_place_scene(oasis, GRASS_SCENE, "OasisGrass", _p(flora_pos.x + 1.0, flora_pos.y - 0.5), _rng.randf_range(0, TAU), 1.2)

	# Cầu gỗ & Trụ Nhật Nguyệt bên bờ Tây Bắc Ốc Đảo
	_place_scene(oasis, BROKEN_PIER_SCENE, "OasisPier", _p(88.5, 65.5, 0.2), -0.35, 1.15)
	_place_scene(oasis, SUN_MOON_TOTEM_SCENE, "OasisSunMoonTotem", _p(84.0, 58.0), 0.4, 1.15)


# =====================================================================
# 6. Khu Vực Khóa Tây Bắc ("khu vực khóa") & Cổng Khóa Đá Xám ("cổng khóa")
# =====================================================================

func _build_nw_locked_zone() -> void:
	var nw := _group(_root, "NWLockedZone")

	# Lớp điểm nhấn bậc thềm Cam & Đỏ trên Khu vực khóa (match thị giác khu NW khóa)
	var gate_body := StaticBody3D.new()
	gate_body.name = "GrayLockGate"
	_add(nw, gate_body)

	var mat_stone := _mat("gray_gate_stone", Color(0.55, 0.56, 0.58))
	var gate_center := _p(33.0, 24.0)
	# 3 khối đá xám lớn + cổng cổ phong ấn chặn lối vào Khu Vực Khóa (x ~ 33, z ~ 24)
	var boulders := [
		[Vector3(-3.8, 1.8, 2.5), Vector3(4.8, 4.2, 4.4)],
		[Vector3(0.0, 2.3, 0.0), Vector3(5.6, 5.2, 4.8)],
		[Vector3(3.8, 1.8, -2.5), Vector3(4.8, 4.2, 4.4)],
	]
	var idx := 0
	for b in boulders:
		idx += 1
		var p: Vector3 = gate_center + (b[0] as Vector3)
		var sz: Vector3 = b[1]
		var sm := SphereMesh.new()
		sm.radius = 0.5
		sm.height = 1.0
		var mi := _mesh_node("GateRock_%d" % idx, sm, mat_stone, p)
		mi.scale = sz
		_add(gate_body, mi)
		var cs := CollisionShape3D.new()
		cs.name = "GateCol_%d" % idx
		cs.shape = _box_shape(sz)
		cs.position = p
		_add(gate_body, cs)

	# Đặt thêm cổ cổng & chòi canh cổ trên tầng khóa (đỏ) để tạo không khí bí ẩn
	_place_scene(nw, PURPLE_GATE_SCENE, "LockedSealArch", _p(31.5, 22.5), 0.78, 1.35)
	_place_scene(nw, WATCHTOWER_SCENE, "LockedWatchtower", _p(14.0, 12.0), 0.5, 1.15)
	_place_scene(nw, PYRAMID_CHEST_SCENE, "LockedSecretChest", _p(18.0, 16.0), 0.8, 1.2)
	_place_scene(nw, PILLAR_ROCK_SCENE, "LockedRedPillarA", _p(22.0, 10.0), 0.2, 1.4)
	_place_scene(nw, PILLAR_ROCK_SCENE, "LockedRedPillarB", _p(10.0, 21.0), 1.1, 1.4)


# =====================================================================
# 7. Các Khối Tàn Tích Chướng Ngại Vật dọc đường đi (27 cụm)
# =====================================================================

func _build_ruins_obstacles() -> void:
	var ruins := _group(_root, "RuinsObstacles")
	var obstacle_body := StaticBody3D.new()
	obstacle_body.name = "RuinsSolidBlocks"
	_add(ruins, obstacle_body)
	var mat_ruin := _mat("ruin_maroon", Color(0.47, 0.08, 0.10))

	# Tọa độ theo lưới chuẩn của Isometric Preview [ix, iz, w_m, d_m, h_m]
	var ruin_blocks := [
		[-130.0, 56.0, 7.0, 5.0, 2.8],
		[-128.0, 30.0, 6.0, 4.5, 2.4],
		[-116.0, 18.0, 6.0, 4.5, 2.4],
		[-96.0, 20.0, 6.0, 4.5, 2.4],
		[-96.0, 62.0, 6.0, 4.5, 2.4],
		[-78.0, 60.0, 5.5, 4.5, 2.2],
		[-62.0, 36.0, 5.5, 4.5, 2.2],
		[-56.0, -42.0, 6.5, 5.0, 2.6],
		[-42.0, -6.0, 6.5, 5.0, 2.6],
		[-36.0, -32.0, 5.5, 4.5, 2.2],
		[-28.0, 16.0, 6.0, 4.5, 2.4],
		[-26.0, -24.0, 7.0, 5.0, 2.8],
		[-14.0, -22.0, 5.0, 4.0, 2.0],
		[-16.0, 18.0, 4.5, 3.8, 2.0],
		[-8.0, -32.0, 6.0, 4.5, 2.4],
		[-4.0, -14.0, 6.5, 4.5, 2.4],
		[2.0, -20.0, 6.0, 4.5, 2.4],
		[-2.0, 16.0, 6.0, 4.5, 2.4],
		[20.0, -2.0, 4.0, 3.8, 2.0],
		[28.0, 4.0, 7.5, 5.2, 2.8],
		[32.0, 38.0, 7.0, 5.0, 2.6],
		[48.0, -16.0, 4.5, 4.0, 2.2],
		[54.0, -8.0, 4.5, 4.0, 2.2],
		[62.0, -10.0, 6.0, 4.5, 2.4],
		[72.0, 2.0, 5.0, 4.2, 2.2],
	]

	var i := 0
	for rb in ruin_blocks:
		i += 1
		var cx := float(_iso_x(float(rb[0])))
		var cz := float(_iso_z(float(rb[1])))
		var sz := Vector3(float(rb[2]), float(rb[4]), float(rb[3]))
		var pos := _p(cx, cz, sz.y * 0.5)
		_add_wall_segment(obstacle_body, "RuinBlock_%d" % i, pos, sz, mat_ruin)
		# Điểm xuyết đồ gốm / thùng vỡ / trụ đổ xung quanh vài khối cho sinh động
		if i % 4 == 0:
			_place_scene(ruins, RUIN_PILLAR_SCENE, "RuinPillar", _p(cx + 1.8, cz), _rng.randf_range(0, TAU), 0.9)
		elif i % 4 == 1:
			_place_scene(ruins, RUINED_CRATES_SCENE, "RuinCrates", _p(cx - 1.5, cz + 1.2), _rng.randf_range(0, TAU), 1.0)
		elif i % 4 == 2:
			_place_scene(ruins, POTTERY_GROUP_SCENE, "RuinPottery", _p(cx + 1.4, cz - 1.2), _rng.randf_range(0, TAU), 1.1)


# =====================================================================
# 8. Cao Nguyên Quiz 1, Quiz 2 & Đại Kim Tự Tháp 3 Tầng
# =====================================================================

func _build_plateau_quizzes_and_pyramid() -> void:
	var pq := _group(_root, "PlateauQuizzesAndPyramid")

	# --- QUIZ 1: Đấu trường Gương & Nhật Nguyệt trong hố chìm cánh Tây Bắc ---
	var q1_center := _p(83.0, 10.5)
	_place_scene(pq, SUN_MOON_TOTEM_SCENE, "Quiz1_Totem", q1_center + Vector3(-5.0, 0, 2.5), 0.2, 1.05)
	_place_scene(pq, SOLAR_MIRROR_SCENE, "Quiz1_MirrorA", q1_center + Vector3(-6.0, 0, -4.0), 0.6, 1.0)
	_place_scene(pq, SOLAR_MIRROR_SCENE, "Quiz1_MirrorB", q1_center + Vector3(6.0, 0, -4.0), -0.6, 1.0)
	_place_scene(pq, LIGHT_OBELISK_SCENE, "Quiz1_Obelisk", q1_center + Vector3(0.0, 0, -5.5), 0.0, 1.1)
	_place_scene(pq, PYRAMID_TORCH_SCENE, "Quiz1_TorchW", _p(75.0, 16.0), 0.0, 1.1)
	_place_scene(pq, PYRAMID_TORCH_SCENE, "Quiz1_TorchE", _p(91.0, 16.0), 0.0, 1.1)

	# --- QUIZ 2: Câu đố Đá Đẩy & Công Tắc trong hố chìm cánh Đông Nam ---
	var q2_center := _p(124.5, 55.0)
	var sw_a := _make_pressure_switch(pq, "Quiz2_SwitchA", q2_center + Vector3(-4.0, 0, -3.5))
	var sw_b := _make_pressure_switch(pq, "Quiz2_SwitchB", q2_center + Vector3(4.0, 0, -3.5))
	_make_push_boulder(pq, "Quiz2_BoulderA", q2_center + Vector3(-4.0, 1.1, 3.0))
	_make_push_boulder(pq, "Quiz2_BoulderB", q2_center + Vector3(4.0, 1.1, 3.0))
	_place_scene(pq, HIEROGLYPH_DIAL_SCENE, "Quiz2_Dial", q2_center + Vector3(0.0, 0, 0.0), 0.0, 1.15)
	_place_scene(pq, PYRAMID_CHEST_SCENE, "Quiz2_RewardChest", q2_center + Vector3(0.0, 0, -6.0), 0.0, 1.2)
	_UnusedRef(sw_a, sw_b)

	# --- KIM TỰ THÁP: Trụ Đá Sa Mạc góc tầng (match Image 2) & Đền Đỉnh Đỏ ---
	var pyr_pillars := StaticBody3D.new()
	pyr_pillars.name = "PyramidCornerPillars"
	_add(pq, pyr_pillars)
	var mat_pillar := _mat("pyramid_pillar_gold", Color(0.84, 0.65, 0.14))
	var mat_red_shrine := _mat("pyramid_summit_red", Color(0.86, 0.11, 0.14))

	# Các trụ đứng dọc mép Tier 1 (h=8) và Tier 2 (h=10)
	var pillar_coords := [
		Vector2(98.0, 25.0), Vector2(98.0, 18.0), Vector2(98.0, 10.0), Vector2(98.0, 4.0),
		Vector2(113.0, 25.0), Vector2(113.0, 42.0), Vector2(120.0, 42.0), Vector2(127.0, 42.0), Vector2(135.0, 42.0),
		Vector2(103.0, 21.0), Vector2(103.0, 10.0), Vector2(118.0, 21.0), Vector2(118.0, 37.0), Vector2(127.0, 37.0), Vector2(135.0, 37.0),
	]
	var p_idx := 0
	for pc: Vector2 in pillar_coords:
		p_idx += 1
		var p_pos := _p(pc.x + 0.5, pc.y + 0.5, 1.6)
		_add_wall_segment(pyr_pillars, "PyrPillar_%d" % p_idx, p_pos, Vector3(1.1, 3.2, 1.1), mat_pillar)

	# Khối Đền Thờ Đỏ biểu tượng trên Đỉnh Kim Tự Tháp (h = 12, x: 117..135, z: 4..22)
	var shrine_center := _p(126.5, 13.5, 0.04)
	_add(pyr_pillars, _mesh_node("PyramidRedFloorHighlight", _box(Vector3(24.0, 0.08, 24.0)), mat_red_shrine, shrine_center))

	_place_scene(pq, PYRAMID_STATUE_SCENE, "PyramidSummitStatueW", _p(119.5, 9.0), 0.78, 1.25)
	_place_scene(pq, PYRAMID_STATUE_SCENE, "PyramidSummitStatueS", _p(121.0, 18.5), 0.0, 1.25)
	for tp: Vector2 in [
		Vector2(118.5, 6.0), Vector2(133.0, 6.0), Vector2(118.5, 20.0), Vector2(133.0, 20.0),
		Vector2(96.0, 13.5), Vector2(122.5, 44.0),
	]:
		_place_scene(pq, PYRAMID_TORCH_SCENE, "PyrTorch", _p(tp.x, tp.y), 0.0, 1.2)


# =====================================================================
# 9. Gameplay Toàn Cục (SpawnPoint, Checkpoints, Hints, LevelGoal, KillZone)
# =====================================================================

func _build_global_gameplay() -> Node3D:
	var gp := _group(_root, "Gameplay")

	# SpawnPoint tại bãi đường đi Tây Nam ("đường đi")
	var spawn := Marker3D.new()
	spawn.name = "SpawnPoint"
	spawn.position = _p(19.0, 58.0, 0.6)
	_add(gp, spawn)

	# Hệ thống Checkpoint
	_make_checkpoint(gp, "CP1_CrossroadsHub", _p(59.0, 42.0, 2.0))
	_make_checkpoint(gp, "CP2_SEOasis", _p(86.0, 61.0, 2.0))
	_make_checkpoint(gp, "CP3_Quiz1Pit", _p(83.0, 13.5, 2.0))
	_make_checkpoint(gp, "CP4_Quiz2Pit", _p(124.5, 57.5, 2.0))
	_make_checkpoint(gp, "CP5_PyramidSummit", _p(126.0, 16.0, 2.0))

	# Bia đá hướng dẫn khớp đúng các khu vực trên sơ đồ
	_hint(gp, 23.0, 55.0, "Đường Đi Tây Nam · Đi theo con đường cát tới Ngã Tư Trung Tâm để rẽ ra Ốc Đảo (Đông Nam), Cổng Khóa (Tây Bắc) hoặc Cao Nguyên Kim Tự Tháp (Đông Bắc).")
	_hint(gp, 35.5, 26.5, "Cổng Khóa Tây Bắc · Lối vào Khu Vực Khóa hiện đang bị phong ấn bởi ụ đá xám cổ đại.")
	_hint(gp, 85.5, 59.5, "Ốc Đảo Đông Nam · Dùng Trụ Nhật Nguyệt để đổi Ngày/Đêm và leo cầu thang đá phía Đông lên Cao Nguyên Quiz 2.")
	_hint(gp, 83.0, 15.0, "Quiz 1 (Tây Bắc Cao Nguyên) · Xoay gương đồng & đổi Ngày/Đêm để chiếu sáng Cột Obelisk cổ.")
	_hint(gp, 118.0, 55.5, "Quiz 2 (Đông Nam Cao Nguyên) · Đẩy hai khối đá vào hai bệ cảm ứng để mở rương thưởng cổ.")
	_hint(gp, 126.0, 12.0, "Đỉnh Kim Tự Tháp · Bạn đã chinh phục Desert 2! Bước vào Cổng Đích để hoàn thành màn chơi.")

	# Hạt mầm sưu tầm
	for sd in [
		["Seed_OasisPalm", _p(109.0, 69.0, 0.8)],
		["Seed_Quiz1", _p(83.0, 7.5, 0.8)],
		["Seed_Quiz2", _p(124.5, 51.5, 0.8)],
		["Seed_PyramidSummit", _p(131.0, 8.0, 1.0)],
	]:
		_add(gp, load(S_SEED).make(sd[0], sd[1]))

	# ĐÍCH MÀN CHƠI (LevelGoal) trên Đỉnh Đỏ Kim Tự Tháp
	var goal := _area("NextMapPortalGoal", S_GOAL, Vector3(5.0, 5.0, 5.0))
	goal.position = _p(126.0, 11.0, 2.4)
	_add(gp, goal)
	var core_mesh := SphereMesh.new()
	core_mesh.radius = 1.15
	core_mesh.height = 2.3
	_add(goal, _mesh_node("PortalCore", core_mesh, _mat("portal_core", Color(0.85, 0.25, 0.95), true), Vector3(0, 0.2, 0)))

	var kill := _area("KillZone", S_KILL, Vector3((W + MARGIN * 2) * CELL + 80, 2.0, (D + MARGIN * 2) * CELL + 80))
	kill.position = Vector3(W * 0.5 * CELL, _y(BASE_LEVEL) - 2.0, D * 0.5 * CELL)
	_add(gp, kill)

	return gp


# =====================================================================
# Hàm phụ trợ tạo Node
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
	var m := MeshInstance3D.new()
	m.name = n
	m.mesh = mesh
	if mat:
		m.material_override = mat
	m.position = pos
	m.rotation = rot
	return m


func _mat(key: String, color: Color, glow := false) -> StandardMaterial3D:
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.78 if not glow else 0.30
	if glow:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = 0.55
	_mats[key] = m
	return m


func _box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b


func _box_shape(size: Vector3) -> BoxShape3D:
	var b := BoxShape3D.new()
	b.size = size
	return b


func _pick(names: Array, weights: Array) -> String:
	var total := 0
	for w in weights:
		total += int(w)
	var r := _rng.randi_range(1, total)
	var acc := 0
	for i in names.size():
		acc += int(weights[i])
		if r <= acc:
			return names[i]
	return names[0]


func _add(parent: Node, node: Node) -> void:
	parent.add_child(node)
	_own(node)


func _own(node: Node) -> void:
	node.owner = _root
	for ch in node.get_children():
		if not ch.scene_file_path.is_empty():
			ch.owner = _root
			continue
		_own(ch)


func _UnusedRef(_a: Variant, _b: Variant) -> void:
	pass
