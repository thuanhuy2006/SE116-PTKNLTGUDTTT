@tool
class_name LockIcon
extends Control

## Trang trí ô màn khóa: ổ khóa vẽ bằng hình (font mặc định không có emoji).
## TODO: thay bằng texture ổ khóa khi có art; đây là ngoại lệ vẽ trang trí đã biết,
## không ghi vào ADR 0006. Chỉ vẽ; không input, không autoload, không phát signal.

func _init() -> void:
	custom_minimum_size = Vector2(56, 68)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var c := Color(0.58, 0.54, 0.51, 0.92)
	var keyhole := Color(0.09, 0.06, 0.08, 0.95)
	draw_arc(Vector2(28, 25), 14.5, PI, TAU, 24, c, 6.0, true)
	draw_line(Vector2(13.5, 25), Vector2(13.5, 34), c, 6.0, true)
	draw_line(Vector2(42.5, 25), Vector2(42.5, 34), c, 6.0, true)
	draw_rect(Rect2(6, 32, 44, 32), c)
	draw_circle(Vector2(28, 45), 4.5, keyhole)
	draw_rect(Rect2(25.8, 46, 4.4, 10), keyhole)
