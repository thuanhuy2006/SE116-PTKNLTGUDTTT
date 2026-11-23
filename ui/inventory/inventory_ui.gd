class_name InventoryUI
extends Control

## Giao diện Túi nguyên liệu (Inventory UI) thiết kế theo phong cách Cuốn Sách Giấy Kem Ấm & Bìa Rừng:
## - Giữ nguyên kích thước & tỷ lệ wireframe gốc:
##   * Khung sách chính (%BookFrame): 1440 × 800 px (tự co giãn từ tâm để vừa khít mọi kích thước cửa sổ).
##   * Trang trái: Tiêu đề "INVENTORY" + Lưới 4 × 4 (%MaterialGrid) kích thước 600 × 600 px (16 ô phẳng 138 × 138 px, gap 16 px).
##   * Trang phải: Ô ảnh Preview (%PreviewBox) kích thước 300 × 300 px phẳng hoàn toàn (chỉ chứa ảnh) +
##     Vùng mô tả (%DescriptionArea) không khung bo gồm Tên nguyên liệu, Nhãn (pill badge) Vị trí rơi và Mô tả tác dụng.
## - Sử dụng SystemFont hỗ trợ đầy đủ Unicode tiếng Việt (Palatino Linotype / Georgia / Cambria / Segoe UI) không lỗi dấu.

signal closed
signal slot_selected(index: int, item_data: Dictionary)

const SLOT_SCRIPT := preload("res://ui/inventory/inventory_slot.gd")

const BOOK_SIZE := Vector2(1440, 800)
const GRID_SIZE := Vector2(600, 600)
const PREVIEW_SIZE := Vector2(300, 300)

const COLOR_COVER := Color("#28362E")
const COLOR_COVER_SHADOW := Color("#1A241E")
const COLOR_PAGE := Color("#E5DAC3")
const COLOR_PAGE_STACK_1 := Color("#C4B79E")
const COLOR_PAGE_STACK_2 := Color("#9E9178")
const COLOR_SLOT_FLAT := Color("#D5C7AC")
const COLOR_HEADER := Color("#6E5A44")
const COLOR_TITLE := Color("#3E2F20")
const COLOR_BADGE_TEXT := Color("#5A442E")
const COLOR_BADGE_DOT := Color("#C9822B")
const COLOR_EFFECT := Color("#4A3F35")
const COLOR_HINT_FOOTER := Color("#7A6752")

## Danh sách nguyên liệu mặc định trong thế giới Foxy Adventure.
## Số lượng của "amber" (Hổ Phách Rừng) tự đồng bộ với AmberPickup.total khi mở trong game.
const DEFAULT_MATERIALS: Array[Dictionary] = [
	{
		"id": "amber",
		"name": "Hổ Phách Rừng",
		"count": 24,
		"drop_location": "Vị trí rơi: Rừng Rậm · Quái & Rương",
		"effect": "Nguyên liệu kết tinh sinh khí của Rừng Rậm. Dùng để mở khóa và nâng cấp các kỹ năng vũ khí Mốc 1–2 cho Foxy.",
		"icon_type": "amber",
		"color": Color("#E88823"),
		"accent": Color("#FFD27D"),
	},
	{
		"id": "ancient_leaf",
		"name": "Mầm Lá Cổ Thụ",
		"count": 12,
		"drop_location": "Vị trí rơi: Rừng Rậm · Bãi Cổ Thụ",
		"effect": "Lá non thấm đẫm ánh sáng rừng già. Dùng để gia cố độ dẻo dai và giảm thời gian hồi kỹ năng E của Kiếm.",
		"icon_type": "leaf",
		"color": Color("#4C9A52"),
		"accent": Color("#A8E08E"),
	},
	{
		"id": "wild_honey",
		"name": "Mật Ong Rừng",
		"count": 5,
		"drop_location": "Vị trí rơi: Bãi Hoa Ong · Rừng Rậm",
		"effect": "Mật ngọt thu từ tổ ong khổng lồ. Tăng hiệu quả hồi phục máu khi nghỉ ngơi tại lửa trại và cường hóa bình máu.",
		"icon_type": "honey",
		"color": Color("#F0A824"),
		"accent": Color("#FFE694"),
	},
	{
		"id": "moon_crystal",
		"name": "Tinh Thể Ánh Trăng",
		"count": 3,
		"drop_location": "Vị trí rơi: Rừng Trăng (Ban đêm)",
		"effect": "Đá quý chỉ kết tinh dưới ánh trăng của Khu Ngày Đêm. Dùng để thức tỉnh tuyệt kỹ và mở khóa chém lướt.",
		"icon_type": "crystal",
		"color": Color("#46B2C8"),
		"accent": Color("#B6F2FF"),
	},
	{
		"id": "core_wood",
		"name": "Gỗ Lõi Ngàn Năm",
		"count": 18,
		"drop_location": "Vị trí rơi: Thung Lũng · Rừng Rậm",
		"effect": "Thớ gỗ cứng chắc lấy từ rễ cây cổ thụ. Nguyên liệu cần thiết để rèn cán Quạt Gió và Búa Đá.",
		"icon_type": "wood",
		"color": Color("#8A5636"),
		"accent": Color("#C9976B"),
	},
	{
		"id": "scorpion_stinger",
		"name": "Ngòi Bọ Cạp Cát",
		"count": 7,
		"drop_location": "Vị trí rơi: Sa Mạc · Đồi Cát Cổ",
		"effect": "Mảnh giáp sắc bén thu được sau khi thanh tẩy Bọ Cạp Sa Mạc. Gia tăng sát thương đòn đánh tầm xa.",
		"icon_type": "stinger",
		"color": Color("#C26738"),
		"accent": Color("#F2B880"),
	},
]

