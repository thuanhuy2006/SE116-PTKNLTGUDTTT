@tool
class_name DesertStair
extends Node3D

## Cầu thang đá sa thạch có thể tùy chỉnh thông số trực tiếp trong Inspector hoặc bằng code.
## Gốc tọa độ nằm ở chính giữa đáy bậc dưới cùng (y = 0 -> y = stair_height, đi lên theo hướng -Z).

const DEFAULT_TEXTURE_PATH := "res://assets/textures/desert/sandstone_paving_v3.png"

@export_range(1.0, 30.0, 0.25) var stair_width: float = 6.0:
	set(value):
		stair_width = maxf(value, 0.5)
		_dirty_rebuild()

@export_range(1.0, 40.0, 0.25) var stair_length: float = 5.0:
	set(value):
		stair_length = maxf(value, 0.5)
		_dirty_rebuild()

@export_range(0.4, 20.0, 0.1) var stair_height: float = 2.0:
	set(value):
		stair_height = maxf(value, 0.2)
		_dirty_rebuild()

@export_range(1, 60, 1) var step_count: int = 7:
	set(value):
		step_count = maxi(value, 1)
		_dirty_rebuild()

@export var auto_step_count: bool = false:
	set(value):
		auto_step_count = value
		_dirty_rebuild()

@export var has_rails: bool = true:
	set(value):
		has_rails = value
		_dirty_rebuild()

@export_range(0.1, 1.0, 0.02) var rail_width: float = 0.34:
	set(value):
		rail_width = maxf(value, 0.08)
		_dirty_rebuild()

@export_range(0.15, 1.5, 0.02) var rail_height: float = 0.48:
	set(value):
		rail_height = maxf(value, 0.1)
		_dirty_rebuild()

@export_range(0.0, 1.5, 0.05) var bottom_embed: float = 0.35:
	set(value):
		bottom_embed = maxf(value, 0.0)
		_dirty_rebuild()

@export var body_material: Material:
	set(value):
		body_material = value
		_dirty_rebuild()

@export var cap_material: Material:
	set(value):
		cap_material = value
		_dirty_rebuild()

var _is_ready := false
var _mesh_root: Node3D
var _stair_body: StaticBody3D


func _ready() -> void:
	_is_ready = true
	rebuild()


func _dirty_rebuild() -> void:
	if _is_ready:
		rebuild()


func get_effective_step_count() -> int:
	if auto_step_count:
		return maxi(6, int(round(stair_height / 0.32)))
	return maxi(1, step_count)


func rebuild() -> void:
	# Xóa phần hình học/va chạm cũ trước khi dựng lại theo thông số mới
	for old_name in ["MeshRoot", "StairBody"]:
		var old_node := get_node_or_null(old_name)
		if old_node != null:
			remove_child(old_node)
			old_node.queue_free()

	_mesh_root = Node3D.new()
	_mesh_root.name = "MeshRoot"
	add_child(_mesh_root)

	var mat_body := _resolve_body_material()
	var mat_cap := _resolve_cap_material()

	var steps := get_effective_step_count()
	var step_len := stair_length / float(steps)
	var by := -bottom_embed

	for i in range(steps):
		var frac := float(i + 1) / float(steps)
		var top_y := frac * stair_height
		var col_h := top_y - by
		var z_pos := stair_length * 0.5 - (float(i) + 0.5) * step_len

		var step_mi := MeshInstance3D.new()
		step_mi.name = "Step_%d" % i
		var step_mesh := BoxMesh.new()
		step_mesh.size = Vector3(stair_width, col_h, step_len + 0.08)
		step_mi.mesh = step_mesh
		step_mi.position = Vector3(0.0, by + col_h * 0.5, z_pos)
		step_mi.material_override = mat_body
		_mesh_root.add_child(step_mi)

		var cap_mi := MeshInstance3D.new()
		cap_mi.name = "Cap_%d" % i
		var cap_mesh := BoxMesh.new()
		cap_mesh.size = Vector3(stair_width + 0.16, 0.10, step_len + 0.12)
		cap_mi.mesh = cap_mesh
		cap_mi.position = Vector3(0.0, top_y - 0.05, z_pos)
		cap_mi.material_override = mat_cap
		_mesh_root.add_child(cap_mi)

	var diag_len := sqrt(stair_length * stair_length + stair_height * stair_height)
	var pitch := atan2(stair_height, stair_length)

	if has_rails:
		for side in [-1.0, 1.0]:
			var rail_mi := MeshInstance3D.new()
			rail_mi.name = "RailL" if side < 0.0 else "RailR"
			var rail_mesh := BoxMesh.new()
			rail_mesh.size = Vector3(rail_width, rail_height, diag_len + 0.3)
			rail_mi.mesh = rail_mesh
			rail_mi.position = Vector3(
				side * (stair_width * 0.5 + rail_width * 0.5 - 0.02),
				stair_height * 0.5 + 0.08,
				0.0
			)
			rail_mi.rotation.x = pitch
			rail_mi.material_override = mat_cap
			_mesh_root.add_child(rail_mi)

	# Collider mặt nghiêng mượt giúp nhân vật chạy lên cầu thang không bị khựng bậc
	_stair_body = StaticBody3D.new()
	_stair_body.name = "StairBody"
	_stair_body.collision_layer = 1
	_stair_body.collision_mask = 0
	var ramp_col := CollisionShape3D.new()
	ramp_col.name = "RampCollision"
	var ramp_shape := BoxShape3D.new()
	ramp_shape.size = Vector3(stair_width + 0.4, 0.36, diag_len + 0.25)
	ramp_col.shape = ramp_shape
	ramp_col.position = Vector3(0.0, stair_height * 0.5 - 0.10, 0.0)
	ramp_col.rotation.x = pitch
	_stair_body.add_child(ramp_col)
	add_child(_stair_body)


func _resolve_body_material() -> Material:
	if body_material != null:
		return body_material
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.82, 0.66, 0.44)
	var tex := ResourceLoader.load(DEFAULT_TEXTURE_PATH) as Texture2D
	if tex != null:
		mat.albedo_texture = tex
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3(0.35, 0.35, 0.35)
	mat.roughness = 0.88
	return mat


func _resolve_cap_material() -> Material:
	if cap_material != null:
		return cap_material
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.90, 0.74, 0.50)
	var tex := ResourceLoader.load(DEFAULT_TEXTURE_PATH) as Texture2D
	if tex != null:
		mat.albedo_texture = tex
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3(0.35, 0.35, 0.35)
	mat.roughness = 0.84
	return mat
