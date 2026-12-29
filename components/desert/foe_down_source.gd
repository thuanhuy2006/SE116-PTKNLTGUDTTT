class_name FoeDownSource
extends Node

## Nguồn cho rương / cổng (`is_on`): mọi quái trong `foes` đã bị hạ. Con đã biến mất khỏi màn (hạ từ lượt trước, Level gỡ đi) cũng
## tính là đã hạ nên không bao giờ kẹt khóa. Không tự lưu gì, không lia camera.

@export var foes: Array[NodePath] = []

var is_on := false


func _physics_process(_delta: float) -> void:
	for p in foes:
		var e := get_node_or_null(p)
		if e != null and not e.is_queued_for_deletion() and not (e.has_method("is_dead") and e.call("is_dead")):
			return
	set_physics_process(false)
	is_on = true
