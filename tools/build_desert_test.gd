@tool
extends EditorScript

## Dựng bộ tài nguyên 3D Sa mạc và màn chơi thử nghiệm `res://levels/test/desert_test.tscn`.
## Cách chạy trong Godot Editor: mở file này trong Script Editor → File → Run (Ctrl+Shift+X).

const ASSET_BUILDER := preload("res://tools/desert_asset_builder.gd")
const TEST_BUILDER := preload("res://tools/desert_test_builder.gd")


func _run() -> void:
	var err: Error = ASSET_BUILDER.build_all()
	if err != OK:
		push_error("Lỗi khi tạo bộ tài nguyên sa mạc: %s" % error_string(err))
		return
	var builder := TEST_BUILDER.new()
	err = builder.build()
	if err == OK:
		EditorInterface.get_resource_filesystem().scan()
		EditorInterface.open_scene_from_path(TEST_BUILDER.OUTPUT)
	else:
		push_error("Dựng màn thử sa mạc lỗi: %s" % error_string(err))
