extends PlayerState

@export var lunge_speed : float = 6.0
@export var lunge_duration: float = 0.2

var speed : float = 0.0

func _enter() -> void:
	speed = lunge_speed 		#Lưu tốc độ trượt ban đầu
	
	obj.change_animation("attack")
	obj.stop_horizontal()
	
	# Thoát state bằng bộ đếm thời gian (= độ dài animation attack_<hướng>), không phụ thuộc
	# tín hiệu animation_finished: animation thiếu hoặc bị cắt ngang thì Foxy vẫn không bị kẹt.
	var anim_name := "attack_%s" % obj.direction
	timer = obj.anim_player.get_animation(anim_name).length if obj.anim_player.has_animation(anim_name) else 0.4
	_set_hit_enabled(true)
	_strike_objects()


func _exit() -> void:
	_set_hit_enabled(false)
	obj.stop_horizontal()

func _update(delta: float) -> void:
	speed = move_toward(speed, 0.0, lunge_speed / lunge_duration * delta)
	var dir: Vector3 = obj.last_move_dir if obj.last_move_dir != Vector3.ZERO else obj.forward()
	obj.velocity.x = dir.x * speed
	obj.velocity.z = dir.z * speed
	if update_timer(delta):
		change_state(fsm.states.idle if obj.is_on_floor() else fsm.states.fall)

func _set_hit_enabled(on: bool) -> void:
	var shape := obj.get_node_or_null("Direction/HitArea3D/CollisionShape3D") as CollisionShape3D
	if shape:
		shape.set_deferred("disabled", not on)


## Nhát chém tác động lên vật thể giải đố / quái của màn Rừng (group "tail_hittable",
## hàm on_tail_hit(vị_trí_người_đánh, từ_Echo)): rung chuông, quay cối xay, đẩy đá, lật bọ...
## Echo chém cũng có tác dụng nhưng không gây sát thương (from_echo = true).
func _strike_objects() -> void:
	var dir: Vector3 = obj.forward()
	var center: Vector3 = obj.global_position + Vector3(0, 1.0, 0) + dir * 1.0
	var q := PhysicsShapeQueryParameters3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 1.0
	q.shape = sphere
	q.transform = Transform3D(Basis(), center)
	q.exclude = [obj.get_rid()]
	var done := {}
	for hit in obj.get_world_3d().direct_space_state.intersect_shape(q, 16):
		var n: Node = hit.collider
		while n and not n.is_in_group("tail_hittable"):
			n = n.get_parent()
		if n and not done.has(n) and n.has_method("on_tail_hit"):
			done[n] = true
			n.on_tail_hit(obj.global_position, obj.is_in_group("echo"))
