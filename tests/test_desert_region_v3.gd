extends SceneTree

## Automated Verification Test toàn diện cho Desert Region V3
## Kiểm tra địa hình, bố cục, 2 hố quiz ray, Đại Cổng Kim Tự Tháp,
## 14 đấu trường (Arena01..14), 3 Main Puzzles + 5 GDD Puzzle Clusters,
## AncientZipline (Khu 17), 4 khu ẩn vũ khí + NWLockedZone 4 tầng,
## 16 Reward Vaults, 14 SealWalls và kiểm chứng chống vượt rào 3D Physics Raycast 360°.

const SCENE_PATH := "res://levels/desert/desert_region_v3.tscn"
const BUILDER := preload("res://tools/desert_v3_builder.gd")
const GATE_CTRL_SCRIPT := preload("res://levels/desert/desert_v3_pyramid_gate_controller.gd")

var _tests_passed: int = 0
var _tests_failed: int = 0


func _initialize() -> void:
	call_deferred("_run_tests")


func _assert(condition: bool, message: String) -> void:
	if condition:
		_tests_passed += 1
		print("  ✓ %s" % message)
	else:
		_tests_failed += 1
		push_error("THẤT BẠI: %s" % message)
		print("  ✗ [FAIL] %s" % message)


func _check_box_col(node: Node, min_h: float, label: String) -> void:
	var cs := node.get_node_or_null("CollisionShape3D") as CollisionShape3D if node != null else null
	var ok := node != null and node is StaticBody3D and cs != null and cs.shape is BoxShape3D and (cs.shape as BoxShape3D).size.y >= min_h
	_assert(ok, "%s có StaticBody3D + BoxShape3D (h >= %.1fm)" % [label, min_h])


func _collect_non_barrier_rids(root_node: Node) -> Array[RID]:
	var rids: Array[RID] = []
	var stack: Array[Node] = [root_node]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is CollisionObject3D:
			var nm := n.name
			if (
				nm.begins_with("Chest")
				or nm.begins_with("Seed")
				or nm.begins_with("Amber")
				or nm.ends_with("Chest")
				or nm.ends_with("Seed")
				or n.is_in_group("enemies")
				or n.is_in_group("player")
			):
				rids.append((n as CollisionObject3D).get_rid())
		for c in n.get_children():
			stack.append(c)
	return rids


func _check_chest_clearance(
	space: PhysicsDirectSpaceState3D,
	chest_node: Node3D,
	exclude: Array[RID],
	label: String,
	min_clear: float = 0.35,
	max_dist: float = 1.0
) -> void:
	var origin := chest_node.global_position + Vector3(0.0, 0.65, 0.0)
	var min_hit := INF
	for step in range(36):
		var rad := deg_to_rad(step * 10.0)
		var dir := Vector3(cos(rad), 0.0, sin(rad))
		var q := PhysicsRayQueryParameters3D.create(origin, origin + dir * max_dist)
		q.exclude = exclude
		q.hit_from_inside = true
		q.hit_back_faces = true
		var res := space.intersect_ray(q)
		if not res.is_empty():
			min_hit = minf(min_hit, origin.distance_to(res["position"]))
	var hit_desc := ">= %.2fm" % max_dist if min_hit == INF else "%.2fm" % min_hit
	_assert(
		min_hit >= min_clear,
		"Chest Clearance [%s]: không bị chôn/chồng collider (min_hit=%s >= %.2fm)" % [label, hit_desc, min_clear]
	)


func _probe_perimeter_360(
	space: PhysicsDirectSpaceState3D,
	target_pos: Vector3,
	max_dist: float,
	heights: Array[float],
	exclude: Array[RID],
	label: String,
	min_clear_dist: float = 0.8,
	check_inward: bool = true
) -> void:
	var escaped_outward: Array[String] = []
	var breached_inward: Array[String] = []
	var min_hit := INF
	var max_hit := 0.0

	for dy in heights:
		var origin := target_pos + Vector3(0.0, dy, 0.0)
		for step in range(72):
			var deg := step * 5.0
			var rad := deg_to_rad(deg)
			var dir := Vector3(cos(rad), 0.0, sin(rad))

			var q_out := PhysicsRayQueryParameters3D.create(origin, origin + dir * max_dist)
			q_out.exclude = exclude
			q_out.hit_from_inside = true
			q_out.hit_back_faces = true
			var res_out := space.intersect_ray(q_out)
			if res_out.is_empty():
				escaped_outward.append("dy=%.1f deg=%.0f" % [dy, deg])
			else:
				var d_out: float = origin.distance_to(res_out["position"])
				min_hit = minf(min_hit, d_out)
				max_hit = maxf(max_hit, d_out)

			if check_inward:
				var outside_origin := origin + dir * max_dist
				var q_in := PhysicsRayQueryParameters3D.create(outside_origin, origin)
				q_in.exclude = exclude
				q_in.hit_from_inside = true
				q_in.hit_back_faces = true
				var res_in := space.intersect_ray(q_in)
				if res_in.is_empty() or origin.distance_to(res_in["position"]) < min_clear_dist:
					breached_inward.append("dy=%.1f deg=%.0f" % [dy, deg])

	_assert(
		escaped_outward.is_empty(),
		"Physics 360° Outward [%s]: 0/%d tia thoát (max_hit=%.2fm < %.1fm)%s" % [
			label, 72 * heights.size(), max_hit, max_dist,
			("" if escaped_outward.is_empty() else " | LEAK: %s" % str(escaped_outward.slice(0, 5)))
		]
	)
	_assert(
		min_hit >= min_clear_dist,
		"Physics Clearance [%s]: không bị chôn/chồng collider (min_hit=%.2fm >= %.2fm)" % [label, min_hit, min_clear_dist]
	)
	if check_inward:
		_assert(
			breached_inward.is_empty(),
			"Physics 360° Inward [%s]: 0/%d tia xâm nhập từ ngoài%s" % [
				label, 72 * heights.size(),
				("" if breached_inward.is_empty() else " | BREACH: %s" % str(breached_inward.slice(0, 5)))
			]
		)


