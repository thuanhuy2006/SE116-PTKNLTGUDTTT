extends Foxy3DState

## Vừa trúng đòn (Health đã trừ máu, đặt vận tốc đẩy lùi và knockback_timer).
## Mất điều khiển đến khi hết clip "Hurt" và hết thời gian đẩy lùi.

func _enter() -> void:
	foxy.set_sprinting(false)
	foxy.set_sword_active(false)
	foxy.animator.play(&"hurt", 0.05, 1.0, true)
	Sfx.play(&"player_hurt", 0.0, 0.08)
	timer = maxf(foxy.animator.get_length(&"hurt", 0.25), obj.knockback_timer)


func _update(delta: float) -> void:
	foxy.apply_horizontal_velocity(Vector3.ZERO, delta)
	if update_timer(delta):
		change_state(next_grounded_state())
