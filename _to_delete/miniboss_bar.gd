class_name MinibossBar
extends Node3D

## Thanh máu trên đầu MINIBOSS: cùng chỗ với quái thường nhưng to hơn, khung vàng có cánh, tên, vạch mốc giai đoạn.
## (Thanh máu lớn ở HUD chỉ dành cho boss cuối map.) Dùng: `bar = MinibossBar.new(); add_child(bar); bar.setup("BƯỚM ĐÊM", [0.5, 0.2])`,
## mỗi khung `bar.track(hp / max_hp, delta)`.

const SHADER := preload("res://assets/shaders/miniboss_bar.gdshader")
const WIDTH := 5.4
const HEIGHT := 0.74

var _mat: ShaderMaterial
var _name: Label3D
var _hp := 1.0
var _trail := 1.0
var _flash := 0.0
var _hold := 0.0


func setup(title: String, marks: Array, fill_a := Color(0.45, 0.16, 0.85), fill_b := Color(0.86, 0.5, 1.0)) -> void:
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_mat.render_priority = 30
	_mat.set_shader_parameter("aspect", WIDTH / HEIGHT)
	_mat.set_shader_parameter("fill_a", fill_a)
	_mat.set_shader_parameter("fill_b", fill_b)
	_mat.set_shader_parameter("marks", Vector2(marks[0] if marks.size() > 0 else -1.0, marks[1] if marks.size() > 1 else -1.0))
	var q := QuadMesh.new()
	q.size = Vector2(WIDTH, HEIGHT)
	var mi := MeshInstance3D.new()
	mi.name = "Bar"
	mi.mesh = q
	mi.material_override = _mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.add_to_group("no_highlight")
	mi.add_to_group("no_hit_flash")
	mi.add_to_group("xray_ignore")
	add_child(mi)
	_name = Label3D.new()
	_name.text = title
	_name.font_size = 64
	_name.outline_size = 20
	_name.pixel_size = 0.0105
	_name.modulate = Color(1.0, 0.92, 0.72)
	_name.outline_modulate = Color(0.1, 0.05, 0.14)
	_name.no_depth_test = true
	_name.render_priority = 32
	_name.outline_render_priority = 31
	_name.position = Vector3(0, 0.62, 0)
	add_child(_name)
	top_level = true


func reset(k: float) -> void:
	_hp = k
	_trail = k
	_push()


func track(k: float, delta: float) -> void:
	if k < _hp - 0.0001:
		_flash = 1.0
		_hold = 0.35
	_hp = k
	_hold -= delta
	_flash = maxf(0.0, _flash - delta * 6.0)
	if _hold <= 0.0:
		_trail = maxf(_hp, _trail - delta * 0.35)
	_trail = maxf(_trail, _hp)
	_push()
	var cam := get_viewport().get_camera_3d()
	if cam:
		global_basis = cam.global_basis.orthonormalized()


func _push() -> void:
	_mat.set_shader_parameter("hp", _hp)
	_mat.set_shader_parameter("trail", _trail)
	_mat.set_shader_parameter("flash", _flash)
