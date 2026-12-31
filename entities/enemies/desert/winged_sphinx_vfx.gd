class_name WingedSphinxVFX
extends RefCounted

## Bộ dựng hiệu ứng shader 3D cho Tinh Anh Hộ Mộ Map 2 Sa Mạc: Nhân Sư Có Cánh (Winged Sphinx).
## Tông màu đồng bộ tuyệt đối với model cánh tím-vàng & thẩm mỹ Sa Mạc (GL Compatibility — 60 FPS):
##   - Giai đoạn 1: Vàng Cát Hoàng Kim (Royal Gold) + Tím Thạch Anh (Amethyst Violet).
##   - Giai đoạn 2 (Cuồng Nộ <= 50% HP) & Quang Pháo 360°: Mặt Trời Trắng-Vàng rực + Viền Tím-Cam Plasma
##     (liên kết trực quan trực tiếp với Boss chính Pharaoh Khafra).

const BOSS_VFX := preload("res://entities/enemies/desert/pharaoh_boss_vfx.gd")
const WIND_VFX := preload("res://entities/player_3d/wind_vfx_helpers.gd")
const FxBatch := preload("res://components/perf/fx_batch.gd")
const DUST_SHADER: Shader = preload("res://assets/shaders/desert_dust_burst.gdshader")
const DUST_TEX: Texture2D = preload("res://assets/textures/desert/dust_smoke.png")

static var _dust_quad: QuadMesh

const ROYAL_GOLD := Color(1.0, 0.80, 0.30, 1.0)
const SAND_BRIGHT := Color(1.0, 0.94, 0.78, 1.0)
const AMETHYST_CORE := Color(0.86, 0.58, 1.0, 1.0)
const AMETHYST_DEEP := Color(0.50, 0.18, 0.88, 1.0)
const SOLAR_CORE := Color(1.0, 0.97, 0.80, 1.0)
const SOLAR_PLASMA := Color(1.0, 0.46, 0.10, 1.0)
const SOLAR_CRIMSON := Color(0.95, 0.22, 0.12, 1.0)
const WIND_CYAN := Color(0.42, 0.96, 1.0, 1.0)
const WIND_DEEP := Color(0.12, 0.62, 0.95, 1.0)
const WIND_WHITE := Color(0.94, 1.0, 1.0, 1.0)


## Nhát vả móng vuốt thẳng về phía trước: 3 vệt cung sắc lẹm vàng-tím + bụi cát mặt sàn + tia lửa
static func spawn_claw_slash_vfx(host: Node, origin: Vector3, fwd: Vector3, is_enraged: bool) -> void:
	if host == null or not is_instance_valid(host):
		return
	var dir := Vector3(fwd.x, 0.0, fwd.z)
	dir = dir.normalized() if dir.length_squared() > 0.001 else Vector3.FORWARD
	var yaw := atan2(dir.x, dir.z)

	var holder := Node3D.new()
	holder.name = "SphinxClawSlashVFX"
	host.add_child(holder)
	holder.global_position = Vector3(origin.x, origin.y + 0.12, origin.z)
	holder.rotation.y = yaw

	var core_col := SOLAR_CORE if is_enraged else SAND_BRIGHT
	var edge_col := SOLAR_PLASMA if is_enraged else AMETHYST_CORE
	var deep_col := SOLAR_CRIMSON if is_enraged else AMETHYST_DEEP

	# 3 vệt móng vuốt cong chém thẳng từ trên cao bổ xuống phía trước (khớp quỹ đạo Attack_ClawSwipe!)
	var offsets_x := [-0.46, 0.0, 0.46]
	var scales_v := [0.88, 1.08, 0.88]
	var mats: Array[ShaderMaterial] = []
	for i in range(3):
		var smat := WIND_VFX.create_wind_flow_material({
			"color_core": core_col,
			"color_edge": edge_col if i == 1 else deep_col,
			"alpha_strength": 1.85 if i == 1 else 1.45,
			"emission_boost": 3.4 if is_enraged else 2.7,
			"scroll_speed": Vector2(6.5, 0.6),
			"noise_scale": Vector2(2.2, 5.5),
			"threshold": 0.08,
			"feather": 0.18,
			"edge_fade_u": Vector2(0.03, 0.18),
			"edge_fade_v": Vector2(0.10, 0.10),
			"flutter_amp": 0.02,
		})
		mats.append(smat)
		var arc := MeshInstance3D.new()
		arc.mesh = WIND_VFX.build_crescent_gust_mesh(78.0, 2.35 * scales_v[i], 1.75 * scales_v[i], 0.55, 0.14, 22, 4)
		arc.material_override = smat
		# Dựng đứng mặt cung dọc theo trục tiến (+Z) để thành vết cào chém bổ xuống!
		arc.position = Vector3(offsets_x[i] + 0.35, 1.25, 1.45)
		arc.rotation = Vector3(deg_to_rad(14.0), 0.0, deg_to_rad(90.0 + (i - 1) * 9.0))
		arc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(arc)

	# Quầng chạm đất lúc chân dậm cào mặt cát
	var ground_ring := BOSS_VFX.make_ground_ring_mesh(2.6, {
		"color_core": ROYAL_GOLD,
		"color_edge": edge_col,
		"alpha_strength": 1.35,
		"emission_boost": 2.4,
		"rot_speed": 4.2,
		"ring_radius": 0.80,
		"ring_width": 0.14,
		"swirl_arms": 6.0,
		"swirl_twist": 2.2,
		"inward_scroll": -3.2,
		"inner_mist": 0.20,
	})
	ground_ring.position = Vector3(0.35, 0.05, 2.85)
	ground_ring.scale = Vector3(0.35, 1.0, 0.35)
	holder.add_child(ground_ring)
	var rmat := ground_ring.material_override as ShaderMaterial

	BOSS_VFX.spawn_spark_burst(holder, Vector3(0.35, 0.55, 2.85), edge_col, core_col, 10, 2.2, 1.6, 0.36)
	_spawn_sand_puff(host, origin + dir * 2.85 + Vector3(0.0, 0.08, 0.0), 1.5, dir * 3.8 + Vector3(0.0, 0.6, 0.0), 0.55)

	var tw := holder.create_tween()
	tw.tween_method(func(u: float) -> void:
		if not is_instance_valid(holder):
			return
		var ease_out := 1.0 - pow(1.0 - u, 2.2)
		var fade := 1.0 - BOSS_VFX.smoothstep_f(0.45, 1.0, u)
		for idx in range(mats.size()):
			var base_a := 1.85 if idx == 1 else 1.45
			mats[idx].set_shader_parameter("alpha_strength", base_a * fade)
		holder.position = Vector3(origin.x, origin.y + 0.12, origin.z) + dir * (ease_out * 1.45)
		var rs := lerpf(0.35, 1.25, ease_out)
		ground_ring.scale = Vector3(rs, 1.0, rs)
		if rmat != null:
			rmat.set_shader_parameter("alpha_strength", 1.35 * fade)
	, 0.0, 1.0, 0.36)
	tw.tween_callback(holder.queue_free)


