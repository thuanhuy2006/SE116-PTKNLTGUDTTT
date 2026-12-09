class_name SourceDrivenBridge
extends StaticBody3D

## Cầu gỗ sa mạc nổi từ dưới nước lên khi cơ quan (`unlock_sources`) kích hoạt.
## Dùng cho Bridge_SongNam (bánh xe nước) và Bridge_SongBac_Upper (công tắc đập nước)
## thay thế cho cổng đứng lẻ trên bãi cát trống.

@export var unlock_sources: Array[NodePath] = []
@export var require_all := true
@export var stay_raised := false
@export var submerged_offset: float = -1.35
@export var rise_speed: float = 2.8
@export var raise_message := "Cầu gỗ đã nổi lên nối hai bờ sông!"
## Lần đầu cầu nổi (do cơ quan, không phải lúc vào màn) thì lia camera tới cầu – người chơi thường đang ở xa chỗ cầu
@export var announce_camera := true

var is_raised := false
var is_open := false
var _base_y := 0.0
var _latched := false
var _announced := false
var _cols: Array[CollisionShape3D] = []


func _ready() -> void:
	_base_y = position.y
	for c in get_children():
		if c is CollisionShape3D:
			_cols.append(c as CollisionShape3D)
	if not Engine.is_editor_hint():
		var ok := _sources_satisfied()
		is_raised = ok
		is_open = ok
		_latched = ok and stay_raised
		position.y = _base_y if ok else (_base_y + submerged_offset)
		_set_collisions(ok)


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	var want := _latched or _sources_satisfied()
	if want and stay_raised:
		_latched = true
	if want != is_raised:
		is_raised = want
		is_open = want
		_set_collisions(want)
		if want and not _announced:
			_announced = true
			if raise_message != "":
				get_tree().call_group("hud", "flash_message", raise_message, 3.0)
			if announce_camera:
				CameraFocus.show(self, global_position + Vector3.UP * (-submerged_offset))
	var target_y := _base_y if is_raised else (_base_y + submerged_offset)
	position.y = move_toward(position.y, target_y, rise_speed * delta)


func _sources_satisfied() -> bool:
	if unlock_sources.is_empty():
		return false
	var states: Array[bool] = []
	for p in unlock_sources:
		var n := get_node_or_null(p)
		states.append(n != null and n.get("is_on") == true)
	return states.all(func(s): return s) if require_all else states.any(func(s): return s)


func _set_collisions(enabled: bool) -> void:
	for cs in _cols:
		cs.set_deferred("disabled", not enabled)
