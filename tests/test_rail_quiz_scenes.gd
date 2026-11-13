extends SceneTree

# ==============================================================================
# Kiểm thử toàn diện Scenes Rail Puzzle (quiz_1.tscn & quiz_2.tscn)
# TDD Step 1: Kiểm chứng cấu trúc scene, pad models .glb, ball radius 0.55m,
# spam protection khi rolling, collider height <= 0.16m, loại bỏ KEY_E/KEY_R,
# và chế độ kép embedded_mode (standalone vs embedded).
# ==============================================================================

const QUIZ_1_PATH := "res://levels/desert/rail_puzzle/quiz_1.tscn"
const QUIZ_2_PATH := "res://levels/desert/rail_puzzle/quiz_2.tscn"
const BALL_SCRIPT := preload("res://levels/desert/rail_puzzle/puzzle_ball.gd")
const DEMO_SCRIPT := preload("res://levels/desert/rail_puzzle/rail_puzzle_demo.gd")
const RAIL_MGR_SCRIPT := preload("res://levels/desert/rail_puzzle/puzzle_rail_manager.gd")

var _tests_passed: int = 0
var _tests_failed: int = 0


func _init() -> void:
	call_deferred("_run_all_tests")


func _assert_true(condition: bool, message: String) -> void:
	if condition:
		_tests_passed += 1
	else:
		_tests_failed += 1
		push_error("THẤT BẠI: %s" % message)
		print("  [FAIL] %s" % message)


func _run_all_tests() -> void:
	print("==================================================================")
	print("  BẮT ĐẦU KIỂM THỬ: SCENES RAIL QUIZ 1 & QUIZ 2 (TDD)")
	print("==================================================================")

	_test_quiz_1_scene_structure()
	_test_quiz_2_scene_structure()
	_test_puzzle_ball_properties_and_spam()
	_test_collider_heights_and_input_keys()
	_test_embedded_mode()

	print("==================================================================")
	print("  KẾT QUẢ KIỂM THỬ: %d Passed, %d Failed" % [_tests_passed, _tests_failed])
	print("==================================================================")

	for _i in range(5):
		await process_frame

	if _tests_failed > 0:
		print(">>> CÓ TEST THẤT BẠI (ĐÚNG KỲ VỌNG TDD BƯỚC ĐỎ) <<<")
		quit(1)
	else:
		print(">>> TẤT CẢ TEST SCENE RAIL QUIZ ĐỀU ĐẠT CHUẨN XANH! <<<")
		quit(0)


