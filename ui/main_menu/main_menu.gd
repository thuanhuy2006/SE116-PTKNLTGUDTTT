@tool
class_name MainMenu
extends Control

## Menu chính: Control chỉ nắm bố cục và kích thước, không biết nút làm gì.
## Tool script: mở scene trong editor thấy ngay cột nút đã giải bố cục; nguồn chiều cao là
## rect của chính root (D1), runtime vẫn dùng get_viewport_rect().
## Cột bốn nút tỉ lệ 16:9 căn giữa: chiều cao nút tính theo chiều cao viewport nhưng không
## bao giờ thấp hơn `button_min_width`; spacing để int vì `separation` của VBoxContainer là int.
## Component không connect `pressed`, không đổi scene / quit / chuột / pause / save — host lo phần đó.

const ASPECT_RATIO := 16.0 / 9.0

## Chiều cao nút mong muốn tính theo tỉ lệ chiều cao viewport, trước khi xét minimum.
@export var button_height_ratio: float = 0.1:
	set(v):
		button_height_ratio = v
		refresh_layout()

## Chiều rộng nút tối thiểu (canvas units); chiều cao suy ra từ tỉ lệ 16:9.
@export var button_min_width: float = 115.0:
	set(v):
		button_min_width = v
		refresh_layout()

## Khoảng cách cố định giữa các nút (canvas units); int vì theme constant `separation` là int.
@export var button_spacing: int = 12:
	set(v):
		button_spacing = v
		refresh_layout()

@onready var _column: VBoxContainer = %ButtonColumn


func _ready() -> void:
	resized.connect(refresh_layout)
	refresh_layout()


## Tính lại separation và kích thước 16:9 cho mọi TexturedActionButton trong cột; công khai
## để host gọi sau khi thêm / bớt nút lúc runtime. Sự kiện `resized` của root cũng gọi hàm này;
## setter export gọi lại để sửa inspector thấy ngay.
func refresh_layout() -> void:
	if not is_node_ready():
		return # setter export và resized có thể chạy trước _ready
	_column.add_theme_constant_override("separation", button_spacing)
	var viewport_height: float
	if Engine.is_editor_hint():
		viewport_height = size.y # trong editor get_viewport_rect() là SubViewport của editor (D1)
	else:
		viewport_height = get_viewport_rect().size.y
	# Tính theo chiều cao: cột bốn nút 16:9 bị giới hạn bởi chiều cao, không phải chiều rộng.
	var width := maxf(button_min_width, viewport_height * button_height_ratio * ASPECT_RATIO)
	var button_size := Vector2(width, width / ASPECT_RATIO)
	for child in _column.get_children():
		if child is TexturedActionButton:
			child.custom_minimum_size = button_size


## Tra nút theo tên node để host nối signal; trả null khi tên không tồn tại
## hoặc node đó không phải TexturedActionButton.
func get_button(button_name: StringName) -> TexturedActionButton:
	return _column.get_node_or_null(NodePath(String(button_name))) as TexturedActionButton
