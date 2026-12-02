@tool
class_name BookSpine
extends Control

## Gáy sách ở giữa hai cánh trang: ba dải màu chồng lên nhau tạo cảm giác độ dày giấy.
## THỤ ĐỘNG: chỉ vẽ theo kích thước node đặt trong scene, không nhận dữ liệu, không phát signal.
## `mouse_filter` do scene khai (inventory_ui.tscn), không đặt lại trong script.


func _draw() -> void:
	var w := size.x
	var h := size.y
	draw_rect(Rect2(0, 0, w, h), Color("#C9BC9F"))
	draw_rect(Rect2(w * 0.25, 0, w * 0.5, h), Color("#AE9F84"))
	draw_rect(Rect2(w * 0.44, 0, w * 0.12, h), Color("#8E7F66"))