var _materials: Array[Dictionary] = []
var _slots: Array[Button] = []
var _selected_index := 0

var _book_frame: Control
var _grid: GridContainer
var _preview_box: Panel
var _preview_artwork: PreviewArtworkCanvas
var _desc_area: Control
var _item_title: Label
var _drop_badge: PanelContainer
var _drop_label: Label
var _effect_label: Label


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_ui()


func _ready() -> void:
	resized.connect(_fit_book_to_viewport)
	_fit_book_to_viewport()
	if _materials.is_empty():
		set_materials(DEFAULT_MATERIALS)


func _build_ui() -> void:
	# Lớp phủ mờ phía sau cuốn sách
	var dim := ColorRect.new()
	dim.name = "DimLayer"
	dim.color = Color(0.04, 0.07, 0.05, 0.62)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)

	# Khung sách chuẩn 1440 × 800 px
	_book_frame = Control.new()
	_book_frame.name = "BookFrame"
	_book_frame.custom_minimum_size = BOOK_SIZE
	_book_frame.size = BOOK_SIZE
	_book_frame.pivot_offset = BOOK_SIZE * 0.5
	add_child(_book_frame)
	_book_frame.owner = self
	_book_frame.unique_name_in_owner = true

	# Các lớp mép giấy xếp chồng dưới đáy (trang trái & trang phải) — không có viền đen/bìa tối bao ngoài
	_add_page_stack(Vector2(18, 14), Vector2(688, 752), true)
	_add_page_stack(Vector2(734, 14), Vector2(688, 752), false)

	# Lớp chất liệu giấy hơi sần sùi, vết ố mờ và vết sứt nhẹ ở mép trang (nhẹ nhàng theo phong cách sách cũ)
	var rough_paper := BookRoughPaperCanvas.new()
	rough_paper.name = "BookRoughPaper"
	rough_paper.position = Vector2.ZERO
	rough_paper.size = BOOK_SIZE
	_book_frame.add_child(rough_paper)
	rough_paper.owner = self
	rough_paper.unique_name_in_owner = true

	# Các đường kẻ mảnh mô phỏng độ dày của các lớp trang giấy ở cạnh trái và cạnh phải của sổ
	var page_edges := BookPageEdgesCanvas.new()
	page_edges.name = "BookPageEdges"
	page_edges.position = Vector2.ZERO
	page_edges.size = BOOK_SIZE
	_book_frame.add_child(page_edges)
	page_edges.owner = self
	page_edges.unique_name_in_owner = true

	# Gáy sách ở giữa
	var spine := BookSpineCanvas.new()
	spine.name = "BookSpine"
	spine.position = Vector2(702, 16)
	spine.size = Vector2(36, 766)
	_book_frame.add_child(spine)

	# --- TRANG TRÁI: Tiêu đề INVENTORY + Lưới 4×4 (600 × 600 px) ---
	var inv_title := Label.new()
	inv_title.name = "InventoryHeader"
	inv_title.text = "INVENTORY"
	inv_title.position = Vector2(62, 38)
	inv_title.size = Vector2(600, 62)
	inv_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	inv_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	inv_title.add_theme_font_override("font", SLOT_SCRIPT.make_vn_font(true, true, false))
	inv_title.add_theme_font_size_override("font_size", 44)
	inv_title.add_theme_color_override("font_color", COLOR_HEADER)
	_book_frame.add_child(inv_title)
	inv_title.owner = self
	inv_title.unique_name_in_owner = true

	_grid = GridContainer.new()
	_grid.name = "MaterialGrid"
	_grid.columns = 4
	_grid.position = Vector2(62, 120)
	_grid.custom_minimum_size = GRID_SIZE
	_grid.size = GRID_SIZE
	_grid.add_theme_constant_override("h_separation", 16)
	_grid.add_theme_constant_override("v_separation", 16)
	_book_frame.add_child(_grid)
	_grid.owner = self
	_grid.unique_name_in_owner = true

	_slots.clear()
	for i in 16:
		var slot: Button = SLOT_SCRIPT.new()
		slot.name = "Slot_%02d" % i
		slot.pressed.connect(select_slot.bind(i))
		_grid.add_child(slot)
		_slots.append(slot)

	# --- TRANG PHẢI: Nút đóng X + Ô ảnh Preview phẳng (300 × 300 px) + Vùng mô tả không khung bo ---
	var close_btn := CloseBookButton.new()
	close_btn.name = "CloseButton"
	close_btn.position = Vector2(1344, 42)
	close_btn.size = Vector2(48, 48)
	close_btn.pressed.connect(close)
	_book_frame.add_child(close_btn)
	close_btn.owner = self
	close_btn.unique_name_in_owner = true

	_preview_box = Panel.new()
	_preview_box.name = "PreviewBox"
	_preview_box.position = Vector2(928, 74)
	_preview_box.custom_minimum_size = PREVIEW_SIZE
	_preview_box.size = PREVIEW_SIZE
	_preview_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_preview_box.add_theme_stylebox_override("panel", SLOT_SCRIPT.make_flat_style(COLOR_SLOT_FLAT, 10))
	_book_frame.add_child(_preview_box)
	_preview_box.owner = self
	_preview_box.unique_name_in_owner = true

	# Ô Preview chỉ chứa duy nhất 1 node vẽ hình nguyên liệu
	_preview_artwork = PreviewArtworkCanvas.new()
	_preview_artwork.name = "PreviewArtwork"
	_preview_artwork.set_anchors_preset(Control.PRESET_FULL_RECT)
	_preview_artwork.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_preview_box.add_child(_preview_artwork)

	# Vùng mô tả (KHÔNG có khung bo, chữ in trực tiếp trên trang giấy phải)
	_desc_area = Control.new()
	_desc_area.name = "DescriptionArea"
	_desc_area.position = Vector2(788, 404)
	_desc_area.size = Vector2(580, 290)
	_desc_area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_book_frame.add_child(_desc_area)
	_desc_area.owner = self
	_desc_area.unique_name_in_owner = true

	var desc_col := VBoxContainer.new()
	desc_col.name = "DescriptionColumn"
	desc_col.set_anchors_preset(Control.PRESET_FULL_RECT)
	desc_col.alignment = BoxContainer.ALIGNMENT_BEGIN
	desc_col.add_theme_constant_override("separation", 16)
	desc_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_desc_area.add_child(desc_col)

	# Tên vật phẩm: Phông chữ có chân (Serif), 48px Bold (giữ theo chỉnh sửa của bạn)
	_item_title = Label.new()
	_item_title.name = "ItemTitle"
	_item_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_item_title.add_theme_font_override("font", SLOT_SCRIPT.make_vn_font(true, true, false, 700))
	_item_title.add_theme_font_size_override("font_size", 48)
	_item_title.add_theme_color_override("font_color", COLOR_TITLE)
	desc_col.add_child(_item_title)
	_item_title.owner = self
	_item_title.unique_name_in_owner = true

	# Nhãn (pill badge) vị trí rơi căn giữa
	var badge_center := CenterContainer.new()
	badge_center.name = "BadgeCenter"
	badge_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	desc_col.add_child(badge_center)

	_drop_badge = PanelContainer.new()
	_drop_badge.name = "DropLocationBadge"
	_drop_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var badge_style := SLOT_SCRIPT.make_flat_style(COLOR_SLOT_FLAT, 99)
	badge_style.content_margin_left = 20
	badge_style.content_margin_right = 20
	badge_style.content_margin_top = 7
	badge_style.content_margin_bottom = 7
	_drop_badge.add_theme_stylebox_override("panel", badge_style)
	badge_center.add_child(_drop_badge)
	_drop_badge.owner = self
	_drop_badge.unique_name_in_owner = true

	var badge_row := HBoxContainer.new()
	badge_row.alignment = BoxContainer.ALIGNMENT_CENTER
	badge_row.add_theme_constant_override("separation", 9)
	badge_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_drop_badge.add_child(badge_row)

	# Tag vị trí rơi: Phông chữ không chân (Sans-Serif), 20px SemiBold (weight 600), không in nghiêng
	_drop_label = Label.new()
	_drop_label.name = "DropLocationLabel"
	_drop_label.add_theme_font_override("font", SLOT_SCRIPT.make_vn_font(false, false, false, 600))
	_drop_label.add_theme_font_size_override("font_size", 20)
	_drop_label.add_theme_color_override("font_color", COLOR_BADGE_TEXT)
	badge_row.add_child(_drop_label)
	_drop_label.owner = self
	_drop_label.unique_name_in_owner = true

	# Đoạn văn mô tả tác dụng: Phông chữ không chân (Sans-Serif), 24px, giãn dòng ~145% (line_spacing 9px), in nghiêng nhẹ, màu nâu sẫm #4A3F35
	_effect_label = Label.new()
	_effect_label.name = "EffectLabel"
	_effect_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_effect_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_effect_label.custom_minimum_size = Vector2(520, 0)
	_effect_label.add_theme_font_override("font", SLOT_SCRIPT.make_vn_font(false, false, true, 400))
	_effect_label.add_theme_font_size_override("font_size", 24)
	_effect_label.add_theme_color_override("font_color", COLOR_EFFECT)
	_effect_label.add_theme_constant_override("line_spacing", 9)
	desc_col.add_child(_effect_label)
	_effect_label.owner = self
	_effect_label.unique_name_in_owner = true

	# Dòng gợi ý phím tắt thao tác tinh tế ở sát đáy trang phải để cân đối thị giác với lưới 4×4 bên trái
	var footer_hint := Label.new()
	footer_hint.name = "FooterHintLabel"
	footer_hint.text = "[Chuột trái] Chọn vật phẩm   •   [ESC] Đóng túi"
	footer_hint.position = Vector2(778, 720)
	footer_hint.size = Vector2(600, 32)
	footer_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	footer_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	footer_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	footer_hint.add_theme_font_override("font", SLOT_SCRIPT.make_vn_font(false, false, false, 500))
	footer_hint.add_theme_font_size_override("font_size", 16)
	footer_hint.add_theme_color_override("font_color", COLOR_HINT_FOOTER)
	_book_frame.add_child(footer_hint)
	footer_hint.owner = self
	footer_hint.unique_name_in_owner = true


