extends Control

## Mũi tên đỏ chỉ về quái đang ở NGOÀI khung hình (Vô Tận). Nằm trên một vòng bầu dục quanh giữa màn, cách mép đủ xa để
## không đè cột vũ khí / nút cảm ứng; nhiều con cùng hướng thì gộp thành một mũi tên to hơn. Quái đang ẩn nấp không bị lộ.
## Cả nhóm dùng chung một ảnh nên chỉ tốn 1 lần vẽ.

const ARROW := preload("res://assets/ui/icon-enemy-arrow.svg")
const RING := Vector2(0.39, 0.42)
const PX := 26.0
const MERGE_ANGLE := 0.22
## Thân quái ló vào màn hình chừng này px thì coi như đã thấy
const SEEN_MARGIN := 6.0

var enemies: Array = []
## [góc, số quái] đang vẽ (test đọc)
var marks: Array = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_delta: float) -> void:
	var now := _collect()
	if now.is_empty() and marks.is_empty():
		return
	marks = now
	queue_redraw()


func _collect() -> Array:
	var out: Array = []
	var cam := get_viewport().get_camera_3d()
	if enemies.is_empty() or cam == null:
		return out
	var view := Rect2(Vector2.ZERO, size).grow(-SEEN_MARGIN)
	var angles: Array[float] = []
	for e in enemies:
		if not is_instance_valid(e) or not (e as Node3D).is_visible_in_tree():
			continue
		if e.has_method("is_ambush_hidden") and bool(e.call("is_ambush_hidden")):
			continue
		var at := (e as Node3D).global_position + Vector3.UP * 0.8
		var behind := cam.is_position_behind(at)
		var p := cam.unproject_position(at)
		if not behind and view.has_point(p):
			continue
		var dir := p - size * 0.5
		angles.append((-dir if behind else dir).angle())
	angles.sort()
	for a in angles:
		if not out.is_empty() and a - float(out[-1][0]) < MERGE_ANGLE:
			out[-1][1] += 1
		else:
			out.append([a, 1])
	return out


func _draw() -> void:
	for m: Array in marks:
		var dir := Vector2.from_angle(m[0])
		var at := size * 0.5 + Vector2(dir.x * size.x * RING.x, dir.y * size.y * RING.y)
		var px := PX * minf(1.0 + 0.18 * (int(m[1]) - 1), 1.6)
		draw_set_transform(at, m[0], Vector2.ONE)
		draw_texture_rect(ARROW, Rect2(-Vector2.ONE * px * 0.5, Vector2.ONE * px), false, Color(1, 1, 1, 0.92))
