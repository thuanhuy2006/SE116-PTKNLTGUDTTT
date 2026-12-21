class_name HammerShockwaveChain
extends Node3D

## Chuỗi nổ dung nham tiến về phía trước của kỹ năng E khi cầm Búa (`Skill_e_hammer`):
## - Tạo khe nứt dung nham lan dài trên mặt đất về phía trước mặt Foxy.
## - Từ dưới khe nứt kích hoạt chuỗi `explosion_count` (mặc định 7) đợt nổ trồi lên cao,
##   đợt sau to và cao hơn đợt trước (vụ nổ cuối to gấp `final_scale_ratio` = 1.5 lần vụ nổ đầu),
##   đánh trúng cả quái đứng dưới đất lẫn đối tượng bay thấp bên trên.

const WIND_VFX := preload("res://entities/player_3d/wind_vfx_helpers.gd")
const GROUND_CRATER_SHADER := preload("res://assets/shaders/ground_crater.gdshader")
const GROUND_FISSURE_LINE_SHADER := preload("res://assets/shaders/ground_fissure_line.gdshader")

@export var explosion_count: int = 7
@export var first_explosion_distance: float = 1.6
@export var step_distance: float = 1.45
@export var step_interval: float = 0.08
@export var base_radius: float = 1.6
@export var final_scale_ratio: float = 1.5
@export var base_eruption_height: float = 4.2
@export var pushback_speed: float = 13.5
@export var damage_per_explosion: float = 30.0
@export var visual_fade_duration: float = 0.44

var caster: Foxy3D = null
## Thần Lôi (Ultimate Búa): mỗi vụ nổ có 1 tia sét giáng xuống
var thunder_strikes: bool = false
var cast_origin: Vector3 = Vector3.ZERO
var cast_forward: Vector3 = Vector3.BACK

var spawned_count: int = 0
var spawned_radii: Array[float] = []
var spawned_scales: Array[float] = []
var spawned_positions: Array[Vector3] = []
var total_pushback_hits: int = 0
var last_eruption_height: float = 0.0

var _elapsed: float = 0.0
var _next_spawn_time: float = 0.0
var _finish_timer: float = 0.0
var _active_visuals: Array[Dictionary] = []
var _fissure_mesh: MeshInstance3D = null
var _fissure_mat: ShaderMaterial = null
var _fissure_total_len: float = 10.0


func _ready() -> void:
	add_to_group("hammer_shockwave_chain")
	_build_forward_fissure()
	# Kích hoạt ngay vụ nổ đầu tiên tại điểm búa đập xuống
	_spawn_next_explosion()
	_next_spawn_time = step_interval


func _build_forward_fissure() -> void:
	var fwd := cast_forward
	fwd.y = 0.0
	if fwd.length_squared() < 0.0001:
		fwd = Vector3.BACK
	else:
		fwd = fwd.normalized()

	var end_dist := first_explosion_distance + float(maxi(0, explosion_count - 1)) * step_distance + base_radius * final_scale_ratio * 0.85
	var start_dist := maxf(0.45, first_explosion_distance - 0.9)
	_fissure_total_len = maxf(2.0, end_dist - start_dist)
	var mid_dist := (start_dist + end_dist) * 0.5

	_fissure_mesh = MeshInstance3D.new()
	_fissure_mesh.name = "ForwardFissureLine"
	_fissure_mesh.top_level = true
	var p := PlaneMesh.new()
	p.size = Vector2(base_radius * final_scale_ratio * 1.35, _fissure_total_len)
	_fissure_mesh.mesh = p
	_fissure_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	_fissure_mat = ShaderMaterial.new()
	_fissure_mat.shader = GROUND_FISSURE_LINE_SHADER
	_fissure_mat.set_shader_parameter("reveal", 0.16)
	_fissure_mat.set_shader_parameter("fade_alpha", 1.0)
	_fissure_mesh.material_override = _fissure_mat
	add_child(_fissure_mesh)
	_fissure_mesh.global_position = Vector3(
		cast_origin.x + fwd.x * mid_dist,
		cast_origin.y + 0.03,
		cast_origin.z + fwd.z * mid_dist
	)
	_fissure_mesh.rotation.y = atan2(fwd.x, fwd.z)