func _add_page_stack(pos: Vector2, page_size: Vector2, is_left: bool) -> void:
	var stack2 := Panel.new()
	stack2.position = pos + Vector2(0, 18)
	stack2.size = page_size
	stack2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack2.add_theme_stylebox_override("panel", _make_page_style(COLOR_PAGE_STACK_2, is_left))
	_book_frame.add_child(stack2)

	var stack1 := Panel.new()
	stack1.position = pos + Vector2(0, 9)
	stack1.size = page_size
	stack1.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack1.add_theme_stylebox_override("panel", _make_page_style(COLOR_PAGE_STACK_1, is_left))
	_book_frame.add_child(stack1)

	var page := Panel.new()
	page.name = "PageLeft" if is_left else "PageRight"
	page.position = pos
	page.size = page_size
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_theme_stylebox_override("panel", _make_page_style(COLOR_PAGE, is_left))
	_book_frame.add_child(page)


func _make_page_style(bg: Color, is_left: bool) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_border_width_all(0)
	s.shadow_size = 0
	if is_left:
		s.corner_radius_top_left = 14
		s.corner_radius_bottom_left = 14
		s.corner_radius_top_right = 6
		s.corner_radius_bottom_right = 6
	else:
		s.corner_radius_top_left = 6
		s.corner_radius_bottom_left = 6
		s.corner_radius_top_right = 14
		s.corner_radius_bottom_right = 14
	return s


