class_name HammerKiAura
extends Node3D

## Aura gồng Ki kiểu Songoku cho Búa (`Hold_hammer`):
## - Giữ gọn, sắc nét và uy nghiêm quanh người Foxy (không bùng nổ loè loẹt che khuất tầm nhìn).
## - Các tầng ngọn lửa Ki bốc thẳng lên trời:
##   1) Vỏ khí nội tầng ôm sát dáng người, vuốt ngọn dần trên đầu (`ki_aura.gdshader`).
##   2) Vòng 8 lưỡi lửa khí uốn cong dựng đứng quanh người bập bùng lên xuống lệch pha.
##   3) Vòng xoáy áp suất gió nhẹ dưới chân (`wind_ground_ring.gdshader`).
##   4) Các hạt tia Ki nhỏ bay thẳng lên dọc thân aura.
## - Mỗi mốc tụ lực (1 Xanh -> 2 Vàng -> 3 Đỏ) tăng thêm một bậc uy lực rõ rệt (cao hơn, sáng hơn, khí dày hơn nhẹ nhàng).

const KI_AURA_SHADER := preload("res://assets/shaders/ki_aura.gdshader")
const WIND_VFX := preload("res://entities/player_3d/wind_vfx_helpers.gd")

## Hai mesh tính từng đỉnh bằng code – dựng 1 lần, dùng chung (mỗi lần tụ lực / Thần Lôi dựng lại làm khựng trên điện thoại)
static var _envelope: ArrayMesh = null
static var _blade: ArrayMesh = null

var _time: float = 0.0
var _current_tier: int = 0
var _tier_pulse: float = 0.0
var _target_color: Color = Color(0.20, 0.95, 0.42)
var _display_color: Color = Color(0.20, 0.95, 0.42)

var _shell_mesh: MeshInstance3D = null
var _shell_mat: ShaderMaterial = null
var _wisps_pivot: Node3D = null
var _wisp_meshes: Array[MeshInstance3D] = []
var _wisp_mats: Array[ShaderMaterial] = []
var _ground_ring: MeshInstance3D = null
var _ground_ring_mat: ShaderMaterial = null
var _sparks: Array[Dictionary] = []
var _sparks_mat: StandardMaterial3D = null
var _light: OmniLight3D = null


func _ready() -> void:
	_build_aura()


