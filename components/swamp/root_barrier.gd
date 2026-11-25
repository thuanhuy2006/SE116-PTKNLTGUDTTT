@tool
class_name RootBarrier
extends StaticBody3D

## Hàng rễ chống đước chắn lối (đảo ③): rễ bện rối dọc đường gấp khúc `points` ([x, z] thế giới, độ cao mặt đất
## `ground` builder dò sẵn – gốc node ở y 0) + va chạm theo đúng dải rễ, cao `height` (3,5 m > tầm nhảy ~3 m, lướt trên
## không không tăng độ cao → không vượt được). `open_source` (node có thuộc tính `open_prop`, mặc định `is_on`) bật →
## rễ héo khô, lún xuống, hết va chạm (`announce`: lia camera tới giữa hàng rễ). Để trống `open_source` = chắn mãi.
## `open(announce)` mở ngay. `start_open`: lúc đầu ẩn, không chắn – `close()` mọc rễ lên chắn (khóa bãi đấu), sau đó
## `open_source` bật thì héo như thường. Đoạn rễ nằm giữa Foxy (thấp hơn ngọn rễ) và camera thì mờ đi (`fade`) – không che.

@export var points := PackedVector2Array()
@export var height := 3.6
@export var open_source: NodePath
@export var open_prop := "is_on"
@export var announce := true
@export var fade := true
## Độ cao mặt đất dọc tuyến (builder dò sẵn – cùng số phần tử với `points`)
@export var ground := PackedFloat32Array()
@export var start_open := false

var is_open := false
var _vis: Node3D
var _shapes: Array[CollisionShape3D] = []
## mỗi đoạn: [Vector2 a, Vector2 b, float đỉnh rễ, [vật liệu rễ, vật liệu lá], float độ mờ hiện tại, Node3D chứa module]
var _segs: Array = []


func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	_build()
	if start_open and not Engine.is_editor_hint():
		is_open = true
		_closed_once = false
		for cs in _shapes:
			cs.disabled = true
		_vis.position.y = -height * 1.3
		_vis.hide()


var _closed_once := false


## Mọc rễ lên chắn (bãi đấu khóa lại) – chỉ với hàng rễ `start_open` chưa từng đóng
func close() -> void:
	if not is_open or _closed_once:
		return
	_closed_once = true
	is_open = false
	for cs in _shapes:
		cs.set_deferred("disabled", false)
	_vis.show()
	var tw := create_tween()
	tw.tween_property(_vis, "position:y", 0.0, 0.8).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)


func _gy(i: int) -> float:
	return ground[i] if i < ground.size() else 0.0


## Biến thể bức rễ (tools/mangrove_builder.gd `WALLS`) – xếp lẫn lộn, cao thấp khác nhau, lệch ra vào: không thành hàng rào đều
const WALLS := ["res://assets/models/swamp/mangrove/root_wall.tscn", "res://assets/models/swamp/mangrove/root_wall_tall.tscn",
	"res://assets/models/swamp/mangrove/root_wall_sparse.tscn"]
const MODULE_W := 4.0


func _build() -> void:
	for c in get_children():
		c.queue_free()
	_shapes.clear()
	_segs.clear()
	_vis = Node3D.new()
	add_child(_vis)
	var walls: Array[PackedScene] = []
	for w in WALLS:
		var ps := load(w) as PackedScene
		if ps:
			walls.append(ps)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(points.size() * 97 + (points[0].x * 13.0 if points.size() > 0 else 0.0))
	for i in range(1, points.size()):
		var a := Vector3(points[i - 1].x, _gy(i - 1), points[i - 1].y)
		var b := Vector3(points[i].x, _gy(i), points[i].y)
		var d := b - a
		var len := Vector2(d.x, d.z).length()
		if len < 0.1:
			continue
		var dir := Vector3(d.x, 0, d.z) / len
		var yaw := atan2(-dir.z, dir.x)
		# va chạm: hộp dọc đoạn (dày theo bụi rễ)
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(len + 0.6, height + 2.0, 1.8)
		cs.shape = bs
		cs.position = (a + b) * 0.5 + Vector3(0, height * 0.5, 0) - position
		cs.rotation.y = yaw
		add_child(cs)
		_shapes.append(cs)
		# hình: module bức rễ đước (tools/mangrove_builder.gd) xếp liền dọc đoạn, co giãn cho khít; mỗi đoạn một bộ
		# vật liệu riêng (mờ / héo riêng)
		var holder := Node3D.new()
		_vis.add_child(holder)
		var mats := [null, null]
		var n := maxi(int(ceil(len / (MODULE_W * 0.95))), 1)
		var step := len / n
		for k in n:
			# biến thể: bức thường nhiều nhất, xen bức có cây vươn cao / bức tán mỏng
			var pick := rng.randf()
			var wi := 0 if pick < 0.45 else (1 if pick < 0.72 else 2)
			var m: Node3D = walls[mini(wi, walls.size() - 1)].instantiate() if not walls.is_empty() else Node3D.new()
			var c := a.lerp(b, (k + 0.5) / n) - position
			var side := Vector3(-dir.z, 0, dir.x) * rng.randf_range(-0.35, 0.35)
			m.position = Vector3(c.x, c.y - 0.05, c.z) + side
			m.rotation.y = yaw + (PI if rng.randf() < 0.5 else 0.0) + rng.randf_range(-0.12, 0.12)
			m.scale = Vector3(step / MODULE_W * 1.1, rng.randf_range(0.95, 1.5) * height / 3.6, rng.randf_range(0.85, 1.2))
			holder.add_child(m)
			var rm := m.get_node_or_null("Roots") as MeshInstance3D
			var lm := m.get_node_or_null("Leaves") as MeshInstance3D
			if rm:
				if mats[0] == null:
					mats[0] = (rm.material_override as Material).duplicate()
				rm.material_override = mats[0]
			if lm:
				if mats[1] == null:
					mats[1] = (lm.material_override as Material).duplicate()
				lm.material_override = mats[1]
		_segs.append([Vector2(a.x, a.z), Vector2(b.x, b.z), maxf(a.y, b.y) + height, mats, 1.0, holder])


