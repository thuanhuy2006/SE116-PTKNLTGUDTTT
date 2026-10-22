extends SceneTree
# Kiểm tra tự động màn khu Rừng (map từ foxy-echo-forest-demo, chạy với Foxy của nhóm): lái Foxy bằng input giả lập qua từng câu đố.
# Chạy (từ thư mục project, không cần mở editor):
#   godot --headless --fixed-fps 60 --script res://tests/forest_region_autotest.gd -- p5
# Test giải được: p1 p2 p3 (hẻm gió) p4 p5 p6 p7 p7b p8 p9 p10 p11 p12 p13 boss
#   + vật thể mới: vine thorn spider logs spore bounce boulder seeds
# Test "một mình KHÔNG giải được": n1 n2 n3 n3bat n5 n6 n8 n9 n10 n11 n13
# In ra "RESULT <tên> PASS/FAIL". Tọa độ là mét (1 ô = 2 m).

var lvl: Node3D
var p: CharacterBody3D
var ea
var dn

func _initialize() -> void:
	var name := OS.get_cmdline_user_args()[0]
	lvl = load("res://levels/forest/forest_region.tscn").instantiate()
	get_root().add_child(lvl)
	current_scene = lvl   # Node3DFactory (đạn) tìm màn chơi qua current_scene
	p = lvl.get_node("Player")
	dn = get_root().get_node("DayNight")
	await frames(5)
	var ok = await call("t_" + name)
	print("RESULT ", name, " ", "PASS" if ok else "FAIL", " pos=", p.global_position, " hp=", p.get_node("Health").hp)
	quit()

# ---------- helpers ----------
func frames(n: int) -> void:
	for i in n:
		await physics_frame

func secs(s: float) -> void:
	await frames(int(s * 60))

func ground_y(x: float, z: float) -> float:
	var space = lvl.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, 60, z), Vector3(x, -10, z))
	q.exclude = [p.get_rid()]
	q.collide_with_areas = false
	var hit = space.intersect_ray(q)
	return hit.position.y if hit else 0.0

## Dịch chuyển tới (x, z) trên mặt đất (bỏ qua hộp va chạm cây: dùng độ cao truyền vào nếu có)
func tp(x: float, z: float, y := -999.0) -> void:
	if y < -100:
		y = ground_y(x, z)
	p.global_position = Vector3(x, y + 0.2, z)
	p.velocity = Vector3.ZERO
	p.get_node("Health").heal_full()
	await frames(10)

func release_all() -> void:
	for a in ["left", "right", "up", "down", "jump", "attack", "echo", "dash", "echo_cancel"]:
		Input.action_release(a)

func tap(a: String) -> void:
	if a == "echo" or a == "echo_cancel":
		# Foxy của nhóm đọc Echo trong _unhandled_input: phải gửi sự kiện thật
		var ev := InputEventAction.new()
		ev.action = a
		ev.pressed = true
		Input.parse_input_event(ev)
		await frames(1)
		var ev2 := InputEventAction.new()
		ev2.action = a
		ev2.pressed = false
		Input.parse_input_event(ev2)
		await frames(1)
		return
	Input.action_press(a)
	await frames(1)
	Input.action_release(a)
	await frames(1)

func hold_dir(dx: int, dz: int) -> void:
	for a in ["left", "right", "up", "down"]:
		Input.action_release(a)
	if dx > 0: Input.action_press("right")
	if dx < 0: Input.action_press("left")
	if dz > 0: Input.action_press("down")
	if dz < 0: Input.action_press("up")

## Chạy tới (x, z). Bị kẹt (vướng bậc 1 tầng) thì tự nhảy. dash = lướt liên tục khi xa.
func move_to(x: float, z: float, max_s := 8.0, tol := 0.3, dash := false) -> bool:
	var n := int(max_s * 60)
	var stuck := 0
	var last := p.global_position
	for i in n:
		var d := Vector2(x - p.global_position.x, z - p.global_position.z)
		if d.length() < tol:
			hold_dir(0, 0)
			await frames(2)
			return true
		hold_dir(sign(d.x) if absf(d.x) > tol * 0.5 else 0, sign(d.y) if absf(d.y) > tol * 0.5 else 0)
		if dash and d.length() > 5.0 and i % 30 == 0:
			Input.action_press("dash")
		elif dash:
			Input.action_release("dash")
		await frames(1)
		if p.is_on_floor() and (p.global_position - last).length() < 0.02:
			stuck += 1
			if stuck > 8:
				stuck = 0
				Input.action_press("jump")
				await frames(12)
				Input.action_release("jump")
		else:
			stuck = 0
		last = p.global_position
	hold_dir(0, 0)
	Input.action_release("dash")
	return false