func _run_tests() -> void:
	print("==================================================================")
	print("  BẮT ĐẦU KIỂM THỬ TOÀN DIỆN DESERT REGION V3 GAMEPLAY & PHYSICS")
	print("==================================================================")

	var pck := load(SCENE_PATH) as PackedScene
	_assert(pck != null, "Load được file scene %s" % SCENE_PATH)
	if pck == null:
		quit(1)
		return

	var scene := pck.instantiate() as Node3D
	_assert(scene != null, "Instantiate thành công scene DesertRegionV3")
	root.add_child(scene)
	for _i in range(6):
		await physics_frame

	# 1. Zero GridMap descendants
	print("\n--- [1/10] Kiểm tra kiến trúc không GridMap ---")
	var gridmaps := scene.find_children("*", "GridMap", true, false)
	_assert(gridmaps.is_empty(), "Scene hoàn toàn không chứa bất kỳ GridMap nào (size = %d)" % gridmaps.size())

	# 2. ForestTerrain & Materials
	print("\n--- [2/10] Kiểm tra ForestTerrain, Chunks & Shaders ---")
	var terrain: Node3D = scene.get_node_or_null("Terrain")
	_assert(terrain != null, "Scene có node Terrain (ForestTerrain)")
	if terrain != null:
		var chunks := terrain.find_children("TerrainChunk_*", "MeshInstance3D", true, false)
		_assert(chunks.size() > 0, "Terrain có %d Chunk MeshInstance3D" % chunks.size())
		var static_bodies := terrain.find_children("*", "StaticBody3D", true, false)
		_assert(static_bodies.size() > 0, "Terrain có %d StaticBody3D collision" % static_bodies.size())
		var mat: Material = terrain.get("material")
		_assert(mat != null and mat is ShaderMaterial, "Terrain sử dụng ShaderMaterial (DesertV3TerrainMaterial)")
		if mat is ShaderMaterial:
			for tex_name in ["sand_tex", "dirt_tex", "paving_tex", "rock_tex"]:
				var tex = (mat as ShaderMaterial).get_shader_parameter(tex_name)
				_assert(tex != null, "ShaderMaterial có texture param: %s" % tex_name)

	# 3. Terrain Heights & Pyramid Summit
	print("\n--- [3/10] Kiểm tra cao độ địa hình & đỉnh Kim Tự Tháp ---")
	var tdata: ForestTerrainData = BUILDER.get_terrain_data()
	_assert(tdata != null, "Load được ForestTerrainData nhị phân")
	if tdata != null:
		var q1_h := tdata.height_at(74.0, -28.0)
		_assert(absf(q1_h - 5.8) < 0.05, "Quiz1Pit floor đạt %.2fm (kỳ vọng ~5.8m)" % q1_h)
		var q2_h := tdata.height_at(74.0, 20.0)
		_assert(absf(q2_h - 5.8) < 0.05, "Quiz2Pit floor đạt %.2fm (kỳ vọng ~5.8m)" % q2_h)
		var them_h := tdata.height_at(98.0, -4.0)
		_assert(absf(them_h - 7.0) < 0.1, "ThemKimTuThap đạt %.2fm (kỳ vọng ~7.0m)" % them_h)
		var den_h := tdata.height_at(14.0, -64.0)
		_assert(absf(den_h - 13.0) < 0.1, "DenCoSaThach đạt %.2fm (kỳ vọng ~13.0m)" % den_h)
		var dinh_h := tdata.height_at(14.0, -88.0)
		_assert(absf(dinh_h - 15.0) < 0.1, "DinhVongCanh đạt %.2fm (kỳ vọng ~15.0m)" % dinh_h)

	var pyramid := scene.get_node_or_null("Buildings/pyramid_stepped_shell")
	_assert(pyramid != null, "Scene có pyramid_stepped_shell trong Buildings")
	if pyramid != null:
		var col_tier3 := pyramid.get_node_or_null("ColTier3") as CollisionShape3D
		_assert(col_tier3 != null, "Kim Tự Tháp có ColTier3 collider đỉnh")
		if col_tier3 != null and col_tier3.shape is BoxShape3D:
			var summit_top: float = pyramid.global_position.y + col_tier3.position.y + (col_tier3.shape as BoxShape3D).size.y * 0.5
			_assert(absf(summit_top - 15.0) < 0.15, "Đỉnh sàn Kim Tự Tháp đạt %.2fm (kỳ vọng 15.0m)" % summit_top)

	# 4. Quiz 1, Quiz 2 Embedded Mode & Initial Locked Barrier
	print("\n--- [4/10] Kiểm tra Quiz 1, Quiz 2 & Đại Cổng khởi đầu khóa ---")
	var quiz1: Node3D = scene.get_node_or_null("Gameplay/Quizzes/Quiz1")
	var quiz2: Node3D = scene.get_node_or_null("Gameplay/Quizzes/Quiz2")
	_assert(quiz1 != null, "Có Gameplay/Quizzes/Quiz1")
	_assert(quiz2 != null, "Có Gameplay/Quizzes/Quiz2")
	_assert(quiz1 != null and bool(quiz1.get("embedded_mode")) == true, "Quiz1 có embedded_mode = true")
	_assert(quiz2 != null and bool(quiz2.get("embedded_mode")) == true, "Quiz2 có embedded_mode = true")

	if quiz1 != null and quiz2 != null:
		for forbidden in ["SunLight", "Foxy3D", "PuzzleHUD"]:
			_assert(quiz1.get_node_or_null(forbidden) == null, "Quiz1 embedded đã loại bỏ %s" % forbidden)
			_assert(quiz2.get_node_or_null(forbidden) == null, "Quiz2 embedded đã loại bỏ %s" % forbidden)

	var barrier: Node3D = scene.get_node_or_null("Gameplay/Quizzes/PyramidApproachGrandGate/PyramidApproachBarrier")
	var sandstorm: Node3D = scene.get_node_or_null("Gameplay/Quizzes/PyramidApproachGrandGate/PyramidSandstormBarrier")
	_assert(barrier != null, "Có PyramidApproachBarrier (RootGate)")
	_assert(barrier != null and bool(barrier.get("is_open")) == false, "PyramidApproachBarrier ban đầu ở trạng thái KHÓA")
	_assert(sandstorm != null, "Có PyramidSandstormBarrier bao quanh Kim Tự Tháp")
	_assert(sandstorm != null and bool(sandstorm.get("is_open")) == false, "PyramidSandstormBarrier ban đầu ĐÓNG KÍN chu vi Kim Tự Tháp")

	# 5. 3D Physics Anti-Bypass Raycast Verification (PHẢI chạy TRƯỚC khi mở bất kỳ cổng nào!)
	print("\n--- [5/10] Kiểm tra 3D Physics Anti-Bypass Raycast 360° (Trước khi mở cổng) ---")
	_verify_physics_anti_bypass(scene)

	# 6. Runtime Behavioral Test: Giải Quiz 1 -> Đuốc 1 cháy; Giải Quiz 2 -> Mở cổng & Tan bão cát!
	print("\n--- [6/10] Runtime Test: Kích hoạt Quiz 1 & Quiz 2 -> Đuốc cháy, Mở cổng & Tan bão cát ---")
	var ctrl: Node3D = scene.get_node_or_null("Gameplay/Quizzes/PyramidGateController")
	_assert(ctrl != null, "Có DesertV3PyramidGateController")
	var brazier1: Node = scene.get_node_or_null("Gameplay/Quizzes/Quiz1SolvedBrazier")
	var brazier2: Node = scene.get_node_or_null("Gameplay/Quizzes/Quiz2SolvedBrazier")
	_assert(brazier1 != null and brazier2 != null, "Có Quiz1SolvedBrazier và Quiz2SolvedBrazier")

	if ctrl != null and quiz1 != null and quiz2 != null and barrier != null and sandstorm != null and brazier1 != null and brazier2 != null:
		var flame1 := brazier1.get_node_or_null("Flame") as MeshInstance3D
		var flame2 := brazier2.get_node_or_null("Flame") as MeshInstance3D
		_assert(flame1 != null and flame1.visible == false, "Đuốc 1 ban đầu TẮT")
		_assert(flame2 != null and flame2.visible == false, "Đuốc 2 ban đầu TẮT")

		# Kích hoạt giải Quiz 1
		quiz1.set("is_on", true)
		quiz1.emit_signal("puzzle_solved")
		for _f in range(3):
			await process_frame

		_assert(bool(ctrl.get("quiz1_solved")) == true, "Controller ghi nhận quiz1_solved = true")
		_assert(bool(ctrl.get("quiz2_solved")) == false, "Controller ghi nhận quiz2_solved vẫn là false")
		_assert(bool(ctrl.get("gate_unlocked")) == false, "Đại cổng vẫn KHÓA khi mới giải 1/2 Quiz")
		_assert(bool(barrier.get("is_open")) == false, "Rào chắn Barrier vẫn ĐÓNG")
		_assert(bool(sandstorm.get("is_open")) == false, "Bão cát PyramidSandstormBarrier vẫn ĐÓNG")
		_assert(flame1.visible == true, "Ngọn đuốc Brazier 1 đã ĐƯỢC THẮP SÁNG")
		_assert(flame2.visible == false, "Ngọn đuốc Brazier 2 vẫn TẮT")

		# Kích hoạt giải Quiz 2
		quiz2.set("is_on", true)
		quiz2.emit_signal("puzzle_solved")
		for _f in range(5):
			await process_frame

		_assert(bool(ctrl.get("quiz2_solved")) == true, "Controller ghi nhận quiz2_solved = true")
		_assert(bool(ctrl.get("gate_unlocked")) == true, "Controller ghi nhận gate_unlocked = true (2/2)")
		_assert(bool(ctrl.get("is_on")) == true, "Controller is_on = true")
		_assert(flame2.visible == true, "Ngọn đuốc Brazier 2 đã ĐƯỢC THẮP SÁNG")
		_assert(bool(barrier.get("is_open")) == true, "Đại Cổng PyramidApproachBarrier ĐÃ MỞ!")
		_assert(bool(sandstorm.get("is_open")) == true, "Bão cát PyramidSandstormBarrier ĐÃ TAN BIẾN!")

	# 7. All 21 SealedChest Vaults, 7 Enclosed SealWalls & NWLockedZone 4-stage locks
	print("\n--- [7/10] Kiểm tra 21 SealedChest Vaults, 7 Enclosed SealWalls & NWLockedZone ---")
	_verify_vaults_and_seals(scene)

	# 8. All 5 GDD Puzzle Clusters & Ancient Zipline (Khu 17)
	print("\n--- [8/10] Kiểm tra 5 GDD Puzzle Clusters & AncientZipline (Khu 17) ---")
	await _verify_five_gdd_clusters(scene)

	# 9. All 14 Arenas + NextMapPortalGoal + reward_gates unlock
	print("\n--- [9/10] Kiểm tra tất cả 14 Arenas, Wave1/2, Goal & reward_gates ---")
	await _verify_all_14_arenas(scene)

	# 10. Main Puzzles (Puzzle01..03), Secret Areas, Packed Colliders, Player, HUD, Checkpoints, HintStones, KillZone
	print("\n--- [10/10] Kiểm tra MainPuzzles 1..3, SecretAreas, Colliders, Player & HUD ---")
	await _verify_legacy_main_puzzles_and_core_nodes(scene)

	# 12. Secret02 Arena Wall Ring, South Gate, NW Target, Relocated Chest_Crossroads & Gun-Through-Breach E2E
	await _verify_secret02_arena_puzzle(scene)

	# Tổng kết
	print("==================================================================")
	print("  KẾT QUẢ KIỂM THỬ: %d Passed, %d Failed" % [_tests_passed, _tests_failed])
	print("==================================================================")

	if _tests_failed > 0:
		print(">>> CÓ TEST THẤT BẠI! <<<")
		quit(1)
	else:
		print(">>> TẤT CẢ KIỂM THỬ DESERT V3 ĐỀU THÀNH CÔNG (PASSED)! <<<")
		quit(0)


func _verify_physics_anti_bypass(scene: Node3D) -> void:
	var space_state := scene.get_world_3d().direct_space_state
	_assert(space_state != null, "Lấy được PhysicsDirectSpaceState3D từ scene")
	if space_state == null:
		return

	var exclude := _collect_non_barrier_rids(scene)
	var sa := scene.get_node_or_null("Gameplay/SecretAreas")
	var mp := scene.get_node_or_null("Gameplay/MainPuzzles")
	var ar := scene.get_node_or_null("Gameplay/Arenas")
	var probe_heights: Array[float] = [0.8, 2.2]

	# NWLockedZone: từ interior (-90, 7, -56), rương, và cửa cổ họng (-78, 7, -42) -> không khe hở bên hông/sau lưng/trên cổng
	var nw_chest := sa.get_node_or_null("NWLockedZone/Sanctuary/Chest_NWLockedZone") as Node3D if sa else null
	_assert(nw_chest != null, "NWLockedZone có Chest_NWLockedZone để probe")
	_probe_perimeter_360(space_state, Vector3(-90.0, 7.0, -56.0), 38.0, probe_heights, exclude, "NWLockedZone_Interior", 1.0, false)
	if nw_chest != null:
		_probe_perimeter_360(space_state, nw_chest.global_position, 38.0, probe_heights, exclude, "NWLockedZone_Chest", 1.0, false)
	_probe_perimeter_360(space_state, Vector3(-81.5, 7.0, -45.5), 44.0, probe_heights, exclude, "NWLockedZone_Throat", 1.0, false)

	# Secret01 & Secret03 trước khi phá khóa (kín 360° ở độ cao đi bộ 0.8m; vách Nam hạ thấp <= 2.2m theo quy tắc camera)
	var walk_heights: Array[float] = [0.8]
	var secret_probes := [
		["Secret01_Chest", sa.get_node_or_null("Secret01_HammerCliffGrotto/Chest_S01") as Node3D, 14.0],
		["Secret03_Chest", sa.get_node_or_null("Secret03_GunLakeTargetIsland/Chest_S03") as Node3D, 14.0],
	]
	for sp in secret_probes:
		var node: Node3D = sp[1]
		_assert(node != null, "Tồn tại %s cho physics probe" % sp[0])
		if node != null:
			_probe_perimeter_360(space_state, node.global_position, float(sp[2]), walk_heights, exclude, sp[0], 0.8, true)

	# Secret02 trước khi mở cổng: bậu dưới [0..0.78m] và dầm trên [2.18..4.20m] kín 360° (chừa khe bắn đạn SE ở y~1.0m)
	var s02_chest_probe := sa.get_node_or_null("Secret02_FanBuriedOasisVault/Chest_S02") as Node3D if sa else null
	_assert(s02_chest_probe != null, "Tồn tại Secret02_Chest cho physics probe")
	if s02_chest_probe != null:
		var s02_heights: Array[float] = [0.45, 2.45]
		_probe_perimeter_360(space_state, s02_chest_probe.global_position, 14.0, s02_heights, exclude, "Secret02_Chest_ArenaRing", 0.8, true)

	# Secret04: đáy hầm khóa kín 360° ở [0.8, 2.2], rương đặt trên bệ CryptPlinth cao >= 11.8m
	_probe_perimeter_360(space_state, Vector3(40.0, 7.0, -30.5), 14.0, probe_heights, exclude, "Secret04_FloorCenter", 0.8, true)
	var s04_chest := sa.get_node_or_null("Secret04_HammerAndFanRuinsCrypt/Chest_S04") as Node3D if sa else null
	_assert(
		s04_chest != null and s04_chest.global_position.y >= 11.8,
		"Secret04_Chest nằm trên bệ CryptPlinth cao >= 11.8m (y=%.2fm)" % (s04_chest.global_position.y if s04_chest != null else -999.0)
	)

	# PyramidSandstormBarrier: probe vòng ngoài 360° chứng minh bão cát + Đại cổng bịt kín chu vi Kim Tự Tháp [92..131.5] × [-23.5..+15.5]
	var sandstorm_body := scene.get_node_or_null("Gameplay/Quizzes/PyramidApproachGrandGate/PyramidSandstormBarrier/Body") as StaticBody3D
	_assert(sandstorm_body != null and sandstorm_body.get_child_count() == 5,
		"PyramidSandstormBarrier/Body có đủ 5 đoạn collider khép kín chu vi Kim Tự Tháp")
	var storm_breached: Array[String] = []
	var pyr_center := Vector3(111.75, 8.2, -4.0)
	for step in range(72):
		var deg := step * 5.0
		var rad := deg_to_rad(deg)
		var dir := Vector3(cos(rad), 0.0, sin(rad))
		var q_in := PhysicsRayQueryParameters3D.create(pyr_center + dir * 28.0, pyr_center)
		q_in.exclude = exclude
		q_in.hit_from_inside = true
		q_in.hit_back_faces = true
		var res_in := space_state.intersect_ray(q_in)
		if res_in.is_empty():
			storm_breached.append("deg=%.0f(empty)" % deg)
		else:
			var hp: Vector3 = res_in["position"]
			if absf(hp.x - pyr_center.x) < 18.8 and absf(hp.z - pyr_center.z) < 18.8:
				storm_breached.append("deg=%.0f(inside_%.1f_%.1f)" % [deg, hp.x, hp.z])
	_assert(storm_breached.is_empty(),
		"Physics 360° Perimeter [PyramidSandstormBarrier + GrandGate]: 0/72 tia xuyên chu vi Kim Tự Tháp%s" % (
			"" if storm_breached.is_empty() else " | BREACH: %s" % str(storm_breached.slice(0, 5))
		))

	var c3_p := mp.get_node_or_null("Cluster3_SongNam") if mp else null
	var dam_p := mp.get_node_or_null("Cluster4_NorthDamAndFalls/SuonNuiBac_Dam") if mp else null
	var falls_p := mp.get_node_or_null("Cluster4_NorthDamAndFalls/ThacNuocDenPuzzle") if mp else null

	# Tất cả 21 Reward Vaults (SealedChest): rương tồn tại & thông thoáng vật lý (không bị chôn/chồng collider)
	var vault_chests := [
		["VillageSupply_Vault", mp.get_node_or_null("Puzzle01_VillageWellSwitch/Chest_VillageWell") if mp else null],
		["WatchtowerCache_Vault", mp.get_node_or_null("Puzzle02_WatchtowerLightBeam/Chest_Watchtower") if mp else null],
		["TempleSanctum_Vault", mp.get_node_or_null("Puzzle03_TempleTorchHieroglyph/Chest_TempleSanctum") if mp else null],
		["CanyonReward_Vault", ar.get_node_or_null("Chest_CanyonReward") if ar else null],
		["BanditVault_Vault", ar.get_node_or_null("Chest_BanditVault") if ar else null],
		["TempleCourtyard_Vault", ar.get_node_or_null("Chest_Arena04") if ar else null],
		["RuinsArena_Vault", ar.get_node_or_null("Chest_Arena05") if ar else null],
		["ConCatPuzzle_Vault", mp.get_node_or_null("Cluster2_ConCat/ConCatTerracePuzzle/ConCatPuzzleChest") if mp else null],
		["SongNam_Vault", c3_p.get_node_or_null("Chest_SongNamWheel") if c3_p else null],
		["NorthDam_Vault", dam_p.get_node_or_null("Chest_NorthDam") if dam_p else null],
		["Falls_Vault", falls_p.get_node_or_null("Chest_FallsPuzzle") if falls_p else null],
		["RuinsSanctum_Vault", mp.get_node_or_null("Cluster5_RuinsAndZipline/RuinsSanctumChest") if mp else null],
		["Arena07Vault_Vault", ar.get_node_or_null("Chest_Arena07") if ar else null],
		["Arena08Vault_Vault", ar.get_node_or_null("Chest_Arena08") if ar else null],
		["Arena09Vault_Vault", ar.get_node_or_null("Chest_Arena09") if ar else null],
		["Arena10Vault_Vault", ar.get_node_or_null("Chest_Arena10") if ar else null],
		["Arena11Vault_Vault", ar.get_node_or_null("Chest_Arena11") if ar else null],
		["Arena12Vault_Vault", ar.get_node_or_null("Chest_Arena12") if ar else null],
		["Arena13Vault_Vault", ar.get_node_or_null("Chest_Arena13") if ar else null],
		["ZiplineSquareVault_Vault", ar.get_node_or_null("ZiplineSquareChest") if ar else null],
		["SummitBossVault_Vault", ar.get_node_or_null("SummitBossChest") if ar else null],
	]
	for vc in vault_chests:
		var chest_node := vc[1] as Node3D
		_assert(chest_node != null, "Tồn tại rương trong %s" % vc[0])
		if chest_node != null:
			_check_chest_clearance(space_state, chest_node, exclude, vc[0], 0.35, 1.0)


