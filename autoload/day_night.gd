extends Node

## Phát ra TRƯỚC khi đổi giờ (dùng để vật thể rung cảnh báo)
signal time_changing(to_night: bool)
## Phát ra khi đã đổi giờ xong
signal time_changed(is_night: bool)

## Thời gian cảnh báo trước khi đổi (giây)
var warning_time := 0.5
## Thời gian chờ giữa 2 lần đổi, tránh spam nút (giây)
var cooldown := 0.2
## > 0 thì tự động đổi ngày/đêm sau mỗi khoảng thời gian này. 0 = người chơi tự bấm
var auto_cycle_length := 0.0

var is_night := false
var is_switching := false
var _auto_timer := 0.0

func _process(delta: float) -> void:
	if auto_cycle_length <= 0.0 or is_switching:
		return
	_auto_timer += delta
	if _auto_timer >= auto_cycle_length:
		_auto_timer = 0.0
		toggle()


func toggle() -> void:
	set_night(not is_night)


func set_night(night: bool) -> void:
	if is_switching or night == is_night:
		return
	is_switching = true
	time_changing.emit(night)
	await get_tree().create_timer(warning_time).timeout
	is_night = night
	time_changed.emit(is_night)
	await get_tree().create_timer(cooldown).timeout
	is_switching = false
