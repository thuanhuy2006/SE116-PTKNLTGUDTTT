@tool
extends EditorScript

## Dựng map Rừng đêm (bản làm lại, blockout) ra levels/forest/forest_night.tscn – bố cục tools/forest_night_layout.gd,
## cách dựng tools/forest_night_builder.gd, cơ chế / quái tools/forest_night_gameplay.gd.
## Cách chạy: mở file này trong Script Editor → File → Run (Ctrl+Shift+X). Không đụng forest.tscn.


func _run() -> void:
	var err := ForestNightBuilder.new().build()
	if err == OK:
		EditorInterface.get_resource_filesystem().scan()
		EditorInterface.open_scene_from_path(ForestNightBuilder.V2_OUTPUT)