func _verify_vaults_and_seals(scene: Node3D) -> void:
	var mp := scene.get_node_or_null("Gameplay/MainPuzzles")
	var ar := scene.get_node_or_null("Gameplay/Arenas")
	var sa := scene.get_node_or_null("Gameplay/SecretAreas")
	var c3 := mp.get_node_or_null("Cluster3_SongNam") if mp else null
	var dam := mp.get_node_or_null("Cluster4_NorthDamAndFalls/SuonNuiBac_Dam") if mp else null
	var falls := mp.get_node_or_null("Cluster4_NorthDamAndFalls/ThacNuocDenPuzzle") if mp else null
	var c5 := mp.get_node_or_null("Cluster5_RuinsAndZipline") if mp else null

	var sealed_vaults := [
		[mp.get_node_or_null("Puzzle01_VillageWellSwitch/VillageSupply_Vault") if mp else null, mp.get_node_or_null("Puzzle01_VillageWellSwitch/Chest_VillageWell") if mp else null],
		[mp.get_node_or_null("Puzzle02_WatchtowerLightBeam/WatchtowerCache_Vault") if mp else null, mp.get_node_or_null("Puzzle02_WatchtowerLightBeam/Chest_Watchtower") if mp else null],
		[mp.get_node_or_null("Puzzle03_TempleTorchHieroglyph/TempleSanctum_Vault") if mp else null, mp.get_node_or_null("Puzzle03_TempleTorchHieroglyph/Chest_TempleSanctum") if mp else null],
		[ar.get_node_or_null("CanyonReward_Vault") if ar else null, ar.get_node_or_null("Chest_CanyonReward") if ar else null],
		[ar.get_node_or_null("BanditVault_Vault") if ar else null, ar.get_node_or_null("Chest_BanditVault") if ar else null],
		[ar.get_node_or_null("TempleCourtyardVault_Vault") if ar else null, ar.get_node_or_null("Chest_Arena04") if ar else null],
		[ar.get_node_or_null("RuinsArenaVault_Vault") if ar else null, ar.get_node_or_null("Chest_Arena05") if ar else null],
		[mp.get_node_or_null("Cluster2_ConCat/ConCatTerracePuzzle/ConCatPuzzle_Vault") if mp else null, mp.get_node_or_null("Cluster2_ConCat/ConCatTerracePuzzle/ConCatPuzzleChest") if mp else null],
		[c3.get_node_or_null("SongNamVault_Vault") if c3 else null, c3.get_node_or_null("Chest_SongNamWheel") if c3 else null],
		[dam.get_node_or_null("NorthDamVault_Vault") if dam else null, dam.get_node_or_null("Chest_NorthDam") if dam else null],
		[falls.get_node_or_null("FallsVault_Vault") if falls else null, falls.get_node_or_null("Chest_FallsPuzzle") if falls else null],
		[c5.get_node_or_null("RuinsSanctum_Vault") if c5 else null, c5.get_node_or_null("RuinsSanctumChest") if c5 else null],
		[ar.get_node_or_null("Arena07Vault_Vault") if ar else null, ar.get_node_or_null("Chest_Arena07") if ar else null],
		[ar.get_node_or_null("Arena08Vault_Vault") if ar else null, ar.get_node_or_null("Chest_Arena08") if ar else null],
		[ar.get_node_or_null("Arena09Vault_Vault") if ar else null, ar.get_node_or_null("Chest_Arena09") if ar else null],
		[ar.get_node_or_null("Arena10Vault_Vault") if ar else null, ar.get_node_or_null("Chest_Arena10") if ar else null],
		[ar.get_node_or_null("Arena11Vault_Vault") if ar else null, ar.get_node_or_null("Chest_Arena11") if ar else null],
		[ar.get_node_or_null("Arena12Vault_Vault") if ar else null, ar.get_node_or_null("Chest_Arena12") if ar else null],
		[ar.get_node_or_null("Arena13Vault_Vault") if ar else null, ar.get_node_or_null("Chest_Arena13") if ar else null],
		[ar.get_node_or_null("ZiplineSquareVault_Vault") if ar else null, ar.get_node_or_null("ZiplineSquareChest") if ar else null],
		[ar.get_node_or_null("SummitBossVault_Vault") if ar else null, ar.get_node_or_null("SummitBossChest") if ar else null],
	]
	_assert(sealed_vaults.size() == 21, "Kiểm tra đủ 21 SealedChest Reward Vaults")
	for pair in sealed_vaults:
		var v: Node = pair[0]
		var ch: Node = pair[1]
		_assert(v != null, "Vault Plinth tồn tại: %s" % (v.name if v != null else "null"))
		if v != null:
			_assert(v.get_node_or_null("Plinth") != null, "%s có Plinth" % v.name)
			for old_obs in ["RockFlankL", "RockFlankR", "BackWall", "LeftWall", "RightWall"]:
				_assert(v.get_node_or_null(old_obs) == null, "%s đã bỏ rào cổng rời %s" % [v.name, old_obs])
		_assert(
			ch != null and bool(ch.get("is_locked")) == true and ch.get_node_or_null("SealVisual") != null,
			"SealedChest %s khởi đầu BỊ PHONG ẤN (is_locked=true) và có SealVisual" % (ch.name if ch != null else "null")
		)

	# Các cổng đứng giữa đồng trống dễ đi vòng đều đã được gỡ bỏ
	var removed_open_gates := [
		scene.get_node_or_null("Gameplay/Quizzes/PyramidApproachGrandGate/GrandGate_SealWalls"),
		ar.get_node_or_null("TempleApproachGate") if ar else null,
		ar.get_node_or_null("EastAvenueGate") if ar else null,
		c3.get_node_or_null("SouthRiverEastGate") if c3 else null,
		dam.get_node_or_null("NorthDamEastGate") if dam else null,
		falls.get_node_or_null("TempleFallsSealGate") if falls else null,
		falls.get_node_or_null("TempleFallsPurpleGate") if falls else null,
		c5.get_node_or_null("ZiplineExitSealGate") if c5 else null,
		c5.get_node_or_null("ZiplineExitPurpleGate") if c5 else null,
	]
	for rg in removed_open_gates:
		_assert(rg == null, "Đã gỡ bỏ cổng đứng lẻ dễ đi vòng: %s" % (rg.name if rg != null else "removed"))

	# Giữ lại 4 cụm SealWalls tại miệng các khu ẩn hẻm núi kín: NWLockedZone (1) & Secret01, 03, 04 (3); Secret02 dùng ArenaWalls
	var seals := [
		[sa.get_node_or_null("NWLockedZone/LockFinalSeal_SealWalls") if sa else null, 3.5],
		[sa.get_node_or_null("Secret01_HammerCliffGrotto/Secret01Mouth_SealWalls") if sa else null, 1.8],
		[sa.get_node_or_null("Secret03_GunLakeTargetIsland/Secret03Mouth_SealWalls") if sa else null, 1.8],
		[sa.get_node_or_null("Secret04_HammerAndFanRuinsCrypt/Secret04Mouth_SealWalls") if sa else null, 1.8],
	]
	_assert(seals.size() == 4, "Kiểm tra đủ 4 cụm SealWalls hẻm núi/hầm kín")
	for sinfo in seals:
		var sw: Node = sinfo[0]
		var mh: float = sinfo[1]
		_assert(sw != null, "SealWalls tồn tại: %s" % (sw.name if sw != null else "null"))
		if sw != null:
			_check_box_col(sw.get_node_or_null("FlankWallL"), mh, "%s/FlankWallL" % sw.name)
			_check_box_col(sw.get_node_or_null("FlankWallR"), mh, "%s/FlankWallR" % sw.name)
			_assert(sw.get_node_or_null("MouthHeader") == null, "%s không có MouthHeader che camera" % sw.name)

	var s02_arena := sa.get_node_or_null("Secret02_FanBuriedOasisVault/ArenaWalls") if sa else null
	_assert(s02_arena != null, "Secret02 có ArenaWalls thay thế tường núi")
	if s02_arena != null:
		for req_node in [
			"Wall_SE_Shoulder", "Wall_SE_BrokenCorner", "Wall_SE_EastShoulder",
			"Wall_NE_EastShoulder", "Wall_NE_Corner", "Wall_NE_NorthShoulder",
			"Wall_NW_NorthShoulder", "Wall_NW_Corner", "Wall_NW_WestShoulder",
			"Wall_SW_WestShoulder", "Wall_SW_Corner", "Wall_SW_Shoulder",
			"Wall_North_Straight", "Wall_East_Straight", "Wall_West_Straight",
			"GatePillar_W", "GatePillar_E",
			"Prop_WeaponRack", "Prop_CrossedSpears", "Prop_HornedSkull", "Prop_DryBones_SW", "Prop_DryBones_NE",
		]:
			_assert(s02_arena.get_node_or_null(req_node) != null, "Secret02/ArenaWalls có %s" % req_node)

	var nw := sa.get_node_or_null("NWLockedZone") if sa else null
	_assert(nw != null and nw.get_node_or_null("NWBlastRockPile") == null and nw.get_node_or_null("LockGate_Hammer") == null and nw.get_node_or_null("LockGate_Fan") == null,
		"NWLockedZone chỉ dùng 1 khóa duy nhất (Cổng Súng), đã bỏ đá/cát chồng lớp")
	for lgn in ["LockGate_Gun", "LockGate_Final"]:
		_assert(nw != null and nw.get_node_or_null(lgn) != null, "NWLockedZone có %s" % lgn)


