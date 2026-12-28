class_name EndlessModalBase
extends Control

## Lớp nền cho mọi modal của Chế độ Vô Tận (Chọn Vũ khí, Chọn Lõi/Echo, Shop, Hồi sinh, Tổng kết).
## - open(): nhớ `get_tree().paused` + `Input.mouse_mode`, dừng game (nếu `pause_game`), hiện chuột.
## - close(): trả NGUYÊN trạng thái đã nhớ + tắt chế độ Soi sân đấu.
## - Chế độ Soi Sân Đấu (`set_peek`): ẩn Dim & Center (vẫn giữ cây tạm dừng) để người chơi quan sát sân.

signal closed

const UITheme := preload("res://ui/endless/endless_ui_theme.gd")
const Kit := preload("res://ui/endless/shop/smith_kit.gd")
## Quầng sáng tròn dùng chung (đèn lồng, sau tranh Lõi / Echo)
static var UI_GLOW := _make_glow()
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
## Bộ dựng hình gỗ – giấy (màn chọn thẻ, gục ngã, tổng kết); đơn vị hình phác, xem smith_kit.gd
var kit := Kit.new()
## Cỡ màn theo đơn vị hình phác (cao 900), có sau `begin_board()`
var wide := Vector2(1600, 900)


static func _make_glow() -> GradientTexture2D:
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(1.0, 0.78, 0.4, 0.62), Color(1.0, 0.55, 0.18, 0.2), Color(1.0, 0.4, 0.1, 0.0)])
	g.offsets = PackedFloat32Array([0.0, 0.42, 1.0])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.width = 128
	t.height = 128
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	return t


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
	btn.tooltip_text = "Ẩn / hiện để nhìn sân"
	btn.custom_minimum_size = Vector2(64, 52)
	btn.anchor_left = 1.0
	btn.anchor_right = 1.0
	btn.anchor_top = 0.0
	btn.anchor_bottom = 0.0
	btn.offset_left = -82.0
	btn.offset_top = 14.0
	btn.offset_right = -18.0
	btn.offset_bottom = 66.0
	btn.z_index = 20
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for st: StringName in [&"normal", &"hover", &"pressed", &"focus"]:
		btn.add_theme_stylebox_override(st, Kit.Atlas.box(&"chip", 20, 0.72, Color(1.15, 1.12, 1.05) if st == &"hover" else Color.WHITE))
	var eye := UITheme.create_icon("eye", Vector2(30, 30), Kit.CREAM)
	eye.position = Vector2(17, 11)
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
		_peek_btn.modulate.a = 1.0 if is_peeking else 0.75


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


## Xóa nội dung cũ, trả về bảng phủ kín màn để đặt hình bằng `kit` (tọa độ hình phác, x 0..wide.x, y 0..900).
func begin_board() -> Control:
	clear_children(content)
	title_label.hide()
	var vp := get_viewport_rect().size
	if vp.x <= 10.0:
		vp = Vector2(1152, 648)
	wide = kit.fit(vp)
	var b := Control.new()
	b.name = "Board"
	b.custom_minimum_size = vp
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(b)
	# màn cao hơn 16:9 (máy tính bảng): cả bảng nằm giữa theo chiều dọc
	return kit._group(b, "Mid", 0, (wide.y - 900.0) * 0.5, wide.x, 900)


