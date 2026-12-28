class_name FoeDownSource
extends Node

## Nguồn cho rương / cổng (`is_on`): mọi quái trong `foes` đã bị hạ. Con đã biến mất khỏi màn (hạ từ lượt trước, Level gỡ đi) cũng
## tính là đã hạ nên không bao giờ kẹt khóa. Không tự lưu gì.

@export var foes: Array[NodePath] = []
## Hạ hết thì lia camera tới đây một lần (rương thưởng) rồi mới mở – trống = mở ngay
@export var focus: NodePath

var is_on := false


func _physics_process(_delta: float) -> void:
	for p in foes:
		var e := get_node_or_null(p)
		if e != null and not e.is_queued_for_deletion() and not (e.has_method("is_dead") and e.call("is_dead")):
			return
	set_physics_process(false)
	var at := get_node_or_null(focus) as Node3D
	if at == null:
		is_on = true
		return
	await get_tree().create_timer(0.7, false).timeout      # thấy trọn con cuối gục đã
	if is_inside_tree() and is_instance_valid(at):
		CameraFocus.show(self, at.global_position, 1.5, func() -> void: is_on = true)
