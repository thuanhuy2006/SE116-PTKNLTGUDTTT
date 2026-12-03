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

## Nguyên liệu trong túi đồ = 3 nguyên liệu nâng cấp có thật trong game (`GameMaterials`), mỗi map một loại – rơi từ quái
## (mỗi loại quái cố định 1 loại theo vùng gốc) và rương (theo map). Số lượng đồng bộ lúc mở túi đồ (`sync_from_game_state`).
const DEFAULT_MATERIALS: Array[Dictionary] = [
	{
		"id": "amber",
		"name": "Hổ Phách Rừng",
		"count": 0,
		"drop_location": "Vị trí rơi: Rừng Rậm · Quái rừng & Rương",
		"effect": "Nguyên liệu kết tinh sinh khí của Rừng Rậm. Rơi từ quái rừng (Thỏ, Ong, Lợn rừng, Sói đêm…) ở bất kỳ map nào và từ rương ở Rừng Rậm. Dùng để nâng cấp kỹ năng vũ khí.",
		"icon_type": "amber",
		"color": Color("#E88823"),
		"accent": Color("#FFD27D"),
	},
	{
		"id": "sand_gem",
		"name": "Ngọc Sa Thạch",
		"count": 0,
		"drop_location": "Vị trí rơi: Sa Mạc · Quái sa mạc & Rương",
		"effect": "Viên ngọc xanh ngọc kết lại trong lòng đá cát. Rơi từ quái sa mạc (Bọ hung, Bọ cạp, Golem…) ở bất kỳ map nào và từ rương ở Sa Mạc. Dùng để nâng cấp kỹ năng vũ khí.",
		"icon_type": "crystal",
		"color": Color("#3FB5A6"),
		"accent": Color("#E8D29A"),
	},
	{
		"id": "swamp_scale",
		"name": "Vảy Đầm",
		"count": 0,
		"drop_location": "Vị trí rơi: Đầm Lầy · Quái đầm & Rương",
		"effect": "Mảnh vảy ánh rêu cứng như sừng. Rơi từ quái đầm lầy (Đỉa, Ếch phun độc, Cá sấu bùn) ở bất kỳ map nào và từ rương ở Đầm Lầy. Dùng để nâng cấp kỹ năng vũ khí.",
		"icon_type": "scale",
		"color": Color("#6E9447"),
		"accent": Color("#C6E08A"),
	},
]

## Vật phẩm cốt truyện (không phải nguyên liệu) – hiện sau các nguyên liệu khi đã nhận
const SKILL_BOOK_ITEM := {
	"id": "skill_book",
	"name": "Bí Kíp Hộ Vệ",
	"count": 1,
	"drop_location": "Nhận từ: Bác Thợ Rèn · Ngã ba, Rừng Rậm",
	"effect": "Cuốn sổ các Hộ Vệ đời trước gửi lại Bác Thợ Rèn, ghi chiêu thức của cả dòng tộc. Bấm K để mở Cây kỹ năng.",
	"icon_type": "book",
	"color": Color("#28362E"),
	"accent": Color("#E0A64A"),
}

var _materials: Array[Dictionary] = []
var _slots: Array[Button] = []
var _selected_index := 0

const OPEN_DURATION := 0.46
const CLOSE_DURATION := 0.36

## Cho phép bật/tắt hoạt ảnh đóng mở sách (mặc định bật khi chạy game/F6; trong headless CLI tự tắt trừ khi test bật cờ này).
var animate_transitions := true
var force_animate_in_headless := false

var _is_open := true
var _open_progress := 1.0
var _anim_opening := true
var _anim_tween: Tween
var _did_pause_tree := false
var _base_book_scale := Vector2.ONE
var _base_book_pos := Vector2.ZERO

var _dim_layer: ColorRect
var _book_frame: Control
var _left_wing: Control
var _right_wing: Control
var _left_content: Control
var _right_content: Control
var _spine_canvas: Control
var _flip_overlay: BookFlipOverlayCanvas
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
		sync_from_game_state()
	# Khi mở trực tiếp scene bằng F6 (visible = true ngay từ đầu), tự động chạy hiệu ứng mở sách!
	if visible and _should_animate():
		_is_open = true
		_anim_opening = true
		_apply_open_progress(0.0)
		_start_open_tween()
	else:
		_is_open = visible
		_apply_open_progress(1.0 if visible else 0.0)


