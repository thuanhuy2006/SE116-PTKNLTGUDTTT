class_name FanTornado
extends Node3D

## Lốc xoáy của kỹ năng E (Skill_e_fan):
## 1. Ở frame gần cuối của `Skill_e_fan` (khi Foxy quạt tay ra trước), lốc xoáy xuất hiện từ vị trí người chơi
##    với kích thước nhỏ (`initial_scale`), bắn nhanh ra vị trí mục tiêu phía trước (`target_distance`),
##    vừa bay vừa to dần lên kích thước chuẩn và cuốn mọi quái trên đường bay về phía trước.
## 2. Khi tới vị trí mục tiêu (`reached_target_position = true`), lốc xoáy tiếp tục di chuyển ra xa
##    chầm chậm (`slow_drift_speed`) và hút mọi quái trong phạm vi tròn (`pull_radius`) về tâm lốc xoáy suốt 3 giây.
## 3. Tạo hình tự nhiên bằng phễu xoắn kép + dải xoắn ốc 3D + hạt khí bay bốc + vòng hút mặt đất có tia xoáy.

const WIND_VFX := preload("res://entities/player_3d/wind_vfx_helpers.gd")

@export var duration: float = 3.0
@export var pull_radius: float = 6.5
@export var pull_speed: float = 11.5
@export var push_from_player_speed: float = 14.5
@export var target_distance: float = 5.5
## Thời gian lốc xoáy bắn nhanh từ người chơi ra vị trí mục tiêu (giây)
@export var launch_duration: float = 0.25
## Kích thước ban đầu khi mới bắn ra từ người chơi (tỉ lệ so với kích thước đầy đủ = 1.0)
@export var initial_scale: float = 0.30
## Tốc độ lốc xoáy trôi chậm về phía trước sau khi đã tới vị trí mục tiêu (m/s)
@export var slow_drift_speed: float = 1.25
@export var tick_interval: float = 0.6
@export var tick_damage: float = 12.0

var caster: Foxy3D = null
var cast_origin: Vector3 = Vector3.ZERO
var cast_forward: Vector3 = Vector3.BACK
var start_position: Vector3 = Vector3.ZERO
var target_position: Vector3 = Vector3.ZERO
var elapsed: float = 0.0
var current_scale_factor: float = 0.30
var reached_target_position: bool = false
var distance_drifted_after_target: float = 0.0
var pulled_enemies_count: int = 0

var _tick_timer: float = 0.0
var _vortex_pivot: Node3D = null
var _ground_ring: MeshInstance3D = null
var _pull_area: Area3D = null
var _outer_funnel: MeshInstance3D = null
var _inner_funnel: MeshInstance3D = null
var _base_collar: MeshInstance3D = null
var _ribbon_group: Node3D = null
var _shader_mats: Array[Dictionary] = []
var _ring_mat: ShaderMaterial = null
var _debris_items: Array[Dictionary] = []


func _ready() -> void:
	add_to_group("fan_tornado")
	current_scale_factor = initial_scale
	scale = Vector3.ONE * current_scale_factor
	_build_area()
	_build_visuals()


## Dựng sẵn mesh lúc vào màn (Foxy3D gọi)
static func prewarm() -> void:
	var t: Node3D = new()
	t._build_visuals()
	t.free()


func _build_area() -> void:
	_pull_area = Area3D.new()
	_pull_area.name = "PullArea"
	_pull_area.collision_layer = 0
	_pull_area.collision_mask = 25
	var cs := CollisionShape3D.new()
	cs.name = "CollisionShape3D"
	var cyl := CylinderShape3D.new()
	cyl.radius = pull_radius
	cyl.height = 3.6
	cs.shape = cyl
	cs.position = Vector3(0.0, 1.8, 0.0)
	_pull_area.add_child(cs)
	add_child(_pull_area)