## Vòng báo điểm rơi đòn Vồ (Attack_Pounce) — xoáy cát vàng-tím xoay nhanh, rõ mép tầm nổ
static func create_pounce_target_ring(radius: float, is_enraged: bool) -> MeshInstance3D:
	var mi := BOSS_VFX.make_ground_ring_mesh(radius, {
		"color_core": SOLAR_CORE if is_enraged else ROYAL_GOLD,
		"color_edge": SOLAR_CRIMSON if is_enraged else AMETHYST_CORE,
		"alpha_strength": 1.25,
		"emission_boost": 2.4,
		"rot_speed": 4.0,
		"ring_radius": 0.90,
		"ring_width": 0.075,
		"swirl_arms": 8.0,
		"swirl_twist": 3.5,
		"inward_scroll": 2.6,
		"inner_mist": 0.34,
		"pulse_repeat": 2.2,
	})
	mi.name = "SphinxPounceTargetRing"
	mi.top_level = true
	mi.visible = false
	return mi


## Chấn động dậm đất khi Nhân Sư đáp từ cú Nhảy Vồ (vết nứt hố cát + vòm xung kích + 6 cụm bụi cát)
static func spawn_pounce_slam_vfx(host: Node, center: Vector3, radius: float, is_enraged: bool) -> void:
	if host == null or not is_instance_valid(host):
		return
	var holder := Node3D.new()
	holder.name = "SphinxPounceSlamVFX"
	host.add_child(holder)
	holder.global_position = Vector3(center.x, center.y + 0.05, center.z)

	var core_col := SOLAR_CORE if is_enraged else ROYAL_GOLD
	var edge_col := SOLAR_PLASMA if is_enraged else AMETHYST_CORE
	var deep_col := SOLAR_CRIMSON if is_enraged else AMETHYST_DEEP

	# 1. Vết nứt địa chấn trên nền cát (ground_crater.gdshader)
	var crater := MeshInstance3D.new()
	var cplane := PlaneMesh.new()
	cplane.size = Vector2(radius * 2.2, radius * 2.2)
	crater.mesh = cplane
	var cmat := ShaderMaterial.new()
	cmat.shader = BOSS_VFX.CRATER_SHADER
	cmat.set_shader_parameter("crack_color", edge_col)
	cmat.set_shader_parameter("glow_color", core_col)
	cmat.set_shader_parameter("fade_alpha", 1.0)
	crater.material_override = cmat
	crater.position = Vector3(0.0, 0.03, 0.0)
	crater.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(crater)

	# 2. Vòm sóng xung kích bán cầu 3D (ultimate_aoe_dome.gdshader)
	var dome := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 24
	sm.rings = 12
	dome.mesh = sm
	var dmat := BOSS_VFX.make_dome_material(edge_col, core_col, 0.92)
	dome.material_override = dmat
	dome.scale = Vector3(0.4, 0.25, 0.4)
	dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(dome)

	# 3. Vòng sóng sàn bung ngang nhanh
	var ring := BOSS_VFX.make_ground_ring_mesh(radius * 1.12, {
		"color_core": core_col,
		"color_edge": deep_col,
		"alpha_strength": 1.65,
		"emission_boost": 2.8,
		"rot_speed": 3.2,
		"ring_radius": 0.88,
		"ring_width": 0.13,
		"swirl_arms": 8.0,
		"swirl_twist": 2.6,
		"inward_scroll": -3.8,
		"inner_mist": 0.24,
	})
	ring.position = Vector3(0.0, 0.07, 0.0)
	ring.scale = Vector3(0.22, 1.0, 0.22)
	holder.add_child(ring)
	var rmat := ring.material_override as ShaderMaterial

	# 4. Bụi cát 6 hướng + mảnh đá vỡ + tia lửa vàng-tím
	for i in range(6):
		var a := TAU * float(i) / 6.0
		var d := Vector3(cos(a), 0.0, sin(a))
		_spawn_sand_puff(host, center + d * (radius * 0.42) + Vector3(0.0, 0.06, 0.0), 1.65, d * 4.5 + Vector3(0.0, 0.8, 0.0), 0.72)
	BOSS_VFX.spawn_spark_burst(holder, Vector3(0.0, 0.35, 0.0), edge_col, core_col, 16, radius * 0.92, 2.8, 0.55)
	if host.is_inside_tree():
		FxBatch.of(host).burst(center + Vector3(0.0, 0.45, 0.0), ROYAL_GOLD, 12, 0.16)

	var tw := holder.create_tween()
	tw.tween_method(func(u: float) -> void:
		if not is_instance_valid(holder):
			return
		var eo := 1.0 - pow(1.0 - u, 2.4)
		var r_cur := lerpf(0.4, radius * 1.04, eo)
		dome.scale = Vector3(r_cur, lerpf(0.3, radius * 0.52, eo), r_cur)
		dmat.set_shader_parameter("fade_alpha", 0.92 * (1.0 - BOSS_VFX.smoothstep_f(0.25, 0.82, u)))
		var rs := lerpf(0.22, 1.15, eo)
		ring.scale = Vector3(rs, 1.0, rs)
		if rmat != null:
			rmat.set_shader_parameter("alpha_strength", 1.65 * (1.0 - BOSS_VFX.smoothstep_f(0.30, 0.88, u)))
		cmat.set_shader_parameter("fade_alpha", 1.0 - BOSS_VFX.smoothstep_f(0.55, 1.0, u))
	, 0.0, 1.0, 0.92)
	tw.tween_callback(holder.queue_free)


