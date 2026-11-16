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

	# ========================================================
	# [6/8] Kiểm tra đụn cát thổi bay BlowableSandPile
	# ========================================================
	print("\n[6/8] Kiểm tra BlowableSandPile...")
	var sand_pile_script = load("res://components/puzzle/blowable_sand_pile.gd")
	var reflector_script = load("res://components/puzzle/desert_reflector_block.gd")
	var gun_bullet_script = load("res://entities/player_3d/gun_bullet.gd")
	var plate_target_script = load("res://components/puzzle/plate_popup_target.gd")

	_check(sand_pile_script != null, "Phải tải được script blowable_sand_pile.gd")
	_check(reflector_script != null, "Phải tải được script desert_reflector_block.gd")
	if sand_pile_script == null or reflector_script == null:
		test_root.free()
		print("=== CÓ %d KIỂM THỬ THẤT BẠI! ===" % _failures)
		quit(1)
		return

	var sand_pile = sand_pile_script.new()
	sand_pile.name = "BlowableSandPile"
	sand_pile.position = Vector3(2.0, 0.0, 0.0)
	test_root.add_child(sand_pile)

	_check(sand_pile.is_in_group(&"tail_hittable"), "BlowableSandPile phải thuộc group 'tail_hittable'")
	_check(sand_pile.is_in_group(&"wind_pushable"), "BlowableSandPile phải thuộc group 'wind_pushable'")
	_check(sand_pile.is_in_group(&"no_gun_auto_aim"), "BlowableSandPile phải thuộc group 'no_gun_auto_aim'")
	_check(sand_pile.collision_layer == (1 | 4), "BlowableSandPile collision_layer ban đầu phải là 1 | 4")
	_check(sand_pile.get_node_or_null("Visuals") != null, "BlowableSandPile phải có Visuals LowPolyKit")

	# Đặt khối phản xạ ở (0, 0, 0), đụn cát ở (2, 0, 0) chặn đường trượt sang +X
	var sand_test_block = reflector_script.new()
	sand_test_block.name = "SandTestReflectorBlock"
	sand_test_block.position = Vector3(0.0, 0.0, 0.0)
	test_root.add_child(sand_test_block)

	attacker.position = Vector3(-1.5, 0.0, 0.0)
	sand_test_block.on_tail_hit(attacker)
	sand_test_block.complete_slide_instantly()
	_check(sand_test_block.global_position.is_equal_approx(Vector3(0.0, 0.0, 0.0)),
		"BlowableSandPile chưa thổi phải chặn đường trượt của khối đá (khối vẫn ở: %s)" % str(sand_test_block.global_position))

	# Đánh bằng vũ khí khác Quạt -> chỉ rung nhẹ, không bay mất
	var sword_user := Node3D.new()
	var sword_script := GDScript.new()
	sword_script.source_code = "extends Node3D\nvar current_weapon: StringName = &\"Sword\"\n"
	sword_script.reload()
	sword_user.set_script(sword_script)
	test_root.add_child(sword_user)
	sand_pile.on_tail_hit(sword_user)
	_check(sand_pile.collision_layer == (1 | 4), "BlowableSandPile không bị thổi bay khi đánh bằng Kiếm")
	sword_user.free()

	# Thổi gió từ Quạt qua apply_wind_impulse() -> tắt va chạm ngay lập tức
	sand_pile.apply_wind_impulse(Vector3(12.0, 0.0, 0.0))
	_check(sand_pile.collision_layer == 0, "BlowableSandPile phải tắt collision_layer = 0 sau khi nhận apply_wind_impulse()")

	# Đẩy lại khối đá từ (-1.5, 0, 0) -> trượt qua ô (2, 0, 0) thành công!
	sand_test_block.on_tail_hit(attacker)
	sand_test_block.complete_slide_instantly()
	_check(sand_test_block.global_position.is_equal_approx(Vector3(2.0, 0.0, 0.0)),
		"Sau khi thổi bay BlowableSandPile, khối đá trượt vào được ô (2, 0, 0) (thực tế: %s)" % str(sand_test_block.global_position))
	sand_test_block.free()

	# ========================================================
	# [7/8] Kiểm tra khối gương phản xạ DesertReflectorBlock
	# ========================================================
	print("\n[7/8] Kiểm tra DesertReflectorBlock (SW & ES)...")
	var ref_sw = reflector_script.new()
	ref_sw.name = "TestReflectorSW"
	ref_sw.mirror_variant = "SW"
	ref_sw.position = Vector3(-6.0, 0.0, 0.0)
	test_root.add_child(ref_sw)

	var ref_es = reflector_script.new()
	ref_es.name = "TestReflectorES"
	ref_es.mirror_variant = "ES"
	ref_es.position = Vector3(-10.0, 0.0, 0.0)
	test_root.add_child(ref_es)

	_check(ref_sw.is_in_group(&"tail_hittable"), "DesertReflectorBlock phải thuộc group 'tail_hittable'")
	_check(ref_sw.is_in_group(&"no_gun_auto_aim"), "DesertReflectorBlock phải thuộc group 'no_gun_auto_aim'")
	_check(ref_sw.get_node_or_null("Visuals") != null, "DesertReflectorBlock phải có Visuals LowPolyKit")

	# Kiểm tra vector phản xạ 90 độ trên biến thể SW (Nam +Z <-> Tây -X)
	_check(ref_sw.try_reflect_bullet(Vector3(0.0, 0.0, -1.0)).is_equal_approx(Vector3(-1.0, 0.0, 0.0)),
		"Reflector SW: đạn bay hướng Bắc (0,0,-1) vào cổng Nam phải dội sang Tây (-1,0,0)")
	_check(ref_sw.try_reflect_bullet(Vector3(1.0, 0.0, 0.0)).is_equal_approx(Vector3(0.0, 0.0, 1.0)),
		"Reflector SW: đạn bay hướng Đông (1,0,0) vào cổng Tây phải dội sang Nam (0,0,1)")
	_check(ref_sw.try_reflect_bullet(Vector3(0.0, 0.0, 1.0)) == Vector3.ZERO,
		"Reflector SW: đạn bắn vào mặt lưng Bắc phải trả về Vector3.ZERO")
	_check(ref_sw.try_reflect_bullet(Vector3(-1.0, 0.0, 0.0)) == Vector3.ZERO,
		"Reflector SW: đạn bắn vào mặt lưng Đông phải trả về Vector3.ZERO")

	# Kiểm tra vector phản xạ 90 độ trên biến thể ES (Đông +X <-> Nam +Z)
	_check(ref_es.try_reflect_bullet(Vector3(-1.0, 0.0, 0.0)).is_equal_approx(Vector3(0.0, 0.0, 1.0)),
		"Reflector ES: đạn bay hướng Tây (-1,0,0) vào cổng Đông phải dội sang Nam (0,0,1)")
	_check(ref_es.try_reflect_bullet(Vector3(0.0, 0.0, -1.0)).is_equal_approx(Vector3(1.0, 0.0, 0.0)),
		"Reflector ES: đạn bay hướng Bắc (0,0,-1) vào cổng Nam phải dội sang Đông (1,0,0)")
	_check(ref_es.try_reflect_bullet(Vector3(1.0, 0.0, 0.0)) == Vector3.ZERO,
		"Reflector ES: đạn bắn vào mặt lưng Tây phải trả về Vector3.ZERO")
	_check(ref_es.try_reflect_bullet(Vector3(0.0, 0.0, 1.0)) == Vector3.ZERO,
		"Reflector ES: đạn bắn vào mặt lưng Bắc phải trả về Vector3.ZERO")

	# ========================================================
	# [8/8] Mô phỏng trọn vẹn bài toán Tầng 3 (Bục + Bia + Vật chắn + 2 Gương phản xạ)
	# ========================================================
	print("\n[8/8] Mô phỏng trọn vẹn bài toán Tầng 3...")
	var t3_floor := StaticBody3D.new()
	t3_floor.name = "Terrace3Floor"
	t3_floor.collision_layer = 1
	var t3_floor_col := CollisionShape3D.new()
	var t3_floor_box := BoxShape3D.new()
	t3_floor_box.size = Vector3(60.0, 1.0, 60.0)
	t3_floor_col.shape = t3_floor_box
	t3_floor_col.position = Vector3(50.0, 16.5, 60.0)
	t3_floor.add_child(t3_floor_col)
	test_root.add_child(t3_floor)

	var t3_plate = plate_target_script.new()
	t3_plate.name = "Terrace3PlateTarget"
	t3_plate.position = Vector3(57.0, 17.0, 65.0)
	t3_plate.hidden_y = -2.4
	t3_plate.popped_y = 0.0
	test_root.add_child(t3_plate)

	var plate_area := Area3D.new()
	plate_area.name = "PlateArea"
	var plate_col := CollisionShape3D.new()
	var plate_cyl := CylinderShape3D.new()
	plate_cyl.radius = 1.2
	plate_cyl.height = 0.3
	plate_col.shape = plate_cyl
	plate_col.position = Vector3(0.0, 0.15, 0.0)
	plate_area.add_child(plate_col)
	t3_plate.add_child(plate_area)

	var target_pillar := StaticBody3D.new()
	target_pillar.name = "TargetPillar"
	target_pillar.position = Vector3(-12.0, 0.0, 0.0) # Thế giới: (45, 17, 65)
	var target_body := AnimatableBody3D.new()
	target_body.name = "TargetBody"
	target_body.collision_layer = 1
	target_body.position.y = -2.4
	var target_col := CollisionShape3D.new()
	var target_sph := SphereShape3D.new()
	target_sph.radius = 0.65
	target_col.shape = target_sph
	target_col.position = Vector3(0.0, 1.25, 0.0)
	target_body.add_child(target_col)
	target_pillar.add_child(target_body)
	t3_plate.add_child(target_pillar)
	t3_plate._ready()

	var t3_gate = root_gate_script.new()
	t3_gate.name = "Terrace3Gate"
	var t3_bars := Node3D.new()
	t3_bars.name = "Bars"
	t3_gate.add_child(t3_bars)
	var t3_body := StaticBody3D.new()
	t3_body.name = "Body"
	var t3_gcol := CollisionShape3D.new()
	t3_gcol.shape = BoxShape3D.new()
	t3_body.add_child(t3_gcol)
	t3_gate.add_child(t3_body)
	var t3_sources: Array[NodePath] = [t3_plate.get_path()]
	t3_gate.sources = t3_sources
	t3_gate.stay_open = true
	test_root.add_child(t3_gate)

	# Khối đá chặn đường bắn thẳng tại (51, 17, 65)
	var shot_blocker := StaticBody3D.new()
	shot_blocker.name = "DuneShotBlocker"
	shot_blocker.collision_layer = 1
	shot_blocker.add_to_group(&"bullet_blocker")
	shot_blocker.position = Vector3(51.0, 17.0, 65.0)
	var sb_col := CollisionShape3D.new()
	var sb_box := BoxShape3D.new()
	sb_box.size = Vector3(2.0, 3.0, 2.0)
	sb_col.shape = sb_box
	sb_col.position = Vector3(0.0, 1.5, 0.0)
	shot_blocker.add_child(sb_col)
	test_root.add_child(shot_blocker)

	# Người chơi bước lên bục (57, 17, 65)
	var player_dummy := CharacterBody3D.new()
	player_dummy.name = "Player"
	player_dummy.add_to_group(&"player")
	player_dummy.position = Vector3(57.0, 17.0, 65.0)
	test_root.add_child(player_dummy)
	t3_plate._on_plate_body_entered(player_dummy)
	if t3_plate._tween and t3_plate._tween.is_valid():
		t3_plate._tween.kill()
	target_body.position.y = t3_plate.popped_y
	await physics_frame
	await physics_frame

	# 1. Bắn thẳng từ (57, 17, 65) sang Tây (-1, 0, 0) -> bị DuneShotBlocker chặn lại
	var bullet_direct = gun_bullet_script.new()
	bullet_direct.caster = player_dummy
	bullet_direct.direction = Vector3(-1.0, 0.0, 0.0)
	test_root.add_child(bullet_direct)
	bullet_direct.global_position = Vector3(57.0, 18.25, 65.0)

	for step in 80:
		if not is_instance_valid(bullet_direct) or bullet_direct.is_queued_for_deletion():
			break
		bullet_direct._physics_process(0.016)
	t3_gate._physics_process(0.016)

	_check(t3_plate.is_on == false, "Bắn thẳng sang Tây phải bị DuneShotBlocker chặn, bia không kích hoạt")
	_check(t3_gate.is_open == false, "Cổng Tầng 3 không được mở khi đạn bị DuneShotBlocker chặn")

	# 2. Đặt Reflector_SW tại (57, 17, 59) và Reflector_ES tại (45, 17, 59)
	var reflector_sw = reflector_script.new()
	reflector_sw.name = "Reflector_SW"
	reflector_sw.mirror_variant = "SW"
	reflector_sw.position = Vector3(57.0, 17.0, 59.0)
	test_root.add_child(reflector_sw)

	var reflector_es = reflector_script.new()
	reflector_es.name = "Reflector_ES"
	reflector_es.mirror_variant = "ES"
	reflector_es.position = Vector3(45.0, 17.0, 59.0)
	test_root.add_child(reflector_es)
	await physics_frame

	# Bắn về hướng Bắc (0, 0, -1) từ bục (57, 17, 65)
	var bullet_ricochet = gun_bullet_script.new()
	bullet_ricochet.caster = player_dummy
	bullet_ricochet.direction = Vector3(0.0, 0.0, -1.0)
	test_root.add_child(bullet_ricochet)
	bullet_ricochet.global_position = Vector3(57.0, 18.25, 65.0)

	for step in 120:
		if not is_instance_valid(bullet_ricochet) or bullet_ricochet.is_queued_for_deletion():
			break
		bullet_ricochet._physics_process(0.016)
	t3_gate._physics_process(0.016)

	_check(reflector_sw.global_position.is_equal_approx(Vector3(57.0, 17.0, 59.0)),
		"Reflector_SW không bị đạn đẩy lệch khỏi vị trí (57, 17, 59)")
	_check(reflector_es.global_position.is_equal_approx(Vector3(45.0, 17.0, 59.0)),
		"Reflector_ES không bị đạn đẩy lệch khỏi vị trí (45, 17, 59)")
	_check(t3_plate.is_on == true,
		"Đạn bắn hướng Bắc -> dội Reflector_SW sang Tây -> dội Reflector_ES sang Nam phải trúng TargetBody tại (45, 17, 65)")
	_check(t3_gate.is_open == true,
		"Cổng Tầng 3 phải mở sau khi đạn dội qua 2 gương trúng bia ngắm")

	test_root.free()
	if _failures > 0:
		print("=== CÓ %d KIỂM THỬ THẤT BẠI! ===" % _failures)
		quit(1)
	else:
		print("=== TẤT CẢ UNIT TESTS ĐỀU PASS (0 thất bại)! ===")
		quit(0)
