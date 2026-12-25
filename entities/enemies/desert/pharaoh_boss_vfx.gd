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
const S1_HEAL_EMERALD := Color(0.24, 0.98, 0.74, 1.0)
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
		"emission_boost": 3.2 if is_solar else 2.6,
		"scroll_speed": Vector2(4.4, 0.45) if is_solar else Vector2(3.4, 0.35),
		"noise_scale": Vector2(2.4, 6.8),
		"threshold": 0.08,
		"feather": 0.18,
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
		"emission_boost": 3.6 if is_solar else 3.0,
		"scroll_speed": Vector2(5.4, 0.25),
		"noise_scale": Vector2(2.0, 5.5),
		"threshold": 0.09,
		"feather": 0.18,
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
		"emission_boost": 3.0 if is_solar else 2.4,
		"scroll_speed": Vector2(4.2, 0.2),
		"noise_scale": Vector2(2.2, 6.0),
		"threshold": 0.08,
		"feather": 0.18,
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


## Sóng tròn 360° lan toàn bản đồ (Đợt 3) gồm vành tường sóng 3D, sống sáng đỉnh và vành sàn ImmediateMesh
static func build_circular_ground_wave(is_solar: bool) -> Node3D:
	var holder := Node3D.new()
	holder.name = "CircularBossWave"

	var core_col := S2_SOLAR_CORE if is_solar else Color(0.55, 1.0, 0.94, 1.0)
	var edge_col := Color(1.0, 0.34, 0.06, 1.0) if is_solar else Color(1.0, 0.74, 0.20, 1.0)
	var ring_edge := S2_CRIMSON if is_solar else Color(1.0, 0.42, 0.12, 1.0)

	var main_alpha := 1.75 if is_solar else 1.60
	var crest_alpha := 2.10 if is_solar else 1.95
	var trail_alpha := 1.25
	var ground_alpha := 1.60 if is_solar else 1.45

	# 1. Thành sóng tròn 3D đứng (CylinderMesh mở 2 đầu)
	var main_mat := WIND_VFX.create_wind_flow_material({
		"color_core": core_col,
		"color_edge": edge_col,
		"alpha_strength": main_alpha,
		"emission_boost": 3.0 if is_solar else 2.5,
		"scroll_speed": Vector2(1.4, -1.8),
		"noise_scale": Vector2(22.0, 2.2),
		"threshold": 0.10,
		"feather": 0.22,
		"edge_fade_u": Vector2.ZERO,
		"edge_fade_v": Vector2(0.10, 0.16),
		"flutter_amp": 0.0,
	})
	var main_cyl := CylinderMesh.new()
	main_cyl.top_radius = 1.0
	main_cyl.bottom_radius = 1.0
	main_cyl.height = 0.72
	main_cyl.radial_segments = 64
	main_cyl.rings = 2
	main_cyl.cap_top = false
	main_cyl.cap_bottom = false
	var wave_wall := MeshInstance3D.new()
	wave_wall.name = "WaveWall"
	wave_wall.mesh = main_cyl
	wave_wall.material_override = main_mat
	wave_wall.position = Vector3(0.0, 0.36, 0.0)
	wave_wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(wave_wall)

	# 2. Sống năng lượng sáng chói trên đỉnh sóng (~0.68..0.80m) báo độ cao cần nhảy qua
	var crest_mat := WIND_VFX.create_wind_flow_material({
		"color_core": Color(1.0, 1.0, 0.94, 1.0),
		"color_edge": core_col,
		"alpha_strength": crest_alpha,
		"emission_boost": 3.6 if is_solar else 3.0,
		"scroll_speed": Vector2(-2.2, 0.4),
		"noise_scale": Vector2(26.0, 1.8),
		"threshold": 0.08,
		"feather": 0.20,
		"edge_fade_u": Vector2.ZERO,
		"edge_fade_v": Vector2(0.14, 0.14),
		"flutter_amp": 0.0,
	})
	var crest_cyl := CylinderMesh.new()
	crest_cyl.top_radius = 1.0
	crest_cyl.bottom_radius = 1.0
	crest_cyl.height = 0.24
	crest_cyl.radial_segments = 64
	crest_cyl.rings = 1
	crest_cyl.cap_top = false
	crest_cyl.cap_bottom = false
	var wave_crest := MeshInstance3D.new()
	wave_crest.name = "WaveEnergyCrest"
	wave_crest.mesh = crest_cyl
	wave_crest.material_override = crest_mat
	wave_crest.position = Vector3(0.0, 0.68, 0.0)
	wave_crest.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(wave_crest)

	# 3. Lớp sóng đuôi bên trong tạo bề dày 3D không bị giãn khi lan xa
	var trail_mat := WIND_VFX.create_wind_flow_material({
		"color_core": core_col,
		"color_edge": ring_edge,
		"alpha_strength": trail_alpha,
		"emission_boost": 2.3,
		"scroll_speed": Vector2(-1.6, -1.2),
		"noise_scale": Vector2(18.0, 2.0),
		"threshold": 0.12,
		"feather": 0.22,
		"edge_fade_u": Vector2.ZERO,
		"edge_fade_v": Vector2(0.12, 0.20),
		"flutter_amp": 0.0,
	})
	var trail_cyl := CylinderMesh.new()
	trail_cyl.top_radius = 1.0
	trail_cyl.bottom_radius = 1.0
	trail_cyl.height = 0.42
	trail_cyl.radial_segments = 64
	trail_cyl.rings = 1
	trail_cyl.cap_top = false
	trail_cyl.cap_bottom = false
	var wave_trail := MeshInstance3D.new()
	wave_trail.name = "WaveTrailWall"
	wave_trail.mesh = trail_cyl
	wave_trail.material_override = trail_mat
	wave_trail.position = Vector3(0.0, 0.21, 0.0)
	wave_trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(wave_trail)

	# 4. Vành sáng sát mặt sàn khớp chính xác độ dày hitbox (ImmediateMesh)
	var ground_mat := WIND_VFX.create_wind_flow_material({
		"color_core": Color(1.0, 0.99, 0.90, 1.0),
		"color_edge": ring_edge,
		"alpha_strength": ground_alpha,
		"emission_boost": 3.0 if is_solar else 2.5,
		"scroll_speed": Vector2(3.2, 0.4),
		"noise_scale": Vector2(2.2, 24.0),
		"threshold": 0.08,
		"feather": 0.20,
		"edge_fade_u": Vector2(0.16, 0.22),
		"edge_fade_v": Vector2.ZERO,
		"flutter_amp": 0.0,
	})
	var ground_mesh := ImmediateMesh.new()
	var ground_ring := MeshInstance3D.new()
	ground_ring.name = "GroundRing"
	ground_ring.mesh = ground_mesh
	ground_ring.material_override = ground_mat
	ground_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(ground_ring)

	holder.set_meta("wave_wall", wave_wall)
	holder.set_meta("wave_crest", wave_crest)
	holder.set_meta("wave_trail", wave_trail)
	holder.set_meta("ground_mesh", ground_mesh)
	holder.set_meta("main_mat", main_mat)
	holder.set_meta("crest_mat", crest_mat)
	holder.set_meta("trail_mat", trail_mat)
	holder.set_meta("ground_mat", ground_mat)
	holder.set_meta("main_alpha", main_alpha)
	holder.set_meta("crest_alpha", crest_alpha)
	holder.set_meta("trail_alpha", trail_alpha)
	holder.set_meta("ground_alpha", ground_alpha)

	update_circular_ground_wave(holder, 1.6, 0.80, 1.0)
	return holder