## Luồng gió xoáy bung ra từ 2 đầu cánh ngay khoảnh khắc Nhân Sư đập cánh phóng Sóng Cát!
static func spawn_wing_gust_burst(host: Node, origin: Vector3, fwd: Vector3, is_enraged: bool) -> void:
	if host == null or not is_instance_valid(host):
		return
	var dir := Vector3(fwd.x, 0.0, fwd.z)
	dir = dir.normalized() if dir.length_squared() > 0.001 else Vector3.FORWARD
	var yaw := atan2(dir.x, dir.z)

	var holder := Node3D.new()
	holder.name = "SphinxWingGustBurst"
	host.add_child(holder)
	holder.global_position = origin
	holder.rotation.y = yaw

	var core_col := SOLAR_CORE if is_enraged else SAND_BRIGHT
	var edge_col := SOLAR_PLASMA if is_enraged else AMETHYST_CORE

	var mats: Array[ShaderMaterial] = []
	for side in [-1.0, 1.0]:
		var mat := WIND_VFX.create_wind_flow_material({
			"color_core": core_col,
			"color_edge": edge_col,
			"alpha_strength": 1.65,
			"emission_boost": 3.0 if is_enraged else 2.5,
			"scroll_speed": Vector2(6.0, 0.5),
			"noise_scale": Vector2(2.6, 5.2),
			"threshold": 0.08,
			"feather": 0.18,
			"edge_fade_u": Vector2(0.03, 0.18),
			"edge_fade_v": Vector2(0.10, 0.10),
			"flutter_amp": 0.04,
		})
		mats.append(mat)
		var mi := MeshInstance3D.new()
		mi.mesh = WIND_VFX.build_crescent_gust_mesh(76.0, 2.6, 1.9, 1.15, 0.35, 22, 4)
		mi.material_override = mat
		mi.position = Vector3(side * 1.15, 1.45, 1.25)
		mi.rotation = Vector3(0.0, side * -0.28, side * 0.25)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(mi)

	_spawn_sand_puff(host, origin + dir * 2.1 + Vector3(0.0, 0.1, 0.0), 2.0, dir * 6.5 + Vector3(0.0, 0.5, 0.0), 0.65)
	BOSS_VFX.spawn_spark_burst(holder, Vector3(0.0, 1.5, 1.8), edge_col, core_col, 12, 2.8, 1.8, 0.42)

	var tw := holder.create_tween()
	tw.tween_method(func(u: float) -> void:
		if not is_instance_valid(holder):
			return
		var eo := 1.0 - pow(1.0 - u, 2.0)
		holder.scale = Vector3(lerpf(0.75, 1.45, eo), lerpf(0.95, 0.72, eo), lerpf(0.75, 1.55, eo))
		holder.position = origin + dir * (eo * 2.6)
		var fade := 1.0 - BOSS_VFX.smoothstep_f(0.35, 1.0, u)
		for m in mats:
			m.set_shader_parameter("alpha_strength", 1.65 * fade)
	, 0.0, 1.0, 0.38)
	tw.tween_callback(holder.queue_free)


## Sóng Lưỡi Liềm Bão Cát Cánh Nhân Sư (Vàng Cát + Viền Tím Thạch Anh ở P1 / Rực Mặt Trời ở P2)
static func build_sphinx_sand_wave(is_enraged: bool) -> Node3D:
	var holder := Node3D.new()
	holder.name = "SphinxCrescentSandWave"

	var core_col := SOLAR_CORE if is_enraged else SAND_BRIGHT
	var edge_col := SOLAR_PLASMA if is_enraged else ROYAL_GOLD
	var crest_edge := AMETHYST_CORE if not is_enraged else Color(1.0, 0.72, 0.25, 1.0)
	var ground_edge := AMETHYST_DEEP if not is_enraged else SOLAR_CRIMSON

	var main_alpha := 1.70 if is_enraged else 1.58
	var crest_alpha := 1.95 if is_enraged else 1.82
	var ground_alpha := 1.40 if is_enraged else 1.28

	# 1. Thân sóng cát lưỡi liềm 3D
	var main_mat := WIND_VFX.create_wind_flow_material({
		"color_core": core_col,
		"color_edge": edge_col,
		"alpha_strength": main_alpha,
		"emission_boost": 3.1 if is_enraged else 2.5,
		"scroll_speed": Vector2(4.6, 0.45) if is_enraged else Vector2(3.8, 0.35),
		"noise_scale": Vector2(2.4, 6.4),
		"threshold": 0.08,
		"feather": 0.18,
		"edge_fade_u": Vector2(0.03, 0.16),
		"edge_fade_v": Vector2(0.08, 0.08),
		"flutter_amp": 0.05,
		"flutter_freq": 8.5,
	})
	var main_mi := MeshInstance3D.new()
	main_mi.mesh = WIND_VFX.build_crescent_gust_mesh(72.0, 1.72, 1.25, 1.22, 0.56, 24, 5)
	main_mi.material_override = main_mat
	main_mi.position = Vector3(0.0, -0.04, 1.15)
	main_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(main_mi)

	# 2. Sống năng lượng tím-vàng rực trên đỉnh báo độ cao nhảy qua
	var crest_mat := WIND_VFX.create_wind_flow_material({
		"color_core": Color(1.0, 1.0, 0.96, 1.0),
		"color_edge": crest_edge,
		"alpha_strength": crest_alpha,
		"emission_boost": 3.5 if is_enraged else 2.9,
		"scroll_speed": Vector2(5.4, 0.25),
		"noise_scale": Vector2(2.0, 5.2),
		"threshold": 0.09,
		"feather": 0.18,
		"edge_fade_u": Vector2(0.02, 0.22),
		"edge_fade_v": Vector2(0.08, 0.08),
		"flutter_amp": 0.025,
	})
	var crest_mi := MeshInstance3D.new()
	crest_mi.mesh = WIND_VFX.build_crescent_gust_mesh(70.0, 1.66, 1.18, 0.72, 0.74, 22, 4)
	crest_mi.material_override = crest_mat
	crest_mi.position = Vector3(0.0, 0.10, 1.15)
	crest_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(crest_mi)

	# 3. Cung trượt sát mặt sàn
	var ground_mat := WIND_VFX.create_wind_flow_material({
		"color_core": ROYAL_GOLD,
		"color_edge": ground_edge,
		"alpha_strength": ground_alpha,
		"emission_boost": 2.8 if is_enraged else 2.3,
		"scroll_speed": Vector2(4.2, 0.2),
		"noise_scale": Vector2(2.2, 6.0),
		"threshold": 0.08,
		"feather": 0.18,
		"edge_fade_u": Vector2(0.03, 0.18),
		"edge_fade_v": Vector2(0.08, 0.08),
		"flutter_amp": 0.0,
	})
	var ground_mi := MeshInstance3D.new()
	ground_mi.mesh = WIND_VFX.build_crescent_gust_mesh(74.0, 1.76, 1.30, 0.62, 0.04, 22, 4)
	ground_mi.material_override = ground_mat
	ground_mi.position = Vector3(0.0, -0.22, 1.20)
	ground_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(ground_mi)

	# 4. Các thoi cát sáng cuốn theo sống sóng
	var fleck_mesh := WIND_VFX.build_diamond_fleck_mesh(0.09, 0.36)
	var fleck_mat := StandardMaterial3D.new()
	fleck_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fleck_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fleck_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	fleck_mat.albedo_color = crest_edge
	for ang_deg in [-48.0, -24.0, 0.0, 24.0, 48.0]:
		var fmi := MeshInstance3D.new()
		fmi.mesh = fleck_mesh
		fmi.material_override = fleck_mat
		var rad := deg_to_rad(float(ang_deg))
		fmi.position = Vector3(sin(rad) * 1.56, 0.26, 1.15 + (cos(rad) - 1.0) * 1.18 - 0.18)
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


