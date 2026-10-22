class_name ResetStone
extends Area3D

## Trạm đặt lại: đứng gần và bấm `interact` (E) để thu hồi Echo hiện tại.

var _inside := false


func _ready() -> void:
	collision_mask = 0xFFFF
	body_entered.connect(func(b): if b.is_in_group("player"): _inside = true)
	body_exited.connect(func(b): if b.is_in_group("player"): _inside = false)


func _physics_process(_delta: float) -> void:
	if _inside and Input.is_action_just_pressed("interact"):
		for p in get_tree().get_nodes_in_group("player"):
			var ea = p.get_node_or_null("EchoAbility")
			if ea:
				ea.clear_echo()
			elif p.has_method("clear_echo"):
				p.clear_echo()
		get_tree().call_group("hud", "flash_message", "Đã thu hồi Echo")
