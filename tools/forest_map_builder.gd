class_name ForestMapBuilder
extends RefCounted

## Dựng khung màn Rừng (forest_1) từ bản đồ độ cao dạng chữ bên dưới.
## Không chạy file này trực tiếp: mở tools/build_forest_map.gd rồi File → Run (Ctrl+Shift+X).
##
## Cách đọc bản đồ: mỗi ký tự là 1 ô GridMap (2 × 2 m), hàng = trục Z (trên cùng là phía xa
## camera), cột = trục X (trái → phải là hướng người chơi đi).
##   0..9  độ cao của mặt đất (mỗi bậc cao 2 m; Foxy nhảy được 1 bậc, không nhảy được 2 bậc)
##   ~     hố nước / vực (không có nền, rơi xuống sẽ hồi sinh ở checkpoint)
## Vách đá, góc vách và mép bản đồ được tính tự động từ chênh lệch độ cao.
## Chỉ nên dùng các khối hình chữ nhật: góc lõm (hình chữ L) chưa được hỗ trợ.

const OUTPUT := "res://levels/forest/forest_1.tscn"

const TERRAIN_LIB := "res://assets/meshlib/forest_library.meshlib"
const OBJECT_LIB := "res://assets/meshlib/object_library.meshlib"
const PLAYER_SCENE := "res://entities/player/player.tscn"
const SEA_SCENE := "res://entities/objects/sea_water.tscn"
const LILY_PAD_SCENE := "res://entities/objects/day_night_objects/lily_pad.tscn"
const VINE_SCENE := "res://entities/objects/day_night_objects/vine.tscn"
const DAY_NIGHT_CYCLE := "res://scripts/day_night_cylce.gd"
const LEVEL_SCRIPT := "res://scripts/level.gd"
const CHECKPOINT_SCRIPT := "res://components/checkpoint.gd"
const KILL_ZONE_SCRIPT := "res://components/kill_zone.gd"
const GOAL_SCRIPT := "res://components/level_goal.gd"

const CELL := 2.0
## Tầng thấp nhất của vách đá (vách kéo xuống tới đây, mặt nước biển ở y = 0)
const BASE_LEVEL := -3
const LOW := -4
## Độ cao đặt hoa súng (mặt nước ở y = 0, sóng nhô lên khoảng 0.2 m)
const LILY_Y := 0.35

#        x: 0         1         2         3         4
#           01234567890123456789012345678901234567890123456789
const HEIGHT_MAP: Array[String] = [
	"0000000000~~~~~~0000000011111111333333333333333333",  # z = 0
	"0000111000~~~~~~0000000011111111333333333333333333",
	"0000111000~~~~~~0000000011111111333333333333333333",
	"0000111000~~~~~~0000000011111111333333333333333333",
	"0000000000~~~~~~0000000011111111333333333333333333",
	"0000000000~~~~~~0000000011111111333333333333333333",  # z = 5  lối đi chính
	"0000000000~~~~~~0000000011111111333333333333333333",  # z = 6  lối đi chính
	"0000000000~~~~~~0000000011111111333333333333333333",
	"0000000000~~~~~~0000000011111111333333333333333333",
	"0000000000~~~~~~0000000011111111333333333333333333",
	"0000000000~~~~~~0000000011111111333333333333333333",  # z = 10
]

## Đường mòn rộng 2 ô chạy ngang (hàng z và z + 1), [x_bắt_đầu, x_kết_thúc, z]
const PATHS := [
	[0, 9, 5],
	[16, 22, 5],
	[24, 31, 5],
	[32, 49, 5],
]

## Cầu thang 1 bậc (2 ô rộng) gắn vào mép một khối cao: [x, z, hướng xuống dốc]
## (x, z) là ô vách nơi đặt thang; ô thứ hai nằm bên cạnh theo hướng vuông góc.
const STAIRS := [
	[5, 4, "south"],   # lên gò đất nhỏ ở khu khởi đầu
	[23, 5, "west"],   # lên bậc đất ở khu 4
]

