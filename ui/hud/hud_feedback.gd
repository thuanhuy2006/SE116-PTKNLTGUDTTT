class_name HudFeedback
extends Control

## Phản hồi nhẹ trên HUD (12/2026) – thay cho các dòng chữ thông báo giữa màn hình:
## - **Sổ lưu trữ** (túi đồ dạng sách) góc phải-dưới (icon sách bìa da + phím B, bấm chuột cũng mở). Nhặt nguyên liệu → icon bay từ chỗ nhặt vào túi,
##   cạnh túi hiện dòng nhỏ "+5 Hổ phách rừng · 12" (nhặt liền tay cùng loại thì cộng dồn), tự mờ.
## - **Hồi máu** → số "+20" xanh bay lên cạnh thanh máu, thanh máu nháy xanh.
## - **Theo dõi tiến độ** ("Hạt mầm 3 / 5"…) – thẻ nhỏ dưới bộ đếm quái phía trên, tự ẩn sau vài giây.
## - **Tiêu đề lớn** (nhận vũ khí, hạ boss, xong khu) và **cảnh báo** boss ngắn giữa màn hình.
## HudHost tạo node này lúc bind (anh em với GameHud trong CanvasLayer HUD) và quyết định dòng nào đi đâu theo
## `data/ui/notice_rules.json`. Khung thoại mở → ẩn hết (game đang tạm dừng).

const FEED_HOLD := 2.6
const FEED_FADE := 0.5
const FEED_MAX := 4
const TRACK_HOLD := 4.0
const TITLE_FADE_IN := 0.25
const TITLE_FADE_OUT := 0.55

const C_CREAM := Color(1.0, 0.98, 0.925, 0.94)
const C_BROWN := Color(0.43, 0.29, 0.165, 0.9)
const C_INK := Color(0.17, 0.15, 0.12)
const C_HEAL := Color(0.45, 1.0, 0.5)
const C_WARN := Color(1.0, 0.6, 0.25)
const C_TITLE := Color(1.0, 0.92, 0.66)

var hud: Control                       # GameHud – để tìm thanh máu (%PlayerCluster)
var bag: BookIcon
## Nút Cây kỹ năng (phím K) – chỉ hiện khi đã có Bí kíp Hộ Vệ (SmithNPC trao)
var skill_btn: SkillIcon
var _skill_panel: Control
var _feed_box: VBoxContainer
var _feed: Dictionary = {}             # kind -> {row, label, amount, left}
var _tracker: Label
var _tracker_left := 0.0
var _title_root: VBoxContainer
var _title_label: Label
var _sub_label: Label
var _title_queue: Array = []           # [[title, sub, seconds], …]
var _title_left := 0.0
var _title_total := 0.0
var _warn: Label
var _warn_left := 0.0
var _h := 648.0
## Bố cục cảm ứng (TouchHost bật): ẩn sổ + nút Cây kỹ năng góc phải-dưới (chỗ đó là cụm nút chiến đấu), dòng nhặt đồ
## lên phải-trên cạnh cột nút vũ khí, icon nhặt bay về nút túi đồ của điều khiển cảm ứng (`touch_bag_target`).
var touch_layout := false
var touch_bag_target := Vector2.INF


func _ready() -> void:
	name = "HudFeedback"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	skill_btn = SkillIcon.new()
	skill_btn.name = "SkillTree"
	skill_btn.visible = false
	skill_btn.pressed_cb = toggle_skill_panel
	add_child(skill_btn)
	bag = BookIcon.new()
	bag.name = "Bag"
	add_child(bag)
	_feed_box = VBoxContainer.new()
	_feed_box.name = "PickupFeed"
	_feed_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_feed_box.alignment = BoxContainer.ALIGNMENT_END
	add_child(_feed_box)
	_tracker = _pill_label("Tracker")
	_tracker.visible = false
	add_child(_tracker)
	_title_root = VBoxContainer.new()
	_title_root.name = "Title"
	_title_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_root.alignment = BoxContainer.ALIGNMENT_CENTER
	_title_root.modulate.a = 0.0
	add_child(_title_root)
	_title_label = _outlined_label(C_TITLE, 10)
	_sub_label = _outlined_label(Color(1, 1, 1, 0.95), 6)
	_title_root.add_child(_title_label)
	_title_root.add_child(_sub_label)
	_warn = _outlined_label(C_WARN, 10)
	_warn.name = "Warn"
	_warn.modulate.a = 0.0
	add_child(_warn)
	_layout()
	refresh_skill()