func _should_animate() -> bool:
	return animate_transitions and (DisplayServer.get_name() != "headless" or force_animate_in_headless)


func get_open_progress() -> float:
	return _open_progress


func _build_ui() -> void:
	# Lớp phủ mờ phía sau cuốn sách
	_dim_layer = ColorRect.new()
	_dim_layer.name = "DimLayer"
	_dim_layer.color = Color(0.04, 0.07, 0.05, 0.62)
	_dim_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_dim_layer)

	# Khung sách chuẩn 1440 × 800 px
	_book_frame = Control.new()
	_book_frame.name = "BookFrame"
	_book_frame.custom_minimum_size = BOOK_SIZE
	_book_frame.size = BOOK_SIZE
	_book_frame.pivot_offset = BOOK_SIZE * 0.5
	add_child(_book_frame)
	_book_frame.owner = self
	_book_frame.unique_name_in_owner = true

	# Hai cánh trang sách (LeftWing & RightWing) xoay/gập quanh tâm gáy sách (720, 400)
	_left_wing = Control.new()
	_left_wing.name = "LeftWing"
	_left_wing.position = Vector2.ZERO
	_left_wing.size = BOOK_SIZE
	_left_wing.pivot_offset = Vector2(720, 400)
	_left_wing.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_book_frame.add_child(_left_wing)
	_left_wing.owner = self
	_left_wing.unique_name_in_owner = true

	_right_wing = Control.new()
	_right_wing.name = "RightWing"
	_right_wing.position = Vector2.ZERO
	_right_wing.size = BOOK_SIZE
	_right_wing.pivot_offset = Vector2(720, 400)
	_right_wing.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_book_frame.add_child(_right_wing)
	_right_wing.owner = self
	_right_wing.unique_name_in_owner = true

	# Các lớp mép giấy xếp chồng dưới đáy (trang trái & trang phải) — không có viền đen/bìa tối bao ngoài
	_add_page_stack(_left_wing, Vector2(18, 14), Vector2(688, 752), true)
	_add_page_stack(_right_wing, Vector2(734, 14), Vector2(688, 752), false)

	# Lớp chất liệu giấy hơi sần sùi, vết ố mờ và vết sứt nhẹ ở mép trang (tách theo từng cánh sách để gập mở tự nhiên)
	var rough_paper_left := BookRoughPaperCanvas.new(-1)
	rough_paper_left.name = "BookRoughPaper"
	rough_paper_left.position = Vector2.ZERO
	rough_paper_left.size = BOOK_SIZE
	_left_wing.add_child(rough_paper_left)
	rough_paper_left.owner = self
	rough_paper_left.unique_name_in_owner = true

	var rough_paper_right := BookRoughPaperCanvas.new(1)
	rough_paper_right.name = "BookRoughPaperRight"
	rough_paper_right.position = Vector2.ZERO
	rough_paper_right.size = BOOK_SIZE
	_right_wing.add_child(rough_paper_right)

	# Các đường kẻ mảnh mô phỏng độ dày của các lớp trang giấy ở cạnh trái và cạnh phải của sổ
	var page_edges_left := BookPageEdgesCanvas.new(-1)
	page_edges_left.name = "BookPageEdges"
	page_edges_left.position = Vector2.ZERO
	page_edges_left.size = BOOK_SIZE
	_left_wing.add_child(page_edges_left)
	page_edges_left.owner = self
	page_edges_left.unique_name_in_owner = true

	var page_edges_right := BookPageEdgesCanvas.new(1)
	page_edges_right.name = "BookPageEdgesRight"
	page_edges_right.position = Vector2.ZERO
	page_edges_right.size = BOOK_SIZE
	_right_wing.add_child(page_edges_right)

	# Gáy sách ở giữa
	_spine_canvas = BookSpineCanvas.new()
	_spine_canvas.name = "BookSpine"
	_spine_canvas.position = Vector2(702, 16)
	_spine_canvas.size = Vector2(36, 766)
	_book_frame.add_child(_spine_canvas)

	# --- NỘI DUNG TRANG TRÁI: Tiêu đề INVENTORY + Lưới 4×4 (600 × 600 px) ---
	_left_content = Control.new()
	_left_content.name = "LeftContent"
	_left_content.position = Vector2.ZERO
	_left_content.size = BOOK_SIZE
	_left_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_left_wing.add_child(_left_content)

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
	_left_content.add_child(inv_title)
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
	_left_content.add_child(_grid)
	_grid.owner = self
	_grid.unique_name_in_owner = true

	_slots.clear()
	for i in 16:
		var slot: Button = SLOT_SCRIPT.new()
		slot.name = "Slot_%02d" % i
		slot.pressed.connect(select_slot.bind(i))
		_grid.add_child(slot)
		_slots.append(slot)

	# --- NỘI DUNG TRANG PHẢI: Nút đóng X + Ô ảnh Preview phẳng (300 × 300 px) + Vùng mô tả không khung bo ---
	_right_content = Control.new()
	_right_content.name = "RightContent"
	_right_content.position = Vector2.ZERO
	_right_content.size = BOOK_SIZE
	_right_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_right_wing.add_child(_right_content)

	var close_btn := CloseBookButton.new()
	close_btn.name = "CloseButton"
	close_btn.position = Vector2(1344, 42)
	close_btn.size = Vector2(48, 48)
	close_btn.pressed.connect(close)
	_right_content.add_child(close_btn)
	close_btn.owner = self
	close_btn.unique_name_in_owner = true

	_preview_box = Panel.new()
	_preview_box.name = "PreviewBox"
	_preview_box.position = Vector2(928, 74)
	_preview_box.custom_minimum_size = PREVIEW_SIZE
	_preview_box.size = PREVIEW_SIZE
	_preview_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_preview_box.add_theme_stylebox_override("panel", SLOT_SCRIPT.make_flat_style(COLOR_SLOT_FLAT, 10))
	_right_content.add_child(_preview_box)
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
	_right_content.add_child(_desc_area)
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
	_right_content.add_child(footer_hint)
	footer_hint.owner = self
	footer_hint.unique_name_in_owner = true

	# Lớp hiệu ứng các tờ giấy lật cong qua gáy & bóng đổ chiều sâu khi đóng/mở sách
	_flip_overlay = BookFlipOverlayCanvas.new()
	_flip_overlay.name = "BookFlipOverlay"
	_flip_overlay.position = Vector2.ZERO
	_flip_overlay.size = BOOK_SIZE
	_flip_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_book_frame.add_child(_flip_overlay)
	_flip_overlay.owner = self
	_flip_overlay.unique_name_in_owner = true


