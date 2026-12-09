@tool
class_name ChoiceRow
extends HBoxContainer

## Hàng chọn một trong vài mức có nhãn (Cài đặt – chất lượng đồ họa Thấp / Vừa / Cao).
## THỤ ĐỘNG: chỉ dựng bố cục và hiển thị mức host đẩy xuống qua `set_index()`;
## không đọc autoload, không nối signal, không xử lý input. Host nối `button.pressed` để đổi mức.
## Scene là đặc tả: Title(Label) giãn hết phần còn lại, Button là instance nút phụ hiện tên mức đang chọn.
## Đặc tả nguồn: ADR 0004 (component sở hữu bố cục) + ADR 0006 (host nối signal của control con) + ADR 0008 (export xem trước theo nhóm).

@export_group("Title")
## Nhãn hiển thị bên trái hàng.
@export var title := "":
	set(new_title):
		title = new_title
		_apply_title()

@export_group("Button")
## Tên các mức theo thứ tự.
@export var choices: PackedStringArray = PackedStringArray(["Thấp", "Vừa", "Cao"]):
	set(new_choices):
		choices = new_choices
		_apply_index()

## Mức đang chọn (chỉ số trong `choices`).
@export var index: int = 0:
	set(new_index):
		index = new_index
		_apply_index()
@export_group("")

@onready var button: TexturedActionButton = $Button
@onready var _title: Label = $Title


func _ready() -> void:
	_apply_title()
	_apply_index()


## Đặt mức đang chọn (không phát signal) và cập nhật chữ trên nút.
func set_index(new_index: int) -> void:
	index = new_index


## Chỉ số mức kế tiếp (vòng lại mức đầu sau mức cuối).
func next_index() -> int:
	return (index + 1) % maxi(choices.size(), 1)


func _apply_title() -> void:
	if not is_node_ready():
		return
	_title.text = title


func _apply_index() -> void:
	if not is_node_ready():
		return
	button.text = choices[clampi(index, 0, choices.size() - 1)] if choices.size() > 0 else ""