## Bùng nổ chuyển Giai đoạn 2 (Cuồng Nộ <= 50% HP): cột hào quang tím-vàng + sóng xung kích
static func spawn_phase2_enrage_burst(host: Node, origin: Vector3) -> void:
	if host == null or not is_instance_valid(host):
		return
	var holder := Node3D.new()
	holder.name = "SphinxEnrageBurst"
	host.add_child(holder)
	holder.global_position = origin

	var ki := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 2.6
	cm.bottom_radius = 1.6
	cm.height = 6.5
	cm.radial_segments = 24
	cm.cap_top = false
	cm.cap_bottom = false
	ki.mesh = cm
	var kmat := BOSS_VFX.make_ki_aura_material(SOLAR_CORE, AMETHYST_CORE, 0.95, 5.2)
	ki.material_override = kmat
	ki.position = Vector3(0.0, 3.25, 0.0)
	ki.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(ki)

	var dome := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 24
	sm.rings = 12
	dome.mesh = sm
	var dmat := BOSS_VFX.make_dome_material(AMETHYST_CORE, SOLAR_CORE, 0.95)
	dome.material_override = dmat
	dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(dome)

	BOSS_VFX.spawn_spark_burst(holder, Vector3(0.0, 2.0, 0.0), AMETHYST_CORE, SOLAR_CORE, 20, 4.5, 4.2, 0.72)

	var tw := holder.create_tween()
	tw.tween_method(func(u: float) -> void:
		if not is_instance_valid(holder):
			return
		var eo := 1.0 - pow(1.0 - u, 2.2)
		var r := lerpf(0.6, 7.2, eo)
		dome.scale = Vector3(r, r * 0.65, r)
		dmat.set_shader_parameter("fade_alpha", 0.95 * (1.0 - BOSS_VFX.smoothstep_f(0.25, 1.0, u)))
		ki.scale = Vector3(lerpf(0.7, 1.45, eo), lerpf(0.8, 1.2, eo), lerpf(0.7, 1.45, eo))
		kmat.set_shader_parameter("alpha_strength", 0.95 * (1.0 - BOSS_VFX.smoothstep_f(0.45, 1.0, u)))
	, 0.0, 1.0, 0.85)
	tw.tween_callback(holder.queue_free)


## Phản hồi thị giác tích cực khi Foxy nấp sau Cột Đá chắn thành công Quang Pháo 360°!
static func spawn_pillar_block_feedback(host: Node, player_pos: Vector3) -> void:
	if host == null or not is_instance_valid(host):
		return
	var holder := Node3D.new()
	holder.name = "PillarCoverSafeFeedback"
	host.add_child(holder)
	holder.global_position = Vector3(player_pos.x, player_pos.y + 0.1, player_pos.z)

	var ring := BOSS_VFX.make_ground_ring_mesh(1.85, {
		"color_core": Color(0.55, 1.0, 0.92, 1.0),
		"color_edge": ROYAL_GOLD,
		"alpha_strength": 1.45,
		"emission_boost": 2.4,
		"rot_speed": 3.5,
		"ring_radius": 0.85,
		"ring_width": 0.12,
		"swirl_arms": 6.0,
		"swirl_twist": 2.0,
		"inward_scroll": -2.2,
		"inner_mist": 0.18,
	})
	holder.add_child(ring)
	var rmat := ring.material_override as ShaderMaterial
	BOSS_VFX.spawn_spark_burst(holder, Vector3(0.0, 1.0, 0.0), Color(0.45, 1.0, 0.90), ROYAL_GOLD, 10, 1.4, 2.2, 0.55)

	var tw := holder.create_tween()
	tw.tween_method(func(u: float) -> void:
		if not is_instance_valid(holder):
			return
		var s := lerpf(0.6, 1.25, 1.0 - pow(1.0 - u, 2.0))
		ring.scale = Vector3(s, 1.0, s)
		if rmat != null:
			rmat.set_shader_parameter("alpha_strength", 1.45 * (1.0 - u))
	, 0.0, 1.0, 0.60)
	tw.tween_callback(holder.queue_free)


## Vòng xoáy cát tím-vàng khi Nhân Sư dịch chuyển về tâm sân tụ Quang Pháo
static func spawn_blink_sand_vortex(host: Node, origin: Vector3, is_enraged: bool) -> void:
	if host == null or not is_instance_valid(host):
		return
	var vfx := BOSS_VFX.spawn_blink_vortex(host, origin, is_enraged)
	if vfx != null and not is_enraged:
		BOSS_VFX.spawn_spark_burst(vfx, Vector3(0.0, 1.6, 0.0), AMETHYST_CORE, ROYAL_GOLD, 10, 2.2, 3.2, 0.42)


## Đổi toàn bộ shader của lưỡi Sóng Cát sang Xanh Ngọc Gió khi bị Quạt phản ngược!
static func tint_sand_wave_reflected(wave_visual: Node3D) -> void:
	if wave_visual == null or not is_instance_valid(wave_visual):
		return
	var main_mat := wave_visual.get_meta("main_mat", null) as ShaderMaterial
	var crest_mat := wave_visual.get_meta("crest_mat", null) as ShaderMaterial
	var ground_mat := wave_visual.get_meta("ground_mat", null) as ShaderMaterial
	var fleck_mat := wave_visual.get_meta("fleck_mat", null) as StandardMaterial3D
	if main_mat != null:
		main_mat.set_shader_parameter("color_core", WIND_WHITE)
		main_mat.set_shader_parameter("color_edge", WIND_CYAN)
		main_mat.set_shader_parameter("emission_boost", 3.6)
	if crest_mat != null:
		crest_mat.set_shader_parameter("color_core", Color(1.0, 1.0, 1.0, 1.0))
		crest_mat.set_shader_parameter("color_edge", WIND_DEEP)
		crest_mat.set_shader_parameter("emission_boost", 4.0)
	if ground_mat != null:
		ground_mat.set_shader_parameter("color_core", WIND_CYAN)
		ground_mat.set_shader_parameter("color_edge", WIND_DEEP)
		ground_mat.set_shader_parameter("emission_boost", 3.1)
	if fleck_mat != null:
		fleck_mat.albedo_color = WIND_CYAN