func is_finished() -> bool:
	return spawned_count >= explosion_count and _active_visuals.is_empty()


func _physics_process(delta: float) -> void:
	_elapsed += delta

	while spawned_count < explosion_count and _elapsed >= _next_spawn_time:
		_spawn_next_explosion()
		_next_spawn_time += step_interval

	_update_visuals(delta)

	if spawned_count >= explosion_count and _active_visuals.is_empty():
		_finish_timer += delta
		if _finish_timer >= 0.05:
			queue_free()


func _spawn_next_explosion() -> void:
	if spawned_count >= explosion_count:
		return

	var idx := spawned_count
	spawned_count += 1

	var fwd := cast_forward
	fwd.y = 0.0
	if fwd.length_squared() < 0.0001:
		fwd = Vector3.BACK
	else:
		fwd = fwd.normalized()
	var sfx_pos := cast_origin + fwd * (first_explosion_distance + float(idx) * step_distance)
	Sfx.play_3d(&"hammer_shockwave", sfx_pos, 1.0, 0.06, 0.92 + float(idx) * 0.03)
	if idx == 0:
		# cú nện búa mở chuỗi nổ
		Sfx.play(&"hammer_slam", 0.0, 0.04, 0.9)
	elif idx == explosion_count - 1:
		# vụ nổ cuối to nhất – kết bằng một tiếng nện lớn
		Sfx.play_3d(&"hammer_knockup_slam", sfx_pos, 1.0, 0.04, 0.95)

	var ratio := float(idx) / float(maxi(1, explosion_count - 1))
	# Càng nổ càng to, cái cuối to gấp 1.5 lần cái đầu
	var scale_mult := lerpf(1.0, final_scale_ratio, ratio)
	var radius_k := base_radius * scale_mult
	var eruption_h := base_eruption_height * scale_mult
	last_eruption_height = eruption_h
	var dist := first_explosion_distance + float(idx) * step_distance
	var world_pos := Vector3(
		cast_origin.x + fwd.x * dist,
		cast_origin.y,
		cast_origin.z + fwd.z * dist
	)

	spawned_scales.append(scale_mult)
	spawned_radii.append(radius_k)
	spawned_positions.append(world_pos)

	_create_explosion_visual(idx, world_pos, radius_k, scale_mult, eruption_h)
	_apply_explosion_hit_and_pushback(world_pos, radius_k, eruption_h, fwd)
	if thunder_strikes and caster != null and is_instance_valid(caster):
		caster.thunder_e_strike(world_pos, radius_k)