func _add_page_stack(parent: Control, pos: Vector2, page_size: Vector2, is_left: bool) -> void:
	var stack2 := Panel.new()
	stack2.position = pos + Vector2(0, 18)
	stack2.size = page_size
	stack2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack2.add_theme_stylebox_override("panel", _make_page_style(COLOR_PAGE_STACK_2, is_left))
	parent.add_child(stack2)

	var stack1 := Panel.new()
	stack1.position = pos + Vector2(0, 9)
	stack1.size = page_size
	stack1.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack1.add_theme_stylebox_override("panel", _make_page_style(COLOR_PAGE_STACK_1, is_left))
	parent.add_child(stack1)

	var page := Panel.new()
	page.name = "PageLeft" if is_left else "PageRight"
	page.position = pos
	page.size = page_size
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_theme_stylebox_override("panel", _make_page_style(COLOR_PAGE, is_left))
	parent.add_child(page)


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
	_base_book_pos = (vp - BOOK_SIZE) * 0.5
	var max_w := vp.x * 0.94
	var max_h := vp.y * 0.92
	var scale_factor := minf(1.0, minf(max_w / BOOK_SIZE.x, max_h / BOOK_SIZE.y))
	_base_book_scale = Vector2.ONE * (scale_factor * 0.8)
	_apply_open_progress(_open_progress)


