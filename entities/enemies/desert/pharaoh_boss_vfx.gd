class_name PharaohBossVFX
extends RefCounted

## Bộ dựng hiệu ứng shader 3D chuyên dụng cho Boss Pharaoh Khafra (GL Compatibility — 60 FPS).
## Giai đoạn 1: Vàng cát sa mạc + cổ ngữ Xanh Ngọc (Turquoise).
## Giai đoạn 2: Năng lượng Mặt Trời trắng-vàng rực + viền Cam Đỏ plasma.

const KAMEHA_SHADER: Shader = preload("res://assets/shaders/kameha_beam.gdshader")
const FIREBALL_SHADER: Shader = preload("res://assets/shaders/explosion_fireball.gdshader")
const DOME_SHADER: Shader = preload("res://assets/shaders/ultimate_aoe_dome.gdshader")
const KI_AURA_SHADER: Shader = preload("res://assets/shaders/ki_aura.gdshader")
const CRATER_SHADER: Shader = preload("res://assets/shaders/ground_crater.gdshader")
const SUPERNOVA_WARNING_SHADER: Shader = preload("res://assets/shaders/solar_supernova_warning.gdshader")
const SUPERNOVA_VOLUME_SHADER: Shader = preload("res://assets/shaders/solar_supernova_volume.gdshader")
const WIND_VFX := preload("res://entities/player_3d/wind_vfx_helpers.gd")

const S1_SAND_GOLD := Color(0.95, 0.78, 0.36, 1.0)
const S1_TURQUOISE := Color(0.20, 0.92, 0.84, 1.0)
const S2_SOLAR_CORE := Color(1.0, 0.96, 0.76, 1.0)
const S2_SOLAR_PLASMA := Color(1.0, 0.44, 0.08, 1.0)
const S2_CRIMSON := Color(1.0, 0.20, 0.08, 1.0)
const REFLECT_CYAN := Color(0.26, 0.96, 1.0, 1.0)


static func make_dome_material(rim_col: Color, band_col: Color, fade_alpha: float = 1.0) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = DOME_SHADER
	mat.set_shader_parameter("rim_color", rim_col)
	mat.set_shader_parameter("band_color", band_col)
	mat.set_shader_parameter("fade_alpha", fade_alpha)
	return mat


static func make_kameha_material(core_col: Color, outer_col: Color, intensity_v: float = 3.4, scroll_spd: float = 7.0, fade_v: float = 1.0) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = KAMEHA_SHADER
	mat.set_shader_parameter("core_color", core_col)
	mat.set_shader_parameter("outer_color", outer_col)
	mat.set_shader_parameter("intensity", intensity_v)
	mat.set_shader_parameter("scroll_speed", scroll_spd)
	mat.set_shader_parameter("fade_alpha", fade_v)
	mat.set_shader_parameter("fresnel_power", 1.35)
	return mat


static func make_fireball_material(inner_col: Color, mid_col: Color, rim_col: Color, progress_v: float = 0.08, seed_v: float = 0.0) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = FIREBALL_SHADER
	mat.set_shader_parameter("inner_color", inner_col)
	mat.set_shader_parameter("mid_color", mid_col)
	mat.set_shader_parameter("rim_color", rim_col)
	mat.set_shader_parameter("progress", progress_v)
	mat.set_shader_parameter("noise_seed", seed_v)
	return mat


static func make_ki_aura_material(core_col: Color, outer_col: Color, alpha_str: float = 0.72, rise_spd: float = 3.0, phase: float = 0.0) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = KI_AURA_SHADER
	mat.set_shader_parameter("ki_core_color", core_col)
	mat.set_shader_parameter("ki_outer_color", outer_col)
	mat.set_shader_parameter("alpha_strength", alpha_str)
	mat.set_shader_parameter("emission_boost", 1.75)
	mat.set_shader_parameter("rise_speed", rise_spd)
	mat.set_shader_parameter("noise_scale_u", 4.5)
	mat.set_shader_parameter("noise_scale_v", 2.2)
	mat.set_shader_parameter("flame_sharpness", 1.85)
	mat.set_shader_parameter("fresnel_power", 1.55)
	mat.set_shader_parameter("phase_offset", phase)
	return mat


