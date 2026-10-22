@tool
extends EditorScript

## Dựng màn hoàn chỉnh khu Rừng ra levels/forest/forest_region.tscn
## (bản đồ và vị trí câu đố nằm trong tools/forest_region_builder.gd).
## Cách chạy: mở file này trong Script Editor → File → Run (Ctrl+Shift+X).

## Ghi đè file cũ. Cẩn thận: mọi chỉnh sửa tay trong forest_region.tscn sẽ mất.
const OVERWRITE := false


func _run() -> void:
	var err := ForestRegionBuilder.new().build(ForestRegionBuilder.OUTPUT, OVERWRITE)
	if err == OK:
		EditorInterface.get_resource_filesystem().scan()
		EditorInterface.open_scene_from_path(ForestRegionBuilder.OUTPUT)
