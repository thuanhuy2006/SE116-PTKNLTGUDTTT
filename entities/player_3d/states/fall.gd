extends Foxy3DState

## Đang rơi. Còn coyote time thì vẫn nhảy được; chạm đất → Move / Idle.

func _enter() -> void:
	foxy.animator.play(&"fall")


func _update(_delta: float) -> void:
	if control_ultimate():
		return
	if control_dash():
		return
	if control_jump():
		return
	var moving := control_moving()
	if obj.is_on_floor():
		change_state(fsm.states.move if moving else fsm.states.idle)
