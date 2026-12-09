class_name DesertTestBuilder
extends RefCounted

## Dựng màn chơi thử nghiệm Sa mạc & Khu Vực Kim Tự Tháp: `res://levels/test/desert_test.tscn`.
## Bao gồm:
## - Thung lũng cát khởi đầu & Thềm cổ đại Tây Bắc
## - Hồ Ốc Đảo Xanh & Đảo Cọ 3D
## - Hẻm Đá Sa Thạch nhiều tầng & Đền Cổ
## - Khu Vực Kim Tự Tháp Cổ Đại (có mái bậc thang 3D tự động mở Cutaway + chỉnh Camera khi Foxy bước vào,
##   bên trong có Tượng Thần Anubis, Đuốc lửa, Bẫy chông sàn, Rương kho báu mở bằng đòn quất đuôi J,
##   Quan tài đá Pharaoh, Bộ xương nhà thám hiểm và Bình gốm Canopic).

const OUTPUT := "res://levels/test/desert_test.tscn"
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

const RUINED_HOUSE_A_SCENE := "res://entities/objects/desert/ruined_house_a.tscn"
const RUINED_HOUSE_B_SCENE := "res://entities/objects/desert/ruined_house_b.tscn"
const MODULAR_HOUSE_SCENE := "res://entities/objects/desert/desert_modular_house.tscn"
const TORN_TENT_LARGE_SCENE := "res://entities/objects/desert/torn_tent_large.tscn"
const TORN_TENT_SMALL_SCENE := "res://entities/objects/desert/torn_tent_small.tscn"
const DRY_WELL_SCENE := "res://entities/objects/desert/desert_dry_well.tscn"
const RUINED_CRATES_SCENE := "res://entities/objects/desert/desert_ruined_crates.tscn"
const BROKEN_FENCE_SCENE := "res://entities/objects/desert/desert_broken_fence.tscn"
const CAMPFIRE_SCENE := "res://entities/objects/desert/desert_extinguished_campfire.tscn"

const S_LEVEL := "res://scripts/level.gd"
const S_CYCLE := "res://scripts/day_night_cylce.gd"
const S_CHECKPOINT := "res://components/checkpoint.gd"
const S_KILL := "res://components/kill_zone.gd"
const S_GOAL := "res://components/level_goal.gd"
const S_HINT := "res://components/puzzle/hint_stone.gd"
const S_SEED := "res://components/collectible_seed.gd"
const S_HUD_HOST := "res://ui/hud/hud_host.gd"
const HUD_SCENE := "res://ui/hud/game_hud.tscn"
const S_DNBLOCK := "res://components/puzzle/day_night_block.gd"
const S_PYRAMID_ZONE := "res://components/pyramid_interior_zone.gd"
const ASSET_BUILDER := preload("res://tools/desert_asset_builder.gd")
const DESERT_TREE_SCRIPT := preload("res://entities/objects/desert/desert_tree.gd")

const CELL := 2.0
const BASE_LEVEL := -2
const MARGIN := 3

# Bản đồ 58 × 21 ô (mỗi ô 2×2 m):
# - Cột 2..12  : Ngôi Làng Sa Mạc Bỏ Hoang (Thượng làng h=2, Quảng trường Giếng cạn & Trại lều du mục h=1)
# - Cột 13..22 : Hồ Ốc Đảo Xanh (W, đáy h=-1) & Đảo Cọ (h=1)
# - Cột 23..34 : Hẻm Đá Sa Thạch (h=2..3), Dãy Nhà Trạm Dài Lắp Ghép & Đền Cổ (h=4)
# - Cột 35..54 : Quảng trường & Đại Kim Tự Tháp 3 Phòng (h=2, rộng 15×10 ô = 30×20 m ở x:37..52, z:3..13)
const MAP: Array[String] = [
	"TTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTT", # z = 0
	"TTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTT", # z = 1
	"TT2222222222TT1111111111TTTT4444444TTTTTTTTTTTTTTTTTTTTTTT", # z = 2
	"TT2222222222TT1111111111TTTT44444442222222222222222222TTTT", # z = 3
	"TT2222222222TT1111111111TTT344444442222222222222222222TTTT", # z = 4
	"TT2222222222TT11WWWWWW11TTT344444442222222222222222222TTTT", # z = 5
	"TT2222SS2222TT1WWWWWWWW1TTT3333SS332222222222222222222TTTT", # z = 6
	"TT1111111111111WWWWWWWW1112233333332222222222222222222TTTT", # z = 7
	"TT111111111111WWWWWWWWWW112233333332222222222222222222TTTT", # z = 8
	"TT111111111111WWWW11WWWW1122222SS222222222222222222222TTTT", # z = 9
	"TT111111111111WWWW11WWWW112222222222222222222222222222TTTT", # z = 10
	"TT111111111111WWWW11WWWW112222222222222222222222222222TTTT", # z = 11
	"TT111111111111WWWWWWWWWW1122SS222222222222222222222222TTTT", # z = 12
	"TT1111111111111WWWWWWWW1111111122222222222222222222222TTTT", # z = 13
	"TT11111111111111WWWWWW11111111122222222222222222222222TTTT", # z = 14
	"TT1111111111111111111111111111122222222222222222222222TTTT", # z = 15
	"TT1111111111111111111111111111122222222222222222222222TTTT", # z = 16
	"TTTT111111111111111111111111111TTTTTTTTTTTTTTTTTTTTTTTTTTT", # z = 17
	"TTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTT", # z = 18
]

const STAIRS := [
	[6, 6, 1], [7, 6, 1],       # Lên thềm Thượng Làng Bỏ Hoang phía Tây Bắc (h1 -> h2)
	[25, 12, 1], [26, 12, 1],   # Lên thềm Hẻm Đá Sa Thạch & Đại Kim Tự Tháp (h1 -> h2)
	[27, 9, 2], [28, 9, 2],     # Lên bậc hẻm đá sa thạch (h2 -> h3)
	[28, 6, 3], [29, 6, 3],     # Lên đỉnh đền cổ sa mạc (h3 -> h4)
]

const PATHS := [
	[3, 12, 10],
	[14, 24, 15],
	[27, 46, 14],               # Đại lộ đá dẫn thẳng tới trước cổng Đại Kim Tự Tháp 3 Phòng
]

const WALL_ROT := {"south": 0, "north": 10, "west": 22, "east": 16}
const CORNER_ROT := {Vector2i(1, 1): 0, Vector2i(-1, 1): 22, Vector2i(-1, -1): 10, Vector2i(1, -1): 16}
const DIRS := {"south": Vector2i(0, 1), "north": Vector2i(0, -1), "west": Vector2i(-1, 0), "east": Vector2i(1, 0)}

const KIND_GROUND := 0
const KIND_TREE := 1
const KIND_WATER := 2
const KIND_STAIR := 3

