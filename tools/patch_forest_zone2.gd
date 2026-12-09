extends SceneTree

## Vá khu 2 (Bãi hoa ong) của forest_main.tscn đã chỉnh tay – KHÔNG dựng lại cả map.
## Chuỗi câu đố chính (dùng Kiếm – vũ khí của màn Rừng):
##   sóc trộm nụ hoa → ném lên tổ ong → chém tổ, đánh 3 đợt ong → nụ hoa rơi → gắn vào cọc 3
##   → chém đứt 3 dây leo hoa theo thứ tự bụi hoa (vàng → hồng → xanh) → mở cổng sang trại (+ hốc rương 1).
##   - Bỏ 3 chuông + câu đố chuông, thử thách phụ Mưa ong (chuông lớn), 3 khóm hoa gợi ý cũ.
##   - 3 cọc dây leo (FlowerVinePost, model vine_curtain_small_<màu>) ở chỗ 3 chuông cũ; cọc 3 khép nụ.
##   - 3 bụi hoa nở rộ trên gò (trái → phải = thứ tự chém).
##   - Tổ ong (BeehiveTrap) treo trên một cây mới trồng ở chỗ chuông lớn cũ (17, 79).
##   - Cổng bụi gai Gate_Trai chặn lối sang trại.
## Chạy 1 lần (cần renderer vì scene có MultiMesh): godot --path . --script res://tools/patch_forest_zone2.gd
## Đã vá rồi (có Gate_Trai) thì script tự dừng.

