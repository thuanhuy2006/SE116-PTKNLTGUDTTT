extends SceneTree

# ==============================================================================
# Kiểm thử toàn diện Scenes Rail Puzzle (quiz_1.tscn & quiz_2.tscn)
# TDD Step 1: Kiểm chứng cấu trúc scene, pad models .glb, ball radius 0.55m,
# spam protection khi rolling, collider height <= 0.16m, loại bỏ KEY_E/KEY_R,
# chế độ kép embedded_mode (standalone vs embedded trên cả file .tscn thực tế),
# chuyển động bóng lăn thật đến đích kích hoạt puzzle_solved & is_on,
# và tính năng đặt lại bóng thực tế của ResetPedestal.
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
	await _test_embedded_mode()
	await _test_real_ball_roll_to_goal()
	await _test_functional_reset_pedestal()
	await _test_embedded_offset_ball_roll_reset_and_switch()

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

	# Công tắc xoay đường ray đặt tại totem_cell (4,4), KHÔNG nằm trên GoalPlatform và không còn SunMoonTotem
	var totem := inst.get_node_or_null("RailSwitch")
	_assert_true(totem != null, "quiz_1.tscn phải có RailSwitch")
	_assert_true(inst.get_node_or_null("SunMoonTotem") == null, "quiz_1.tscn không còn SunMoonTotem")
	if totem != null and mgr != null:
		var expected_totem_pos := mgr.grid_to_world(mgr.get_totem_cell())
		_assert_true(totem.position.distance_to(expected_totem_pos) < 0.3,
			"RailSwitch phải đặt tại totem_cell (4,4) -> %s, thực tế: %s" % [expected_totem_pos, totem.position])
		var goal_pos := mgr.grid_to_world(mgr.get_goal_cell())
		_assert_true(totem.position.distance_to(goal_pos) > 1.5,
			"RailSwitch KHÔNG ĐƯỢC đặt đè lên GoalPlatform (5,5)!")

	# Bệ Reset đặt ngoài rìa bàn
	var reset_pedestal := inst.get_node_or_null("ResetPedestal")
	_assert_true(reset_pedestal != null, "quiz_1.tscn phải có ResetPedestal đặt ngoài rìa ray")

	# Standalone features (không còn DayNightZone)
	var foxy := inst.get_node_or_null("Foxy3D")
	_assert_true(foxy != null, "quiz_1.tscn standalone phải có Foxy3D gần Start")
	var hud := inst.get_node_or_null("PuzzleHUD")
	_assert_true(hud != null, "quiz_1.tscn standalone phải có PuzzleHUD")
	var zone := inst.get_node_or_null("DayNightZone")
	_assert_true(zone == null, "quiz_1.tscn standalone đã gỡ bỏ DayNightZone")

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

	var totem := inst.get_node_or_null("RailSwitch")
	_assert_true(totem != null, "quiz_2.tscn phải có RailSwitch")
	_assert_true(inst.get_node_or_null("SunMoonTotem") == null, "quiz_2.tscn không còn SunMoonTotem")
	_assert_true(inst.get_node_or_null("DayNightZone") == null, "quiz_2.tscn đã gỡ bỏ DayNightZone")
	if totem != null and mgr != null:
		var expected_totem_pos := mgr.grid_to_world(mgr.get_totem_cell())
		_assert_true(totem.position.distance_to(expected_totem_pos) < 0.3,
			"RailSwitch phải đặt tại totem_cell (5,5) -> %s, thực tế: %s" % [expected_totem_pos, totem.position])
		var goal_pos := mgr.grid_to_world(mgr.get_goal_cell())
		_assert_true(totem.position.distance_to(goal_pos) > 1.5,
			"RailSwitch KHÔNG ĐƯỢC đặt đè lên GoalPlatform (4,6)!")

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
# 4. REVIEW FOCUS #3: Low walkable collider height <= 0.16m, loại bỏ KEY_E và KEY_R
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
		root.remove_child(inst)
		inst.free()


