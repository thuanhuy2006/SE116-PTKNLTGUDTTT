class_name Bell
extends StaticBody3D

## Chuông gỗ: quật đuôi (Foxy hoặc Echo) để rung.

signal rung(bell: Bell)

@export var bell_mesh: MeshInstance3D
@export var color := Color(0.85, 0.65, 0.3)

var _mat: StandardMaterial3D


func _ready() -> void:
	add_to_group("tail_hittable")
	_mat = StandardMaterial3D.new()
	_mat.albedo_color = color
	if bell_mesh:
		bell_mesh.material_override = _mat


func on_tail_hit(_from: Vector3, _from_echo: bool) -> void:
	Sfx.play_3d(&"pickup_material", global_position, 0.5, 0.04, 0.92)
	rung.emit(self)
	flash(Color(1, 1, 0.6))


func flash(c: Color) -> void:
	if not bell_mesh:
		return
	_mat.emission_enabled = true
	_mat.emission = c
	var t := create_tween()
	t.tween_property(bell_mesh, "rotation:z", 0.4, 0.08)
	t.tween_property(bell_mesh, "rotation:z", -0.3, 0.12)
	t.tween_property(bell_mesh, "rotation:z", 0.0, 0.15)
	t.tween_callback(func(): _mat.emission_enabled = false)
