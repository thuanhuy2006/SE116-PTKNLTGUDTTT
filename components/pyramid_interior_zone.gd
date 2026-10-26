class_name PyramidInteriorZone
extends Area3D

## Vùng không gian bên trong Kim Tự Tháp:
## - Khi Foxy bước vào: ẩn phần mái bậc thang & tường mặt Nam (`roof_shell`) theo kiểu Cutaway
##   để khối đá kim tự tháp không che tầm nhìn, đồng thời tween `Camera3D` của Player gần lại
##   để quan sát rõ nội thất bên trong.
## - Khi Foxy bước ra: hiện lại mái kim tự tháp và trả `Camera3D` về góc nhìn ngoài trời mặc định.

@export var roof_shell_path: NodePath
@export var interior_lights_path: NodePath
@export var indoor_cam_pos := Vector3(0.0, 21.0, 21.0)
@export var indoor_cam_fov := 25.0
@export var transition_duration := 0.45

var _default_cam_pos := Vector3(0.0, 30.0, 30.0)
var _default_cam_fov := 30.0
var _cam_saved := false
var _tween: Tween
var _inside := false


func _ready() -> void:
	collision_layer = 0
	collision_mask = 15
	monitoring = true
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func _on_body_entered(body: Node) -> void:
	if not _is_player(body):
		return
	_set_inside(body, true)


func _on_body_exited(body: Node) -> void:
	if not _is_player(body):
		return
	_set_inside(body, false)


func _is_player(body: Node) -> bool:
	return body != null and (body.is_in_group("player") or body.name == "Player")


func _set_inside(player: Node, enter: bool) -> void:
	if _inside == enter:
		return
	_inside = enter

	var roof := get_node_or_null(roof_shell_path) as Node3D
	if roof != null:
		roof.visible = not enter

	var lights := get_node_or_null(interior_lights_path) as Node3D
	if lights != null:
		lights.visible = true

	var cam := player.get_node_or_null("Camera3D") as Camera3D
	if cam == null:
		return
	if not _cam_saved:
		_default_cam_pos = cam.position
		_default_cam_fov = cam.fov
		_cam_saved = true

	if _tween != null and _tween.is_running():
		_tween.kill()
	_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	var target_pos := indoor_cam_pos if enter else _default_cam_pos
	var target_fov := indoor_cam_fov if enter else _default_cam_fov
	_tween.tween_property(cam, "position", target_pos, transition_duration)
	_tween.tween_property(cam, "fov", target_fov, transition_duration)


func is_player_inside() -> bool:
	return _inside
