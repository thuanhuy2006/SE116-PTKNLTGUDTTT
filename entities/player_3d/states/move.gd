extends Foxy3DState

## Di chuyển trên mặt đất (clip "Run"). Hết input → Idle, nhảy → Jump, chém → Attack, rời mặt đất → Fall.

## Tốc độ phát clip chạy (clip Run trong Foxy.glb dài 2.5 s / chu kỳ bước)
@export var animation_speed: float = 2.7


func _enter() -> void:
	foxy.animator.play(&"run", -1.0, animation_speed)


func _update(_delta: float) -> void:
	if control_ultimate():
		return
	if control_skill_e():
		return
	if control_attack():
		return
	if control_jump():
		return
	var moving := control_moving()
	if not obj.is_on_floor():
		change_state(fsm.states.fall)
	elif not moving:
		change_state(fsm.states.idle)
