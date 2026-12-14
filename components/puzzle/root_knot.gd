class_name RootKnot
extends StaticBody3D

## Củ rễ (màn Rừng – dùng Kiếm): một rễ vòm bện nhiều sợi, rêu phủ, 2 chân xòe ngón cắm xuống đất
## (theo mẫu rễ vòm), nuôi một bộ rễ lớn (RootNetwork). Chém `hits_to_cut` nhát → rễ đứt, vòm sụp xuống,
## khô bạc màu, phát `cut`. Mỗi nhát rễ co giật. Hình dựng bằng RootMesh, tô bằng shader root_bark
## (cùng kiểu cel-shading với tường bụi). Gốc node ở mặt đất giữa 2 chân; vòm chạy theo trục X cục bộ.

signal cut(knot: RootKnot)

@export var hits_to_cut := 3
@export var size := 1.0
## Hạt ngẫu nhiên cho hình rễ (mỗi củ một dáng)
@export var shape_seed := 1

var is_cut := false
var _hits := 0
var _vis: Node3D
var _mat: ShaderMaterial
var _shapes: Array[CollisionShape3D] = []
var _area: Area3D
var _t := 0.0


func _ready() -> void:
	add_to_group("tail_hittable")
	_mat = RootMesh.material()
	_vis = Node3D.new()
	_vis.name = "Visual"
	_vis.scale = Vector3.ONE * size
	add_child(_vis)
	var mi := MeshInstance3D.new()
	mi.name = "Knot"
	mi.mesh = RootMesh.arch_mesh(shape_seed)
	mi.material_override = _mat
	_vis.add_child(mi)
	# Va chạm: 2 chân + thân vòm (dưới vòm chừa lối, Foxy chui qua được)
	for x in [-1.35, 1.4]:
		_shapes.append(Vis.shape(self, Vis.cyl_shape(0.55 * size, 1.5 * size), Vector3(x * size, 0.75 * size, 0)))
	_shapes.append(Vis.shape(self, Vis.box_shape(Vector3(2.0, 0.6, 0.8) * size), Vector3(0.05 * size, 2.05 * size, 0)))
	# Vùng chém: cả vòm, ngang tầm chém đứng (chém vào gầm vòm cũng trúng)
	_area = Area3D.new()
	_area.name = "HitArea"
	_area.collision_layer = 1
	_area.collision_mask = 0
	_area.monitoring = false
	add_child(_area)
	Vis.shape(_area, Vis.box_shape(Vector3(3.4, 1.8, 1.2) * size), Vector3(0, 0.9 * size, 0))
	if SaveManager.is_cleared(self):
		is_cut = true
		# Đã đứt từ trước: củ rễ không còn (không để xác rễ gây nhầm "còn phải chém")
		_vis.visible = false
		for s in _shapes:
			s.set_deferred("disabled", true)
		_area.set_deferred("monitorable", false)
		cut.emit.call_deferred(self)


func _process(delta: float) -> void:
	if is_cut:
		return
	# "Thở" nhẹ: rễ còn sống
	_t += delta
	var k := sin(_t * 1.8) * 0.018
	_vis.scale = Vector3(size * (1.0 + k), size * (1.0 - k), size * (1.0 + k))


func on_tail_hit(_from: Vector3, _from_echo: bool) -> void:
	if is_cut:
		return
	if not WeaponGate.check(self, &"Sword", _from):
		return
	_hits += 1
	Sfx.play_3d(&"object_cut", global_position, -1.0, 0.08)
	var tw := create_tween()
	tw.tween_property(_vis, "scale", Vector3(size * 1.08, size * 0.88, size * 1.08), 0.06)
	tw.tween_property(_vis, "scale", Vector3(size * 0.96, size * 1.05, size * 0.96), 0.1)
	tw.tween_property(_vis, "scale", Vector3.ONE * size, 0.12)
	_burst(5)
	if _hits < hits_to_cut:
		return
	is_cut = true
	SaveManager.mark_cleared(self)
	tw.kill()
	_burst(14)
	# Vòm sụp xuống, khô bạc màu
	var t2 := create_tween().set_parallel()
	t2.tween_property(_vis, "scale", Vector3(size * 1.05, size * 0.35, size * 1.1), 0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	t2.tween_method(func(v: float) -> void: _mat.set_shader_parameter("wither", v), 0.0, 1.0, 0.9)
	# Rồi teo hẳn, rút xuống đất và biến mất (kèm một đợt vụn) – người chơi biết củ này đã xong
	var t3 := create_tween()
	t3.tween_interval(1.0)
	t3.tween_callback(_burst.bind(10))
	t3.tween_property(_vis, "scale", Vector3(size * 1.15, size * 0.02, size * 1.15), 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t3.parallel().tween_property(_vis, "position:y", -0.25 * size, 0.6)
	t3.tween_callback(func() -> void: _vis.visible = false)
	for s in _shapes:
		s.set_deferred("disabled", true)
	_area.set_deferred("monitorable", false)
	cut.emit(self)


## Dùng cho InteractHighlight
func can_highlight() -> bool:
	return not is_cut


## Mảnh vỏ / rêu vụn bắn ra khi chém
func _burst(n: int) -> void:
	var bark := Vis.mat(Color(0.5, 0.4, 0.22))
	var moss := Vis.mat(Color(0.35, 0.62, 0.18))
	for i in n:
		var c := MeshInstance3D.new()
		c.mesh = Vis.box(Vector3.ONE * randf_range(0.08, 0.16))
		c.material_override = moss if i % 3 == 0 else bark
		c.top_level = true
		add_child(c)
		c.global_position = global_position + Vector3(randf_range(-0.8, 0.8), randf_range(0.6, 1.8) * size, randf_range(-0.4, 0.4))
		var to := c.global_position + Vector3(randf_range(-1.5, 1.5), randf_range(0.4, 1.2), randf_range(-1.5, 1.5))
		var tw := c.create_tween()
		tw.tween_property(c, "global_position", to, 0.25).set_ease(Tween.EASE_OUT)
		tw.tween_property(c, "global_position:y", global_position.y + 0.05, 0.3).set_ease(Tween.EASE_IN)
		tw.tween_interval(0.4)
		tw.tween_callback(c.queue_free)


## "Vũ khí là chìa khóa" (12/2026): chỉ Kiếm tác dụng – huy hiệu InteractHighlight hiện icon Kiếm, vũ khí khác nảy lại
func interact_weapon() -> StringName:
	return &"Sword"