func _verify_five_gdd_clusters(scene: Node3D) -> void:
	var mp := scene.get_node_or_null("Gameplay/MainPuzzles")
	var arenas_node := scene.get_node_or_null("Gameplay/Arenas")

	# Cluster 1: Ao Làng & Hồ Ốc Đảo
	var c1 := mp.get_node_or_null("Cluster1_AoLangHoOcDao") if mp else null
	_assert(c1 != null, "Có Cluster1_AoLangHoOcDao")
	var ao := c1.get_node_or_null("AoLangPuzzle") if c1 else null
	_assert(ao != null and ao.get_node_or_null("AoLangPier") != null and ao.get_node_or_null("AoLangIslandChest") != null,
		"Cluster 1: AoLangPier & AoLangIslandChest tồn tại")
	var lotus_expected := {
		"AoLangLotus_1": 2,
		"AoLangLotus_2": 1,
		"AoLangLotus_3": 1,
		"AoLangLotus_Night": 1,
	}
	for ln: String in lotus_expected.keys():
		var lotus: Node = ao.get_node_or_null(ln) if ao else null
		var exp_t: int = lotus_expected[ln]
		var has_dn: bool = lotus != null and lotus.get_script() != null and lotus.has_method("_should_be_active")
		_assert(
			has_dn and int(lotus.get("active_time")) == exp_t,
			"Cluster 1: %s có script DayNightLotus & active_time == %d" % [ln, exp_t]
		)
		var exp_day: bool = (exp_t == 0 or exp_t == 2)
		var exp_night: bool = (exp_t == 1 or exp_t == 2)
		_assert(
			has_dn and bool(lotus.call("_should_be_active", false)) == exp_day and bool(lotus.call("_should_be_active", true)) == exp_night,
			"Cluster 1: %s _should_be_active(false)==%s, _should_be_active(true)==%s" % [ln, str(exp_day), str(exp_night)]
		)
	var ho := c1.get_node_or_null("HoOcDaoPuzzle") if c1 else null
	_assert(ho != null and ho.get_node_or_null("OasisSunMoonTotem") != null and ho.get_node_or_null("OasisIslandChest") != null,
		"Cluster 1: OasisSunMoonTotem & OasisIslandChest tồn tại")
	var st_w1 := ho.get_node_or_null("OasisStone_W1") if ho else null
	var st_n1 := ho.get_node_or_null("OasisStone_N1") if ho else null
	_assert(st_w1 != null and int(st_w1.get("mode")) == 0, "Cluster 1: OasisStone_W1 có mode == 0 (ALWAYS_ACTIVE)")
	for wn: String in ["OasisStone_W2", "OasisStone_W3", "OasisStone_W4"]:
		var st_w: Node = ho.get_node_or_null(wn) if ho else null
		_assert(st_w != null and int(st_w.get("mode")) == 1, "Cluster 1: %s có mode == 1 (NIGHT_RISE)" % wn)
	_assert(st_n1 != null and int(st_n1.get("mode")) == 1, "Cluster 1: OasisStone_N1 có mode == 1 (NIGHT_RISE)")
	_assert(ho != null and ho.get_node_or_null("OasisCrumble_E1") != null, "Cluster 1: OasisCrumble_E1 tồn tại")

	# Cluster 2: Cồn Cát (Quicksand, Sokoban, Reflector, GunPopup, ResetPedestal, AND Gate)
	var c2 := mp.get_node_or_null("Cluster2_ConCat") if mp else null
	_assert(c2 != null and c2.get_node_or_null("ConCatGeyser_RidgeLift") == null and c2.get_node_or_null("ConCatGeyser_SpineBoost") == null and c2.get_node_or_null("ConCatQuicksand_1") != null,
		"Cluster 2: đã xóa 2 cột cát gần Làng và giữ ConCatQuicksand_1")
	var ct := c2.get_node_or_null("ConCatTerracePuzzle") if c2 else null
	var blk1 := ct.get_node_or_null("ConCatBlock_1Cell") as Node3D if ct else null
	var blk2 := ct.get_node_or_null("ConCatBlock_2Cell") as Node3D if ct else null
	var sock1 := ct.get_node_or_null("ConCatSocket_1Cell") as Area3D if ct else null
	var sock2 := ct.get_node_or_null("ConCatSocket_2Cell") as Area3D if ct else null
	var refl := ct.get_node_or_null("ConCatReflector_SW") as Node3D if ct else null
	var popup := ct.get_node_or_null("ConCatGunPopup") as Node3D if ct else null
	var ped := ct.get_node_or_null("ConCatResetPedestal") as Node3D if ct else null
	var ct_chest := ct.get_node_or_null("ConCatPuzzleChest") as Node3D if ct else null
	_assert(blk1 != null and blk2 != null and sock1 != null and sock2 != null and refl != null and popup != null and ped != null and ct_chest != null,
		"Cluster 2: đầy đủ Block1/2, Socket1/2, Reflector_SW, ConCatGunPopup, ConCatResetPedestal, ConCatPuzzleChest")
	if blk1 != null and popup != null:
		_assert(blk1.get_node_or_null("CollisionShape3D") != null and blk1.get_node_or_null("Visuals") != null,
			"Cluster 2: ConCatBlock_1Cell có CollisionShape3D & Visuals")
		_assert(popup.get_node_or_null("PlateArea/CollisionShape3D") != null and popup.get_node_or_null("TargetPillar/TargetBody/CollisionShape3D") != null,
			"Cluster 2: ConCatGunPopup có collider PlateArea & TargetBody")
	if refl != null and popup != null:
		var target_pillar := popup.get_node_or_null("TargetPillar") as Node3D
		_assert(
			target_pillar != null and absf(target_pillar.global_position.z - refl.global_position.z) < 0.15,
			"Cluster 2: TargetPillar thẳng hàng Z với ConCatReflector_SW (dz=%.3fm < 0.15m)" % (absf(target_pillar.global_position.z - refl.global_position.z) if target_pillar != null else 999.0)
		)
	if refl != null and refl.has_method("try_reflect_bullet"):
		var bounced: Vector3 = refl.call("try_reflect_bullet", Vector3(0.0, 0.0, -1.0))
		_assert(bounced.distance_to(Vector3(-1.0, 0.0, 0.0)) < 0.01,
			"Cluster 2: ConCatReflector_SW phản xạ tia Bắc (-Z) sang Tây (-X)")
	if ct_chest != null and blk1 != null and blk2 != null and sock1 != null and sock2 != null and popup != null:
		_assert(bool(ct_chest.get("is_locked")) == true, "Cluster 2: ConCatPuzzleChest ban đầu BỊ PHONG ẤN")
		blk1.global_position = sock1.global_position
		blk2.global_position = sock2.global_position
		for _f in range(4):
			await physics_frame
		_assert(bool(sock1.get("is_on")) and bool(sock2.get("is_on")) and bool(ct_chest.get("is_locked")),
			"Cluster 2: ConCatPuzzleChest vẫn phong ấn khi mới đủ Socket1+2 (thiếu GunPopup)")
		popup.set("is_on", true)
		for _f in range(4):
			await physics_frame
		_assert(bool(ct_chest.get("is_locked")) == false,
			"Cluster 2: ConCatPuzzleChest giải phong ấn khi Socket1 + Socket2 + ConCatGunPopup cùng thỏa mãn (AND)")
	if ped != null and blk1 != null and blk2 != null and ped.has_method("on_tail_hit"):
		ped.call("on_tail_hit", Vector3.ZERO, false)
		for _f in range(3):
			await physics_frame
		_assert(blk1.global_position.distance_to(Vector3(-42.0, 5.0, 26.0)) < 0.25 and blk2.global_position.distance_to(Vector3(-42.0, 5.0, 28.5)) < 0.25,
			"Cluster 2: ConCatResetPedestal đưa Block1 & Block2 về vị trí spawn")

	# Cluster 3: Sông Nam WaterWheel -> Bridge_SongNam (SourceDrivenBridge) & Chest_SongNamWheel
	var c3 := mp.get_node_or_null("Cluster3_SongNam") if mp else null
	var ww := c3.get_node_or_null("SongNamWaterWheel") if c3 else null
	var bridge_sn := scene.get_node_or_null("Bridges/Bridge_SongNam") as Node3D
	var sn_chest := c3.get_node_or_null("Chest_SongNamWheel") as Node3D if c3 else null
	_assert(ww != null and ww.get_node_or_null("Visual/Wheel") != null and ww.get_node_or_null("CollisionShape3D") != null,
		"Cluster 3: SongNamWaterWheel có Visual/Wheel & CollisionShape3D")
	_assert(
		ww != null and (ww as Node3D).global_position.z >= 47.5 and (ww as Node3D).global_position.z <= 52.0,
		"Cluster 3: SongNamWaterWheel đặt giữa lòng Sông Nam (z=%.2fm in [47.5..52.0])" % ((ww as Node3D).global_position.z if ww != null else -999.0)
	)
	_assert(bridge_sn != null and bool(bridge_sn.get("is_raised")) == false and bool(bridge_sn.get("stay_raised")) == false,
		"Cluster 3: Bridge_SongNam ban đầu CHÌM dưới nước và stay_raised == false")
	_assert(sn_chest != null and bool(sn_chest.get("is_locked")) == true,
		"Cluster 3: Chest_SongNamWheel ban đầu BỊ PHONG ẤN")
	if ww != null and bridge_sn != null and sn_chest != null and ww.has_method("on_tail_hit"):
		ww.call("on_tail_hit", Vector3.ZERO, false)
		for _f in range(4):
			await physics_frame
		_assert(bool(ww.get("is_on")) and bool(bridge_sn.get("is_raised")) and not bool(sn_chest.get("is_locked")),
			"Cluster 3: SongNamWaterWheel on_tail_hit làm Bridge_SongNam nổi lên và mở khóa Chest_SongNamWheel")

	# Cluster 4: Đập Núi Bắc (Bridge_SongBac_Upper + Chest_NorthDam) & Thác Nước Đền (FallsShortcutGeyser + Chest_FallsPuzzle)
	var c4 := mp.get_node_or_null("Cluster4_NorthDamAndFalls") if mp else null
	var dam := c4.get_node_or_null("SuonNuiBac_Dam") if c4 else null
	var dam_sw_w := dam.get_node_or_null("NorthDamSwitchW") as Node3D if dam else null
	var dam_boulder_e := dam.get_node_or_null("NorthDamBoulderE") if dam else null
	var bridge_sb := scene.get_node_or_null("Bridges/Bridge_SongBac_Upper") as Node3D
	var dam_chest := dam.get_node_or_null("Chest_NorthDam") as Node3D if dam else null
	_assert(dam != null and dam_sw_w != null and dam_boulder_e != null and bridge_sb != null and dam_chest != null,
		"Cluster 4: SuonNuiBac_Dam có NorthDamSwitchW, NorthDamBoulderE, Bridge_SongBac_Upper, Chest_NorthDam")
	if dam_sw_w != null:
		_assert(dam_sw_w.global_position.x > -37.0,
			"Cluster 4: NorthDamSwitchW (x=%.1f) nằm phía Đông Arena10 (-46)" % dam_sw_w.global_position.x)
	if bridge_sb != null and dam_chest != null:
		_assert(bool(bridge_sb.get("is_raised")) == false and bool(bridge_sb.get("stay_raised")) == true,
			"Cluster 4: Bridge_SongBac_Upper ban đầu CHÌM (stay_raised=true)")
		_assert(bool(dam_chest.get("is_locked")) == true, "Cluster 4: Chest_NorthDam ban đầu BỊ PHONG ẤN")
		var dam_sw_e := dam.get_node_or_null("NorthDamSwitchE") as Node3D
		var dam_bw := dam.get_node_or_null("NorthDamBoulderW") as Node3D
		var dam_be := dam_boulder_e as Node3D
		if dam_bw != null:
			dam_bw.global_position = dam_sw_w.global_position + Vector3(0.0, 0.5, 0.0)
			dam_sw_w.call("_on_body_entered", dam_bw)
		for _f in range(3):
			await physics_frame
		_assert(bool(bridge_sb.get("is_raised")) == false and bool(dam_chest.get("is_locked")) == true,
			"Cluster 4: Bridge_SongBac_Upper & Chest_NorthDam vẫn khóa khi mới nhấn 1/2 công tắc Đập")
		if dam_sw_e != null and dam_be != null:
			dam_be.global_position = dam_sw_e.global_position + Vector3(0.0, 0.5, 0.0)
			dam_sw_e.call("_on_body_entered", dam_be)
		for _f in range(4):
			await physics_frame
		_assert(bool(bridge_sb.get("is_raised")) == true and bool(dam_chest.get("is_locked")) == false,
			"Cluster 4: Bridge_SongBac_Upper nổi lên & Chest_NorthDam giải phong ấn khi nhấn đủ 2 công tắc Đập")

	var falls := c4.get_node_or_null("ThacNuocDenPuzzle") if c4 else null
	var cw := falls.get_node_or_null("FallsChimeW") if falls else null
	var ce := falls.get_node_or_null("FallsChimeE") if falls else null
	var f_chest := falls.get_node_or_null("Chest_FallsPuzzle") as Node3D if falls else null
	var f_geyser := falls.get_node_or_null("FallsShortcutGeyser") as Node3D if falls else null
	_assert(falls != null and cw != null and ce != null and f_chest != null and f_geyser != null,
		"Cluster 4: ThacNuocDenPuzzle có FallsChimeW, FallsChimeE, Chest_FallsPuzzle, FallsShortcutGeyser")
	if cw != null and ce != null and f_chest != null and f_geyser != null:
		_assert(bool(f_chest.get("is_locked")) == true and bool(f_geyser.get("is_erupting")) == false,
			"Cluster 4: Chest_FallsPuzzle phong ấn & FallsShortcutGeyser tắt ban đầu")
		cw.call("trigger")
		for _f in range(3):
			await physics_frame
		_assert(bool(f_chest.get("is_locked")) == true and bool(f_geyser.get("is_erupting")) == false,
			"Cluster 4: Chest_FallsPuzzle & FallsShortcutGeyser vẫn khóa khi mới rung 1/2 WindChime")
		ce.call("trigger")
		for _f in range(4):
			await physics_frame
		_assert(bool(f_chest.get("is_locked")) == false and bool(f_geyser.get("is_erupting")) == true,
			"Cluster 4: Chest_FallsPuzzle giải phong ấn & FallsShortcutGeyser bật khi đủ 2/2 WindChimes")

	# Cluster 5: Cao Nguyên Tàn Tích (3 Dials -> RuinsSanctumChest) & AncientZipline (Khu 17)
	var c5 := mp.get_node_or_null("Cluster5_RuinsAndZipline") if mp else null
	var r_chest := c5.get_node_or_null("RuinsSanctumChest") if c5 else null
	_assert(c5 != null and r_chest != null and bool(r_chest.get("is_locked")) == true,
		"Cluster 5: RuinsSanctumChest tồn tại và ban đầu BỊ PHONG ẤN")
	if c5 != null and r_chest != null:
		for dn in ["RuinsDial_1", "RuinsDial_2", "RuinsDial_3"]:
			var d := c5.get_node_or_null(dn)
			_assert(d != null, "Cluster 5: có %s" % dn)
			if d != null:
				for _h in range(4):
					if bool(d.get("is_on")):
						break
					d.call("on_tail_hit", Vector3.ZERO, false)
		for _f in range(4):
			await physics_frame
		_assert(bool(r_chest.get("is_locked")) == false, "Cluster 5: RuinsSanctumChest mở phong ấn khi 3 RuinsDial khớp mặt")

	var zip := c5.get_node_or_null("AncientZipline") as Node3D if c5 else null
	_assert(
		zip != null and zip.global_position.distance_to(Vector3(113.0, 15.0, 2.2)) < 0.5,
		"Cluster 5 (Khu 17): AncientZipline đặt tại đỉnh Kim Tự Tháp ~ (113, 15, 2.2)"
	)
	if zip != null:
		var land_pt: Vector3 = zip.global_position + (zip.get("end_offset") as Vector3)
		_assert(land_pt.distance_to(Vector3(110.0, 5.0, 44.0)) < 0.5,
			"Cluster 5 (Khu 17): AncientZipline hạ cánh tại QuangTruongCapTruot ~ (110, 5, 44)")

	var z_chest := arenas_node.get_node_or_null("ZiplineSquareChest") if arenas_node else null
	_assert(c5.get_node_or_null("ZiplineExitSealGate") == null and z_chest != null and bool(z_chest.get("is_locked")) == true,
		"Cluster 5 (Khu 17): Đã gỡ ZiplineExitSealGate & ZiplineSquareChest ban đầu BỊ PHONG ẤN")