## Cây (item "Tree" trong object_library), đặt ở các hàng phía sau: [x, z]
const TREES := [
	[1, 0], [3, 1], [8, 0], [17, 0], [19, 1], [20, 0], [22, 2], [21, 0],
	[25, 0], [27, 1], [30, 0], [34, 0], [37, 1], [40, 0], [43, 1], [46, 0], [48, 2],
	[18, 9], [26, 9], [41, 9],
]

# Vị trí đặt các vật thể gameplay theo ô [x, z]
const SPAWN := Vector2i(2, 5)
const CHECKPOINTS := [Vector2i(18, 5), Vector2i(34, 5)]
const GOAL := Vector2i(47, 5)

const ITEM := {
	floor_ground = ["floor_ground_0", "floor_ground_1", "floor_ground_2", "floor_ground_3"],
	path_edge = ["floor_path_0", "floor_path_1", "floor_path_2"],
	stair_left = "stair_small_left",
	stair_right = "stair_small_right",
}

## Hướng của mặt vách → orientation index của GridMap (lấy từ cách dựng stage_1)
const WALL_ROT := {"south": 0, "north": 10, "west": 22, "east": 16}
const CORNER_ROT := {Vector2i(1, 1): 0, Vector2i(-1, 1): 22, Vector2i(-1, -1): 10, Vector2i(1, -1): 16}
const DIRS := {"south": Vector2i(0, 1), "north": Vector2i(0, -1), "west": Vector2i(-1, 0), "east": Vector2i(1, 0)}

var _rng := RandomNumberGenerator.new()
var _terrain: GridMap
var _lib: MeshLibrary
var _width := 0
var _depth := 0
var _conflicts := 0


## Dựng scene và lưu ra OUTPUT. Trả về OK nếu thành công.
func build(output := OUTPUT, overwrite := false) -> Error:
	if FileAccess.file_exists(output) and not overwrite:
		push_error("%s đã tồn tại. Đặt OVERWRITE = true trong build_forest_map.gd nếu muốn ghi đè." % output)
		return ERR_ALREADY_EXISTS
	_rng.seed = 2026
	_depth = HEIGHT_MAP.size()
	_width = HEIGHT_MAP[0].length()

	var root := Node3D.new()
	root.name = "Forest1"
	root.set_script(load(LEVEL_SCRIPT))

	_add_environment(root)
	_add_terrain(root)
	_add_trees(root)
	_add_day_night_objects(root)
	var gameplay := _add_gameplay(root)
	_add_placeholders(root)
	_add_notes(root)

	var player: Node3D = load(PLAYER_SCENE).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	player.name = "Player"
	player.position = _cell_top(SPAWN) + Vector3(0, 0.5, 0)
	_add(root, root, player)
	root.set("player", player)
	root.set("spawn_point", gameplay.get_node("SpawnPoint"))

	DirAccess.make_dir_recursive_absolute(output.get_base_dir())
	var packed := PackedScene.new()
	var err := packed.pack(root)
	if err == OK:
		err = ResourceSaver.save(packed, output)
	root.free()
	if err != OK:
		push_error("Lưu %s thất bại: %s" % [output, error_string(err)])
		return err
	print("Đã dựng %s (%d × %d ô). Ô vách bị trùng: %d" % [output, _width, _depth, _conflicts])
	return OK


# ---------- Địa hình ----------

func _add_terrain(root: Node3D) -> void:
	_lib = load(TERRAIN_LIB)
	_terrain = GridMap.new()
	_terrain.name = "Terrain"
	_terrain.mesh_library = _lib
	_terrain.cell_size = Vector3(CELL, CELL, CELL)
	_terrain.cell_center_y = false
	_add(root, root, _terrain)

	for z in _depth:
		for x in _width:
			var h := _height(x, z)
			if h < 0:
				continue
			_set_cell(Vector3i(x, h, z), _pick(ITEM.floor_ground, [70, 10, 10, 10]), 0, true)
			_add_walls(x, z, h)
			_add_corners(x, z, h)

	for p in PATHS:
		_add_path(p[0], p[1], p[2])
	for s in STAIRS:
		_add_stair(Vector2i(s[0], s[1]), s[2])