func face(dx: int, dz: int) -> void:
	hold_dir(dx, dz)
	await frames(2)
	hold_dir(0, 0)
	await frames(1)

func static_echo() -> void:
	await tap("echo")
	await tap("echo")

func set_night(n: bool) -> void:
	dn.set_night(n)
	await secs(2.6)

func jump_hold(frames_n := 14) -> void:
	Input.action_press("jump")
	await frames(frames_n)
	Input.action_release("jump")

## Nhảy (đang giữ hướng), lướt ở đỉnh, chờ chạm đất. stop_x: thả hướng khi qua x này (theo dir_x)
func leap(dash := true, air_echo := false, dir_x := 1, stop_x := INF) -> void:
	Input.action_press("jump")
	await frames(3)
	var dashed := false
	var echoed := false
	for i in 240:
		await frames(1)
		if i == 12:
			Input.action_release("jump")
		if dash and not dashed and p.velocity.y < 1.0 and i > 6:
			dashed = true
			await tap("dash")
			await frames(10)
		if air_echo and dashed and not echoed:
			echoed = true
			await static_echo()
		if stop_x != INF and (p.global_position.x - stop_x) * dir_x >= 0.0:
			hold_dir(0, 0)
		if i > 8 and p.is_on_floor():
			break
	Input.action_release("jump")

func wait_until(cond: Callable, max_s := 10.0) -> bool:
	for i in int(max_s * 60):
		if cond.call():
			return true
		await frames(1)
	return false

func say(s) -> void:
	print("  ", s, "  pos=", p.global_position, " hp=", p.get_node("Health").hp)

func node(path: String) -> Node:
	return lvl.get_node(path)

# =================== 1-1 Bìa rừng ===================
func t_p1() -> bool:
	await set_night(false)
	await tp(26, 83)
	await move_to(31.3, 83)
	await static_echo()
	await jump_hold()
	await secs(0.9)
	say("on echo?")
	hold_dir(1, 0)
	await jump_hold()
	await secs(1.2)
	hold_dir(0, 0)
	return p.global_position.y > 4.5 and p.global_position.x > 32.5

func t_n1() -> bool:
	await tp(26, 83)
	await move_to(31.3, 83)
	hold_dir(1, 0)
	await jump_hold()
	await secs(1.2)
	hold_dir(0, 0)
	return p.global_position.y < 3.0

func _p2(use_echo: bool) -> void:
	await set_night(false)
	await tp(38, 81)
	hold_dir(1, 0)
	await wait_until(func(): return p.global_position.x >= 45.6, 3.0)
	await leap(true, use_echo)
	say("after first leap")
	if use_echo:
		await leap(true, false)
	await secs(0.5)
	hold_dir(0, 0)

func t_p2() -> bool:
	await _p2(true)
	return p.global_position.x > 60.5 and p.global_position.y > 4.5

func t_n2() -> bool:
	await _p2(false)
	await secs(1.5)
	return not (p.global_position.x > 60.5 and p.global_position.y > 4.5)

## In vị trí dơi / Echo mỗi 1/3 giây (chạy test kèm tham số thứ hai, ví dụ: -- p3 dbg)
func _monitor() -> void:
	for i in 60 * 14:
		if i % 20 == 0:
			var bats := get_nodes_in_group("enemy").filter(func(b): return b is EchoBat)
			var e = p.active_echo
			print("    mon f=%d foxy=%.1f bats=%s echo=%s" % [i, p.global_position.x, bats.map(func(b): return "%.1f/%.1f/%.1f" % [b.global_position.x, b.global_position.y, b.global_position.z]), ("%.1f,%.1f" % [e.global_position.x, e.global_position.z]) if e != null and is_instance_valid(e) and not e.is_queued_for_deletion() else "none"])
		await frames(1)

