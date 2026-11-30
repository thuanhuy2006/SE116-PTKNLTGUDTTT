extends SceneTree

## Tuyến chính map Sa mạc (12/2026): cổng tiến trình, sông không nhảy Quạt qua được, thông báo khi mở đường,
## vách phong ấn mặt trời (2 gương xoay bằng Quạt), tường đổ nát chặn nhảy tắt, Lòng chảo (dẫn đường lia camera, máng nước
## chảy sẵn chỉ xoay máng, công tắc trong hang nâng cầu), Nghi thức Đài Lửa Gió (lửa gọi quái), dẫn đường 2 hố câu đố.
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
	lv = (load(SCENE) as PackedScene).instantiate()
	root.add_child(lv)
	await frames(20)
	p = get_first_node_in_group("player") as CharacterBody3D
	p.set("camera_focus_enabled", false)
	# nhận dòng HUD
	var hud_spy := HudSpy.new()
	hud_spy.owner_test = self
	lv.add_child(hud_spy)
	var prog := node("Gameplay/Progression")
	check("progression_nodes", prog != null and prog.get_node_or_null("Gate_VillagePass") == null and prog.get_node_or_null("SunSeal_CanyonBasin") != null and prog.get_node_or_null("Gate_TempleDescent") != null)
	var slab := prog.get_node("SunSeal_CanyonBasin")
	var g4 := prog.get_node("Gate_TempleDescent")
	check("gates_closed_at_start", not bool(slab.get("is_on")) and not bool(g4.get("is_open")))

	# ---- 1. Cổng Làng mở sẵn: không còn Đấu trường 07 / rương, đi thẳng sang Ngã Tư
	check("village_no_arena", node("Gameplay/Arenas/Arena07_AoLangNorth") == null and node("Gameplay/Arenas/Chest_AoLangArena") == null)
	await put(-71.0, 3.3, 36.0)
	await walk(-58.0, 36.0, 4.0)
	check("village_gate_open_at_start", p.global_position.x > -60.0, "x=%.1f" % p.global_position.x)

	# ---- 1b. Không còn hố cát lún nào trong map
	var pits := lv.find_children("*", "Node3D", true, false).filter(func(n): return n.get_script() != null and String(n.get_script().resource_path).ends_with("quicksand_pit.gd"))
	check("no_quicksand", pits.is_empty(), "n=%d" % pits.size())

	# ---- 2. Tường đổ nát: không nhảy tắt từ thềm Tháp Canh / vành cồn cát xuống Lòng chảo / sau vách
	await put(-28.0, 9.4, 0.0)
	await walk(-28.0, -10.0, 3.0)
	check("terrace_north_wall", p.global_position.z > -4.6 and p.global_position.y > 8.0, "pos=%s" % p.global_position)
	await put(-12.0, 9.4, -3.5)
	await walk(-4.0, -3.5, 3.0)
	check("terrace_river_wall", p.global_position.x < -9.6 and p.global_position.y > 8.0, "pos=%s" % p.global_position)
	await put(-52.0, 9.4, 1.0)
	await walk(-52.0, -12.0, 3.0)
	check("basin_rim_wall", p.global_position.z > -3.5 and p.global_position.y > 8.0, "pos=%s" % p.global_position)

	# ---- 3. Vách phong ấn mặt trời: chặn hẻm; Kiếm không xoay được gương; Quạt xoay 2 gương → tia rọi đĩa → vách hạ
	await put(-22.0, 9.4, -1.5)
	await walk(-22.0, -10.0, 3.0)
	check("canyon_blocked", p.global_position.z > -4.2 and p.global_position.y > 8.0, "pos=%s" % p.global_position)
	var m_sky := prog.get_node("SunMirror_Sky")
	var m_rel := prog.get_node("SunMirror_Relay")
	await put(-14.0, 9.4, 1.5)
	p.call("switch_weapon", &"Sword")
	var a0 := float(m_sky.get("beam_angle_deg"))
	m_sky.call("on_tail_hit", p.global_position, false)
	await frames(30)
	check("sword_cant_turn_mirror", is_equal_approx(float(m_sky.get("beam_angle_deg")), a0) and _msgs.any(func(m): return m.contains("Quạt")))
	p.call("switch_weapon", &"Fan")
	var turns := 0
	while not is_equal_approx(float(m_sky.get("beam_angle_deg")), 270.0) and turns < 8:
		m_sky.call("on_tail_hit", p.global_position, false)
		turns += 1
		await frames(30)
	while not is_equal_approx(float(m_rel.get("beam_angle_deg")), 135.0) and turns < 16:
		m_rel.call("apply_wind_impulse", Vector3.ZERO)
		turns += 1
		await frames(30)
	check("mirrors_aligned", turns == 6, "turns=%d" % turns)
	for i in 240:
		if bool(slab.get("is_on")):
			break
		await physics_frame
	await frames(200)
	check("sun_seal_opens", bool(slab.get("is_on")) and _msgs.any(func(m): return m.contains("Lòng chảo")), str(_msgs.slice(-2)))
	await put(-22.0, 9.4, -1.5)
	await walk(-22.0, -7.0, 2.0)
	await walk(-22.0, -13.5, 2.5)
	await walk(-19.5, -16.0, 2.0)
	check("canyon_pass", p.global_position.z < -12.0 and p.global_position.y > 3.0, "pos=%s" % p.global_position)

	# ---- 3b. Lòng chảo: lần đầu tới chân thang Đông Nam → lia camera 3 điểm + 3 dòng HUD
	var tour := node("Gameplay/MainPuzzles/Cluster4_NorthDamAndFalls/BasinGuideTour")
	var n_before := _msgs.size()
	await put(-32.0, 1.3, -16.0)
	await frames(60)
	check("basin_tour_played", tour != null and bool(tour.get("played")))
	p.set("camera_focus_enabled", true)
	p.set("camera_focus_enabled", false)

	# ---- 3c. Nghi thức Đài Lửa Gió: đài nguồn cháy sẵn; thổi sang đài 2 → đợt quái; còn quái thì không truyền tiếp;
	#          hạ hết → thổi tiếp … đủ 4 đài → rương mở khóa
	var rit := node("Gameplay/Arenas/BasinFireRitual")
	var rb: Array = []
	for nm in ["RitualBrazier_Source", "RitualBrazier_2", "RitualBrazier_3", "RitualBrazier_4"]:
		rb.append(node("Gameplay/Arenas/" + nm))
	check("ritual_nodes", rit != null and rb.all(func(b): return b != null) and bool(rb[0].get("is_on")) and not bool(rb[1].get("is_on")))
	p.call("switch_weapon", &"Fan")
	await put(-41.5, 1.3, -24.0)
	rb[0].call("on_tail_hit", p, false)
	await frames(20)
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
	check("kills_charge_ultimate", float(p.get("ultimate_charge")) > 0.0, "nộ=%.0f" % float(p.get("ultimate_charge")))
	p.call("set_ultimate_charge", 10.0)
	check("ultimate_needs_full_charge", not bool(p.call("can_cast_ultimate")))
	p.call("set_ultimate_charge", 0.0)
	var rchest := node("Gameplay/Arenas/Chest_FireRitual")
	check("ritual_chest_unlocked", rchest != null and not bool(rchest.get("is_locked")), "locked=%s" % (rchest.get("is_locked") if rchest else "?"))

	# ---- 3d. Máng nước: nước chảy sẵn; xoay Rot1, Rot2, Rot4 mỗi trụ 1 nấc → bánh xe hang → cửa hang mở →
	#          công tắc trong hang → cầu Sông Bắc nổi + hàng đuốc ra cầu sáng
	var aq := node("Gameplay/MainPuzzles/Cluster4_NorthDamAndFalls/AqueductGunPuzzle")
	var sluice := aq.get_node("AqueductSluiceGate")
	var rot1 := aq.get_node("AqueductRotTrough_1")
	var rot2 := aq.get_node("AqueductRotTrough_2")
	var rot4 := aq.get_node("AqueductRotTrough_4")
	var cave_wheel := aq.get_node("AqueductCaveWaterWheel")
	var cave_gate := aq.get_node("AqueductCaveGate")
	var sw := aq.get_node("CaveBridgeSwitch")
	var bridge := node("Bridges/Bridge_SongBac_Upper")
	check("single_cave_switch", aq.get_node_or_null("CaveExitSafetyPlate") == null)
	check("water_flows_at_start", bool(sluice.get("is_on")) and aq.get_node_or_null("Rot2JamSeal") == null and aq.get_node_or_null("Rot4JamSand") == null)
	check("bridge_down_at_start", not bool(bridge.get("is_raised")))
	await put(-57.6, 1.2, -60.0)
	rot1.call("on_shot", p.global_position)
	await frames(40)
	await put(-57.6, 1.2, -51.8)
	rot2.call("on_shot", p.global_position)
	await frames(40)
	await put(-66.6, 1.2, -57.5)
	rot4.call("on_shot", p.global_position)
	check("aqueduct_three_turns", int(rot1.get("current_face")) == 1 and int(rot2.get("current_face")) == 3 and int(rot4.get("current_face")) == 2, "rot1=%d rot2=%d rot4=%d" % [int(rot1.get("current_face")), int(rot2.get("current_face")), int(rot4.get("current_face"))])
	for i in 900:
		if bool(cave_wheel.get("is_on")):
			break
		await physics_frame
	await frames(60)
	check("cave_wheel_turns", bool(cave_wheel.get("is_on")))
	check("cave_gate_open_announced", bool(cave_gate.get("is_open")) and _msgs.any(func(m): return m.contains("Hang Bắc") and m.contains("công tắc")))
	check("bridge_still_down_before_switch", not bool(bridge.get("is_raised")))
	await put(sw.global_position.x, sw.global_position.y + 0.4, sw.global_position.z)
	await frames(90)
	check("north_bridge_raised_announced", bool(bridge.get("is_raised")) and _msgs.any(func(m): return m.contains("Cầu Sông Bắc đã nổi")), str(_msgs.slice(-2)))
	var trail := node("Gameplay/Wayfinding/BasinExitTorchTrail")
	var lit_n := 0
	if trail:
		for c in trail.get_children():
			if c.get("is_lit") == true:
				lit_n += 1
	check("exit_trail_lit", lit_n >= 4, "lit=%d" % lit_n)

	# ---- 4. Bậc xuống Tiền đền: tường dọc mép thềm (Đấu trường 12 cũ đã bỏ), Đấu trường 04 + 2 đài lửa thổi bằng Quạt
	check("arena12_removed", node("Gameplay/Arenas/Arena12_ThacNuocDen") == null and node("Gameplay/Arenas/Chest_Arena12") == null)
	await put(0.0, 9.4, -38.0)
	await walk(0.0, -26.0, 3.0)
	check("temple_terrace_wall", p.global_position.z < -34.6 and p.global_position.y > 8.0, "pos=%s" % p.global_position)
	await put(5.0, 9.4, -37.0)
	await walk(5.0, -26.0, 3.0)
	check("temple_terrace_wall_2", p.global_position.z < -34.6 and p.global_position.y > 8.0, "pos=%s" % p.global_position)
	await put(13.0, 9.4, -36.0)
	await walk(13.0, -24.0, 3.0)
	check("temple_descent_blocked", p.global_position.z < -30.0, "z=%.1f" % p.global_position.z)
	var src := prog.get_node("TempleBrazier_Source")
	var bw := prog.get_node("TempleBrazier_West")
	var be := prog.get_node("TempleBrazier_East")
	p.call("switch_weapon", &"Fan")
	await put(10.2, 11.3, -43.5)
	src.call("on_tail_hit", p, false)
	await frames(60)
	await put(8.6, 9.3, -38.6)
	bw.call("on_tail_hit", p, false)
	await frames(60)
	check("braziers_lit", bool(bw.get("is_on")) and bool(be.get("is_on")), "w=%s e=%s" % [bw.get("is_on"), be.get("is_on")])
	check("still_closed_before_arena04", not bool(g4.get("is_open")))
	node("Gameplay/Arenas/Arena04_TempleCourtyard").set("done", true)
	await frames(90)
	check("temple_gate_opens", bool(g4.get("is_open")) and _msgs.any(func(m): return m.contains("Tiền đền")))

	# ---- 5. Cửa Kim Tự Tháp: 2 hàng đuốc tắt, làn lửa khi tới gần, giải hố nào hàng đó cháy
	var guide := node("Gameplay/Quizzes/PyramidQuizGuide")
	var t1 := node("Gameplay/Quizzes/QuizTorchTrail_1")
	check("quiz_trails", guide != null and t1 != null and t1.get_child_count() >= 4 and not bool(t1.get_child(0).get("is_lit")))
	await put(104.0, 7.3, -4.0)
	var seen_wave := false
	for i in 90:
		await physics_frame
		for c in t1.get_children():
			if bool(c.get("is_lit")):
				seen_wave = true
	check("door_wave_runs", seen_wave)
	await frames(150)
	check("wave_goes_out", not bool(t1.get_child(0).get("is_lit")))
	var q1 := node("Gameplay/Quizzes/Quiz1")
	q1.set("is_on", true)
	await frames(10)
	var all_lit := true
	for c in t1.get_children():
		all_lit = all_lit and bool(c.get("is_lit"))
	check("solved_trail_lit", all_lit)
	await put(74.0, 6.1, 20.0)
	await frames(20)
	check("pit_hint_message", _msgs.any(func(m): return m.contains("bệ đỏ")))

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


class HudSpy extends Node:
	var owner_test: Object
	func _ready() -> void:
		add_to_group("hud")
	func flash_message(text: String, t := 0.0) -> void:
		owner_test.call("flash_message", text, t)
