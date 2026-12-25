class_name TutorialOverlay
extends CanvasLayer

## Một bước hướng dẫn nút bấm: game dừng, cả màn tối đi, chỉ còn bong bóng thoại nhỏ sáng – điện thoại thì sáng thêm
## đúng nút cần bấm – chờ người chơi bấm đúng nút rồi trở lại bình thường. DialogueManager mở bằng đoạn thoại
## `"mode": "guide", "press": "<bước>"` (data/dialogue/*.json), tự dừng / chạy lại game.
##
## Máy tính: nuốt mọi phím khác; phím đúng thì phát `completed` TRƯỚC rồi để sự kiện đi tiếp → Foxy làm luôn động tác đó.
## Điện thoại: TouchHost (group "touch_host") giữ nút hiện, chỉ nhận nút của bước này rồi gọi `press()`.
## Esc / chữ "Bỏ qua" = bỏ bước đang hiện (không để ai kẹt).

signal completed

const LAYER := 55          # trên HUD / nút cảm ứng / túi đồ, dưới khung thoại (60)
const MIN_TIME := 0.45     # bỏ qua phím bấm sẵn trước khi người chơi kịp thấy (đang chém liên tục thì không lướt mất bước)
const BUBBLE_W := 330.0
const DIM_SHADER := preload("res://ui/tutorial/spotlight_dim.gdshader")
const AXES: Array[StringName] = [&"left", &"right", &"up", &"down"]

## bước → {"action": action trên máy tính ("" = theo `key`), "touch": id nút cảm ứng ("stick" = cần xoay)}
const STEPS := {
	"move": {"action": &"", "touch": &"stick"},
	"jump": {"action": &"jump", "touch": &"jump"},
	"attack": {"action": &"attack", "touch": &"attack"},
	"dash": {"action": &"dash", "touch": &"dash"},
	"skill": {"action": &"skill_e", "touch": &"skill_e"},
	"ult": {"action": &"ultimate", "touch": &"ultimate"},
	"book": {"action": &"", "key": KEY_K, "touch": &"bag"},
}

var step := ""
var _t := 0.0
var _open := false
var _root: Control
var _dim: ColorRect
var _mat: ShaderMaterial
var _bubble: PanelContainer
var _tail: Polygon2D
var _portrait: DialogueBox.Portrait
var _name: Label
var _text: RichTextLabel
var _keys: HBoxContainer
var _skip: Label
var _tw: Tween


func _ready() -> void:
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 90
	add_to_group(&"tutorial_overlay")
	_build()
	_root.visible = false


func is_open() -> bool:
	return _open


## Đã hiện đủ lâu để nhận nút
func is_ready() -> bool:
	return _open and _t >= MIN_TIME


## Nút cảm ứng của bước này ("" nếu không mở)
func touch_id() -> StringName:
	return STEPS[step]["touch"] if _open else &""


func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_dim = ColorRect.new()
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat = ShaderMaterial.new()
	_mat.shader = DIM_SHADER
	_dim.material = _mat
	_root.add_child(_dim)
	_tail = Polygon2D.new()
	_tail.color = Color(1.0, 0.98, 0.925)
	_root.add_child(_tail)
	_bubble = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1.0, 0.98, 0.925)
	sb.set_corner_radius_all(16)
	sb.content_margin_left = 12
	sb.content_margin_right = 16
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	_bubble.add_theme_stylebox_override("panel", sb)
	_bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_bubble)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	_bubble.add_child(row)
	_portrait = DialogueBox.Portrait.new()
	_portrait.custom_minimum_size = Vector2(68, 68)
	_portrait.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_portrait)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(col)
	_name = Label.new()
	_name.add_theme_font_size_override("font_size", 14)
	col.add_child(_name)
	_text = RichTextLabel.new()
	_text.bbcode_enabled = true
	_text.fit_content = true
	_text.scroll_active = false
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size.x = BUBBLE_W
	_text.add_theme_font_size_override("normal_font_size", 18)
	_text.add_theme_font_size_override("bold_font_size", 18)
	_text.add_theme_color_override("default_color", Color(0.17, 0.165, 0.15))
	_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(_text)
	_keys = HBoxContainer.new()
	_keys.add_theme_constant_override("separation", 6)
	col.add_child(_keys)
	_skip = Label.new()
	_skip.add_theme_font_size_override("font_size", 15)
	_skip.add_theme_color_override("font_color", Color(1, 1, 1, 0.7))
	_skip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_skip)


## Dựng sẵn dưới màn tải (shader lớp tối + cỡ chữ của bong bóng) – lần mở đầu tiên khỏi khựng
func warm(on: bool) -> void:
	if _open:
		return
	_root.visible = on
	_root.modulate.a = 1.0
	if on:
		_text.text = DialogueBox.WARM_CHARS + "[b]" + DialogueBox.WARM_CHARS + "[/b]"


