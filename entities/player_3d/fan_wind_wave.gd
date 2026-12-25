class_name FanWindWave
extends Node3D

## Làn gió tự nhiên (`FanWindWave`) thổi ra phía trước khi dùng Quạt:
## - Dùng cho 2 trường hợp:
##   1. `Knockup_fan` (nhấn giữ chuột trái >= 1s rồi thả ra): Làn gió lớn, mạnh, cuốn mọi quái
##      trên đường đi của nó ra xa, càng bay ra xa càng lan rộng ra và tan dần.
##   2. `Attack_fan3` (đòn đánh thường thứ 3 của Quạt): Làn gió nhẹ hơn, gọn gàng, lan rộng nhẹ và tan dần.
## - Hình ảnh dùng mặt cong lưỡi liềm (ArrayMesh) + dải lụa gió uốn lượn + shader sợi gió hòa tan mềm
##   và vệt khí quét sát mặt đất thay cho khối hộp thô.

const WIND_VFX := preload("res://entities/player_3d/wind_vfx_helpers.gd")

@export var max_distance: float = 10.5
@export var travel_speed: float = 19.5
@export var carry_speed: float = 21.0
@export var base_half_width: float = 1.9
@export var start_width_scale: float = 1.0
@export var end_width_scale: float = 1.85
@export var base_alpha: float = 0.52
@export var damage: float = 10.0
@export var is_heavy_gust: bool = true

var caster: Foxy3D = null
var hit_kind := ""   # loại đòn lúc tung (Endless)
var cast_forward: Vector3 = Vector3.BACK
var traveled_distance: float = 0.0
var elapsed: float = 0.0
var current_width_scale: float = 1.0
var current_alpha: float = 0.52
var swept_enemies_count: int = 0
var passive_swing_id: int = 0
var passive_gain_amount: int = 0

var _visual_root: Node3D = null
var _shader_mats: Array[ShaderMaterial] = []
var _mat_weights: Array[float] = []
var _stream_nodes: Array[Node3D] = []
var _flecks: Array[Dictionary] = []
var _fleck_mat: StandardMaterial3D = null
var _damaged_enemies: Dictionary = {}


func _ready() -> void:
	add_to_group("fan_wind_wave")
	current_width_scale = start_width_scale
	current_alpha = base_alpha
	_build_visuals()
	_update_visual_transform(0.0)


## Dựng sẵn mesh lúc vào màn (Foxy3D gọi) – khỏi khựng ở lần tung đầu tiên
static func prewarm() -> void:
	for heavy: bool in [false, true]:
		var w: Node3D = new()
		w.is_heavy_gust = heavy
		w._build_visuals()
		w.free()


