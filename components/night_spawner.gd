class_name NightSpawner
extends Node3D

## Quái chỉ xuất hiện ban đêm (GDD 5.1.2 – tinh anh ban đêm). Các ForestEnemy con hiện ra khi trời tối,
## trời sáng thì lui đi (ẩn, về chỗ cũ). Quái đã bị hạ thì không quay lại.

## Trời sáng thì quái hồi đầy máu (tắt = giữ nguyên máu, để bẫy gai ngày đêm có ý nghĩa)
@export var heal_on_day := false
## Chờ bấy nhiêu giây sau khi trời sáng mới cho quái lui (để thấy quái trúng bẫy / choáng)
@export var hide_delay := 1.2


func _ready() -> void:
	DayNight.time_changed.connect(_on_time_changed)
	_apply.call_deferred(DayNight.is_night, true)


func _on_time_changed(night: bool) -> void:
	if not night and hide_delay > 0.0:
		await get_tree().create_timer(hide_delay).timeout
		if DayNight.is_night:
			return
	_apply(night, false)


func _apply(night: bool, instant: bool) -> void:
	for c in get_children():
		var e := c as ForestEnemy
		if e == null or e.is_dead():
			continue
		if night and not e.active:
			if instant:
				e.set_active(true)
			else:
				e.spawn_in()
		elif not night and e.active:
			e.global_position = e.home
			e.velocity = Vector3.ZERO
			if heal_on_day:
				e.hp = e.max_hp
			e.set_active(false)


## Còn quái đêm nào chưa bị thanh tẩy không
func remaining() -> int:
	var n := 0
	for c in get_children():
		if c is ForestEnemy and not (c as ForestEnemy).is_dead():
			n += 1
	return n
