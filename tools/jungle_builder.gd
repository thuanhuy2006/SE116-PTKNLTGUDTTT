class_name JungleBuilder
extends RefCounted

## Dựng màn 1-1 RỪNG RẬM theo GDD v2 ra levels/forest/jungle.tscn (Foxy3D, chiến đấu là chính).
## Chạy bằng tools/build_jungle.gd (File → Run). GHI ĐÈ file – đã chỉnh tay trong scene thì đừng chạy lại.
##
## Lưới ô 2 × 2 m: cột = x (tây → đông), hàng = z (bắc → nam; camera nhìn từ phía nam).
## Mọi ô mặc định là rừng cây (không đi qua được); AREAS khoét ra mặt bằng đi được với độ cao h
## (mặt đất ở y = 2h + 1). RAVINES là vực, STAIRS là bậc thang đi lên phía bắc.
## Bố cục (hub & 2 nhánh, GDD 6.1 / 6.5):
##   A Bìa rừng (xuất phát) → dây leo chắn lối → B Bãi thỏ → C Bãi cỏ ong → bậc lên D Hub lửa trại.
##   Từ Hub: TÂY → E Rừng trăng (khu ngày đêm, dây gai, đường đá trăng qua vực → F Lùm sói đêm canh rương);
##           ĐÔNG → G Lối lợn rừng (cây giữa lối) → H Bãi bọ giáp (khúc gỗ, hang đá – cần Búa) → bậc lên
##           J Đấu trường rễ (2 đợt quái). Thắng: mở đường tắt về Hub (phía tây) và cổng boss (phía bắc).
##   Khu ẩn: hang sau tảng đá (Búa) ở H, đống lá khô che hang (Quạt) ở A, mắt công tắc bên kia vực (Súng) ở C.

const OUTPUT := "res://levels/forest/jungle.tscn"
const TERRAIN_LIB := "res://assets/meshlib/forest_library.meshlib"
const PLAYER_SCENE := "res://entities/player_3d/foxy_3d.tscn"
const TREE_SCENE := "res://entities/objects/trees/forest_tree.tscn"
const HUD_SCENE := "res://ui/hud/game_hud.tscn"

const S_LEVEL := "res://scripts/level.gd"
const S_CYCLE := "res://scripts/day_night_cylce.gd"
const S_CHECKPOINT := "res://components/checkpoint.gd"
const S_KILL := "res://components/kill_zone.gd"
const S_GOAL := "res://components/level_goal.gd"
const S_HINT := "res://components/puzzle/hint_stone.gd"
const S_ZONE := "res://components/day_night_zone.gd"
const S_NIGHT := "res://components/night_spawner.gd"
const S_ARENA := "res://components/arena_encounter.gd"
const S_DNBLOCK := "res://components/puzzle/day_night_block.gd"
const S_FIREFLY := "res://components/fireflies.gd"
const S_HOST := "res://ui/hud/hud_host.gd"
const S_RABBIT := "res://entities/enemies/forest/rabbit.gd"
const S_BEE := "res://entities/enemies/forest/bee.gd"
const S_BOAR := "res://entities/enemies/forest/boar.gd"
const S_BEETLE := "res://entities/enemies/forest/armored_beetle.gd"
const S_WOLF := "res://entities/enemies/forest/night_wolf.gd"

const CELL := 2.0
const W := 60
const D := 48
const MARGIN := 6
const BASE_LEVEL := -3
const RAVINE_H := -2
## Cây chỉ trồng trong phạm vi này (ô) quanh chỗ đi được – xa hơn camera không thấy
const TREE_RANGE := 6

## [tên, x0, z0, x1, z1, h] – hình chữ nhật đi được (tính cả 2 đầu)
const AREAS := [
	["A_BiaRung", 4, 39, 13, 45, 0],
	["A_B", 7, 35, 9, 38, 0],
	["K_HangLa", 1, 40, 2, 42, 0],
	["K_LoiHangLa", 3, 41, 3, 41, 0],
	["B_BaiTho", 3, 26, 16, 34, 0],
	["B_C", 17, 29, 19, 31, 0],
	["C_BaiCo", 20, 28, 35, 43, 0],
	["C_GoXa", 40, 36, 43, 41, 0],
	["D_Hub", 24, 16, 35, 26, 1],
	["D_E", 18, 19, 23, 21, 1],
	["E_RungTrang", 2, 14, 17, 24, 1],
	["F_LumSoi", 2, 4, 12, 9, 1],
	["G_LoiLon", 36, 18, 47, 21, 1],
	["H_BaiBo", 44, 22, 55, 33, 1],
	["I_HangDa", 47, 35, 52, 38, 1],
	["I_LoiHang", 49, 34, 50, 34, 1],
	["H_J", 49, 16, 51, 21, 1],
	["J_DauTruong", 38, 3, 55, 14, 2],
	["D_J", 30, 8, 32, 14, 2],
	["D_J2", 33, 8, 37, 10, 2],
	["J_Boss", 45, 0, 48, 2, 2],
]
## [x0, z0, x1, z1] – vực
const RAVINES := [[36, 36, 39, 41], [2, 10, 17, 13]]
## [x, z, độ cao thấp] – bậc thang đi lên phía bắc
const STAIRS := [[27, 27, 0], [28, 27, 0], [29, 27, 0], [49, 15, 1], [50, 15, 1], [51, 15, 1],
	[30, 15, 1], [31, 15, 1], [32, 15, 1]]
