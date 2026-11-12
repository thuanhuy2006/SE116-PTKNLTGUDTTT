extends StaticBody3D

## Cọc buộc dây neo của HangingLog: chém → dây tuột, khúc gỗ rơi.

var log_node: Node


func on_tail_hit(_from: Vector3, _from_echo: bool) -> void:
	if log_node and not bool(log_node.get("is_dropped")):
		var t := create_tween()
		t.tween_property(self, "rotation:z", 0.25, 0.08)
		t.tween_property(self, "rotation:z", 0.12, 0.15)
		log_node.call("release")


## Dùng cho InteractHighlight
func can_highlight() -> bool:
	return log_node != null and not bool(log_node.get("is_dropped"))
