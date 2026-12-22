class_name GuideArrow
extends Node3D

## Mũi tên dẫn đường tới một điểm (`target`) – cùng kiểu mũi tên sóc ở màn Rừng (`SquirrelThief._update_arrow`):
## tam giác vàng 2D nằm ở mép màn hình, chỉ về phía đích, chỉ hiện khi đích ra khỏi khung hình.
## Gọi `dismiss()` để tắt. Dựng bằng code – không lưu vào scene.

@export var target := Vector3.ZERO
@export var color := Color(1.0, 0.72, 0.25)
## Hình tròn đặt cạnh mũi tên cho biết đích là ai / cái gì (đặt trước khi vào cây); null = chỉ có mũi tên
@export var badge: Texture2D = null
## Chú thích ngắn cạnh hình (chỉ khi có `badge`)
@export var caption := ""

const BADGE_SIZE := 68.0

var _badge: TextureRect
var _caption: Label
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
	if badge == null:
		return
	_arrow.scale = Vector2.ONE * 1.25
	_badge = TextureRect.new()
	_badge.texture = badge
	_badge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_badge.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_badge.size = Vector2.ONE * BADGE_SIZE
	_badge.visible = false
	_layer.add_child(_badge)
	if caption != "":
		_caption = Label.new()
		_caption.text = caption
		_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_caption.size.x = 240.0
		_caption.add_theme_font_size_override(&"font_size", 22)
		_caption.add_theme_color_override(&"font_color", Color(1.0, 0.95, 0.82))
		_caption.add_theme_color_override(&"font_outline_color", Color(0.12, 0.07, 0.03, 0.95))
		_caption.add_theme_constant_override(&"outline_size", 8)
		_caption.visible = false
		_layer.add_child(_caption)


func _process(_delta: float) -> void:
	if _arrow == null:
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		_show(false)
		return
	var size := get_viewport().get_visible_rect().size
	if cam.is_position_in_frustum(target):
		var sp := cam.unproject_position(target)
		if Rect2(Vector2.ZERO, size).grow(-30).has_point(sp):
			_show(false)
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
	_show(true)
	if _badge != null:
		# hình nằm phía trong mũi tên, nhún nhẹ để dễ thấy
		var at := _arrow.position - dir * (BADGE_SIZE * 0.5 + 20.0)
		var pulse := 1.0 + 0.05 * sin(Time.get_ticks_msec() * 0.005)
		_badge.pivot_offset = _badge.size * 0.5
		_badge.scale = Vector2.ONE * pulse
		_badge.position = at - _badge.size * 0.5
		if _caption != null:
			_caption.position = at + Vector2(-_caption.size.x * 0.5, BADGE_SIZE * 0.5 + 2.0)


func _show(on: bool) -> void:
	_arrow.visible = on
	if _badge != null:
		_badge.visible = on
	if _caption != null:
		_caption.visible = on


func dismiss() -> void:
	if _arrow:
		_show(false)
	set_process(false)
	scale = Vector3.ONE * 0.01
	queue_free()
