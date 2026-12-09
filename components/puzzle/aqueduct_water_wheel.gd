class_name AqueductWaterWheel
extends StaticBody3D

## Bánh xe nước dẫn động bởi dòng chảy từ máng nước Tây Bắc:
## - Không phản hồi đòn đánh tay/đuôi; chỉ quay khi có nước đổ xuống (`is_water_fed = true`).
## - Khi đạt ngưỡng tốc độ (`active_threshold`), `is_on = true` để kéo nâng cổng hoặc mở rương.
## - Nếu mất nguồn nước, bánh xe chậm dần rồi dừng lại và `is_on = false`.

@export var wheel: Node3D
@export var spin_speed: float = 3.8
@export var spin_up_rate: float = 4.5
@export var spin_down_rate: float = 2.6
@export var active_threshold: float = 0.25

var is_on: bool = false
var is_water_fed: bool = false
var _angular_ratio: float = 0.0


func _ready() -> void:
	add_to_group(&"no_gun_auto_aim")
	if wheel == null:
		wheel = get_node_or_null("Visual/Wheel") as Node3D


func set_water_fed(fed: bool) -> void:
	is_water_fed = fed


func _physics_process(delta: float) -> void:
	if is_water_fed:
		_angular_ratio = minf(_angular_ratio + spin_up_rate * delta, 1.0)
	else:
		_angular_ratio = maxf(_angular_ratio - spin_down_rate * delta, 0.0)
	is_on = _angular_ratio >= active_threshold
	if wheel != null and _angular_ratio > 0.001:
		wheel.rotate_z(-delta * spin_speed * _angular_ratio)
