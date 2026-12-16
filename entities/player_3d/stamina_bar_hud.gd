class_name StaminaBarHUD
extends Control

## Thanh thể lực thuần UI kiểu Genshin Impact (1 thanh vòng cung duy nhất, tối đa 120, không hiển thị chữ/số):
## - 70%..100%: màu xanh lá.
## - 30%..70%: màu vàng.
## - 0%..30%: màu đỏ (nhấp nháy cảnh báo).

const HUD_SIZE := Vector2(96.0, 136.0)
const ARC_CENTER := Vector2(-62.0, 68.0)
const BAR_RADIUS: float = 112.0
const BAR_WIDTH: float = 5.6
const ANGLE_TOP_DEG: float = -23.0
const ANGLE_BOTTOM_DEG: float = 23.0

var target_node: Node3D = null
var current_stamina: float = 60.0
var max_stamina: float = 60.0
var auto_hide_when_full: bool = true

var _pulse_time: float = 0.0
var _full_flash_timer: float = 0.0
var _blocked_flash_timer: float = 0.0
var _trail_ratio: float = 1.0


func _set_active(on: bool) -> void:
	visible = on
	set_process(on)
	var parent_layer := get_parent() as CanvasLayer
	if parent_layer != null:
		parent_layer.visible = on


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = HUD_SIZE
	custom_minimum_size = HUD_SIZE
	if auto_hide_when_full and current_stamina >= max_stamina - 0.05:
		modulate.a = 0.0
		_set_active(false)
	else:
		_set_active(true)
	_update_screen_position()
	queue_redraw()


func set_stamina(value: float, max_val: float = 60.0) -> void:
	var was_full := current_stamina >= max_stamina - 0.05
	max_stamina = maxf(1.0, max_val)
	current_stamina = clampf(value, 0.0, max_stamina)
	var is_now_full := current_stamina >= max_stamina - 0.05
	if not was_full and is_now_full:
		_full_flash_timer = 0.42
		_set_active(true)
	elif not is_now_full:
		_set_active(true)
		if modulate.a < 0.15:
			modulate.a = 0.15
	elif not auto_hide_when_full:
		_set_active(true)
	var target_r := get_total_ratio()
	if target_r > _trail_ratio:
		_trail_ratio = target_r
	queue_redraw()


func notify_insufficient_stamina() -> void:
	_blocked_flash_timer = 0.35
	_set_active(true)
	modulate.a = 1.0
	queue_redraw()


func get_total_ratio() -> float:
	return clampf(current_stamina / maxf(max_stamina, 1.0), 0.0, 1.0)


func get_stamina_color_tier() -> String:
	var ratio := get_total_ratio()
	if ratio >= 0.70:
		return "green"
	if ratio >= 0.30:
		return "yellow"
	return "red"


func _update_screen_position() -> void:
	var vp := get_viewport()
	var vp_size := Vector2(1280.0, 720.0)
	if vp != null:
		var vr := vp.get_visible_rect().size
		if vr.x > 0.0 and vr.y > 0.0:
			vp_size = vr

	var desired := Vector2(vp_size.x * 0.5 + 70.0, vp_size.y * 0.5 - 76.0)
	if target_node != null and is_instance_valid(target_node) and vp != null:
		var cam := vp.get_camera_3d()
		if cam != null and is_instance_valid(cam):
			var world_anchor := target_node.global_position + Vector3(0.0, 1.32, 0.0)
			if not cam.is_position_behind(world_anchor):
				var projected := cam.unproject_position(world_anchor)
				desired = projected + Vector2(36.0, -72.0)

	position = Vector2(
		clampf(desired.x, 12.0, maxf(12.0, vp_size.x - size.x - 12.0)),
		clampf(desired.y, 12.0, maxf(12.0, vp_size.y - size.y - 12.0))
	)


func _process(delta: float) -> void:
	_update_screen_position()
	var need_redraw := false
	if _full_flash_timer > 0.0:
		_full_flash_timer = maxf(_full_flash_timer - delta, 0.0)
		need_redraw = true
	if _blocked_flash_timer > 0.0:
		_blocked_flash_timer = maxf(_blocked_flash_timer - delta, 0.0)
		need_redraw = true

	var tier := get_stamina_color_tier()
	if tier == "red" or _blocked_flash_timer > 0.0:
		_pulse_time += delta * 8.0
		need_redraw = true
	else:
		_pulse_time += delta * 2.5

	var is_full := current_stamina >= max_stamina - 0.05
	if auto_hide_when_full and is_full and _full_flash_timer <= 0.0 and _blocked_flash_timer <= 0.0:
		modulate.a = move_toward(modulate.a, 0.0, delta * 3.5)
		if modulate.a <= 0.005:
			modulate.a = 0.0
			_set_active(false)
			return
	else:
		_set_active(true)
		if is_full and _full_flash_timer <= 0.0 and _blocked_flash_timer <= 0.0:
			modulate.a = move_toward(modulate.a, 0.86, delta * 4.0)
		else:
			modulate.a = move_toward(modulate.a, 1.0, delta * 10.0)

	var target_r := get_total_ratio()
	if not is_equal_approx(_trail_ratio, target_r):
		if _trail_ratio > target_r:
			_trail_ratio = move_toward(_trail_ratio, target_r, delta * 0.65)
		else:
			_trail_ratio = target_r
		need_redraw = true

	if need_redraw:
		queue_redraw()


