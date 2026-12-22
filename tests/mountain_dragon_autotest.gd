extends SceneTree
## Trận Rồng Đỏ: vòng lặp pha 1, cắt cảnh dạy dựng đá (đứng sát rìa), mưa thiên thạch, chuyển pha 2, nhịp bay / đáp, bình máu, tầm Súng.
## Chạy: godot --headless --fixed-fps 60 --path . --script res://tests/mountain_dragon_autotest.gd [-- --only=demo|loop|phase|cycle|gun|fire|tail|death]

const A := RedDragonBoss.Act
var fails := 0
var lvl: Node
var p: CharacterBody3D
var c: MountainBossController
var b: RedDragonBoss
var only := ""


func check(ok: bool, msg: String) -> void:
	print(("  OK   " if ok else "  FAIL ") + msg)
	if not ok:
		fails += 1


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.trim_prefix("--only=")
	_run.call_deferred()


func setup(demo: bool, at: Vector3) -> void:
	if lvl:
		lvl.free()
	MountainBossController._intro_seen = true
	MountainBossController._rock_demo_seen = not demo
	lvl = load("res://levels/mountain/mountain_boss.tscn").instantiate()
	root.add_child(lvl)
	current_scene = lvl
	p = lvl.get("player")
	c = lvl.get_node("BossController")
	b = c.boss
	await frames(8)
	p.global_position = at
	await frames(4)
	if not c._fighting:
		c._on_trigger(p)


func press(d: Vector2) -> void:
	for q: Array in [["right", d.x > 0.35], ["left", d.x < -0.35], ["down", d.y > 0.35], ["up", d.y < -0.35]]:
		if q[1]:
			Input.action_press(q[0])
		else:
			Input.action_release(q[0])


func _run() -> void:
	if only in ["", "demo"]:
		await _demo()
	if only in ["", "loop"]:
		await _loop()
	if only in ["", "phase"]:
		await _phase()
	if only in ["", "cycle"]:
		await _cycle()
	if only in ["", "gun"]:
		await _gun()
	if only in ["", "fire"]:
		await _fire()
	if only in ["", "tail"]:
		await _tail()
	if only in ["", "death"]:
		await _death()
	print("DONE fails=%d" % fails)
	quit(1 if fails > 0 else 0)


## Foxy đứng sát rìa nam: camera luôn trong sân, Foxy được dời vào trong, cầm Búa, đá chắn được lửa, trả điều khiển
func _demo() -> void:
	await setup(true, Vector3(0, 0.1, 42.0))
	for i in 200:
		await physics_frame
		if c._cutscene:
			break
	check(c._cutscene, "phun lửa mở màn → cắt cảnh dạy dựng đá")
	var maxr := 0.0
	var rock := false
	var n := 0
	while c._cutscene and n < 900:
		await physics_frame
		n += 1
		if n > 3:
			maxr = maxf(maxr, Vector2(c.cam.global_position.x, c.cam.global_position.z).length())
		rock = rock or get_nodes_in_group("dragon_rock").size() > 0
	check(maxr < 38.0, "camera luôn trong sân (xa tâm nhất %.1f m, vách 45 m)" % maxr)
	check(rock and p.get("current_weapon") == Foxy3D.WEAPON_HAMMER, "Foxy cầm Búa, đá mọc lên")
	check(p.get_node("Health").get("hp") == p.get_node("Health").get("max_hp"), "đá chắn trọn luồng lửa, không mất máu")
	check(n > 240 and n < 480, "cắt cảnh dài %.1f s" % (n / 60.0))
	check(p.get("cinematic_lock") != true and not p.get_node("Health").get("immune"), "trả điều khiển")


