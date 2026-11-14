extends SceneTree

# ==============================================================================
# Kiểm thử toàn diện logic và mô hình đồ thị Rail Puzzle (Quiz 1 & Quiz 2)
# Kiểm chứng quy tắc CELL_SIZE = 2.0m, giải thuật đường đi, tính 2 chiều,
# và khả năng chống spam đổi Ngày/Đêm.
# ==============================================================================

const PuzzleRailManagerScript = preload("res://levels/desert/rail_puzzle/puzzle_rail_manager.gd")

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
	print("  BẮT ĐẦU KIỂM THỬ: LOGIC RAIL PUZZLE QUIZ 1 & QUIZ 2 (CELL 2.0m)")
	print("==================================================================")

	_test_quiz_1_metadata()
	_test_quiz_1_east_route()
	_test_quiz_1_west_route()
	_test_quiz_1_day_dead_end()

	_test_quiz_2_metadata()
	_test_quiz_2_four_step_solution()
	_test_quiz_2_day_trap()

	_test_bidirectional_symmetry()
	_test_spam_day_night_state()
	_test_visual_modular_rails()
	_test_modular_piece_orientation()

	print("==================================================================")
	print("  KẾT QUẢ KIỂM THỬ: %d Passed, %d Failed" % [_tests_passed, _tests_failed])
	print("==================================================================")

	if _tests_failed > 0:
		quit(1)
	else:
		print(">>> TẤT CẢ TEST LOGIC RAIL QUIZ ĐỀU ĐẠT CHUẨN XANH! <<<")
		quit(0)


# ------------------------------------------------------------------------------
# 1. QUIZ 1: Metadata & Kích thước ô lưới
# ------------------------------------------------------------------------------
func _test_quiz_1_metadata() -> void:
	print("[Test 1] Quiz 1: Kiểm tra metadata, cell_size = 2.0m và tọa độ đặc biệt...")
	var mgr = PuzzleRailManagerScript.new()
	mgr.puzzle_level = 1
	mgr.cell_size = 2.0

	_assert_true(is_equal_approx(mgr.cell_size, 2.0), "cell_size phải là 2.0")
	_assert_true(is_equal_approx(mgr.get_cell_size(), 2.0), "get_cell_size() phải trả về 2.0")
	_assert_true(is_equal_approx(PuzzleRailManager.CELL_SIZE, 2.0), "PuzzleRailManager.CELL_SIZE phải là 2.0")

	_assert_true(mgr.get_grid_size() == Vector2i(10, 11), "Quiz 1 grid_size phải là 10x11")
	_assert_true(mgr.get_start_cell() == Vector2i(8, 1), "Quiz 1 start_cell phải là (8, 1)")
	_assert_true(mgr.get_goal_cell() == Vector2i(5, 5), "Quiz 1 goal_cell phải là (5, 5)")
	_assert_true(mgr.get_totem_cell() == Vector2i(4, 4), "Quiz 1 totem_cell phải là (4, 4)")

	var expected_stations: Array[Vector2i] = [
		Vector2i(7, 3),
		Vector2i(1, 4),
		Vector2i(3, 5),
		Vector2i(6, 9)
	]
	var actual_stations: Array[Vector2i] = mgr.get_station_cells()
	_assert_true(actual_stations.size() == expected_stations.size(), "Quiz 1 phải có đúng 4 trạm dừng")
	for st in expected_stations:
		_assert_true(st in actual_stations, "Trạm %s phải nằm trong danh sách trạm Quiz 1" % str(st))

	mgr.free()


