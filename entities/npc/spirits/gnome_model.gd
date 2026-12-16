@tool
class_name GnomeModel
extends GlbSpiritModel

## Gnome – tinh linh Đất, cai quản Đầm lầy (map 3). Lá khô rơi chậm quanh người, lơ lửng nặng nề.

func _init() -> void:
	model_path = "res://assets/models/npc/gnome/Gnome_2Sided.glb"
	model_scale = 2.0
	glow = Color(0.86, 0.72, 0.36)
	mote_color = Color(0.78, 0.82, 0.36)
	mote_gravity = -0.3
	bob = Vector2(0.04, 1.1)
