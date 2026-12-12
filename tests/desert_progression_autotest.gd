extends SceneTree

## Tuyến chính map Sa mạc (bản "lửa + ray", 12/2026): chỉ còn 2 cơ chế – thổi lửa bằng Quạt (WindFlameBrazier) và
## đẩy bóng trên ray (RailPuzzleController) – độ khó tăng dần, lần gặp đầu có câu dạy (MechanicLesson), lần sau không.
## Kiểm: cổng Làng mở sẵn, không cát lún, tường đổ nát chặn nhảy tắt; cầu Sông Nam đi được ngay (không đài lửa,
## rương không khóa); Con Cát "Ray 0" (dạy, giải → rương bạc); đền Tháp Canh "Lửa 1" (lần đầu gặp lửa: dạy, Kiếm không
## thổi được, 3 đài theo thứ tự → cổng);
## Lòng chảo – bàn ray gộp 2 trụ 2 đích: bệ phụ → rương bạc; đích chính → cầu Sông Bắc + cửa Hang Bắc + hàng đuốc + đài nguồn Nghi thức; Nghi thức Đài Lửa Gió
## → cửa hang; bậc Tiền đền "Lửa 2" (4 đài); 2 hố Kim Tự Tháp tuần tự (hố Nam khóa tới khi xong hố Bắc, cầu nguội
## cần thổi lửa); sông không nhảy Quạt qua được.
## Chạy: godot --headless --fixed-fps 60 --path . --script res://tests/desert_progression_autotest.gd

const SCENE := "res://levels/desert/desert.tscn"
var lv: Node3D
var p: CharacterBody3D
var _fails := 0
var _msgs: Array[String] = []


func check(n: String, ok: bool, extra := "") -> void:
	print("CHECK %s %s %s" % [n, "PASS" if ok else "FAIL", extra])
	if not ok:
		_fails += 1


func _initialize() -> void:
	_run.call_deferred()


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func node(path: String) -> Node:
	return lv.get_node_or_null(path)


func flash_message(text: String, _t := 0.0) -> void:
	_msgs.append(text)


func put(x: float, y: float, z: float) -> void:
	p.global_position = Vector3(x, y, z)
	p.velocity = Vector3.ZERO
	await frames(4)


## Đi bộ (đặt vận tốc) tới điểm (x, z) trong tối đa `sec` giây
func walk(x: float, z: float, sec := 4.0, speed := 6.0) -> void:
	for i in int(sec * 60):
		var d := Vector3(x - p.global_position.x, 0, z - p.global_position.z)
		if d.length() < 0.4:
			break
		var v := d.normalized() * speed
		p.velocity.x = v.x
		p.velocity.z = v.z
		await physics_frame
	p.velocity.x = 0
	p.velocity.z = 0


