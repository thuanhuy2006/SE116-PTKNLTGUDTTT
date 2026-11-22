@tool
class_name TexturedActionButton
extends Button

## Nút hành động tái sử dụng: script @tool nên texture áp dụng cả trong editor (xem trước) và
## lúc chạy. Mỗi trạng thái ưu tiên texture riêng của nó; thiếu thì dùng lại `texture_normal`
## (pressed tint qua `pressed_modulate`, hover/disabled tint trắng); không có texture nào
## thì dùng StyleBoxFlat phẳng do scene gán sẵn (capture lúc _ready để khôi phục).
## Texture luôn kéo dãn vừa nút: margin 0, stretch hai trục, không nine-patch, không tile.
## Component chỉ chọn style: không connect `pressed`, không set `disabled`, không luồng game.
## Tỉ lệ 16:9 của nút do MainMenu quyết định qua `custom_minimum_size`, không nằm ở đây.

const STATES: Array[StringName] = [&"normal", &"hover", &"pressed", &"disabled"]

## Texture trạng thái bình thường; cũng được dùng lại cho các trạng thái thiếu texture riêng.
@export var texture_normal: Texture2D:
	set(value):
		texture_normal = value
		_refresh_styles()

## Texture riêng cho hover; null → dùng lại `texture_normal` tint trắng.
@export var texture_hover: Texture2D:
	set(value):
		texture_hover = value
		_refresh_styles()

## Texture riêng cho pressed; null → dùng lại `texture_normal` với `pressed_modulate`.
@export var texture_pressed: Texture2D:
	set(value):
		texture_pressed = value
		_refresh_styles()

## Texture riêng cho disabled; null → dùng lại `texture_normal` tint trắng.
@export var texture_disabled: Texture2D:
	set(value):
		texture_disabled = value
		_refresh_styles()

## Tint đặt lên texture nền ở trạng thái pressed; mặc định 0.8 = tối đi 20% (feedback nhấn).
@export var pressed_modulate: Color = Color(0.8, 0.8, 0.8):
	set(value):
		pressed_modulate = value
		_refresh_styles()

## StyleBoxFlat phẳng của scene được capture lúc _ready, giữ nguyên tham chiếu resource.
var _flat_styles: Dictionary = {}


func _ready() -> void:
	# Chỉ capture style PHẲNG do scene authored. StyleBoxTexture là override do chính tool script
	# cài ở lần mở trước (editor có thể đã lưu nó vào .tscn); capture nó sẽ làm "xoá texture" trả
	# về một texture thay vì flat.
	for state in STATES:
		var authored := get_theme_stylebox(state)
		if authored is StyleBoxFlat:
			_flat_styles[state] = authored
	_refresh_styles()


func _refresh_styles() -> void:
	# Setter có thể chạy trước _ready; lúc đó chưa có StyleBox phẳng để khôi phục.
	if not is_node_ready():
		return
	for state in STATES:
		var style := _style_for(state)
		if style == null:
			# add_theme_stylebox_override không nhận resource null — phải gỡ override tường minh.
			remove_theme_stylebox_override(state)
			continue
		add_theme_stylebox_override(state, style)


func _style_for(state: StringName) -> StyleBox:
	var own := get("texture_" + String(state)) as Texture2D
	if own != null:
		return _make_texture_stylebox(own)
	if texture_normal == null:
		return _flat_styles.get(state) as StyleBox
	var tint := pressed_modulate if state == &"pressed" else Color.WHITE
	return _make_texture_stylebox(texture_normal, tint)


## Dựng StyleBoxTexture kéo dãn nguyên texture vừa nút: bốn margin 0, hai trục STRETCH,
## region_rect 0, `modulate_color` = tint (một texture dùng cho mọi kích thước canvas).
func _make_texture_stylebox(texture: Texture2D, tint: Color = Color.WHITE) -> StyleBoxTexture:
	var style := StyleBoxTexture.new()
	style.texture = texture
	style.texture_margin_left = 0
	style.texture_margin_top = 0
	style.texture_margin_right = 0
	style.texture_margin_bottom = 0
	style.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	style.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	style.region_rect = Rect2()
	style.modulate_color = tint
	return style