## Hiệu ứng ngay khoảnh khắc Quạt đánh bật ngược ("PHẢN GIÓ!") hoặc chém tan ("CHÉM TAN!") Sóng Cát
static func spawn_wave_deflect_vfx(host: Node, at: Vector3, dir: Vector3, is_perfect: bool) -> void:
	if host == null or not is_instance_valid(host):
		return
	var d := Vector3(dir.x, 0.0, dir.z)
	d = d.normalized() if d.length_squared() > 0.001 else Vector3.FORWARD
	var holder := Node3D.new()
	holder.name = "SphinxWaveDeflectVFX"
	host.add_child(holder)
	holder.global_position = at

	var ring := BOSS_VFX.make_ground_ring_mesh(2.1 if is_perfect else 1.55, {
		"color_core": WIND_WHITE if is_perfect else WIND_CYAN,
		"color_edge": WIND_CYAN if is_perfect else ROYAL_GOLD,
		"alpha_strength": 1.65 if is_perfect else 1.15,
		"emission_boost": 3.2 if is_perfect else 2.2,
		"rot_speed": 6.5,
		"ring_radius": 0.84,
		"ring_width": 0.14,
		"swirl_arms": 6.0,
		"swirl_twist": 3.0,
		"inward_scroll": -3.8,
		"inner_mist": 0.22,
	})
	ring.position = Vector3(0.0, 0.55, 0.0)
	ring.rotation = Vector3(deg_to_rad(90.0), atan2(d.x, d.z), 0.0)
	ring.scale = Vector3(0.32, 1.0, 0.32)
	holder.add_child(ring)
	var rmat := ring.material_override as ShaderMaterial

	BOSS_VFX.spawn_spark_burst(holder, Vector3(0.0, 0.45, 0.0), WIND_CYAN, WIND_WHITE, 14 if is_perfect else 8, 2.4 if is_perfect else 1.6, 1.8, 0.34)
	_spawn_sand_puff(host, Vector3(at.x, maxf(at.y - 0.25, 0.08), at.z), 1.35 if is_perfect else 1.0, d * 4.5 + Vector3(0.0, 0.5, 0.0), 0.42)

	var tw := holder.create_tween()
	tw.tween_method(func(u: float) -> void:
		if not is_instance_valid(holder):
			return
		var eo := 1.0 - pow(1.0 - u, 2.2)
		var s := lerpf(0.32, 1.28 if is_perfect else 1.05, eo)
		ring.scale = Vector3(s, 1.0, s)
		if rmat != null:
			rmat.set_shader_parameter("alpha_strength", (1.65 if is_perfect else 1.15) * (1.0 - u))
	, 0.0, 1.0, 0.32)
	tw.tween_callback(holder.queue_free)


## Vụ nổ gió xanh ngọc khi Sóng Cát bị Quạt phản đập ngược vào người Nhân Sư!
static func spawn_reflected_wave_impact_vfx(host: Node, at: Vector3) -> void:
	if host == null or not is_instance_valid(host):
		return
	var holder := Node3D.new()
	holder.name = "SphinxReflectedImpactVFX"
	host.add_child(holder)
	holder.global_position = at

	var dome := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 20
	sm.rings = 10
	dome.mesh = sm
	var dmat := BOSS_VFX.make_dome_material(WIND_CYAN, WIND_WHITE, 0.92)
	dome.material_override = dmat
	dome.position = Vector3(0.0, 1.35, 0.0)
	dome.scale = Vector3(0.5, 0.5, 0.5)
	dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(dome)

	var ring := BOSS_VFX.make_ground_ring_mesh(3.6, {
		"color_core": WIND_WHITE,
		"color_edge": WIND_CYAN,
		"alpha_strength": 1.6,
		"emission_boost": 3.0,
		"rot_speed": -5.2,
		"ring_radius": 0.86,
		"ring_width": 0.13,
		"swirl_arms": 8.0,
		"swirl_twist": 3.2,
		"inward_scroll": -4.0,
		"inner_mist": 0.20,
	})
	ring.position = Vector3(0.0, 0.12, 0.0)
	ring.scale = Vector3(0.28, 1.0, 0.28)
	holder.add_child(ring)
	var rmat := ring.material_override as ShaderMaterial

	BOSS_VFX.spawn_spark_burst(holder, Vector3(0.0, 1.5, 0.0), WIND_CYAN, ROYAL_GOLD, 18, 3.6, 2.8, 0.50)

	var tw := holder.create_tween()
	tw.tween_method(func(u: float) -> void:
		if not is_instance_valid(holder):
			return
		var eo := 1.0 - pow(1.0 - u, 2.4)
		var r := lerpf(0.5, 3.4, eo)
		dome.scale = Vector3(r, r * 0.85, r)
		dmat.set_shader_parameter("fade_alpha", 0.92 * (1.0 - BOSS_VFX.smoothstep_f(0.2, 1.0, u)))
		var rs := lerpf(0.28, 1.18, eo)
		ring.scale = Vector3(rs, 1.0, rs)
		if rmat != null:
			rmat.set_shader_parameter("alpha_strength", 1.6 * (1.0 - u))
	, 0.0, 1.0, 0.48)
	tw.tween_callback(holder.queue_free)


## Lớp Giáp Bão Cát Hộ Thân Phase 2 xoay quanh thân Nhân Sư (Quạt thổi tan để phá giáp + choáng!)
static func create_sand_shroud_vfx() -> Node3D:
	var holder := Node3D.new()
	holder.name = "SphinxSandShroudVFX"

	var cyl := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 2.35
	cm.bottom_radius = 1.95
	cm.height = 3.2
	cm.radial_segments = 24
	cm.cap_top = false
	cm.cap_bottom = false
	cyl.mesh = cm
	var cmat := BOSS_VFX.make_ki_aura_material(ROYAL_GOLD, AMETHYST_CORE, 0.72, 4.2)
	cyl.material_override = cmat
	cyl.position = Vector3(0.0, 1.65, 0.0)
	cyl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(cyl)

	var ring := BOSS_VFX.make_ground_ring_mesh(2.95, {
		"color_core": ROYAL_GOLD,
		"color_edge": SOLAR_PLASMA,
		"alpha_strength": 1.15,
		"emission_boost": 2.3,
		"rot_speed": -4.6,
		"ring_radius": 0.90,
		"ring_width": 0.11,
		"swirl_arms": 8.0,
		"swirl_twist": 4.2,
		"inward_scroll": 2.8,
		"inner_mist": 0.25,
	})
	ring.position = Vector3(0.0, 0.12, 0.0)
	holder.add_child(ring)

	holder.set_meta("cyl_mat", cmat)
	holder.set_meta("ring_mesh", ring)
	holder.visible = false
	return holder


