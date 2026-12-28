@tool
class_name TouchButton
extends Control

## Một nút tròn của điều khiển cảm ứng (ui/touch/touch_button.tscn): đĩa SDF vát kim loại, icon,
## ổ khóa SVG và nhãn dựng sẵn trong scene. THỤ ĐỘNG (ADR 0004 / ADR 0006): không đọc chạm, không
## tự dựng cây con, không preload shader, không nối signal và không vẽ bằng code. TouchHost dò chạm
## qua `TouchControls.button_at()` và đẩy trạng thái qua các setter công khai.
## Đường kính = cạnh ngắn của khung Control (đặt cỡ trong scene, canvas tham chiếu 1152 × 648).

enum Style { PLAIN, ATTACK, SKILL }

const DISC_EXTENT := 1.25

## Tên định danh nút do scene gán (TouchHost dùng để ánh xạ thao tác).
@export var id: StringName = &""
@export var icon: Texture2D = null:
	set(v):
		icon = v
		_sync()
## Ảnh ổ khóa dùng chung dựng sẵn trên node LockIcon.
@export var lock_icon: Texture2D = null:
	set(v):
		lock_icon = v
		_sync()
## Nhãn chữ (vd "Kiếm") – hiện theo `label_side`.
@export var label_text: String = "":
	set(v):
		label_text = v
		_sync()
## 0 = ẩn nhãn · 1 = bên trái nút · 2 = dưới nút.
@export_range(0, 2) var label_side: int = 0:
	set(v):
		label_side = v
		_sync()
@export var style: Style = Style.PLAIN:
	set(v):
		style = v
		_sync()
## Màu vũ khí – lòng nút của Đánh thường / ô chiêu.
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
## Màu nền khi đang chọn (vũ khí đang cầm).
@export var active_fill: Color = Color(0.93, 0.74, 0.36, 0.9):
	set(v):
		active_fill = v
		_sync()
## Biểu tượng là tranh màu: đang chọn thì giữ màu, chưa chọn thì tối đi (biểu tượng nét trắng: đang chọn tô sẫm trên nền vàng).
@export var colored_icon: bool = false:
	set(v):
		colored_icon = v
		_sync()
@export_range(0.2, 0.9) var icon_ratio: float = 0.5:
	set(v):
		icon_ratio = v
		_layout_parts()
@export_range(0.02, 0.2) var rim_ratio: float = 0.06:
	set(v):
		rim_ratio = v
		_sync()
## Nhận chạm rộng hơn hình vẽ (ngón tay to hơn con trỏ).
@export_range(1.0, 1.6) var hit_slop: float = 1.15
@export var label_font_size: int = 15:
	set(v):
		label_font_size = v
		_sync()

@export_group("Preview")
@export var active: bool = false:
	set(v):
		active = v
		_active = v
		_sync()
@export var dimmed: bool = false:
	set(v):
		dimmed = v
		_dimmed = v
		_sync()
@export var locked: bool = false:
	set(v):
		locked = v
		_locked = v
		_sync()
@export var glow: bool = false:
	set(v):
		glow = v
		_glow = v
		_sync()
@export_range(-1.0, 1.0, 0.01) var progress: float = -1.0:
	set(v):
		progress = v
		_progress = v
		_sync()
@export_group("")

@onready var _disc: ColorRect = %Disc
@onready var _icon_rect: TextureRect = %Icon
@onready var _lock_rect: TextureRect = %LockIcon
@onready var _label: Label = %Label

var _down := false
var _active := false
var _dimmed := false
var _locked := false
var _aim := Vector2.ZERO
var _progress := -1.0
var _glow := false
var _disc_mat: ShaderMaterial
var _ripple_tw: Tween


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	set_process(false)
	_active = active
	_dimmed = dimmed
	_locked = locked
	_glow = glow
	_progress = progress
	if _disc != null:
		_disc_mat = _disc.material as ShaderMaterial
		if _disc_mat != null:
			_disc_mat.set_shader_parameter(&"extent", DISC_EXTENT)
			_disc_mat.set_shader_parameter(&"aim", _aim)
	_layout_parts()
	_sync()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_layout_parts()


## Căn lại đĩa shader, biểu tượng, ổ khóa SVG và nhãn chữ theo cỡ hiện tại của nút.
func _layout_parts() -> void:
	if not is_node_ready():
		return
	var r := radius()
	if r <= 0.0:
		return
	var c := center()
	var rr := r * (0.92 if _down else 1.0)
	if _disc != null:
		var dr := r * DISC_EXTENT
		_disc.position = c - Vector2(dr, dr)
		_disc.size = Vector2(dr, dr) * 2.0
	if _icon_rect != null:
		var s := rr * 2.0 * icon_ratio
		_icon_rect.position = c - Vector2(s, s) * 0.5
		_icon_rect.size = Vector2(s, s)
	if _lock_rect != null:
		var ls := rr * 0.96
		_lock_rect.position = c - Vector2(ls, ls) * 0.5
		_lock_rect.size = Vector2(ls, ls)
	if _label != null and label_side != 0 and label_text != "":
		var ms := _label.get_combined_minimum_size()
		_label.size = ms
		if label_side == 1:
			_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			_label.position = Vector2(c.x - r - r * 0.25 - ms.x, c.y - ms.y * 0.5)
		else:
			_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			_label.position = Vector2(c.x - ms.x * 0.5, c.y + r + 4.0)