# ───────────────────────── API (HudHost gọi) ─────────────────────────

## Nhặt nguyên liệu: `kind` theo GameMaterials ("amber", "sand_gem", "swamp_scale"); `world_pos` = chỗ nhặt (INF = không bay).
func pickup(kind: String, amount: int, total: int, world_pos := Vector3.INF) -> void:
	if amount <= 0:
		return
	var e: Dictionary = _feed.get(kind, {})
	if e.is_empty() or not is_instance_valid(e["row"]):
		if _feed.size() >= FEED_MAX:
			_drop_oldest()
		e = _make_row(kind)
		_feed[kind] = e
		e["amount"] = 0
	e["amount"] = int(e["amount"]) + amount
	e["left"] = FEED_HOLD
	(e["label"] as Label).text = "+%d %s · %d" % [e["amount"], _mat_name(kind), total]
	(e["row"] as Control).modulate.a = 1.0
	_fly_to_bag(kind, world_pos)


## Hồi máu: số "+N" xanh bay lên cạnh thanh máu + thanh máu nháy.
func heal(amount: int) -> void:
	var bar := _health_bar()
	var at := Vector2(_h * 0.42, _h * 0.07)
	if bar != null:
		var r := bar.get_global_rect()
		at = Vector2(r.end.x + _h * 0.012, r.position.y + r.size.y * 0.5)
		var t := bar.create_tween()
		t.tween_property(bar, "modulate", Color(0.6, 1.6, 0.7), 0.08)
		t.tween_property(bar, "modulate", Color.WHITE, 0.45)
	var l := _outlined_label(C_HEAL, 6)
	l.text = "+%d" % amount
	l.add_theme_font_size_override("font_size", roundi(_h * 0.034))
	add_child(l)
	l.reset_size()
	l.position = at - Vector2(0, l.size.y * 0.5)
	var tw := l.create_tween().set_parallel()
	tw.tween_property(l, "position:y", l.position.y - _h * 0.05, 1.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "modulate:a", 0.0, 0.45).set_delay(0.6)
	tw.chain().tween_callback(l.queue_free)


## Tiến độ nhiệm vụ ("Hạt mầm 3 / 5"): thẻ nhỏ phía trên, giữ TRACK_HOLD giây kể từ lần cập nhật cuối.
func track(text: String) -> void:
	_tracker.text = text
	_tracker.visible = true
	_tracker.modulate.a = 1.0
	_tracker_left = TRACK_HOLD
	_tracker.reset_size()
	_layout()


## Tiêu đề lớn giữa màn hình; `sub` = dòng nhỏ bên dưới (có thể rỗng). Nhiều tiêu đề → lần lượt.
func title(main: String, sub := "", seconds := 3.2) -> void:
	_title_queue.append([main, sub, maxf(seconds, 1.8)])
	if _title_left <= 0.0:
		_next_title()