# ------------------------------------------------------------------------------
# 1. QUIZ 1 SCENE: Cấu trúc, pad .glb, Trụ giữa (4,4), không đè Goal
# ------------------------------------------------------------------------------
func _test_quiz_1_scene_structure() -> void:
	print("[Test 1] Quiz 1 Scene: Kiểm tra cấu trúc Node3D, Pads .glb, Trụ Nhật Nguyệt (4,4)...")
	var pck := load(QUIZ_1_PATH) as PackedScene
	_assert_true(pck != null, "Scene quiz_1.tscn phải tồn tại và load được")
	if pck == null:
		return

	var inst := pck.instantiate() as Node
	root.add_child(inst)

	var mgr := inst.get_node_or_null("RailManager") as PuzzleRailManager
	_assert_true(mgr != null, "quiz_1.tscn phải có node RailManager")
	if mgr != null:
		_assert_true(mgr.puzzle_level == 1 or mgr.level_index == 1, "Quiz 1 level phải là 1")
		_assert_true(is_equal_approx(mgr.get_cell_size(), 2.0), "Quiz 1 cell_size phải là 2.0")

	# Bệ Start (Xanh), Bệ Đích (Đỏ), và các trạm (Xám)
	var start_pad := inst.get_node_or_null("StartPad")
	_assert_true(start_pad != null, "quiz_1.tscn phải có StartPad (pad_start_blue)")
	if start_pad != null and mgr != null:
		var expected_start_pos := mgr.grid_to_world(mgr.get_start_cell())
		_assert_true(start_pad.position.distance_to(expected_start_pos) < 0.2,
			"StartPad phải đặt tại start_cell (8,1) -> %s, thực tế: %s" % [expected_start_pos, start_pad.position])

	var goal_pad := inst.get_node_or_null("GoalPad")
	if goal_pad == null:
		goal_pad = inst.get_node_or_null("GoalPlatform")
	_assert_true(goal_pad != null, "quiz_1.tscn phải có GoalPad (pad_goal_red)")
	if goal_pad != null and mgr != null:
		var expected_goal_pos := mgr.grid_to_world(mgr.get_goal_cell())
		_assert_true(goal_pad.position.distance_to(expected_goal_pos) < 0.2,
			"GoalPad phải đặt tại goal_cell (5,5) -> %s, thực tế: %s" % [expected_goal_pos, goal_pad.position])

	# Grey stations: đúng 4 trạm
	var stations_grp := inst.get_node_or_null("GrayStations")
	_assert_true(stations_grp != null, "quiz_1.tscn phải có group GrayStations")
	if stations_grp != null:
		_assert_true(stations_grp.get_child_count() == 4, "Quiz 1 phải có đúng 4 GrayStations, thực tế: %d" % stations_grp.get_child_count())

	# Trụ Nhật Nguyệt đặt tại totem_cell (4,4), KHÔNG nằm trên GoalPlatform
	var totem := inst.get_node_or_null("SunMoonTotem")
	if totem == null:
		totem = inst.get_node_or_null("MiniSunMoonTotem")
	_assert_true(totem != null, "quiz_1.tscn phải có SunMoonTotem")
	if totem != null and mgr != null:
		var expected_totem_pos := mgr.grid_to_world(mgr.get_totem_cell())
		_assert_true(totem.position.distance_to(expected_totem_pos) < 0.3,
			"SunMoonTotem phải đặt tại totem_cell (4,4) -> %s, thực tế: %s" % [expected_totem_pos, totem.position])
		var goal_pos := mgr.grid_to_world(mgr.get_goal_cell())
		_assert_true(totem.position.distance_to(goal_pos) > 1.5,
			"SunMoonTotem KHÔNG ĐƯỢC đặt đè lên GoalPlatform (5,5)!")

	# Bệ Reset đặt ngoài rìa bàn
	var reset_pedestal := inst.get_node_or_null("ResetPedestal")
	_assert_true(reset_pedestal != null, "quiz_1.tscn phải có ResetPedestal đặt ngoài rìa ray")

	# Standalone features
	var foxy := inst.get_node_or_null("Foxy3D")
	_assert_true(foxy != null, "quiz_1.tscn standalone phải có Foxy3D gần Start")
	var hud := inst.get_node_or_null("PuzzleHUD")
	_assert_true(hud != null, "quiz_1.tscn standalone phải có PuzzleHUD")
	var zone := inst.get_node_or_null("DayNightZone")
	_assert_true(zone != null, "quiz_1.tscn standalone phải có DayNightZone")

	root.remove_child(inst)
	inst.free()


# ------------------------------------------------------------------------------
# 2. QUIZ 2 SCENE: Cấu trúc, pad .glb, Trụ giữa (5,5), 5 Trạm xám
# ------------------------------------------------------------------------------
func _test_quiz_2_scene_structure() -> void:
	print("[Test 2] Quiz 2 Scene: Kiểm tra cấu trúc Node3D, Pads .glb, Trụ Nhật Nguyệt (5,5), 5 Trạm...")
	var pck := load(QUIZ_2_PATH) as PackedScene
	_assert_true(pck != null, "Scene quiz_2.tscn phải tồn tại và load được")
	if pck == null:
		return

	var inst := pck.instantiate() as Node
	root.add_child(inst)

	var mgr := inst.get_node_or_null("RailManager") as PuzzleRailManager
	_assert_true(mgr != null, "quiz_2.tscn phải có node RailManager")
	if mgr != null:
		_assert_true(mgr.puzzle_level == 2 or mgr.level_index == 2, "Quiz 2 level phải là 2")
		_assert_true(is_equal_approx(mgr.get_cell_size(), 2.0), "Quiz 2 cell_size phải là 2.0")

	var start_pad := inst.get_node_or_null("StartPad")
	_assert_true(start_pad != null, "quiz_2.tscn phải có StartPad (pad_start_blue)")
	if start_pad != null and mgr != null:
		var expected_start_pos := mgr.grid_to_world(mgr.get_start_cell())
		_assert_true(start_pad.position.distance_to(expected_start_pos) < 0.2,
			"StartPad phải đặt tại start_cell (9,1) -> %s, thực tế: %s" % [expected_start_pos, start_pad.position])

	var goal_pad := inst.get_node_or_null("GoalPad")
	if goal_pad == null:
		goal_pad = inst.get_node_or_null("GoalPlatform")
	_assert_true(goal_pad != null, "quiz_2.tscn phải có GoalPad (pad_goal_red)")
	if goal_pad != null and mgr != null:
		var expected_goal_pos := mgr.grid_to_world(mgr.get_goal_cell())
		_assert_true(goal_pad.position.distance_to(expected_goal_pos) < 0.2,
			"GoalPad phải đặt tại goal_cell (4,6) -> %s, thực tế: %s" % [expected_goal_pos, goal_pad.position])

	var stations_grp := inst.get_node_or_null("GrayStations")
	_assert_true(stations_grp != null, "quiz_2.tscn phải có group GrayStations")
	if stations_grp != null:
		_assert_true(stations_grp.get_child_count() == 5, "Quiz 2 phải có đúng 5 GrayStations, thực tế: %d" % stations_grp.get_child_count())

	var totem := inst.get_node_or_null("SunMoonTotem")
	if totem == null:
		totem = inst.get_node_or_null("MiniSunMoonTotem")
	_assert_true(totem != null, "quiz_2.tscn phải có SunMoonTotem")
	if totem != null and mgr != null:
		var expected_totem_pos := mgr.grid_to_world(mgr.get_totem_cell())
		_assert_true(totem.position.distance_to(expected_totem_pos) < 0.3,
			"SunMoonTotem phải đặt tại totem_cell (5,5) -> %s, thực tế: %s" % [expected_totem_pos, totem.position])
		var goal_pos := mgr.grid_to_world(mgr.get_goal_cell())
		_assert_true(totem.position.distance_to(goal_pos) > 1.5,
			"SunMoonTotem KHÔNG ĐƯỢC đặt đè lên GoalPlatform (4,6)!")

	var reset_pedestal := inst.get_node_or_null("ResetPedestal")
	_assert_true(reset_pedestal != null, "quiz_2.tscn phải có ResetPedestal đặt ngoài rìa ray")

	root.remove_child(inst)
	inst.free()


