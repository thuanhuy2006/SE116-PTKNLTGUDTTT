@tool
class_name LockIcon
extends Control

## Trang trí ô màn khóa: ổ khóa vẽ bằng hình (font mặc định không có emoji).
## TODO: thay bằng texture ổ khóa khi có art; đây là ngoại lệ vẽ trang trí đã biết,
## không ghi vào ADR 0006. Chỉ vẽ; không input, không autoload, không phát signal.

func _init() -> void:
	custom_minimum_size = Vector2(40, 46)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var c := Color(0.78, 0.76, 0.72)
	draw_arc(Vector2(20, 19), 11.0, PI, TAU, 18, c, 5.0, true)
	draw_line(Vector2(9, 19), Vector2(9, 24), c, 5.0)
	draw_line(Vector2(31, 19), Vector2(31, 24), c, 5.0)
	draw_rect(Rect2(4, 22, 32, 22), c)
	draw_circle(Vector2(20, 31), 3.5, Color(0.32, 0.31, 0.3))
	draw_rect(Rect2(18.5, 32, 3, 6), Color(0.32, 0.31, 0.3))