func open(step_id: String, speaker: Dictionary, text: String) -> void:
	step = step_id
	_t = 0.0
	_open = true
	var col: Color = speaker.get("color", Color.WHITE)
	_portrait.setup(speaker)
	_name.text = str(speaker.get("name", ""))
	_name.add_theme_color_override("font_color", col.darkened(0.4))
	# map đêm vốn đã tối: phủ nhẹ hơn, không thì mất hẳn Foxy và khung cảnh
	var dn := get_node_or_null("/root/DayNight")
	_mat.set_shader_parameter("dim", 0.42 if dn != null and dn.get("is_night") == true else 0.74)
	_text.text = text.replace("[b]", "[b][color=#%s]" % col.darkened(0.5).to_html(false)).replace("[/b]", "[/color][/b]")
	var touch := _host() != null
	_fill_keys([] if touch else key_caps(step))
	_skip.text = "Bỏ qua ›" if touch else "Esc – bỏ qua"
	_bubble.reset_size()
	_root.visible = true
	if _tw and _tw.is_valid():
		_tw.kill()
	_root.modulate.a = 0.0
	_tw = create_tween()
	_tw.tween_property(_root, "modulate:a", 1.0, 0.22)
	_layout()


## Người chơi đã bấm đúng (hoặc bỏ qua): game chạy lại ngay trong `completed`, lớp tối mờ đi
func press() -> void:
	if not _open:
		return
	_open = false
	if _tw and _tw.is_valid():
		_tw.kill()
	_tw = create_tween()
	_tw.tween_property(_root, "modulate:a", 0.0, 0.18)
	_tw.tween_callback(func() -> void:
		if not _open:
			_root.visible = false)
	completed.emit()


func _host() -> Node:
	return get_tree().get_first_node_in_group(&"touch_host")


# ---------------------------------------------------------------- bố cục

## Vòng sáng quanh nút cần bấm (px màn hình): [tâm, bán kính]; bán kính 0 = không có nút trên màn hình
func spotlight() -> Array:
	var host := _host()
	if host == null or not _open:
		return [Vector2.ZERO, 0.0]
	var ctl := host.call("guide_control", touch_id()) as Control
	if ctl == null or not ctl.is_visible_in_tree():
		return [Vector2.ZERO, 0.0]
	var r := ctl.get_global_rect()
	return [r.get_center(), minf(r.size.x, r.size.y) * 0.5 * 1.16 + 6.0]


func _layout() -> void:
	var vs := _root.get_viewport_rect().size
	var sp := spotlight()
	var c: Vector2 = sp[0]
	var rad: float = sp[1]
	_mat.set_shader_parameter(&"rect_size", vs)
	_mat.set_shader_parameter(&"hole", Vector3(c.x, c.y, rad))
	_mat.set_shader_parameter(&"clock", _t)
	var b := _bubble.get_combined_minimum_size()
	_bubble.size = b
	_tail.visible = rad > 0.0
	if rad > 0.0:
		# ngay trên vòng sáng (hết chỗ thì xuống dưới), lệch về phía giữa màn hình; đuôi chỉ vào nút
		var above := c.y - rad - 26.0 - b.y >= 12.0
		var x := clampf(c.x - b.x * (0.78 if c.x > vs.x * 0.5 else 0.22), 12.0, vs.x - b.x - 12.0)
		var y := c.y - rad - 26.0 - b.y if above else c.y + rad + 26.0
		_bubble.position = Vector2(x, y).round()
		var tx := clampf(c.x, x + 28.0, x + b.x - 28.0)
		var edge := y + b.y - 1.0 if above else y + 1.0
		_tail.polygon = PackedVector2Array([Vector2(tx - 11, edge), Vector2(tx + 11, edge), Vector2(lerpf(tx, c.x, 0.4), edge + (17.0 if above else -17.0))])
	else:
		_bubble.position = Vector2((vs.x - b.x) * 0.5, vs.y * 0.66 - b.y * 0.5).round()
	var ss := _skip.get_combined_minimum_size()
	# chỗ trống giữa-trên: không đè nút nào của bản điện thoại
	_skip.position = Vector2((vs.x - ss.x) * 0.5, 18.0).round()


func _skip_rect() -> Rect2:
	return Rect2(_skip.position, _skip.get_combined_minimum_size()).grow(16.0)


func _process(delta: float) -> void:
	if not _open:
		return
	_t += minf(delta, 0.05)
	_layout()
	# cần xoay / phím di chuyển: đang giữ cũng tính (khỏi phải nhả ra bấm lại)
	if step == "move" and is_ready():
		for a in AXES:
			if InputMap.has_action(a) and Input.get_action_strength(a) > 0.35:
				press()
				return


# ---------------------------------------------------------------- nhận phím (máy tính)

