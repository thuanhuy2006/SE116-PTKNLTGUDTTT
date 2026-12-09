class_name GunKamehaChargeVFX
extends Node3D

## Hiệu ứng tụ lực kiểu Kamehameha ở đầu nòng súng (`Hold_gun`):
## - Quả cầu plasma trắng-xanh phát sáng ở tâm + lớp xoáy điện thế uốn lượn bên ngoài
## - Vòng tụ áp xoay nhanh + các tia sáng xoáy hút tụ từ xung quanh vào tâm quả cầu

const KAMEHA_SHADER := preload("res://assets/shaders/kameha_beam.gdshader")

var _core_sphere: MeshInstance3D = null
var _vortex_sphere: MeshInstance3D = null
var _vortex_mat: ShaderMaterial = null
var _core_mat: StandardMaterial3D = null
var _ring_mesh: MeshInstance3D = null
var _ring_mat: StandardMaterial3D = null
var _wisps: Array[Dictionary] = []
var _wisp_mat: StandardMaterial3D = null
var _time: float = 0.0


func _ready() -> void:
	_build_vfx()


func _build_vfx() -> void:
	_core_mat = StandardMaterial3D.new()
	_core_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_core_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_core_mat.albedo_color = Color(0.92, 0.99, 1.0, 0.95)
	_core_mat.emission_enabled = true
	_core_mat.emission = Color(0.55, 0.95, 1.0)
	_core_mat.emission_energy_multiplier = 4.2

	var core_mesh := SphereMesh.new()
	core_mesh.radius = 0.11
	core_mesh.height = 0.22
	core_mesh.radial_segments = 16
	core_mesh.rings = 8
	_core_sphere = MeshInstance3D.new()
	_core_sphere.name = "KamehaCoreOrb"
	_core_sphere.mesh = core_mesh
	_core_sphere.material_override = _core_mat
	_core_sphere.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_core_sphere)

	_vortex_mat = ShaderMaterial.new()
	_vortex_mat.shader = KAMEHA_SHADER
	_vortex_mat.set_shader_parameter("core_color", Color(0.95, 1.0, 1.0, 1.0))
	_vortex_mat.set_shader_parameter("outer_color", Color(0.14, 0.78, 1.0, 1.0))
	_vortex_mat.set_shader_parameter("intensity", 3.4)
	_vortex_mat.set_shader_parameter("scroll_speed", 7.2)
	_vortex_mat.set_shader_parameter("fresnel_power", 1.2)

	var vortex_mesh := SphereMesh.new()
	vortex_mesh.radius = 0.19
	vortex_mesh.height = 0.38
	vortex_mesh.radial_segments = 18
	vortex_mesh.rings = 10
	_vortex_sphere = MeshInstance3D.new()
	_vortex_sphere.name = "KamehaVortexOrb"
	_vortex_sphere.mesh = vortex_mesh
	_vortex_sphere.material_override = _vortex_mat
	_vortex_sphere.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_vortex_sphere)

	_ring_mat = StandardMaterial3D.new()
	_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_ring_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring_mat.albedo_color = Color(0.35, 0.90, 1.0, 0.75)
	_ring_mat.emission_enabled = true
	_ring_mat.emission = Color(0.25, 0.85, 1.0)
	_ring_mat.emission_energy_multiplier = 3.2

	var torus := TorusMesh.new()
	torus.inner_radius = 0.22
	torus.outer_radius = 0.255
	torus.rings = 24
	torus.ring_segments = 8
	_ring_mesh = MeshInstance3D.new()
	_ring_mesh.name = "KamehaPressureRing"
	_ring_mesh.mesh = torus
	_ring_mesh.material_override = _ring_mat
	_ring_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ring_mesh)

	_wisp_mat = StandardMaterial3D.new()
	_wisp_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_wisp_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_wisp_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_wisp_mat.albedo_color = Color(0.45, 0.94, 1.0, 0.85)
	_wisp_mat.emission_enabled = true
	_wisp_mat.emission = Color(0.28, 0.88, 1.0)
	_wisp_mat.emission_energy_multiplier = 3.5

	var wisp_mesh := BoxMesh.new()
	wisp_mesh.size = Vector3(0.022, 0.022, 0.24)
	for i in range(6):
		var mi := MeshInstance3D.new()
		mi.name = "KamehaChargeWisp_%d" % i
		mi.mesh = wisp_mesh
		mi.material_override = _wisp_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		var theta := TAU * float(i) / 6.0
		var phi := ((float(i % 3) - 1.0) * 0.65)
		var dir := Vector3(cos(theta) * cos(phi), sin(phi), sin(theta) * cos(phi)).normalized()
		_wisps.append({
			"node": mi,
			"dir": dir,
			"phase": float(i) * 0.19,
		})


func update_charge(delta: float, charge_ratio: float, is_ready: bool, is_enhanced: bool = false) -> void:
	_time += delta
	var r := clampf(charge_ratio, 0.05, 1.0)
	var pulse := 1.0 + 0.14 * sin(_time * (18.0 if is_ready else 10.0))
	var base_scale := lerpf(0.32, 1.25 if is_ready else 0.92, r) * pulse

	var outer_col := Color(1.0, 0.48, 0.16, 1.0) if is_enhanced else Color(0.16, 0.82, 1.0, 1.0)
	if _vortex_mat != null:
		_vortex_mat.set_shader_parameter("outer_color", outer_col)
		_vortex_mat.set_shader_parameter("intensity", lerpf(1.8, 4.6 if is_ready else 3.2, r))
		_vortex_mat.set_shader_parameter("fade_alpha", clampf(r * 1.15, 0.25, 1.0))

	if _core_mat != null:
		_core_mat.emission = outer_col.lerp(Color.WHITE, 0.45)
		_core_mat.emission_energy_multiplier = lerpf(2.2, 5.2 if is_ready else 3.6, r)

	if _core_sphere != null:
		_core_sphere.scale = Vector3.ONE * base_scale
	if _vortex_sphere != null:
		_vortex_sphere.scale = Vector3.ONE * (base_scale * 1.12)
		_vortex_sphere.rotation.y += delta * 5.2
		_vortex_sphere.rotation.z += delta * 3.4

	if _ring_mesh != null:
		_ring_mesh.rotation.x += delta * 6.5
		_ring_mesh.rotation.y += delta * 4.8
		var ring_s := base_scale * (1.05 + 0.18 * cos(_time * 14.0))
		_ring_mesh.scale = Vector3.ONE * ring_s
	if _ring_mat != null:
		_ring_mat.albedo_color = Color(outer_col.r, outer_col.g, outer_col.b, lerpf(0.25, 0.85 if is_ready else 0.60, r))
		_ring_mat.emission = outer_col

	for entry in _wisps:
		var mi := entry["node"] as MeshInstance3D
		if mi == null:
			continue
		var dir: Vector3 = entry["dir"]
		var prog := fmod(_time * (2.1 if is_ready else 1.45) + float(entry["phase"]), 1.0)
		var dist := lerpf(0.75 * base_scale + 0.25, 0.08, prog)
		mi.position = dir * dist
		mi.basis = Basis.looking_at(-dir, Vector3.UP if absf(dir.y) < 0.9 else Vector3.RIGHT)
		var streak_s := sin(prog * PI)
		mi.scale = Vector3(1.0, 1.0, clampf(streak_s * 1.35, 0.15, 1.35))
