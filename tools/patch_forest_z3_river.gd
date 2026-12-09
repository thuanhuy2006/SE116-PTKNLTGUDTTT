extends SceneTree

## Vá forest_main.tscn (đã chỉnh tay) – suối trên đỉnh thác khu 3 + rễ vòm:
##   - Lòng suối trên vành (x 158–170, z 86–104) trũng xuống 2 m (Z3_RiverBed trong builder): mặt nước y 3,6,
##     2 bờ y 5 → đứng mép bờ không chạm nước. Chỉ chép lại các ô GridMap tầng y 1–2 trong vùng này từ builder
##     (phần chỉnh tay hốc sau thác ở tầng thấp hơn giữ nguyên).
##   - Suối, thác rộng 12 m bằng lòng suối; KillZone_ThacTren chỉ ở trong lòng suối; đá kê đặt trên cột đá.
##   - Dựng lại gờ đá / tường vô hình mép vành (RimEdge) theo địa hình mới; xoay lại / phóng to rễ vòm cho quay ngang camera.
## Chạy 1 lần (cần renderer): godot --path . --script res://tools/patch_forest_z3_river.gd
## Sau đó chạy lại tools/build_forest_ground_splat.gd rồi tools/build_forest_decor.gd.

const LEVEL := "res://levels/forest/forest_main.tscn"
const REGION := [156, 84, 172, 106]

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
	var water: Node3D = scene.get_node("Water")
	if water.has_node("StepStones/StepPillar1"):
		print("Đã vá trước đó – bỏ qua.")
		scene.free()
		return
	# 1. Địa hình: tầng y 1–2 trong vùng lòng suối
	var tmp := Node3D.new()
	b._root = tmp
	b._build_terrain()
	var a: Vector2i = b._cell(REGION[0], REGION[1])
	var c: Vector2i = b._cell(REGION[2] - 0.01, REGION[3] - 0.01)
	var changed := 0
	for nm in ["Terrain", "TerrainInnerWalls"]:
		var src: GridMap = tmp.get_node(nm)
		var dst: GridMap = scene.get_node(nm)
		for x in range(a.x, c.x + 1):
			for z in range(a.y, c.y + 1):
				for y in [1, 2]:
					var pos := Vector3i(x, y, z)
					var item := src.get_cell_item(pos)
					var rot := src.get_cell_item_orientation(pos)
					if dst.get_cell_item(pos) != item or (item != GridMap.INVALID_CELL_ITEM and dst.get_cell_item_orientation(pos) != rot):
						dst.set_cell_item(pos, item, maxi(rot, 0))
						changed += 1
	tmp.free()
	print("Địa hình: đổi %d ô" % changed)
	b._root = scene
	b._gp = scene.get_node("Gameplay")
	b._notes = scene.get_node("EditorNotes")
	# 2. Nước: suối trên vành, thác
	var upper: Node3D = water.get_node("RiverUpper")
	upper.position = Vector3(164, b.UPPER_WATER_Y + 0.03, 86)
	upper.set("width", 12.0)
	upper.set("length", 105.6 - 3.0 - 86.0)
	upper.set("start_foam", 0.8)
	var fall: Node3D = water.get_node("Waterfall")
	fall.position = Vector3(164, b.UPPER_WATER_Y, 105.6)
	fall.set("width", 12.0)
	fall.set("height", b.UPPER_WATER_Y - (b._y(-2) - 0.45))
	# 3. Đá kê trên cột đá
	var stones: Node3D = water.get_node("StepStones")
	for s in stones.get_children():
		(s as Node3D).position.y = b.STEP_STONE_Y
	b._step_pillars(stones)
	# 4. Vùng rơi: chỉ trong lòng suối (y 3–4), không chạm bờ
	var kz: Node3D = scene.get_node("Gameplay/KillZone_ThacTren")
	kz.position = Vector3(164, 3.5, 95.5)
	var box := BoxShape3D.new()
	box.size = Vector3(12.0, 1.0, 19.4)
	(kz.get_node("Shape") as CollisionShape3D).shape = box
	# 5. Gờ đá / tường mép vành theo địa hình mới
	var z3: Node3D = scene.get_node("Gameplay/Z3_ThungLung")
	var old := z3.get_node_or_null("RimEdge")
	if old:
		z3.remove_child(old)
		old.free()
	b._rim_edges(z3, 124, 86, 194, 160)
	# 6. Rễ vòm quay ngang camera
	for i in 3:
		var k := z3.get_node_or_null("RootKnot%d" % (i + 1)) as Node3D
		if k:
			k.rotation.y = b.Z3_KNOT_YAW[i]
			k.set("size", 1.05 if i == 2 else 1.3)
	var ps := PackedScene.new()
	var err := ps.pack(scene)
	if err == OK:
		err = ResourceSaver.save(ps, LEVEL)
	print("Đã vá suối đỉnh thác trong %s (err=%d)" % [LEVEL, err])
	scene.free()
