extends PlayerState


var _wall_normal := Vector3.ZERO	  # Vecto pháp tuyến của tường
var _timer := 0.0
var _jumped := false

func _enter() -> void:
	_wall_normal = obj.get_climbable_wall_normal()
	_wall_normal.y = 0.0
	_wall_normal = _wall_normal.normalized()
	_timer = obj.cling_time
	_jumped = false
	obj.velocity = Vector3.ZERO          

func _exit() -> void:
	obj.last_wall_normal = _wall_normal
	if not _jumped:
		obj.wall_coyote_timer = obj.wall_coyote_time

func _update(delta: float) -> void:
	if Input.is_action_just_pressed("jump"):
		obj.wall_jump(_wall_normal)
		_jumped = true
		change_state(fsm.states.jump)
		return

	if obj.is_on_floor():
		change_state(fsm.states.idle)
		return

	var input := input_dir()
	if input.dot(_wall_normal) > 0.5 or input.length() < 0.1 or not obj.is_on_wall():
		change_state(fsm.states.fall)
		return

	obj.velocity.x = -_wall_normal.x * 0.5
	obj.velocity.z = -_wall_normal.z * 0.5

	_timer -= delta
	if _timer > 0.0:
		obj.velocity.y = 0.0
	else:
		obj.velocity.y = maxf(obj.velocity.y, -obj.slide_speed)
