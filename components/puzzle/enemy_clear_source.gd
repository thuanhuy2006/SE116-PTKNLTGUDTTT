class_name EnemyClearSource
extends Node3D

## Nguồn cho RootGate: `is_on` = mọi quái trong `enemies` đã bị hạ (thanh tẩy / đã bị xóa khỏi cây).
## Dùng cho cổng mở khi dọn sạch một nhóm quái (ví dụ 2 Sói đêm canh lối xuống cầu treo).
## Gán `zone` thì hạ hết quái xong khu ngày đêm tự chuyển giờ (sói đêm bị hạ → trời sáng).

signal cleared

@export var enemies: Array[NodePath] = []
## Khu ngày đêm (DayNightZone) – gán thì hạ hết quái xong trời tự chuyển về `clear_to_night` (mặc định ban ngày)
@export var zone: NodePath
@export var clear_to_night := false
@export var clear_delay := 1.2

var is_on := false


func _ready() -> void:
	if SaveManager.is_cleared(self):
		is_on = true
		for p in enemies:
			var e := get_node_or_null(p)
			if e != null and is_instance_valid(e):
				e.queue_free()
		cleared.emit.call_deferred()


func _physics_process(_delta: float) -> void:
	if is_on:
		return
	for p in enemies:
		var e := get_node_or_null(p)
		if e != null and is_instance_valid(e) and not (e.has_method("is_dead") and e.call("is_dead")):
			return
	is_on = true
	SaveManager.mark_cleared(self)
	cleared.emit()
	var z := get_node_or_null(zone) if not zone.is_empty() else null
	if z != null and z.has_method("force_time"):
		await get_tree().create_timer(clear_delay).timeout
		z.call("force_time", clear_to_night)
