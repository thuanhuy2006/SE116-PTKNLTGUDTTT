@tool
class_name WeaponObstacle
extends StaticBody3D

## Chướng ngại cần vũ khí của map SAU (GDD 5.4) – chặn lối vào khu ẩn. Người chơi thấy từ lần đầu, quay lại sau.
## - BOULDER (Búa): tảng đá chắn hang. Foxy3D đang cầm búa (phím 4) chém trúng thì vỡ.
## - LEAF_PILE (Quạt): đống lá khô che miệng hang – Foxy3D cầm quạt quạt trúng thì bay hết.
## - EYE_SWITCH (Súng): mắt công tắc bên kia vực – Súng bắn trúng (`on_shot`) thì phát `cleared`.
## `is_on` = đã phá (dùng làm nguồn cho RootGate / RootStep, ví dụ mắt công tắc hạ cầu).
## Đánh bằng vũ khí khác: rung, tóe tia và HUD gợi ý vũ khí cần dùng.
## Gốc node ở tâm mặt đất.

signal cleared

enum Kind { BOULDER, LEAF_PILE, EYE_SWITCH }

@export var kind: Kind = Kind.BOULDER
## Kích thước khối chắn (m)
@export var size := Vector3(3.0, 2.6, 2.0)
## Model thay cho hình dựng bằng code (gốc ở tâm mặt đất; ví dụ đống lá assets/models/jungle/leaf_pile/leaf_pile.tscn).
## Đống lá có model: bị thổi thì lá bay tung theo hướng gió.
@export var model: PackedScene
## Không có hình (vật khác vẽ hình, ví dụ đối trọng của DrawBridge) – chỉ giữ va chạm làm đích bắn / chém
@export var hidden := false

var _done := false
var is_on := false
var _visual: Node3D
var _shape: CollisionShape3D
var _hint_cd := 0.0
var _blow_dir := Vector3.ZERO

const NEEDS := {Kind.BOULDER: "Búa", Kind.LEAF_PILE: "Quạt", Kind.EYE_SWITCH: "Súng"}


func _ready() -> void:
	_build()
	if Engine.is_editor_hint():
		return
	add_to_group("tail_hittable")
	add_to_group("weapon_obstacle")
	if kind == Kind.LEAF_PILE:
		# Súng không tự nhắm vào đống lá; gió Quạt (sóng gió / lốc) tìm thấy và gọi apply_wind_impulse
		add_to_group("no_gun_auto_aim")
		add_to_group("wind_pushable")
	# tra autoload lúc chạy (không tham chiếu tĩnh) – test chạy bằng --script chưa đăng ký autoload lúc biên dịch
	var sm := get_node_or_null("/root/SaveManager")
	if sm != null and sm.call("is_cleared", self):
		_done = true
		is_on = true
		_shape.set_deferred("disabled", true)
		remove_from_group("tail_hittable")
		_visual.visible = false
		cleared.emit.call_deferred()


func _process(delta: float) -> void:
	if _hint_cd > 0.0:
		_hint_cd -= delta


