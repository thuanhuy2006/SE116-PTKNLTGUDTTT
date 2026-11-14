extends SceneTree

## Automated Verification Test cho Desert Region V3 (Task 5)
## Kiểm tra toàn diện địa hình, bố cục, 2 hố quiz ray, Đại Cổng Kim Tự Tháp,
## 6 đấu trường, 3 câu đố chính, 4 khu ẩn vũ khí, hệ thống ngày đêm, checkpoint và đích đến.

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


func _run_tests() -> void:
	print("==================================================================")
	print("  BẮT ĐẦU KIỂM THỬ TOÀN DIỆN DESERT REGION V3 GAMEPLAY (TASK 5)")
	print("==================================================================")

	var pck := load(SCENE_PATH) as PackedScene
	_assert(pck != null, "Load được file scene %s" % SCENE_PATH)
	if pck == null:
		quit(1)
		return

	var scene := pck.instantiate() as Node3D
	_assert(scene != null, "Instantiate thành công scene DesertRegionV3")
	root.add_child(scene)
	for _i in range(3):
		await process_frame

	# 1. Zero GridMap descendants
	print("\n--- [1/6] Kiểm tra kiến trúc không GridMap ---")
	var gridmaps := scene.find_children("*", "GridMap", true, false)
	_assert(gridmaps.is_empty(), "Scene hoàn toàn không chứa bất kỳ GridMap nào (size = %d)" % gridmaps.size())

	# 2. ForestTerrain & Materials
	print("\n--- [2/6] Kiểm tra ForestTerrain, Chunks & Shaders ---")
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
	print("\n--- [3/6] Kiểm tra cao độ địa hình & đỉnh Kim Tự Tháp ---")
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
	print("\n--- [4/6] Kiểm tra Quiz 1, Quiz 2 & Đại Cổng khởi đầu khóa ---")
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
	_assert(barrier != null, "Có PyramidApproachBarrier (RootGate)")
	_assert(barrier != null and bool(barrier.get("is_open")) == false, "PyramidApproachBarrier ban đầu ở trạng thái KHÓA")

	# 5. Runtime Behavioral Test: Giải Quiz 1 -> Đuốc 1 cháy; Giải Quiz 2 -> Mở cổng!
	print("\n--- [5/6] Runtime Test: Kích hoạt Quiz 1 & Quiz 2 -> Đuốc cháy & Mở cổng ---")
	var ctrl: Node3D = scene.get_node_or_null("Gameplay/Quizzes/PyramidGateController")
	_assert(ctrl != null, "Có DesertV3PyramidGateController")
	var brazier1: Node = scene.get_node_or_null("Gameplay/Quizzes/Quiz1SolvedBrazier")
	var brazier2: Node = scene.get_node_or_null("Gameplay/Quizzes/Quiz2SolvedBrazier")
	_assert(brazier1 != null and brazier2 != null, "Có Quiz1SolvedBrazier và Quiz2SolvedBrazier")

	if ctrl != null and quiz1 != null and quiz2 != null and barrier != null and brazier1 != null and brazier2 != null:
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

	# 6. Arenas, Puzzles, Secret Areas, Player & HUD
	print("\n--- [6/6] Kiểm tra 6 Đấu trường, 3 Puzzles, 4 Secret Areas, Player & HUD ---")
	var arenas_root := scene.get_node_or_null("Gameplay/Arenas")
	_assert(arenas_root != null, "Có Gameplay/Arenas")
	if arenas_root != null:
		var expected_arenas := [
			"Arena01_SouthValleyPatrol",
			"Arena02_DunesCanyonAmbush",
			"Arena03_OasisBanditCamp",
			"Arena04_TempleCourtyard",
			"Arena05_RuinsPlateau",
			"Arena06_PyramidSummitBoss",
		]
		for a_name in expected_arenas:
			var ar := arenas_root.get_node_or_null(a_name)
			_assert(ar != null, "Đấu trường %s tồn tại" % a_name)

	var a06 := arenas_root.get_node_or_null("Arena06_PyramidSummitBoss") as Area3D
	var goal := arenas_root.get_node_or_null("NextMapPortalGoal") as Area3D
	_assert(a06 != null, "Arena06_PyramidSummitBoss tồn tại")
	_assert(goal != null, "NextMapPortalGoal tồn tại")
	if goal != null:
		_assert(bool(goal.get("start_active")) == false, "NextMapPortalGoal khởi đầu start_active = false")
		_assert(goal.global_position.x >= 109.0 and goal.global_position.x <= 119.0, "Goal x nằm trong [109..119]")
		_assert(goal.global_position.z >= -9.0 and goal.global_position.z <= 1.0, "Goal z nằm trong [-9..+1]")
		_assert(absf(goal.global_position.y - 15.05) < 0.4, "Goal y nằm trên đỉnh tháp (~15.05m)")

	if a06 != null:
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

	# Puzzles
	_assert(scene.get_node_or_null("Gameplay/MainPuzzles/Puzzle01_VillageWellSwitch") != null, "Có Puzzle01_VillageWellSwitch")
	_assert(scene.get_node_or_null("Gameplay/MainPuzzles/Puzzle02_WatchtowerLightBeam") != null, "Có Puzzle02_WatchtowerLightBeam")
	_assert(scene.get_node_or_null("Gameplay/MainPuzzles/Puzzle03_TempleTorchHieroglyph") != null, "Có Puzzle03_TempleTorchHieroglyph")

	# Secret Areas
	_assert(scene.get_node_or_null("Gameplay/SecretAreas/NWLockedZone") != null, "Có NWLockedZone")
	_assert(scene.get_node_or_null("Gameplay/SecretAreas/Secret01_HammerCliffGrotto") != null, "Có Secret01_HammerCliffGrotto")
	_assert(scene.get_node_or_null("Gameplay/SecretAreas/Secret02_FanBuriedOasisVault") != null, "Có Secret02_FanBuriedOasisVault")
	_assert(scene.get_node_or_null("Gameplay/SecretAreas/Secret03_GunLakeTargetIsland") != null, "Có Secret03_GunLakeTargetIsland")
	_assert(scene.get_node_or_null("Gameplay/SecretAreas/Secret04_HammerAndFanRuinsCrypt") != null, "Có Secret04_HammerAndFanRuinsCrypt")

	# Player, HUD, Sun, Checkpoints, KillZone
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
	var kill_zone := scene.get_node_or_null("Gameplay/KillZone")
	_assert(kill_zone != null, "Có Gameplay/KillZone tại y = -6m")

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