# ------------------------------------------------------------------------------
# 2. QUIZ 1: Tuyến Đông (Start (8,1) -> (7,3) -> (6,9) -> (5,5) Đích)
# ------------------------------------------------------------------------------
func _test_quiz_1_east_route() -> void:
	print("[Test 2] Quiz 1: Kiểm chứng Tuyến Đông...")
	var mgr = PuzzleRailManagerScript.new()
	mgr.puzzle_level = 1
	mgr.cell_size = 2.0

	# Nhịp 1: Ban ngày đẩy Trái (-1, 0) từ (8, 1) -> dừng tại Trạm (7, 3)
	mgr.set_night_state(false)
	var step1: Dictionary = mgr.compute_roll_path(Vector2i(8, 1), Vector2i(-1, 0))
	_assert_true(not step1.is_empty(), "Quiz 1 Tuyến Đông Bước 1 phải lăn được")
	_assert_true(step1.get("end_cell") == Vector2i(7, 3), "Bước 1 phải dừng tại Trạm (7, 3), thực tế: %s" % str(step1.get("end_cell")))
	_assert_true(step1.get("hit_station") == true, "Bước 1 phải báo hit_station == true")
	_assert_true(step1.get("hit_goal") == false, "Bước 1 chưa thể tới đích")

	# Nhịp 2: Đổi sang Ban đêm, đẩy Xuống (0, 1) từ (7, 3) -> dừng tại Trạm (6, 9)
	mgr.set_night_state(true)
	var step2: Dictionary = mgr.compute_roll_path(Vector2i(7, 3), Vector2i(0, 1))
	_assert_true(not step2.is_empty(), "Quiz 1 Tuyến Đông Bước 2 phải lăn được")
	_assert_true(step2.get("end_cell") == Vector2i(6, 9), "Bước 2 phải dừng tại Trạm (6, 9), thực tế: %s" % str(step2.get("end_cell")))
	_assert_true(step2.get("hit_station") == true, "Bước 2 phải báo hit_station == true")
	_assert_true(step2.get("hit_goal") == false, "Bước 2 chưa thể tới đích")

	# Nhịp 3: Đổi sang Ban ngày, đẩy Trái (-1, 0) từ (6, 9) -> về Đích (5, 5)
	mgr.set_night_state(false)
	var step3: Dictionary = mgr.compute_roll_path(Vector2i(6, 9), Vector2i(-1, 0))
	_assert_true(not step3.is_empty(), "Quiz 1 Tuyến Đông Bước 3 phải lăn được")
	_assert_true(step3.get("end_cell") == Vector2i(5, 5), "Bước 3 phải dừng tại Đích (5, 5), thực tế: %s" % str(step3.get("end_cell")))
	_assert_true(step3.get("hit_goal") == true, "Bước 3 phải báo hit_goal == true")

	mgr.free()


