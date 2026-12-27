class_name HintStone
extends Area3D

## Đá gợi ý của Tinh linh Cổ thụ: Foxy đến gần thì hiện lời gợi ý trên HUD.

@export_multiline var text := ""
## Vật mà lời gợi ý nói tới: `is_open` / `is_on` = true rồi thì thôi nhắc (đi ngang lồng đã mở mà vẫn bảo "chém vào lồng" là thừa)
@export var until_path: NodePath


func _done() -> bool:
	var n := get_node_or_null(until_path) if not until_path.is_empty() else null
	return n != null and (n.get("is_open") == true or n.get("is_on") == true)


func _ready() -> void:
	collision_mask = 0xFFFF
	body_entered.connect(func(b):
		if b.is_in_group("player") and not _done():
			get_tree().call_group("hud", "show_hint", text))
	body_exited.connect(func(b):
		if b.is_in_group("player"):
			get_tree().call_group("hud", "hide_hint", text))
