@tool
extends EditorScript

## Tách mesh ván / cọc gỗ từ gói ván mục (xem components/swamp/swamp_plank_kit.gd). Chạy: File → Run.


func _run() -> void:
	if SwampPlankKit.bake() == OK:
		EditorInterface.get_resource_filesystem().scan()