## Ghi lại chuỗi đòn + nhịp khi Foxy chạy vòng quanh
func _loop() -> void:
	await setup(false, Vector3(0, 0.1, 14.0))
	var h := p.get_node("Health")
	var seq := []
	var last := -1
	h.set("immune", true)   # chỉ đo nhịp đòn (dính lửa liên tục thì khựng đòn làm chậm cả game)
	for i in 60 * 45:
		await physics_frame
		BurnStatus.extinguish(p)
		var pp := Vector2(p.global_position.x, p.global_position.z)
		c._yaw = 0.0
		press((Vector2(-pp.y, pp.x).normalized() + pp.normalized() * clampf((18.0 - pp.length()) * 0.2, -1, 1)).normalized())
		if b.act != last:
			last = b.act
			if last in [A.CLAW, A.SLAM, A.TAIL, A.FIRE, A.PANT, A.METEOR, A.HOP]:
				seq.append(("LUNGE" if b._lunging else "CLAW") if last == A.CLAW else String(A.keys()[last]))
	press(Vector2.ZERO)
	h.set("immune", false)
	print("  45 s: ", seq)
	check(seq.slice(0, 2) == ["FIRE", "PANT"], "mở màn phun lửa → thở dốc")
	var hits := seq.filter(func(x: String) -> bool: return x in ["LUNGE", "CLAW", "SLAM", "TAIL", "FIRE"]).size()
	check(hits >= 9, "Foxy chạy vòng quanh vẫn bị ép: %d đòn / 45 s (trước đây ~4–5)" % hits)
	var bad := 0
	for i in seq.size():
		if seq[i] == "HOP" and i + 1 < seq.size() and seq[i + 1] != "FIRE":
			bad += 1
	check(bad == 0, "nhảy lùi luôn báo trước phun lửa")
	# chồm: chạy thẳng ra xa thì dính, lướt ngang thì thoát
	for dodge: bool in [false, true]:
		var got := 0
		for k in 4:
			b._cancel_attack_fx()
			b.global_position = Vector3(0, 0, -14)
			b.rotation.y = PI
			p.global_position = Vector3(0, 0.1, -1)
			b._steps.assign([&"lunge", &"pant"])
			b._start_idle(0.4)
			h.call("heal_full")
			h.set("_invuln", 0.0)
			var hp0 := float(h.get("hp"))
			var low := hp0
			for i in 110:
				await physics_frame
				c._yaw = 0.0
				var t: float = b._t
				press(Vector2(0, 1) if not dodge else (Vector2(1, 0) if b.act == A.CLAW and t > 0.4 else Vector2.ZERO))
				if dodge and b.act == A.CLAW and t > 0.5 and t < 0.56:
					Input.action_press("dash")
				else:
					Input.action_release("dash")
				low = minf(low, float(h.get("hp")))
			got += int(low < hp0)
		press(Vector2.ZERO)
		check((got <= 1) if dodge else (got >= 3), ("lướt ngang thoát cú chồm (dính %d / 4)" if dodge else "chạy thẳng không thoát cú chồm (dính %d / 4)") % got)


