extends SceneTree

## Kiểm tra tự động địa hình, bố cục và kiến trúc của Desert Region V3 (Task 4 Verification)

const TERRAIN_RES := "res://levels/desert/desert_region_v3_terrain.res"
const DECOR_SCN := "res://levels/desert/desert_region_v3_decor.scn"
const LEVEL_TSCN := "res://levels/desert/desert_region_v3.tscn"

func _initialize() -> void:
	call_deferred("_run_test")


func _run_test() -> void:
	print("--- BẮT ĐẦU KIỂM TRA ĐỊA HÌNH & BỐ CỤC DESERT V3 ---")
	var success := true

	# 1. Kiểm tra file tài nguyên tồn tại
	print("[1/6] Kiểm tra sự tồn tại của các file xuất ra...")
	for path in [TERRAIN_RES, DECOR_SCN, LEVEL_TSCN]:
		if not ResourceLoader.exists(path):
			push_error("Thiếu file: %s" % path)
			success = false
		else:
			print("  ✓ Tồn tại: %s" % path)

	# 2. Kiểm tra ForestTerrainData và các mốc cao độ chính xác
	print("[2/6] Kiểm tra cao độ địa hình (ForestTerrainData)...")
	var tdata: ForestTerrainData = ResourceLoader.load(TERRAIN_RES) as ForestTerrainData
	if tdata == null:
		push_error("Không load được ForestTerrainData từ %s" % TERRAIN_RES)
		quit(1)
		return

	print("  ✓ Kích thước lưới: %d × %d, spacing = %.2f" % [tdata.width, tdata.depth, tdata.spacing])
	assert(tdata.width == 577, "tdata.width phải là 577")
	assert(tdata.depth == 449, "tdata.depth phải là 449")
	assert(tdata.heights.size() == 577 * 449, "heights size phải là 577*449")
	assert(tdata.splat.size() == 577 * 449 * 3, "splat size phải là 577*449*3")

	# Kiểm tra cao độ Quiz 1 Pit floor (~5.8m)
	var q1_h := tdata.height_at(74.0, -28.0)
	print("  ✓ Quiz1Pit floor (74, -28): %.2fm (kỳ vọng ~5.8m)" % q1_h)
	if absf(q1_h - 5.8) > 0.05:
		push_error("Quiz1Pit floor sai cao độ: %.2fm thay vì 5.8m" % q1_h)
		success = false

	# Kiểm tra cao độ Quiz 2 Pit floor (~5.8m)
	var q2_h := tdata.height_at(74.0, 20.0)
	print("  ✓ Quiz2Pit floor (74, 20): %.2fm (kỳ vọng ~5.8m)" % q2_h)
	if absf(q2_h - 5.8) > 0.05:
		push_error("Quiz2Pit floor sai cao độ: %.2fm thay vì 5.8m" % q2_h)
		success = false

	# Kiểm tra miệng cầu thang Quiz 1 & Quiz 2 thông mượt (không có gờ 7.0m chắn lối)
	var q1_mouth_h := tdata.height_at(74.0, -15.5)
	var q2_mouth_h := tdata.height_at(74.0, 7.5)
	var q1_mid_h := tdata.height_at(74.0, -13.0)
	var q2_mid_h := tdata.height_at(74.0, 5.0)
	print("  ✓ Miệng thang Quiz1 (-15.5)=%.2fm, giữa=%.2fm; Quiz2 (7.5)=%.2fm, giữa=%.2fm" % [q1_mouth_h, q1_mid_h, q2_mouth_h, q2_mid_h])
	if absf(q1_mouth_h - 5.8) > 0.1 or absf(q2_mouth_h - 5.8) > 0.1 or absf(q1_mid_h - 6.4) > 0.15 or absf(q2_mid_h - 6.4) > 0.15:
		push_error("Miệng cầu thang Quiz bị gờ chắn hoặc dốc sai!")
		success = false

	# Kiểm tra Thềm Kim Tự Tháp (~7.0m)
	var them_h := tdata.height_at(60.0, -4.0)
	print("  ✓ ThemKimTuThap Avenue (60, -4): %.2fm (kỳ vọng ~7.0m)" % them_h)
	if absf(them_h - 7.0) > 0.15:
		push_error("ThemKimTuThap sai cao độ: %.2fm thay vì 7.0m" % them_h)
		success = false

	# Kiểm tra Đền Cổ Sa Thạch (~13.0m)
	var tem_h := tdata.height_at(14.0, -64.0)
	print("  ✓ DenCoSaThach (14, -64): %.2fm (kỳ vọng ~13.0m)" % tem_h)
	if absf(tem_h - 13.0) > 0.15:
		push_error("DenCoSaThach sai cao độ: %.2fm thay vì 13.0m" % tem_h)
		success = false

	# Kiểm tra Đỉnh Vọng Cảnh (~15.0m)
	var peak_h := tdata.height_at(14.0, -88.0)
	print("  ✓ DinhVongCanh (14, -88): %.2fm (kỳ vọng ~15.0m)" % peak_h)
	if absf(peak_h - 15.0) > 0.2:
		push_error("DinhVongCanh sai cao độ: %.2fm thay vì 15.0m" % peak_h)
		success = false

	# 3. Kiểm tra Scene level không có GridMap nào
	print("[3/6] Kiểm tra cấu trúc Scene desert_region_v3.tscn...")
	var scene: PackedScene = ResourceLoader.load(LEVEL_TSCN) as PackedScene
	if scene == null:
		push_error("Không load được PackedScene từ %s" % LEVEL_TSCN)
		quit(1)
		return

	var root: Node = scene.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	var gridmaps := root.find_children("*", "GridMap", true, false)
	print("  ✓ Số lượng GridMap nodes trong scene: %d (kỳ vọng 0)" % gridmaps.size())
	if gridmaps.size() != 0:
		push_error("Phát hiện %d node GridMap trong desert_region_v3.tscn!" % gridmaps.size())
		success = false

	var sun_node := root.get_node_or_null("Environment/Sun")
	var hud_node := root.get_node_or_null("HUD")
	if sun_node == null or sun_node.get_script() == null or bool(sun_node.get("handle_input")) != false:
		push_error("Environment/Sun thiếu script day_night_cylce.gd hoặc handle_input != false!")
		success = false
	if hud_node == null or hud_node.get_script() == null or not String(hud_node.get_script().resource_path).ends_with("jungle_hud.gd"):
		push_error("HUD thiếu script res://ui/jungle_hud.gd!")
		success = false

	# 4. Kiểm tra ForestTerrain trong scene
	print("[4/6] Kiểm tra ForestTerrain chunks & va chạm...")
	var terrain: ForestTerrain = root.find_child("Terrain", true, false) as ForestTerrain
	if terrain == null:
		push_error("Không tìm thấy node 'Terrain' kiểu ForestTerrain trong scene!")
		success = false
	else:
		terrain.rebuild()
		var chunks := terrain.find_children("TerrainChunk_*", "MeshInstance3D", false, false)
		print("  ✓ Số lượng TerrainChunk MeshInstance3D: %d" % chunks.size())
		if chunks.size() == 0:
			push_error("Không có TerrainChunk nào được dựng!")
			success = false

		var body := terrain.find_child("TerrainBody", true, false) as StaticBody3D
		if body == null:
			push_error("Không tìm thấy TerrainBody trong Terrain!")
			success = false
		else:
			var shape_col := body.find_child("*", true, false) as CollisionShape3D
			if shape_col == null or not (shape_col.shape is HeightMapShape3D):
				push_error("Không tìm thấy HeightMapShape3D trong TerrainBody!")
				success = false
			else:
				var hshape: HeightMapShape3D = shape_col.shape
				print("  ✓ HeightMapShape3D hợp lệ (%d × %d)" % [hshape.map_width, hshape.map_depth])

	# 5. Kiểm tra Đại Kim Tự Tháp và cao độ đỉnh
	print("[5/6] Kiểm tra PyramidSteppedShell...")
	var pyramid := root.find_child("pyramid_stepped_shell", true, false) as Node3D
	if pyramid == null:
		push_error("Không tìm thấy node pyramid_stepped_shell trong scene!")
		success = false
	else:
		print("  ✓ pyramid_stepped_shell đặt tại %s" % str(pyramid.position))
		# Base ở y = 7.0, chiều cao kim tự tháp là 8.0m -> đỉnh ở y = 15.0m
		var summit_y: float = pyramid.position.y + 8.0
		print("  ✓ Cao độ đỉnh Kim Tự Tháp: %.2fm (kỳ vọng 15.0m)" % summit_y)
		if absf(summit_y - 15.0) > 0.1:
			push_error("Đỉnh Kim Tự Tháp sai cao độ: %.2f thay vì 15.0m" % summit_y)
			success = false

	# 6. Kiểm tra MultiMeshInstance3D trong decor scene
	print("[6/6] Kiểm tra MultiMesh trong desert_region_v3_decor.scn...")
	var decor_scene: PackedScene = ResourceLoader.load(DECOR_SCN) as PackedScene
	if decor_scene == null:
		push_error("Không load được decor scene từ %s" % DECOR_SCN)
		success = false
	else:
		var decor_root := decor_scene.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
		var mmis := decor_root.find_children("*", "MultiMeshInstance3D", true, false)
		print("  ✓ Số lượng MultiMeshInstance3D trong decor: %d" % mmis.size())
		if mmis.size() == 0:
			push_error("Không tìm thấy MultiMeshInstance3D nào trong decor!")
			success = false
		else:
			var total_instances := 0
			for mmi: MultiMeshInstance3D in mmis:
				if mmi.multimesh != null:
					total_instances += mmi.multimesh.instance_count
			print("  ✓ Tổng số instances trong các MultiMesh: %d" % total_instances)
			if total_instances == 0:
				push_error("Tất cả MultiMesh đều rỗng (0 instances)!")
				success = false
		decor_root.free()

	root.free()

	if success:
		print("\n=== TẤT CẢ KIỂM TRA ĐỊA HÌNH & BỐ CỤC DESERT V3 THÀNH CÔNG ===")
		quit(0)
	else:
		push_error("\n=== CÓ LỖI XẢY RA TRONG KIỂM TRA ĐỊA HÌNH DESERT V3 ===")
		quit(1)
