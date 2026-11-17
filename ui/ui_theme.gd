class_name UITheme
extends RefCounted

## Bảng màu và các hàm dựng control dùng chung cho menu, chọn màn, pause, cài đặt.
## Kích thước tính theo khung 1152 × 648 (project dùng stretch canvas_items nên tự phóng to).
## Muốn đổi giao diện toàn bộ menu: sửa các hằng màu / cỡ chữ ở đây.

const PANEL_BG := Color(0.12, 0.17, 0.14)            # xanh rừng thẫm (đặc, để bảng chồng lên nhau không lộ chữ)
const PANEL_BORDER := Color(0.91, 0.75, 0.48)        # vàng kem
const TEXT := Color(0.98, 0.95, 0.88)
const TEXT_DARK := Color(0.17, 0.11, 0.08)
const ACCENT := Color(0.95, 0.65, 0.26)              # cam của Foxy
const ACCENT_HOVER := Color(1.0, 0.75, 0.37)
const ACCENT_PRESSED := Color(0.85, 0.54, 0.17)
const SECONDARY := Color(0.2, 0.27, 0.23)
const SECONDARY_HOVER := Color(0.27, 0.36, 0.3)
const LOCKED := Color(0.32, 0.31, 0.3)
const DIM := Color(0.0, 0.0, 0.0, 0.55)


static func box(bg: Color, border: Color = Color.TRANSPARENT, radius := 14, border_w := 0, pad := 12) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(border_w)
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(pad)
	s.shadow_color = Color(0, 0, 0, 0.35)
	s.shadow_size = 4 if bg.a > 0.5 else 0
	s.shadow_offset = Vector2(0, 3)
	return s


## Nút chính (cam) hoặc phụ (xanh thẫm). `min_size` theo khung 1152 × 648.
static func button(text: String, primary := true, min_size := Vector2(240, 56), font_size := 26) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.focus_mode = Control.FOCUS_ALL
	b.add_theme_font_size_override("font_size", font_size)
	var bg := ACCENT if primary else SECONDARY
	var hover := ACCENT_HOVER if primary else SECONDARY_HOVER
	var pressed := ACCENT_PRESSED if primary else SECONDARY.darkened(0.2)
	var fg := TEXT_DARK if primary else TEXT
	b.add_theme_stylebox_override("normal", box(bg, PANEL_BORDER, 16, 3))
	b.add_theme_stylebox_override("hover", box(hover, PANEL_BORDER, 16, 3))
	b.add_theme_stylebox_override("pressed", box(pressed, PANEL_BORDER, 16, 3))
	b.add_theme_stylebox_override("disabled", box(LOCKED, LOCKED.darkened(0.3), 16, 3))
	b.add_theme_stylebox_override("focus", box(Color.TRANSPARENT, TEXT, 18, 3))
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(state, fg)
	b.add_theme_color_override("font_disabled_color", Color(0.65, 0.63, 0.6))
	return b


static func panel(min_size := Vector2.ZERO) -> PanelContainer:
	var p := PanelContainer.new()
	p.custom_minimum_size = min_size
	p.add_theme_stylebox_override("panel", box(PANEL_BG, PANEL_BORDER, 20, 4, 28))
	return p


static func label(text: String, font_size := 22, color := TEXT, outline := true) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	if outline:
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
		l.add_theme_constant_override("outline_size", maxi(4, font_size / 6))
	return l


## Lớp phủ tối toàn màn hình (chặn chuột xuống game phía sau).
static func dim_layer() -> ColorRect:
	var c := ColorRect.new()
	c.color = DIM
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_STOP
	return c


## Nền gradient cho menu chính / chọn màn: trời chạng vạng → rừng thẫm.
static func backdrop() -> TextureRect:
	var g := Gradient.new()
	g.set_color(0, Color(0.98, 0.72, 0.42))
	g.set_color(1, Color(0.1, 0.2, 0.17))
	g.add_point(0.45, Color(0.55, 0.42, 0.45))
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill_from = Vector2(0.5, 0.0)
	tex.fill_to = Vector2(0.5, 1.0)
	tex.width = 16
	tex.height = 256
	var r := TextureRect.new()
	r.texture = tex
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r
