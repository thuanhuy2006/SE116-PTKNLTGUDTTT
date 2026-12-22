extends RefCounted

## Bộ hình gỗ – giấy dùng chung cho mọi màn Vô Tận (Cửa hàng, chọn thẻ, gục ngã, tổng kết): hình trong SmithAtlas, phông,
## màu mực, và các hàm đặt hình / chữ / nút theo tọa độ hình phác cao 900 (nhân `k` ra màn thật).

const Atlas := preload("res://ui/endless/shop/smith_atlas.gd")
const UITheme := preload("res://ui/endless/endless_ui_theme.gd")
const FONT_H := preload("res://assets/fonts/philosopher_bold.ttf")
const FONT_B := preload("res://assets/fonts/be_vietnam_pro_medium.ttf")
const FONT_S := preload("res://assets/fonts/be_vietnam_pro_semibold.ttf")

const INK := Color("#4a2c17")
const INK_SOFT := Color("#8a5a2c")
const CREAM := Color("#ffe9b8")
const BTN_TEXT := Color("#fff5dc")
const GREEN := Color("#3f7d16")
const RED := Color("#b5371f")
const LEFT := HORIZONTAL_ALIGNMENT_LEFT
const MID := HORIZONTAL_ALIGNMENT_CENTER
const RIGHT := HORIZONTAL_ALIGNMENT_RIGHT
## Bề ngang thiết kế (cao luôn 900) của màn 16:9 và 20:9.
const WIDE_PC := 1600.0
const WIDE_PHONE := 2000.0

var k := 0.72
var wide_t := 0.0


## Tính tỉ lệ cho màn cỡ `size`; trả về cỡ màn theo đơn vị hình phác (cao ≥ 900).
func fit(size: Vector2) -> Vector2:
	k = minf(size.x / WIDE_PC, size.y / 900.0)
	var wide := size / k
	wide_t = clampf((wide.x - WIDE_PC) / (WIDE_PHONE - WIDE_PC), 0.0, 1.0)
	return wide


## Số đo theo độ dài màn hình: `pc` ở 16:9, `phone` ở 20:9.
func _v(pc: float, phone: float) -> float:
	return lerpf(pc, phone, wide_t)


# --- Khối dựng ----------------------------------------------------------------------------------------

func _place(parent: Control, c: Control, x: float, y: float, w: float, h: float) -> void:
	if not c is BaseButton:
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(c)
	c.position = Vector2(x, y) * k
	c.size = Vector2(w, h) * k


func _group(parent: Control, n: String, x: float, y: float, w: float, h: float) -> Control:
	var c := Control.new()
	c.name = n
	_place(parent, c, x, y, w, h)
	return c


## Hình trong atlas, đặt theo khung (phần bóng tự tràn ra ngoài). w/h bỏ trống = cỡ gốc.
func _img(parent: Control, id: StringName, x: float, y: float, w: float = -1.0, h: float = -1.0) -> TextureRect:
	var t := TextureRect.new()
	t.texture = Atlas.tex(id)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_SCALE
	var o := Atlas.spill(id)
	var base := (t.texture as AtlasTexture).region.size / Atlas.SCALE - Vector2(o, o) * 2.0
	var sx := w / base.x if w > 0.0 else 1.0
	var sy := h / base.y if h > 0.0 else 1.0
	_place(parent, t, x - o * sx, y - o * sy, (base.x + 2.0 * o) * sx, (base.y + 2.0 * o) * sy)
	return t


func _panel(parent: Control, id: StringName, x: float, y: float, w: float, h: float, corner: float) -> Panel:
	var p := Panel.new()
	p.add_theme_stylebox_override(&"panel", Atlas.box(id, corner, k))
	_place(parent, p, x, y, w, h)
	return p


## Chữ một dòng; dài hơn khung thì thu nhỏ vừa khít, không cắt.
func _text(parent: Control, s: String, x: float, y: float, w: float, h: float, size: float, color: Color = INK,
		font: Font = FONT_B, align: int = LEFT, outline: bool = false) -> Label:
	var l := Label.new()
	l.text = s
	l.add_theme_font_override(&"font", font)
	var px := maxi(roundi(size * k), 8)
	while px > 8 and font.get_string_size(s, align, -1, px).x > w * k:
		px -= 1
	l.add_theme_font_size_override(&"font_size", px)
	l.add_theme_color_override(&"font_color", color)
	if outline:
		l.add_theme_color_override(&"font_outline_color", Color(0.08, 0.04, 0.02, 0.9))
		l.add_theme_constant_override(&"outline_size", maxi(roundi(5 * k), 3))
	l.horizontal_alignment = align as HorizontalAlignment
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_place(parent, l, x, y, w, h)
	return l