func _build() -> void:
	for c in get_children():
		remove_child(c)
		c.free()
	_shape = CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	_shape.shape = b
	_shape.position.y = size.y / 2.0
	add_child(_shape)
	_visual = Node3D.new()
	add_child(_visual)
	if hidden:
		return
	if model != null:
		_visual.add_child(model.instantiate())
		return
	match kind:
		Kind.BOULDER:
			var rock := StandardMaterial3D.new()
			rock.albedo_color = Color(0.5, 0.5, 0.52)
			var crack := StandardMaterial3D.new()
			crack.albedo_color = Color(0.3, 0.3, 0.33)
			_part(_sphere(0.5, 7), rock, Vector3(0, size.y * 0.45, 0), Vector3(size.x, size.y * 0.95, size.z))
			_part(_sphere(0.5, 6), rock, Vector3(size.x * 0.35, size.y * 0.25, size.z * 0.15), Vector3(size.x * 0.45, size.y * 0.5, size.z * 0.6))
			_part(_box(Vector3(0.06, size.y * 0.5, 0.05)), crack, Vector3(-0.2, size.y * 0.5, size.z * 0.48), Vector3.ONE, Vector3(0, 0, 0.3))
			_part(_box(Vector3(0.05, size.y * 0.35, 0.05)), crack, Vector3(0.1, size.y * 0.6, size.z * 0.47), Vector3.ONE, Vector3(0, 0, -0.5))
		Kind.LEAF_PILE:
			var colors := [Color(0.75, 0.45, 0.18), Color(0.85, 0.6, 0.22), Color(0.6, 0.35, 0.15)]
			var rng := RandomNumberGenerator.new()
			rng.seed = 77
			for i in 18:
				var m := StandardMaterial3D.new()
				m.albedo_color = colors[i % 3]
				var p := Vector3(rng.randf_range(-0.5, 0.5) * size.x, 0, rng.randf_range(-0.5, 0.5) * size.z)
				p.y = (1.0 - Vector2(p.x / size.x, p.z / size.z).length() * 1.4) * size.y * 0.8
				_part(_box(Vector3(0.6, 0.06, 0.4)), m, p, Vector3.ONE, Vector3(rng.randf_range(-0.6, 0.6), rng.randf() * TAU, rng.randf_range(-0.6, 0.6)))
			var mound := StandardMaterial3D.new()
			mound.albedo_color = Color(0.55, 0.36, 0.17)
			_part(_sphere(0.5, 8), mound, Vector3(0, 0, 0), Vector3(size.x, size.y * 1.6, size.z))
		Kind.EYE_SWITCH:
			var stone := StandardMaterial3D.new()
			stone.albedo_color = Color(0.45, 0.42, 0.4)
			var eye := StandardMaterial3D.new()
			eye.albedo_color = Color(0.75, 0.3, 1.0)
			eye.emission_enabled = true
			eye.emission = Color(0.75, 0.3, 1.0)
			eye.emission_energy_multiplier = 1.5
			var pupil := StandardMaterial3D.new()
			pupil.albedo_color = Color(0.05, 0.02, 0.08)
			_part(_box(Vector3(0.8, size.y * 0.75, 0.8)), stone, Vector3(0, size.y * 0.375, 0))
			_part(_sphere(0.5, 10), eye, Vector3(0, size.y * 0.88, 0), Vector3.ONE * 0.75)
			_part(_sphere(0.5, 8), pupil, Vector3(0, size.y * 0.88, 0.3), Vector3(0.3, 0.4, 0.2))


func _part(mesh: Mesh, mat: Material, pos: Vector3, scl := Vector3.ONE, rot := Vector3.ZERO) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.scale = scl
	mi.rotation = rot
	_visual.add_child(mi)


static func _sphere(r: float, segs: int) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = segs
	s.rings = maxi(segs / 2, 3)
	return s


