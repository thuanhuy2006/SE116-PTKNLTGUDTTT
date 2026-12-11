class_name ScreenFade
extends CanvasLayer

## Màn che chuyển cảnh toàn màn hình (đen mờ dần / sáng dần + dòng chữ tùy chọn). Dùng chung một lớp gắn vào root:
##   await ScreenFade.fade_out(self, 0.4)   # tối dần
##   await ScreenFade.fade_in(self, 0.5)    # sáng lại
## Chạy cả khi game tạm dừng (PROCESS_MODE_ALWAYS).

const LAYER := 90

var _rect: ColorRect
var _label: Label


static func get_or_create(from: Node) -> ScreenFade:
	var root := from.get_tree().root
	var f := root.get_node_or_null("ScreenFade") as ScreenFade
	if f == null:
		f = ScreenFade.new()
		f.name = "ScreenFade"
		root.add_child(f)
	return f


static func fade_out(from: Node, duration := 0.4, text := "", color := Color.BLACK) -> void:
	var f := get_or_create(from)
	await f._fade(1.0, duration, text, color)


static func fade_in(from: Node, duration := 0.5) -> void:
	var f := get_or_create(from)
	await f._fade(0.0, duration, "", f._rect.color)


func _ready() -> void:
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rect = ColorRect.new()
	_rect.color = Color(0, 0, 0, 0)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_rect)
	_label = Label.new()
	_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override("font_size", 40)
	_label.add_theme_color_override("font_color", Color(1, 0.92, 0.85))
	_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_label.add_theme_constant_override("outline_size", 8)
	_label.modulate.a = 0.0
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)


func _fade(alpha: float, duration: float, text: String, color: Color) -> void:
	if _rect == null:
		await ready
	_rect.color = Color(color.r, color.g, color.b, _rect.color.a)
	_label.text = text
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_rect, "color:a", alpha, maxf(duration, 0.01))
	tw.tween_property(_label, "modulate:a", 1.0 if (alpha > 0.5 and text != "") else 0.0, maxf(duration, 0.01))
	await tw.finished


## Đang tối → đợi đổi scene xong rồi sáng dần lại (gọi trước khi change_scene; lớp này nằm ở root nên không bị xóa)
func reveal_after_scene_change(duration := 0.8) -> void:
	await get_tree().scene_changed
	await get_tree().process_frame
	await _fade(0.0, duration, "", _rect.color)


## Che đen ngay (không mờ dần)
func cover() -> void:
	_rect.color = Color(0, 0, 0, 1)
	_label.modulate.a = 0.0


## Gỡ ngay (dùng khi đổi scene xong mà vẫn đang tối)
func clear() -> void:
	_rect.color.a = 0.0
	_label.modulate.a = 0.0