## Ô cây đứng giữa lối (cho Lợn rừng đâm vào)
const PILLAR_TREES := [[40, 18], [43, 21], [46, 19], [50, 26], [47, 30]]
## [x0, z0, x1, z1] – ô đặt tường bụi (bushwall) thay cho cây; dùng ở mép BẮC / ĐÔNG / TÂY
const HEDGES := [
	[38, 2, 44, 2], [49, 2, 55, 2],            # bắc đấu trường (chừa cổng boss)
	[56, 3, 56, 14],                            # đông đấu trường
	[37, 3, 37, 7], [37, 11, 37, 14],           # tây đấu trường (chừa đường tắt)
	[3, 25, 16, 25],                            # bắc bãi thỏ
	[2, 3, 12, 3],                              # bắc lùm sói
	[56, 22, 56, 33],                           # đông bãi bọ giáp
	[36, 27, 36, 35],                           # đông bãi cỏ
]

const WALL_ROT := {"south": 0, "north": 10, "west": 22, "east": 16}
const CORNER_ROT := {Vector2i(1, 1): 0, Vector2i(-1, 1): 22, Vector2i(-1, -1): 10, Vector2i(1, -1): 16}
const DIRS := {"south": Vector2i(0, 1), "north": Vector2i(0, -1), "west": Vector2i(-1, 0), "east": Vector2i(1, 0)}

const K_GROUND := 0
const K_TREE := 1
const K_RAVINE := 2
const K_STAIR := 3
const K_HEDGE := 4

var _kind := {}
var _h := {}
var _rng := RandomNumberGenerator.new()
var _terrain: GridMap
var _terrain2: GridMap
var _lib: MeshLibrary
var _root: Node3D
var _gp: Node3D
var _notes: Node3D
var _mats := {}


func build(output := OUTPUT) -> Error:
	_rng.seed = 1101
	_parse()
	_root = Node3D.new()
	_root.name = "Jungle"
	_root.set_script(load(S_LEVEL))
	_build_environment()
	_build_terrain()
	_build_trees()
	_build_hedges()
	_gp = _group(_root, "Gameplay")
	_notes = _group(_root, "EditorNotes")
	_build_checkpoints()
	_section_start()
	_section_meadow()
	_section_hub()
	_section_moon_forest()
	_section_east()
	_section_arena()
	_section_decor()

	var hud := CanvasLayer.new()
	hud.name = "HUD"
	_add(_root, hud)
	var game_hud: Control = load(HUD_SCENE).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	game_hud.name = "GameHud"
	_add(hud, game_hud)
	var host := Node.new()
	host.name = "HudHost"
	host.set_script(load(S_HOST))
	host.set("hud", game_hud)
	_add(_root, host)

	var spawn := Marker3D.new()
	spawn.name = "SpawnPoint"
	spawn.position = _p(8.5, 43.5, 0.3)
	_add(_gp, spawn)
	var player: Node3D = load(PLAYER_SCENE).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	player.name = "Player"
	player.position = spawn.position
	player.set("max_health", 100)
	# Tắt HUD Nội Tại dựng sẵn của Foxy3D để tránh trùng với thanh tài nguyên vũ khí của GameHud.
	player.set("show_passive_hud", false)
	_add(_root, player)
	_root.set("player", player)
	_root.set("spawn_point", spawn)
	# HudHost.player gán SAU khi player được tạo — Node export sẽ pack thành NodePath
	# (cùng cơ chế với _root.set("player", ...) ngay trên).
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
	print("Đã dựng %s" % output)
	return OK


# =====================================================================
# Bản đồ
# =====================================================================

func _parse() -> void:
	for z in range(-MARGIN, D + MARGIN):
		for x in range(-MARGIN, W + MARGIN):
			_kind[Vector2i(x, z)] = K_TREE
	for a in AREAS:
		for z in range(a[2], a[4] + 1):
			for x in range(a[1], a[3] + 1):
				_kind[Vector2i(x, z)] = K_GROUND
				_h[Vector2i(x, z)] = a[5]
	for r in RAVINES:
		for z in range(r[1], r[3] + 1):
			for x in range(r[0], r[2] + 1):
				_kind[Vector2i(x, z)] = K_RAVINE
				_h[Vector2i(x, z)] = RAVINE_H
	for s in STAIRS:
		_kind[Vector2i(s[0], s[1])] = K_STAIR
		_h[Vector2i(s[0], s[1])] = s[2]
	for t in PILLAR_TREES:
		_kind[Vector2i(t[0], t[1])] = K_TREE
	for hd in HEDGES:
		for z in range(hd[1], hd[3] + 1):
			for x in range(hd[0], hd[2] + 1):
				if _kind[Vector2i(x, z)] == K_TREE:
					_kind[Vector2i(x, z)] = K_HEDGE
	# Nền dưới cây / tường bụi = độ cao ô đi được gần nhất (loang)
	var q: Array[Vector2i] = []
	for c in _kind:
		if _h.has(c) and _kind[c] != K_RAVINE:
			q.append(c)
	var i := 0
	while i < q.size():
		var c: Vector2i = q[i]
		i += 1
		for dd: Vector2i in DIRS.values():
			var n := c + dd
			if (_kind.get(n, -1) == K_TREE or _kind.get(n, -1) == K_HEDGE) and not _h.has(n):
				_h[n] = _h[c] + (1 if _kind[c] == K_STAIR else 0)
				q.append(n)
	for c in _kind:
		if not _h.has(c):
			_h[c] = 0


