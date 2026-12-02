class_name MountainForgeLift
extends Node3D

## Bệ Nâng Bánh Răng Lò Rèn (`MountainForgeLift`):
## - Thang máy đá–sắt Dwarven 2 chiều (`AnimatableBody3D`) nối tầng thấp <-> tầng cao trong hang.
## - Ban đầu khóa theo `sources`; khi mọi nguồn bật `is_on == true` thì sáng đèn cyan và cho phép đi lên/xuống.
## - Có chế độ tự gọi thang (Auto-Summon) khi người chơi đứng ở tầng đối diện với vị trí hiện tại của bệ
##   để đảm bảo không bao giờ bị kẹt ở một tầng.

signal unlocked

@export var sources: Array[NodePath] = []
@export var require_all: bool = true
@export var start_unlocked: bool = false
@export var rise_height: float = 6.0
@export var speed: float = 4.2
@export var deck_size: Vector2 = Vector2(3.3, 3.3)
@export var deck_top_offset: float = 0.42
@export var locked_hint: String = "Bệ Nâng Lò Rèn đang khóa – hoàn thành cơ quan trong nhánh hang để mở!"
@export var announce_camera: bool = true

var is_unlocked: bool = false
var current_height: float = 0.0

var _target_height: float = 0.0
var _ride_dwell: float = 0.0
var _wait_exit_deck: bool = false
var _hint_cd: float = 0.0
var _age: float = 0.0
var _announced: bool = false
var _platform: AnimatableBody3D
var _gear_l: Node3D
var _gear_r: Node3D
var _status_light: OmniLight3D


func _ready() -> void:
	_platform = get_node_or_null("PlatformBody") as AnimatableBody3D
	_gear_l = get_node_or_null("GearPivotL") as Node3D
	_gear_r = get_node_or_null("GearPivotR") as Node3D
	_status_light = get_node_or_null("StatusLight") as OmniLight3D

	if _platform != null:
		_platform.sync_to_physics = true
		_platform.position.y = current_height

	if Engine.is_editor_hint():
		return

	if start_unlocked:
		_set_unlocked(true, true)
	else:
		var sm := get_node_or_null("/root/SaveManager")
		if sm != null and sm.has_method("is_cleared") and bool(sm.call("is_cleared", self)):
			_set_unlocked(true, true)
		else:
			_refresh_light()


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_age += delta
	if _hint_cd > 0.0:
		_hint_cd -= delta

	if not is_unlocked:
		if _check_sources():
			_set_unlocked(true, false)
		elif _has_rider():
			_flash_locked_hint()
		return

	var riding := _has_rider()
	if not riding:
		_wait_exit_deck = false
		_ride_dwell = 0.0
		_check_auto_summon()
	elif not _wait_exit_deck and is_equal_approx(current_height, _target_height):
		_ride_dwell += delta
		if _ride_dwell >= 0.30:
			_ride_dwell = 0.0
			_wait_exit_deck = true
			_target_height = rise_height if current_height < rise_height * 0.5 else 0.0

	var prev_h := current_height
	current_height = move_toward(current_height, _target_height, speed * delta)
	var dh := current_height - prev_h
	if _platform != null:
		_platform.position.y = current_height
	if absf(dh) > 0.0001:
		var rot_step := dh * 1.85
		if _gear_l != null:
			_gear_l.rotation.x += rot_step
		if _gear_r != null:
			_gear_r.rotation.x += rot_step


func _check_sources() -> bool:
	if sources.is_empty():
		return start_unlocked
	var states: Array[bool] = []
	for np in sources:
		var n := get_node_or_null(np)
		states.append(n != null and bool(n.get("is_on")))
	return states.all(func(s): return s) if require_all else states.any(func(s): return s)


func _set_unlocked(val: bool, instant: bool) -> void:
	if is_unlocked == val:
		return
	is_unlocked = val
	_refresh_light()
	if is_unlocked:
		var sm := get_node_or_null("/root/SaveManager")
		if sm != null and sm.has_method("mark_cleared"):
			sm.call("mark_cleared", self)
		if not instant and announce_camera and not _announced and _age > 1.0:
			_announced = true
			CameraFocus.show(self, global_position)
		unlocked.emit()


func _refresh_light() -> void:
	if _status_light == null:
		return
	if is_unlocked:
		_status_light.light_color = Color(0.28, 0.92, 1.0)
		_status_light.light_energy = 2.4
	else:
		_status_light.light_color = Color(1.0, 0.45, 0.14)
		_status_light.light_energy = 0.85


func _has_rider() -> bool:
	if _platform == null or not is_inside_tree() or get_tree() == null:
		return false
	var top_y := _platform.global_position.y + deck_top_offset
	for n in get_tree().get_nodes_in_group("player"):
		var p: Vector3 = (n as Node3D).global_position
		var local_p := to_local(p)
		if absf(local_p.x) <= deck_size.x * 0.5 + 0.15 and absf(local_p.z) <= deck_size.y * 0.5 + 0.15:
			if p.y >= top_y - 0.55 and p.y <= top_y + 1.0:
				return true
	return false


func _check_auto_summon() -> void:
	if not is_inside_tree() or get_tree() == null:
		return
	if not is_equal_approx(current_height, _target_height):
		return
	var ps := get_tree().get_nodes_in_group("player")
	if ps.is_empty():
		return
	var p := ps[0] as Node3D
	var local_p := to_local(p.global_position)
	var horiz := Vector2(local_p.x, local_p.z).length()
	if horiz > 5.4:
		return
	var at_bottom := current_height < rise_height * 0.5
	var bot_y := global_position.y + deck_top_offset
	var top_y := global_position.y + rise_height + deck_top_offset
	if at_bottom and absf(p.global_position.y - top_y) < 1.6:
		_target_height = rise_height
	elif not at_bottom and absf(p.global_position.y - bot_y) < 1.6:
		_target_height = 0.0


func _flash_locked_hint() -> void:
	if _hint_cd <= 0.0 and locked_hint != "" and is_inside_tree() and get_tree() != null:
		_hint_cd = 2.5
		get_tree().call_group("hud", "flash_message", locked_hint, 2.2)


func force_go_to_top() -> void:
	if not is_unlocked:
		return
	_target_height = rise_height


func force_go_to_bottom() -> void:
	if not is_unlocked:
		return
	_target_height = 0.0