func _height(x: int, z: int) -> int:
	if z < 0 or z >= _depth or x < 0 or x >= _width:
		return LOW
	var c := HEIGHT_MAP[z][x]
	return int(c) if c.is_valid_int() else LOW


## Vách nằm trong ô bên cạnh (thấp hơn), cùng tầng với mặt đất của ô cao, kéo dần xuống dưới.
func _add_walls(x: int, z: int, h: int) -> void:
	for dir_name in DIRS:
		var d: Vector2i = DIRS[dir_name]
		var n := _height(x + d.x, z + d.y)
		if n >= h:
			continue
		var bottom := maxi(n + 1, BASE_LEVEL)
		for y in range(h, bottom - 1, -1):
			_set_cell(Vector3i(x + d.x, y, z + d.y), _wall_piece("wall", y, h, bottom), WALL_ROT[dir_name])


## Góc lồi: cả hai ô kề và ô chéo đều thấp hơn.
func _add_corners(x: int, z: int, h: int) -> void:
	for d: Vector2i in CORNER_ROT:
		var a := _height(x + d.x, z)
		var b := _height(x, z + d.y)
		var c := _height(x + d.x, z + d.y)
		if a >= h or b >= h or c >= h:
			continue
		var bottom := maxi(maxi(a, maxi(b, c)) + 1, BASE_LEVEL)
		for y in range(h, bottom - 1, -1):
			_set_cell(Vector3i(x + d.x, y, z + d.y), _wall_piece("wall", y, h, bottom) + "_corner", CORNER_ROT[d])


## Vách 1 tầng dùng bộ "small"; vách cao hơn dùng top / medium / bottom.
func _wall_piece(prefix: String, y: int, top: int, bottom: int) -> String:
	if top == bottom:
		return prefix + "_small"
	if y == top:
		return prefix + "_top"
	if y == bottom:
		return prefix + "_bottom"
	return prefix + "_medium"


## Hai hàng đường mòn: hàng trên xoay 0, hàng dưới xoay 10 (viền cỏ nằm ở hai mép).
func _add_path(x0: int, x1: int, z: int) -> void:
	for x in range(x0, x1 + 1):
		for row in 2:
			var h := _height(x, z + row)
			if h < 0:
				continue
			_set_cell(Vector3i(x, h, z + row), _pick(ITEM.path_edge, [60, 20, 20]), 0 if row == 0 else 10, true)


## Thang 1 bậc gồm mảnh "left" và "right". Thay thế 2 ô vách ở mép khối cao.
func _add_stair(cell: Vector2i, facing: String) -> void:
	var rot: int = WALL_ROT[facing]
	# Mảnh "left" nằm phía -X khi thang quay xuống phía nam; xoay theo hướng thang để tìm ô "right"
	var basis := _terrain.get_basis_with_orthogonal_index(rot)
	var right_dir := basis * Vector3.RIGHT
	var right := cell + Vector2i(roundi(right_dir.x), roundi(right_dir.z))
	var d: Vector2i = DIRS[facing]
	var upper := _height(cell.x - d.x, cell.y - d.y)
	for c: Vector2i in [cell, right]:
		var piece: String = ITEM.stair_left if c == cell else ITEM.stair_right
		_set_cell(Vector3i(c.x, upper, c.y), piece, rot, true)


func _set_cell(pos: Vector3i, item_name: String, rot: int, replace := false) -> void:
	var id := _lib.find_item_by_name(item_name)
	if id < 0:
		push_warning("Không có item '%s' trong %s" % [item_name, TERRAIN_LIB])
		return
	if not replace and _terrain.get_cell_item(pos) != GridMap.INVALID_CELL_ITEM:
		_conflicts += 1
		return
	_terrain.set_cell_item(pos, id, rot)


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


# ---------- Trang trí ----------

