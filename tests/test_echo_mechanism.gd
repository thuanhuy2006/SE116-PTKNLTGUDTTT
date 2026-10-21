extends SceneTree

func _init() -> void:
	# Chờ 1 frame để SceneTree sẵn sàng
	call_deferred("_run_tests")

func _run_tests() -> void:
	print("--- BẮT ĐẦU TEST CƠ CHẾ ECHO ---")
	
	var root_node = Node3D.new()
	root.add_child(root_node)
	
	var player_scene = load("res://entities/player/player.tscn")
	if player_scene == null:
		push_error("Không load được player.tscn")
		quit(1)
		return
	
	var player = player_scene.instantiate()
	root_node.add_child(player)
	player.global_position = Vector3(0, 5, 0)
	
	# Test 1: Bắt đầu ghi hình
	print("[Test 1] Nhấn O để bắt đầu ghi hình...")
	player._handle_echo_input()
	assert(player.is_recording_echo == true, "Player phải đang ở trạng thái recording")
	assert(player.echo_record_timer == 0.0, "Timer phải được reset về 0")
	
	# Giả lập trôi qua 0.1s (dưới ngưỡng 0.3s)
	for i in range(6):
		player._physics_process(0.0166)
	
	# Test 2: Nhấn O lần nữa trong 0.3s -> tạo Echo tĩnh
	print("[Test 2] Nhấn O lần 2 trong 0.1s (<0.3s) -> tạo Echo Tĩnh...")
	player._handle_echo_input()
	assert(player.is_recording_echo == false, "Phải kết thúc ghi hình")
	assert(player.active_echo != null, "active_echo phải được tạo")
	assert(player.active_echo.mode == 0, "Echo phải ở mode STATIC (0)")
	assert(player.active_echo._get_platform_collision().disabled == false, "Platform collision của Echo tĩnh phải được bật")
	assert(player.active_echo._get_body_collision().disabled == true, "Body collision của Echo tĩnh phải được tắt")
	print("✓ Echo Tĩnh tạo thành công tại: ", player.active_echo.global_position)
	
	var old_echo = player.active_echo
	
	# Test 3: Nhấn O khi đã có Echo -> xóa Echo cũ và bắt đầu phiên ghi hình mới
	print("[Test 3] Nhấn O khi Echo đang hoạt động -> xóa Echo cũ và bắt đầu ghi mới...")
	player._handle_echo_input()
	assert(player.is_recording_echo == true, "Phải bắt đầu phiên ghi mới")
	assert(old_echo.is_queued_for_deletion(), "Echo cũ phải được queue_free")
	
	# Giả lập trôi qua 0.6s (> 0.3s)
	for i in range(36):
		player.velocity = Vector3(2.0, 0.0, 0.0)
		player._physics_process(0.0166)
	
	# Test 4: Nhấn O lần 2 sau >0.3s -> tạo Echo động
	print("[Test 4] Nhấn O lần 2 sau 0.6s (>0.3s) -> tạo Echo Động...")
	player._handle_echo_input()
	assert(player.is_recording_echo == false, "Phải kết thúc ghi hình")
	assert(player.active_echo != null, "active_echo động phải được tạo")
	assert(player.active_echo.mode == 1, "Echo phải ở mode DYNAMIC (1)")
	assert(player.active_echo._get_platform_collision().disabled == true, "Platform collision của Echo động phải tắt")
	assert(player.active_echo._get_body_collision().disabled == false, "Body collision của Echo động phải bật")
	
	# Test 5: Replay và Loop
	print("[Test 5] Giả lập Echo động chạy replay và lặp lại vòng lặp...")
	var recorded_count = player.active_echo._frames.size()
	print("Số frames đã ghi: ", recorded_count)
	assert(recorded_count > 0, "Phải có frame được ghi lại")
	
	# Cho echo chạy hết số frame
	for i in range(recorded_count):
		player.active_echo._physics_process(0.0166)
	
	# Frame tiếp theo vượt ngưỡng -> phải loop về đầu
	player.active_echo._physics_process(0.0166)
	print("✓ Echo đã tự động lặp lại vòng lặp (frame index reset về 0).")
	assert(player.active_echo._frame_index == 1 or player.active_echo._frame_index == 0, "Echo phải reset về đầu vòng lặp")
	
	print("--- TẤT CẢ CÁC BƯỚC TEST ECHO ĐỀU THÀNH CÔNG 100%! ---")
	quit(0)
