class_name SolarMirror
extends StaticBody3D

## Gương Phản Chiếu Nhật Nguyệt (Solar / Lunar Mirror):
## - Quất đuôi (J - group "tail_hittable") để xoay gương thêm `step_angle_deg` (mặc định 45°).
## - Nếu `is_emitter = true`: Gương tự hứng ánh sáng bầu trời và phát tia sáng theo hướng xoay.
## - Nếu `is_emitter = false`: Gương chỉ phát tia sáng khi nhận được tia chiếu tới từ một `SolarMirror` khác.
## - Tia sáng truyền tới `SolarMirror` kế tiếp hoặc kích hoạt `LightObelisk`.

@export var is_emitter: bool = true
@export var beam_angle_deg: float = 0.0
@export var step_angle_deg: float = 45.0
@export var max_length: float = 32.0
@export var beam_height: float = 1.45

var _powered_by_other: float = 0.0
var _frame_node: Node3D
var _beam_mesh: MeshInstance3D
var _beam_mat: StandardMaterial3D


func _ready() -> void:
	add_to_group("tail_hittable")
	add_to_group("solar_mirror")
	_frame_node = get_node_or_null("Visual/MirrorFrame") as Node3D
	_beam_mesh = get_node_or_null("BeamMesh") as MeshInstance3D
	if _beam_mesh == null:
		_beam_mesh = MeshInstance3D.new()
		_beam_mesh.name = "BeamMesh"
		var bm := BoxMesh.new()
		bm.size = Vector3(0.22, 0.22, 1.0)
		_beam_mesh.mesh = bm
		add_child(_beam_mesh)
	_beam_mat = StandardMaterial3D.new()
	_beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_beam_mesh.material_override = _beam_mat
	_apply_mirror_rotation(true)


func on_tail_hit(_attacker_pos: Vector3, _from_echo: bool) -> void:
	beam_angle_deg = fposmod(beam_angle_deg + step_angle_deg, 360.0)
	_apply_mirror_rotation(false)


func receive_relay_beam() -> void:
	_powered_by_other = 0.15


func _apply_mirror_rotation(instant: bool) -> void:
	var target_yaw := deg_to_rad(beam_angle_deg)
	if _frame_node != null:
		if instant:
			_frame_node.rotation.y = target_yaw
		else:
			var tw := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			tw.tween_property(_frame_node, "rotation:y", target_yaw, 0.18)


func _physics_process(delta: float) -> void:
	_powered_by_other = maxf(_powered_by_other - delta, 0.0)
	var active := is_emitter or (_powered_by_other > 0.0)
	if not active:
		if _beam_mesh != null:
			_beam_mesh.visible = false
		return

	var dn: Node = get_node_or_null("/root/DayNight") if is_inside_tree() else null
	var is_night: bool = bool(dn.get("is_night")) if dn != null else false
	var col := Color(0.35, 0.82, 1.0, 0.78) if is_night else Color(1.0, 0.86, 0.25, 0.82)
	if _beam_mat != null:
		_beam_mat.albedo_color = col

	var yaw := deg_to_rad(beam_angle_deg)
	var dir := Vector3(sin(yaw), 0.0, cos(yaw)).normalized()
	var origin := global_position + Vector3(0.0, beam_height, 0.0)
	var from := origin + dir * 0.65
	var to := origin + dir * max_length

	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.exclude = [get_rid()]
	var hit := space.intersect_ray(q)
	var actual_len := max_length
	if not hit.is_empty():
		var hit_pos: Vector3 = hit.position
		actual_len = origin.distance_to(hit_pos)
		var collider: Object = hit.collider
		if collider is Node:
			var node := collider as Node
			if node.has_method("receive_beam"):
				node.call("receive_beam", is_night)
			elif node.get_parent() and node.get_parent().has_method("receive_beam"):
				node.get_parent().call("receive_beam", is_night)
			elif node != self and node.has_method("receive_relay_beam"):
				node.call("receive_relay_beam")

	if _beam_mesh != null:
		_beam_mesh.visible = actual_len > 0.2
		var mid := origin + dir * (actual_len * 0.5)
		_beam_mesh.global_position = mid
		_beam_mesh.global_rotation = Vector3(0.0, yaw, 0.0)
		_beam_mesh.scale = Vector3(1.0, 1.0, maxf(actual_len, 0.1))