func _verify_all_14_arenas(scene: Node3D) -> void:
	var arenas_root := scene.get_node_or_null("Gameplay/Arenas")
	_assert(arenas_root != null, "Có Gameplay/Arenas")
	if arenas_root == null:
		return

	var expected_arenas := [
		"Arena01_SouthValleyPatrol",
		"Arena02_DunesCanyonAmbush",
		"Arena03_OasisBanditCamp",
		"Arena04_TempleCourtyard",
		"Arena05_RuinsPlateau",
		"Arena06_PyramidSummitBoss",
		"Arena07_ThungLungLang",
		"Arena08_BoSongNam",
		"Arena09_HoOcDaoMeadow",
		"Arena10_DapNuiBac",
		"Arena11_HoThuongNguon",
		"Arena12_ThacNuocDen",
		"Arena13_DinhVongCanh",
		"Arena14_QuangTruongCapTruot",
	]
	for a_name in expected_arenas:
		var ar := arenas_root.get_node_or_null(a_name)
		_assert(ar != null, "Đấu trường %s tồn tại" % a_name)
		if ar != null and a_name != "Arena01_SouthValleyPatrol":
			var ts := ar.get_node_or_null("TriggerShape") as CollisionShape3D
			var w1 := ar.get_node_or_null("Wave1")
			var w2 := ar.get_node_or_null("Wave2")
			_assert(
				ts != null and ts.shape != null and w1 != null and w1.get_child_count() > 0 and w2 != null and w2.get_child_count() > 0,
				"%s có TriggerShape, Wave1 (%d quái) & Wave2 (%d quái)" % [
					a_name, w1.get_child_count() if w1 else 0, w2.get_child_count() if w2 else 0
				]
			)

	var a06 := arenas_root.get_node_or_null("Arena06_PyramidSummitBoss") as Area3D
	var goal := arenas_root.get_node_or_null("NextMapPortalGoal") as Area3D
	_assert(a06 != null, "Arena06_PyramidSummitBoss tồn tại")
	_assert(goal != null, "NextMapPortalGoal tồn tại")
	if goal != null:
		_assert(bool(goal.get("start_active")) == false, "NextMapPortalGoal khởi đầu start_active = false")
		_assert(goal.global_position.x >= 109.0 and goal.global_position.x <= 119.0, "Goal x nằm trong [109..119]")
		_assert(goal.global_position.z >= -9.0 and goal.global_position.z <= 1.0, "Goal z nằm trong [-9..+1]")
		_assert(absf(goal.global_position.y - 15.05) < 0.4, "Goal y nằm trên đỉnh tháp (~15.05m)")

	if a06 != null and goal != null:
		var boss := a06.get_node_or_null("Wave2/Boss_DesertGuardianBoar") as Node3D
		_assert(
			boss != null and boss.scale.x > 1.5 and float(boss.get("max_hp")) >= 200.0,
			"Arena06 có Boss_DesertGuardianBoar (scale=%.2f > 1.5, max_hp=%.0f >= 200)" % [
				boss.scale.x if boss != null else 0.0,
				float(boss.get("max_hp")) if boss != null else 0.0
			]
		)

		# Kiểm tra vị trí quái của Arena06
		for w in [a06.get_node("Wave1"), a06.get_node("Wave2")]:
			for e in w.get_children():
				var ep: Vector3 = a06.global_position + e.position
				_assert(ep.x >= 108.5 and ep.x <= 119.5, "Quái Arena06 x (%.1f) nằm trong [109..119]" % ep.x)
				_assert(ep.z >= -9.5 and ep.z <= 1.5, "Quái Arena06 z (%.1f) nằm trong [-9..+1]" % ep.z)
				_assert(absf(ep.y - 15.05) < 0.25, "Quái Arena06 y (%.1f) nằm trên sàn đỉnh tháp" % ep.y)

		# Test Arena06 cleared -> goal activated
		a06.emit_signal("cleared")
		for _f in range(3):
			await process_frame
		_assert(goal.visible == true and goal.monitoring == true, "NextMapPortalGoal được kích hoạt khi Arena06 cleared")

	# Kiểm tra reward_gates (khởi đầu khóa -> _finish() mở toàn bộ) cho Arena02..14
	var gated_arenas := [
		"Arena02_DunesCanyonAmbush",
		"Arena03_OasisBanditCamp",
		"Arena04_TempleCourtyard",
		"Arena05_RuinsPlateau",
		"Arena06_PyramidSummitBoss",
		"Arena07_ThungLungLang",
		"Arena08_BoSongNam",
		"Arena09_HoOcDaoMeadow",
		"Arena10_DapNuiBac",
		"Arena11_HoThuongNguon",
		"Arena12_ThacNuocDen",
		"Arena13_DinhVongCanh",
		"Arena14_QuangTruongCapTruot",
	]
	for aname in gated_arenas:
		var ar := arenas_root.get_node_or_null(aname)
		var rgs: Array = ar.get("reward_gates") if ar != null else []
		_assert(ar != null and rgs.size() > 0, "%s có reward_gates khác rỗng (%d)" % [aname, rgs.size()])
		if ar != null and rgs.size() > 0:
			var resolved: Array = []
			for gp in rgs:
				var g := ar.get_node_or_null(gp)
				if g != null:
					resolved.append(g)
			_assert(resolved.size() == rgs.size(), "%s resolve đủ toàn bộ reward_gates" % aname)
			var all_sealed := true
			var blocked_hit := true
			for g in resolved:
				if not bool(g.get("is_locked")) or bool(g.get("is_open")):
					all_sealed = false
				if g.has_method("on_tail_hit"):
					g.call("on_tail_hit", Vector3.ZERO, false)
					if bool(g.get("is_open")):
						blocked_hit = false
			_assert(all_sealed and blocked_hit, "%s SealedChest khởi đầu BỊ PHONG ẤN & chặn mở trước khi dọn Arena" % aname)
			ar.call("_finish")
			for _f in range(4):
				await physics_frame
			var all_unlocked := true
			var can_open_now := true
			for g in resolved:
				if bool(g.get("is_locked")) or bool(g.get("is_open")):
					all_unlocked = false
				if g.has_method("on_tail_hit"):
					g.call("on_tail_hit", Vector3.ZERO, false)
					if not bool(g.get("is_open")):
						can_open_now = false
			_assert(all_unlocked and can_open_now, "%s _finish() gỡ phong ấn để người chơi đánh mở rương" % aname)