func _walkable(c: Vector2i) -> bool:
	var k: int = _kind.get(c, K_TREE)
	return k == K_GROUND or k == K_STAIR


func _height(x: int, z: int) -> int:
	var c := Vector2i(x, z)
	return _h[c] if _h.has(c) else BASE_LEVEL - 1


func _y(h: int) -> float:
	return h * CELL + 1.0


## Điểm thế giới theo tọa độ ô (cx + 0.5 = tâm ô), trên mặt đất ô đó (+dy)
func _p(cx: float, cz: float, dy := 0.0) -> Vector3:
	var h: int = _h.get(Vector2i(floori(cx), floori(cz)), 0)
	return Vector3(cx * CELL, _y(h) + dy, cz * CELL)


# =====================================================================
# Địa hình (GridMap forest_library, cùng quy tắc với màn rừng cũ)
# =====================================================================

func _build_terrain() -> void:
	_lib = load(TERRAIN_LIB)
	_terrain = _new_gridmap("Terrain")
	_terrain2 = _new_gridmap("TerrainInnerWalls")
	for s in STAIRS:
		_set_cell(_terrain, Vector3i(s[0], s[2] + 1, s[1]), "stair_small_left" if s[0] % 2 == 0 else "stair_small_right", 0, true)
	for c: Vector2i in _kind:
		var floor_item := _pick(["floor_ground_0", "floor_ground_1", "floor_ground_2", "floor_ground_3"], [70, 10, 10, 10])
		_set_cell(_terrain, Vector3i(c.x, _h[c], c.y), floor_item, 0, true)
	for c: Vector2i in _kind:
		_walls(c.x, c.y, _h[c])
	for c: Vector2i in _kind:
		_corners(c.x, c.y, _h[c])
	var under := MeshInstance3D.new()
	under.name = "Underground"
	under.mesh = _box(Vector3((W + MARGIN * 2) * CELL + 60, 1, (D + MARGIN * 2) * CELL + 60))
	under.material_override = _mat("underground", Color(0.12, 0.2, 0.16))
	under.position = Vector3(W, BASE_LEVEL * CELL - 1.0, D)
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
			elif _kind.get(Vector2i(pos.x, pos.z), -1) == K_STAIR and y == _h[Vector2i(pos.x, pos.z)] + 1:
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


func _pick(items: Array, weights: Array) -> String:
	var total := 0
	for w in weights:
		total += w
	var r := _rng.randi_range(0, total - 1)
	for i in items.size():
		r -= weights[i]
		if r < 0:
			return items[i]
	return items[0]


# =====================================================================
# Cây rừng: forest_tree.tscn. Cỡ cây chọn theo khoảng cách tới chỗ đi được ở phía BẮC
# (camera nhìn từ phía nam: cây ngay nam lối đi phải thấp để không che Foxy)
# =====================================================================

func _build_trees() -> void:
	var forest := _group(_root, "Forest")
	var scene: PackedScene = load(TREE_SCENE)
	var cells: Array[Vector2i] = []
	for c: Vector2i in _kind:
		if _kind[c] == K_TREE and _near_walkable(c, TREE_RANGE):
			cells.append(c)
	cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or (a.y == b.y and a.x < b.x))
	for c in cells:
		var t: Node3D = scene.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
		t.name = "Tree_%d_%d" % [c.x, c.y]
		t.position = Vector3(c.x * CELL + 1, _y(_h[c]), c.y * CELL + 1)
		t.set("size", _tree_size(c))
		_add(forest, t)


func _near_walkable(c: Vector2i, r: int) -> bool:
	for dz in range(-r, r + 1):
		for dx in range(-r, r + 1):
			if _walkable(c + Vector2i(dx, dz)):
				return true
	return false


## 0 BUSH, 1 SMALL, 2 MEDIUM, 3 NORMAL, 4 TALL (enum ForestTree.Size)
func _tree_size(c: Vector2i) -> int:
	var nearest := 99
	for dz in range(1, 7):
		for dx in range(-2, 3):
			var w := c + Vector2i(dx, -dz)
			if _walkable(w) and _h[w] >= _h[c] - 1:
				nearest = mini(nearest, dz)
	# Cây giữa lối (cột cho lợn rừng đâm): vừa phải để vẫn thấy Foxy phía sau
	if _walkable(c + Vector2i(1, 0)) and _walkable(c + Vector2i(-1, 0)):
		return 1
	match nearest:
		1, 2:
			return 0
		3:
			return 1
		4:
			return 2
		5, 6:
			return 3
	return 4 if _rng.randf() < 0.45 else 3