var _w := 0
var _d := 0
var _kind := {}
var _h := {}
var _rng := RandomNumberGenerator.new()
var _terrain: GridMap
var _terrain2: GridMap
var _lib: MeshLibrary
var _root: Node3D
var _mats := {}


func build(output := OUTPUT) -> Error:
	if not FileAccess.file_exists(ProjectSettings.globalize_path(PYRAMID_STATUE_SCENE)):
		var ab_err: Error = ASSET_BUILDER.build_all()
		if ab_err != OK:
			return ab_err

	_rng.seed = 202610
	_parse()

	_root = Node3D.new()
	_root.name = "DesertTest"
	_root.set_script(load(S_LEVEL))

	_build_environment()
	_build_terrain()
	_build_border_flora()
	_build_oasis_water()
	_build_desert_props()
	_build_abandoned_village()
	_build_pyramid_complex()
	var gp := _build_gameplay()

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
	print("Đã dựng scene thử nghiệm sa mạc & kim tự tháp: %s (%d × %d ô)" % [output, _w, _d])
	return OK


# =====================================================================
# Phân tích bản đồ độ cao
# =====================================================================

func _parse() -> void:
	_d = MAP.size()
	_w = MAP[0].length()
	var stair_low := {}
	for s in STAIRS:
		stair_low[Vector2i(s[0], s[1])] = s[2]

	for z in range(-MARGIN, _d + MARGIN):
		for x in range(-MARGIN, _w + MARGIN):
			var c := Vector2i(x, z)
			var ch := "T"
			if x >= 0 and x < _w and z >= 0 and z < _d:
				ch = MAP[z][x]
			match ch:
				"T":
					_kind[c] = KIND_TREE
				"W":
					_kind[c] = KIND_WATER
					_h[c] = -1
				"S":
					_kind[c] = KIND_STAIR
					_h[c] = stair_low.get(c, 1)
				_:
					if stair_low.has(c):
						_kind[c] = KIND_STAIR
						_h[c] = stair_low[c]
					else:
						_kind[c] = KIND_GROUND
						_h[c] = int(ch) if ch.is_valid_int() else 1

	var q: Array[Vector2i] = []
	for c: Vector2i in _kind:
		if _kind[c] == KIND_GROUND or _kind[c] == KIND_STAIR:
			q.append(c)
	var i := 0
	while i < q.size():
		var c: Vector2i = q[i]
		i += 1
		for dd: Vector2i in DIRS.values():
			var n := c + dd
			if _kind.get(n, -1) == KIND_TREE and not _h.has(n):
				_h[n] = _h[c]
				q.append(n)
	for c: Vector2i in _kind:
		if not _h.has(c):
			_h[c] = 1


func _height(x: int, z: int) -> int:
	var c := Vector2i(x, z)
	return _h.get(c, BASE_LEVEL)


func _y(h: int) -> float:
	return h * CELL + 1.0


func _floor_y(cx: float, cz: float) -> float:
	var c := Vector2i(floori(cx), floori(cz))
	return _y(_h.get(c, 1))


func _p(cx: float, cz: float, dy := 0.0) -> Vector3:
	return Vector3(cx * CELL, _floor_y(cx, cz) + dy, cz * CELL)


# =====================================================================
# Môi trường & Ánh sáng Sa mạc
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
		Vector3(0, 38, 0)
	)
	sun.light_color = Color(1.0, 0.94, 0.82)
	sun.light_energy = 0.48
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 90.0
	sun.set_script(load(S_CYCLE))
	sun.set("sun", sun)
	sun.set("current_time", 0.5)
	_add(env_root, sun)

	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.28, 0.58, 0.88)
	sky_mat.sky_horizon_color = Color(0.92, 0.82, 0.65)
	sky_mat.ground_horizon_color = Color(0.88, 0.75, 0.55)
	sky_mat.ground_bottom_color = Color(0.62, 0.48, 0.32)

	var sky := Sky.new()
	sky.sky_material = sky_mat

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.55
	env.ambient_light_energy = 0.78
	env.fog_enabled = true
	env.fog_light_color = Color(0.90, 0.79, 0.60)
	env.fog_density = 0.0012

	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = env
	_add(env_root, we)


# =====================================================================
# Địa hình GridMap 3D Sa mạc
# =====================================================================

func _build_terrain() -> void:
	_lib = load(DESERT_LIB)
	_terrain = _new_gridmap("Terrain")
	_terrain2 = _new_gridmap("TerrainInnerWalls")

	for s in STAIRS:
		var item := "stair_small_left" if s[0] % 2 == 0 else "stair_small_right"
		_set_cell(_terrain, Vector3i(s[0], s[2] + 1, s[1]), item, 0, true)

	for c: Vector2i in _kind:
		var h: int = _h[c]
		var floor_item := _pick(["floor_ground_0", "floor_ground_1", "floor_ground_2", "floor_ground_3"], [64, 15, 11, 10])
		_set_cell(_terrain, Vector3i(c.x, h, c.y), floor_item, 0, true)

	for p in PATHS:
		_add_path(p[0], p[1], p[2])

	for c: Vector2i in _kind:
		_walls(c.x, c.y, _h[c])
	for c: Vector2i in _kind:
		_corners(c.x, c.y, _h[c])

	var under := _mesh_node(
		"DesertUnderground",
		_box(Vector3((_w + MARGIN * 2) * CELL + 60, 1, (_d + MARGIN * 2) * CELL + 60)),
		_mat("underground", Color(0.55, 0.42, 0.25)),
		Vector3(_w, BASE_LEVEL * CELL - 1.0, _d)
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


func _add_path(x0: int, x1: int, z: int) -> void:
	for x in range(x0, x1 + 1):
		var h := _height(x, z)
		var item_n := _pick(["floor_path_0", "floor_path_1", "floor_path_2"], [50, 25, 25])
		var item_s := _pick(["floor_path_0", "floor_path_1", "floor_path_2"], [50, 25, 25])
		_set_cell(_terrain, Vector3i(x, h, z), item_n, 0, true)
		_set_cell(_terrain, Vector3i(x, _height(x, z + 1), z + 1), item_s, 10, true)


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
# Vành đai cây sa mạc (`DesertTree`)
# =====================================================================

func _build_border_flora() -> void:
	var border := _group(_root, "DesertBorder")
	var scene: PackedScene = load(DESERT_TREE_SCENE)
	var cells: Array[Vector2i] = []
	for c: Vector2i in _kind:
		if _kind[c] == KIND_TREE:
			cells.append(c)
	cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or (a.y == b.y and a.x < b.x))

	for c in cells:
		var pos := Vector3(c.x * CELL + 1.0, _y(_h[c]), c.y * CELL + 1.0)
		var south_of_walkable := false
		for dz in range(1, 5):
			for dx in range(-1, 2):
				var k: int = _kind.get(Vector2i(c.x + dx, c.y - dz), KIND_TREE)
				if k != KIND_TREE:
					south_of_walkable = true
					break
			if south_of_walkable:
				break

		var dt: Node3D = scene.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
		dt.name = "DesertTree_%d_%d" % [c.x, c.y]
		dt.position = pos
		if south_of_walkable:
			dt.set("size", DESERT_TREE_SCRIPT.Size.BUSH)
		else:
			var roll := _rng.randf()
			if roll < 0.30:
				dt.set("size", DESERT_TREE_SCRIPT.Size.TALL)
			elif roll < 0.68:
				dt.set("size", DESERT_TREE_SCRIPT.Size.NORMAL)
			else:
				dt.set("size", DESERT_TREE_SCRIPT.Size.MEDIUM)
		_add(border, dt)


