@tool
extends EditorScript

## Dựng màn boss Núi (Rồng Đỏ) ra levels/mountain/mountain_boss.tscn – xem tools/mountain_boss_builder.gd.
## Cách chạy: mở file này trong Script Editor → File → Run (Ctrl+Shift+X). GHI ĐÈ mountain_boss.tscn.


func _run() -> void:
	var err := MountainBossBuilder.new().build()
	if err == OK:
		EditorInterface.get_resource_filesystem().scan()
		EditorInterface.open_scene_from_path(MountainBossBuilder.OUTPUT)
