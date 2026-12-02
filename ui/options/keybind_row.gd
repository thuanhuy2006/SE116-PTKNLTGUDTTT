@tool
class_name KeybindRow
extends HBoxContainer

## Hàng đổi phím (GDD 8.3).
## THỤ ĐỘNG: chỉ hiển thị tên hành động và chữ phím host đẩy xuống qua `set_binding()`;
## không đọc manager, không nối signal, không xử lý bàn phím, không tạo control.
## Scene là đặc tả: Title(Label) giãn hết phần còn lại, KeyButton là nút phụ, Reset là nút
## "Mặc định" của riêng hàng này – host nối `reset_button.pressed` để đặt lại đúng hành động.
## Đặc tả nguồn: ADR 0004 (component sở hữu bố cục) + ADR 0006 (host nối signal của control con) + ADR 0008 (export xem trước theo nhóm).

## Hành động của bảng phím mà hàng này hiển thị.
@export var action: StringName = &""

@export_group("Title")
## Nhãn hiển thị bên trái hàng.
@export var title := "":
	set(new_title):
		title = new_title
		_apply_title()

@export_group("Key Button")
## Chữ phím xem trước trong editor và giá trị hiển thị trên nút phím.
@export var binding_text: String = "":
	set(new_text):
		binding_text = new_text
		_apply_binding()

@export_group("Reset Button")
## Chữ nút "Mặc định" của riêng hàng này (host bấm để đặt lại đúng hành động).
@export var reset_text: String = "":
	set(new_text):
		reset_text = new_text
		_apply_reset_text()
@export_group("")

@onready var button: TexturedActionButton = $KeyButton
@onready var reset_button: TexturedActionButton = $Reset
@onready var _title: Label = $Title


func _ready() -> void:
	_apply_title()
	_apply_binding()
	_apply_reset_text()


## Đặt chữ phím hiển thị trên nút (host đọc giá trị hiện tại và truyền vào).
func set_binding(text: String) -> void:
	binding_text = text


func _apply_title() -> void:
	if not is_node_ready():
		return
	_title.text = title


func _apply_binding() -> void:
	if not is_node_ready():
		return
	button.text = binding_text


func _apply_reset_text() -> void:
	if not is_node_ready():
		return
	reset_button.text = reset_text