## Bùng nổ "TAN BÃO!" khi Quạt thổi vỡ Lớp Giáp Bão Cát Phase 2 của Nhân Sư
static func spawn_sand_shroud_break_vfx(host: Node, origin: Vector3) -> void:
	if host == null or not is_instance_valid(host):
		return
	var holder := Node3D.new()
	holder.name = "SphinxSandShroudBreakVFX"
	host.add_child(holder)
	holder.global_position = origin

	var dome := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 24
	sm.rings = 12
	dome.mesh = sm
	var dmat := BOSS_VFX.make_dome_material(WIND_CYAN, WIND_WHITE, 0.96)
	dome.material_override = dmat
	dome.position = Vector3(0.0, 1.5, 0.0)
	dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(dome)

	var ring := BOSS_VFX.make_ground_ring_mesh(5.2, {
		"color_core": WIND_WHITE,
		"color_edge": WIND_CYAN,
		"alpha_strength": 1.8,
		"emission_boost": 3.4,
		"rot_speed": 5.8,
		"ring_radius": 0.88,
		"ring_width": 0.13,
		"swirl_arms": 10.0,
		"swirl_twist": 3.8,
		"inward_scroll": -4.6,
		"inner_mist": 0.24,
	})
	ring.position = Vector3(0.0, 0.10, 0.0)
	ring.scale = Vector3(0.30, 1.0, 0.30)
	holder.add_child(ring)
	var rmat := ring.material_override as ShaderMaterial

	for i in range(6):
		var a := TAU * float(i) / 6.0
		var d := Vector3(cos(a), 0.0, sin(a))
		_spawn_sand_puff(host, origin + d * 1.6 + Vector3(0.0, 0.5, 0.0), 1.5, d * 6.5 + Vector3(0.0, 1.2, 0.0), 0.62)
	BOSS_VFX.spawn_spark_burst(holder, Vector3(0.0, 1.7, 0.0), WIND_CYAN, ROYAL_GOLD, 22, 4.8, 3.6, 0.64)

	var tw := holder.create_tween()
	tw.tween_method(func(u: float) -> void:
		if not is_instance_valid(holder):
			return
		var eo := 1.0 - pow(1.0 - u, 2.3)
		var r := lerpf(0.8, 5.4, eo)
		dome.scale = Vector3(r, r * 0.72, r)
		dmat.set_shader_parameter("fade_alpha", 0.96 * (1.0 - BOSS_VFX.smoothstep_f(0.22, 1.0, u)))
		var rs := lerpf(0.30, 1.25, eo)
		ring.scale = Vector3(rs, 1.0, rs)
		if rmat != null:
			rmat.set_shader_parameter("alpha_strength", 1.8 * (1.0 - u))
	, 0.0, 1.0, 0.62)
	tw.tween_callback(holder.queue_free)


## Hiệu ứng "LỆCH CÁNH!" khi Gió Nặng Quạt quật ngã Nhân Sư đang bay trên không ở đòn Vồ (Attack_Pounce)
static func spawn_air_interrupt_vfx(host: Node, origin: Vector3) -> void:
	if host == null or not is_instance_valid(host):
		return
	var holder := Node3D.new()
	holder.name = "SphinxAirInterruptVFX"
	host.add_child(holder)
	holder.global_position = origin + Vector3(0.0, 1.5, 0.0)

	var mats: Array[ShaderMaterial] = []
	for idx in range(2):
		var m := WIND_VFX.create_wind_flow_material({
			"color_core": WIND_WHITE,
			"color_edge": WIND_CYAN if idx == 0 else AMETHYST_CORE,
			"alpha_strength": 1.8,
			"emission_boost": 3.4,
			"scroll_speed": Vector2(7.0, 0.5),
			"noise_scale": Vector2(2.4, 5.2),
			"threshold": 0.08,
			"feather": 0.18,
			"edge_fade_u": Vector2(0.03, 0.18),
			"edge_fade_v": Vector2(0.10, 0.10),
		})
		mats.append(m)
		var arc := MeshInstance3D.new()
		arc.mesh = WIND_VFX.build_crescent_gust_mesh(110.0, 2.8, 2.0, 0.9, 0.2, 24, 4)
		arc.material_override = m
		arc.rotation = Vector3(deg_to_rad(25.0 if idx == 0 else -25.0), float(idx) * PI, deg_to_rad(32.0 if idx == 0 else -32.0))
		arc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(arc)

	BOSS_VFX.spawn_spark_burst(holder, Vector3.ZERO, WIND_CYAN, AMETHYST_CORE, 20, 4.2, 3.2, 0.58)
	_spawn_sand_puff(host, Vector3(origin.x, 0.08, origin.z), 1.9, Vector3(0.0, 0.9, 0.0), 0.55)

	var tw := holder.create_tween()
	tw.tween_method(func(u: float) -> void:
		if not is_instance_valid(holder):
			return
		var eo := 1.0 - pow(1.0 - u, 2.2)
		holder.scale = Vector3.ONE * lerpf(0.65, 1.55, eo)
		holder.rotation.y = eo * 2.2
		var fade := 1.0 - BOSS_VFX.smoothstep_f(0.32, 1.0, u)
		for m in mats:
			m.set_shader_parameter("alpha_strength", 1.8 * fade)
	, 0.0, 1.0, 0.48)
	tw.tween_callback(holder.queue_free)


## Dải lụa gió xoắn ốc cho Gió Xoáy Nhân Sư (dựng 1 lần & cache vào WIND_VFX)
static func _sphinx_tornado_ribbon_mesh(i: int, phase: float) -> ArrayMesh:
	var key := "sphinx_tornado_ribbon|%d" % i
	var kept := WIND_VFX.cached(key)
	if kept != null:
		return kept
	var pts := PackedVector3Array()
	var widths := PackedFloat32Array()
	var sides := PackedVector3Array()
	var steps := 24
	var r_bias := 0.10 + float(i % 2) * 0.16
	var turns := 1.35 + float(i % 2) * 0.30
	var top_h := 3.15 + float(i % 2) * 0.25
	for s in range(steps):
		var k := float(s) / float(steps - 1)
		var y := lerpf(0.08, top_h, k)
		var r := lerpf(0.24, 1.42, pow(k, 1.38)) + r_bias
		var ang := phase + k * TAU * turns
		var radial := Vector3(cos(ang), 0.0, sin(ang))
		pts.append(Vector3(radial.x * r, y, radial.z * r))
		sides.append(Vector3.UP * 0.88 + radial * 0.47)
		widths.append(lerpf(0.10, 0.22, sin(k * PI)))
	return WIND_VFX.keep(key, WIND_VFX.build_ribbon_mesh(pts, widths, sides, true))