## Câu 3 (hẻm gió, thay Cầu Ánh trăng): ghi Echo động đi qua đá 1 → 4, Foxy nhảy theo bệ rễ, vừa đi vừa bắn dơi
func t_p3() -> bool:
	await set_night(false)
	await record_gorge_echo()
	if OS.get_cmdline_user_args().size() > 1: _monitor()
	await move_to(107.6, 81, 2.0)
	await face(1, 0)
	# Lái Foxy như người chơi: có dơi bay tới thì đứng bắn, bệ kế tiếp trồi lên thì nhảy sang
	var steps := [110.3, 115.9, 121.5, 127.1]
	var next := 0
	var shot_cd := 0
	for f in 60 * 20:
		if p.global_position.x > 132.5 and p.global_position.y > 4.5:
			break
		if p.global_position.y < 3.0:
			say("fell")
			return false
		shot_cd -= 1
		var idle: bool = p.is_on_floor() and String(p.fsm.current_state.name).to_lower() in ["idle", "run"]
		var bat_ahead := get_nodes_in_group("enemy").any(func(b): return b is EchoBat and not b._leaving and b.global_position.x > p.global_position.x and b.global_position.x < p.global_position.x + 11.0 and absf(b.global_position.z - p.global_position.z) < 1.0)
		if idle and bat_ahead and shot_cd <= 0:
			await tap("attack2")
			shot_cd = 24
			continue
		var next_up: bool = next >= steps.size() or node("S1_1_BiaRung/EchoGorge3/RootStep%d" % (next + 1)).is_up()
		if idle and next_up and not bat_ahead:
			var from_x: float = 107.6 if next == 0 else steps[next - 1] + 0.8
			await move_to(from_x, p.global_position.z, 0.6, 0.2)
			await frames(3)
			hold_dir(1, 0)
			if next < steps.size():
				await leap(false, false, 1, steps[next] - 0.2)
			else:
				await leap(true, false, 1, 134.0)
			hold_dir(0, 0)
			say("landed (target %d)" % (next + 1))
			if p.global_position.y > 4.5:
				next += 1
			continue
		await frames(1)
	await move_to(135, 81, 2.0)
	return p.global_position.x > 133 and p.global_position.y > 4.5

## Ghi Echo động: đứng ở đầu bắc cột đá, đi lần lượt qua 4 đá, mỗi đá dừng ~1 giây
func record_gorge_echo() -> void:
	await tp(106.9, 76.8)
	await tap("echo")
	for z in [77.6, 80.2, 82.8, 85.2]:
		await move_to(106.9, z, 2.0, 0.25)
		await secs(0.9)
	await tap("echo")
	await frames(2)
	say("echo recorded t=%d" % Time.get_ticks_msec())

## Chờ Foxy xong đòn bắn / chém (state Idle hoặc Run) rồi mới nhảy
func ready_to_jump() -> void:
	var ok := await wait_until(func(): return p.is_on_floor() and String(p.fsm.current_state.name).to_lower() in ["idle", "run"], 1.0)
	if not ok:
		say("not ready: state=%s floor=%s" % [p.fsm.current_state.name, p.is_on_floor()])
	await frames(4)

## Bắn (I) về phía đông khi có dơi bay tới gần trên làn hẻm vực (tối đa max_s giây)
func clear_bats(max_s := 1.5, reach := 16.0) -> void:
	await face(1, 0)
	for i in int(max_s * 60):
		var near := get_nodes_in_group("enemy").filter(func(b): return b is EchoBat and not b._leaving and b.global_position.x > p.global_position.x - 1.0 and b.global_position.x < p.global_position.x + reach)
		if near.is_empty():
			return
		if i % 12 == 0:
			await tap("attack2")
		await frames(1)

## Chờ điều kiện, trong lúc chờ quay mặt sang đông bắn (I) đều đặn
func wait_shooting(cond: Callable, max_s := 6.0) -> bool:
	for i in int(max_s * 60):
		if cond.call():
			return true
		var ahead := get_nodes_in_group("enemy").any(func(b): return b is EchoBat and b.global_position.x > p.global_position.x and b.global_position.x < p.global_position.x + 14.0)
		if ahead and i % 20 == 0:
			await face(1, 0)
			await tap("attack2")
		if i % 30 == 0 and OS.get_cmdline_user_args().size() > 1:
			var bats := get_nodes_in_group("enemy").filter(func(b): return b is EchoBat)
			say("t=%d bats=%s steps=%s" % [Time.get_ticks_msec(), bats.map(func(b): return "%.1f,%.1f,%.1f" % [b.global_position.x, b.global_position.y, b.global_position.z]), [1,2,3,4].map(func(k): return node("S1_1_BiaRung/EchoGorge3/RootStep%d" % k).is_up())])
		await frames(1)
	return false

## Dơi thật sự đe dọa: bỏ mặc thì dơi bay tới làm tan Echo (Foxy đứng tránh xa làn bay)
func t_n3bat() -> bool:
	await set_night(false)
	await record_gorge_echo()
	await move_to(104.6, 85.5, 2.0)
	var gone := await wait_until(func(): return p.active_echo == null or not is_instance_valid(p.active_echo) or p.active_echo.is_queued_for_deletion(), 14.0)
	say("echo destroyed by bats: %s" % gone)
	return gone

