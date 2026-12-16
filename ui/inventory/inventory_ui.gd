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
const ROUGH_PAPER_SHADER_PATH := "res://assets/shaders/rough_parchment_page.gdshader"   # chỉ công cụ dựng ảnh dùng
const PAGE_LEFT_TEX := preload("res://assets/ui/baked/book_page_left.webp")
const PAGE_RIGHT_TEX := preload("res://assets/ui/baked/book_page_right.webp")
## Bề rộng ảnh mỗi trang (đơn vị khung sách 1440 × 800)
const PAGE_BAKE_W := 736.0
const SKILL_PAGE_SCRIPT := preload("res://ui/inventory/skill_tree_page.gd")
## Tab đang mở: túi đồ hoặc Cây kỹ năng (12/2026 – 2 nhãn sổ bên trái cuốn sách; phím K mở thẳng tab kỹ năng)
const TAB_ITEMS := "items"
const TAB_SKILLS := "skills"

const BOOK_SIZE := Vector2(1440, 800)
const GRID_SIZE := Vector2(600, 600)
const PREVIEW_SIZE := Vector2(300, 300)

const COLOR_COVER := Color("#28362E")
const COLOR_COVER_SHADOW := Color("#1A241E")
const COLOR_PAGE := Color("#DED0B5")
const COLOR_PAGE_STACK_1 := Color("#C1B398")
const COLOR_PAGE_STACK_2 := Color("#9C8E74")
const COLOR_SLOT_FLAT := Color(0.635, 0.553, 0.424, 0.36)
const COLOR_BADGE_BG := Color(0.608, 0.525, 0.400, 0.38)
const COLOR_HEADER := Color("#4E3B28")
const COLOR_TITLE := Color("#2F2014")
const COLOR_BADGE_TEXT := Color("#4B3723")
const COLOR_BADGE_DOT := Color("#C9822B")
const COLOR_EFFECT := Color("#4A3F35")
const COLOR_HINT_FOOTER := Color("#6B5741")
const COLOR_INK_LETTERPRESS := Color(1.0, 0.965, 0.878, 0.42)

