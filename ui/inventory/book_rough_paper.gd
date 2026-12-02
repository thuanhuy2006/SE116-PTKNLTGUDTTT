@tool
class_name BookRoughPaper
extends Control

## Chất liệu giấy hơi sần sùi nhẹ theo phong cách sách cũ:
## - Vết ố / watermark mờ nhẹ ở các góc trang giấy.
## - Hạt giấy mịn (paper grain speckles) phân bố tự nhiên với độ trong suốt rất nhẹ.
## - Vài vết khấc/sứt giấy nhỏ dọc theo mép trang trái & trang phải.
## THỤ ĐỘNG: chỉ vẽ theo kích thước node và `side` đặt trong scene.
## `mouse_filter` do scene khai (inventory_ui.tscn), không đặt lại trong script.

## -1: chỉ trang trái, 1: chỉ trang phải, 0: cả hai.
@export var side: int = 0:
	set(value):
		side = value
		queue_redraw()


## Giá trị giả ngẫu nhiên 0..1 ổn định theo (i, salt), không dựng đối tượng RNG lúc chạy.
static func _grain(i: int, salt: float) -> float:
	var v := sin(float(i) * 12.9898 + salt) * 43758.5453
	return v - floor(v)


func _draw() -> void:
	var stain_soft := Color(0.58, 0.48, 0.35, 0.065)
	var stain_mid := Color(0.54, 0.44, 0.31, 0.09)
	var ring_col := Color(0.52, 0.42, 0.30, 0.11)
	var nick_col := Color("#C4B79E")
	var nick_dark := Color("#AE9F84")

	if side >= 0:
		# Vết ố mờ ở góc dưới trái của trang phải & góc trên phải của trang phải (giống ảnh sách mẫu nhưng dịu nhẹ)
		draw_circle(Vector2(785, 695), 54.0, stain_soft)
		draw_circle(Vector2(825, 725), 34.0, stain_soft)
		draw_arc(Vector2(792, 690), 46.0, 0.2, 4.8, 28, ring_col, 2.0, true)

		draw_circle(Vector2(1365, 118), 38.0, stain_soft)
		draw_circle(Vector2(1335, 86), 24.0, stain_soft)
		draw_circle(Vector2(1312, 132), 11.0, stain_mid)

		var right_nicks := [130.0, 310.0, 495.0, 640.0]
		for ny in right_nicks:
			var pts := PackedVector2Array([
				Vector2(1422, ny - 5),
				Vector2(1416, ny),
				Vector2(1422, ny + 5),
			])
			draw_colored_polygon(pts, nick_col)

		for nx in [890.0, 1240.0]:
			var pts := PackedVector2Array([
				Vector2(nx - 6, 14),
				Vector2(nx, 19),
				Vector2(nx + 6, 14),
			])
			draw_colored_polygon(pts, nick_dark)

	if side <= 0:
		# Vết ố nhẹ ở góc dưới trái trang trái & sát gáy sách
		draw_circle(Vector2(56, 728), 32.0, stain_soft)
		draw_circle(Vector2(676, 62), 26.0, stain_soft)

		var left_nicks := [95.0, 240.0, 415.0, 590.0, 685.0]
		for ny in left_nicks:
			var pts := PackedVector2Array([
				Vector2(18, ny - 5),
				Vector2(24, ny),
				Vector2(18, ny + 5),
			])
			draw_colored_polygon(pts, nick_col)

		for nx in [180.0, 520.0]:
			var pts := PackedVector2Array([
				Vector2(nx - 6, 14),
				Vector2(nx, 19),
				Vector2(nx + 6, 14),
			])
			draw_colored_polygon(pts, nick_dark)

	# Hạt thớ giấy (paper grain) nhẹ nhàng trên từng trang
	var speck_dark := Color(0.48, 0.38, 0.27, 0.075)
	var speck_light := Color(0.98, 0.95, 0.88, 0.14)
	for i in 140:
		var is_left_page := (i % 2 == 0)
		var px := _grain(i, 0.37) * (686.0 - 32.0) + 32.0 if is_left_page else _grain(i, 0.37) * (1404.0 - 750.0) + 750.0
		var py := _grain(i, 1.11) * (748.0 - 28.0) + 28.0
		var pr := _grain(i, 2.53) * (2.4 - 1.1) + 1.1
		if (is_left_page and side <= 0) or (not is_left_page and side >= 0):
			draw_circle(Vector2(px, py), pr, speck_dark if (i % 3 != 0) else speck_light)