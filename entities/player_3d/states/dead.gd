extends Foxy3DState

## Hết máu: phát "Dead" rồi giữ tư thế cuối, bỏ qua mọi input.
## Thoát khi được hồi máu: Level gọi Health.heal_full() khi hồi sinh, hoặc gọi Foxy3D.revive()
## → Foxy3D._on_health_changed đưa về Idle.

func _enter() -> void:
	foxy.set_sprinting(false)
	foxy.set_sword_active(false)
	foxy.animator.play(&"dead", 0.05, 1.0, true)
	Sfx.play(&"player_death", 0.0, 0.03)


func _update(delta: float) -> void:
	foxy.apply_horizontal_velocity(Vector3.ZERO, delta)