# =====================================================================
# Hồ Ốc Đảo (Oasis Water)
# =====================================================================

func _build_oasis_water() -> void:
	var env := _root.get_node("Environment")
	var sea_scene: PackedScene = load(SEA_SCENE)
	var x0 := 11.0 * CELL
	var x1 := 21.0 * CELL
	var z0 := 5.0 * CELL
	var z1 := 15.0 * CELL
	var sea: Node3D = sea_scene.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	sea.name = "OasisWater"
	sea.position = Vector3((x0 + x1) * 0.5, _y(1) - 1.35, (z0 + z1) * 0.5)
	sea.scale = Vector3((x1 - x0) / 200.0, 1.0, (z1 - z0) / 200.0)
	_add(env, sea)


# =====================================================================
# Hệ thực vật, Đá sa thạch & Tàn tích ngoài trời
# =====================================================================

func _build_desert_props() -> void:
	var flora := _group(_root, "DesertFlora")
	var rocks := _group(_root, "DesertRocksAndRuins")

	var palm_positions := [
		[12.5, 4.5, 0.2, 1.05],
		[15.8, 3.6, 1.4, 1.15],
		[19.5, 4.4, 2.6, 1.00],
		[15.5, 10.2, 0.8, 0.92],
		[10.6, 7.5, 3.8, 0.95],
		[21.4, 6.6, 5.1, 1.08],
		[33.4, 14.5, 1.2, 1.05],
		[53.2, 15.2, 2.5, 1.00],
	]
	for p in palm_positions:
		_place_scene(flora, PALM_SCENE, "OasisPalm", _p(p[0], p[1]), p[2], p[3])

	var saguaro_positions := [
		[2.2, 7.2, 0.4, 1.0],
		[11.6, 7.2, 1.8, 0.92],
		[1.8, 14.2, 2.3, 0.88],
		[23.5, 6.5, 0.9, 1.05],
		[25.6, 4.6, 4.2, 1.12],
		[28.2, 15.8, 1.2, 0.95],
		[53.4, 11.5, 3.5, 0.95],
	]
	for p in saguaro_positions:
		_place_scene(flora, SAGUARO_SCENE, "Saguaro", _p(p[0], p[1]), p[2], p[3])

	var cluster_positions := [
		[7.6, 9.5, 0.5, 1.0],
		[12.2, 12.6, 2.1, 1.05],
		[18.5, 15.3, 1.2, 0.95],
		[24.4, 12.6, 3.7, 1.08],
		[26.5, 7.5, 0.8, 1.0],
		[38.2, 15.6, 2.9, 1.0],
	]
	for p in cluster_positions:
		_place_scene(flora, CLUSTER_SCENE, "BarrelCluster", _p(p[0], p[1]), p[2], p[3])

	var prickly_positions := [
		[6.4, 9.5, 0.3, 1.0],
		[9.6, 12.2, 1.9, 0.95],
		[12.4, 15.4, 4.1, 1.05],
		[22.6, 8.6, 2.4, 1.0],
		[51.5, 15.5, 0.7, 1.1],
	]
	for p in prickly_positions:
		_place_scene(flora, PRICKLY_SCENE, "PricklyPear", _p(p[0], p[1]), p[2], p[3])

	var agave_positions := [
		[12.2, 8.8, 0.2, 1.0],
		[13.4, 4.6, 1.7, 1.1],
		[18.6, 4.5, 3.1, 0.95],
		[16.4, 11.4, 2.2, 0.90],
		[20.6, 13.4, 4.5, 1.05],
		[24.5, 9.5, 1.1, 1.0],
	]
	for p in agave_positions:
		_place_scene(flora, AGAVE_SCENE, "Agave", _p(p[0], p[1]), p[2], p[3])

	var dead_positions := [
		[2.1, 5.4, 0.6, 0.95],
		[23.5, 14.5, 2.2, 1.0],
		[53.4, 13.2, 4.0, 1.05],
	]
	for p in dead_positions:
		_place_scene(flora, DEAD_TREE_SCENE, "DeadTree", _p(p[0], p[1]), p[2], p[3])

	var stump_positions := [
		[9.8, 16.0, 0.4, 1.0],
		[22.5, 15.4, 1.8, 0.95],
		[25.5, 10.6, 3.2, 1.05],
	]
	for p in stump_positions:
		_place_scene(flora, STUMP_SCENE, "DesertStump", _p(p[0], p[1]), p[2], p[3])

	var grass_positions := [
		[6.8, 8.4, 0.1, 1.0],
		[10.8, 9.4, 1.3, 1.1],
		[12.2, 6.2, 2.4, 1.2],
		[14.5, 4.4, 0.8, 1.15],
		[17.6, 4.5, 3.5, 1.1],
		[15.4, 9.6, 1.9, 1.0],
		[16.6, 11.6, 4.2, 1.05],
		[19.8, 14.4, 2.7, 1.0],
		[25.2, 8.4, 0.6, 0.95],
		[29.4, 7.6, 1.5, 1.0],
	]
	for p in grass_positions:
		_place_scene(flora, GRASS_SCENE, "DesertGrass", _p(p[0], p[1]), p[2], p[3])

	var tumble_positions := [
		[8.2, 9.6, 0.5, 1.0],
		[13.4, 15.4, 2.1, 0.95],
		[24.4, 11.4, 3.8, 1.05],
		[34.2, 12.6, 1.4, 0.95],
	]
	for p in tumble_positions:
		_place_scene(flora, TUMBLE_SCENE, "Tumbleweed", _p(p[0], p[1]), p[2], p[3])

	var pillar_rock_positions := [
		[1.8, 2.6, 0.2, 1.0],
		[12.2, 2.6, 1.6, 1.1],
		[24.5, 4.6, 0.4, 1.05],
		[53.2, 8.8, 3.1, 1.0],
	]
	for p in pillar_rock_positions:
		_place_scene(rocks, PILLAR_ROCK_SCENE, "SandstonePillar", _p(p[0], p[1]), p[2], p[3])

	var boulder_positions := [
		[1.8, 15.5, 0.8, 1.0],
		[13.5, 14.5, 2.5, 0.95],
		[17.4, 3.6, 1.1, 1.05],
		[20.4, 15.4, 3.9, 0.9],
		[26.4, 14.4, 0.5, 1.1],
		[52.8, 15.4, 2.2, 1.0],
	]
	for p in boulder_positions:
		_place_scene(rocks, BOULDER_SCENE, "SandstoneBoulder", _p(p[0], p[1]), p[2], p[3])

	var skull_positions := [
		[6.5, 13.6, 0.4, 1.0],
		[23.6, 13.4, 2.6, 1.05],
		[26.4, 5.5, 1.9, 0.95],
	]
	for p in skull_positions:
		_place_scene(rocks, SKULL_SCENE, "DesertSkull", _p(p[0], p[1]), p[2], p[3])

	var ruin_positions := [
		[28.5, 3.5, 0.0, 1.05],
		[32.5, 3.5, 0.0, 1.05],
		[28.5, 5.5, 0.0, 1.0],
		[32.5, 5.5, 0.0, 1.0],
	]
	for p in ruin_positions:
		_place_scene(rocks, RUIN_PILLAR_SCENE, "RuinPillar", _p(p[0], p[1]), p[2], p[3])


