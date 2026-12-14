extends StaticBody3D

## Bệ đích phụ của bàn ray (RailLayout.side_goals, 12/2026): cầu dừng ở đây thì bật `is_on` (nguồn cho rương / cổng),
## cầu vẫn đẩy đi tiếp được. Trạng thái lưu qua SaveManager như mọi câu đố.

signal activated

@export var cell := Vector2i.ZERO
var is_on := false


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	var sm := get_node_or_null(^"/root/SaveManager")
	if sm != null and bool(sm.call(&"is_cleared", self)):
		_set_lit(true)


func activate() -> void:
	if is_on:
		return
	_set_lit(true)
	var sm := get_node_or_null(^"/root/SaveManager")
	if sm != null:
		sm.call(&"mark_cleared", self)
	activated.emit()


func _set_lit(v: bool) -> void:
	is_on = v
	var aura := get_node_or_null("GoalAuraLight") as OmniLight3D
	if aura != null:
		aura.light_color = Color(1.0, 0.85, 0.2) if v else Color(0.95, 0.25, 0.2)
		aura.light_energy = 4.0 if v else 2.0