## Đẩy trạng thái sang shader đĩa và các node con dựng sẵn trong scene.
func _sync() -> void:
	if not is_node_ready():
		return
	var a := _dim_alpha()
	if _disc_mat != null:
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
		_disc_mat.set_shader_parameter(&"alpha_k", a)
		_disc_mat.set_shader_parameter(&"press_k", 0.92 if _down else 1.0)
		_disc_mat.set_shader_parameter(&"glow", 1.0 if _glow else 0.0)
		_disc_mat.set_shader_parameter(&"progress", _progress)
	if _icon_rect != null:
		_icon_rect.texture = icon
		_icon_rect.visible = icon != null
		var tint := Color(0.13, 0.1, 0.07, a) if _active and not colored_icon else Color(1, 1, 1, a)
		if colored_icon and not _active:
			tint = Color(0.52, 0.5, 0.5, a)
		if _dimmed and style != Style.PLAIN:
			tint = Color(0.5, 0.5, 0.54, a * (0.55 if _locked else 0.9))
		elif _locked:
			tint = Color(0.55, 0.52, 0.5, a * 0.65)
		_icon_rect.self_modulate = tint
	if _lock_rect != null:
		_lock_rect.texture = lock_icon
		_lock_rect.visible = _locked and lock_icon != null
		_lock_rect.self_modulate = Color(1.0, 1.0, 1.0, 1.0 if style != Style.PLAIN else maxf(a, 0.85))
	if _label != null:
		var show_label := label_side != 0 and label_text != ""
		_label.text = label_text
		_label.visible = show_label
		_label.add_theme_font_size_override("font_size", label_font_size)
		_label.self_modulate = Color(1.0, 1.0, 1.0, a)
	_layout_parts()


## Nút thường chưa dùng được thì mờ hẳn; ô chiêu giữ rõ nền, chỉ xám đi (vẫn nhận ra là chiêu gì).
func _dim_alpha() -> float:
	if not _dimmed:
		return 1.0
	return 0.42 if style == Style.PLAIN else 0.9


func radius() -> float:
	return minf(size.x, size.y) * 0.5


func center() -> Vector2:
	return size * 0.5


## Điểm `p` (tọa độ cục bộ của nút) có trúng nút không.
func hit(p: Vector2) -> bool:
	return p.distance_to(center()) <= radius() * hit_slop


func set_down(v: bool) -> void:
	if _down != v:
		_down = v
		_sync()
		if v and style == Style.ATTACK:
			_play_ripple()


## Vòng sóng loang ra mỗi lần nhấn Đánh thường.
func _play_ripple() -> void:
	if Engine.is_editor_hint() or _disc_mat == null or not is_inside_tree():
		return
	if _ripple_tw != null:
		_ripple_tw.kill()
	_ripple_tw = create_tween()
	_ripple_tw.tween_method(func(v: float) -> void: _disc_mat.set_shader_parameter(&"ripple", v), 0.0, 1.0, 0.28)
	_ripple_tw.tween_callback(func() -> void: _disc_mat.set_shader_parameter(&"ripple", -1.0))


func set_active(v: bool) -> void:
	if _active != v:
		active = v


func set_dimmed(v: bool) -> void:
	if _dimmed != v:
		dimmed = v


## Chiêu chưa học: hiện ổ khóa SVG đè lên biểu tượng.
func set_locked(v: bool) -> void:
	if _locked != v:
		locked = v


## Hướng đang kéo để ngắm (mũi tên ở vành ngoài); ZERO = không ngắm.
func set_aim(dir: Vector2) -> void:
	if _aim != dir:
		_aim = dir
		if _disc_mat != null:
			_disc_mat.set_shader_parameter(&"aim", dir)


func set_core(c: Color) -> void:
	if core != c:
		core = c


## Vòng tiến độ quanh viền (0..1); < 0 = không vẽ.
func set_progress(v: float) -> void:
	if not is_equal_approx(_progress, v):
		progress = v


## Nhịp sáng quanh nút (vd Nộ đầy).
func set_glow(v: bool) -> void:
	if _glow != v:
		glow = v


func set_icon(tex: Texture2D) -> void:
	if icon != tex:
		icon = tex
