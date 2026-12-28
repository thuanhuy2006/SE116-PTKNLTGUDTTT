@tool
class_name TouchStick
extends Control

## Joystick ảo của điều khiển cảm ứng (ui/touch/touch_stick.tscn): đế kính khói viền vàng kim loại vát,
## 4 mũi chỉ hướng và núm đồng-vàng dựng bằng 1 quad shader SDF. THỤ ĐỘNG (ADR 0004 / ADR 0006):
## không đọc chạm, không vẽ bằng code, không nối signal. TouchHost dời đế (`set_base_center`) và đẩy
## độ lệch núm (`set_knob`, vectơ -1..1). Đường kính đế = cạnh ngắn của khung Control (đặt trong scene).

const EXTENT := 1.25

@export var rim: Color = Color(0.93, 0.74, 0.36, 1.0):
	set(v):
		rim = v
		_sync()
@export var fill: Color = Color(0.08, 0.065, 0.08, 0.64):
	set(v):
		fill = v
		_sync()
@export var knob_color: Color = Color(0.54, 0.38, 0.15, 0.96):
	set(v):
		knob_color = v
		_sync()
## Bán kính núm so với bán kính đế.
@export_range(0.2, 0.7) var knob_ratio: float = 0.4:
	set(v):
		knob_ratio = v
		_sync()

@export_group("Preview")
@export var preview_active: bool = false:
	set(v):
		preview_active = v
		_active = v
		_sync()
@export var preview_knob: Vector2 = Vector2.ZERO:
	set(v):
		preview_knob = v.limit_length(1.0)
		_knob = preview_knob
		_sync()
@export_group("")

@onready var _surface: ColorRect = %Surface

var _mat: ShaderMaterial
var _knob := Vector2.ZERO
var _home := Vector4.ZERO      # offset trái / trên / phải / dưới authored trong scene (theo neo)
var _active := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_home = Vector4(offset_left, offset_top, offset_right, offset_bottom)
	_active = preview_active
	_knob = preview_knob.limit_length(1.0)
	if _surface != null:
		_mat = _surface.material as ShaderMaterial
	_layout_surface()
	_sync()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_layout_surface()


func _layout_surface() -> void:
	if not is_node_ready() or _surface == null:
		return
	var r := radius() * EXTENT
	var c := size * 0.5
	_surface.position = c - Vector2(r, r)
	_surface.size = Vector2(r, r) * 2.0


func _sync() -> void:
	if not is_node_ready() or _mat == null:
		return
	_mat.set_shader_parameter(&"extent", EXTENT)
	_mat.set_shader_parameter(&"rim_color", rim)
	_mat.set_shader_parameter(&"fill_color", fill)
	_mat.set_shader_parameter(&"knob_color", knob_color)
	_mat.set_shader_parameter(&"knob_ratio", knob_ratio)
	_mat.set_shader_parameter(&"knob_pos", _knob)
	_mat.set_shader_parameter(&"active_k", 1.0 if _active else 0.0)


func radius() -> float:
	return minf(size.x, size.y) * 0.5


## Tâm đế theo tọa độ của cha.
func base_center() -> Vector2:
	return position + size * 0.5


## Dời đế tới `p` (tọa độ của cha).
func set_base_center(p: Vector2) -> void:
	position = p - size * 0.5


## Về chỗ authored trong scene (theo neo – đúng cả khi màn hình đổi cỡ).
func reset_base() -> void:
	offset_left = _home.x
	offset_top = _home.y
	offset_right = _home.z
	offset_bottom = _home.w
	set_knob(Vector2.ZERO)
	set_active(false)


## Cập nhật vị trí gốc về đúng offset hiện tại (dùng sau khi áp dụng bố cục tùy chỉnh).
func set_home_from_current() -> void:
	_home = Vector4(offset_left, offset_top, offset_right, offset_bottom)
	_layout_surface()


func set_knob(v: Vector2) -> void:
	var clamped := v.limit_length(1.0)
	if _knob != clamped:
		preview_knob = clamped


func set_active(v: bool) -> void:
	if _active != v:
		preview_active = v
