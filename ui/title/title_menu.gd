@tool
class_name TitleMenu
extends Control

## Cột nút hành động của màn hình tiêu đề: Control chỉ nắm bố cục và kích thước,
## không biết nút làm gì. Nền do host sở hữu; component không có Backdrop.
## Bố cục cố định của màn hình tiêu đề: năm nút 300x58 (thêm "Chế độ Vô Tận" – TICKET-01 Endless),
## font 28 đặt trong scene, spacing 14, cột soi gương VBox cũ với anchors centre và offset
## (-150, -60, 150, 302) nên đỉnh cột luôn ở H/2 - 60. Không đọc viewport, không có
## tỉ lệ 16:9 của prototype đã nghỉ. Spacing để int vì `separation` của
## VBoxContainer là int. Host đặt instance full rect; anchors của cột lo vị trí.
## Component không connect `pressed`, không đổi scene / quit / chuột / pause / save; host lo phần đó.

@export_group("Button Column")
## Khoảng cách giữa các nút (canvas units); setter áp dụng lại bố cục.
@export var button_spacing: int = 14:
	set(value):
		button_spacing = value
		_apply_layout()

## Kích thước tối thiểu cố định của mỗi nút (canvas units); setter áp dụng lại bố cục.
@export var button_size: Vector2 = Vector2(300, 58):
	set(value):
		button_size = value
		_apply_layout()
@export_group("")

@onready var _column: VBoxContainer = %ButtonColumn


func _ready() -> void:
	_apply_layout()


## Áp separation và kích thước nút cho cột; setter export gọi lại để inspector thấy ngay
## khi chạy.
func _apply_layout() -> void:
	if not is_node_ready():
		return # setter export có thể chạy trước _ready
	_column.add_theme_constant_override("separation", button_spacing)
	for child in _column.get_children():
		if child is TexturedActionButton:
			child.custom_minimum_size = button_size


## Tra nút theo tên node để host nối signal; trả null khi tên không tồn tại
## hoặc node đó không phải TexturedActionButton.
func get_button(button_name: StringName) -> TexturedActionButton:
	return _column.get_node_or_null(NodePath(String(button_name))) as TexturedActionButton