func _fit_book_to_viewport() -> void:
	if _book_frame == null:
		return
	var vp := get_viewport_rect().size
	if vp.x <= 0 or vp.y <= 0:
		return
	_book_frame.size = BOOK_SIZE
	_book_frame.pivot_offset = BOOK_SIZE * 0.5
	_book_frame.position = (vp - BOOK_SIZE) * 0.5
	var max_w := vp.x * 0.94
	var max_h := vp.y * 0.92
	var scale_factor := minf(1.0, minf(max_w / BOOK_SIZE.x, max_h / BOOK_SIZE.y))
	_book_frame.scale = Vector2.ONE * (scale_factor * 0.8)


## Nạp danh sách nguyên liệu vào 16 ô (các ô còn lại là ô trống phẳng).
func set_materials(items: Array[Dictionary]) -> void:
	_materials.clear()
	for item in items:
		_materials.append(item.duplicate())
	for i in _slots.size():
		if i < _materials.size():
			_slots[i].call("set_item", _materials[i])
		else:
			_slots[i].call("set_item", {})
	if not _materials.is_empty():
		select_slot(clampi(_selected_index, 0, _materials.size() - 1))
	else:
		_clear_preview()


## Chọn một ô trong lưới 4×4. Bấm vào ô trống sẽ giữ nguyên nguyên liệu đang hiển thị.
func select_slot(index: int) -> void:
	if index < 0 or index >= _slots.size():
		return
	if not _slots[index].call("has_item"):
		return
	_selected_index = index
	for i in _slots.size():
		_slots[i].call("set_selected", i == index)
	var data: Dictionary = _slots[index].get("item_data")
	_preview_artwork.set_item(data)
	_item_title.text = String(data.get("name", ""))
	_drop_label.text = String(data.get("drop_location", ""))
	_drop_badge.visible = _drop_label.text != ""
	_effect_label.text = String(data.get("effect", ""))
	slot_selected.emit(index, data)