func _draw() -> void:
	var ratio := get_total_ratio()
	var tier := get_stamina_color_tier()
	var pulse := 0.5 + 0.5 * sin(_pulse_time)

	var fill_col := Color(0.20, 0.92, 0.48, 0.98)
	var deep_col := Color(0.08, 0.58, 0.28, 0.96)
	var highlight_col := Color(0.80, 1.0, 0.88, 0.92)
	var glow_col := Color(0.24, 0.96, 0.54, 0.24)
	if _blocked_flash_timer > 0.0 or tier == "red":
		var urg := 0.55 + 0.45 * pulse
		fill_col = Color(1.0, 0.18 + 0.14 * urg, 0.18, 0.98)
		deep_col = Color(0.62, 0.06, 0.08, 0.96)
		highlight_col = Color(1.0, 0.72, 0.66, 0.92)
		glow_col = Color(1.0, 0.20, 0.18, 0.26 + 0.12 * urg)
	elif tier == "yellow":
		fill_col = Color(1.0, 0.84, 0.18, 0.98)
		deep_col = Color(0.72, 0.48, 0.06, 0.96)
		highlight_col = Color(1.0, 0.97, 0.74, 0.92)
		glow_col = Color(1.0, 0.84, 0.22, 0.24)
	elif _full_flash_timer > 0.0:
		var fk := _full_flash_timer / 0.42
		fill_col = fill_col.lerp(Color(0.88, 1.0, 0.94, 1.0), fk * 0.75)
		highlight_col = Color(1.0, 1.0, 1.0, 0.98)
		glow_col = Color(0.65, 1.0, 0.85, 0.36 * fk)

	var a_top := deg_to_rad(ANGLE_TOP_DEG)
	var a_bot := deg_to_rad(ANGLE_BOTTOM_DEG)

	# 1) Viền tối mảnh sắc nét + rãnh nền tối gọn kiểu Genshin Impact
	draw_arc(ARC_CENTER, BAR_RADIUS, a_top, a_bot, 24, Color(0.03, 0.04, 0.07, 0.84), BAR_WIDTH + 2.8, true)
	draw_arc(ARC_CENTER, BAR_RADIUS, a_top, a_bot, 24, Color(0.12, 0.14, 0.19, 0.68), BAR_WIDTH, true)

	# 2) Vệt trễ mượt khi vừa Dash tiêu hao nhanh
	if _trail_ratio > ratio + 0.004:
		var a_trail_end := lerpf(a_bot, a_top, _trail_ratio)
		var a_fill_start := lerpf(a_bot, a_top, ratio)
		draw_arc(ARC_CENTER, BAR_RADIUS, a_trail_end, a_fill_start, 24, Color(1.0, 0.96, 0.84, 0.55), BAR_WIDTH - 0.8, true)

	# 3) Thanh thể lực chính mảnh, gọn, sáng rõ theo 3 ngưỡng màu (Xanh / Vàng / Đỏ)
	if ratio > 0.002:
		var a_fill_end := lerpf(a_bot, a_top, ratio)
		draw_arc(ARC_CENTER, BAR_RADIUS, a_fill_end, a_bot, 24, Color(glow_col.r, glow_col.g, glow_col.b, 0.16), BAR_WIDTH + 3.2, true)
		draw_arc(ARC_CENTER, BAR_RADIUS, a_fill_end, a_bot, 24, fill_col, BAR_WIDTH - 0.4, true)
		draw_arc(ARC_CENTER, BAR_RADIUS - 1.1, a_fill_end, a_bot, 24, highlight_col, 1.3, true)


func _draw_arc_with_caps(radius: float, a_from: float, a_to: float, width: float, col: Color) -> void:
	draw_arc(ARC_CENTER, radius, a_from, a_to, 24, col, width, true)
	var cap_r := width * 0.5
	_draw_cap(radius, a_from, cap_r, col)
	_draw_cap(radius, a_to, cap_r, col)


func _draw_cap(radius: float, angle: float, cap_r: float, col: Color) -> void:
	var pt := ARC_CENTER + Vector2(cos(angle), sin(angle)) * radius
	draw_circle(pt, cap_r, col)