func _run() -> void:
	var sm := root.get_node_or_null("SaveManager")
	if sm:
		sm.call("set_value", "progress_world", "cleared_nodes", null)
		sm.call("set_value", "progress_world", "node_states", null)
		if sm.has_method("clear_section"):
			sm.call("clear_section", "lessons")
	lv = (load(SCENE) as PackedScene).instantiate()
	root.add_child(lv)
	await frames(20)
	p = get_first_node_in_group("player") as CharacterBody3D
	p.set("camera_focus_enabled", false)
	var hud_spy := HudSpy.new()
	hud_spy.owner_test = self
	lv.add_child(hud_spy)
	var prog := node("Gameplay/Progression")
	check("progression_nodes", prog != null and prog.get_node_or_null("SunSeal_CanyonBasin") == null and prog.get_node_or_null("SunMirror_Sky") == null and prog.get_node_or_null("Gate_WatchtowerBasin") != null and prog.get_node_or_null("Gate_TempleDescent") != null)
	var g_tower := prog.get_node("Gate_WatchtowerBasin")
	var g4 := prog.get_node("Gate_TempleDescent")
	check("gates_closed_at_start", not bool(g_tower.get("is_open")) and not bool(g4.get("is_open")))
	check("removed_mechanics", node("Gameplay/MainPuzzles/Cluster4_NorthDamAndFalls/AqueductGunPuzzle") == null and node("Gameplay/MainPuzzles/Cluster4_NorthDamAndFalls/BasinGuideTour") == null and lv.find_children("*Sokoban*", "", true, false).is_empty())

	# ---- 1. Cổng Làng mở sẵn, không cát lún, tường đổ nát chặn nhảy tắt
	check("village_no_arena", node("Gameplay/Arenas/Arena07_AoLangNorth") == null and node("Gameplay/Arenas/Chest_AoLangArena") == null)
	await put(-71.0, 3.3, 36.0)
	await walk(-58.0, 36.0, 4.0)
	check("village_gate_open_at_start", p.global_position.x > -60.0, "x=%.1f" % p.global_position.x)
	var pits := lv.find_children("*", "Node3D", true, false).filter(func(n): return n.get_script() != null and String(n.get_script().resource_path).ends_with("quicksand_pit.gd"))
	check("no_quicksand", pits.is_empty(), "n=%d" % pits.size())
	# ---- 2. Sông Nam: cầu thường đi được ngay, không còn đài lửa / bài dạy, rương bờ Nam không phong ấn
	var c3 := "Gameplay/MainPuzzles/Cluster3_SongNam/"
	check("songnam_no_fire", node(c3 + "SongNamFire_Source") == null and node(c3 + "SongNamFire_Bridge") == null and node(c3 + "Lesson_SongNam_Fire") == null)
	check("songnam_chest_open", not bool(node(c3 + "Chest_SongNam").get("is_locked")))
	check("no_shortcut_path", lv.find_children("P_Crossroads_BridgeWest*", "", true, false).is_empty())
	await put(-24.0, 3.3, 39.0)
	await walk(-24.0, 65.0, 6.0)
	check("songnam_bridge_walkable", p.global_position.z > 60.0 and p.global_position.y > 2.0, "pos=%s" % p.global_position)
	var n0 := 0

	# ---- 3. Con Cát "Ray 0": câu dạy ray, giải → rương mở khóa
	var ct := "Gameplay/MainPuzzles/Cluster2_ConCat/ConCatTerracePuzzle/"
	var concat := node(ct + "ConCatRail")
	var chest_ct := node(ct + "ConCatPuzzleChest")
	n0 = _msgs.size()
	await put(-36.0, 5.4, 23.0)
	await frames(30)
	check("rail_lesson_shown", bool(node(ct + "Lesson_ConCat_Rail").get("active")) and _msgs.slice(n0).any(func(m): return m.contains("quả cầu")), str(_msgs.slice(n0)))
	check("concat_chest_locked", bool(chest_ct.get("is_locked")))
	await solve(concat)
	check("concat_chest_unlocked", not bool(chest_ct.get("is_locked")))

	# ---- 3b. Tường đổ nát chặn nhảy tắt
	await put(-28.0, 9.4, 0.0)
	await walk(-28.0, -10.0, 3.0)
	check("terrace_north_wall", p.global_position.z > -4.6 and p.global_position.y > 8.0, "pos=%s" % p.global_position)
	await put(-12.0, 9.4, -3.5)
	await walk(-4.0, -3.5, 3.0)
	check("terrace_river_wall", p.global_position.x < -9.6 and p.global_position.y > 8.0, "pos=%s" % p.global_position)
	await put(-52.0, 9.4, 1.0)
	await walk(-52.0, -12.0, 3.0)
	check("basin_rim_wall", p.global_position.z > -3.5 and p.global_position.y > 8.0, "pos=%s" % p.global_position)


	# ---- 4. Đền Tháp Canh "Lửa 1": cổng chặn hẻm; lần đầu gặp lửa → dạy; 3 đài nối nhau → cổng mở → xuống Lòng chảo
	await put(-22.0, 9.4, -1.5)
	await walk(-22.0, -10.0, 3.0)
	check("canyon_blocked", p.global_position.z > -4.2 and p.global_position.y > 8.0, "pos=%s" % p.global_position)
	n0 = _msgs.size()
	await put(-27.33, 9.4, 7.2)
	await frames(30)
	check("fire_lesson_at_tower", not MechanicLesson.learned(&"fire") and bool(prog.get_node("Lesson_Tower_Fire").get("active")) and _msgs.any(func(m): return m.contains("Quạt (phím 2)")))
	var tf := [prog.get_node("TowerFire_Source"), prog.get_node("TowerFire_Relay"), prog.get_node("TowerFire_Gate")]
	p.call("switch_weapon", &"Sword")
	tf[0].call("on_tail_hit", p, false)
	await frames(20)
	check("sword_cant_blow_fire", not bool(tf[1].get("is_on")))
	await fan(tf[1], tf[2])
	await frames(20)
	check("tower_chain_needs_order", not bool(tf[2].get("is_on")))
	await fan(tf[0], tf[1])
	await fan(tf[1], tf[2])
	await frames(200)
	check("fire_lesson_learned", MechanicLesson.learned(&"fire") and not bool(prog.get_node("Lesson_Tower_Fire").get("active")))
	check("tower_gate_opens", bool(g_tower.get("is_open")) and _msgs.any(func(m): return m.contains("Lòng chảo")), str(_msgs.slice(-2)))
	await put(-22.0, 9.4, -1.5)
	await walk(-22.0, -7.0, 2.0)
	await walk(-22.0, -13.5, 2.5)
	await walk(-19.5, -16.0, 2.0)
	check("canyon_pass", p.global_position.z < -12.0 and p.global_position.y > 3.0, "pos=%s" % p.global_position)

	# ---- 5. Lòng chảo – bàn ray gộp (2 trụ, 2 đích): bệ phụ Tây → rương bạc; đích chính Đông → cầu Sông Bắc nổi
	#        + cửa Hang Bắc mở + hàng đuốc + đài nguồn Nghi thức cháy
	var c4 := "Gameplay/MainPuzzles/Cluster4_NorthDamAndFalls/"
	var basin := node(c4 + "BasinRail")
	var bridge := node("Bridges/Bridge_SongBac_Upper")
	var rb: Array = []
	for nm in ["RitualBrazier_Source", "RitualBrazier_2", "RitualBrazier_3", "RitualBrazier_4"]:
		rb.append(node("Gameplay/Arenas/" + nm))
	check("bridge_down_at_start", not bool(bridge.get("is_raised")))
	check("ritual_source_cold_before_basin", rb[0] != null and not bool(rb[0].get("is_on")))
	var cave_gate := node(c4 + "NorthCave/NorthCaveGate")
	check("cave_gate_closed", not bool(cave_gate.get("is_open")))
	check("basin_merged_board", node(c4 + "NorthCave/CaveRail") == null and basin.get_node_or_null("RailSwitch2") != null and basin.get_node_or_null("SideGoal_1") != null)
	await put(-64.5, 1.3, -53.0)
	await frames(30)
	check("basin_no_lesson_rerun", not bool(node(c4 + "Lesson_Basin_Rail").get("active")))
	var bchest := node(c4 + "Chest_BasinRail")
	check("basin_chest_locked", bool(bchest.get("is_locked")))
	basin.get_node("SideGoal_1").call("activate")
	await frames(30)
	check("basin_chest_by_side_goal", not bool(bchest.get("is_locked")) and not bool(bridge.get("is_raised")))
	await solve(basin)
	await frames(90)
	check("north_bridge_raised_announced", bool(bridge.get("is_raised")) and _msgs.any(func(m): return m.contains("Cầu Sông Bắc đã nổi")), str(_msgs.slice(-2)))
	var trail := node("Gameplay/Wayfinding/BasinExitTorchTrail")
	var lit_n := 0
	if trail:
		for c in trail.get_children():
			if c.get("is_lit") == true:
				lit_n += 1
	check("exit_trail_lit", lit_n >= 4, "lit=%d" % lit_n)
	check("cave_gate_open_with_basin", bool(cave_gate.get("is_open")) and _msgs.any(func(m): return m.contains("Hang Bắc")))
	check("ritual_source_lit_after_basin", bool(rb[0].get("is_on")))

	# ---- 6. Nghi thức Đài Lửa Gió (phụ): thổi sang đài 2 → đợt quái; còn quái thì không truyền tiếp; đủ 4 đài → rương
	var rit := node("Gameplay/Arenas/BasinFireRitual")
	p.call("switch_weapon", &"Fan")
	await put(-69.5, 1.3, -24.0)
	rb[0].call("on_tail_hit", p, false)
	await frames(20)
	var fc0 := node("Gameplay/Arenas/Chest_FireRitualFight")
	check("ritual_fight_chest_locked", fc0 != null and bool(fc0.get("is_locked")))
	check("ritual_wave1_spawned", bool(rb[1].get("is_on")) and int(rit.call("remaining")) > 0 and bool(rit.get("running")), "rem=%d" % int(rit.call("remaining")))
	rb[1].call("on_tail_hit", p, false)
	await frames(20)
	check("ritual_locked_while_enemies", not bool(rb[2].get("is_on")) and _msgs.any(func(m): return m.contains("hạ hết quái")))
	for wi in 3:
		var wave_node := rit.get_node("Wave%d" % (wi + 1))
		for e in wave_node.get_children():
			if e.has_method("is_dead") and not bool(e.call("is_dead")):
				e.call("_die", Vector3.FORWARD)
		await frames(150)
		if wi < 2:
			rb[wi + 1].call("on_tail_hit", p, false)
			await frames(20)
	check("ritual_done", bool(rit.get("is_on")) and rb.all(func(b): return bool(b.get("is_on"))), "lit=%s" % str(rb.map(func(b): return b.get("is_on"))))
	var rchest := node("Gameplay/Arenas/Chest_FireRitual")
	check("ritual_chest_unlocked", rchest != null and not bool(rchest.get("is_locked")))
	var fchest := node("Gameplay/Arenas/Chest_FireRitualFight")
	check("ritual_fight_chest_unlocked", fchest != null and not bool(fchest.get("is_locked")) and fchest.global_position.distance_to(rit.global_position) < 9.0)

	# ---- 8. Bậc xuống Tiền đền "Lửa 2": tường dọc mép thềm, cổng chặn; 4 đài theo thứ tự → cổng mở (không cần Đấu trường 04)
	check("arena12_removed", node("Gameplay/Arenas/Arena12_ThacNuocDen") == null)
	await put(0.0, 9.4, -38.0)
	await walk(0.0, -26.0, 3.0)
	check("temple_terrace_wall", p.global_position.z < -34.6 and p.global_position.y > 8.0, "pos=%s" % p.global_position)
	await put(13.0, 9.4, -36.0)
	await walk(13.0, -24.0, 3.0)
	check("temple_descent_blocked", p.global_position.z < -30.0, "z=%.1f" % p.global_position.z)
	var tp := [prog.get_node("TempleFire_Source"), prog.get_node("TempleFire_2"), prog.get_node("TempleFire_3"), prog.get_node("TempleFire_Gate")]
	for i in 3:
		await fan(tp[i], tp[i + 1])
	await frames(120)
	check("temple_chain_lit", tp.all(func(b): return bool(b.get("is_on"))))
	check("temple_gate_opens", bool(g4.get("is_open")) and _msgs.any(func(m): return m.contains("Tiền đền")))

	# ---- 9. Kim Tự Tháp: 2 hàng đuốc, hố Nam khóa tới khi xong hố Bắc, cầu hố Nam nguội → thổi lửa mới lăn
	var guide := node("Gameplay/Quizzes/PyramidQuizGuide")
	var t1 := node("Gameplay/Quizzes/QuizTorchTrail_1")
	var q1 := node("Gameplay/Quizzes/Quiz1")
	var q2 := node("Gameplay/Quizzes/Quiz2")
	var q2_fire := node("Gameplay/Quizzes/Quiz2_FireBrazier")
	var ball2 := q2.get_node_or_null("PuzzleBall")
	check("quiz_trails", guide != null and t1 != null and t1.get_child_count() >= 4 and not bool(t1.get_child(0).get("is_lit")))
	await put(104.0, 7.3, -4.0)
	var seen_wave := false
	for i in 90:
		await physics_frame
		for c in t1.get_children():
			if bool(c.get("is_lit")):
				seen_wave = true
	check("door_wave_runs", seen_wave)
	check("quiz2_cold_and_unlit", ball2 != null and bool(ball2.get("cold")) and not bool(q2_fire.get("is_on")))
	n0 = _msgs.size()
	await put(74.0, 6.1, 20.0)
	await frames(30)
	check("quiz2_locked_message", _msgs.slice(n0).any(func(m): return m.contains("phía Bắc")), str(_msgs.slice(n0)))
	await solve(q1)
	await frames(30)
	var all_lit := true
	for c in t1.get_children():
		all_lit = all_lit and bool(c.get("is_lit"))
	check("solved_trail_lit", all_lit)
	check("quiz2_brazier_lit_after_q1", bool(q2_fire.get("is_on")))
	p.call("switch_weapon", &"Fan")
	q2_fire.call("on_tail_hit", p, false)
	await frames(20)
	check("quiz2_ball_warmed", ball2 != null and not bool(ball2.get("cold")))

	# ---- 6. Sông 14 m: cầm Quạt + chạy nhanh (sprint) + nhảy + lướt trên không ở đỉnh (bay xa nhất ~10,8 m trên nền
	#      phẳng) vẫn rơi xuống Sông Nam (đoạn thẳng, mép bờ Bắc z ~48, bờ Nam z ~62)
	p.call("switch_weapon", &"Fan")
	await put(-45.0, 3.3, 36.5)
	Input.action_press("down")
	await frames(20)
	Input.action_press("dash")
	await physics_frame
	Input.action_release("dash")
	var jumped := false
	var rose := false
	var dashed := false
	var max_z := 0.0
	var bank_y := p.global_position.y
	for i in 300:
		await physics_frame
		# tầm bay = vị trí z lúc còn cao hơn mặt bờ (rơi thấp hơn mặt bờ là đã xuống lòng sông)
		if p.global_position.y >= bank_y - 0.3:
			max_z = maxf(max_z, p.global_position.z)
		if not jumped and p.global_position.z >= 47.2:
			Input.action_press("jump")
			jumped = true
		if jumped and p.velocity.y > 2.0:
			rose = true
		if rose and not dashed and p.velocity.y < 0.5:
			Input.action_release("jump")
			Input.action_press("dash")
			dashed = true
		elif dashed:
			Input.action_release("dash")
		if rose and p.is_on_floor():
			break
	Input.action_release("down")
	Input.action_release("jump")
	Input.action_release("dash")
	print("  fan jump: max z %.1f, pos %s" % [max_z, p.global_position])
	check("fan_cannot_jump_river", dashed and max_z < 62.0 and p.global_position.z < 55.0, "max_z=%.1f dashed=%s" % [max_z, dashed])
	print("DONE fails=%d" % _fails)
	quit(1 if _fails > 0 else 0)


## Thổi lửa từ đài `from` về phía đài `to` (nguồn giả cầm Quạt, hướng gió = from → to)
func fan(from: Node3D, to: Node3D) -> void:
	var f := FakeFan.new()
	var d := to.global_position - from.global_position
	d.y = 0.0
	f.cast_forward = d.normalized()
	lv.add_child(f)
	from.call("on_tail_hit", f, false)
	await frames(45)
	f.queue_free()


## Giải câu đố ray (như bóng vừa chạm bệ đích)
func solve(board: Node) -> void:
	board.call("_on_puzzle_solved")
	await frames(30)


class FakeFan extends Node:
	var current_weapon := "Fan"
	var cast_forward := Vector3.ZERO


class HudSpy extends Node:
	var owner_test: Object
	func _ready() -> void:
		add_to_group("hud")
	func flash_message(text: String, t := 0.0) -> void:
		owner_test.call("flash_message", text, t)
