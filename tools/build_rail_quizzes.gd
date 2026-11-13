extends SceneTree

# ==============================================================================
# Script tự động tạo PackedScene sạch cho quiz_1.tscn và quiz_2.tscn
# Chạy bằng: godot --headless --path . --script res://tools/build_rail_quizzes.gd
# ==============================================================================

const DEMO_SCRIPT := preload("res://levels/desert/rail_puzzle/rail_puzzle_demo.gd")


func _init() -> void:
	print("==================================================================")
	print("  BẮT ĐẦU GENERATE: quiz_1.tscn & quiz_2.tscn")
	print("==================================================================")

	var ok1 := _build_and_save_quiz(1, "res://levels/desert/rail_puzzle/quiz_1.tscn")
	var ok2 := _build_and_save_quiz(2, "res://levels/desert/rail_puzzle/quiz_2.tscn")

	if ok1 and ok2:
		print("==================================================================")
		print("  GENERATE THÀNH CÔNG HOÀN TOÀN CẢ 2 SCENES!")
		print("==================================================================")
		quit(0)
	else:
		push_error("Lỗi khi lưu quiz scene!")
		quit(1)


func _build_and_save_quiz(lvl: int, target_path: String) -> bool:
	print("[Build] Đang dựng Quiz %d -> %s..." % [lvl, target_path])

	var root_node = DEMO_SCRIPT.new()
	root_node.name = "Quiz%d" % lvl
	root_node.level_index = lvl
	root_node.puzzle_level = lvl
	root_node.embedded_mode = false

	# Thêm tạm vào tree để một số logic / AABB hoạt động nếu cần
	root.add_child(root_node)

	# Dựng toàn bộ cây node 3D
	root_node.build_scene_nodes(root_node)

	# Đóng gói PackedScene
	var scene := PackedScene.new()
	var pack_err := scene.pack(root_node)
	if pack_err != OK:
		push_error("Lỗi đóng gói PackedScene Quiz %d: %d" % [lvl, pack_err])
		root_node.queue_free()
		return false

	var save_err := ResourceSaver.save(scene, target_path)
	if save_err != OK:
		push_error("Lỗi lưu file scene Quiz %d tại %s: %d" % [lvl, target_path, save_err])
		root_node.queue_free()
		return false

	print("  -> Lưu thành công %s!" % target_path)
	root_node.queue_free()
	return true
