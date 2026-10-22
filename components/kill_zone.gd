class_name KillZone
extends Area3D

## Vùng chết (dưới mặt nước / đáy vực): player rơi vào sẽ được Level đưa về checkpoint.

signal player_fell(body: Node3D)


func _ready() -> void:
	add_to_group("kill_zone")
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group("player"):
		player_fell.emit(body)