## Cập nhật toàn bộ hình học gập 2 cánh sách, độ mờ nội dung và hiệu ứng lật trang theo tiến trình p (0.0 = đóng, 1.0 = mở hoàn toàn).
func _apply_open_progress(p: float) -> void:
	_open_progress = clampf(p, 0.0, 1.0)
	if _book_frame == null:
		return
	if _dim_layer != null:
		_dim_layer.modulate.a = clampf(_open_progress * 1.25, 0.0, 1.0)

	var ease_book := 1.0 - pow(1.0 - _open_progress, 2.2)
	_book_frame.scale = _base_book_scale * lerpf(0.86, 1.0, ease_book)
	_book_frame.position = _base_book_pos + Vector2(0.0, lerpf(26.0, 0.0, ease_book))
	_book_frame.modulate.a = clampf(_open_progress * 4.5, 0.0, 1.0)

	# Tính độ mở ngang của cánh trang trái & cánh trang phải quanh trục gáy sách (x = 720)
	var left_raw := clampf((_open_progress - 0.02) / 0.84, 0.0, 1.0) if _anim_opening else clampf(_open_progress / 0.90, 0.0, 1.0)
	var right_raw := clampf((_open_progress - 0.10) / 0.86, 0.0, 1.0) if _anim_opening else clampf((_open_progress - 0.04) / 0.90, 0.0, 1.0)
	var left_spread := 1.0 - pow(1.0 - left_raw, 2.5)
	var right_spread := 1.0 - pow(1.0 - right_raw, 2.5)

	if _left_wing != null:
		_left_wing.scale = Vector2(lerpf(0.04, 1.0, left_spread), lerpf(0.94, 1.0, left_spread))
	if _right_wing != null:
		_right_wing.scale = Vector2(lerpf(0.04, 1.0, right_spread), lerpf(0.94, 1.0, right_spread))

	# Nội dung (chữ & lưới ô) hiện rõ dần sau khi cánh giấy đã xòe ra để tránh cảm giác chữ bị bẹp khi trang đang lật
	if _left_content != null:
		_left_content.modulate.a = clampf((left_spread - 0.30) / 0.62, 0.0, 1.0)
	if _right_content != null:
		_right_content.modulate.a = clampf((right_spread - 0.34) / 0.60, 0.0, 1.0)

	if _flip_overlay != null:
		_flip_overlay.set_flip_state(_open_progress, _anim_opening, left_spread, right_spread)


func _kill_anim_tween() -> void:
	if _anim_tween != null and _anim_tween.is_valid():
		_anim_tween.kill()
	_anim_tween = null


func _start_open_tween() -> void:
	_kill_anim_tween()
	_anim_tween = create_tween()
	_anim_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_anim_tween.tween_method(_apply_open_progress, _open_progress, 1.0, OPEN_DURATION).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _start_close_tween() -> void:
	_kill_anim_tween()
	_anim_tween = create_tween()
	_anim_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_anim_tween.tween_method(_apply_open_progress, _open_progress, 0.0, CLOSE_DURATION).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_anim_tween.tween_callback(func() -> void:
		if not _is_open:
			hide()
			_release_tree_pause()
			closed.emit()
	)


func _acquire_tree_pause() -> void:
	if not is_inside_tree():
		return
	if get_tree().current_scene == self:
		return
	if not get_tree().paused:
		get_tree().paused = true
		_did_pause_tree = true


func _release_tree_pause() -> void:
	if _is_open:
		return
	if _did_pause_tree and is_inside_tree():
		get_tree().paused = false
	_did_pause_tree = false


func _exit_tree() -> void:
	_release_tree_pause()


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


## Đồng bộ số lượng nguyên liệu khi mở túi đồ: Hổ Phách Rừng từ AmberPickup.total (hoặc SaveManager), loại khác từ GameMaterials.
func sync_from_game_state(amber_override: int = -1) -> void:
	var list: Array[Dictionary] = []
	for item in DEFAULT_MATERIALS:
		list.append(item.duplicate())
	var live_amber := amber_override
	if live_amber < 0:
		var sm := get_tree().root.get_node_or_null("SaveManager") if is_inside_tree() else null
		if sm != null:
			live_amber = int(sm.call("get_value", "progress", "amber", -1))
	# chỉ hiện nguyên liệu đang có (ô có số lượng 0 là ô trống) – xếp liền nhau từ ô đầu
	var have: Array[Dictionary] = []
	for item in list:
		var id := str(item["id"])
		if id == GameMaterials.AMBER:
			item["count"] = maxi(live_amber, 0) if live_amber >= 0 else GameMaterials.count(id)
		else:
			item["count"] = GameMaterials.count(id)
		if int(item["count"]) > 0:
			have.append(item)
	# vật phẩm cốt truyện: Bí kíp Hộ Vệ (Bác Thợ Rèn trao – SaveManager progress/skill_book)
	var sm2 := get_tree().root.get_node_or_null("SaveManager") if is_inside_tree() else null
	if sm2 != null and sm2.call("get_value", "progress", "skill_book", false) == true:
		have.append(SKILL_BOOK_ITEM.duplicate())
	set_materials(have)