## Nguyên liệu trong túi đồ = 4 nguyên liệu nâng cấp có thật trong game (`GameMaterials`), mỗi map một loại – rơi từ quái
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
	{
		"id": "fire_stone",
		"name": "Đá Hỏa Tinh",
		"count": 0,
		"drop_location": "Vị trí rơi: Núi Đá · Quái núi & Rương",
		"effect": "Khối đá núi lửa còn ấm, lõi đỏ rực như than hồng. Rơi từ quái núi (Dơi, Tê tê, Golem pha lê…) ở bất kỳ map nào và từ rương ở Núi Đá. Dùng để nâng cấp kỹ năng Búa.",
		"icon_type": "fire_stone",
		"color": Color("#C2452A"),
		"accent": Color("#FFB24A"),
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
var _skill_page: Control
var _page_rects: Array[TextureRect] = []   # 2 ảnh trang sách đã nướng – tab Kỹ năng tô sậm nhẹ qua modulate
## Màu modulate cho ảnh trang giấy ở tab Kỹ năng (sậm hơn giấy túi đồ một chút để các ô kỹ năng nổi lên)
const SKILL_PAGE_MODULATE := Color(0.84, 0.82, 0.80, 1.0)
var _tab_buttons := {}
var tab := TAB_ITEMS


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

	# Mặt giấy 2 trang (xấp giấy, giấy sần, thớ giấy, mép trang): ảnh vẽ sẵn, mỗi trang 1 lần vẽ.
	# Vẽ trực tiếp tốn ~3.400 lần vẽ MỖI KHUNG (mỗi thớ giấy 1 lần) + shader nhiễu → điện thoại còn 12 FPS lúc mở túi.
	_add_baked_page(_left_wing, PAGE_LEFT_TEX, Vector2.ZERO, "BookRoughPaper")
	_add_baked_page(_right_wing, PAGE_RIGHT_TEX, Vector2(BOOK_SIZE.x - PAGE_BAKE_W, 0.0), "BookRoughPaperRight")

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
	inv_title.add_theme_font_override("font", SLOT_SCRIPT.make_trajan_font(4))
	inv_title.add_theme_font_size_override("font_size", 44)
	inv_title.add_theme_color_override("font_color", COLOR_HEADER)
	inv_title.add_theme_color_override("font_shadow_color", COLOR_INK_LETTERPRESS)
	inv_title.add_theme_constant_override("shadow_offset_x", 0)
	inv_title.add_theme_constant_override("shadow_offset_y", 2)
	inv_title.add_theme_constant_override("shadow_outline_size", 0)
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

	# Tên vật phẩm: Phông chữ cổ thư RPG (UTM Trajan Pro Bold), 48px + hiệu ứng in dập nhẹ trên giấy sần
	_item_title = Label.new()
	_item_title.name = "ItemTitle"
	_item_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_item_title.add_theme_font_override("font", SLOT_SCRIPT.make_trajan_font(2))
	_item_title.add_theme_font_size_override("font_size", 48)
	_item_title.add_theme_color_override("font_color", COLOR_TITLE)
	_item_title.add_theme_color_override("font_shadow_color", COLOR_INK_LETTERPRESS)
	_item_title.add_theme_constant_override("shadow_offset_x", 0)
	_item_title.add_theme_constant_override("shadow_offset_y", 2)
	_item_title.add_theme_constant_override("shadow_outline_size", 0)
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
	var badge_style := SLOT_SCRIPT.make_flat_style(COLOR_BADGE_BG, 99)
	badge_style.content_margin_left = 22
	badge_style.content_margin_right = 22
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

	# Tag vị trí rơi: Phông sách cổ Constantia Bold, 20px, không in nghiêng
	_drop_label = Label.new()
	_drop_label.name = "DropLocationLabel"
	_drop_label.add_theme_font_override("font", SLOT_SCRIPT.make_book_font(true, false, 700))
	_drop_label.add_theme_font_size_override("font_size", 20)
	_drop_label.add_theme_color_override("font_color", COLOR_BADGE_TEXT)
	badge_row.add_child(_drop_label)
	_drop_label.owner = self
	_drop_label.unique_name_in_owner = true

	# Đoạn văn mô tả tác dụng: Phông sách cổ Constantia Italic, 24px, giãn dòng ~145% (line_spacing 9px), màu nâu mực sẫm #4A3F35
	_effect_label = Label.new()
	_effect_label.name = "EffectLabel"
	_effect_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_effect_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_effect_label.custom_minimum_size = Vector2(520, 0)
	_effect_label.add_theme_font_override("font", SLOT_SCRIPT.make_book_font(false, true, 400))
	_effect_label.add_theme_font_size_override("font_size", 24)
	_effect_label.add_theme_color_override("font_color", COLOR_EFFECT)
	_effect_label.add_theme_constant_override("line_spacing", 9)
	desc_col.add_child(_effect_label)
	_effect_label.owner = self
	_effect_label.unique_name_in_owner = true

	# Dòng gợi ý phím tắt thao tác tinh tế ở sát đáy trang phải để cân đối thị giác với lưới 4×4 bên trái
	var footer_hint := Label.new()
	footer_hint.name = "FooterHintLabel"
	footer_hint.text = touch_words("[Chuột trái] Chọn vật phẩm   •   [B] Đóng túi")
	footer_hint.position = Vector2(778, 720)
	footer_hint.size = Vector2(600, 32)
	footer_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	footer_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	footer_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	footer_hint.add_theme_font_override("font", SLOT_SCRIPT.make_book_font(false, true, 400))
	footer_hint.add_theme_font_size_override("font_size", 17)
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

	# --- Cây kỹ năng: tờ giấy trải ngang 2 trang (ẩn khi ở tab túi đồ) + 2 nhãn sổ bên trái ---
	_skill_page = SKILL_PAGE_SCRIPT.new()
	_skill_page.visible = false
	_book_frame.add_child(_skill_page)
	_skill_page.connect("close_requested", close)
	var ty := 96.0
	for t in [[TAB_ITEMS, "Túi đồ"], [TAB_SKILLS, "Kỹ năng"]]:
		var b := BookmarkTab.new()
		b.name = "Tab_" + str(t[0])
		b.text = str(t[1])
		b.position = Vector2(-58, ty)
		b.size = Vector2(70, 150)
		b.add_theme_font_override("font", SLOT_SCRIPT.make_book_font(true, false, 700))
		b.add_theme_font_size_override("font_size", 20)
		b.pressed.connect(set_tab.bind(str(t[0])))
		_book_frame.add_child(b)
		_book_frame.move_child(b, 0)
		_tab_buttons[t[0]] = b
		ty += 166.0
	_update_tab_buttons()
	_flip_overlay.owner = self
	_flip_overlay.unique_name_in_owner = true


func _add_baked_page(parent: Control, tex: Texture2D, pos: Vector2, page_name: String) -> void:
	var r := TextureRect.new()
	r.name = page_name
	r.texture = tex
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.position = pos
	r.size = Vector2(PAGE_BAKE_W, BOOK_SIZE.y)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(r)
	r.owner = self
	r.unique_name_in_owner = true
	_page_rects.append(r)


## Vẽ trực tiếp mặt giấy 1 trang (không dùng trong game – `tools/build_ui_bakes.gd` gọi để dựng 2 ảnh PAGE_*_TEX).
## Sửa hình giấy ở đây / ở các lớp Book*Canvas thì chạy lại công cụ đó.
static func make_live_page(is_left: bool) -> Control:
	var wing := Control.new()
	wing.size = BOOK_SIZE
	_add_page_stack(wing, Vector2(18, 14) if is_left else Vector2(734, 14), Vector2(688, 752), is_left)
	var paper := BookRoughPaperCanvas.new(-1 if is_left else 1)
	paper.size = BOOK_SIZE
	wing.add_child(paper)
	var edges := BookPageEdgesCanvas.new(-1 if is_left else 1)
	edges.size = BOOK_SIZE
	wing.add_child(edges)
	return wing


static func _add_page_stack(parent: Control, pos: Vector2, page_size: Vector2, is_left: bool) -> void:
	# Các lớp trang xếp chồng bên dưới với mép sờn hữu cơ đồng bộ với mặt giấy cổ thư Mẫu C
	var stack_canvas := BookPageStackCanvas.new(pos, page_size, is_left)
	stack_canvas.name = "PageStackLeft" if is_left else "PageStackRight"
	stack_canvas.position = Vector2.ZERO
	stack_canvas.size = BOOK_SIZE
	parent.add_child(stack_canvas)

	# Mặt giấy chính dùng shader cổ thư sần thô (Mẫu C: multi-octave fBm + micro-emboss + mép giấy sờn + bóng gáy cong)
	var pad := 8.0
	var page := ColorRect.new()
	page.name = "PageLeft" if is_left else "PageRight"
	page.position = pos - Vector2(pad, pad)
	page.size = page_size + Vector2(pad * 2.0, pad * 2.0)
	page.color = Color.WHITE
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = load(ROUGH_PAPER_SHADER_PATH)
	mat.set_shader_parameter("page_size", page_size)
	mat.set_shader_parameter("pad_px", pad)
	mat.set_shader_parameter("is_left", 1.0 if is_left else 0.0)
	mat.set_shader_parameter("page_seed", 17.0 if is_left else 43.0)
	page.material = mat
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

	if _skill_page != null:
		_skill_page.modulate.a = clampf((minf(left_spread, right_spread) - 0.34) / 0.6, 0.0, 1.0)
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
	_effect_label.text = touch_words(String(data.get("effect", "")))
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
	if tab == TAB_SKILLS:
		_skill_page.call("refresh")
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


## Đổi tab túi đồ / Cây kỹ năng
func set_tab(t: String) -> void:
	if t == tab and is_inside_tree():
		return
	tab = t
	var skills := tab == TAB_SKILLS
	_skill_page.visible = skills
	_left_content.visible = not skills
	_right_content.visible = not skills
	var page_mod := SKILL_PAGE_MODULATE if skills else Color.WHITE
	for pr in _page_rects:
		pr.modulate = page_mod
	if skills:
		var w: StringName = &"Sword"
		var foxy := get_tree().get_first_node_in_group("player") if is_inside_tree() else null
		if foxy != null and "current_weapon" in foxy:
			w = foxy.get("current_weapon")
		_skill_page.call("open_with", w)
	else:
		sync_from_game_state()
	_update_tab_buttons()
	Sfx.play(&"ui_click", -5.0, 0.04)


func _update_tab_buttons() -> void:
	for k in _tab_buttons:
		var b: BookmarkTab = _tab_buttons[k]
		b.active = k == tab
		b.queue_redraw()


## Mở thẳng vào Cây kỹ năng (phím K / nút trên HUD)
func open_skills() -> void:
	open()
	set_tab(TAB_SKILLS)


func toggle(amber_override: int = -1) -> void:
	Sfx.play(&"ui_click", -4.0, 0.04)
	if visible and _is_open:
		close()
	else:
		open(amber_override)
		set_tab(TAB_ITEMS)


func _input(event: InputEvent) -> void:
	if not visible or not _is_open:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var code: Key = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
		if code == KEY_TAB or code == KEY_B or event.is_action_pressed("ui_cancel"):
			get_viewport().set_input_as_handled()
			close()
		elif code == KEY_K:
			get_viewport().set_input_as_handled()
			if tab == TAB_SKILLS:
				close()
			else:
				set_tab(TAB_SKILLS)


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


## Nhãn sổ dọc thò ra mép trái cuốn sách (Túi đồ / Kỹ năng) – nhãn đang chọn sáng và nhô ra hơn
class BookmarkTab extends Button:
	var active := false

	func _ready() -> void:
		flat = true
		focus_mode = Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			add_theme_color_override(k, Color(0, 0, 0, 0))

	func _draw() -> void:
		var off := 0.0 if active else 12.0
		var r := Rect2(Vector2(off, 0), size - Vector2(off, 0))
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color("#E9DCC1") if active else Color("#9C8E74")
		sb.border_color = Color("#4E3B28")
		sb.set_border_width_all(3 if active else 2)
		sb.corner_radius_top_left = 12
		sb.corner_radius_bottom_left = 12
		draw_style_box(sb, r)
		var f := get_theme_font("font")
		var fs := get_theme_font_size("font_size")
		var col := Color("#2F2014") if active else Color("#2F2014", 0.7)
		# chữ dọc: vẽ từng ký tự của mỗi từ xếp chồng theo chiều dọc
		draw_set_transform(Vector2(r.position.x + r.size.x * 0.5 + fs * 0.35, size.y * 0.5), -PI * 0.5)
		draw_string(f, Vector2(-size.y * 0.5, 0), text, HORIZONTAL_ALIGNMENT_CENTER, size.y, fs, col)
		draw_set_transform(Vector2.ZERO)


## Node con duy nhất trong %PreviewBox: vẽ bóng dập chìm nhẹ và hình lớn của nguyên liệu đang chọn.
class PreviewArtworkCanvas extends Control:
	var _data: Dictionary = {}

	func set_item(data: Dictionary) -> void:
		_data = data.duplicate()
		queue_redraw()

	func _draw() -> void:
		var w := size.x
		var h := size.y
		# Bóng dập lõm rất nhẹ để khung Preview ăn khớp vào mặt giấy cổ thư sần
		draw_rect(Rect2(3, 0, w - 6, 3), Color(0.28, 0.21, 0.14, 0.14))
		draw_rect(Rect2(0, 3, 3, h - 6), Color(0.28, 0.21, 0.14, 0.14))
		draw_rect(Rect2(3, h - 2, w - 6, 2), Color(1.0, 0.97, 0.90, 0.34))
		draw_rect(Rect2(w - 2, 3, 2, h - 6), Color(1.0, 0.97, 0.90, 0.34))
		if _data.is_empty():
			return
		var rect := Rect2(Vector2(36, 36), size - Vector2(72, 72))
		var icon_type := String(_data.get("icon_type", "amber"))
		var col: Color = _data.get("color", Color("#E88823"))
		var acc: Color = _data.get("accent", Color("#FFD27D"))
		SLOT_SCRIPT.draw_material_artwork(self, rect, icon_type, col, acc)


## Vẽ gáy sách giữa 2 trang giấy bằng dải đổ bóng chuyển sắc mềm (không còn 3 vạch cứng).
class BookSpineCanvas extends Control:
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var steps := 18
		var slice_w := w / float(steps)
		var c_edge := Color(0.70, 0.635, 0.525, 0.85)
		var c_mid := Color(0.585, 0.52, 0.42, 0.95)
		var c_core := Color(0.408, 0.345, 0.263, 0.98)
		for i in steps:
			var t := (float(i) + 0.5) / float(steps)
			var dist := absf(t - 0.5) * 2.0 # 0 ở tâm gáy, 1 ở hai mép
			var col: Color
			if dist < 0.36:
				col = c_core.lerp(c_mid, dist / 0.36)
			else:
				col = c_mid.lerp(c_edge, (dist - 0.36) / 0.64)
			draw_rect(Rect2(float(i) * slice_w, 0.0, slice_w + 0.6, h), col)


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
		var cross := Color("#1F140B") if pressed_now else (Color("#2F2014") if hovered else Color("#54402D"))
		var highlight := Color(1.0, 0.97, 0.90, 0.58)
		# Chữ X to rõ (không có vòng tròn bao quanh), có bóng sáng dập chìm nhẹ trên giấy
		var arm := r * 0.64
		var stroke := 4.2 if hovered else 3.8
		var offset_hl := Vector2(0, 1.5)
		draw_line(c + Vector2(-arm, -arm) + offset_hl, c + Vector2(arm, arm) + offset_hl, highlight, stroke, true)
		draw_line(c + Vector2(arm, -arm) + offset_hl, c + Vector2(-arm, arm) + offset_hl, highlight, stroke, true)
		draw_line(c + Vector2(-arm, -arm), c + Vector2(arm, arm), cross, stroke, true)
		draw_line(c + Vector2(arm, -arm), c + Vector2(-arm, arm), cross, stroke, true)


## Xấp trang giấy xếp chồng dưới đáy mỗi cánh sách với mép sờn hữu cơ (deckled edges) khớp với Mẫu C.
class BookPageStackCanvas extends Control:
	var _pos := Vector2.ZERO
	var _page_size := Vector2(688, 752)
	var _is_left := true

	func _init(pos := Vector2.ZERO, page_size := Vector2(688, 752), is_left := true) -> void:
		_pos = pos
		_page_size = page_size
		_is_left = is_left
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	static func _edge_noise(t: float, lane: float, seed_val: float) -> float:
		var s := seed_val * 3.7
		var n1 := sin(t * 0.043 + s + lane * 1.7) * 0.52 + cos(t * 0.089 - s * 1.3 + lane) * 0.34
		var n2 := sin(t * 0.19 + s * 2.1 + lane * 3.1) * 0.42
		var n3 := cos(t * 0.41 - s * 0.8 + lane * 5.3) * 0.20
		return (n1 + n2 + n3) * 0.36

	static func _make_deckled_poly(pos: Vector2, sz: Vector2, is_left: bool, rough_amp: float, seed_val: float) -> PackedVector2Array:
		var pts := PackedVector2Array()
		var step := 14.0
		var w := sz.x
		var h := sz.y
		# Cạnh trên
		var px := 0.0
		while px <= w:
			var u := px / w
			var fade_spine := clampf((1.0 - u) * 7.0, 0.0, 1.0) if is_left else clampf(u * 7.0, 0.0, 1.0)
			var corner_dip := minf(1.0, minf(px / 18.0, (w - px) / 18.0))
			var dy := _edge_noise(px, 1.3, seed_val) * rough_amp * fade_spine * corner_dip
			pts.append(Vector2(pos.x + px, pos.y + dy))
			px += step
		# Cạnh phải
		var py := step
		while py <= h:
			var sc := 0.08 if is_left else minf(1.0, minf(py / 16.0, (h - py) / 16.0))
			var dx := _edge_noise(py, 4.7, seed_val) * rough_amp * sc
			pts.append(Vector2(pos.x + w + dx, pos.y + py))
			py += step
		# Cạnh dưới
		px = w - step
		while px >= 0.0:
			var u := px / w
			var fade_spine := clampf((1.0 - u) * 7.0, 0.0, 1.0) if is_left else clampf(u * 7.0, 0.0, 1.0)
			var corner_dip := minf(1.0, minf(px / 18.0, (w - px) / 18.0))
			var dy := _edge_noise(px, 9.2, seed_val) * rough_amp * fade_spine * corner_dip
			pts.append(Vector2(pos.x + px, pos.y + h + dy))
			px -= step
		# Cạnh trái
		py = h - step
		while py > 0.0:
			var sc := minf(1.0, minf(py / 16.0, (h - py) / 16.0)) if is_left else 0.08
			var dx := _edge_noise(py, 13.8, seed_val) * rough_amp * sc
			pts.append(Vector2(pos.x + dx, pos.y + py))
			py -= step
		return pts

	func _draw() -> void:
		var seed_base := 11.0 if _is_left else 29.0
		# Bóng đổ mềm nhẹ phía dưới cuốn sách
		var shadow_poly := _make_deckled_poly(_pos + Vector2(0, 24), _page_size, _is_left, 3.4, seed_base)
		draw_colored_polygon(shadow_poly, Color(0.03, 0.05, 0.035, 0.24))

		# Xấp giấy dưới cùng (stack 2)
		var stack2 := _make_deckled_poly(_pos + Vector2(0, 18), _page_size, _is_left, 3.6, seed_base + 1.0)
		draw_colored_polygon(stack2, COLOR_PAGE_STACK_2)
		var border2 := stack2.duplicate()
		border2.append(stack2[0])
		draw_polyline(border2, Color(0.306, 0.243, 0.173, 0.35), 1.2, true)

		# Xấp giấy tầng giữa (stack 1)
		var stack1 := _make_deckled_poly(_pos + Vector2(0, 9), _page_size, _is_left, 4.1, seed_base + 2.0)
		draw_colored_polygon(stack1, COLOR_PAGE_STACK_1)
		var border1 := stack1.duplicate()
		border1.append(stack1[0])
		draw_polyline(border1, Color(0.361, 0.290, 0.208, 0.30), 1.2, true)


## Chất liệu giấy cổ thư sần thô (Mẫu C) phủ trên mặt shader:
## - Hoàn toàn KHÔNG vẽ vòng tròn, vòng cung hay chấm tròn giả.
## - Vẽ các thớ sợi giấy cellulose mảnh uốn cong tự nhiên và nếp gân giấy ngang cực mờ.
class BookRoughPaperCanvas extends Control:
	var _side := 0 # -1: chỉ trang trái, 1: chỉ trang phải, 0: cả hai

	func _init(side := 0) -> void:
		_side = side
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw_page_fibers(origin: Vector2, sz: Vector2, seed_val: int) -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_val

		# Thớ sợi cellulose mảnh đan xen tự nhiên (không chấm tròn)
		for i in 540:
			var fx := origin.x + rng.randf_range(8.0, sz.x - 8.0)
			var fy := origin.y + rng.randf_range(8.0, sz.y - 8.0)
			var length := rng.randf_range(4.5, 14.5)
			var ang := rng.randf_range(0.0, TAU)
			var bend := rng.randf_range(-2.6, 2.6)
			var p0 := Vector2(fx, fy)
			var p2 := p0 + Vector2(cos(ang), sin(ang)) * length
			var p1 := (p0 + p2) * 0.5 + Vector2(-sin(ang), cos(ang)) * bend
			var is_light := rng.randf() < 0.36
			var alpha := 0.145 * rng.randf_range(0.45, 1.15)
			var col := Color(1.0, 0.976, 0.925, alpha * 1.2) if is_light else Color(0.455, 0.357, 0.239, alpha)
			var width := rng.randf_range(0.7, 1.35)
			draw_polyline(PackedVector2Array([p0, p1, p2]), col, width, true)

		# Nếp gân giấy cổ thư mảnh chạy ngang rất dịu
		for k in 14:
			var y0 := origin.y + rng.randf_range(34.0, sz.y - 34.0)
			var col := Color(0.478, 0.384, 0.267, 0.085 * rng.randf_range(0.4, 0.9))
			var pts := PackedVector2Array()
			var segs := 6
			var y_cur := y0
			for s in range(segs + 1):
				var u := float(s) / float(segs)
				var px := lerpf(origin.x + 14.0, origin.x + sz.x - 14.0, u)
				if s > 0:
					y_cur += rng.randf_range(-2.8, 2.8)
				pts.append(Vector2(px, y_cur))
			draw_polyline(pts, col, 0.95, true)

	func _draw() -> void:
		if _side <= 0:
			_draw_page_fibers(Vector2(18, 14), Vector2(688, 752), 1440101)
		if _side >= 0:
			_draw_page_fibers(Vector2(734, 14), Vector2(688, 752), 1440202)


## Vẽ các đường kẻ mảnh mô phỏng độ dày của các lớp trang giấy xếp chồng ở cạnh trái, cạnh phải và mép dưới của sổ.
class BookPageEdgesCanvas extends Control:
	var _side := 0 # -1: trang trái, 1: trang phải, 0: cả hai

	func _init(side := 0) -> void:
		_side = side
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var line_dark := Color(0.408, 0.329, 0.239, 0.48)
		var line_light := Color(0.965, 0.925, 0.839, 0.42)
		if _side <= 0:
			# Cạnh đứng bên trái của xấp trang trái (x = 11..16, y = 26..760)
			for i in 3:
				var lx := 11.0 + i * 2.5
				var top_y := 26.0 + i * 3.0
				var bot_y := 764.0 + (2 - i) * 4.0
				draw_line(Vector2(lx, top_y), Vector2(lx, bot_y), line_dark, 1.15)
				draw_line(Vector2(lx + 1.0, top_y), Vector2(lx + 1.0, bot_y), line_light, 1.0)
			for k in 3:
				var by := 771.0 + k * 4.5
				var pts := PackedVector2Array()
				var x := 26.0
				while x <= 698.0:
					var dy := BookPageStackCanvas._edge_noise(x, float(k) * 3.1, 77.0) * 1.9
					pts.append(Vector2(x, by + dy))
					x += 24.0
				draw_polyline(pts, line_dark, 1.15, true)
		if _side >= 0:
			# Cạnh đứng bên phải của xấp trang phải (x = 1423..1428, y = 26..760)
			for i in 3:
				var rx := 1423.0 + i * 2.5
				var top_y := 26.0 + (2 - i) * 3.0
				var bot_y := 764.0 + i * 4.0
				draw_line(Vector2(rx, top_y), Vector2(rx, bot_y), line_dark, 1.15)
				draw_line(Vector2(rx - 1.0, top_y), Vector2(rx - 1.0, bot_y), line_light, 1.0)
			for k in 3:
				var by := 771.0 + k * 4.5
				var pts := PackedVector2Array()
				var x := 742.0
				while x <= 1414.0:
					var dy := BookPageStackCanvas._edge_noise(x, float(k) * 3.1 + 9.0, 88.0) * 1.9
					pts.append(Vector2(x, by + dy))
					x += 24.0
				draw_polyline(pts, line_dark, 1.15, true)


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
			var paper_col := COLOR_PAGE.lightened(sin_a * 0.07).darkened((1.0 - sin_a) * 0.05)
			paper_col.a = clampf(sin_a * 1.6, 0.0, 0.96)
			draw_colored_polygon(poly, paper_col)

			# Viền mép tờ giấy đang lật để thấy rõ từng trang tách biệt
			var edge_col := Color(0.55, 0.45, 0.34, sin_a * 0.55)
			for s in range(steps):
				draw_line(poly[s], poly[s + 1], edge_col, 1.6, true)
			var tip_top := poly[steps]
			var tip_bot := poly[steps + 1]
			draw_line(tip_top, tip_bot, edge_col, 2.0, true)


## Bản điện thoại: tên phím trong chữ → tên nút cảm ứng (DialogueManager.TOUCH_WORDS)
static func touch_words(text: String) -> String:
	var t := Engine.get_main_loop() as SceneTree
	var dm := t.root.get_node_or_null("DialogueManager") if t != null and not Engine.is_editor_hint() else null
	return str(dm.call("touch_text", text)) if dm != null else text