## Cập nhật bán kính & độ mờ của sóng tròn 360° mỗi khung hình (giữ UV.y trong [0..1] cho wind_flow)
static func update_circular_ground_wave(wave: Node3D, cur_radius: float, half_width: float, fade: float) -> void:
	if wave == null or not is_instance_valid(wave):
		return
	var wave_wall := wave.get_meta("wave_wall", null) as MeshInstance3D
	var wave_crest := wave.get_meta("wave_crest", null) as MeshInstance3D
	var wave_trail := wave.get_meta("wave_trail", null) as MeshInstance3D
	var ground_mesh := wave.get_meta("ground_mesh", null) as ImmediateMesh
	var main_mat := wave.get_meta("main_mat", null) as ShaderMaterial
	var crest_mat := wave.get_meta("crest_mat", null) as ShaderMaterial
	var trail_mat := wave.get_meta("trail_mat", null) as ShaderMaterial
	var ground_mat := wave.get_meta("ground_mat", null) as ShaderMaterial

	var r_main := maxf(cur_radius, 0.25)
	var r_trail := maxf(cur_radius - half_width * 0.8, 0.25)
	if wave_wall != null and is_instance_valid(wave_wall):
		wave_wall.scale = Vector3(r_main, 1.0, r_main)
	if wave_crest != null and is_instance_valid(wave_crest):
		wave_crest.scale = Vector3(r_main, 1.0, r_main)
	if wave_trail != null and is_instance_valid(wave_trail):
		wave_trail.scale = Vector3(r_trail, 1.0, r_trail)

	if ground_mesh != null:
		var r_out := cur_radius + half_width
		var r_in := maxf(cur_radius - half_width, 0.15)
		var segs := 64
		ground_mesh.clear_surfaces()
		ground_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for s in range(segs + 1):
			var t := float(s) / float(segs)
			var ang := t * TAU
			var cx := cos(ang)
			var sz := sin(ang)
			ground_mesh.surface_set_normal(Vector3.UP)
			ground_mesh.surface_set_color(Color.WHITE)
			ground_mesh.surface_set_uv(Vector2(0.0, t))
			ground_mesh.surface_add_vertex(Vector3(cx * r_out, 0.05, sz * r_out))
			ground_mesh.surface_set_normal(Vector3.UP)
			ground_mesh.surface_set_color(Color.WHITE)
			ground_mesh.surface_set_uv(Vector2(1.0, t))
			ground_mesh.surface_add_vertex(Vector3(cx * r_in, 0.05, sz * r_in))
		ground_mesh.surface_end()

	if main_mat != null:
		main_mat.set_shader_parameter("alpha_strength", float(wave.get_meta("main_alpha", 1.40)) * fade)
	if crest_mat != null:
		crest_mat.set_shader_parameter("alpha_strength", float(wave.get_meta("crest_alpha", 1.70)) * fade)
	if trail_mat != null:
		trail_mat.set_shader_parameter("alpha_strength", float(wave.get_meta("trail_alpha", 1.05)) * fade)
	if ground_mat != null:
		ground_mat.set_shader_parameter("alpha_strength", float(wave.get_meta("ground_alpha", 1.25)) * fade)


