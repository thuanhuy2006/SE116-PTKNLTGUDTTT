@tool
extends EditorScript
## File → Run: dựng lại mesh Gai bóng tối (BrambleBuilder).


func _run() -> void:
	(load("res://tools/bramble_builder.gd") as GDScript).new().build()
