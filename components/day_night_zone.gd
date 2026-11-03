class_name DayNightZone
extends Area3D

## Khu ngày đêm (GDD 3.8, 9.5): chỉ khi Foxy đứng trong khu thì phím `time_switch` mới đổi được giờ.
## Rời khu: cả màn trở lại ban ngày nhưng khu NHỚ trạng thái của nó; quay lại thì khu khôi phục giờ đã chọn.
## Vật đổi theo giờ (DayNightObject) và quái đêm (NightSpawner) đặt bên trong khu.
## Màn có khu này phải tắt `handle_input` của `day_night_cylce.gd` (đèn mặt trời).
## Hình khối khu: CollisionShape3D con (thường là BoxShape3D cao để phủ hết chiều cao).

signal player_entered
signal player_exited
signal zone_time_changed(night: bool)

## Tên hiển thị trên HUD
@export var zone_name := "Khu ngày đêm"
## Trạng thái ban đầu của khu
@export var start_night := false

var player_inside := false
var zone_night := false


func _ready() -> void:
	add_to_group("day_night_zone")
	collision_layer = 0
	collision_mask = 1 | 2
	monitorable = false
	zone_night = start_night
	body_entered.connect(_on_enter)
	body_exited.connect(_on_exit)


func _unhandled_input(event: InputEvent) -> void:
	if not player_inside or not InputMap.has_action("time_switch"):
		return
	if event.is_action_pressed("time_switch"):
		toggle()
		get_viewport().set_input_as_handled()


func toggle() -> void:
	if DayNight.is_switching:
		return
	zone_night = not DayNight.is_night
	DayNight.set_night(zone_night)
	zone_time_changed.emit(zone_night)


func _on_enter(b: Node3D) -> void:
	if not b.is_in_group("player"):
		return
	player_inside = true
	player_entered.emit()
	if zone_night != DayNight.is_night:
		_set_when_ready(zone_night)
	get_tree().call_group("hud", "flash_message", "%s – bấm Q để đổi ngày / đêm" % zone_name, 2.2)


func _on_exit(b: Node3D) -> void:
	if not b.is_in_group("player"):
		return
	player_inside = false
	player_exited.emit()
	if DayNight.is_night:
		_set_when_ready(false)


## Đang đổi giờ dở thì chờ xong rồi mới đổi
func _set_when_ready(night: bool) -> void:
	while DayNight.is_switching:
		await get_tree().process_frame
	if (player_inside and night != zone_night) or (not player_inside and night):
		return
	DayNight.set_night(night)


## Vị trí `pos` có nằm trong khu không
func contains(pos: Vector3) -> bool:
	for c in get_children():
		if c is CollisionShape3D and (c as CollisionShape3D).shape is BoxShape3D:
			var cs := c as CollisionShape3D
			var local := cs.global_transform.affine_inverse() * pos
			var half := ((cs.shape as BoxShape3D).size) / 2.0
			if absf(local.x) <= half.x and absf(local.y) <= half.y and absf(local.z) <= half.z:
				return true
	return false