# =====================================================================
# Ngôi Làng Sa Mạc Bỏ Hoang & Trại Lều Du Mục Rách (Tỉ lệ chuẩn Player, Nhà lắp ghép theo khối 2×2×2 m)
# =====================================================================

func _build_abandoned_village() -> void:
	var village := _group(_root, "AbandonedVillage")

	# 1. Các căn nhà bỏ hoang lắp ghép từ các khối 2×2×2 m (chiều cao 4.0 m, cửa cao 3.45 m vừa vặn Player)
	# Có thể chỉnh độ dài tùy thích bằng số khối `length_cells` (3 khối = 6m, 4 khối = 8m, 5 khối = 10m):
	_place_modular_house(village, "UpperAdobeHouse_3x2", _p(4.2, 3.6), 0.08, 3, 2, 2, 0)
	_place_modular_house(village, "UpperCollapsedHouse_3x2", _p(10.0, 3.6), -0.12, 3, 2, 2, 1)
	_place_modular_house(village, "LowerLongHouse_4x2", _p(4.6, 7.6), 0.05, 4, 2, 2, 0)
	_place_modular_house(village, "CaravanBazaarHouse_5x2", _p(30.5, 11.2), 0.0, 5, 2, 2, 2)

	# 2. Giếng nước đá cổ bị cạn & sập mái che ở quảng trường làng (cao 3.85 m cân đối với Player)
	_place_scene(village, DRY_WELL_SCENE, "VillageDryWell", _p(9.6, 8.2), 0.25, 1.0)

	# 3. Các căn lều vải du mục bị rách (không chia khối, chiều cao 3.25 m – 4.35 m phù hợp chiều cao Player)
	var tent_large_list := [
		[4.6, 14.5, -0.18, 1.0],  # Lều lớn rách ở khu trại phía Nam làng (h=1)
		[11.4, 14.8, 0.24, 0.96], # Lều lớn rách thứ 2 cạnh ốc đảo (h=1)
		[30.5, 15.6, -0.15, 1.0], # Lều du mục bỏ hoang phía Nam đại lộ Kim Tự Tháp (h=2)
	]
	for tl in tent_large_list:
		_place_scene(village, TORN_TENT_LARGE_SCENE, "TornTentLarge", _p(tl[0], tl[1]), tl[2], tl[3])

	var tent_small_list := [
		[8.0, 15.2, 0.12, 1.0],   # Lều nhỏ gãy cọc sập ở giữa trại (h=1)
		[35.2, 15.6, 0.22, 1.0],  # Lều nhỏ sập gần Kim Tự Tháp (h=2)
	]
	for ts in tent_small_list:
		_place_scene(village, TORN_TENT_SMALL_SCENE, "TornTentSmall", _p(ts[0], ts[1]), ts[2], ts[3])

	# 4. Đống lửa trại đã tắt (tro than & giá nồi gãy) trước các cụm lều
	for cf in [
		[8.0, 12.8, 0.4, 1.0],
		[33.0, 15.2, 1.1, 1.0],
	]:
		_place_scene(village, CAMPFIRE_SCENE, "ExtinguishedCampfire", _p(cf[0], cf[1]), cf[2], cf[3])

	# 5. Cụm chum gốm vỡ, thùng gỗ mục & kiện hàng rách nát quanh hiên nhà và giếng
	for cr in [
		[6.8, 3.4, 0.5, 1.0],
		[8.2, 4.8, -0.6, 0.95],
		[11.2, 8.2, 0.3, 1.0],
		[6.4, 14.6, 1.2, 0.95],
		[27.2, 11.4, -0.4, 1.0],
	]:
		_place_scene(village, RUINED_CRATES_SCENE, "RuinedCratesAndPots", _p(cr[0], cr[1]), cr[2], cr[3])

	# 6. Hàng rào gỗ mục gãy & cọc treo vải rách bao quanh rìa làng
	for fc in [
		[3.8, 5.6, 0.06, 1.0],
		[9.8, 5.6, -0.08, 1.0],
		[11.8, 9.2, 1.48, 1.0],
		[2.2, 11.8, 1.52, 0.95],
		[27.6, 15.4, 0.15, 1.0],
	]:
		_place_scene(village, BROKEN_FENCE_SCENE, "BrokenFence", _p(fc[0], fc[1]), fc[2], fc[3])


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


# =====================================================================
# Đại Kim Tự Tháp Cổ Đại 3 Phòng (30 m × 20 m, Cutaway Mái Đá + Điều chỉnh Camera)
# =====================================================================