# ------------------------------------------------------------------------------
# 3. QUIZ 1: Tuyến Tây (Start (8,1) -> (1,4) -> (3,5) -> (6,9) -> (5,5) Đích)
# ------------------------------------------------------------------------------
func _test_quiz_1_west_route() -> void:
	print("[Test 3] Quiz 1: Kiểm chứng Tuyến Tây...")
	var mgr = PuzzleRailManagerScript.new()
	mgr.puzzle_level = 1
	mgr.cell_size = 2.0

	# Nhịp 1: Ban đêm đẩy Trái (-1, 0) từ (8, 1) -> dừng tại Trạm (1, 4)
	mgr.set_night_state(true)
	var step1: Dictionary = mgr.compute_roll_path(Vector2i(8, 1), Vector2i(-1, 0))
	_assert_true(not step1.is_empty(), "Quiz 1 Tuyến Tây Bước 1 phải lăn được")
	_assert_true(step1.get("end_cell") == Vector2i(1, 4), "Bước 1 phải dừng tại Trạm (1, 4), thực tế: %s" % str(step1.get("end_cell")))
	_assert_true(step1.get("hit_station") == true, "Bước 1 phải báo hit_station == true")

	# Nhịp 2: Giữ Ban đêm, đẩy Xuống (0, 1) từ (1, 4) -> dừng tại Trạm (3, 5)
	var step2: Dictionary = mgr.compute_roll_path(Vector2i(1, 4), Vector2i(0, 1))
	_assert_true(not step2.is_empty(), "Quiz 1 Tuyến Tây Bước 2 phải lăn được")
	_assert_true(step2.get("end_cell") == Vector2i(3, 5), "Bước 2 phải dừng tại Trạm (3, 5), thực tế: %s" % str(step2.get("end_cell")))
	_assert_true(step2.get("hit_station") == true, "Bước 2 phải báo hit_station == true")

	# Nhịp 3: Giữ Ban đêm, đẩy Xuống (0, 1) từ (3, 5) -> dừng tại Trạm (6, 9)
	var step3: Dictionary = mgr.compute_roll_path(Vector2i(3, 5), Vector2i(0, 1))
	_assert_true(not step3.is_empty(), "Quiz 1 Tuyến Tây Bước 3 phải lăn được")
	_assert_true(step3.get("end_cell") == Vector2i(6, 9), "Bước 3 phải dừng tại Trạm (6, 9), thực tế: %s" % str(step3.get("end_cell")))
	_assert_true(step3.get("hit_station") == true, "Bước 3 phải báo hit_station == true")

	# Nhịp 4: Đổi sang Ban ngày, đẩy Trái (-1, 0) từ (6, 9) -> về Đích (5, 5)
	mgr.set_night_state(false)
	var step4: Dictionary = mgr.compute_roll_path(Vector2i(6, 9), Vector2i(-1, 0))
	_assert_true(not step4.is_empty(), "Quiz 1 Tuyến Tây Bước 4 phải lăn được")
	_assert_true(step4.get("end_cell") == Vector2i(5, 5), "Bước 4 phải dừng tại Đích (5, 5), thực tế: %s" % str(step4.get("end_cell")))
	_assert_true(step4.get("hit_goal") == true, "Bước 4 phải báo hit_goal == true")

	mgr.free()


# ------------------------------------------------------------------------------
# 4. QUIZ 1: Ngõ cụt Ban ngày ((8,1) đẩy Xuống khi Ngày -> cụt tại (7,8))
# ------------------------------------------------------------------------------
func _test_quiz_1_day_dead_end() -> void:
	print("[Test 4] Quiz 1: Kiểm chứng ngõ cụt Ban ngày tại (7,8)...")
	var mgr = PuzzleRailManagerScript.new()
	mgr.puzzle_level = 1
	mgr.cell_size = 2.0

	mgr.set_night_state(false)
	var res: Dictionary = mgr.compute_roll_path(Vector2i(8, 1), Vector2i(0, 1))
	_assert_true(not res.is_empty(), "Quiz 1 đẩy xuống từ Start khi Ngày phải lăn được")
	_assert_true(res.get("end_cell") == Vector2i(7, 8), "Phải dừng ở ngõ cụt (7, 8), thực tế: %s" % str(res.get("end_cell")))
	_assert_true(res.get("hit_goal") == false, "Ngõ cụt không được tính là về đích")

	mgr.free()


# ------------------------------------------------------------------------------
# 5. QUIZ 2: Metadata & Kích thước ô lưới
# ------------------------------------------------------------------------------
func _test_quiz_2_metadata() -> void:
	print("[Test 5] Quiz 2: Kiểm tra metadata, cell_size = 2.0m và tọa độ đặc biệt...")
	var mgr = PuzzleRailManagerScript.new()
	mgr.puzzle_level = 2
	mgr.cell_size = 2.0

	_assert_true(mgr.get_grid_size() == Vector2i(11, 12), "Quiz 2 grid_size phải là 11x12")
	_assert_true(mgr.get_start_cell() == Vector2i(9, 1), "Quiz 2 start_cell phải là (9, 1)")
	_assert_true(mgr.get_goal_cell() == Vector2i(4, 6), "Quiz 2 goal_cell phải là (4, 6)")
	_assert_true(mgr.get_totem_cell() == Vector2i(5, 5), "Quiz 2 totem_cell phải là (5, 5)")

	var expected_stations: Array[Vector2i] = [
		Vector2i(8, 2),
		Vector2i(3, 3),
		Vector2i(6, 3),
		Vector2i(4, 8),
		Vector2i(8, 8)
	]
	var actual_stations: Array[Vector2i] = mgr.get_station_cells()
	_assert_true(actual_stations.size() == expected_stations.size(), "Quiz 2 phải có đúng 5 trạm dừng")
	for st in expected_stations:
		_assert_true(st in actual_stations, "Trạm %s phải nằm trong danh sách trạm Quiz 2" % str(st))

	mgr.free()


