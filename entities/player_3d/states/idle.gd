extends Foxy3DState

## Đứng yên: giảm tốc về 0. Có input → Move, nhảy → Jump, chém → Attack, rời mặt đất → Fall.

func _enter() -> void:
	foxy.set_sprinting(false)
	foxy.animator.play(&"idle")


func _update(delta: float) -> void:
	if control_hold_continuation(delta):
		return
	if control_ultimate():
		return
	if control_skill_e():
		return
	if control_dash():
		return
	if control_attack():
		return
	if control_jump():
		return
	var moving := control_moving()
	if not obj.is_on_floor():
		change_state(fsm.states.fall)
	elif moving:
		change_state(fsm.states.move)
