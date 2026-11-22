class_name BossStatusBar
extends Control

## Thanh máu boss (phải-dưới, ẩn mặc định): host một GaugeWidget giữ nguyên mặc định component
## — cùng màu, cùng hoạt ảnh hai giai đoạn như máu người chơi (stories 10, 14). set_value
## chuyển tiếp thẳng; set_active bật/tắt visible. Gauge vẫn cập nhật khi thanh đang ẩn, nên
## giá trị xếp hàng hiện ngay lập tức khi trận gặp boss bắt đầu (story 15).
## Đặc tả nguồn: brain/tracks/hud/plan.md §"BossStatusBar".

@export var bar_width_ratio: float = 0.3889
@export var bar_height_ratio: float = 0.0222
@export var margin_ratio: float = 0.0185

@onready var _gauge: GaugeWidget = %Gauge


## Đặt cỡ gauge theo chiều cao viewport; trả về size thanh cho GameHud đặt vị trí bottom-right.
func apply_viewport_height(h: float) -> Vector2:
	_gauge.custom_minimum_size = Vector2(bar_width_ratio * h, bar_height_ratio * h)
	size = _gauge.custom_minimum_size
	return size


func set_value(current: float, max_val: float) -> void:
	_gauge.set_value(current, max_val)


func set_active(active: bool) -> void:
	visible = active
