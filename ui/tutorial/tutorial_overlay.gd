class_name TutorialOverlay
extends CanvasLayer

## Một bước hướng dẫn nút bấm = LỜI NHẮC CỦA SYLPH (24/12/2026): Sylph hiện thân cạnh Foxy, bong bóng nói bật lên ngay trên đầu Sylph (đuôi chỉ vào
## Sylph, cùng kiểu bong bóng nhắc của DialogueBox) – không đặt thẻ giữa màn hình, dễ lẫn với thông báo thường. Game dừng, xung quanh hơi tối, chừa sáng chỗ
## Foxy + Sylph; điện thoại thì sáng thêm đúng nút cần bấm – chờ người chơi bấm đúng nút rồi trở lại bình thường. DialogueManager mở bằng đoạn
## thoại `"mode": "guide", "press": "<bước>"` (data/dialogue/forest.json), gọi Sylph ra, tự dừng / chạy lại game.
##
## Máy tính: nuốt mọi phím khác; phím đúng thì phát `completed` TRƯỚC rồi để sự kiện đi tiếp → Foxy làm luôn động tác đó.
## Điện thoại: TouchHost (group "touch_host") giữ nút hiện, chỉ nhận nút của bước này rồi gọi `press()`.
## Esc / chữ "Bỏ qua" = bỏ bước đang hiện (không để ai kẹt). Chỉ có ở map Rừng (mọi bước nằm trong data/dialogue/forest.json).

signal completed

const LAYER := 55          # trên HUD / nút cảm ứng / túi đồ, dưới khung thoại (60)
const MIN_TIME := 0.45     # bỏ qua phím bấm sẵn trước khi người chơi kịp thấy (đang chém liên tục thì không lướt mất bước)
const MAX_W := 340.0       # câu dài hơn thì xuống dòng (= DialogueBox.BUBBLE_MAX_W)
const FONT_SIZE := 18
const LEAF := Color(0.35, 0.68, 0.36)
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
var _name: Label
var _tail: Control
var _text: RichTextLabel
## Sylph – bong bóng nổi trên đầu; null thì nổi giữa màn hình
var _anchor: Node3D
## Thứ câu nhắc nói tới (con ong vừa cướp ánh sáng) – chừa sáng, khoanh vòng nhịp; null thì thôi
var _target: Node3D
var _tip := Vector2.ZERO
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
	_bubble = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1.0, 0.98, 0.925)
	sb.set_corner_radius_all(14)
	sb.border_color = LEAF
	sb.set_border_width_all(2)
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 6
	sb.shadow_offset = Vector2(0, 3)
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 8
	sb.content_margin_bottom = 10
	_bubble.add_theme_stylebox_override("panel", sb)
	_bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_bubble)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 1)
	_bubble.add_child(col)
	_name = Label.new()
	_name.add_theme_font_size_override("font_size", 14)
	col.add_child(_name)
	_text = RichTextLabel.new()
	_text.bbcode_enabled = true
	_text.fit_content = true
	_text.scroll_active = false
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.add_theme_font_size_override("normal_font_size", FONT_SIZE)
	_text.add_theme_font_size_override("bold_font_size", FONT_SIZE)
	_text.add_theme_color_override("default_color", Color(0.17, 0.15, 0.12))
	_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(_text)
	_tail = Tail.new()
	_root.add_child(_tail)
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


