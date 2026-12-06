extends Control

## Lớp nền cho mọi modal của Chế độ Vô Tận (Chọn Vũ khí, Chọn Lõi/Echo, Shop, Hồi sinh, Tổng kết).
## - open(): nhớ `get_tree().paused` + `Input.mouse_mode`, dừng game (nếu `pause_game`), hiện chuột.
## - close(): trả NGUYÊN trạng thái đã nhớ + tắt chế độ Soi sân đấu.
## - Chế độ Soi Sân Đấu (`set_peek`): ẩn Dim & Center (vẫn giữ cây tạm dừng) để người chơi quan sát sân.

signal closed

const UITheme := preload("res://ui/endless/endless_ui_theme.gd")
const PRIMARY_BUTTON := preload("res://ui/components/primary_action_button.tscn")
const SECONDARY_BUTTON := preload("res://ui/components/secondary_action_button.tscn")
const TEXT_COLOR := UITheme.COLOR_TEXT
const ACCENT_COLOR := UITheme.COLOR_GOLD
const RARITY_COLORS := UITheme.RARITY_COLORS
const RARITY_NAMES := UITheme.RARITY_NAMES
const WEAPON_NAMES := {&"Sword": "Kiếm", &"Fan": "Quạt", &"Gun": "Súng", &"Hammer": "Búa"}

@export var pause_game: bool = true
@export var allow_peek: bool = true

@onready var title_label: Label = %Title
@onready var content: VBoxContainer = %Content

var is_open: bool = false
var is_peeking: bool = false
var _prev_paused: bool = false
var _prev_mouse: Input.MouseMode = Input.MOUSE_MODE_VISIBLE
var _peek_btn: Button = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if title_label != null:
		title_label.add_theme_font_override(&"font", UITheme.title_font())
		title_label.add_theme_color_override(&"font_color", UITheme.COLOR_GOLD_BRIGHT)
	_ensure_peek_button()
	hide()


func _ensure_peek_button() -> void:
	if not allow_peek or _peek_btn != null:
		return
	var btn := Button.new()
	btn.name = "PeekButton"
	btn.text = "  Soi Sân Đấu"
	btn.icon = null
	btn.custom_minimum_size = Vector2(158, 36)
	btn.anchor_left = 1.0
	btn.anchor_right = 1.0
	btn.anchor_top = 0.0
	btn.anchor_bottom = 0.0
	btn.offset_left = -176.0
	btn.offset_top = 14.0
	btn.offset_right = -18.0
	btn.offset_bottom = 50.0
	btn.z_index = 20
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UITheme.apply_button_styles(btn, Color(0.08, 0.12, 0.11, 0.92), UITheme.COLOR_GOLD_DIM, 18)
	btn.add_theme_font_size_override(&"font_size", 13)
	var eye := UITheme.create_icon("eye", Vector2(20, 20), UITheme.COLOR_GOLD_BRIGHT)
	eye.position = Vector2(10, 8)
	btn.add_child(eye)
	btn.pressed.connect(toggle_peek)
	add_child(btn)
	_peek_btn = btn


func set_peek(enabled: bool) -> void:
	is_peeking = enabled and allow_peek
	var dim := get_node_or_null("Dim") as CanvasItem
	var center := get_node_or_null("Center") as CanvasItem
	if dim != null:
		dim.visible = not is_peeking
	if center != null:
		center.visible = not is_peeking
	mouse_filter = Control.MOUSE_FILTER_IGNORE if is_peeking else Control.MOUSE_FILTER_STOP
	if _peek_btn != null:
		_peek_btn.visible = allow_peek
		_peek_btn.text = "  Quay Lại Bảng" if is_peeking else "  Soi Sân Đấu"


func toggle_peek() -> void:
	set_peek(not is_peeking)


func open() -> void:
	set_peek(false)
	if is_open:
		refresh()
		return
	is_open = true
	_prev_paused = get_tree().paused
	_prev_mouse = Input.mouse_mode
	if pause_game:
		get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	show()
	refresh()
	_focus_first.call_deferred()


func close() -> void:
	set_peek(false)
	if not is_open:
		return
	is_open = false
	hide()
	if is_inside_tree():
		get_tree().paused = _prev_paused
	Input.mouse_mode = _prev_mouse
	closed.emit()


func _exit_tree() -> void:
	if is_open:
		is_open = false
		get_tree().paused = _prev_paused
		Input.mouse_mode = _prev_mouse


func refresh() -> void:
	pass


func _focus_first() -> void:
	for b in find_children("*", "BaseButton", true, false):
		var btn := b as BaseButton
		if btn == _peek_btn:
			continue
		if btn.is_visible_in_tree() and not btn.disabled:
			btn.grab_focus()
			return


# --- Tiện ích dựng nội dung ---------------------------------------------------------

func clear_children(node: Node) -> void:
	for c in node.get_children():
		node.remove_child(c)
		c.queue_free()


func make_button(text: String, primary: bool = false, min_size: Vector2 = Vector2(220, 46), font_size: int = 18) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_size_override(&"font_size", font_size)
	if primary:
		UITheme.apply_button_styles(b, Color(0.24, 0.18, 0.08, 0.96), UITheme.COLOR_GOLD, 8)
	else:
		UITheme.apply_button_styles(b, Color(0.09, 0.13, 0.12, 0.96), UITheme.COLOR_GOLD_DIM, 8)
	return b


func make_label(text: String, font_size: int = 16, color: Color = TEXT_COLOR, center: bool = false, bold: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override(&"font", UITheme.bold_font() if bold else UITheme.body_font())
	l.add_theme_font_size_override(&"font_size", font_size)
	l.add_theme_color_override(&"font_color", color)
	l.add_theme_color_override(&"font_outline_color", Color(0, 0, 0, 0.78))
	l.add_theme_constant_override(&"outline_size", 3)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if center:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


func make_row(separation: int = 12) -> HBoxContainer:
	var r := HBoxContainer.new()
	r.add_theme_constant_override(&"separation", separation)
	r.alignment = BoxContainer.ALIGNMENT_CENTER
	return r


static func weapon_name(w: Variant) -> String:
	return String(WEAPON_NAMES.get(StringName(String(w)), String(w)))


func erm() -> Node:
	return get_tree().root.get_node_or_null("EndlessRunManager") if is_inside_tree() else null
