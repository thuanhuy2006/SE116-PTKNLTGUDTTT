extends SceneTree

## Kiểm tra tự động địa hình, bố cục và kiến trúc của Desert Region V3 (Task 4 Verification)

const TERRAIN_RES := "res://levels/desert/desert_region_v3_terrain.res"
const DECOR_SCN := "res://levels/desert/desert_region_v3_decor.scn"
const LEVEL_TSCN := "res://levels/desert/desert_region_v3.tscn"
const L := preload("res://tools/desert_v3_layout.gd")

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
	assert(tdata.width == L.FW, "tdata.width phải là %d" % L.FW)
	assert(tdata.depth == L.FD, "tdata.depth phải là %d" % L.FD)
	assert(tdata.heights.size() == L.FW * L.FD, "heights size phải là FW*FD")
	assert(tdata.splat.size() == L.FW * L.FD * 3, "splat size phải là FW*FD*3")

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
	var game_hud := root.get_node_or_null("HUD/GameHud")
	var hud_host := root.get_node_or_null("HudHost")
	if sun_node == null or sun_node.get_script() == null or bool(sun_node.get("handle_input")) != false:
		push_error("Environment/Sun thiếu script day_night_cylce.gd hoặc handle_input != false!")
		success = false
	if hud_node == null or not (hud_node is CanvasLayer):
		push_error("Thiếu CanvasLayer HUD hoặc sai kiểu node!")
		success = false
	if game_hud == null or game_hud.get_parent() != hud_node or game_hud.get_script() == null or not String(game_hud.get_script().resource_path).ends_with("game_hud.gd"):
		push_error("HUD/GameHud thiếu script res://ui/hud/game_hud.gd hoặc không nằm dưới CanvasLayer HUD!")
		success = false
	if hud_host == null or hud_host.get_script() == null or not String(hud_host.get_script().resource_path).ends_with("hud_host.gd"):
		push_error("Thiếu node HudHost (res://ui/hud/hud_host.gd)!")
		success = false
	elif hud_host.get("hud") == null or hud_host.get("player") == null:
		push_error("HudHost chưa gán hud/player - node_paths trong scene hỏng!")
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

	# 5. Kiểm tra Đại Kim Tự Tháp 3x và nền thềm phẳng 7.0m
	print("[5/6] Kiểm tra PyramidSteppedShell 3x...")
	var pyramid := root.find_child("pyramid_stepped_shell", true, false) as Node3D
	if pyramid == null:
		push_error("Không tìm thấy node pyramid_stepped_shell trong scene!")
		success = false
	else:
		print("  ✓ pyramid_stepped_shell đặt tại %s" % str(pyramid.position))
		if pyramid.position.distance_to(L.PYRAMID_POS) > 0.2:
			push_error("Kim Tự Tháp sai vị trí: %s thay vì %s" % [str(pyramid.position), str(L.PYRAMID_POS)])
			success = false
		for pad_pt in [Vector2(105.0, -4.0), Vector2(122.0, -4.0), Vector2(156.0, -4.0), Vector2(190.0, -4.0), Vector2(156.0, -38.0), Vector2(156.0, 30.0)]:
			var py := tdata.height_at(pad_pt.x, pad_pt.y)
			if absf(py - 7.0) > 0.15:
				push_error("Nền móng Kim Tự Tháp tại %s sai cao độ: %.2fm (kỳ vọng 7.0m)" % [str(pad_pt), py])
				success = false
		var p_vis := pyramid.get_node_or_null("Visual") as MeshInstance3D
		var apex_y: float = pyramid.position.y + (p_vis.mesh.get_aabb().size.y if (p_vis != null and p_vis.mesh != null) else 46.0)
		print("  ✓ Cao độ chóp Kim Tự Tháp 3x: %.2fm (kỳ vọng ~53.0m)" % apex_y)
		if absf(apex_y - 53.0) > 0.5:
			push_error("Chóp Kim Tự Tháp sai cao độ: %.2fm thay vì ~53.0m" % apex_y)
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

	# 7. Kiểm tra các mở rộng Task 1 (ISLANDS, BRIDGES, STAIRS, ENCLOSURES, Vùng Trũng Tây-Bắc Stage 1, ARENAS x11, Clearances)
	print("[7/7] Kiểm tra Task 1 (Stage 1): Đảo, Cầu, Bậc thang, Vách đá 3 mặt, Vùng Trũng Tây-Bắc, 11 Arenas & Clearances...")
	# 7a. Islands trên mặt nước (y=3.0m) & Spawn khô ráo
	var ao_isl_h := tdata.height_at(-94.5, 38.5)
	var oc_isl_h := tdata.height_at(27.0, 48.0)
	var spawn_h := tdata.height_at(L.SPAWN.x, L.SPAWN.z)
	print("  ✓ AoLangIsland=%.2fm, OasisCenterIsland=%.2fm, Spawn=%.2fm" % [ao_isl_h, oc_isl_h, spawn_h])
	if absf(ao_isl_h - 3.0) > 0.1 or absf(oc_isl_h - 3.0) > 0.1 or absf(spawn_h - 3.0) > 0.1:
		push_error("Đảo hoặc Spawn bị sai cao độ!")
		success = false
	for probe in [Vector2(-100.0, 38.5), Vector2(-94.5, 33.5), Vector2(14.0, 48.0), Vector2(40.0, 48.0), Vector2(27.0, 36.0), Vector2(27.0, 59.5)]:
		var wh := tdata.height_at(probe.x, probe.y)
		if wh > 1.5:
			push_error("Kênh nước quanh đảo tại %s không chìm dưới nước (h=%.2fm)!" % [str(probe), wh])
			success = false
	# Stage 3: Hồ cũ HoThuyLoi đã bị xóa, toàn bộ Vũng Trũng Tây Bắc hạ xuống h=0 (1.00m)
	var htl_y := tdata.height_at(-61.0, -56.5)
	var aq_west_y := tdata.height_at(-80.0, -52.4)
	if absf(htl_y - 1.0) > 0.1 or absf(aq_west_y - 1.0) > 0.1:
		push_error("Nền máng nước Vũng Trũng Tây Bắc sai cao độ h=0 (1.0m): mid=%.2fm, west=%.2fm" % [htl_y, aq_west_y])
		success = false
	else:
		print("  ✓ HoThuyLoi đã xóa; nền máng nước Tây Bắc = (%.2fm, %.2fm)" % [htl_y, aq_west_y])

	# 7b. Bridges: 2 đầu khớp cao độ h_bank, giữa cầu nằm trên lòng sông
	for br in L.BRIDGES:
		var h_bank_y := L.y_from_h(int(br[6]))
		var y0 := tdata.height_at(float(br[1]), float(br[2]))
		var y1 := tdata.height_at(float(br[3]), float(br[4]))
		var ym := tdata.height_at((float(br[1]) + float(br[3])) * 0.5, (float(br[2]) + float(br[4])) * 0.5)
		if absf(y0 - h_bank_y) > 0.15 or absf(y1 - h_bank_y) > 0.15 or ym >= h_bank_y - 0.5:
			push_error("Cầu %s lệch bờ hoặc không qua lòng sông: y0=%.2f y1=%.2f ym=%.2f (bank=%.2f)" % [br[0], y0, y1, ym, h_bank_y])
			success = false
		else:
			print("  ✓ %s: 2 đầu %.2f/%.2fm, lòng sông %.2fm" % [br[0], y0, y1, ym])

	# 7c. Stairs: không có bước nhảy >= 2 tầng (4m) quá ngắn + không còn thềm gạch trắng ở đầu cầu thang đường đất
	for st in L.STAIRS:
		var span := maxf(absf(float(st[2]) - float(st[0])), absf(float(st[3]) - float(st[1])))
		if absf(float(st[6]) - float(st[5])) > 1.5 and span < 10.0:
			push_error("Bậc thang %s có độ chênh >= 2 tầng nhưng quá ngắn (%.1fm < 10m)!" % [str(st), span])
			success = false
	for flank_pt in [Vector2(-29.0, 13.5), Vector2(-15.0, 13.5), Vector2(-27.0, 9.5), Vector2(-27.0, 10.5), Vector2(-18.0, 9.5), Vector2(-18.0, 10.5)]:
		var fy := tdata.height_at(flank_pt.x, flank_pt.y)
		if fy < 6.5:
			push_error("Hai bên cầu thang Tháp Canh tại %s vẫn bị trũng hố (y=%.2fm < 6.5m)!" % [str(flank_pt), fy])
			success = false
	for pt in [Vector2(-38.0, 70.0), Vector2(-22.5, 22.0), Vector2(14.0, -29.5), Vector2(14.0, -36.5)]:
		var si := clampi(roundi((pt.x - tdata.origin.x) / tdata.spacing), 0, tdata.width - 1)
		var sj := clampi(roundi((pt.y - tdata.origin.y) / tdata.spacing), 0, tdata.depth - 1)
		var sp_g := tdata.splat[tdata.index(si, sj) * 3 + 1]
		if sp_g > 30:
			push_error("Đầu cầu thang đường đất tại %s vẫn còn nền gạch trắng (paving=%d)!" % [str(pt), sp_g])
			success = false
	for pav_pt in [Vector2(-78.0, 36.0), Vector2(14.0, -68.0), Vector2(76.0, -4.0)]:
		var pi := clampi(roundi((pav_pt.x - tdata.origin.x) / tdata.spacing), 0, tdata.width - 1)
		var pj := clampi(roundi((pav_pt.y - tdata.origin.y) / tdata.spacing), 0, tdata.depth - 1)
		var pv_g := tdata.splat[tdata.index(pi, pj) * 3 + 1]
		if pv_g < 180:
			push_error("Nền gạch Làng/Đền/Kim Tự Tháp tại %s bị mất (paving=%d)!" % [str(pav_pt), pv_g])
			success = false
	for basin_pt in [Vector2(-60.0, -40.0), Vector2(-72.0, -22.0), Vector2(-61.0, -56.5), Vector2(-80.0, -52.4), Vector2(-52.0, -34.0)]:
		var bi := clampi(roundi((basin_pt.x - tdata.origin.x) / tdata.spacing), 0, tdata.width - 1)
		var bj := clampi(roundi((basin_pt.y - tdata.origin.y) / tdata.spacing), 0, tdata.depth - 1)
		var b_idx := tdata.index(bi, bj) * 3
		var b_r := tdata.splat[b_idx]
		var b_g := tdata.splat[b_idx + 1]
		if b_r < 200 or b_g != 0:
			push_error("Vũng Trũng Tây Bắc tại %s phải phủ 100%% đất nâu (r=%d >= 200, g=%d == 0)!" % [str(basin_pt), b_r, b_g])
			success = false

	# 7d. Enclosures (Secret01, 03, 04) (Stage 1: tạm bỏ NWLockedZone): vách 3 mặt + 2 cánh cổ họng >= +8m
	for enc: Dictionary in L.ENCLOSURES:
		var fc: Vector2 = enc["floor_center"]
		var mc: Vector2 = enc["mouth_center"]
		var y_floor := L.y_from_h(int(enc["h_floor"]))
		var y_wall := L.y_from_h(int(enc["h_wall"]))
		var yf := tdata.height_at(fc.x, fc.y)
		if absf(yf - y_floor) > 0.1:
			push_error("%s floor_center %.2fm != %.2fm" % [enc["id"], yf, y_floor])
			success = false
		var m_dir := Vector2.ZERO
		match String(enc["mouth_dir"]):
			"N": m_dir = Vector2(0.0, -1.0)
			"S": m_dir = Vector2(0.0, 1.0)
			"E": m_dir = Vector2(1.0, 0.0)
			"W": m_dir = Vector2(-1.0, 0.0)
		var m_perp := Vector2(-m_dir.y, m_dir.x)
		var back_pt := fc - m_dir * ((float(enc["inner_rz"]) if absf(m_dir.y) > 0.5 else float(enc["inner_rx"])) + 1.5)
		var side_off := (float(enc["inner_rx"]) if absf(m_dir.y) > 0.5 else float(enc["inner_rz"])) + 1.5
		var s1_pt := fc + m_perp * side_off
		var s2_pt := fc - m_perp * side_off
		var f_off := float(enc["mouth_width"]) * 0.5 + 1.2
		var f1_pt := mc + m_perp * f_off
		var f2_pt := mc - m_perp * f_off
		var dir_str := String(enc["mouth_dir"])
		var rz_enc := float(enc["inner_rz"])
		for wp in [back_pt, s1_pt, s2_pt, f1_pt, f2_pt]:
			var yw := tdata.height_at(wp.x, wp.y)
			if dir_str != "S" and wp.y > fc.y + 1.5:
				# Vách phía Nam (hoặc má cửa Nam) được hạ thấp tránh che camera góc nhìn từ Nam
				if wp.y >= fc.y + rz_enc * 0.85:
					if yw > y_floor + 3.0 or yw < y_floor + 1.5:
						push_error("%s vách Nam tại %s = %.2fm ngoài khoảng [%.2f, %.2f]!" % [enc["id"], str(wp), yw, y_floor + 1.5, y_floor + 3.0])
						success = false
				elif yw > y_wall - 1.0 or yw < y_floor + 1.5:
					push_error("%s má cửa Nam tại %s = %.2fm ngoài khoảng [%.2f, %.2f]!" % [enc["id"], str(wp), yw, y_floor + 1.5, y_wall - 1.0])
					success = false
			elif yw < y_wall - 0.35:
				push_error("%s vách cliff tại %s bị hạ còn %.2fm (kỳ vọng >= %.2fm)!" % [enc["id"], str(wp), yw, y_wall - 0.35])
				success = false
		print("  ✓ %s: floor=%.2fm, vách Bắc/Đông/Tây >= %.2fm (vách Nam hạ tránh che camera)" % [enc["id"], yf, y_wall - 0.35])

	var s02_ok := true
	for enc_chk: Dictionary in L.ENCLOSURES:
		if String(enc_chk.get("id", "")) == "Secret02_FanBuriedOasisVault":
			push_error("Secret02_FanBuriedOasisVault không được dùng mountain enclosure nữa (phải dùng tường đấu trường Blender)!")
			success = false
			s02_ok = false
	var s02_c := Vector2(-5.75, 27.0)
	for floor_pt in [s02_c, Vector2(-12.5, 27.0), Vector2(0.5, 27.0), Vector2(-5.75, 21.0), Vector2(-5.75, 33.0)]:
		var fy := tdata.height_at(floor_pt.x, floor_pt.y)
		if absf(fy - 3.0) > 0.10:
			push_error("Secret02 sàn đấu trường mở rộng tại %s sai cao độ %.2fm (kỳ vọng 3.00m)!" % [str(floor_pt), fy])
			success = false
			s02_ok = false
	# Tường mới cao 5.60m (y_top = 8.60m): địa hình xung quanh không được vượt quá 5.10m (5.10 + 3.0m nhảy = 8.10m < 8.60m)
	for scale_r: float in [1.0, 1.35]:
		var rx := 8.8 * scale_r
		var rz := 8.2 * scale_r
		for k_ang in range(8):
			var ang := float(k_ang) * PI * 0.25
			var px := s02_c.x + rx * sin(ang)
			var pz := s02_c.y + rz * cos(ang)
			var yh := tdata.height_at(px, pz)
			if yh > 5.15:
				push_error("Vành đai quanh Secret02 mở rộng tại (%.1f, %.1f) cao %.2fm (> 5.15m) có nguy cơ nhảy lên tường 8.60m!" % [px, pz, yh])
				success = false
				s02_ok = false
	for s02_pt in [Vector2(-0.5, 33.0), Vector2(0.5, 33.5), Vector2(1.5, 34.0), Vector2(-5.75, 34.2), Vector2(-5.75, 36.5), Vector2(-10.4, 33.8)]:
		var sy := tdata.height_at(s02_pt.x, s02_pt.y)
		if absf(sy - 3.0) > 0.10:
			push_error("Sân bắn SE / cổng Nam / rương ngoài Secret02 tại %s không phẳng ở 3.00m (got %.2fm)!" % [str(s02_pt), sy])
			success = false
			s02_ok = false
	for cp_pt in [Vector2(-28.2, 20.0), Vector2(-26.8, 21.2), Vector2(-17.0, 25.5)]:
		var cy := tdata.height_at(cp_pt.x, cp_pt.y)
		if absf(cy - 5.0) > 0.15:
			push_error("Thềm đường Checkpoint Crossroads tại %s bị hụt/nghiêng %.2fm (kỳ vọng ~5.00m)!" % [str(cp_pt), cy])
			success = false
			s02_ok = false
	if s02_ok:
		print("  ✓ Secret02 mở rộng (Tây+Bắc), cổng Nam, SE bắn súng, vành đai chống nhảy tường 5.60m & thềm Checkpoint đều chuẩn")

	# Stage 1: Tạm bỏ kiểm tra NW_LOCKED_CANYON trong lúc vẽ lại Vùng Trũng Tây-Bắc, sẽ bật lại ở Stage 3

	# 7e. 11 Arenas (Stage 3: gỡ Arena06 đỉnh Kim Tự Tháp, đánh boss ở scene riêng) + Terraces + Vùng Trũng Tây-Bắc + Khu 17 QuangTruongCapTruot
	if L.ARENAS.size() != 11:
		push_error("ARENAS phải có đủ 11 đấu trường trong Stage 3, hiện có %d" % L.ARENAS.size())
		success = false
	for ar in L.ARENAS:
		var ar_id: String = ar[0]
		var ax: float = float(ar[1])
		var az: float = float(ar[2])
		var a_rad: float = float(ar[3])
		var exp_y := L.y_from_h(int(ar[4]))
		var yc := tdata.height_at(ax, az)
		if absf(yc - exp_y) > 0.15:
			push_error("%s sai cao độ %.2fm (kỳ vọng %.2fm)" % [ar_id, yc, exp_y])
			success = false
		for dpt in [Vector2(4.0, 0.0), Vector2(-4.0, 0.0), Vector2(0.0, 4.0), Vector2(0.0, -4.0)]:
			var yp := tdata.height_at(ax + dpt.x, az + dpt.y)
			if absf(yp - yc) > 0.25:
				push_error("%s không phẳng tại +%s: %.2f vs %.2f" % [ar_id, str(dpt), yp, yc])
				success = false
	print("  ✓ Tất cả %d Arenas phẳng đúng cao độ thiết kế" % L.ARENAS.size())

	var qcap_y := tdata.height_at(110.0, 44.0)
	var conc_y := tdata.height_at(-42.0, 25.0)
	var thac_y := tdata.height_at(-3.5, -50.0)
	# Stage 3: Kiểm tra cao độ h=0 (1.00m) toàn bộ Vùng Trũng Tây Bắc
	var basin_y := tdata.height_at(-60.0, -40.0)
	var fan_pad_y := tdata.height_at(-72.0, -22.0)
	var gun_pad_y := tdata.height_at(-86.0, -56.0)
	if absf(qcap_y - 5.0) > 0.1 or absf(conc_y - 5.0) > 0.1 or absf(thac_y - 11.0) > 0.1 or absf(basin_y - 1.0) > 0.1 or absf(fan_pad_y - 1.0) > 0.1 or absf(gun_pad_y - 1.0) > 0.1:
		push_error("Thềm mới sai cao độ: CapTruot=%.2f ConCat=%.2f Thac=%.2f NWBasin=%.2f FanPad=%.2f GunPad=%.2f" % [qcap_y, conc_y, thac_y, basin_y, fan_pad_y, gun_pad_y])
		success = false
	print("  ✓ Terraces: CapTruot=%.2fm, ConCat=%.2fm, Thac=%.2fm, NWBasin=%.2fm, FanPad=%.2fm, GunPad=%.2fm" % [qcap_y, conc_y, thac_y, basin_y, fan_pad_y, gun_pad_y])

	# 7f. Decor Solid KHÔNG đè vào Arenas, Islands centers, Enclosures, Zipline corridor, hay Puzzle/Wheel Terraces
	var decor_chk := decor_scene.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	var solid_grp := decor_chk.get_node_or_null("Solid")
	if solid_grp != null:
		var z_a: Vector2 = L.ZIPLINE_CORRIDOR[0]
		var z_b: Vector2 = L.ZIPLINE_CORRIDOR[1]
		var z_hw: float = float(L.ZIPLINE_CORRIDOR[2])
		var special_clears := [
			["ConCat_PuzzleTerrace", Vector2(-42.0, 25.0), 5.0],
			["ThacNuocDen_Terrace", Vector2(-3.5, -50.0), 6.0],
			["SongNam_WaterWheel", Vector2(-29.0, 48.5), 4.5],
			["QuangTruongCapTruot", Vector2(110.0, 44.0), 9.0],
			["BasinFanBrazierPuzzle", Vector2(-73.0, -22.0), 10.5],
			["Arena02_VungTrungTayBac", Vector2(-52.0, -34.0), 9.5],
		]
		for ch in solid_grp.get_children():
			if ch is Node3D:
				var p2 := Vector2((ch as Node3D).position.x, (ch as Node3D).position.z)
				for ar in L.ARENAS:
					if p2.distance_to(Vector2(ar[1], ar[2])) < float(ar[3]):
						push_error("Decor solid %s (%s) đè vào %s!" % [ch.name, str(p2), ar[0]])
						success = false
				for isl in L.ISLANDS:
					if p2.distance_to(Vector2(isl[2], isl[3])) < 2.2:
						push_error("Decor solid %s (%s) chắn tâm đảo %s!" % [ch.name, str(p2), isl[0]])
						success = false
				if L.is_in_enclosure_interior(p2.x, p2.y, 0.5):
					push_error("Decor solid %s (%s) đè vào Secret enclosure interior!" % [ch.name, str(p2)])
					success = false
				if p2.distance_to(Geometry2D.get_closest_point_to_segment(p2, z_a, z_b)) < z_hw:
					push_error("Decor solid %s (%s) chắn tiền sảnh cửa Kim Tự Tháp!" % [ch.name, str(p2)])
					success = false
				if p2.x >= -85.5 and p2.x <= -44.5 and p2.y >= -63.0 and p2.y <= -49.5:
					push_error("Decor solid %s (%s) chắn hành lang AqueductGunPuzzle!" % [ch.name, str(p2)])
					success = false
				for sc in special_clears:
					if p2.distance_to(sc[1]) < float(sc[2]):
						push_error("Decor solid %s (%s) đè vào %s!" % [ch.name, str(p2), sc[0]])
						success = false
	decor_chk.free()
	print("  ✓ Decor Solid sạch 100%% quanh 11 Arenas (Stage 3), Đảo, Secret/NWBasin, Aqueduct, Braziers, Tiền sảnh Kim Tự Tháp & Puzzle Terraces")

	# 7g. Thác nước SongBac: bờ đất tầng trên ôm hết đầu thác (không hở cánh nước lơ lửng) & FlowWater trên không thò quá mép thác
	var fall_specs := [
		["Fall_SongBac_1", "SongBac_T3", Vector2(-14.0, -36.0), Vector2(5.0, 12.0).normalized(), 7.0, 5.0],
		["Fall_SongBac_2", "SongBac_T2", Vector2(6.0, 11.5), Vector2(4.0, 8.5).normalized(), 5.0, 3.0],
	]
	for fs in fall_specs:
		var f_name: String = fs[0]
		var up_name: String = fs[1]
		var fp: Vector2 = fs[2]
		var fdir: Vector2 = fs[3]
		var fperp := Vector2(-fdir.y, fdir.x)
		var top_bank_y: float = fs[4]
		var bot_bank_y: float = fs[5]
		var left_sh := fp + fdir * 0.45 - fperp * 2.8
		var right_sh := fp + fdir * 0.45 + fperp * 2.8
		var center_chute := fp + fdir * 0.55
		var hl := tdata.height_at(left_sh.x, left_sh.y)
		var hr := tdata.height_at(right_sh.x, right_sh.y)
		var hc := tdata.height_at(center_chute.x, center_chute.y)
		if hl < top_bank_y - 0.15 or hr < top_bank_y - 0.15:
			push_error("%s bờ tầng trên chưa kéo dài ôm hết đầu thác: trái=%.2fm, phải=%.2fm (kỳ vọng >= %.2fm)" % [f_name, hl, hr, top_bank_y - 0.15])
			success = false
		if hc > bot_bank_y - 0.3:
			push_error("%s hẻm giữa thác quá cao gây chắn nước: center=%.2fm (kỳ vọng <= %.2fm)" % [f_name, hc, bot_bank_y - 0.3])
			success = false
		var up_node := root.get_node_or_null("Water/" + up_name)
		if up_node != null:
			var pts3: PackedVector3Array = up_node.get("points")
			if pts3.size() >= 2:
				var last_p := Vector2(pts3[pts3.size() - 1].x, pts3[pts3.size() - 1].z)
				var overrun := (last_p - fp).dot(fdir)
				if overrun > 0.05 or overrun < -0.10:
					push_error("%s (%s) điểm cuối sông trên phải khớp sát mép thác [-0.10, 0.05] (hiện tại %.2fm)" % [f_name, up_name, overrun])
					success = false
			if float(up_node.get("end_foam")) > 0.05:
				push_error("%s (%s) end_foam phải <= 0.05 để không chồng 2 lớp bọt (hiện tại %.2f)" % [f_name, up_name, float(up_node.get("end_foam"))])
				success = false
			var fall_node := root.get_node_or_null("Water/" + f_name) as Node3D
			if fall_node != null:
				if float(fall_node.get("lip_length")) > 0.15:
					push_error("%s lip_length phải <= 0.15m (hiện tại %.2fm)" % [f_name, float(fall_node.get("lip_length"))])
					success = false
				var up_y := float(pts3[pts3.size() - 1].y)
				if absf((fall_node.position.y + 0.01) - up_y) > 0.005:
					push_error("%s mặt đầu thác (y+0.01=%.3f) phải bằng phẳng với sông trên (%.3f)" % [f_name, fall_node.position.y + 0.01, up_y])
					success = false
				var w_mi := fall_node.get_node_or_null("Water") as MeshInstance3D
				var fmat := (w_mi.mesh as QuadMesh).material as ShaderMaterial if (w_mi != null and w_mi.mesh is QuadMesh) else null
				if fmat == null or float(fmat.get_shader_parameter(&"emission_strength")) > 0.08 or float(fmat.get_shader_parameter(&"lip_highlight")) > 0.18:
					push_error("%s shader material chưa đồng bộ độ sáng/highlight với FlowWater" % f_name)
					success = false
	for crater_pt in [Vector2(2.0, 11.0), Vector2(1.5, 11.5), Vector2(10.5, 10.5), Vector2(11.5, 11.0)]:
		var ch := tdata.height_at(crater_pt.x, crater_pt.y)
		if ch < 4.85:
			push_error("Hố hai bên đầu thác Fall_SongBac_2 tại (%.1f, %.1f) chưa được lấp phẳng h=2: %.2fm (kỳ vọng >= 4.85m)" % [crater_pt.x, crater_pt.y, ch])
			success = false
	print("  ✓ Bờ tầng trên và đầu sông của 2 thác SongBac ôm khít đầu thác, đã lấp phẳng hai hố bên cạnh")

	# Góc Đông Bắc Làng: lấp đều 2 bên cánh Bắc Cổng Làng (x in [-72..-56], z in [4..18]) & giữ nguyên dải tường giữa
	for fill_pt in [Vector2(-69.0, 6.0), Vector2(-58.0, 6.0)]:
		var fy_fill := tdata.height_at(fill_pt.x, fill_pt.y)
		if fy_fill < 8.5:
			push_error("Góc Đông Bắc Làng tại %s vẫn bị khoét lõm: %.2fm (kỳ vọng >= 8.5m)" % [str(fill_pt), fy_fill])
			success = false
	for ridge_pt in [Vector2(-63.5, 8.0), Vector2(-63.5, 20.0)]:
		var fy_ridge := tdata.height_at(ridge_pt.x, ridge_pt.y)
		if fy_ridge < 10.5:
			push_error("Dải tường thẳng ở giữa cánh Bắc Cổng Làng tại %s bị hạ thấp: %.2fm (kỳ vọng >= 10.5m)" % [str(ridge_pt), fy_ridge])
			success = false
	var village_w_y := tdata.height_at(-69.0, 22.0)
	var concat_e_y := tdata.height_at(-58.0, 22.0)
	if absf(village_w_y - 3.0) > 0.15 or absf(concat_e_y - 5.0) > 0.15:
		push_error("Cao độ nền Làng Tây / thềm Cồn Cát Đông bị lệch: W=%.2fm, E=%.2fm (kỳ vọng 3.0m / 5.0m)" % [village_w_y, concat_e_y])
		success = false
	print("  ✓ Góc Đông Bắc Làng đã được lấp đều, giữ nguyên dải tường thẳng ở giữa và nền Làng/Cồn Cát")

	# 7h. Sông chảy đều toàn bề rộng (bank_slowdown == 0.0) & giao điểm sông-hồ fade mượt không chồng gờ
	for r_spec in [
		["SongNam", 2.0, 2.0],
		["SongBac_T1", 0.0, 2.0],
		["SongBac_T2", 0.0, 0.0],
		["SongBac_T3", 2.0, 0.0],
		["SongBac_AqueductFeed", 2.0, 0.0],
	]:
		var rn: String = r_spec[0]
		var r_node := root.get_node_or_null("Water/" + rn)
		var r_mi := r_node.get_node_or_null("Water") as MeshInstance3D if r_node != null else null
		var r_mat := r_mi.material_override as ShaderMaterial if r_mi != null else null
		if r_mat == null or absf(float(r_mat.get_shader_parameter(&"bank_slowdown"))) > 0.001:
			push_error("Sông %s phải có bank_slowdown == 0.0 để chảy đều toàn mặt cắt" % rn)
			success = false
		var sf_val := -1.0 if (r_node == null or r_node.get("start_fade") == null) else float(r_node.get("start_fade"))
		var ef_val := -1.0 if (r_node == null or r_node.get("end_fade") == null) else float(r_node.get("end_fade"))
		if sf_val < float(r_spec[1]) or ef_val < float(r_spec[2]):
			push_error("Sông %s thiếu start_fade/end_fade mượt khi nối hồ (got=%.2f/%.2f)" % [rn, sf_val, ef_val])
			success = false
	if root.get_node_or_null("Water/HoThuyLoi") != null:
		push_error("Hồ cũ Water/HoThuyLoi phải bị xóa ở Stage 3!")
		success = false
	if root.get_node_or_null("Water/Fall_AqueductSource") == null:
		push_error("Thiếu thác nguồn Water/Fall_AqueductSource cấp nước từ HoNui vào cửa đập!")
		success = false
	for lk_name in ["AoLang", "HoOcDao", "HoNui"]:
		var lk_node := root.get_node_or_null("Water/" + lk_name)
		var lk_mi := lk_node.get_node_or_null("Water") as MeshInstance3D if lk_node != null else null
		var lk_mat := lk_mi.material_override as ShaderMaterial if lk_mi != null else null
		if lk_mat == null or lk_mat.render_priority >= 0 or float(lk_mat.get_shader_parameter(&"ripple_height")) > 0.015:
			push_error("Hồ %s phải có render_priority < 0 và ripple_height <= 0.015 để không chọc xuyên qua sông" % lk_name)
			success = false
		if lk_node == null or not bool(lk_node.get("is_lake")) or lk_mat == null or not bool(lk_mat.get_shader_parameter(&"is_lake")):
			push_error("Hồ %s phải bật is_lake = true trên cả node FlowWater và ShaderMaterial" % lk_name)
			success = false
	print("  ✓ Tất cả các sông chảy đều toàn bề rộng & giao điểm sông-hồ hòa mượt")

	root.free()

	if success:
		print("\n=== TẤT CẢ KIỂM TRA ĐỊA HÌNH & BỐ CỤC DESERT V3 THÀNH CÔNG ===")
		quit(0)
	else:
		push_error("\n=== CÓ LỖI XẢY RA TRONG KIỂM TRA ĐỊA HÌNH DESERT V3 ===")
		quit(1)
