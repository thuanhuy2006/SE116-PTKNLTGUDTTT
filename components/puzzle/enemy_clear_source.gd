class_name EnemyClearSource
extends Node3D

## Nguồn cho RootGate: `is_on` = mọi quái trong `enemies` đã bị hạ (thanh tẩy / đã bị xóa khỏi cây).
## Dùng cho cổng mở khi dọn sạch một nhóm quái (ví dụ 2 Sói tinh anh trên tán cây chặn đầu cầu treo).

signal cleared

@export var enemies: Array[NodePath] = []

var is_on := false


func _physics_process(_delta: float) -> void:
	if is_on:
		return
	for p in enemies:
		var e := get_node_or_null(p)
		if e != null and is_instance_valid(e) and not (e.has_method("is_dead") and e.call("is_dead")):
			return
	is_on = true
	cleared.emit()
