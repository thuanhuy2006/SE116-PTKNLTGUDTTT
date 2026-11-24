extends Node3D

## Stub nguồn Nội Tại cho tests/hud_bridge_autotest.gd: Node3D thuần khai báo
## signal `passive_changed(current, max_value)` cùng hai thuộc tính trạng thái mà hud_host.gd
## đọc lúc bind — bề mặt giống Foxy3D (precedent: tests/arena_stub.gd). Phải extends Node3D vì
## export `player` phía host là Node3D; Node thường thì `set("player", ...)` bị bỏ qua im lặng.
## KHÔNG class_name để tránh rebuild class cache toàn cục (house note JR1); gắn vào cây test
## bằng `load(...).new()`.

signal passive_changed(current: int, max_value: int)

var passive_stacks := 4
var max_passive := 20


## Đổi giá trị nội tại rồi phát signal — kẹp [0, max] như Foxy3D.set_passive.
func set_stacks(value: int) -> void:
	passive_stacks = clampi(value, 0, max_passive)
	passive_changed.emit(passive_stacks, max_passive)
