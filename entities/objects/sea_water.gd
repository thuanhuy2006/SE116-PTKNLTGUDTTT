class_name SeaWater
extends MeshInstance3D

## Độ cao nước dâng thêm vào ban đêm (m)
@export var rise_height := 0.7

## Thời gian dâng / hạ (giây). <= 0 thì dùng đúng thời gian chuyển ngày đêm của DayNight.
@export var duration := -1.0


## Các node trong group này được di chuyển theo mực nước, giữ nguyên khoảng cách ban đầu.
@export var float_group: StringName = &"floating"

var day_height := 0.0
var _tween: Tween
var _floaters: Dictionary = {}   # Node3D -> độ lệch y so với mặt nước


func _ready() -> void:
	day_height = position.y
	DayNight.time_changing.connect(_on_time_changing)

	await get_tree().process_frame
	for n in get_tree().get_nodes_in_group(float_group):
		if n is Node3D:
			_floaters[n] = n.global_position.y - global_position.y
	_set_height(_target(DayNight.is_night))


func _target(night: bool) -> float:
	return day_height + (rise_height if night else 0.0)


func _on_time_changing(to_night: bool) -> void:
	_move_to(_target(to_night))


func _move_to(height: float) -> void:
	if _tween:
		_tween.kill()
	var time: float = duration if duration > 0.0 else DayNight.warning_time * 2.0
	_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_method(_set_height, position.y, height, maxf(time, 0.05))


func _set_height(height: float) -> void:
	position.y = height
	for n: Node3D in _floaters:
		if is_instance_valid(n):
			n.global_position.y = global_position.y + _floaters[n]
