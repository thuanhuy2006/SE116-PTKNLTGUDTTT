class_name ForestRegionBuilder
extends RefCounted

## Dựng màn hoàn chỉnh khu Rừng (bản 2: rừng rậm nhiều tầng) ra levels/forest/forest_region.tscn.
## Chạy bằng tools/build_forest_region.gd (File → Run trong Script Editor).
##
## Bản đồ: MAP – mỗi ký tự là 1 ô 2 × 2 m. Hàng = trục z (bắc → nam), cột = trục x (tây → đông).
##   0-9, a-g : độ cao (a = 10 ... g = 16). Mặt đất độ cao h nằm ở y = 2h + 1 (m).
##   T        : rừng cây rậm (không đi qua được, cây cao ~9 m, có va chạm cao 16 m).
##   R        : vực sâu (rơi xuống là về checkpoint).
##   W        : nước (ao / suối) – mực nước theo WATER.
##   S        : bậc thang đi lên phía bắc (độ cao thấp ghi trong STAIRS).
## Bản đồ được giữ đúng như bản thiết kế đã duyệt (design_map_v2.png).
## Vị trí vật thể trong các hàm _section_* tính theo tọa độ ô (cx, cz) – (cx + 0.5) là tâm ô.
## Đổi chiều tầng: Bìa rừng (h0–2) → Rừng sâu (h6) → Suối sen (h8) → Cổ thụ (h10 → h13 → h16).

const OUTPUT := "res://levels/forest/forest_region.tscn"

const TERRAIN_LIB := "res://assets/meshlib/forest_library.meshlib"
const PLAYER_SCENE := "res://entities/player/player.tscn"
const SEA_SCENE := "res://entities/objects/sea_water.tscn"
const LOTUS_SCENE := "res://entities/objects/day_night_objects/lotus.tscn"
const TREE_SCENE := "res://entities/objects/trees/forest_tree.tscn"
const PINE_MESH := "res://assets/models/trees/pine_mesh.tres"
const SHRUB_MESH := "res://assets/models/trees/shrub_mesh.tres"

const S_LEVEL := "res://scripts/level.gd"
const S_CYCLE := "res://scripts/day_night_cylce.gd"
const S_CHECKPOINT := "res://components/checkpoint.gd"
const S_KILL := "res://components/kill_zone.gd"
const S_GOAL := "res://components/level_goal.gd"
const S_SWITCH := "res://components/puzzle/pressure_switch.gd"
const S_GATE := "res://components/puzzle/root_gate.gd"
const S_BELL := "res://components/puzzle/bell.gd"
const S_BELLS := "res://components/puzzle/bell_puzzle.gd"
const S_WHEEL := "res://components/puzzle/water_wheel.gd"
const S_LIFT := "res://components/puzzle/lift_platform.gd"
const S_DNBLOCK := "res://components/puzzle/day_night_block.gd"
const S_HAZARD := "res://components/puzzle/hazard_zone.gd"
const S_HINT := "res://components/puzzle/hint_stone.gd"
const S_CRYSTAL := "res://components/puzzle/crystal_beam.gd"
const S_CHASER := "res://entities/enemies/chaser_enemy.gd"
const S_HEDGEHOG := "res://entities/enemies/hedgehog.gd"
const S_BOSS := "res://entities/bosses/thorn_parasite.gd"
const S_HUD_HOST := "res://ui/hud/hud_host.gd"
const HUD_SCENE := "res://ui/hud/game_hud.tscn"
const S_VINE := "res://entities/objects/day_night_objects/climb_vine.gd"
const S_THORN := "res://entities/objects/day_night_objects/thorn_vine.gd"
const S_BEETLE := "res://entities/enemies/thorn_beetle.gd"
const S_SPIDER := "res://entities/enemies/hanging_spider.gd"
const S_SPORE := "res://components/hazards/spore_mushroom.gd"
const S_LOGS := "res://components/hazards/rolling_log_spawner.gd"
const S_BOUNCE := "res://components/hazards/bounce_mushroom.gd"
const S_CRUMBLE := "res://components/hazards/crumble_bridge.gd"
const S_BOULDER := "res://components/hazards/push_boulder.gd"
const S_BRAMBLE := "res://components/hazards/bramble_bush.gd"
const S_SEED := "res://components/collectible_seed.gd"
const S_FIREFLY := "res://components/fireflies.gd"

const CELL := 2.0
const BASE_LEVEL := -3
## Lề rừng trang trí quanh bản đồ (ô)
const MARGIN := 5
const RAVINE_H := -2

## Ô "9" ở hàng 21–22 (cột 13–17): bậc đệm phía bắc khối đá đỉnh vách 7b (độ cao 10),
## để khối đá không che Foxy khi đứng ở khu Câu 8 ngay phía bắc nó (camera chéo 45°).
const MAP: Array[String] = [
	"TTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTT",
	"TTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTT",
	"TTTgggggggggggggggggggggggTTTTTTTTTTTTTTTTTTTWWWTTTTTTTTTTTTTTTTTTTTTTTT",
	"TTTgggggggggggggggggggggggddddddddddaaaaaaaaaWWWTTTTTTTTTTaaaaaaaaaaaTTT",
	"TTTgggggggggggggggggggggggddddddddddaaaaaaaaaWWWaaaaaaaaaaaaaaaaaaaaaTTT",
	"TTTgggggggggggggggggggggggddddddddddaaaaaaaaaWWWaaaaaaaaaaaaaaaaaaaaaTTT",
	"TTTgggggggggggggggggggggggddddddddddaaaaaaaaaWWWaaaaaaaaaaaaaaaaaaaaaTTT",
	"TTTgggggggggggggggggggggggddddddddddaaaaaaaaaWWWaaaaaaaaaaaaaaaaaaaaaTTT",
	"TTTgggggggggggggggggggggggddddddddddaaaaaaaaaWWWaaaaaaaaaaaaaaaaaaaaaTTT",
	"TTTgggggggggggggggggggggggddddddddddaaaaaaaaaWWWaaaaaaaaaaaaaaaaaaaaaTTT",
	"TTTgggggggggggggggggggggggddddddddddaaaaaaaaaWWWaaaaaaaaaaaaaaaaaaaaaTTT",
	"TTTgggggggggggggggggggggggddddddddddaaaaaaaaaWWWTTTTTTTTTTaaaaaaaaaaaTTT",
	"TTTgggggggggggggggggggggggTTTTTTTTTTTTTTTTTTTWWWTTTTTTTTTTTTTTTSSSTTTTTT",
	"TTTTTTTTTTggTTTTTTTTTTTTTTTTTTTTTTTTTT888TTTTWWWTTTTTTTTTTTTTTTSSSTTTTTT",
	"TTTTTTTT888888888888888TTTTTTTTTTTTTTT888TTTTWWWTTTTTT8888888888888TTTTT",
	"TTTTTTTT888888888888888888888888888888888WWWWWWWWWWWWW8888888888888TTTTT",
	"TTTTTTTT888888888888888888888888888888888WWWWWWWWWWWWW8888888888888TTTTT",
	"TTTTTTTT888888888888888888888888888888888WWWWWWWWWWWWW8888888888888TTTTT",
	"TTTTTTTT888888888888888888888888888888888WWWWWWWWWWWWW8888888888888TTTTT",
	"TTTTTTTT888888888888888888888888888888888WWWWWWWWWWWWW8888888888888TTTTT",
	"TTTTTTTT888888888888888888888888888888888WWWWWWWWWWWWW8888888888888TTTTT",
	"TTTTTTTT888889999988888888888888888888888WWWWWWWWWWWWW8888888888888TTTTT",
	"TTTTTTTT888889999988888TTTTTTTTTTTTTTTTTTTTTTTTTTTTTTT8888888888888TTTTT",
	"TTTTTTTTTTTTTTaaaTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTT",
	"TTTTTTTTTTTTT66666TTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTT",
	"TTTTTTTTTTTTT66666TTTTTTTTTTTTTTTT666TT66666666TTTTTTTTTTTTTTTTTTTTTTTTT",
	"TTTTTTTTTT666666666666TTTTTTTTTTTT666TT66666666TTTTTTTTTTTTT6666666666TT",
	"TTTTTTTTTT666666666666TTTTTTTTTTTTTT6666666666666666777766666666666666TT",
	"TTTTTTTTTT666666666666TTTT88888TTTTT6666666666666666777766666666666666TT",
	"TTTTTTTTTT666666666666TTTT88888TTT666666666666666666777766666666666666TT",
	"TTTTTTTTTT6666666666666666666666666666666TT666666666777766666666666666TT",
	"TTTTTTTTTT6666666666666666666666666666666TT666666666777766666666666666TT",
	"TTTTTTTTTT6666666666666666666666666666666666666TTTTTTTTTTTTT6666666666TT",
	"TTTTTTTTTT666666666666TTTTTTTTTTTT6666666666666TTTTTTTTTTTTT6666666666TT",
	"TTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTT22222T",
	"TTT222TTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTT22222T",
	"TTT222TTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTT22222T",
	"TTT222TTTTTTTTTT2222222TTTTTTT222222222TTTTTTTTTTTTTTTTTTTTTTTTTTT22222T",
	"TT00000000TTTTTT2222222RRRRRRR222222222TTTTTTTTTTTTT22TTTTTTTTTTTT22222T",
	"TT00000000TTTTTT2222222RRRRRRR222222222RRRRRRRRRRRRR22RRRRRRRRRRRR22222T",
	"TT000000000000002222222RRRRRRR222222222RRRRRRRRRRRRR22RRRRRRRRRRRR22222T",
	"TT000000000000002222222RRRRRRR2222SS222RRRRRRRRRRRRR22RRRRRRRRRRRR22222T",
	"TT000000000000002222222RRRRRRR222111122RRRRRRRRRRRRR22RRRRRRRRRRRR22222T",
	"TT000000000000002222222RRRRRRR222111122TTTTTTTTTTTTT22TTTTTTTTTTTT22222T",
	"TT00000000TTTTTT2222222TTTTTTT222111122TTTTTTTTTTTTTTTTTTTTTTTTTTT22222T",
	"TT00000000TTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTT",
	"TTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTT",
	"TTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTT",
]

