@tool
extends EditorScript

## Dựng màn Rừng rậm bản map lớn (v3) ra levels/forest/forest_main.tscn – bố cục trong tools/forest_main_builder.gd.
## Cách chạy: mở file này trong Script Editor → File → Run (Ctrl+Shift+X).
## GHI ĐÈ forest_main.tscn: mọi chỉnh tay trong scene sẽ mất.


func _run() -> void:
	var err := ForestMainBuilder.new().build()
	if err == OK:
		EditorInterface.get_resource_filesystem().scan()
		EditorInterface.open_scene_from_path(ForestMainBuilder.OUTPUT)
