@tool
class_name HudFeedback
extends Control

## Lớp phản hồi HUD thụ động (dựng sẵn toàn bộ cây node trong hud_feedback.tscn):
## - Nút Sổ lưu trữ (Bag, icon-hud-book.svg) và Cây kỹ năng (SkillTree, icon-hud-skill-tree.svg)
##   ở góc phải-dưới; HudHost nối signal `pressed`, giữ phím K và điều khiển hiển thị.
## - Hàng thẻ nhặt nguyên liệu tối đa 4 hàng dựng sẵn (Row0..Row3), dùng mat_*.webp.
## - Biểu tượng bay vào túi (Fly0..Fly5) và nhãn hồi máu "+N" (Heal0..Heal3) lấy từ pool dựng sẵn.
## - Thẻ tiến độ (Tracker), tiêu đề lớn (Title) và cảnh báo boss (Warn) theo bảng màu espresso-slate
##   viền vàng cổ, dùng font be_vietnam_pro_medium.ttf và philosopher_bold.ttf.
## Không autoload, không input, không camera, không đọc viewport, không sinh node động, không nạp tài nguyên bằng script.

const VIEWPORT_WIDTH_SETTING := "display/window/size/viewport_width"
const VIEWPORT_HEIGHT_SETTING := "display/window/size/viewport_height"

const FEED_HOLD := 2.6
const FEED_FADE := 0.5
const FEED_MAX := 4
const TRACK_HOLD := 4.0
const TITLE_FADE_IN := 0.25
const TITLE_FADE_OUT := 0.55

## Bảng ánh xạ loại nguyên liệu sang icon WebP do scene gán.
@export var material_icons: Dictionary = {}
@export var fallback_material_icon: Texture2D = null

@onready var bag: Button = %Bag
@onready var skill_btn: Button = %SkillTree
@onready var _bag_key_lbl: Label = %Bag/KeyBadge/KeyLabel
@onready var _skill_key_lbl: Label = %SkillTree/KeyBadge/KeyLabel
@onready var _feed_box: VBoxContainer = %PickupFeed
@onready var _fly_root: Control = %FlyIcons
@onready var _heal_root: Control = %HealLabels
@onready var _tracker: Label = %Tracker
@onready var _title_root: VBoxContainer = %Title
@onready var _title_label: Label = %Title/MainTitle
@onready var _sub_label: Label = %Title/SubTitle
@onready var _warn: Label = %Warn

var _feed: Dictionary = {}
var _feed_rows: Array[Control] = []
var _fly_pool: Array[TextureRect] = []
var _heal_pool: Array[Label] = []
var _heal_tweens: Dictionary = {}
var _heal_cursor: int = 0
var _bag_tween: Tween = null
var _skill_tween: Tween = null
var _warn_tween: Tween = null
var _tracker_left := 0.0
var _title_queue: Array[Dictionary] = []
var _title_left := 0.0
var _title_total := 0.0
var _warn_left := 0.0
var _viewport_size := Vector2(1152.0, 648.0)
var _h := 648.0
var _endless_boss_flag := false

var touch_layout := false
var touch_bag_target := Vector2.INF


func _ready() -> void:
	_collect_pools()
	if Engine.is_editor_hint():
		apply_viewport_size(Vector2(
			float(ProjectSettings.get_setting(VIEWPORT_WIDTH_SETTING)),
			float(ProjectSettings.get_setting(VIEWPORT_HEIGHT_SETTING)),
		))
	else:
		apply_viewport_size(_viewport_size)


func _collect_pools() -> void:
	_feed_rows.clear()
	if _feed_box != null:
		for ch in _feed_box.get_children():
			if ch is Control:
				_feed_rows.append(ch as Control)
	_fly_pool.clear()
	if _fly_root != null:
		for ch in _fly_root.get_children():
			if ch is TextureRect:
				_fly_pool.append(ch as TextureRect)
	_heal_pool.clear()
	if _heal_root != null:
		for ch in _heal_root.get_children():
			if ch is Label:
				_heal_pool.append(ch as Label)


