extends SceneTree
## Map Rừng đêm: cây chặt P2 (3 nhát → cầu đi bộ qua được, không cần nhảy) + bác thợ rèn gọi Foxy trao Bí kíp (không đi lướt qua được).
## Chạy: godot --headless --fixed-fps 60 --path . --script res://tests/forest_night_camp_autotest.gd
## Có cửa sổ + `-- --shots=<thư mục>` thì chụp ảnh.

var fails := 0
var lvl: Node3D
var p: CharacterBody3D
var shots := ""
var only := ""


func check(ok: bool, msg: String) -> void:
	print(("  OK   " if ok else "  FAIL ") + msg)
	if not ok:
		fails += 1


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func shot(n: String) -> void:
	if shots == "":
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [shots, n])


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			shots = a.trim_prefix("--shots=")
		elif a.begins_with("--only="):     # tree | smith
			only = a.trim_prefix("--only=")
	_run.call_deferred()


func press(a: String, on: bool) -> void:
	if on:
		Input.action_press(a)
	else:
		Input.action_release(a)


func put(x: float, z: float) -> void:
	p.global_position = Vector3(x, 1.1, z)
	p.velocity = Vector3.ZERO


func tap() -> void:
	for on: bool in [true, false]:
		var ev := InputEventAction.new()
		ev.action = "interact"
		ev.pressed = on
		Input.parse_input_event(ev)
		for i in 3:
			await process_frame


func _run() -> void:
	var sm := root.get_node("SaveManager")
	var saved: Array = (sm.call("get_value", "progress_world", "cleared_nodes", []) as Array).duplicate()
	var book: Variant = sm.call("get_value", "progress", "skill_book", null)
	sm.call("set_value", "progress_world", "cleared_nodes", [])
	sm.call("set_value", "progress", "skill_book", null)
	lvl = load("res://levels/forest/forest_night.tscn").instantiate()
	root.add_child(lvl)
	current_scene = lvl
	p = lvl.get_node("Player")
	for e in get_nodes_in_group("enemy"):
		e.process_mode = Node.PROCESS_MODE_DISABLED
		(e as Node3D).visible = false
	await frames(20)
	if only != "smith":
		await _tree()
	if only != "tree":
		await _smith()
	sm.call("set_value", "progress_world", "cleared_nodes", saved)
	sm.call("set_value", "progress", "skill_book", book)
	print("DONE fails=%d" % fails)
	quit(1 if fails > 0 else 0)


func _tree() -> void:
	var t: Node3D = lvl.find_child("FellTree_P2", true, false)
	put(t.global_position.x + 3, 108)
	await frames(40)
	await shot("a1")
	put(t.global_position.x + 0.3, 105.6)
	p.call("face_direction", Vector3(0, 0, -1), true)
	press("up", true)
	await frames(40)
	press("up", false)
	print("  chạm gốc cây ở z=%.2f y=%.2f (cây z=%.1f)" % [p.global_position.z, p.global_position.y, t.global_position.z])
	check(p.global_position.z > t.global_position.z, "cây đứng thì chắn lối lên suối")
	await frames(20)
	await shot("a2")
	for i in 3:
		p.call("face_direction", Vector3(0, 0, -1), true)
		p.call("strike_objects")
		await frames(4)
		if i == 0:
			await shot("a3")
		await frames(26)
	check(t.get("_done") == true, "chém tại chỗ 3 nhát thì cây đổ")
	await frames(14)
	await shot("a4")
	await frames(90)
	await shot("a5")
	put(t.global_position.x, 107)
	await frames(10)
	p.call("face_direction", Vector3(0, 0, -1), true)
	press("up", true)
	var minz := 999.0
	var top := 0.0
	for i in 260:
		await physics_frame
		minz = minf(minz, p.global_position.z)
		top = maxf(top, p.global_position.y)
		if i == 75:
			await shot("a6")
		if p.global_position.z < 90.0:
			break
	press("up", false)
	check(minz < 91.5 and top < 2.6, "đi bộ thẳng qua cầu, không nhảy (tới z=%.1f, cao nhất y=%.2f)" % [minz, top])
	put(t.global_position.x, 91.5)
	await frames(10)
	press("down", true)
	var maxz := 0.0
	for i in 260:
		await physics_frame
		maxz = maxf(maxz, p.global_position.z)
		if maxz > 106.0:
			break
	press("down", false)
	check(maxz > 105.5, "đi ngược về được (z=%.1f)" % maxz)


