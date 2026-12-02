@tool
class_name BookPageEdges
extends Control

## Các đường kẻ mảnh mô phỏng độ dày của các lớp trang giấy xếp chồng ở cạnh trái, cạnh phải
## và mép dưới của sổ. THỤ ĐỘNG: chỉ vẽ theo kích thước node và `side` đặt trong scene.
## `mouse_filter` do scene khai (inventory_ui.tscn), không đặt lại trong script.

## -1: trang trái, 1: trang phải, 0: cả hai.
@export var side: int = 0:
	set(value):
		side = value
		queue_redraw()


func _draw() -> void:
	var line_dark := Color(0.44, 0.36, 0.27, 0.55)
	var line_light := Color(0.95, 0.90, 0.80, 0.45)
	if side <= 0:
		# Cạnh đứng bên trái của xấp trang trái (x = 10..18, y = 26..760)
		for i in 3:
			var lx := 11.0 + i * 2.5
			var top_y := 26.0 + i * 3.0
			var bot_y := 764.0 + (2 - i) * 4.0
			draw_line(Vector2(lx, top_y), Vector2(lx, bot_y), line_dark, 1.2)
			draw_line(Vector2(lx + 1.0, top_y), Vector2(lx + 1.0, bot_y), line_light, 1.0)
		for k in 3:
			var by := 769.0 + k * 4.5
			draw_line(Vector2(28, by), Vector2(698, by), line_dark, 1.1)
	if side >= 0:
		# Cạnh đứng bên phải của xấp trang phải (x = 1422..1430, y = 26..760)
		for i in 3:
			var rx := 1423.0 + i * 2.5
			var top_y := 26.0 + (2 - i) * 3.0
			var bot_y := 764.0 + i * 4.0
			draw_line(Vector2(rx, top_y), Vector2(rx, bot_y), line_dark, 1.2)
			draw_line(Vector2(rx - 1.0, top_y), Vector2(rx - 1.0, bot_y), line_light, 1.0)
		for k in 3:
			var by := 769.0 + k * 4.5
			draw_line(Vector2(742, by), Vector2(1412, by), line_dark, 1.1)