static func make_ground_ring_mesh(radius: float, params: Dictionary) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var pl := PlaneMesh.new()
	pl.size = Vector2(radius * 2.0, radius * 2.0)
	mi.mesh = pl
	mi.material_override = WIND_VFX.create_ground_ring_material(params)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## Lưỡi liềm Bão Cát (GĐ1) hoặc Sóng Mặt Trời (GĐ2) 3D đa lớp — nằm thấp sát sàn + vòng báo hitbox 1.75m rõ nét
static func build_crescent_sand_wave(is_solar: bool) -> Node3D:
	var holder := Node3D.new()
	holder.name = "CrescentBossWave"

	var core_col := S2_SOLAR_CORE if is_solar else Color(0.55, 1.0, 0.94, 1.0)
	var edge_col := Color(1.0, 0.34, 0.06, 1.0) if is_solar else Color(1.0, 0.74, 0.20, 1.0)
	var ring_edge := S2_CRIMSON if is_solar else Color(1.0, 0.42, 0.12, 1.0)

	var main_alpha := 1.65 if is_solar else 1.50
	var crest_alpha := 1.85 if is_solar else 1.70
	var ground_alpha := 1.35 if is_solar else 1.25

	# 1. Tấm sóng lưỡi liềm chính đậm, tương phản cao nằm gọn trong bán kính 1.75m
	var main_mat := WIND_VFX.create_wind_flow_material({
		"color_core": core_col,
		"color_edge": edge_col,
		"alpha_strength": main_alpha,
		"emission_boost": 2.8 if is_solar else 2.2,
		"scroll_speed": Vector2(4.4, 0.45) if is_solar else Vector2(3.4, 0.35),
		"noise_scale": Vector2(2.4, 6.8),
		"threshold": 0.08,
		"feather": 0.22,
		"edge_fade_u": Vector2(0.03, 0.16),
		"edge_fade_v": Vector2(0.08, 0.08),
		"flutter_amp": 0.045,
		"flutter_freq": 8.0,
	})
	var main_mi := MeshInstance3D.new()
	main_mi.name = "WaveBody"
	main_mi.mesh = WIND_VFX.build_crescent_gust_mesh(70.0, 1.62, 1.20, 1.25, 0.56, 26, 5)
	main_mi.material_override = main_mat
	main_mi.position = Vector3(0.0, -0.04, 1.15)
	main_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(main_mi)

	# 2. Sống năng lượng sáng chói trên đỉnh sóng (~0.73..0.83m thế giới) báo rõ độ cao cần nhảy qua
	var crest_mat := WIND_VFX.create_wind_flow_material({
		"color_core": Color(1.0, 1.0, 0.94, 1.0),
		"color_edge": core_col,
		"alpha_strength": crest_alpha,
		"emission_boost": 3.4 if is_solar else 2.8,
		"scroll_speed": Vector2(5.4, 0.25),
		"noise_scale": Vector2(2.0, 5.5),
		"threshold": 0.10,
		"feather": 0.22,
		"edge_fade_u": Vector2(0.02, 0.22),
		"edge_fade_v": Vector2(0.08, 0.08),
		"flutter_amp": 0.025,
	})
	var crest_mi := MeshInstance3D.new()
	crest_mi.name = "WaveEnergyCrest"
	crest_mi.mesh = WIND_VFX.build_crescent_gust_mesh(68.0, 1.56, 1.12, 0.72, 0.72, 24, 4)
	crest_mi.material_override = crest_mat
	crest_mi.position = Vector3(0.0, 0.10, 1.15)
	crest_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(crest_mi)

	# 3. Cung trăng năng lượng trượt sát mặt sàn (không có vòng tròn bao quanh)
	var ground_mat := WIND_VFX.create_wind_flow_material({
		"color_core": Color(1.0, 0.99, 0.90, 1.0),
		"color_edge": ring_edge,
		"alpha_strength": ground_alpha,
		"emission_boost": 2.8 if is_solar else 2.2,
		"scroll_speed": Vector2(4.2, 0.2),
		"noise_scale": Vector2(2.2, 6.0),
		"threshold": 0.08,
		"feather": 0.22,
		"edge_fade_u": Vector2(0.03, 0.18),
		"edge_fade_v": Vector2(0.08, 0.08),
		"flutter_amp": 0.0,
	})
	var ground_mi := MeshInstance3D.new()
	ground_mi.name = "GroundCrescentArc"
	ground_mi.mesh = WIND_VFX.build_crescent_gust_mesh(72.0, 1.66, 1.25, 0.62, 0.04, 24, 4)
	ground_mi.material_override = ground_mat
	ground_mi.position = Vector3(0.0, -0.22, 1.20)
	ground_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(ground_mi)

	# 4. Các hạt thoi cát/tia lửa cuốn theo dọc sống sóng
	var fleck_mesh := WIND_VFX.build_diamond_fleck_mesh(0.085, 0.36)
	var fleck_mat := StandardMaterial3D.new()
	fleck_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fleck_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fleck_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	fleck_mat.albedo_color = Color(core_col.r, core_col.g, core_col.b, 1.0)
	for ang_deg in [-48.0, -24.0, 0.0, 24.0, 48.0]:
		var fmi := MeshInstance3D.new()
		fmi.mesh = fleck_mesh
		fmi.material_override = fleck_mat
		var rad := deg_to_rad(float(ang_deg))
		fmi.position = Vector3(sin(rad) * 1.48, 0.24, 1.15 + (cos(rad) - 1.0) * 1.12 - 0.18)
		fmi.rotation.y = rad * 0.5
		fmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(fmi)

	holder.set_meta("main_mat", main_mat)
	holder.set_meta("main_alpha", main_alpha)
	holder.set_meta("crest_mat", crest_mat)
	holder.set_meta("crest_alpha", crest_alpha)
	holder.set_meta("ground_mat", ground_mat)
	holder.set_meta("ground_alpha", ground_alpha)
	holder.set_meta("fleck_mat", fleck_mat)
	return holder