func _build_visuals() -> void:
	_visual_root = Node3D.new()
	_visual_root.name = "WindVisualRoot"
	add_child(_visual_root)

	# 1. Các lớp lưỡi gió cong 3D (mặt trước rẽ không khí, vát hai cánh mượt về sau)
	var arc_count := 3 if is_heavy_gust else 2
	for i in range(arc_count):
		var ratio := float(i) / float(maxi(1, arc_count - 1))
		var mat := _register_wind_mat({
			"color_core": Color(0.97, 0.995, 1.0, 1.0),
			"color_edge": Color(0.62, 0.94, 0.96, 1.0) if i == 0 else Color(0.76, 0.97, 0.99, 1.0),
			"alpha_strength": lerpf(1.25, 0.85, ratio) * clampf(base_alpha * 1.65, 0.35, 1.35),
			"emission_boost": lerpf(1.35, 0.95, ratio),
			"scroll_speed": Vector2(lerpf(3.1, 2.2, ratio), 0.32),
			"noise_scale": Vector2(2.2, 6.5),
			"threshold": lerpf(0.20, 0.28, ratio),
			"feather": 0.48,
			"edge_fade_u": Vector2(0.14, 0.34),
			"edge_fade_v": Vector2(0.24, 0.24),
			"flutter_amp": 0.055 if is_heavy_gust else 0.035,
			"flutter_freq": 6.5 + float(i) * 1.4,
			"time_offset": float(i) * 0.73,
		}, lerpf(1.0, 0.68, ratio))

		var crescent := MeshInstance3D.new()
		crescent.name = "WindArc_%d" % i
		crescent.mesh = WIND_VFX.build_crescent_gust_mesh(
			lerpf(68.0, 56.0, ratio),
			lerpf(1.58, 1.18, ratio),
			lerpf(0.92, 0.65, ratio),
			lerpf(1.25, 0.92, ratio),
			lerpf(0.32, 0.48, ratio)
		)
		crescent.material_override = mat
		crescent.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		crescent.position = Vector3(0.0, 0.46 + float(i) * 0.30, 0.14 - float(i) * 0.22)
		crescent.rotation.x = deg_to_rad(lerpf(8.0, -6.0, ratio))
		_visual_root.add_child(crescent)

	# 2. Các dải lụa gió uốn lượn bay theo dòng khí (ribbon spline 3D mượt)
	var stream_count := 6 if is_heavy_gust else 4
	for i in range(stream_count):
		var u := (float(i) / float(maxi(1, stream_count - 1))) * 2.0 - 1.0 # -1 .. +1
		var s_mat := _register_wind_mat({
			"color_core": Color(0.95, 0.995, 1.0, 1.0),
			"color_edge": Color(0.55, 0.93, 0.96, 1.0),
			"alpha_strength": 1.15 * clampf(base_alpha * 1.5, 0.35, 1.25),
			"emission_boost": 1.30,
			"scroll_speed": Vector2(3.4 + float(i % 2) * 0.7, 0.25),
			"noise_scale": Vector2(1.8, 4.5),
			"threshold": 0.22,
			"feather": 0.44,
			"edge_fade_u": Vector2(0.16, 0.28),
			"edge_fade_v": Vector2(0.36, 0.36),
			"flutter_amp": 0.045,
			"time_offset": float(i) * 0.47,
		}, 0.75)

		var stream := MeshInstance3D.new()
		stream.name = "WindStream_%d" % i
		stream.mesh = _stream_mesh(i, u)
		stream.material_override = s_mat
		stream.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_visual_root.add_child(stream)
		_stream_nodes.append(stream)

	# 3. Luồng gió trượt sát mặt đất (vòng bán nguyệt mờ rẽ cỏ/bụi dưới chân)
	var ground_mat := _register_wind_mat({
		"color_core": Color(0.92, 0.98, 1.0, 1.0),
		"color_edge": Color(0.62, 0.90, 0.94, 1.0),
		"alpha_strength": 0.78 * clampf(base_alpha * 1.5, 0.3, 1.1),
		"emission_boost": 0.85,
		"scroll_speed": Vector2(3.0, 0.4),
		"noise_scale": Vector2(2.4, 7.0),
		"threshold": 0.28,
		"feather": 0.48,
		"edge_fade_u": Vector2(0.16, 0.38),
		"edge_fade_v": Vector2(0.28, 0.28),
		"flutter_amp": 0.0,
	}, 0.55)
	var ground_gust := MeshInstance3D.new()
	ground_gust.name = "GroundGust"
	ground_gust.mesh = WIND_VFX.build_crescent_gust_mesh(76.0, 1.78, 1.0, 1.45, 0.06, 26, 4)
	ground_gust.material_override = ground_mat
	ground_gust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ground_gust.position = Vector3(0.0, 0.05, 0.10)
	_visual_root.add_child(ground_gust)

	# 4. Các hạt gió mảnh nhẹ bay xoắn theo đuôi gió
	var fleck_mesh := WIND_VFX.build_diamond_fleck_mesh(0.045, 0.24)
	var fleck_count := 8 if is_heavy_gust else 4
	var f_mat := StandardMaterial3D.new()
	f_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	f_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	f_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	f_mat.albedo_color = Color(0.88, 0.99, 1.0, 0.75)
	f_mat.emission_enabled = true
	f_mat.emission = Color(0.72, 0.96, 1.0)
	f_mat.emission_energy_multiplier = 1.45
	_fleck_mat = f_mat
	for i in range(fleck_count):
		var mi := MeshInstance3D.new()
		mi.mesh = fleck_mesh
		mi.material_override = f_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_visual_root.add_child(mi)
		var base_pos := Vector3(
			lerpf(-1.35, 1.35, float(i) / float(maxi(1, fleck_count - 1))),
			0.28 + float(i % 3) * 0.34,
			-0.25 - float(i % 4) * 0.38
		)
		mi.position = base_pos
		_flecks.append({
			"node": mi,
			"base": base_pos,
			"phase": float(i) * 1.37,
			"speed": 9.0 + float(i % 3) * 3.0,
		})


