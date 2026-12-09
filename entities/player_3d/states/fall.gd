extends Foxy3DState

## Đang rơi. Còn coyote time thì vẫn nhảy được; chạm đất → Move / Idle.

## Tỉ lệ thời gian rơi chuẩn để animation rơi đi hết clip rồi giữ pose cuối (0.3 đầu → phần còn lại giữ pose cuối)
@export_range(0.02, 1.0, 0.02) var anim_reach_end_ratio: float = 0.3


func _enter() -> void:
	var fall_duration := maxf(foxy.jump_speed / maxf(foxy.gravity, 0.1), 0.1)
	foxy.animator.play_quick_hold(&"fall", fall_duration * anim_reach_end_ratio, -1.0, true)


func _update(_delta: float) -> void:
	if control_ultimate():
		return
	if control_dash():
		return
	if control_jump():
		return
	var moving := control_moving()
	if not moving:
		foxy.set_sprinting(false)
	if obj.is_on_floor():
		Sfx.play(&"land", -3.5, 0.08)
		change_state(fsm.states.move if moving else fsm.states.idle)