## Dựng nhóm dải lụa năng lượng xoắn ốc 3D quấn quanh thân lốc cát / cột lửa
static func _build_helical_ribbons(
	height: float,
	r_bottom: float,
	r_top: float,
	turns: float,
	ribbon_count: int,
	half_width: float,
	core_col: Color,
	edge_col: Color,
	is_solar: bool
) -> Node3D:
	var group := Node3D.new()
	group.name = "HelicalRibbons"
	var ribbon_mat := WIND_VFX.create_wind_flow_material({
		"color_core": Color(1.0, 1.0, 0.94, 1.0),
		"color_edge": core_col.lerp(edge_col, 0.35),
		"alpha_strength": 1.65 if is_solar else 1.50,
		"emission_boost": 3.0 if is_solar else 2.4,
		"scroll_speed": Vector2(-5.5, 0.3),
		"noise_scale": Vector2(2.6, 5.5),
		"threshold": 0.08,
		"feather": 0.22,
		"edge_fade_u": Vector2(0.08, 0.12),
		"edge_fade_v": Vector2(0.08, 0.08),
		"flutter_amp": 0.03,
	})
	var segs := 24
	for ri in range(maxi(ribbon_count, 1)):
		var base_ang := TAU * float(ri) / float(maxi(ribbon_count, 1))
		var pts := PackedVector3Array()
		var widths := PackedFloat32Array()
		for si in range(segs):
			var v := float(si) / float(segs - 1)
			var y := lerpf(0.15, height * 0.92, v)
			var r := lerpf(r_bottom, r_top, pow(v, 1.2))
			var ang := base_ang + v * TAU * turns
			pts.append(Vector3(cos(ang) * r, y, sin(ang) * r))
			widths.append(half_width * lerpf(0.7, 1.15, sin(v * PI)))
		var mi := MeshInstance3D.new()
		mi.mesh = WIND_VFX.build_ribbon_mesh(pts, widths, PackedVector3Array(), true)
		mi.material_override = ribbon_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		group.add_child(mi)
	group.set_meta("ribbon_mat", ribbon_mat)
	return group


