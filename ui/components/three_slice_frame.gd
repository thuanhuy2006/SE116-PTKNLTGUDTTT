@tool
class_name ThreeSliceFrame
extends Control

## Khung ảnh 3 lát ngang: đầu trái [0, slice_left) và đuôi phải [slice_right, rộng ảnh) giữ đúng
## tỷ lệ (scale theo chiều cao node), chỉ đoạn giữa [slice_left, slice_right) bị kéo dài → thanh dài
## bao nhiêu cũng không méo đầu rồng / mũi nhọn. Đoạn giữa nên chọn chỗ viền thẳng trơn.
## `aperture` = ô trống bên trong khung (pixel ảnh) – nơi đặt thanh máu; `fit_aperture` đặt khung
## sao cho ô trống trùng đúng một hình chữ nhật cho trước.

@export var texture: Texture2D = null:
	set(v):
		texture = v
		queue_redraw()
## Pixel ảnh (trục x) bắt đầu / kết thúc đoạn giữa được kéo dài
@export var slice_left: float = 0.0:
	set(v):
		slice_left = v
		queue_redraw()
@export var slice_right: float = 0.0:
	set(v):
		slice_right = v
		queue_redraw()
## Ô trống bên trong khung, tính bằng pixel ảnh
@export var aperture: Rect2 = Rect2():
	set(v):
		aperture = v
		queue_redraw()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func tex_size() -> Vector2:
	return texture.get_size() if texture != null else Vector2.ONE


## Hệ số pixel ảnh → canvas khi khung cao `h`.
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


## Đặt vị trí + cỡ khung (trong hệ tọa độ cha) để ô trống phủ đúng `rect`. Scale lấy theo chiều cao.
func fit_aperture(rect: Rect2) -> float:
	var s := rect.size.y / maxf(aperture.size.y, 1.0)
	var w := overhang_left(s) + rect.size.x + overhang_right(s)
	position = rect.position - Vector2(overhang_left(s), overhang_top(s))
	size = Vector2(w, tex_size().y * s)
	queue_redraw()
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


func _draw() -> void:
	if texture == null or size.y <= 0.0:
		return
	var ts := tex_size()
	var s := scale_for_height(size.y)
	var lw := slice_left * s
	var rw := (ts.x - slice_right) * s
	var mid := size.x - lw - rw
	if mid < 0.0:
		# quá ngắn: thu 2 đầu lại cho vừa (hiếm – thanh luôn dài hơn 2 đầu cộng lại)
		var k := size.x / maxf(lw + rw, 0.001)
		lw *= k
		rw *= k
		mid = 0.0
	draw_texture_rect_region(texture, Rect2(0, 0, lw, size.y), Rect2(0, 0, slice_left, ts.y))
	if mid > 0.0:
		draw_texture_rect_region(texture, Rect2(lw, 0, mid, size.y), Rect2(slice_left, 0, slice_right - slice_left, ts.y))
	draw_texture_rect_region(texture, Rect2(size.x - rw, 0, rw, size.y), Rect2(slice_right, 0, ts.x - slice_right, ts.y))
