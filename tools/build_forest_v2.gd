@tool
extends EditorScript

## Dựng map rừng mới (bản phác v6) ra levels/forest/forest_v2.tscn – bố cục trong tools/forest_v2_layout.gd,
## cách dựng trong tools/forest_v2_builder.gd.
## Cách chạy: mở file này trong Script Editor → File → Run (Ctrl+Shift+X).
## GHI ĐÈ forest_v2.tscn (forest_main.tscn không bị đụng tới).


func _run() -> void:
	var err := ForestV2Builder.new().build()
	if err == OK:
		EditorInterface.get_resource_filesystem().scan()
		EditorInterface.open_scene_from_path(ForestV2Builder.V2_OUTPUT)