func _build_aura() -> void:
	# 1. Vỏ ngọn lửa Ki chính ôm quanh dáng Foxy (từ chân mở rộng nhẹ ngang vai rồi vuốt ngọn trên đầu)
	_shell_mat = ShaderMaterial.new()
	_shell_mat.shader = KI_AURA_SHADER
	_shell_mat.set_shader_parameter("ki_outer_color", _display_color)
	_shell_mat.set_shader_parameter("ki_core_color", Color(0.95, 1.0, 0.96, 1.0))
	_shell_mat.set_shader_parameter("alpha_strength", 0.54)
	_shell_mat.set_shader_parameter("emission_boost", 1.35)
	_shell_mat.set_shader_parameter("rise_speed", 2.6)
	_shell_mat.set_shader_parameter("noise_scale_u", 4.5)
	_shell_mat.set_shader_parameter("noise_scale_v", 2.2)
	_shell_mat.set_shader_parameter("flame_sharpness", 1.9)
	_shell_mat.set_shader_parameter("fresnel_power", 1.85)
	_shell_mat.set_shader_parameter("tier_power", 1.0)
	_shell_mat.set_shader_parameter("phase_offset", 0.3)

	_shell_mesh = MeshInstance3D.new()
	_shell_mesh.name = "KiInnerFlameShell"
	if _envelope == null:
		_envelope = _build_ki_envelope_mesh(24, 16, 2.05)
		_blade = _build_flame_blade_mesh(14, 2.15, 0.44)
	_shell_mesh.mesh = _envelope
	_shell_mesh.material_override = _shell_mat
	_shell_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_shell_mesh)

	# 2. Vòng 8 lưỡi lửa Ki dựng đứng quanh người (lệch pha, bốc lên không đều như khí Goku)
	_wisps_pivot = Node3D.new()
	_wisps_pivot.name = "KiFlameWisps"
	add_child(_wisps_pivot)

	var wisp_mesh := _blade
	var wisp_count := 8
	for i in range(wisp_count):
		var ang := TAU * float(i) / float(wisp_count)
		var mat := ShaderMaterial.new()
		mat.shader = KI_AURA_SHADER
		mat.set_shader_parameter("ki_outer_color", _display_color)
		mat.set_shader_parameter("ki_core_color", Color(0.96, 1.0, 0.96, 1.0))
		mat.set_shader_parameter("alpha_strength", 0.58)
		mat.set_shader_parameter("emission_boost", 1.45)
		mat.set_shader_parameter("rise_speed", 2.9 + float(i % 3) * 0.45)
		mat.set_shader_parameter("noise_scale_u", 1.6)
		mat.set_shader_parameter("noise_scale_v", 2.4)
		mat.set_shader_parameter("flame_sharpness", 1.65)
		mat.set_shader_parameter("fresnel_power", 0.65)
		mat.set_shader_parameter("tier_power", 1.0)
		mat.set_shader_parameter("phase_offset", float(i) * 1.37)

		var mi := MeshInstance3D.new()
		mi.name = "KiWisp_%d" % i
		mi.mesh = wisp_mesh
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var rad := 0.56 + float(i % 2) * 0.14
		mi.position = Vector3(cos(ang) * rad, 0.02, sin(ang) * rad)
		mi.rotation.y = atan2(cos(ang), sin(ang)) + (0.28 if i % 2 == 0 else -0.28)
		var h_var := 0.86 + float(i % 3) * 0.12
		mi.scale = Vector3(1.0, h_var, 1.0)
		_wisps_pivot.add_child(mi)
		_wisp_meshes.append(mi)
		_wisp_mats.append(mat)

	# 3. Vòng aura lan tỏa lặp lại liên tục dưới chân nhân vật
	var ring_plane := PlaneMesh.new()
	ring_plane.size = Vector2(3.6, 3.6)
	_ground_ring = MeshInstance3D.new()
	_ground_ring.name = "AuraRing"
	_ground_ring.mesh = ring_plane
	_ground_ring.position = Vector3(0.0, 0.03, 0.0)
	_ground_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ground_ring_mat = WIND_VFX.create_ground_ring_material({
		"color_core": Color(0.96, 1.0, 0.96, 1.0),
		"color_edge": _display_color,
		"alpha_strength": 0.62,
		"emission_boost": 1.45,
		"rot_speed": 2.2,
		"ring_radius": 0.82,
		"ring_width": 0.06,
		"swirl_arms": 6.0,
		"swirl_twist": 4.2,
		"inward_scroll": -2.4,
		"inner_mist": 0.28,
		"pulse_repeat": 2.9,
		"pulse_speed": 1.85,
	})
	_ground_ring.material_override = _ground_ring_mat
	add_child(_ground_ring)

	# 4. Tia hạt Ki nhỏ bay thẳng lên (tạo cảm giác khí bốc lên liên tục, không bung nổ)
	_sparks_mat = StandardMaterial3D.new()
	_sparks_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_sparks_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_sparks_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_sparks_mat.albedo_color = Color(0.95, 1.0, 0.95, 0.85)
	_sparks_mat.emission_enabled = true
	_sparks_mat.emission = _display_color
	_sparks_mat.emission_energy_multiplier = 2.0

	var spark_mesh := BoxMesh.new()
	spark_mesh.size = Vector3(0.016, 0.24, 0.016)
	for i in range(12):
		var ang := TAU * float(i) / 12.0 + 0.21
		var rad := 0.42 + fmod(float(i) * 0.37, 0.48)
		var mi := MeshInstance3D.new()
		mi.name = "KiSpark_%d" % i
		mi.mesh = spark_mesh
		mi.material_override = _sparks_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		_sparks.append({
			"node": mi,
			"angle": ang,
			"radius": rad,
			"phase": fmod(float(i) * 0.29, 1.0),
			"speed": 0.72 + fmod(float(i) * 0.17, 0.42),
		})

	# 5. Đèn OmniLight3D chiếu ấm quanh người
	_light = OmniLight3D.new()
	_light.name = "AuraLight"
	_light.omni_range = 4.2
	_light.position = Vector3(0.0, 1.0, 0.0)
	add_child(_light)