## Hố nứt sàn + sóng xung kích kép + vương miện chấn động + vòm năng lượng (Slam / Nova / Lunge / Transform)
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

	# 1. Đĩa nứt sàn sa thạch phát sáng rõ rệt (ground_crater.gdshader)
	var crater_mi := MeshInstance3D.new()
	var pl := PlaneMesh.new()
	pl.size = Vector2(radius * 2.1, radius * 2.1)
	crater_mi.mesh = pl
	crater_mi.position.y = 0.02
	crater_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var crater_mat := ShaderMaterial.new()
	crater_mat.shader = CRATER_SHADER
	crater_mat.set_shader_parameter("depth_strength", 0.85 if not is_outer_ring else 0.58)
	crater_mat.set_shader_parameter("crack_reach", 0.90)
	crater_mat.set_shader_parameter("crack_arms", 10.0 if is_solar else 8.0)
	crater_mat.set_shader_parameter("crack_width", 0.048)
	crater_mat.set_shader_parameter("glow_color", edge_col)
	crater_mat.set_shader_parameter("lava_core_color", core_col)
	crater_mat.set_shader_parameter("lava_hot_color", edge_col)
	crater_mat.set_shader_parameter("glow_strength", 2.2 if is_solar else 1.75)
	crater_mat.set_shader_parameter("lava_amount", 0.78 if is_solar else 0.48)
	crater_mat.set_shader_parameter("fade_alpha", 1.0)
	crater_mat.set_shader_parameter("seed", fmod(absf(pos.x * 1.7 + pos.z * 2.3), 19.0) + 1.1)
	crater_mi.material_override = crater_mat
	vfx.add_child(crater_mi)

	# 2. Vòng sóng xung kích chính mặt sàn (wind_ground_ring.gdshader)
	var ring_mi := make_ground_ring_mesh(radius * 1.12, {
		"color_core": core_col,
		"color_edge": edge_col,
		"alpha_strength": 1.75,
		"emission_boost": 3.2 if is_solar else 2.4,
		"rot_speed": 4.2,
		"ring_radius": 0.85,
		"ring_width": 0.10 if is_outer_ring else 0.085,
		"swirl_arms": 8.0,
		"swirl_twist": 2.4,
		"inward_scroll": -3.4,
		"inner_mist": 0.42,
	})
	ring_mi.position.y = 0.04
	ring_mi.scale = Vector3(0.32, 1.0, 0.32)
	vfx.add_child(ring_mi)
	var ring_mat := ring_mi.material_override as ShaderMaterial

	# 2b. Vòng sóng xung kích thứ hai sáng rực đuổi theo tạo hiệu ứng sóng kép
	var ring2_mi := make_ground_ring_mesh(radius * 1.12, {
		"color_core": Color(1.0, 1.0, 0.94, 1.0),
		"color_edge": core_col,
		"alpha_strength": 1.55,
		"emission_boost": 3.4,
		"rot_speed": -5.2,
		"ring_radius": 0.86,
		"ring_width": 0.055,
		"swirl_arms": 6.0,
		"swirl_twist": 1.8,
		"inward_scroll": -4.0,
		"inner_mist": 0.22,
	})
	ring2_mi.position.y = 0.05
	ring2_mi.scale = Vector3(0.18, 1.0, 0.18)
	vfx.add_child(ring2_mi)
	var ring2_mat := ring2_mi.material_override as ShaderMaterial

	# 3. Vương miện chấn động 3D (hiện trọn 360° nhờ edge_fade_u = ZERO)
	var crown_mat := WIND_VFX.create_wind_flow_material({
		"color_core": core_col,
		"color_edge": edge_col,
		"alpha_strength": 1.55,
		"emission_boost": 2.8 if is_solar else 2.2,
		"scroll_speed": Vector2(0.35, -3.2),
		"noise_scale": Vector2(6.0, 2.2),
		"threshold": 0.10,
		"feather": 0.24,
		"edge_fade_u": Vector2.ZERO,
		"edge_fade_v": Vector2(0.06, 0.24),
	})
	var crown_mi := MeshInstance3D.new()
	crown_mi.mesh = WIND_VFX.build_vortex_funnel_mesh(2.2, radius * 0.45, radius * 0.95, 1.1, 28, 8, 0.4, 0.06)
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
	var dome_mat := make_dome_material(edge_col, core_col, 1.25)
	dome_mi.material_override = dome_mat
	dome_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dome_mi.scale = Vector3.ONE * 0.25
	vfx.add_child(dome_mi)

	# 5. Đèn chớp tức thời rọi sáng vùng va chạm
	var flash_light := OmniLight3D.new()
	flash_light.position = Vector3(0.0, 1.8, 0.0)
	flash_light.light_color = core_col
	flash_light.omni_range = radius * 2.2
	flash_light.light_energy = 5.5 if is_solar else 4.0
	vfx.add_child(flash_light)

	# 6. Đá vụn / tia lửa bắn tung
	spawn_spark_burst(vfx, Vector3(0.0, 0.35, 0.0), edge_col, core_col, 18, radius * 0.72, 3.2, 0.62)

	var tw := vfx.create_tween()
	tw.tween_method(func(u: float) -> void:
		if not is_instance_valid(vfx):
			return
		var ease_u := 1.0 - pow(1.0 - u, 2.4)
		var ease_u2 := 1.0 - pow(1.0 - clampf((u - 0.12) / 0.88, 0.0, 1.0), 2.1)
		ring_mi.scale = Vector3(lerpf(0.32, 1.12, ease_u), 1.0, lerpf(0.32, 1.12, ease_u))
		ring2_mi.scale = Vector3(lerpf(0.18, 1.05, ease_u2), 1.0, lerpf(0.18, 1.05, ease_u2))
		crown_mi.scale = Vector3(lerpf(0.45, 1.05, ease_u), lerpf(0.35, 1.20, sin(u * PI * 0.75)), lerpf(0.45, 1.05, ease_u))
		dome_mi.scale = Vector3.ONE * lerpf(0.25, 1.22, ease_u)
		var fade := 1.0 - smoothstep_f(0.52, 1.0, u)
		ring_mat.set_shader_parameter("alpha_strength", 1.75 * fade)
		ring2_mat.set_shader_parameter("alpha_strength", 1.55 * (1.0 - smoothstep_f(0.45, 0.95, u)))
		crown_mat.set_shader_parameter("alpha_strength", 1.55 * fade)
		dome_mat.set_shader_parameter("fade_alpha", 1.25 * (1.0 - smoothstep_f(0.0, 0.68, u)))
		crater_mat.set_shader_parameter("fade_alpha", 1.0 - smoothstep_f(0.62, 1.0, u))
		flash_light.light_energy = (5.5 if is_solar else 4.0) * (1.0 - clampf(u / 0.44, 0.0, 1.0))
	, 0.0, 1.0, 0.95)
	tw.tween_callback(vfx.queue_free)
	return vfx


