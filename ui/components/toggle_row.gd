@tool
class_name ToggleRow
extends HBoxContainer

## Hàng bật / tắt có nhãn (GDD 8.3 - Toàn màn hình).
## THỤ ĐỘNG: chỉ dựng bố cục và hiển thị trạng thái host đẩy xuống qua `set_on()`;
## không đọc autoload, không nối signal, không xử lý input.
## Scene là đặc tả: Title(Label) giãn hết phần còn lại, Button là instance nút phụ ở chế độ toggle.
## Đặc tả nguồn: ADR 0004 (component sở hữu bố cục) + ADR 0006 (host nối signal của control con).

## Nhãn hiển thị bên trái hàng.
@export var title := "":
	set(new_title):
		title = new_title
		_apply_title()

## Chữ trên nút khi bật.
@export var text_on := "Bật":
	set(new_text):
		text_on = new_text
		_apply_text()

## Chữ trên nút khi tắt.
@export var text_off := "Tắt":
	set(new_text):
		text_off = new_text
		_apply_text()

@onready var button: TexturedActionButton = $Button
@onready var _title: Label = $Title


func _ready() -> void:
	_apply_title()
	_apply_text()


## Đặt trạng thái bật / tắt không phát `toggled` và cập nhật chữ trên nút.
func set_on(on: bool) -> void:
	button.set_pressed_no_signal(on)
	_apply_text()


func _apply_title() -> void:
	if not is_node_ready():
		return
	_title.text = title


func _apply_text() -> void:
	if not is_node_ready():
		return
	button.text = text_on if button.button_pressed else text_off
