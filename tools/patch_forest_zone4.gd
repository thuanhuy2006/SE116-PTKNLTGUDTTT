extends SceneTree

## Vá forest_main.tscn (đã chỉnh tay) theo khu 4 Rừng trăng mới (ForestMainBuilder):
##   - Địa hình: bỏ hồ sen, khoét hõm cuối mê cung vào gờ (copy ô GridMap từ builder trong REGIONS)
##   - Mê cung bụi 6 × 4 (hạt 4412) thay mê cung 3 × 4; hõm cuối mê cung bịt phía đông
##   - Đền Nhật Nguyệt ×3 (cửa mê cung, hõm cuối mê cung, gờ), đổi giờ tốn 1 nấc năng lượng, khóa trong sương
##   - Gai sắt (không chém được) ở 2 cửa mê cung, 3 lồng đom đóm, 2 nhện đêm + Hổ phách ở ngõ cụt
##   - Dây leo lên gờ dời vào hõm cuối mê cung; chuông tầng nền dời vào dải hõm
##   - Sói tinh anh luôn có mặt, cổng bụi đầu cầu treo mở khi hạ hết sói; bỏ thảm gai dụ sói, hồ sen
## Chạy 1 lần: godot --headless --path . --script res://tools/patch_forest_zone4.gd

const LEVEL := "res://levels/forest/forest_main.tscn"
## Vùng địa hình lấy lại từ builder: [x0, z0, x1, z1] (m)
const REGIONS := [[10, 26, 26, 40], [14, 48, 30, 62]]
## Vùng cây trồng lại (mê cung + bịt hõm)
const TREE_RECT := [10, 32, 50, 64]
const REMOVE := [
	"ThornPatch0", "ThornPatch1", "ThornPatch2", "ThornPatch3", "Hint_51_22",
	"LotusPad0", "LotusPad1", "LotusPad2", "LotusPad3", "Amber_22_56",
	"FireflyLantern_Entry", "FireflyLantern_Exit", "Hint_52_51", "NightFog", "NightWolves",
	"ClimbVine_Ledge", "Hint_37_36", "Hint_41_18",
]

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
	b._rng.seed = 2611
	b._parse()
	var scene: Node3D = (load(LEVEL) as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	var z4: Node3D = scene.get_node("Gameplay/Z4_RungTrang")
	if z4.has_node("Shrine_MazeEntry"):
		print("Khu 4 đã được vá trước đó – bỏ qua.")
		scene.free()
		return
	# 1. Địa hình
	var tmp := Node3D.new()
	b._root = tmp
	b._build_terrain()
	var changed := 0
	for nm in ["Terrain", "TerrainInnerWalls"]:
		var src: GridMap = tmp.get_node(nm)
		var dst: GridMap = scene.get_node(nm)
		for r in REGIONS:
			var a: Vector2i = b._cell(r[0], r[1])
			var c: Vector2i = b._cell(r[2] - 0.01, r[3] - 0.01)
			for pos in dst.get_used_cells():
				if pos.x >= a.x and pos.x <= c.x and pos.z >= a.y and pos.z <= c.y:
					if src.get_cell_item(pos) == GridMap.INVALID_CELL_ITEM:
						dst.set_cell_item(pos, GridMap.INVALID_CELL_ITEM)
						changed += 1
			for pos in src.get_used_cells():
				if pos.x >= a.x and pos.x <= c.x and pos.z >= a.y and pos.z <= c.y:
					if dst.get_cell_item(pos) != src.get_cell_item(pos) or dst.get_cell_item_orientation(pos) != src.get_cell_item_orientation(pos):
						dst.set_cell_item(pos, src.get_cell_item(pos), src.get_cell_item_orientation(pos))
						changed += 1
	tmp.free()
	print("Địa hình: đổi %d ô" % changed)
	b._root = scene
	b._gp = scene.get_node("Gameplay")
	b._notes = scene.get_node("EditorNotes")
	# 2. Cây: bỏ vách mê cung cũ, trồng vách mê cung mới (bụi thấp)
	var forest: Node3D = scene.get_node("Forest")
	var ta: Vector2i = b._cell(TREE_RECT[0], TREE_RECT[1])
	var tb: Vector2i = b._cell(TREE_RECT[2] - 0.01, TREE_RECT[3] - 0.01)
	var removed := 0
	for t in forest.get_children():
		if not (t is Node3D):
			continue
		var p: Vector3 = (t as Node3D).position + forest.position
		var cell: Vector2i = b._cell(p.x, p.z)
		if cell.x >= ta.x and cell.x <= tb.x and cell.y >= ta.y and cell.y <= tb.y:
			forest.remove_child(t)
			t.free()
			removed += 1
	var scn: PackedScene = load(b.TREE_SCENE)
	var added := 0
	var cells: Array = b._maze_cells.keys()
	cells.sort_custom(func(x: Vector2i, y: Vector2i) -> bool: return x.y < y.y or (x.y == y.y and x.x < y.x))
	for c: Vector2i in cells:
		var t: Node3D = scn.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
		t.name = "Tree_%d_%d" % [c.x, c.y]
		t.position = Vector3(c.x * b.CELL + 1 - b.OX, b._y(b._h[c]), c.y * b.CELL + 1 - b.OZ) - forest.position
		t.set("size", 0)
		forest.add_child(t)
		t.owner = scene
		added += 1
	print("Cây: bỏ %d, trồng %d" % [removed, added])
	# 3. Bỏ phần cũ của khu 4
	for nm in REMOVE:
		var n := z4.get_node_or_null(nm)
		if n:
			z4.remove_child(n)
			n.free()
		else:
			print("  (không thấy %s)" % nm)
	for l in b._notes.get_children():
		if l is Label3D:
			var tx := (l as Label3D).text
			if tx.begins_with("(13) Đảo hồ sen") or tx.begins_with("(14) Mê cung bụi 3×4"):
				b._notes.remove_child(l)
				l.free()
			elif tx.begins_with("4 · RỪNG TRĂNG"):
				(l as Label3D).text = b.Z4_NOTE
	var pond := scene.get_node_or_null("Water/Water_Pond")
	if pond:
		pond.get_parent().remove_child(pond)
		pond.free()
	# 4. Sửa phần giữ lại
	b._zone4_config(z4.get_node("DayNightZone"))
	z4.get_node("Hint_63_41").set("text", b.Z4_HINT)
	var bell: Node3D = z4.get_node("Bell_Tier0")
	bell.position = b._p(b.BELL_TIER0_POS.x, b.BELL_TIER0_POS.z) - b._offset(z4)
	var route := PackedVector3Array()
	for pt in b._s3_points():
		route.append(b._p(pt[0], pt[1]))
	var s3: Node3D = scene.get_node("Gameplay/Squirrel/Squirrel_S3")
	s3.set("route", route)
	s3.position = route[0] - b._offset(s3.get_parent())
	# 5. Phần mới
	b._zone4_maze(z4)
	b._zone4_nook(z4)
	b._zone4_ledge(z4)
	b._zone4_wolves(z4)
	var ps := PackedScene.new()
	var err := ps.pack(scene)
	if err == OK:
		err = ResourceSaver.save(ps, LEVEL)
	print("Đã vá khu 4 trong %s (err=%d)" % [LEVEL, err])
	scene.free()