func open(amber_override: int = -1) -> void:
	var was_closed := (not visible) or (not _is_open)
	sync_from_game_state(amber_override)
	_is_open = true
	_anim_opening = true
	_acquire_tree_pause()
	if _should_animate():
		if not visible or _open_progress >= 0.99:
			_open_progress = 0.0
		_fit_book_to_viewport()
		show()
		_start_open_tween()
	else:
		_kill_anim_tween()
		_open_progress = 1.0
		_fit_book_to_viewport()
		show()
	if was_closed and _selected_index >= 0 and _selected_index < _slots.size():
		_slots[_selected_index].grab_focus()


func close() -> void:
	if not visible or not _is_open:
		return
	_is_open = false
	_anim_opening = false
	if _should_animate():
		_start_close_tween()
	else:
		_kill_anim_tween()
		_apply_open_progress(0.0)
		hide()
		# Nhả pause ở cuối khung hiện tại để cú click đóng nút X không lọt xuống Foxy3D
		_release_tree_pause.call_deferred()
		closed.emit()


func toggle(amber_override: int = -1) -> void:
	Sfx.play(&"ui_click", -4.0, 0.04)
	if visible and _is_open:
		close()
	else:
		open(amber_override)


func _input(event: InputEvent) -> void:
	if not visible or not _is_open:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var code: Key = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
		if code == KEY_TAB or code == KEY_B or event.is_action_pressed("ui_cancel"):
			get_viewport().set_input_as_handled()
			close()


func _unhandled_input(event: InputEvent) -> void:
	# Hỗ trợ khi chạy trực tiếp scene inventory_ui.tscn bằng F6: bấm Tab / B / Space để mở lại hoặc đóng sách xem hiệu ứng
	if is_inside_tree() and get_tree().current_scene == self:
		if event is InputEventKey and event.pressed and not event.echo:
			var code: Key = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
			if code == KEY_TAB or code == KEY_B or (not _is_open and (code == KEY_SPACE or code == KEY_ENTER)):
				get_viewport().set_input_as_handled()
				toggle()
				return
		if not _is_open and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			get_viewport().set_input_as_handled()
			open()
			return
	if not visible or not _is_open:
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
	var _side := 0 # -1: chỉ trang trái, 1: chỉ trang phải, 0: cả hai

	func _init(side := 0) -> void:
		_side = side
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var stain_soft := Color(0.58, 0.48, 0.35, 0.065)
		var stain_mid := Color(0.54, 0.44, 0.31, 0.09)
		var ring_col := Color(0.52, 0.42, 0.30, 0.11)
		var nick_col := Color("#C4B79E")
		var nick_dark := Color("#AE9F84")

		if _side >= 0:
			# Vết ố mờ ở góc dưới trái của trang phải & góc trên phải của trang phải (giống ảnh sách mẫu nhưng dịu nhẹ)
			draw_circle(Vector2(785, 695), 54.0, stain_soft)
			draw_circle(Vector2(825, 725), 34.0, stain_soft)
			draw_arc(Vector2(792, 690), 46.0, 0.2, 4.8, 28, ring_col, 2.0, true)

			draw_circle(Vector2(1365, 118), 38.0, stain_soft)
			draw_circle(Vector2(1335, 86), 24.0, stain_soft)
			draw_circle(Vector2(1312, 132), 11.0, stain_mid)

			var right_nicks := [130.0, 310.0, 495.0, 640.0]
			for ny in right_nicks:
				var pts := PackedVector2Array([
					Vector2(1422, ny - 5),
					Vector2(1416, ny),
					Vector2(1422, ny + 5),
				])
				draw_colored_polygon(pts, nick_col)

			for nx in [890.0, 1240.0]:
				var pts := PackedVector2Array([
					Vector2(nx - 6, 14),
					Vector2(nx, 19),
					Vector2(nx + 6, 14),
				])
				draw_colored_polygon(pts, nick_dark)

		if _side <= 0:
			# Vết ố nhẹ ở góc dưới trái trang trái & sát gáy sách
			draw_circle(Vector2(56, 728), 32.0, stain_soft)
			draw_circle(Vector2(676, 62), 26.0, stain_soft)

			var left_nicks := [95.0, 240.0, 415.0, 590.0, 685.0]
			for ny in left_nicks:
				var pts := PackedVector2Array([
					Vector2(18, ny - 5),
					Vector2(24, ny),
					Vector2(18, ny + 5),
				])
				draw_colored_polygon(pts, nick_col)

			for nx in [180.0, 520.0]:
				var pts := PackedVector2Array([
					Vector2(nx - 6, 14),
					Vector2(nx, 19),
					Vector2(nx + 6, 14),
				])
				draw_colored_polygon(pts, nick_dark)

		# Hạt thớ giấy (paper grain) nhẹ nhàng trên từng trang
		var rng := RandomNumberGenerator.new()
		rng.seed = 1440800
		var speck_dark := Color(0.48, 0.38, 0.27, 0.075)
		var speck_light := Color(0.98, 0.95, 0.88, 0.14)
		for i in 140:
			var is_left_page := (i % 2 == 0)
			var px := rng.randf_range(32.0, 686.0) if is_left_page else rng.randf_range(750.0, 1404.0)
			var py := rng.randf_range(28.0, 748.0)
			var pr := rng.randf_range(1.1, 2.4)
			if (is_left_page and _side <= 0) or (not is_left_page and _side >= 0):
				draw_circle(Vector2(px, py), pr, speck_dark if (i % 3 != 0) else speck_light)


