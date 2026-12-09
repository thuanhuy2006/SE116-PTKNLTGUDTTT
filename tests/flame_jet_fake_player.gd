extends CharacterBody3D
## Foxy giả lập cho test lửa phụt: group player, đang cầm Quạt, có forward().

var current_weapon: StringName = &"fan"
var facing := Vector3(0, 0, -1)


func _ready() -> void:
	add_to_group("player")


func forward() -> Vector3:
	return facing