## Ấn ký xoáy tụ lực rõ ranh giới -> Phun lốc cát / cột lửa mặt trời 5 lớp sắc nét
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

	# 1. Viền ranh giới cố định tại đúng bán kính gây sát thương (không dùng pulse_repeat để viền ngoài luôn sắc nét)
	var rune_ring := make_ground_ring_mesh(radius * 1.05, {
		"color_core": core_col,
		"color_edge": edge_col,
		"alpha_strength": 1.45,
		"emission_boost": 2.8 if is_solar else 2.2,
		"rot_speed": 4.8 if is_solar else 3.2,
		"ring_radius": 0.90,
		"ring_width": 0.085,
		"swirl_arms": 6.0,
		"swirl_twist": 4.5,
		"inward_scroll": 2.2,
		"inner_mist": 0.28,
	})
	marker.add_child(rune_ring)
	var ring_mat := rune_ring.material_override as ShaderMaterial

	# 2. Vòng nạp bên trong lớn dần chạm viền ngoài khi đúng thời điểm phun
	var charge_fill := make_ground_ring_mesh(radius * 1.02, {
		"color_core": Color(1.0, 1.0, 0.94, 1.0),
		"color_edge": core_col,
		"alpha_strength": 1.15,
		"emission_boost": 2.4,
		"rot_speed": -5.0,
		"ring_radius": 0.86,
		"ring_width": 0.12,
		"swirl_arms": 6.0,
		"swirl_twist": 3.5,
		"inward_scroll": -2.4,
		"inner_mist": 0.52,
	})
	charge_fill.position.y = 0.02
	charge_fill.scale = Vector3(0.15, 1.0, 0.15)
	marker.add_child(charge_fill)

	var fade_refs: Dictionary = {"mats": [], "crater_mat": null}

	var tw := marker.create_tween()
	tw.tween_property(charge_fill, "scale", Vector3.ONE, maxf(delay, 0.05)).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func() -> void:
		if not is_instance_valid(marker) or not marker.is_inside_tree():
			return
		if is_instance_valid(charge_fill):
			charge_fill.visible = false

		# Đĩa nứt sàn tại chân cột lốc
		var crater_mi := MeshInstance3D.new()
		var cpl := PlaneMesh.new()
		cpl.size = Vector2(radius * 2.0, radius * 2.0)
		crater_mi.mesh = cpl
		crater_mi.position.y = 0.01
		crater_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var crater_mat := ShaderMaterial.new()
		crater_mat.shader = CRATER_SHADER
		crater_mat.set_shader_parameter("depth_strength", 0.65)
		crater_mat.set_shader_parameter("crack_reach", 0.88)
		crater_mat.set_shader_parameter("crack_arms", 8.0)
		crater_mat.set_shader_parameter("crack_width", 0.042)
		crater_mat.set_shader_parameter("glow_color", edge_col)
		crater_mat.set_shader_parameter("lava_core_color", core_col)
		crater_mat.set_shader_parameter("lava_hot_color", edge_col)
		crater_mat.set_shader_parameter("glow_strength", 1.8)
		crater_mat.set_shader_parameter("lava_amount", 0.65 if is_solar else 0.35)
		crater_mat.set_shader_parameter("fade_alpha", 1.0)
		crater_mat.set_shader_parameter("seed", fmod(absf(pos.x * 2.1 + pos.z * 1.3), 19.0) + 2.3)
		crater_mi.material_override = crater_mat
		marker.add_child(crater_mi)
		fade_refs["crater_mat"] = crater_mat

		# Phễu lõi sáng chói phun thẳng lên (edge_fade_u = ZERO để hiển thị đủ 360°)
		var inner_mat := WIND_VFX.create_wind_flow_material({
			"color_core": Color(1.0, 0.99, 0.92, 1.0),
			"color_edge": core_col,
			"alpha_strength": 1.70,
			"emission_boost": 3.4 if is_solar else 2.8,
			"scroll_speed": Vector2(2.8, -3.5),
			"noise_scale": Vector2(3.5, 4.5),
			"threshold": 0.09,
			"feather": 0.22,
			"edge_fade_u": Vector2.ZERO,
			"edge_fade_v": Vector2(0.06, 0.16),
		})
		var inner_funnel := MeshInstance3D.new()
		inner_funnel.mesh = WIND_VFX.build_vortex_funnel_mesh(6.8, radius * 0.42, radius * 0.78, 1.15, 28, 12, 1.4, 0.05)
		inner_funnel.material_override = inner_mat
		inner_funnel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		marker.add_child(inner_funnel)

		# Vỏ phễu bão cát / plasma xoáy bọc ngoài
		var outer_mat := WIND_VFX.create_wind_flow_material({
			"color_core": core_col,
			"color_edge": edge_col,
			"alpha_strength": 1.45,
			"emission_boost": 2.4 if is_solar else 2.0,
			"scroll_speed": Vector2(-3.4, -2.4),
			"noise_scale": Vector2(3.0, 3.8),
			"threshold": 0.11,
			"feather": 0.26,
			"edge_fade_u": Vector2.ZERO,
			"edge_fade_v": Vector2(0.08, 0.20),
			"flutter_amp": 0.045,
		})
		var outer_funnel := MeshInstance3D.new()
		outer_funnel.mesh = WIND_VFX.build_vortex_funnel_mesh(7.2, radius * 0.68, radius * 1.28, 1.35, 32, 14, 1.7, 0.08)
		outer_funnel.material_override = outer_mat
		outer_funnel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		marker.add_child(outer_funnel)

		# Cổ phễu đáy ôm sát sàn tạo chân lốc chắc chắn
		var base_mat := WIND_VFX.create_wind_flow_material({
			"color_core": core_col,
			"color_edge": edge_col,
			"alpha_strength": 1.50,
			"emission_boost": 2.4,
			"scroll_speed": Vector2(-4.2, -1.6),
			"noise_scale": Vector2(3.4, 2.8),
			"threshold": 0.10,
			"feather": 0.24,
			"edge_fade_u": Vector2.ZERO,
			"edge_fade_v": Vector2(0.08, 0.28),
		})
		var base_collar := MeshInstance3D.new()
		base_collar.mesh = WIND_VFX.build_vortex_funnel_mesh(1.15, radius * 0.55, radius * 1.35, 0.72, 28, 6, 1.2, 0.05)
		base_collar.material_override = base_mat
		base_collar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		marker.add_child(base_collar)

		# 3 dải lụa năng lượng xoắn ốc 3D nổi bật
		var ribbons := _build_helical_ribbons(6.6, radius * 0.52, radius * 1.22, 1.85, 3, 0.28, core_col, edge_col, is_solar)
		marker.add_child(ribbons)
		var ribbon_mat := ribbons.get_meta("ribbon_mat", null) as ShaderMaterial

		fade_refs["mats"] = [
			[inner_mat, 1.70],
			[outer_mat, 1.45],
			[base_mat, 1.50],
			[ribbon_mat, 1.65 if is_solar else 1.50],
		]

		inner_funnel.scale = Vector3(1.0, 0.15, 1.0)
		outer_funnel.scale = Vector3(1.0, 0.15, 1.0)
		ribbons.scale = Vector3(1.0, 0.15, 1.0)
		var pop := marker.create_tween().set_parallel()
		pop.tween_property(inner_funnel, "scale:y", 1.0, 0.14).set_ease(Tween.EASE_OUT)
		pop.tween_property(outer_funnel, "scale:y", 1.0, 0.16).set_ease(Tween.EASE_OUT)
		pop.tween_property(ribbons, "scale:y", 1.0, 0.16).set_ease(Tween.EASE_OUT)
		pop.tween_property(outer_funnel, "rotation:y", PI * 1.8, 0.62)
		pop.tween_property(ribbons, "rotation:y", -PI * 2.2, 0.62)

		spawn_spark_burst(marker, Vector3(0.0, 1.4, 0.0), edge_col, core_col, 14, radius * 1.05, 4.8, 0.52)
		if on_erupt.is_valid():
			on_erupt.call()
	)
	tw.tween_interval(0.56)
	tw.tween_method(func(a: float) -> void:
		if ring_mat != null:
			ring_mat.set_shader_parameter("alpha_strength", 1.45 * a)
		var c_mat := fade_refs.get("crater_mat", null) as ShaderMaterial
		if c_mat != null:
			c_mat.set_shader_parameter("fade_alpha", a)
		for pair in fade_refs.get("mats", []):
			var m := pair[0] as ShaderMaterial
			if m != null:
				m.set_shader_parameter("alpha_strength", float(pair[1]) * a)
		if is_instance_valid(marker):
			marker.scale = Vector3(lerpf(1.0, 0.25, 1.0 - a), lerpf(1.0, 1.22, 1.0 - a), lerpf(1.0, 0.25, 1.0 - a))
	, 1.0, 0.0, 0.26)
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
		"alpha_strength": 1.55,
		"emission_boost": 2.8,
		"scroll_speed": Vector2(4.2, -3.2),
		"noise_scale": Vector2(3.0, 3.6),
		"threshold": 0.10,
		"feather": 0.24,
		"edge_fade_u": Vector2.ZERO,
		"edge_fade_v": Vector2(0.08, 0.20),
	})
	var funnel := MeshInstance3D.new()
	funnel.mesh = WIND_VFX.build_vortex_funnel_mesh(4.2, 0.55, 1.85, 1.25, 24, 10, 1.6, 0.07)
	funnel.material_override = fmat
	funnel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	vfx.add_child(funnel)

	var imat := WIND_VFX.create_wind_flow_material({
		"color_core": Color(1.0, 1.0, 0.94, 1.0),
		"color_edge": core_col,
		"alpha_strength": 1.75,
		"emission_boost": 3.4,
		"scroll_speed": Vector2(-5.0, -3.6),
		"noise_scale": Vector2(3.4, 4.2),
		"threshold": 0.09,
		"feather": 0.22,
		"edge_fade_u": Vector2.ZERO,
		"edge_fade_v": Vector2(0.08, 0.18),
	})
	var inner_funnel := MeshInstance3D.new()
	inner_funnel.mesh = WIND_VFX.build_vortex_funnel_mesh(4.0, 0.28, 1.15, 1.15, 22, 8, 1.9, 0.04)
	inner_funnel.material_override = imat
	inner_funnel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	vfx.add_child(inner_funnel)

	var ring := make_ground_ring_mesh(2.4, {
		"color_core": core_col,
		"color_edge": edge_col,
		"alpha_strength": 1.45,
		"emission_boost": 2.6,
		"rot_speed": 6.0,
		"swirl_arms": 6.0,
		"inward_scroll": -2.8,
	})
	vfx.add_child(ring)
	var ring_mat := ring.material_override as ShaderMaterial
	spawn_spark_burst(vfx, Vector3(0.0, 1.5, 0.0), edge_col, core_col, 14, 2.1, 3.8, 0.45)

	var tw := vfx.create_tween()
	tw.tween_method(func(u: float) -> void:
		if not is_instance_valid(vfx):
			return
		funnel.rotation.y = u * TAU
		funnel.scale = Vector3(lerpf(1.15, 0.25, u), lerpf(0.85, 1.35, u), lerpf(1.15, 0.25, u))
		inner_funnel.rotation.y = -u * TAU * 1.2
		inner_funnel.scale = Vector3(lerpf(1.10, 0.20, u), lerpf(0.90, 1.40, u), lerpf(1.10, 0.20, u))
		fmat.set_shader_parameter("alpha_strength", 1.55 * (1.0 - u))
		imat.set_shader_parameter("alpha_strength", 1.75 * (1.0 - u))
		if ring_mat != null:
			ring_mat.set_shader_parameter("alpha_strength", 1.45 * (1.0 - u))
	, 0.0, 1.0, 0.45)
	tw.tween_callback(vfx.queue_free)
	return vfx