## Cảnh báo ngắn (chiêu boss, nước dâng…) giữa-trên màn hình, chữ cam nổi, rung nhẹ.
func warn(text: String, seconds := 2.4) -> void:
	_warn.text = text
	_warn.reset_size()
	_warn_left = seconds
	_warn.modulate.a = 1.0
	_layout()
	_warn.pivot_offset = _warn.size * 0.5
	_warn.scale = Vector2.ONE * 1.25
	_warn.create_tween().tween_property(_warn, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Hiện / ẩn nút Cây kỹ năng theo SaveManager (HudHost.refresh_skill_button gọi khi vừa nhận Bí kíp)
func refresh_skill() -> void:
	var sm := get_node_or_null("/root/SaveManager")
	var has: bool = sm != null and sm.call("get_value", "progress", "skill_book", false) == true
	has = has and not touch_layout
	if has and not skill_btn.visible:
		skill_btn.visible = true
		skill_btn.bounce()
	skill_btn.visible = has


func _unhandled_key_input(ev: InputEvent) -> void:
	var k := ev as InputEventKey
	if k == null or not k.pressed or k.echo:
		return
	if k.physical_keycode == KEY_K and skill_btn.visible and not get_tree().paused:
		toggle_skill_panel()
		get_viewport().set_input_as_handled()


## Bảng Cây kỹ năng – hiện tại chỉ báo "cập nhật sau" (nhóm tự thiết kế nâng cấp)
func toggle_skill_panel() -> void:
	if is_instance_valid(_skill_panel):
		_skill_panel.call("close")
		return
	# lớp riêng trên cùng (trên khung thoại / bong bóng nhắc)
	var layer := CanvasLayer.new()
	layer.name = "SkillPanelLayer"
	layer.layer = 70
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().root.add_child(layer)
	_skill_panel = SkillPanel.new()
	_skill_panel.name = "SkillPanel"
	layer.add_child(_skill_panel)
	var box := get_node_or_null("/root/DialogueBox")
	if box and box.has_method("hide_toast"):
		box.call("hide_toast")


func set_touch_layout(on: bool) -> void:
	touch_layout = on
	if is_node_ready():
		_layout()
		refresh_skill()


func is_busy() -> bool:
	return _title_left > 0.0 or _warn_left > 0.0


# ───────────────────────── nội bộ ─────────────────────────

func _process(delta: float) -> void:
	var box := get_node_or_null("/root/DialogueBox")
	var box_open := box != null and box.has_method("is_open") and bool(box.call("is_open"))
	visible = not box_open
	# so cùng chiều cao `_layout` dùng: node này nằm thẳng dưới CanvasLayer nên `size` có thể là 0 → trước 12/2026 so
	# `size.y != _h` luôn đúng, dựng lại bố cục + đặt lại cỡ chữ cả cụm mỗi khung (~0,9 ms script trên điện thoại,
	# chưa kể vẽ lại chữ)
	var h := size.y if size.y > 0.0 else get_viewport_rect().size.y
	if h != _h:
		_layout()
	for k in _feed.keys():
		var e: Dictionary = _feed[k]
		if not is_instance_valid(e["row"]):
			_feed.erase(k)
			continue
		e["left"] = float(e["left"]) - delta
		var row := e["row"] as Control
		if e["left"] <= 0.0:
			row.modulate.a = clampf(1.0 + float(e["left"]) / FEED_FADE, 0.0, 1.0)
			if e["left"] <= -FEED_FADE:
				row.queue_free()
				_feed.erase(k)
	if _tracker.visible:
		_tracker_left -= delta
		_tracker.modulate.a = clampf(_tracker_left / 0.4, 0.0, 1.0)
		if _tracker_left <= 0.0:
			_tracker.visible = false
	if _title_left > 0.0:
		_title_left -= delta
		var since := _title_total - _title_left
		_title_root.modulate.a = minf(clampf(since / TITLE_FADE_IN, 0.0, 1.0), clampf(_title_left / TITLE_FADE_OUT, 0.0, 1.0))
		if _title_left <= 0.0:
			_title_root.modulate.a = 0.0
			_next_title()
	if _warn_left > 0.0:
		_warn_left -= delta
		_warn.modulate.a = clampf(_warn_left / 0.4, 0.0, 1.0)


func _next_title() -> void:
	if _title_queue.is_empty():
		return
	var q: Array = _title_queue.pop_front()
	_title_label.text = str(q[0])
	_sub_label.text = str(q[1])
	_sub_label.visible = _sub_label.text != ""
	_title_total = float(q[2])
	_title_left = _title_total
	_title_root.modulate.a = 0.0
	_layout()


func _layout() -> void:
	var vp := size if size.y > 0.0 else get_viewport_rect().size
	_h = vp.y
	var h := _h
	var bs := roundf(h * 0.1)
	var m := roundf(h * 0.0386)
	bag.custom_minimum_size = Vector2(bs, bs)
	bag.size = Vector2(bs, bs)
	bag.position = Vector2(vp.x - m - bs, vp.y - m - bs)
	bag.key_font = roundi(h * 0.02)
	var ss := roundf(bs * 0.82)
	skill_btn.size = Vector2(ss, ss)
	skill_btn.position = Vector2(bag.position.x - ss - h * 0.016, vp.y - m - ss)
	skill_btn.key_font = roundi(h * 0.02)
	_feed_box.add_theme_constant_override("separation", roundi(h * 0.008))
	_feed_box.size = Vector2(h * 0.6, h * 0.4)
	_feed_box.position = Vector2(vp.x - m - _feed_box.size.x, bag.position.y - h * 0.012 - _feed_box.size.y)
	for e in _feed.values():
		if is_instance_valid(e["row"]):
			_style_row(e)
	_tracker.add_theme_font_size_override("font_size", roundi(h * 0.02))
	_tracker.reset_size()
	_tracker.position = Vector2((vp.x - _tracker.size.x) * 0.5, h * 0.07)
	_title_label.add_theme_font_size_override("font_size", roundi(h * 0.058))
	_sub_label.add_theme_font_size_override("font_size", roundi(h * 0.026))
	_title_root.size = Vector2(vp.x, h * 0.2)
	_title_root.position = Vector2(0, h * 0.27)
	_warn.add_theme_font_size_override("font_size", roundi(h * 0.04))
	_warn.reset_size()
	_warn.position = Vector2((vp.x - _warn.size.x) * 0.5, h * 0.25)
	bag.visible = not touch_layout
	if touch_layout:
		skill_btn.visible = false
		_feed_box.alignment = BoxContainer.ALIGNMENT_BEGIN
		_feed_box.position = Vector2(vp.x - h * 0.25 - _feed_box.size.x, h * 0.12)
	else:
		_feed_box.alignment = BoxContainer.ALIGNMENT_END


func _make_row(kind: String) -> Dictionary:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.alignment = BoxContainer.ALIGNMENT_END
	var pill := PanelContainer.new()
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hb := HBoxContainer.new()
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var icon := MatIcon.new()
	icon.kind = kind
	var l := Label.new()
	l.add_theme_color_override("font_color", C_INK)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hb.add_child(icon)
	hb.add_child(l)
	pill.add_child(hb)
	row.add_child(pill)
	_feed_box.add_child(row)
	var e := {"row": row, "pill": pill, "box": hb, "icon": icon, "label": l, "amount": 0, "left": FEED_HOLD}
	_style_row(e)
	return e


func _style_row(e: Dictionary) -> void:
	var h := _h
	var sb := StyleBoxFlat.new()
	sb.bg_color = C_CREAM
	sb.border_color = C_BROWN
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(roundi(h * 0.022))
	sb.content_margin_left = h * 0.012
	sb.content_margin_right = h * 0.022
	sb.content_margin_top = h * 0.004
	sb.content_margin_bottom = h * 0.004
	(e["pill"] as PanelContainer).add_theme_stylebox_override("panel", sb)
	(e["box"] as HBoxContainer).add_theme_constant_override("separation", roundi(h * 0.008))
	(e["icon"] as Control).custom_minimum_size = Vector2.ONE * roundf(h * 0.036)
	(e["label"] as Label).add_theme_font_size_override("font_size", roundi(h * 0.021))


func _drop_oldest() -> void:
	var oldest := ""
	var least := INF
	for k in _feed.keys():
		if float(_feed[k]["left"]) < least:
			least = float(_feed[k]["left"])
			oldest = k
	if oldest != "":
		if is_instance_valid(_feed[oldest]["row"]):
			_feed[oldest]["row"].queue_free()
		_feed.erase(oldest)


func _fly_to_bag(kind: String, world_pos: Vector3) -> void:
	var cam := get_viewport().get_camera_3d()
	var target := bag.position + bag.size * 0.5
	if touch_layout and touch_bag_target != Vector2.INF:
		target = touch_bag_target
	if world_pos == Vector3.INF or cam == null or cam.is_position_behind(world_pos):
		bag.bounce()
		return
	var from := cam.unproject_position(world_pos)
	var ic := MatIcon.new()
	ic.kind = kind
	var s := roundf(_h * 0.05)
	ic.size = Vector2(s, s)
	ic.position = from - ic.size * 0.5
	add_child(ic)
	var t := ic.create_tween().set_parallel()
	t.tween_property(ic, "position", target - ic.size * 0.25, 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	t.tween_property(ic, "scale", Vector2.ONE * 0.5, 0.5)
	t.chain().tween_callback(func() -> void:
		ic.queue_free()
		bag.bounce())


func _health_bar() -> Control:
	if hud == null or not is_instance_valid(hud):
		return null
	var c := hud.get_node_or_null("%PlayerCluster")
	if c == null:
		return null
	var b: Variant = c.get("health_bar")
	return b as Control if b is Control else null


func _pill_label(n: String) -> Label:
	var l := Label.new()
	l.name = n
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.1, 0.08, 0.06, 0.62)
	sb.border_color = Color(1.0, 0.85, 0.55, 0.55)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(12)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 3
	sb.content_margin_bottom = 4
	l.add_theme_stylebox_override("normal", sb)
	l.add_theme_color_override("font_color", Color(1.0, 0.94, 0.8))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


func _outlined_label(col: Color, outline: int) -> Label:
	var l := Label.new()
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0.12, 0.07, 0.03, 0.95))
	l.add_theme_constant_override("outline_size", outline)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