## Gió Xoáy Nhân Sư (phong cách chiêu E FanTornado của Foxy, phối màu Vàng Cát - Tím Thạch Anh / Mặt Trời P2)
static func build_sphinx_sand_tornado(is_enraged: bool) -> Node3D:
	var holder := Node3D.new()
	holder.name = "SphinxSandTornadoVisual"

	var core_col := SOLAR_CORE if is_enraged else SAND_BRIGHT
	var edge_col := SOLAR_PLASMA if is_enraged else ROYAL_GOLD
	var deep_col := SOLAR_CRIMSON if is_enraged else AMETHYST_CORE

	var mats_list: Array = []

	# 1. Vòng gió hút sát mặt đất
	var ground_ring := MeshInstance3D.new()
	var rplane := PlaneMesh.new()
	rplane.size = Vector2(4.4, 4.4)
	ground_ring.mesh = rplane
	ground_ring.position = Vector3(0.0, 0.05, 0.0)
	ground_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ring_mat := WIND_VFX.create_ground_ring_material({
		"color_core": core_col,
		"color_edge": deep_col,
		"alpha_strength": 0.92,
		"emission_boost": 2.2 if is_enraged else 1.85,
		"rot_speed": 5.2,
		"ring_radius": 0.86,
		"ring_width": 0.075,
		"swirl_arms": 6.0,
		"swirl_twist": 5.5,
		"inward_scroll": 2.4,
		"inner_mist": 0.36,
	})
	ground_ring.material_override = ring_mat
	holder.add_child(ground_ring)
	mats_list.append({"mat": ring_mat, "base": 0.92})

	var pivot := Node3D.new()
	pivot.name = "VortexPivot"
	holder.add_child(pivot)

	# 2a. Phễu lõi xoáy tốc độ cao
	var inner_mat := WIND_VFX.create_wind_flow_material({
		"color_core": core_col,
		"color_edge": edge_col,
		"alpha_strength": 1.05,
		"emission_boost": 2.3 if is_enraged else 1.9,
		"scroll_speed": Vector2(3.4, 1.8),
		"noise_scale": Vector2(3.0, 5.2),
		"threshold": 0.20,
		"feather": 0.40,
		"edge_fade_u": Vector2(0.03, 0.03),
		"edge_fade_v": Vector2(0.12, 0.22),
		"flutter_amp": 0.04,
		"flutter_freq": 9.0,
	})
	mats_list.append({"mat": inner_mat, "base": 1.05})
	var inner_funnel := MeshInstance3D.new()
	inner_funnel.mesh = WIND_VFX.build_vortex_funnel_mesh(3.25, 0.20, 1.18, 1.38, 30, 14, 1.65, 0.04)
	inner_funnel.material_override = inner_mat
	inner_funnel.position = Vector3(0.0, 0.05, 0.0)
	inner_funnel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pivot.add_child(inner_funnel)

	# 2b. Vỏ cát xoáy ngoài mở loe tím-vàng
	var outer_mat := WIND_VFX.create_wind_flow_material({
		"color_core": edge_col,
		"color_edge": deep_col,
		"alpha_strength": 0.72,
		"emission_boost": 1.9 if is_enraged else 1.55,
		"scroll_speed": Vector2(2.4, 1.15),
		"noise_scale": Vector2(2.4, 4.0),
		"threshold": 0.28,
		"feather": 0.44,
		"edge_fade_u": Vector2(0.02, 0.02),
		"edge_fade_v": Vector2(0.15, 0.26),
		"flutter_amp": 0.065,
		"flutter_freq": 7.0,
		"time_offset": 1.1,
	})
	mats_list.append({"mat": outer_mat, "base": 0.72})
	var outer_funnel := MeshInstance3D.new()
	outer_funnel.mesh = WIND_VFX.build_vortex_funnel_mesh(3.60, 0.34, 1.72, 1.44, 30, 14, 1.20, 0.07)
	outer_funnel.material_override = outer_mat
	outer_funnel.position = Vector3(0.0, 0.03, 0.0)
	outer_funnel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pivot.add_child(outer_funnel)

	# 2c. Cổ cát cuộn sát mặt sàn
	var collar_mat := WIND_VFX.create_wind_flow_material({
		"color_core": core_col,
		"color_edge": deep_col,
		"alpha_strength": 0.85,
		"emission_boost": 1.8,
		"scroll_speed": Vector2(3.8, 1.0),
		"noise_scale": Vector2(3.4, 4.0),
		"threshold": 0.24,
		"feather": 0.42,
		"edge_fade_u": Vector2(0.02, 0.02),
		"edge_fade_v": Vector2(0.14, 0.30),
		"flutter_amp": 0.04,
	})
	mats_list.append({"mat": collar_mat, "base": 0.85})
	var collar := MeshInstance3D.new()
	collar.mesh = WIND_VFX.build_vortex_funnel_mesh(0.72, 0.28, 1.24, 0.75, 24, 6, 1.8, 0.05)
	collar.material_override = collar_mat
	collar.position = Vector3(0.0, 0.02, 0.0)
	collar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pivot.add_child(collar)

	# 3. 4 dải lụa khí xoắn ốc 3D quấn quanh thân lốc
	for i in range(4):
		var phase := TAU * float(i) / 4.0
		var rmat := WIND_VFX.create_wind_flow_material({
			"color_core": core_col,
			"color_edge": deep_col if i % 2 == 0 else edge_col,
			"alpha_strength": 1.08,
			"emission_boost": 2.4 if is_enraged else 2.0,
			"scroll_speed": Vector2(-3.8 - float(i % 2) * 0.6, 0.24),
			"noise_scale": Vector2(2.2, 5.0),
			"threshold": 0.20,
			"feather": 0.38,
			"edge_fade_u": Vector2(0.12, 0.16),
			"edge_fade_v": Vector2(0.30, 0.30),
			"flutter_amp": 0.03,
			"time_offset": float(i) * 0.65,
		})
		mats_list.append({"mat": rmat, "base": 1.08})
		var rib := MeshInstance3D.new()
		rib.mesh = _sphinx_tornado_ribbon_mesh(i, phase)
		rib.material_override = rmat
		rib.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pivot.add_child(rib)

	# 4. 10 hạt kim cương cát phát sáng xoáy bốc lên đỉnh
	var fleck_mesh := WIND_VFX.build_diamond_fleck_mesh(0.055, 0.20)
	var debris: Array = []
	for i in range(10):
		var fmat := StandardMaterial3D.new()
		fmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		fmat.cull_mode = BaseMaterial3D.CULL_DISABLED
		fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		fmat.albedo_color = deep_col if i % 2 == 0 else core_col
		fmat.emission_enabled = true
		fmat.emission = fmat.albedo_color
		fmat.emission_energy_multiplier = 2.0
		var mi := MeshInstance3D.new()
		mi.mesh = fleck_mesh
		mi.material_override = fmat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pivot.add_child(mi)
		debris.append({
			"node": mi,
			"mat": fmat,
			"t": float(i) / 10.0,
			"rise_speed": 0.62 + float(i % 3) * 0.14,
			"angle": float(i) * 2.1,
			"r_offset": 0.08 + float(i % 3) * 0.18,
		})

	holder.set_meta("pivot", pivot)
	holder.set_meta("mats", mats_list)
	holder.set_meta("debris", debris)
	return holder


