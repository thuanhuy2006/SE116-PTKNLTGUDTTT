extends Foxy3DState

## Hết máu: phát "Dead" rồi giữ tư thế cuối, bỏ qua mọi input.
## Thoát khi được hồi máu: Level gọi Health.heal_full() khi hồi sinh, hoặc gọi Foxy3D.revive()
## → Foxy3D._on_health_changed đưa về Idle.

func _enter() -> void:
	foxy.set_sprinting(false)
	foxy.set_sword_active(false)
	# 12/2026: gục chậm – clip kéo dài ~1 s thời gian game (≈ 2,2 s thật vì game chậm 0,4×), giữ tư thế nằm cuối clip
	var clip_len: float = foxy.animator.get_length(&"dead", 1.0)
	foxy.animator.play(&"dead", 0.05, clampf(clip_len / 1.0, 0.5, 1.2), true, true)
	Sfx.play(&"player_death", 0.0, 0.03)


func _update(delta: float) -> void:
	foxy.apply_horizontal_velocity(Vector3.ZERO, delta)