## Không có Echo động thì không qua được hẻm: (a) không Echo, (b) Echo tĩnh giữ đá 3, (c) bắc cầu bằng Echo trên không
func t_n3() -> bool:
	await set_night(false)
	var crossed := false
	# (a) chỉ nhảy + lướt
	await tp(105.5, 81)
	hold_dir(1, 0)
	await wait_until(func(): return p.global_position.x >= 107.6, 2.0)
	await leap(true, false)
	await secs(1.5)
	say("a")
	crossed = crossed or (p.global_position.x > 132 and p.global_position.y > 4.5)
	# (b) Echo tĩnh đứng trên đá 3 → bệ 3 trồi mãi; nhảy + lướt từ mép cột đá
	await tp(106.9, 82.8)
	await tap("echo")
	await frames(3)
	await tap("echo")
	await secs(1.0)
	await tp(105.5, 81)
	say("step3 up: %s" % node("S1_1_BiaRung/EchoGorge3/RootStep3").is_up())
	hold_dir(1, 0)
	await wait_until(func(): return p.global_position.x >= 107.6, 2.0)
	await leap(true, false)
	await leap(true, false)
	await secs(1.5)
	say("b")
	crossed = crossed or (p.global_position.x > 132 and p.global_position.y > 4.5)
	# (c) nhảy + lướt + Echo trên không + nhảy + lướt
	await tap("echo_cancel")
	await frames(3)
	await tp(105.5, 81)
	hold_dir(1, 0)
	await wait_until(func(): return p.global_position.x >= 107.6, 2.0)
	var echoes_before := get_nodes_in_group("echo").size()
	await leap(true, true)
	say("c after air echo leap, echoes=%d (before %d)" % [get_nodes_in_group("echo").size(), echoes_before])
	await leap(true, false)
	await secs(1.5)
	say("c")
	crossed = crossed or (p.global_position.x > 132 and p.global_position.y > 4.5)
	hold_dir(0, 0)
	return not crossed

func t_p4() -> bool:
	await set_night(false)
	await tp(136, 77)
	await move_to(136, 75.4)
	hold_dir(0, -1)
	await jump_hold(14)
	await move_to(136, 72.8, 1.5)
	await secs(0.5)
	say("on flower")
	await static_echo()
	await jump_hold(16)
	await secs(1.0)
	say("on echo")
	await set_night(true)
	say("night")
	hold_dir(0, -1)
	await jump_hold(16)
	await secs(0.8)
	hold_dir(0, 0)
	await secs(0.3)
	say("ledge?")
	hold_dir(0, -1)
	await jump_hold(16)
	await secs(1.0)
	hold_dir(0, 0)
	return p.global_position.y > 12.5 and p.global_position.z < 68.5

# =================== 1-2 Rừng sâu ===================
func t_p5() -> bool:
	await set_night(false)
	await tp(97.5, 59)
	await tap("echo")
	await move_to(131, 57.4, 7.0, 0.3, true)
	await frames(5)
	await tap("echo")
	say("recorded")
	await move_to(97.5, 61, 8.0, 0.3, true)
	var ok := await wait_until(func(): return node("S1_2_RungSau/Gate5").is_open, 12.0)
	say("gate open=%s" % ok)
	await move_to(91, 59, 3.0)
	return p.global_position.x < 92.5

func t_n5() -> bool:
	await tp(128, 57)
	await move_to(131, 57.4, 2)
	await move_to(91, 59, 6, 0.3, true)
	return p.global_position.x > 93

func _ring_b1_b2() -> void:
	await move_to(89.6, 51, 3)
	await face(1, 0)
	await tap("attack")

func t_p6() -> bool:
	await set_night(false)
	await tp(88, 54)
	await move_to(89.6, 51, 3)
	await face(1, 0)
	await tap("echo")
	await tap("attack")
	await move_to(72.6, 65, 4, 0.3, true)
	await face(-1, 0)
	await tap("attack")
	await secs(1.5)
	await tap("echo")
	say("recorded")
	await move_to(72.6, 67, 2)
	await move_to(89.4, 67, 5, 0.3, true)
	await move_to(89.6, 65, 2)
	await face(1, 0)
	var bp = node("S1_2_RungSau/BellPuzzle6")
	for b in bp._bells:
		b.rung.connect(func(x): print("    rung ", x.name, " t=", Time.get_ticks_msec(), " echo=", get_nodes_in_group("echo").size()))
	await wait_until(func(): return bp._progress >= 2, 15.0)
	await tap("attack")
	await secs(0.5)
	say("progress %d on=%s" % [bp._progress, bp.is_on])
	return bp.is_on

func t_n6() -> bool:
	await set_night(false)
	await tp(88, 54)
	await move_to(89.6, 51, 3)
	await face(1, 0)
	await tap("attack")
	await move_to(72.6, 65, 4, 0.3, true)
	await face(-1, 0)
	await tap("attack")
	await move_to(89.6, 65, 5, 0.3, true)
	await face(1, 0)
	await tap("attack")
	await secs(0.3)
	return not node("S1_2_RungSau/BellPuzzle6").is_on

