class_name ResetPedestal
extends StaticBody3D

## Bệ Đặt Lại Bóng (Reset Pedestal) đặt ngoài rìa sân ray:
## - Foxy lại gần bấm T (interact) hoặc quất đuôi (J / Chuột trái) để đặt lại bóng về vị trí xuất phát.

@export var interact_radius: float = 3.0
var _cooldown: float = 0.0


func _ready() -> void:
	add_to_group("tail_hittable")
	add_to_group("reset_pedestal")


func _process(delta: float) -> void:
	_cooldown = maxf(_cooldown - delta, 0.0)


func _unhandled_input(event: InputEvent) -> void:
	if _cooldown > 0.0:
		return
	if InputMap.has_action("interact") and event.is_action_pressed("interact"):
		if _is_player_near():
			_trigger_reset()


func on_tail_hit(_attacker_pos: Vector3, _from_echo: bool = false) -> void:
	if _cooldown > 0.0:
		return
	_trigger_reset()


func _trigger_reset() -> void:
	_cooldown = 1.0

	# Tìm controller cha hoặc trong tree
	var controller := get_parent() as Node
	if controller != null and controller.has_method("reset_ball_position"):
		controller.call("reset_ball_position")
	else:
		var balls := get_tree().get_nodes_in_group("puzzle_ball")
		if balls.size() > 0:
			var b := balls[0] as Node
			if b.has_method("reset_ball_position"):
				b.call("reset_ball_position")

	# Hiệu ứng nhún nảy & ánh sáng phản hồi
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector3(1.1, 0.9, 1.1), 0.1)
	tw.tween_property(self, "scale", Vector3.ONE, 0.15)


func _is_player_near() -> bool:
	for p: Node3D in get_tree().get_nodes_in_group("player"):
		if global_position.distance_to(p.global_position) <= interact_radius:
			return true
	return false