## Đoạn văn nhiều dòng, trả về chiều cao đã dùng (đơn vị hình phác). Cao quá `max_h` thì thu nhỏ chữ.
func _para(parent: Control, s: String, x: float, y: float, w: float, size: float, color: Color = INK, font: Font = FONT_B,
		max_h: float = INF) -> float:
	var px := maxi(roundi(size * k), 8)
	var h := font.get_multiline_string_size(s, LEFT, w * k, px).y / k
	while h > max_h and px > 8:
		px -= 1
		h = font.get_multiline_string_size(s, LEFT, w * k, px).y / k
	var l := Label.new()
	l.add_theme_font_override(&"font", font)
	l.add_theme_font_size_override(&"font_size", px)
	l.add_theme_color_override(&"font_color", color)
	l.add_theme_constant_override(&"line_spacing", 0)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# đặt khung trước, gán chữ sau: gán lúc bề ngang còn 0 thì Label tính mỗi chữ một dòng, khung cao vọt
	_place(parent, l, x, y, w, h)
	l.text = s
	l.size = Vector2(w, h) * k
	return h


func _icon(parent: Control, id: String, x: float, y: float, s: float, tint: Color = Color.WHITE) -> Control:
	var c := UITheme.create_icon(id, Vector2.ZERO, tint)
	_place(parent, c, x, y, s, s)
	return c


## Nút vẽ bằng khung `id` trong atlas (trống = trong suốt, phủ lên hình). `into` = nút có sẵn (ô kéo thả).
func _button(parent: Control, n: String, id: StringName, x: float, y: float, w: float, h: float, corner: float, cb: Callable,
		enabled: bool = true, off_id: StringName = &"", into: Button = null) -> Button:
	var b := into if into != null else Button.new()
	b.name = n
	b.disabled = not enabled
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if enabled else Control.CURSOR_ARROW
	var tints := {&"hover": Color(1.1, 1.08, 1.04), &"pressed": Color(0.84, 0.82, 0.8)}
	for st: StringName in [&"normal", &"hover", &"pressed", &"disabled", &"focus"]:
		var use := off_id if st == &"disabled" and off_id != &"" else id
		var empty := use == &"" or st == &"focus"
		b.add_theme_stylebox_override(st, StyleBoxEmpty.new() if empty else Atlas.box(use, corner, k, tints.get(st, Color.WHITE)))
	if cb.is_valid():
		b.pressed.connect(cb)
	_place(parent, b, x, y, w, h)
	return b


func _stars(parent: Control, cx: float, y: float, star: int, s: float) -> void:
	for i in star:
		_img(parent, &"star", cx - star * s * 0.5 + i * s, y, s, s)


func _price(parent: Control, cost: String, cx: float, cy: float, size: float) -> void:
	var w := FONT_H.get_string_size(cost, LEFT, -1, 100).x / 100.0 * size + 4.0
	var x := cx - (size + 6.0 + w) * 0.5
	_img(parent, &"coin", x, cy - size * 0.5, size, size)
	_text(parent, cost, x + size + 6.0, cy - size, w, size * 2.0 - 3.0, size, Color("#fff2cf"), FONT_H)


func _frame(parent: Control, biome: String, x: float, y: float, w: float, h: float) -> TextureRect:
	var t := TextureRect.new()
	t.texture = UITheme.frame_texture(biome)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_SCALE
	_place(parent, t, x, y, w, h)
	return t


## Bảng tên bằng gỗ, tâm ngang `cx`.
func _sign(parent: Control, s: String, cx: float, y: float, w: float) -> Label:
	_panel(parent, &"sign_on", cx - w * 0.5, y, w, 84, 12)
	var l := _text(parent, s, cx - w * 0.5 + 16, y, w - 32, 80, 46, CREAM, FONT_H, MID, true)
	l.name = "Sign"
	return l


## Đoạn văn căn giữa; `outline` = viền tối cho chữ sáng nằm trên tranh.
func _para_mid(parent: Control, s: String, x: float, y: float, w: float, size: float, color: Color, max_h: float = INF,
		outline: bool = false, font: Font = FONT_B) -> float:
	var h := _para(parent, s, x, y, w, size, color, font, max_h)
	var l := parent.get_child(parent.get_child_count() - 1) as Label
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if outline:
		l.add_theme_color_override(&"font_outline_color", Color(0.02, 0.03, 0.06, 0.9))
		l.add_theme_constant_override(&"outline_size", maxi(roundi(6 * k), 3))
	return h


## Hình ngoài atlas
func _pic(parent: Control, tex: Texture2D, x: float, y: float, s: float, tint: Color = Color.WHITE) -> TextureRect:
	var t := TextureRect.new()
	t.texture = tex
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.modulate = tint
	_place(parent, t, x, y, s, s)
	return t


## Tranh trong assets/ui/endless/art (tools/blender/endless_icons/card_art.py), rộng `w`, cao theo tỉ lệ ảnh.
func _art(parent: Control, id: String, x: float, y: float, w: float) -> TextureRect:
	var t := _pic(parent, load("res://assets/ui/endless/art/%s.webp" % id), x, y, w)
	t.name = "Art_" + id
	t.size.y = t.size.x * t.texture.get_height() / t.texture.get_width()
	t.pivot_offset = t.size * 0.5
	return t


## Tranh hình thoi của một Lõi, vừa khít ô `core` cỡ `s` đặt tại (x, y).
func _core(parent: Control, id: String, x: float, y: float, s: float) -> Control:
	return _icon(parent, id, x - s * 0.252, y - s * 0.252, s * 1.504)
