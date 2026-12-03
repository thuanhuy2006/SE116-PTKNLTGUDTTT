class_name CrystalReflectorPillar
extends StaticBody3D

## Trụ Pha Lê Phản Xạ Tia Sáng (Crystal Reflection Cave Puzzle):
## - Dùng Búa đập vào bệ xoay để xoay trụ pha lê thêm `step_angle_deg` (mặc định 45°).
## - Nếu `is_emitter = true`: Tự hứng tia sáng chiếu qua khe trần hang (kèm ống tia sáng vàng) và phóng tia sáng lam tím về phía trước.
## - Nếu `is_emitter = false`: Chỉ phóng tia phản xạ khi nhận được tia chiếu tới từ trụ pha lê khác.
## - Không phụ thuộc DayNight.

@export var is_emitter: bool = false
@export var beam_angle_deg: float = 0.0
@export var step_angle_deg: float = 45.0
@export var max_length: float = 40.0
@export var beam_height: float = 1.95
@export var require_hammer: bool = true
@export var hint_text: String = "Trụ pha lê rất nặng – dùng Búa để xoay hướng tia sáng!"

var _powered_by_other: float = 0.0
var _hint_cd: float = 0.0
var _visual_yaw_deg: float = 0.0
var _pivot_node: Node3D
var _beam_mesh: MeshInstance3D
var _beam_mat: StandardMaterial3D
var _skylight_mesh: MeshInstance3D
var _pillar_light: OmniLight3D


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	add_to_group("tail_hittable")
	add_to_group("crystal_reflector")
	_pivot_node = get_node_or_null("TurntablePivot") as Node3D

	_beam_mesh = get_node_or_null("BeamMesh") as MeshInstance3D
	if _beam_mesh == null:
		_beam_mesh = MeshInstance3D.new()
		_beam_mesh.name = "BeamMesh"
		var bm := BoxMesh.new()
		bm.size = Vector3(0.22, 0.22, 1.0)
		_beam_mesh.mesh = bm
		_beam_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_beam_mesh)

	_beam_mat = StandardMaterial3D.new()
	_beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_beam_mat.disable_fog = true
	_beam_mat.albedo_color = Color(0.45, 0.88, 1.0, 0.90)
	_beam_mat.emission_enabled = true
	_beam_mat.emission = Color(0.42, 0.84, 1.0)
	_beam_mat.emission_energy_multiplier = 2.0
	_beam_mesh.material_override = _beam_mat

	_setup_pillar_light()
	if is_emitter:
		_setup_skylight_shaft()

	_visual_yaw_deg = beam_angle_deg
	_apply_rotation(true)


func _setup_pillar_light() -> void:
	_pillar_light = get_node_or_null("PillarLight") as OmniLight3D
	if _pillar_light != null:
		return
	_pillar_light = OmniLight3D.new()
	_pillar_light.name = "PillarLight"
	_pillar_light.position = Vector3(0.0, 2.25, 0.0)
	_pillar_light.omni_range = 7.5
	_pillar_light.shadow_enabled = false
	_pillar_light.light_color = Color(0.85, 0.94, 1.0) if is_emitter else Color(0.35, 0.82, 1.0)
	_pillar_light.light_energy = 1.6 if is_emitter else 0.75
	add_child(_pillar_light)


func _setup_skylight_shaft() -> void:
	if get_node_or_null("SkylightShaft") != null:
		return
	_skylight_mesh = MeshInstance3D.new()
	_skylight_mesh.name = "SkylightShaft"
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.45
	cyl.bottom_radius = 1.05
	cyl.height = 9.0
	cyl.radial_segments = 14
	_skylight_mesh.mesh = cyl
	_skylight_mesh.position = Vector3(0.0, 6.45, 0.0)
	_skylight_mesh.rotation_degrees = Vector3.ZERO
	_skylight_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.disable_fog = true
	mat.albedo_color = Color(1.0, 0.90, 0.55, 0.24)
	_skylight_mesh.material_override = mat
	add_child(_skylight_mesh)


