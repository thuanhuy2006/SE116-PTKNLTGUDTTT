class_name GunKamehaBeam
extends Node3D

## Luồng đạn năng lượng xuyên thấu kiểu Kamehameha (`GunKamehaBeam`) của vũ khí Súng:
## - Kích hoạt ở `Knockup_gun` sau khi giữ Hold Súng đủ >= 1.0 giây rồi buông ra.
## - Phóng luồng tia năng lượng khổng lồ với shader dòng chảy plasma xanh + vòng xung kích.
## - Phát ánh sáng xanh rọi sáng các vật xung quanh dọc theo toàn bộ luồng tia.

const KAMEHA_SHADER: Shader = preload("res://assets/shaders/kameha_beam.gdshader")

var caster: Node3D = null
var direction: Vector3 = Vector3.BACK
var max_length: float = 24.0
var beam_radius: float = 1.25
var duration: float = 0.56
var expand_time: float = 0.09
var damage: float = 30.0
var is_enhanced: bool = false
var enhanced_push_speed: float = 20.0
var base_push_speed: float = 6.0
var piercing: bool = true
## Trúng tối đa chừng này mục tiêu (dọc tia, gần trước) – 0 = không giới hạn (chiêu cuối R)
var max_targets: int = 0
## Tia 3D tới điểm con trỏ trên thân Rồng Đỏ (Foxy3D.spawn_gun_kameha_beam): giữ thành phần y của `direction`
var aim_3d: bool = false

var _elapsed: float = 0.0
var _current_length: float = 0.0
var _hit_ids: Dictionary = {}

var _beam_pivot: Node3D
var _core_cyl: MeshInstance3D
var _outer_cyl: MeshInstance3D
var _muzzle_sphere: MeshInstance3D
var _tip_sphere: MeshInstance3D
var _shock_ring: MeshInstance3D
var _core_mat: StandardMaterial3D
var _outer_mat: StandardMaterial3D
var _shader_mat: ShaderMaterial
var _ring_mat: StandardMaterial3D
var _beam_lights: Array[OmniLight3D] = []


func _ready() -> void:
	if not is_in_group("player_bullet"):
		add_to_group("player_bullet")
	if not is_in_group("gun_kameha_beam"):
		add_to_group("gun_kameha_beam")

	if not aim_3d:
		direction.y = 0.0
	if direction.length_squared() < 0.0001:
		direction = Vector3.BACK
	else:
		direction = direction.normalized()

	_build_visuals()
	_update_beam_geometry(max_length * 0.35)
	_sweep_beam_targets(max_length)


