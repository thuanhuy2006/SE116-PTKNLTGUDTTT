@tool
extends EditorScript

## Dựng tán hoa Cây Trăng (map Rừng đêm) → assets/models/forest_night/moon_tree/blossoms.res. File → Run trong editor, hoặc headless:
## `godot --headless --path . --script res://tools/build_moon_tree_cli.gd`. Dựng lại khi đổi dáng cổ thụ (`gnarled_bark.res`).


func _run() -> void:
	MoonTreeBuilder.build_all()
	EditorInterface.get_resource_filesystem().scan()