func _process(delta: float) -> void:
	if _hint_cd > 0.0:
		_hint_cd -= delta


func can_highlight() -> bool:
	return true


func on_tail_hit(_attacker_pos: Vector3, _from_echo: bool) -> void:
	if require_hammer:
		var ps := get_tree().get_nodes_in_group("player")
		var p: Node3D = ps[0] as Node3D if not ps.is_empty() else null
		if p == null or p.get("current_weapon") != &"Hammer":
			_shake_wrong()
			return
	_visual_yaw_deg += step_angle_deg
	beam_angle_deg = fposmod(beam_angle_deg + step_angle_deg, 360.0)
	_apply_rotation(false)


func receive_relay_beam() -> void:
	_powered_by_other = 0.18


func _apply_rotation(instant: bool) -> void:
	var target_yaw := deg_to_rad(_visual_yaw_deg)
	if _pivot_node != null:
		if instant:
			_pivot_node.rotation.y = target_yaw
		else:
			var tw := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			tw.tween_property(_pivot_node, "rotation:y", target_yaw, 0.22)


func _shake_wrong() -> void:
	if _pivot_node != null:
		var tw := create_tween()
		tw.tween_property(_pivot_node, "position:x", 0.06, 0.04)
		tw.tween_property(_pivot_node, "position:x", -0.06, 0.04)
		tw.tween_property(_pivot_node, "position:x", 0.0, 0.04)
	if _hint_cd <= 0.0:
		_hint_cd = 2.2
		get_tree().call_group("hud", "flash_message", hint_text, 2.0)


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_powered_by_other = maxf(_powered_by_other - delta, 0.0)
	var active := is_emitter or (_powered_by_other > 0.0)

	var yaw := deg_to_rad(beam_angle_deg)
	# Mặt trước trong Godot hướng -Z: xoay +yaw quanh +Y cho hướng (-sin(yaw), 0, -cos(yaw))
	var local_dir := Vector3(-sin(yaw), 0.0, -cos(yaw)).normalized()
	var dir := (global_transform.basis * local_dir).normalized()
	var origin := global_position + Vector3(0.0, beam_height, 0.0)
	var actual_len := 2.2

	if active:
		if _beam_mat != null:
			_beam_mat.albedo_color = Color(0.45, 0.88, 1.0, 0.90)
			_beam_mat.emission_energy_multiplier = 2.0
		var from := origin + dir * 0.85
		var to := origin + dir * max_length

		var space := get_world_3d().direct_space_state
		var q := PhysicsRayQueryParameters3D.create(from, to, 1)
		q.exclude = [get_rid()]
		var hit := space.intersect_ray(q)
		actual_len = max_length
		if not hit.is_empty():
			var hit_pos: Vector3 = hit.position
			actual_len = origin.distance_to(hit_pos)
			var collider: Object = hit.collider
			if collider is Node:
				var node := collider as Node
				if node.has_method("receive_beam"):
					node.call("receive_beam", false)
				elif node.get_parent() and node.get_parent().has_method("receive_beam"):
					node.get_parent().call("receive_beam", false)
				elif node != self and node.has_method("receive_relay_beam"):
					node.call("receive_relay_beam")
				elif node.get_parent() and node.get_parent() != self and node.get_parent().has_method("receive_relay_beam"):
					node.get_parent().call("receive_relay_beam")
	else:
		if _beam_mat != null:
			_beam_mat.albedo_color = Color(0.35, 0.72, 0.95, 0.35)
			_beam_mat.emission_energy_multiplier = 0.6

	if _beam_mesh != null:
		_beam_mesh.visible = actual_len > 0.25
		var mid := origin + dir * (actual_len * 0.5)
		_beam_mesh.global_position = mid
		_beam_mesh.global_rotation = Vector3(0.0, atan2(-dir.x, -dir.z), 0.0)
		_beam_mesh.scale = Vector3(1.0, 1.0, maxf(actual_len, 0.1))