func _add_trees(root: Node3D) -> void:
	var objects := GridMap.new()
	objects.name = "Trees"
	objects.mesh_library = load(OBJECT_LIB)
	objects.cell_size = Vector3(CELL, CELL, CELL)
	# Giống stage_1: GridMap đặt cao 2 m, cây ở tầng (độ cao - 1)
	objects.position.y = 2.0
	_add(root, root, objects)
	var tree_id := objects.mesh_library.find_item_by_name("Tree")
	for t in TREES:
		var h := _height(t[0], t[1])
		if h >= 0 and tree_id >= 0:
			objects.set_cell_item(Vector3i(t[0], h - 1, t[1]), tree_id, 22)


# ---------- Môi trường ----------

func _add_environment(root: Node3D) -> void:
	var env_root := _group(root, "Environment")

	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.transform = Transform3D(Basis(Vector3(0.81915206, 0, 0.57357645), Vector3(0.4698463, 0.57357645, -0.6710101),
		Vector3(-0.32898995, 0.81915206, 0.46984634)), Vector3(0, 13.9, 0))
	sun.light_energy = 0.35
	sun.shadow_enabled = true
	sun.set_script(load(DAY_NIGHT_CYCLE))
	sun.set("sun", sun)
	sun.set("current_time", 0.5)
	_add(root, env_root, sun)

	var sky_mat := ProceduralSkyMaterial.new()
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_color = Color.WHITE
	env.ambient_light_sky_contribution = 0.53
	env.ambient_light_energy = 0.72
	var world_env := WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	world_env.environment = env
	_add(root, env_root, world_env)

	var sea: Node3D = load(SEA_SCENE).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	sea.name = "SeaWater"
	sea.position = Vector3(_width, 0, _depth)  # giữa bản đồ (đơn vị m)
	_add(root, env_root, sea)


# ---------- Vật thể ngày / đêm ----------

func _add_day_night_objects(root: Node3D) -> void:
	var dn := _group(root, "DayNightObjects")
	var lily: PackedScene = load(LILY_PAD_SCENE)
	# Ao sen x = 10..15 (m: 20..32). Hàng giữa: hoa súng ban ngày. Hàng trước: lá sen ánh trăng (ban đêm).
	var i := 0
	for x_m in [22.5, 26.0, 29.5]:
		var day: Node3D = lily.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
		day.name = "LilyPadDay%d" % (i + 1)
		day.position = Vector3(x_m, LILY_Y, 12.0)
		day.add_to_group(&"floating", true)  # nổi theo mực nước (SeaWater)
		_add(root, dn, day)
		var night: Node3D = lily.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
		night.name = "LilyPadNight%d" % (i + 1)
		night.position = Vector3(x_m, LILY_Y, 18.0)
		night.set("active_time", 1)  # DayNightObject.ActiveTime.NIGHT
		night.add_to_group(&"floating", true)
		_add(root, dn, night)
		i += 1

	# Dây leo áp vào vách 2 tầng (x = 32 → mặt vách ở 64 m), gốc ở mép trên (y = 7 m)
	var vine: PackedScene = load(VINE_SCENE)
	for z_m in [9.0, 15.0]:
		var v: Node3D = vine.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
		v.name = "VineZ%d" % int(z_m)
		v.position = Vector3(63.8, 7.0, z_m)
		_add(root, dn, v)


# ---------- Gameplay ----------

func _add_gameplay(root: Node3D) -> Node3D:
	var gp := _group(root, "Gameplay")

	var spawn := Marker3D.new()
	spawn.name = "SpawnPoint"
	spawn.position = _cell_top(SPAWN) + Vector3(0, 0.5, 0)
	_add(root, gp, spawn)

	var n := 1
	for c: Vector2i in CHECKPOINTS:
		var cp := _area("Checkpoint%d" % n, CHECKPOINT_SCRIPT, Vector3(2, 3, CELL * _depth))
		cp.position = _cell_top(c) + Vector3(0, 1.5, 0)
		cp.position.z = _depth  # phủ hết chiều sâu bản đồ
		_add(root, gp, cp)
		var stone := _mesh("Stone", CylinderMesh.new(), Color(0.55, 0.55, 0.6))
		(stone.mesh as CylinderMesh).top_radius = 0.35
		(stone.mesh as CylinderMesh).bottom_radius = 0.5
		(stone.mesh as CylinderMesh).height = 1.2
		stone.position = Vector3(0, -0.9, _cell_top(c).z - _depth)
		_add(root, cp, stone)
		cp.set("stone", stone)
		n += 1

	var kill := _area("KillZone", KILL_ZONE_SCRIPT, Vector3(_width * CELL + 60, 1, _depth * CELL + 60))
	kill.position = Vector3(_width, -1.5, _depth)
	kill.add_to_group(&"floating", true)  # vùng chết đi theo mặt nước
	_add(root, gp, kill)

	var goal := _area("Goal", GOAL_SCRIPT, Vector3(2, 4, 4))
	goal.position = _cell_top(GOAL) + Vector3(0, 2, 0)
	_add(root, gp, goal)
	var ring := _mesh("RootGate", TorusMesh.new(), Color(0.45, 0.3, 0.15))
	(ring.mesh as TorusMesh).inner_radius = 1.2
	(ring.mesh as TorusMesh).outer_radius = 1.6
	ring.rotation_degrees = Vector3(90, 90, 0)
	_add(root, goal, ring)
	return gp