func _build_visuals() -> void:
	# 1. Vòng gió hút sát mặt đất (mặt phẳng shader tia xoáy vào tâm, không còn khối đặc)
	_ground_ring = MeshInstance3D.new()
	_ground_ring.name = "GroundRangeRing"
	var ring_plane := PlaneMesh.new()
	ring_plane.size = Vector2(pull_radius * 2.0, pull_radius * 2.0)
	_ground_ring.mesh = ring_plane
	_ground_ring.position = Vector3(0.0, 0.04, 0.0)
	_ground_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring_mat = WIND_VFX.create_ground_ring_material({
		"color_core": Color(0.95, 0.995, 1.0, 1.0),
		"color_edge": Color(0.50, 0.94, 0.98, 1.0),
		"alpha_strength": 0.68,
		"emission_boost": 1.35,
		"rot_speed": 3.4,
		"ring_radius": 0.88,
		"ring_width": 0.048,
		"swirl_arms": 6.0,
		"swirl_twist": 6.2,
		"inward_scroll": 1.8,
		"inner_mist": 0.42,
	})
	_ground_ring.material_override = _ring_mat
	add_child(_ground_ring)

	# 2. Thân lốc xoáy hữu cơ nhiều lớp
	_vortex_pivot = Node3D.new()
	_vortex_pivot.name = "VortexPivot"
	add_child(_vortex_pivot)

	# 2a. Phễu lõi xoáy tốc độ cao ở tâm
	var inner_mat := _add_flow_mat({
		"color_core": Color(0.97, 0.998, 1.0, 1.0),
		"color_edge": Color(0.56, 0.94, 0.99, 1.0),
		"alpha_strength": 0.88,
		"emission_boost": 1.45,
		"scroll_speed": Vector2(2.6, 1.45),
		"noise_scale": Vector2(3.2, 5.5),
		"threshold": 0.24,
		"feather": 0.45,
		"edge_fade_u": Vector2(0.04, 0.04),
		"edge_fade_v": Vector2(0.14, 0.24),
		"flutter_amp": 0.04,
		"flutter_freq": 8.0,
	}, 0.88)
	_inner_funnel = MeshInstance3D.new()
	_inner_funnel.name = "InnerVortexFunnel"
	_inner_funnel.mesh = WIND_VFX.build_vortex_funnel_mesh(4.0, 0.24, 1.48, 1.42, 36, 18, 1.6, 0.05)
	_inner_funnel.material_override = inner_mat
	_inner_funnel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_inner_funnel.position = Vector3(0.0, 0.05, 0.0)
	_vortex_pivot.add_child(_inner_funnel)

	# 2b. Vỏ sương gió ngoài mở loe mềm mại (hở các khe khí để nhìn xuyên vào lõi xoáy)
	var outer_mat := _add_flow_mat({
		"color_core": Color(0.94, 0.99, 1.0, 1.0),
		"color_edge": Color(0.62, 0.95, 0.92, 1.0),
		"alpha_strength": 0.56,
		"emission_boost": 1.05,
		"scroll_speed": Vector2(1.9, 0.95),
		"noise_scale": Vector2(2.4, 4.2),
		"threshold": 0.34,
		"feather": 0.48,
		"edge_fade_u": Vector2(0.02, 0.02),
		"edge_fade_v": Vector2(0.18, 0.28),
		"flutter_amp": 0.075,
		"flutter_freq": 6.0,
		"time_offset": 1.2,
	}, 0.56)
	_outer_funnel = MeshInstance3D.new()
	_outer_funnel.name = "OuterVortexFunnel"
	_outer_funnel.mesh = WIND_VFX.build_vortex_funnel_mesh(4.45, 0.42, 2.28, 1.50, 36, 18, 1.15, 0.09)
	_outer_funnel.material_override = outer_mat
	_outer_funnel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_outer_funnel.position = Vector3(0.0, 0.03, 0.0)
	_vortex_pivot.add_child(_outer_funnel)

	# 2c. Cổ gió cuộn sát mặt đất
	var collar_mat := _add_flow_mat({
		"color_core": Color(0.96, 0.995, 1.0, 1.0),
		"color_edge": Color(0.64, 0.92, 0.97, 1.0),
		"alpha_strength": 0.72,
		"emission_boost": 1.15,
		"scroll_speed": Vector2(3.1, 0.8),
		"noise_scale": Vector2(3.5, 4.0),
		"threshold": 0.26,
		"feather": 0.46,
		"edge_fade_u": Vector2(0.02, 0.02),
		"edge_fade_v": Vector2(0.16, 0.34),
		"flutter_amp": 0.05,
	}, 0.72)
	_base_collar = MeshInstance3D.new()
	_base_collar.name = "BaseUpdraftCollar"
	_base_collar.mesh = WIND_VFX.build_vortex_funnel_mesh(0.82, 0.36, 1.52, 0.75, 32, 8, 1.8, 0.06)
	_base_collar.material_override = collar_mat
	_base_collar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_base_collar.position = Vector3(0.0, 0.02, 0.0)
	_vortex_pivot.add_child(_base_collar)

	# 3. 6 dải lụa khí xoắn ốc quấn quanh phễu và bốc ngược lên cao
	_ribbon_group = Node3D.new()
	_ribbon_group.name = "HelicalWindRibbons"
	_vortex_pivot.add_child(_ribbon_group)

	var ribbon_count := 6
	for i in range(ribbon_count):
		var phase := TAU * float(i) / float(ribbon_count)
		var r_mat := _add_flow_mat({
			"color_core": Color(0.98, 1.0, 1.0, 1.0),
			"color_edge": Color(0.52, 0.94, 0.98, 1.0) if i % 2 == 0 else Color(0.65, 0.98, 0.90, 1.0),
			"alpha_strength": 0.95,
			"emission_boost": 1.50,
			"scroll_speed": Vector2(-3.2 - float(i % 2) * 0.6, 0.22),
			"noise_scale": Vector2(2.2, 5.2),
			"threshold": 0.22,
			"feather": 0.42,
			"edge_fade_u": Vector2(0.14, 0.18),
			"edge_fade_v": Vector2(0.32, 0.32),
			"flutter_amp": 0.035,
			"time_offset": float(i) * 0.58,
		}, 0.95)

		var ribbon := MeshInstance3D.new()
		ribbon.name = "VortexRibbon_%d" % i
		ribbon.mesh = _ribbon_mesh(i, phase)
		ribbon.material_override = r_mat
		ribbon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_ribbon_group.add_child(ribbon)

	# 4. 18 hạt khí / mẩu lá phát sáng xoáy bốc từ mặt đất lên đỉnh phễu
	var fleck_mesh := WIND_VFX.build_diamond_fleck_mesh(0.045, 0.16)
	for i in range(18):
		var f_mat := StandardMaterial3D.new()
		f_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		f_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		f_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		f_mat.albedo_color = Color(0.86, 0.99, 1.0, 0.82) if i % 3 != 0 else Color(0.75, 0.98, 0.88, 0.82)
		f_mat.emission_enabled = true
		f_mat.emission = f_mat.albedo_color
		f_mat.emission_energy_multiplier = 1.65
		var mi := MeshInstance3D.new()
		mi.mesh = fleck_mesh
		mi.material_override = f_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_vortex_pivot.add_child(mi)
		_debris_items.append({
			"node": mi,
			"mat": f_mat,
			"t": float(i) / 18.0,
			"rise_speed": 0.42 + float(i % 4) * 0.10,
			"angle": float(i) * 1.9,
			"r_offset": 0.10 + float(i % 3) * 0.24,
		})


