@tool
extends EditorScript

## Dựng bộ cây cỏ mặt đất (dương xỉ, thường xuân, lá súng, cây khô) – xem tools/ground_flora_builder.gd.
## Cách chạy: File → Run (Ctrl+Shift+X).


func _run() -> void:
	if GroundFloraBuilder.build_all() == OK:
		EditorInterface.get_resource_filesystem().scan()
