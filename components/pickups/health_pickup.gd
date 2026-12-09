class_name HealthPickup
extends Area3D

## Bình máu (GDD 3.9): rơi ra khi đánh quái / chém khúc gỗ. Foxy chạm vào thì hồi `heal_ratio` máu tối đa.
## Tự dựng hình khi chạy (không cần scene riêng): bình đỏ nhỏ xoay, bật lên khi rơi ra.

@export_range(0.0, 1.0) var heal_ratio := 0.25
## Nếu > 0 thì hồi chính xác số máu cố định này thay vì tính theo tỉ lệ `heal_ratio`
@export var flat_heal_amount: int = 0
## Tự biến mất sau bấy nhiêu giây (0 = không biến mất)
@export var lifetime := 20.0

var _t := 0.0
var _vis: Node3D
var _taken := false
var _base_y := 0.0


func _ready() -> void:
	add_to_group("pickup")
	collision_layer = 0
	collision_mask = 1 | 2
	monitorable = false
	var cs := CollisionShape3D.new()
	var s := SphereShape3D.new()
	s.radius = 0.6
	cs.shape = s
	cs.position.y = 0.4
	add_child(cs)
	_vis = Node3D.new()
	add_child(_vis)
	var flask := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.2
	sm.height = 0.4
	sm.radial_segments = 10
	sm.rings = 6
	flask.mesh = sm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1.0, 0.25, 0.35)
	m.emission_enabled = true
	m.emission = Color(1.0, 0.2, 0.3)
	m.emission_energy_multiplier = 0.8
	flask.material_override = m
	_vis.add_child(flask)
	var neck := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.06
	cm.bottom_radius = 0.08
	cm.height = 0.16
	cm.radial_segments = 6
	neck.mesh = cm
	var nm := StandardMaterial3D.new()
	nm.albedo_color = Color(0.85, 0.75, 0.6)
	neck.material_override = nm
	neck.position.y = 0.22
	_vis.add_child(neck)
	_vis.position.y = 0.4
	body_entered.connect(_on_body)
	# Bật lên một chút khi rơi ra rồi rơi xuống đất
	_base_y = _ground_offset()
	var t := create_tween()
	t.tween_property(_vis, "position:y", 1.2, 0.18).set_ease(Tween.EASE_OUT)
	t.tween_property(_vis, "position:y", 0.4 + _base_y, 0.25).set_ease(Tween.EASE_IN)


func _ground_offset() -> float:
	if not is_inside_tree():
		return 0.0
	var from := global_position + Vector3.UP * 0.5
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 4.0, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return (hit.position.y - global_position.y) if not hit.is_empty() else 0.0


func _process(delta: float) -> void:
	_t += delta
	_vis.rotation.y += delta * 2.0
	if lifetime > 0.0 and _t > lifetime:
		queue_free()
	elif lifetime > 0.0 and _t > lifetime - 3.0:
		_vis.visible = int(_t * 8.0) % 2 == 0


func _on_body(b: Node3D) -> void:
	if _taken or not b.is_in_group("player"):
		return
	var h := b.get_node_or_null("Health")
	if h == null:
		return
	_taken = true
	Sfx.play(&"pickup_heal", -1.5, 0.05)
	var amount := flat_heal_amount if flat_heal_amount > 0 else maxi(1, roundi(float(h.max_hp) * heal_ratio))
	h.hp = mini(h.hp + amount, h.max_hp)
	h.changed.emit(h.hp, h.max_hp)
	get_tree().call_group("hud", "heal_feedback", amount)   # số "+N" xanh cạnh thanh máu (HudFeedback)
	var t := create_tween()
	t.tween_property(_vis, "scale", Vector3.ZERO, 0.15)
	t.tween_callback(queue_free)
