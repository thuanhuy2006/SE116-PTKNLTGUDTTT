class_name EchoBat
extends Node3D

## Dơi nhiễm (hẻm vực Câu 3): bị bóng hình Echo thu hút. Bay dọc hẻm theo làn `lane_z` ở độ cao `cruise_height`,
## tới gần Echo thì bổ nhào vào nó – chạm được Echo thì Echo tan biến.
## Chạm Foxy trên đường bay: Foxy mất 1 máu, dơi tan. Chết sau 1 viên đạn (HurtArea3D lớp enemy_hurt) hoặc 1 nhát chém.
## Không còn Echo nào thì dơi bay lên rồi biến mất.

@export var speed := 6.0
@export var cruise_height := 6.0
@export var lane_z := 81.0
## Cách Echo (theo phương ngang) dưới khoảng này thì rời làn, lao thẳng vào Echo
@export var dive_distance := 5.0
@export var lifetime := 14.0
@export var contact_radius := 0.9

var _dead := false
var _leaving := false
var _t := 0.0
var _wings: Array[Node3D] = []


func _ready() -> void:
	add_to_group("enemy")
	add_to_group("tail_hittable")
	var hurt := get_node_or_null("HurtArea3D")
	if hurt:
		hurt.hurt.connect(func(_dir: Vector3, _dmg: float): die())
	for n in ["WingL", "WingR"]:
		var w := get_node_or_null(n) as Node3D
		if w:
			_wings.append(w)


func _physics_process(delta: float) -> void:
	if _dead:
		return
	_t += delta
	for i in _wings.size():
		_wings[i].rotation.z = sin(_t * 18.0) * 0.6 * (1.0 if i == 0 else -1.0)
	if _t > lifetime:
		_leaving = true
	var target := _nearest_echo()
	if target == null:
		_leaving = true
	if _leaving:
		global_position += Vector3(0, 4.0, 0) * delta
		scale = scale.lerp(Vector3.ONE * 0.04, 2.0 * delta)
		if scale.x < 0.06:
			queue_free()
		return
	var aim := target.global_position + Vector3(0, 0.9, 0)
	var flat := Vector2(aim.x - global_position.x, aim.z - global_position.z)
	var goal := aim
	if flat.length() > dive_distance:
		goal = Vector3(aim.x, cruise_height + sin(_t * 3.0) * 0.15, lane_z)
	var to := goal - global_position
	if to.length() > 0.01:
		global_position += to.normalized() * minf(speed * delta, to.length())
		var look := Vector3(to.x, 0, to.z)
		if look.length() > 0.01:
			look_at(global_position + look, Vector3.UP)
	# Chạm Echo / Foxy
	if global_position.distance_to(aim) < contact_radius:
		target.hit()
		get_tree().call_group("hud", "flash_message", "Dơi nhiễm đã làm tan Echo!")
		die()
		return
	for p in get_tree().get_nodes_in_group("player"):
		var pn := p as Node3D
		if pn and global_position.distance_to(pn.global_position + Vector3(0, 0.9, 0)) < contact_radius:
			var h = pn.get_node_or_null("Health")
			if h:
				h.damage(1, global_position)
			die()
			return


func _nearest_echo() -> Node3D:
	var best: Node3D = null
	var best_d := INF
	for e in get_tree().get_nodes_in_group("echo"):
		var n := e as Node3D
		if n == null or n.is_queued_for_deletion() or (n.has_method("is_gone") and n.is_gone()):
			continue
		var d := global_position.distance_to(n.global_position)
		if d < best_d:
			best_d = d
			best = n
	return best


## Trúng nhát chém (J) của Foxy hoặc Echo
func on_tail_hit(_from: Vector3, _from_echo: bool) -> void:
	die()


func die() -> void:
	if _dead:
		return
	_dead = true
	var hurt := get_node_or_null("HurtArea3D") as Area3D
	if hurt:
		hurt.set_deferred("monitorable", false)
		var cs := hurt.get_node_or_null("CollisionShape3D") as CollisionShape3D
		if cs:
			cs.set_deferred("disabled", true)
	var t := create_tween()
	t.tween_property(self, "scale", Vector3(1.6, 1.6, 1.6), 0.06)
	t.tween_property(self, "scale", Vector3.ONE * 0.05, 0.14)
	t.tween_callback(queue_free)
