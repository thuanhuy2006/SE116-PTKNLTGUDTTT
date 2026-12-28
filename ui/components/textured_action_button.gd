@tool
class_name TexturedActionButton
extends Button

## Nút hành động tái sử dụng: script @tool nên texture và biên 9-slice áp dụng cả trong editor
## (xem trước) và lúc chạy. Mỗi trạng thái ưu tiên texture riêng của nó; thiếu thì dùng lại
## `texture_normal` kèm phản hồi trạng thái tự thân (hover sáng ấm, pressed tối và lún nhẹ,
## disabled khử bão hòa); không có texture nào thì giữ StyleBoxFlat hoặc StyleBoxEmpty do scene
## gán sẵn (capture lúc _ready để khôi phục).
## Khi cả bốn `texture_margin_*` đều bằng 0, texture kéo dãn một mảnh; khi có margin > 0,
## StyleBoxTexture áp 9-slice giữ đều góc vát và viền trên mọi độ dài nhãn tiếng Việt.
## Component chỉ chọn style: không connect `pressed`, không set `disabled`, không luồng game.
## Kích thước nút do màn hình quyết định qua `custom_minimum_size`, không nằm ở đây.

const STATES: Array[StringName] = [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled"]

## Texture trạng thái bình thường; cũng được dùng lại cho các trạng thái thiếu texture riêng.
@export var texture_normal: Texture2D:
	set(value):
		texture_normal = value
		_refresh_styles()

## Texture riêng cho hover; null → dùng lại `texture_normal` với `hover_modulate`.
@export var texture_hover: Texture2D:
	set(value):
		texture_hover = value
		_refresh_styles()

## Texture riêng cho pressed; null → dùng lại `texture_normal` với `pressed_modulate` và độ lún.
@export var texture_pressed: Texture2D:
	set(value):
		texture_pressed = value
		_refresh_styles()

## Texture riêng cho disabled; null → dùng lại `texture_normal` với `disabled_modulate`.
@export var texture_disabled: Texture2D:
	set(value):
		texture_disabled = value
		_refresh_styles()

@export_group("Nine-Slice Margins")
## Biên 9-slice trái (px); 0 = kéo dãn một mảnh không cắt góc.
@export_range(0.0, 128.0, 1.0) var texture_margin_left: float = 0.0:
	set(value):
		texture_margin_left = maxf(0.0, value)
		_refresh_styles()

## Biên 9-slice trên (px); 0 = kéo dãn một mảnh không cắt góc.
@export_range(0.0, 128.0, 1.0) var texture_margin_top: float = 0.0:
	set(value):
		texture_margin_top = maxf(0.0, value)
		_refresh_styles()

## Biên 9-slice phải (px); 0 = kéo dãn một mảnh không cắt góc.
@export_range(0.0, 128.0, 1.0) var texture_margin_right: float = 0.0:
	set(value):
		texture_margin_right = maxf(0.0, value)
		_refresh_styles()

## Biên 9-slice dưới (px); 0 = kéo dãn một mảnh không cắt góc.
@export_range(0.0, 128.0, 1.0) var texture_margin_bottom: float = 0.0:
	set(value):
		texture_margin_bottom = maxf(0.0, value)
		_refresh_styles()
@export_group("")

@export_group("State Feedback")
## Tint đặt lên texture nền ở trạng thái hover khi không có `texture_hover` riêng.
@export var hover_modulate: Color = Color(1.12, 1.09, 1.03, 1.0):
	set(value):
		hover_modulate = value
		_refresh_styles()

## Tint đặt lên texture nền ở trạng thái pressed; mặc định 0.8 = tối đi 20% (feedback nhấn).
@export var pressed_modulate: Color = Color(0.8, 0.8, 0.8, 1.0):
	set(value):
		pressed_modulate = value
		_refresh_styles()

## Tint khử bão hòa và giảm độ rõ ở trạng thái disabled khi không có `texture_disabled` riêng.
@export var disabled_modulate: Color = Color(0.56, 0.55, 0.55, 0.72):
	set(value):
		disabled_modulate = value
		_refresh_styles()

## Độ lún dọc (px) ở trạng thái pressed khi dùng texture fallback từ `texture_normal`.
@export_range(0.0, 8.0, 0.5) var pressed_offset_y: float = 2.0:
	set(value):
		pressed_offset_y = maxf(0.0, value)
		_refresh_styles()
@export_group("")

## StyleBox phẳng hoặc rỗng của scene được capture lúc _ready, giữ nguyên tham chiếu resource.
var _flat_styles: Dictionary = {}


func _ready() -> void:
	# Chỉ capture style PHẲNG hoặc RỖNG do scene authored. StyleBoxTexture là override do chính
	# tool script cài ở lần mở trước (editor có thể đã lưu nó vào .tscn); capture nó sẽ làm
	# "xoá texture" trả về một texture thay vì style nền gốc của scene.
	for state in STATES:
		var authored := get_theme_stylebox(state)
		if authored is StyleBoxFlat or authored is StyleBoxEmpty:
			_flat_styles[state] = authored
	_refresh_styles()


func _refresh_styles() -> void:
	# Setter có thể chạy trước _ready; lúc đó chưa có StyleBox gốc để khôi phục.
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
	if state == &"hover_pressed":
		# Giữ khung 9-slice khi rê chuột lên nút đang bật (toggle) thay vì rơi về StyleBoxFlat hình chữ nhật.
		if texture_pressed != null:
			return _make_texture_stylebox(texture_pressed, hover_modulate, false)
		if texture_normal != null:
			return _make_texture_stylebox(texture_normal, pressed_modulate * hover_modulate, true)
		return _flat_styles.get(state) as StyleBox
	var own := get("texture_" + String(state)) as Texture2D
	if own != null:
		return _make_texture_stylebox(own, Color.WHITE, false)
	if texture_normal == null:
		return _flat_styles.get(state) as StyleBox
	match state:
		&"hover":
			return _make_texture_stylebox(texture_normal, hover_modulate, false)
		&"pressed":
			return _make_texture_stylebox(texture_normal, pressed_modulate, true)
		&"disabled":
			return _make_texture_stylebox(texture_normal, disabled_modulate, false)
		_:
			return _make_texture_stylebox(texture_normal, Color.WHITE, false)


## Dựng StyleBoxTexture theo bốn margin 9-slice đang export, hai trục STRETCH, region_rect 0,
## `modulate_color` = tint; khi `apply_press_offset` bật thì dịch nền và nhãn xuống nhẹ.
func _make_texture_stylebox(texture: Texture2D, tint: Color = Color.WHITE, apply_press_offset: bool = false) -> StyleBoxTexture:
	var style := StyleBoxTexture.new()
	style.texture = texture
	style.texture_margin_left = texture_margin_left
	style.texture_margin_top = texture_margin_top
	style.texture_margin_right = texture_margin_right
	style.texture_margin_bottom = texture_margin_bottom
	style.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	style.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	style.region_rect = Rect2()
	style.modulate_color = tint
	var has_margins := texture_margin_left > 0.0 or texture_margin_top > 0.0 \
		or texture_margin_right > 0.0 or texture_margin_bottom > 0.0
	if has_margins:
		# Đệm nội dung vừa đủ tránh đè lên đinh tán góc 9-slice mà vẫn giữ chiều cao gọn.
		var pad_left := texture_margin_left + 4.0 if texture_margin_left > 0.0 else 0.0
		var pad_right := texture_margin_right + 4.0 if texture_margin_right > 0.0 else 0.0
		var pad_top := maxf(0.0, texture_margin_top - 4.0)
		var pad_bottom := maxf(0.0, texture_margin_bottom - 4.0)
		style.content_margin_left = pad_left
		style.content_margin_right = pad_right
		if apply_press_offset and pressed_offset_y > 0.0:
			var shift := minf(pressed_offset_y, pad_bottom)
			style.content_margin_top = pad_top + shift
			style.content_margin_bottom = pad_bottom - shift
		else:
			style.content_margin_top = pad_top
			style.content_margin_bottom = pad_bottom
	if apply_press_offset and pressed_offset_y > 0.0:
		style.expand_margin_top = -pressed_offset_y
		style.expand_margin_bottom = pressed_offset_y
	return style
