class_name InventorySlot
extends Button

## Ô nguyên liệu phẳng trong lưới 4×4 của Inventory UI (138 × 138 px; 4 × 138 + 3 × 16 = 600 px).
## Thiết kế phẳng hoàn toàn theo trang sách (không viền nổi, không bóng đổ thụt vào):
## - Nền màu giấy sậm hơn một tông (#D5C7AC trên trang giấy #E5DAC3).
## - Số lượng ở góc dưới phải to rõ (28 px), chỉ hiện con số, không có tiền tố "x".
## - Khi ô đang chọn: vẽ 4 dấu góc vuông (corner brackets) màu vàng hổ phách (#D4953B).

const SLOT_SIZE := Vector2(138, 138)
const BG_NORMAL := Color(0.635, 0.553, 0.424, 0.38)
const BG_HOVER := Color(0.690, 0.608, 0.478, 0.35)
const BG_ACTIVE := Color(0.714, 0.627, 0.494, 0.32)
const CORNER_COLOR := Color("#D4953B")
const QTY_COLOR := Color("#F7EFE2")
const QTY_BADGE_BG := Color(0.188, 0.133, 0.086, 0.82)
const INNER_SHADOW_TOP := Color(0.28, 0.21, 0.14, 0.18)
const INNER_SHADOW_SOFT := Color(0.28, 0.21, 0.14, 0.08)
const INNER_HIGHLIGHT_BOTTOM := Color(1.0, 0.97, 0.90, 0.35)

const TRAJAN_FONT_PATH := "res://assets/fonts/utm_trajan_pro_bold.ttf"
static var _trajan_base_font: Font = null

var item_data: Dictionary = {}
var _selected := false
var _qty_badge: PanelContainer
var _qty_label: Label


static func make_flat_style(bg: Color, radius := 8) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_border_width_all(0)
	s.set_corner_radius_all(radius)
	s.shadow_size = 0
	return s


static func make_trajan_font(glyph_spacing := 2) -> Font:
	if _trajan_base_font == null:
		if ResourceLoader.exists(TRAJAN_FONT_PATH):
			_trajan_base_font = load(TRAJAN_FONT_PATH) as Font
		if _trajan_base_font == null and FileAccess.file_exists(TRAJAN_FONT_PATH):
			var ff := FontFile.new()
			if ff.load_dynamic_font(TRAJAN_FONT_PATH) == OK:
				_trajan_base_font = ff
		if _trajan_base_font == null:
			var sf := SystemFont.new()
			sf.font_names = PackedStringArray(["UTM Trajan Pro Bold", "Constantia", "Georgia", "Palatino Linotype", "Times New Roman"])
			sf.font_weight = 700
			sf.multichannel_signed_distance_field = false
			_trajan_base_font = sf
	var fv := FontVariation.new()
	fv.base_font = _trajan_base_font
	fv.spacing_glyph = glyph_spacing
	return fv


static func make_book_font(bold := false, italic := false, weight_override := -1) -> SystemFont:
	var f := SystemFont.new()
	f.font_names = PackedStringArray(["Constantia", "Georgia", "Palatino Linotype", "Cambria", "Times New Roman", "Segoe UI"])
	f.font_weight = weight_override if weight_override > 0 else (700 if bold else 400)
	f.font_italic = italic
	f.multichannel_signed_distance_field = false
	return f


static func make_vn_font(serif := true, bold := false, italic := false, weight_override := -1) -> SystemFont:
	if serif:
		return make_book_font(bold, italic, weight_override)
	var f := SystemFont.new()
	f.font_names = PackedStringArray(["Constantia", "Be Vietnam Pro", "Nunito", "Segoe UI", "Calibri", "Tahoma", "Arial"])
	f.font_weight = weight_override if weight_override > 0 else (700 if bold else 400)
	f.font_italic = italic
	f.multichannel_signed_distance_field = false
	return f


