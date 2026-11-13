class_name DashVFX
extends Node3D

## Hiệu ứng lướt (`DashVFX`) chau truốt cho mọi vũ khí của Foxy3D:
## 1. Xung khí nén rẽ gió dạng vòng đứng ngay điểm xuất phát (+ vòng bụi gió sát đất khi lướt mặt đất).
## 2. Nón khí động học ôm quanh Foxy suốt pha lướt với các sợi gió trượt ngược về sau.
## 3. 5 dải lụa tốc độ lướt ngang 2 bên thân & vai Foxy + các tia sáng / hạt bụi tốc độ kéo vệt phía sau.
## 4. Tự mờ gọn và tự hủy khi kết thúc lướt hoặc khi ngắt sang state khác.

const WIND_VFX := preload("res://entities/player_3d/wind_vfx_helpers.gd")

var target: Node3D = null
var dash_dir: Vector3 = Vector3.BACK
var duration: float = 0.28
var in_air: bool = false
var accent_color: Color = Color(0.55, 0.92, 1.0, 1.0)
var core_color: Color = Color(0.96, 0.995, 1.0, 1.0)

var _elapsed: float = 0.0
var _stopping: bool = false
var _fade_elapsed: float = 0.0
var _fade_duration: float = 0.16

var _launch_group: Node3D = null
var _shock_ring: MeshInstance3D = null
var _shock_ring_mat: ShaderMaterial = null
var _ground_wake: MeshInstance3D = null
var _ground_wake_mat: ShaderMaterial = null
var _follow_group: Node3D = null
var _cone_mesh: MeshInstance3D = null
var _flow_mats: Array[Dictionary] = []
var _sparks: Array[Dictionary] = []
var _kick_streaks: Array[Dictionary] = []
var _spark_timer: float = 0.0


func _ready() -> void:
	add_to_group("dash_vfx")
	top_level = true
	_build_visuals()
	_sync_follow_transform()


