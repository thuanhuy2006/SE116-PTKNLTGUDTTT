@tool
extends EditorScript

## Dựng map Đầm lầy ra levels/swamp/swamp.tscn (+ swamp_terrain.res) – xem tools/swamp_builder.gd / swamp_layout.gd.
## Cách chạy: mở file này trong Script Editor → File → Run (Ctrl+Shift+X). GHI ĐÈ swamp.tscn.


func _run() -> void:
	var err := SwampBuilder.new().build()
	if err == OK:
		EditorInterface.get_resource_filesystem().scan()
		EditorInterface.open_scene_from_path(SwampBuilder.OUTPUT)
