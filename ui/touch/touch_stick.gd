@tool
class_name TouchStick
extends Control

## Joystick ảo của điều khiển cảm ứng: đế tròn viền vàng + 4 mũi chỉ hướng + núm. Chỉ vẽ – `TouchControls` (cha)
## dò chạm, dời đế tới chỗ ngón cái đặt xuống (`set_base_center`) và đẩy núm (`set_knob`, vectơ −1..1).
## Đường kính đế = cạnh ngắn của khung Control (đặt trong scene); về chỗ cũ bằng `reset_base`.

@export var rim: Color = Color(0.93, 0.74, 0.36):
	set(v):
		rim = v
		queue_redraw()
@export var fill: Color = Color(0.05, 0.06, 0.08, 0.32):
	set(v):
		fill = v
		queue_redraw()
@export var knob_color: Color = Color(0.35, 0.25, 0.12, 0.92):
	set(v):
		knob_color = v
		queue_redraw()
## Bán kính núm so với bán kính đế
@export_range(0.2, 0.7) var knob_ratio: float = 0.4:
	set(v):
		knob_ratio = v
		queue_redraw()

var _knob := Vector2.ZERO
var _home := Vector4.ZERO      # offset trái / trên / phải / dưới authored trong scene (theo neo)
var _active := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_home = Vector4(offset_left, offset_top, offset_right, offset_bottom)


func radius() -> float:
	return minf(size.x, size.y) * 0.5


## Tâm đế theo tọa độ của cha
func base_center() -> Vector2:
	return position + size * 0.5


## Dời đế tới `p` (tọa độ của cha)
func set_base_center(p: Vector2) -> void:
	position = p - size * 0.5


## Về chỗ authored trong scene (theo neo – đúng cả khi màn hình đổi cỡ)
func reset_base() -> void:
	offset_left = _home.x
	offset_top = _home.y
	offset_right = _home.z
	offset_bottom = _home.w
	set_knob(Vector2.ZERO)
	set_active(false)


## Cập nhật vị trí gốc về đúng offset hiện tại (dùng sau khi áp dụng bố cục tùy chỉnh)
func set_home_from_current() -> void:
	_home = Vector4(offset_left, offset_top, offset_right, offset_bottom)
	queue_redraw()


func set_knob(v: Vector2) -> void:
	if _knob != v:
		_knob = v.limit_length(1.0)
		queue_redraw()


func set_active(v: bool) -> void:
	if _active != v:
		_active = v
		queue_redraw()


func _draw() -> void:
	var r := radius()
	if r <= 1.0:
		return
	var c := size * 0.5
	var w := maxf(2.0, r * 0.045)
	var a := 1.0 if _active else 0.85
	draw_circle(c, r, Color(fill.r, fill.g, fill.b, fill.a * (1.25 if _active else 1.0)))
	draw_arc(c, r - w * 0.5, 0.0, TAU, 72, Color(rim.r, rim.g, rim.b, a), w, true)
	draw_arc(c, r * 0.8, 0.0, TAU, 72, Color(rim.r, rim.g, rim.b, 0.22 * a), maxf(1.0, w * 0.45), true)
	# 4 mũi chỉ hướng
	for i in 4:
		var d := Vector2.RIGHT.rotated(i * PI * 0.5)
		var tip := c + d * r * 0.86
		var side := d.orthogonal() * r * 0.07
		var back := c + d * r * 0.74
		draw_colored_polygon(PackedVector2Array([tip, back + side, back - side]), Color(rim.r, rim.g, rim.b, 0.7 * a))
	var kr := r * knob_ratio
	var kc := c + _knob * (r - kr * 0.6)
	draw_circle(kc + Vector2(0, kr * 0.08), kr, Color(0, 0, 0, 0.3))
	draw_circle(kc, kr, knob_color)
	draw_arc(kc, kr - w * 0.5, 0.0, TAU, 48, Color(rim.r, rim.g, rim.b, a), w, true)
	draw_circle(kc - Vector2(kr, kr) * 0.25, kr * 0.35, Color(1, 1, 1, 0.08))