func _smith() -> void:
	var sm := root.get_node("SaveManager")
	check(lvl.find_child("Smith", true, false) != null and lvl.find_child("Blacksmith_NPC", true, false) == null, "bác lửng thay hình tạm")
	check(lvl.find_child("*quirrel*", true, false) == null, "không còn sóc trong map đêm")
	var s: Node3D = lvl.find_child("Smith", true, false)
	# đi lướt qua trại theo nhiều hàng: sát mép bắc, giữa, sát mép nam – hàng nào cũng phải được trao trước cửa Rừng nấm
	p.set("camera_focus_enabled", false)
	for z: float in ([] if shots != "" else [82.0, 86.0, 91.0, 96.0, 101.5]):   # chụp ảnh thì bỏ qua (vẽ phần mềm rất chậm)
		sm.call("set_value", "progress", "skill_book", null)
		s.set("_busy_id", "")
		put(70, 74)
		await frames(10)
		var got := -1.0
		# chạy + lướt thật, bám các điểm mốc: cửa tây trại → hàng z → cửa Rừng nấm
		for m: Vector2 in [Vector2(78, 84), Vector2(82, z), Vector2(97, z), Vector2(104, 94.5)]:
			for i in 240:
				var d := m - Vector2(p.global_position.x, p.global_position.z)
				if d.length() < 1.2 or got > 0.0:
					break
				press("right", d.x > 0.5)
				press("left", d.x < -0.5)
				press("down", d.y > 0.5)
				press("up", d.y < -0.5)
				press("dash", i % 40 < 2)
				await physics_frame
				if sm.call("get_value", "progress", "skill_book", false) == true:
					got = p.global_position.x
		for a in ["right", "left", "up", "down", "dash"]:
			press(a, false)
		check(got > 0.0 and got < 103.0, "đi dọc z=%.0f: nhận Bí kíp ở x=%.1f (cửa Rừng nấm x 103)" % [z, got])
	# lời thoại thật + camera
	for id in ["forest.guide_move", "forest.guide_jump_log", "forest.guide_attack", "forest.guide_dash"]:   # đã học ở đầu map
		sm.call("set_value", "dialogue", id, true)
	set_meta("dialogue_test", true)
	sm.call("set_value", "progress", "skill_book", null)
	p.set("camera_focus_enabled", true)
	s.set("_busy_id", "")
	put(70, 74)
	await frames(200)
	var box: Node = root.get_node_or_null("DialogueBox")
	for i in 60:
		if box and box.call("is_open"):
			await tap()
			box = root.get_node_or_null("DialogueBox")
		await process_frame
	put(82, 87)
	var opened := false
	for i in 400:
		await process_frame
		box = root.get_node_or_null("DialogueBox")
		if box and box.call("is_open"):
			opened = true
			break
	var cam: Node3D = p.get("camera_pivot")
	check(opened, "vào trại là lời thoại tự mở (Foxy cách bác %.1f m)" % p.global_position.distance_to(s.global_position))
	check(cam.global_position.distance_to(s.global_position) < 3.0, "camera đang ở chỗ bác lúc nói (%.1f m)" % cam.global_position.distance_to(s.global_position))
	check(sm.call("get_value", "progress", "skill_book", false) != true, "chưa nói xong thì chưa trao")
	for i in 30:
		await process_frame
	await shot("b1")
	for i in 60:
		box = root.get_node_or_null("DialogueBox")
		if box == null or not box.call("is_open"):
			break
		await tap()
		for k in 6:
			await process_frame
	for i in 30:
		await process_frame
	check(sm.call("get_value", "progress", "skill_book", false) == true, "nói xong thì có Bí kíp")
	for i in 260:
		await process_frame
		if root.get_node_or_null("TutorialOverlay") and root.get_node("TutorialOverlay").get("visible") == true and p.get("cinematic_lock") != true:
			break
	check(p.get("cinematic_lock") != true and cam.global_position.distance_to(p.global_position) < 3.0, "camera trả về Foxy, đi tiếp được")
	await shot("b2")
	remove_meta("dialogue_test")
	paused = false
	put(91, 92)
	await frames(60)
	await shot("b3")