# ------------------------------------------------------------------------------
# 3. PUZZLE BALL: ball_radius 0.55m, puzzle_ball_orb.glb, spam protection
# ------------------------------------------------------------------------------
func _test_puzzle_ball_properties_and_spam() -> void:
	print("[Test 3] PuzzleBall: radius <= 0.6 (0.55m), on_tail_hit, spam protection khi rolling...")
	var ball := BALL_SCRIPT.new()
	root.add_child(ball)

	_assert_true(ball.ball_radius <= 0.6, "ball_radius phải <= 0.6 (chuẩn 0.55m), thực tế: %f" % ball.ball_radius)
	_assert_true(is_equal_approx(ball.ball_radius, 0.55), "ball_radius phải là 0.55m")
	_assert_true(ball.has_method("on_tail_hit"), "PuzzleBall phải có phương thức on_tail_hit")
	_assert_true(ball.is_in_group("tail_hittable"), "PuzzleBall phải nằm trong group tail_hittable")

	# Tạo rail manager để test đẩy và spam
	var mgr := RAIL_MGR_SCRIPT.new()
	mgr.puzzle_level = 1
	root.add_child(mgr)
	ball.set_rail_manager(mgr)
	ball.global_position = mgr.grid_to_world(Vector2i(8, 1))

	# Review Focus #1: Không nhận lệnh đẩy thứ hai khi đang _rolling == true
	ball.is_rolling = true
	var push_success := ball.try_push_from_player(ball.global_position + Vector3(0, 0, 1.0))
	_assert_true(not push_success, "PuzzleBall phải từ chối try_push_from_player khi đang is_rolling == true")

	# on_tail_hit cũng phải bị bỏ qua khi is_rolling == true
	ball.on_tail_hit(ball.global_position + Vector3(0, 0, 1.0), false)
	_assert_true(ball.is_rolling == true, "on_tail_hit không được gây lỗi hoặc reset khi đang rolling")

	ball.is_rolling = false
	root.remove_child(ball)
	ball.free()
	root.remove_child(mgr)
	mgr.free()


