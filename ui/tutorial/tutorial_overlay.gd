@tool
class_name TutorialOverlay
extends CanvasLayer

## Một bước hướng dẫn nút bấm = LỜI NHẮC CỦA SYLPH: Sylph hiện thân cạnh Foxy, bong bóng kem viền xanh lá bật lên ngay trên đầu Sylph (đuôi chỉ vào
## Sylph) – không đặt thẻ giữa màn hình, dễ lẫn với thông báo thường (người dùng chốt kiểu này 28/12/2026, khi gộp nhánh làm lại UI). Xung quanh hơi tối,
## chừa sáng chỗ Foxy + Sylph (`focus`), khoanh thứ câu nhắc nói tới (`mark`); điện thoại thì sáng thêm đúng nút cần bấm (`hole`).
## Hình nằm trong `tutorial_overlay.tscn`. THỤ ĐỘNG (ADR 0004 / ADR 0006): không tự nhận phím, không dừng game, không tìm node – DialogueManager
## đẩy vị trí mỗi khung (`set_anchor`, `set_mark`, `set_spotlight`), nhận phím rồi gọi `press()`; TouchHost lọc nút cảm ứng theo `touch_id()`.

const MIN_TIME := 0.45     # bỏ qua phím bấm sẵn trước khi người chơi kịp thấy (đang chém liên tục thì không lướt mất bước)
const MAX_W := 340.0       # câu dài hơn thì xuống dòng (= DialogueBox.BUBBLE_MAX_W)
const FONT_SIZE := 18

var step := ""
var _touch_target: StringName = &""
var _t := 0.0
var _open := false
var _viewport_size := Vector2(1152.0, 648.0)
var _spot_center := Vector2.ZERO
var _spot_radius := 0.0
## Đỉnh đầu và chân Sylph trên màn hình; chưa có thì bong bóng nổi giữa màn hình
var _has_anchor := false
var _head := Vector2.ZERO
var _feet := Vector2.ZERO
var _tip := Vector2.INF
## Tinh linh đứng bên phải (1) hay bên trái (-1) Foxy – vùng sáng và bong bóng mở theo
var side := 1.0
var font_size := FONT_SIZE
var _tw: Tween

@onready var _root: Control = %Root
@onready var _dim: ColorRect = %Dim
@onready var _bubble: PanelContainer = %Bubble
@onready var _speaker_name: Label = %SpeakerName
@onready var _text: RichTextLabel = %Text
@onready var _tail: Polygon2D = %Tail
@onready var _skip_label: Label = %SkipLabel


func _ready() -> void:
	if _dim != null and _dim.material is ShaderMaterial:
		_dim.material = (_dim.material as ShaderMaterial).duplicate()
	apply_viewport_size(_viewport_size)


## Host đẩy kích thước viewport hiện tại.
func apply_viewport_size(vs: Vector2) -> void:
	if vs.x <= 0.0 or vs.y <= 0.0:
		return
	_viewport_size = vs
	if _root != null:
		_root.offset_left = 0.0
		_root.offset_top = 0.0
		_root.offset_right = 0.0
		_root.offset_bottom = 0.0
	if _open:
		_layout()


func is_open() -> bool:
	return _open


## Đã hiện đủ lâu để nhận nút
func is_ready() -> bool:
	return _open and _t >= MIN_TIME


## Nút cảm ứng của bước này ("" nếu không mở)
func touch_id() -> StringName:
	return _touch_target if _open else &""


## Vòng sáng quanh nút cần bấm (px màn hình): [tâm, bán kính]; bán kính 0 = không có nút trên màn hình
func spotlight() -> Array:
	if not _open or _spot_radius <= 0.0:
		return [Vector2.ZERO, 0.0]
	return [_spot_center, _spot_radius]


func get_skip_rect() -> Rect2:
	if _skip_label == null:
		return Rect2()
	return Rect2(_skip_label.position, _skip_label.get_combined_minimum_size()).grow(16.0)


func _set_dim_param(param: StringName, value: Variant) -> void:
	if _dim != null and _dim.material is ShaderMaterial:
		(_dim.material as ShaderMaterial).set_shader_parameter(param, value)


func set_dim(amount: float) -> void:
	_set_dim_param(&"dim", clampf(amount, 0.0, 1.0))


func set_spotlight(center: Vector2, radius: float) -> void:
	_spot_center = center
	_spot_radius = maxf(0.0, radius)


## Khoanh sáng thứ câu nhắc nói tới (con ong vừa cướp ánh sáng); bán kính 0 = thôi.
func set_mark(center: Vector2, radius: float) -> void:
	_set_dim_param(&"mark", Vector3(center.x, center.y, maxf(0.0, radius)))


