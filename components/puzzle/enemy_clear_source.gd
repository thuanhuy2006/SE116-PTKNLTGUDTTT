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
## Vùng canh (x0, z0, x1, z1 – mét thế giới, 12/2026). Khi quái trong `enemies` còn sống và Foxy đứng trong vùng này:
## - đang ĐÊM: chặn gọi trời sáng (sói đêm sẽ biến mất → không hạ được → cổng không mở → kẹt vì hết năng lượng đổi giờ);
## - đang NGÀY (save cũ / lỡ về ngày): đổi sang đêm KHÔNG tốn năng lượng để quái hiện lại.
## Vector4.ZERO = tắt. Chỉ áp dụng cho khu `zone`.
@export var guard_rect := Vector4.ZERO
@export_multiline var guard_text := "Bầy sói đang canh lối – phải hạ chúng trước, trời mới sáng được."
@export_multiline var guard_free_text := "Bầy sói vẫn còn đó – trời tối lại để tìm chúng."

var is_on := false


func _ready() -> void:
	add_to_group(&"day_night_guard")
	if SaveManager.is_cleared(self):
		is_on = true
		for p in enemies:
			var e := get_node_or_null(p)
			if e != null and is_instance_valid(e):
				e.queue_free()
		cleared.emit.call_deferred()


## Luật đổi giờ của vùng canh cho khu `z` tại vị trí `pos` khi giờ hiện tại là `night`:
## 0 = không can thiệp · 1 = chặn · 2 = cho đổi miễn phí (không tốn năng lượng)
func time_switch_rule(z: Node, pos: Vector3, night: bool) -> int:
	if is_on or guard_rect == Vector4.ZERO or zone.is_empty() or get_node_or_null(zone) != z:
		return 0
	if pos.x < guard_rect.x or pos.x > guard_rect.z or pos.z < guard_rect.y or pos.z > guard_rect.w:
		return 0
	return 1 if night else 2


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