func _build_visuals() -> void:
	_beam_pivot = Node3D.new()
	_beam_pivot.name = "BeamPivot"
	add_child(_beam_pivot)
	_beam_pivot.rotation.y = atan2(direction.x, direction.z)
	if aim_3d:
		_beam_pivot.rotation.x = -asin(clampf(direction.y, -1.0, 1.0))

	var core_col := Color(0.92, 0.99, 1.0, 0.98)
	var outer_col := Color(1.0, 0.48, 0.20, 0.72) if is_enhanced else Color(0.16, 0.78, 1.0, 0.85)
	var emit_col := Color(1.0, 0.42, 0.14) if is_enhanced else Color(0.14, 0.72, 1.0)

	_core_mat = StandardMaterial3D.new()
	_core_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_core_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_core_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_core_mat.albedo_color = core_col
	_core_mat.emission_enabled = true
	_core_mat.emission = Color(0.75, 0.96, 1.0)
	_core_mat.emission_energy_multiplier = 5.4

	_outer_mat = StandardMaterial3D.new()
	_outer_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_outer_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_outer_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_outer_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_outer_mat.albedo_color = outer_col
	_outer_mat.emission_enabled = true
	_outer_mat.emission = emit_col
	_outer_mat.emission_energy_multiplier = 4.2

	_shader_mat = ShaderMaterial.new()
	_shader_mat.shader = KAMEHA_SHADER
	_shader_mat.set_shader_parameter("core_color", Color(0.92, 0.99, 1.0, 1.0))
	_shader_mat.set_shader_parameter("edge_color", Color(1.0, 0.48, 0.18, 1.0) if is_enhanced else Color(0.10, 0.68, 1.0, 1.0))
	_shader_mat.set_shader_parameter("flow_speed", 8.0)
	_shader_mat.set_shader_parameter("fade_alpha", 1.0)

	_ring_mat = StandardMaterial3D.new()
	_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_ring_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring_mat.albedo_color = Color(0.32, 0.88, 1.0, 0.92)
	_ring_mat.emission_enabled = true
	_ring_mat.emission = Color(0.22, 0.80, 1.0)
	_ring_mat.emission_energy_multiplier = 4.8

	# Quả cầu tụ lực ở đầu nòng súng
	var muz_mesh := SphereMesh.new()
	muz_mesh.radius = beam_radius * 0.68
	muz_mesh.height = beam_radius * 1.36
	muz_mesh.radial_segments = 16
	muz_mesh.rings = 8
	_muzzle_sphere = MeshInstance3D.new()
	_muzzle_sphere.mesh = muz_mesh
	_muzzle_sphere.material_override = _shader_mat
	_muzzle_sphere.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beam_pivot.add_child(_muzzle_sphere)

	# Lõi tia năng lượng bên trong
	var core_mesh := CylinderMesh.new()
	core_mesh.top_radius = beam_radius * 0.28
	core_mesh.bottom_radius = beam_radius * 0.24
	core_mesh.height = 1.0
	core_mesh.radial_segments = 18
	_core_cyl = MeshInstance3D.new()
	_core_cyl.mesh = core_mesh
	_core_cyl.material_override = _core_mat
	_core_cyl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_core_cyl.rotation.x = PI * 0.5
	_beam_pivot.add_child(_core_cyl)

	# Vỏ hào quang Kameha bên ngoài dùng shader plasma
	var outer_mesh := CylinderMesh.new()
	outer_mesh.top_radius = beam_radius * 0.72
	outer_mesh.bottom_radius = beam_radius * 0.50
	outer_mesh.height = 1.0
	outer_mesh.radial_segments = 24
	outer_mesh.rings = 6
	_outer_cyl = MeshInstance3D.new()
	_outer_cyl.mesh = outer_mesh
	_outer_cyl.material_override = _shader_mat
	_outer_cyl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_outer_cyl.rotation.x = PI * 0.5
	_beam_pivot.add_child(_outer_cyl)

	# Vòng xung kích tỏa ra từ đầu nòng súng
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = beam_radius * 0.72
	ring_mesh.outer_radius = beam_radius * 1.15
	ring_mesh.rings = 24
	ring_mesh.ring_segments = 10
	_shock_ring = MeshInstance3D.new()
	_shock_ring.mesh = ring_mesh
	_shock_ring.material_override = _ring_mat
	_shock_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shock_ring.rotation.x = PI * 0.5
	_shock_ring.position = Vector3(0.0, 0.0, 0.3)
	_beam_pivot.add_child(_shock_ring)

	# Đầu luồng chưởng Kameha phía trước
	var tip_mesh := SphereMesh.new()
	tip_mesh.radius = beam_radius * 0.76
	tip_mesh.height = beam_radius * 1.52
	tip_mesh.radial_segments = 16
	tip_mesh.rings = 8
	_tip_sphere = MeshInstance3D.new()
	_tip_sphere.mesh = tip_mesh
	_tip_sphere.material_override = _shader_mat
	_tip_sphere.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beam_pivot.add_child(_tip_sphere)

	# 3 nguồn sáng xanh rọi sáng môi trường xung quanh dọc theo đường tia
	_beam_lights.clear()
	for i in range(3):
		var light := OmniLight3D.new()
		light.name = "KamehaBeamLight%d" % i
		light.light_color = Color(0.20, 0.78, 1.0)
		light.light_energy = 7.8 if i == 0 else 6.0
		light.omni_range = 15.0 if i == 0 else 13.0
		light.omni_attenuation = 1.2
		light.shadow_enabled = false
		_beam_pivot.add_child(light)
		_beam_lights.append(light)


func _update_beam_geometry(length: float) -> void:
	_current_length = maxf(length, 0.5)
	if _core_cyl != null:
		_core_cyl.scale = Vector3(1.0, _current_length, 1.0)
		_core_cyl.position = Vector3(0.0, 0.0, _current_length * 0.5)
	if _outer_cyl != null:
		_outer_cyl.scale = Vector3(1.0, _current_length, 1.0)
		_outer_cyl.position = Vector3(0.0, 0.0, _current_length * 0.5)
	if _tip_sphere != null:
		_tip_sphere.position = Vector3(0.0, 0.0, _current_length)
	if _beam_lights.size() >= 3:
		_beam_lights[0].position = Vector3(0.0, 0.15, minf(1.2, _current_length * 0.16))
		_beam_lights[1].position = Vector3(0.0, 0.15, _current_length * 0.50)
		_beam_lights[2].position = Vector3(0.0, 0.15, maxf(_current_length * 0.86, 1.0))


func _physics_process(delta: float) -> void:
	_elapsed += delta
	var expand_ratio := clampf(_elapsed / maxf(expand_time, 0.01), 0.0, 1.0)
	var cur_len := lerpf(max_length * 0.35, max_length, expand_ratio)
	_update_beam_geometry(cur_len)
	_sweep_beam_targets(cur_len)

	if _muzzle_sphere != null:
		_muzzle_sphere.scale = Vector3.ONE * (0.95 + 0.22 * sin(_elapsed * 34.0))
	if _shock_ring != null:
		var ring_t := clampf(_elapsed / maxf(duration * 0.62, 0.1), 0.0, 1.0)
		var ring_s := lerpf(0.75, 2.5, ring_t)
		_shock_ring.scale = Vector3(ring_s, ring_s, 1.0)
		_shock_ring.position = Vector3(0.0, 0.0, lerpf(0.25, 2.4, ring_t))
		if _ring_mat != null:
			_ring_mat.albedo_color.a = 0.92 * (1.0 - ring_t)

	# Hiệu ứng co giãn và mờ dần ở nửa cuối thời gian tồn tại
	var fade_alpha := 1.0
	if _elapsed > duration * 0.45:
		var fade_t := clampf((_elapsed - duration * 0.45) / maxf(duration * 0.55, 0.01), 0.0, 1.0)
		fade_alpha = 1.0 - fade_t
		var width_scale := lerpf(1.18, 0.14, fade_t)
		if _core_cyl != null:
			_core_cyl.scale.x = width_scale
			_core_cyl.scale.z = width_scale
		if _outer_cyl != null:
			_outer_cyl.scale.x = width_scale
			_outer_cyl.scale.z = width_scale
		if _core_mat != null:
			_core_mat.albedo_color.a = lerpf(0.98, 0.0, fade_t)
		if _outer_mat != null:
			_outer_mat.albedo_color.a = lerpf(0.72, 0.0, fade_t)
	if _shader_mat != null:
		_shader_mat.set_shader_parameter("fade_alpha", fade_alpha)
	for i in range(_beam_lights.size()):
		var base_e := 7.8 if i == 0 else 6.0
		_beam_lights[i].light_energy = base_e * fade_alpha

	if _elapsed >= duration:
		queue_free()