func _build_hedges() -> void:
	var g := _group(_root, "Hedges")
	var script: Script = load("res://entities/objects/hedge/hedge_wall.gd")
	var i := 0
	for hd in HEDGES:
		var horizontal: bool = hd[2] - hd[0] >= hd[3] - hd[1]
		var cells: int = (hd[2] - hd[0] + 1) if horizontal else (hd[3] - hd[1] + 1)
		# Chia thành đoạn ≤ 12 m cho tự nhiên
		var seg_cells := 5
		var start := 0
		while start < cells:
			var n := mini(seg_cells, cells - start)
			var w: StaticBody3D = script.new()
			w.name = "Hedge%d" % i
			i += 1
			var cx: float
			var cz: float
			if horizontal:
				cx = hd[0] + start + n / 2.0
				cz = hd[1] + 0.5
			else:
				cx = hd[0] + 0.5
				cz = hd[1] + start + n / 2.0
				w.rotation.y = PI / 2
			var cell := Vector2i(floori(cx), floori(cz))
			w.position = Vector3(cx * CELL, _y(_h[cell]), cz * CELL)
			w.set("length", n * CELL + 0.6)
			w.set("height", _rng.randf_range(3.6, 4.4))
			w.set("depth", 2.4)
			_add(g, w)
			start += n


# =====================================================================
# Môi trường
# =====================================================================

func _build_environment() -> void:
	var env_root := _group(_root, "Environment")
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.position = Vector3(W, 40, D)
	sun.rotation_degrees = Vector3(-35, 30, 0)
	sun.light_energy = 0.35
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 60.0
	sun.set_script(load(S_CYCLE))
	sun.set("sun", sun)
	sun.set("current_time", 0.5)
	sun.set("handle_input", false)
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


func _build_checkpoints() -> void:
	var cps := [[8.5, 41.5], [28.5, 21.5], [20, 20.5], [50.5, 18.5]]
	var i := 1
	for c in cps:
		var cp := _area("Checkpoint%02d" % i, S_CHECKPOINT, Vector3(3, 4, 3))
		cp.position = _p(c[0], c[1], 2.0)
		_add(_gp, cp)
		var stone := MeshInstance3D.new()
		stone.name = "Stone"
		var cm := CylinderMesh.new()
		cm.top_radius = 0.3
		cm.bottom_radius = 0.45
		cm.height = 1.2
		cm.radial_segments = 6
		var sm := StandardMaterial3D.new()
		sm.albedo_color = Color(0.55, 0.55, 0.6)
		cm.material = sm
		stone.mesh = cm
		stone.position = Vector3(0, -1.4, 0)
		_add(cp, stone)
		cp.set("stone", stone)
		i += 1
	var kill := _area("KillZone", S_KILL, Vector3((W + 2 * MARGIN) * CELL, 1.5, (D + 2 * MARGIN) * CELL))
	kill.position = Vector3(W, _y(RAVINE_H) + 1.0, D)
	_add(_gp, kill)


# =====================================================================
# Các khu
# =====================================================================

## A Bìa rừng + B Bãi thỏ: dạy chém dây leo, combo kiếm với 2 Thỏ đơn lẻ. Khu ẩn: hang lá (Quạt)
func _section_start() -> void:
	var g := _group(_gp, "S1_BiaRung")
	_note(8.5, 42, "A · BÌA RỪNG (xuất phát)")
	_hint(g, 7, 40.5, "Tinh linh Cổ thụ: Dây leo nhiễm chắn lối rồi – dùng kiếm mở đường đi con! (J để chém)")
	var vine: Node3D = load("res://components/puzzle/cuttable_vine.gd").new()
	vine.name = "VineGate_A"
	vine.position = _p(8.5, 37.0)
	vine.set("width", 6.4)
	_add(g, vine)
	# Khu ẩn: đống lá khô che hang (Quạt)
	var leaf: Node3D = load("res://components/puzzle/weapon_obstacle.gd").new()
	leaf.name = "LeafPile_Quat"
	leaf.position = _p(3.5, 41.5)
	leaf.set("kind", 1)
	leaf.set("size", Vector3(2.2, 2.0, 2.4))
	_add(g, leaf)
	_chest(g, 1.5, 41, "Rương khu ẩn (Quạt)")
	_note(1.5, 42.5, "Khu ẩn · hang lá khô – cần QUẠT")
	_log(g, 12, 44.2, 0.0)

	var b := _group(_gp, "S2_BaiTho")
	_note(9, 30, "B · BÃI THỎ – 2 Thỏ đơn lẻ dạy combo")
	_hint(b, 8.5, 34, "Thỏ nhiễm lao tới thì chém liền 3 nhát (J J J) – nhát thứ ba đẩy lùi nó.")
	_enemy(b, S_RABBIT, 6, 29, 0.0)
	_enemy(b, S_RABBIT, 13, 28, 0.0)
	_log(b, 4.5, 33.2, 0.4)


