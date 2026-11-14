extends SceneTree

## Vá khu 3 (Thung lũng) của forest_main.tscn đã chỉnh tay – KHÔNG dựng lại cả map:
##   - Địa hình: bỏ vách nam cao (bờ nam thấp bằng lòng suối, vách lùi ra z 158 sau lưng camera), lấp hốc rương 2
##     ở vách đông, khoét hang rương 2 có mái đá ở vách bắc (GridMap TerrainRoof). Chỉ chép lại các ô trong 3 vùng này
##     từ builder (ForestMainBuilder đã cập nhật bố cục) – phần địa hình chỉnh tay ở chỗ khác (thác) giữ nguyên.
##   - Bỏ cối nước + bệ nâng T1; cổng bắc trại (bụi gai) mở bằng bộ rễ 3 củ (RootNetwork).
##   - Rương 2: khúc gỗ treo trên công tắc nặng (thay cho dụ Lợn rừng), hang có mái ở vách bắc.
##   - Đấu trường đỉnh thác, chặn mép vành (gờ đá + tường vô hình), hàng bụi chắn bờ nam.
##   - Sửa Bọ giáp 12 đứng trong hồ, dời Hổ phách đảo nhỏ nhường chỗ củ rễ.
## Chạy 1 lần (cần renderer vì scene có MultiMesh): godot --path . --script res://tools/patch_forest_zone3.gd
## Sau đó chạy lại tools/build_forest_ground_splat.gd rồi tools/build_forest_decor.gd.

const LEVEL := "res://levels/forest/forest_main.tscn"
## Vùng chép lại địa hình (m): [x0, z0, x1, z1]
const REGIONS := [[122, 146, 198, 170], [182, 122, 192, 134], [172, 96, 182, 106]]
const BANK := [124, 148, 196, 158]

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
	var z3: Node3D = scene.get_node("Gameplay/Z3_ThungLung")
	if z3.has_node("RootNetwork_HubNorth"):
		print("Khu 3 đã được vá trước đó – bỏ qua.")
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
	var roof: GridMap = tmp.get_node("TerrainRoof")
	tmp.remove_child(roof)
	scene.add_child(roof)
	scene.move_child(roof, scene.get_node("TerrainInnerWalls").get_index() + 1)
	roof.owner = scene
	tmp.free()
	print("Địa hình: đổi %d ô" % changed)
	b._root = scene
	b._gp = scene.get_node("Gameplay")
	b._notes = scene.get_node("EditorNotes")
	# 2. Cây: bỏ cây trên bờ nam mới, dời cây có nền đổi độ cao
	var forest: Node3D = scene.get_node("Forest")
	var bank_a: Vector2i = b._cell(BANK[0], BANK[1])
	var bank_b: Vector2i = b._cell(BANK[2] - 0.01, BANK[3] - 0.01)
	var removed := 0
	var moved := 0
	for t in forest.get_children():
		if not (t is Node3D):
			continue
		var p: Vector3 = (t as Node3D).position + forest.position
		var cell: Vector2i = b._cell(p.x, p.z)
		if cell.x >= bank_a.x and cell.x <= bank_b.x and cell.y >= bank_a.y and cell.y <= bank_b.y:
			forest.remove_child(t)
			t.free()
			removed += 1
			continue
		var want: float = b._y(b._h.get(cell, 0))
		if absf(p.y - want) > 0.5 and p.x > 118 and p.x < 200 and p.z > 84 and p.z < 170:
			(t as Node3D).position.y = want - forest.position.y
			moved += 1
	print("Cây: bỏ %d, chỉnh độ cao %d" % [removed, moved])
	# 3. Bỏ cối nước, bệ nâng, công tắc lợn rừng / cổng / rương 2 cũ và gợi ý cũ
	for nm in ["WaterWheel", "Lift_T1", "Hint_175_124", "Switch_Boar", "Gate_Chest2", "Chest_187_128", "Hint_177_129"]:
		var n := z3.get_node_or_null(nm)
		if n:
			z3.remove_child(n)
			n.free()
	for l in b._notes.get_children():
		if l is Label3D:
			var tx := (l as Label3D).text
			if tx.begins_with("Lối tắt T1") or tx.begins_with("Rương 2"):
				b._notes.remove_child(l)
				l.free()
			elif tx.begins_with("3 · THUNG LŨNG"):
				(l as Label3D).text = "3 · THUNG LŨNG (70×62) – thử thách · Lợn ×3, Bọ ×4, Thỏ ×5, Ong ×6"
			elif tx.begins_with("(6) Đảo nhỏ"):
				(l as Label3D).position = b._p(165.3, 143.1, 1.8)
	# 4. Sửa vị trí: Bọ giáp đứng trong hồ, Hổ phách đảo nhỏ
	var beetle := z3.get_node_or_null("ArmoredBeetle12") as Node3D
	if beetle:
		beetle.position = b._p(177, 146, 0.05) - b._offset(z3)
	var am := z3.get_node_or_null("Amber_164_142") as Node3D
	if am:
		am.position = b._p(165.3, 143.1) - b._offset(z3)
	# 5. Phần mới
	b._zone3_v2(z3)
	# 6. Cổng bắc trại: nguồn là bộ rễ
	var gate: Node = scene.get_node("Gameplay/Corridor/Gate_HubNorth")
	var src_paths: Array[NodePath] = [gate.get_path_to(b._root_net)]
	gate.set("sources", src_paths)
	var hint := scene.get_node_or_null("Gameplay/Corridor/Hint_100_72")
	if hint:
		hint.set("text", b.HUB_NORTH_HINT)
	for l in b._notes.get_children():
		if l is Label3D and (l as Label3D).text.begins_with("Hành lang bắc"):
			(l as Label3D).text = "Hành lang bắc – bụi gai héo khi chém đứt 3 củ rễ (khu 3)"
	var ps := PackedScene.new()
	var err := ps.pack(scene)
	if err == OK:
		err = ResourceSaver.save(ps, LEVEL)
	print("Đã vá khu 3 trong %s (err=%d)" % [LEVEL, err])
	scene.free()
