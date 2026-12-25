@tool
class_name TitleMenu
extends Control

## Cột nút hành động của màn hình tiêu đề: Control chỉ nắm bố cục, kích thước và chỉ báo
## hover/focus thụ động (đường gạch chân vàng thuôn và hạt kim cương đầu dòng), không biết
## nút làm gì. Nền và lớp phủ làm tối lề phải do host sở hữu; component không có Backdrop.
## Bố cục cố định của màn hình tiêu đề: năm nút căn phải (size_flags_horizontal = SIZE_SHRINK_END,
## custom_minimum_size = Vector2(0, 50), font 30 đặt trong scene, spacing 10), cột neo phải-giữa
## với offset (-388, -36, -48, 254) nên cột rộng 340 và đỉnh cột luôn ở H/2 - 36. Không đọc viewport,
## không có tỉ lệ 16:9 của prototype đã nghỉ. Spacing để int vì `separation` của
## VBoxContainer là int. Host đặt instance full rect; anchors của cột lo vị trí.
## Component không connect `pressed`, không đổi scene / quit / chuột / pause / save; host lo phần đó.

@export_group("Button Column")
## Khoảng cách giữa các nút (canvas units); setter áp dụng lại bố cục.
@export var button_spacing: int = 10:
	set(value):
		button_spacing = value
		_apply_layout()

## Kích thước tối thiểu cố định của mỗi nút (canvas units); setter áp dụng lại bố cục.
@export var button_size: Vector2 = Vector2(0, 50):
	set(value):
		button_size = value
		_apply_layout()
@export_group("")

@onready var _column: VBoxContainer = %ButtonColumn
@onready var _active_indicator: Control = %ActiveIndicator
@onready var _active_underline: TextureRect = %ActiveUnderline
@onready var _active_diamond: ColorRect = %ActiveDiamond


func _ready() -> void:
	_apply_layout()
	clear_active_button()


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


## Đặt chỉ báo hover/focus (đường gạch chân vàng thuôn + kim cương đầu dòng) bám vào nút đang chọn.
func set_active_button(button: TexturedActionButton) -> void:
	if not is_node_ready() or _active_indicator == null:
		return
	if button == null or button.disabled or not button.visible:
		clear_active_button()
		return
	var btn_rect := button.get_global_rect()
	var menu_origin := global_position
	var local_pos := btn_rect.position - menu_origin
	var line_lead := 18.0
	var line_width := maxf(48.0, btn_rect.size.x + line_lead)
	_active_indicator.position = Vector2(local_pos.x - line_lead, local_pos.y)
	_active_indicator.size = Vector2(line_width, btn_rect.size.y)
	if _active_underline != null:
		_active_underline.position = Vector2(0.0, btn_rect.size.y - 5.0)
		_active_underline.size = Vector2(line_width, 2.5)
	if _active_diamond != null:
		_active_diamond.position = Vector2(0.0, (btn_rect.size.y - _active_diamond.size.y) * 0.5)
	_active_indicator.show()


## Ẩn sạch chỉ báo hover/focus khi rời chuột hoặc khi host mở lớp phủ lên trên.
func clear_active_button() -> void:
	if not is_node_ready() or _active_indicator == null:
		return
	_active_indicator.hide()