func _create_explosion_visual(idx: int, world_pos: Vector3, radius_k: float, scale_mult: float, eruption_h: float) -> void:
	var holder := Node3D.new()
	holder.name = "CircularBlast_%d" % (idx + 1)
	holder.top_level = true
	add_child(holder)
	holder.global_position = world_pos

	# 1. Miệng hố nứt dung nham ngay dưới chân cột nổ
	var crater_plane := PlaneMesh.new()
	crater_plane.size = Vector2(radius_k * 2.05, radius_k * 2.05)
	var crater_mi := MeshInstance3D.new()
	crater_mi.name = "BlastCrater"
	crater_mi.mesh = crater_plane
	crater_mi.position = Vector3(0.0, 0.04, 0.0)
	crater_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var crater_mat := ShaderMaterial.new()
	crater_mat.shader = GROUND_CRATER_SHADER
	crater_mat.set_shader_parameter("depth_strength", 0.90)
	crater_mat.set_shader_parameter("crack_reach", 0.92)
	crater_mat.set_shader_parameter("crack_arms", 9.0)
	crater_mat.set_shader_parameter("crack_width", 0.055)
	crater_mat.set_shader_parameter("glow_color", Color(1.0, 0.35, 0.08))
	crater_mat.set_shader_parameter("glow_strength", 1.45)
	crater_mat.set_shader_parameter("lava_amount", 1.0)
	crater_mat.set_shader_parameter("fade_alpha", 1.0)
	crater_mat.set_shader_parameter("seed", 3.1 + float(idx) * 2.7)
	crater_mi.material_override = crater_mat
	holder.add_child(crater_mi)

	# 2. Vòng sóng xung kích mặt đất bung ra theo đúng bán kính nổ
	var ring_plane := PlaneMesh.new()
	ring_plane.size = Vector2(radius_k * 2.1, radius_k * 2.1)
	var ring_mi := MeshInstance3D.new()
	ring_mi.mesh = ring_plane
	ring_mi.position = Vector3(0.0, 0.055, 0.0)
	ring_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ring_mat := WIND_VFX.create_ground_ring_material({
		"color_core": Color(1.0, 0.88, 0.42, 1.0),
		"color_edge": Color(1.0, 0.30, 0.06, 1.0),
		"alpha_strength": 0.92,
		"emission_boost": 1.75,
		"rot_speed": 2.4,
		"ring_radius": 0.86,
		"ring_width": 0.068,
		"swirl_arms": 6.0,
		"swirl_twist": 2.5,
		"inward_scroll": -2.6,
		"inner_mist": 0.32,
	})
	ring_mi.material_override = ring_mat
	holder.add_child(ring_mi)

	# 3. Cột phun nổ bốc cao từ lòng đất (phễu lửa ngoài + lõi xung kích cao bên trong để với tới quái bay thấp)
	var outer_mat := WIND_VFX.create_wind_flow_material({
		"color_core": Color(1.0, 0.82, 0.32, 1.0),
		"color_edge": Color(1.0, 0.28, 0.05, 1.0),
		"alpha_strength": 0.95,
		"emission_boost": 1.85,
		"scroll_speed": Vector2(0.8, 3.8),
		"noise_scale": Vector2(3.4, 3.2),
		"threshold": 0.22,
		"feather": 0.44,
		"edge_fade_u": Vector2(0.04, 0.04),
		"edge_fade_v": Vector2(0.10, 0.28),
		"flutter_amp": 0.07,
		"flutter_freq": 7.0,
		"time_offset": float(idx) * 0.61,
	})
	var plume := MeshInstance3D.new()
	plume.name = "OuterEruptionPlume"
	plume.mesh = WIND_VFX.build_vortex_funnel_mesh(eruption_h * 0.88, radius_k * 0.46, radius_k * 1.04, 0.85, 24, 12, 0.55, 0.08)
	plume.material_override = outer_mat
	plume.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	plume.position = Vector3(0.0, 0.04, 0.0)
	holder.add_child(plume)

	var core_mat := WIND_VFX.create_wind_flow_material({
		"color_core": Color(1.0, 0.96, 0.72, 1.0),
		"color_edge": Color(1.0, 0.48, 0.10, 1.0),
		"alpha_strength": 1.05,
		"emission_boost": 2.25,
		"scroll_speed": Vector2(0.5, 4.6),
		"noise_scale": Vector2(2.8, 2.6),
		"threshold": 0.18,
		"feather": 0.42,
		"edge_fade_u": Vector2(0.04, 0.04),
		"edge_fade_v": Vector2(0.08, 0.26),
		"flutter_amp": 0.035,
		"time_offset": float(idx) * 0.91,
	})
	var core := MeshInstance3D.new()
	core.name = "InnerCoreSpire"
	core.mesh = WIND_VFX.build_vortex_funnel_mesh(eruption_h * 1.02, radius_k * 0.20, radius_k * 0.46, 0.70, 18, 10, 0.30, 0.04)
	core.material_override = core_mat
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	core.position = Vector3(0.0, 0.04, 0.0)
	holder.add_child(core)

	# 4. Đá nóng chảy & tàn lửa bắn vọt lên cao từ mỗi đợt nổ
	var shards: Array[Dictionary] = []
	var shard_mesh := BoxMesh.new()
	shard_mesh.size = Vector3(0.18, 0.20, 0.18)
	for s in range(4):
		var s_mat := StandardMaterial3D.new()
		s_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		s_mat.albedo_color = Color(0.28, 0.12, 0.08, 1.0)
		s_mat.emission_enabled = true
		s_mat.emission = Color(1.0, 0.36, 0.06)
		s_mat.emission_energy_multiplier = 2.2
		var sm := MeshInstance3D.new()
		sm.mesh = shard_mesh
		sm.material_override = s_mat
		sm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var a := TAU * float(s) / 4.0 + float(idx) * 0.7
		var rr := radius_k * 0.35
		sm.position = Vector3(cos(a) * rr, 0.15, sin(a) * rr)
		sm.scale = Vector3.ONE * lerpf(0.8, 1.25, scale_mult - 1.0)
		holder.add_child(sm)
		shards.append({
			"node": sm,
			"mat": s_mat,
			"vel": Vector3(cos(a) * 2.4, (11.5 + float(s % 2) * 3.5) * lerpf(0.95, 1.22, scale_mult - 1.0), sin(a) * 2.4),
		})

	plume.scale = Vector3(0.75, 0.15, 0.75)
	core.scale = Vector3(0.75, 0.15, 0.75)

	_active_visuals.append({
		"node": holder,
		"crater_mat": crater_mat,
		"ring_mi": ring_mi,
		"ring_mat": ring_mat,
		"outer_mat": outer_mat,
		"core_mat": core_mat,
		"plume": plume,
		"core": core,
		"shards": shards,
		"age": 0.0,
	})