func update_aura(delta: float, tier: int, color: Color) -> void:
	_time += delta
	var t := clampi(tier, 1, 3)
	if t != _current_tier:
		_current_tier = t
		_tier_pulse = 1.0 # Nhịp dâng khí nhẹ mỗi khi lên mốc mới (không bùng nổ)
	_tier_pulse = maxf(0.0, _tier_pulse - delta * 4.5)
	_target_color = color
	_display_color = _display_color.lerp(_target_color, clampf(delta * 18.0, 0.0, 1.0))

	# Cấp độ uy lực tăng dần theo mốc 1 -> 2 -> 3
	var tier_factor := 1.0 if t == 1 else (1.13 if t == 2 else 1.26)
	var rise_spd := 2.5 if t == 1 else (3.15 if t == 2 else 3.85)
	var emit_boost := 1.25 if t == 1 else (1.58 if t == 2 else 1.95)
	var alpha_base := 0.50 if t == 1 else (0.62 if t == 2 else 0.74)

	var breathe := 1.0 + sin(_time * (8.5 + float(t) * 1.8)) * 0.035 + _tier_pulse * 0.10
	var hot_core := _display_color.lerp(Color.WHITE, 0.36 if t == 1 else (0.40 if t == 2 else 0.32))

	if _shell_mesh != null:
		_shell_mesh.scale = Vector3(
			tier_factor * breathe,
			(1.0 + float(t - 1) * 0.11) * (1.0 + _tier_pulse * 0.08),
			tier_factor * breathe
		)
	if _shell_mat != null:
		_shell_mat.set_shader_parameter("ki_outer_color", _display_color)
		_shell_mat.set_shader_parameter("ki_core_color", hot_core)
		_shell_mat.set_shader_parameter("alpha_strength", alpha_base)
		_shell_mat.set_shader_parameter("emission_boost", emit_boost)
		_shell_mat.set_shader_parameter("rise_speed", rise_spd)
		_shell_mat.set_shader_parameter("tier_power", 0.9 + float(t - 1) * 0.24)

	if _wisps_pivot != null:
		_wisps_pivot.rotation.y += delta * (0.45 + float(t) * 0.18)
		_wisps_pivot.scale = Vector3(tier_factor * breathe, 1.0 + float(t - 1) * 0.14, tier_factor * breathe)

	for i in range(_wisp_mats.size()):
		var mat := _wisp_mats[i]
		if mat != null:
			mat.set_shader_parameter("ki_outer_color", _display_color)
			mat.set_shader_parameter("ki_core_color", hot_core)
			mat.set_shader_parameter("alpha_strength", alpha_base * 0.95)
			mat.set_shader_parameter("emission_boost", emit_boost * 1.05)
			mat.set_shader_parameter("rise_speed", rise_spd + float(i % 3) * 0.42)
			mat.set_shader_parameter("tier_power", 0.9 + float(t - 1) * 0.26)

	if _ground_ring != null:
		var r_sc := (0.92 + float(t - 1) * 0.12) * (1.0 + _tier_pulse * 0.09)
		_ground_ring.scale = Vector3(r_sc, 1.0, r_sc)
	if _ground_ring_mat != null:
		_ground_ring_mat.set_shader_parameter("color_core", hot_core)
		_ground_ring_mat.set_shader_parameter("color_edge", _display_color)
		_ground_ring_mat.set_shader_parameter("alpha_strength", 0.52 + float(t - 1) * 0.12)
		_ground_ring_mat.set_shader_parameter("emission_boost", 1.25 + float(t - 1) * 0.32)
		_ground_ring_mat.set_shader_parameter("rot_speed", 2.0 + float(t) * 0.65)
		_ground_ring_mat.set_shader_parameter("pulse_speed", 1.55 + float(t - 1) * 0.35)

	# Tia Ki bay lên: Mốc 1 hiện 5 tia, Mốc 2 hiện 9 tia, Mốc 3 hiện đủ 12 tia
	var active_sparks := 5 if t == 1 else (9 if t == 2 else _sparks.size())
	if _sparks_mat != null:
		_sparks_mat.albedo_color = Color(hot_core.r, hot_core.g, hot_core.b, 0.78)
		_sparks_mat.emission = _display_color
		_sparks_mat.emission_energy_multiplier = 1.65 + float(t - 1) * 0.45
	var max_h := 2.0 + float(t - 1) * 0.28
	for i in range(_sparks.size()):
		var sp: Dictionary = _sparks[i]
		var mi := sp["node"] as MeshInstance3D
		if mi == null:
			continue
		mi.visible = i < active_sparks
		if not mi.visible:
			continue
		var prog := fmod(float(sp["phase"]) + _time * (float(sp["speed"]) + float(t - 1) * 0.25), 1.0)
		var ang := float(sp["angle"]) + _time * 0.65
		var rad := float(sp["radius"]) * tier_factor * (1.0 - prog * 0.22)
		mi.position = Vector3(cos(ang) * rad, 0.15 + prog * max_h, sin(ang) * rad)
		var fade := sin(prog * PI)
		mi.scale = Vector3(0.85, fade * (0.85 + float(t - 1) * 0.2), 0.85)

	if _light != null:
		_light.light_color = _display_color
		_light.light_energy = (1.1 + float(t - 1) * 0.45) * (1.0 + _tier_pulse * 0.3)
		_light.omni_range = 3.8 + float(t - 1) * 0.65


