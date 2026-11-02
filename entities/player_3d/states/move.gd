extends Foxy3DState

## Di chuyển trên mặt đất (clip "Run"). Hết input → Idle, nhảy → Jump, chém → Attack, rời mặt đất → Fall.

## Tốc độ phát clip chạy (clip Run trong Foxy.glb dài 2.5 s / chu kỳ bước)
@export var animation_speed: float = 2.7
## Tốc độ phát clip chạy khi cầm quạt (clip Run_fan dài 2.5 s)
@export var fan_animation_speed: float = 2.7
## Tốc độ phát clip chạy khi cầm búa (chậm hơn tạo cảm giác nặng nề)
@export var hammer_animation_speed: float = 1.8


func _enter() -> void:
	var spd := animation_speed
	if foxy.current_weapon == Foxy3D.WEAPON_HAMMER:
		spd = hammer_animation_speed
	elif foxy.current_weapon == Foxy3D.WEAPON_FAN:
		spd = fan_animation_speed
	foxy.animator.play(&"run", -1.0, spd)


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
	elif not moving:
		change_state(fsm.states.idle)
