@tool
extends EditorScript

## Dựng bộ tài nguyên 3D Sa mạc và màn chơi chính thức `res://levels/desert/desert_region.tscn`
## (192 × 132 ô = 384m × 264m, 17 khu vực, độ cao 0m – 56m).
## Cách chạy trong Godot Editor: mở file này trong Script Editor → File → Run (Ctrl+Shift+X).

const BUILDER := preload("res://tools/desert_region_builder.gd")
const OVERWRITE := true


func _run() -> void:
	var builder := BUILDER.new()
	var err: Error = builder.build(BUILDER.OUTPUT, OVERWRITE)
	if err == OK:
		EditorInterface.get_resource_filesystem().scan()
		EditorInterface.open_scene_from_path(BUILDER.OUTPUT)
	else:
		push_error("Dựng màn chơi Sa Mạc lỗi: %s" % error_string(err))
