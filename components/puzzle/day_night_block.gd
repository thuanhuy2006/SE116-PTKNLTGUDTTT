class_name DayNightBlock
extends DayNightObject

## Vật thể ngày/đêm đơn giản (Hoa Mặt trời, Cầu Ánh trăng, Hàng rào gai...).
## Toàn bộ hành vi (mờ đi + tắt va chạm khi không hoạt động) nằm ở DayNightObject.
## Thêm hiệu ứng co lại khi không hoạt động.

@export var shrink_when_inactive := true


func _on_state_changed(active: bool, instant: bool) -> void:
	if not shrink_when_inactive or _visual == null:
		return
	var target := Vector3.ONE if active else Vector3(0.6, 0.6, 0.6)
	if instant:
		_visual.scale = target
		return
	create_tween().set_trans(Tween.TRANS_BACK).tween_property(_visual, "scale", target, transition_time)
