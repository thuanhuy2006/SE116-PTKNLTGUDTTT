@tool
extends EditorScript

## Sinh đồ trang trí Đầm lầy – xương, dừa nước, nhà sàn tre (xem tools/swamp_props_builder.gd). Chạy: File → Run.
## Dựng xong chạy lại tools/build_swamp.gd để map dùng bản mới.


func _run() -> void:
	if SwampPropsBuilder.build_all() == OK:
		EditorInterface.get_resource_filesystem().scan()