# ------------------------------------------------------------------------------
# 6. QUIZ 2: Lời giải 4 nhịp chuẩn xác
# ------------------------------------------------------------------------------
func _test_quiz_2_four_step_solution() -> void:
	print("[Test 6] Quiz 2: Kiểm chứng lời giải 4 nhịp...")
	var mgr = PuzzleRailManagerScript.new()
	mgr.puzzle_level = 2
	mgr.cell_size = 2.0

	# Nhịp 1: Ban đêm đẩy Trái (-1, 0) từ (9, 1) -> dừng tại Trạm (3, 3)
	mgr.set_night_state(true)
	var step1: Dictionary = mgr.compute_roll_path(Vector2i(9, 1), Vector2i(-1, 0))
	_assert_true(not step1.is_empty(), "Quiz 2 Nhịp 1 phải lăn được")
	_assert_true(step1.get("end_cell") == Vector2i(3, 3), "Nhịp 1 phải dừng tại Trạm (3, 3), thực tế: %s" % str(step1.get("end_cell")))
	_assert_true(step1.get("hit_station") == true, "Nhịp 1 phải báo hit_station == true")

	# Nhịp 2: Giữ Ban đêm, đẩy Xuống (0, 1) từ (3, 3) -> dừng tại Trạm (4, 8) qua S-bend (3,5)-(3,6)-(2,6)-(2,7)
	var step2: Dictionary = mgr.compute_roll_path(Vector2i(3, 3), Vector2i(0, 1))
	_assert_true(not step2.is_empty(), "Quiz 2 Nhịp 2 phải lăn được qua S-bend")
	_assert_true(step2.get("end_cell") == Vector2i(4, 8), "Nhịp 2 phải dừng tại Trạm (4, 8), thực tế: %s" % str(step2.get("end_cell")))
	_assert_true(step2.get("hit_station") == true, "Nhịp 2 phải báo hit_station == true")

	# Nhịp 3: Chuyển Ban ngày, đẩy Phải (1, 0) từ (4, 8) -> dừng tại Trạm (6, 3) qua (6,8)-(6,7)
	mgr.set_night_state(false)
	var step3: Dictionary = mgr.compute_roll_path(Vector2i(4, 8), Vector2i(1, 0))
	_assert_true(not step3.is_empty(), "Quiz 2 Nhịp 3 phải lăn được")
	_assert_true(step3.get("end_cell") == Vector2i(6, 3), "Nhịp 3 phải dừng tại Trạm (6, 3), thực tế: %s" % str(step3.get("end_cell")))
	_assert_true(step3.get("hit_station") == true, "Nhịp 3 phải báo hit_station == true")

	# Nhịp 4: Chuyển Ban đêm, đẩy Trái (-1, 0) từ (6, 3) -> về Đích (4, 6) qua (5,3)->(4,3)->(4,4)->(4,5)->(4,6)
	mgr.set_night_state(true)
	var step4: Dictionary = mgr.compute_roll_path(Vector2i(6, 3), Vector2i(-1, 0))
	_assert_true(not step4.is_empty(), "Quiz 2 Nhịp 4 phải lăn được")
	_assert_true(step4.get("end_cell") == Vector2i(4, 6), "Nhịp 4 phải dừng tại Đích (4, 6), thực tế: %s" % str(step4.get("end_cell")))
	_assert_true(step4.get("hit_goal") == true, "Nhịp 4 phải báo hit_goal == true")

	mgr.free()