## Tia Quang Pháo từ `from` tới `to`: vật chặn đầu tiên. `cover` = cột che thật (người chơi nấp được). Tảng đá Búa, Trụ Hồi
## Máu, Cầu Cát, quái… không cản được Quang Pháo: tia đi xuyên qua. Vùng sáng trên sàn và sát thương đều hỏi hàm này.
static func supernova_ray(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3, exclude: Array[RID]) -> Dictionary:
	var ex := exclude.duplicate()
	for _i in 12:
		var q := PhysicsRayQueryParameters3D.create(from, to, 1)
		q.exclude = ex
		var res := space.intersect_ray(q)
		if res.is_empty():
			break
		var col := res.collider as Node
		var n := col
		while n != null:
			if n.is_in_group(&"solar_cover_pillar") or n.is_in_group(&"solar_cover_blocker"):
				return {"hit": true, "cover": true, "position": res.position}
			n = n.get_parent()
		if col is StaticBody3D and not (col.is_in_group(&"dragon_rock") or col.is_in_group(&"tail_hittable")):
			return {"hit": true, "cover": false, "position": res.position}      # tường phòng / rìa sân
		ex.append(res.rid)
	return {"hit": false, "cover": false, "position": to}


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
			var res := supernova_ray(space, ray_origin, hit_pos, exclude_rids)
			if res.hit:
				hit_pos = res.position
				dist_v = maxf(Vector2(hit_pos.x - origin.x, hit_pos.z - origin.z).length(), 0.5)
				is_pil = res.cover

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