## Dải lụa gió thứ `i` (giống nhau mọi lần tung → dựng 1 lần)
func _stream_mesh(i: int, u: float) -> ArrayMesh:
	var key := "fan_stream|%s|%d" % [is_heavy_gust, i]
	var kept := WIND_VFX.cached(key)
	if kept != null:
		return kept
	var pts := PackedVector3Array()
	var widths := PackedFloat32Array()
	var segs := 14
	var base_x := u * (1.28 if is_heavy_gust else 0.98)
	var base_y := 0.38 + float(i % 3) * 0.26
	var phase := float(i) * 1.15
	for s in range(segs):
		var k := float(s) / float(segs - 1) # 0 mép trước -> 1 đuôi sau
		var pz := lerpf(0.18 - absf(u) * 0.38, -2.05 - absf(u) * 0.45, k)
		var px := base_x * (1.0 + k * 0.28) + sin(k * TAU * 0.9 + phase) * 0.22
		var py := base_y + cos(k * PI * 1.35 + phase) * 0.14 + k * 0.12
		pts.append(Vector3(px, py, pz))
		widths.append(lerpf(0.11, 0.20, sin(k * PI)) * (1.15 if is_heavy_gust else 0.9))
	return WIND_VFX.keep(key, WIND_VFX.build_ribbon_mesh(pts, widths, PackedVector3Array(), true))


func _register_wind_mat(params: Dictionary, weight: float) -> ShaderMaterial:
	var mat := WIND_VFX.create_wind_flow_material(params)
	_shader_mats.append(mat)
	_mat_weights.append(weight)
	return mat


func _physics_process(delta: float) -> void:
	elapsed += delta
	var fwd := cast_forward
	fwd.y = 0.0
	if fwd.length_squared() < 0.0001:
		fwd = Vector3.BACK
	else:
		fwd = fwd.normalized()

	var step := travel_speed * delta
	global_position += fwd * step
	traveled_distance += step

	var progress := clampf(traveled_distance / maxf(max_distance, 0.1), 0.0, 1.0)
	_update_visual_transform(progress)
	_sweep_enemies_along_path(fwd, progress)

	if progress >= 1.0:
		queue_free()


