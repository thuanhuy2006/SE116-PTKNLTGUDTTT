@tool
class_name ForestMob
extends CharacterBody3D

## Mob cơ bản hỗ trợ pre-bake Visual preview trong Godot Editor và tránh trùng lặp mô hình lúc runtime.

@export_file("*.glb", "*.tscn") var model_path := ""
@export var model_scale := 1.0
@export var model_offset := Vector3.ZERO
@export var start_active := true

var visual: Node3D


func _ready() -> void:
	if get_node_or_null("Visual") != null:
		var old_vis := get_node_or_null("Visual")
		remove_child(old_vis)
		old_vis.free()

	if model_path != "" and ResourceLoader.exists(model_path):
		var ps := load(model_path) as PackedScene
		if ps:
			var vis := ps.instantiate() as Node3D
			vis.name = "Visual"
			vis.scale = Vector3.ONE * model_scale
			vis.position = model_offset
			add_child(vis)
			visual = vis