func _find_max_board_collider_top(node: Node) -> float:
	var max_y := -999.0
	for ch in node.get_children():
		# Bỏ qua RailSwitch/Totem, Foxy, Ball, Pedestal và DayNightZone (chỉ đo mặt bàn & bệ ray)
		if ch.name.contains("Totem") or ch.name.contains("Switch") or ch.name.contains("Foxy") or ch.name.contains("Ball") or ch.name.contains("Pedestal") or ch.name.contains("Zone"):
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
# 5. DUAL MODE & SCENE INSTANCING CHECK (Important #1):
#    embedded_mode = true trên file .tscn thực tế loại bỏ triệt để nodes thừa,
#    file .tscn gọn gàng không chứa ArrayMesh hay Foxy3D internal nodes inlined.
# ------------------------------------------------------------------------------
func _test_embedded_mode() -> void:
	print("[Test 5] Dual Mode (Important #1): embedded_mode = true trên .tscn thực tế & kích thước file gọn...")

	# 1. Kiểm tra kích thước file và kiểm tra không có bloat ArrayMesh / Foxy_Head / node standalone chồng sáng trong .tscn
	var txt1 := FileAccess.get_file_as_string(QUIZ_1_PATH)
	_assert_true(not txt1.contains("ArrayMesh"), "quiz_1.tscn KHÔNG ĐƯỢC chứa ArrayMesh buffers inlined")
	_assert_true(not txt1.contains("Foxy_Head"), "quiz_1.tscn KHÔNG ĐƯỢC chứa Foxy3D internal sub-nodes")
	_assert_true(txt1.length() < 100000, "quiz_1.tscn phải gọn nhẹ < 100 KB (thực tế: %d bytes)" % txt1.length())
	for baked_forbidden in ["DirectionalLight3D", "WorldEnvironment", "SandFloor", "PuzzleHUD", "name=\"Foxy3D\""]:
		_assert_true(not txt1.contains(baked_forbidden), "quiz_1.tscn KHÔNG ĐƯỢC bake sẵn node standalone %s vào .tscn" % baked_forbidden)

	var txt2 := FileAccess.get_file_as_string(QUIZ_2_PATH)
	_assert_true(not txt2.contains("ArrayMesh"), "quiz_2.tscn KHÔNG ĐƯỢC chứa ArrayMesh buffers inlined")
	_assert_true(not txt2.contains("Foxy_Head"), "quiz_2.tscn KHÔNG ĐƯỢC chứa Foxy3D internal sub-nodes")
	_assert_true(txt2.length() < 100000, "quiz_2.tscn phải gọn nhẹ < 100 KB (thực tế: %d bytes)" % txt2.length())
	for baked_forbidden in ["DirectionalLight3D", "WorldEnvironment", "SandFloor", "PuzzleHUD", "name=\"Foxy3D\""]:
		_assert_true(not txt2.contains(baked_forbidden), "quiz_2.tscn KHÔNG ĐƯỢC bake sẵn node standalone %s vào .tscn" % baked_forbidden)

	# 2. Kiểm tra nạp file thực tế quiz_1.tscn với embedded_mode = true
	var pck1 := load(QUIZ_1_PATH) as PackedScene
	var inst1 := pck1.instantiate() as RailPuzzleController
	inst1.embedded_mode = true
	root.add_child(inst1)
	await process_frame

	for forbidden in ["SunLight", "WorldEnvironment", "SandFloor", "GridLines", "DayNightZone", "SunMoonTotem", "Foxy3D", "PuzzleHUD"]:
		_assert_true(inst1.get_node_or_null(forbidden) == null, "quiz_1.tscn embedded_mode = true KHÔNG ĐƯỢC có %s" % forbidden)
	_assert_true(inst1.get_node_or_null("RailManager") != null, "quiz_1.tscn embedded_mode = true phải giữ RailManager")
	_assert_true(inst1.get_node_or_null("PuzzleBall") != null, "quiz_1.tscn embedded_mode = true phải giữ PuzzleBall")
	_assert_true(inst1.get_node_or_null("StartPad") != null, "quiz_1.tscn embedded_mode = true phải giữ StartPad")
	_assert_true(inst1.get_node_or_null("GoalPad") != null, "quiz_1.tscn embedded_mode = true phải giữ GoalPad")
	_assert_true(inst1.get_node_or_null("GrayStations") != null, "quiz_1.tscn embedded_mode = true phải giữ GrayStations")
	_assert_true(inst1.get_node_or_null("RailSwitch") != null, "quiz_1.tscn embedded_mode = true phải giữ RailSwitch")
	_assert_true(inst1.get_node_or_null("ResetPedestal") != null, "quiz_1.tscn embedded_mode = true phải giữ ResetPedestal")
	_assert_true(inst1.is_on == false, "quiz_1.tscn is_on ban đầu phải là false")

	root.remove_child(inst1)
	inst1.free()

	# 3. Kiểm tra nạp file thực tế quiz_2.tscn với embedded_mode = true
	var pck2 := load(QUIZ_2_PATH) as PackedScene
	var inst2 := pck2.instantiate() as RailPuzzleController
	inst2.embedded_mode = true
	root.add_child(inst2)
	await process_frame

	for forbidden in ["SunLight", "WorldEnvironment", "SandFloor", "GridLines", "DayNightZone", "SunMoonTotem", "Foxy3D", "PuzzleHUD"]:
		_assert_true(inst2.get_node_or_null(forbidden) == null, "quiz_2.tscn embedded_mode = true KHÔNG ĐƯỢC có %s" % forbidden)
	_assert_true(inst2.get_node_or_null("RailManager") != null, "quiz_2.tscn embedded_mode = true phải giữ RailManager")
	_assert_true(inst2.get_node_or_null("PuzzleBall") != null, "quiz_2.tscn embedded_mode = true phải giữ PuzzleBall")
	_assert_true(inst2.get_node_or_null("RailSwitch") != null, "quiz_2.tscn embedded_mode = true phải giữ RailSwitch")

	root.remove_child(inst2)
	inst2.free()