func _init() -> void:
	custom_minimum_size = SLOT_SIZE
	size = SLOT_SIZE
	focus_mode = Control.FOCUS_ALL
	flat = false

	_qty_badge = PanelContainer.new()
	_qty_badge.name = "QuantityBadge"
	_qty_badge.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_qty_badge.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_qty_badge.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_qty_badge.offset_left = -46
	_qty_badge.offset_top = -36
	_qty_badge.offset_right = -7
	_qty_badge.offset_bottom = -6
	_qty_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var badge_style := make_flat_style(QTY_BADGE_BG, 9)
	badge_style.content_margin_left = 8
	badge_style.content_margin_right = 8
	badge_style.content_margin_top = 1
	badge_style.content_margin_bottom = 2
	_qty_badge.add_theme_stylebox_override("panel", badge_style)
	_qty_badge.visible = false
	add_child(_qty_badge)

	_qty_label = Label.new()
	_qty_label.name = "QuantityLabel"
	_qty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_qty_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_qty_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_qty_label.add_theme_font_override("font", make_book_font(true, false, 700))
	_qty_label.add_theme_font_size_override("font_size", 23)
	_qty_label.add_theme_color_override("font_color", QTY_COLOR)
	_qty_label.visible = false
	_qty_badge.add_child(_qty_label)
	_apply_styles()


func _apply_styles() -> void:
	var bg := BG_ACTIVE if _selected else BG_NORMAL
	add_theme_stylebox_override("normal", make_flat_style(bg))
	add_theme_stylebox_override("hover", make_flat_style(BG_ACTIVE if _selected else BG_HOVER))
	add_theme_stylebox_override("pressed", make_flat_style(BG_ACTIVE))
	add_theme_stylebox_override("disabled", make_flat_style(BG_NORMAL))
	add_theme_stylebox_override("focus", make_flat_style(Color.TRANSPARENT))


func set_item(data: Dictionary) -> void:
	item_data = data.duplicate()
	var count := int(item_data.get("count", 0))
	if not item_data.is_empty() and count > 0:
		_qty_label.text = str(count)
		_qty_label.visible = true
		_qty_badge.visible = true
	else:
		_qty_label.text = ""
		_qty_label.visible = false
		_qty_badge.visible = false
	queue_redraw()


func set_selected(active: bool) -> void:
	_selected = active
	_apply_styles()
	queue_redraw()


func is_selected() -> bool:
	return _selected


func has_item() -> bool:
	return not item_data.is_empty() and int(item_data.get("count", 0)) > 0


func get_quantity_text() -> String:
	return _qty_label.text if _qty_label.visible else ""


func _draw() -> void:
	_draw_inner_shadow()
	if has_item():
		var art_rect := Rect2(Vector2(20, 14), Vector2(size.x - 40, size.y - 36))
		var icon_type := String(item_data.get("icon_type", "amber"))
		var col: Color = item_data.get("color", Color("#E88823"))
		var acc: Color = item_data.get("accent", Color("#FFD27D"))
		draw_material_artwork(self, art_rect, icon_type, col, acc)

	if _selected:
		_draw_corner_brackets()


func _draw_inner_shadow() -> void:
	var w := size.x
	var h := size.y
	# Bóng dập lõm nhẹ ở mép trên & mép trái của lòng ô
	draw_rect(Rect2(2, 0, w - 4, 3), INNER_SHADOW_TOP)
	draw_rect(Rect2(0, 2, 3, h - 4), INNER_SHADOW_TOP)
	draw_rect(Rect2(3, 3, w - 6, 3), INNER_SHADOW_SOFT)
	draw_rect(Rect2(3, 3, 3, h - 6), INNER_SHADOW_SOFT)
	# Ánh sáng mép dưới & phải giúp ô trông dập chìm tự nhiên xuống giấy
	draw_rect(Rect2(3, h - 2, w - 6, 2), INNER_HIGHLIGHT_BOTTOM)
	draw_rect(Rect2(w - 2, 3, 2, h - 6), INNER_HIGHLIGHT_BOTTOM)