## Cảnh nền của các màn chọn thẻ: vùng tối quanh mép, mái bạt trên cùng, đèn lồng đung đưa, rồi bảng tên treo dây.
## `edge` = mép ngoài hàng thẻ tính từ giữa màn: còn chỗ (điện thoại) thì treo đèn lớn hai bên, không thì đèn nhỏ cạnh bảng.
func dress_board(b: Control, title: String, sign_y: float, edge: float) -> void:
	var top := -b.position.y / kit.k
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(1.0, 0.72, 0.36, 0.16), Color(0.1, 0.05, 0.02, 0.0), Color(0.05, 0.02, 0.01, 0.78)])
	g.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.width = 128
	tex.height = 128
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.46)
	tex.fill_to = Vector2(1.08, 1.0)
	var glow := kit._pic(b, tex, 0, top, 10)
	glow.size = Vector2(wide.x, wide.y) * kit.k
	var cx := wide.x * 0.5
	var big := cx - edge > 150.0
	for side: float in [-1.0, 1.0]:
		var lw := 118.0 if big else 66.0
		var x := cx + side * (edge + 82.0 if big else 330.0)
		_lantern(b, x, top, 190.0 if big else 44.0, lw, side)
	var n := ceili(wide.x / 160.0)
	for i in n:
		kit._img(b, &"awning", i * 160.0, top - 44.0, 160.5, 104)
	for sx: float in [-160.0, 160.0]:
		kit._panel(b, &"strap", cx + sx - 5.0, top - 10.0, 10, sign_y - top + 24.0, 4)
	kit._sign(b, title, cx, sign_y, 470)


func _lantern(b: Control, x: float, top: float, drop: float, w: float, side: float) -> void:
	var pivot := kit._group(b, "Lantern", x, top, 0, 0)
	kit._panel(pivot, &"strap", -3, 0, 6, drop + 6.0, 3)
	var h := kit._pic(pivot, UI_GLOW, -w * 1.7, drop + w * 0.72 - w * 1.7, w * 3.4)
	kit._art(pivot, "lantern", -w * 0.5, drop, w)
	pivot.rotation_degrees = 2.4 * side
	var tw := pivot.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	tw.tween_property(pivot, "rotation_degrees", -2.4 * side, 2.3)
	tw.tween_property(pivot, "rotation_degrees", 2.4 * side, 2.3)
	var fl := h.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	fl.tween_property(h, "modulate:a", 0.68, 0.9)
	fl.tween_property(h, "modulate:a", 1.0, 0.7)


## Nhấp nhô / phập phồng mãi (tranh trên thẻ); chạy cả khi game dừng vì modal luôn xử lý.
static func idle(node: Control, prop: String, a: Variant, b: Variant, secs: float) -> void:
	node.set_indexed(prop, a)
	var tw := node.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	tw.tween_property(node, prop, b, secs)
	tw.tween_property(node, prop, a, secs)


## Nút phủ hình `id` của kit, bấm được bằng cả chuột lẫn phím.
func board_button(parent: Control, n: String, id: StringName, rect: Rect2, corner: float, cb: Callable, enabled: bool = true,
		off_id: StringName = &"") -> Button:
	var b: Button = kit._button(parent, n, id, rect.position.x, rect.position.y, rect.size.x, rect.size.y, corner, cb, enabled, off_id)
	b.focus_mode = Control.FOCUS_ALL
	return b


## Thẻ khung vùng đất (tranh trong assets/ui/endless/frames), có vệt sáng + hạt bay như cũ.
func frame_card(parent: Control, n: String, biome: String, accent: Color, rect: Rect2, cb: Callable, phase: float) -> Button:
	var b := board_button(parent, n, &"", rect, 0.0, cb)
	kit._frame(b, biome, 0, 0, rect.size.x, rect.size.y)
	var fx: GDScript = load("res://ui/endless/endless_ui_fx.gd")
	var sheen: ShaderMaterial = fx.add_framed_card_fx(b, biome, accent, b.size.x, b.size.y, phase)
	fx.attach_card_hover(b, sheen, 0.30, 0.72)
	b.mouse_entered.connect(func() -> void: b.modulate = Color(1.08, 1.07, 1.02))
	b.mouse_exited.connect(func() -> void: b.modulate = Color.WHITE)
	return b


# --- Tiện ích dựng nội dung ---------------------------------------------------------

func clear_children(node: Node) -> void:
	for c in node.get_children():
		node.remove_child(c)
		c.queue_free()


static func weapon_name(w: Variant) -> String:
	return String(WEAPON_NAMES.get(StringName(String(w)), String(w)))


func erm() -> Node:
	return get_tree().root.get_node_or_null("EndlessRunManager") if is_inside_tree() else null
