extends Node

## Stub ArenaEncounter cho tests/hud_bridge_autotest.gd (JR2): Node thuần trong group "arena"
## mang đúng bề mặt mà hud_host.gd poll — `running`, `title`, `remaining()` (precedent:
## tests/training_dummy.gd). KHÔNG class_name để tránh rebuild class cache toàn cục
## (house note JR1); gắn vào cây test bằng `load(...).new()`.

var running := false
var title := "Đấu trường"
var left := 3


func _ready() -> void:
	add_to_group("arena")


func remaining() -> int:
	return left