## 50% pha 1 → phun lửa quét rộng; hết pha 1 → bình máu + bay lên ngay, không thoại, không khóa điều khiển
func _phase() -> void:
	await setup(false, Vector3(0, 0.1, 20.0))
	var h := p.get_node("Health")
	h.set("immune", true)
	while b.act != A.PANT:
		await physics_frame
	b.take_hit(b.hp - b.hp_max * 0.49, Vector3.FORWARD, null)
	while b.act != A.FIRE:
		await physics_frame
	var n := 0
	var lo := 9.0
	var hi := -9.0
	var on_at := 0
	while b.act == A.FIRE:
		await physics_frame
		n += 1
		if b._fire_fx and b._fire_fx.emitting:
			if on_at == 0:
				on_at = n
			var to := p.global_position - b.global_position
			var off := rad_to_deg(wrapf(b.rotation.y - atan2(-to.x, -to.z), -PI, PI))
			lo = minf(lo, off)
			hi = maxf(hi, off)
	check(on_at / 60.0 > 2.3 and on_at / 60.0 < 2.7, "50%%: phun lửa ngay, tụ %.1f s" % (on_at / 60.0))
	check(lo < -20.0 and hi > 20.0, "quét rộng từ %.0f° tới %.0f° quanh Foxy" % [lo, hi])
	await frames(30)
	b.take_hit(b.hp + 5.0, Vector3.FORWARD, null)
	check(b.act == A.STAGGER, "hết máu pha 1 → khựng")
	await frames(2)
	var orbs := get_nodes_in_group("boss_heal_orb")
	check(orbs.size() == 1, "rơi 1 bình máu")
	var orb := orbs[0] as Node3D
	check(not LavaFlow.any_covers(self, orb.global_position, 1.0), "bình không nằm trên dung nham")
	print("  bình cách Foxy %.1f m, cách rồng %.1f m" % [orb.global_position.distance_to(p.global_position), orb.global_position.distance_to(b.global_position)])
	await frames(34)
	check(b.act == A.TAKEOFF and b.stage == RedDragonBoss.Stage.AIR, "0,5 s sau đã cất cánh")
	check(p.get("cinematic_lock") != true and float(p.get("ultimate_charge")) < 100.0, "không khóa điều khiển, không tặng Nộ")
	b.take_hit(300.0, Vector3.FORWARD, null)
	check(b.hp == b.hp_max, "đang bay lên thì chưa mất máu")
	h.set("immune", false)
	h.set("hp", 50)
	p.global_position = orb.global_position
	await frames(20)
	check(int(h.get("hp")) >= 80, "nhặt bình: 50 → %d máu" % int(h.get("hp")))
	h.set("immune", true)
	await frames(150)
	check(b.act in [A.HOVER, A.DIVE, A.AIR_FIRE] and b.is_airborne() and b._refill_t < 0.0, "lên trời, thanh máu đầy (%.0f m)" % b.altitude())


## Pha 2: bay đúng 3 đòn → đáp → thiên thạch … thở dốc → bay lại, dù không mất giọt máu nào
func _cycle() -> void:
	await setup(false, Vector3(0, 0.1, 20.0))
	var h := p.get_node("Health")
	h.set("immune", true)
	b._begin_phase2()
	var seq := []
	var at := []
	var last := -1
	var t := 0
	var met := 0
	while t < 60 * 110 and seq.count("TAKEOFF") < 3:
		await physics_frame
		t += 1
		if b._rain and met == 0:
			var pts := b._rain.wave_points()
			var cover := pts.size() * PI * pow(b._rain.radius, 2) / (PI * 45.0 * 45.0)
			check(cover > 0.5 and cover < 0.72, "thiên thạch: mỗi đợt %d viên phủ %.0f%% sân" % [pts.size(), cover * 100])
			met = 1
		if b._rain and is_instance_valid(b._rain):
			met = maxi(met, b._rain.hits)
		if b.act != last:
			last = b.act
			if last in [A.TAKEOFF, A.DIVE, A.AIR_FIRE, A.LAND, A.METEOR, A.CLAW, A.SLAM, A.FIRE, A.PANT]:
				seq.append(String(A.keys()[last]))
				at.append(t / 60.0)
	print("  ", seq)
	var one := ["TAKEOFF", "DIVE", "AIR_FIRE", "DIVE", "LAND", "METEOR", "CLAW", "SLAM", "FIRE", "PANT"]
	check(seq == one + one + ["TAKEOFF"], "nhịp cố định, không phụ thuộc máu")
	if at.size() > 10:
		check(at[4] - at[0] > 14.0 and at[4] - at[0] < 19.0, "một lượt bay %.0f s, một lượt dưới đất %.0f s" % [at[4] - at[0], at[10] - at[4]])
	b._rage = false
	b.take_hit(b.hp - b.hp_max * 0.45, Vector3.FORWARD, null)
	check(b._rage and b.act == A.TAKEOFF, "≤ 50% chỉ tăng độ khó, không đổi nhịp")


