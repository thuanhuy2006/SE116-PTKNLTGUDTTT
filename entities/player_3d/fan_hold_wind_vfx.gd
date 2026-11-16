class_name FanHoldWindVFX
extends Node3D

## Hiệu ứng tụ lực gió cho Hold của Quạt (`Hold_fan`):
## - 4 dải lụa gió xoắn ốc bốc lên quanh Foxy bằng `wind_flow.gdshader`.
## - Vòng xoáy khí tụ lực dưới chân (`wind_ground_ring.gdshader`) với sóng gió lan tỏa lặp lại.
## - Các luồng hạt gió tinh linh xoay quanh và đèn sáng xanh ngọc nhẹ; bùng nhẹ khi tụ đủ lực.

const WIND_HELPERS := preload("res://entities/player_3d/wind_vfx_helpers.gd")

var _time: float = 0.0
var _spin_pivot: Node3D = null
var _ribbon_mats: Array[ShaderMaterial] = []
var _ground_ring: MeshInstance3D = null
var _ground_mat: ShaderMaterial = null
var _wisps: Array[Dictionary] = []
var _wisp_mat: StandardMaterial3D = null
var _light: OmniLight3D = null
var _charged_flash_done: bool = false
var _charged_pulse_ring: MeshInstance3D = null
var _charged_pulse_mat: StandardMaterial3D = null


func _ready() -> void:
	_build_vfx()


func _build_vfx() -> void:
	_spin_pivot = Node3D.new()
	_spin_pivot.name = "FanWindSpinPivot"
	add_child(_spin_pivot)

	# 1. 4 dải lụa gió xoắn ốc vươn từ chân lên quanh Foxy
	for k in range(4):
		var pts := PackedVector3Array()
		var hws := PackedFloat32Array()
		var sides := PackedVector3Array()
		var steps := 26
		var base_ang := float(k) * (TAU * 0.25)
		for s in range(steps):
			var u := float(s) / float(steps - 1)
			var ang := base_ang + u * TAU * 1.15
			var r := lerpf(1.38, 0.56, u) + sin(u * PI) * 0.14
			var y := lerpf(0.14, 2.05, u)
			var p := Vector3(cos(ang) * r, y, sin(ang) * r)
			pts.append(p)
			hws.append(lerpf(0.08, 0.24, sin(u * PI)))
			sides.append(Vector3(cos(ang) * 0.35, 0.94, sin(ang) * 0.35).normalized())

		var mesh := WIND_HELPERS.build_ribbon_mesh(pts, hws, sides, true)
		var mat := WIND_HELPERS.create_wind_flow_material({
			"color_core": Color(0.92, 1.0, 0.98, 1.0),
			"color_edge": Color(0.28, 0.94, 0.78, 1.0),
			"alpha_strength": 0.68,
			"emission_boost": 1.35,
			"scroll_speed": Vector2(3.4 + float(k % 2) * 0.6, 0.45),
			"noise_scale": Vector2(2.4, 7.5),
			"threshold": 0.22,
			"feather": 0.48,
			"flutter_amp": 0.045,
			"flutter_freq": 8.0,
			"time_offset": float(k) * 1.13,
		})
		_ribbon_mats.append(mat)

		var mi := MeshInstance3D.new()
		mi.name = "WindSilk_%d" % k
		mi.mesh = mesh
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_spin_pivot.add_child(mi)

	# 2. Vòng xoáy khí tụ lực dưới chân
	_ground_mat = WIND_HELPERS.create_ground_ring_material({
		"color_core": Color(0.92, 1.0, 0.98, 1.0),
		"color_edge": Color(0.32, 0.95, 0.80, 1.0),
		"alpha_strength": 0.66,
		"emission_boost": 1.45,
		"rot_speed": 3.4,
		"ring_radius": 0.84,
		"ring_width": 0.06,
		"swirl_arms": 6.0,
		"swirl_twist": 5.8,
		"inward_scroll": 2.2,
		"inner_mist": 0.42,
		"pulse_repeat": 2.0,
		"pulse_speed": 2.2,
	})
	var plane := PlaneMesh.new()
	plane.size = Vector2(3.3, 3.3)
	_ground_ring = MeshInstance3D.new()
	_ground_ring.name = "FanHoldGroundVortex"
	_ground_ring.mesh = plane
	_ground_ring.material_override = _ground_mat
	_ground_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ground_ring.position = Vector3(0.0, 0.05, 0.0)
	add_child(_ground_ring)

	# 3. Các dải hạt gió tinh linh xoay quanh
	_wisp_mat = StandardMaterial3D.new()
	_wisp_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_wisp_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_wisp_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_wisp_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_wisp_mat.albedo_color = Color(0.58, 1.0, 0.88, 0.78)
	_wisp_mat.emission_enabled = true
	_wisp_mat.emission = Color(0.36, 0.98, 0.82)
	_wisp_mat.emission_energy_multiplier = 2.2

	var wisp_mesh := PrismMesh.new()
	wisp_mesh.size = Vector3(0.06, 0.24, 0.02)
	for i in range(10):
		var wi := MeshInstance3D.new()
		wi.name = "WindWisp_%d" % i
		wi.mesh = wisp_mesh
		wi.material_override = _wisp_mat
		wi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(wi)
		_wisps.append({
			"node": wi,
			"angle": float(i) * (TAU / 10.0),
			"radius": 0.85 + float(i % 3) * 0.24,
			"height": 0.35 + float(i % 4) * 0.38,
			"speed": 4.2 + float(i % 3) * 1.1,
		})

	# 4. Đèn sáng xanh ngọc nhẹ quanh người chơi
	_light = OmniLight3D.new()
	_light.name = "FanHoldLight"
	_light.light_color = Color(0.42, 0.98, 0.85)
	_light.omni_range = 4.2
	_light.light_energy = 0.8
	_light.shadow_enabled = false
	_light.position = Vector3(0.0, 1.0, 0.0)
	add_child(_light)