func _build_ki_envelope_mesh(radial_seg: int, height_seg: int, height: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	for iy in range(height_seg):
		var v0 := float(iy) / float(height_seg)
		var v1 := float(iy + 1) / float(height_seg)
		var r0 := _envelope_radius(v0)
		var r1 := _envelope_radius(v1)
		var y0 := v0 * height
		var y1 := v1 * height

		for ix in range(radial_seg):
			var u0 := float(ix) / float(radial_seg)
			var u1 := float(ix + 1) / float(radial_seg)
			var a0 := u0 * TAU
			var a1 := u1 * TAU

			var p00 := Vector3(cos(a0) * r0, y0, sin(a0) * r0)
			var p10 := Vector3(cos(a1) * r0, y0, sin(a1) * r0)
			var p01 := Vector3(cos(a0) * r1, y1, sin(a0) * r1)
			var p11 := Vector3(cos(a1) * r1, y1, sin(a1) * r1)

			st.set_uv(Vector2(u0, v0))
			st.add_vertex(p00)
			st.set_uv(Vector2(u1, v0))
			st.add_vertex(p10)
			st.set_uv(Vector2(u1, v1))
			st.add_vertex(p11)

			st.set_uv(Vector2(u0, v0))
			st.add_vertex(p00)
			st.set_uv(Vector2(u1, v1))
			st.add_vertex(p11)
			st.set_uv(Vector2(u0, v1))
			st.add_vertex(p01)

	st.generate_normals()
	return st.commit()


func _envelope_radius(v: float) -> float:
	# Hình dáng ngọn lửa Ki: ôm gọn ở cổ chân, phình nhẹ ngang thân rồi vuốt thon nhọn phía trên đầu
	var bulge := sin(clampf(v, 0.0, 1.0) * PI)
	return 0.44 + 0.34 * bulge - v * 0.24


func _build_flame_blade_mesh(height_seg: int, height: float, half_width: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	for iy in range(height_seg):
		var v0 := float(iy) / float(height_seg)
		var v1 := float(iy + 1) / float(height_seg)
		var w0 := half_width * sin(clampf(v0, 0.05, 0.98) * PI * 0.92) * (1.0 - v0 * 0.35)
		var w1 := half_width * sin(clampf(v1, 0.05, 0.98) * PI * 0.92) * (1.0 - v1 * 0.35)
		# Hơi ngả nhẹ vào trong ở phần ngọn như dòng khí cuộn lên quanh nhân vật
		var lean0 := sin(v0 * PI) * 0.08
		var lean1 := sin(v1 * PI) * 0.08
		var y0 := v0 * height
		var y1 := v1 * height

		var p00 := Vector3(-w0, y0, lean0)
		var p10 := Vector3(w0, y0, lean0)
		var p01 := Vector3(-w1, y1, lean1)
		var p11 := Vector3(w1, y1, lean1)

		st.set_uv(Vector2(0.0, v0))
		st.add_vertex(p00)
		st.set_uv(Vector2(1.0, v0))
		st.add_vertex(p10)
		st.set_uv(Vector2(1.0, v1))
		st.add_vertex(p11)

		st.set_uv(Vector2(0.0, v0))
		st.add_vertex(p00)
		st.set_uv(Vector2(1.0, v1))
		st.add_vertex(p11)
		st.set_uv(Vector2(0.0, v1))
		st.add_vertex(p01)

	st.generate_normals()
	return st.commit()