func _physics_process(_delta: float) -> void:
	if Engine.is_editor_hint() or is_open or open_source.is_empty():
		return
	var s := get_node_or_null(open_source)
	if s and bool(s.get(open_prop)):
		open(announce)


func _process(delta: float) -> void:
	if Engine.is_editor_hint() or not fade or is_open or _segs.is_empty():
		return
	var p := get_tree().get_first_node_in_group("player") as Node3D
	var cam := get_viewport().get_camera_3d()
	if p == null or cam == null:
		return
	var pa := Vector2(p.global_position.x, p.global_position.z)
	var pb := Vector2(cam.global_position.x, cam.global_position.z)
	for sg in _segs:
		var want := 1.0
		if p.global_position.y < float(sg[2]) - 0.6:
			var q: PackedVector2Array = Geometry2D.get_closest_points_between_segments(pa, pb, sg[0], sg[1])
			if q[0].distance_to(q[1]) < 1.6 and q[0].distance_to(pa) > 0.3:
				want = 0.22
		var cur := float(sg[4])
		if is_equal_approx(cur, want):
			continue
		cur = move_toward(cur, want, delta * 3.0)
		sg[4] = cur
		var sm := sg[3][0] as StandardMaterial3D
		if sm:
			sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA if cur < 0.99 else BaseMaterial3D.TRANSPARENCY_DISABLED
			sm.albedo_color.a = cur
		# lá (shader cắt alpha – không mờ dần được) + rêu rủ: ẩn khi đoạn rễ đang mờ
		for m in (sg[5] as Node3D).get_children():
			for nm in ["Leaves", "Moss"]:
				var lm := m.get_node_or_null(nm) as Node3D
				if lm:
					lm.visible = cur > 0.6


func open(with_focus := true) -> void:
	if is_open:
		return
	if start_open and not _closed_once:
		return
	is_open = true
	for cs in _shapes:
		cs.set_deferred("disabled", true)
	if with_focus and points.size() > 0:
		var c := Vector2.ZERO
		for q in points:
			c += q
		c /= points.size()
		CameraFocus.show(self, Vector3(c.x, _gy(0) + 1.0, c.y), 1.2)
	if is_inside_tree():
		var tw := create_tween()
		for sg in _segs:
			if sg[3][0]:
				tw.parallel().tween_property(sg[3][0], "albedo_color", Color(0.72, 0.66, 0.56, 1.0), 0.9)
			var lmat := sg[3][1] as ShaderMaterial
			if lmat:
				# lá héo vàng úa
				tw.parallel().tween_method(func(v: float) -> void:
					lmat.set_shader_parameter("color", Color(0.25, 0.31, 0.14).lerp(Color(0.52, 0.42, 0.22), v))
					lmat.set_shader_parameter("shade_color", Color(0.05, 0.09, 0.04).lerp(Color(0.28, 0.19, 0.09), v)), 0.0, 1.0, 0.9)
		tw.tween_interval(0.01)
		tw.tween_property(_vis, "position:y", -height * 1.3, 1.6).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		tw.tween_callback(_vis.hide)
	else:
		_vis.hide()
