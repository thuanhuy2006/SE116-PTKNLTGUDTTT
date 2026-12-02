class_name InventorySlot
extends Button

## Ô nguyên liệu phẳng trong lưới 4×4 của Inventory UI (138 × 138 px; 4 × 138 + 3 × 16 = 600 px).
## Cây node do scene `inventory_slot.tscn` sở hữu (ADR 0004): nền phẳng + viền focus do các
## StyleBoxFlat của scene, bóng dập lõm bốn mép (`InnerShadow`), 4 dấu góc vàng hổ phách
## (`CornerMarkers`), badge số lượng ở góc dưới phải (`QuantityBadge/QuantityLabel`).
## Script chỉ là lớp điều chỉnh: hoán đổi bộ stylebox khi ô được chọn, ẩn/hiện dấu góc và badge,
## và vẽ hình nguyên liệu mà host đẩy vào (`set_item`). Muốn đổi kích thước, màu hay hình dáng
## thì sửa scene, không dựng thêm node ở đây.
## Thiết kế phẳng hoàn toàn theo trang sách (không viền nổi, không bóng đổ thụt vào):
## - Nền màu giấy sậm hơn một tông (#D5C7AC trên trang giấy #E5DAC3); ô đang chọn sáng hơn (#E0D3BA).
## - Số lượng ở góc dưới phải to rõ (22 px), chỉ hiện con số, không có tiền tố "x".
## - Khi ô đang chọn: 4 dấu góc vuông (corner brackets) màu vàng hổ phách (#D4953B) hiện ra.

var item_data: Dictionary = {}
var _selected := false

# Bốn stylebox nền do scene authored và gán qua export; đây là nguồn duy nhất của màu nền.
@export_group("Background")
## Nền ô bình thường (#D5C7AC).
@export var normal_style: StyleBoxFlat = null:
	set(v):
		normal_style = v
		_apply_styles()

## Nền ô khi rê chuột (#DCD0B8).
@export var hover_style: StyleBoxFlat = null:
	set(v):
		hover_style = v
		_apply_styles()

## Nền ô khi đang chọn (#E0D3BA) — thay cho normal_style.
@export var selected_normal_style: StyleBoxFlat = null:
	set(v):
		selected_normal_style = v
		_apply_styles()

## Nền ô khi rê chuột lúc đang chọn (#E0D3BA) — thay cho hover_style.
@export var selected_hover_style: StyleBoxFlat = null:
	set(v):
		selected_hover_style = v
		_apply_styles()

@onready var _qty_badge: PanelContainer = $QuantityBadge
@onready var _qty_label: Label = $QuantityBadge/QuantityLabel
@onready var _corner_markers: Control = $CornerMarkers


## Tạo StyleBoxFlat phẳng (không viền, không bóng) — dùng chung cho preview và badge của trang phải.
static func make_flat_style(bg: Color, radius := 8) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_border_width_all(0)
	s.set_corner_radius_all(radius)
	s.shadow_size = 0
	return s


## Font hệ thống hỗ trợ tiếng Việt; `serif` = phông có chân (Palatino / Georgia), ngược lại sans.
static func make_vn_font(serif := true, bold := false, italic := false, weight_override := -1) -> SystemFont:
	var f := SystemFont.new()
	if serif:
		f.font_names = PackedStringArray(["Palatino Linotype", "Georgia", "Cambria", "Times New Roman", "Segoe UI"])
	else:
		f.font_names = PackedStringArray(["Be Vietnam Pro", "Nunito", "Segoe UI", "Calibri", "Tahoma", "Arial"])
	f.font_weight = weight_override if weight_override > 0 else (700 if bold else 400)
	f.font_italic = italic
	f.multichannel_signed_distance_field = false
	return f


func _ready() -> void:
	resized.connect(queue_redraw)
	_apply_styles()
	_corner_markers.visible = _selected
	_apply_item()


## Hoán đổi override "normal" / "hover" giữa bộ thường và bộ đang chọn. Export là nguồn duy nhất:
## gán null thì override bị gỡ, nút trở về nền mặc định; pressed / disabled / focus giữ nguyên
## StyleBoxFlat của scene vì màu không đổi theo trạng thái chọn.
func _apply_styles() -> void:
	if not is_node_ready():
		return
	_swap_style("normal", selected_normal_style if _selected else normal_style)
	_swap_style("hover", selected_hover_style if _selected else hover_style)


func _swap_style(slot: StringName, style: StyleBox) -> void:
	if style == null:
		remove_theme_stylebox_override(slot)
	else:
		add_theme_stylebox_override(slot, style)


## Nhận dữ liệu nguyên liệu từ host; rỗng hoặc số lượng <= 0 là ô trống (không vẽ hình, ẩn badge).
## Gọi được cả trước khi vào cây: trạng thái nằm ở `item_data` và được áp lại trong `_ready`.
func set_item(data: Dictionary) -> void:
	item_data = data.duplicate()
	_apply_item()
	queue_redraw()


func _apply_item() -> void:
	if not is_node_ready():
		return
	var count := int(item_data.get("count", 0))
	var has_data := not item_data.is_empty() and count > 0
	_qty_label.text = str(count) if has_data else ""
	_qty_label.visible = has_data
	_qty_badge.visible = has_data


func set_selected(active: bool) -> void:
	_selected = active
	if is_node_ready():
		_corner_markers.visible = active
	_apply_styles()


func is_selected() -> bool:
	return _selected


func has_item() -> bool:
	return not item_data.is_empty() and int(item_data.get("count", 0)) > 0


func get_quantity_text() -> String:
	return _qty_label.text if _qty_label.visible else ""


## Chỉ vẽ hình nguyên liệu đang có; nền, bóng dập lõm và dấu góc là node của scene (vẽ sau hình).
func _draw() -> void:
	if not has_item():
		return
	var art_rect := Rect2(Vector2(20, 14), Vector2(size.x - 40, size.y - 36))
	var icon_type := String(item_data.get("icon_type", "amber"))
	var col: Color = item_data.get("color", Color("#E88823"))
	var acc: Color = item_data.get("accent", Color("#FFD27D"))
	draw_material_artwork(self, art_rect, icon_type, col, acc)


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