## Hố nứt sàn + sóng xung kích + vương miện chấn động + vòm năng lượng (Slam / Nova / Lunge / Transform)
static func spawn_slam_or_nova_impact(
	host: Node,
	pos: Vector3,
	radius: float,
	is_solar: bool,
	is_outer_ring: bool = false
) -> Node3D:
	var vfx := Node3D.new()
	vfx.name = "PharaohImpactVFX"
	host.add_child(vfx)
	vfx.global_position = Vector3(pos.x, 0.02, pos.z)

	var core_col := S2_SOLAR_CORE if is_solar else S1_TURQUOISE
	var edge_col := (S2_CRIMSON if is_outer_ring else S2_SOLAR_PLASMA) if is_solar else S1_SAND_GOLD

	# 1. Đĩa nứt sàn sa thạch phát sáng (ground_crater.gdshader)
	var crater_mi := MeshInstance3D.new()
	var pl := PlaneMesh.new()
	pl.size = Vector2(radius * 2.1, radius * 2.1)
	crater_mi.mesh = pl
	crater_mi.position.y = 0.02
	crater_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var crater_mat := ShaderMaterial.new()
	crater_mat.shader = CRATER_SHADER
	crater_mat.set_shader_parameter("depth_strength", 0.55 if not is_outer_ring else 0.35)
	crater_mat.set_shader_parameter("crack_reach", 0.88)
	crater_mat.set_shader_parameter("crack_arms", 10.0 if is_solar else 8.0)
	crater_mat.set_shader_parameter("crack_width", 0.036)
	crater_mat.set_shader_parameter("glow_color", edge_col)
	crater_mat.set_shader_parameter("lava_core_color", core_col)
	crater_mat.set_shader_parameter("lava_hot_color", edge_col)
	crater_mat.set_shader_parameter("glow_strength", 1.55 if is_solar else 1.15)
	crater_mat.set_shader_parameter("lava_amount", 0.55 if is_solar else 0.25)
	crater_mat.set_shader_parameter("fade_alpha", 1.0)
	crater_mat.set_shader_parameter("seed", fmod(absf(pos.x * 1.7 + pos.z * 2.3), 19.0) + 1.1)
	crater_mi.material_override = crater_mat
	vfx.add_child(crater_mi)

	# 2. Vòng sóng xung kích mặt sàn (wind_ground_ring.gdshader)
	var ring_mi := make_ground_ring_mesh(radius * 1.12, {
		"color_core": core_col,
		"color_edge": edge_col,
		"alpha_strength": 1.05,
		"emission_boost": 2.4 if is_solar else 1.7,
		"rot_speed": 4.2,
		"ring_radius": 0.85,
		"ring_width": 0.085 if is_outer_ring else 0.065,
		"swirl_arms": 8.0,
		"swirl_twist": 2.4,
		"inward_scroll": -3.4,
		"inner_mist": 0.32,
	})
	ring_mi.position.y = 0.04
	ring_mi.scale = Vector3(0.32, 1.0, 0.32)
	vfx.add_child(ring_mi)
	var ring_mat := ring_mi.material_override as ShaderMaterial

	# 3. Vương miện chấn động 3D (phễu ngược bung lên không trung)
	var crown_mat := WIND_VFX.create_wind_flow_material({
		"color_core": core_col,
		"color_edge": edge_col,
		"alpha_strength": 0.92,
		"emission_boost": 2.2 if is_solar else 1.5,
		"scroll_speed": Vector2(0.35, -2.8),
		"noise_scale": Vector2(5.0, 2.2),
		"threshold": 0.20,
		"edge_fade_u": Vector2(0.08, 0.32),
		"edge_fade_v": Vector2(0.05, 0.05),
	})
	var crown_mi := MeshInstance3D.new()
	crown_mi.mesh = WIND_VFX.build_vortex_funnel_mesh(1.55, radius * 0.45, radius * 0.95, 1.1, 28, 8, 0.4, 0.06)
	crown_mi.material_override = crown_mat
	crown_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	crown_mi.scale = Vector3(0.45, 0.35, 0.45)
	vfx.add_child(crown_mi)

	# 4. Vòm nổ năng lượng bùng chớp (ultimate_aoe_dome.gdshader)
	var dome_mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = radius * 0.68
	sm.height = radius * 1.1
	sm.radial_segments = 20
	sm.rings = 10
	dome_mi.mesh = sm
	var dome_mat := make_dome_material(edge_col, core_col, 0.85)
	dome_mi.material_override = dome_mat
	dome_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dome_mi.scale = Vector3.ONE * 0.25
	vfx.add_child(dome_mi)

	# 5. Đá vụn / tia lửa bắn tung
	spawn_spark_burst(vfx, Vector3(0.0, 0.35, 0.0), edge_col, core_col, 10, radius * 0.65, 2.8, 0.55)

	var tw := vfx.create_tween()
	tw.tween_method(func(u: float) -> void:
		if not is_instance_valid(vfx):
			return
		var ease_u := 1.0 - pow(1.0 - u, 2.4)
		ring_mi.scale = Vector3.ONE * lerpf(0.32, 1.12, ease_u)
		ring_mi.scale.y = 1.0
		crown_mi.scale = Vector3(lerpf(0.45, 1.05, ease_u), lerpf(0.35, 1.15, sin(u * PI * 0.75)), lerpf(0.45, 1.05, ease_u))
		dome_mi.scale = Vector3.ONE * lerpf(0.25, 1.18, ease_u)
		var fade := 1.0 - smoothstep_f(0.45, 1.0, u)
		ring_mat.set_shader_parameter("alpha_strength", 1.05 * fade)
		crown_mat.set_shader_parameter("alpha_strength", 0.92 * fade)
		dome_mat.set_shader_parameter("fade_alpha", 0.85 * (1.0 - u))
		crater_mat.set_shader_parameter("fade_alpha", 1.0 - smoothstep_f(0.55, 1.0, u))
	, 0.0, 1.0, 0.68)
	tw.tween_callback(vfx.queue_free)
	return vfx