static func _box(s: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = s
	return b


func on_tail_hit(from: Vector3, _from_echo: bool) -> void:
	if _done:
		return
	var player := _find_player()
	if kind == Kind.BOULDER and player and player.get("current_weapon") == &"Hammer":
		_break()
		return
	if kind == Kind.LEAF_PILE and player and player.get("current_weapon") == &"Fan":
		_blow_dir = Vector3(global_position.x - from.x, 0.0, global_position.z - from.z).normalized()
		_break()
		return
	var t := create_tween()
	t.tween_property(_visual, "position:x", 0.06, 0.04)
	t.tween_property(_visual, "position:x", -0.06, 0.04)
	t.tween_property(_visual, "position:x", 0.0, 0.04)
	if _hint_cd <= 0.0:
		_hint_cd = 3.0
		get_tree().call_group("hud", "flash_message", "Cần %s để mở lối này – quay lại sau!" % NEEDS[kind], 2.0)


## Gió của Quạt (sóng gió, lốc xoáy) – chỉ đống lá
func apply_wind_impulse(vel: Vector3) -> void:
	if kind == Kind.LEAF_PILE and not _done:
		_blow_dir = Vector3(vel.x, 0.0, vel.z).normalized()
		_break()


## Súng bắn trúng (đạn gọi hàm này) – chỉ mắt công tắc
func on_shot(_from: Vector3) -> void:
	if kind == Kind.EYE_SWITCH:
		clear_obstacle()


## Gọi khi đúng vũ khí tác động (súng bắn mắt công tắc, quạt thổi đống lá…)
func clear_obstacle() -> void:
	if not _done:
		_break()


func _break() -> void:
	_done = true
	is_on = true
	var save_mgr := get_node_or_null("/root/SaveManager")
	if save_mgr != null:
		save_mgr.call("mark_cleared", self)
	_shape.set_deferred("disabled", true)
	remove_from_group("tail_hittable")
	if kind == Kind.LEAF_PILE and model != null:
		Sfx.play_3d(&"fan_wind_wave", global_position, -0.5, 0.06, 1.12)
		_leaf_burst()
		var tl := create_tween().set_parallel()
		tl.tween_property(_visual, "scale", Vector3(1.15, 0.02, 1.15), 0.7).set_trans(Tween.TRANS_SINE)
		tl.chain().tween_callback(func() -> void: _visual.visible = false)
		cleared.emit()
		return
	Sfx.play_3d(&"stone_break" if kind == Kind.BOULDER else &"armor_break", global_position, 0.0, 0.06)
	var t := create_tween()
	t.tween_property(_visual, "scale", Vector3(1.3, 0.05, 1.3), 0.3).set_trans(Tween.TRANS_BACK)
	t.tween_callback(func() -> void: _visual.visible = false)
	cleared.emit()


## Lá bay tung theo hướng gió (CPUParticles một lần, dùng atlas lá của đống lá)
func _leaf_burst() -> void:
	var dir := _blow_dir
	if dir == Vector3.ZERO:
		var p := _find_player()
		dir = Vector3(global_position.x - p.global_position.x, 0.0, global_position.z - p.global_position.z).normalized() if p else Vector3.FORWARD
	spawn_leaf_burst(self, size, dir, 240)


## Lá khô bay tung theo hướng `dir` từ khối `box` (m, gốc ở tâm mặt đất của `parent`) – dùng chung cho đống lá
## chắn lối và đống lá phục kích (AmbushPile)
static func spawn_leaf_burst(parent: Node3D, box: Vector3, dir: Vector3, amount: int) -> void:
	var ps := CPUParticles3D.new()
	ps.name = "LeafBurst"
	ps.one_shot = true
	ps.explosiveness = 0.85
	ps.amount = amount
	ps.lifetime = 2.6
	ps.local_coords = false
	ps.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	ps.emission_box_extents = Vector3(box.x * 0.45, box.y * 0.4, box.z * 0.45)
	ps.position = Vector3(0, box.y * 0.4, 0)
	ps.direction = parent.global_basis.inverse() * (dir + Vector3(0, 0.9, 0)).normalized()
	ps.spread = 40.0
	ps.initial_velocity_min = 4.0
	ps.initial_velocity_max = 9.0
	ps.gravity = Vector3(0, -2.5, 0)
	ps.damping_min = 1.5
	ps.damping_max = 3.0
	ps.angular_velocity_min = -400.0
	ps.angular_velocity_max = 400.0
	ps.angle_min = 0.0
	ps.angle_max = 360.0
	ps.scale_amount_min = 0.7
	ps.scale_amount_max = 1.3
	ps.particle_flag_rotate_y = false
	var q := QuadMesh.new()
	q.size = Vector2(0.45, 0.45)
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://assets/models/jungle/leaf_pile/leaf_atlas.png")
	m.uv1_scale = Vector3(0.5, 0.5, 1.0)
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.5
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	q.material = m
	ps.mesh = q
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.25, 0.5, 0.75, 1.0])
	g.colors = PackedColorArray([Color(0.8, 0.55, 0.17), Color(0.84, 0.4, 0.11), Color(0.58, 0.22, 0.08), Color(0.45, 0.28, 0.12), Color(0.7, 0.62, 0.45)])
	ps.color_initial_ramp = g
	# cuối đời lá thu nhỏ dần rồi mất (alpha scissor không mờ dần được)
	var shrink := Curve.new()
	shrink.add_point(Vector2(0.0, 1.0))
	shrink.add_point(Vector2(0.75, 1.0))
	shrink.add_point(Vector2(1.0, 0.0))
	ps.scale_amount_curve = shrink
	parent.add_child(ps)
	ps.emitting = true
	parent.get_tree().create_timer(ps.lifetime + 0.5).timeout.connect(ps.queue_free)


func _find_player() -> Node3D:
	var ps := get_tree().get_nodes_in_group("player")
	return ps[0] if ps.size() > 0 else null
