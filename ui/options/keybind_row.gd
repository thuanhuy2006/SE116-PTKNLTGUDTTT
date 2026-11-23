@tool
class_name KeybindRow
extends HBoxContainer

## Hàng đổi phím (GDD 8.3).
## THỤ ĐỘNG: chỉ hiển thị tên hành động và chữ phím host đẩy xuống qua `set_binding()`;
## không đọc manager, không nối signal, không xử lý bàn phím, không tạo control.
## Scene là đặc tả: Title(Label) giãn hết phần còn lại, KeyButton là nút phụ.
## Đặc tả nguồn: ADR 0004 (component sở hữu bố cục) + ADR 0006 (host nối signal của control con).

## Hành động của bảng phím mà hàng này hiển thị.
@export var action: StringName = &""
## Nhãn hiển thị bên trái hàng.
@export var title := "":
	set(new_title):
		title = new_title
		_apply_title()

@onready var button: TexturedActionButton = $KeyButton
@onready var _title: Label = $Title


func _ready() -> void:
	_apply_title()


## Đặt chữ phím hiển thị trên nút (host đọc giá trị hiện tại và truyền vào).
func set_binding(text: String) -> void:
	button.text = text


func _apply_title() -> void:
	if not is_node_ready():
		return
	_title.text = title