## Luồng hạt cát vàng + mảnh đá vụn bay xuôi theo hướng gió Quạt khi 1 mảng trụ bị thổi tan
static func spawn_sand_blow_burst(
	host: Node,
	world_origin: Vector3,
	wind_dir: Vector3,
	is_final: bool = false
) -> void:
	if host == null or not is_instance_valid(host):
		return
	var holder := Node3D.new()
	holder.name = "SandBlowBurst"
	host.add_child(holder)
	holder.global_position = world_origin

	var dir := Vector3(wind_dir.x, 0.0, wind_dir.z)
	if dir.length_squared() < 0.001:
		dir = Vector3(0.8, 0.0, 0.6)
	dir = dir.normalized()
	var right := Vector3(-dir.z, 0.0, dir.x)

	var fleck := WIND_VFX.build_diamond_fleck_mesh(0.085, 0.30)
	var sand_mat := StandardMaterial3D.new()
	sand_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sand_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sand_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	sand_mat.albedo_color = S1_SAND_GOLD.lerp(S1_TURQUOISE, 0.28)

	var rock_mesh := BoxMesh.new()
	rock_mesh.size = Vector3(0.13, 0.10, 0.12)
	var rock_mat := StandardMaterial3D.new()
	rock_mat.albedo_color = Color(0.74, 0.56, 0.34, 1.0)
	rock_mat.roughness = 0.92

	var count := 20 if is_final else 13
	var life := 0.54 if is_final else 0.42
	for i in range(count):
		var mi := MeshInstance3D.new()
		var is_rock := (i % 4 == 0)
		mi.mesh = rock_mesh if is_rock else fleck
		mi.material_override = rock_mat if is_rock else sand_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(mi)

		var u := fmod(float(i) * 0.618033, 1.0)
		var v := fmod(float(i) * 0.381966, 1.0)
		var lat := (u - 0.5) * (2.6 if is_final else 1.7)
		var start_p := right * (lat * 0.35) + Vector3(0.0, (v - 0.5) * 0.45, 0.0)
		mi.position = start_p

		var fwd_dist := (2.6 if is_final else 1.9) + u * (2.0 if is_final else 1.4)
		var up_dist := (0.65 if is_rock else 0.95) + v * (1.35 if is_final else 0.95)
		var target := start_p + dir * fwd_dist + right * lat + Vector3(0.0, up_dist, 0.0)
		mi.rotation = Vector3(u * 2.0, atan2(dir.x, dir.z), v * 1.5)

		var tw := mi.create_tween().set_parallel()
		tw.tween_property(mi, "position", target, life).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		if is_rock:
			tw.tween_property(mi, "rotation", mi.rotation + Vector3(4.0, 3.2, -2.8), life)
		tw.tween_property(mi, "scale", Vector3.ZERO, life * 0.85).set_delay(life * 0.15)

	var cleanup := holder.create_tween()
	cleanup.tween_interval(life + 0.04)
	cleanup.tween_callback(holder.queue_free)


