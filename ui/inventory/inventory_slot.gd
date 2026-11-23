class_name InventorySlot
extends Button

## Ô nguyên liệu phẳng trong lưới 4×4 của Inventory UI (138 × 138 px; 4 × 138 + 3 × 16 = 600 px).
## Thiết kế phẳng hoàn toàn theo trang sách (không viền nổi, không bóng đổ thụt vào):
## - Nền màu giấy sậm hơn một tông (#D5C7AC trên trang giấy #E5DAC3).
## - Số lượng ở góc dưới phải to rõ (28 px), chỉ hiện con số, không có tiền tố "x".
## - Khi ô đang chọn: vẽ 4 dấu góc vuông (corner brackets) màu vàng hổ phách (#D4953B).

const SLOT_SIZE := Vector2(138, 138)
const BG_NORMAL := Color("#D5C7AC")
const BG_HOVER := Color("#DCD0B8")
const BG_ACTIVE := Color("#E0D3BA")
const CORNER_COLOR := Color("#D4953B")
const QTY_COLOR := Color("#3E2F20")

var item_data: Dictionary = {}
var _selected := false
var _qty_label: Label


static func make_flat_style(bg: Color, radius := 8) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_border_width_all(0)
	s.set_corner_radius_all(radius)
	s.shadow_size = 0
	return s


static func make_vn_font(serif := true, bold := false, italic := false) -> SystemFont:
	var f := SystemFont.new()
	if serif:
		f.font_names = PackedStringArray(["Palatino Linotype", "Georgia", "Cambria", "Times New Roman", "Segoe UI"])
	else:
		f.font_names = PackedStringArray(["Segoe UI", "Tahoma", "Calibri", "Arial"])
	f.font_weight = 700 if bold else 400
	f.font_italic = italic
	f.multichannel_signed_distance_field = false
	return f


func _init() -> void:
	custom_minimum_size = SLOT_SIZE
	size = SLOT_SIZE
	focus_mode = Control.FOCUS_ALL
	flat = false
	_qty_label = Label.new()
	_qty_label.name = "QuantityLabel"
	_qty_label.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_qty_label.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_qty_label.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_qty_label.offset_left = -96
	_qty_label.offset_top = -38
	_qty_label.offset_right = -10
	_qty_label.offset_bottom = -6
	_qty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_qty_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_qty_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_qty_label.add_theme_font_override("font", make_vn_font(false, true, false))
	_qty_label.add_theme_font_size_override("font_size", 28)
	_qty_label.add_theme_color_override("font_color", QTY_COLOR)
	_qty_label.visible = false
	add_child(_qty_label)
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
	else:
		_qty_label.text = ""
		_qty_label.visible = false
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
	if has_item():
		var art_rect := Rect2(Vector2(20, 14), Vector2(size.x - 40, size.y - 36))
		var icon_type := String(item_data.get("icon_type", "amber"))
		var col: Color = item_data.get("color", Color("#E88823"))
		var acc: Color = item_data.get("accent", Color("#FFD27D"))
		draw_material_artwork(self, art_rect, icon_type, col, acc)

	if _selected:
		_draw_corner_brackets()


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