func _verify_legacy_main_puzzles_and_core_nodes(scene: Node3D) -> void:
	# Puzzles + Runtime Behavioral Checks (Puzzle01, Puzzle02 & Puzzle03)
	var p01 := scene.get_node_or_null("Gameplay/MainPuzzles/Puzzle01_VillageWellSwitch")
	var p02 := scene.get_node_or_null("Gameplay/MainPuzzles/Puzzle02_WatchtowerLightBeam")
	var p03 := scene.get_node_or_null("Gameplay/MainPuzzles/Puzzle03_TempleTorchHieroglyph")
	_assert(p01 != null, "Có Puzzle01_VillageWellSwitch")
	_assert(p02 != null, "Có Puzzle02_WatchtowerLightBeam")
	_assert(p03 != null, "Có Puzzle03_TempleTorchHieroglyph")

	# Chờ SolarMirror & LightObelisk & SealedChest cập nhật qua physics_frame
	for _f in range(8):
		await physics_frame

	if p01 != null:
		var sw01 := p01.get_node_or_null("WellSwitch") as Node3D
		var b01 := p01.get_node_or_null("PushBoulder01") as Node3D
		var ch01 := p01.get_node_or_null("Chest_VillageWell")
		_assert(sw01 != null and b01 != null and ch01 != null and bool(ch01.get("is_locked")) == true,
			"Puzzle01: Chest_VillageWell ban đầu BỊ PHONG ẤN")
		if sw01 != null and b01 != null and ch01 != null:
			b01.global_position = sw01.global_position + Vector3(0.0, 0.5, 0.0)
			sw01.call("_on_body_entered", b01)
			for _f in range(4):
				await physics_frame
			_assert(bool(ch01.get("is_locked")) == false, "Puzzle01: WellSwitch bật giải phong ấn Chest_VillageWell")

	if p02 != null:
		var m02 := p02.get_node_or_null("WatchtowerSolarMirror")
		var o02 := p02.get_node_or_null("WatchtowerObelisk")
		var c02 := p02.get_node_or_null("Chest_Watchtower")
		_assert(m02 != null and m02.get_node_or_null("CollisionShape3D") != null, "Puzzle02 có WatchtowerSolarMirror kèm CollisionShape3D")
		_assert(o02 != null and o02.get_node_or_null("CollisionShape3D") != null, "Puzzle02 có WatchtowerObelisk kèm CollisionShape3D")
		_assert(o02 != null and bool(o02.get("is_on")) == false, "Puzzle02: ban đầu WatchtowerObelisk chưa bật (gương 0°)")
		_assert(c02 != null and bool(c02.get("is_locked")) == true, "Puzzle02: ban đầu Chest_Watchtower BỊ PHONG ẤN")

		if m02 != null and m02.has_method("on_tail_hit"):
			m02.call("on_tail_hit", Vector3.ZERO, false)
			m02.call("on_tail_hit", Vector3.ZERO, false)
		for _f in range(8):
			await physics_frame

		_assert(o02 != null and bool(o02.get("is_on")) == true, "Puzzle02: xoay gương 90° chiếu trúng WatchtowerObelisk (is_on = true)")
		_assert(c02 != null and bool(c02.get("is_locked")) == false, "Puzzle02: Chest_Watchtower giải phong ấn (is_locked = false)")

	if p03 != null:
		var m03 := p03.get_node_or_null("TempleSolarMirror")
		var o03 := p03.get_node_or_null("TempleObelisk")
		var d03 := p03.get_node_or_null("TempleHieroglyphDial")
		var t03 := p03.get_node_or_null("TempleTotem")
		var c03 := p03.get_node_or_null("Chest_TempleSanctum")
		_assert(m03 != null, "Puzzle03 có TempleSolarMirror")
		_assert(d03 != null and d03.get_node_or_null("CollisionShape3D") != null, "Puzzle03 có TempleHieroglyphDial kèm CollisionShape3D")
		_assert(o03 != null and bool(o03.get("is_on")) == false, "Puzzle03: ban ngày TempleObelisk chưa bật (require_night = true)")
		_assert(c03 != null and bool(c03.get("is_locked")) == true, "Puzzle03: ban đầu Chest_TempleSanctum BỊ PHONG ẤN")

		# Kích hoạt ban đêm qua TempleTotem và xoay HieroglyphDial (1 -> 2 -> 3 -> 0)
		var dn := scene.get_tree().root.get_node_or_null("DayNight")
		var wait_s: float = (float(dn.get("warning_time")) + 0.25) if dn != null else 1.5
		if t03 != null and t03.has_method("_trigger_totem"):
			if dn == null or not bool(dn.get("is_night")):
				t03.call("_trigger_totem")
		if d03 != null and d03.has_method("on_tail_hit"):
			for _hit in range(3):
				d03.call("on_tail_hit", Vector3.ZERO, false)
		# DayNight.set_night() chờ DayNight.warning_time (= cycle_duration * 0.5) trước khi đổi is_night
		await create_timer(wait_s).timeout
		for _f in range(8):
			await physics_frame

		_assert(dn != null and bool(dn.get("is_night")) == true, "Puzzle03: TempleTotem đã chuyển DayNight sang ban đêm (is_night = true)")
		_assert(d03 != null and bool(d03.get("is_on")) == true, "Puzzle03: TempleHieroglyphDial khớp mặt target (is_on = true)")
		_assert(o03 != null and bool(o03.get("is_on")) == true, "Puzzle03: ban đêm TempleObelisk nhận tia trăng (is_on = true)")
		_assert(c03 != null and bool(c03.get("is_locked")) == false, "Puzzle03: Chest_TempleSanctum giải phong ấn khi Dial & Obelisk cùng bật (is_locked = false)")

		# Trả lại trạng thái ban ngày sạch cho DayNight (chờ hết cooldown = 0.2s)
		await create_timer(0.3).timeout
		if dn != null and bool(dn.get("is_night")) and dn.has_method("toggle"):
			dn.call("toggle")
			await create_timer(wait_s).timeout

	# Secret Areas — mỗi khu ẩn chỉ dùng ĐÚNG 1 loại khóa bởi 1 vũ khí duy nhất (Đá Búa hoặc Cổng Súng)
	_assert(scene.get_node_or_null("Gameplay/SecretAreas/NWLockedZone") != null, "Có NWLockedZone")
	var s01 := scene.get_node_or_null("Gameplay/SecretAreas/Secret01_HammerCliffGrotto")
	_assert(s01 != null, "Có Secret01_HammerCliffGrotto")
	if s01 != null:
		var s01_rock := s01.get_node_or_null("HammerSeal_S01")
		_assert(s01_rock != null and s01_rock.has_method("break_pile") and s01.get_node_or_null("Gate_S01") == null,
			"Secret01 chỉ dùng duy nhất BlastRockPile (Búa)")
	var s02 := scene.get_node_or_null("Gameplay/SecretAreas/Secret02_FanBuriedOasisVault")
	_assert(s02 != null, "Có Secret02_FanBuriedOasisVault")
	if s02 != null:
		var t02 := s02.get_node_or_null("GunTarget_S02")
		var g02 := s02.get_node_or_null("Gate_S02")
		_assert(t02 != null and g02 != null and s02.get_node_or_null("BlowableSand_S02") == null and s02.get_node_or_null("FanBoulder_S02") == null,
			"Secret02 chỉ dùng duy nhất Cổng khóa Súng (GunTarget_S02 + Gate_S02)")
	var s03 := scene.get_node_or_null("Gameplay/SecretAreas/Secret03_GunLakeTargetIsland")
	_assert(s03 != null and s03.get_node_or_null("GunTarget_S03") != null and s03.get_node_or_null("Gate_S03") != null,
		"Secret03 chỉ dùng duy nhất Cổng khóa Súng (GunTarget_S03 + Gate_S03)")
	var s04 := scene.get_node_or_null("Gameplay/SecretAreas/Secret04_HammerAndFanRuinsCrypt")
	_assert(s04 != null, "Có Secret04_HammerAndFanRuinsCrypt")
	if s04 != null:
		var s04_rock := s04.get_node_or_null("CrackedCryptSeal")
		_assert(s04_rock != null and s04_rock.has_method("break_pile") and s04.get_node_or_null("BlowableSand_S04") == null and s04.get_node_or_null("FanWindmill_S04") == null,
			"Secret04 chỉ dùng duy nhất BlastRockPile (Búa) ở cửa hầm")

	# Kiểm tra Packed CollisionShape3D được giữ nguyên qua PackedScene.pack()
	var collider_paths := [
		"Gameplay/Arenas/NextMapPortalGoal/CollisionShape3D",
		"Gameplay/Quizzes/PyramidApproachGrandGate/PyramidApproachBarrier/Body/CollisionShape3D",
		"Gameplay/Quizzes/PyramidApproachGrandGate/PyramidSandstormBarrier/Body/Col_0",
		"Gameplay/Arenas/Arena02_DunesCanyonAmbush/TriggerShape",
		"Gameplay/Arenas/Arena03_OasisBanditCamp/TriggerShape",
		"Gameplay/Arenas/Arena04_TempleCourtyard/TriggerShape",
		"Gameplay/Arenas/Arena05_RuinsPlateau/TriggerShape",
		"Gameplay/Arenas/Arena06_PyramidSummitBoss/TriggerShape",
		"Gameplay/Quizzes/Quiz1Zone/CollisionShape3D",
		"Gameplay/Quizzes/Quiz2Zone/CollisionShape3D",
		"Gameplay/MainPuzzles/Puzzle02_WatchtowerLightBeam/WatchtowerZone/CollisionShape3D",
		"Gameplay/MainPuzzles/Puzzle03_TempleTorchHieroglyph/TempleZone/CollisionShape3D",
		"Gameplay/MainPuzzles/Puzzle01_VillageWellSwitch/WellSwitch/CollisionShape3D",
		"Gameplay/SecretAreas/Secret04_HammerAndFanRuinsCrypt/CryptLiftPlatform/CollisionShape3D",
		"Gameplay/SecretAreas/Secret04_HammerAndFanRuinsCrypt/CryptPlinth/CollisionShape3D",
		"Gameplay/KillZone/CollisionShape3D",
	]
	for cp in collider_paths:
		var col_node := scene.get_node_or_null(cp) as CollisionShape3D
		_assert(col_node != null and col_node.shape != null, "Packed collider tồn tại: %s" % cp)

	# Player, HUD, Sun, Checkpoints, HintStones, KillZone
	var player := scene.get_node_or_null("Player")
	_assert(player != null, "Scene có Player (Foxy3D)")
	var hud := scene.get_node_or_null("HUD")
	_assert(hud != null and hud is CanvasLayer, "Scene có HUD CanvasLayer")
	var sun := scene.get_node_or_null("Environment/Sun")
	_assert(sun != null and bool(sun.get("handle_input")) == false, "Environment/Sun có handle_input = false")
	var checkpoints_group := scene.get_node_or_null("Gameplay/Checkpoints")
	_assert(checkpoints_group != null and checkpoints_group.get_child_count() == 6, "Có đủ 6 Checkpoints trong Gameplay/Checkpoints")
	var hint_group := scene.get_node_or_null("Gameplay/HintStones")
	_assert(hint_group != null and hint_group.get_child_count() >= 5, "Có ít nhất 5 HintStones")
	if hint_group != null:
		for hs in hint_group.get_children():
			var hs_col := hs.get_node_or_null("CollisionShape3D") as CollisionShape3D
			_assert(hs_col != null and hs_col.shape != null, "HintStone %s có packed CollisionShape3D" % hs.name)
	var kill_zone := scene.get_node_or_null("Gameplay/KillZone")
	_assert(kill_zone != null, "Có Gameplay/KillZone tại y = -6m")

	# Kiểm tra Model Rương Mới, Biến Mất SealVisual sau mở khóa & Đủ 4 Vũ Khí + Chặn Bắn Xa
	await _verify_chest_visual_seal_and_all_weapons(scene, player as Node3D)