## Ấn ký xoáy tụ lực trên sàn -> Phun cột cát / cột lửa mặt trời đa lớp mọc thẳng lên
static func spawn_erupting_pillar_vfx(
	host: Node,
	pos: Vector3,
	radius: float,
	delay: float,
	is_solar: bool,
	on_erupt: Callable
) -> Node3D:
	var marker := Node3D.new()
	marker.name = "PharaohPillarTrap"
	host.add_child(marker)
	marker.global_position = Vector3(pos.x, 0.03, pos.z)

	var core_col := S2_SOLAR_CORE if is_solar else S1_TURQUOISE
	var edge_col := S2_SOLAR_PLASMA if is_solar else S1_SAND_GOLD

	var rune_ring := make_ground_ring_mesh(radius * 1.15, {
		"color_core": core_col,
		"color_edge": edge_col,
		"alpha_strength": 0.92,
		"emission_boost": 2.0,
		"rot_speed": 4.8 if is_solar else 3.2,
		"ring_radius": 0.86,
		"ring_width": 0.08,
		"swirl_arms": 6.0,
		"swirl_twist": 4.5,
		"inward_scroll": 2.2,
		"inner_mist": 0.42,
		"pulse_repeat": 2.0,
		"pulse_speed": 2.4,
	})
	rune_ring.scale = Vector3(0.35, 1.0, 0.35)
	marker.add_child(rune_ring)

	var ring_mat := rune_ring.material_override as ShaderMaterial
	var tw := marker.create_tween()
	tw.tween_property(rune_ring, "scale", Vector3(1.0, 1.0, 1.0), maxf(delay, 0.05)).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func() -> void:
		if not is_instance_valid(marker) or not marker.is_inside_tree():
			return
		# Phễu lõi sáng chói phun thẳng lên
		var inner_mat := WIND_VFX.create_wind_flow_material({
			"color_core": Color(1.0, 0.99, 0.92, 1.0),
			"color_edge": core_col,
			"alpha_strength": 1.15,
			"emission_boost": 2.8,
			"scroll_speed": Vector2(2.8, -3.5),
			"noise_scale": Vector2(3.5, 4.5),
			"threshold": 0.22,
			"edge_fade_u": Vector2(0.04, 0.04),
			"edge_fade_v": Vector2(0.08, 0.16),
		})
		var inner_funnel := MeshInstance3D.new()
		inner_funnel.mesh = WIND_VFX.build_vortex_funnel_mesh(6.4, radius * 0.48, radius * 0.72, 1.15, 24, 10, 1.4, 0.05)
		inner_funnel.material_override = inner_mat
		inner_funnel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		marker.add_child(inner_funnel)

		# Vỏ phễu bão cát / plasma xoáy bọc ngoài
		var outer_mat := WIND_VFX.create_wind_flow_material({
			"color_core": core_col,
			"color_edge": edge_col,
			"alpha_strength": 0.88,
			"emission_boost": 1.9,
			"scroll_speed": Vector2(-3.4, -2.4),
			"noise_scale": Vector2(3.0, 3.8),
			"threshold": 0.24,
			"feather": 0.48,
			"edge_fade_u": Vector2(0.03, 0.03),
			"edge_fade_v": Vector2(0.10, 0.22),
			"flutter_amp": 0.065,
		})
		var outer_funnel := MeshInstance3D.new()
		outer_funnel.mesh = WIND_VFX.build_vortex_funnel_mesh(6.8, radius * 0.72, radius * 1.15, 1.35, 28, 12, 1.7, 0.09)
		outer_funnel.material_override = outer_mat
		outer_funnel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		marker.add_child(outer_funnel)

		inner_funnel.scale = Vector3(1.0, 0.15, 1.0)
		outer_funnel.scale = Vector3(1.0, 0.15, 1.0)
		var pop := marker.create_tween().set_parallel()
		pop.tween_property(inner_funnel, "scale:y", 1.0, 0.14).set_ease(Tween.EASE_OUT)
		pop.tween_property(outer_funnel, "scale:y", 1.0, 0.16).set_ease(Tween.EASE_OUT)
		pop.tween_property(outer_funnel, "rotation:y", PI * 1.6, 0.50)

		spawn_spark_burst(marker, Vector3(0.0, 1.2, 0.0), edge_col, core_col, 8, radius * 0.9, 4.2, 0.42)
		if on_erupt.is_valid():
			on_erupt.call()
	)
	tw.tween_interval(0.36)
	tw.tween_method(func(a: float) -> void:
		if ring_mat != null:
			ring_mat.set_shader_parameter("alpha_strength", 0.92 * a)
		if is_instance_valid(marker):
			marker.scale = Vector3(lerpf(1.0, 0.2, 1.0 - a), lerpf(1.0, 1.25, 1.0 - a), lerpf(1.0, 0.2, 1.0 - a))
	, 1.0, 0.0, 0.22)
	tw.tween_callback(marker.queue_free)
	return marker