func _build_visuals() -> void:
	var fwd := dash_dir
	fwd.y = 0.0
	if fwd.length_squared() < 0.0001:
		fwd = Vector3.BACK
	else:
		fwd = fwd.normalized()
	var yaw := atan2(fwd.x, fwd.z)

	# 1. Điểm xuất phát: vòng xung kích rẽ không khí đứng + vòng gió mặt đất
	_launch_group = Node3D.new()
	_launch_group.name = "DashLaunchBurst"
	add_child(_launch_group)
	if is_instance_valid(target):
		_launch_group.global_position = target.global_position
	_launch_group.rotation.y = yaw

	# Vòng xung kích dựng đứng vuông góc hướng lướt
	_shock_ring = MeshInstance3D.new()
	_shock_ring.name = "AirBreakRing"
	var p := PlaneMesh.new()
	p.size = Vector2(2.2, 2.2)
	_shock_ring.mesh = p
	_shock_ring.position = Vector3(0.0, 0.95, 0.25)
	_shock_ring.rotation.x = PI * 0.5
	_shock_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shock_ring_mat = WIND_VFX.create_ground_ring_material({
		"color_core": core_color,
		"color_edge": accent_color,
		"alpha_strength": 0.92,
		"emission_boost": 1.65,
		"rot_speed": 4.2,
		"ring_radius": 0.82,
		"ring_width": 0.07,
		"swirl_arms": 6.0,
		"swirl_twist": 3.5,
		"inward_scroll": -2.4,
		"inner_mist": 0.24,
	})
	_shock_ring.material_override = _shock_ring_mat
	_launch_group.add_child(_shock_ring)

	if not in_air:
		_ground_wake = MeshInstance3D.new()
		_ground_wake.name = "GroundLaunchWake"
		var gp := PlaneMesh.new()
		gp.size = Vector2(2.6, 2.6)
		_ground_wake.mesh = gp
		_ground_wake.position = Vector3(0.0, 0.05, 0.05)
		_ground_wake.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_ground_wake_mat = WIND_VFX.create_ground_ring_material({
			"color_core": Color(0.95, 0.98, 1.0, 1.0),
			"color_edge": accent_color,
			"alpha_strength": 0.62,
			"emission_boost": 1.15,
			"rot_speed": 2.6,
			"ring_radius": 0.84,
			"ring_width": 0.06,
			"swirl_arms": 5.0,
			"swirl_twist": 4.5,
			"inward_scroll": -1.8,
			"inner_mist": 0.30,
		})
		_ground_wake.material_override = _ground_wake_mat
		_launch_group.add_child(_ground_wake)

	# 6 tia khí bung ra phía sau ngay khoảnh khắc đạp chân lướt đi
	var kick_mesh := WIND_VFX.build_diamond_fleck_mesh(0.04, 0.34)
	for i in range(6):
		var side := -1.0 if i % 2 == 0 else 1.0
		var spread := float(i / 2) * 0.28 + 0.16
		var k_mat := StandardMaterial3D.new()
		k_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		k_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		k_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		k_mat.albedo_color = Color(core_color.r, core_color.g, core_color.b, 0.85)
		k_mat.emission_enabled = true
		k_mat.emission = accent_color
		k_mat.emission_energy_multiplier = 1.6
		var k_mi := MeshInstance3D.new()
		k_mi.mesh = kick_mesh
		k_mi.material_override = k_mat
		k_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var start_p := Vector3(side * (0.28 + spread * 0.4), 0.35 + float(i % 3) * 0.32, 0.0)
		k_mi.position = start_p
		var dir_local := Vector3(side * spread * 0.95, 0.18 + float(i % 2) * 0.16, -1.0).normalized()
		k_mi.rotation.y = atan2(dir_local.x, dir_local.z)
		_launch_group.add_child(k_mi)
		_kick_streaks.append({
			"node": k_mi,
			"mat": k_mat,
			"vel": dir_local * (3.6 + float(i % 3) * 0.9),
		})

	# 2. Nhóm bám theo Foxy suốt pha lướt: nón rẽ gió + 5 dải lụa tốc độ
	_follow_group = Node3D.new()
	_follow_group.name = "DashSlipstream"
	add_child(_follow_group)
	_follow_group.rotation.y = yaw

	var cone_mat := _add_flow_mat({
		"color_core": core_color,
		"color_edge": accent_color,
		"alpha_strength": 0.78,
		"emission_boost": 1.35,
		"scroll_speed": Vector2(4.2, 0.15),
		"noise_scale": Vector2(2.0, 7.5),
		"threshold": 0.28,
		"feather": 0.48,
		"edge_fade_u": Vector2(0.16, 0.32),
		"edge_fade_v": Vector2(0.02, 0.02),
		"flutter_amp": 0.025,
	}, 0.78)
	_cone_mesh = MeshInstance3D.new()
	_cone_mesh.name = "AirSlipstreamCone"
	_cone_mesh.mesh = WIND_VFX.build_speed_cone_mesh(2.25, 0.86, 28, 10)
	_cone_mesh.material_override = cone_mat
	_cone_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cone_mesh.position = Vector3(0.0, 0.88, 0.18)
	_follow_group.add_child(_cone_mesh)

	var offsets := [
		Vector3(-0.62, 0.96, 0.15),
		Vector3(0.62, 0.96, 0.15),
		Vector3(-0.42, 0.42, 0.05),
		Vector3(0.42, 0.42, 0.05),
		Vector3(0.0, 1.48, 0.10),
	]
	for i in range(offsets.size()):
		var o: Vector3 = offsets[i]
		var s_mat := _add_flow_mat({
			"color_core": core_color,
			"color_edge": accent_color,
			"alpha_strength": 0.95,
			"emission_boost": 1.55,
			"scroll_speed": Vector2(4.8, 0.2),
			"noise_scale": Vector2(1.5, 4.0),
			"threshold": 0.22,
			"feather": 0.44,
			"edge_fade_u": Vector2(0.12, 0.26),
			"edge_fade_v": Vector2(0.35, 0.35),
			"flutter_amp": 0.03,
			"time_offset": float(i) * 0.37,
		}, 0.95)
		var pts := PackedVector3Array()
		var widths := PackedFloat32Array()
		var sides := PackedVector3Array()
		var segs := 10
		for s in range(segs):
			var k := float(s) / float(segs - 1)
			var pz := lerpf(o.z + 0.30, o.z - 2.65, k)
			var px := o.x * lerpf(0.85, 1.38, k) + sin(k * PI * 1.4 + float(i)) * 0.07
			var py := o.y + cos(k * PI * 1.2 + float(i)) * 0.06
			pts.append(Vector3(px, py, pz))
			sides.append(Vector3.UP if absf(o.x) > 0.2 else Vector3.RIGHT)
			widths.append(lerpf(0.065, 0.125, sin(k * PI)))
		var rib := MeshInstance3D.new()
		rib.name = "DashStream_%d" % i
		rib.mesh = WIND_VFX.build_ribbon_mesh(pts, widths, sides, true)
		rib.material_override = s_mat
		rib.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_follow_group.add_child(rib)


func _add_flow_mat(params: Dictionary, base_a: float) -> ShaderMaterial:
	var mat := WIND_VFX.create_wind_flow_material(params)
	_flow_mats.append({
		"mat": mat,
		"base": base_a,
	})
	return mat


func stop_emitting() -> void:
	_stopping = true


func _sync_follow_transform() -> void:
	if _follow_group != null and is_instance_valid(target):
		_follow_group.global_position = target.global_position


