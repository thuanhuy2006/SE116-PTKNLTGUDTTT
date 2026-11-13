class_name SwordHoldCrossVFX
extends Node3D

## Hiệu ứng lóa sáng dấu X khi tụ lực Hold của Kiếm (`Hold`).
## Gồm: dấu X phát sáng chói theo kiểu anime (`CrossMain` + `CrossAccent`) và ánh sáng chớp `CrossLight`.

const CROSS_GLINT_SHADER := preload("res://assets/shaders/sword_cross_glint.gdshader")

var _main_mesh: MeshInstance3D = null
var _main_mat: ShaderMaterial = null
var _accent_mesh: MeshInstance3D = null
var _accent_mat: ShaderMaterial = null
var _light: OmniLight3D = null

var _time: float = 0.0
var _charged_flash: float = 0.0
var _was_charged: bool = false


func _ready() -> void:
	_build_visuals()


func _build_visuals() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(1.0, 1.0)

	# 1. Dấu X chính trắng-lam rực rỡ
	_main_mat = ShaderMaterial.new()
	_main_mat.shader = CROSS_GLINT_SHADER
	_main_mat.set_shader_parameter("outer_color", Color(0.24, 0.88, 1.0))
	_main_mat.set_shader_parameter("core_color", Color(1.0, 1.0, 1.0))
	_main_mat.set_shader_parameter("intensity", 1.8)
	_main_mat.set_shader_parameter("alpha_strength", 0.0)

	_main_mesh = MeshInstance3D.new()
	_main_mesh.name = "SwordCrossFlare"
	_main_mesh.mesh = quad
	_main_mesh.material_override = _main_mat
	_main_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_main_mesh)

	# 2. Dấu X phụ mảnh hơn xoay nhẹ tạo chiều sâu chói lóa khi đủ tụ lực
	_accent_mat = ShaderMaterial.new()
	_accent_mat.shader = CROSS_GLINT_SHADER
	_accent_mat.set_shader_parameter("outer_color", Color(0.55, 0.96, 1.0))
	_accent_mat.set_shader_parameter("core_color", Color(1.0, 1.0, 1.0))
	_accent_mat.set_shader_parameter("intensity", 2.2)
	_accent_mat.set_shader_parameter("alpha_strength", 0.0)

	_accent_mesh = MeshInstance3D.new()
	_accent_mesh.name = "SwordCrossHalo"
	_accent_mesh.mesh = quad
	_accent_mesh.material_override = _accent_mat
	_accent_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_accent_mesh)

	# 3. Đèn chớp nhẹ quanh kiếm khi lóa sáng
	_light = OmniLight3D.new()
	_light.name = "SwordCrossLight"
	_light.light_color = Color(0.45, 0.92, 1.0)
	_light.light_energy = 0.0
	_light.omni_range = 3.2
	add_child(_light)


func update_glint(delta: float, charge_ratio: float, charged: bool) -> void:
	_time += delta
	if charged and not _was_charged:
		_was_charged = true
		_charged_flash = 1.0
	elif not charged:
		_was_charged = false
	_charged_flash = maxf(0.0, _charged_flash - delta * 3.8)

	var r := clampf(charge_ratio, 0.0, 1.0)
	var ramp := smoothstep(0.10, 0.95, r)
	var pulse := 0.88 + 0.22 * sin(_time * (16.0 if charged else 9.0))
	var burst := 1.0 + _charged_flash * 0.72

	var main_scale := (lerpf(0.35, 1.25, ramp) + (0.45 if charged else 0.0)) * pulse * burst
	if _main_mesh != null:
		_main_mesh.scale = Vector3.ONE * main_scale
	if _main_mat != null:
		_main_mat.set_shader_parameter("intensity", (1.1 + r * 1.4 + (0.85 if charged else 0.0)) * burst)
		_main_mat.set_shader_parameter("alpha_strength", clampf(ramp * (0.95 if charged else 0.72) + _charged_flash * 0.35, 0.0, 1.2))

	if _accent_mesh != null:
		_accent_mesh.scale = Vector3(main_scale * 1.38, main_scale * 0.74, 1.0)
	if _accent_mat != null:
		_accent_mat.set_shader_parameter("intensity", (1.6 + _charged_flash * 1.4) if charged else 0.7)
		_accent_mat.set_shader_parameter("alpha_strength", (0.72 + _charged_flash * 0.45) if charged else ramp * 0.22)

	if _light != null:
		_light.light_energy = (1.35 * ramp + (1.25 if charged else 0.0) + _charged_flash * 1.8)