## C Bãi cỏ ong: đàn 3 Ong dạy nhảy chém. Khu ẩn: mắt công tắc bên kia vực (Súng)
func _section_meadow() -> void:
	var g := _group(_gp, "S3_BaiCo")
	_note(27, 36, "C · BÃI CỎ ONG – đàn 3 Ong, dạy nhảy chém")
	_hint(g, 21.5, 30, "Ong bay cao – chờ nó bổ nhào xuống đất rồi chém, hoặc nhảy lên chém (Space rồi J).")
	for i in 3:
		var a := i * TAU / 3.0
		_enemy(g, S_BEE, 28 + cos(a) * 1.5, 34 + sin(a) * 1.5, 0.0)
	_log(g, 33.5, 42.2, 0.0)
	_log(g, 21.5, 41.5, 1.2)
	# Khu ẩn: mắt công tắc bên kia vực (Súng) – bắn trúng sẽ thả cầu (chưa làm Súng)
	var eye: Node3D = load("res://components/puzzle/weapon_obstacle.gd").new()
	eye.name = "EyeSwitch_Sung"
	eye.position = _p(40.6, 38.5)
	eye.rotation.y = -PI / 2
	eye.set("kind", 2)
	eye.set("size", Vector3(1.0, 2.6, 1.0))
	_add(g, eye)
	_chest(g, 42.5, 40, "Rương khu ẩn (Súng)")
	_note(41.5, 37, "Khu ẩn · gò xa bên kia vực – cần SÚNG bắn mắt công tắc")


## D Hub lửa trại: nghỉ chân, ngã ba tây / đông / bắc
func _section_hub() -> void:
	var g := _group(_gp, "S4_Hub")
	_note(29.5, 19, "D · HUB LỬA TRẠI – tây: Rừng trăng · đông: Lối lợn rừng · bắc: đường tắt (mở sau đấu trường)")
	_campfire(g, 29.5, 20.5)
	_hint(g, 27.5, 24.5, "Lửa trại: nghỉ chân ở đây. Tây là Rừng trăng, đông là lối lợn rừng. Hạ hết quái ở đấu trường phía bắc để mở cổng boss.")


## E Rừng trăng (khu ngày đêm) + F Lùm sói: dây leo gai, đường đá trăng, Sói đêm canh rương
func _section_moon_forest() -> void:
	var g := _group(_gp, "S5_RungTrang")
	_note(9.5, 19, "E · RỪNG TRĂNG – KHU NGÀY ĐÊM (U)")
	_note(7, 6, "F · LÙM SÓI – ban đêm có 2 Sói nhiễm canh rương")
	var zone := _area("DayNightZone", S_ZONE, Vector3(22 * CELL, 14, 24 * CELL))
	zone.position = Vector3(12 * CELL, _y(1) + 3.0, 14 * CELL)
	zone.set("zone_name", "Rừng trăng")
	_add(g, zone)
	# Dây leo gai chắn lối vào (ban ngày): chém dọn được, 10 s mọc lại
	_add(g, ThornHedge.make("ThornHedge_Loi", _p(21.0, 20.5), 6.4, PI / 2))
	_hint(g, 25.5, 20.5, "Dây leo gai mọc dày ban ngày – chém dọn rồi đi nhanh, nó mọc lại sau 10 giây!")
	# Dây gai quanh tảng đá có hoa trăng (trang trí) trong rừng trăng
	_add(g, ThornHedge.make("ThornHedge_Ring1", _p(8.0, 17.0), 5.0, 0.0))
	_add(g, ThornHedge.make("ThornHedge_Ring2", _p(13.0, 21.0), 4.0, 0.6))
	_hint(g, 15.5, 20.5, "Rừng trăng: bấm U để đổi ngày / đêm. Đêm xuống, đá trăng hiện ra bắc qua vực… nhưng sói cũng ra săn.")
	_enemy(g, S_RABBIT, 5, 21, 0.0)
	_enemy(g, S_RABBIT, 11, 16, 0.0)
	# Đường đá trăng qua vực: chỉ có ban đêm
	var path := _group(g, "MoonPath")
	for z in range(10, 14):
		for x in [6, 7]:
			_moon_tile(path, x, z)
	_note(7, 12, "Đường đá trăng – chỉ hiện ban đêm")
	# Sói đêm canh rương
	var night := Node3D.new()
	night.name = "NightWolves"
	night.set_script(load(S_NIGHT))
	_add(g, night)
	_enemy(night, S_WOLF, 5.5, 6.5, 0.0, false)
	_enemy(night, S_WOLF, 9.5, 6.0, 0.0, false)
	_chest(g, 7.5, 4.8, "Rương Lùm sói")
	var ff := Node3D.new()
	ff.name = "Fireflies"
	ff.set_script(load(S_FIREFLY))
	ff.position = _p(9, 19, 1.2)
	ff.set("count", 18)
	ff.set("spread", 7.0)
	_add(g, ff)
	var ff2 := ff.duplicate()
	ff2.name = "Fireflies2"
	ff2.position = _p(7, 6.5, 1.2)
	_add(g, ff2)


