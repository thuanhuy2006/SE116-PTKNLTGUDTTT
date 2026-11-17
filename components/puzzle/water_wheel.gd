class_name WaterWheel
extends StaticBody3D

## Cối xay nước: quật đuôi thì quay `spin_time` giây (ban đêm nước dâng nên quay lâu hơn).
## Đang quay thì `is_on = true` (nguồn cho LiftPlatform / RootGate).

@export var wheel: Node3D
@export var spin_time_day := 3.0
@export var spin_time_night := 4.0

var is_on := false
var _left := 0.0


func _ready() -> void:
	add_to_group("tail_hittable")


func on_tail_hit(_from: Vector3, _from_echo: bool) -> void:
	var dn := get_node_or_null("/root/DayNight") if is_inside_tree() else null
	var is_night: bool = (dn != null and dn.get("is_night") == true)
	_left = spin_time_night if is_night else spin_time_day


func _physics_process(delta: float) -> void:
	_left = maxf(_left - delta, 0.0)
	is_on = _left > 0.0
	if wheel and is_on:
		# Quay chậm dần trong giây cuối (tín hiệu sắp dừng)
		wheel.rotate_z(-delta * 4.0 * minf(_left, 1.0))