func t_p7() -> bool:
	await set_night(false)
	var rabbit = node("S1_2_RungSau/Rabbit7")
	# đứng xa (ngoài tầm phát hiện), ghi Echo chạy lại gần thỏ rồi lướt đi xa về phía đông
	await tp(23, 64)
	await tap("echo")
	await move_to(28.5, 62.5, 2)
	await move_to(46, 64.5, 4, 0.4, true)
	await tap("echo")
	say("recorded, rabbit at %s" % rabbit.global_position)
	await move_to(46, 66.5, 2)
	await move_to(23, 66.5, 6, 0.3, true)
	await move_to(23, 64, 2)
	await wait_until(func(): return rabbit.global_position.distance_to(Vector3(31, 13, 59)) < 1.0, 8.0)
	# chờ thỏ rời khe đuổi Echo
	await wait_until(func(): return rabbit.global_position.x > 34.0, 12.0)
	say("rabbit lured to %s" % rabbit.global_position)
	await move_to(31, 61, 2, 0.4, true)
	await move_to(31, 54, 2)
	say("passed?")
	return p.global_position.z < 56 and p.global_position.y > 12.5

## Nhảy thẳng lên, giữ hướng ngang dx trong nx khung và hướng dọc dz trong nz khung đầu, rồi chờ chạm đất
func hop_steer(dx: int, dz: int, nx: int, nz: int, start := 0) -> void:
	Input.action_press("jump")
	for i in 120:
		hold_dir(dx if i >= start and i < start + nx else 0, dz if i >= start and i < start + nz else 0)
		if i == 14:
			Input.action_release("jump")
		await frames(1)
		if i > 8 and p.is_on_floor():
			break
	Input.action_release("jump")
	hold_dir(0, 0)
	await frames(4)

## Nhảy lên (giữ hướng dx, dz) rồi chờ chạm đất
func hop_to(dx: int, dz: int, frames_hold := 14) -> void:
	hold_dir(dx, dz)
	await jump_hold(frames_hold)
	await frames(8)
	await wait_until(func(): return p.is_on_floor(), 1.5)
	hold_dir(0, 0)
	await frames(4)

func t_p7b() -> bool:
	# Vách 8 m: ban đêm đặt Echo ở chân vách (dưới bậc lá trên cùng), ban ngày nhảy Echo → bậc thấp → bậc cao → đỉnh
	await set_night(true)
	await tp(30.45, 53)
	await move_to(30.45, 50.3, 2, 0.15)
	await static_echo()
	say("on echo at wall base")
	await set_night(false)
	await hop_steer(1, -1, 11, 12, 20)
	say("step 1 (y17)?")
	await move_to(31.5, 49.5, 0.5, 0.1)
	await hop_steer(-1, 0, 11, 0, 20)
	await move_to(30.45, 49.5, 0.5, 0.1)
	say("step 2 (y19)?")
	await hop_steer(0, -1, 0, 30)
	await move_to(30.6, 46.5, 1.5)
	say("top?")
	return p.global_position.y > 20.5 and p.global_position.z < 48.5 and p.get_node("Health").hp == 3

func t_n7b() -> bool:
	# Ban ngày không có Echo: nhảy từ ngoài thảm gai không bám được dây leo
	await set_night(false)
	await tp(31, 54)
	hold_dir(0, -1)
	await jump_hold(14)
	await secs(2.5)
	hold_dir(0, 0)
	return p.global_position.y < 20.0

# =================== 1-3 Suối sen ===================
func t_p8() -> bool:
	await set_night(false)
	await tp(19, 31)
	await tap("echo")
	await frames(20)
	await move_to(28, 34, 2.0)
	await tap("echo")
	say("recorded")
	await move_to(44.5, 37, 5, 0.3, true)
	await set_night(true)
	var ok := await wait_until(func(): return node("S1_3_SuoiSen/Gate8").is_open, 10.0)
	say("gate open=%s" % ok)
	await move_to(50, 37, 2)
	return p.global_position.x > 48.5

func t_n8() -> bool:
	await set_night(true)
	await tp(19, 33)
	await move_to(19, 31, 1)
	await move_to(50, 37, 5, 0.3, true)
	return p.global_position.x < 48.5

func t_p9() -> bool:
	await set_night(false)
	await tp(49, 37)
	await move_to(51.6, 37, 2)
	await face(1, 0)
	await tap("echo")
	await tap("attack")
	await move_to(46, 41, 1.5, 0.4, true)
	await secs(0.6)
	await tap("echo")
	say("recorded")
	await move_to(46, 42, 1)
	await move_to(76.5, 42, 6, 0.3, true)
	await move_to(76.5, 37, 2)
	var ok := await wait_until(func(): return node("S1_3_SuoiSen/Gate9").is_open, 10.0)
	say("gate open=%s" % ok)
	await move_to(81.2, 37, 2)
	return p.global_position.x > 80.5

