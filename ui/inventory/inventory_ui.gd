class_name InventoryUI
extends Control

## Giao diện Túi nguyên liệu (Inventory UI) thiết kế theo phong cách Cuốn Sách Giấy Kem Ấm & Bìa Rừng:
## - Khung sách (nền mờ, bìa 1440 × 800, hai cánh trang, xếp giấy, gáy, nút đóng) nằm trong
##   inventory_ui.tscn theo ADR 0004; script chỉ điều chỉnh: mở/đóng, pause, đồng bộ nguyên liệu, chọn ô.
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

const COLOR_SLOT_FLAT := Color("#D5C7AC")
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

# Khung sách do scene sở hữu (ADR 0004); script chỉ đọc tham chiếu để dựng hoạt ảnh.
@onready var _dim_layer: ColorRect = $DimLayer
@onready var _book_frame: Control = %BookFrame
@onready var _left_wing: Control = %LeftWing
@onready var _right_wing: Control = %RightWing
@onready var _left_content: Control = $BookFrame/LeftWing/LeftContent
@onready var _right_content: Control = $BookFrame/RightWing/RightContent
@onready var _flip_overlay: BookFlipOverlay = %BookFlipOverlay

# Phần nội dung còn dựng lúc chạy (lưới ô, preview, mô tả) – sẽ chuyển vào scene ở các vé sau.
var _grid: GridContainer
var _preview_box: Panel
var _preview_artwork: PreviewArtworkCanvas
var _desc_area: Control
var _item_title: Label
var _drop_badge: PanelContainer
var _drop_label: Label
var _effect_label: Label


func _ready() -> void:
	_build_remaining_content()
	var close_btn := get_node_or_null("%CloseButton") as Button
	if close_btn != null and not close_btn.pressed.is_connected(close):
		close_btn.pressed.connect(close)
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


## Dựng phần nội dung chưa chuyển vào scene (lưới ô, preview, mô tả, footer) theo các vé sau.
func _build_remaining_content() -> void:
	if _grid != null:
		return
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

	# --- NỘI DUNG TRANG PHẢI: Ô ảnh Preview phẳng (300 × 300 px) + Vùng mô tả không khung bo ---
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


## Chấm tròn màu hổ phách trong nhãn Vị trí rơi.
class BadgeDotCanvas extends Control:
	func _draw() -> void:
		draw_circle(size * 0.5, minf(size.x, size.y) * 0.42, COLOR_BADGE_DOT)