func _build_pyramid_complex() -> void:
	# Tâm Đại Kim Tự Tháp tại ô (cx = 44.5, cz = 8.0) trên mặt đất h=2 (y = 5.0 m).
	# Kích thước lòng kim tự tháp: rộng 30 m (x: -15..+15), sâu 20 m (z: -10..+10), chia thành 3 phòng rõ rệt:
	# - Phòng 1 (Nam - Giữa): Tiền Sảnh Hộ Vệ & Hành Lang Bẫy Chông (x: -6.2..+6.2, z: -0.5..+10.0)
	# - Phòng 2 (Tây): Mật Thất Kho Báu Hoàng Gia (x: -15.0..-6.2, z: -10.0..+10.0)
	# - Phòng 3 (Bắc & Đông): Đại Điện Hầm Mộ Pharaoh & Điện Thờ Anubis (x: -6.2..+15.0, z: -10.0..-0.5 & x: +6.2..+15.0)
	var pyr := _group(_root, "PyramidComplex")
	var base_y := _y(2)
	var center := Vector3(44.5 * CELL, base_y, 8.0 * CELL)
	pyr.position = center

	var m_sandstone := _mat("pyr_stone", Color(0.82, 0.65, 0.38))
	var m_sandstone_dark := _mat("pyr_stone_dark", Color(0.64, 0.48, 0.25))
	var m_floor := _mat("pyr_floor", Color(0.56, 0.42, 0.24))
	var m_carpet := _mat("pyr_carpet", Color(0.76, 0.56, 0.26))
	var m_gold := _mat("pyr_gold", Color(0.96, 0.78, 0.24))
	var m_cyan := _mat("pyr_cyan", Color(0.22, 0.85, 0.80), true)

	# 1. Khung kiến trúc cố định (Sàn đá + Tường bao + Tường ngăn 3 Phòng + Cổng Đại Điện)
	var struct := StaticBody3D.new()
	struct.name = "PermanentStructure"
	_add(pyr, struct)

	# Sàn đá cổ đại toàn bộ 3 phòng (30 × 20 m) + thảm hoàng gia nối qua 3 phòng
	_add(struct, _mesh_node("FloorSlab", _box(Vector3(30.0, 0.14, 20.0)), m_floor, Vector3(0, 0.07, 0)))
	_add(struct, _mesh_node("MainHallRunner", _box(Vector3(4.2, 0.16, 18.4)), m_carpet, Vector3(0, 0.08, 0.4)))
	_add(struct, _mesh_node("CrossRoomsRunner", _box(Vector3(24.0, 0.16, 3.0)), m_carpet, Vector3(0, 0.08, 4.8)))
	_add(struct, _mesh_node("TreasuryPlatform", _box(Vector3(5.6, 0.24, 6.8)), m_sandstone_dark, Vector3(-10.8, 0.12, -3.5)))
	_add(struct, _mesh_node("TreasuryGoldTrim", _box(Vector3(5.8, 0.08, 7.0)), m_gold, Vector3(-10.8, 0.24, -3.5)))
	_add(struct, _mesh_node("AltarDais", _box(Vector3(9.2, 0.34, 4.8)), m_sandstone_dark, Vector3(1.5, 0.17, -6.8)))
	_add(struct, _mesh_node("AltarGoldTrim", _box(Vector3(9.5, 0.10, 5.1)), m_gold, Vector3(1.5, 0.34, -6.8)))

	# Tường Bắc (cao 5.0 m) + dải phù điêu vàng ngọc lam
	_add_wall_segment(struct, "NorthWall", Vector3(0, 2.5, -9.6), Vector3(30.4, 5.0, 1.0), m_sandstone_dark)
	_add(struct, _mesh_node("NorthFriezeGold", _box(Vector3(29.6, 0.42, 1.06)), m_gold, Vector3(0, 3.9, -9.6)))
	_add(struct, _mesh_node("NorthFriezeCyan", _box(Vector3(29.6, 0.22, 1.10)), m_cyan, Vector3(0, 3.2, -9.6)))

	# Tường Tây & Tường Đông bao ngoài (cao 4.8 m)
	_add_wall_segment(struct, "WestWall", Vector3(-14.7, 2.4, 0.0), Vector3(1.0, 4.8, 20.0), m_sandstone)
	_add(struct, _mesh_node("WestFriezeGold", _box(Vector3(1.06, 0.36, 19.4)), m_gold, Vector3(-14.7, 3.7, 0.0)))
	_add_wall_segment(struct, "EastWall", Vector3(14.7, 2.4, 0.0), Vector3(1.0, 4.8, 20.0), m_sandstone)
	_add(struct, _mesh_node("EastFriezeGold", _box(Vector3(1.06, 0.36, 19.4)), m_gold, Vector3(14.7, 3.7, 0.0)))

	# Tường mặt Nam bao ngoài: Chân tường thấp 1.15 m cố định (chặn người chơi nhưng KHÔNG che camera 45°)
	# Chừa cổng Đại Điện rộng 4.8 m ở chính giữa (x: -2.4 .. +2.4)
	_add_wall_segment(struct, "SouthLowWallW", Vector3(-8.8, 0.58, 9.6), Vector3(12.8, 1.16, 1.0), m_sandstone, Vector3(12.8, 4.8, 1.0), Vector3(-8.8, 2.4, 9.6))
	_add_wall_segment(struct, "SouthLowWallE", Vector3(8.8, 0.58, 9.6), Vector3(12.8, 1.16, 1.0), m_sandstone, Vector3(12.8, 4.8, 1.0), Vector3(8.8, 2.4, 9.6))
	_add_wall_segment(struct, "PortalBaseW", Vector3(-2.8, 0.85, 10.4), Vector3(1.3, 1.7, 1.4), m_gold)
	_add_wall_segment(struct, "PortalBaseE", Vector3(2.8, 0.85, 10.4), Vector3(1.3, 1.7, 1.4), m_gold)

	# --- TƯỜNG NGĂN NỘI THẤT CHIA KIM TỰ THÁP THÀNH 3 PHÒNG ---
	# A) Tường dọc ngăn Phòng 1 (Tiền Sảnh) & Phòng 2 (Mật Thất Kho Báu Tây) tại x = -6.2:
	#    Chừa Cổng Thông Phòng Tây rộng 3.8 m tại z = 4.8 (z: 2.9 .. 6.7) và Cổng Phụ Tây Bắc tại z = -5.0 (z: -6.8 .. -3.2)
	_add_wall_segment(struct, "WestRoomWall_S", Vector3(-6.2, 1.5, 8.1), Vector3(0.85, 3.0, 2.8), m_sandstone_dark)
	_add_wall_segment(struct, "WestRoomWall_M", Vector3(-6.2, 1.5, -0.15), Vector3(0.85, 3.0, 6.1), m_sandstone_dark)
	_add_wall_segment(struct, "WestRoomWall_N", Vector3(-6.2, 1.5, -8.2), Vector3(0.85, 3.0, 2.8), m_sandstone_dark)
	_add(struct, _mesh_node("WestDoorTrimS", _box(Vector3(0.95, 0.22, 2.8)), m_gold, Vector3(-6.2, 3.05, 8.1)))
	_add(struct, _mesh_node("WestDoorTrimM", _box(Vector3(0.95, 0.22, 6.1)), m_gold, Vector3(-6.2, 3.05, -0.15)))

	# B) Tường dọc ngăn Phòng 1 (Tiền Sảnh) & Cánh Đông Phòng 3 (Điện Thờ Anubis) tại x = +6.2 (z: -0.5 .. +9.5):
	#    Chừa Cổng Thông Phòng Đông rộng 3.8 m tại z = 4.8 (z: 2.9 .. 6.7)
	_add_wall_segment(struct, "EastRoomWall_S", Vector3(6.2, 1.5, 8.1), Vector3(0.85, 3.0, 2.8), m_sandstone_dark)
	_add_wall_segment(struct, "EastRoomWall_M", Vector3(6.2, 1.5, 1.2), Vector3(0.85, 3.0, 3.4), m_sandstone_dark)
	_add(struct, _mesh_node("EastDoorTrimS", _box(Vector3(0.95, 0.22, 2.8)), m_gold, Vector3(6.2, 3.05, 8.1)))
	_add(struct, _mesh_node("EastDoorTrimM", _box(Vector3(0.95, 0.22, 3.4)), m_gold, Vector3(6.2, 3.05, 1.2)))

	# C) Tường ngang ngăn Tiền Sảnh (Phòng 1) với Đại Điện Hầm Mộ Pharaoh (Phòng 3) tại z = -0.5:
	#    Chân tường cao 1.35 m viền vàng (va chạm cao 4.5 m) để không che Foxy khi đi ở Phòng 3 phía Bắc!
	#    Chừa Cổng Hoàng Gia rộng 4.6 m ở chính giữa (x: -2.3 .. +2.3)
	_add_wall_segment(struct, "SanctumWallW", Vector3(-4.25, 0.68, -0.5), Vector3(3.9, 1.36, 0.9), m_sandstone_dark, Vector3(3.9, 4.5, 0.9), Vector3(-4.25, 2.25, -0.5))
	_add_wall_segment(struct, "SanctumWallE", Vector3(4.25, 0.68, -0.5), Vector3(3.9, 1.36, 0.9), m_sandstone_dark, Vector3(3.9, 4.5, 0.9), Vector3(4.25, 2.25, -0.5))
	_add(struct, _mesh_node("SanctumTrimW", _box(Vector3(3.95, 0.14, 0.96)), m_gold, Vector3(-4.25, 1.40, -0.5)))
	_add(struct, _mesh_node("SanctumTrimE", _box(Vector3(3.95, 0.14, 0.96)), m_gold, Vector3(4.25, 1.40, -0.5)))
	_add_wall_segment(struct, "SanctumPortalPostW", Vector3(-2.4, 1.1, -0.5), Vector3(0.75, 2.2, 1.1), m_gold)
	_add_wall_segment(struct, "SanctumPortalPostE", Vector3(2.4, 1.1, -0.5), Vector3(0.75, 2.2, 1.1), m_gold)

	# 2. Phần mái bậc thang Đại Kim Tự Tháp 7 tầng & Tường trên mặt Nam (`RoofShell` - tự động ẩn khi Foxy vào trong!)
	var roof := _group(pyr, "RoofShell")
	var roof_pieces := [
		["SouthUpperW", Vector3(-8.8, 3.0, 9.6), Vector3(12.8, 3.7, 1.0), m_sandstone],
		["SouthUpperE", Vector3(8.8, 3.0, 9.6), Vector3(12.8, 3.7, 1.0), m_sandstone],
		["PortalPillarTopW", Vector3(-2.8, 3.2, 10.4), Vector3(1.2, 3.0, 1.3), m_sandstone_dark],
		["PortalPillarTopE", Vector3(2.8, 3.2, 10.4), Vector3(1.2, 3.0, 1.3), m_sandstone_dark],
		["PortalLintel", Vector3(0.0, 5.05, 10.4), Vector3(7.6, 0.85, 1.5), m_gold],
		["PortalCrest", Vector3(0.0, 5.60, 10.45), Vector3(4.0, 0.45, 1.55), m_cyan],
		# 7 tầng bậc thang đá sa thạch khổng lồ thu nhỏ dần lên đỉnh
		["PyramidTier1", Vector3(0.0, 5.5, 0.0), Vector3(29.6, 1.5, 19.6), m_sandstone],
		["PyramidTier2", Vector3(0.0, 7.0, 0.0), Vector3(25.2, 1.5, 16.6), m_sandstone_dark],
		["PyramidTier3", Vector3(0.0, 8.5, 0.0), Vector3(20.8, 1.5, 13.6), m_sandstone],
		["PyramidTier4", Vector3(0.0, 10.0, 0.0), Vector3(16.4, 1.5, 10.6), m_sandstone_dark],
		["PyramidTier5", Vector3(0.0, 11.5, 0.0), Vector3(12.0, 1.4, 7.8), m_sandstone],
		["PyramidTier6", Vector3(0.0, 12.9, 0.0), Vector3(7.6, 1.3, 5.0), m_sandstone_dark],
		["PyramidTier7", Vector3(0.0, 14.1, 0.0), Vector3(4.2, 1.1, 2.8), m_gold],
	]
	for rp in roof_pieces:
		var mi := _mesh_node(rp[0], _box(rp[2]), rp[3], rp[1])
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_add(roof, mi)

	var cap_mesh := CylinderMesh.new()
	cap_mesh.top_radius = 0.06
	cap_mesh.bottom_radius = 1.8
	cap_mesh.height = 2.0
	cap_mesh.radial_segments = 4
	var cap := _mesh_node("GoldenCapstone", cap_mesh, m_gold, Vector3(0, 15.6, 0), Vector3(0, PI * 0.25, 0))
	cap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add(roof, cap)

	# 3. Các vật thể bên ngoài Cổng Đại Kim Tự Tháp (2 Tượng Thần Anubis Lớn + 2 Đuốc Lửa)
	var ext_props := _group(pyr, "ExteriorProps")
	_place_scene(ext_props, PYRAMID_STATUE_SCENE, "GateGuardianW", Vector3(-5.2, 0.0, 11.6), 0.0, 1.25)
	_place_scene(ext_props, PYRAMID_STATUE_SCENE, "GateGuardianE", Vector3(5.2, 0.0, 11.6), 0.0, 1.25)
	_place_scene(ext_props, PYRAMID_TORCH_SCENE, "GateTorchW", Vector3(-3.1, 0.0, 11.8), 0.0, 1.15)
	_place_scene(ext_props, PYRAMID_TORCH_SCENE, "GateTorchE", Vector3(3.1, 0.0, 11.8), 0.0, 1.15)

	# 4. Các vật thể bên trong 3 Phòng Kim Tự Tháp
	var in_props := _group(pyr, "InteriorProps")

	# --- PHÒNG 3: ĐẠI ĐIỆN HẦM MỘ PHARAOH (Bắc) & ĐIỆN THỜ ANUBIS (Đông) ---
	_place_scene(in_props, PYRAMID_SARCOPHAGUS_SCENE, "PharaohSarcophagus", Vector3(1.5, 0.34, -7.2), PI * 0.5, 1.32)
	_place_scene(in_props, PYRAMID_STATUE_SCENE, "AltarGuardianW", Vector3(-3.8, 0.14, -7.2), 0.0, 1.20)
	_place_scene(in_props, PYRAMID_STATUE_SCENE, "AltarGuardianE", Vector3(6.8, 0.14, -7.2), 0.0, 1.20)
	_place_scene(in_props, PYRAMID_STATUE_SCENE, "EastShrineAnubis", Vector3(11.8, 0.14, 1.5), -PI * 0.5, 1.18)

	# Rương Kho Báu Hoàng Gia ở Phòng 3 (chính điện) + 2 Rương Kho Báu ở Phòng 2 (Mật Thất Kho Báu Tây)
	_place_scene(in_props, PYRAMID_CHEST_SCENE, "RoyalTreasureChest", Vector3(0.0, 0.14, -3.4), 0.0, 1.20)
	_place_scene(in_props, PYRAMID_CHEST_SCENE, "WestTreasureChest1", Vector3(-11.2, 0.24, -4.8), PI * 0.5, 1.18)
	_place_scene(in_props, PYRAMID_CHEST_SCENE, "WestTreasureChest2", Vector3(-11.2, 0.24, -1.8), PI * 0.5, 1.18)
	_place_scene(in_props, PYRAMID_CHEST_SCENE, "EastShrineChest", Vector3(11.8, 0.14, 7.2), -PI * 0.5, 1.15)

	# 10 Đuốc lửa thắp sáng cả 3 phòng Kim Tự Tháp
	for tp in [
		Vector3(-4.8, 0.14, 7.8),   # Phòng 1 (Tiền sảnh)
		Vector3(4.8, 0.14, 7.8),
		Vector3(-4.8, 0.14, 1.8),
		Vector3(4.8, 0.14, 1.8),
		Vector3(-13.2, 0.14, 6.8),  # Phòng 2 (Mật thất Kho báu Tây)
		Vector3(-13.2, 0.14, -6.8),
		Vector3(-1.8, 0.34, -8.2),  # Phòng 3 (Đại điện Pharaoh Bắc)
		Vector3(4.8, 0.34, -8.2),
		Vector3(13.2, 0.14, -6.8),  # Phòng 3 (Điện thờ Đông)
		Vector3(13.2, 0.14, 6.8),
	]:
		_place_scene(in_props, PYRAMID_TORCH_SCENE, "InteriorTorch", tp, 0.0, 1.12)

	# 6 Cột đá cổ đại trong 3 phòng
	for pp in [
		Vector3(-3.8, 0.14, 6.2),
		Vector3(3.8, 0.14, 6.2),
		Vector3(-3.8, 0.14, -3.5),
		Vector3(4.2, 0.14, -3.5),
		Vector3(-10.2, 0.14, 2.2),
		Vector3(10.2, 0.14, -2.5),
	]:
		_place_scene(in_props, RUIN_PILLAR_SCENE, "HallPillar", pp, 0.0, 1.05)

	# 8 Bẫy chông sàn phân bố ở Phòng 1 (Tiền sảnh), Phòng 2 (Kho báu) và Phòng 3 (Điện Đông)
	var trap_configs := [
		[Vector3(-1.2, 0.14, 6.2), 0.0],   # Phòng 1
		[Vector3(1.2, 0.14, 6.2), 0.8],
		[Vector3(-1.2, 0.14, 2.6), 1.6],
		[Vector3(1.2, 0.14, 2.6), 0.4],
		[Vector3(-8.8, 0.14, 4.8), 1.1],   # Phòng 2 (canh lối vào kho báu Tây)
		[Vector3(-8.8, 0.14, -3.2), 0.3],
		[Vector3(8.8, 0.14, 4.8), 0.7],    # Phòng 3 (cánh Đông)
		[Vector3(9.6, 0.14, 1.5), 1.5],
	]
	for tc in trap_configs:
		var tr := _place_scene(in_props, PYRAMID_TRAP_SCENE, "SpikeTrap", tc[0], 0.0, 1.05)
		tr.set("phase_offset", tc[1])

	# 5 Bộ xương nhà thám hiểm / xác chết cổ đại rải rác trong 3 phòng
	_place_scene(in_props, PYRAMID_SKELETON_SCENE, "ExplorerSkeleton1", Vector3(-4.2, 0.14, 8.2), 0.45, 1.15)
	_place_scene(in_props, PYRAMID_SKELETON_SCENE, "ExplorerSkeleton2", Vector3(4.2, 0.14, 3.8), -0.85, 1.15)
	_place_scene(in_props, PYRAMID_SKELETON_SCENE, "ExplorerSkeleton3", Vector3(-12.5, 0.14, 4.2), 1.25, 1.15)
	_place_scene(in_props, PYRAMID_SKELETON_SCENE, "ExplorerSkeleton4", Vector3(-8.8, 0.14, -7.4), 0.65, 1.15)
	_place_scene(in_props, PYRAMID_SKELETON_SCENE, "ExplorerSkeleton5", Vector3(11.4, 0.14, 4.6), -1.15, 1.15)

	# 6 Cụm bình gốm cổ Canopic ở các góc của 3 phòng
	for jp in [
		[Vector3(-13.4, 0.14, 8.2), 0.2],
		[Vector3(-13.4, 0.14, -8.2), 1.5],
		[Vector3(-4.8, 0.14, -8.2), 2.1],
		[Vector3(13.2, 0.14, -8.2), 2.4],
		[Vector3(13.2, 0.14, 8.2), 0.8],
		[Vector3(8.2, 0.14, 8.2), 1.2],
	]:
		_place_scene(in_props, PYRAMID_JARS_SCENE, "CanopicJars", jp[0], jp[1], 1.15)

	# 5. Vùng kích hoạt Cutaway & Điều chỉnh Camera bao trùm toàn bộ 3 phòng Kim Tự Tháp
	var zone := _area("PyramidInteriorZone", S_PYRAMID_ZONE, Vector3(29.2, 6.0, 19.8))
	zone.position = Vector3(0.0, 3.0, 0.2)
	zone.set("indoor_cam_pos", Vector3(0.0, 24.0, 24.0))
	zone.set("indoor_cam_fov", 26.0)
	_add(pyr, zone)
	zone.set("roof_shell_path", zone.get_path_to(roof))
	zone.set("interior_lights_path", zone.get_path_to(in_props))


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