func t_n9() -> bool:
	await set_night(false)
	await tp(49, 37)
	await move_to(51.6, 37, 2)
	await face(1, 0)
	await tap("attack")
	await move_to(51, 41, 1, 0.4)
	await move_to(81.2, 41, 5, 0.3, true)
	return p.global_position.x < 80.5

func t_p10() -> bool:
	await set_night(false)
	await tp(81, 37)
	for x in [88.0, 95.0, 102.0]:
		hold_dir(1, 0)
		await leap(x - p.global_position.x > 6.0, false, 1, x - 0.4)
		await secs(0.3)
		say("pad %s" % x)
	await move_to(102, 37, 1)
	await static_echo()
	await jump_hold(14)
	await secs(0.9)
	say("on echo over pad")
	await set_night(true)
	hold_dir(1, 0)
	await leap(true, false)
	await secs(0.3)
	hold_dir(0, 0)
	return p.global_position.x > 109 and p.global_position.y > 16.5

func t_n10() -> bool:
	await set_night(true)
	await tp(78, 37)
	await move_to(80.6, 37, 2)
	hold_dir(1, 0)
	await wait_until(func(): return p.global_position.x >= 81.6, 1.0)
	await leap(true, true)
	await leap(true, false)
	await secs(1.0)
	hold_dir(0, 0)
	return not (p.global_position.x > 109 and p.global_position.y > 16.5)

# =================== 1-4 Cổ thụ ===================
func t_p11() -> bool:
	await set_night(false)
	await tp(118, 10.4)
	await tap("echo")
	await move_to(97.4, 10.4, 5)
	await secs(2.0)
	await tap("echo")
	say("recorded")
	await move_to(97.4, 13, 1)
	await move_to(118, 13, 5, 0.3, true)
	await set_night(true)
	var echo = p.active_echo
	await wait_until(func(): return echo._frame_index < 3, 10.0)
	say("night; echo idx %d at %s" % [echo._frame_index, echo.global_position])
	for i in 900:
		if not is_instance_valid(echo) or echo.is_gone():
			say("echo gone!")
			break
		var tx: float = echo.global_position.x + 0.2
		hold_dir(sign(tx - p.global_position.x) if absf(tx - p.global_position.x) > 0.25 else 0, 0)
		await frames(1)
		if i % 30 == 0 or p.get_node("Health").hp < 3 and i % 3 == 0 and i < 200:
			say("follow echo %s vel=%s" % [echo.global_position, p.velocity])
		if p.global_position.x < 98.5:
			break
	await move_to(94.5, 13, 2)
	say("after corridor")
	return p.global_position.x < 96 and p.global_position.y > 20 and p.get_node("Health").hp >= 2

func t_n11() -> bool:
	await set_night(true)
	await tp(118, 13)
	await move_to(94.5, 13, 6, 0.3, true)
	return not (p.global_position.x < 96 and p.global_position.y > 20)

func t_p13() -> bool:
	await set_night(false)
	await tp(86.6, 8)
	await face(1, 0)
	await tap("echo")
	await tap("attack")
	await secs(2.4)
	await tap("attack")
	await frames(10)
	await tap("echo")
	say("recorded")
	await move_to(74.1, 21, 6, 0.3, true)
	say("wheel on=%s" % node("S1_4_CoThuGia/WaterWheel13").is_on)
	await secs(3.8)
	say("lift top?")
	hold_dir(-1, 0)
	await jump_hold(10)
	await secs(1.0)
	hold_dir(0, 0)
	return p.global_position.y > 26.5 and p.global_position.x < 72.5

func t_n13() -> bool:
	await set_night(true)
	await tp(86.6, 8)
	await face(1, 0)
	await tap("attack")
	await move_to(74.1, 21, 5, 0.3, true)
	await secs(3.5)
	hold_dir(-1, 0)
	await jump_hold(10)
	await secs(1.0)
	hold_dir(0, 0)
	return p.global_position.y < 26.5

func t_p12() -> bool:
	# Vách 6 m: nhảy, ở đỉnh cú nhảy tạo Echo dưới chân, đứng lên Echo rồi nhảy tiếp
	# (Echo động của nhóm không chở được Foxy nên câu này dùng Echo trên không)
	await set_night(false)
	await tp(54.1, 14)
	await face(-1, 0)
	Input.action_press("jump")
	for i in 60:
		await frames(1)
		if i == 14: Input.action_release("jump")
		if i > 4 and p.velocity.y <= 0.3:
			break
	await static_echo()
	await frames(6)
	say("on air echo")
	hold_dir(-1, 0)
	await jump_hold(16)
	await secs(1.2)
	hold_dir(0, 0)
	return p.global_position.y > 32.5 and p.global_position.x < 52.5

