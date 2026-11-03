class_name Checkpoint
extends Area3D

signal reached(checkpoint: Checkpoint)

## Mesh đổi màu khi được kích hoạt (không bắt buộc)
@export var stone: MeshInstance3D
@export var active_color := Color(0.4, 1.0, 0.6)
## Điểm hồi sinh (Marker3D con, đặt cạnh trụ). Không gán thì hồi sinh tại gốc node + 0,5 m
@export var respawn_marker: Node3D

var activated := false


func _ready() -> void:
	add_to_group("checkpoint")
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node3D) -> void:
	if activated or not body.is_in_group("player"):
		return
	activated = true
	if stone and stone.mesh and stone.mesh.material is StandardMaterial3D:
		var mat := (stone.mesh.material as StandardMaterial3D).duplicate() as StandardMaterial3D
		mat.albedo_color = active_color
		mat.emission_enabled = true
		mat.emission = active_color
		stone.material_override = mat
	reached.emit(self)


func get_respawn_position() -> Vector3:
	if respawn_marker:
		return respawn_marker.global_position
	return global_position + Vector3(0, 0.5, 0)
