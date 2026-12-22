@tool
class_name TouchButton
extends Control

## Một nút tròn của điều khiển cảm ứng (ui/touch/touch_controls.tscn): nền tối trong mờ, viền màu `accent`, icon ở
## giữa, nhãn tùy chọn. Chỉ vẽ – không đọc chạm: `TouchControls` (cha) dò chạm theo `hit()` rồi gọi các setter
## trạng thái (`set_down`, `set_active`, `set_dimmed`, `set_locked`, `set_progress`, `set_glow`, `set_icon`, `set_core`).
## `style`: nút thường · Đánh thường kiểu MOBA · ô chiêu E / R (biểu tượng màu của cây kỹ năng, quầng màu vũ khí `core`).
## Đường kính = cạnh ngắn của khung Control (đặt cỡ trong scene, canvas tham chiếu 1152 × 648).

enum Style { PLAIN, ATTACK, SKILL }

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
@export var style: Style = Style.PLAIN:
	set(v):
		style = v
		_sync()
## Màu vũ khí – lòng nút của Đánh thường / chiêu
@export var core: Color = Color(0.95, 0.66, 0.23):
	set(v):
		core = v
		_sync()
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
## Biểu tượng là tranh màu: đang chọn thì giữ màu, chưa chọn thì tối đi (biểu tượng nét trắng: đang chọn tô sẫm trên nền vàng)
@export var colored_icon: bool = false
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
var _locked := false
var _aim := Vector2.ZERO
var _progress := -1.0
var _glow := false
var _disc: Control
var _disc_mat: ShaderMaterial
var _ripple_tw: Tween


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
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
	var rim_col := accent.lerp(Color(0.34, 0.33, 0.33), 0.65) if _dimmed and style != Style.PLAIN else accent
	_disc_mat.set_shader_parameter(&"accent", Color(rim_col.r, rim_col.g, rim_col.b, 1.0))
	_disc_mat.set_shader_parameter(&"rim", rim_ratio)
	_disc_mat.set_shader_parameter(&"style", int(style))
	_disc_mat.set_shader_parameter(&"core", core.lerp(Color(0.3, 0.3, 0.32), 0.75) if _dimmed else core)
	_disc_mat.set_shader_parameter(&"alpha_k", _dim_alpha())
	_disc_mat.set_shader_parameter(&"press_k", 0.92 if _down else 1.0)
	_disc_mat.set_shader_parameter(&"glow", 1.0 if _glow else 0.0)
	_disc_mat.set_shader_parameter(&"progress", _progress)


## Nút thường chưa dùng được thì mờ hẳn; ô chiêu giữ rõ nền, chỉ xám đi (vẫn nhận ra là chiêu gì)
func _dim_alpha() -> float:
	if not _dimmed:
		return 1.0
	return 0.42 if style == Style.PLAIN else 0.9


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
		if v and style == Style.ATTACK:
			_play_ripple()


## Vòng sóng loang ra mỗi lần nhấn Đánh thường
func _play_ripple() -> void:
	if _disc_mat == null or not is_inside_tree():
		return
	if _ripple_tw != null:
		_ripple_tw.kill()
	_ripple_tw = create_tween()
	_ripple_tw.tween_method(func(v: float) -> void: _disc_mat.set_shader_parameter(&"ripple", v), 0.0, 1.0, 0.28)
	_ripple_tw.tween_callback(func() -> void: _disc_mat.set_shader_parameter(&"ripple", -1.0))


func set_active(v: bool) -> void:
	if _active != v:
		_active = v
		_sync()


func set_dimmed(v: bool) -> void:
	if _dimmed != v:
		_dimmed = v
		_sync()


## Chiêu chưa học: ổ khóa đè lên biểu tượng
func set_locked(v: bool) -> void:
	if _locked != v:
		_locked = v
		queue_redraw()


## Hướng đang kéo để ngắm (mũi tên ở vành ngoài); ZERO = không ngắm
func set_aim(dir: Vector2) -> void:
	if _aim != dir:
		_aim = dir
		if _disc_mat != null:
			_disc_mat.set_shader_parameter(&"aim", dir)


func set_core(c: Color) -> void:
	if core != c:
		core = c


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
	var a := _dim_alpha()
	var press_k := 0.92 if _down else 1.0
	var rr := r * press_k
	if icon != null:
		var s := rr * 2.0 * icon_ratio
		var tint := Color(0.13, 0.1, 0.07, a) if _active and not colored_icon else Color(1, 1, 1, a)
		if colored_icon and not _active:
			tint = Color(0.52, 0.5, 0.5, a)
		if _dimmed and style != Style.PLAIN:
			tint = Color(0.5, 0.5, 0.54, a * (0.55 if _locked else 0.9))
		draw_texture_rect(icon, Rect2(c - Vector2(s, s) * 0.5, Vector2(s, s)), false, tint)
	if _locked:
		_draw_lock(c, rr * 0.3)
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


func _draw_lock(c: Vector2, s: float) -> void:
	var col := Color(0.96, 0.9, 0.78)
	var ink := Color(0.08, 0.06, 0.05, 0.9)
	var body := Rect2(c + Vector2(-s * 0.75, -s * 0.1), Vector2(s * 1.5, s * 1.15))
	var top := c + Vector2(0, -s * 0.15)
	draw_arc(top, s * 0.5, PI, TAU, 14, ink, s * 0.5)
	draw_arc(top, s * 0.5, PI, TAU, 14, col, s * 0.24)
	draw_rect(body.grow(s * 0.13), ink)
	draw_rect(body, col)
	draw_circle(body.get_center(), s * 0.2, ink)
