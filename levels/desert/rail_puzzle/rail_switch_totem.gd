class_name RailSwitchTotem
extends StaticBody3D

## Công tắc xoay đường ray cục bộ cho mỗi bàn câu đố Rail Puzzle (tách khỏi chu kỳ Ngày/Đêm toàn map).
## Người chơi lại gần bấm [T] (interact) hoặc đánh trúng để đảo chiều các cụm ray chuyển mạch.

signal toggled(is_orange: bool)

@export var interact_radius: float = 3.2
## Trụ số mấy của bàn (0 = trụ 1, 1 = trụ 2 – RailLayout.totem2_cell): mỗi trụ đổi cụm ray riêng
@export var switch_index := 0
var interact_range: float = 3.2

var _cooldown: float = 0.0
var _target_yaw_deg: float = 0.0
var _spin_tween: Tween
var _scale_tween: Tween
var _visual: Node3D
var _light: OmniLight3D


func _ready() -> void:
	add_to_group(&"tail_hittable")
	add_to_group(&"rail_switch")
	if not is_in_group(&"no_gun_auto_aim"):
		add_to_group(&"no_gun_auto_aim")

	_visual = get_node_or_null("Visual") as Node3D
	_light = get_node_or_null("OmniLight3D") as OmniLight3D

	var parent := get_parent()
	var mgr := parent.get_node_or_null("RailManager") if parent != null else null
	if mgr != null:
		var is_orange := bool(mgr.call(&"get_mode", switch_index)) if mgr.has_method(&"get_mode") else bool(mgr.get(&"is_orange_mode"))
		var inactive_col: Color = mgr.call(&"get_inactive_color") if mgr.has_method(&"get_inactive_color") else Color(0.76, 0.22, 0.96)
		sync_visual(is_orange, inactive_col)
	else:
		sync_visual(false, Color(0.76, 0.22, 0.96))


func _process(delta: float) -> void:
	if _cooldown > 0.0:
		_cooldown = maxf(_cooldown - delta, 0.0)


func _unhandled_input(event: InputEvent) -> void:
	if _cooldown > 0.0:
		return
	if InputMap.has_action(&"interact") and event.is_action_pressed(&"interact") and _is_player_near():
		_trigger_switch()


func on_tail_hit(_attacker_pos: Vector3, _from_echo: bool = false) -> void:
	if _cooldown > 0.0:
		return
	_trigger_switch()


func sync_visual(is_orange: bool, inactive_color: Color) -> void:
	if _light != null:
		_light.light_color = Color(1.0, 0.58, 0.14) if is_orange else inactive_color
		_light.light_energy = 2.4


func _trigger_switch() -> void:
	var parent := get_parent()
	var ball := parent.get_node_or_null("PuzzleBall") if parent != null else null
	if ball != null and bool(ball.get(&"is_rolling")):
		return

	_cooldown = 0.35
	var mgr := parent.get_node_or_null("RailManager") if parent != null else null
	var is_orange: bool = false
	if parent != null and parent.has_method(&"toggle_rail_switch"):
		is_orange = bool(parent.call(&"toggle_rail_switch", true, switch_index))
	elif mgr != null and mgr.has_method(&"toggle_rail_mode_idx"):
		is_orange = bool(mgr.call(&"toggle_rail_mode_idx", switch_index, true))

	var inactive_col: Color = mgr.call(&"get_inactive_color") if (mgr != null and mgr.has_method(&"get_inactive_color")) else Color(0.76, 0.22, 0.96)
	var mode_name: String = String(mgr.call(&"get_inactive_mode_name")) if (mgr != null and mgr.has_method(&"get_inactive_mode_name")) else "Ray TÍM"
	sync_visual(is_orange, inactive_col)
	toggled.emit(is_orange)

	if _visual != null and is_inside_tree():
		_target_yaw_deg += 180.0
		if _spin_tween != null and _spin_tween.is_valid():
			_spin_tween.kill()
		_spin_tween = create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_spin_tween.tween_property(_visual, "rotation_degrees:y", _target_yaw_deg, 0.28)

		if _scale_tween != null and _scale_tween.is_valid():
			_scale_tween.kill()
		_visual.scale = Vector3.ONE * 1.14
		_scale_tween = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_scale_tween.tween_property(_visual, "scale", Vector3.ONE, 0.26)

	if is_inside_tree():
		var msg := "Đã xoay đường ray → Ray CAM" if is_orange else ("Đã xoay đường ray → %s" % mode_name)
		get_tree().call_group(&"hud", &"flash_message", msg, 2.2)


func _is_player_near() -> bool:
	if not is_inside_tree():
		return false
	for p in get_tree().get_nodes_in_group(&"player"):
		if p is Node3D and global_position.distance_to((p as Node3D).global_position) <= interact_radius:
			return true
	return false
