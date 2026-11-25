class_name SourceAll
extends Node3D

## Nguồn tổng hợp: `is_on` khi MỌI node trong `sources` đã bật (`is_on` = true; node đã bị xóa – ví dụ đồ nhặt xong –
## tính là bật). Dùng cho cửa ra của đảo (câu đố xong + dọn xong quái).

@export var sources: Array[NodePath] = []

var is_on: bool:
	get:
		for s in sources:
			var n := get_node_or_null(s)
			if n != null and not bool(n.get("is_on")):
				return false
		return true
