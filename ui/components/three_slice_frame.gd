@tool
class_name ThreeSliceFrame
extends TextureRect

## Khung ảnh 3 lát ngang dùng shader (GL Compatibility, không dùng _draw): đầu trái [0, slice_left)
## và đuôi phải [slice_right, rộng ảnh) giữ đúng tỷ lệ khi kéo dài đoạn giữa [slice_left, slice_right).
## Vật liệu ShaderMaterial (three_slice_frame.gdshader) được gán trong scene .tscn.
## `aperture` là ô trống bên trong khung (pixel ảnh) — `fit_aperture` căn khung ôm khít hình chữ nhật.

## Pixel ảnh (trục x) bắt đầu / kết thúc đoạn giữa được kéo dài
@export var slice_left: float = 0.0:
	set(v):
		slice_left = v
		_sync_shader()
@export var slice_right: float = 0.0:
	set(v):
		slice_right = v
		_sync_shader()
## Ô trống bên trong khung, tính bằng pixel ảnh
@export var aperture: Rect2 = Rect2():
	set(v):
		aperture = v
		_sync_shader()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_SCALE
	resized.connect(_sync_shader)
	_sync_shader()


func tex_size() -> Vector2:
	return texture.get_size() if texture != null else Vector2.ONE


## Hệ số pixel ảnh sang canvas khi khung cao `h`.
func scale_for_height(h: float) -> float:
	return h / maxf(tex_size().y, 1.0)


## Độ dày khung (canvas) phía trên / dưới / trái / phải ô trống khi scale `s`.
func overhang_top(s: float) -> float:
	return aperture.position.y * s


func overhang_bottom(s: float) -> float:
	return (tex_size().y - aperture.end.y) * s


func overhang_left(s: float) -> float:
	return aperture.position.x * s


func overhang_right(s: float) -> float:
	return (tex_size().x - aperture.end.x) * s


## Đặt vị trí và cỡ khung (trong hệ tọa độ cha) để ô trống phủ đúng `rect`. Scale lấy theo chiều cao.
func fit_aperture(rect: Rect2) -> float:
	var s := rect.size.y / maxf(aperture.size.y, 1.0)
	var w := overhang_left(s) + rect.size.x + overhang_right(s)
	position = rect.position - Vector2(overhang_left(s), overhang_top(s))
	size = Vector2(w, tex_size().y * s)
	_sync_shader()
	return s


## Đổi pixel ảnh (trục x) sang tọa độ x trong node theo cách cắt 3 lát hiện tại.
func map_x(px: float) -> float:
	var ts := tex_size()
	var s := scale_for_height(size.y)
	if px <= slice_left:
		return px * s
	if px >= slice_right:
		return size.x - (ts.x - px) * s
	var mid_w := maxf(0.0, size.x - slice_left * s - (ts.x - slice_right) * s)
	return slice_left * s + (px - slice_left) / maxf(slice_right - slice_left, 1.0) * mid_w


## Đẩy tham số cắt 3 lát sang ShaderMaterial gán từ scene.
func _sync_shader() -> void:
	var sm := material as ShaderMaterial
	if sm == null:
		return
	var ts := tex_size()
	var tw := maxf(ts.x, 1.0)
	var th := maxf(ts.y, 1.0)
	var nh := maxf(size.y, 1.0)
	sm.set_shader_parameter("slice_left_uv", clampf(slice_left / tw, 0.0, 1.0))
	sm.set_shader_parameter("slice_right_uv", clampf(slice_right / tw, 0.0, 1.0))
	sm.set_shader_parameter("node_aspect", maxf(size.x, 1.0) / nh)
	sm.set_shader_parameter("tex_aspect", tw / th)
