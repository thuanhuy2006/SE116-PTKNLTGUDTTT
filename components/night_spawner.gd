class_name NightSpawner
extends Node3D

## Quái chỉ xuất hiện ban đêm (GDD 5.1.2 – tinh anh ban đêm). Các ForestEnemy con hiện ra khi trời tối,
## trời sáng thì lui đi (ẩn, về chỗ cũ, hồi máu). Quái đã bị thanh tẩy thì không quay lại.


func _ready() -> void:
	DayNight.time_changed.connect(_on_time_changed)
	_apply.call_deferred(DayNight.is_night, true)


func _on_time_changed(night: bool) -> void:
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
			e.hp = e.max_hp
			e.set_active(false)


## Còn quái đêm nào chưa bị thanh tẩy không
func remaining() -> int:
	var n := 0
	for c in get_children():
		if c is ForestEnemy and not (c as ForestEnemy).is_dead():
			n += 1
	return n