# ------------------------------------------------------------------------------
# 6. REAL BALL ROLLING TO GOAL (Important #2):
#    Lăn bóng thật qua tween -> reached_goal -> puzzle_solved + is_on = true
# ------------------------------------------------------------------------------
func _test_real_ball_roll_to_goal() -> void:
	print("[Test 6] Real Ball Rolling (Important #2): Lăn bóng thật về đích kích hoạt puzzle_solved...")

	var pck := load(QUIZ_1_PATH) as PackedScene
	var inst := pck.instantiate() as RailPuzzleController
	inst.embedded_mode = true
	root.add_child(inst)
	await process_frame

	var mgr := inst.rail_manager
	var ball := inst.ball
	_assert_true(mgr != null and ball != null, "Controller phải có rail_manager và ball hợp lệ")

	# Chuyển sang Ban ngày (Ray Cam nối Trạm (6,9) về Đích (5,5))
	mgr.set_night_state(false, false)

	# Đặt bóng tại Trạm (6, 9)
	var st_pos := mgr.grid_to_world(Vector2i(6, 9), mgr.ball_y_offset)
	ball.global_position = st_pos
	ball._update_current_grid()
	_assert_true(ball.current_grid == Vector2i(6, 9), "Bóng phải ở ô (6, 9)")

	# Tăng tốc độ lăn để test hoàn thành nhanh gọn
	ball.roll_speed = 60.0

	var solved_box := [false]
	inst.puzzle_solved.connect(func(): solved_box[0] = true)

	# Đẩy bóng sang Trái (-1, 0) về phía Đích (5, 5) bằng cách đứng bên Phải bóng
	var player_virtual_pos := ball.global_position + Vector3(1.0, 0.0, 0.0)
	var pushed := ball.try_push_from_player(player_virtual_pos)
	_assert_true(pushed, "Lệnh đẩy bóng từ (6, 9) sang Trái (-1, 0) phải thành công")
	_assert_true(ball.is_rolling == true, "Sau khi đẩy, bóng phải ở trạng thái is_rolling == true")

	# Chờ tín hiệu reached_goal thực sự phát ra khi tween lăn kết thúc
	await ball.reached_goal
	await process_frame

	_assert_true(ball.is_rolling == false, "Sau khi tới đích, bóng phải dừng lăn")
	_assert_true(ball.current_grid == Vector2i(5, 5), "Bóng phải dừng đúng tại ô Đích (5, 5)")
	_assert_true(inst.is_on == true, "Khi bóng tới đích thật, controller.is_on phải là true")
	_assert_true(solved_box[0] == true, "Khi bóng tới đích thật, signal puzzle_solved phải được phát ra")

	root.remove_child(inst)
	inst.free()


# ------------------------------------------------------------------------------
# 7. FUNCTIONAL RESET PEDESTAL (Important #3):
#    Quất đuôi vào Bệ Reset thực tế dịch chuyển bóng về start_cell
# ------------------------------------------------------------------------------
func _test_functional_reset_pedestal() -> void:
	print("[Test 7] Functional ResetPedestal (Important #3): Quất đuôi ResetPedestal đưa bóng về start_cell...")

	var pck := load(QUIZ_1_PATH) as PackedScene
	var inst := pck.instantiate() as RailPuzzleController
	inst.embedded_mode = true
	root.add_child(inst)
	await process_frame

	var mgr := inst.rail_manager
	var ball := inst.ball
	var pedestal := inst.get_node_or_null("ResetPedestal") as StaticBody3D

	_assert_true(pedestal != null, "Phải tìm thấy node ResetPedestal")
	_assert_true(pedestal.has_method("on_tail_hit"), "ResetPedestal phải có method on_tail_hit")

	var start_pos := mgr.grid_to_world(mgr.get_start_cell(), mgr.ball_y_offset)

	# Dời bóng đi xa ra Trạm (7, 3)
	ball.global_position = mgr.grid_to_world(Vector2i(7, 3), mgr.ball_y_offset)
	ball._update_current_grid()
	_assert_true(ball.global_position.distance_to(start_pos) > 1.0, "Bóng đã được dời khỏi vạch xuất phát")

	# Kích hoạt ResetPedestal bằng cú đánh quất đuôi
	pedestal.call("on_tail_hit", pedestal.global_position + Vector3(0, 0, 1.0), false)

	# Xác nhận bóng được đưa về đúng start_cell
	_assert_true(ball.global_position.distance_to(start_pos) < 0.05,
		"Sau khi đánh ResetPedestal, bóng phải trở về start_cell (8,1) -> %s, thực tế: %s" % [start_pos, ball.global_position])
	_assert_true(ball.current_grid == mgr.get_start_cell(), "current_grid phải là start_cell (8, 1)")
	_assert_true(ball.is_rolling == false, "is_rolling phải là false")

	root.remove_child(inst)
	inst.free()