## Nhận kích thước viewport do GameHud/HudHost đẩy xuống (tuân thủ ADR 0009).
func apply_viewport_size(vp: Vector2) -> void:
	if vp.x <= 0.0 or vp.y <= 0.0:
		return
	_viewport_size = vp
	_h = vp.y
	if is_equal_approx(anchor_left, anchor_right) and is_equal_approx(anchor_top, anchor_bottom):
		size = vp
	if not is_node_ready():
		return
	var h := _h
	var bs := roundf(h * 0.1)
	var m := roundf(h * 0.0386)
	if bag != null:
		bag.custom_minimum_size = Vector2(bs, bs)
		bag.size = Vector2(bs, bs)
		bag.position = Vector2(vp.x - m - bs, vp.y - m - bs)
	if _bag_key_lbl != null:
		_bag_key_lbl.add_theme_font_size_override("font_size", maxi(9, roundi(h * 0.02)))
	var ss := roundf(bs * 0.82)
	if skill_btn != null:
		skill_btn.custom_minimum_size = Vector2(ss, ss)
		skill_btn.size = Vector2(ss, ss)
		skill_btn.position = Vector2(bag.position.x - ss - h * 0.016, vp.y - m - ss)
	if _skill_key_lbl != null:
		_skill_key_lbl.add_theme_font_size_override("font_size", maxi(9, roundi(h * 0.02)))
	if _feed_box != null:
		_feed_box.add_theme_constant_override("separation", roundi(h * 0.008))
		_feed_box.size = Vector2(h * 0.6, h * 0.4)
		if touch_layout:
			_feed_box.alignment = BoxContainer.ALIGNMENT_BEGIN
			_feed_box.position = Vector2(vp.x - h * 0.25 - _feed_box.size.x, h * 0.12)
		else:
			_feed_box.alignment = BoxContainer.ALIGNMENT_END
			_feed_box.position = Vector2(vp.x - m - _feed_box.size.x, bag.position.y - h * 0.012 - _feed_box.size.y)
	for row in _feed_rows:
		_style_feed_row(row)
	if _tracker != null:
		_tracker.add_theme_font_size_override("font_size", maxi(10, roundi(h * 0.02)))
		_tracker.reset_size()
		_tracker.position = Vector2((vp.x - _tracker.size.x) * 0.5, h * 0.07)
	if _title_label != null:
		_title_label.add_theme_font_size_override("font_size", maxi(14, roundi(h * 0.058)))
	if _sub_label != null:
		_sub_label.add_theme_font_size_override("font_size", maxi(10, roundi(h * 0.026)))
	if _title_root != null:
		_title_root.size = Vector2(vp.x, h * 0.2)
		_title_root.position = Vector2(0.0, h * 0.27)
	if _warn != null:
		_warn.add_theme_font_size_override("font_size", maxi(12, roundi(h * 0.04)))
		_warn.reset_size()
		_warn.position = Vector2((vp.x - _warn.size.x) * 0.5, h * 0.25)


## Cập nhật cờ ẩn/hiện túi đồ do HudHost điều khiển.
func set_bag_visible(on: bool) -> void:
	if bag != null:
		bag.visible = on


## Cập nhật cờ ẩn/hiện nút cây kỹ năng do HudHost điều khiển.
func set_skill_visible(on: bool, bounce_on_show: bool = false) -> void:
	if skill_btn == null:
		return
	var newly_shown := on and not skill_btn.visible
	skill_btn.visible = on
	if newly_shown and bounce_on_show:
		bounce_skill()


## Ghi nhận cờ trận boss Vô Tận do HudHost đẩy xuống (giữ tương thích gọi hàm từ TouchHost).
func set_endless_boss(on: bool) -> void:
	_endless_boss_flag = on


func _endless_boss() -> bool:
	return _endless_boss_flag


func set_touch_layout(on: bool) -> void:
	touch_layout = on
	if is_node_ready():
		apply_viewport_size(_viewport_size)


