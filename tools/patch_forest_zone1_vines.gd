extends SceneTree

## Vá forest_main.tscn đã chỉnh tay – KHÔNG dựng lại cả map:
##   - Khu 1 → 2: bỏ chuông dẫn đường + câu đố chuông + cổng rễ Gate_Z1, thay bằng mành dây leo VineWall_Z1
##     (chém 1 nhát là đứt, mở lối). Sửa lời gợi ý Hint_45_126.
##   - Sóc S1: câu báo mới khi sóc mang nụ hoa về tổ ong (carry_text, throw_text).
## Chạy 1 lần (cần renderer vì scene có MultiMesh): godot --path . --script res://tools/patch_forest_zone1_vines.gd
## Đã vá rồi (có VineWall_Z1) thì script tự dừng.

const LEVEL := "res://levels/forest/forest_main.tscn"

var _done := false


func _process(_d: float) -> bool:
	if _done:
		return true
	_done = true
	_patch()
	quit()
	return false


func _patch() -> void:
	var b = load("res://tools/forest_main_builder.gd").new()
	b._parse()
	var scene: Node3D = (load(LEVEL) as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	b._root = scene
	b._gp = scene.get_node("Gameplay")
	b._notes = scene.get_node("EditorNotes")
	var z1: Node3D = scene.get_node("Gameplay/Z1_BiaRung")
	if z1.has_node("VineWall_Z1"):
		print("Đã vá trước đó – bỏ qua.")
		scene.free()
		return
	# 1. Bỏ chuông dẫn đường, câu đố chuông, cổng rễ
	for nm in ["Bell_Guide", "BellPuzzle_Guide", "Gate_Z1"]:
		var n := z1.get_node_or_null(nm)
		if n:
			z1.remove_child(n)
			n.free()
	# 2. Mành dây leo chắn lối sang bãi hoa ong (x 30 → 42, z 115)
	var wall := StaticBody3D.new()
	wall.name = "VineWall_Z1"
	wall.set_script(load("res://components/puzzle/vine_wall.gd"))
	wall.set("width", 12.4)
	wall.position = (b._p(30, 115) + b._p(42, 115)) / 2.0 - b._offset(z1)
	b._add(z1, wall)
	var hint := z1.get_node_or_null("Hint_45_126")
	if hint:
		hint.set("text", "Vật sáng lên khi lại gần thì tương tác được – chém mành dây leo để mở lối.")
	# 3. Câu báo của sóc S1
	var s1: Node = scene.get_node("Gameplay/Squirrel/Squirrel_S1")
	s1.set("carry_text", "Sóc ngậm nụ hoa chạy về phía tổ ong ở góc bãi! Bám theo xem nó giấu ở đâu.")
	s1.set("throw_text", "Sóc nhét nụ hoa vào tổ ong! Chém tổ ong để lấy lại.")
	var ps := PackedScene.new()
	var err := ps.pack(scene)
	if err == OK:
		err = ResourceSaver.save(ps, LEVEL)
	print("Đã vá khu 1 + sóc S1 trong %s (err=%d)" % [LEVEL, err])
	scene.free()