## G Lối lợn rừng + H Bãi bọ giáp + I Hang đá (Búa)
func _section_east() -> void:
	var g := _group(_gp, "S6_LoiLon")
	_note(41, 19.5, "G · LỐI LỢN RỪNG – cây giữa lối để lợn đâm vào")
	_hint(g, 37.5, 20, "Lợn rừng gồng lên (vệt đỏ) thì né sang bên – để nó đâm vào cây sẽ choáng!")
	_enemy(g, S_BOAR, 45.5, 20, -PI / 2)
	var h := _group(_gp, "S7_BaiBo")
	_note(50, 28, "H · BÃI BỌ GIÁP – Bọ giáp tím đầu tiên + 2 Thỏ")
	_hint(h, 46, 23.5, "Tinh linh: Bọ giáp có mai tinh thể phía trước – vòng ra sau lưng mà chém!")
	_enemy(h, S_BEETLE, 50.5, 28.5, PI)
	_enemy(h, S_RABBIT, 53.5, 31, 0.0)
	_enemy(h, S_RABBIT, 46, 31.5, 0.0)
	_log(h, 54.5, 24, PI / 2)
	_log(h, 45.5, 27.5, 0.3)
	# Khu ẩn: tảng đá chắn hang (Búa)
	var boulder: Node3D = load("res://components/puzzle/weapon_obstacle.gd").new()
	boulder.name = "Boulder_Bua"
	boulder.position = _p(50.0, 34.5)
	boulder.set("kind", 0)
	boulder.set("size", Vector3(4.2, 2.6, 2.0))
	_add(h, boulder)
	_chest(h, 50, 37, "Rương hang đá (Búa)")
	_enemy(h, S_BEETLE, 48.5, 36.5, 0.0)
	_note(50, 36, "Khu ẩn · hang sau tảng đá – cần BÚA (phím 4)")


## J Đấu trường rễ: 2 đợt quái. Thắng → mở đường tắt về hub và cổng boss
func _section_arena() -> void:
	var g := _group(_gp, "S8_DauTruong")
	_note(46.5, 8.5, "J · ĐẤU TRƯỜNG RỄ – đợt 1: 3 Thỏ + 3 Ong · đợt 2: Lợn rừng + 2 Thỏ")
	var gate_s: Node3D = load("res://components/puzzle/vine_gate.gd").new()
	gate_s.name = "Gate_South"
	gate_s.position = _p(50.5, 14.9)
	gate_s.set("width", 6.6)
	gate_s.set("start_open", true)
	_add(g, gate_s)
	var gate_w: Node3D = load("res://components/puzzle/vine_gate.gd").new()
	gate_w.name = "Gate_Shortcut"
	gate_w.position = _p(37.9, 9.5)
	gate_w.rotation.y = PI / 2
	gate_w.set("width", 6.6)
	gate_w.set("label_text", "Đường tắt – mở khi đấu trường được thanh tẩy")
	_add(g, gate_w)
	var gate_n: Node3D = load("res://components/puzzle/vine_gate.gd").new()
	gate_n.name = "Gate_Boss"
	gate_n.position = _p(47.0, 2.9)
	gate_n.set("width", 8.6)
	gate_n.set("height", 4.5)
	gate_n.set("label_text", "Cổng boss – Ký sinh Gai")
	_add(g, gate_n)

	var arena := _area("Arena", S_ARENA, Vector3(15 * CELL, 8, 9 * CELL))
	arena.position = _p(47, 8.5, 3.0)
	arena.set("title", "Đấu trường rễ")
	_add(g, arena)
	var lock: Array[NodePath] = [arena.get_path_to(gate_s), arena.get_path_to(gate_w)]
	var reward: Array[NodePath] = [arena.get_path_to(gate_w), arena.get_path_to(gate_n)]
	arena.set("lock_gates", lock)
	arena.set("reward_gates", reward)
	var w1 := _group(arena, "Wave1")
	for p in [[42, 6], [52, 6], [47, 11]]:
		_enemy(w1, S_RABBIT, p[0], p[1], 0.0, false, arena)
	for i in 3:
		var a := i * TAU / 3.0
		_enemy(w1, S_BEE, 47 + cos(a) * 1.5, 6 + sin(a) * 1.5, 0.0, false, arena)
	var w2 := _group(arena, "Wave2")
	_enemy(w2, S_BOAR, 47, 5, 0.0, false, arena)
	_enemy(w2, S_RABBIT, 41, 12, 0.0, false, arena)
	_enemy(w2, S_RABBIT, 53, 12, 0.0, false, arena)
	# Cột cây trong đấu trường để lợn đâm
	for t in [[42, 9], [52, 9]]:
		var st := StaticBody3D.new()
		st.name = "Stump%d" % t[0]
		st.position = _p(t[0] + 0.5, t[1] + 0.5)
		_add(g, st)
		var cs := CollisionShape3D.new()
		cs.name = "Shape"
		var cyl := CylinderShape3D.new()
		cyl.radius = 0.75
		cyl.height = 2.0
		cs.shape = cyl
		cs.position.y = 1.0
		_add(st, cs)
		var mi := MeshInstance3D.new()
		mi.name = "Wood"
		var cm := CylinderMesh.new()
		cm.top_radius = 0.65
		cm.bottom_radius = 0.85
		cm.height = 1.6
		cm.radial_segments = 8
		mi.mesh = cm
		mi.material_override = _mat("stump", Color(0.42, 0.3, 0.2))
		mi.position.y = 0.8
		_add(st, mi)

	# Đích: sau cổng boss (màn 1-B)
	var goal := _area("BossGate_Goal", S_GOAL, Vector3(8, 4, 3))
	goal.position = _p(47, 0.8, 2.0)
	_add(g, goal)
	_note(47, 1, "→ Màn 1-B: Boss Ký sinh Gai")