func _clear_preview() -> void:
	for s in _slots:
		s.call("set_selected", false)
	_preview_artwork.set_item({})
	_item_title.text = ""
	_drop_label.text = ""
	_drop_badge.visible = false
	_effect_label.text = ""


## Đồng bộ số lượng Hổ Phách Rừng từ AmberPickup.total (hoặc SaveManager) khi mở túi đồ.
func sync_from_game_state(amber_override: int = -1) -> void:
	var list: Array[Dictionary] = []
	for item in DEFAULT_MATERIALS:
		list.append(item.duplicate())
	var live_amber := amber_override
	if live_amber < 0:
		var sm := get_tree().root.get_node_or_null("SaveManager") if is_inside_tree() else null
		if sm != null:
			live_amber = int(sm.call("get_value", "progress", "amber", -1))
	if live_amber > 0 and not list.is_empty():
		list[0]["count"] = live_amber
	set_materials(list)


func open(amber_override: int = -1) -> void:
	sync_from_game_state(amber_override)
	_fit_book_to_viewport()
	show()
	if _selected_index >= 0 and _selected_index < _slots.size():
		_slots[_selected_index].grab_focus()


func close() -> void:
	if not visible:
		return
	hide()
	closed.emit()


func toggle(amber_override: int = -1) -> void:
	if visible:
		close()
	else:
		open(amber_override)


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