# =====================================================================
# Thành phần Gameplay & Tương tác trong màn thử nghiệm Sa Mạc
# =====================================================================

func _build_gameplay() -> Node3D:
	var gp := _group(_root, "Gameplay")

	var spawn := Marker3D.new()
	spawn.name = "SpawnPoint"
	spawn.position = _p(5.5, 11.0, 0.5)
	_add(gp, spawn)

	_hint(gp, 6.5, 10.5, "Thung lũng Sa Mạc 3D · WASD di chuyển, Space nhảy, Shift lướt, Q tạo Echo, U đổi Ngày/Đêm, F bật Đèn đảo nghịch.")
	_hint(gp, 11.5, 10.5, "Ốc Đảo Xanh · Ban ngày Hoa Xương Rồng nở làm bệ nhảy qua đảo giữa hồ; ban đêm Cầu Ánh Trăng hiện ra.")
	_hint(gp, 23.5, 10.5, "Hẻm Đá Sa Thạch · Leo bậc thang lên Đền Cổ phía Bắc hoặc đi theo đại lộ phía Đông để vào Đại Kim Tự Tháp 3 Phòng!")
	_hint(gp, 44.5, 14.2, "Cổng Đại Kim Tự Tháp 3 Phòng · Bước qua cổng để vào Tiền Sảnh (Phòng 1), Mật Thất Kho Báu (Phòng 2 bên Tây) và Đại Điện Pharaoh (Phòng 3 phía Bắc & Đông). Quất đuôi (J) mở rương!")

	var lotus_ps: PackedScene = load(LOTUS_SCENE)
	for coord in [[13.2, 10.5], [18.8, 10.5]]:
		var pad: Node3D = lotus_ps.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
		pad.name = "OasisLotus_%d" % int(coord[0])
		pad.position = Vector3(coord[0] * CELL, _y(1) - 1.35 + 0.35, coord[1] * CELL)
		_add(gp, pad)

	_moon_bridge(gp, "OasisMoonBridge", Vector3(16.0 * CELL, _y(1) - 0.2, 13.0 * CELL), Vector3(10.0, 0.4, 2.4))
	_sun_flower(gp, "DesertSunFlower", Vector3(26.5 * CELL, _y(2), 5.5 * CELL), 1.8)

	# 3 Hạt mầm sưu tầm (Thềm Tây Bắc, Đảo Ốc Đảo, và Bên trong Đại Điện Pharaoh!)
	_add(gp, load(S_SEED).make("DesertSeed1", _p(7.0, 4.2)))
	_add(gp, load(S_SEED).make("DesertSeed2", _p(16.0, 10.8)))
	_add(gp, load(S_SEED).make("PyramidSeed3", Vector3(44.5 * CELL, _y(2) + 0.4, 5.2 * CELL)))

	# Checkpoint 1 ở Hẻm Đá & Checkpoint 2 trước cổng Đại Kim Tự Tháp
	_make_checkpoint(gp, "Checkpoint1", _p(23.5, 10.5, 2.0))
	_make_checkpoint(gp, "Checkpoint2_Pyramid", _p(39.0, 14.0, 2.0))

	# Đích màn chơi (LevelGoal) ở giữa Đền Cổ Sa Mạc (h=4)
	var goal := _area("DesertTempleGoal", S_GOAL, Vector3(4, 4, 4))
	goal.position = _p(30.5, 4.5, 2.0)
	_add(gp, goal)
	var core_mesh := SphereMesh.new()
	core_mesh.radius = 0.75
	core_mesh.height = 1.5
	_add(goal, _mesh_node("OasisCore", core_mesh, _mat("goal_core", Color(0.35, 0.95, 0.85), true), Vector3(0, -0.5, 0)))

	var kill := _area("KillZone", S_KILL, Vector3((_w + MARGIN * 2) * CELL, 1.5, (_d + MARGIN * 2) * CELL))
	kill.position = Vector3(_w, _y(BASE_LEVEL) + 0.5, _d)
	_add(gp, kill)

	return gp


