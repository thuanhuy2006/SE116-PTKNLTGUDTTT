@tool
extends EditorScript

## Dựng khung màn Rừng ra levels/forest/forest_1.tscn từ bản đồ trong tools/forest_map_builder.gd.
## Cách chạy: mở file này trong Script Editor → File → Run (Ctrl+Shift+X). Kết quả ở bảng Output.
## Sửa bản đồ (HEIGHT_MAP, PATHS, STAIRS, TREES...) trong forest_map_builder.gd rồi chạy lại.

## Ghi đè file cũ. Cẩn thận: mọi chỉnh sửa tay trong forest_1.tscn sẽ mất.
const OVERWRITE := false


func _run() -> void:
	var err := ForestMapBuilder.new().build(ForestMapBuilder.OUTPUT, OVERWRITE)
	if err == OK:
		EditorInterface.get_resource_filesystem().scan()
		EditorInterface.open_scene_from_path(ForestMapBuilder.OUTPUT)