func _verify_chest_visual_seal_and_all_weapons(scene: Node3D, player: Node3D) -> void:
	print("\n--- [11/11] Kiểm tra 3 Hạng Rương (Gỗ/Bạc/Vàng), Khóa/Không Khóa, Vỡ Phong Ấn & Cả 4 Vũ Khí ---")
	# 0) Kiểm tra 5 scene tái chế đa map trong entities/objects/chests/
	var chest_prefab_specs := [
		["res://entities/objects/chests/wood_chest.tscn", "wood", false],
		["res://entities/objects/chests/silver_chest.tscn", "silver", false],
		["res://entities/objects/chests/silver_chest_locked.tscn", "silver", true],
		["res://entities/objects/chests/gold_chest.tscn", "gold", false],
		["res://entities/objects/chests/gold_chest_locked.tscn", "gold", true],
	]
	for spec_var in chest_prefab_specs:
		var spec: Array = spec_var as Array
		var p_path: String = String(spec[0])
		var exp_tier: String = String(spec[1])
		var exp_lock: bool = bool(spec[2])
		var pck := load(p_path) as PackedScene
		_assert(pck != null, "Load được scene rương tái chế: %s" % p_path)
		if pck != null:
			var inst := pck.instantiate() as StaticBody3D
			var tier_ok := String(inst.get("chest_tier")) == exp_tier
			var lock_ok := bool(inst.get("start_locked")) == exp_lock
			var has_vis := inst.get_node_or_null("Visual/ChestBase") != null and inst.get_node_or_null("Visual/LidPivot/ChestLid") != null
			var anim_p := inst.get_node_or_null("Visual/AnimationPlayer") as AnimationPlayer
			var has_anim := anim_p != null and anim_p.has_animation("open")
			var seal_n := inst.get_node_or_null("SealVisual")
			var seal_ok := (seal_n != null) if exp_lock else (seal_n == null)
			_assert(tier_ok and lock_ok and has_vis and has_anim and seal_ok,
				"Scene %s chuẩn tier=%s, locked=%s, visual+anim+seal hợp lệ" % [p_path.get_file(), exp_tier, str(exp_lock)])
			inst.free()

	# Kiểm tra phân bổ Rương Gỗ / Bạc / Vàng trên desert_region_v3 + clearance 6 rương gỗ mới
	var space_state := scene.get_world_3d().direct_space_state
	var exclude := _collect_non_barrier_rids(scene)
	var wood_paths := [
		"Gameplay/Arenas/Chest_SouthValleyPatrol",
		"Gameplay/MainPuzzles/Chest_VillageBazaar",
		"Gameplay/MainPuzzles/Chest_Crossroads",
		"Gameplay/MainPuzzles/Chest_BanditCampTent",
		"Gameplay/MainPuzzles/Chest_AvenueGuard",
		"Gameplay/MainPuzzles/Chest_TempleApproach",
	]
	for wp in wood_paths:
		var wc := scene.get_node_or_null(wp) as Node3D
		_assert(wc != null and String(wc.get("chest_tier")) == "wood" and bool(wc.get("start_locked")) == false,
			"Rương gỗ thường không khóa: %s" % wp.get_file())
		if wc != null:
			_check_chest_clearance(space_state, wc, exclude, wp.get_file(), 0.35, 1.0)

	var tier_map_checks := [
		["Gameplay/Arenas/Chest_CanyonReward", "silver", true],
		["Gameplay/SecretAreas/Secret01_HammerCliffGrotto/Chest_S01", "silver", false],
		["Gameplay/Arenas/SummitBossChest", "gold", true],
		["Gameplay/SecretAreas/NWLockedZone/Sanctuary/Chest_NWLockedZone", "gold", false],
		["Gameplay/SecretAreas/Secret04_HammerAndFanRuinsCrypt/Chest_S04", "gold", false],
	]
	for tchk_var in tier_map_checks:
		var tchk: Array = tchk_var as Array
		var ch_n := scene.get_node_or_null(String(tchk[0]))
		_assert(ch_n != null and String(ch_n.get("chest_tier")) == String(tchk[1]) and bool(ch_n.get("start_locked")) == bool(tchk[2]),
			"Map chest %s đúng tier=%s, start_locked=%s" % [String(tchk[0]).get_file(), String(tchk[1]), str(tchk[2])])

	var boss_chest := scene.get_node_or_null("Gameplay/Arenas/SummitBossChest") as Node3D
	_assert(boss_chest != null, "Có SummitBossChest để kiểm tra visual 3D")
	if boss_chest != null:
		_assert(boss_chest.get_node_or_null("Visual/ChestBase") != null, "Rương mới có Visual/ChestBase")
		_assert(boss_chest.get_node_or_null("Visual/LidPivot/ChestLid") != null, "Rương mới có Visual/LidPivot/ChestLid")
		var anim := boss_chest.get_node_or_null("Visual/AnimationPlayer") as AnimationPlayer
		_assert(anim != null and anim.has_animation("open"), "Rương mới có AnimationPlayer chứa anim 'open'")

	# Chờ dissolve tween (0.25s) của các rương đã mở khóa trước đó hoàn tất -> SealVisual phải biến mất hoàn toàn
	await create_timer(0.35).timeout
	for _f in range(3):
		await physics_frame
	var c_ar04 := scene.get_node_or_null("Gameplay/Arenas/Chest_Arena04") as Node3D
	var sv04 := c_ar04.get_node_or_null("SealVisual") if c_ar04 != null else null
	_assert(sv04 == null or not sv04.visible, "SealVisual (viền ngoài phong ấn) biến mất hoàn toàn sau khi mở khóa Chest_Arena04")
	if c_ar04 != null and c_ar04.has_method("can_highlight"):
		_assert(bool(c_ar04.call("can_highlight")) == false, "Chest_Arena04 đã mở nên can_highlight() == false")

	# Kiểm tra đủ 4 vũ khí (Kiếm, Quạt, Búa, Súng) đều mở được rương ở cự ly gần,
	# còn Súng bắn từ xa (> open_range) KHÔNG được mở rương!
	if player == null:
		return
	var chest_script := load("res://components/pickups/treasure_chest.gd")
	var bullet_script := load("res://entities/player_3d/gun_bullet.gd")
	var beam_script := load("res://entities/player_3d/gun_kameha_beam.gd")
	var test_host := Node3D.new()
	test_host.name = "ChestWeaponVerifyHost"
	scene.add_child(test_host)

	var make_test_chest := func(cname: String, pos: Vector3) -> StaticBody3D:
		var ch := chest_script.new() as StaticBody3D
		ch.name = cname
		ch.position = pos
		ch.set("amber", 15)
		if ch.has_method("_build_visuals"):
			ch.call("_build_visuals")
		test_host.add_child(ch)
		return ch

	var p_pos := player.global_position
	var fwd := Vector3.RIGHT
	if player.has_method("face_direction"):
		player.call("face_direction", fwd, true)

	# 1) Súng bắn TỪ XA (10m > open_range 3.2m): KHÔNG mở được rương & aim_at_nearest_enemy bỏ qua rương xa!
	var ch_far: StaticBody3D = make_test_chest.call("Chest_GunFarTest", p_pos + fwd * 10.0) as StaticBody3D
	for _f in range(3):
		await physics_frame
	player.call("switch_weapon", &"gun")
	var auto_far = player.call("aim_at_nearest_enemy")
	_assert(auto_far != ch_far, "Súng aim_at_nearest_enemy bỏ qua rương ngoài tầm open_range (10m > 3.2m)")
	var far_bullet: Area3D = bullet_script.new()
	far_bullet.set("caster", player)
	far_bullet.set("direction", fwd)
	far_bullet.set("speed", 45.0)
	far_bullet.set("max_distance", 20.0)
	test_host.add_child(far_bullet)
	far_bullet.global_position = p_pos + Vector3(0.0, 0.85, 0.0) + fwd * 0.6
	for _f in range(24):
		await physics_frame
		if not is_instance_valid(far_bullet):
			break
	_assert(bool(ch_far.get("is_open")) == false, "Súng bắn đạn thường từ xa (10m) KHÔNG mở được rương")

	var far_beam: Node3D = beam_script.new()
	far_beam.set("caster", player)
	far_beam.set("direction", fwd)
	far_beam.set("beam_length", 16.0)
	test_host.add_child(far_beam)
	far_beam.global_position = p_pos + Vector3(0.0, 0.85, 0.0) + fwd * 0.6
	for _f in range(5):
		await physics_frame
	_assert(bool(ch_far.get("is_open")) == false, "Súng bắn Kameha từ xa (10m) KHÔNG mở được rương")
	ch_far.queue_free()

	# 2) Cự ly GẦN (~1.9m): Kiếm, Quạt, Búa, Súng ĐỀU MỞ ĐƯỢC RƯƠNG!
	var ch_sword: StaticBody3D = make_test_chest.call("Chest_SwordClose", p_pos + fwd * 1.9) as StaticBody3D
	for _f in range(3):
		await physics_frame
	player.call("switch_weapon", &"sword")
	player.call("strike_objects")
	for _f in range(3):
		await physics_frame
	_assert(bool(ch_sword.get("is_open")) == true, "Vũ khí Kiếm (strike_objects) ở cự ly gần mở được rương")
	ch_sword.queue_free()

	var ch_fan: StaticBody3D = make_test_chest.call("Chest_FanClose", p_pos + fwd * 1.9) as StaticBody3D
	for _f in range(3):
		await physics_frame
	player.call("switch_weapon", &"fan")
	player.call("strike_objects")
	for _f in range(3):
		await physics_frame
	_assert(bool(ch_fan.get("is_open")) == true, "Vũ khí Quạt (strike_objects) ở cự ly gần mở được rương")
	ch_fan.queue_free()

	var ch_hammer: StaticBody3D = make_test_chest.call("Chest_HammerClose", p_pos + fwd * 1.9) as StaticBody3D
	for _f in range(3):
		await physics_frame
	player.call("switch_weapon", &"hammer")
	player.call("hammer_circle_strike", 0.65, 2.25, 7.5, false)
	for _f in range(3):
		await physics_frame
	_assert(bool(ch_hammer.get("is_open")) == true, "Vũ khí Búa (hammer_circle_strike) ở cự ly gần mở được rương")
	ch_hammer.queue_free()

	var ch_gun: StaticBody3D = make_test_chest.call("Chest_GunClose", p_pos + fwd * 2.1) as StaticBody3D
	for _f in range(3):
		await physics_frame
	player.call("switch_weapon", &"gun")
	var close_bullet: Area3D = bullet_script.new()
	close_bullet.set("caster", player)
	close_bullet.set("direction", fwd)
	close_bullet.set("speed", 42.0)
	close_bullet.set("max_distance", 12.0)
	test_host.add_child(close_bullet)
	close_bullet.global_position = p_pos + Vector3(0.0, 0.85, 0.0) + fwd * 0.5
	for _f in range(10):
		await physics_frame
		if not is_instance_valid(close_bullet) or bool(ch_gun.get("is_open")):
			break
	_assert(bool(ch_gun.get("is_open")) == true, "Vũ khí Súng (GunBullet) ở cự ly gần (2.1m <= open_range) mở được rương")

	player.call("switch_weapon", &"sword")
	test_host.queue_free()

	# Kiểm tra cầu thang DesertStair (@tool tái chế, chỉnh chiều cao/số bậc/độ dài/bề rộng/thành vịn)
	var layout_cls := load("res://tools/desert_v3_layout.gd")
	var expected_stairs: int = (layout_cls.get("STAIRS") as Array).size()
	var stairs_grp := scene.get_node_or_null("Stairs")
	_assert(stairs_grp != null and stairs_grp.get_child_count() == expected_stairs,
		"Stairs chứa đủ %d cầu thang DesertStair (thực tế=%d)" % [expected_stairs, stairs_grp.get_child_count() if stairs_grp != null else -1])
	if stairs_grp != null:
		var st0 := stairs_grp.get_node_or_null("Stair_0") as Node3D
		_assert(st0 != null and st0.scene_file_path == "res://entities/objects/desert/desert_stair.tscn",
			"Stair_0 dùng scene tái chế res://entities/objects/desert/desert_stair.tscn")
		if st0 != null:
			_assert(st0.get_node_or_null("MeshRoot/Step_0") != null and st0.get_node_or_null("StairBody/RampCollision") != null,
				"DesertStair trên map dựng đủ MeshRoot và StairBody/RampCollision")
	var stair_pck := load("res://entities/objects/desert/desert_stair.tscn") as PackedScene
	_assert(stair_pck != null, "Load được scene cầu thang độc lập desert_stair.tscn")
	if stair_pck != null:
		var dyn_st := stair_pck.instantiate() as Node3D
		scene.add_child(dyn_st)
		dyn_st.set("stair_width", 8.0)
		dyn_st.set("stair_length", 10.0)
		dyn_st.set("stair_height", 3.5)
		dyn_st.set("step_count", 11)
		dyn_st.set("has_rails", false)
		var mroot := dyn_st.get_node_or_null("MeshRoot")
		var has_11 := mroot != null and mroot.get_node_or_null("Step_10") != null and mroot.get_node_or_null("Step_11") == null
		var no_rails := mroot != null and mroot.get_node_or_null("RailL") == null and mroot.get_node_or_null("RailR") == null
		var ramp_cs := dyn_st.get_node_or_null("StairBody/RampCollision") as CollisionShape3D
		var ramp_ok := ramp_cs != null and ramp_cs.shape is BoxShape3D and absf((ramp_cs.shape as BoxShape3D).size.x - 8.4) < 0.05
		_assert(has_11 and no_rails and ramp_ok,
			"DesertStair cập nhật động đúng 11 bậc, ẩn Rail khi has_rails=false và khớp collider chiều rộng 8m")
		dyn_st.queue_free()

	# Kiểm tra Cổng Đá Làng (phóng to >= 1.4x, kẹp giữa vách đồi 2 bên, không chặn trụ hồi sinh hay ngã rẽ đường đất)
	var gate_tower := scene.get_node_or_null("Buildings/desert_gate_tower") as Node3D
	_assert(gate_tower != null and gate_tower.scale.x >= 1.4,
		"Buildings/desert_gate_tower đã phóng to (scale=%.2f >= 1.4)" % (gate_tower.scale.x if gate_tower != null else 0.0))
	if gate_tower != null:
		var terrain_n := scene.get_node_or_null("Terrain")
		var gate_tdata: Resource = terrain_n.get("data") as Resource if terrain_n != null else null
		if gate_tdata != null and gate_tdata.has_method("height_at"):
			var north_wing_y: float = float(gate_tdata.call("height_at", -63.5, 24.0))
			var south_wing_y: float = float(gate_tdata.call("height_at", -63.5, 45.0))
			var portal_y: float = float(gate_tdata.call("height_at", -63.5, 36.0))
			var east_flat_y: float = float(gate_tdata.call("height_at", -55.0, 36.0))
			_assert(north_wing_y >= 10.0 and south_wing_y >= 8.0 and absf(portal_y - 3.0) < 0.2 and absf(east_flat_y - 3.0) < 0.2,
				"Cổng Làng có vách đồi chặn 2 bên (N=%.2fm, S=%.2fm), lòng cổng & đường thẳng phía Đông phẳng %.2fm/%.2fm" % [north_wing_y, south_wing_y, portal_y, east_flat_y])
	var cp_gate := scene.get_node_or_null("Gameplay/Checkpoints/Checkpoint_VillageGate") as Node3D
	_assert(cp_gate != null and gate_tower != null and cp_gate.global_position.distance_to(gate_tower.global_position) >= 5.0,
		"Checkpoint_VillageGate nằm thoáng ngoài phạm vi trụ cổng đá (>= 5m)")
	if cp_gate != null:
		var cp_exclude: Array[RID] = exclude.duplicate()
		var st_cp: Array[Node] = [cp_gate]
		while not st_cp.is_empty():
			var n_cp: Node = st_cp.pop_back()
			if n_cp is CollisionObject3D:
				cp_exclude.append((n_cp as CollisionObject3D).get_rid())
			for c in n_cp.get_children():
				st_cp.append(c)
		_check_chest_clearance(space_state, cp_gate, cp_exclude, "Checkpoint_VillageGate", 1.2, 1.5)


