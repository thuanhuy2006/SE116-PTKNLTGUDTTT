class_name ForestAmbience
extends Node3D

## Hạt bay lơ lửng quanh Foxy cho cảm giác rừng sống: lá rơi chao nghiêng + bụi phấn lấp lánh trong nắng.
## Hai khối CPUParticles3D (tọa độ thế giới) bám theo người chơi – số hạt cố định, tải gần như không đổi.
## Ban đêm (DayNight.is_night): bụi phấn đổi thành đốm sáng xanh vàng như đom đóm, lá rơi thưa hơn.

@export var area := Vector3(30.0, 9.0, 24.0)
## 0 = không có lá rơi (Rừng đêm, 25/12/2026: lá bay ngang màn hình gây rối, bỏ hẳn – không tạo node)
@export var leaf_count := 60
@export var mote_count := 70

var _leaves: CPUParticles3D
var _motes: CPUParticles3D
var _player: Node3D


func _ready() -> void:
	if leaf_count > 0:
		_leaves = _make_leaves()
		add_child(_leaves)
	_motes = _make_motes()
	add_child(_motes)
	if Engine.has_singleton("DayNight") or has_node("/root/DayNight"):
		var dn := get_node_or_null("/root/DayNight")
		if dn:
			dn.time_changed.connect(_on_time_changed)
			_on_time_changed(dn.is_night)


func _process(_delta: float) -> void:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
		if _player == null:
			return
	var p := _player.global_position
	if _leaves:
		_leaves.global_position = p + Vector3(0, 5.5, -1.0)
	_motes.global_position = p + Vector3(0, 1.6, -1.0)


func _on_time_changed(night: bool) -> void:
	if _leaves:
		_leaves.speed_scale = 0.6 if night else 1.0
	var m := _motes.mesh.surface_get_material(0) as StandardMaterial3D
	m.albedo_color = Color(0.75, 1.0, 0.45, 0.95) if night else Color(1.0, 0.95, 0.75, 0.8)
	m.emission = Color(0.6, 1.0, 0.35) if night else Color(1.0, 0.9, 0.6)
	m.emission_energy_multiplier = 3.0 if night else 2.2


func _make_leaves() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "FallingLeaves"
	p.amount = leaf_count
	p.lifetime = 9.0
	p.preprocess = 9.0
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(area.x * 0.5, 0.5, area.z * 0.5)
	p.direction = Vector3(0.3, -1, 0.15)
	p.spread = 25.0
	p.gravity = Vector3(0, -0.35, 0)
	p.initial_velocity_min = 0.5
	p.initial_velocity_max = 1.0
	p.angular_velocity_min = -120.0
	p.angular_velocity_max = 120.0
	p.angle_min = 0.0
	p.angle_max = 360.0
	p.tangential_accel_min = -0.6
	p.tangential_accel_max = 0.6
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.2
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.1, 0.85, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	p.color_ramp = g
	var cols := Gradient.new()
	cols.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	cols.colors = PackedColorArray([Color(1.0, 0.72, 0.25), Color(0.85, 0.9, 0.4), Color(1.0, 0.5, 0.22)])
	p.color_initial_ramp = cols
	var q := QuadMesh.new()
	q.size = Vector2(0.5, 0.5)
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://assets/textures/leaf_particle.png")
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.vertex_color_use_as_albedo = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	# lá hơi tự sáng để nổi trên nền rừng tối
	m.emission_enabled = true
	m.emission = Color(0.9, 0.6, 0.2)
	m.emission_energy_multiplier = 0.35
	q.material = m
	p.mesh = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


func _make_motes() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "Motes"
	p.amount = mote_count
	p.lifetime = 6.0
	p.preprocess = 6.0
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(area.x * 0.45, 1.6, area.z * 0.45)
	p.direction = Vector3(0, 1, 0)
	p.spread = 180.0
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = 0.05
	p.initial_velocity_max = 0.25
	p.tangential_accel_min = -0.15
	p.tangential_accel_max = 0.15
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.2
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.3, 0.7, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	p.color_ramp = g
	var q := QuadMesh.new()
	q.size = Vector2(0.18, 0.18)
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.vertex_color_use_as_albedo = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(1.0, 0.95, 0.75, 0.8)
	# chấm tròn mềm
	var gt := GradientTexture2D.new()
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	var gg := Gradient.new()
	gg.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	gt.gradient = gg
	gt.width = 32
	gt.height = 32
	m.albedo_texture = gt
	m.emission_enabled = true
	m.emission = Color(1.0, 0.9, 0.6)
	m.emission_energy_multiplier = 2.2
	q.material = m
	p.mesh = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p