# ------------------------------------------------------------------------------
# 7. QUIZ 2: Bẫy Ban ngày tại (2,6) -> cụt tại (1,6)
# ------------------------------------------------------------------------------
func _test_quiz_2_day_trap() -> void:
	print("[Test 7] Quiz 2: Kiểm chứng bẫy Ban ngày tại (2,6)...")
	var mgr = PuzzleRailManagerScript.new()
	mgr.puzzle_level = 2
	mgr.cell_size = 2.0

	# Khi Ban ngày, từ Trạm (4, 8) đẩy Trái (-1, 0) đi qua (3,8)->(2,8)->(2,7)->(2,6)->dừng ở đầu cụt (1,6)
	mgr.set_night_state(false)
	var res: Dictionary = mgr.compute_roll_path(Vector2i(4, 8), Vector2i(-1, 0))
	_assert_true(not res.is_empty(), "Đẩy trái từ (4,8) khi Ban ngày phải lăn được")
	_assert_true(res.get("end_cell") == Vector2i(1, 6), "Ban ngày phải mắc bẫy tại đầu cụt (1, 6), thực tế: %s" % str(res.get("end_cell")))
	_assert_true(res.get("hit_goal") == false, "Đầu cụt bẫy (1, 6) không được tính là về đích")

	mgr.free()


# ------------------------------------------------------------------------------
# 8. TÍNH ĐỐI XỨNG 2 CHIỀU TRÊN TẤT CẢ CÁC NHÁNH RAY (Bidirectional Symmetry)
# ------------------------------------------------------------------------------
func _test_bidirectional_symmetry() -> void:
	print("[Test 8] Kiểm tra tính đối xứng 2 chiều hoàn toàn của toàn bộ đồ thị...")
	for lvl in [1, 2]:
		var mgr = PuzzleRailManagerScript.new()
		mgr.puzzle_level = lvl
		for night in [false, true]:
			mgr.set_night_state(night)
			var grid_sz: Vector2i = mgr.get_grid_size()
			for x in range(grid_sz.x):
				for y in range(grid_sz.y):
					var a := Vector2i(x, y)
					for d in [Vector2i(1, 0), Vector2i(0, 1)]:
						var b: Vector2i = a + d
						var ab_conn: bool = mgr.is_rail_connected(a, b)
						var ba_conn: bool = mgr.is_rail_connected(b, a)
						_assert_true(ab_conn == ba_conn, "Ray giữa %s và %s phải đối xứng 2 chiều (Lvl %d, Night=%s)" % [str(a), str(b), lvl, str(night)])
		mgr.free()


# ------------------------------------------------------------------------------
# 9. EDGE CASE (Review Focus #1): Spam set_night_state liên tiếp
# ------------------------------------------------------------------------------
func _test_spam_day_night_state() -> void:
	print("[Test 9] Kiểm tra khả năng chống rò rỉ / hỏng đồ thị khi spam set_night_state()...")
	var mgr = PuzzleRailManagerScript.new()
	mgr.puzzle_level = 1
	mgr.cell_size = 2.0

	# Spam chuyển trạng thái 100 lần liên tiếp
	for i in range(100):
		mgr.set_night_state(i % 2 == 0)

	# Kiểm tra sau khi spam, Tuyến Đông Quiz 1 vẫn chạy chuẩn xác
	mgr.set_night_state(false)
	var step1: Dictionary = mgr.compute_roll_path(Vector2i(8, 1), Vector2i(-1, 0))
	_assert_true(step1.get("end_cell") == Vector2i(7, 3), "Sau spam, Tuyến Đông Bước 1 vẫn phải về (7, 3)")

	mgr.set_night_state(true)
	var step2: Dictionary = mgr.compute_roll_path(Vector2i(7, 3), Vector2i(0, 1))
	_assert_true(step2.get("end_cell") == Vector2i(6, 9), "Sau spam, Tuyến Đông Bước 2 vẫn phải về (6, 9)")

	mgr.set_night_state(false)
	var step3: Dictionary = mgr.compute_roll_path(Vector2i(6, 9), Vector2i(-1, 0))
	_assert_true(step3.get("end_cell") == Vector2i(5, 5) and step3.get("hit_goal") == true, "Sau spam, Tuyến Đông Bước 3 vẫn phải về Đích (5, 5)")

	mgr.free()


