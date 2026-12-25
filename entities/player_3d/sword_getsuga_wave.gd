class_name SwordGetsugaWave
extends Node3D

## Luồng kiếm khí hình trăng khuyết kiểu Getsuga Tenshou (Bleach) bay thẳng về phía trước,
## chém xuyên qua hàng loạt quái trên đường đi, gây sát thương và hất tung nhẹ.

const GETSUGA_SHADER := preload("res://assets/shaders/getsuga_wave.gdshader")

@export var max_distance: float = 19.5
@export var travel_speed: float = 26.0
@export var wave_height: float = 4.0
@export var hit_half_width: float = 2.25
@export var damage: float = 38.0
@export var push_distance: float = 2.6
@export var lift_impulse: float = 6.2
@export var crescent_tilt_deg: float = -22.0
var is_dash_slash: bool = false

var shooter: Node = null
var hit_kind := ""   # loại đòn lúc phóng (Endless)
var cast_forward: Vector3 = Vector3.FORWARD
## Hướng bay thật (3D khi nhắm vào thân Rồng Đỏ – aim_at_3d), mặc định = cast_forward
var move_dir: Vector3 = Vector3.ZERO

var _traveled: float = 0.0
var _fading: bool = false
var _fade_t: float = 0.0
const FADE_DURATION: float = 0.16

var _hit_area: Area3D = null
var _damaged_enemies: Dictionary = {}
var _wave_root: Node3D = null
var _shader_mats: Array[ShaderMaterial] = []
var _trail_ribbon: MeshInstance3D = null
var _trail_mat: ShaderMaterial = null
var _light: OmniLight3D = null
var _spark_nodes: Array[Dictionary] = []


func setup(p_shooter: Node, p_origin: Vector3, p_forward: Vector3, p_damage: float = 38.0, p_max_distance: float = 19.5) -> void:
	shooter = p_shooter
	damage = p_damage
	max_distance = p_max_distance
	var flat := Vector3(p_forward.x, 0.0, p_forward.z)
	if flat.length_squared() < 0.0001:
		flat = Vector3.FORWARD
	cast_forward = flat.normalized()
	if is_inside_tree():
		look_at_from_position(p_origin, p_origin + cast_forward, Vector3.UP)
	else:
		position = p_origin
		rotation.y = atan2(-cast_forward.x, -cast_forward.z)


## Bay thẳng (3D) tới điểm trên thân mục tiêu cao: ngóc sóng kiếm theo hướng `dir`, tầm bay ít nhất `dist`
func aim_at_3d(origin: Vector3, dir: Vector3, dist: float) -> void:
	move_dir = dir.normalized()
	max_distance = maxf(max_distance, dist)
	if is_inside_tree():
		var up := Vector3.UP if absf(move_dir.y) < 0.95 else cast_forward
		look_at_from_position(origin, origin + move_dir, up)


func _ready() -> void:
	_build_crescent_visuals()
	_build_hit_area()
	_apply_fade(1.0)
	set_physics_process(true)


func _build_crescent_visuals() -> void:
	_wave_root = Node3D.new()
	_wave_root.name = "GetsugaCrescentRoot"
	_wave_root.position = Vector3(0.0, 1.05 if is_dash_slash else 1.38, 0.0)
	_wave_root.rotation_degrees.x = -14.0 if is_dash_slash else -10.0
	add_child(_wave_root)

	# Duy nhất 1 vệt chém hình chữ X sắc nét lao thẳng về phía trước (Hold to/mập hơn; Attack_Dash gọn tầm nhưng dày)
	var x_mesh := _create_x_slash_mesh(1.75, 1.35, 1.08, 0.50, 44.0, 24) if is_dash_slash else _create_x_slash_mesh(2.25, 1.55, 1.28, 0.58, 40.0, 28)
	var main_mat := ShaderMaterial.new()
	main_mat.shader = GETSUGA_SHADER
	main_mat.set_shader_parameter("core_color", Color(0.96, 1.0, 1.0, 1.0))
	main_mat.set_shader_parameter("mid_color", Color(0.32, 0.88, 1.0, 1.0) if is_dash_slash else Color(0.24, 0.84, 1.0, 1.0))
	main_mat.set_shader_parameter("tail_color", Color(0.08, 0.34, 0.98, 1.0) if is_dash_slash else Color(0.06, 0.24, 0.96, 1.0))
	main_mat.set_shader_parameter("intensity", 3.6 if is_dash_slash else 3.8)
	main_mat.set_shader_parameter("scroll_speed", 8.2 if is_dash_slash else 7.0)
	main_mat.set_shader_parameter("edge_soft_sides", 1.0)

	var main_inst := MeshInstance3D.new()
	main_inst.name = "GetsugaMainBlade"
	main_inst.mesh = x_mesh
	main_inst.material_override = main_mat
	main_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_wave_root.add_child(main_inst)
	_shader_mats.append(main_mat)

	_light = OmniLight3D.new()
	_light.name = "GetsugaWaveLight"
	_light.light_color = Color(0.35, 0.86, 1.0, 1.0)
	_light.light_energy = 3.2
	_light.omni_range = 5.6
	_light.position = Vector3(0.0, 1.15, -0.3)
	add_child(_light)


