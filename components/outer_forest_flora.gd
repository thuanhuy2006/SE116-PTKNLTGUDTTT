@tool
class_name OuterForestFlora
extends Node3D

## Rải dày cỏ cao, cỏ thấp, cỏ ba lá, hoa dại nhiều màu, dương xỉ và bụi hoa nhỏ
## CHỈ ở các khu vực ngoài (vùng có collider ForestTree dưới tán rừng & viền rừng),
## không đụng vào lối đi / khu vực người chơi đi lại.
## Dùng MultiMeshInstance3D nên ~2.500–3.000 khóm cây chỉ tốn ~14 draw call, siêu mượt.

@export_range(0.2, 2.5, 0.1) var density_scale: float = 1.0:
	set(v):
		density_scale = v
		if is_node_ready():
			rebuild()

@export var seed_value: int = 20261213:
	set(v):
		seed_value = v
		if is_node_ready():
			rebuild()

const SPECIES := [
	{"path": "res://assets/models/jungle/grass/grass_tall_a_mesh.tres", "weight": 22.0, "smin": 0.95, "smax": 1.48},
	{"path": "res://assets/models/jungle/grass/grass_tall_b_mesh.tres", "weight": 20.0, "smin": 0.95, "smax": 1.45},
	{"path": "res://assets/models/jungle/grass/grass_short_a_mesh.tres", "weight": 18.0, "smin": 1.05, "smax": 1.60},
	{"path": "res://assets/models/jungle/grass/grass_short_b_mesh.tres", "weight": 16.0, "smin": 1.05, "smax": 1.55},
	{"path": "res://assets/models/jungle/grass/clover_a_mesh.tres", "weight": 12.0, "smin": 0.95, "smax": 1.45},
	{"path": "res://assets/models/jungle/grass/clover_flower_mesh.tres", "weight": 11.0, "smin": 0.95, "smax": 1.45},
	{"path": "res://assets/models/jungle/grass/wildflower_yellow_mesh.tres", "weight": 11.0, "smin": 0.95, "smax": 1.50},
	{"path": "res://assets/models/jungle/grass/wildflower_white_mesh.tres", "weight": 10.0, "smin": 0.95, "smax": 1.45},
	{"path": "res://assets/models/jungle/grass/wildflower_pink_mesh.tres", "weight": 9.0, "smin": 0.95, "smax": 1.45},
	{"path": "res://assets/models/jungle/grass/wildflower_blue_mesh.tres", "weight": 8.0, "smin": 0.95, "smax": 1.45},
	{"path": "res://assets/models/jungle/flora/fern_mesh.res", "scene": "res://assets/models/jungle/flora/fern.tscn", "weight": 13.0, "smin": 0.68, "smax": 1.05},
	{"path": "res://assets/models/jungle/flora/fern_tall_mesh.res", "scene": "res://assets/models/jungle/flora/fern_tall.tscn", "weight": 6.0, "smin": 0.58, "smax": 0.88},
	{"path": "res://assets/models/jungle/flower/flower_bush_yellow_small_mesh.tres", "weight": 7.0, "smin": 0.95, "smax": 1.55},
	{"path": "res://assets/models/jungle/flower/flower_bush_white_small_mesh.tres", "weight": 6.0, "smin": 0.95, "smax": 1.55},
	{"path": "res://assets/models/jungle/flower/flower_bush_pink_small_mesh.tres", "weight": 6.0, "smin": 0.95, "smax": 1.50},
	{"path": "res://assets/models/jungle/flower/flower_bush_green_small_mesh.tres", "weight": 8.0, "smin": 0.95, "smax": 1.55},
]

var _total_placed: int = 0


func _ready() -> void:
	call_deferred("rebuild")


func get_total_placed() -> int:
	return _total_placed