func _draw_corner_brackets() -> void:
	var pad := 5.0
	var arm := 18.0
	var thick := 4.0
	var w := size.x
	var h := size.y
	# Trên-trái
	draw_rect(Rect2(pad, pad, arm, thick), CORNER_COLOR)
	draw_rect(Rect2(pad, pad, thick, arm), CORNER_COLOR)
	# Trên-phải
	draw_rect(Rect2(w - pad - arm, pad, arm, thick), CORNER_COLOR)
	draw_rect(Rect2(w - pad - thick, pad, thick, arm), CORNER_COLOR)
	# Dưới-trái
	draw_rect(Rect2(pad, h - pad - thick, arm, thick), CORNER_COLOR)
	draw_rect(Rect2(pad, h - pad - arm, thick, arm), CORNER_COLOR)
	# Dưới-phải
	draw_rect(Rect2(w - pad - arm, h - pad - thick, arm, thick), CORNER_COLOR)
	draw_rect(Rect2(w - pad - thick, h - pad - arm, thick, arm), CORNER_COLOR)


## Vẽ hình nguyên liệu sắc nét ở mọi kích thước (dùng chung cho cả ô 138×138 và ô Preview 300×300).
static func draw_material_artwork(canvas: CanvasItem, rect: Rect2, icon_type: String, base_color: Color, accent_color: Color) -> void:
	var c := rect.get_center()
	var r := minf(rect.size.x, rect.size.y) * 0.44
	var outline := base_color.darkened(0.48)

	match icon_type:
		"amber":
			# Khối Hổ Phách Rừng đa diện lấp lánh
			var outer := PackedVector2Array([
				c + Vector2(0, -r * 1.02),
				c + Vector2(r * 0.82, -r * 0.42),
				c + Vector2(r * 0.68, r * 0.62),
				c + Vector2(0, r * 1.02),
				c + Vector2(-r * 0.72, r * 0.58),
				c + Vector2(-r * 0.84, -r * 0.38),
			])
			var inner := PackedVector2Array([
				c + Vector2(0, -r * 0.65),
				c + Vector2(r * 0.48, -r * 0.22),
				c + Vector2(r * 0.36, r * 0.42),
				c + Vector2(-r * 0.04, r * 0.66),
				c + Vector2(-r * 0.45, r * 0.32),
				c + Vector2(-r * 0.48, -r * 0.24),
			])
			canvas.draw_colored_polygon(outer, outline)
			var mid := PackedVector2Array()
			for p in outer:
				mid.append(c + (p - c) * 0.90)
			canvas.draw_colored_polygon(mid, base_color)
			canvas.draw_colored_polygon(inner, accent_color)
			canvas.draw_circle(c + Vector2(-r * 0.22, -r * 0.28), r * 0.14, Color(1, 0.97, 0.88, 0.85))

		"leaf":
			# Mầm Lá Cổ Thụ
			var leaf := PackedVector2Array([
				c + Vector2(0, -r * 1.04),
				c + Vector2(r * 0.72, -r * 0.36),
				c + Vector2(r * 0.80, r * 0.28),
				c + Vector2(r * 0.35, r * 0.84),
				c + Vector2(0, r * 0.96),
				c + Vector2(-r * 0.35, r * 0.84),
				c + Vector2(-r * 0.80, r * 0.28),
				c + Vector2(-r * 0.72, -r * 0.36),
			])
			canvas.draw_colored_polygon(leaf, outline)
			var inner_leaf := PackedVector2Array()
			for p in leaf:
				inner_leaf.append(c + (p - c) * 0.88)
			canvas.draw_colored_polygon(inner_leaf, base_color)
			canvas.draw_line(c + Vector2(0, r * 1.05), c + Vector2(0, -r * 0.72), accent_color, maxf(3.0, r * 0.1))
			canvas.draw_line(c + Vector2(0, r * 0.15), c + Vector2(r * 0.42, -r * 0.18), accent_color, maxf(2.5, r * 0.08))
			canvas.draw_line(c + Vector2(0, r * 0.32), c + Vector2(-r * 0.42, 0.0), accent_color, maxf(2.5, r * 0.08))

		"honey":
			# Giọt Mật Ong Rừng
			var drop := PackedVector2Array([
				c + Vector2(0, -r * 1.05),
				c + Vector2(r * 0.56, -r * 0.25),
				c + Vector2(r * 0.82, r * 0.28),
				c + Vector2(r * 0.58, r * 0.84),
				c + Vector2(0, r * 1.02),
				c + Vector2(-r * 0.58, r * 0.84),
				c + Vector2(-r * 0.82, r * 0.28),
				c + Vector2(-r * 0.56, -r * 0.25),
			])
			canvas.draw_colored_polygon(drop, outline)
			var fill := PackedVector2Array()
			for p in drop:
				fill.append(c + (p - c) * 0.88)
			canvas.draw_colored_polygon(fill, base_color)
			canvas.draw_circle(c + Vector2(-r * 0.24, r * 0.22), r * 0.24, accent_color)
			canvas.draw_circle(c + Vector2(-r * 0.28, r * 0.16), r * 0.11, Color(1, 0.98, 0.9, 0.85))

		"crystal":
			# Tinh Thể Ánh Trăng
			var gem := PackedVector2Array([
				c + Vector2(0, -r * 1.12),
				c + Vector2(r * 0.62, -r * 0.35),
				c + Vector2(r * 0.44, r * 0.82),
				c + Vector2(0, r * 1.08),
				c + Vector2(-r * 0.44, r * 0.82),
				c + Vector2(-r * 0.62, -r * 0.35),
			])
			canvas.draw_colored_polygon(gem, outline)
			var gfill := PackedVector2Array()
			for p in gem:
				gfill.append(c + (p - c) * 0.88)
			canvas.draw_colored_polygon(gfill, base_color)
			var facet := PackedVector2Array([
				c + Vector2(0, -r * 0.88),
				c + Vector2(r * 0.28, -r * 0.22),
				c + Vector2(0, r * 0.82),
				c + Vector2(-r * 0.28, -r * 0.22),
			])
			canvas.draw_colored_polygon(facet, accent_color)

		"scale":
			# Vảy Đầm – 3 mảnh vảy xếp chồng
			for k in 3:
				var o := c + Vector2((k - 1) * r * 0.42, (1 - absi(k - 1)) * -r * 0.28 + r * 0.12)
				var sc := PackedVector2Array()
				for a in 14:
					var t := PI + TAU * a / 13.0 * 0.5
					sc.append(o + Vector2(cos(t) * r * 0.5, sin(t) * r * 0.62 + r * 0.1))
				sc.append(o + Vector2(0, r * 0.62))
				canvas.draw_colored_polygon(sc, outline)
				var fill := PackedVector2Array()
				for q in sc:
					fill.append(o + (q - o) * 0.84)
				canvas.draw_colored_polygon(fill, base_color if k != 1 else base_color.lightened(0.12))
				canvas.draw_line(o + Vector2(0, -r * 0.4), o + Vector2(0, r * 0.45), accent_color, maxf(2.0, r * 0.06))

		"fire_stone":
			# Đá Hỏa Tinh – khối đá sẫm góc cạnh, khe nứt lộ lõi lửa
			var rock := PackedVector2Array([
				c + Vector2(-r * 0.2, -r * 0.98), c + Vector2(r * 0.62, -r * 0.62), c + Vector2(r * 0.92, r * 0.12),
				c + Vector2(r * 0.5, r * 0.88), c + Vector2(-r * 0.42, r * 0.92), c + Vector2(-r * 0.9, r * 0.2),
				c + Vector2(-r * 0.74, -r * 0.52),
			])
			canvas.draw_colored_polygon(rock, Color(0.09, 0.06, 0.05))
			var rfill := PackedVector2Array()
			for p in rock:
				rfill.append(c + (p - c) * 0.9)
			canvas.draw_colored_polygon(rfill, Color(0.24, 0.17, 0.15))
			var crack := PackedVector2Array([
				c + Vector2(-r * 0.12, -r * 0.62), c + Vector2(r * 0.3, -r * 0.1), c + Vector2(r * 0.08, r * 0.18),
				c + Vector2(r * 0.34, r * 0.62), c + Vector2(-r * 0.18, r * 0.3), c + Vector2(r * 0.02, -r * 0.04),
			])
			canvas.draw_colored_polygon(crack, base_color)
			canvas.draw_circle(c + Vector2(r * 0.1, r * 0.08), r * 0.18, accent_color)

		"book":
			# Bí Kíp Hộ Vệ – sổ bìa da, gáy đậm, huy hiệu lá vàng, mép giấy kem
			var cover := Rect2(c - Vector2(r * 0.72, r * 0.95), Vector2(r * 1.44, r * 1.9))
			var pages := Rect2(cover.position + Vector2(r * 0.14, r * 0.1), cover.size)
			canvas.draw_rect(pages, outline)
			canvas.draw_rect(pages.grow(-r * 0.06), Color(0.9, 0.85, 0.74))
			canvas.draw_rect(cover, outline)
			canvas.draw_rect(cover.grow(-r * 0.07), base_color)
			canvas.draw_rect(Rect2(cover.position + Vector2(r * 0.07, r * 0.07), Vector2(r * 0.24, cover.size.y - r * 0.14)), base_color.darkened(0.35))
			var inner_r := cover.grow(-r * 0.22)
			inner_r.position.x += r * 0.12
			inner_r.size.x -= r * 0.12
			canvas.draw_rect(inner_r, accent_color, false, maxf(1.5, r * 0.05))
			var lc := inner_r.get_center()
			var leaf := PackedVector2Array([lc + Vector2(0, -r * 0.42), lc + Vector2(r * 0.26, 0), lc + Vector2(0, r * 0.42), lc + Vector2(-r * 0.26, 0)])
			canvas.draw_colored_polygon(leaf, accent_color)
			canvas.draw_line(lc + Vector2(0, -r * 0.3), lc + Vector2(0, r * 0.36), base_color.darkened(0.3), maxf(1.5, r * 0.04))
			canvas.draw_rect(Rect2(cover.position + Vector2(cover.size.x * 0.62, cover.size.y - r * 0.02), Vector2(r * 0.16, r * 0.26)), Color(0.62, 0.23, 0.18))

		"wood":
			# Gỗ Lõi Ngàn Năm
			var log_rect := Rect2(c - Vector2(r * 0.85, r * 0.58), Vector2(r * 1.70, r * 1.16))
			canvas.draw_rect(log_rect, outline)
			canvas.draw_rect(log_rect.grow(-r * 0.10), base_color)
			canvas.draw_circle(c + Vector2(r * 0.45, 0), r * 0.46, outline)
			canvas.draw_circle(c + Vector2(r * 0.45, 0), r * 0.36, accent_color)
			canvas.draw_circle(c + Vector2(r * 0.45, 0), r * 0.16, base_color)

		_:
			# Ngòi Bọ Cạp / Nguyên liệu Sa Mạc
			var claw := PackedVector2Array([
				c + Vector2(r * 0.25, -r * 1.02),
				c + Vector2(r * 0.84, -r * 0.38),
				c + Vector2(r * 0.72, r * 0.48),
				c + Vector2(0, r * 0.98),
				c + Vector2(-r * 0.75, r * 0.62),
				c + Vector2(-r * 0.52, 0.0),
				c + Vector2(-r * 0.10, r * 0.28),
				c + Vector2(r * 0.24, -r * 0.18),
			])
			canvas.draw_colored_polygon(claw, outline)
			var cfill := PackedVector2Array()
			for p in claw:
				cfill.append(c + (p - c) * 0.88)
			canvas.draw_colored_polygon(cfill, base_color)
			canvas.draw_circle(c + Vector2(r * 0.28, -r * 0.42), r * 0.16, accent_color)
