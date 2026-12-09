class_name MountainMinecartPuzzle
extends Node3D

## Xe Goòng Đập Búa trên Ray (`MountainMinecartPuzzle`):
## - Đập Búa vào mặt sau xe -> xe phóng dọc ray về phía `-Z` cục bộ tới `EndDock` (`travel_distance`).
## - Nếu `blocker_nodes` có bất kỳ node nào chưa `is_on == true` (đá nứt trên ray hoặc cầu bản lề chưa hạ),
##   xe lao tới giữa ray rồi khựng bật lùi lại và hiện `blocked_hint`.
## - Khi khớp vào `EndDock`: đặt `is_on = true`, lưu `SaveManager`, phát `docked`.

signal docked

@export var required_weapon: StringName = &"Hammer"
@export var travel_distance: float = 8.0
@export var launch_speed: float = 15.0
@export var blocker_nodes: Array[NodePath] = []
@export var announce_camera: bool = false
@export var hint_text: String = "Đập Búa vào đuôi xe goòng để phóng dọc ray!"
@export var blocked_hint: String = "Đường ray đang bị chặn – dọn đá nứt hoặc hạ cầu ray trước!"

var is_on: bool = false
var _moving: bool = false
var _hint_cd: float = 0.0
var _rail: Node3D
var _cart_pivot: Node3D
var _cart_body: Node3D
var _end_dock: Node3D
var _dock_light: OmniLight3D


func _ready() -> void:
	_rail = get_node_or_null("RailTrack") as Node3D
	_cart_pivot = get_node_or_null("CartPivot") as Node3D
	_cart_body = get_node_or_null("CartPivot/CartHitBody") as Node3D
	_end_dock = get_node_or_null("EndDock") as Node3D
	_dock_light = get_node_or_null("EndDock/DockLight") as OmniLight3D

	_layout_track_parts()

	if Engine.is_editor_hint():
		return

	var sm := get_node_or_null("/root/SaveManager")
	if sm != null and sm.has_method("is_cleared") and bool(sm.call("is_cleared", self)):
		_apply_docked(true)


func _layout_track_parts() -> void:
	if _rail != null:
		var track_len := maxf(travel_distance + 2.6, 4.0)
		_rail.position.z = -travel_distance * 0.5
		_rail.scale.z = track_len / 10.0
	if _end_dock != null:
		_end_dock.position.z = -travel_distance - 0.85


func _process(delta: float) -> void:
	if _hint_cd > 0.0:
		_hint_cd -= delta


func can_highlight_part(_part_id: StringName) -> bool:
	return not is_on and not _moving


func on_part_hammer_wave_hit(part_id: StringName, from: Vector3, _source_kind: StringName) -> void:
	on_part_hit(part_id, from, false)


func on_part_hit(_part_id: StringName, _from: Vector3, _from_echo: bool) -> void:
	if is_on or _moving:
		return
	var p := _find_player()
	if p == null or p.get("current_weapon") != required_weapon:
		_shake_wrong(hint_text)
		return
	_try_launch()


func _has_active_blocker() -> bool:
	for np in blocker_nodes:
		var b := get_node_or_null(np)
		if b != null and not bool(b.get("is_on")):
			return true
	return false


func _try_launch() -> void:
	if _cart_pivot == null:
		return
	_moving = true
	if _has_active_blocker():
		var stop_dist := clampf(travel_distance * 0.42, 1.8, 3.8)
		var t_go := stop_dist / maxf(launch_speed, 4.0)
		var tw := create_tween()
		tw.tween_property(_cart_pivot, "position:z", -stop_dist, t_go).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(_cart_pivot, "position:x", 0.09, 0.04)
		tw.tween_property(_cart_pivot, "position:x", -0.09, 0.04)
		tw.tween_property(_cart_pivot, "position:x", 0.0, 0.04)
		tw.tween_property(_cart_pivot, "position:z", 0.0, t_go * 1.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
		tw.tween_callback(func():
			_moving = false
			_flash_hint(blocked_hint)
		)
		return

	var t_full := travel_distance / maxf(launch_speed, 4.0)
	var tw2 := create_tween()
	tw2.tween_property(_cart_pivot, "position:z", -travel_distance, t_full).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw2.tween_callback(_on_reached_dock)


func _on_reached_dock() -> void:
	_moving = false
	_apply_docked(false)
	var sm := get_node_or_null("/root/SaveManager")
	if sm != null and sm.has_method("mark_cleared"):
		sm.call("mark_cleared", self)
	if is_inside_tree() and get_tree() != null:
		get_tree().call_group("hud", "flash_message", "Xe goòng đã khóa chốt ray!", 2.2)
	if announce_camera and _end_dock != null:
		CameraFocus.show(self, _end_dock.global_position)
	docked.emit()


func _apply_docked(instant: bool) -> void:
	is_on = true
	if _cart_pivot != null:
		_cart_pivot.position.z = -travel_distance
	if _cart_body != null:
		_cart_body.remove_from_group("tail_hittable")
		_cart_body.remove_from_group("weapon_obstacle")
	if _dock_light != null:
		_dock_light.light_color = Color(0.28, 0.92, 1.0)
		_dock_light.light_energy = 2.6
	if not instant and _end_dock != null:
		var tw := create_tween()
		tw.tween_property(_end_dock, "scale", Vector3(1.06, 0.94, 1.06), 0.07)
		tw.tween_property(_end_dock, "scale", Vector3.ONE, 0.14).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)


func _shake_wrong(msg: String) -> void:
	if _cart_pivot != null:
		var tw := create_tween()
		tw.tween_property(_cart_pivot, "position:x", 0.06, 0.04)
		tw.tween_property(_cart_pivot, "position:x", -0.06, 0.04)
		tw.tween_property(_cart_pivot, "position:x", 0.0, 0.04)
	_flash_hint(msg)


func _flash_hint(msg: String) -> void:
	if _hint_cd <= 0.0 and msg != "" and is_inside_tree() and get_tree() != null:
		_hint_cd = 2.2
		get_tree().call_group("hud", "flash_message", msg, 2.2)


func _find_player() -> Node3D:
	if not is_inside_tree() or get_tree() == null:
		return null
	var ps := get_tree().get_nodes_in_group("player")
	return ps[0] as Node3D if not ps.is_empty() else null
