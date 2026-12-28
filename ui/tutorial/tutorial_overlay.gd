@tool
class_name TutorialOverlay
extends CanvasLayer

## Thành phần hướng dẫn nút bấm thụ động tác giả hoàn toàn trong `tutorial_overlay.tscn`.
## - Lớp phủ tối `spotlight_dim.gdshader`, bong bóng giấy da `#F1E3C4` viền gỗ `#6A4726` + chỉ vàng `#CFA255`,
##   chân dung tròn lồng `frame_portrait_ring.svg`, dãy nút phím hổ phách tối dựng sẵn và viên thuốc `"Esc · bỏ qua"`.
## THỤ ĐỘNG (ADR 0004 / ADR 0006): không signal nghiệp vụ, không autoload, không input, không pause,
## không `get_tree`, không `add_child`, không `load`/`preload`, không `connect(`, không `func _draw`.

const MIN_TIME := 0.45
const MAX_KEY_SLOTS := 4

var step := ""
var _touch_target: StringName = &""
var _t := 0.0
var _open := false
var _viewport_size := Vector2(1152.0, 648.0)
var _spot_center := Vector2.ZERO
var _spot_radius := 0.0
var _tw: Tween
var _key_slots: Array[PanelContainer] = []
var _or_labels: Array[Label] = []

@onready var _root: Control = %Root
@onready var _dim: ColorRect = %Dim
@onready var _tail: Polygon2D = %Tail
@onready var _bubble: PanelContainer = %Bubble
@onready var _fallback_disc: Panel = %FallbackDisc
@onready var _fallback_glyph: Label = %FallbackGlyph
@onready var _portrait_art: TextureRect = %PortraitArt
@onready var _speaker_name: Label = %SpeakerName
@onready var _text: RichTextLabel = %Text
@onready var _keys_row: HBoxContainer = %KeysRow
@onready var _skip_pill: PanelContainer = %SkipPill
@onready var _skip_label: Label = %SkipLabel


func _ready() -> void:
	_collect_key_pool()
	_ensure_unique_dim_material()
	apply_viewport_size(_viewport_size)


func _collect_key_pool() -> void:
	_key_slots.clear()
	_or_labels.clear()
	if _keys_row == null:
		return
	for i in MAX_KEY_SLOTS:
		var slot := _keys_row.get_node_or_null("KeySlot_%d" % i) as PanelContainer
		if slot != null:
			_key_slots.append(slot)
		if i > 0:
			var lb := _keys_row.get_node_or_null("OrLabel_%d" % i) as Label
			if lb != null:
				_or_labels.append(lb)


func _ensure_unique_dim_material() -> void:
	if _dim != null and _dim.material is ShaderMaterial:
		_dim.material = (_dim.material as ShaderMaterial).duplicate()


## Host đẩy kích thước viewport hiện tại để căn bong bóng và shader vòng sáng.
func apply_viewport_size(vs: Vector2) -> void:
	if vs.x <= 0.0 or vs.y <= 0.0:
		return
	_viewport_size = vs
	if _root != null:
		_root.offset_left = 0.0
		_root.offset_top = 0.0
		_root.offset_right = 0.0
		_root.offset_bottom = 0.0
	_layout()


func is_open() -> bool:
	return _open


func is_ready() -> bool:
	return _open and _t >= MIN_TIME


func touch_id() -> StringName:
	return _touch_target if _open else &""


func spotlight() -> Array:
	if not _open or _spot_radius <= 0.0:
		return [Vector2.ZERO, 0.0]
	return [_spot_center, _spot_radius]


func get_skip_rect() -> Rect2:
	if _skip_pill == null:
		return Rect2()
	return Rect2(_skip_pill.position, _skip_pill.get_combined_minimum_size()).grow(16.0)


func set_dim(amount: float) -> void:
	if _dim != null and _dim.material is ShaderMaterial:
		(_dim.material as ShaderMaterial).set_shader_parameter(&"dim", clampf(amount, 0.0, 1.0))


func set_spotlight(center: Vector2, radius: float) -> void:
	_spot_center = center
	_spot_radius = maxf(0.0, radius)
	_layout()


## Chuẩn bị hiển thị dưới màn tải để nạp trước shader lớp tối và glyph tiếng Việt.
func warm(on: bool, warm_text := "") -> void:
	if _open or _root == null:
		return
	visible = on
	_root.visible = on
	_root.modulate.a = 1.0
	if on and _text != null and warm_text != "":
		_text.text = warm_text + "[b]" + warm_text + "[/b]"


## Mở một bước hướng dẫn với dữ liệu người nói, phím hiển thị và nhãn bỏ qua do host cung cấp.
func open_step(step_id: String, touch_target: StringName, speaker: Dictionary, text: String,
		key_caps_list: Array[String], skip_text: String) -> void:
	step = step_id
	_touch_target = touch_target
	_t = 0.0
	_open = true
	var col: Color = speaker.get("color", Color.WHITE)
	_apply_portrait(speaker)
	if _speaker_name != null:
		_speaker_name.text = str(speaker.get("name", ""))
		_speaker_name.add_theme_color_override("font_color", col.darkened(0.45))
	if _text != null:
		_text.text = text.replace("[b]", "[b][color=#%s]" % col.darkened(0.5).to_html(false)).replace("[/b]", "[/color][/b]")
	_fill_key_pool(key_caps_list)
	if _skip_label != null:
		_skip_label.text = skip_text
	if _bubble != null:
		_bubble.reset_size()
	if _skip_pill != null:
		_skip_pill.reset_size()
	visible = true
	if _root != null:
		_root.visible = true
		if _tw != null and _tw.is_valid():
			_tw.kill()
		_root.modulate.a = 0.0
		_tw = create_tween()
		_tw.tween_property(_root, "modulate:a", 1.0, 0.22)
	_layout()