# ------------------------------------------------------------------------------
# 8. EMBEDDED OFFSET + RAIL SWITCH (không dùng Day/Night & không văng bóng khỏi hố)
# ------------------------------------------------------------------------------
func _test_embedded_offset_ball_roll_reset_and_switch() -> void:
	print("[Test 8] Embedded Offset + RailSwitch: Lăn & Reset bóng ngay trong hố (65, 5.81, -38) và xoay ray không đụng DayNight...")

	var pck := load(QUIZ_1_PATH) as PackedScene
	var inst := pck.instantiate() as RailPuzzleController
	inst.embedded_mode = true
	inst.position = Vector3(65.0, 5.81, -38.0)
	root.add_child(inst)
	await process_frame

	var mgr := inst.rail_manager
	var ball := inst.ball
	var sw := inst.get_node_or_null("RailSwitch") as StaticBody3D
	var pedestal := inst.get_node_or_null("ResetPedestal") as StaticBody3D
	_assert_true(mgr != null and ball != null and sw != null and pedestal != null,
		"Offset Quiz1 có đủ RailManager, PuzzleBall, RailSwitch và ResetPedestal")

	_assert_true(ball.current_grid == Vector2i(8, 1),
		"Khi Quiz1 đặt tại (65, 5.81, -38), PuzzleBall.current_grid phải là (8, 1), thực tế: %s" % str(ball.current_grid))
	_assert_true(ball.global_position.distance_to(Vector3(81.0, 6.46, -36.0)) < 0.05,
		"Vị trí thế giới ban đầu của bóng phải là (81.0, 6.46, -36.0), thực tế: %s" % str(ball.global_position))

	var dn := root.get_node_or_null("DayNight")
	var dn_before := bool(dn.get("is_night")) if dn != null else false
	var mode_before := mgr.is_orange_mode
	sw.call("on_tail_hit", sw.global_position + Vector3(0.0, 0.0, 1.0), false)
	_assert_true(mgr.is_orange_mode == (not mode_before),
		"Đánh RailSwitch phải đảo is_orange_mode ngay lập tức (%s -> %s)" % [str(mode_before), str(mgr.is_orange_mode)])
	if dn != null:
		_assert_true(bool(dn.get("is_night")) == dn_before,
			"Đánh RailSwitch KHÔNG ĐƯỢC thay đổi trạng thái /root/DayNight")

	if not mgr.is_orange_mode:
		sw.set("_cooldown", 0.0)
		sw.call("on_tail_hit", sw.global_position + Vector3(0.0, 0.0, 1.0), false)
	_assert_true(mgr.is_orange_mode == true, "Đang ở chế độ Ray Cam để lăn từ (8, 1) sang Trạm (7, 3)")

	ball.roll_speed = 60.0
	var pushed := ball.try_push_from_player(ball.global_position + Vector3(1.5, 0.0, 0.0))
	_assert_true(pushed, "Đẩy bóng sang Trái (-1, 0) từ (8, 1) phải thành công")
	if pushed:
		await ball.reached_station
		await process_frame

	_assert_true(ball.current_grid == Vector2i(7, 3),
		"Sau khi lăn xong bóng phải ở Trạm (7, 3), thực tế: %s" % str(ball.current_grid))
	_assert_true(ball.global_position.distance_to(Vector3(79.0, 6.46, -32.0)) < 0.1,
		"Bóng phải giữ đúng tọa độ thế giới trong hố (79.0, 6.46, -32.0), KHÔNG biến mất (thực tế: %s)" % str(ball.global_position))

	pedestal.call("on_tail_hit", pedestal.global_position + Vector3(0.0, 0.0, 1.0), false)
	_assert_true(ball.current_grid == Vector2i(8, 1),
		"Sau khi đánh ResetPedestal, current_grid phải về (8, 1), thực tế: %s" % str(ball.current_grid))
	_assert_true(ball.global_position.distance_to(Vector3(81.0, 6.46, -36.0)) < 0.05,
		"Sau khi đánh ResetPedestal, vị trí thế giới phải về (81.0, 6.46, -36.0), thực tế: %s" % str(ball.global_position))

	root.remove_child(inst)
	inst.free()