# ------------------------------------------------------------------------------
# 4. REVIEW FOCUS #3: Low walkable collider height <= 0.16m, loại bỏ KEY_E/KEY_R
# ------------------------------------------------------------------------------
func _test_collider_heights_and_input_keys() -> void:
	print("[Test 4] Review Focus #3: Collider surface <= 0.16m tại Y=0, không dùng KEY_E và KEY_R...")

	# Kiểm tra mã nguồn puzzle_ball.gd không dùng KEY_E
	var ball_src := FileAccess.open("res://levels/desert/rail_puzzle/puzzle_ball.gd", FileAccess.READ).get_as_text()
	_assert_true(not ball_src.contains("KEY_E"), "puzzle_ball.gd KHÔNG ĐƯỢC chứa KEY_E (xung đột skill_e)")
	_assert_true(not ball_src.contains("KEY_R"), "puzzle_ball.gd KHÔNG ĐƯỢC chứa KEY_R")

	# Kiểm tra mã nguồn rail_puzzle_demo.gd không dùng KEY_E và KEY_R
	var demo_src := FileAccess.open("res://levels/desert/rail_puzzle/rail_puzzle_demo.gd", FileAccess.READ).get_as_text()
	_assert_true(not demo_src.contains("KEY_R"), "rail_puzzle_demo.gd KHÔNG ĐƯỢC chứa KEY_R (xung đột ultimate)")
	_assert_true(demo_src.contains("KEY_F"), "rail_puzzle_demo.gd phải dùng KEY_F để reset")

	# Kiểm tra độ cao collider trong quiz_1:
	var pck := load(QUIZ_1_PATH) as PackedScene
	if pck != null:
		var inst := pck.instantiate() as Node
		root.add_child(inst)
		var max_surface_y := _find_max_board_collider_top(inst)
		_assert_true(max_surface_y <= 0.165,
			"Độ cao đỉnh collider mặt bàn/ray/bệ phải <= 0.16m (thực tế: %f)" % max_surface_y)
		inst.queue_free()


func _find_max_board_collider_top(node: Node) -> float:
	var max_y := -999.0
	for ch in node.get_children():
		# Bỏ qua SunMoonTotem, Foxy, Ball, Pedestal và DayNightZone (Zone là Area3D trigger không chặn di chuyển)
		if ch.name.contains("Totem") or ch.name.contains("Foxy") or ch.name.contains("Ball") or ch.name.contains("Pedestal") or ch.name.contains("Zone"):
			continue
		if ch is CollisionShape3D:
			var cs := ch as CollisionShape3D
			var top := cs.global_position.y
			if cs.shape is BoxShape3D:
				top += (cs.shape as BoxShape3D).size.y * 0.5
			elif cs.shape is CylinderShape3D:
				top += (cs.shape as CylinderShape3D).height * 0.5
			if top > max_y:
				max_y = top
		var child_max := _find_max_board_collider_top(ch)
		if child_max > max_y:
			max_y = child_max
	return max_y


# ------------------------------------------------------------------------------
# 5. DUAL MODE: embedded_mode = true không sinh thừa Foxy, Light, Env, Floor, HUD
#    và phát puzzle_solved + is_on = true khi bóng về Đích.
# ------------------------------------------------------------------------------
func _test_embedded_mode() -> void:
	print("[Test 5] Dual Mode: embedded_mode = true không sinh thừa nodes, kích hoạt is_on và signal puzzle_solved...")

	var demo := DEMO_SCRIPT.new()
	demo.set("embedded_mode", true)
	demo.set("level_index", 1)
	root.add_child(demo)

	# Kiểm tra các node bị loại trừ trong embedded_mode
	_assert_true(demo.get_node_or_null("Foxy3D") == null, "embedded_mode = true KHÔNG ĐƯỢC sinh Foxy3D")
	_assert_true(demo.get_node_or_null("SunLight") == null, "embedded_mode = true KHÔNG ĐƯỢC sinh SunLight")
	_assert_true(demo.get_node_or_null("WorldEnvironment") == null, "embedded_mode = true KHÔNG ĐƯỢC sinh WorldEnvironment")
	_assert_true(demo.get_node_or_null("SandFloor") == null, "embedded_mode = true KHÔNG ĐƯỢC sinh SandFloor")
	_assert_true(demo.get_node_or_null("PuzzleHUD") == null, "embedded_mode = true KHÔNG ĐƯỢC sinh PuzzleHUD")

	# Nhưng phải có các node cốt lõi
	_assert_true(demo.get_node_or_null("RailManager") != null, "embedded_mode = true phải giữ RailManager")
	_assert_true(demo.get_node_or_null("PuzzleBall") != null, "embedded_mode = true phải giữ PuzzleBall")
	_assert_true(demo.has_signal("puzzle_solved"), "rail_puzzle_demo phải có signal puzzle_solved")
	_assert_true("is_on" in demo, "rail_puzzle_demo phải có biến is_on (tương thích RootGate)")
	_assert_true(demo.is_on == false, "is_on ban đầu phải là false")

	# Kiểm tra khi giải xong câu đố
	var solved_box := [false]
	demo.puzzle_solved.connect(func(): solved_box[0] = true)
	demo._on_puzzle_solved()

	_assert_true(demo.is_on == true, "Khi giải xong, is_on phải thành true")
	_assert_true(solved_box[0] == true, "Khi giải xong, signal puzzle_solved phải được phát ra")

	root.remove_child(demo)
	demo.free()