## Vẽ các đường kẻ mảnh mô phỏng độ dày của các lớp trang giấy xếp chồng ở cạnh trái, cạnh phải và mép dưới của sổ.
class BookPageEdgesCanvas extends Control:
	var _side := 0 # -1: trang trái, 1: trang phải, 0: cả hai

	func _init(side := 0) -> void:
		_side = side
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var line_dark := Color(0.44, 0.36, 0.27, 0.55)
		var line_light := Color(0.95, 0.90, 0.80, 0.45)
		if _side <= 0:
			# Cạnh đứng bên trái của xấp trang trái (x = 10..18, y = 26..760)
			for i in 3:
				var lx := 11.0 + i * 2.5
				var top_y := 26.0 + i * 3.0
				var bot_y := 764.0 + (2 - i) * 4.0
				draw_line(Vector2(lx, top_y), Vector2(lx, bot_y), line_dark, 1.2)
				draw_line(Vector2(lx + 1.0, top_y), Vector2(lx + 1.0, bot_y), line_light, 1.0)
			for k in 3:
				var by := 769.0 + k * 4.5
				draw_line(Vector2(28, by), Vector2(698, by), line_dark, 1.1)
		if _side >= 0:
			# Cạnh đứng bên phải của xấp trang phải (x = 1422..1430, y = 26..760)
			for i in 3:
				var rx := 1423.0 + i * 2.5
				var top_y := 26.0 + (2 - i) * 3.0
				var bot_y := 764.0 + i * 4.0
				draw_line(Vector2(rx, top_y), Vector2(rx, bot_y), line_dark, 1.2)
				draw_line(Vector2(rx - 1.0, top_y), Vector2(rx - 1.0, bot_y), line_light, 1.0)
			for k in 3:
				var by := 769.0 + k * 4.5
				draw_line(Vector2(742, by), Vector2(1412, by), line_dark, 1.1)


