extends PlayerState

func _enter() -> void:
	obj.change_animation("fall")

func _update(_delta: float) -> void:
	if control_dash():
		return
	obj.try_ledge_correction(_delta)
	control_jump()
	
	if control_wall_cling():
		return
			
	var is_moving = control_moving()
	if obj.is_on_floor():
		if not is_moving and not control_jump():
			change_state(fsm.states.idle)
