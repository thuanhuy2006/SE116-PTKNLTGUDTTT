extends SceneTree
## Bản chạy dòng lệnh của tools/build_moon_tree.gd


func _initialize() -> void:
	load("res://tools/moon_tree_builder.gd").build_all()
	quit()