# ------------------------------------------------------------------------------
# 10. MÔ HÌNH MODULAR .GLB RAY: Kiểm tra khởi tạo node và độ cao công tắc
# ------------------------------------------------------------------------------
func _test_visual_modular_rails() -> void:
	print("[Test 10] Kiểm tra khởi tạo modular .glb ray và chuyển động độ cao...")
	for lvl in [1, 2]:
		var mgr = PuzzleRailManagerScript.new()
		mgr.puzzle_level = lvl
		mgr.cell_size = 2.0
		root.add_child(mgr)

		# Gọi build visual
		mgr.build_for_editor()

		var fixed_grp: Node3D = mgr.get_node_or_null("FixedRails") as Node3D
		var orange_grp: Node3D = mgr.get_node_or_null("OrangeSwitchRails") as Node3D
		var inactive_grp: Node3D = mgr.get_node_or_null("InactiveSwitchRails") as Node3D

		_assert_true(fixed_grp != null, "Phải có FixedRails group (Level %d)" % lvl)
		_assert_true(orange_grp != null, "Phải có OrangeSwitchRails group (Level %d)" % lvl)
		_assert_true(inactive_grp != null, "Phải có InactiveSwitchRails group (Level %d)" % lvl)

		if fixed_grp != null:
			_assert_true(fixed_grp.get_child_count() > 0, "FixedRails phải chứa các piece modular (Level %d)" % lvl)
		if orange_grp != null:
			_assert_true(orange_grp.get_child_count() > 0, "OrangeSwitchRails phải chứa các piece modular (Level %d)" % lvl)
		if inactive_grp != null:
			_assert_true(inactive_grp.get_child_count() > 0, "InactiveSwitchRails phải chứa các piece modular (Level %d)" % lvl)

		# Kiểm tra độ cao khi Ban ngày
		mgr.set_night_state(false)
		_assert_true(is_equal_approx(orange_grp.position.y, 0.0), "Ban ngày: Orange rails phải ở y = 0.0m flush với Fixed (Level %d)" % lvl)
		_assert_true(is_equal_approx(inactive_grp.position.y, -0.085), "Ban ngày: Inactive rails phải ở y = -0.085m chìm dưới sàn (Level %d)" % lvl)

		# Kiểm tra độ cao khi Ban đêm
		mgr.set_night_state(true)
		_assert_true(is_equal_approx(orange_grp.position.y, -0.085), "Ban đêm: Orange rails phải ở y = -0.085m chìm dưới sàn (Level %d)" % lvl)
		_assert_true(is_equal_approx(inactive_grp.position.y, 0.0), "Ban đêm: Inactive rails phải ở y = 0.0m flush với Fixed (Level %d)" % lvl)

		root.remove_child(mgr)
		mgr.free()


