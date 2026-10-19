class_name LevelGoal
extends Area3D

## Điểm kết thúc màn (Cổng Rễ).

signal reached

var _done := false


func _ready() -> void:
	add_to_group("level_goal")
	# Player nằm ở physics layer 2 ("player"), nên phải quét layer này
	set_collision_mask_value(2, true)
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node3D) -> void:
	if _done or not body.is_in_group("player"):
		return
	_done = true
	reached.emit()
