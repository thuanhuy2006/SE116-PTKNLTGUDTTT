class_name PlayerState
extends FSMState

func _enter() -> void:
	pass

func _exit() -> void:
	pass

func _update(_delta: float) -> void:
	pass

func input_dir() -> Vector3:
	var i := get_movement_input()
	return Vector3(i.x, 0.0, i.y)

func get_movement_input() -> Vector2:
	if obj != null and obj.has_method("get_movement_input"):
		return obj.get_movement_input()
	return Input.get_vector("left", "right", "up", "down")

func is_action_pressed(action_name: String) -> bool:
	if obj != null and obj.has_method("is_action_just_pressed"):
		return obj.is_action_just_pressed(action_name)
	return Input.is_action_just_pressed(action_name)

#Control moving and changing state to run
#Return true if moving
func control_moving() -> bool:
	if obj.knockback_timer > 0.0:
		return false              # đang bị đẩy lùi: giữ nguyên vận tốc
	var input: Vector2 = get_movement_input()	
	#speed_up()
	
	var is_moving: bool = input.length() > 0.1
	if is_moving:
		obj.change_direction(BaseCharacter.direction_from_input(input))
		obj.last_move_dir = Vector3(input.x, 0.0, input.y).normalized()
		obj.velocity.x = obj.movement_speed * input.x
		obj.velocity.z = obj.movement_speed * input.y
		if obj.is_on_floor():
			change_state(fsm.states.run)
		return true
	else:
		obj.stop_horizontal()
	return false

func control_jump() -> bool:
	if obj.jump_buffer_timer <= 0.0:
		return false
	
	if obj.coyote_timer > 0.0:
		obj.jump()                        # nhảy từ đất / coyote
	elif obj.wall_coyote_timer > 0.0:
		obj.wall_jump(obj.last_wall_normal)
	else:
		return false

	change_state(fsm.states.jump)
	return true
	
func control_wall_cling() -> bool:
	if obj.is_on_floor() or obj.velocity.y > 0.0 or obj.wall_jump_lock > 0.0:
		return false
	
	var wall_normal: Vector3 = obj.get_climbable_wall_normal()
	if wall_normal == Vector3.ZERO:
		return false
		
	wall_normal.y = 0
	if input_dir().dot(-wall_normal.normalized()) < 0.5:
		return false 

	change_state(fsm.states.wallcling)
	return true
	
func move_by_input(speed_scale: float = 1.0) -> bool:
	if obj.knockback_timer > 0.0:
		return false
	var input: Vector2 = get_movement_input()
	if input.length() <= 0.1:
		obj.stop_horizontal()
		return false
	obj.change_direction(BaseCharacter.direction_from_input(input))
	obj.last_move_dir = Vector3(input.x, 0.0, input.y).normalized()
	obj.velocity.x = obj.movement_speed * speed_scale * input.x
	obj.velocity.z = obj.movement_speed * speed_scale * input.y
	return true
#Control attack
#Return true if attacking
func control_attack() -> bool:
	#If the "attack" key is pressed, switch to state Attack and return true
	if is_action_pressed("attack"):
		change_state(fsm.states.attack)
		return true
	if is_action_pressed("attack2"):
		change_state(fsm.states.attack2)
		return true
	return false

func take_damage(damage: int = 1) -> void:
	obj.take_damage(damage)
	# Chỉ chuyển state khi state đó đã được tạo (Hurt / Dead chưa có trong player.tscn)
	var next: String = "dead" if obj.health <= 0 else "hurt"
	if fsm.states.has(next):
		change_state(fsm.states[next])


## Bấm lướt (action "dash"): lướt nếu còn lượt. Trả về true nếu bắt đầu lướt.
func control_dash() -> bool:
	if not fsm.states.has("dash") or not is_action_pressed("dash"):
		return false
	if obj.knockback_timer > 0.0 or not obj.can_dash():
		return false
	obj.consume_dash()
	change_state(fsm.states.dash)
	return true
