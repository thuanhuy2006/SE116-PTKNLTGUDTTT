class_name LightReveal
extends Node3D

## Phần thưởng chỉ hiện khi đèn lồng được thắp (map Rừng đêm): mọi node con (rương, Hổ phách…) ẩn hẳn – không thấy,
## không chạm, không nhặt được – cho tới khi đèn `lamp` sáng; lúc đó hiện ra kèm hiệu ứng bật lên. Cho người chơi lý do
## thắp cả những đèn không chặn đường.

@export var lamp: NodePath

var _shown := false
var _check := 0.0


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	_set_active(false)


func _process(delta: float) -> void:
	if _shown or Engine.is_editor_hint():
		return
	_check -= delta
	if _check > 0.0:
		return
	_check = 0.25
	var l := get_node_or_null(lamp)
	if l != null and l.get("is_on") == true:
		_shown = true
		_set_active(true)
		scale = Vector3.ONE * 0.2
		var tw := create_tween()
		tw.tween_property(self, "scale", Vector3.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _set_active(on: bool) -> void:
	visible = on
	for c in get_children():
		c.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
	for cs in find_children("*", "CollisionShape3D", true, false):
		(cs as CollisionShape3D).set_deferred("disabled", not on)
	for a in find_children("*", "Area3D", true, false):
		(a as Area3D).set_deferred("monitoring", on)
		(a as Area3D).set_deferred("monitorable", on)
