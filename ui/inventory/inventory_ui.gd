@tool
class_name InventoryUI
extends Control

## Giao diện Túi đồ & Cây kỹ năng dạng sách cổ (grimoire) tác giả hoàn toàn trong `inventory_ui.tscn`.
## - Trang trái: Tiêu đề "TÚI ĐỒ" + Lưới 4 × 4 (%MaterialGrid, 600 × 600 px, 16 ô `InventorySlot`).
## - Trang phải: Nút đóng X + Ô ảnh Preview phẳng (%PreviewBox, 300 × 300 px, 1 node `PreviewArtwork`) +
##   Vùng mô tả (%DescriptionArea) không khung bo gồm tên, nhãn vị trí rơi và mô tả tác dụng.
## - Tab thứ hai: `%SkillTreePage` (cây kỹ năng + ô ảnh tĩnh phóng lớn `InfoIcon`).
## THỤ ĐỘNG (ADR 0004 / 0006 / 0009): không autoload, không input, không pause, không `get_viewport`,
## không `connect(`, không `add_child`, không `load`/`preload`, không `func _draw`, không signal nghiệp vụ.

const TAB_ITEMS := "items"
const TAB_SKILLS := "skills"
const BOOK_SIZE := Vector2(1440.0, 800.0)
const VISUAL_SPREAD_SIZE := Vector2(1740.0, 950.0)
const OPEN_DURATION := 0.46
const CLOSE_DURATION := 0.36
const SKILL_PAGE_MODULATE := Color(0.84, 0.82, 0.80, 1.0)
const VIEWPORT_WIDTH_SETTING := "display/window/size/viewport_width"
const VIEWPORT_HEIGHT_SETTING := "display/window/size/viewport_height"

@export var material_icons: Dictionary = {}

@export_group("Bookmark Tabs")
@export var tab_active_style: StyleBoxFlat
@export var tab_inactive_style: StyleBoxFlat
@export_group("")

var tab: String = TAB_ITEMS
var _materials: Array[Dictionary] = []
var _slots: Array[InventorySlot] = []
var _selected_index: int = 0
var _is_open: bool = false
var _open_progress: float = 1.0
var _anim_opening: bool = true
var _anim_tween: Tween
var _viewport_size: Vector2 = Vector2(1152.0, 648.0)
var _base_book_scale: Vector2 = Vector2.ONE
var _base_book_pos: Vector2 = Vector2.ZERO
var _page_rects: Array[TextureRect] = []

@onready var _dim_layer: ColorRect = $DimLayer
@onready var _book_frame: Control = %BookFrame
@onready var _left_wing: Control = %LeftWing
@onready var _right_wing: Control = %RightWing
@onready var _page_left: TextureRect = %BookRoughPaper
@onready var _page_right: TextureRect = %BookRoughPaperRight
@onready var _left_content: Control = %LeftWing/LeftContent
@onready var _right_content: Control = %RightWing/RightContent
@onready var _grid: GridContainer = %MaterialGrid
@onready var _preview_artwork: TextureRect = %PreviewBox/PreviewArtwork
@onready var _item_title: Label = %ItemTitle
@onready var _drop_badge: PanelContainer = %DropLocationBadge
@onready var _drop_label: Label = %DropLocationLabel
@onready var _effect_label: Label = %EffectLabel
@onready var _footer_hint: Label = %FooterHintLabel
@onready var _close_btn: Button = %CloseButton
@onready var _skill_page: SkillTreePage = %SkillTreePage
@onready var _flip_overlay: Control = %BookFlipOverlay
@onready var _fold_left: ColorRect = %BookFlipOverlay/LeftFoldShade
@onready var _fold_right: ColorRect = %BookFlipOverlay/RightFoldShade
@onready var _leaf_0: Panel = %BookFlipOverlay/FlipLeaf0
@onready var _leaf_1: Panel = %BookFlipOverlay/FlipLeaf1
@onready var _tab_items_btn: Button = %BookFrame/Tab_items
@onready var _tab_skills_btn: Button = %BookFrame/Tab_skills


func _ready() -> void:
	_collect_slots()
	_page_rects = [_page_left, _page_right]
	if Engine.is_editor_hint():
		apply_viewport_size(Vector2(
			float(ProjectSettings.get_setting(VIEWPORT_WIDTH_SETTING)),
			float(ProjectSettings.get_setting(VIEWPORT_HEIGHT_SETTING)),
		))
	else:
		apply_viewport_size(_viewport_size)
	_is_open = visible
	_apply_open_progress(1.0 if visible else 0.0)
	_update_tab_visuals()


func _collect_slots() -> void:
	_slots.clear()
	if _grid == null:
		return
	for child in _grid.get_children():
		if child is InventorySlot:
			_slots.append(child as InventorySlot)


