extends Node

## Stub DayNightZone cho tests/hud_bridge_autotest.gd: Node thuần trong group
## "day_night_zone" mang đúng bề mặt mà hud_host.gd poll — `player_inside`, `zone_name`,
## `use_charges`, `charges`, `is_locked(pos)` (precedent: tests/arena_stub.gd). KHÔNG class_name
## để tránh rebuild class cache toàn cục; gắn vào cây test bằng `load(...).new()`.

var player_inside := false
var zone_name := "Rừng cổ"
var use_charges := false
var charges := 0
var locked := false


func _ready() -> void:
	add_to_group("day_night_zone")


func is_locked(_pos: Vector3) -> bool:
	return locked