func _section_decor() -> void:
	var g := _group(_root, "Decor")
	var flowers := [Color(1, 0.85, 0.3), Color(1, 0.55, 0.7), Color(0.75, 0.8, 1.0), Color(1, 1, 1)]
	var n := 0
	for c: Vector2i in _kind:
		if not _walkable(c) or _kind[c] == K_STAIR:
			continue
		var r := _rng.randf()
		if r < 0.05:
			var f := MeshInstance3D.new()
			f.name = "Flower%d" % n
			f.mesh = _flower_mesh()
			f.material_override = _mat("flower%d" % (n % 4), flowers[n % 4])
			f.position = _p(c.x + _rng.randf_range(0.2, 0.8), c.y + _rng.randf_range(0.2, 0.8), 0.0)
			f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_add(g, f)
			n += 1
		elif r < 0.075 and _edge_cell(c):
			var rock := MeshInstance3D.new()
			rock.name = "Rock%d" % n
			var s := SphereMesh.new()
			s.radius = 0.5
			s.height = 1.0
			s.radial_segments = 6
			s.rings = 3
			rock.mesh = s
			rock.material_override = _mat("rock", Color(0.5, 0.52, 0.5))
			var k := _rng.randf_range(0.4, 0.8)
			rock.scale = Vector3(k * 1.3, k * 0.7, k)
			rock.position = _p(c.x + 0.5, c.y + 0.5, 0.1)
			rock.rotation.y = _rng.randf() * TAU
			_add(g, rock)
			n += 1


## Ô đi được nằm sát rìa (để đá trang trí không chắn giữa đấu trường)
func _edge_cell(c: Vector2i) -> bool:
	for d: Vector2i in DIRS.values():
		if not _walkable(c + d):
			return true
	return false


# =====================================================================
# Đồ vật
# =====================================================================

func _enemy(parent: Node, script_path: String, cx: float, cz: float, yaw: float, active := true, _arena: Node = null) -> Node3D:
	var e: Node3D = load(script_path).new()
	e.name = "%s%d" % [script_path.get_file().get_basename().to_pascal_case(), parent.get_child_count()]
	e.position = _p(cx, cz, 0.05) - _offset(parent)
	e.rotation.y = yaw
	e.set("start_active", active)
	_add(parent, e)
	return e


## Tổng vị trí của các node cha (để đặt con theo tọa độ thế giới; builder không xoay node nhóm)
func _offset(n: Node) -> Vector3:
	var o := Vector3.ZERO
	while n != null and n != _root:
		if n is Node3D:
			o += (n as Node3D).position
		n = n.get_parent()
	return o


func _moon_tile(parent: Node, x: int, z: int) -> void:
	var t := Node3D.new()
	t.name = "MoonStone_%d_%d" % [x, z]
	t.set_script(load(S_DNBLOCK))
	t.position = Vector3(x * CELL + 1, _y(1) - 0.25, z * CELL + 1)
	t.set("active_time", 1)
	t.set("ghost_alpha", 0.18)
	_add(parent, t)
	var vis := Node3D.new()
	vis.name = "Visual"
	_add(t, vis)
	var mi := MeshInstance3D.new()
	mi.name = "Stone"
	mi.mesh = _box(Vector3(1.9, 0.5, 1.9))
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.62, 0.7, 1.0)
	m.emission_enabled = true
	m.emission = Color(0.45, 0.55, 1.0)
	m.emission_energy_multiplier = 0.6
	mi.set_surface_override_material(0, m)
	_add(vis, mi)
	var body := StaticBody3D.new()
	body.name = "Body"
	_add(t, body)
	var cs := CollisionShape3D.new()
	cs.name = "Shape"
	var bs := BoxShape3D.new()
	bs.size = Vector3(2.0, 0.5, 2.0)
	cs.shape = bs
	_add(body, cs)


func _log(parent: Node, cx: float, cz: float, yaw: float) -> void:
	var l: Node3D = load("res://components/puzzle/choppable_log.gd").new()
	l.name = "Log%d" % parent.get_child_count()
	l.position = _p(cx, cz)
	l.rotation.y = yaw
	_add(parent, l)


func _chest(parent: Node, cx: float, cz: float, text: String) -> void:
	var c := StaticBody3D.new()
	c.name = "ChestSpot%d" % parent.get_child_count()
	c.position = _p(cx, cz)
	c.add_to_group("chest_spot", true)
	_add(parent, c)
	var cs := CollisionShape3D.new()
	cs.name = "Shape"
	var bs := BoxShape3D.new()
	bs.size = Vector3(1.4, 1.0, 0.9)
	cs.shape = bs
	cs.position.y = 0.5
	_add(c, cs)
	var body := MeshInstance3D.new()
	body.name = "Box"
	body.mesh = _box(Vector3(1.3, 0.75, 0.85))
	body.material_override = _mat("chest", Color(0.55, 0.36, 0.2))
	body.position.y = 0.375
	_add(c, body)
	var lid := MeshInstance3D.new()
	lid.name = "Lid"
	lid.mesh = _box(Vector3(1.35, 0.25, 0.9))
	lid.material_override = _mat("chest_lid", Color(0.48, 0.3, 0.17))
	lid.position.y = 0.87
	_add(c, lid)
	var band := MeshInstance3D.new()
	band.name = "Band"
	band.mesh = _box(Vector3(0.18, 1.02, 0.92))
	band.material_override = _mat("gold", Color(0.95, 0.78, 0.3))
	band.position.y = 0.5
	_add(c, band)
	_note_at(c.position + Vector3(0, 1.8, 0), text + " (chưa có chức năng)")


