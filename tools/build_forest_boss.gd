@tool
extends EditorScript

## Dựng màn boss Rừng rậm (Elderroot) ra levels/forest/forest_boss.tscn – xem tools/forest_boss_builder.gd.
## Cách chạy: mở file này trong Script Editor → File → Run (Ctrl+Shift+X). GHI ĐÈ forest_boss.tscn.


func _run() -> void:
	var err := ForestBossBuilder.new().build()
	if err == OK:
		EditorInterface.get_resource_filesystem().scan()
		EditorInterface.open_scene_from_path(ForestBossBuilder.OUTPUT)