## Cập nhật xoay lốc, hạt bốc lên & độ mờ tan cho Gió Xoáy Nhân Sư mỗi physics tick
static func update_sphinx_sand_tornado(vis: Node3D, delta: float, fade: float) -> void:
	if vis == null or not is_instance_valid(vis):
		return
	var pivot := vis.get_meta("pivot", null) as Node3D
	if pivot != null:
		pivot.rotate_y(delta * 6.8)
	var mats_list: Array = vis.get_meta("mats", [])
	for item in mats_list:
		var m := item["mat"] as ShaderMaterial
		if m != null:
			m.set_shader_parameter("alpha_strength", float(item["base"]) * fade)
	var debris: Array = vis.get_meta("debris", [])
	for d in debris:
		var t: float = fmod(float(d["t"]) + delta * float(d["rise_speed"]), 1.0)
		d["t"] = t
		var ang: float = float(d["angle"]) + delta * 8.2
		d["angle"] = ang
		var r := lerpf(0.28, 1.48, pow(t, 1.35)) + float(d["r_offset"])
		var y := lerpf(0.15, 3.25, t)
		var nd := d["node"] as Node3D
		if nd != null:
			nd.position = Vector3(cos(ang) * r, y, sin(ang) * r)
			nd.rotation.y = -ang
		var fm := d["mat"] as StandardMaterial3D
		if fm != null:
			fm.albedo_color.a = sin(t * PI) * 0.88 * fade


## Cơn lốc cát vỡ tan gọn đẹp khi hết thời gian hoặc va vào cột đá / tường
static func spawn_tornado_dissipate_vfx(host: Node, at: Vector3, is_enraged: bool) -> void:
	if host == null or not is_instance_valid(host):
		return
	_spawn_sand_puff(host, Vector3(at.x, maxf(at.y, 0.10), at.z), 1.55, Vector3(0.0, 1.1, 0.0), 0.48)
	var holder := Node3D.new()
	holder.name = "SphinxTornadoDissipate"
	host.add_child(holder)
	holder.global_position = at
	BOSS_VFX.spawn_spark_burst(holder, Vector3(0.0, 1.1, 0.0), SOLAR_PLASMA if is_enraged else AMETHYST_CORE, ROYAL_GOLD, 10, 2.2, 2.4, 0.36)
	var tw := holder.create_tween()
	tw.tween_interval(0.42)
	tw.tween_callback(holder.queue_free)


## Vòng xoáy tụ khí Tím-Đỏ ngay điểm phóng Gió Xoáy (tách biệt hoàn toàn với 2 lưỡi sóng của Sóng Cát!)
static func spawn_tornado_cast_vortex(host: Node, origin: Vector3, fwd: Vector3, is_enraged: bool) -> void:
	if host == null or not is_instance_valid(host):
		return
	var dir := Vector3(fwd.x, 0.0, fwd.z)
	dir = dir.normalized() if dir.length_squared() > 0.001 else Vector3.FORWARD
	var at := origin + dir * 2.0
	var holder := Node3D.new()
	holder.name = "SphinxTornadoCastVortex"
	host.add_child(holder)
	holder.global_position = Vector3(at.x, origin.y + 0.08, at.z)

	var core_col := SOLAR_PLASMA if is_enraged else AMETHYST_CORE
	var edge_col := SOLAR_CRIMSON if is_enraged else AMETHYST_DEEP

	var ring := BOSS_VFX.make_ground_ring_mesh(2.8, {
		"color_core": core_col,
		"color_edge": edge_col,
		"alpha_strength": 1.55,
		"emission_boost": 2.9 if is_enraged else 2.4,
		"rot_speed": -7.5,
		"ring_radius": 0.86,
		"ring_width": 0.14,
		"swirl_arms": 8.0,
		"swirl_twist": 5.5,
		"inward_scroll": 3.4,
		"inner_mist": 0.32,
	})
	ring.scale = Vector3(0.40, 1.0, 0.40)
	holder.add_child(ring)
	var rmat := ring.material_override as ShaderMaterial

	BOSS_VFX.spawn_spark_burst(holder, Vector3(0.0, 1.2, 0.0), core_col, SOLAR_CORE, 12, 2.2, 2.5, 0.38)
	_spawn_sand_puff(host, Vector3(at.x, origin.y + 0.10, at.z), 1.45, dir * 3.5 + Vector3(0.0, 0.8, 0.0), 0.45)

	var tw := holder.create_tween()
	tw.tween_method(func(u: float) -> void:
		if not is_instance_valid(holder):
			return
		var eo := 1.0 - pow(1.0 - u, 2.2)
		var s := lerpf(0.40, 1.25, eo)
		ring.scale = Vector3(s, 1.0, s)
		if rmat != null:
			rmat.set_shader_parameter("alpha_strength", 1.55 * (1.0 - BOSS_VFX.smoothstep_f(0.35, 1.0, u)))
	, 0.0, 1.0, 0.38)
	tw.tween_callback(holder.queue_free)


## Bụi cát 3D mềm dùng thẳng shader `desert_dust_burst.gdshader` của Map Sa Mạc (không phụ thuộc autoload)
static func _spawn_sand_puff(host: Node, at: Vector3, size: float, drift: Vector3, secs: float) -> void:
	if host == null or not is_instance_valid(host):
		return
	if _dust_quad == null:
		_dust_quad = QuadMesh.new()
	var mat := ShaderMaterial.new()
	mat.shader = DUST_SHADER
	mat.render_priority = 2
	mat.set_shader_parameter("flow_tex", DUST_TEX)
	mat.set_shader_parameter("loop", false)
	mat.set_shader_parameter("clock", 0.0)
	mat.set_shader_parameter("tint", SAND_BRIGHT)
	mat.set_shader_parameter("ground", Vector2(-0.04, 0.35))
	mat.set_shader_parameter("radius", Vector2(0.14, 0.58) * size)
	mat.set_shader_parameter("puff", Vector2(0.32, 0.82) * size)
	mat.set_shader_parameter("rise", Vector2(0.08, 0.45) * size)
	mat.set_shader_parameter("drift", drift)
	mat.set_shader_parameter("period", secs)
	mat.set_shader_parameter("alpha", 0.82)

	var count := 11
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = _dust_quad
	mm.instance_count = count
	var off := randf()
	for i in count:
		mm.set_instance_transform(i, Transform3D.IDENTITY)
		mm.set_instance_custom_data(i, Color(fmod(off + i * 0.61803, 1.0), (i + randf() * 0.7) / float(count), randf(), randf()))

	var g := MultiMeshInstance3D.new()
	g.name = "SphinxSandDustPuff"
	g.multimesh = mm
	g.material_override = mat
	g.custom_aabb = AABB(Vector3(-9.0, -3.0, -9.0), Vector3(18.0, 18.0, 18.0))
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.add_to_group("no_highlight")
	g.add_to_group("xray_ignore")
	g.top_level = true
	host.add_child(g)
	g.global_position = at

	var tw := g.create_tween()
	tw.tween_method(func(v: float) -> void:
		if is_instance_valid(mat):
			mat.set_shader_parameter("clock", v)
	, 0.0, 1.0, secs)
	tw.tween_callback(g.queue_free)