func _campfire(parent: Node, cx: float, cz: float) -> void:
	var f := Node3D.new()
	f.name = "Campfire"
	f.position = _p(cx, cz)
	f.add_to_group("campfire", true)
	_add(parent, f)
	for i in 8:
		var s := MeshInstance3D.new()
		s.name = "Stone%d" % i
		var sm := SphereMesh.new()
		sm.radius = 0.22
		sm.height = 0.36
		sm.radial_segments = 6
		sm.rings = 3
		s.mesh = sm
		s.material_override = _mat("rock", Color(0.5, 0.52, 0.5))
		var a := i * TAU / 8.0
		s.position = Vector3(cos(a) * 0.75, 0.12, sin(a) * 0.75)
		_add(f, s)
	for i in 3:
		var l := MeshInstance3D.new()
		l.name = "Wood%d" % i
		var cm := CylinderMesh.new()
		cm.top_radius = 0.09
		cm.bottom_radius = 0.09
		cm.height = 1.0
		cm.radial_segments = 6
		l.mesh = cm
		l.material_override = _mat("log", Color(0.45, 0.3, 0.17))
		l.position.y = 0.2
		l.rotation = Vector3(PI / 2, i * PI / 3.0, 0.25)
		_add(f, l)
	for i in 3:
		var fl := MeshInstance3D.new()
		fl.name = "Flame%d" % i
		var cm := CylinderMesh.new()
		cm.top_radius = 0.0
		cm.bottom_radius = 0.22 - i * 0.05
		cm.height = 0.9 - i * 0.2
		cm.radial_segments = 6
		fl.mesh = cm
		var m := StandardMaterial3D.new()
		m.albedo_color = [Color(1, 0.45, 0.1), Color(1, 0.7, 0.2), Color(1, 0.95, 0.6)][i]
		m.emission_enabled = true
		m.emission = m.albedo_color
		m.emission_energy_multiplier = 2.0
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		fl.material_override = m
		fl.position.y = 0.3 + cm.height / 2.0
		_add(f, fl)
	var light := OmniLight3D.new()
	light.name = "Light"
	light.light_color = Color(1, 0.65, 0.3)
	light.light_energy = 1.6
	light.omni_range = 7.0
	light.position.y = 1.2
	_add(f, light)
	_note_at(f.position + Vector3(0, 2.2, 0), "Lửa trại (chưa có nâng cấp / hồi máu)")


func _hint(parent: Node, cx: float, cz: float, text: String) -> void:
	var h := _area("Hint_%d_%d" % [int(cx), int(cz)], S_HINT, Vector3(5, 4, 5))
	h.position = _p(cx, cz, 2.0)
	h.set("text", text)
	_add(parent, h)
	var st := MeshInstance3D.new()
	st.name = "Stone"
	var cm := CylinderMesh.new()
	cm.top_radius = 0.25
	cm.bottom_radius = 0.45
	cm.height = 1.2
	cm.radial_segments = 6
	st.mesh = cm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.5, 0.9, 0.7)
	m.emission_enabled = true
	m.emission = Color(0.4, 0.9, 0.7)
	m.emission_energy_multiplier = 0.6
	st.material_override = m
	st.position = Vector3(0, -1.4, 0)
	_add(h, st)


func _note(cx: float, cz: float, text: String) -> void:
	_note_at(_p(cx, cz, 3.0), text)


func _note_at(pos: Vector3, text: String) -> void:
	var l := Label3D.new()
	l.name = "Note%d" % _notes.get_child_count()
	l.text = text
	l.position = pos
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.font_size = 48
	l.outline_size = 12
	l.pixel_size = 0.01
	l.modulate = Color(1, 0.95, 0.6)
	l.no_depth_test = true
	_add(_notes, l)


# =====================================================================
# Hỗ trợ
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
	cs.name = "Shape"
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	a.add_child(cs)
	return a


func _add(parent: Node, node: Node) -> void:
	if node.get_parent() == null:
		parent.add_child(node)
	_own(node)


func _own(node: Node) -> void:
	if node != _root:
		node.owner = _root
	if node.scene_file_path != "" and node != _root:
		return   # con của scene instance giữ nguyên
	for c in node.get_children():
		_own(c)


func _mat(key: String, c: Color) -> StandardMaterial3D:
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		_mats[key] = m
	return _mats[key]


func _box(s: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = s
	return b


var _flower: Mesh
func _flower_mesh() -> Mesh:
	if _flower == null:
		var s := SphereMesh.new()
		s.radius = 0.12
		s.height = 0.16
		s.radial_segments = 6
		s.rings = 3
		_flower = s
	return _flower
