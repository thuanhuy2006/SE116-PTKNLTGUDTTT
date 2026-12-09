class_name KillZone
extends Area3D

## Vùng chết (dưới mặt nước / đáy vực): player rơi vào sẽ được Level đưa về checkpoint.

signal player_fell(body: Node3D)

## Khi bật, rơi vào vùng này đưa player về checkpoint ngay lập tức mà không chờ delay hay hồi/trừ máu.
@export var instant_respawn: bool = false


func _ready() -> void:
	add_to_group("kill_zone")
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group("player"):
		if String(name).to_lower().contains("water"):
			Sfx.play_3d(&"water_splash", body.global_position, 0.0, 0.06)
		player_fell.emit(body)
