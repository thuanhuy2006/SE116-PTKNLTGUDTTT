class_name MountainFx
extends RefCounted

## Hình báo đòn / hiệu ứng dùng chung của quái Núi.

const CRYSTAL_COLOR := Color(0.5, 0.9, 1.0)
const LAVA_COLOR := Color(1.0, 0.42, 0.1)

static var _crystal_mat: StandardMaterial3D


static func crystal_material() -> StandardMaterial3D:
	if _crystal_mat == null:
		_crystal_mat = StandardMaterial3D.new()
		_crystal_mat.albedo_color = Color(0.32, 0.72, 0.86)
		_crystal_mat.roughness = 0.25
		_crystal_mat.emission_enabled = true
		_crystal_mat.emission = CRYSTAL_COLOR
		_crystal_mat.emission_energy_multiplier = 0.55
	return _crystal_mat


## Nơi gắn đạn / hiệu ứng rời khỏi quái (màn đang chơi; autotest add tay thì cha của quái)
static func fx_parent(e: Node) -> Node:
	var s := e.get_tree().current_scene
	return s if s else e.get_parent()


## Mặt đất dưới `at` (dò từ trên 1,5 m xuống 4 m); không có đất → Vector3.INF
static func ground_at(e: Node3D, at: Vector3) -> Vector3:
	var hit := ray(e, at + Vector3.UP * 1.5, at + Vector3.DOWN * 4.0)
	return hit.position if not hit.is_empty() else Vector3.INF


## Dò địa hình / vách (layer 1) từ `a` tới `b`. Foxy cũng ở layer 1 nên phải bỏ qua, không thì Foxy chắn hết tia.
static func ray(e: Node3D, a: Vector3, b: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b, 1)
	var ex: Array[RID] = []
	for p in e.get_tree().get_nodes_in_group("player"):
		if p is CollisionObject3D:
			ex.append((p as CollisionObject3D).get_rid())
	q.exclude = ex
	return e.get_world_3d().direct_space_state.intersect_ray(q)


## Nhiều vệt đỏ cùng lúc: mỗi góc lệch trong `yaws` (rad, so với hướng nhìn) một vệt dài `length` m, rộng `width` m
## (số đo thật trong màn, không bị nhân theo cỡ quái). `pool` giữ các vệt để dùng lại.
static func show_lanes(e: ForestEnemy, pool: Array[MeshInstance3D], yaws: Array[float], length: float, width: float,
		grow: float, locked: bool, start := 0.6) -> void:
	while pool.size() < yaws.size():
		var lane := MeshInstance3D.new()
		lane.name = "Lane%d" % pool.size()
		lane.mesh = ForestEnemy.box(Vector3(1.0, 0.02, 1.0))
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(1, 0.15, 0.1, 0.35)
		lane.material_override = m
		lane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		lane.top_level = true
		e.add_child(lane)
		pool.append(lane)
	var l := maxf(length * clampf(grow, 0.05, 1.0), 0.05)
	var f := e.forward()
	for i in pool.size():
		var mi := pool[i]
		mi.visible = i < yaws.size()
		if not mi.visible:
			continue
		var d := f.rotated(Vector3.UP, yaws[i])
		mi.global_transform = Transform3D(Basis(Vector3.UP, atan2(d.x, d.z)) * Basis.from_scale(Vector3(width, 1.0, l)),
			e.global_position + d * (start + l * 0.5) + Vector3.UP * 0.07)
		(mi.material_override as StandardMaterial3D).albedo_color.a = 0.7 if locked else 0.38


static func hide_all(pool: Array[MeshInstance3D]) -> void:
	for m in pool:
		if is_instance_valid(m):
			m.visible = false


## Cụm gai pha lê đâm lên ở `at` (mặt đất), cao ~`height` m, đứng `hold` giây rồi lún xuống (chỉ hình, không va chạm)
static func crystal_spike(e: ForestEnemy, at: Vector3, radius: float, height: float, hold := 0.7) -> void:
	var root := Node3D.new()
	root.name = "CrystalSpike"
	fx_parent(e).add_child(root)
	root.global_position = at
	for i in 5:
		var mi := MeshInstance3D.new()
		var h := height * (1.0 if i == 0 else randf_range(0.5, 0.75))
		mi.mesh = ForestEnemy.cone(radius * (0.36 if i == 0 else 0.24), h, 5)
		mi.material_override = crystal_material()
		var a := TAU * i / 4.0 + randf() * 0.5
		var off := Vector3.ZERO if i == 0 else Vector3(cos(a), 0, sin(a)) * radius * 0.55
		mi.position = off + Vector3.UP * h * 0.45
		mi.rotation = Vector3(off.z, 0, -off.x) * 0.55
		root.add_child(mi)
	root.scale = Vector3(0.6, 0.02, 0.6)
	var t := root.create_tween()
	t.tween_property(root, "scale", Vector3.ONE, 0.1).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_interval(hold)
	t.tween_property(root, "scale", Vector3(0.7, 0.02, 0.7), 0.25).set_ease(Tween.EASE_IN)
	t.tween_callback(root.queue_free)