func _make_checkpoint(parent: Node, n: String, pos: Vector3) -> void:
	var cp := _area(n, S_CHECKPOINT, Vector3(3, 4, 3))
	cp.position = pos
	_add(parent, cp)
	var stone_mesh := CylinderMesh.new()
	stone_mesh.top_radius = 0.3
	stone_mesh.bottom_radius = 0.45
	stone_mesh.height = 1.2
	var stone_mat := StandardMaterial3D.new()
	stone_mat.albedo_color = Color(0.76, 0.58, 0.34)
	stone_mesh.material = stone_mat
	var stone := _mesh_node("Stone", stone_mesh, null, Vector3(0, -1.4, 0))
	_add(cp, stone)
	cp.set("stone", stone)


func _sun_flower(parent: Node, n: String, pos: Vector3, stem: float) -> void:
	var b := Node3D.new()
	b.name = n
	b.set_script(load(S_DNBLOCK))
	b.set("active_time", 0)
	b.position = pos
	var vis := Node3D.new()
	vis.name = "Visual"
	b.add_child(vis)
	_add(parent, b)

	if stem > 0.0:
		var stem_mesh := CylinderMesh.new()
		stem_mesh.top_radius = 0.22
		stem_mesh.bottom_radius = 0.26
		stem_mesh.height = stem
		var smat := StandardMaterial3D.new()
		smat.albedo_color = Color(0.20, 0.65, 0.30)
		_add(vis, _mesh_node("Stem", stem_mesh, smat, Vector3(0, stem * 0.5, 0)))

	var petal_mesh := CylinderMesh.new()
	petal_mesh.top_radius = 1.3
	petal_mesh.bottom_radius = 1.1
	petal_mesh.height = 0.3
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color(0.98, 0.76, 0.22)
	_add(vis, _mesh_node("Petals", petal_mesh, pmat, Vector3(0, stem - 0.15, 0)))

	var body := StaticBody3D.new()
	body.name = "Body"
	_add(b, body)
	var cs := CollisionShape3D.new()
	cs.name = "Shape"
	var cyl := CylinderShape3D.new()
	cyl.radius = 1.3
	cyl.height = 0.3
	cs.shape = cyl
	cs.position = Vector3(0, stem - 0.15, 0)
	_add(body, cs)