## Kết thúc bước hướng dẫn đang mở và làm mờ dần lớp phủ.
func press() -> void:
	if not _open:
		return
	_open = false
	_spot_radius = 0.0
	if _tw != null and _tw.is_valid():
		_tw.kill()
	if _root == null:
		visible = false
		return
	_tw = create_tween()
	_tw.tween_property(_root, "modulate:a", 0.0, 0.18)
	_tw.tween_callback(func() -> void:
		if not _open:
			if _root != null:
				_root.visible = false
			visible = false)


func _apply_portrait(sp: Dictionary) -> void:
	var tex := sp.get("portrait_tex") as Texture2D
	var col: Color = sp.get("color", Color(0.35, 0.26, 0.18))
	var glyph := str(sp.get("glyph", str(sp.get("name", "?")).substr(0, 1)))
	if _portrait_art != null:
		_portrait_art.texture = tex
		_portrait_art.visible = tex != null
	if _fallback_disc != null:
		var sb := _fallback_disc.get_theme_stylebox("panel") as StyleBoxFlat
		if sb != null:
			var dup := sb.duplicate() as StyleBoxFlat
			dup.bg_color = col.darkened(0.28)
			_fallback_disc.add_theme_stylebox_override("panel", dup)
		_fallback_disc.visible = tex == null
	if _fallback_glyph != null:
		_fallback_glyph.text = glyph
		_fallback_glyph.add_theme_font_size_override("font_size", 28 if glyph.length() <= 1 else 18)
		_fallback_glyph.visible = tex == null


func _fill_key_pool(caps: Array[String]) -> void:
	if _keys_row == null:
		return
	var shown_count := mini(caps.size(), _key_slots.size())
	_keys_row.visible = shown_count > 0
	for i in _key_slots.size():
		var slot := _key_slots[i]
		var active := i < shown_count
		slot.visible = active
		if i > 0 and (i - 1) < _or_labels.size():
			_or_labels[i - 1].visible = active and step != "move"
		if not active:
			continue
		var cap := caps[i]
		var lbl := slot.get_node_or_null("KeyLabel") as Label
		var mouse := slot.get_node_or_null("MouseIcon") as Control
		var is_mouse := cap.begins_with("mouse")
		if lbl != null:
			lbl.visible = not is_mouse
			lbl.text = cap
		if mouse != null:
			mouse.visible = is_mouse
			if is_mouse:
				var left_hot := mouse.get_node_or_null("LeftHot") as Panel
				var right_hot := mouse.get_node_or_null("RightHot") as Panel
				if left_hot != null:
					left_hot.visible = cap == "mouse1"
				if right_hot != null:
					right_hot.visible = cap == "mouse2"
		slot.custom_minimum_size = Vector2(108.0, 36.0) if cap == "Space" else Vector2(36.0, 36.0)


func _layout() -> void:
	if _dim == null or _bubble == null or _tail == null or _skip_pill == null:
		return
	var vs := _viewport_size
	if _dim.material is ShaderMaterial:
		var dm := _dim.material as ShaderMaterial
		dm.set_shader_parameter(&"rect_size", vs)
		dm.set_shader_parameter(&"hole", Vector3(_spot_center.x, _spot_center.y, _spot_radius))
		dm.set_shader_parameter(&"clock", _t)
	var b := _bubble.get_combined_minimum_size()
	_bubble.size = b
	var ss := _skip_pill.get_combined_minimum_size()
	_skip_pill.size = ss
	_tail.visible = _spot_radius > 0.0
	if _spot_radius > 0.0:
		var above := _spot_center.y - _spot_radius - 26.0 - b.y >= 12.0
		var x := clampf(_spot_center.x - b.x * (0.78 if _spot_center.x > vs.x * 0.5 else 0.22), 12.0, vs.x - b.x - 12.0)
		var y := _spot_center.y - _spot_radius - 26.0 - b.y if above else _spot_center.y + _spot_radius + 26.0
		_bubble.position = Vector2(x, y).round()
		var tx := clampf(_spot_center.x, x + 28.0, x + b.x - 28.0)
		var edge := y + b.y - 1.0 if above else y + 1.0
		_tail.polygon = PackedVector2Array([
			Vector2(tx - 11.0, edge),
			Vector2(tx + 11.0, edge),
			Vector2(lerpf(tx, _spot_center.x, 0.4), edge + (17.0 if above else -17.0)),
		])
		# Đặt viên thuốc bỏ qua ở phía đối diện vòng sáng để không che nút cần bấm
		var skip_y := (y - ss.y - 8.0) if above else (y + b.y + 8.0)
		if skip_y < 8.0 or skip_y + ss.y > vs.y - 8.0:
			skip_y = 14.0
		_skip_pill.position = Vector2(clampf(x + b.x - ss.x, 12.0, vs.x - ss.x - 12.0), skip_y).round()
	else:
		var bx := (vs.x - b.x) * 0.5
		var by := vs.y * 0.66 - b.y * 0.5
		_bubble.position = Vector2(bx, by).round()
		_skip_pill.position = Vector2(clampf(_bubble.position.x + b.x - ss.x, 12.0, vs.x - ss.x - 12.0), _bubble.position.y + b.y + 8.0).round()


func _process(delta: float) -> void:
	if Engine.is_editor_hint() or not _open:
		return
	_t += minf(delta, 0.05)
	if _dim != null and _dim.material is ShaderMaterial:
		(_dim.material as ShaderMaterial).set_shader_parameter(&"clock", _t)
