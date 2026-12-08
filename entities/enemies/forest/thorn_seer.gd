@tool
class_name ForestThornSeer
extends DesertSandLizard

## Mắt Gai (kẻ xâm lấn, 12/2026 – chưa có trong GDD) – Nhỏ · Tầm xa. Con mắt khổng lồ lơ lửng trong vỏ dây leo
## đầy gai. Giữ khoảng cách, nhắm (vệt đỏ mảnh, khóa hướng cuối lúc gồng) rồi bắn một MŨI GAI bay thẳng rất nhanh.
## Foxy áp sát thì trôi lùi lại. Máu ít: lướt qua vệt bắn rồi áp sát chém là hạ.
## Dùng lại khung "giữ khoảng cách + bắn thẳng" của Thằn lằn phun cát (`DesertSandLizard`).


func _init() -> void:
	display_name = "Mắt Gai"
	model_path = "res://assets/models/enemies/forest/thorn_seer/thorn_seer.glb"
	model_scale = 1.0
	size_class = SizeClass.SMALL
	max_hp = 20.0
	damage = 5
	move_speed = 3.0
	turn_speed = 9.0
	attack_range = 8.0
	windup_time = 0.7
	recover_time = 1.2
	detect_radius = 10.0
	leash_radius = 13.0
	patrol_radius = 2.5
	knockback_strength = 6.0
	orb_speed = 13.0
	orb_range = 12.0
	retreat_range = 3.0
	keep_distance = 6.0
	backstep_speed = 6.0


func body_radius() -> float:
	return 0.38

func body_height() -> float:
	return 1.15


func _build_visual() -> void:
	add_part(sphere(0.5), Color(0.9, 0.88, 0.95), Vector3(0, 0.75, 0), Vector3.ONE * 0.55)
	add_part(sphere(0.5), Color(1.0, 0.2, 0.3), Vector3(0, 0.75, 0.2), Vector3.ONE * 0.28, Vector3.ZERO, null, 1.5)
	add_part(cone(0.1, 0.4, 5), Color(0.25, 0.42, 0.3), Vector3(0, 0.35, 0), Vector3.ONE, Vector3(PI, 0, 0))


func _fire() -> void:
	var from := global_position + Vector3.UP * (0.75 * total_scale()) + forward() * 0.5
	var to := _aim + Vector3.UP * 0.6
	var bolt := ThornBolt.new()
	bolt.name = "ThornBolt"
	bolt.owner_enemy = self
	bolt.damage = damage
	bolt.velocity = (to - from).normalized() * orb_speed
	bolt.max_dist = orb_range
	var parent: Node = get_tree().current_scene if get_tree().current_scene else get_parent()
	parent.add_child(bolt)
	bolt.global_position = from


## Mũi gai: bay thẳng như cầu cát (chạm Foxy ≤ 0,6 m thì trừ máu, chạm địa hình / quá tầm thì vỡ) nhưng nhanh hơn.
class ThornBolt:
	extends DesertSandLizard.SandOrb

	func _ready() -> void:
		var holder := Node3D.new()
		add_child(holder)
		if velocity.length_squared() > 0.001:
			var dir := velocity.normalized()
			holder.basis = Basis.looking_at(dir, Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT)
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.0
		cm.bottom_radius = 0.11
		cm.height = 0.75
		cm.radial_segments = 5
		mi.mesh = cm
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(0.85, 0.95, 0.45)
		mi.material_override = m
		mi.rotation.x = -PI / 2.0      # mũi nhọn chĩa theo hướng bay (−Z của holder)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(mi)
		# lớp cha quay `_spin` mỗi khung – mũi gai bay thẳng nên cho nó quay một node rỗng
		_spin = Node3D.new()
		add_child(_spin)

	func _pop() -> void:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(0.8, 0.95, 0.45)
		var mesh := BoxMesh.new()
		mesh.size = Vector3(0.06, 0.06, 0.22)
		var parent := get_parent()
		for i in 5:
			var mi := MeshInstance3D.new()
			mi.mesh = mesh
			mi.material_override = m
			parent.add_child(mi)
			mi.global_position = global_position
			var dir := Vector3(randf_range(-1, 1), randf_range(0.2, 1.0), randf_range(-1, 1)).normalized()
			var t := mi.create_tween().set_parallel()
			t.tween_property(mi, "global_position", global_position + dir * 0.7, 0.22)
			t.tween_property(mi, "scale", Vector3.ZERO, 0.22)
			t.chain().tween_callback(mi.queue_free)
		queue_free()
