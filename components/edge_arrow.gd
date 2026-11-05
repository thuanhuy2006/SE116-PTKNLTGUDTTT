class_name EdgeArrow
extends CanvasLayer

## Mũi tên ở mép màn hình chỉ về một điểm 3D nằm ngoài khung hình (vật cần chú ý: tổ ong có đồ…).
## Gọi `track(điểm, bật)` mỗi khung hình. Điểm đang hiện trong khung hình thì mũi tên ẩn.

@export var color := Color(1.0, 0.72, 0.25)
@export var margin := 40.0

var _arrow: Polygon2D
var _t := 0.0


func _ready() -> void:
	layer = 5
	_arrow = Polygon2D.new()
	_arrow.polygon = PackedVector2Array([Vector2(22, 0), Vector2(-12, -14), Vector2(-6, 0), Vector2(-12, 14)])
	_arrow.color = color
	_arrow.visible = false
	add_child(_arrow)


func track(p: Vector3, on: bool) -> void:
	if _arrow == null:
		return
	var vp := get_viewport()
	var cam := vp.get_camera_3d() if vp else null
	if not on or cam == null:
		_arrow.visible = false
		return
	var size := vp.get_visible_rect().size
	if cam.is_position_in_frustum(p):
		if Rect2(Vector2.ZERO, size).grow(-30).has_point(cam.unproject_position(p)):
			_arrow.visible = false
			return
	var center := size / 2.0
	var target := cam.unproject_position(p)
	if cam.is_position_behind(p):
		target = center - (target - center)
	var dir := (target - center).normalized()
	if dir == Vector2.ZERO:
		dir = Vector2.RIGHT
	var k := minf((size.x / 2.0 - margin) / maxf(absf(dir.x), 0.001), (size.y / 2.0 - margin) / maxf(absf(dir.y), 0.001))
	_t += get_process_delta_time()
	_arrow.position = center + dir * (k - absf(sin(_t * 5.0)) * 8.0)
	_arrow.rotation = dir.angle()
	_arrow.visible = true