## Vòng bụi cát bung ngang sát sàn khi các mảng đá phía trên rơi sập xuống
static func spawn_stone_drop_dust(host: Node, ground_pos: Vector3) -> void:
	if host == null or not is_instance_valid(host):
		return
	var holder := Node3D.new()
	holder.name = "StoneDropDust"
	host.add_child(holder)
	holder.global_position = Vector3(ground_pos.x, 0.04, ground_pos.z)

	var ring := make_ground_ring_mesh(1.45, {
		"color_core": S1_SAND_GOLD,
		"color_edge": S1_TURQUOISE,
		"alpha_strength": 1.15,
		"emission_boost": 1.65,
		"rot_speed": 2.4,
		"ring_radius": 0.86,
		"ring_width": 0.14,
		"swirl_arms": 6.0,
		"swirl_twist": 2.0,
		"inward_scroll": -2.6,
		"inner_mist": 0.25,
	})
	ring.scale = Vector3(0.45, 1.0, 0.45)
	holder.add_child(ring)
	var ring_mat := ring.material_override as ShaderMaterial

	spawn_spark_burst(holder, Vector3(0.0, 0.18, 0.0), S1_SAND_GOLD, Color(0.95, 0.86, 0.62, 1.0), 8, 1.35, 0.55, 0.34)

	var tw := holder.create_tween()
	tw.tween_method(func(u: float) -> void:
		if not is_instance_valid(holder):
			return
		var scl := lerpf(0.45, 1.18, 1.0 - pow(1.0 - u, 2.0))
		ring.scale = Vector3(scl, 1.0, scl)
		if ring_mat != null:
			ring_mat.set_shader_parameter("alpha_strength", 1.15 * (1.0 - u))
	, 0.0, 1.0, 0.36)
	tw.tween_callback(holder.queue_free)


## Các hạt/thoi ánh sáng hồi máu xanh ngọc lục bảo & vàng cát bốc xoắn quanh Boss khi đang hồi HP
static func spawn_boss_heal_mote(host: Node, boss_pos: Vector3) -> void:
	if host == null or not is_instance_valid(host):
		return
	var holder := Node3D.new()
	holder.name = "BossHealMotes"
	host.add_child(holder)
	holder.global_position = boss_pos

	var fleck := WIND_VFX.build_diamond_fleck_mesh(0.095, 0.34)
	var rng_seed := fmod(float(Time.get_ticks_msec()) * 0.013, TAU)
	for i in range(3):
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mat.albedo_color = S1_HEAL_EMERALD if (i % 2 == 0) else S1_SAND_GOLD

		var mi := MeshInstance3D.new()
		mi.mesh = fleck
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(mi)

		var ang := rng_seed + float(i) * (TAU / 3.0)
		var r_start := 1.45 + 0.25 * float(i % 2)
		var r_end := 0.72
		var y_start := 0.25 + 0.35 * float(i)
		var y_end := 2.75 + 0.45 * float(i)
		mi.position = Vector3(cos(ang) * r_start, y_start, sin(ang) * r_start)

		var tw := mi.create_tween()
		tw.tween_method(func(u: float) -> void:
			if not is_instance_valid(mi):
				return
			var a := ang + u * 1.9
			var r := lerpf(r_start, r_end, u)
			var y := lerpf(y_start, y_end, u)
			mi.position = Vector3(cos(a) * r, y, sin(a) * r)
			mi.rotation.y = -a
			var fade := sin(clampf(u, 0.0, 1.0) * PI)
			mat.albedo_color.a = fade
			mi.scale = Vector3.ONE * (0.65 + 0.55 * fade)
		, 0.0, 1.0, 0.62)

	var cleanup := holder.create_tween()
	cleanup.tween_interval(0.66)
	cleanup.tween_callback(holder.queue_free)


static func smoothstep_f(edge0: float, edge1: float, x: float) -> float:
	var t := clampf((x - edge0) / maxf(edge1 - edge0, 0.0001), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)
