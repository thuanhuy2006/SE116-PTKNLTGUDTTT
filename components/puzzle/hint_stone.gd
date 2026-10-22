class_name HintStone
extends Area3D

## Đá gợi ý của Tinh linh Cổ thụ: Foxy đến gần thì hiện lời gợi ý trên HUD.

@export_multiline var text := ""


func _ready() -> void:
	collision_mask = 0xFFFF
	body_entered.connect(func(b):
		if b.is_in_group("player"):
			get_tree().call_group("hud", "show_hint", text))
	body_exited.connect(func(b):
		if b.is_in_group("player"):
			get_tree().call_group("hud", "hide_hint", text))