## Nhận kích thước viewport từ host (ADR 0009); không tự đọc viewport.
func apply_viewport_size(vp: Vector2) -> void:
	if vp.x <= 0.0 or vp.y <= 0.0:
		return
	_viewport_size = vp
	if _book_frame == null:
		return
	_book_frame.size = BOOK_SIZE
	_book_frame.pivot_offset = BOOK_SIZE * 0.5
	var max_w := vp.x * 0.95
	var max_h := vp.y * 0.93
	var scale_factor := minf(1.0, minf(max_w / VISUAL_SPREAD_SIZE.x, max_h / VISUAL_SPREAD_SIZE.y))
	_base_book_scale = Vector2.ONE * scale_factor
	# Dịch nhẹ sang phải bù phần nhãn sổ nhô ra mép trái cuốn sách.
	_base_book_pos = (vp - BOOK_SIZE) * 0.5 + Vector2(14.0 * scale_factor, 0.0)
	_apply_open_progress(_open_progress)


func get_slots() -> Array[InventorySlot]:
	if _slots.is_empty() and is_node_ready():
		_collect_slots()
	return _slots


func get_tab_button(tab_id: String) -> Button:
	return _tab_skills_btn if tab_id == TAB_SKILLS else _tab_items_btn


func get_close_button() -> Button:
	return _close_btn


func get_skill_page() -> SkillTreePage:
	return _skill_page


func is_book_open() -> bool:
	return _is_open


func get_open_progress() -> float:
	return _open_progress


func set_footer_hint(text: String) -> void:
	if _footer_hint != null:
		_footer_hint.text = text


## Nạp danh sách nguyên liệu / vật phẩm cốt truyện vào 16 ô.
func set_materials(items: Array[Dictionary]) -> void:
	_materials.clear()
	for item in items:
		_materials.append(item.duplicate())
	if _slots.is_empty() and is_node_ready():
		_collect_slots()
	for i in _slots.size():
		if i < _materials.size():
			_slots[i].set_item(_materials[i])
		else:
			_slots[i].set_item({})
	if not _materials.is_empty():
		select_slot(clampi(_selected_index, 0, _materials.size() - 1))
	else:
		_clear_preview()


## Chọn một ô trong lưới 4×4; bấm ô trống giữ nguyên vật phẩm đang xem.
func select_slot(index: int) -> void:
	if index < 0 or index >= _slots.size():
		return
	if not _slots[index].has_item():
		return
	_selected_index = index
	for i in _slots.size():
		_slots[i].set_selected(i == index)
	var data: Dictionary = _slots[index].item_data
	var item_id := String(data.get("id", ""))
	var icon_type := String(data.get("icon_type", item_id))
	var tex: Texture2D = material_icons.get(item_id) as Texture2D
	if tex == null:
		tex = material_icons.get(icon_type) as Texture2D
	if tex == null and data.get("icon") is Texture2D:
		tex = data.get("icon") as Texture2D
	if _preview_artwork != null:
		_preview_artwork.texture = tex
		_preview_artwork.visible = tex != null
	if _item_title != null:
		_item_title.text = String(data.get("name", ""))
	var drop_text := String(data.get("drop_location", ""))
	if _drop_label != null:
		_drop_label.text = drop_text
	if _drop_badge != null:
		_drop_badge.visible = drop_text != ""
	if _effect_label != null:
		_effect_label.text = String(data.get("effect", ""))


func _clear_preview() -> void:
	for s in _slots:
		s.set_selected(false)
	if _preview_artwork != null:
		_preview_artwork.texture = null
		_preview_artwork.visible = false
	if _item_title != null:
		_item_title.text = ""
	if _drop_label != null:
		_drop_label.text = ""
	if _drop_badge != null:
		_drop_badge.visible = false
	if _effect_label != null:
		_effect_label.text = ""


func set_tab(t: String) -> void:
	tab = TAB_SKILLS if t == TAB_SKILLS else TAB_ITEMS
	var skills := tab == TAB_SKILLS
	if _skill_page != null:
		_skill_page.visible = skills
	if _left_content != null:
		_left_content.visible = not skills
	if _right_content != null:
		_right_content.visible = not skills
	var page_mod := SKILL_PAGE_MODULATE if skills else Color.WHITE
	for pr in _page_rects:
		if pr != null:
			pr.modulate = page_mod
	_update_tab_visuals()


func _update_tab_visuals() -> void:
	var pairs := [[TAB_ITEMS, _tab_items_btn], [TAB_SKILLS, _tab_skills_btn]]
	for pair in pairs:
		var btn := pair[1] as Button
		if btn == null:
			continue
		var active := String(pair[0]) == tab
		var style: StyleBoxFlat = tab_active_style if active else tab_inactive_style
		if style != null:
			for sn: StringName in [&"normal", &"hover", &"pressed", &"disabled"]:
				btn.add_theme_stylebox_override(sn, style)
		btn.offset_left = -168.0 if active else -156.0
		btn.offset_right = -92.0
		var lbl := btn.get_node_or_null("Label") as Label
		if lbl != null:
			lbl.add_theme_color_override(&"font_color", Color(0.168627, 0.101961, 0.047059, 1.0) if active else Color(0.843137, 0.745098, 0.576471, 1.0))