func t_n12() -> bool:
	await set_night(false)
	await tp(54.1, 14)
	await face(-1, 0)
	await static_echo()
	await move_to(55.7, 14, 1)
	hold_dir(-1, 0)
	await jump_hold(14)
	await secs(0.8)
	hold_dir(-1, 0)
	await jump_hold(16)
	await secs(1.2)
	hold_dir(0, 0)
	return p.global_position.y < 32.5

func t_boss() -> bool:
	await set_night(false)
	var boss = node("S1_B_Boss/ThornParasite")
	var c: Vector3 = boss.global_position
	await tp(c.x + 14, c.z)
	for k in 3:
		await move_to(c.x + 6.5, c.z - 4, 3)
		await static_echo()
		await move_to(c.x + 12, c.z + 2, 2)
		say("echo placed, echoes=%d" % get_nodes_in_group("echo").size())
		await wait_until(func(): return get_nodes_in_group("echo").size() == 0, 7.0)
		await move_to(c.x + 1.6, c.z, 2.5)
		await face(-1, 0)
		await tap("attack")
		say("hit %d phase=%d hp=%d" % [k, boss.phase, boss.hp])
		await move_to(c.x + 14, c.z, 3)
	if boss.phase != 2:
		return false
	# Pha 2 (ban đêm boss ngủ, vành gai mọc): từ ngoài vành gai nhảy vào, tạo Echo dưới chân trên không,
	# đứng trên Echo rồi nhảy tiếp vào vùng an toàn sát lõi.
	await set_night(true)
	await tp(c.x + 12, c.z)
	await move_to(c.x + 9.2, c.z, 2)
	hold_dir(-1, 0)
	Input.action_press("jump")
	var made := false
	for i in 80:
		await frames(1)
		if i == 14: Input.action_release("jump")
		if not made and p.global_position.x <= c.x + 6.0:
			made = true
			hold_dir(0, 0)
			await static_echo()
		if i > 10 and p.is_on_floor(): break
	hold_dir(0, 0)
	await frames(5)
	say("on echo in ring")
	hold_dir(-1, 0)
	await jump_hold(14)
	await move_to(c.x + 1.8, c.z, 1.2)
	await secs(0.3)
	for k in 6:
		if boss.hp <= 0 or boss._dead:
			break
		await face(-1, 0)
		await tap("attack")
		await secs(0.4)
		say("p2 boss hp=%d open=%s" % [boss.hp, boss._core_open()])
	await secs(1.5)
	var done := [false]
	lvl.level_completed.connect(func(): done[0] = true)
	await move_to(c.x + 1.5, c.z + 1.5, 2)
	await move_to(c.x, c.z + 2.5, 2)
	await secs(1.0)
	done[0] = done[0] or node("S1_B_Boss/LifeCore_Goal")._done
	say("boss dead=%s done=%s" % [boss._dead, done[0]])
	return boss._dead and done[0]

# =================== Vật thể / quái mới ===================
func t_vine() -> bool:
	# dây leo tập: chặt bụi gai, nhảy theo bậc lá lên hốc, nhặt hạt mầm 1
	await set_night(false)
	await tp(9, 81)
	await move_to(9, 80.0, 2)
	await face(0, -1)
	await tap("attack")
	await secs(0.5)
	var br = node("S1_1_BiaRung/BrambleTutorial")
	say("bramble cut=%s" % br.is_cut())
	await move_to(8.45, 79.0, 2, 0.15)
	await hop_to(0, -1, 14)
	say("on step?")
	await hop_to(0, -1, 16)
	say("on top?")
	await move_to(9, 72, 3)
	await secs(0.5)
	say("seed taken? %s" % node("S1_1_BiaRung/Seed1")._taken)
	return br.is_cut() and p.global_position.y > 4.5 and node("S1_1_BiaRung/Seed1")._taken

func t_vine_night() -> bool:
	# ban đêm dây leo cuộn lại, không có bậc lá
	await set_night(true)
	await tp(9, 81)
	await move_to(9, 80.0, 2)
	await face(0, -1)
	await tap("attack")
	await move_to(8.45, 79.0, 2, 0.15)
	await hop_to(0, -1, 14)
	await hop_to(0, -1, 16)
	return p.global_position.y < 2.0

