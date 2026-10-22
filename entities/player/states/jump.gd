extends PlayerState

func _enter() -> void:
	obj.change_animation("jump")

func _update(_delta: float):
	if control_dash():
		return
	obj.try_ceiling_correction(_delta)
	control_jump()
	
	if control_wall_cling():
		return
	
	control_moving()
	
	if obj.velocity.y < 0:
		change_state(fsm.states.fall)