func _update_visuals(delta: float) -> void:
	# Khe nứt lan dần lên phía trước đồng bộ với chuỗi nổ rồi mờ đi sau khi nổ xong
	if _fissure_mat != null:
		var chain_dur := maxf(float(maxi(1, explosion_count - 1)) * step_interval, 0.1)
		var rev := clampf(0.14 + (_elapsed / chain_dur) * 0.96, 0.14, 1.15)
		_fissure_mat.set_shader_parameter("reveal", rev)
		var total_wait := chain_dur + visual_fade_duration * 0.85
		var fis_fade := 1.0
		if _elapsed > total_wait * 0.55:
			fis_fade = clampf(1.0 - (_elapsed - total_wait * 0.55) / maxf(total_wait * 0.45, 0.1), 0.0, 1.0)
		_fissure_mat.set_shader_parameter("fade_alpha", fis_fade)

	var i := _active_visuals.size() - 1
	while i >= 0:
		var item: Dictionary = _active_visuals[i]
		var age := float(item["age"]) + delta
		item["age"] = age
		var t := clampf(age / maxf(visual_fade_duration, 0.05), 0.0, 1.0)
		var node := item["node"] as Node3D
		var crater_mat := item["crater_mat"] as ShaderMaterial
		var ring_mi := item["ring_mi"] as Node3D
		var ring_mat := item["ring_mat"] as ShaderMaterial
		var outer_mat := item["outer_mat"] as ShaderMaterial
		var core_mat := item["core_mat"] as ShaderMaterial
		var plume := item["plume"] as Node3D
		var core := item["core"] as Node3D

		# Cột nổ bắn vọt lên cực nhanh trong 0.11s đầu rồi tan biến dần
		var rise_u := clampf(age / 0.11, 0.0, 1.0)
		var rise_ease := 1.0 - pow(1.0 - rise_u, 2.4)
		var col_fade := clampf(1.0 - maxf(t - 0.18, 0.0) / 0.82, 0.0, 1.0)
		var ring_fade := 1.0 - t

		if plume != null:
			plume.scale = Vector3(lerpf(0.72, 1.12, t), lerpf(0.18, 1.05, rise_ease), lerpf(0.72, 1.12, t))
			plume.rotation.y += 4.5 * delta
		if core != null:
			core.scale = Vector3(lerpf(0.75, 0.45, t), lerpf(0.18, 1.12, rise_ease), lerpf(0.75, 0.45, t))
			core.rotation.y -= 6.5 * delta
		if ring_mi != null:
			var rs := lerpf(0.42, 1.12, 1.0 - pow(1.0 - t, 2.0))
			ring_mi.scale = Vector3(rs, 1.0, rs)
		if crater_mat != null:
			crater_mat.set_shader_parameter("fade_alpha", ring_fade)
		if ring_mat != null:
			ring_mat.set_shader_parameter("alpha_strength", 0.92 * ring_fade)
		if outer_mat != null:
			outer_mat.set_shader_parameter("alpha_strength", 0.95 * col_fade)
		if core_mat != null:
			core_mat.set_shader_parameter("alpha_strength", 1.05 * col_fade)

		for sh in item["shards"]:
			var sm: MeshInstance3D = sh["node"]
			var s_mat: StandardMaterial3D = sh["mat"]
			var vel: Vector3 = sh["vel"]
			if sm != null:
				vel.y -= 24.0 * delta
				sm.position += vel * delta
				sm.rotation += Vector3(6.5, 4.0, 5.2) * delta
				sh["vel"] = vel
			if s_mat != null:
				s_mat.albedo_color.a = ring_fade

		if t >= 1.0:
			if node != null and is_instance_valid(node):
				node.queue_free()
			_active_visuals.remove_at(i)
		i -= 1