func _input(event: InputEvent) -> void:
	if not _open:
		return
	var touch := _host() != null
	var tap := Vector2.INF
	if event is InputEventScreenTouch and event.pressed:
		tap = (event as InputEventScreenTouch).position
	elif event is InputEventMouseButton and event.pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		tap = (event as InputEventMouseButton).position
	if tap != Vector2.INF and is_ready() and _skip_rect().has_point(tap):
		get_viewport().set_input_as_handled()
		press()
		return
	if touch:   # TouchControls đọc chạm, TouchHost lọc nút
		return
	if not (event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton or event is InputEventAction):
		return
	if not event.is_pressed():   # nhả phím giữ từ trước: để lọt, không thì Foxy kẹt phím
		return
	if is_ready() and not event.is_echo():
		if event.is_action_pressed(&"ui_cancel"):
			get_viewport().set_input_as_handled()
			press()
			return
		if _matches(event):
			press()   # game chạy lại rồi sự kiện đi tiếp → Foxy thực hiện đúng động tác vừa bấm
			return
	for a in AXES:    # phím di chuyển cứ giữ được, hết bước là Foxy chạy tiếp
		if InputMap.has_action(a) and event.is_action(a):
			return
	get_viewport().set_input_as_handled()


func _matches(event: InputEvent) -> bool:
	var s: Dictionary = STEPS[step]
	if s.has("key"):
		var k := event as InputEventKey
		return k != null and (k.physical_keycode if k.physical_keycode != KEY_NONE else k.keycode) == int(s["key"])
	var action: StringName = s["action"]
	return action != &"" and InputMap.has_action(action) and event.is_action_pressed(action)


# ---------------------------------------------------------------- hình phím (máy tính)

## Phím của bước theo Input Map hiện tại (người chơi có thể đã đổi phím): chữ trên phím, hoặc "mouse1" / "mouse2"
static func key_caps(step_id: String) -> Array[String]:
	var out: Array[String] = []
	var s: Dictionary = STEPS[step_id]
	if s.has("key"):
		out.append(OS.get_keycode_string(int(s["key"])))
		return out
	var actions: Array = [&"up", &"left", &"down", &"right"] if step_id == "move" else [s["action"]]
	for a: StringName in actions:
		if not InputMap.has_action(a):
			continue
		for ev in InputMap.action_get_events(a):
			var cap := event_cap(ev)
			if cap != "" and not out.has(cap):
				out.append(cap)
				if step_id == "move":   # 1 phím / hướng
					break
	return out


static func event_cap(ev: InputEvent) -> String:
	if ev is InputEventMouseButton:
		var b := (ev as InputEventMouseButton).button_index
		return "mouse%d" % b if b == MOUSE_BUTTON_LEFT or b == MOUSE_BUTTON_RIGHT else ""
	if ev is InputEventKey:
		var k := ev as InputEventKey
		var code := k.physical_keycode if k.physical_keycode != KEY_NONE else k.keycode
		return OS.get_keycode_string(code)
	return ""


func _fill_keys(caps: Array) -> void:
	for c in _keys.get_children():
		_keys.remove_child(c)
		c.queue_free()
	_keys.visible = not caps.is_empty()
	for i in caps.size():
		if i > 0 and step != "move":
			var lb := Label.new()
			lb.text = "hoặc"
			lb.add_theme_font_size_override("font_size", 15)
			lb.add_theme_color_override("font_color", Color(0.42, 0.38, 0.32))
			_keys.add_child(lb)
		var cap := KeyCap.new()
		cap.label = str(caps[i])
		_keys.add_child(cap)


## Một phím bàn phím, hoặc con chuột tô sáng nút trái ("mouse1") / phải ("mouse2")
class KeyCap extends Control:
	var label := ""

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var w := 34.0
		if label.begins_with("mouse"):
			w = 28.0
		elif label.length() > 1:
			w = get_theme_default_font().get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 26.0
			if label == "Space":
				w = 110.0
		custom_minimum_size = Vector2(w, 38)

	func _draw() -> void:
		var ink := Color(0.24, 0.2, 0.16)
		if label.begins_with("mouse"):
			var body := StyleBoxFlat.new()
			body.bg_color = Color.WHITE
			body.border_color = ink
			body.set_border_width_all(2)
			body.set_corner_radius_all(13)
			draw_style_box(body, Rect2(1, 1, 26, 36))
			var hot := StyleBoxFlat.new()
			hot.bg_color = Color(0.95, 0.55, 0.15)
			var left := label == "mouse1"
			hot.corner_radius_top_left = 10 if left else 1
			hot.corner_radius_top_right = 1 if left else 10
			draw_style_box(hot, Rect2(4 if left else 15, 4, 9, 13))
			draw_line(Vector2(14, 3), Vector2(14, 18), ink, 2.0)
			draw_line(Vector2(3, 18), Vector2(25, 18), ink, 2.0)
			return
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color.WHITE
		sb.border_color = ink
		sb.set_border_width_all(2)
		sb.border_width_bottom = 5
		sb.set_corner_radius_all(7)
		draw_style_box(sb, Rect2(Vector2.ZERO, size))
		var f := get_theme_default_font()
		var tw := f.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		draw_string(f, Vector2((size.x - tw) * 0.5, 23), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, ink)
