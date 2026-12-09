extends CharacterBody3D
## Foxy giả lập cho test vật thể (chỉ có group player + vũ khí đang cầm).

var current_weapon: StringName = &"Hammer"
var camera_focus_enabled := false


func _ready() -> void:
	add_to_group("player")