## Dải gió xoắn thứ `i` của lốc (dựng 1 lần, dùng chung)
func _ribbon_mesh(i: int, phase: float) -> ArrayMesh:
	var key := "tornado_ribbon|%d" % i
	var kept := WIND_VFX.cached(key)
	if kept != null:
		return kept
	var pts := PackedVector3Array()
	var widths := PackedFloat32Array()
	var sides := PackedVector3Array()
	var steps := 30
	var r_bias := 0.14 + float(i % 3) * 0.20
	var turns := 1.45 + float(i % 2) * 0.35
	var top_h := 3.9 + float(i % 3) * 0.28
	for s in range(steps):
		var k := float(s) / float(steps - 1)
		var y := lerpf(0.08, top_h, k)
		var r := lerpf(0.32, 1.88, pow(k, 1.42)) + r_bias
		var ang := phase + k * TAU * turns
		var radial := Vector3(cos(ang), 0.0, sin(ang))
		pts.append(Vector3(radial.x * r, y, radial.z * r))
		sides.append(Vector3.UP * 0.88 + radial * 0.47)
		widths.append(lerpf(0.12, 0.26, sin(k * PI)))
	return WIND_VFX.keep(key, WIND_VFX.build_ribbon_mesh(pts, widths, sides, true))


func _add_flow_mat(params: Dictionary, base_alpha_val: float) -> ShaderMaterial:
	var mat := WIND_VFX.create_wind_flow_material(params)
	_shader_mats.append({
		"mat": mat,
		"base": base_alpha_val,
	})
	return mat