## Chỗ Sylph đứng trên màn hình: `head` = đỉnh đầu (đuôi bong bóng chỉ vào), `feet` = chân. `on` false = không thấy Sylph.
func set_anchor(on: bool, head := Vector2.ZERO, feet := Vector2.ZERO) -> void:
	_has_anchor = on
	_head = head
	_feet = feet


## Dựng sẵn dưới màn tải (shader lớp tối + cỡ chữ của bong bóng) – lần mở đầu tiên khỏi khựng
func warm(on: bool, warm_text := "") -> void:
	if _open or _root == null:
		return
	visible = on
	_root.visible = on
	_root.modulate.a = 1.0
	if on and _text != null and warm_text != "":
		_text.text = warm_text + "[b]" + warm_text + "[/b]"


## Mở một bước – gọi `set_anchor` / `set_mark` / `set_spotlight` trước để khung đầu tiên đã đúng chỗ.
func open_step(step_id: String, touch_target: StringName, speaker: Dictionary, text: String, skip_text: String) -> void:
	step = step_id
	_touch_target = touch_target
	_t = 0.0
	_open = true
	var col: Color = speaker.get("color", Color.WHITE)
	_speaker_name.text = str(speaker.get("name", ""))
	_speaker_name.add_theme_color_override("font_color", col.darkened(0.4))
	_text.text = text.replace("[b]", "[b][color=#%s]" % col.darkened(0.5).to_html(false)).replace("[/b]", "[/color][/b]")
	# bong bóng ôm vừa câu chữ
	_text.add_theme_font_size_override("normal_font_size", font_size)
	_text.add_theme_font_size_override("bold_font_size", font_size)
	var no_img := RegEx.create_from_string("\\[img[^\\]]*\\].*?\\[/img\\]").sub(text, "", true)
	var plain := RegEx.create_from_string("\\[[^\\]]*\\]").sub(no_img, "", true)
	var w := _text.get_theme_font("bold_font").get_string_size(plain, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x + (28.0 if no_img != text else 0.0)
	_text.custom_minimum_size.x = minf(ceilf(w) + 14.0, MAX_W)
	_skip_label.text = skip_text
	_bubble.reset_size()
	visible = true
	_root.visible = true
	if _tw != null and _tw.is_valid():
		_tw.kill()
	_root.modulate.a = 0.0
	_tw = create_tween()
	_tw.tween_property(_root, "modulate:a", 1.0, 0.22)
	_tip = Vector2.INF
	_layout()


## Người chơi đã bấm đúng (hoặc bỏ qua): lớp tối mờ đi
func press() -> void:
	if not _open:
		return
	_open = false
	_spot_radius = 0.0
	if _tw != null and _tw.is_valid():
		_tw.kill()
	_tw = create_tween()
	_tw.tween_property(_root, "modulate:a", 0.0, 0.18)
	_tw.tween_callback(func() -> void:
		if not _open:
			_root.visible = false
			visible = false)


func _layout() -> void:
	if _bubble == null or _tail == null or _skip_label == null:
		return
	var vs := _viewport_size
	_set_dim_param(&"rect_size", vs)
	_set_dim_param(&"hole", Vector3(_spot_center.x, _spot_center.y, _spot_radius))
	_set_dim_param(&"clock", _t)
	# bong bóng trên đầu Sylph, đuôi chỉ xuống
	var tip := _head if _has_anchor else Vector2(vs.x * 0.5, vs.y * 0.38)
	_set_dim_param(&"focus", Vector3(_feet.x - 40.0 * side, (_head.y + _feet.y) * 0.5, vs.y * 0.2) if _has_anchor else Vector3.ZERO)
	_tip = tip if _tip == Vector2.INF else _tip.lerp(tip, 0.25)
	tip = _tip.round()
	var b := _bubble.get_combined_minimum_size()
	_bubble.size = b
	var pop := 1.0 - pow(1.0 - clampf(_t / 0.22, 0.0, 1.0), 3.0)
	# mở sang phía Sylph, không chờm lên Foxy
	var x := roundf(clampf(tip.x - (32.0 if side > 0.0 else b.x - 32.0), 12.0, vs.x - b.x - 12.0))
	var y := roundf(clampf(tip.y - b.y - 17.0 + 10.0 * (1.0 - pop), 12.0, vs.y - b.y - 60.0))
	_bubble.position = Vector2(x, y)
	_tail.position = Vector2(roundf(clampf(tip.x - x - 8.0, 14.0, b.x - 32.0)) + x, y + b.y - 2.0)
	var ss := _skip_label.get_combined_minimum_size()
	_skip_label.size = ss
	_skip_label.position = Vector2(x + b.x - ss.x - 4.0 if side > 0.0 else x + 4.0, y + b.y + 5.0).round()


func _process(delta: float) -> void:
	if Engine.is_editor_hint() or not _open:
		return
	_t += minf(delta, 0.05)
	_layout()