## Hết máu pha 2 (không còn mốc 10%): cảnh chết, Foxy không mất máu, trả điều khiển, rồng nằm sát đất
func _death() -> void:
	for where: String in ["bay", "dưới đất", "đang cất cánh", "lao táp"]:
		await setup(false, Vector3(0, 0.1, 20.0))
		var h := p.get_node("Health")
		h.set("immune", true)
		b._begin_phase2()
		var want: int = {"bay": A.HOVER, "dưới đất": A.PANT, "đang cất cánh": A.TAKEOFF, "lao táp": A.DIVE}[where]
		if where == "đang cất cánh":
			while b.act != A.PANT:
				await physics_frame
		while b.act != want or (want == A.DIVE and b._sub < 1):
			await physics_frame
		await frames(20 if want != A.DIVE else 8)
		for o in get_nodes_in_group("boss_heal_orb"):
			o.free()
		h.set("immune", false)
		h.set("hp", 37)
		b.take_hit(b.hp - b.hp_max * 0.05, Vector3.FORWARD, null)
		check(b.stage in [RedDragonBoss.Stage.AIR, RedDragonBoss.Stage.GROUND], "%s: còn 5%% máu vẫn đánh tiếp" % where)
		b.take_hit(b.hp + 1.0, Vector3.FORWARD, null)
		check(b.stage == RedDragonBoss.Stage.DYING and b.hp == 0.0, "%s: hết máu → cảnh chết" % where)
		var done := [false]
		b.defeated.connect(func() -> void: done[0] = true)
		var n := 0
		var cut := false
		while not done[0] and n < 900:
			await physics_frame
			n += 1
			cut = cut or c._cutscene
		await frames(20)
		check(done[0] and cut, "%s: cảnh chết dài %.1f s" % [where, n / 60.0])
		check(int(h.get("hp")) == 37, "%s: Foxy không mất máu (%d → %d)" % [where, 37, h.get("hp")])
		check(b.altitude() == 0.0 and not c._cutscene and p.get("cinematic_lock") != true and not h.get("immune"), "%s: rồng nằm đất, trả điều khiển" % where)


## Súng: rồng dưới đất → tầm ngắn như mọi màn; rồng bay → bắn tới theo con trỏ
func _gun() -> void:
	await setup(false, Vector3(0, 0.1, 20.0))
	var h := p.get_node("Health")
	h.set("immune", true)
	p.call("switch_weapon", Foxy3D.WEAPON_GUN)
	for spec: Array in [["đất 24 m", 24.0, false], ["đất 9 m", 9.0, false], ["bay", 20.0, true]]:
		b._cancel_attack_fx()
		if spec[2]:
			b._begin_phase2()
			while b.act != A.HOVER:
				await physics_frame
		else:
			b.global_position = Vector3(0, 0, -10)
			b.rotation.y = PI
			b._start_idle(9999.0)
			p.global_position = b.global_position + Vector3(0, 0.1, spec[1])
			await frames(40)
		var h0 := b.hp
		for i in 180:
			if spec[2]:
				b._air_cd = 9.0
			c._yaw = 0.0 if not spec[2] else c._yaw
			p.set("_has_mouse_aim", true)
			p.set("_test_mouse_pos_override", root.get_camera_3d().unproject_position(b.focus_point()))
			_act("attack", true)
			await physics_frame
		_act("attack", false)
		await frames(30)
		var dmg := h0 - b.hp
		print("  %s: %.0f sát thương / 3 s, tự nhắm %.0f m" % [spec[0], dmg, p.get("gun_auto_aim_radius")])
		if spec[0] == "đất 24 m":
			check(dmg == 0.0, "rồng dưới đất, đứng xa: Súng không với tới")
		else:
			check(dmg > 30.0, "bắn trúng (%s)" % spec[0])


func _act(a: String, on: bool) -> void:
	var e := InputEventAction.new()
	e.action = a
	e.pressed = on
	Input.parse_input_event(e)


