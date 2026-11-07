extends SceneTree

## Unit test độc lập kiểm tra Puzzle Tầng 1 (Area 3):
## 1. DesertStepBlock: Kích thước va chạm & đồ họa LowPolyKit cho khối 1 ô (2m) và 2 ô (4m).
## 2. DesertStepBlock: Đẩy bằng on_tail_hit(), di chuyển 2m theo trục lưới, bị chặn bởi vật cản / không có sàn, chống trôi lưới khi quất liên tiếp, bỏ qua đạn súng qua on_shot.
## 3. DesertSocketPlate: Nhận diện đúng chiều cao khối (1 ô vs 2 ô), cao độ Y, đổi required_height_cells lúc runtime an toàn.
## 4. RootGate: Mở khi cả 2 ổ thỏa mãn, hàm open() guard chống gọi lặp gây kill tween liên tục.
## 5. DesertResetPedestal: Quật đuôi kích hoạt reset_to_spawn() đưa cả 2 khối về vị trí ban đầu.

var _failures: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_failures += 1
		push_error("FAIL: %s" % msg)
		print("FAIL: %s" % msg)
	else:
		print("PASS: %s" % msg)


func _run() -> void:
	print("=== BẮT ĐẦU TEST: Area 3 Terrace 1 Sokoban Puzzles ===")

	var step_block_script = load("res://components/puzzle/desert_step_block.gd")
	var socket_plate_script = load("res://components/puzzle/desert_socket_plate.gd")
	var reset_pedestal_script = load("res://components/puzzle/desert_reset_pedestal.gd")
	var root_gate_script = load("res://components/puzzle/root_gate.gd")

	var test_root := Node3D.new()
	test_root.name = "TestRoot"
	get_root().add_child(test_root)

	# Tạo sàn đỡ (StaticBody3D trên layer 1) để kiểm tra raycast sàn
	var floor_body := StaticBody3D.new()
	floor_body.name = "Floor"
	floor_body.collision_layer = 1
	var floor_col := CollisionShape3D.new()
	var floor_box := BoxShape3D.new()
	floor_box.size = Vector3(50.0, 1.0, 50.0)
	floor_col.shape = floor_box
	floor_col.position = Vector3(0.0, -0.5, 0.0)
	floor_body.add_child(floor_col)
	test_root.add_child(floor_body)

	# ========================================================
	# [1/5] Kiểm tra cấu hình & kích thước của DesertStepBlock
	# ========================================================
	print("\n[1/5] Kiểm tra DesertStepBlock (1 ô và 2 ô)...")
	var block1 = step_block_script.new()
	block1.name = "StepBlock1"
	block1.height_cells = 1
	block1.position = Vector3(0.0, 0.0, 0.0)
	test_root.add_child(block1)

	_check(block1.is_in_group(&"tail_hittable"), "Block1 phải thuộc group 'tail_hittable'")
	_check(block1.is_in_group(&"desert_step_block"), "Block1 phải thuộc group 'desert_step_block'")
	_check(block1.is_in_group(&"no_gun_auto_aim"), "Block1 phải thuộc group 'no_gun_auto_aim'")
	_check(block1.has_method("on_shot"), "Block1 phải có hàm on_shot() để kháng đạn súng")
	_check(block1.collision_layer == (1 | 4), "Block1 collision_layer phải là 1 | 4 (5)")

	var col1 := block1.get_node_or_null("CollisionShape3D") as CollisionShape3D
	_check(col1 != null and col1.shape is BoxShape3D, "Block1 phải có CollisionShape3D dạng BoxShape3D")
	if col1 and col1.shape is BoxShape3D:
		var bs := col1.shape as BoxShape3D
		_check(is_equal_approx(bs.size.y, 2.0), "Block1 (height_cells=1) phải cao 2.0m (thực tế: %.2f)" % bs.size.y)
		_check(is_equal_approx(col1.position.y, 1.0), "Tâm CollisionShape3D Block1 phải ở y=1.0m (thực tế: %.2f)" % col1.position.y)

	var vis1 := block1.get_node_or_null("Visuals") as Node3D
	_check(vis1 != null and vis1.get_child_count() > 0, "Block1 phải có cụm đồ họa Visuals tạo bằng LowPolyKit")

	# Khối 2 ô (height_cells = 2)
	var block2 = step_block_script.new()
	block2.name = "StepBlock2"
	block2.height_cells = 2
	block2.position = Vector3(14.0, 0.0, 0.0)
	test_root.add_child(block2)

	var col2 := block2.get_node_or_null("CollisionShape3D") as CollisionShape3D
	_check(col2 != null and col2.shape is BoxShape3D, "Block2 phải có CollisionShape3D dạng BoxShape3D")
	if col2 and col2.shape is BoxShape3D:
		var bs2 := col2.shape as BoxShape3D
		_check(is_equal_approx(bs2.size.y, 4.0), "Block2 (height_cells=2) phải cao 4.0m (thực tế: %.2f)" % bs2.size.y)
		_check(is_equal_approx(col2.position.y, 2.0), "Tâm CollisionShape3D Block2 phải ở y=2.0m (thực tế: %.2f)" % col2.position.y)

	var vis2 := block2.get_node_or_null("Visuals") as Node3D
	_check(vis2 != null and vis2.get_child_count() > 0, "Block2 phải có cụm đồ họa Visuals tạo bằng LowPolyKit")

	# ========================================================
	# [2/5] Kiểm tra cơ chế đẩy khối, vật cản và chống đạn súng
	# ========================================================
	print("\n[2/5] Kiểm tra đẩy khối on_tail_hit()...")
	var attacker := Node3D.new()
	attacker.name = "Attacker"
	attacker.position = Vector3(-1.5, 0.0, 0.0)
	test_root.add_child(attacker)

	# 1. Đánh trúng block1 từ -X -> Khối phải dịch sang +X đúng 2.0m
	block1.on_tail_hit(attacker)
	block1.complete_slide_instantly()
	_check(block1.global_position.is_equal_approx(Vector3(2.0, 0.0, 0.0)),
		"Block1 di chuyển đúng 2.0m sang +X (thực tế: %s)" % str(block1.global_position))

	# 2. Tạo vật cản phía trước ở Vector3(4.0, 0.0, 0.0)
	var obstacle := StaticBody3D.new()
	obstacle.name = "Obstacle"
	obstacle.collision_layer = 1
	var obs_col := CollisionShape3D.new()
	var obs_box := BoxShape3D.new()
	obs_box.size = Vector3(1.8, 2.0, 1.8)
	obs_col.shape = obs_box
	obs_col.position = Vector3(4.0, 1.0, 0.0)
	obstacle.add_child(obs_col)
	test_root.add_child(obstacle)

	# Đánh tiếp từ vị trí x=0.5 -> Khối cố đi vào x=4.0 nhưng bị cản -> Phải giữ nguyên ở x=2.0
	attacker.position = Vector3(0.5, 0.0, 0.0)
	block1.on_tail_hit(attacker)
	# Kiểm tra quất liên tiếp vào khối bị cản không gây lệch lưới tọa độ
	block1.on_tail_hit(attacker)
	block1.complete_slide_instantly()
	_check(block1.global_position.is_equal_approx(Vector3(2.0, 0.0, 0.0)),
		"Block1 không bị trôi lệch khỏi lưới tọa độ khi quất đuôi liên tiếp vào vật cản (vẫn ở: %s)" % str(block1.global_position))

	# Xóa vật cản
	obstacle.free()

	# 3. Đạn súng bắn trúng khối -> KHÔNG được đẩy khối
	var bullet_dummy := Area3D.new()
	bullet_dummy.name = "DummyBullet"
	bullet_dummy.add_to_group(&"player_bullet")
	bullet_dummy.position = Vector3(0.5, 1.0, 0.0)
	test_root.add_child(bullet_dummy)

	block1.on_shot(bullet_dummy.global_position)
	block1.on_tail_hit(bullet_dummy)
	block1.complete_slide_instantly()
	_check(block1.global_position.is_equal_approx(Vector3(2.0, 0.0, 0.0)),
		"Đạn súng không được làm dịch chuyển khối đá")
	bullet_dummy.free()

	# ========================================================
	# [3/5] Kiểm tra ổ đá DesertSocketPlate
	# ========================================================
	print("\n[3/5] Kiểm tra DesertSocketPlate...")
	var socket1 = socket_plate_script.new()
	socket1.name = "SocketPlate1"
	socket1.required_height_cells = 1
	socket1.position = Vector3(2.0, 0.0, 0.0)
	test_root.add_child(socket1)

	var socket2 = socket_plate_script.new()
	socket2.name = "SocketPlate2"
	socket2.required_height_cells = 2
	socket2.position = Vector3(10.0, 0.0, 0.0)
	test_root.add_child(socket2)

	_check(socket1.get_node_or_null("Visuals") != null, "Socket1 phải có Visuals LowPolyKit")
	_check(socket1.get_node_or_null("CollisionShape3D") != null, "Socket1 phải có CollisionShape3D")

	# Khối 1 đang nằm ở (2, 0, 0) khớp socket1
	socket1.evaluate_socket()
	_check(socket1.is_satisfied() == true, "Socket1 (cần khối 1 ô) phải nhận diện được Block1")
	_check(socket1.is_on == true, "Socket1.is_on phải là true khi thỏa mãn")

	# Kiểm tra cao độ Y: nếu khối ở độ cao khác (> 1.0m), ổ không kích hoạt
	block1.global_position = Vector3(2.0, 2.5, 0.0)
	socket1.evaluate_socket()
	_check(socket1.is_satisfied() == false, "Socket1 không kích hoạt nếu khối cách ổ quá 1.0m theo trục Y")
	block1.global_position = Vector3(2.0, 0.0, 0.0)
	socket1.evaluate_socket()

	# Nếu chuyển Block1 sang socket2 (cần khối 2 ô): Socket2 KHÔNG được thỏa mãn
	block1.global_position = Vector3(10.0, 0.0, 0.0)
	socket2.evaluate_socket()
	_check(socket2.is_satisfied() == false, "Socket2 (cần khối 2 ô) không chấp nhận khối 1 ô")

	# Kiểm tra thay đổi required_height_cells lúc runtime không gây lỗi freed instance
	socket2.required_height_cells = 1
	socket2.evaluate_socket()
	_check(socket2.is_satisfied() == true, "Socket2 sau khi đổi required_height_cells = 1 nhận khối 1 ô")
	socket2.required_height_cells = 2
	socket2.evaluate_socket()
	_check(socket2.is_satisfied() == false, "Socket2 đổi lại 2 ô không nhận khối 1 ô")

	# Đưa block1 về lại socket1 (2, 0, 0), block2 đặt đúng vào socket2 (10, 0, 0)
	block1.global_position = Vector3(2.0, 0.0, 0.0)
	block2.global_position = Vector3(10.0, 0.0, 0.0)
	socket1.evaluate_socket()
	socket2.evaluate_socket()
	_check(socket1.is_satisfied() == true, "Socket1 thỏa mãn khi có đúng khối 1 ô")
	_check(socket2.is_satisfied() == true, "Socket2 thỏa mãn khi có đúng khối 2 ô")

	# ========================================================
	# [4/5] Kiểm tra liên kết mở RootGate khi cả 2 ổ đều thỏa mãn
	# ========================================================
	print("\n[4/5] Kiểm tra liên kết RootGate...")
	var gate = root_gate_script.new()
	gate.name = "TerraceRootGate"

	var gate_bars := Node3D.new()
	gate_bars.name = "Bars"
	gate.add_child(gate_bars)

	var gate_body := StaticBody3D.new()
	gate_body.name = "Body"
	var gate_col := CollisionShape3D.new()
	gate_col.shape = BoxShape3D.new()
	gate_body.add_child(gate_col)
	gate.add_child(gate_body)

	test_root.add_child(gate)

	# Thiết lập liên kết đôi với typed Array[NodePath]
	var sib1: Array[NodePath] = [socket2.get_path()]
	var sib2: Array[NodePath] = [socket1.get_path()]
	socket1.linked_gate = gate.get_path()
	socket1.sibling_sockets = sib1
	socket2.linked_gate = gate.get_path()
	socket2.sibling_sockets = sib2

	# Khi chỉ có 1 ổ thỏa mãn (dời block2 đi xa)
	block2.global_position = Vector3(20.0, 0.0, 0.0)
	socket2.evaluate_socket()
	socket1.evaluate_socket()
	gate._physics_process(0.016)
	_check(gate.is_open == false, "RootGate không được mở khi chỉ có 1 trong 2 ổ thỏa mãn")

	# Khi đưa block2 về lại socket2 -> cả 2 ổ đều thỏa mãn
	block2.global_position = Vector3(10.0, 0.0, 0.0)
	socket1.evaluate_socket()
	socket2.evaluate_socket()
	gate._physics_process(0.016)
	_check(gate.is_open == true, "RootGate phải mở khi cả 2 ổ socket đều thỏa mãn")

	# Gọi lặp gate.open() khi đã mở không gây lỗi và không reset trạng thái
	gate.open()
	gate.open()
	_check(gate.is_open == true, "gate.open() an toàn và giữ nguyên trạng thái khi gọi lặp lại")

	# ========================================================
	# [5/5] Kiểm tra trụ reset DesertResetPedestal
	# ========================================================
	print("\n[5/5] Kiểm tra DesertResetPedestal...")
	var pedestal = reset_pedestal_script.new()
	pedestal.name = "ResetPedestal"
	pedestal.position = Vector3(-5.0, 0.0, 0.0)
	var targets: Array[NodePath] = [block1.get_path(), block2.get_path()]
	pedestal.target_nodes = targets
	test_root.add_child(pedestal)

	_check(pedestal.is_in_group(&"tail_hittable"), "ResetPedestal phải thuộc group 'tail_hittable'")
	_check(pedestal.is_in_group(&"no_gun_auto_aim"), "ResetPedestal phải thuộc group 'no_gun_auto_aim'")
	_check(pedestal.has_method("on_shot"), "ResetPedestal phải có hàm on_shot() để kháng đạn súng")
	_check(pedestal.collision_layer == (1 | 4), "ResetPedestal collision_layer phải là 1 | 4 (5)")
	_check(pedestal.get_node_or_null("Visuals") != null, "ResetPedestal phải có Visuals LowPolyKit")

	# Di chuyển block1 và block2 ra vị trí ngẫu nhiên
	block1.global_position = Vector3(6.0, 0.0, 2.0)
	block2.global_position = Vector3(14.0, 0.0, -2.0)

	# Quất đuôi vào ResetPedestal
	pedestal.on_tail_hit(attacker)

	# Cả hai khối phải lập tức quay về spawn_global_position (block1: (0,0,0), block2: (14,0,0))
	_check(block1.global_position.is_equal_approx(Vector3(0.0, 0.0, 0.0)),
		"Block1 phải reset về đúng spawn position (thực tế: %s)" % str(block1.global_position))
	_check(block2.global_position.is_equal_approx(Vector3(14.0, 0.0, 0.0)),
		"Block2 phải reset về đúng spawn position (thực tế: %s)" % str(block2.global_position))

	# Sau khi reset, 2 ổ không còn khối nữa
	socket1.evaluate_socket()
	socket2.evaluate_socket()
	_check(socket1.is_satisfied() == false, "Socket1 không còn thỏa mãn sau khi reset khối")
	_check(socket2.is_satisfied() == false, "Socket2 không còn thỏa mãn sau khi reset khối")

	test_root.free()
	if _failures > 0:
		print("=== CÓ %d KIỂM THỬ THẤT BẠI! ===" % _failures)
		quit(1)
	else:
		print("=== TẤT CẢ UNIT TESTS ĐỀU PASS (0 thất bại)! ===")
		quit(0)