func _create_x_slash_mesh(
	half_span: float,
	forward_curve: float,
	tail_depth: float,
	ribbon_width: float,
	arm_angle_deg: float,
	segments: int
) -> ArrayMesh:
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()

	for sign_dir: float in [-1.0, 1.0]:
		var roll := deg_to_rad(arm_angle_deg * sign_dir)
		var axis_dir := Vector3(sin(roll), cos(roll), 0.0).normalized()
		# Tạo độ rộng mặt cắt ngang để góc camera từ trên cao nhìn xuống vẫn thấy rõ nét vệt X mảnh
		var lateral_dir := Vector3(cos(roll), -sin(roll), 0.0).normalized()
		var base_idx := verts.size()

		for i in range(segments + 1):
			var t := float(i) / float(segments)
			var ang := lerpf(-PI * 0.48, PI * 0.48, t)
			var span_pos := sin(ang) * half_span
			var arch := pow(maxf(cos(ang), 0.0), 0.55)
			var front_z := -cos(ang) * forward_curve
			var back_z := front_z + arch * tail_depth + 0.14
			var half_w := ribbon_width * arch

			var spine: Vector3 = axis_dir * span_pos
			var p_front: Vector3 = spine + Vector3(0.0, 0.0, front_z)
			var p_back: Vector3 = spine + lateral_dir * (half_w * sign_dir) + Vector3(0.0, 0.0, back_z)

			verts.append(p_front)
			uvs.append(Vector2(t, 0.0))
			verts.append(p_back)
			uvs.append(Vector2(t, 1.0))

		for i in range(segments):
			var a := base_idx + i * 2
			var b := a + 1
			var c := a + 2
			var d := a + 3
			indices.append(a)
			indices.append(c)
			indices.append(b)
			indices.append(b)
			indices.append(c)
			indices.append(d)

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _build_hit_area() -> void:
	_hit_area = Area3D.new()
	_hit_area.name = "GetsugaHitArea"
	_hit_area.collision_layer = 0
	_hit_area.collision_mask = 0xFFFF
	_hit_area.monitoring = true
	_hit_area.monitorable = false
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(hit_half_width * 2.0, wave_height, 2.4 if is_dash_slash else 3.1)
	shape.shape = box
	shape.position = Vector3(0.0, wave_height * 0.42, -0.5)
	_hit_area.add_child(shape)
	add_child(_hit_area)


func _physics_process(delta: float) -> void:
	if _fading:
		_fade_t += delta
		var remain := clampf(1.0 - _fade_t / FADE_DURATION, 0.0, 1.0)
		_apply_fade(remain)
		if remain <= 0.0:
			queue_free()
		return

	var step := travel_speed * delta
	global_position += (move_dir if move_dir != Vector3.ZERO else cast_forward) * step
	_traveled += step

	# Hiệu ứng mở rộng uy lực nhẹ khi bay ra
	var progress := clampf(_traveled / maxf(max_distance, 0.01), 0.0, 1.0)
	if _wave_root != null:
		var scale_xy := lerpf(0.88, 1.18, sin(minf(progress * 1.4, 1.0) * PI * 0.5))
		_wave_root.scale = Vector3(scale_xy, scale_xy, 1.0 + progress * 0.15)

	for entry in _spark_nodes:
		var spark: MeshInstance3D = entry["node"]
		var phase: float = entry["phase"]
		spark.position.z = float(entry["base_z"]) + fmod(Time.get_ticks_msec() * 0.008 + phase, 1.4)

	if _traveled >= max_distance * 0.8:
		var tail_alpha := clampf((max_distance - _traveled) / maxf(max_distance * 0.2, 0.01), 0.0, 1.0)
		_apply_fade(tail_alpha)

	_check_hits()

	if _traveled >= max_distance:
		_start_fade()