## Xoáy dịch chuyển / xuất hiện (Blink & Stage Transformation)
static func spawn_blink_vortex(host: Node, pos: Vector3, is_solar: bool) -> Node3D:
	var vfx := Node3D.new()
	vfx.name = "PharaohBlinkVortex"
	host.add_child(vfx)
	vfx.global_position = Vector3(pos.x, 0.04, pos.z)

	var core_col := S2_SOLAR_CORE if is_solar else S1_TURQUOISE
	var edge_col := S2_SOLAR_PLASMA if is_solar else S1_SAND_GOLD

	var fmat := WIND_VFX.create_wind_flow_material({
		"color_core": core_col,
		"color_edge": edge_col,
		"alpha_strength": 0.96,
		"emission_boost": 2.2,
		"scroll_speed": Vector2(4.2, -3.2),
		"noise_scale": Vector2(3.0, 3.6),
		"threshold": 0.22,
		"edge_fade_v": Vector2(0.12, 0.24),
	})
	var funnel := MeshInstance3D.new()
	funnel.mesh = WIND_VFX.build_vortex_funnel_mesh(4.2, 0.55, 1.85, 1.25, 24, 10, 1.6, 0.07)
	funnel.material_override = fmat
	funnel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	vfx.add_child(funnel)

	var ring := make_ground_ring_mesh(2.4, {
		"color_core": core_col,
		"color_edge": edge_col,
		"alpha_strength": 0.90,
		"emission_boost": 2.0,
		"rot_speed": 6.0,
		"swirl_arms": 6.0,
		"inward_scroll": -2.8,
	})
	vfx.add_child(ring)
	spawn_spark_burst(vfx, Vector3(0.0, 1.5, 0.0), edge_col, core_col, 10, 1.8, 3.4, 0.42)

	var tw := vfx.create_tween()
	tw.tween_method(func(u: float) -> void:
		if not is_instance_valid(vfx):
			return
		funnel.rotation.y = u * TAU
		funnel.scale = Vector3(lerpf(1.15, 0.25, u), lerpf(0.85, 1.35, u), lerpf(1.15, 0.25, u))
		fmat.set_shader_parameter("alpha_strength", 0.96 * (1.0 - u))
	, 0.0, 1.0, 0.42)
	tw.tween_callback(vfx.queue_free)
	return vfx