func update_wind(delta: float, charge_ratio: float, charged: bool) -> void:
	_time += delta
	var cr := clampf(charge_ratio, 0.0, 1.0)
	var pulse := 0.5 + 0.5 * sin(_time * (8.0 if charged else 4.5))

	if _spin_pivot != null:
		var spin_spd := lerpf(3.2, 6.8, cr) + (1.6 if charged else 0.0)
		_spin_pivot.rotate_y(spin_spd * delta)
		var sc := lerpf(0.62, 1.05, cr) + (0.05 * pulse if charged else 0.0)
		_spin_pivot.scale = Vector3(sc, lerpf(0.75, 1.08, cr), sc)

	for mat in _ribbon_mats:
		mat.set_shader_parameter("alpha_strength", lerpf(0.32, 0.86, cr) + (0.10 * pulse if charged else 0.0))
		mat.set_shader_parameter("emission_boost", lerpf(0.9, 1.85, cr) + (0.35 * pulse if charged else 0.0))

	if _ground_ring != null:
		var gs := lerpf(0.55, 1.12, cr) + (0.06 * pulse if charged else 0.0)
		_ground_ring.scale = Vector3(gs, 1.0, gs)
	if _ground_mat != null:
		_ground_mat.set_shader_parameter("alpha_strength", lerpf(0.35, 0.78, cr))
		_ground_mat.set_shader_parameter("emission_boost", lerpf(0.95, 1.9, cr))

	for w in _wisps:
		w["angle"] = float(w["angle"]) + float(w["speed"]) * (1.35 if charged else 1.0) * delta
		var ang := float(w["angle"])
		var r := float(w["radius"]) * lerpf(0.68, 1.02, cr)
		var y := float(w["height"]) + sin(_time * 4.0 + ang) * 0.14
		var wn: MeshInstance3D = w["node"]
		wn.position = Vector3(cos(ang) * r, y, sin(ang) * r)
		wn.rotation = Vector3(0.45, -ang, 0.65)
		wn.scale = Vector3.ONE * lerpf(0.65, 1.25, cr)

	if _light != null:
		_light.light_energy = lerpf(0.6, 2.3, cr) + (0.55 * pulse if charged else 0.0)

	if charged and not _charged_flash_done:
		_charged_flash_done = true
		_spawn_charged_flash_ring()


func _spawn_charged_flash_ring() -> void:
	_charged_pulse_mat = StandardMaterial3D.new()
	_charged_pulse_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_charged_pulse_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_charged_pulse_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_charged_pulse_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_charged_pulse_mat.albedo_color = Color(0.75, 1.0, 0.92, 0.72)
	_charged_pulse_mat.emission_enabled = true
	_charged_pulse_mat.emission = Color(0.45, 1.0, 0.86)
	_charged_pulse_mat.emission_energy_multiplier = 3.2

	var torus := TorusMesh.new()
	torus.inner_radius = 0.85
	torus.outer_radius = 1.05
	torus.rings = 24
	torus.ring_segments = 8

	_charged_pulse_ring = MeshInstance3D.new()
	_charged_pulse_ring.name = "FanHoldChargedFlash"
	_charged_pulse_ring.mesh = torus
	_charged_pulse_ring.material_override = _charged_pulse_mat
	_charged_pulse_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_charged_pulse_ring.position = Vector3(0.0, 0.55, 0.0)
	add_child(_charged_pulse_ring)

	var tw := _charged_pulse_ring.create_tween()
	tw.tween_property(_charged_pulse_ring, "scale", Vector3(2.2, 0.8, 2.2), 0.24)
	tw.parallel().tween_property(_charged_pulse_mat, "albedo_color:a", 0.0, 0.24)
	tw.tween_callback(_charged_pulse_ring.queue_free)