func show_book(animate: bool = false) -> void:
	_is_open = true
	_anim_opening = true
	if animate:
		if not visible or _open_progress >= 0.99:
			_open_progress = 0.0
		apply_viewport_size(_viewport_size)
		show()
		_start_open_tween()
	else:
		_kill_anim_tween()
		_open_progress = 1.0
		apply_viewport_size(_viewport_size)
		show()
	if _selected_index >= 0 and _selected_index < _slots.size() and tab == TAB_ITEMS:
		_slots[_selected_index].grab_focus()


func hide_book(animate: bool = false, on_finished: Callable = Callable()) -> void:
	if not visible and not _is_open:
		if on_finished.is_valid():
			on_finished.call()
		return
	_is_open = false
	_anim_opening = false
	if animate:
		_start_close_tween(on_finished)
	else:
		_kill_anim_tween()
		_apply_open_progress(0.0)
		hide()
		if on_finished.is_valid():
			on_finished.call()


func _kill_anim_tween() -> void:
	if _anim_tween != null and _anim_tween.is_valid():
		_anim_tween.kill()
	_anim_tween = null


func _start_open_tween() -> void:
	_kill_anim_tween()
	_anim_tween = create_tween()
	_anim_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_anim_tween.tween_method(_apply_open_progress, _open_progress, 1.0, OPEN_DURATION).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _start_close_tween(on_finished: Callable) -> void:
	_kill_anim_tween()
	_anim_tween = create_tween()
	_anim_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_anim_tween.tween_method(_apply_open_progress, _open_progress, 0.0, CLOSE_DURATION).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_anim_tween.tween_callback(func() -> void:
		if not _is_open:
			hide()
			if on_finished.is_valid():
				on_finished.call()
	)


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

	var left_raw := clampf((_open_progress - 0.02) / 0.84, 0.0, 1.0) if _anim_opening else clampf(_open_progress / 0.90, 0.0, 1.0)
	var right_raw := clampf((_open_progress - 0.10) / 0.86, 0.0, 1.0) if _anim_opening else clampf((_open_progress - 0.04) / 0.90, 0.0, 1.0)
	var left_spread := 1.0 - pow(1.0 - left_raw, 2.5)
	var right_spread := 1.0 - pow(1.0 - right_raw, 2.5)

	if _left_wing != null:
		_left_wing.scale = Vector2(lerpf(0.04, 1.0, left_spread), lerpf(0.94, 1.0, left_spread))
	if _right_wing != null:
		_right_wing.scale = Vector2(lerpf(0.04, 1.0, right_spread), lerpf(0.94, 1.0, right_spread))

	var left_a := clampf((left_spread - 0.30) / 0.62, 0.0, 1.0)
	var right_a := clampf((right_spread - 0.34) / 0.60, 0.0, 1.0)
	if _left_content != null:
		_left_content.modulate.a = left_a
	if _right_content != null:
		_right_content.modulate.a = right_a
	if _tab_items_btn != null:
		_tab_items_btn.modulate.a = left_a
	if _tab_skills_btn != null:
		_tab_skills_btn.modulate.a = left_a
	if _skill_page != null:
		_skill_page.modulate.a = clampf((minf(left_spread, right_spread) - 0.34) / 0.6, 0.0, 1.0)
	_apply_flip_overlay(left_spread, right_spread)


func _apply_flip_overlay(left_spread: float, right_spread: float) -> void:
	if _flip_overlay == null:
		return
	var active := _open_progress > 0.005 and _open_progress < 0.995
	_flip_overlay.visible = active
	if not active:
		return
	var shade_a := (1.0 - _open_progress) * 0.34
	if _fold_left != null:
		var lw := 688.0 * left_spread
		_fold_left.position = Vector2(720.0 - lw, 14.0)
		_fold_left.size = Vector2(lw, 752.0)
		_fold_left.color = Color(0.22, 0.16, 0.10, shade_a * 0.65)
	if _fold_right != null:
		var rw := 688.0 * right_spread
		_fold_right.position = Vector2(720.0, 14.0)
		_fold_right.size = Vector2(rw, 752.0)
		_fold_right.color = Color(0.20, 0.15, 0.10, shade_a * 0.55)
	var leaves := [[_leaf_0, 0.08, 0.82], [_leaf_1, 0.24, 0.96]]
	for entry in leaves:
		var leaf := entry[0] as Panel
		if leaf == null:
			continue
		var w0 := float(entry[1])
		var w1 := float(entry[2])
		var local_t := clampf((_open_progress - w0) / (w1 - w0), 0.0, 1.0)
		if local_t <= 0.01 or local_t >= 0.99:
			leaf.visible = false
			continue
		leaf.visible = true
		var angle := local_t * PI
		var cos_a := cos(angle)
		var sin_a := sin(angle)
		var max_reach := (688.0 * right_spread if cos_a >= 0.0 else 688.0 * left_spread) * 0.92
		var leaf_w := maxf(4.0, absf(cos_a) * max_reach)
		leaf.position = Vector2(720.0 if cos_a >= 0.0 else 720.0 - leaf_w, 14.0 - sin_a * 14.0)
		leaf.size = Vector2(leaf_w, 752.0)
		leaf.modulate.a = clampf(sin_a * 1.4, 0.0, 0.9)
