class_name BookFlipOverlay
extends Control

## Lớp diễn hoạt hiệu ứng lật trang giấy cong 3D & bóng đổ chiều sâu khi đóng/mở sách.
## Chủ sở hữu (InventoryUI) đẩy tiến trình mở sách vào qua `set_flip_state()`; node chỉ vẽ.
## `mouse_filter` do scene khai (inventory_ui.tscn), không đặt lại trong script.

var _progress := 1.0
var _opening := true
var _left_spread := 1.0
var _right_spread := 1.0


func set_flip_state(progress: float, opening: bool, left_spread: float, right_spread: float) -> void:
	_progress = progress
	_opening = opening
	_left_spread = left_spread
	_right_spread = right_spread
	queue_redraw()


func _draw() -> void:
	if _progress >= 0.995 or _progress <= 0.005:
		return
	var spine_x := 720.0
	var top_y := 14.0
	var bot_y := 766.0
	var page_w := 688.0

	# 1. Bóng đổ râm trên 2 cánh trang giấy khi đang nghiêng khép/mở
	var fold_shade_a := (1.0 - _progress) * 0.34
	if _left_spread > 0.02:
		var lw := page_w * _left_spread
		draw_rect(Rect2(spine_x - lw, top_y, lw, bot_y - top_y), Color(0.24, 0.18, 0.12, fold_shade_a * 0.65))
		# Bóng khe gáy bên trái
		var sw_l := minf(110.0, lw * 0.45)
		draw_rect(Rect2(spine_x - sw_l, top_y, sw_l, bot_y - top_y), Color(0.20, 0.14, 0.09, fold_shade_a * 0.85))
	if _right_spread > 0.02:
		var rw := page_w * _right_spread
		draw_rect(Rect2(spine_x, top_y, rw, bot_y - top_y), Color(0.22, 0.16, 0.11, fold_shade_a * 0.55))
		# Bóng khe gáy bên phải
		var sw_r := minf(110.0, rw * 0.45)
		draw_rect(Rect2(spine_x, top_y, sw_r, bot_y - top_y), Color(0.20, 0.14, 0.09, fold_shade_a * 0.85))

	# 2. Vẽ 2 tờ giấy đang lật vồng cong qua gáy sách (lệch pha nhau tạo cảm giác nhiều trang giấy lật)
	var leaf_windows := [Vector2(0.08, 0.82), Vector2(0.24, 0.96)]
	for idx in leaf_windows.size():
		var win: Vector2 = leaf_windows[idx]
		var local_t := clampf((_progress - win.x) / (win.y - win.x), 0.0, 1.0)
		if local_t <= 0.01 or local_t >= 0.99:
			continue
		# Khi mở: tờ giấy lật từ phải (0.0) sang trái (1.0); khi đóng: khép về giữa
		var flip_t := local_t
		var angle := flip_t * PI
		var cos_a := cos(angle)
		var sin_a := sin(angle)

		# Phạm vi ngang giới hạn trong bề rộng trang hiện tại để không tràn khỏi mép sách đang mở
		var max_reach := (page_w * _right_spread if cos_a >= 0.0 else page_w * _left_spread) * 0.96
		var tip_dx := cos_a * max_reach
		var tip_x := spine_x + tip_dx
		# Độ vồng cong phối cảnh của tờ giấy khi nhấc lên khỏi mặt sách
		var arch := sin_a * (46.0 if idx == 0 else 34.0)

		# Bóng đổ mềm của tờ giấy đang lật rơi trên mặt trang bên dưới
		var shadow_dx := tip_dx * 1.06
		var sh_x0 := minf(spine_x, spine_x + shadow_dx)
		var sh_w := absf(shadow_dx)
		if sh_w > 4.0:
			draw_rect(Rect2(sh_x0, top_y + 6.0, sh_w, bot_y - top_y - 12.0), Color(0.18, 0.13, 0.08, sin_a * 0.16))

		# Đa giác mặt tờ giấy đang lật với đường cong parabol ở mép trên & mép dưới
		var poly := PackedVector2Array()
		var steps := 10
		for s in range(steps + 1):
			var u := float(s) / float(steps)
			var px := lerpf(spine_x, tip_x, u)
			# Công thức vồng cong: cao nhất ở giữa tờ giấy và nhấc ở đầu mép ngoài
			var curve := sin(u * PI * 0.75) * arch
			poly.append(Vector2(px, top_y - curve))
		for s in range(steps, -1, -1):
			var u := float(s) / float(steps)
			var px := lerpf(spine_x, tip_x, u)
			var curve := sin(u * PI * 0.75) * arch * 0.72
			poly.append(Vector2(px, bot_y - curve))

		# Màu tờ giấy sáng lên khi hướng lên đỉnh vòm, sẫm nhẹ khi áp sát gáy
		var paper_col := Color("#E5DAC3").lightened(sin_a * 0.07).darkened((1.0 - sin_a) * 0.05)
		paper_col.a = clampf(sin_a * 1.6, 0.0, 0.96)
		draw_colored_polygon(poly, paper_col)

		# Viền mép tờ giấy đang lật để thấy rõ từng trang tách biệt
		var edge_col := Color(0.55, 0.45, 0.34, sin_a * 0.55)
		for s in range(steps):
			draw_line(poly[s], poly[s + 1], edge_col, 1.6, true)
		var tip_top := poly[steps]
		var tip_bot := poly[steps + 1]
		draw_line(tip_top, tip_bot, edge_col, 2.0, true)