## Quét tia vật lý 360° tính đa giác tầm nhìn của Quang Pháo Mặt Trời (bị chặn bởi tường & 4 Cột góc NW / SW / NE / SE)
static func sample_supernova_visibility(
	space: PhysicsDirectSpaceState3D,
	origin: Vector3,
	max_radius: float = 35.0,
	ray_count: int = 480,
	exclude_rids: Array[RID] = []
) -> Dictionary:
	var dirs := PackedVector3Array()
	var dists := PackedFloat32Array()
	var hit_pillar: Array[bool] = []
	var hit_positions := PackedVector3Array()
	var ray_origin := Vector3(origin.x, 1.35, origin.z)

	for i in range(ray_count):
		var ang := TAU * float(i) / float(ray_count)
		var dir := Vector3(sin(ang), 0.0, cos(ang))
		var dist_v := max_radius
		var is_pil := false
		var hit_pos := ray_origin + dir * max_radius

		if space != null:
			var q := PhysicsRayQueryParameters3D.create(ray_origin, ray_origin + dir * max_radius, 1)
			q.exclude = exclude_rids
			var res := space.intersect_ray(q)
			if not res.is_empty():
				hit_pos = res["position"]
				dist_v = maxf(Vector2(hit_pos.x - origin.x, hit_pos.z - origin.z).length(), 0.5)
				var col := res.get("collider") as Node
				while col != null:
					if col.is_in_group(&"solar_cover_pillar") or col.is_in_group(&"solar_cover_blocker"):
						is_pil = true
						break
					col = col.get_parent()

		dirs.append(dir)
		dists.append(dist_v)
		hit_pillar.append(is_pil)
		hit_positions.append(hit_pos)

	return {
		"origin": Vector3(origin.x, 0.0, origin.z),
		"dirs": dirs,
		"dists": dists,
		"hit_pillar": hit_pillar,
		"hit_positions": hit_positions,
		"max_radius": max_radius,
		"ray_count": ray_count,
	}


