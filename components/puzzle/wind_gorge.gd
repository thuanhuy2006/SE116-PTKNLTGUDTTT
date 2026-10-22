class_name WindGorge
extends Node3D

## Hẻm gió: Echo TĨNH lơ lửng (bên dưới không có gì đỡ) trong vùng hộp `size` bị gió thổi tan ngay.
## Chặn mẹo bắc cầu bằng Echo trên không qua hẻm vực Câu 3 – phải nhờ bệ rễ. Echo động và Echo đứng trên bệ không bị ảnh hưởng.
## Gốc node là TÂM hộp.

@export var size := Vector3(24, 20, 8)

var _msg_cd := 0.0


func _physics_process(delta: float) -> void:
	_msg_cd = maxf(_msg_cd - delta, 0.0)
	for e in get_tree().get_nodes_in_group("echo"):
		var n := e as Node3D
		if n == null or n.is_queued_for_deletion() or int(n.get("mode")) != 0:
			continue
		var lp := to_local(n.global_position)
		if absf(lp.x) > size.x / 2.0 or absf(lp.y) > size.y / 2.0 or absf(lp.z) > size.z / 2.0:
			continue
		if _supported(n):
			continue
		n.hit()
		if _msg_cd <= 0.0:
			_msg_cd = 2.0
			get_tree().call_group("hud", "flash_message", "Gió hẻm vực thổi tan Echo trên không!")


func _supported(n: Node3D) -> bool:
	var q := PhysicsRayQueryParameters3D.create(n.global_position + Vector3(0, 0.3, 0), n.global_position + Vector3(0, -0.5, 0), 1)
	if n is CollisionObject3D:
		q.exclude = [(n as CollisionObject3D).get_rid()]
	return not get_world_3d().direct_space_state.intersect_ray(q).is_empty()