func _area(node_name: String, script_path: String, size: Vector3) -> Area3D:
	var area := Area3D.new()
	area.name = node_name
	area.set_script(load(script_path))
	var shape := CollisionShape3D.new()
	shape.name = "CollisionShape3D"
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	area.add_child(shape)
	return area


# ---------- Chỗ giữ chỗ cho cơ chế chưa làm ----------

func _add_placeholders(root: Node3D) -> void:
	var ph := _group(root, "Placeholders")
	# Bậc tạm để lên vách 2 tầng, sẽ thay bằng câu đố Echo khi Echo hoàn thành
	var step := CSGBox3D.new()
	step.name = "TODO_EchoStep"
	step.size = Vector3(4, 2, 4)
	step.position = Vector3(62, 4, 20)
	step.use_collision = true
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.55, 0.2)
	step.material = mat
	_add(root, ph, step)


# ---------- Ghi chú trong editor ----------

func _add_notes(root: Node3D) -> void:
	var notes := _group(root, "EditorNotes")
	var labels := [
		[Vector2i(4, 8), "1. Khởi đầu – học chạy, nhảy (gò đất 1 bậc)"],
		[Vector2i(12, 8), "2. Ao sen – hoa súng (ngày) / lá sen ánh trăng (đêm)"],
		[Vector2i(19, 8), "3. Rừng thưa – Checkpoint 1"],
		[Vector2i(27, 8), "4. Bậc đất – nhảy hoặc đi thang"],
		[Vector2i(31, 9), "5. Vách 2 tầng – dây leo / Echo"],
		[Vector2i(36, 8), "Checkpoint 2"],
		[Vector2i(45, 8), "6. Cổng Rễ – về đích"],
	]
	for l in labels:
		var label := Label3D.new()
		label.text = l[1]
		label.name = "Note_%s" % (l[1] as String).get_slice(" ", 0).replace(".", "")
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.font_size = 48
		label.pixel_size = 0.01
		label.outline_size = 12
		label.position = _cell_top(l[0]) + Vector3(0, 3.5, 0)
		_add(root, notes, label)


# ---------- Hàm hỗ trợ ----------

## Tâm mặt trên của ô (x, z) theo mét
func _cell_top(c: Vector2i) -> Vector3:
	var h := maxi(_height(c.x, c.y), 0)
	return Vector3(c.x * CELL + CELL / 2, h * CELL + 1.0, c.y * CELL + CELL / 2)


func _group(root: Node3D, node_name: String) -> Node3D:
	var n := Node3D.new()
	n.name = node_name
	_add(root, root, n)
	return n


func _mesh(node_name: String, mesh: PrimitiveMesh, color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mesh.material = mat
	mi.mesh = mesh
	return mi


## Thêm node và gán owner cho node cùng các con (trừ con của scene được instance)
func _add(root: Node, parent: Node, node: Node) -> void:
	parent.add_child(node)
	_set_owner(root, node)


func _set_owner(root: Node, node: Node) -> void:
	node.owner = root
	if node.scene_file_path != "":
		return
	for c in node.get_children():
		_set_owner(root, c)
