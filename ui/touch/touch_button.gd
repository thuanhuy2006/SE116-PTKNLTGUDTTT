@tool
class_name TouchButton
extends Control

## Một nút tròn của điều khiển cảm ứng (ui/touch/touch_controls.tscn): nền tối trong mờ, viền màu `accent`, icon ở
## giữa, nhãn tùy chọn. Chỉ vẽ – không đọc chạm: `TouchControls` (cha) dò chạm theo `hit()` rồi gọi các setter
## trạng thái (`set_down`, `set_active`, `set_dimmed`, `set_progress`, `set_glow`, `set_icon`).
## Đường kính = cạnh ngắn của khung Control (đặt cỡ trong scene, canvas tham chiếu 1152 × 648).

## Tên nút – TouchControls phát lại trong `button_changed(id, down)`
@export var id: StringName = &""
@export var icon: Texture2D = null:
	set(v):
		icon = v
		queue_redraw()
## Nhãn chữ (vd "Kiếm") – vẽ theo `label_side`
@export var label_text: String = "":
	set(v):
		label_text = v
		queue_redraw()
## 0 = không vẽ nhãn · 1 = bên trái nút · 2 = dưới nút
@export_range(0, 2) var label_side: int = 0:
	set(v):
		label_side = v
		queue_redraw()
@export var accent: Color = Color(0.93, 0.74, 0.36):
	set(v):
		accent = v
		_sync()
@export var fill: Color = Color(0.05, 0.06, 0.08, 0.45):
	set(v):
		fill = v
		_sync()
## Màu nền khi đang chọn (vũ khí đang cầm)
@export var active_fill: Color = Color(0.93, 0.74, 0.36, 0.9):
	set(v):
		active_fill = v
		_sync()
@export_range(0.2, 0.9) var icon_ratio: float = 0.5:
	set(v):
		icon_ratio = v
		queue_redraw()
@export_range(0.02, 0.2) var rim_ratio: float = 0.06:
	set(v):
		rim_ratio = v
		_sync()
## Nhận chạm rộng hơn hình vẽ (ngón tay to hơn con trỏ)
@export_range(1.0, 1.6) var hit_slop: float = 1.15
@export var label_font_size: int = 15

## Đĩa nền + viền + vòng tiến độ + nhịp sáng vẽ bằng 1 shader trên 1 ô vuông (node con vẽ sau lưng nút); `_draw` của
## nút chỉ còn icon + nhãn. Trước 12/2026 mỗi nút ~10 lần vẽ (hình tròn / cung chống răng cưa riêng từng lệnh) – bộ nút
## cảm ứng ~124 lần vẽ, khung +5 ms trên điện thoại.
const DISC_SHADER := preload("res://ui/touch/touch_button_disc.gdshader")
const DISC_EXTENT := 1.25

var _down := false
var _active := false
var _dimmed := false
var _progress := -1.0
var _glow := false
var _disc: Control
var _disc_mat: ShaderMaterial


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(false)
	_disc_mat = ShaderMaterial.new()
	_disc_mat.shader = DISC_SHADER
	_disc_mat.set_shader_parameter(&"extent", DISC_EXTENT)
	_disc = Control.new()
	_disc.name = "Disc"
	_disc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_disc.show_behind_parent = true
	_disc.material = _disc_mat
	_disc.draw.connect(func() -> void: _disc.draw_rect(Rect2(Vector2.ZERO, _disc.size), Color.WHITE))
	add_child(_disc, false, Node.INTERNAL_MODE_FRONT)
	_layout_disc()
	_sync()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_layout_disc()


func _layout_disc() -> void:
	if _disc == null:
		return
	var r := radius() * DISC_EXTENT
	_disc.position = center() - Vector2(r, r)
	_disc.size = Vector2(r, r) * 2.0
	_disc.queue_redraw()


## Đẩy trạng thái sang shader đĩa (không vẽ lại gì – shader tự đọc)
func _sync() -> void:
	queue_redraw()   # icon đổi màu khi đang chọn / mờ
	if _disc_mat == null:
		return
	var bg := active_fill if _active else fill
	if _down:
		bg = bg.lightened(0.25)
		bg.a = maxf(bg.a, 0.6)
	_disc_mat.set_shader_parameter(&"bg_color", bg)
	_disc_mat.set_shader_parameter(&"accent", Color(accent.r, accent.g, accent.b, 1.0))
	_disc_mat.set_shader_parameter(&"rim", rim_ratio)
	_disc_mat.set_shader_parameter(&"alpha_k", 0.42 if _dimmed else 1.0)
	_disc_mat.set_shader_parameter(&"press_k", 0.92 if _down else 1.0)
	_disc_mat.set_shader_parameter(&"glow", 1.0 if _glow else 0.0)
	_disc_mat.set_shader_parameter(&"progress", _progress)


func radius() -> float:
	return minf(size.x, size.y) * 0.5


func center() -> Vector2:
	return size * 0.5


## Điểm `p` (tọa độ cục bộ của nút) có trúng nút không
func hit(p: Vector2) -> bool:
	return p.distance_to(center()) <= radius() * hit_slop


func set_down(v: bool) -> void:
	if _down != v:
		_down = v
		_sync()


func set_active(v: bool) -> void:
	if _active != v:
		_active = v
		_sync()


func set_dimmed(v: bool) -> void:
	if _dimmed != v:
		_dimmed = v
		_sync()


## Vòng tiến độ quanh viền (0..1); < 0 = không vẽ
func set_progress(v: float) -> void:
	if not is_equal_approx(_progress, v):
		_progress = v
		_sync()


## Nhịp sáng quanh nút (vd Nộ đầy)
func set_glow(v: bool) -> void:
	if _glow != v:
		_glow = v
		_sync()   # nhịp sáng chạy trong shader (TIME) – không cần vẽ lại mỗi khung


func set_icon(tex: Texture2D) -> void:
	if icon != tex:
		icon = tex


func _draw() -> void:
	var r := radius()
	if r <= 1.0:
		return
	var c := center()
	var a := 0.42 if _dimmed else 1.0
	var press_k := 0.92 if _down else 1.0
	var rr := r * press_k
	if icon != null:
		var s := rr * 2.0 * icon_ratio
		var tint := Color(0.13, 0.1, 0.07, a) if _active else Color(1, 1, 1, a)
		draw_texture_rect(icon, Rect2(c - Vector2(s, s) * 0.5, Vector2(s, s)), false, tint)
	if label_side != 0 and label_text != "":
		var f := get_theme_default_font()
		var fs := label_font_size
		var ts := f.get_string_size(label_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
		var pos: Vector2
		if label_side == 1:
			pos = Vector2(c.x - r - r * 0.25 - ts.x, c.y + ts.y * 0.32)
		else:
			pos = Vector2(c.x - ts.x * 0.5, c.y + r + ts.y * 0.95)
		draw_string_outline(f, pos, label_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 5, Color(0, 0, 0, 0.75 * a))
		draw_string(f, pos, label_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 0.97, 0.9, a))