## Tiếng lốc (1,15 s) ngắn hơn lốc (`duration` 3 s) → phát lại nhỏ dần ở các mốc này khi lốc còn cuốn
const WHOOSH_REPEAT := [1.1, 2.2]
var _whoosh_i := 0


func _physics_process(delta: float) -> void:
	elapsed += delta
	_tick_timer += delta
	if _whoosh_i < WHOOSH_REPEAT.size() and elapsed >= float(WHOOSH_REPEAT[_whoosh_i]) and elapsed < duration - 0.3:
		Sfx.play_3d(&"fan_tornado", global_position, -4.0 - 2.0 * float(_whoosh_i), 0.06, 0.95)
		_whoosh_i += 1

	var fwd := cast_forward
	fwd.y = 0.0
	if fwd.length_squared() < 0.0001:
		fwd = Vector3.BACK
	else:
		fwd = fwd.normalized()

	# Giai đoạn 1: Bắn nhanh từ người chơi ra vị trí mục tiêu, vừa bay vừa to dần
	var launch_tilt := 0.0
	if elapsed < launch_duration:
		var u := clampf(elapsed / maxf(launch_duration, 0.01), 0.0, 1.0)
		var ease_u := 1.0 - pow(1.0 - u, 2.5)
		global_position = start_position.lerp(target_position, ease_u)
		current_scale_factor = lerpf(initial_scale, 1.0, ease_u)
		scale = Vector3.ONE * current_scale_factor
		launch_tilt = lerpf(0.28, 0.0, ease_u)
	else:
		# Giai đoạn 2: Tới vị trí mục tiêu → đạt kích thước tối đa và di chuyển ra xa chầm chậm
		if not reached_target_position:
			reached_target_position = true
			global_position = target_position
			current_scale_factor = 1.0
			scale = Vector3.ONE
		var drift_step := slow_drift_speed * delta
		global_position += fwd * drift_step
		distance_drifted_after_target += drift_step

	_animate_vortex(delta, fwd, launch_tilt)

	var deal_tick := false
	if _tick_timer >= tick_interval:
		_tick_timer -= tick_interval
		deal_tick = true

	_pull_enemies(delta, deal_tick)

	if elapsed >= duration:
		set_physics_process(false)
		var tw := create_tween()
		tw.tween_property(self, "scale", Vector3(0.05, 1.3, 0.05), 0.18)
		tw.tween_callback(queue_free)


func _animate_vortex(delta: float, fwd: Vector3, launch_tilt: float) -> void:
	if _inner_funnel != null:
		_inner_funnel.rotation.y += 11.5 * delta
	if _outer_funnel != null:
		_outer_funnel.rotation.y += 6.2 * delta
		_outer_funnel.position.x = sin(elapsed * 4.5) * 0.08
		_outer_funnel.position.z = cos(elapsed * 4.5) * 0.08
	if _base_collar != null:
		_base_collar.rotation.y += 14.0 * delta
	if _ribbon_group != null:
		_ribbon_group.rotation.y += 8.6 * delta
	if _vortex_pivot != null:
		# Nghiêng nhẹ theo hướng bắn lúc mới xuất hiện rồi lắc lư tự nhiên quanh trục đứng
		var sway_x := sin(elapsed * 3.8) * 0.045
		var sway_z := cos(elapsed * 3.1) * 0.045
		_vortex_pivot.rotation = Vector3(
			fwd.z * launch_tilt + sway_x,
			0.0,
			-fwd.x * launch_tilt + sway_z
		)

	# Hạt gió xoáy bốc lên theo hình phễu (càng gần đáy quay càng nhanh)
	for item in _debris_items:
		var t := fmod(float(item.t) + delta * float(item.rise_speed), 1.0)
		item.t = t
		var r := lerpf(0.32, 2.05, pow(t, 1.4)) + float(item.r_offset)
		var ang_spd := lerpf(16.0, 5.5, t)
		var ang := float(item.angle) + delta * ang_spd
		item.angle = ang
		var mi: MeshInstance3D = item.node
		var fm: StandardMaterial3D = item.mat
		if mi != null:
			mi.position = Vector3(cos(ang) * r, 0.12 + t * 4.1, sin(ang) * r)
			mi.rotation = Vector3(0.35, -ang, 0.4)
		if fm != null:
			fm.albedo_color.a = 0.85 * sin(t * PI)

	# Mờ nhẹ trong 0.25s cuối trước khi thu nhỏ biến mất
	var life_fade := clampf((duration - elapsed) / 0.25, 0.0, 1.0)
	for entry in _shader_mats:
		var m: ShaderMaterial = entry.mat
		if m != null:
			m.set_shader_parameter("alpha_strength", float(entry.base) * life_fade)
	if _ring_mat != null:
		_ring_mat.set_shader_parameter("alpha_strength", 0.68 * life_fade)


