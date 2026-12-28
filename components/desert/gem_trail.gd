class_name GemTrail
extends Node3D

## Chuỗi Ngọc đặt sẵn dẫn đường (28/12/2026): mỗi điểm một viên, đổi theo nguyên liệu của map. `points` = tọa độ so với node, y tự bám đất.

@export var points: PackedVector3Array = []
@export var amount := 1


func _ready() -> void:
	var gem: GDScript = load("res://components/pickups/amber_pickup.gd")
	for i in points.size():
		var g := gem.new() as Area3D
		g.name = "Ngoc_%d" % (i + 1)
		g.set("amount", amount)
		var p := global_position + points[i]
		var y := ForestTerrain.height_any(p.x, p.z)
		g.position = Vector3(points[i].x, (global_position.y if is_nan(y) else y) - global_position.y + 0.1, points[i].z)
		add_child(g)