func _verify_secret02_arena_puzzle(scene: Node3D) -> void:
	print("\n--- [12/12] Kiểm tra Secret02 Đấu Trường Tường Cong, Cổng Nam, Rương Ngoài & Bắn Qua Lỗ Vỡ SE ---")
	var s02 := scene.get_node_or_null("Gameplay/SecretAreas/Secret02_FanBuriedOasisVault") as Node3D
	_assert(s02 != null, "Tồn tại Secret02_FanBuriedOasisVault")
	if s02 == null:
		return

	var gate := s02.get_node_or_null("Gate_S02") as Node3D
	var target := s02.get_node_or_null("GunTarget_S02") as StaticBody3D
	var chest_s02 := s02.get_node_or_null("Chest_S02") as Node3D
	var chest_cross := scene.get_node_or_null("Gameplay/MainPuzzles/Chest_Crossroads") as Node3D
	var hint_oasis := scene.get_node_or_null("Gameplay/HintStones/Hint_AoLangOasis") as Node3D
	var player := scene.get_node_or_null("Player") as CharacterBody3D

	_assert(gate != null and gate.global_position.z > 33.5 and absf(gate.global_position.x + 5.75) < 0.25 and gate.get("is_open") == false,
		"Gate_S02 đặt tại hướng Nam đấu trường mở rộng và đang đóng ban đầu (z=%.2f)" % (gate.global_position.z if gate != null else -1.0))
	_assert(target != null and target.global_position.x < -8.0 and target.global_position.z < 24.5 and target.get("is_on") == false,
		"GunTarget_S02 đặt ở Tây Bắc bên trong đấu trường (%s)" % (str(target.global_position) if target != null else "null"))
	_assert(chest_s02 != null and chest_s02.global_position.z < 23.0 and absf(chest_s02.global_position.x + 5.75) < 0.25,
		"Chest_S02 đặt tại phía Bắc bên trong đấu trường (%s)" % (str(chest_s02.global_position) if chest_s02 != null else "null"))
	_assert(chest_cross != null and chest_cross.global_position.x < -9.5 and chest_cross.global_position.z > 33.0 and absf(chest_cross.global_position.x + 5.75) > 2.8,
		"Chest_Crossroads dời ra ngoài, bên trái cổng Nam sát tường ngoài (%s)" % (str(chest_cross.global_position) if chest_cross != null else "null"))
	_assert(hint_oasis != null and gate != null and hint_oasis.global_position.distance_to(gate.global_position) >= 3.5,
		"Hint_AoLangOasis né khỏi lối đi cổng Nam")
	var cp_cross := scene.get_node_or_null("Gameplay/Checkpoints/Checkpoint_Crossroads") as Node3D
	var hint_cross := scene.get_node_or_null("Gameplay/HintStones/Hint_Crossroads") as Node3D
	_assert(cp_cross != null and cp_cross.global_position.x < -25.5 and absf(cp_cross.global_position.y - 5.0) < 0.25,
		"Checkpoint_Crossroads dời sang bên trái cầu thang trên thềm 5.0m")
	_assert(hint_cross != null and hint_cross.global_position.x < -25.5 and absf(hint_cross.global_position.y - 5.0) < 0.25,
		"Hint_Crossroads dời sang bên trái cầu thang trên thềm 5.0m")

	# Foxy3D capsule (r=0.45, h=1.90) bị chặn tại lỗ vỡ tường Đông Nam (không chui lọt)
	var space_state := scene.get_world_3d().direct_space_state
	var breach_pos := Vector3(-4.5 + 6.30 * sin(PI * 0.25), 3.0, 28.0 + 6.30 * cos(PI * 0.25))
	for foxy_y in [0.95, 1.55]:
		var fq := PhysicsShapeQueryParameters3D.new()
		var cap := CapsuleShape3D.new()
		cap.radius = 0.45
		cap.height = 1.90
		fq.shape = cap
		fq.transform = Transform3D(Basis.IDENTITY, breach_pos + Vector3(0.0, foxy_y, 0.0))
		fq.collision_mask = 1
		var hits := space_state.intersect_shape(fq, 8)
		_assert(not hits.is_empty(), "Foxy3D capsule (1.90m) bị chặn tại lỗ vỡ SE ở y=%.2fm" % foxy_y)

	# Đứng ngoài góc Đông Nam: có line-of-sight và bắn đạn xuyên lỗ vỡ kích hoạt GunTarget_S02 -> mở Gate_S02
	_assert(player != null, "Tồn tại Player để kiểm thử bắn xuyên lỗ vỡ SE")
	if player != null and target != null and gate != null:
		var saved_p_pos := player.global_position
		var shoot_stand := Vector3(1.2, 3.0, 33.7)
		player.global_position = shoot_stand
		for _f in range(3):
			await physics_frame
		var has_los := bool(player.call("_has_gun_line_of_sight", target))
		_assert(has_los, "Foxy3D từ góc ngoài Đông Nam (1.2, 3.0, 33.7) có _has_gun_line_of_sight tới GunTarget_S02")

		player.call("switch_weapon", &"gun")
		var aimed := player.call("aim_at_nearest_enemy") as Node3D
		_assert(aimed == target,
			"Foxy3D aim_at_nearest_enemy() từ lỗ vỡ SE khóa đúng GunTarget_S02 (không bị OasisSunMoonTotem cướp ngắm; got=%s)" % (aimed.name if aimed != null else "null"))

		var bullet := player.call("spawn_gun_bullet") as Node3D
		_assert(bullet != null, "Foxy3D spawn_gun_bullet() bắn được viên đạn thật")
		for _f in range(35):
			await physics_frame
			if gate.get("is_open") == true and target.get("is_on") == true:
				break
		_assert(target.get("is_on") == true and gate.get("is_open") == true,
			"Đạn súng của Foxy3D bắn xuyên qua lỗ vỡ Đông Nam trúng GunTarget_S02 và mở Gate_S02")
		if bullet != null and is_instance_valid(bullet):
			bullet.queue_free()
		player.call("switch_weapon", &"sword")
		player.global_position = saved_p_pos

	# Kiểm tra mọi quái ForestEnemy trong scene chỉ có đúng 1 nhánh Visual/Model (không bị dính 2 mô hình chồng lên nhau)
	var dup_enemy_visuals := 0
	var checked_enemies := 0
	for n in scene.find_children("*", "CharacterBody3D", true, false):
		if not (n is ForestEnemy):
			continue
		checked_enemies += 1
		var model_roots := 0
		for c in n.get_children():
			if c.name == &"Visual" or c.get_node_or_null("Armature") != null or c.get_node_or_null("Body/Model") != null or not c.find_children("Armature", "", true, false).is_empty():
				model_roots += 1
		if model_roots != 1:
			dup_enemy_visuals += 1
	_assert(checked_enemies >= 100 and dup_enemy_visuals == 0,
		"Mọi quái ForestEnemy (%d con) chỉ có đúng 1 mô hình hiển thị (không trùng Visual/Model; lỗi=%d)" % [checked_enemies, dup_enemy_visuals])