## Quét xuyên thấu toàn bộ mục tiêu dọc theo đường thẳng của tia Kameha (không dừng lại ở mục tiêu đầu tiên)
func _sweep_beam_targets(beam_len: float) -> int:
	if not is_inside_tree():
		return 0
	var hits := 0
	var origin := global_position
	var step_size := maxf(beam_radius * 0.7, 0.65)
	var steps := maxi(2, int(ceil(beam_len / step_size)))

	for i in range(steps + 1):
		var dist := minf(float(i) * step_size, beam_len)
		var sample_pos := origin + direction * dist

		if caster != null and is_instance_valid(caster) and caster.has_method("find_enemies_in_sphere"):
			var search_center := sample_pos if aim_3d else Vector3(sample_pos.x, caster.global_position.y + 0.75, sample_pos.z)
			var enemies: Array = caster.call("find_enemies_in_sphere_skill" if caster.has_method("find_enemies_in_sphere_skill") else "find_enemies_in_sphere", search_center, beam_radius + 0.45)
			for enemy_variant in enemies:
				var enemy := enemy_variant as Node3D
				if enemy == null or not is_instance_valid(enemy):
					continue
				# Kiểm tra khoảng cách vuông góc tới trục tia Kameha và khoảng cách dọc tia
				var to_enemy := enemy.global_position - origin
				if not aim_3d:
					to_enemy.y = 0.0
				var along := to_enemy.dot(direction)
				if along < -0.6 or along > beam_len + 0.8:
					continue
				var perp := (to_enemy - direction * along).length()
				if perp > beam_radius + 0.55:
					continue

				var iid := enemy.get_instance_id()
				if _hit_ids.has(iid):
					continue
				if max_targets > 0 and _hit_ids.size() >= max_targets:
					return hits
				_hit_ids[iid] = true
				_apply_beam_hit(enemy, sample_pos)
				hits += 1

	return hits


func _apply_beam_hit(enemy: Node3D, impact_pos: Vector3) -> void:
	if enemy == null or not is_instance_valid(enemy):
		return

	if enemy.is_in_group("weapon_obstacle") and "kind" in enemy and int(enemy.get("kind")) == 2 and enemy.has_method("clear_obstacle"):
		enemy.call("clear_obstacle")
		if caster != null and is_instance_valid(caster) and caster.has_signal("attack_landed"):
			caster.emit_signal("attack_landed", enemy)
		return

	if enemy.has_method("on_shot"):
		var shot_from := caster.global_position if ("interact_range" in enemy and caster != null and is_instance_valid(caster)) else impact_pos
		enemy.call("on_shot", shot_from)
		if caster != null and is_instance_valid(caster) and caster.has_signal("attack_landed"):
			caster.emit_signal("attack_landed", enemy)
		return

	var push_spd := enhanced_push_speed if is_enhanced else base_push_speed
	var vel := direction * push_spd + Vector3(0.0, 1.8 if is_enhanced else 0.9, 0.0)
	var stun_dur := 0.55 if is_enhanced else 0.30

	if caster != null and is_instance_valid(caster) and caster.has_method("apply_enemy_displacement"):
		caster.call("apply_enemy_displacement", enemy, vel, stun_dur)

	var hurt := enemy.get_node_or_null("HurtArea3D") as HurtArea3D
	if hurt != null:
		hurt.take_damage(direction, damage)
	elif enemy.has_method("take_damage"):
		enemy.call("take_damage", damage)

	if caster != null and is_instance_valid(caster) and caster.has_method("apply_enemy_displacement"):
		caster.call("apply_enemy_displacement", enemy, vel, stun_dur)

	if not enemy.is_in_group("enemy") and enemy.has_method("on_tail_hit"):
		var hit_from := caster.global_position if (enemy.is_in_group("chest") and caster != null and is_instance_valid(caster)) else impact_pos
		enemy.call("on_tail_hit", hit_from, false)

	if caster != null and is_instance_valid(caster) and caster.has_signal("attack_landed"):
		caster.emit_signal("attack_landed", enemy)