func _process(delta: float) -> void:
	_elapsed += delta
	if _stopping:
		_fade_elapsed += delta
	elif is_instance_valid(target):
		_sync_follow_transform()

	# 1. Xung khí nén lúc bắt đầu lướt nở nhanh rồi mờ đi trong ~0.22s
	var burst_u := clampf(_elapsed / 0.22, 0.0, 1.0)
	var burst_ease := 1.0 - pow(1.0 - burst_u, 2.2)
	var burst_alpha := (1.0 - burst_u) * (1.0 - burst_u)
	if _shock_ring != null:
		var s := lerpf(0.45, 1.45, burst_ease)
		_shock_ring.scale = Vector3(s, 1.0, s)
	if _shock_ring_mat != null:
		_shock_ring_mat.set_shader_parameter("alpha_strength", 0.92 * burst_alpha)
	if _ground_wake != null:
		var gs := lerpf(0.55, 1.65, burst_ease)
		_ground_wake.scale = Vector3(gs, 1.0, gs * 1.25)
	if _ground_wake_mat != null:
		_ground_wake_mat.set_shader_parameter("alpha_strength", 0.62 * burst_alpha)

	for ks in _kick_streaks:
		var k_mi: MeshInstance3D = ks.node
		var k_mat: StandardMaterial3D = ks.mat
		var vel: Vector3 = ks.vel
		if k_mi != null:
			k_mi.position += vel * delta
		if k_mat != null:
			k_mat.albedo_color.a = 0.85 * burst_alpha

	# 2. Sinh các hạt tia gió rải dọc đường lướt khi đang lướt
	if not _stopping and is_instance_valid(target):
		_spark_timer += delta
		while _spark_timer >= 0.028 and _sparks.size() < 12:
			_spark_timer -= 0.028
			_spawn_trailing_spark()

	# Cập nhật tia gió dọc đường lướt
	var fwd := dash_dir
	fwd.y = 0.0
	if fwd.length_squared() < 0.0001:
		fwd = Vector3.BACK
	else:
		fwd = fwd.normalized()
	var idx := _sparks.size() - 1
	while idx >= 0:
		var sp := _sparks[idx]
		sp.age += delta
		var p_node: MeshInstance3D = sp.node
		var p_mat: StandardMaterial3D = sp.mat
		var life_t := float(sp.age) / float(sp.life)
		if life_t >= 1.0 or p_node == null:
			if p_node != null:
				p_node.queue_free()
			_sparks.remove_at(idx)
		else:
			p_node.global_position += (-fwd * 2.2 + Vector3(0.0, 0.55, 0.0)) * delta
			var fade := 1.0 - life_t
			p_node.scale = Vector3(fade, fade, lerpf(1.2, 0.3, life_t))
			if p_mat != null:
				p_mat.albedo_color.a = 0.85 * fade
		idx -= 1

	# 3. Nón rẽ gió & dải lụa tốc độ quanh Foxy
	var follow_alpha := 1.0
	if _stopping:
		follow_alpha = clampf(1.0 - _fade_elapsed / maxf(_fade_duration, 0.01), 0.0, 1.0)
	else:
		var d_u := clampf(_elapsed / maxf(duration, 0.05), 0.0, 1.0)
		if d_u > 0.65:
			follow_alpha = clampf((1.0 - d_u) / 0.35, 0.0, 1.0)

	for entry in _flow_mats:
		var m: ShaderMaterial = entry.mat
		if m != null:
			m.set_shader_parameter("alpha_strength", float(entry.base) * follow_alpha)

	var finished := (_stopping and _fade_elapsed >= _fade_duration and _sparks.is_empty()) or (not _stopping and _elapsed >= duration + _fade_duration + 0.15)
	if finished:
		queue_free()


func _spawn_trailing_spark() -> void:
	if not is_instance_valid(target):
		return
	var fwd := dash_dir
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length_squared() > 0.0001 else Vector3.BACK
	var right := Vector3(fwd.z, 0.0, -fwd.x)
	var idx := _sparks.size()
	var lane := (float(idx % 5) - 2.0) * 0.28
	var h := 0.32 + float((idx * 3) % 4) * 0.32

	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(core_color.r, core_color.g, core_color.b, 0.85)
	mat.emission_enabled = true
	mat.emission = accent_color
	mat.emission_energy_multiplier = 1.75

	var mi := MeshInstance3D.new()
	mi.mesh = WIND_VFX.build_diamond_fleck_mesh(0.036, 0.28)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.top_level = true
	add_child(mi)
	mi.global_position = target.global_position + right * lane + Vector3(0.0, h, 0.0) - fwd * 0.25
	mi.rotation.y = atan2(fwd.x, fwd.z)

	_sparks.append({
		"node": mi,
		"mat": mat,
		"age": 0.0,
		"life": 0.20,
	})