func t_thorn() -> bool:
	# Dây gai ban ngày làm mất máu, ban đêm thì không
	await set_night(false)
	await tp(31, 54)
	await move_to(31, 49.6, 1.5)
	await secs(0.3)
	var hurt_day: bool = p.get_node("Health").hp < 3
	await set_night(true)
	await tp(31, 54)
	await move_to(31, 49.6, 1.5)
	await secs(0.3)
	say("day hurt=%s" % hurt_day)
	return hurt_day and p.get_node("Health").hp == 3

func t_spider() -> bool:
	await set_night(false)
	var sp = node("S1_2_RungSau/Spider1")
	await tp(66, 62)
	await move_to(56, 62, 3)
	say("after spider")
	return p.get_node("Health").hp < 3 or not sp.is_up()

func t_logs() -> bool:
	await set_night(false)
	var lg = node("S1_3_SuoiSen/RollingLogs")
	await secs(3.0)
	say("logs=%d" % lg.log_count())
	await tp(128, 30)
	await move_to(128, 20, 4)
	say("after stairs")
	return lg.log_count() >= 0 and p.global_position.y > 18

func t_spore() -> bool:
	await set_night(false)
	var sp = node("S1_3_SuoiSen/Spore1")
	await tp(117, 36)
	await wait_until(func(): return sp.is_puffing(), 5.0)
	await move_to(117, 33.5, 1)
	await secs(0.3)
	return p.get_node("Health").hp < 3

func t_bounce() -> bool:
	await set_night(true)
	await tp(58, 66)
	await move_to(58, 63.4, 2)
	hold_dir(0, -1)
	await jump_hold(10)
	await secs(1.6)
	hold_dir(0, 0)
	await secs(0.5)
	say("seed3 taken? %s" % node("S1_2_RungSau/Seed3")._taken)
	return p.global_position.y > 16.5

func t_boulder() -> bool:
	await set_night(false)
	var b = node("S1_3_SuoiSen/Boulder")
	var gate = node("S1_3_SuoiSen/GateSeed4")
	await tp(61, 33)
	for k in 4:
		var bx: float = b.global_position.x
		await move_to(bx - 1.5, 33, 2)
		await face(1, 0)
		await tap("attack")
		await secs(0.6)
		say("boulder at %s" % b.global_position)
	await secs(0.3)
	return gate.is_open

func t_n_stack() -> bool:
	# Echo tĩnh dưới đất + Echo trên không chồng lên nhau không vượt được vách 8 m (câu 7b, ban đêm không có bậc lá)
	await set_night(true)
	await tp(31.6, 53)
	await move_to(31.6, 50.3, 2, 0.15)
	await static_echo()
	await frames(10)
	say("after ground echo ready=%s floor=%s onecho=%s echo=%s" % [p.air_echo_ready, p.is_on_floor(), p._standing_on_echo(), p.active_echo.global_position if p.active_echo else null])
	Input.action_press("jump")
	for i in 60:
		await frames(1)
		if i == 14: Input.action_release("jump")
		if i > 4 and p.velocity.y <= 0.3:
			break
	say("apex ready=%s" % p.air_echo_ready)
	await static_echo()
	await frames(6)
	say("on air echo")
	hold_dir(0, -1)
	await jump_hold(16)
	await secs(1.2)
	hold_dir(0, 0)
	return p.global_position.y < 20.5

func t_mech() -> bool:
	# R hủy Echo, ghi tối đa 8 s, lướt (dash), J chém gây sát thương HurtArea và bắn đạn
	await set_night(false)
	await tp(26, 83)
	var ok := true
	await static_echo()
	var had: bool = is_instance_valid(p.active_echo)
	await tap("echo_cancel")
	await frames(3)
	var cancelled: bool = p.active_echo == null or not is_instance_valid(p.active_echo)
	say("R cancel: had=%s cancelled=%s" % [had, cancelled])
	ok = ok and had and cancelled
	await tap("echo")
	await secs(9.0)
	say("record cap: recording=%s echo=%s" % [p.is_recording_echo, p.active_echo])
	ok = ok and not p.is_recording_echo and is_instance_valid(p.active_echo)
	await tap("echo_cancel")
	await tap("echo")
	await secs(0.5)
	await tap("echo_cancel")
	await frames(3)
	say("cancel recording: recording=%s echo=%s" % [p.is_recording_echo, p.active_echo])
	ok = ok and not p.is_recording_echo and (p.active_echo == null or not is_instance_valid(p.active_echo))
	await tp(26, 83)
	await face(1, 0)
	var x0 := p.global_position.x
	await tap("dash")
	await secs(0.4)
	say("dash dx=%.2f" % (p.global_position.x - x0))
	ok = ok and p.global_position.x - x0 > 3.5
	return ok