## Node con duy nhất trong %PreviewBox: chỉ vẽ hình lớn của nguyên liệu đang chọn.
class PreviewArtworkCanvas extends Control:
	var _data: Dictionary = {}

	func set_item(data: Dictionary) -> void:
		_data = data.duplicate()
		queue_redraw()

	func _draw() -> void:
		if _data.is_empty():
			return
		var rect := Rect2(Vector2(36, 36), size - Vector2(72, 72))
		var icon_type := String(_data.get("icon_type", "amber"))
		var col: Color = _data.get("color", Color("#E88823"))
		var acc: Color = _data.get("accent", Color("#FFD27D"))
		SLOT_SCRIPT.draw_material_artwork(self, rect, icon_type, col, acc)


## Vẽ gáy sách giữa 2 trang giấy.
class BookSpineCanvas extends Control:
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var w := size.x
		var h := size.y
		draw_rect(Rect2(0, 0, w, h), Color("#C9BC9F"))
		draw_rect(Rect2(w * 0.25, 0, w * 0.5, h), Color("#AE9F84"))
		draw_rect(Rect2(w * 0.44, 0, w * 0.12, h), Color("#8E7F66"))


## Chấm tròn màu hổ phách trong nhãn Vị trí rơi.
class BadgeDotCanvas extends Control:
	func _draw() -> void:
		draw_circle(size * 0.5, minf(size.x, size.y) * 0.42, COLOR_BADGE_DOT)


## Nút đóng 'X' tối giản ở góc trên bên phải của trang giấy bên phải (ngang hàng tiêu đề INVENTORY).
## Không có vòng tròn bao quanh, chữ X to rõ dập chìm trực tiếp trên mặt giấy.
class CloseBookButton extends Button:
	func _init() -> void:
		custom_minimum_size = Vector2(48, 48)
		focus_mode = Control.FOCUS_ALL
		tooltip_text = "Đóng túi (ESC)"
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var empty := StyleBoxEmpty.new()
		for st in ["normal", "hover", "pressed", "disabled", "focus"]:
			add_theme_stylebox_override(st, empty)

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.5
		var hovered := is_hovered() or has_focus()
		var pressed_now := is_pressed()
		var cross := Color("#2B1E12") if pressed_now else (Color("#3E2F20") if hovered else Color("#6E5A44"))
		var highlight := Color(1.0, 0.97, 0.90, 0.60)
		# Chữ X to rõ (không có vòng tròn bao quanh), có bóng sáng dập chìm nhẹ trên giấy
		var arm := r * 0.64
		var stroke := 4.2 if hovered else 3.8
		var offset_hl := Vector2(0, 1.5)
		draw_line(c + Vector2(-arm, -arm) + offset_hl, c + Vector2(arm, arm) + offset_hl, highlight, stroke, true)
		draw_line(c + Vector2(arm, -arm) + offset_hl, c + Vector2(-arm, arm) + offset_hl, highlight, stroke, true)
		draw_line(c + Vector2(-arm, -arm), c + Vector2(arm, arm), cross, stroke, true)
		draw_line(c + Vector2(arm, -arm), c + Vector2(-arm, arm), cross, stroke, true)