func _update_visual_transform(progress: float) -> void:
	# Càng bay ra xa thì làn gió càng lan rộng ra (scale ngang tăng từ start_width_scale -> end_width_scale)
	current_width_scale = lerpf(start_width_scale, end_width_scale, progress)
	var height_scale := lerpf(start_width_scale * 0.92, end_width_scale * 0.80, progress)
	var depth_scale := lerpf(0.88, 1.34, progress)

	if _visual_root != null:
		_visual_root.scale = Vector3(current_width_scale, height_scale, depth_scale)

	# Dao động các dải lụa gió lượn sóng nhẹ theo chiều bay
	for i in range(_stream_nodes.size()):
		var st := _stream_nodes[i]
		if st != null:
			st.position.y = sin(elapsed * 14.0 + float(i) * 1.4) * 0.055
			st.rotation.z = cos(elapsed * 10.0 + float(i) * 0.9) * 0.06

	# Hạt gió bay xoắn nhẹ quanh vòm gió
	for f in _flecks:
		var mi: MeshInstance3D = f.node
		var base_p: Vector3 = f.base
		var ph: float = float(f.phase)
		var sp: float = float(f.speed)
		if mi != null:
			mi.position = base_p + Vector3(
				sin(elapsed * sp + ph) * 0.14,
				cos(elapsed * (sp * 0.8) + ph) * 0.12 + progress * 0.25,
				-progress * 0.45
			)
			mi.rotation.z = elapsed * 5.0 + ph

	# Mờ dần mượt mà về cuối quãng đường
	var fade_in := clampf(progress / 0.10, 0.25, 1.0)
	var fade_out := 1.0
	if progress > 0.35:
		fade_out = clampf(1.0 - (progress - 0.35) / 0.65, 0.0, 1.0)
	var alpha_env := fade_in * fade_out
	current_alpha = base_alpha * fade_out

	for i in range(_shader_mats.size()):
		var mat := _shader_mats[i]
		if mat != null:
			var base_a := clampf(base_alpha * 1.65, 0.35, 1.35)
			mat.set_shader_parameter("alpha_strength", alpha_env * base_a * _mat_weights[i])

	if _fleck_mat != null:
		_fleck_mat.albedo_color.a = 0.78 * alpha_env


func _sweep_enemies_along_path(fwd: Vector3, progress: float) -> void:
	if caster == null or not is_instance_valid(caster):
		return

	# Bán kính quét ngang mở rộng theo độ lan rộng của làn gió
	var width_ratio := current_width_scale / maxf(start_width_scale, 0.1)
	var active_radius := base_half_width * width_ratio
	var enemies := caster.find_enemies_in_sphere(global_position + Vector3.UP * 0.8, active_radius)
	caster.ambush_probe(&"fan", global_position, active_radius)

	for enemy in enemies:
		if enemy == null or not is_instance_valid(enemy):
			continue
		var eid := enemy.get_instance_id()

		# Cuốn mọi thứ trên đường đi của làn gió về phía trước
		var diff := enemy.global_position - global_position
		diff.y = 0.0
		var lateral := diff - fwd * diff.dot(fwd)
		# Hướng cuốn chính là hướng làn gió bay tới, cộng một chút mở rộng sang hai bên khi gió lan rộng
		var push_dir := (fwd * 0.88 + lateral.normalized() * 0.12).normalized() if lateral.length_squared() > 0.01 else fwd
		var cur_carry := carry_speed * lerpf(1.0, 0.65, progress)
		var vel := push_dir * cur_carry + Vector3(0.0, 1.4 if is_heavy_gust else 0.4, 0.0)
		var stun_t := 0.38 if is_heavy_gust else 0.18

		caster.apply_enemy_displacement(enemy, vel, stun_t, &"fan_push")
		swept_enemies_count += 1

		# Gây sát thương đúng 1 lần cho mỗi mục tiêu bị làn gió quét trúng
		if not _damaged_enemies.has(eid):
			_damaged_enemies[eid] = true
			var hurt := enemy.get_node_or_null("HurtArea3D") as HurtArea3D
			if hurt != null:
				caster.begin_hit_source(hit_kind, &"Fan")
				hurt.take_damage(push_dir, damage)
				caster.end_hit_source()
				caster.apply_enemy_displacement(enemy, vel, stun_t, &"fan_push")
			elif enemy.has_method("take_damage"):
				enemy.call("take_damage", damage)
				caster.apply_enemy_displacement(enemy, vel, stun_t, &"fan_push")
			if passive_swing_id > 0 and passive_gain_amount > 0 and caster.has_method("award_normal_attack_passive"):
				caster.award_normal_attack_passive(passive_swing_id, passive_gain_amount)
			if not enemy.is_in_group("enemy") and enemy.has_method("on_tail_hit"):
				enemy.call("on_tail_hit", caster.global_position, false)