## Bậc thang: [cx, cz, độ cao phía nam (thấp)] – mỗi ô lên 1 bậc về phía bắc
const STAIRS := [[34, 41, 1], [35, 41, 1], [63, 13, 8], [64, 13, 8], [65, 13, 8], [63, 12, 9], [64, 12, 9], [65, 12, 9]]

## Mặt nước: [x0, x1, z0, z1, độ cao bờ]. Đáy nước thấp hơn bờ 2 bậc, mặt nước thấp hơn mặt bờ 1,4 m.
const WATER := [
	[41, 53, 13, 21, 8],    # ao sen (kể cả chân thác)
	[45, 47, 2, 12, 10],    # suối trên tầng Cổ thụ
]

const WALL_ROT := {"south": 0, "north": 10, "west": 22, "east": 16}
const CORNER_ROT := {Vector2i(1, 1): 0, Vector2i(-1, 1): 22, Vector2i(-1, -1): 10, Vector2i(1, -1): 16}
const DIRS := {"south": Vector2i(0, 1), "north": Vector2i(0, -1), "west": Vector2i(-1, 0), "east": Vector2i(1, 0)}

const KIND_GROUND := 0
const KIND_TREE := 1
const KIND_RAVINE := 2
const KIND_WATER := 3
const KIND_STAIR := 4

var _w := 0
var _d := 0
var _kind := {}        # Vector2i -> KIND_*
var _h := {}           # Vector2i -> độ cao nền địa hình (đã tính cho cây / vực / nước)
var _rng := RandomNumberGenerator.new()
var _terrain: GridMap
var _terrain2: GridMap   # mặt vách thứ hai ở góc lõm (một ô GridMap chỉ chứa 1 mảnh)
var _lib: MeshLibrary
var _root: Node3D
var _mats := {}
var _gp: Node3D


func build(output := OUTPUT, overwrite := false) -> Error:
	if FileAccess.file_exists(output) and not overwrite:
		push_error("%s đã tồn tại. Đặt OVERWRITE = true trong build_forest_region.gd để ghi đè." % output)
		return ERR_ALREADY_EXISTS
	_rng.seed = 2207
	save_tree_meshes()
	_parse()

	_root = Node3D.new()
	_root.name = "ForestRegion"
	_root.set_script(load(S_LEVEL))

	_build_environment()
	_build_terrain()
	_build_trees()
	_build_water()
	_gp = _group(_root, "Gameplay")
	_build_checkpoints()
	_section_bia_rung()
	_section_rung_sau()
	_section_suoi_sen()
	_section_co_thu()
	_section_boss()
	_section_decor()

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

	var spawn := Marker3D.new()
	spawn.name = "SpawnPoint"
	spawn.position = _p(5, 42, 0.5)
	_add(_gp, spawn)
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

	DirAccess.make_dir_recursive_absolute(output.get_base_dir())
	var packed := PackedScene.new()
	var err := packed.pack(_root)
	if err == OK:
		err = ResourceSaver.save(packed, output)
	_root.free()
	if err != OK:
		push_error("Lưu %s thất bại: %s" % [output, error_string(err)])
		return err
	print("Đã dựng %s (%d x %d ô)" % [output, _w, _d])
	return OK


# =====================================================================
# Đọc bản đồ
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
				"T": _kind[c] = KIND_TREE
				"R": _kind[c] = KIND_RAVINE
				"W": _kind[c] = KIND_WATER
				"S":
					_kind[c] = KIND_STAIR
					_h[c] = stair_low.get(c, 0)
				_:
					_kind[c] = KIND_GROUND
					_h[c] = "0123456789abcdefg".find(ch)
	# Nền dưới cây = độ cao ô đi được gần nhất (loang BFS)
	var q: Array[Vector2i] = []
	for c in _kind:
		if _kind[c] == KIND_GROUND or _kind[c] == KIND_STAIR:
			q.append(c)
	var i := 0
	while i < q.size():
		var c: Vector2i = q[i]
		i += 1
		for dd: Vector2i in DIRS.values():
			var n := c + dd
			if _kind.get(n, -1) == KIND_TREE and not _h.has(n):
				_h[n] = _h[c] + (1 if _kind[c] == KIND_STAIR else 0)
				q.append(n)
	for c in _kind:
		if _kind[c] == KIND_RAVINE:
			_h[c] = RAVINE_H
		elif _kind[c] == KIND_WATER:
			_h[c] = _water_bank(c) - 2
		elif not _h.has(c):
			_h[c] = 0


func _water_bank(c: Vector2i) -> int:
	for w in WATER:
		if c.x >= w[0] and c.x <= w[1] and c.y >= w[2] and c.y <= w[3]:
			return w[4]
	return 0


func _height(x: int, z: int) -> int:
	var c := Vector2i(x, z)
	if not _h.has(c):
		return BASE_LEVEL - 1
	return _h[c]


## Độ cao mặt đất (m) của ô
func _floor_y(cx: float, cz: float) -> float:
	var c := Vector2i(floori(cx), floori(cz))
	var h: int = _h.get(c, 0)
	return h * CELL + 1.0


## Điểm trong thế giới theo tọa độ ô, đặt trên mặt đất của ô đó (+dy)
func _p(cx: float, cz: float, dy := 0.0) -> Vector3:
	return Vector3(cx * CELL, _floor_y(cx, cz) + dy, cz * CELL)


func _y(h: int) -> float:
	return h * CELL + 1.0


# =====================================================================
# Địa hình
# =====================================================================

func _build_terrain() -> void:
	_lib = load(TERRAIN_LIB)
	_terrain = _new_gridmap("Terrain")
	_terrain2 = _new_gridmap("TerrainInnerWalls")
	for s in STAIRS:
		_set_cell(_terrain, Vector3i(s[0], s[2] + 1, s[1]), "stair_small_left" if s[0] % 2 == 0 else "stair_small_right", 0, true)
	for c: Vector2i in _kind:
		var h: int = _h[c]
		var floor_item := _pick(["floor_ground_0", "floor_ground_1", "floor_ground_2", "floor_ground_3"], [70, 10, 10, 10])
		_set_cell(_terrain, Vector3i(c.x, h, c.y), floor_item, 0, true)
	for c: Vector2i in _kind:
		_walls(c.x, c.y, _h[c])
	for c: Vector2i in _kind:
		_corners(c.x, c.y, _h[c])
	# Nền sâu bên dưới (nhìn qua vực / mép bản đồ)
	var under := _mesh_node("Underground", _box(Vector3((_w + MARGIN * 2) * CELL + 60, 1, (_d + MARGIN * 2) * CELL + 60)),
		_mat("underground", Color(0.12, 0.2, 0.16)), Vector3(_w, BASE_LEVEL * CELL - 1.0, _d))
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
			elif _is_stair(Vector2i(pos.x, pos.z)) and y == _h[Vector2i(pos.x, pos.z)] + 1:
				continue
			else:
				_set_cell(_terrain2, pos, item, WALL_ROT[dn])


func _is_stair(c: Vector2i) -> bool:
	return _kind.get(c, -1) == KIND_STAIR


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
# Rừng cây rậm: mỗi ô cây là một instance của entities/objects/trees/forest_tree.tscn
# (hình + hộp va chạm 2 × 16 × 2 m), gom dưới node "Forest"
# =====================================================================

