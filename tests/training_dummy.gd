extends StaticBody3D

## Hình nộm tập chém cho scene thử Foxy3D.
## - Nhận nhát chém qua giao tiếp `tail_hittable` / `on_tail_hit()` (như vật giải đố màn Rừng).
## - Nhận sát thương kiếm qua HurtArea3D con (layer enemy_hurt) ← HitArea3D của kiếm.
## Trúng đòn thì nảy lên và đổi màu ngắn.

## Số lần trúng qua on_tail_hit (quét vật thể) và qua HurtArea3D (hitbox kiếm)
var strike_hits: int = 0
var sword_hits: int = 0
var last_damage: float = 0.0

@onready var _visual: Node3D = $Visual


func _ready() -> void:
	add_to_group("tail_hittable")
	var hurt := get_node_or_null("HurtArea3D") as HurtArea3D
	if hurt:
		hurt.hurt.connect(func(_dir: Vector3, damage: float) -> void:
			sword_hits += 1
			last_damage = damage
			_bump())


func on_tail_hit(_attacker_pos: Vector3, _from_echo: bool) -> void:
	strike_hits += 1
	_bump()


func _bump() -> void:
	var t := create_tween()
	_visual.scale = Vector3(1.25, 0.8, 1.25)
	t.tween_property(_visual, "scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