static func _mat_name(kind: String) -> String:
	return GameMaterials.display_name(kind)


static func _mat_art(kind: String) -> Dictionary:
	for m in InventoryUI.DEFAULT_MATERIALS:
		if m["id"] == kind:
			return m
	var inf: Dictionary = GameMaterials.info(kind)
	return {"icon_type": "amber", "color": inf.get("color", Color.ORANGE), "accent": inf.get("glow", Color.WHITE)}


## Icon nguyên liệu – vẽ lại đúng hình trong túi đồ (InventorySlot.draw_material_artwork).
class MatIcon extends Control:
	var kind := "amber"

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var a: Dictionary = HudFeedback._mat_art(kind)
		InventorySlot.draw_material_artwork(self, Rect2(Vector2.ZERO, size), str(a["icon_type"]), a["color"], a["accent"])


## Nút túi đồ góc phải-dưới – cùng phong cách cuốn sổ lưu trữ (InventoryUI): sách đóng bìa da xanh rêu, góc bọc đồng,
## huy hiệu lá vàng giữa bìa, mép giấy kem bên phải, dải ruy băng đánh dấu; phím "B" nhỏ ở góc. Bấm chuột → mở túi đồ.
class BookIcon extends Control:
	const COVER := Color("#28362E")
	const COVER_DARK := Color("#1A241E")
	const COVER_LIGHT := Color("#3B4E42")
	const PAGE := Color("#E5DAC3")
	const PAGE_EDGE := Color("#C4B79E")
	const GOLD := Color("#C9822B")
	const GOLD_LIGHT := Color("#F0C46A")
	const RIBBON := Color("#9E3B2E")
	var key_font := 13

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		tooltip_text = "Sổ lưu trữ (B)"

	func bounce() -> void:
		pivot_offset = size * 0.5
		var t := create_tween()
		t.tween_property(self, "rotation", -0.08, 0.07)
		t.parallel().tween_property(self, "scale", Vector2.ONE * 1.15, 0.07)
		t.tween_property(self, "rotation", 0.0, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		t.parallel().tween_property(self, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	func _gui_input(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			var scene := get_tree().current_scene
			var inv := scene.get_node_or_null("InventoryLayer/InventoryUI") if scene else null
			if inv != null and inv.has_method("toggle"):
				inv.call("toggle")
			accept_event()

	func _box(r: Rect2, col: Color, radius: float, border := Color(0, 0, 0, 0), bw := 0) -> void:
		var sb := StyleBoxFlat.new()
		sb.bg_color = col
		sb.set_corner_radius_all(roundi(radius))
		if bw > 0:
			sb.border_color = border
			sb.set_border_width_all(bw)
		draw_style_box(sb, r)

	func _draw() -> void:
		var s := size.x
		# khối sách hơi nghiêng: bìa (w 0.66s, h 0.82s), mép giấy lộ bên phải + dưới
		var cover := Rect2(Vector2(s * 0.12, s * 0.06), Vector2(s * 0.62, s * 0.8))
		var lw := maxf(1.0, s * 0.022)
		# bóng đổ
		_box(Rect2(cover.position + Vector2(s * 0.05, s * 0.06), cover.size + Vector2(s * 0.06, 0)), Color(0, 0, 0, 0.35), s * 0.07)
		# tập giấy (lệch phải / xuống)
		var pages := Rect2(cover.position + Vector2(s * 0.06, s * 0.035), cover.size)
		_box(pages, PAGE_EDGE, s * 0.05, COVER_DARK, roundi(lw))
		_box(Rect2(pages.position + Vector2(0, 0), pages.size - Vector2(s * 0.03, s * 0.025)), PAGE, s * 0.045)
		for i in 3:
			var yy := pages.end.y - s * (0.05 + 0.025 * i)
			draw_line(Vector2(pages.position.x + s * 0.1, yy), Vector2(pages.end.x - s * 0.04, yy), PAGE_EDGE, maxf(1.0, s * 0.01))
		var xx := pages.end.x - s * 0.035
		draw_line(Vector2(xx, pages.position.y + s * 0.08), Vector2(xx, pages.end.y - s * 0.06), PAGE_EDGE, maxf(1.0, s * 0.01))
		# bìa da
		_box(cover, COVER, s * 0.06, COVER_DARK, roundi(lw * 1.2))
		# gáy sách bên trái (đậm hơn) + 2 đường gân
		_box(Rect2(cover.position, Vector2(s * 0.11, cover.size.y)), COVER_DARK, s * 0.05)
		for k: float in [0.22, 0.78]:
			var y: float = cover.position.y + cover.size.y * k
			draw_line(Vector2(cover.position.x + s * 0.01, y), Vector2(cover.position.x + s * 0.1, y), GOLD, maxf(1.0, s * 0.018))
		# khung chỉ vàng trên bìa
		var inner := Rect2(cover.position + Vector2(s * 0.15, s * 0.07), cover.size - Vector2(s * 0.21, s * 0.14))
		draw_rect(inner, Color(GOLD, 0.8), false, maxf(1.0, s * 0.014))
		# góc bọc đồng
		for c: Vector2 in [Vector2(cover.end.x, cover.position.y), Vector2(cover.end.x, cover.end.y)]:
			var dy: float = s * 0.11 if c.y < cover.position.y + 1.0 else -s * 0.11
			draw_colored_polygon(PackedVector2Array([c, c + Vector2(-s * 0.11, 0), c + Vector2(0, dy)]), GOLD)
		# huy hiệu lá giữa bìa: hình thoi lá + gân
		var ctr := inner.get_center()
		var lh := inner.size.y * 0.34
		var lwid := inner.size.x * 0.3
		var leaf := PackedVector2Array([ctr + Vector2(0, -lh), ctr + Vector2(lwid, 0), ctr + Vector2(0, lh), ctr + Vector2(-lwid, 0)])
		draw_colored_polygon(leaf, GOLD)
		draw_polyline(leaf + PackedVector2Array([leaf[0]]), GOLD_LIGHT, maxf(1.0, s * 0.012), true)
		draw_line(ctr + Vector2(0, -lh * 0.75), ctr + Vector2(0, lh * 0.9), COVER_DARK, maxf(1.0, s * 0.014), true)
		draw_line(ctr, ctr + Vector2(lwid * 0.5, -lh * 0.35), COVER_DARK, maxf(1.0, s * 0.01), true)
		draw_line(ctr, ctr + Vector2(-lwid * 0.5, -lh * 0.35), COVER_DARK, maxf(1.0, s * 0.01), true)
		# ánh sáng mép trên bìa
		draw_line(cover.position + Vector2(s * 0.12, lw * 1.5), Vector2(cover.end.x - s * 0.12, cover.position.y + lw * 1.5), COVER_LIGHT, maxf(1.0, s * 0.016))
		# ruy băng đánh dấu thò ra dưới
		var rx := cover.position.x + cover.size.x * 0.62
		var rb := PackedVector2Array([Vector2(rx, cover.end.y - s * 0.02), Vector2(rx + s * 0.07, cover.end.y - s * 0.02),
			Vector2(rx + s * 0.07, cover.end.y + s * 0.11), Vector2(rx + s * 0.035, cover.end.y + s * 0.08), Vector2(rx, cover.end.y + s * 0.11)])
		draw_colored_polygon(rb, RIBBON)
		# phím B
		var kr := Rect2(Vector2(s * 0.66, s * 0.66), Vector2(s * 0.34, s * 0.32))
		_box(kr, Color(0.2, 0.15, 0.1, 0.95), s * 0.07, Color(1.0, 0.9, 0.7, 0.85), 1)
		var f := get_theme_default_font()
		var ts := f.get_string_size("B", HORIZONTAL_ALIGNMENT_LEFT, -1, key_font)
		draw_string(f, kr.position + Vector2((kr.size.x - ts.x) * 0.5, (kr.size.y + ts.y * 0.62) * 0.5),
			"B", HORIZONTAL_ALIGNMENT_LEFT, -1, key_font, Color(1, 0.95, 0.85))



## Nút Cây kỹ năng: huy hiệu tròn kem viền vàng, cây 3 nhánh có nút sáng (kiểu cây kỹ năng), phím "K" ở góc.
class SkillIcon extends Control:
	var key_font := 13
	var pressed_cb: Callable

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		tooltip_text = "Cây kỹ năng (K)"

	func bounce() -> void:
		pivot_offset = size * 0.5
		scale = Vector2.ONE * 0.4
		create_tween().tween_property(self, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	func _gui_input(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			if pressed_cb.is_valid():
				pressed_cb.call()
			accept_event()

	func _draw() -> void:
		var s := size.x
		var c := size * 0.5
		draw_circle(c + Vector2(0, s * 0.04), s * 0.47, Color(0, 0, 0, 0.3))
		draw_circle(c, s * 0.45, Color("#28362E"))
		draw_arc(c, s * 0.43, 0, TAU, 40, Color("#E0A64A"), maxf(2.0, s * 0.045), true)
		var gold := Color("#F0C46A")
		var w := maxf(2.0, s * 0.05)
		var root := c + Vector2(0, s * 0.28)
		var mid := c + Vector2(0, s * 0.02)
		var tl := c + Vector2(-s * 0.2, -s * 0.18)
		var tr := c + Vector2(s * 0.2, -s * 0.18)
		var top := c + Vector2(0, -s * 0.3)
		for seg in [[root, mid], [mid, tl], [mid, tr], [mid, top]]:
			draw_line(seg[0], seg[1], gold.darkened(0.25), w, true)
		for p in [root, tl, tr, top]:
			draw_circle(p, s * 0.075, gold)
		draw_circle(mid, s * 0.06, Color(1, 0.95, 0.8))
		var kr := Rect2(Vector2(s * 0.62, s * 0.66), Vector2(s * 0.36, s * 0.32))
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.2, 0.15, 0.1, 0.95)
		sb.set_corner_radius_all(roundi(s * 0.07))
		sb.border_color = Color(1.0, 0.9, 0.7, 0.85)
		sb.set_border_width_all(1)
		draw_style_box(sb, kr)
		var f := get_theme_default_font()
		var ts := f.get_string_size("K", HORIZONTAL_ALIGNMENT_LEFT, -1, key_font)
		draw_string(f, kr.position + Vector2((kr.size.x - ts.x) * 0.5, (kr.size.y + ts.y * 0.62) * 0.5),
			"K", HORIZONTAL_ALIGNMENT_LEFT, -1, key_font, Color(1, 0.95, 0.85))


## Bảng Cây kỹ năng tạm: tấm giấy da giữa màn hình "đang cập nhật". Dừng game khi mở; K / Esc / bấm chuột để đóng.
class SkillPanel extends Control:
	var _paused_by_us := false

	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_STOP
		if not get_tree().paused:
			get_tree().paused = true
			_paused_by_us = true
		size = get_viewport_rect().size
		var dim := ColorRect.new()
		dim.color = Color(0, 0, 0, 0.45)
		dim.size = size
		dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(dim)
		var h := get_viewport_rect().size.y
		var card := PanelContainer.new()
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color("#E5DAC3")
		sb.border_color = Color("#6E5A44")
		sb.set_border_width_all(4)
		sb.set_corner_radius_all(18)
		sb.shadow_color = Color(0, 0, 0, 0.4)
		sb.shadow_size = 12
		sb.content_margin_left = h * 0.06
		sb.content_margin_right = h * 0.06
		sb.content_margin_top = h * 0.04
		sb.content_margin_bottom = h * 0.04
		card.add_theme_stylebox_override("panel", sb)
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(card)
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", roundi(h * 0.018))
		card.add_child(vb)
		var t := _label("Cây Kỹ Năng", roundi(h * 0.05), Color("#3E2F20"))
		var sub := _label("Bí kíp Hộ Vệ", roundi(h * 0.026), Color("#8A6A3E"))
		var body := _label("Những trang bí kíp đang được chép lại…\nNâng cấp kỹ năng vũ khí sẽ có trong bản cập nhật sau.", roundi(h * 0.028), Color("#4A3F35"))
		var hint := _label("K / Esc để đóng", roundi(h * 0.022), Color("#7A6752"))
		for l in [t, sub, body, hint]:
			vb.add_child(l)
		card.reset_size()
		await get_tree().process_frame
		card.position = (get_viewport_rect().size - card.size) * 0.5
		modulate.a = 0.0
		create_tween().tween_property(self, "modulate:a", 1.0, 0.15)

	func _label(text: String, fs: int, col: Color) -> Label:
		var l := Label.new()
		l.text = text
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_font_size_override("font_size", fs)
		l.add_theme_color_override("font_color", col)
		return l

	func _input(ev: InputEvent) -> void:
		var k := ev as InputEventKey
		if k and k.pressed and not k.echo and (k.physical_keycode == KEY_K or k.physical_keycode == KEY_ESCAPE):
			close()
			get_viewport().set_input_as_handled()
		elif ev is InputEventMouseButton and ev.pressed:
			close()
			get_viewport().set_input_as_handled()

	var _closed := false

	func close() -> void:
		if _closed:
			return
		_closed = true
		if _paused_by_us:
			get_tree().paused = false
		get_parent().queue_free() if get_parent() is CanvasLayer else queue_free()
