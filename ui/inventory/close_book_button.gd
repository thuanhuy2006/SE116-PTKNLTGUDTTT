@tool
class_name CloseBookButton
extends Button

## Nút đóng 'X' tối giản ở góc trên bên phải của trang giấy bên phải (ngang hàng tiêu đề INVENTORY).
## Không có vòng tròn bao quanh, chữ X to rõ dập chìm trực tiếp trên mặt giấy.
## THỤ ĐỘNG: chỉ vẽ theo kích thước nút; trạng thái hover / focus / pressed do Button xử lý.


func _draw() -> void:
	var c := size * 0.5
	var r := minf(size.x, size.y) * 0.5
	var hovered := is_hovered() or has_focus()
	var pressed_now := is_pressed()
	var cross := Color("#2B1E12") if pressed_now else (Color("#3E2F20") if hovered else Color("#6E5A44"))
	var highlight := Color(1.0, 0.97, 0.90, 0.60)
	# Chữ X to rõ (không có vòng tròn bao quanh), có bóng sáng dập chìm nhẹ trên giấy
	var arm := r * 0.64
	var stroke := 4.2 if hovered else 3.8
	var offset_hl := Vector2(0, 1.5)
	draw_line(c + Vector2(-arm, -arm) + offset_hl, c + Vector2(arm, arm) + offset_hl, highlight, stroke, true)
	draw_line(c + Vector2(arm, -arm) + offset_hl, c + Vector2(-arm, arm) + offset_hl, highlight, stroke, true)
	draw_line(c + Vector2(-arm, -arm), c + Vector2(arm, arm), cross, stroke, true)
	draw_line(c + Vector2(arm, -arm), c + Vector2(-arm, arm), cross, stroke, true)