## `anchor` = tinh linh đang hiện cạnh Foxy, `target` = thứ cần chỉ cho người chơi thấy
func open(step_id: String, speaker: Dictionary, text: String, anchor: Node3D = null, target: Node3D = null) -> void:
	step = step_id
	_t = 0.0
	_open = true
	_anchor = anchor
	_target = target
	var col: Color = speaker.get("color", Color.WHITE)
	_name.text = str(speaker.get("name", ""))
	_name.add_theme_color_override("font_color", col.darkened(0.4))
	# map đêm vốn đã tối: phủ nhẹ hơn
	var dn := get_node_or_null("/root/DayNight")
	_mat.set_shader_parameter("dim", 0.32 if dn != null and dn.get("is_night") == true else 0.5)
	_text.text = text.replace("[b]", "[b][color=#%s]" % col.darkened(0.5).to_html(false)).replace("[/b]", "[/color][/b]")
	# bong bóng ôm vừa câu chữ
	var plain := RegEx.create_from_string("\\[[^\\]]*\\]").sub(text, "", true)
	var w := _text.get_theme_font("bold_font").get_string_size(plain, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
	_text.custom_minimum_size.x = minf(ceilf(w) + 14.0, MAX_W)
	var touch := _host() != null
	_skip.text = "Bỏ qua ›" if touch else "Esc – bỏ qua"
	_bubble.reset_size()
	_root.visible = true
	if _tw and _tw.is_valid():
		_tw.kill()
	_root.modulate.a = 0.0
	_tw = create_tween()
	_tw.tween_property(_root, "modulate:a", 1.0, 0.22)
	_tip = Vector2.INF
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
	# bong bóng trên đầu Sylph, đuôi chỉ xuống
	var tip := Vector2(vs.x * 0.5, vs.y * 0.38)
	var cam := get_viewport().get_camera_3d()
	var focus := Vector3.ZERO
	if is_instance_valid(_anchor) and _anchor.is_inside_tree() and cam and not cam.is_position_behind(_anchor.global_position):
		var lift: float = _anchor.get("head_height") if _anchor.get("head_height") != null else 1.8
		tip = cam.unproject_position(_anchor.global_position + Vector3.UP * lift)
		var feet := cam.unproject_position(_anchor.global_position)
		focus = Vector3(feet.x - 40.0, (tip.y + feet.y) * 0.5, vs.y * 0.2)
	_mat.set_shader_parameter(&"focus", focus)
	var mark := Vector3.ZERO
	if is_instance_valid(_target) and _target.is_inside_tree() and cam and not cam.is_position_behind(_target.global_position):
		var at := cam.unproject_position(_target.global_position + Vector3.UP * 0.6)
		if Rect2(Vector2.ZERO, vs).has_point(at):
			mark = Vector3(at.x, at.y, vs.y * 0.105)
	_mat.set_shader_parameter(&"mark", mark)
	_tip = tip if _tip == Vector2.INF else _tip.lerp(tip, 0.25)
	tip = _tip.round()
	var b := _bubble.get_combined_minimum_size()
	_bubble.size = b
	var pop := 1.0 - pow(1.0 - clampf(_t / 0.22, 0.0, 1.0), 3.0)
	# mở sang phía Sylph, không chờm lên Foxy (đứng bên trái)
	var x := roundf(clampf(tip.x - 32.0, 12.0, vs.x - b.x - 12.0))
	var y := roundf(clampf(tip.y - b.y - 17.0 + 10.0 * (1.0 - pop), 12.0, vs.y - b.y - 60.0))
	_bubble.position = Vector2(x, y)
	_tail.position = Vector2(roundf(clampf(tip.x - x - 8.0, 14.0, b.x - 32.0)) + x, y + b.y - 2.0)
	var ss := _skip.get_combined_minimum_size()
	_skip.position = Vector2(x + b.x - ss.x - 4.0, y + b.y + 5.0).round()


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


# ---------------------------------------------------------------- tên phím (máy tính)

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


# ---------------------------------------------------------------- đuôi bong bóng

## Đuôi bong bóng chỉ xuống Sylph (viền xanh lá như bong bóng)
class Tail extends Control:
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size = Vector2(20, 15)

	func _draw() -> void:
		draw_colored_polygon(PackedVector2Array([Vector2(0, 0), Vector2(18, 0), Vector2(7, 14)]), Color(1.0, 0.98, 0.925))
		draw_polyline(PackedVector2Array([Vector2(0, 1), Vector2(7, 14), Vector2(18, 1)]), Color(0.35, 0.68, 0.36), 2.0, true)
