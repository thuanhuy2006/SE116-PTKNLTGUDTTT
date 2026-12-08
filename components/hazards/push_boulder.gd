class_name PushBoulder
extends AnimatableBody3D

## Đá tròn đẩy được: quật đuôi (của Foxy hoặc Echo) thì đá lăn 1 ô (2 m) theo hướng ra xa người quật,
## nếu ô đó trống và có nền cùng độ cao. Đá thuộc group "switch_weight" nên đè được công tắc.

@export var step := 2.0

var _moving := false


func _ready() -> void:
	add_to_group("tail_hittable")
	add_to_group("switch_weight")
	sync_to_physics = false


func on_tail_hit(from: Vector3, _from_echo: bool) -> void:
	if _moving:
		return
	var d := global_position - from
	d.y = 0.0
	var dir := Vector3(signf(d.x), 0, 0) if absf(d.x) > absf(d.z) else Vector3(0, 0, signf(d.z))
	if dir == Vector3.ZERO:
		return
	var target := global_position + dir * step
	if not _free(target):
		Sfx.play_3d(&"hit_armor", global_position, -1.5, 0.06, 0.85)
		var t0 := create_tween()
		t0.tween_property(self, "position", position + dir * 0.15, 0.06)
		t0.tween_property(self, "position", position, 0.08)
		return
	_moving = true
	Sfx.play_3d(&"lever_gate", global_position, -1.0, 0.06, 0.88)
	var t := create_tween()
	t.tween_property(self, "global_position", target, 0.35).set_trans(Tween.TRANS_QUAD)
	t.parallel().tween_property(get_node("Visual"), "rotation", get_node("Visual").rotation + Vector3(dir.z, 0, -dir.x) * PI, 0.35)
	t.tween_callback(func(): _moving = false)


func _free(target: Vector3) -> bool:
	var space := get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = Vis.sphere_shape(0.8)
	q.transform = Transform3D(Basis(), target + Vector3(0, 1.0, 0))
	var ex: Array[RID] = [get_rid()]
	ex.append_array(ForestTerrain.query_exclude())
	q.exclude = ex
	q.collision_mask = 1
	for h in space.intersect_shape(q, 4):
		if not (h.collider is Echo) and not h.collider.is_in_group("player"):
			return false
	var ray := PhysicsRayQueryParameters3D.create(target + Vector3(0, 0.5, 0), target + Vector3(0, -0.6, 0))
	ray.exclude = [get_rid()]
	var hit := space.intersect_ray(ray)
	return not hit.is_empty()


static func make(n: String, pos: Vector3) -> PushBoulder:
	var b := PushBoulder.new()
	b.name = n
	b.position = pos
	var vis := Node3D.new()
	vis.name = "Visual"
	vis.position.y = 0.9
	b.add_child(vis)
	Vis.node(vis, "Rock", Vis.sphere(0.9), Vis.mat(Color(0.62, 0.62, 0.66)), Vector3.ZERO)
	Vis.node(vis, "Band", Vis.cyl(0.92, 0.92, 0.2, 10), Vis.mat(Color(0.45, 0.8, 0.9), true), Vector3.ZERO, Vector3(PI / 2, 0, 0))
	Vis.shape(b, Vis.sphere_shape(0.9), Vector3(0, 0.9, 0))
	return b
