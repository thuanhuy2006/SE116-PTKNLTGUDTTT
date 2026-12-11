@tool
class_name RootTunnelExit
extends Node3D

## Hốc rễ phía ra của hầm rễ (RootTunnel) – chỉ hình. Foxy đi hầm rễ ra ở đây (vị trí node + 0,3 m).

@export var mouth_radius := 1.4


func _ready() -> void:
	for c in get_children():
		if c.name.begins_with("RootArc") or c.name.begins_with("Arch") or c.name == "Hole":
			c.free()
	RootTunnel.build_exit(self, mouth_radius)