## Chất liệu giấy hơi sần sùi nhẹ theo phong cách sách cũ:
## - Vết ố / watermark mờ nhẹ ở các góc trang giấy.
## - Hạt giấy mịn (paper grain speckles) phân bố tự nhiên với độ trong suốt rất nhẹ.
## - Vài vết khấc/sứt giấy nhỏ dọc theo mép trang trái & trang phải.
class BookRoughPaperCanvas extends Control:
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var stain_soft := Color(0.58, 0.48, 0.35, 0.065)
		var stain_mid := Color(0.54, 0.44, 0.31, 0.09)
		var ring_col := Color(0.52, 0.42, 0.30, 0.11)
		var nick_col := Color("#C4B79E")
		var nick_dark := Color("#AE9F84")

		# 1. Vết ố mờ ở góc dưới trái của trang phải & góc trên phải của trang phải (giống ảnh sách mẫu nhưng dịu nhẹ)
		draw_circle(Vector2(785, 695), 54.0, stain_soft)
		draw_circle(Vector2(825, 725), 34.0, stain_soft)
		draw_arc(Vector2(792, 690), 46.0, 0.2, 4.8, 28, ring_col, 2.0, true)

		draw_circle(Vector2(1365, 118), 38.0, stain_soft)
		draw_circle(Vector2(1335, 86), 24.0, stain_soft)
		draw_circle(Vector2(1312, 132), 11.0, stain_mid)

		# Vết ố nhẹ ở góc dưới trái trang trái & sát gáy sách
		draw_circle(Vector2(56, 728), 32.0, stain_soft)
		draw_circle(Vector2(676, 62), 26.0, stain_soft)

		# 2. Vết sứt / khấc giấy nhỏ nhẹ ở mép trang (tạo cảm giác mép giấy thật, hơi sần)
		var left_nicks := [95.0, 240.0, 415.0, 590.0, 685.0]
		for ny in left_nicks:
			var pts := PackedVector2Array([
				Vector2(18, ny - 5),
				Vector2(24, ny),
				Vector2(18, ny + 5),
			])
			draw_colored_polygon(pts, nick_col)

		var right_nicks := [130.0, 310.0, 495.0, 640.0]
		for ny in right_nicks:
			var pts := PackedVector2Array([
				Vector2(1422, ny - 5),
				Vector2(1416, ny),
				Vector2(1422, ny + 5),
			])
			draw_colored_polygon(pts, nick_col)

		var top_nicks := [180.0, 520.0, 890.0, 1240.0]
		for nx in top_nicks:
			var pts := PackedVector2Array([
				Vector2(nx - 6, 14),
				Vector2(nx, 19),
				Vector2(nx + 6, 14),
			])
			draw_colored_polygon(pts, nick_dark)

		# 3. Hạt thớ giấy (paper grain) nhẹ nhàng trên cả 2 trang
		var rng := RandomNumberGenerator.new()
		rng.seed = 1440800
		var speck_dark := Color(0.48, 0.38, 0.27, 0.075)
		var speck_light := Color(0.98, 0.95, 0.88, 0.14)
		for i in 140:
			var is_left_page := (i % 2 == 0)
			var px := rng.randf_range(32.0, 686.0) if is_left_page else rng.randf_range(750.0, 1404.0)
			var py := rng.randf_range(28.0, 748.0)
			var pr := rng.randf_range(1.1, 2.4)
			draw_circle(Vector2(px, py), pr, speck_dark if (i % 3 != 0) else speck_light)


## Vẽ các đường kẻ mảnh mô phỏng độ dày của các lớp trang giấy xếp chồng ở cạnh trái, cạnh phải và mép dưới của sổ.
class BookPageEdgesCanvas extends Control:
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var line_dark := Color(0.44, 0.36, 0.27, 0.55)
		var line_light := Color(0.95, 0.90, 0.80, 0.45)
		# Cạnh đứng bên trái của xấp trang trái (x = 10..18, y = 26..760)
		for i in 3:
			var lx := 11.0 + i * 2.5
			var top_y := 26.0 + i * 3.0
			var bot_y := 764.0 + (2 - i) * 4.0
			draw_line(Vector2(lx, top_y), Vector2(lx, bot_y), line_dark, 1.2)
			draw_line(Vector2(lx + 1.0, top_y), Vector2(lx + 1.0, bot_y), line_light, 1.0)
		# Cạnh đứng bên phải của xấp trang phải (x = 1422..1430, y = 26..760)
		for i in 3:
			var rx := 1423.0 + i * 2.5
			var top_y := 26.0 + (2 - i) * 3.0
			var bot_y := 764.0 + i * 4.0
			draw_line(Vector2(rx, top_y), Vector2(rx, bot_y), line_dark, 1.2)
			draw_line(Vector2(rx - 1.0, top_y), Vector2(rx - 1.0, bot_y), line_light, 1.0)
		# Các đường kẻ ngang mảnh ở mép giấy dưới đáy hai trang
		for k in 3:
			var by := 769.0 + k * 4.5
			draw_line(Vector2(28, by), Vector2(698, by), line_dark, 1.1)
			draw_line(Vector2(742, by), Vector2(1412, by), line_dark, 1.1)
