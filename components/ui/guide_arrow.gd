class_name GuideArrow
extends Node3D

## Mũi tên dẫn đường tới một điểm (`target`) – cùng kiểu mũi tên sóc ở màn Rừng (`SquirrelThief._update_arrow`):
## tam giác vàng 2D nằm ở mép màn hình, chỉ về phía đích, chỉ hiện khi đích ra khỏi khung hình.
## Gọi `dismiss()` để tắt. Dựng bằng code – không lưu vào scene.

@export var target := Vector3.ZERO
@export var color := Color(1.0, 0.72, 0.25)

var _layer: CanvasLayer
var _arrow: Polygon2D


func _ready() -> void:
	_layer = CanvasLayer.new()
	_layer.name = "Arrow"
	_layer.layer = 5
	add_child(_layer)
	_arrow = Polygon2D.new()
	_arrow.polygon = PackedVector2Array([Vector2(22, 0), Vector2(-12, -14), Vector2(-6, 0), Vector2(-12, 14)])
	_arrow.color = color
	_arrow.visible = false
	_layer.add_child(_arrow)


func _process(_delta: float) -> void:
	if _arrow == null:
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		_arrow.visible = false
		return
	var size := get_viewport().get_visible_rect().size
	if cam.is_position_in_frustum(target):
		var sp := cam.unproject_position(target)
		if Rect2(Vector2.ZERO, size).grow(-30).has_point(sp):
			_arrow.visible = false
			return
	var center := size / 2.0
	var tp := cam.unproject_position(target)
	if cam.is_position_behind(target):
		tp = center - (tp - center)
	var dir := (tp - center).normalized()
	if dir == Vector2.ZERO:
		dir = Vector2.RIGHT
	var k := minf((size.x / 2.0 - 40.0) / maxf(absf(dir.x), 0.001), (size.y / 2.0 - 40.0) / maxf(absf(dir.y), 0.001))
	_arrow.position = center + dir * k
	_arrow.rotation = dir.angle()
	_arrow.visible = true


func dismiss() -> void:
	if _arrow:
		_arrow.visible = false
	set_process(false)
	scale = Vector3.ONE * 0.01
	queue_free()
