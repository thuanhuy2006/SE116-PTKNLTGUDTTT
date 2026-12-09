@tool
extends Control

## Trang trí nền menu: dãy đồi và rừng thông vẽ bằng đa giác (không cần ảnh).
## Đặt full rect phía sau nút; chỉ vẽ ở 45% dưới của khung.
## TODO: thay bằng texture nền rừng khi có art; đây là ngoại lệ vẽ trang trí đã biết,
## không ghi vào ADR 0006.

const FAR := Color(0.2, 0.3, 0.27, 0.9)
const MID := Color(0.13, 0.22, 0.19)
const NEAR := Color(0.07, 0.13, 0.11)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func _draw() -> void:
	var w := size.x
	var h := size.y
	_hills(w, h, h * 0.62, 38.0, 0.006, FAR)
	_trees(w, h, h * 0.7, 46.0, 70.0, MID, 11)
	_hills(w, h, h * 0.84, 22.0, 0.011, NEAR)
	_trees(w, h, h * 0.88, 64.0, 100.0, NEAR, 23)


func _hills(w: float, h: float, base: float, amp: float, freq: float, color: Color) -> void:
	var pts := PackedVector2Array()
	pts.append(Vector2(0, h))
	var x := 0.0
	while x <= w + 20.0:
		pts.append(Vector2(x, base - sin(x * freq) * amp - sin(x * freq * 2.7 + 1.3) * amp * 0.4))
		x += 20.0
	pts.append(Vector2(w, h))
	draw_colored_polygon(pts, color)


func _trees(w: float, h: float, base: float, spacing: float, height: float, color: Color, seed_: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var x := -spacing * 0.5
	while x < w + spacing:
		var th := height * rng.randf_range(0.6, 1.15)
		var tw := th * 0.42
		var y := base + rng.randf_range(-6.0, 10.0)
		for k in 3:  # 3 tầng tán thông
			var top := y - th + k * th * 0.22
			var half := tw * (0.55 + k * 0.25) * 0.5
			draw_colored_polygon(PackedVector2Array([Vector2(x, top), Vector2(x + half, top + th * 0.42),
					Vector2(x - half, top + th * 0.42)]), color)
		draw_rect(Rect2(x - 3, y - th * 0.12, 6, th * 0.14 + 40), color)
		x += spacing * rng.randf_range(0.7, 1.3)
	draw_rect(Rect2(0, base + 20, w, h - base), color)