func _moon_bridge(parent: Node, n: String, center: Vector3, size: Vector3) -> void:
	var b := Node3D.new()
	b.name = n
	b.set_script(load(S_DNBLOCK))
	b.set("active_time", 1)
	b.position = center
	var vis := Node3D.new()
	vis.name = "Visual"
	b.add_child(vis)
	_add(parent, b)

	var mmat := StandardMaterial3D.new()
	mmat.albedo_color = Color(0.50, 0.72, 1.0)
	_add(vis, _mesh_node("Planks", _box(size), mmat, Vector3.ZERO))

	var body := StaticBody3D.new()
	body.name = "Body"
	_add(b, body)
	var cs := CollisionShape3D.new()
	cs.name = "Shape"
	cs.shape = _box_shape(size)
	_add(body, cs)


func _hint(parent: Node, cx: float, cz: float, text: String) -> void:
	var h := _area("Hint_%d_%d" % [int(cx), int(cz)], S_HINT, Vector3(4, 4, 4))
	h.position = _p(cx, cz, 2.0)
	h.set("text", text)
	_add(parent, h)
	var sm := CylinderMesh.new()
	sm.top_radius = 0.25
	sm.bottom_radius = 0.45
	sm.height = 1.2
	_add(h, _mesh_node("Stone", sm, _mat("hintstone", Color(0.95, 0.78, 0.38), true), Vector3(0, -1.4, 0)))


# =====================================================================
# Hàm hỗ trợ
# =====================================================================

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
		m.emission_energy_multiplier = 0.55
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
