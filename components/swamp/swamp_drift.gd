class_name SwampDrift
extends Node3D

## Cảnh "bè trôi giả": bè đứng yên, còn bờ đầm hai bên (gò bùn, lau sậy, cây chết, cổ thụ trụi, gốc cây) và đồ nổi
## gần bè (lá súng, khúc gỗ nhỏ) trôi ngược về phía nam với tốc độ `speed` m/s, ra khỏi dải dài `span` m thì quay
## vòng lại phía bắc. Nước (`water` – FlowWater) chảy cùng tốc độ. `stop(time)` giảm dần về 0 (bè cập bến),
## `set_speed_now(v)` đặt ngay. Dựng đồ lúc `_ready` (không lưu vào scene), hạt ngẫu nhiên `seed_value`.

const MeshMerge := preload("res://components/perf/mesh_merge.gd")

@export var speed := 2.2
@export var span := 180.0
@export var bank_inner := 24.0
@export var bank_outer := 70.0
@export var float_inner := 10.5
@export var float_outer := 22.0
@export var water: NodePath
@export var seed_value := 17
## không đặt đồ nổi trong bán kính này quanh các điểm (chỗ đứng ếch)
@export var keep_clear := PackedVector3Array()

var _items: Array[Node3D] = []
var _water_mat: ShaderMaterial
var _clock := 0.0
var _clearing := false
var _clear_rects: Array[Rect2] = []
var _player: Node3D = null
var _far_t := 0.0
var _far_culled := false


func _ready() -> void:
	add_to_group("swamp_drift")
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var mud := StandardMaterial3D.new()
	mud.albedo_color = Color(0.29, 0.27, 0.17)
	mud.roughness = 1.0
	var moss := StandardMaterial3D.new()
	moss.albedo_color = Color(0.26, 0.34, 0.17)
	moss.roughness = 1.0
	var scenes := {
		"reeds": load("res://assets/models/jungle/grass/reeds.tscn"),
		"dead_oak": load("res://assets/models/jungle/flora/dead_oak.tscn"),
		"dead_small": load("res://assets/models/jungle/flora/dead_small.tscn"),
		"gnarled": load("res://assets/models/jungle/tree_variants/gnarled.tscn"),
		"stump": load("res://assets/models/jungle/stump/stump_large.tscn"),
		"lily": load("res://assets/models/jungle/flora/lily.tscn"),
		"fern": load("res://assets/models/jungle/flora/fern_tall.tscn"),
	}
	# bờ hai bên: gò bùn + đồ trên gò
	for side in [-1, 1]:
		var z := -span * 0.5
		while z < span * 0.5:
			var x: float = side * rng.randf_range(bank_inner, bank_outer)
			var g := Node3D.new()
			g.name = "Bank"
			add_child(g)
			g.position = Vector3(x, 0, z)
			var mound := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = rng.randf_range(4.0, 8.0)
			g.set_meta("radius", sm.radius * 1.3)
			sm.height = sm.radius * 0.5
			sm.radial_segments = 14
			sm.rings = 6
			mound.mesh = sm
			mound.material_override = mud if rng.randf() < 0.6 else moss
			mound.position.y = -sm.height * 0.3
			mound.scale = Vector3(1.0, 1.0, rng.randf_range(0.8, 1.6))
			g.add_child(mound)
			var top := sm.height * 0.2
			var roll := rng.randf()
			var tree_key: String = "gnarled" if roll < 0.12 else ("dead_oak" if roll < 0.55 else "dead_small")
			if scenes[tree_key]:
				var t: Node3D = (scenes[tree_key] as PackedScene).instantiate()
				t.position = Vector3(rng.randf_range(-1.5, 1.5), top - 0.3, rng.randf_range(-1.5, 1.5))
				t.rotation.y = rng.randf() * TAU
				var sc := 0.45 if tree_key == "gnarled" else rng.randf_range(1.6, 2.6)
				t.scale = Vector3.ONE * sc
				g.add_child(t)
			for k in rng.randi_range(3, 6):
				var key := "reeds" if rng.randf() < 0.7 else "fern"
				if scenes[key]:
					var r: Node3D = (scenes[key] as PackedScene).instantiate()
					var a := rng.randf() * TAU
					var rr := rng.randf_range(sm.radius * 0.5, sm.radius * 0.95)
					r.position = Vector3(cos(a) * rr, 0.0, sin(a) * rr)
					r.scale = Vector3.ONE * rng.randf_range(1.2, 2.0)
					g.add_child(r)
			if rng.randf() < 0.3 and scenes["stump"]:
				var s: Node3D = (scenes["stump"] as PackedScene).instantiate()
				s.position = Vector3(rng.randf_range(-3, 3), top - 0.2, rng.randf_range(-3, 3))
				s.scale = Vector3.ONE * rng.randf_range(1.0, 1.6)
				g.add_child(s)
			MeshMerge.merge(g)
			_items.append(g)
			z += rng.randf_range(7.0, 13.0)
	var log_mesh := CylinderMesh.new()
	log_mesh.top_radius = 0.16
	log_mesh.bottom_radius = 0.2
	log_mesh.height = 1.0
	log_mesh.radial_segments = 8
	var log_mat := StandardMaterial3D.new()
	log_mat.albedo_color = Color(0.36, 0.27, 0.19)
	# đồ nổi gần bè: lá súng, khúc gỗ nhỏ, cụm lau sậy lẻ
	for i in 46:
		var side := -1 if i % 2 == 0 else 1
		var p := Vector3(side * rng.randf_range(float_inner, float_outer), 0.03, rng.randf_range(-span * 0.5, span * 0.5))
		var n: Node3D
		var r := rng.randf()
		if r < 0.6 and scenes["lily"]:
			n = (scenes["lily"] as PackedScene).instantiate()
			n.scale = Vector3.ONE * rng.randf_range(1.2, 2.2)
		elif r < 0.8:
			n = MeshInstance3D.new()
			(n as MeshInstance3D).mesh = log_mesh
			(n as MeshInstance3D).material_override = log_mat
			n.scale = Vector3(1.0, rng.randf_range(1.4, 2.6), 1.0)
			n.rotation = Vector3(0, rng.randf() * TAU, PI * 0.5)
		elif scenes["reeds"]:
			n = (scenes["reeds"] as PackedScene).instantiate()
			n.scale = Vector3.ONE * rng.randf_range(1.0, 1.5)
			p.y = -0.2
		else:
			continue
		n.position = p
		n.rotation.y = rng.randf() * TAU
		add_child(n)
		_items.append(n)
	var w := get_node_or_null(water)
	if w:
		var mi := w.get_node_or_null("Water") as MeshInstance3D
		if mi:
			_water_mat = mi.material_override as ShaderMaterial
	_apply_water()