## Lửa rồng: đang vung Búa thì lửa ập tới vẫn dựng xong đá (không khựng); ra khỏi lửa là hết mất máu
func _fire() -> void:
	await setup(false, Vector3(0, 0.1, 8.0))
	var h := p.get_node("Health")
	p.call("switch_weapon", Foxy3D.WEAPON_HAMMER)
	for lead: int in [10, 30, 50, 65]:     # bắt đầu combo Búa trước khi lửa phun chừng này khung
		b._cancel_attack_fx()
		for r in get_nodes_in_group("dragon_rock"):
			r.call("shatter")
		b.global_position = Vector3(0, 0, -12)
		b.rotation.y = PI
		p.global_position = Vector3(0, 0.1, 8)
		b._steps.assign([&"fire", &"pant", &"pant"])
		b._start_idle(0.1)
		h.call("heal_full")
		while b.act != A.FIRE:
			await physics_frame
		var on_t := b._clip_len("ground_attack_fire_breath") * b.fire_on_ratio + b._fire_warn
		while b._t < on_t - lead / 60.0:
			await physics_frame
		var hurt := false
		var rock_at := -1
		for i in 130:
			_act("attack", i % 8 < 3 and i < 70)
			await physics_frame
			hurt = hurt or String((p.get("fsm").current_state as Node).name).to_lower() == "hurt"
			if rock_at < 0 and get_nodes_in_group("dragon_rock").size() > 0:
				rock_at = i
		_act("attack", false)
		check(rock_at >= 0 and not hurt, "vung Búa trước lửa %.2f s: đá dựng được, không bị khựng (đá mọc %+.2f s so với lửa, còn %d máu)" % [lead / 60.0, (rock_at - lead) / 60.0, h.get("hp")])
		await frames(40)
	# đứng trong lửa mất máu, bước ra là thôi
	b._cancel_attack_fx()
	for r in get_nodes_in_group("dragon_rock"):
		r.call("shatter")
	h.call("heal_full")
	b.act = A.PANT
	b.set_physics_process(false)
	await frames(40)
	h.call("heal_full")
	for i in 60:
		BurnStatus.scorch(p, 4, 0.35)
		await physics_frame
	var after := int(h.get("hp"))
	check(after < 100 and after >= 84, "đứng trong lửa 1 s mất %d máu" % (100 - after))
	await frames(150)
	check(int(h.get("hp")) == after, "ra khỏi lửa: không cháy tiếp")


## Quật đuôi: đứng yên dính 1 lần, nhảy thoát, ở xa không dính, đá bị quét vỡ, xong rồng quay lại nhìn Foxy
func _tail() -> void:
	await setup(false, Vector3(0, 0.1, 8.0))
	var h := p.get_node("Health")
	for spec: Array in [["đứng trước mặt 6 m", Vector3(0, 0.1, 6), 0], ["đứng bên sườn 10 m", Vector3(10, 0.1, 0), 0],
			["đứng sau lưng 9 m", Vector3(0, 0.1, -9), 0], ["nhảy lúc đuôi tới", Vector3(0, 0.1, 9), 1], ["đứng ngoài tầm 21 m", Vector3(0, 0.1, 21), 0]]:
		var got := 0
		var once := true
		for k in 3:
			b._cancel_attack_fx()
			b.global_position = Vector3.ZERO
			b.rotation.y = PI
			p.velocity = Vector3.ZERO
			p.global_position = spec[1]
			h.call("heal_full")
			h.set("_invuln", 0.0)
			b._steps.assign([&"pant"])
			b._start_tail()
			for i in 150:
				await physics_frame
				if spec[2] == 1:
					# nhảy khi rồng bắt đầu xoay
					if b._sub == 1 and b._t < 0.05:
						Input.action_press("jump")
					elif b._sub == 1 and b._t > 0.4:
						Input.action_release("jump")
				if b.act != A.TAIL:
					break
			Input.action_release("jump")
			var lost := int(h.get("max_hp")) - int(h.get("hp"))
			got += int(lost > 0)
			once = once and lost in [0, b.tail_damage]
			await frames(20)
		var want := 0 if spec[2] == 1 or spec[0].contains("ngoài") else 3
		check(got == want and once, "%s: dính %d / 3" % [spec[0], got])
	check(b.act in [A.IDLE, A.PANT] and not b._tail.active, "xong đòn trả đuôi về clip")
	var rock := DragonRockWall.spawn(c._rocks_parent, b.global_position + Vector3(9, 0, 0), Vector3.RIGHT, p) as Node
	await frames(30)
	b._start_tail()
	await frames(130)
	check(not is_instance_valid(rock) or not rock.is_in_group("dragon_rock"), "đá bị đuôi quét vỡ")
