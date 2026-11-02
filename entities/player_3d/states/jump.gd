extends Foxy3DState

## Đang bay lên sau khi nhảy (BaseCharacter.jump() đặt velocity.y). Hết đà lên → Fall.

func _enter() -> void:
	foxy.animator.play(&"jump", 0.05)


func _update(_delta: float) -> void:
	if control_ultimate():
		return
	if control_dash():
		return
	control_moving()
	if obj.velocity.y <= 0.0:
		change_state(fsm.states.fall)