## Lớp diễn hoạt hiệu ứng lật trang giấy cong 3D & bóng đổ chiều sâu khi đóng/mở sách.
class BookFlipOverlayCanvas extends Control:
	var _progress := 1.0
	var _opening := true
	var _left_spread := 1.0
	var _right_spread := 1.0

	func set_flip_state(progress: float, opening: bool, left_spread: float, right_spread: float) -> void:
		_progress = progress
		_opening = opening
		_left_spread = left_spread
		_right_spread = right_spread
		queue_redraw()

	func _draw() -> void:
		if _progress >= 0.995 or _progress <= 0.005:
			return
		var spine_x := 720.0
		var top_y := 14.0
		var bot_y := 766.0
		var page_w := 688.0

		# 1. Bóng đổ râm trên 2 cánh trang giấy khi đang nghiêng khép/mở
		var fold_shade_a := (1.0 - _progress) * 0.34
		if _left_spread > 0.02:
			var lw := page_w * _left_spread
			draw_rect(Rect2(spine_x - lw, top_y, lw, bot_y - top_y), Color(0.24, 0.18, 0.12, fold_shade_a * 0.65))
			# Bóng khe gáy bên trái
			var sw_l := minf(110.0, lw * 0.45)
			draw_rect(Rect2(spine_x - sw_l, top_y, sw_l, bot_y - top_y), Color(0.20, 0.14, 0.09, fold_shade_a * 0.85))
		if _right_spread > 0.02:
			var rw := page_w * _right_spread
			draw_rect(Rect2(spine_x, top_y, rw, bot_y - top_y), Color(0.22, 0.16, 0.11, fold_shade_a * 0.55))
			# Bóng khe gáy bên phải
			var sw_r := minf(110.0, rw * 0.45)
			draw_rect(Rect2(spine_x, top_y, sw_r, bot_y - top_y), Color(0.20, 0.14, 0.09, fold_shade_a * 0.85))

		# 2. Vẽ 2 tờ giấy đang lật vồng cong qua gáy sách (lệch pha nhau tạo cảm giác nhiều trang giấy lật)
		var leaf_Windows := [Vector2(0.08, 0.82), Vector2(0.24, 0.96)]
		for idx in leaf_Windows.size():
			var win: Vector2 = leaf_Windows[idx]
			var local_t := clampf((_progress - win.x) / (win.y - win.x), 0.0, 1.0)
			if local_t <= 0.01 or local_t >= 0.99:
				continue
			# Khi mở: tờ giấy lật từ phải (0.0) sang trái (1.0); khi đóng: khép về giữa
			var flip_t := local_t
			var angle := flip_t * PI
			var cos_a := cos(angle)
			var sin_a := sin(angle)

			# Phạm vi ngang giới hạn trong bề rộng trang hiện tại để không tràn khỏi mép sách đang mở
			var max_reach := (page_w * _right_spread if cos_a >= 0.0 else page_w * _left_spread) * 0.96
			var tip_dx := cos_a * max_reach
			var tip_x := spine_x + tip_dx
			# Độ vồng cong phối cảnh của tờ giấy khi nhấc lên khỏi mặt sách
			var arch := sin_a * (46.0 if idx == 0 else 34.0)

			# Bóng đổ mềm của tờ giấy đang lật rơi trên mặt trang bên dưới
			var shadow_dx := tip_dx * 1.06
			var sh_x0 := minf(spine_x, spine_x + shadow_dx)
			var sh_w := absf(shadow_dx)
			if sh_w > 4.0:
				draw_rect(Rect2(sh_x0, top_y + 6.0, sh_w, bot_y - top_y - 12.0), Color(0.18, 0.13, 0.08, sin_a * 0.16))

			# Đa giác mặt tờ giấy đang lật với đường cong parabol ở mép trên & mép dưới
			var poly := PackedVector2Array()
			var steps := 10
			for s in range(steps + 1):
				var u := float(s) / float(steps)
				var px := lerpf(spine_x, tip_x, u)
				# Công thức vồng cong: cao nhất ở giữa tờ giấy và nhấc ở đầu mép ngoài
				var curve := sin(u * PI * 0.75) * arch
				poly.append(Vector2(px, top_y - curve))
			for s in range(steps, -1, -1):
				var u := float(s) / float(steps)
				var px := lerpf(spine_x, tip_x, u)
				var curve := sin(u * PI * 0.75) * arch * 0.72
				poly.append(Vector2(px, bot_y - curve))

			# Màu tờ giấy sáng lên khi hướng lên đỉnh vòm, sẫm nhẹ khi áp sát gáy
			var paper_col := Color("#E5DAC3").lightened(sin_a * 0.07).darkened((1.0 - sin_a) * 0.05)
			paper_col.a = clampf(sin_a * 1.6, 0.0, 0.96)
			draw_colored_polygon(poly, paper_col)

			# Viền mép tờ giấy đang lật để thấy rõ từng trang tách biệt
			var edge_col := Color(0.55, 0.45, 0.34, sin_a * 0.55)
			for s in range(steps):
				draw_line(poly[s], poly[s + 1], edge_col, 1.6, true)
			var tip_top := poly[steps]
			var tip_bot := poly[steps + 1]
			draw_line(tip_top, tip_bot, edge_col, 2.0, true)
