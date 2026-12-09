class_name CameraFocus
extends RefCounted

## Lia camera của Foxy3D tới một chỗ vừa thay đổi (cổng vừa mở, dây leo vừa nở…) để người chơi thấy rồi trả về.
## Gọi: `CameraFocus.show(self, global_position)`. Chỗ đó đã gần Foxy (đang nằm trong khung hình) thì không lia,
## chỉ rung nhẹ camera. Nhiều yêu cầu cùng lúc thì Foxy3D lia lần lượt (hàng đợi).
## `on_arrive` (tùy chọn) được gọi khi camera vừa tới nơi – ví dụ cho dây leo nở đúng lúc người chơi đang nhìn.

## Khoảng cách (m, mặt phẳng XZ) dưới mức này coi như đã thấy trong khung hình → không lia
const ON_SCREEN_DIST := 7.0


static func show(from: Node, target_pos: Vector3, hold := 1.8, on_arrive := Callable()) -> void:
	if from == null or not from.is_inside_tree():
		return
	var p := from.get_tree().get_first_node_in_group("player")
	if p == null or not p.has_method("focus_camera_on"):
		if on_arrive.is_valid():
			on_arrive.call()
		return
	var d := (p as Node3D).global_position - target_pos
	d.y = 0.0
	if d.length() < ON_SCREEN_DIST:
		if p.has_method("trigger_screen_shake"):
			p.call("trigger_screen_shake", 0.08, 0.25)
		if on_arrive.is_valid():
			on_arrive.call()
		return
	p.call("focus_camera_on", target_pos, hold, on_arrive)
