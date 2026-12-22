class_name FireflyGuide
extends Node3D

## Đom đóm dẫn đường (thay popup / chữ): một nhóm 6 con tách ra từ chỗ Foxy, bay dọc đường chính (`route`, theo thứ tự
## đi) về phía trước `lead_distance` m rồi tan. Bay khi: vào map, xong một bước (thắp đèn, nạp ở tổ – gọi `on_step()`
## qua group "firefly_guide"; đang ở trong sương thì bỏ qua – ở đó đèn và nấm thức mới là dẫn đường), hoặc người chơi không tiến thêm trên đường chính `idle_repeat` giây.
## Đường bay khoét sương nhẹ (fog_clearer) nên nhìn thấy hướng đi trong sương.

@export var route: PackedVector3Array = PackedVector3Array()
@export var lead_distance := 26.0
@export var speed := 7.0
@export var idle_repeat := 20.0
@export var start_delay := 2.5

var _player: Node3D
var _progress := 0.0       # quãng đường xa nhất đã đi trên route (m)
var _since := 0.0
var _cum: PackedFloat32Array = PackedFloat32Array()
var _flights: Array = []   # [{node, dots, d, d_end, life}]
var _mat: StandardMaterial3D


func _ready() -> void:
	add_to_group("firefly_guide")
	add_to_group("fog_clearer")
	_cum.resize(route.size())
	var acc := 0.0
	for i in route.size():
		if i > 0:
			acc += route[i].distance_to(route[i - 1])
		_cum[i] = acc
	_mat = StandardMaterial3D.new()
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_mat.albedo_color = Color(1.0, 0.92, 0.55)
	_mat.albedo_texture = FireflySwarm._dot_tex()
	_since = idle_repeat - start_delay


func on_step() -> void:
	var swarm := get_tree().get_first_node_in_group("firefly_swarm") as FireflySwarm
	if swarm and swarm.in_fog:
		return
	_since = idle_repeat - 0.6


func _process(delta: float) -> void:
	if route.size() < 2:
		return
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
		return
	var d := _project(_player.global_position)
	if d > _progress + 3.0:
		_progress = d
		_since = minf(_since, idle_repeat - 6.0)
	_since += delta
	if _since >= idle_repeat and _flights.size() < 2:
		_since = 0.0
		_launch(maxf(d, _progress - 4.0))
	for f in _flights.duplicate():
		f.d += speed * delta
		f.life -= delta
		var node: Node3D = f.node
		var head := _at(f.d)
		node.global_position = head
		var fade := clampf(f.life / 1.2, 0.0, 1.0)
		for i in f.dots.size():
			var dot: MeshInstance3D = f.dots[i]
			var back := _at(f.d - i * 0.7)
			dot.global_position = back + Vector3(sin(f.life * 5.0 + i) * 0.25, 1.4 + 0.3 * sin(f.life * 3.0 + i * 1.7), cos(f.life * 4.0 + i) * 0.25)
			dot.scale = Vector3.ONE * fade
		if f.d >= f.d_end:
			f.d = f.d_end
		if f.life <= 0.0:
			node.queue_free()
			_flights.erase(f)


func fog_clear_points() -> Array[Vector4]:
	var out: Array[Vector4] = []
	for f in _flights:
		var p: Vector3 = (f.node as Node3D).global_position
		out.append(Vector4(p.x, p.z, 1.8 * clampf(f.life / 1.2, 0.0, 1.0), 0.8))
	return out


func _launch(from_d: float) -> void:
	var node := Node3D.new()
	node.top_level = true
	add_child(node)
	var dots: Array[MeshInstance3D] = []
	var q := QuadMesh.new()
	q.size = Vector2(0.3, 0.3)
	for i in 6:
		var mi := MeshInstance3D.new()
		mi.mesh = q
		mi.material_override = _mat
		mi.top_level = true
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(mi)
		dots.append(mi)
	var end := minf(from_d + lead_distance, _cum[_cum.size() - 1])
	var travel := (end - from_d) / speed
	_flights.append({"node": node, "dots": dots, "d": from_d, "d_end": end, "life": travel + 1.6})


## Khoảng cách dọc route của điểm gần p nhất
func _project(p: Vector3) -> float:
	var best := INF
	var best_d := 0.0
	var q := Vector2(p.x, p.z)
	for i in route.size() - 1:
		var a := Vector2(route[i].x, route[i].z)
		var b := Vector2(route[i + 1].x, route[i + 1].z)
		var c := Geometry2D.get_closest_point_to_segment(q, a, b)
		var dist := q.distance_to(c)
		if dist < best:
			best = dist
			best_d = _cum[i] + a.distance_to(c)
	return best_d


func _at(d: float) -> Vector3:
	d = clampf(d, 0.0, _cum[_cum.size() - 1])
	for i in route.size() - 1:
		if d <= _cum[i + 1]:
			var seg := _cum[i + 1] - _cum[i]
			var t := 0.0 if seg <= 0.0 else (d - _cum[i]) / seg
			return route[i].lerp(route[i + 1], t)
	return route[route.size() - 1]
