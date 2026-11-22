@tool
class_name CircularFrameWidget
extends Control

## Frame tròn tái sử dụng (avatar, chỉ báo ngày-đêm): đĩa màu dự phòng (StyleBoxFlat bo tròn),
## ảnh tùy chọn đè lên đĩa, caption dự phòng hiện khi caption khác rỗng và chưa có ảnh.
## THỤ ĐỘNG: chỉ nhận dữ liệu qua export; không nhóm, không gameplay, không phát signal.
## Kích thước do chủ sở hữu đặt qua `diameter` (canvas units); các chỉ số bên trong (bán kính
## stylebox, cỡ chữ caption) tự suy ra từ diameter — không ghép viewport, không thêm scale.
## Circle stylebox DỰNG LẠI từ export khi đổi (giống Track của GaugeWidget: giá trị là dữ liệu
## runtime). Scene authored sẵn StyleBoxFlat cùng giá trị để đọc .tscn là thấy hình dạng; trong
## editor tool script thay override bằng bản dựng lại từ export.
## Đặc tả nguồn: ADR 0001 (sizing theo tỷ lệ chiều cao viewport) + ADR 0004 (component sở hữu bố cục).

@export var diameter: float = 120.0:
	set(v):
		diameter = v
		_refresh()

## Ảnh tùy chọn; != null → Art hiện và che caption; == null → dùng màu dự phòng.
@export var texture: Texture2D = null:
	set(v):
		texture = v
		_refresh()

## Màu đĩa khi chưa có ảnh (day: #F5A623 / night: #1A2B4C do GameHud đẩy xuống).
@export var fallback_color: Color = Color.WHITE:
	set(v):
		fallback_color = v
		_refresh()

## Caption dự phòng (vd "Foxy"); rỗng hoặc có ảnh → ẩn.
@export var caption: String = "":
	set(v):
		caption = v
		_refresh()

@onready var _circle: Panel = $Circle
@onready var _art: TextureRect = $Art
@onready var _caption_label: Label = $Caption


func _ready() -> void:
	_refresh()


func _refresh() -> void:
	if not is_node_ready():
		return # export setter có thể chạy trước _ready (giống GaugeWidget)
	# Đĩa vuông vức theo diameter; chủ sở hữu đặt kích thước cuối theo tỷ lệ viewport.
	custom_minimum_size = Vector2.ONE * diameter
	_apply_circle_style()
	_apply_art_and_caption()


func _apply_circle_style() -> void:
	if not is_node_ready():
		return
	var style := StyleBoxFlat.new()
	style.bg_color = fallback_color
	# anti_aliasing giữ mặc định engine (bật) — bán kính thuần tạo hình tròn, không tăng min size.
	var radius := roundi(diameter / 2.0)
	style.corner_radius_top_left = radius
	style.corner_radius_top_right = radius
	style.corner_radius_bottom_right = radius
	style.corner_radius_bottom_left = radius
	_circle.add_theme_stylebox_override("panel", style)


func _apply_art_and_caption() -> void:
	if not is_node_ready():
		return
	var has_texture := texture != null
	_art.texture = texture
	_art.visible = has_texture
	_caption_label.text = caption
	_caption_label.visible = not has_texture and caption != ""
	_caption_label.add_theme_font_size_override("font_size", maxi(1, roundi(diameter * 0.12)))