## Vùng cảnh báo đỏ 360° lan dần từ tâm ra toàn phòng trong 5s (bị 4 cột góc chặn tự nhiên, không đánh dấu xanh)
static func build_supernova_warning_mesh(vis: Dictionary) -> MeshInstance3D:
	var dirs: PackedVector3Array = vis["dirs"]
	var dists: PackedFloat32Array = vis["dists"]
	var max_r: float = float(vis["max_radius"])
	var n := dirs.size()

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var center := Vector3(0.0, 0.08, 0.0)

	for i in range(n):
		var ni := (i + 1) % n
		var u0 := float(i) / float(n)
		var u1 := float(i + 1) / float(n)
		var r0 := dists[i]
		var r1 := dists[ni]
		var p0 := Vector3(dirs[i].x * r0, 0.08, dirs[i].z * r0)
		var p1 := Vector3(dirs[ni].x * r1, 0.08, dirs[ni].z * r1)

		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(0.0, (u0 + u1) * 0.5))
		st.add_vertex(center)

		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(r0 / max_r, u0))
		st.add_vertex(p0)

		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(r1 / max_r, u1))
		st.add_vertex(p1)

	var mi := MeshInstance3D.new()
	mi.name = "SupernovaWarningField"
	mi.add_to_group(&"supernova_warning_field")
	mi.mesh = st.commit()
	var mat := ShaderMaterial.new()
	mat.shader = SUPERNOVA_WARNING_SHADER
	mat.set_shader_parameter("expand_radius", 0.0)
	mat.set_shader_parameter("fade_alpha", 1.0)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## Khối / Khung Ánh Sáng 360° đặc liền mạch cao 4.6m (không kẽ hở tia, cắt bóng sắc nét sau 4 cột chắn)
