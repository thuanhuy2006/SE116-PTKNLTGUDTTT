class_name PassiveStackHUD
extends Control

## UI demo đơn giản hiển thị thanh Nội Tại (tối đa 20) bằng 10 hình tròn nhỏ:
## - Nội tại 1..10: từng hình tròn lần lượt sáng bên trong.
## - Nội tại 11..20: các hình tròn tiếp tục phát sáng viền ngoài rực rỡ.

const CIRCLE_COUNT: int = 10
const CIRCLE_RADIUS: float = 11.0
const CIRCLE_GAP: float = 10.0
const PADDING_X: float = 18.0
const PADDING_Y: float = 14.0

var current_passive: int = 0
var max_passive: int = 20
var _pulse_time: float = 0.0
var _label: Label = null
var _bg_box: StyleBoxFlat = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bg_box = StyleBoxFlat.new()
	_bg_box.bg_color = Color(0.06, 0.08, 0.13, 0.74)
	_bg_box.set_border_width_all(1)
	_bg_box.set_corner_radius_all(16)
	_build_layout()
	set_process(current_passive > CIRCLE_COUNT)
	queue_redraw()


func _build_layout() -> void:
	var circles_w := float(CIRCLE_COUNT) * (CIRCLE_RADIUS * 2.0) + float(CIRCLE_COUNT - 1) * CIRCLE_GAP
	var label_w := 108.0
	var total_w := PADDING_X * 2.0 + circles_w + 14.0 + label_w
	var total_h := PADDING_Y * 2.0 + CIRCLE_RADIUS * 2.0 + 10.0

	set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	offset_left = -total_w * 0.5
	offset_right = total_w * 0.5
	offset_top = -total_h - 24.0
	offset_bottom = -24.0
	custom_minimum_size = Vector2(total_w, total_h)

	_label = Label.new()
	_label.name = "PassiveValueLabel"
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.position = Vector2(PADDING_X + circles_w + 10.0, 0.0)
	_label.size = Vector2(label_w, total_h)
	_label.add_theme_font_size_override("font_size", 15)
	_label.add_theme_color_override("font_color", Color(1.0, 0.94, 0.72, 0.96))
	add_child(_label)
	_update_label()


func set_passive(value: int, max_val: int = 20) -> void:
	max_passive = maxi(1, max_val)
	current_passive = clampi(value, 0, max_passive)
	_update_label()
	set_process(current_passive > CIRCLE_COUNT)
	queue_redraw()


func get_circle_state(index: int) -> int:
	if index < 0 or index >= CIRCLE_COUNT:
		return 0
	var overcharged := clampi(current_passive - CIRCLE_COUNT, 0, CIRCLE_COUNT)
	if index < overcharged:
		return 2
	var lit := clampi(current_passive, 0, CIRCLE_COUNT)
	if index < lit:
		return 1
	return 0


func _update_label() -> void:
	if _label == null:
		return
	_label.text = "NĂNG LƯỢNG %d/%d" % [current_passive, max_passive]
	if current_passive > CIRCLE_COUNT:
		_label.add_theme_color_override("font_color", Color(0.55, 0.98, 1.0, 1.0))
	elif current_passive > 0:
		_label.add_theme_color_override("font_color", Color(1.0, 0.90, 0.48, 1.0))
	else:
		_label.add_theme_color_override("font_color", Color(0.75, 0.78, 0.84, 0.85))


func _process(delta: float) -> void:
	if current_passive > CIRCLE_COUNT:
		_pulse_time += delta * 5.2
		queue_redraw()


func _draw() -> void:
	var panel_rect := Rect2(Vector2.ZERO, size)
	if _bg_box == null:
		_bg_box = StyleBoxFlat.new()
		_bg_box.bg_color = Color(0.06, 0.08, 0.13, 0.74)
		_bg_box.set_border_width_all(1)
		_bg_box.set_corner_radius_all(16)
	_bg_box.border_color = Color(0.45, 0.92, 1.0, 0.55) if current_passive > CIRCLE_COUNT else Color(1.0, 0.85, 0.45, 0.35)
	draw_style_box(_bg_box, panel_rect)

	var pulse := 0.5 + 0.5 * sin(_pulse_time)
	var step := CIRCLE_RADIUS * 2.0 + CIRCLE_GAP
	var cy := size.y * 0.5

	for i in range(CIRCLE_COUNT):
		var cx := PADDING_X + CIRCLE_RADIUS + float(i) * step
		var center := Vector2(cx, cy)
		var st := get_circle_state(i)
		if st == 0:
			draw_circle(center, CIRCLE_RADIUS, Color(0.11, 0.13, 0.18, 0.88))
			draw_arc(center, CIRCLE_RADIUS, 0.0, TAU, 28, Color(0.42, 0.47, 0.56, 0.65), 1.6, true)
		elif st == 1:
			draw_circle(center, CIRCLE_RADIUS, Color(1.0, 0.75, 0.16, 0.95))
			draw_circle(center, CIRCLE_RADIUS * 0.48, Color(1.0, 0.96, 0.78, 0.95))
			draw_arc(center, CIRCLE_RADIUS, 0.0, TAU, 28, Color(1.0, 0.90, 0.52, 0.92), 1.7, true)
		else:
			# 11..20: vòng trong vẫn sáng rực + viền ngoài phát sáng mạnh
			draw_arc(center, CIRCLE_RADIUS + 3.0, 0.0, TAU, 32, Color(0.28, 0.95, 1.0, 0.34 + 0.22 * pulse), 5.2, true)
			draw_circle(center, CIRCLE_RADIUS, Color(1.0, 0.84, 0.28, 1.0))
			draw_circle(center, CIRCLE_RADIUS * 0.48, Color(1.0, 0.98, 0.88, 1.0))
			draw_arc(center, CIRCLE_RADIUS + 0.9, 0.0, TAU, 32, Color(0.62, 1.0, 1.0, 0.98), 2.8, true)