func bounce_bag() -> void:
	if bag == null:
		return
	if is_instance_valid(_bag_tween):
		_bag_tween.kill()
	bag.pivot_offset = bag.size * 0.5
	_bag_tween = create_tween()
	_bag_tween.tween_property(bag, "rotation", -0.08, 0.07)
	_bag_tween.parallel().tween_property(bag, "scale", Vector2.ONE * 1.15, 0.07)
	_bag_tween.tween_property(bag, "rotation", 0.0, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_bag_tween.parallel().tween_property(bag, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func bounce_skill() -> void:
	if skill_btn == null:
		return
	if is_instance_valid(_skill_tween):
		_skill_tween.kill()
	skill_btn.pivot_offset = skill_btn.size * 0.5
	skill_btn.scale = Vector2.ONE * 0.4
	_skill_tween = create_tween()
	_skill_tween.tween_property(skill_btn, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Hiển thị hoặc cộng dồn dòng nhặt nguyên liệu bằng pool Row0..Row3 dựng sẵn trong scene.
func pickup(kind: String, display_name: String, amount: int, total: int, screen_pos := Vector2.INF) -> void:
	if amount <= 0:
		return
	var e: Dictionary = _feed.get(kind, {})
	if e.is_empty():
		var row := _acquire_feed_row()
		if row == null:
			_drop_oldest()
			row = _acquire_feed_row()
		if row == null:
			return
		var icon_rect := row.get_node("Pill/Content/Icon") as TextureRect
		var lbl := row.get_node("Pill/Content/Text") as Label
		icon_rect.texture = _icon_for_kind(kind)
		e = {"row": row, "icon": icon_rect, "label": lbl, "amount": 0, "left": FEED_HOLD}
		_feed[kind] = e
	e["amount"] = int(e["amount"]) + amount
	e["left"] = FEED_HOLD
	var label := e["label"] as Label
	label.text = "+%d %s · %d" % [int(e["amount"]), display_name, total]
	var row_ctrl := e["row"] as Control
	row_ctrl.visible = true
	row_ctrl.modulate.a = 1.0
	_fly_to_bag(kind, screen_pos)


## Hiện số "+N" xanh bay lên từ vị trí màn hình do HudHost truyền xuống.
func heal(amount: int, anchor_pos: Vector2) -> void:
	var lbl := _acquire_heal_label()
	if lbl == null:
		return
	var prev_tw: Tween = _heal_tweens.get(lbl) as Tween
	if is_instance_valid(prev_tw):
		prev_tw.kill()
	lbl.text = "+%d" % amount
	lbl.add_theme_font_size_override("font_size", maxi(10, roundi(_h * 0.034)))
	lbl.reset_size()
	lbl.position = anchor_pos - Vector2(0.0, lbl.size.y * 0.5)
	lbl.modulate.a = 1.0
	lbl.visible = true
	var tw := lbl.create_tween().set_parallel()
	_heal_tweens[lbl] = tw
	tw.tween_property(lbl, "position:y", lbl.position.y - _h * 0.05, 1.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.45).set_delay(0.6)
	tw.chain().tween_callback(func() -> void:
		if _heal_tweens.get(lbl) == tw:
			_heal_tweens.erase(lbl)
			lbl.visible = false)


## Tiến độ nhiệm vụ: thẻ nhỏ phía trên, giữ TRACK_HOLD giây kể từ lần cập nhật cuối.
func track(text: String) -> void:
	if _tracker == null:
		return
	_tracker.text = text
	_tracker.visible = true
	_tracker.modulate.a = 1.0
	_tracker_left = TRACK_HOLD
	_tracker.reset_size()
	apply_viewport_size(_viewport_size)


## Tiêu đề lớn giữa màn hình; nhiều tiêu đề xếp hàng hiển thị lần lượt.
func title(main: String, sub := "", seconds := 3.2) -> void:
	_title_queue.append({"main": main, "sub": sub, "seconds": maxf(seconds, 1.8)})
	if _title_left <= 0.0:
		_next_title()


## Cảnh báo ngắn giữa-trên màn hình, chữ cam nổi, bật nhẹ.
func warn(text: String, seconds := 2.4) -> void:
	if _warn == null:
		return
	_warn.text = text
	_warn.reset_size()
	_warn_left = seconds
	_warn.modulate.a = 1.0
	apply_viewport_size(_viewport_size)
	_warn.pivot_offset = _warn.size * 0.5
	_warn.scale = Vector2.ONE * 1.25
	if is_instance_valid(_warn_tween):
		_warn_tween.kill()
	_warn_tween = _warn.create_tween()
	_warn_tween.tween_property(_warn, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func is_busy() -> bool:
	return _title_left > 0.0 or _warn_left > 0.0


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	for k: String in _feed.keys():
		var e: Dictionary = _feed[k]
		e["left"] = float(e["left"]) - delta
		var row := e["row"] as Control
		if float(e["left"]) <= 0.0:
			row.modulate.a = clampf(1.0 + float(e["left"]) / FEED_FADE, 0.0, 1.0)
			if float(e["left"]) <= -FEED_FADE:
				row.visible = false
				row.modulate.a = 1.0
				_feed.erase(k)
	if _tracker != null and _tracker.visible:
		_tracker_left -= delta
		_tracker.modulate.a = clampf(_tracker_left / 0.4, 0.0, 1.0)
		if _tracker_left <= 0.0:
			_tracker.visible = false
	if _title_left > 0.0:
		_title_left -= delta
		var since := _title_total - _title_left
		var inn := clampf(since / TITLE_FADE_IN, 0.0, 1.0)
		_title_root.modulate.a = minf(inn, clampf(_title_left / TITLE_FADE_OUT, 0.0, 1.0))
		_title_root.pivot_offset = _title_root.size * 0.5
		_title_root.scale = Vector2.ONE * (1.0 + 0.35 * pow(1.0 - inn, 2.0))
		if _title_left <= 0.0:
			_title_root.modulate.a = 0.0
			_next_title()
	if _warn_left > 0.0:
		_warn_left -= delta
		_warn.modulate.a = clampf(_warn_left / 0.4, 0.0, 1.0)


func _next_title() -> void:
	if _title_queue.is_empty():
		return
	var q: Dictionary = _title_queue.pop_front()
	_title_label.text = q["main"] as String
	_sub_label.text = q["sub"] as String
	_sub_label.visible = _sub_label.text != ""
	_title_total = float(q["seconds"])
	_title_left = _title_total
	_title_root.modulate.a = 0.0
	apply_viewport_size(_viewport_size)


func _acquire_feed_row() -> Control:
	var used: Array[Control] = []
	for e: Dictionary in _feed.values():
		used.append(e["row"] as Control)
	for row in _feed_rows:
		if not used.has(row):
			return row
	return null


func _drop_oldest() -> void:
	var oldest := ""
	var least := INF
	for k: String in _feed.keys():
		if float(_feed[k]["left"]) < least:
			least = float(_feed[k]["left"])
			oldest = k
	if oldest != "":
		var row := _feed[oldest]["row"] as Control
		if row != null:
			row.visible = false
			row.modulate.a = 1.0
		_feed.erase(oldest)


func _acquire_fly_icon() -> TextureRect:
	for ic in _fly_pool:
		if not ic.visible:
			return ic
	return null


func _acquire_heal_label() -> Label:
	for lbl in _heal_pool:
		if not lbl.visible:
			return lbl
	if _heal_pool.is_empty():
		return null
	var idx := _heal_cursor % _heal_pool.size()
	_heal_cursor = (idx + 1) % _heal_pool.size()
	return _heal_pool[idx]


func _style_feed_row(row: Control) -> void:
	var h := _h
	var content := row.get_node_or_null("Pill/Content") as HBoxContainer
	if content != null:
		content.add_theme_constant_override("separation", roundi(h * 0.008))
	var icon := row.get_node_or_null("Pill/Content/Icon") as TextureRect
	if icon != null:
		icon.custom_minimum_size = Vector2.ONE * roundf(h * 0.036)
	var lbl := row.get_node_or_null("Pill/Content/Text") as Label
	if lbl != null:
		lbl.add_theme_font_size_override("font_size", maxi(10, roundi(h * 0.021)))


func _icon_for_kind(kind: String) -> Texture2D:
	if material_icons.has(kind):
		return material_icons[kind] as Texture2D
	return fallback_material_icon


func _fly_to_bag(kind: String, screen_pos: Vector2) -> void:
	var target := bag.position + bag.size * 0.5
	if touch_layout and touch_bag_target != Vector2.INF:
		target = touch_bag_target
	if screen_pos == Vector2.INF:
		bounce_bag()
		return
	var ic := _acquire_fly_icon()
	if ic == null:
		bounce_bag()
		return
	ic.texture = _icon_for_kind(kind)
	var s := roundf(_h * 0.05)
	ic.size = Vector2(s, s)
	ic.scale = Vector2.ONE
	ic.position = screen_pos - ic.size * 0.5
	ic.visible = true
	var t := ic.create_tween().set_parallel()
	t.tween_property(ic, "position", target - ic.size * 0.25, 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	t.tween_property(ic, "scale", Vector2.ONE * 0.5, 0.5)
	t.chain().tween_callback(func() -> void:
		ic.visible = false
		bounce_bag())
