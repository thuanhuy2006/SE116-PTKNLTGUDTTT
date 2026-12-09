extends Node

## Stub thử thách cho tests/hud_bridge_autotest.gd: Node thuần trong group
## "challenge" mang đúng bề mặt mà hud_host.gd poll — `running` + `status_text()` trả chuỗi
## compose sẵn phía node (parity BeeRainChallenge / BeehiveTrap; precedent:
## tests/arena_stub.gd). KHÔNG class_name để tránh rebuild class cache toàn cục (house note
## JR1); gắn vào cây test bằng load(...).new().

var running := false
var seconds_left := 2


func _ready() -> void:
	add_to_group("challenge")


func status_text() -> String:
	return "Mưa ong - còn %d giây" % seconds_left
