extends Foxy3DState

## Đang bay lên sau khi nhảy (BaseCharacter.jump() đặt velocity.y). Hết đà lên → Fall.

## Tỉ lệ thời gian bay lên để animation nhảy đi hết clip rồi giữ pose cuối (0.3 đầu → phần còn lại giữ pose cuối)
@export_range(0.02, 1.0, 0.02) var anim_reach_end_ratio: float = 0.3


func _enter() -> void:
	var jump_duration := maxf(foxy.jump_speed / maxf(foxy.gravity, 0.1), 0.1)
	foxy.animator.play_quick_hold(&"jump", jump_duration * anim_reach_end_ratio, -1.0, true)
	Sfx.play(&"jump", -3.0, 0.06)


func _update(_delta: float) -> void:
	if control_ultimate():
		return
	if control_dash():
		return
	if not control_moving():
		foxy.set_sprinting(false)
	if obj.velocity.y <= 0.0:
		change_state(fsm.states.fall)
