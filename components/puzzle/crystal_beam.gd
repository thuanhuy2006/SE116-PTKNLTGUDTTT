class_name CrystalBeam
extends Node3D

## Tinh thể ngoài hành tinh: ban đêm bắn tia theo hướng -Z cục bộ (forward) của node.
## Tia bị chặn bởi vật rắn đầu tiên (vách, Echo...). Foxy đứng trong tia thì mất máu.
## Tia rộng `width`, dùng 3 tia dò để Echo đứng lệch vẫn chặn được.

@export var length := 16.0
@export var width := 2.0
@export var beam_height := 1.0
@export var night_only := true
@export var beam_mesh: MeshInstance3D
## Hướng đẩy Foxy khi trúng tia (Vector3.ZERO = đẩy ra xa tinh thể). Dùng để hất Foxy ra xa cổng.
@export var push_dir := Vector3.ZERO

var is_active := false
var _cur_len := 0.0


func _physics_process(_delta: float) -> void:
	is_active = DayNight.is_night if night_only else true
	if not is_active:
		_cur_len = 0.0
		_update_mesh()
		return
	var fwd := -global_transform.basis.z.normalized()
	var side := global_transform.basis.x.normalized()
	var origin := global_position + Vector3(0, beam_height, 0)
	var space := get_world_3d().direct_space_state
	var exclude: Array[RID] = []
	for p in get_tree().get_nodes_in_group("player"):
		exclude.append(p.get_rid())
	var best := length
	for off in [-width * 0.35, 0.0, width * 0.35]:
		var from: Vector3 = origin + side * off + fwd * 0.6
		var q := PhysicsRayQueryParameters3D.create(from, from + fwd * length)
		q.exclude = exclude
		var hit := space.intersect_ray(q)
		if hit:
			best = minf(best, from.distance_to(hit.position) + 0.6)
	_cur_len = best
	_update_mesh()
	for p in get_tree().get_nodes_in_group("player"):
		var local: Vector3 = global_transform.affine_inverse() * (p.global_position + Vector3(0, 1, 0))
		if absf(local.x) < width / 2.0 and -local.z > 0.0 and -local.z < length and absf(local.y - beam_height) < 1.4 \
				and not _shadowed(space, origin, fwd, side, local, exclude):
			var health = p.get_node_or_null("Health")
			if health:
				if push_dir != Vector3.ZERO:
					health.damage(1, p.global_position - push_dir.normalized())
				else:
					health.damage(1, global_position + side * local.x)


## Foxy có đứng trong "bóng" của vật chắn (Echo, vách...) không: dò 3 tia từ tinh thể tới chỗ Foxy
func _shadowed(space: PhysicsDirectSpaceState3D, origin: Vector3, fwd: Vector3, side: Vector3, local: Vector3, exclude: Array[RID]) -> bool:
	var dist := -local.z
	for off in [-0.35, 0.0, 0.35]:
		var from: Vector3 = origin + side * (local.x + off) + fwd * 0.6
		var q := PhysicsRayQueryParameters3D.create(from, origin + side * (local.x + off) + fwd * maxf(dist - 0.6, 0.7))
		q.exclude = exclude
		if not space.intersect_ray(q).is_empty():
			return true
	return false


func _update_mesh() -> void:
	if not beam_mesh:
		return
	beam_mesh.visible = _cur_len > 0.1
	beam_mesh.scale = Vector3(1, 1, maxf(_cur_len, 0.01))
	beam_mesh.position = Vector3(0, beam_height, -_cur_len / 2.0)
