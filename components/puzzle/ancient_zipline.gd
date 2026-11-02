class_name AncientZipline
extends Node3D

## Hệ thống Cáp Trượt Cổ Đại (`AncientZipline`):
## Nối từ đỉnh trụ bắt đầu (`global_position + Vector3(0, cable_height, 0)`) tới `end_offset` cục bộ.
## Khi Foxy nhảy chạm vùng bám đầu cáp (`GrabArea`), Foxy bám vào ròng rọc (`Trolley`) và trượt
## với tốc độ `slide_speed` xuống điểm đích. Có thể bấm Space để nhảy rời cáp sớm.

@export var end_offset: Vector3 = Vector3(0.0, -24.0, 72.0)
@export var cable_height: float = 3.8
@export var slide_speed: float = 18.0
@export var require_source: NodePath

var _trolley: Node3D
var _cable_mesh: MeshInstance3D
var _end_pole: Node3D
var _rider: CharacterBody3D = null
var _progress: float = 0.0
var _cooldown: float = 0.0


func _ready() -> void:
	_trolley = get_node_or_null("Trolley") as Node3D
	_cable_mesh = get_node_or_null("CableMesh") as MeshInstance3D
	_end_pole = get_node_or_null("EndPole") as Node3D
	_rebuild_cable_geometry()
	var grab := get_node_or_null("GrabArea") as Area3D
	if grab != null:
		grab.body_entered.connect(_on_grab_body_entered)


func _rebuild_cable_geometry() -> void:
	var p0 := Vector3(0.0, cable_height, 0.0)
	var p1 := end_offset + Vector3(0.0, cable_height, 0.0)
	if _end_pole != null:
		_end_pole.position = end_offset
	if _cable_mesh != null:
		var diff := p1 - p0
		var dist := maxf(diff.length(), 0.5)
		var bm := CylinderMesh.new()
		bm.top_radius = 0.055
		bm.bottom_radius = 0.055
		bm.height = dist
		var cmat := StandardMaterial3D.new()
		cmat.albedo_color = Color(0.88, 0.72, 0.26)
		cmat.metallic = 0.4
		cmat.roughness = 0.5
		bm.material = cmat
		_cable_mesh.mesh = bm
		_cable_mesh.position = (p0 + p1) * 0.5
		var dir := diff.normalized()
		var up := Vector3.FORWARD if absf(dir.dot(Vector3.UP)) > 0.98 else Vector3.UP
		_cable_mesh.basis = Basis.looking_at(dir, up) * Basis(Vector3.RIGHT, PI * 0.5)
	if _trolley != null:
		_trolley.position = p0


func _on_grab_body_entered(b: Node3D) -> void:
	if _cooldown > 0.0 or _rider != null:
		return
	if not require_source.is_empty():
		var src := get_node_or_null(require_source)
		if src != null and not bool(src.get("is_on")):
			return
	if b is CharacterBody3D and (b.is_in_group("player") or b.name == "Player"):
		_rider = b as CharacterBody3D
		_progress = 0.0


func _physics_process(delta: float) -> void:
	_cooldown = maxf(_cooldown - delta, 0.0)
	var p0 := global_position + Vector3(0.0, cable_height, 0.0)
	var p1 := global_position + end_offset + Vector3(0.0, cable_height, 0.0)
	var total_dist := maxf(p0.distance_to(p1), 1.0)

	if _rider != null and is_instance_valid(_rider):
		_progress += (slide_speed * delta) / total_dist
		var cur_cable_pos := p0.lerp(p1, clampf(_progress, 0.0, 1.0))
		if _trolley != null:
			_trolley.global_position = cur_cable_pos
		_rider.global_position = cur_cable_pos + Vector3(0.0, -1.35, 0.0)
		_rider.velocity = Vector3.ZERO

		if _progress > 0.08 and InputMap.has_action("jump") and Input.is_action_just_pressed("jump"):
			_detach_rider(true)
		elif _progress >= 1.0:
			_detach_rider(false)
	else:
		_rider = null
		if _trolley != null:
			_trolley.global_position = _trolley.global_position.lerp(p0, delta * 4.0)


func _detach_rider(jumped: bool) -> void:
	if _rider != null and is_instance_valid(_rider):
		var dir := (end_offset).normalized()
		_rider.velocity = Vector3(dir.x * 6.0, 7.5 if jumped else 2.0, dir.z * 6.0)
	_rider = null
	_cooldown = 1.0