func rebuild() -> void:
	for ch in get_children():
		ch.free()
	_total_placed = 0

	var scene_root := get_parent()
	if scene_root == null:
		return

	var terrain: Node = scene_root.get_node_or_null("Terrain")
	var has_height_fn := terrain != null and terrain.has_method(&"height_at")

	# Thu thập toàn bộ các ô collider ForestTree (khu vực ngoài lối đi người chơi)
	var tiles: Array[Vector3] = []
	for n in scene_root.find_children("*", "ForestTree", true, false):
		var ft := n as ForestTree
		if ft == null:
			continue
		var p := ft.global_position if ft.is_inside_tree() else ft.position
		if has_height_fn:
			var gy: float = float(terrain.call(&"height_at", p.x, p.z))
			if absf(p.y - gy) > 1.8:
				continue # bỏ các điểm lạc ngoài vách đá
		tiles.append(p)

	if tiles.is_empty():
		return

	# Chuẩn bị phân phối trọng số loài
	var total_w := 0.0
	for sp in SPECIES:
		total_w += float(sp["weight"])

	var buckets: Array = []
	for _i in range(SPECIES.size()):
		buckets.append([] as Array[Transform3D])

	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value

	# Trên mỗi ô collider ForestTree (2x2 m), rải 1–3 khóm cỏ/hoa/dương xỉ nhỏ
	for tile in tiles:
		var raw_count := rng.randf_range(1.2, 2.7) * density_scale
		var count := int(floor(raw_count))
		if rng.randf() < (raw_count - float(count)):
			count += 1
		for _k in range(count):
			var ox := rng.randf_range(-0.95, 0.95)
			var oz := rng.randf_range(-0.95, 0.95)
			var wx := tile.x + ox
			var wz := tile.z + oz
			var wy := tile.y
			if has_height_fn:
				wy = float(terrain.call(&"height_at", wx, wz))
				if absf(wy - tile.y) > 1.2:
					continue # tránh rơi xuống mép vách đá đột ngột
			# Chọn loài theo trọng số
			var r := rng.randf() * total_w
			var pick := 0
			var acc := 0.0
			for si in range(SPECIES.size()):
				acc += float(SPECIES[si]["weight"])
				if r <= acc:
					pick = si
					break
			var sp: Dictionary = SPECIES[pick]
			var sc := rng.randf_range(float(sp["smin"]), float(sp["smax"]))
			var yaw := rng.randf_range(0.0, TAU)
			var tilt_x := rng.randf_range(-0.08, 0.08)
			var tilt_z := rng.randf_range(-0.08, 0.08)
			var b := Basis.from_euler(Vector3(tilt_x, yaw, tilt_z)).scaled(Vector3(sc, sc, sc))
			var local_pos := to_local(Vector3(wx, wy - 0.03, wz)) if is_inside_tree() else Vector3(wx, wy - 0.03, wz)
			(buckets[pick] as Array).append(Transform3D(b, local_pos))

	# Dựng MultiMeshInstance3D cho từng loài
	for si in range(SPECIES.size()):
		var arr: Array = buckets[si]
		if arr.is_empty():
			continue
		var mesh := load(String(SPECIES[si]["path"])) as Mesh
		if mesh == null:
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = arr.size()
		for i in range(arr.size()):
			mm.set_instance_transform(i, arr[i] as Transform3D)
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "Flora_%02d" % si
		mmi.multimesh = mm
		if SPECIES[si].has("scene"):
			var mat := _extract_scene_material(String(SPECIES[si]["scene"]))
			if mat != null:
				mmi.material_override = mat
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.add_to_group(&"xray_ignore")
		add_child(mmi)
		_total_placed += arr.size()


static func _extract_scene_material(scene_path: String) -> Material:
	var ps := load(scene_path) as PackedScene
	if ps == null:
		return null
	var inst := ps.instantiate()
	var mat: Material = null
	for child in inst.find_children("*", "MeshInstance3D", true, false):
		var mi := child as MeshInstance3D
		if mi.material_override != null:
			mat = mi.material_override
			break
		if mi.mesh != null and mi.mesh.get_surface_count() > 0:
			var sm := mi.get_active_material(0)
			if sm != null:
				mat = sm
				break
	inst.free()
	return mat