func _build_trees() -> void:
	var forest := _group(_root, "Forest")
	var cells: Array[Vector2i] = []
	for c: Vector2i in _kind:
		if _kind[c] == KIND_TREE:
			cells.append(c)
	cells.sort_custom(func(a, b): return a.y < b.y or (a.y == b.y and a.x < b.x))
	_build_view_points()
	var scene: PackedScene = load(TREE_SCENE)
	var tree_script: Script = load("res://entities/objects/trees/forest_tree.gd")
	var sizes: Dictionary = tree_script.get_script_constant_map()["Size"]
	var pine_scale: Dictionary = tree_script.get_script_constant_map()["PINE_SCALE"]
	var ratio: float = tree_script.get_script_constant_map()["HEIGHT_RATIO"]
	for c in cells:
		# Giữ nguyên số lần gọi _rng như bản cũ để phần còn lại của màn không đổi
		var s := _rng.randf_range(0.95, 1.2)
		_rng.randf()
		_rng.randf_range(0.6, 0.78)
		_rng.randf_range(-0.35, 0.35)
		_rng.randf_range(-0.35, 0.35)
		var pos := Vector3(c.x * CELL + 1, _y(_h[c]), c.y * CELL + 1)
		# Camera chéo 45° nhìn từ phía nam: chọn cỡ lớn nhất mà không che thân Foxy (cao 1 m) ở ô đi được phía bắc
		var order: Array = [sizes.TALL, sizes.NORMAL, sizes.MEDIUM, sizes.SMALL] if s > 1.1 else [sizes.NORMAL, sizes.MEDIUM, sizes.SMALL]
		var size: int = sizes.BUSH
		for sz in order:
			var vt: Transform3D = tree_script.visual_transform(pos, sz)
			var k: float = pine_scale[sz]
			if not _blocks_view(PINE_TIERS, pos + vt.origin, k, k * ratio, c):
				size = sz
				break
		var t: Node3D = scene.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
		t.name = "Tree_%d_%d" % [c.x, c.y]
		t.position = pos
		t.set("size", size)
		_add(forest, t)


## Lưới hình cây thông và bụi (chạy builder có renderer mới lưu được ArrayMesh)
static func save_tree_meshes() -> void:
	DirAccess.make_dir_recursive_absolute(PINE_MESH.get_base_dir())
	ResourceSaver.save(_tiers_mesh(PINE_TIERS), PINE_MESH)
	ResourceSaver.save(_tiers_mesh(SHRUB_TIERS), SHRUB_MESH)


## Hình cây theo tầng nón cụt: [đáy y, cao, bán kính đáy, bán kính đỉnh, màu]
## Cây thông low-poly: thân + 3 tầng tán (màu theo vertex color)
const PINE_TIERS := [
	[0.0, 2.2, 0.28, 0.22, Color(0.36, 0.24, 0.16)],
	[1.4, 3.6, 1.55, 0.0, Color(0.13, 0.32, 0.36)],
	[3.4, 3.2, 1.2, 0.0, Color(0.15, 0.37, 0.4)],
	[5.4, 3.0, 0.85, 0.0, Color(0.18, 0.42, 0.44)],
]
## Bụi thấp (~1,35 m) thay cho cây thông ở mép nam lối đi
const SHRUB_TIERS := [
	[0.0, 0.8, 1.15, 0.9, Color(0.14, 0.33, 0.3)],
	[0.8, 0.55, 0.9, 0.0, Color(0.17, 0.4, 0.36)],
]

## Điểm nhìn: mỗi ô đi được (cả mặt ao) lấy 3 điểm ở mép nam, cao 1 m trên mặt đất (thân Foxy)
var _view_pts := {}   # Vector2i ô -> Array[Vector3]


func _build_view_points() -> void:
	_view_pts.clear()
	for c: Vector2i in _kind:
		var k: int = _kind[c]
		var fy := 0.0
		if k == KIND_GROUND or k == KIND_STAIR:
			fy = _y(_h[c])
		elif k == KIND_WATER:
			fy = _y(_h[c] + 2) - 1.4
		else:
			continue
		var pts: Array[Vector3] = []
		for dx in [0.25, 1.0, 1.75]:
			pts.append(Vector3(c.x * CELL + dx, fy + 1.0, c.y * CELL + 1.95))
		_view_pts[c] = pts


## Cây (tâm `pos`, tỉ lệ ngang `sxz`, dọc `sy`) có chắn tia từ điểm nhìn nào tới camera (hướng +Z, chéo 45°) không
func _blocks_view(tiers: Array, pos: Vector3, sxz: float, sy: float, c: Vector2i) -> bool:
	var rmax := 0.0
	for t in tiers:
		rmax = maxf(rmax, t[2])
	rmax *= sxz
	for wz in range(c.y - 10, c.y + 1):
		for wx in range(c.x - 1, c.x + 2):
			var w := Vector2i(wx, wz)
			if not _view_pts.has(w):
				continue
			for p: Vector3 in _view_pts[w]:
				var dx := p.x - pos.x
				if absf(dx) >= rmax:
					continue
				var u := maxf(0.0, pos.z - rmax - p.z)
				var u_end := pos.z + rmax - p.z
				while u <= u_end:
					var dz := p.z + u - pos.z
					var r := sqrt(dx * dx + dz * dz) / sxz
					var yr := (p.y + u - pos.y) / sy
					for t in tiers:
						if r < t[2] and yr >= t[0]:
							var top: float = t[0] + (t[1] if r <= t[3] else t[1] * (t[2] - r) / (t[2] - t[3]))
							if yr <= top:
								return true
					u += 0.2
	return false