func _pull_enemies(_delta: float, deal_tick: bool) -> void:
	if caster == null or not is_instance_valid(caster):
		return

	var player_pos := cast_origin
	var fwd := cast_forward
	fwd.y = 0.0
	if fwd.length_squared() < 0.0001:
		fwd = Vector3.BACK
	else:
		fwd = fwd.normalized()

	# Gom tất cả quái trong phạm vi tròn `pull_radius` quanh tâm lốc xoáy
	# và cả các quái đứng trên hành lang lốc xoáy bắn qua
	var enemies := caster.find_enemies_in_sphere(global_position, pull_radius)
	var mid_pos := player_pos.lerp(global_position, 0.5)
	var corridor_radius := player_pos.distance_to(global_position) * 0.65 + 2.5
	for e in caster.find_enemies_in_sphere(mid_pos, corridor_radius):
		if not enemies.has(e):
			var rel_p := e.global_position - player_pos
			rel_p.y = 0.0
			var to_t := global_position - e.global_position
			to_t.y = 0.0
			if rel_p.dot(fwd) >= -0.5 and to_t.dot(fwd) >= -0.5:
				enemies.append(e)

	for enemy in enemies:
		if enemy == null or not is_instance_valid(enemy):
			continue
		var enemy_pos := enemy.global_position
		# Khi lốc xoáy đang bắn từ người chơi ra target_position, mục tiêu cuốn về phía target_position / tâm lốc
		var pull_anchor := target_position.lerp(global_position, 0.5) if not reached_target_position else global_position
		var to_tornado := pull_anchor - enemy_pos
		to_tornado.y = 0.0
		var dist_to_tornado := to_tornado.length()

		var from_player := enemy_pos - player_pos
		from_player.y = 0.0
		var is_between_player_and_tornado := from_player.dot(fwd) >= -0.25 and to_tornado.dot(fwd) > 0.15

		var vel := Vector3.ZERO
		if dist_to_tornado > 0.32:
			var dir_to_tornado := to_tornado / dist_to_tornado
			var speed := pull_speed
			if not reached_target_position or is_between_player_and_tornado:
				# Đang bắn ra hoặc quái đứng giữa player và lốc xoáy: cuốn mạnh về phía trước theo lốc xoáy
				var away_from_player := from_player.normalized() if from_player.length_squared() > 0.001 else fwd
				var combined_dir := (dir_to_tornado * 1.45 + away_from_player * 0.55).normalized()
				speed = maxf(pull_speed, push_from_player_speed)
				vel = combined_dir * speed
			else:
				# Xoáy vào tâm vùng tròn (cộng thêm vận tốc trôi chậm của lốc xoáy)
				var tangent := Vector3(-dir_to_tornado.z, 0.0, dir_to_tornado.x)
				var radial_weight := clampf(dist_to_tornado / maxf(pull_radius, 0.5), 0.55, 1.0)
				var swirl_dir := (dir_to_tornado * radial_weight + tangent * 0.24).normalized()
				vel = swirl_dir * speed + fwd * slow_drift_speed
		else:
			# Giữ quái ở tâm lốc xoáy và trôi chậm cùng lốc xoáy
			vel = to_tornado * 5.0 + fwd * slow_drift_speed

		pulled_enemies_count += 1
		caster.apply_enemy_displacement(enemy, vel, 0.22, &"fan_pull")

		if deal_tick and tick_damage > 0.0:
			var hurt := enemy.get_node_or_null("HurtArea3D") as HurtArea3D
			if caster != null and is_instance_valid(caster) and caster.has_method("begin_hit_source"):
				caster.call("begin_hit_source", "skill_e", &"Fan")
			if hurt != null:
				hurt.take_damage(Vector3.ZERO, tick_damage)
			elif enemy.has_method("take_damage"):
				enemy.call("take_damage", tick_damage)
			if caster != null and is_instance_valid(caster) and caster.has_method("begin_hit_source"):
				caster.call("end_hit_source")
