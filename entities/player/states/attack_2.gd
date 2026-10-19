extends PlayerState

func _enter() -> void:
	obj.change_animation("attack2")
	obj.stop_horizontal()

	timer = obj.anim_player.get_animation(
		"attack2_%s" % obj.direction
	).length

	obj.fire()

func _update(_delta: float) -> void:
	if update_timer(_delta):
		change_state(fsm.previous_state)
