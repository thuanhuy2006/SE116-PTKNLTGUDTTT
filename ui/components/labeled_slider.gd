@tool
class_name LabeledSlider
extends VBoxContainer

## Hàng trượt có nhãn và giá trị phần trăm (GDD 8.3 - Cài đặt).
## THỤ ĐỘNG: chỉ dựng bố cục và hiển thị giá trị host đẩy xuống qua `set_value()`;
## không đọc autoload, không nối signal, không xử lý input.
## Scene là đặc tả: Head(HBox) gồm Title + Value, Slider(HSlider) nằm dưới.
## Đặc tả nguồn: ADR 0004 (component sở hữu bố cục) + ADR 0006 (host nối signal của control con) + ADR 0008 (export xem trước theo nhóm).

@export_group("Title")
## Nhãn hiển thị bên trái hàng.
@export var title := "":
	set(new_title):
		title = new_title
		_apply_title()

@export_group("Slider")
## Giá trị xem trước trong editor và giá trị host đẩy xuống, thang 0..100.
@export_range(0.0, 100.0, 1.0) var value := 0.0:
	set(new_value):
		value = new_value
		_apply_value()
@export_group("")

@onready var slider: HSlider = $Slider
@onready var _title: Label = $Head/Title
@onready var _value_label: Label = $Head/Value


func _ready() -> void:
	_apply_title()
	# Đồng bộ thanh trượt với export khi mở scene trong editor hoặc lúc chạy.
	_apply_value()


## Đặt giá trị không phát `value_changed` và cập nhật nhãn phần trăm.
func set_value(new_value: float) -> void:
	value = new_value


func _apply_title() -> void:
	if not is_node_ready():
		return
	_title.text = title


func _apply_value() -> void:
	if not is_node_ready():
		return
	slider.set_value_no_signal(value)
	_value_label.text = "%d%%" % int(value)