# ------------------------------------------------------------------------------
# 11. KIỂM TRA HƯỚNG QUAY (ORIENTATION) TỪNG PIECE MODULAR .GLB (Review Finding #1)
# ------------------------------------------------------------------------------
func _test_modular_piece_orientation() -> void:
	print("[Test 11] Kiểm tra góc xoay trục Y của toàn bộ các piece half, corner, straight...")
	for lvl in [1, 2]:
		var mgr = PuzzleRailManagerScript.new()
		mgr.puzzle_level = lvl
		mgr.cell_size = 2.0
		root.add_child(mgr)
		mgr.build_for_editor()

		var fixed_grp: Node3D = mgr.get_node_or_null("FixedRails") as Node3D
		var orange_grp: Node3D = mgr.get_node_or_null("OrangeSwitchRails") as Node3D
		var inactive_grp: Node3D = mgr.get_node_or_null("InactiveSwitchRails") as Node3D

		var groups_and_names: Array[Dictionary] = [
			{ "node": fixed_grp, "name": "FixedRails" },
			{ "node": orange_grp, "name": "OrangeSwitchRails" },
			{ "node": inactive_grp, "name": "InactiveSwitchRails" },
		]

		for item in groups_and_names:
			var grp: Node3D = item["node"]
			var grp_name: String = item["name"]
			if grp == null:
				continue

			for ch in grp.get_children():
				if not ch.has_meta("piece_type"):
					continue
				var piece_type: String = ch.get_meta("piece_type")
				var cell: Vector2i = ch.get_meta("cell")

				var active_dirs: Array[Vector2i] = mgr.get_visual_cell_dirs(grp_name, cell)
				_assert_true(active_dirs.size() > 0,
					"Lvl %d %s: Piece tại %s phải có visual dirs > 0" % [lvl, grp_name, str(cell)])

				if piece_type == "half":
					# Half base hướng về Godot -Z (North)
					var rotated_dir_3d: Vector3 = ch.transform.basis * Vector3(0, 0, -1)
					var rotated_grid_dir := Vector2i(int(round(rotated_dir_3d.x)), int(round(rotated_dir_3d.z)))
					_assert_true(rotated_grid_dir in active_dirs,
						"Lvl %d %s: Half tại %s quay hướng %s phải khớp active dirs %s" % [lvl, grp_name, str(cell), str(rotated_grid_dir), str(active_dirs)])
				elif piece_type == "corner":
					# Corner base kết nối -Z (North) và +X (East)
					var d1_3d: Vector3 = ch.transform.basis * Vector3(0, 0, -1)
					var d2_3d: Vector3 = ch.transform.basis * Vector3(1, 0, 0)
					var d1 := Vector2i(int(round(d1_3d.x)), int(round(d1_3d.z)))
					var d2 := Vector2i(int(round(d2_3d.x)), int(round(d2_3d.z)))
					_assert_true(d1 in active_dirs and d2 in active_dirs,
						"Lvl %d %s: Corner tại %s kết nối %s và %s phải khớp active dirs %s" % [lvl, grp_name, str(cell), str(d1), str(d2), str(active_dirs)])
				elif piece_type == "straight":
					# Straight base dọc theo trục Z: (0, 0, 1) và (0, 0, -1)
					var axis_3d: Vector3 = ch.transform.basis * Vector3(0, 0, 1)
					var axis_grid := Vector2i(int(round(axis_3d.x)), int(round(axis_3d.z)))
					_assert_true(axis_grid in active_dirs and (-axis_grid) in active_dirs,
						"Lvl %d %s: Straight tại %s trục %s phải khớp active dirs %s" % [lvl, grp_name, str(cell), str(axis_grid), str(active_dirs)])

		# Khẳng định tuyệt đối: KHÔNG có ô ranh giới nào trong Quiz 1 và Quiz 2 bị vỡ thành colliding half stubs
		if lvl == 1:
			var q1_boundary_cells: Array[Vector2i] = [
				Vector2i(1, 8), Vector2i(3, 9), Vector2i(8, 5), Vector2i(6, 5),
				Vector2i(4, 2), Vector2i(7, 4), Vector2i(7, 6), Vector2i(4, 8),
				Vector2i(3, 7), Vector2i(2, 7), Vector2i(5, 3), Vector2i(3, 3)
			]
			for c in q1_boundary_cells:
				var found_fixed: Array[Node3D] = []
				for ch in fixed_grp.get_children():
					if ch.get_meta("cell") == c:
						found_fixed.append(ch)
				_assert_true(found_fixed.size() == 1, "Quiz 1 FixedRails phải có đúng 1 piece tại ô ranh giới %s" % str(c))
				if found_fixed.size() == 1:
					var p_type: String = found_fixed[0].get_meta("piece_type")
					_assert_true(p_type in ["corner", "straight"], "Quiz 1 ô ranh giới %s phải là corner hoặc straight, tuyệt đối không được là half (thực tế: %s)" % [str(c), p_type])

				for s_grp in [orange_grp, inactive_grp]:
					for ch in s_grp.get_children():
						_assert_true(ch.get_meta("cell") != c, "Quiz 1 switch group không được chứa piece tại ô Fixed boundary %s" % str(c))

			var q1_switch_cells: Array[Vector2i] = [Vector2i(4, 3), Vector2i(7, 5), Vector2i(2, 8), Vector2i(3, 8)]
			for sc in q1_switch_cells:
				for ch in fixed_grp.get_children():
					_assert_true(ch.get_meta("cell") != sc, "Quiz 1 FixedRails KHÔNG ĐƯỢC chứa switch cell %s" % str(sc))

			for tc in [Vector2i(2, 9), Vector2i(7, 8)]:
				var term_pieces: Array[Node3D] = []
				for ch in fixed_grp.get_children():
					if ch.get_meta("cell") == tc:
						term_pieces.append(ch)
				_assert_true(term_pieces.size() == 1, "Quiz 1 Terminal pad %s phải có 1 piece Fixed" % str(tc))
				if term_pieces.size() == 1:
					_assert_true(term_pieces[0].get_meta("piece_type") == "half", "Quiz 1 Terminal pad %s phải là half bumper" % str(tc))

		if lvl == 2:
			var q2_boundary_cells: Array[Vector2i] = [
				Vector2i(4, 2), Vector2i(5, 3), Vector2i(4, 4), Vector2i(2, 7),
				Vector2i(3, 5), Vector2i(6, 7), Vector2i(5, 8), Vector2i(7, 8),
				Vector2i(6, 9), Vector2i(8, 4), Vector2i(8, 6)
			]
			for c in q2_boundary_cells:
				var found_fixed: Array[Node3D] = []
				for ch in fixed_grp.get_children():
					if ch.get_meta("cell") == c:
						found_fixed.append(ch)
				_assert_true(found_fixed.size() == 1, "Quiz 2 FixedRails phải có đúng 1 piece tại ô ranh giới %s" % str(c))
				if found_fixed.size() == 1:
					var p_type: String = found_fixed[0].get_meta("piece_type")
					_assert_true(p_type in ["corner", "straight"], "Quiz 2 ô ranh giới %s phải là corner hoặc straight, tuyệt đối không được là half (thực tế: %s)" % [str(c), p_type])

				for s_grp in [orange_grp, inactive_grp]:
					for ch in s_grp.get_children():
						_assert_true(ch.get_meta("cell") != c, "Quiz 2 switch group không được chứa piece tại ô Fixed boundary %s" % str(c))

			var q2_switch_cells: Array[Vector2i] = [Vector2i(4, 3), Vector2i(2, 6), Vector2i(3, 6), Vector2i(6, 8), Vector2i(8, 5)]
			for sc in q2_switch_cells:
				for ch in fixed_grp.get_children():
					_assert_true(ch.get_meta("cell") != sc, "Quiz 2 FixedRails KHÔNG ĐƯỢC chứa switch cell %s" % str(sc))

			var t2_pieces: Array[Node3D] = []
			for ch in fixed_grp.get_children():
				if ch.get_meta("cell") == Vector2i(1, 6):
					t2_pieces.append(ch)
			_assert_true(t2_pieces.size() == 1, "Quiz 2 Terminal pad (1, 6) phải có 1 piece Fixed")
			if t2_pieces.size() == 1:
				_assert_true(t2_pieces[0].get_meta("piece_type") == "half", "Quiz 2 Terminal pad (1, 6) phải là half bumper")

		root.remove_child(mgr)
		mgr.free()