func _check_hits() -> void:
	if shooter != null and is_instance_valid(shooter) and shooter.has_method("find_enemies_in_sphere"):
		var nearby: Array = shooter.call("find_enemies_in_sphere_skill" if shooter.has_method("find_enemies_in_sphere_skill") else "find_enemies_in_sphere", global_position + Vector3.UP * 0.8, hit_half_width)
		for enemy in nearby:
			if enemy is Node3D and is_instance_valid(enemy):
				_hit_enemy_target(enemy as Node3D)
	if _hit_area == null:
		return
	var areas := _hit_area.get_overlapping_areas()
	for area in areas:
		_try_hit_node(area)
	var bodies := _hit_area.get_overlapping_bodies()
	for body in bodies:
		_try_hit_node(body)


func _hit_enemy_target(target: Node3D) -> void:
	if not is_instance_valid(target) or target == shooter or target.is_in_group("player"):
		return
	var key := target.get_instance_id()
	if _damaged_enemies.has(key):
		return
	_damaged_enemies[key] = true
	var to_enemy: Vector3 = target.global_position - global_position
	var push_dir := Vector3(to_enemy.x, 0.0, to_enemy.z)
	if push_dir.length_squared() < 0.001:
		push_dir = cast_forward
	else:
		push_dir = (push_dir.normalized() * 0.35 + cast_forward * 0.65).normalized()
	var hurt := target.get_node_or_null("HurtArea3D") as HurtArea3D
	if shooter != null and is_instance_valid(shooter) and shooter.has_method("begin_hit_source"):
		shooter.call("begin_hit_source", hit_kind, &"Sword")
	if hurt != null:
		hurt.take_damage(push_dir, damage)
	elif target.has_method("take_damage"):
		target.call("take_damage", damage)
	if shooter != null and is_instance_valid(shooter) and shooter.has_method("begin_hit_source"):
		shooter.call("end_hit_source")
	if shooter != null and shooter.has_method("apply_enemy_displacement"):
		var vel := push_dir * (push_distance * 3.0) + Vector3.UP * lift_impulse
		shooter.apply_enemy_displacement(target, vel, 0.28)
	if not target.is_in_group("enemy") and target.has_method("on_tail_hit"):
		var hit_from: Vector3 = (shooter as Node3D).global_position if (shooter is Node3D and is_instance_valid(shooter)) else global_position
		target.call("on_tail_hit", hit_from, false)
	_spawn_slash_hit_flash(target.global_position + Vector3(0.0, 1.0, 0.0))
	if shooter != null and is_instance_valid(shooter) and "combat_vfx" in shooter:
		var cv = shooter.get("combat_vfx")
		if cv != null and is_instance_valid(cv):
			cv.on_player_attack_hit(target, true)


func _try_hit_node(node: Node) -> void:
	if not is_instance_valid(node) or node == shooter:
		return
	if node.is_in_group("player"):
		return
	if node is HurtArea3D:
		var hurt := node as HurtArea3D
		var target := hurt.get_parent() as Node3D
		if is_instance_valid(target):
			_hit_enemy_target(target)
	elif node.is_in_group("tail_hittable"):
		if node.get_node_or_null("HurtArea3D") != null and node is Node3D:
			_hit_enemy_target(node as Node3D)
			return
		var obj_key := node.get_instance_id()
		if _damaged_enemies.has(obj_key):
			return
		_damaged_enemies[obj_key] = true
		if node.has_method("on_tail_hit"):
			var hit_from: Vector3 = (shooter as Node3D).global_position if (shooter is Node3D and is_instance_valid(shooter)) else global_position
			node.call("on_tail_hit", hit_from, false)


func _start_fade() -> void:
	_fading = true
	_fade_t = 0.0
	if _hit_area != null:
		_hit_area.monitoring = false


func _apply_fade(alpha: float) -> void:
	for mat in _shader_mats:
		if is_instance_valid(mat):
			mat.set_shader_parameter("fade_alpha", alpha)
	for entry in _spark_nodes:
		var mat: StandardMaterial3D = entry["mat"]
		if is_instance_valid(mat):
			mat.albedo_color.a = 0.85 * alpha
	if is_instance_valid(_light):
		_light.light_energy = 3.4 * alpha


func _spawn_slash_hit_flash(world_pos: Vector3) -> void:
	var host := get_parent()
	if host == null or not is_instance_valid(host):
		return
	var flash := OmniLight3D.new()
	flash.light_color = Color(0.55, 0.94, 1.0)
	flash.light_energy = 4.2
	flash.omni_range = 3.2
	host.add_child(flash)
	flash.global_position = world_pos
	var tw := flash.create_tween()
	tw.tween_property(flash, "light_energy", 0.0, 0.14)
	tw.tween_callback(flash.queue_free)