static func _tiers_mesh(tiers: Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for t in tiers:
		_cone_into(st, t[0], t[1], t[2], t[3], 6 if t[3] > 0.0 and t[2] < 0.5 else 7, t[4])
	st.generate_normals()
	return st.commit()


static func _cone_into(st: SurfaceTool, base_y: float, h: float, r0: float, r1: float, seg: int, col: Color) -> void:
	for i in seg:
		var a0 := TAU * i / seg
		var a1 := TAU * (i + 1) / seg
		var b0 := Vector3(cos(a0) * r0, base_y, sin(a0) * r0)
		var b1 := Vector3(cos(a1) * r0, base_y, sin(a1) * r0)
		var t0 := Vector3(cos(a0) * r1, base_y + h, sin(a0) * r1)
		var t1 := Vector3(cos(a1) * r1, base_y + h, sin(a1) * r1)
		var c2 := col.darkened(0.12) if i % 2 else col
		for v in [b0, t0, b1]:
			st.set_color(c2)
			st.add_vertex(v)
		if r1 > 0.0:
			for v in [b1, t0, t1]:
				st.set_color(c2)
				st.add_vertex(v)
		# đáy
		for v in [b0, b1, Vector3(0, base_y, 0)]:
			st.set_color(col.darkened(0.4))
			st.add_vertex(v)


# =====================================================================
# Nước: ao sen + suối + thác
# =====================================================================

func _build_water() -> void:
	var env := _root.get_node("Environment")
	var sea_scene: PackedScene = load(SEA_SCENE)
	var i := 1
	for w in WATER:
		var x0: float = w[0] * CELL
		var x1: float = (w[1] + 1) * CELL
		var z0: float = w[2] * CELL
		var z1: float = (w[3] + 1) * CELL
		var sea: Node3D = sea_scene.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
		sea.name = "Water%d" % i
		sea.position = Vector3((x0 + x1) / 2.0, _y(w[4]) - 1.4, (z0 + z1) / 2.0)
		sea.scale = Vector3((x1 - x0) / 200.0, 1.0, (z1 - z0) / 200.0)
		_add(env, sea)
		i += 1
	# Thác: từ mặt suối (y 19,6) đổ xuống ao (y 15,6) tại mép z = 26
	var fall := Node3D.new()
	fall.name = "Waterfall"
	_add(env, fall)
	var top := _y(10) - 1.4
	var bottom := _y(8) - 1.4
	var m := _mat("waterfall", Color(0.65, 0.85, 1.0, 0.8), true)
	_add(fall, _mesh_node("Sheet", _box(Vector3(6.0, top - bottom, 0.3)), m, Vector3(93, (top + bottom) / 2.0, 26.1)))
	_add(fall, _mesh_node("Foam", _box(Vector3(6.6, 0.4, 1.6)), _mat("foam", Color(0.95, 0.98, 1.0, 0.85), true), Vector3(93, bottom + 0.1, 27.0)))


# =====================================================================
# Checkpoint + vùng rơi
# =====================================================================

func _build_checkpoints() -> void:
	# [cx, cz] – theo thứ tự lộ trình
	var cps := [[8, 41], [31.5, 40.5], [52.5, 40.5], [68.5, 41], [63, 29.5], [45, 29], [32, 31], [21, 32],
		[11.5, 27], [15.5, 20], [24.5, 16.5], [55.5, 18], [62.5, 7], [41.5, 8], [31, 7.5], [24, 7]]
	var i := 1
	for c in cps:
		var cp := _area("Checkpoint%02d" % i, S_CHECKPOINT, Vector3(3, 4, 3))
		cp.position = _p(c[0], c[1], 2.0)
		_add(_gp, cp)
		var stone_mesh := _cylinder_tapered(0.3, 0.45, 1.2)
		stone_mesh.material = _mat_unique(Color(0.55, 0.55, 0.6))
		var stone := _mesh_node("Stone", stone_mesh, null, Vector3(0, -1.4, 0))
		_add(cp, stone)
		cp.set("stone", stone)
		i += 1
	# Rơi xuống vực / ra khỏi bản đồ
	var kill := _area("KillZone", S_KILL, Vector3((_w + 2 * MARGIN) * CELL, 1.5, (_d + 2 * MARGIN) * CELL))
	kill.position = Vector3(_w, _y(RAVINE_H) + 1.0, _d)
	_add(_gp, kill)


# =====================================================================
# 1-1 Bìa rừng (h0 – h2)
# =====================================================================

func _section_bia_rung() -> void:
	var s := _group(_root, "S1_1_BiaRung")
	_hint(s, 6.5, 41.5, "Tinh linh Cổ thụ: Foxy, khu rừng đã bị nhiễm! WASD di chuyển, Space nhảy, L lướt, J chém, I bắn, Q (hoặc O) tạo Echo, R hủy Echo, U đổi ngày/đêm.")
	# Dây leo tập trèo + bụi gai chắn chân (hạt mầm 1)
	_hint(s, 7.5, 38.8, "Dây leo xanh chỉ mọc ban ngày, mọc thành các bậc lá để nhảy lên vách. Bụi gai tím chắn chân dây: chém (J) để chặt.")
	_add(s, load(S_VINE).make("VineTutorial", Vector3(9, _y(2), 77), Vector3(0, 0, 1), 3.4))
	_add(s, load(S_BRAMBLE).make("BrambleTutorial", _p(4.5, 39.1)))
	_add(s, load(S_SEED).make("Seed1", _p(4.5, 36)))
	# Câu 1: Bậc đá đầu tiên
	_hint(s, 13, 41.5, "Câu 1 · Vách cao hơn tầm nhảy. Nhấn nhanh Q hai lần sát chân vách để tạo Echo tĩnh, đứng lên đầu nó rồi nhảy.")
	_footprint(s, _p(15.4, 41.5))
	# Câu 2: Khe vực 14 m
	_hint(s, 21, 41.5, "Câu 2 · Khe rộng 14 m: nhảy + lướt (L) chỉ được khoảng 10 m. Đang bay, nhấn nhanh Q hai lần: Echo hiện ngay dưới chân làm bệ – đáp lên rồi nhảy + lướt tiếp. Mỗi lần chạm đất chỉ tạo được 1 Echo trên không.")
	_add(s, load(S_SEED).make("Seed2", _p(35, 43.5)))
	_add(s, load(S_BEETLE).make("BeetleT0", _p(31.5, 38.5), _p(37.5, 38.5)))
	# Câu 3: Hoa Mặt trời (vực 26 m) và Cầu Ánh trăng (vực 24 m)
	_hint(s, 37.5, 40.5, "Câu 3 · Hoa Mặt trời chỉ nở ban ngày, Cầu Ánh trăng chỉ hiện ban đêm. Bóng mờ là thứ sẽ xuất hiện khi đổi giờ (U). Hai vực quá rộng để chỉ nhảy + lướt + Echo.")
	for x in [85.0, 91.0, 97.0]:
		_sun_flower(s, "SunFlower%d" % int(x), Vector3(x, _y(2) - 0.15, 81.0), 0.0)
	_moon_bridge(s, "MoonBridge3", Vector3(120, _y(2) - 0.2, 81.0), Vector3(24.4, 0.4, 7.6))
	# Câu 4: Bậc thang hai thời điểm (vách 4 bậc = 8 m)
	_hint(s, 68.5, 38, "Câu 4 · Vách cao 8 m. Ban ngày đứng trên Hoa Mặt trời rồi tạo Echo, nhảy lên đầu Echo. Đổi sang đêm: hoa khép lại nhưng Echo vẫn ở đó, gờ Ánh trăng hiện ra trên vách.")
	_sun_flower(s, "SunFlowerTall", Vector3(136, _y(2), 72.6), 1.5)
	_moon_bridge(s, "MoonLedge4", Vector3(136, _y(2) + 6.3 - 0.2, 69.8), Vector3(2.4, 0.4, 1.6))


# =====================================================================
# 1-2 Rừng sâu (h6)
# =====================================================================

func _section_rung_sau() -> void:
	var s := _group(_root, "S1_2_RungSau")
	# Câu 5: Cổng Rễ hẹn giờ
	_hint(s, 63, 31.5, "Câu 5 · Công tắc chỉ mở cổng 2 giây mà cổng cách 36 m. Đứng ở cổng nhấn Q để bắt đầu ghi, chạy tới dẫm công tắc, nhấn Q lần nữa: Echo động sẽ dẫm giúp trong khi bạn chờ ở cổng.")
	var sw := _switch(s, "Switch5", _p(65.5, 28.5), 1, 2.0)
	_gate_line(s, "Gate5", Vector3(95, _y(6), 54), Vector3(95, _y(6), 64), [sw], true, false, 0, false)
	_add(s, load(S_THORN).make_ground("ThornCarpet5a", _p(49.5, 27.5), Vector2(3.6, 1.8), Vector3(0, 0, 1)))
	_add(s, load(S_THORN).make_ground("ThornCarpet5b", _p(57.5, 31.5), Vector2(3.6, 1.8), Vector3(0, 0, -1)))
	# Câu 6: Chuông gió ba nhịp
	_hint(s, 45, 27.5, "Câu 6 · Rung 3 chuông đúng thứ tự 1-2-3 trong 3,5 giây bằng nhát chém (J). Một mình không kịp: ghi Echo rung chuông 1 rồi 2, bạn đứng chờ ở chuông 3.")
	var bells_node := Node3D.new()
	bells_node.name = "BellPuzzle6"
	bells_node.set_script(load(S_BELLS))
	_add(s, bells_node)
	var bell_paths: Array[NodePath] = []
	var bell_pos := [_p(45.5, 25.5), _p(35.5, 32.5), _p(45.5, 32.5)]
	var colors := [Color(0.9, 0.55, 0.3), Color(0.9, 0.8, 0.3), Color(0.5, 0.8, 0.4)]
	for i in 3:
		var b := _bell(bells_node, "Bell%d" % (i + 1), bell_pos[i], colors[i], i + 1)
		bell_paths.append(bells_node.get_path_to(b))
	bells_node.set("bells", bell_paths)
	bells_node.set("window", 3.5)
	_gate_line(s, "Gate6", Vector3(67, _y(6), 60), Vector3(67, _y(6), 66), [bells_node], true, false, 0, true)
	# Hành lang: nhện treo, bọ giáp; gờ cao có dây leo + dây gai (ban ngày) hoặc nấm nhún (ban đêm)
	_add(s, load(S_SPIDER).make("Spider1", _p(30.5, 31.2), 5.0))
	_add(s, load(S_SPIDER).make("Spider2", _p(24.5, 30.8), 5.0))
	_add(s, load(S_BEETLE).make("BeetleT1", _p(22.8, 32.4), _p(31.5, 32.4)))
	_hint(s, 28, 31, "Gờ cao có hạt mầm: ban ngày nhảy theo bậc lá của dây leo (tránh dây gai bên cạnh), ban đêm nhún lên từ nấm xanh.")
	_add(s, load(S_VINE).make("VineLedge", Vector3(55, _y(8), 61), Vector3(0, 0, 1), 3.5))
	_add(s, load(S_THORN).make_wall("ThornLedge", Vector3(59, _y(8), 61), Vector3(0, 0, 1), 3.6, 1.6))
	_add(s, load(S_BOUNCE).make("BounceMushroom", _p(29, 31.6)))
	_add(s, load(S_SEED).make("Seed3", _p(28, 28.5)))
	# Câu 7: Mồi nhử – Thỏ chắn khe hàng rào
	_hint(s, 21, 31, "Câu 7 · Thỏ nhiễm đứng chắn khe hàng rào và chạy nhanh hơn bạn. Đứng xa, ghi Echo chạy lại gần thỏ rồi lướt đi thật xa về phía đông. Echo lặp lại sẽ dụ thỏ rời khe (bắt được Echo thì thỏ đứng đánh hơi 3 giây) – bạn lách qua khe.")
	# Cổ thụ đặt ở góc đông bắc, lấn vào bìa rừng: tán cây chỉ che phần rừng phía bắc, không che lối đi
	_ancient_tree(s, _p(21.3, 25.6))
	_fence_line(s, "Fence7", 10, 21, 29, [15])
	var rabbit := _chaser(s, "Rabbit7", _p(15.5, 29.5, 0.1), 7.0, 5.0, 9.0, false, false, 0.8)
	rabbit.set("lose_radius", 9.0)
	rabbit.set("sniff_time", 3.0)
	# Câu 7b: Vách dây leo gai (vách 8 m lên tầng 2)
	_hint(s, 19.5, 27, "Câu 7b · Vách 8 m: dây leo chỉ rủ tới nửa trên, chân vách là thảm gai ban ngày. Ban đêm (gai rút) đặt Echo tĩnh sát chân vách; đổi sang ngày, nhảy lên Echo rồi nhảy theo các bậc lá của dây leo. Đừng nhảy lệch sang dây gai hai bên!")
	_add(s, load(S_THORN).make_ground("ThornCarpet7b", Vector3(31, _y(6), 50.5), Vector2(10, 3), Vector3(0, 0, 1)))
	_add(s, load(S_VINE).make("VineWall7b", Vector3(31, _y(10), 49), Vector3(0, 0, 1), 2.5))
	_add(s, load(S_THORN).make_wall("ThornWall7bW", Vector3(29, _y(10), 49), Vector3(0, 0, 1), 7.6, 1.4))
	_add(s, load(S_THORN).make_wall("ThornWall7bE", Vector3(33, _y(10), 49), Vector3(0, 0, 1), 7.6, 1.4))


# =====================================================================
# 1-3 Suối sen (h8)
# =====================================================================

func _section_suoi_sen() -> void:
	var s := _group(_root, "S1_3_SuoiSen")
	# Câu 8: Cú đêm canh cổng
	_hint(s, 20.5, 19.5, "Câu 8 · Cổng chỉ mở ban đêm, 2 giây sau khi công tắc bị dẫm – mà công tắc ở tận góc tây bắc và ban đêm Cú nhiễm canh nó. Ban ngày (cú ngủ) ghi Echo: đứng trên công tắc rồi chạy đi. Đổi sang đêm, chờ ở cổng: mỗi vòng lặp Echo lại dẫm công tắc.")
	var sw := _switch(s, "Switch8", _p(9.5, 15.5), 1, 2.0)
	var owl := _chaser(s, "Owl8", _p(11, 15.5, 1.6), 7.0, 5.0, 12.0, true, true, 0.5)
	owl.set("wake_delay", 3.0)
	_gate_line(s, "Gate8", Vector3(47, _y(8), 30), Vector3(47, _y(8), 44), [sw], true, false, 2, false)
	# Câu 9: Nhím gác công tắc
	_hint(s, 24.5, 20.5, "Câu 9 · Nhím đè công tắc giữ cổng đóng. Chém nhím thì nó lùi lại 1,8 giây – không kịp chạy 26 m tới cổng. Ghi Echo chém nhím rồi CHẠY RA XA ngay (nhím phóng gai sau 0,5 giây), bạn chờ ở cổng.")
	var sw9 := _switch(s, "Switch9", _p(26.5, 18.5), 0, 0.0)
	var hh := _hedgehog(s, _p(26.5, 18.5, 0.05))
	hh.set("return_time", 1.8)
	_gate_line(s, "Gate9", Vector3(79, _y(8), 26), Vector3(79, _y(8), 44), [sw9], true, true, 0, false)
	# Hốc hạt mầm 4: quật đá tròn lên tấm đá để mở cổng nhỏ
	_add(s, load(S_BRAMBLE).make("BrambleT2", _p(19.5, 21.4)))
	_hint(s, 36, 17, "Đá tròn có vạch xanh: chém (J) để đẩy nó đi 1 ô. Đẩy lên tấm đá để mở hốc bí mật.")
	_add(s, load(S_BOULDER).make("Boulder", _p(32.5, 16.5)))
	var plate := _switch(s, "PlateSeed4", _p(36.5, 16.5), 0, 0.0)
	_gate_line(s, "GateSeed4", Vector3(76, _y(8), 30), Vector3(79, _y(8), 30), [plate], true, false, 0, false)
	_add(s, load(S_SEED).make("Seed4", _p(38.4, 13.4)))
	# Câu 10: Đò bóng hình – ao sen
	_hint(s, 40.5, 20.5, "Câu 10 · Ao rộng 26 m. Ban ngày hoa súng nở nhưng hàng rào gai chặn bờ bên kia; ban đêm gai rút nhưng hoa súng chìm. Hãy để Echo đỡ bạn khi trời tối.")
	var lotus: PackedScene = load(LOTUS_SCENE)
	for x in [88.0, 95.0, 102.0]:
		var pad: Node3D = lotus.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
		pad.name = "Lotus%d" % int(x)
		pad.position = Vector3(x, _y(8) - 1.4 + 0.35, 37.0)
		_add(s, pad)
	_thorn_hedge(s, "ThornHedge10", Vector3(108.5, _y(8), 30), Vector3(108.5, _y(8), 44))
	# Bờ đông: nấm bào tử, bọ giáp, dốc gỗ lăn lên tầng Cổ thụ
	_hint(s, 57, 21, "Nấm bào tử phun khói độc mỗi 3 giây – canh nhịp mà đi, hoặc đặt Echo đè lên mũ nấm. Trên dốc, khúc gỗ lăn xuống mỗi 2,5 giây: Echo chặn được một khúc.")
	_add(s, load(S_SPORE).make("Spore1", _p(58.5, 16.5)))
	_add(s, load(S_SPORE).make("Spore2", _p(61.5, 19.5)))
	_add(s, load(S_BEETLE).make("BeetleT2", _p(56, 21.4), _p(62, 21.4)))
	var logs := Node3D.new()
	logs.name = "RollingLogs"
	logs.set_script(load(S_LOGS))
	logs.position = Vector3(129, _y(10), 23)
	logs.set("direction", Vector3(0, 0, 1))
	logs.set("distance", 5.0)
	logs.set("drop", 4.0)
	logs.set("width", 6.0)
	_add(s, logs)


# =====================================================================
# 1-4 Cổ thụ già (h10 → h13 → h16)
# =====================================================================

func _section_co_thu() -> void:
	var s := _group(_root, "S1_4_CoThuGia")
	_add(s, load(S_BEETLE).make("BeetleT3", _p(59, 9.6), _p(67, 9.6)))
	# Câu 11: Khiên bóng hình – hành lang tinh thể
	_hint(s, 59.5, 6, "Câu 11 · Ban đêm 9 tinh thể bắn tia ngang hành lang, trúng tia bị hất lùi; cổng phía tây chỉ mở ban đêm. Ban ngày ghi Echo đi sát hàng tinh thể tới tận cổng và ĐỨNG ĐÓ 2 giây, đổi sang đêm rồi đi ngay sau lưng Echo.")
	for i in 9:
		_crystal(s, "Crystal%d" % (i + 1), Vector3(99 + i * 2, _y(10), 8.6))
	_gate_line(s, "Gate11", Vector3(97, _y(10), 8), Vector3(97, _y(10), 22), [], true, false, 2, false)
	# Suối: cầu gỗ mục
	_add(s, load(S_CRUMBLE).make("CrumbleBridge", Vector3(93, _y(10), 16.5), Vector3(6.6, 0.3, 3.0)))
	# Câu 13: Cối xay nước + thang máy lên thềm
	_hint(s, 41, 6, "Câu 13 · Chém cối xay để bệ đá nâng lên thềm, nhưng cối chỉ quay 3 giây (ban đêm 4 giây) mà bệ cần ~3 giây để lên. Ghi Echo chém cối 2 lần cách nhau khoảng 2,5 giây, rồi đứng lên bệ đá.")
	var wheel := _water_wheel(s, Vector3(88.6, _y(10), 8.0))
	_lift(s, "Lift13", Vector3(74.1, _y(10) - 0.2, 21), wheel, 6.0)
	# Câu 12: Thang máy bóng hình – vách 3 bậc lên đấu trường
	_hint(s, 31, 9, "Câu 12 · Vách cao 6 m – Echo tĩnh dưới đất không đủ cao. Nhảy sát vách, ở điểm cao nhất nhấn nhanh Q hai lần: Echo hiện dưới chân, đứng lên rồi nhảy tiếp.")
	_footprint(s, _p(27.1, 7))


# =====================================================================
# Boss Ký sinh Gai (đỉnh h16)
# =====================================================================

func _section_boss() -> void:
	var s := _group(_root, "S1_B_Boss")
	_hint(s, 23, 9.5, "Boss · Ký sinh Gai quất vào thứ gần nó nhất. Dùng Echo làm mồi, chém lõi khi lớp vỏ mở. Pha 2: ban đêm boss ngủ, lõi mở nhưng vành gai mọc quanh – hãy đứng trên Echo để vào. Ban ngày dây gai bò ra hai mép đấu trường.")
	var center := _p(13.5, 7)
	var boss := Node3D.new()
	boss.name = "ThornParasite"
	boss.position = center
	boss.set_script(load(S_BOSS))
	_add(s, boss)
	var core := StaticBody3D.new()
	core.name = "Core"
	_add(boss, core)
	_collider(core, _cylinder_shape(1.0, 2.2), Vector3(0, 1.1, 0))
	_add(core, _mesh_node("CoreMesh", _sphere(0.9), _mat("core", Color(0.4, 1.0, 0.6), true), Vector3(0, 1.1, 0)))
	var flesh := Node3D.new()
	flesh.name = "ParasiteBody"
	_add(boss, flesh)
	_add(flesh, _mesh_node("Mound", _cylinder_tapered(1.4, 2.2, 0.9), _mat("parasite", Color(0.55, 0.2, 0.7)), Vector3(0, 0.45, 0)))
	for i in 5:
		var a := TAU * i / 5.0 + 0.3
		var tent := _mesh_node("Tentacle%d" % i, _cylinder_tapered(0.12, 0.35, 3.2), _mat("parasite", Color(0.55, 0.2, 0.7)),
			Vector3(cos(a) * 1.6, 1.4, sin(a) * 1.6))
		tent.rotation = Vector3(sin(a) * 0.35, 0, -cos(a) * 0.35)
		_add(flesh, tent)
	var shell := Node3D.new()
	shell.name = "Shell"
	shell.position.y = 1.1
	_add(boss, shell)
	for i in 6:
		var a := TAU * i / 6.0
		var spike := _mesh_node("Thorn%d" % i, _cone(0.45, 2.4), _mat("parasite", Color(0.55, 0.2, 0.7)),
			Vector3(cos(a) * 0.9, 0, sin(a) * 0.9))
		spike.rotation = Vector3(0, -a, deg_to_rad(-60))
		_add(shell, spike)
	var marker := _mesh_node("WhipMarker", _disc(1.4), _mat("marker", Color(1, 0.2, 0.2, 0.6), true), Vector3.ZERO)
	_add(boss, marker)
	var whip := Node3D.new()
	whip.name = "Whip"
	whip.position.y = 2.0
	whip.scale = Vector3(1, 1, 0.01)
	_add(boss, whip)
	_add(whip, _mesh_node("Vine", _box(Vector3(0.35, 0.35, 1.0)), _mat("vine", Color(0.35, 0.6, 0.2)), Vector3(0, 0, -0.5)))
	var ring := Node3D.new()
	ring.name = "ThornRing"
	ring.set_script(load(S_HAZARD))
	_add(boss, ring)
	var spikes := Node3D.new()
	spikes.name = "Spikes"
	_add(ring, spikes)
	for r in [3.2, 4.8, 6.4, 8.0, 9.2]:
		var n := int(r * 3.2)
		for i in n:
			var a := TAU * (i + 0.5 * (int(r) % 2)) / n
			_add(spikes, _mesh_node("S", _cone(0.25, 0.7), _mat("ring", Color(0.7, 0.3, 0.9), true),
				Vector3(cos(a) * r, 0.35, sin(a) * r)))
	ring.set("spikes", spikes)
	ring.set("inner_radius", 2.6)
	ring.set("outer_radius", 9.6)
	boss.set("core", core)
	boss.set("shell", shell)
	boss.set("marker", marker)
	boss.set("whip", whip)
	boss.set("thorn_ring", ring)
	var goal := _area("LifeCore_Goal", S_GOAL, Vector3(6, 4, 6))
	goal.position = center + Vector3(0, 2, 0)
	goal.set("start_active", false)
	_add(s, goal)
	_add(goal, _mesh_node("LifeCore", _sphere(0.8), _mat("life", Color(0.5, 1, 0.6), true), Vector3.ZERO))
	boss.connect("defeated", Callable(goal, "activate"), Object.CONNECT_PERSIST)
	# Dây gai ban ngày bò ra mép bắc / nam đấu trường
	for x0 in [8.0, 20.0, 32.0, 44.0]:
		_add(s, load(S_THORN).make_ground("ThornNorth%d" % int(x0), Vector3(x0, _y(16), 5.0), Vector2(11.5, 1.8), Vector3(0, 0, 1)))
		_add(s, load(S_THORN).make_ground("ThornSouth%d" % int(x0), Vector3(x0, _y(16), 25.0), Vector2(11.5, 1.8), Vector3(0, 0, -1)))
	_add(s, load(S_SEED).make("Seed5", _p(10.6, 13.5)))


# =====================================================================
# Trang trí: khúc gỗ đổ, đá tảng, gốc cây, đom đóm
# =====================================================================

func _section_decor() -> void:
	var s := _group(_root, "Decor")
	for c in [[11.5, 42.6, 0.0], [54, 37.6, 0.2], [24, 32.6, 0.0], [18, 15.4, 0.3], [60.5, 22.3, 0.0], [7, 44.5, 0.4], [44, 27.3, 1.2]]:
		_log(s, _p(c[0], c[1]), c[2])
	for c in [[8.5, 38.6], [37.5, 37.6], [68.8, 43.5], [56.5, 27.6], [9.2, 20.6], [55.5, 14.6], [41, 3.8], [66.4, 9.6], [69.2, 26.5], [12, 33.4], [36, 15.4], [4, 11.6], [24.5, 2.6]]:
		_rock(s, _p(c[0], c[1]))
	for c in [[3, 39.5], [20.6, 37.6], [45.6, 33.4], [12.5, 26.4], [34, 21.4], [58.5, 22.4], [38, 10.6], [69.4, 30.6], [61, 3.6], [20.5, 44.4]]:
		_stump(s, _p(c[0], c[1]))
	for c in [[10, 21], [27, 20], [60, 16], [40, 26.5], [6, 4], [64, 30]]:
		var f := Node3D.new()
		f.name = "Fireflies%d" % s.get_child_count()
		f.set_script(load(S_FIREFLY))
		f.position = _p(c[0], c[1])
		_add(s, f)


# =====================================================================
# Khối dựng: vật thể giải đố
# =====================================================================

func _switch(parent: Node, n: String, pos: Vector3, mode: int, pulse: float) -> Node3D:
	var a := _area(n, S_SWITCH, Vector3(1.8, 1.2, 1.8))
	a.position = pos
	a.get_child(0).position.y = 0.5
	_add(parent, a)
	var plate := _mesh_node("Plate", _cylinder(0.9, 0.15), _mat("stone", Color(0.55, 0.5, 0.42)), Vector3(0, 0.07, 0))
	_add(a, plate)
	a.set("plate", plate)
	a.set("mode", mode)
	if pulse > 0.0:
		a.set("pulse_time", pulse)
	return a


## Cổng rễ chắn theo đoạn thẳng a → b (trên mặt đất). time_rule: 0 ANY, 1 DAY_ONLY, 2 NIGHT_ONLY
func _gate_line(parent: Node, n: String, a: Vector3, b: Vector3, sources: Array, require_all: bool,
		invert: bool, time_rule: int, stay_open: bool) -> Node3D:
	var g := Node3D.new()
	g.name = n
	g.set_script(load(S_GATE))
	g.position = (a + b) / 2.0
	var along := b - a
	along.y = 0.0
	var length := along.length()
	g.rotation.y = atan2(along.x, along.z)   # trục Z cục bộ chạy dọc cổng
	_add(parent, g)
	var bars := Node3D.new()
	bars.name = "Bars"
	_add(g, bars)
	var color := Color(0.45, 0.28, 0.15)
	var mat_name := "root"
	if time_rule == 2:
		color = Color(0.45, 0.45, 0.85)
		mat_name = "root_night"
	var count := maxi(2, int(length))
	for i in count:
		var z := -length / 2.0 + (i + 0.5) * length / count
		_add(bars, _mesh_node("Bar%d" % i, _cylinder(0.22, 3.2), _mat(mat_name, color), Vector3(0, 1.6, z)))
	var body := StaticBody3D.new()
	body.name = "Body"
	_add(g, body)
	_collider(body, _box_shape(Vector3(0.6, 6.0, length)), Vector3(0, 3.0, 0))
	var paths: Array[NodePath] = []
	for src: Node in sources:
		paths.append(g.get_path_to(src))
	g.set("sources", paths)
	g.set("require_all", require_all)
	g.set("invert", invert)
	g.set("time_rule", time_rule)
	g.set("stay_open", stay_open)
	return g


func _bell(parent: Node, n: String, pos: Vector3, color: Color, number: int) -> Node3D:
	var b := StaticBody3D.new()
	b.name = n
	b.position = pos
	b.set_script(load(S_BELL))
	_add(parent, b)
	_add(b, _mesh_node("Post", _box(Vector3(0.3, 3.0, 0.3)), _mat("wood", Color(0.4, 0.27, 0.15)), Vector3(-0.8, 1.5, 0)))
	_add(b, _mesh_node("Beam", _box(Vector3(1.4, 0.25, 0.3)), _mat("wood", Color(0.4, 0.27, 0.15)), Vector3(-0.2, 2.9, 0)))
	var bell := _mesh_node("BellMesh", _cylinder_tapered(0.25, 0.6, 1.0), null, Vector3(0, 2.2, 0))
	_add(b, bell)
	_collider(b, _cylinder_shape(0.7, 2.6), Vector3(0, 1.3, 0))
	b.set("bell_mesh", bell)
	b.set("color", color)
	var lbl := Label3D.new()
	lbl.name = "Number"
	lbl.text = str(number)
	lbl.font_size = 96
	lbl.outline_size = 16
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.position = Vector3(0, 3.6, 0)
	_add(b, lbl)
	return b


func _chaser(parent: Node, n: String, pos: Vector3, speed: float, detect: float, leash: float,
		night_only: bool, flying: bool, radius: float) -> Node3D:
	var e := CharacterBody3D.new()
	e.name = n
	e.position = pos
	e.set_script(load(S_CHASER))
	e.collision_layer = 4
	e.collision_mask = 1
	_add(parent, e)
	_collider(e, _sphere_shape(radius), Vector3(0, radius, 0))
	var vis := Node3D.new()
	vis.name = "Visual"
	_add(e, vis)
	if flying:
		_add(vis, _mesh_node("Body", _sphere(0.55), _mat("owl", Color(0.45, 0.35, 0.6)), Vector3(0, 0.5, 0)))
		_add(vis, _mesh_node("WingL", _box(Vector3(0.9, 0.12, 0.5)), _mat("owl", Color(0.45, 0.35, 0.6)), Vector3(-0.7, 0.6, 0)))
		_add(vis, _mesh_node("WingR", _box(Vector3(0.9, 0.12, 0.5)), _mat("owl", Color(0.45, 0.35, 0.6)), Vector3(0.7, 0.6, 0)))
		_add(vis, _mesh_node("Eyes", _box(Vector3(0.5, 0.15, 0.1)), _mat("eye", Color(1, 0.9, 0.2), true), Vector3(0, 0.75, 0.5)))
	else:
		var r := radius
		_add(vis, _mesh_node("Body", _sphere(r), _mat("rabbit", Color(0.85, 0.8, 0.85)), Vector3(0, r, 0)))
		_add(vis, _mesh_node("EarL", _box(Vector3(0.14, 0.7, 0.22)), _mat("rabbit", Color(0.85, 0.8, 0.85)), Vector3(-0.22, r * 2 + 0.25, 0)))
		_add(vis, _mesh_node("EarR", _box(Vector3(0.14, 0.7, 0.22)), _mat("rabbit", Color(0.85, 0.8, 0.85)), Vector3(0.22, r * 2 + 0.25, 0)))
		_add(vis, _mesh_node("Crystal", _cone(0.25, 0.6), _mat("parasite", Color(0.55, 0.2, 0.7)), Vector3(0, r * 2, -0.2)))
	e.set("body_mesh", vis)
	e.set("speed", speed)
	e.set("detect_radius", detect)
	e.set("leash_radius", leash)
	e.set("night_only", night_only)
	e.set("flying", flying)
	if not flying:
		_add(e, _mesh_node("DetectRing", _ring(detect), _mat("detect", Color(1, 0.3, 0.3, 0.25), true), Vector3(0, -0.05, 0)))
	return e


func _hedgehog(parent: Node, pos: Vector3) -> Node3D:
	var h := AnimatableBody3D.new()
	h.name = "Hedgehog9"
	h.position = pos
	h.set_script(load(S_HEDGEHOG))
	h.collision_layer = 4
	_add(parent, h)
	_collider(h, _sphere_shape(0.6), Vector3(0, 0.6, 0))
	_add(h, _mesh_node("Body", _sphere(0.6), _mat("hedgehog", Color(0.45, 0.35, 0.3)), Vector3(0, 0.6, 0)))
	var spikes := Node3D.new()
	spikes.name = "Spikes"
	spikes.position.y = 0.6
	_add(h, spikes)
	for i in 10:
		var a := TAU * i / 10.0
		var c := _mesh_node("Spike%d" % i, _cone(0.12, 0.6), _mat("parasite", Color(0.55, 0.2, 0.7)),
			Vector3(cos(a) * 0.5, 0.3, sin(a) * 0.5))
		c.rotation = Vector3(0, -a, deg_to_rad(-45))
		_add(spikes, c)
	h.set("spikes", spikes)
	return h


func _crystal(parent: Node, n: String, pos: Vector3) -> void:
	var c := Node3D.new()
	c.name = n
	c.position = pos
	c.rotation.y = PI  # bắn về phía +Z (nam)
	c.set_script(load(S_CRYSTAL))
	_add(parent, c)
	var body := StaticBody3D.new()
	body.name = "Body"
	_add(c, body)
	_collider(body, _box_shape(Vector3(0.8, 2.0, 0.5)), Vector3(0, 1.0, 0))
	_add(body, _mesh_node("Gem", _cone(0.45, 2.0), _mat("crystal", Color(0.75, 0.3, 1.0), true), Vector3(0, 1.0, 0)))
	var beam := _mesh_node("Beam", _box(Vector3(1.6, 0.35, 1.0)), _mat("beam", Color(1, 0.3, 0.9, 0.7), true), Vector3.ZERO)
	_add(c, beam)
	c.set("beam_mesh", beam)
	c.set("length", 13.4)
	c.set("width", 2.0)
	c.set("push_dir", Vector3(1, 0, 0))


func _water_wheel(parent: Node, pos: Vector3) -> Node3D:
	var w := StaticBody3D.new()
	w.name = "WaterWheel13"
	w.position = pos
	w.set_script(load(S_WHEEL))
	_add(parent, w)
	_collider(w, _cylinder_shape(1.6, 1.0), Vector3(0, 1.8, 0), Vector3(0, 0, PI / 2))
	var wheel := Node3D.new()
	wheel.name = "Wheel"
	wheel.position = Vector3(0, 1.8, 0)
	wheel.rotation.y = PI / 2
	_add(w, wheel)
	for i in 8:
		var a := TAU * i / 8.0
		var paddle := _mesh_node("Paddle%d" % i, _box(Vector3(0.25, 1.6, 0.8)), _mat("wood", Color(0.4, 0.27, 0.15)),
			Vector3(cos(a) * 0.9, sin(a) * 0.9, 0))
		paddle.rotation.z = a
		_add(wheel, paddle)
	_add(wheel, _mesh_node("Hub", _cylinder(0.35, 0.9), _mat("stone", Color(0.55, 0.5, 0.42)), Vector3.ZERO, Vector3(PI / 2, 0, 0)))
	w.set("wheel", wheel)
	return w


func _lift(parent: Node, n: String, pos: Vector3, source: Node, rise: float) -> void:
	var l := AnimatableBody3D.new()
	l.name = n
	l.position = pos
	l.set_script(load(S_LIFT))
	_add(parent, l)
	_collider(l, _box_shape(Vector3(2.0, 0.4, 3.0)), Vector3.ZERO)
	_add(l, _mesh_node("Slab", _box(Vector3(2.0, 0.4, 3.0)), _mat("stone", Color(0.55, 0.5, 0.42)), Vector3.ZERO))
	_add(l, _mesh_node("Roots", _box(Vector3(1.4, rise, 1.0)), _mat("root", Color(0.45, 0.28, 0.15)), Vector3(0, -rise / 2.0 - 0.2, 0)))
	l.set("source", l.get_path_to(source))
	l.set("rise_height", rise)
	l.set("speed", 2.0)


func _sun_flower(parent: Node, n: String, pos: Vector3, stem: float) -> void:
	## pos.y = mặt đất (stem > 0) hoặc độ cao mặt hoa (stem = 0)
	var b := _dn_block(n, 0)
	b.position = pos
	_add(parent, b)
	var vis := b.get_node("Visual")
	var top := stem
	if stem > 0.0:
		_add(vis, _mesh_node("Stem", _cylinder(0.2, stem), _mat_unique(Color(0.3, 0.6, 0.2)), Vector3(0, stem / 2.0, 0)), true)
	_add(vis, _mesh_node("Petals", _cylinder(1.3, 0.3), _mat_unique(Color(1.0, 0.8, 0.2)), Vector3(0, top - 0.15, 0)), true)
	_add(vis, _mesh_node("Heart", _cylinder(0.5, 0.36), _mat_unique(Color(0.9, 0.45, 0.1)), Vector3(0, top - 0.1, 0)), true)
	var body := StaticBody3D.new()
	body.name = "Body"
	_add(b, body)
	_collider(body, _cylinder_shape(1.3, 0.3), Vector3(0, top - 0.15, 0))


func _moon_bridge(parent: Node, n: String, center: Vector3, size: Vector3) -> void:
	var b := _dn_block(n, 1)
	b.position = center
	_add(parent, b)
	_add(b.get_node("Visual"), _mesh_node("Planks", _box(size), _mat_unique(Color(0.55, 0.65, 1.0)), Vector3.ZERO), true)
	var body := StaticBody3D.new()
	body.name = "Body"
	_add(b, body)
	_collider(body, _box_shape(size), Vector3.ZERO)


## Hàng rào gai ban ngày (chắn đường) chạy từ a tới b
func _thorn_hedge(parent: Node, n: String, a: Vector3, b: Vector3) -> void:
	var blk := _dn_block(n, 0)
	blk.position = (a + b) / 2.0
	var along := b - a
	var length := along.length()
	blk.rotation.y = atan2(along.x, along.z)
	_add(parent, blk)
	var count := int(length / 2.0)
	for i in count:
		_add(blk.get_node("Visual"), _mesh_node("Bush%d" % i, _sphere(1.2), _mat_unique(Color(0.42, 0.14, 0.38)),
			Vector3(0, 1.2, -length / 2.0 + 1.0 + i * 2.0)), true)
	var body := StaticBody3D.new()
	body.name = "Body"
	_add(blk, body)
	_collider(body, _box_shape(Vector3(0.8, 6.0, length)), Vector3(0, 3.0, 0))


func _dn_block(n: String, active_time: int) -> Node3D:
	var b := Node3D.new()
	b.name = n
	b.set_script(load(S_DNBLOCK))
	b.set("active_time", active_time)
	var vis := Node3D.new()
	vis.name = "Visual"
	b.add_child(vis)
	return b


func _ancient_tree(parent: Node, pos: Vector3) -> void:
	var t := StaticBody3D.new()
	t.name = "AncientTree7"
	t.position = pos
	_add(parent, t)
	# Thấp hơn bản cũ (thân 6 m, tán bán kính 3 m ở độ cao 7 m) để tán không che tầng cao phía bắc
	_collider(t, _cylinder_shape(1.1, 4.0), Vector3(0, 2.0, 0))
	_add(t, _mesh_node("Trunk", _cylinder(1.1, 4.0), _mat("bark", Color(0.35, 0.24, 0.15)), Vector3(0, 2.0, 0)))
	_add(t, _mesh_node("Canopy", _sphere(2.2), _mat("leaf", Color(0.2, 0.45, 0.3)), Vector3(0, 4.6, 0)))


## Hàng rào bụi cây trên hàng ô `row` từ cột x0 tới x1, chừa trống các cột trong `gaps`
func _fence_line(parent: Node, n: String, x0: int, x1: int, row: int, gaps: Array) -> void:
	var f := StaticBody3D.new()
	f.name = n
	f.position = Vector3(0, _floor_y(x0, row), 0)
	_add(parent, f)
	for x in range(x0, x1 + 1):
		if x in gaps:
			continue
		_collider(f, _box_shape(Vector3(2.0, 3.0, 1.6)), Vector3(x * CELL + 1, 1.5, row * CELL + 1))
		_add(f, _mesh_node("Bush%d" % x, _sphere(1.15), _mat("hedge", Color(0.2, 0.4, 0.2)), Vector3(x * CELL + 1, 1.1, row * CELL + 1)))


func _hint(parent: Node, cx: float, cz: float, text: String) -> void:
	var h := _area("Hint_%d_%d" % [int(cx), int(cz)], S_HINT, Vector3(4, 4, 4))
	h.position = _p(cx, cz, 2.0)
	h.set("text", text)
	_add(parent, h)
	_add(h, _mesh_node("Stone", _cylinder_tapered(0.25, 0.45, 1.2), _mat("hintstone", Color(0.5, 0.9, 0.7), true), Vector3(0, -1.4, 0)))


func _footprint(parent: Node, pos: Vector3) -> void:
	_add(parent, _mesh_node("Footprint", _disc(0.6), _mat("footprint", Color(0.6, 0.95, 1.0, 0.6), true), pos + Vector3(0, 0.03, 0)))


func _log(parent: Node, pos: Vector3, yaw: float) -> void:
	var b := StaticBody3D.new()
	b.name = "Log%d" % parent.get_child_count()
	b.position = pos
	b.rotation.y = yaw
	_add(parent, b)
	_collider(b, _box_shape(Vector3(3.2, 0.9, 0.9)), Vector3(0, 0.45, 0))
	_add(b, _mesh_node("Wood", _cylinder(0.45, 3.2), _mat("log", Color(0.45, 0.3, 0.17)), Vector3(0, 0.45, 0), Vector3(0, 0, PI / 2)))
	_add(b, _mesh_node("Moss", _box(Vector3(1.4, 0.15, 0.6)), _mat("moss", Color(0.3, 0.55, 0.25)), Vector3(0.4, 0.92, 0)))


func _rock(parent: Node, pos: Vector3) -> void:
	var b := StaticBody3D.new()
	b.name = "Rock%d" % parent.get_child_count()
	b.position = pos
	b.rotation.y = _rng.randf() * TAU
	_add(parent, b)
	var s := _rng.randf_range(0.8, 1.3)
	_collider(b, _sphere_shape(0.8 * s), Vector3(0, 0.5 * s, 0))
	var m := SphereMesh.new()
	m.radius = 0.9 * s
	m.height = 1.3 * s
	m.radial_segments = 6
	m.rings = 3
	_add(b, _mesh_node("Stone", m, _mat("rock", Color(0.52, 0.53, 0.56)), Vector3(0, 0.45 * s, 0)))


func _stump(parent: Node, pos: Vector3) -> void:
	var b := StaticBody3D.new()
	b.name = "Stump%d" % parent.get_child_count()
	b.position = pos
	_add(parent, b)
	_collider(b, _cylinder_shape(0.6, 0.8), Vector3(0, 0.4, 0))
	_add(b, _mesh_node("Wood", _cylinder_tapered(0.55, 0.7, 0.8), _mat("stump", Color(0.5, 0.34, 0.2)), Vector3(0, 0.4, 0)))
	_add(b, _mesh_node("Rings", _cylinder(0.5, 0.05), _mat("stumptop", Color(0.75, 0.6, 0.4)), Vector3(0, 0.82, 0)))


# =====================================================================
# Môi trường
# =====================================================================

func _build_environment() -> void:
	var env_root := _group(_root, "Environment")
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.transform = Transform3D(Basis(Vector3(0.81915206, 0, 0.57357645), Vector3(0.4698463, 0.57357645, -0.6710101),
		Vector3(-0.32898995, 0.81915206, 0.46984634)), Vector3(0, 40, 0))
	sun.light_energy = 0.35
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 80.0
	sun.set_script(load(S_CYCLE))
	sun.set("sun", sun)
	sun.set("current_time", 0.5)
	_add(env_root, sun)
	var sky := Sky.new()
	sky.sky_material = ProceduralSkyMaterial.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.53
	env.ambient_light_energy = 0.72
	env.fog_enabled = true
	env.fog_light_color = Color(0.55, 0.68, 0.7)
	env.fog_density = 0.0015
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = env
	_add(env_root, we)


# =====================================================================
# Hàm hỗ trợ tạo node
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


func _collider(body: Node, shape: Shape3D, pos: Vector3, rot := Vector3.ZERO) -> void:
	var cs := CollisionShape3D.new()
	cs.name = "Shape%d" % body.get_child_count()
	cs.shape = shape
	cs.position = pos
	cs.rotation = rot
	_add(body, cs)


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
	if color.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.render_priority = 21
	if glow:
		m.emission_enabled = true
		m.emission = Color(color.r, color.g, color.b)
		m.emission_energy_multiplier = 0.6
	_mats[key] = m
	return m


func _mat_unique(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	return m


func _box(size: Vector3) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = size
	return m


func _sphere(r: float) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	return m


func _cylinder(r: float, h: float) -> CylinderMesh:
	return _cylinder_tapered(r, r, h)


func _cylinder_tapered(top: float, bottom: float, h: float) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = top
	m.bottom_radius = bottom
	m.height = h
	return m


func _cone(r: float, h: float) -> CylinderMesh:
	return _cylinder_tapered(0.0, r, h)


func _disc(r: float) -> CylinderMesh:
	return _cylinder(r, 0.04)


func _ring(r: float) -> TorusMesh:
	var m := TorusMesh.new()
	m.inner_radius = r - 0.08
	m.outer_radius = r
	return m


func _box_shape(size: Vector3) -> BoxShape3D:
	var s := BoxShape3D.new()
	s.size = size
	return s


func _sphere_shape(r: float) -> SphereShape3D:
	var s := SphereShape3D.new()
	s.radius = r
	return s


func _cylinder_shape(r: float, h: float) -> CylinderShape3D:
	var s := CylinderShape3D.new()
	s.radius = r
	s.height = h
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


## Thêm node vào cây, gán owner cho cả cây con (trừ con của scene instance).
func _add(parent: Node, node: Node, _force_owner := false) -> void:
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