const LEVEL := "res://levels/forest/forest_main.tscn"
const TREE_SCENE := "res://entities/objects/trees/forest_tree.tscn"
const COLORS := ["yellow", "pink", "blue"]
const FLOWER_TINT := [Color(1.0, 0.8, 0.2), Color(0.95, 0.45, 0.75), Color(0.4, 0.55, 1.0)]
## Chỗ 3 chuông cũ (thứ tự đúng: vàng, hồng, xanh)
const POSTS := [[59, 91], [47, 93], [53, 99]]
## Chỗ chuông lớn Mưa ong cũ: trồng cây, treo tổ ong phía nam cây
const HIVE_TREE := Vector2(17, 77)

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
	var z2: Node3D = scene.get_node("Gameplay/Z2_BaiHoaOng")
	if z2.has_node("Gate_Trai"):
		print("Khu 2 đã được vá trước đó – bỏ qua.")
		scene.free()
		return
	# 1. Bỏ chuông, câu đố chuông, Mưa ong, khóm hoa + gợi ý cũ
	for n in z2.get_children():
		var nm := String(n.name)
		if nm.begins_with("Bell_") or nm in ["BellPuzzle_Go", "BeeRainChallenge", "Hint_21_82", "Hint_53_111"] or nm.begins_with("FlowerHint"):
			z2.remove_child(n)
			n.free()
	for l in b._notes.get_children():
		if l is Label3D and "Mưa ong" in (l as Label3D).text:
			b._notes.remove_child(l)
			l.free()
	# 2. 3 cọc dây leo hoa + câu đố thứ tự
	var posts: Array = []
	for i in 3:
		var post := StaticBody3D.new()
		post.name = "VinePost%d" % (i + 1)
		post.set_script(load("res://components/puzzle/flower_vine_post.gd"))
		post.set("flower", COLORS[i])
		post.position = b._p(POSTS[i][0], POSTS[i][1]) - b._offset(z2)
		b._add(z2, post)
		posts.append(post)
	posts[2].set("bloomed", false)
	posts[2].set("closed_text", "Dây leo cọc 3 khép nụ, co cứng – chém không đứt. Con sóc trộm đã lấy mất nụ hoa!")
	var puzzle := Node3D.new()
	puzzle.name = "VinePuzzle_Go"
	puzzle.set_script(load("res://components/puzzle/vine_puzzle.gd"))
	puzzle.position = b._p(53, 95) - b._offset(z2)
	b._add(z2, puzzle)
	var paths: Array[NodePath] = []
	for p: Node in posts:
		paths.append(puzzle.get_path_to(p))
	puzzle.set("posts", paths)
	# Cổng hốc rương 1 chuyển sang câu đố dây leo
	var chest_gate: Node = z2.get_node("Gate_Chest1")
	var cg: Array[NodePath] = [chest_gate.get_path_to(puzzle)]
	chest_gate.set("sources", cg)
	# 3. Bụi hoa nở rộ trên gò: trái → phải = thứ tự chém
	var xs := [57.0, 60.5, 64.0]
	for i in 3:
		var f: Node3D = (load("res://assets/models/jungle/flower/flower_bush_%s_bloom.tscn" % COLORS[i]) as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
		f.name = "FlowerOrder%d" % (i + 1)
		f.position = b._p(xs[i], 101.0) - b._offset(z2)
		f.scale = Vector3.ONE * 1.6
		b._add(z2, f)
	b._hint(z2, 60.5, 98.0, "Hoa nở từ trái sang phải: vàng → hồng → xanh. Chém đứt dây leo cùng màu theo đúng thứ tự – sai thì dây mọc lại.")
	# 4. Cây mới + tổ ong ở chỗ chuông lớn cũ
	var tree: Node3D = (load(TREE_SCENE) as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	tree.name = "Tree_HiveZ2"
	tree.position = b._p(HIVE_TREE.x, HIVE_TREE.y)
	b._add(scene.get_node("Forest"), tree)
	tree.set("size", 3)
	var ground: Vector3 = b._p(HIVE_TREE.x, HIVE_TREE.y + 2.0)
	var hive := Node3D.new()
	hive.name = "BeehiveTrap"
	hive.set_script(load("res://components/puzzle/beehive_trap.gd"))
	hive.position = Vector3(HIVE_TREE.x, ground.y + 2.7, HIVE_TREE.y + 2.3) - b._offset(z2)
	b._add(z2, hive)
	hive.set("target", hive.get_path_to(posts[2]))
	hive.set("ground_drop", 2.7)
	hive.set("item_color", FLOWER_TINT[2])
	hive.set("picked_text", "Đã lấy lại nụ hoa – dây leo cọc 3 nở hoa xanh! Lên gò chém dây leo theo thứ tự hoa.")
	# 5. Sóc S1 ngậm nụ hoa, bị chém thì ném lên tổ ong
	var s1: Node = scene.get_node("Gameplay/Squirrel/Squirrel_S1")
	s1.set("throw_target", s1.get_path_to(hive))
	s1.set("carry_color", FLOWER_TINT[2])
	s1.set("intro_text", "Sóc trộm ngắt mất nụ hoa của cọc dây leo số 3 rồi chạy! Đuổi theo – chém lúc nó dừng lại trêu!")
	s1.set("throw_text", "Sóc ném nụ hoa lên tổ ong ở góc bãi! Chém tổ ong để lấy lại.")
	# 6. Cổng bụi gai chặn lối sang trại
	b._gate_line(z2, "Gate_Trai", b._p(75, 84), b._p(75, 92), [puzzle], true, true)
	b._hint(z2, 71, 88, "Bụi gai chặn lối sang trại – chém đứt 3 dây leo hoa trên gò theo thứ tự để mở.")
	# 7. Ghi chú editor
	var note := Label3D.new()
	note.text = "(2) Chuỗi chính: sóc trộm nụ hoa → tổ ong (3 đợt ong) → 3 cọc dây leo hoa → cổng sang trại"
	note.position = b._p(40, 86, 3.0)
	note.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	note.font_size = 48
	note.outline_size = 12
	note.pixel_size = 0.01
	note.modulate = Color(1, 0.95, 0.6)
	note.no_depth_test = true
	b._notes.add_child(note)
	note.name = "Note_Z2Chain"
	note.owner = scene
	var ps := PackedScene.new()
	var err := ps.pack(scene)
	if err == OK:
		err = ResourceSaver.save(ps, LEVEL)
	print("Đã vá khu 2 trong %s (err=%d)" % [LEVEL, err])
	scene.free()
