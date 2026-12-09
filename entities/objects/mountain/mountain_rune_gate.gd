class_name MountainRuneGate
extends Node3D

## Cổng Đá Đôi Cổ Ngữ Dwarven (`MountainRuneGate`):
## - Mở trượt hai cánh cửa đá sang hai bên (`DoorLeft`, `DoorRight`) khi các nguồn (`sources`) bật `is_on = true`
##   hoặc khi gọi `open()`. Không dùng DayNight.

signal opened

@export var sources: Array[NodePath] = []
@export var require_all: bool = true
@export var stay_open: bool = true
@export var slide_distance: float = 2.25
@export var announce: bool = true

var is_open: bool = false
## Bí danh của `is_open` cho bộ điều phối 3 Ấn (`MountainSealDirector`).
var revealed: bool:
	get:
		return is_open
var _locked_open: bool = false
var _announced: bool = false
var _age: float = 0.0
var _door_left: Node3D
var _door_right: Node3D
var _tween: Tween


func _ready() -> void:
	_door_left = get_node_or_null("DoorLeft") as Node3D
	_door_right = get_node_or_null("DoorRight") as Node3D


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_age += delta
	var want := _condition()
	if _locked_open:
		want = true
	if want and stay_open:
		_locked_open = true
	if want != is_open:
		_set_open(want)


func _condition() -> bool:
	if sources.is_empty():
		return false
	var states: Array[bool] = []
	for p in sources:
		var n := get_node_or_null(p)
		states.append(n != null and n.get("is_on") == true)
	return states.all(func(s): return s) if require_all else states.any(func(s): return s)


func _set_open(want_open: bool) -> void:
	is_open = want_open
	if want_open and announce and not _announced and _age > 1.0:
		_announced = true
		CameraFocus.show(self, global_position)
	_set_door_colliders_disabled(_door_left, want_open)
	_set_door_colliders_disabled(_door_right, want_open)
	if _tween:
		_tween.kill()
	_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	var lx := -slide_distance if want_open else 0.0
	var rx := slide_distance if want_open else 0.0
	if _door_left != null:
		_tween.tween_property(_door_left, "position:x", lx, 0.65)
	if _door_right != null:
		_tween.tween_property(_door_right, "position:x", rx, 0.65)
	if want_open:
		opened.emit()


func _set_door_colliders_disabled(door_node: Node3D, disabled: bool) -> void:
	if door_node == null:
		return
	var stack: Array[Node] = [door_node]
	while not stack.is_empty():
		var cur: Node = stack.pop_back() as Node
		if cur is CollisionShape3D:
			cur.set_deferred("disabled", disabled)
		for c in cur.get_children():
			stack.append(c)


func open(_announce_flag: bool = false) -> void:
	if _locked_open and is_open:
		return
	_locked_open = true
	if not is_open:
		_set_open(true)


## Mở cửa do bộ điều phối 3 Ấn gọi (cắt cảnh đã lo camera → không tự lia `CameraFocus`).
## `instant` = đặt 2 cánh về vị trí mở ngay, không tween (khôi phục khi vào lại màn).
func reveal(instant: bool) -> void:
	_announced = true
	if not instant:
		open()
		return
	_locked_open = true
	if _tween:
		_tween.kill()
	_tween = null
	var was_open := is_open
	is_open = true
	_set_door_colliders_disabled(_door_left, true)
	_set_door_colliders_disabled(_door_right, true)
	if _door_left != null:
		_door_left.position.x = -slide_distance
	if _door_right != null:
		_door_right.position.x = slide_distance
	if not was_open:
		opened.emit()


func close(_announce_flag: bool = false) -> void:
	if not _locked_open and not is_open:
		return
	_locked_open = false
	if is_open:
		_set_open(false)
