@tool
extends EditorScript

## Sinh bộ cây đước / bức rễ / cụm rễ bò cho map Đầm lầy (xem tools/mangrove_builder.gd). Chạy: File → Run.
## Dựng xong chạy lại tools/build_swamp.gd để map dùng bản mới.


func _run() -> void:
	if MangroveBuilder.build_all() == OK:
		EditorInterface.get_resource_filesystem().scan()
