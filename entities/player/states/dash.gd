extends PlayerState

## Lướt (action "dash"): lao nhanh theo hướng đang nhập (không nhập thì theo hướng đang nhìn),
## không chịu trọng lực trong lúc lướt. Trên không chỉ lướt được 1 lần, chạm đất (kể cả đứng trên Echo)
## thì hồi lại. Echo động phát lại cú lướt đã ghi.

var _dir := Vector3.ZERO
var _t := 0.0
var _ghost_t := 0.0


func _enter() -> void:
	obj.change_animation("run")
	var i := input_dir()
	if i.length() > 0.1:
		_dir = i.normalized()
		obj.change_direction(BaseCharacter.direction_from_input(Vector2(i.x, i.z)))
	else:
		_dir = obj.facing_vector()
	_t = obj.dash_time
	_ghost_t = 0.0
	obj.ignore_gravity = true
	obj.velocity = _dir * obj.dash_speed


func _exit() -> void:
	obj.ignore_gravity = false
	obj.velocity.x = _dir.x * obj.movement_speed
	obj.velocity.z = _dir.z * obj.movement_speed
	obj.velocity.y = minf(obj.velocity.y, 0.0)


func _update(delta: float) -> void:
	if obj.knockback_timer > 0.0:
		change_state(fsm.states.fall)
		return
	# Nhảy ngay khi đang lướt trên mặt đất (giữ quán tính lướt cho cú nhảy)
	if obj.is_on_floor() and obj.jump_buffer_timer > 0.0:
		obj.ignore_gravity = false
		obj.jump()
		change_state(fsm.states.jump)
		return
	obj.velocity = _dir * obj.dash_speed
	_ghost_t -= delta
	if _ghost_t <= 0.0:
		_ghost_t = 0.04
		obj.spawn_dash_ghost()
	_t -= delta
	if _t <= 0.0:
		change_state(fsm.states.idle if obj.is_on_floor() else fsm.states.fall)