func _apply_explosion_hit_and_pushback(center: Vector3, radius_k: float, eruption_h: float, fwd: Vector3) -> void:
	if caster != null and is_instance_valid(caster) and caster.has_method("ambush_probe"):
		caster.call("ambush_probe", &"hammer", center, radius_k + 0.3)
	if caster == null or not is_instance_valid(caster):
		return

	# Thu thập quái trong cả vùng thấp gần mặt đất và dọc chiều cao cột nổ (trúng cả mục tiêu bay thấp bên trên)
	var candidate_map: Dictionary = {}
	for e in caster.find_enemies_in_sphere(center + Vector3.UP * 0.6, radius_k + 0.35):
		if e != null and is_instance_valid(e):
			candidate_map[e.get_instance_id()] = e
	for e in caster.find_enemies_in_sphere(center + Vector3.UP * (eruption_h * 0.5), maxf(radius_k, eruption_h * 0.55) + 0.8):
		if e != null and is_instance_valid(e):
			candidate_map[e.get_instance_id()] = e

	for enemy: Node3D in candidate_map.values():
		if enemy == null or not is_instance_valid(enemy):
			continue
		var diff := enemy.global_position - center
		var dy := diff.y
		diff.y = 0.0
		if diff.length() > radius_k + 0.25:
			continue
		if dy < -0.9 or dy > eruption_h:
			continue
		if not enemy.is_in_group("enemy"):
			if enemy.has_method("on_hammer_wave_hit"):
				enemy.call("on_hammer_wave_hit", center, &"hammer_skill_e")
			elif enemy.has_method("on_tail_hit"):
				enemy.call("on_tail_hit", center, false)
			continue
		var radial_dir := diff.normalized() if diff.length_squared() > 0.001 else fwd
		# Đẩy lùi quái về phía trước theo hướng chuỗi nổ tiến tới kết hợp hất tung lên theo cột nổ
		var push_dir := (fwd * 0.78 + radial_dir * 0.22).normalized()
		var up_boost := 10.5 if dy > 0.8 else 8.8
		var vel := push_dir * pushback_speed + Vector3(0.0, up_boost, 0.0)

		caster.apply_enemy_displacement(enemy, vel, 0.55, &"hammer_launch")
		total_pushback_hits += 1

		var hurt := enemy.get_node_or_null("HurtArea3D") as HurtArea3D
		if hurt != null:
			caster.begin_hit_source("skill_e", &"Hammer")
			hurt.take_damage(push_dir, damage_per_explosion)
			caster.end_hit_source()
			caster.apply_enemy_displacement(enemy, vel, 0.55, &"hammer_launch")
		elif enemy.has_method("take_damage"):
			enemy.call("take_damage", damage_per_explosion)
			caster.apply_enemy_displacement(enemy, vel, 0.55, &"hammer_launch")
		caster.apply_enemy_slow(enemy)
		if "combat_vfx" in caster:
			var cv = caster.get("combat_vfx")
			if cv != null and is_instance_valid(cv):
				cv.on_player_attack_hit(enemy, true)