func _process(delta: float) -> void:
	if speed <= 0.0001:
		_far_t -= delta
		if _far_t <= 0.0:
			_far_t = 0.5
			if _player == null or not is_instance_valid(_player):
				_player = get_tree().get_first_node_in_group(&"player") as Node3D
			if _player != null:
				var d2 := Vector2(_player.global_position.x - global_position.x, _player.global_position.z - global_position.z).length_squared()
				if not _far_culled and d2 > 75.0 * 75.0:
					_far_culled = true
					visible = false
				elif _far_culled and d2 < 70.0 * 70.0:
					_far_culled = false
					visible = true
		if _far_culled:
			return
	elif _far_culled:
		_far_culled = false
		visible = true
	# nước: cộng dồn quãng đã trôi (đổi tốc độ không làm vệt nước nhảy); dừng hẳn vẫn lững lờ 0,15 m/s
	_clock += maxf(speed, 0.15) * delta
	if _water_mat:
		_water_mat.set_shader_parameter(&"flow_clock", _clock)
	if speed <= 0.0001:
		return
	var half := span * 0.5
	for n in _items:
		var z := n.position.z + speed * delta
		if z > half:
			z -= span
		n.position.z = z
		if _clearing and _in_clear(n):
			_sink(n)
		if not keep_clear.is_empty() and absf(n.position.x) < float_outer + 1.0:
			for c in keep_clear:
				if Vector2(n.position.x - c.x, z - c.z).length() < 2.6:
					n.visible = false
					break
				n.visible = not n.has_meta("sunk")


func stop(time: float) -> void:
	var tw := create_tween()
	tw.tween_method(set_speed_now, speed, 0.0, time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func set_speed_now(v: float) -> void:
	speed = v
	_apply_water()


func _apply_water() -> void:
	if _water_mat:
		# flow_speed giữ cố định (chỉ để tính tỉ lệ chậm sát bờ); tốc độ thật nằm trong flow_clock
		_water_mat.set_shader_parameter(&"flow_speed", 2.2)
		_water_mat.set_shader_parameter(&"flow_clock", _clock)


## Bến sắp trôi vào (gọi nhiều lần được – mỗi lần thêm 1 vùng): đồ trôi / gò bờ nằm trong hình chữ nhật (tọa độ thế giới, XZ: `from` → `to`) chìm dần rồi ẩn hẳn
## – bến và đồ trôi cùng tốc độ nên không có món nào lọt vào sau đó (trừ món quấn vòng từ cuối dòng – cũng bị ẩn).
func clear_area(from: Vector2, to: Vector2) -> void:
	_clear_rects.append(Rect2(Vector2(minf(from.x, to.x), minf(from.y, to.y)), (to - from).abs()))
	_clearing = true
	for n in _items:
		if _in_clear(n):
			_sink(n)


func _in_clear(n: Node3D) -> bool:
	var g := n.global_position
	var r := 0.0
	if n.has_meta("radius"):
		r = float(n.get_meta("radius"))
	for rc in _clear_rects:
		var a: Vector2 = rc.position
		var b: Vector2 = rc.end
		if g.x + r > a.x and g.x - r < b.x and g.z + r > a.y and g.z - r < b.y:
			return true
	return false


func _sink(n: Node3D) -> void:
	if n.has_meta("sunk"):
		return
	n.set_meta("sunk", true)
	var tw := n.create_tween()
	var depth := maxf(1.5, float(n.get_meta("radius", 0.0)) * 0.7)
	tw.tween_property(n, "position:y", n.position.y - depth, 1.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(n.hide)
