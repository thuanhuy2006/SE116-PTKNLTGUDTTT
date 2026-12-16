@tool
class_name IgnisModel
extends GlbSpiritModel

## Ignis – tinh linh Lửa của Núi (chim lửa). Chỉ hiện ở cảnh kết: tái sinh thành chim non nên model nhỏ.

func _init() -> void:
	model_path = "res://assets/models/npc/iris/Iris_Rigged_2Sided.glb"
	model_scale = 1.0
	glow = Color(1.0, 0.5, 0.16)
	mote_color = Color(1.0, 0.66, 0.25)
	mote_gravity = 0.5
	bob = Vector2(0.1, 2.4)
	loop_clip = "Idle"