static func build_supernova_light_volume(vis: Dictionary, height: float = 4.6) -> MeshInstance3D:
	var dirs: PackedVector3Array = vis["dirs"]
	var dists: PackedFloat32Array = vis["dists"]
	var max_r: float = float(vis["max_radius"])
	var n := dirs.size()

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# 1. Các tầng đĩa sáng xếp lớp (sàn, tầng trung và mặt trên khung sáng) tạo khối trong veo không cháy trắng
	var sheet_layers := [
		[0.12, 0.28],
		[2.10, 0.10],
		[height, 0.16],
	]
	for pair in sheet_layers:
		var y_v: float = float(pair[0])
		var a_v: float = float(pair[1])
		var vc := Color(1.0, 1.0, 1.0, a_v)
		var center := Vector3(0.0, y_v, 0.0)
		for i in range(n):
			var ni := (i + 1) % n
			var u0 := float(i) / float(n)
			var u1 := float(i + 1) / float(n)
			var r0 := dists[i]
			var r1 := dists[ni]
			var p0 := Vector3(dirs[i].x * r0, y_v, dirs[i].z * r0)
			var p1 := Vector3(dirs[ni].x * r1, y_v, dirs[ni].z * r1)

			st.set_normal(Vector3.UP)
			st.set_color(vc)
			st.set_uv(Vector2(0.0, (u0 + u1) * 0.5))
			st.add_vertex(center)

			st.set_normal(Vector3.UP)
			st.set_color(vc)
			st.set_uv(Vector2(r0 / max_r, u0))
			st.add_vertex(p0)

			st.set_normal(Vector3.UP)
			st.set_color(vc)
			st.set_uv(Vector2(r1 / max_r, u1))
			st.add_vertex(p1)

	# 2. Vách ánh sáng đứng cao `height` bao quanh chu vi & dọc mép rãnh bóng tối sau các cột chắn
	var c_bot := Color(1.0, 1.0, 1.0, 0.48)
	var c_top := Color(1.0, 1.0, 1.0, 0.26)
	for i in range(n):
		var ni := (i + 1) % n
		var u0 := float(i) / float(n)
		var u1 := float(i + 1) / float(n)
		var r0 := dists[i]
		var r1 := dists[ni]
		var b0 := Vector3(dirs[i].x * r0, 0.12, dirs[i].z * r0)
		var b1 := Vector3(dirs[ni].x * r1, 0.12, dirs[ni].z * r1)
		var t0 := Vector3(b0.x, height, b0.z)
		var t1 := Vector3(b1.x, height, b1.z)
		var seg_n := (b1 - b0).cross(Vector3.UP).normalized()
		if seg_n.length_squared() < 0.001:
			seg_n = -dirs[i]

		# Tam giác 1: b0 -> b1 -> t1
		for vtx in [[b0, c_bot, r0 / max_r, u0], [b1, c_bot, r1 / max_r, u1], [t1, c_top, r1 / max_r, u1]]:
			st.set_normal(seg_n)
			st.set_color(vtx[1])
			st.set_uv(Vector2(vtx[2], vtx[3]))
			st.add_vertex(vtx[0])
		# Tam giác 2: b0 -> t1 -> t0
		for vtx in [[b0, c_bot, r0 / max_r, u0], [t1, c_top, r1 / max_r, u1], [t0, c_top, r0 / max_r, u0]]:
			st.set_normal(seg_n)
			st.set_color(vtx[1])
			st.set_uv(Vector2(vtx[2], vtx[3]))
			st.add_vertex(vtx[0])

	var mi := MeshInstance3D.new()
	mi.name = "SupernovaLightVolume"
	mi.add_to_group(&"supernova_light_volume")
	mi.mesh = st.commit()
	var mat := ShaderMaterial.new()
	mat.shader = SUPERNOVA_VOLUME_SHADER
	mat.set_shader_parameter("intensity", 1.35)
	mat.set_shader_parameter("fade_alpha", 1.0)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## Bắn các mảnh cát / tia sáng hình thoi (GL Compatibility nhẹ & sắc nét)
static func spawn_spark_burst(
	host: Node,
	local_origin: Vector3,
	edge_col: Color,
	core_col: Color,
	count: int = 8,
	horiz_dist: float = 1.8,
	up_dist: float = 2.6,
	life: float = 0.45
) -> void:
	var fleck := WIND_VFX.build_diamond_fleck_mesh(0.07, 0.24)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = core_col.lerp(edge_col, 0.45)

	for i in range(count):
		var mi := MeshInstance3D.new()
		mi.mesh = fleck
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		host.add_child(mi)
		mi.position = local_origin
		var ang := TAU * float(i) / float(maxi(count, 1))
		var target := local_origin + Vector3(cos(ang) * horiz_dist, up_dist * (0.45 + 0.55 * fmod(float(i) * 0.618, 1.0)), sin(ang) * horiz_dist)
		mi.rotation = Vector3(0.4, -ang, 0.2)
		var tw := mi.create_tween().set_parallel()
		tw.tween_property(mi, "position", target, life).set_ease(Tween.EASE_OUT)
		tw.tween_property(mi, "scale", Vector3.ZERO, life).set_delay(life * 0.15)
		tw.chain().tween_callback(mi.queue_free)


static func smoothstep_f(edge0: float, edge1: float, x: float) -> float:
	var t := clampf((x - edge0) / maxf(edge1 - edge0, 0.0001), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)
