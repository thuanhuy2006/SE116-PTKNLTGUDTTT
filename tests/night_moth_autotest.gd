extends SceneTree
## Trận miniboss Bướm đêm (Hồ Trăng, map Rừng đêm) + công cụ dịch chuyển của editor.
## Chạy: godot --headless --fixed-fps 60 --path . --script res://tests/night_moth_autotest.gd -- [rules] [bot] [lose] [debug]
## (không ghi gì = chạy hết; có cửa sổ thì thêm --shots=<thư mục>)
##   rules  từng luật: mở màn dập đèn, cửa chặn, chém không cứu đèn, thắp đèn → bướm lóa, quạt phấn (trúng / né / phấn đọng),
##          mốc máu → sương + bóng ôm đèn (chém tan mới thắp được), đủ 4 đèn → tan sương
##   bot    một con bot điều khiển Foxy bằng phím thật, đánh hết trận bằng Kiếm (đo thời lượng, máu mất)
##   lose   tắt hết đèn + hết đom đóm → bị kết liễu → hồi sinh ở trạm nghỉ, không về Menu, đánh lại từ đầu
##   debug  bảng dịch chuyển + bắt đầu ở khu bất kỳ

var fails := 0
var lvl: Node3D
var p: CharacterBody3D
var ar: Node3D
var boss: Node3D
var sw: Node3D
var dir := ""
## nạp lúc chạy: test bằng --script biên dịch trước khi autoload đăng ký, preload là lỗi "SaveManager"
var M: GDScript
var S: GDScript


func check(ok: bool, msg: String) -> void:
	print(("  OK   " if ok else "  FAIL ") + msg)
	if not ok:
		fails += 1


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func shot(n: String) -> void:
	if dir != "":
		RenderingServer.render_loop_enabled = true
		for i in 3:
			await process_frame
		root.get_texture().get_image().save_png(dir.path_join(n + ".png"))
		RenderingServer.render_loop_enabled = false   # chỉ vẽ lúc chụp – máy không có GPU chạy nhanh hơn nhiều


func _initialize() -> void:
	_run.call_deferred()


func until(f: Callable, sec: float) -> bool:
	for i in int(sec * 60):
		if f.call():
			return true
		await physics_frame
	return f.call()


func key(d: Vector3) -> void:
	for a: Array in [["right", d.x], ["left", -d.x], ["down", d.z], ["up", -d.z]]:
		if a[1] > 0.05:
			Input.action_press(a[0], minf(a[1], 1.0))
		else:
			Input.action_release(a[0])


func flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)


func load_map() -> void:
	if lvl:
		lvl.queue_free()
		await frames(3)
	lvl = load("res://levels/forest/forest_night.tscn").instantiate()
	load("res://components/firefly/night_debug_start.gd").call("clean", lvl)      # test: luôn bắt đầu từ đầu
	root.add_child(lvl)
	current_scene = lvl
	for e in get_nodes_in_group("enemy"):
		e.process_mode = Node.PROCESS_MODE_DISABLED
	await frames(10)
	p = lvl.get_node("Player")
	p.set("camera_focus_enabled", false)
	p.call("switch_weapon", "Sword")
	ar = lvl.find_child("MothArena", true, false)
	boss = ar.get_node("NightMoth")
	sw = get_first_node_in_group("firefly_swarm")


func put(v: Vector3) -> void:
	p.velocity = Vector3.ZERO
	p.global_position = v
	if ar and p.has_method("face_direction"):
		p.call("face_direction", Vector3(0, 0, -1), true)


func lamp(n: String) -> Node3D:
	return lvl.find_child("Lamp_Moth_" + n, true, false)


func attack_tap() -> void:
	Input.action_press("attack")
	await frames(3)
	Input.action_release("attack")
	await frames(16)


var hide := false

func _run() -> void:
	M = load("res://entities/bosses/forest/night_moth.gd")
	S = load("res://entities/bosses/forest/moth_shade.gd")
	var sm := root.get_node("SaveManager")
	var saved: Array = (sm.call("get_value", "progress_world", "cleared_nodes", []) as Array).duplicate()
	var saved_cp: Variant = sm.call("get_value", "resume", "checkpoint", null)
	var saved_w: Variant = sm.call("get_value", "progress", "current_weapon", null)
	var parts := []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			dir = a.trim_prefix("--shots=")
		else:
			parts.append(a)
	RenderingServer.render_loop_enabled = dir == ""
	if parts.is_empty():
		parts = ["edge", "rules", "shade", "beat", "turn", "fair", "lose", "bot", "debug"]
	for q in parts:
		print("== ", q)
		await load_map()
		await call("t_" + q)
	key(Vector3.ZERO)
	sm.call("set_value", "progress_world", "cleared_nodes", saved)
	sm.call("set_value", "progress", "current_weapon", saved_w)
	if saved_cp != null:
		sm.call("set_value", "resume", "checkpoint", saved_cp)
	else:
		sm.call("clear_section", "resume")
	print("DONE fails=%d" % fails)
	quit(1 if fails > 0 else 0)


func enter() -> void:
	put(Vector3(169, 1.4, 72))
	await frames(10)
	key(Vector3(0, 0, -1))
	await until(func() -> bool: return ar.fighting, 6.0)
	key(Vector3.ZERO)


func t_rules() -> void:
	var h := p.get_node("Health")
	check(ar.lit_count() == 4, "vào map: 4 đèn quanh sân đã sáng")
	await enter()
	check(ar.fighting, "đi bộ từ trạm nghỉ vào sân → trận bắt đầu")
	check(not lvl.find_child("Gate_In", true, false).is_open, "cửa vào đóng")
	check(await until(func() -> bool: return not lamp("N").is_on, 6.0), "mở màn: bướm dập đèn bắc")
	var bar: Node3D = boss.get_node("HpBar")
	check(bar.visible and bar.global_position.y > boss.global_position.y + 2.0, "thanh máu miniboss ở trên đầu bướm")
	var hud := lvl.find_child("GameHud", true, false)
	var bb: Control = hud.get("_boss_bar") if hud else null
	check(bb != null and not bb.visible, "HUD không hiện thanh máu boss")
	h.set("immune", true)
	put(Vector3(169, 1.3, 58))
	key(Vector3(0, 0, 1))
	await frames(100)
	key(Vector3.ZERO)
	check(p.global_position.z < lvl.find_child("Gate_In", true, false).global_position.z - 0.4 and p.global_position.z > 61.0, "cửa vào chặn (z=%.1f)" % p.global_position.z)
	check(ar.shades.size() == 1 and ar.shades[0].lamp == lamp("N"), "dập xong bướm bỏ bóng lại giữ đèn đó (%d)" % ar.shades.size())
	# phần bóng ở pha 1 có bài riêng (t_shade) – ở đây dọn đi để thử luật đèn
	ar.shades[0].recall()
	ar.shades.clear()

	h.set("immune", false)
	h.call("heal_full")
	boss.process_mode = Node.PROCESS_MODE_DISABLED
	# đang thắp thì trúng đòn cũng không đứt
	put(lamp("N").global_position + Vector3(0, 0.2, 1.7))
	sw.call("obtain")
	await frames(12)
	check(lamp("N").is_lighting() and lamp("N").progress > 0.05, "đứng cạnh đèn → đang thắp (%.2f)" % lamp("N").progress)
	h.set("_invuln", 0.0)
	ar.call("foxy_struck", p.global_position + Vector3(3, 0, 0), 8, 0.25, 0.0)
	var kept: float = lamp("N").progress
	await frames(12)
	put(lamp("N").global_position + Vector3(0, 0.2, 1.7))
	check(kept > 0.05 and lamp("N").progress > 0.0 and await until(func() -> bool: return lamp("N").is_on, 4.0), "trúng đòn lúc thắp → không mất phần đã thắp")
	put(ar.global_position + Vector3(0, 0.2, 0))   # đứng xa: ở lại cạnh đèn thì nó tự thắp lại trong lúc chờ
	lamp("N").call("snuff")
	await frames(60)
	# thắp lại chỉ bằng đứng gần, bướm ở gần → lóa
	h.set("immune", true)
	boss.process_mode = Node.PROCESS_MODE_INHERIT
	boss.global_position = lamp("N").global_position + Vector3(4, 0, 3)
	boss.global_position.y = ar.global_position.y
	boss.call("_go", M.Mode.RECOVER)
	boss.set("fan_recover", 9.0)
	await frames(30)
	put(lamp("N").global_position + Vector3(0, 0.2, 1.7))
	sw.call("obtain")
	await frames(20)
	var hb: float = boss.hp
	var tl := Engine.get_physics_frames()
	check(await until(func() -> bool: return lamp("N").is_on, 4.0), "đứng cạnh đèn vừa tắt → thắp lại được ngay")
	print("       thắp mất thêm %.1f s" % ((Engine.get_physics_frames() - tl) / 60.0))
	await frames(2)
	check(boss.mode == M.Mode.DAZED, "thắp đèn cạnh bướm → bướm lóa mắt rơi xuống")
	check(await until(func() -> bool: return boss.hp < hb - 1.0, 1.5) and absf(hb - boss.hp - boss.max_hp * 0.08) < 0.5, "chạm đất mất ngay 8%% máu (%.0f)" % (hb - boss.hp))
	await frames(20)
	await shot("2_flash")
	boss.set("fan_recover", 1.35)
	var t1 := Engine.get_physics_frames()
	await until(func() -> bool: return boss.mode != M.Mode.DAZED, 5.0)
	check(ar.lit_count() == 4, "lóa vì đèn: vùng dậy không thổi tắt đèn (%.1f s)" % ((Engine.get_physics_frames() - t1) / 60.0))

	# --- quạt phấn
	for q: Array in [["đứng yên", false], ["lướt ngang", true]]:
		h.set("immune", false)
		h.set("_invuln", 0.0)
		h.call("heal_full")
		ar.call("_clear_dust")
		put(Vector3(166, 1.3, 49))
		boss.global_position = Vector3(166, ar.global_position.y, 44)
		boss.set("_fans_left", 1)
		boss.set("_chain", false)
		boss.set("_facing", 0.0)
		boss.set("_alt", 0.4)
		boss.call("_go", M.Mode.TELEGRAPH)
		await frames(45)
		if not q[1]:
			await shot("3_fan_windup")
		await until(func() -> bool: return boss.mode == M.Mode.FAN, 2.0)
		if q[1]:
			key(Vector3(1, 0, 0))
			Input.action_press("dash")
			await frames(3)
			Input.action_release("dash")
		await frames(20)
		if not q[1]:
			await shot("4_fan_wave")
		await frames(40)
		key(Vector3.ZERO)
		check((int(h.hp) == int(h.max_hp)) == q[1], "quạt phấn, Foxy %s → máu %d" % [q[0], h.hp])
	# phấn đọng
	put(Vector3(166, 1.3, 49))
	sw.count = 8
	sw.set("_burn_t", -99.0)
	h.set("immune", true)
	await frames(80)
	check(sw.count < 8, "đứng trong phấn đọng → ánh sáng co lại (còn %d)" % sw.count)

	# --- bướm ôm đèn: chém không cứu được
	var got: bool = await until(func() -> bool:
		return boss.mode == M.Mode.COVER, 16.0)
	check(got, "bướm đi ôm đèn để dập")
	if got:
		var l: Node3D = boss.lamp
		put(l.global_position + Vector3(1.1, 0.2, 0.3))
		await frames(20)
		await shot("5_cover")
		check(l.threat > 0.0 and l.is_on, "đèn chập chờn khi bị ôm")
		var b0: float = boss.hp
		for i in 4:
			key(flat(boss.global_position - p.global_position).normalized() * 0.4)
			await attack_tap()
		key(Vector3.ZERO)
		check(boss.hp < b0 - 20.0, "chém lúc nó ôm đèn vẫn ăn sát thương (%.0f)" % (b0 - boss.hp))
		check(await until(func() -> bool: return not l.is_on, 5.0), "nhưng đèn vẫn tắt")
	# lúc lóa ăn thêm sát thương
	await until(func() -> bool: return boss.mode == M.Mode.HOVER, 6.0)
	boss.call("daze", 3.0, false)
	check(boss.mode == M.Mode.DAZED, "lóa vì đèn")
	await frames(50)
	await shot("6_daze")
	var h0: float = boss.hp
	boss.take_hit(10.0, Vector3.FORWARD)
	check(absf(h0 - boss.hp - 13.0) < 0.1, "lúc lóa nhận ×1,3 (10 → %.0f)" % (h0 - boss.hp))

	# --- pha sương
	boss.take_hit(9999.0, Vector3.FORWARD)
	check(is_equal_approx(boss.hp, boss.max_hp * 0.5), "đòn cực mạnh vẫn dừng ở mốc 50%%")
	check(await until(func() -> bool: return ar.shade_phase, 4.0), "vào pha sương")
	await frames(130)
	check(float(ar.get("_fog").get("_fade")) > 0.95 and ar.get("_fog").thickness_at(Vector3(166, 1, 49)) > 0.9, "sương phủ kín sân")
	check(ar.lit_count() == 1, "dập còn đúng 1 đèn (còn %d)" % ar.lit_count())
	check(ar.shades.size() == 3 and not boss.visible, "3 đèn tắt = 3 bóng ôm đèn; bướm thật biến mất")
	# --- mắt khổng lồ + sóng lớn
	put(Vector3(166, 1.3, 49))
	sw.call("obtain")
	check(await until(func() -> bool: return get_first_node_in_group("moth_phantom") != null, 8.0), "bướm trắng bạc hiện ra trong sương")
	await frames(60)
	await shot("7_phantom")
	h.set("immune", false)
	h.set("_invuln", 0.0)
	h.call("heal_full")
	var gw := func() -> Node: return ar.get_children().filter(func(x: Node) -> bool: return x is Node3D and x.get("big") == true).front() if not ar.get_children().filter(func(x: Node) -> bool: return x.get("big") == true).is_empty() else null
	check(await until(func() -> bool: return gw.call() != null, 3.0), "vỗ ra sóng lớn")
	await frames(40)
	await shot("8_great_wave")
	var w: Node = gw.call()
	check(w != null and w.call("fog_clear_points").size() >= 2, "sóng xé sương dọc đường đi")
	check(await until(func() -> bool: return int(h.hp) == int(h.max_hp) - 10, 2.0), "đứng yên → trúng sóng lớn (máu %d)" % h.hp)
	h.set("immune", true)
	await frames(200)
	# --- bóng ôm đèn = ổ khóa
	var dark: Array = ar.get("_lamps").filter(func(x: Node) -> bool: return not x.is_on)
	var d0: Node3D = dark[0]
	var guard: Node3D = ar.shades.filter(func(x: Node) -> bool: return x.lamp == d0)[0]
	var at: Vector3 = guard.global_position
	ar.set("_phantom_t", 30.0)
	h.set("immune", false)
	h.set("_invuln", 0.0)
	h.call("heal_full")
	sw.call("obtain")
	put(d0.global_position + Vector3(0, 0.2, 1.6))
	await frames(40)
	await shot("8a_held")
	await frames(140)
	check(not d0.is_on and d0.progress <= 0.0 and guard.is_solid(), "bóng còn ôm → đứng cạnh 3 giây cũng không thắp được")
	check(guard.global_position.distance_to(at) < 0.1, "bóng không rời đèn")
	h.set("immune", true)
	key(Vector3(0, 0, -0.3))
	await attack_tap()
	key(Vector3.ZERO)
	check(await until(func() -> bool: return guard.mode == S.Mode.GONE, 1.0), "chém một nhát từ chỗ đứng thắp → bóng tan")
	p.set("gun_mouse_aim_enabled", false)   # chuột trong test nằm ở góc màn hình
	for wp in [&"Fan", &"Gun", &"Hammer", &"Sword"]:
		guard.call("_go", S.Mode.PEEL)
		p.call("switch_weapon", wp)
		await frames(60)
		put(d0.global_position + Vector3(0, 0.2, 1.6))
		key(Vector3(0, 0, -0.3))
		Input.action_press("attack")
		await frames(30 if wp == &"Gun" else 3)
		Input.action_release("attack")
		await frames(16)
		key(Vector3.ZERO)
		check(await until(func() -> bool: return guard.mode == S.Mode.GONE, 2.5), "%s cũng đánh tan được bóng" % wp)
		put(ar.global_position + Vector3(0, 0.2, 0))
		await frames(50)
		d0.set("progress", 0.0)
	sw.call("obtain")
	put(ar.global_position + Vector3(0, 0.2, 0))
	check(await until(func() -> bool: return guard.mode == S.Mode.CLING, 10.0), "bỏ đi không thắp → bóng tụ lại ôm đèn")
	guard.take_hit(1.0, Vector3.FORWARD)
	sw.call("obtain")
	put(d0.global_position + Vector3(0, 0.2, 1.6))
	check(await until(func() -> bool: return d0.is_on, 3.0), "bóng tan → thắp được đèn thứ hai")
	await frames(3)
	check(not ar.shades.any(func(x: Node) -> bool: return x.lamp == d0), "bóng của đèn đó cháy")
	check(float(ar.get("_calm")) > 2.0, "thắp xong được yên 3 giây")
	var seen := {}
	var most := 0
	for i in 60 * 11:
		ar.set("_phantom_t", 30.0)
		for x in get_nodes_in_group("moth_phantom"):
			seen[x.get_instance_id()] = true
		most = maxi(most, ar.get_children().filter(func(x: Node) -> bool: return x.get("big") == true and x.call("running")).size())
		await physics_frame
	check(most <= 1, "không bao giờ có 2 sóng lớn cùng lúc")
	check(seen.size() == 2, "sáng đèn thứ 2 → bướm đáp trả ngay 2 sóng (%d)" % seen.size())
	# --- đứng trong đèn: đèn không tắt, bóng gần nhất bắn vào từ chỗ nó
	put(d0.global_position + Vector3(1.5, 0.2, 1.0))
	ar.set("_phantom_t", 60.0)
	(ar.get("_volley") as Array).clear()
	check(await until(func() -> bool: return ar.shades.any(func(x: Node) -> bool: return x.mode == S.Mode.CHARGE), 9.0), "trong sương: đứng trong đèn → bóng vẫn gom cầu bắn vào")
	check(ar.shades.filter(func(x: Node) -> bool: return x.mode == S.Mode.CLING).size() == ar.shades.size() - 1, "trong sương mỗi lúc chỉ một bóng bắn")
	await frames(30)
	await shot("8b_siege_fog")
	await frames(60 * 6)
	check(d0.is_on and ar.lit_count() == 2, "đèn đã thắp không tự tắt")
	put(ar.global_position + Vector3(0, 0.2, 0))
	await frames(60 * 5)
	dark = ar.get("_lamps").filter(func(x: Node) -> bool: return not x.is_on)
	(ar.get("_volley") as Array).clear()
	for x in get_nodes_in_group("moth_dust"):
		x.queue_free()
	dark[0].call("_finish_light")
	check(await until(func() -> bool: return boss.visible and boss.mode == M.Mode.COVER, 5.0), "sáng đèn thứ 3 → bướm trắng bạc đáp xuống ôm một đèn")
	var hug: Node3D = boss.lamp
	check(hug != dark[0] and hug.is_on, "không phải đèn vừa thắp")
	put(hug.global_position + Vector3(1.1, 0.2, 0.6))
	await frames(20)
	await shot("8c_fog_cover")
	var hf: float = boss.hp
	for i in 3:
		key(flat(boss.global_position - p.global_position).normalized() * 0.4)
		await attack_tap()
	key(Vector3.ZERO)
	check(boss.hp < hf - 10.0, "chém được lúc nó ôm đèn (%.0f)" % (hf - boss.hp))
	boss.take_hit(9999.0, Vector3.FORWARD)
	check(is_equal_approx(boss.hp, boss.max_hp * 0.32) and boss.state != 6, "nhưng không hạ được trong sương (còn %.0f)" % boss.hp)
	dark[1].call("_finish_light")
	await frames(5)
	check(ar.shade_phase and ar.lit_count() == 4, "thắp vội đèn cuối lúc đang bị ôm: chưa thắng")
	dark[1].call("snuff")
	check(await until(func() -> bool: return not hug.is_on, 5.0), "đèn bị ôm tắt")
	check(await until(func() -> bool: return not boss.visible, 2.0), "bướm tan lại vào sương")
	await frames(50)
	check(ar.shades.size() == 2 and hug.held_by != null, "đèn vừa bị dập cũng có bóng ôm (%d)" % ar.shades.size())
	seen.clear()
	most = 0
	for i in 60 * 11:
		ar.set("_phantom_t", 30.0)
		for x in get_nodes_in_group("moth_phantom"):
			seen[x.get_instance_id()] = true
		most = maxi(most, ar.get_children().filter(func(x: Node) -> bool: return x.get("big") == true and x.call("running")).size())
		await physics_frame
	check(most <= 1, "không bao giờ có 2 sóng lớn cùng lúc")
	check(seen.size() == 2, "rồi 2 sóng từ hai phía (%d)" % seen.size())
	hug.call("_finish_light")
	await frames(60 * 4)
	check(not boss.visible and hug.is_on, "thắp lại: bướm không ôm lần thứ hai")
	dark[1].call("_finish_light")
	check(await until(func() -> bool: return boss.mode == M.Mode.DAZED and boss.visible, 4.0), "đủ 4 đèn → trăng quật bướm xuống")
	check(ar.shades.is_empty(), "hết bóng")
	check(await until(func() -> bool: return is_equal_approx(boss.hp, boss.max_hp * 0.07), 2.0), "mất ngay 25%% máu (còn %.0f / %.0f)" % [boss.hp, boss.max_hp])
	await shot("8b_struck")
	# chém trúng lúc vòng sáng dưới đất còn đang lan: chỉ thân bướm nháy trắng, không phủ trắng tấm phẳng của vòng sáng
	var rings: Array = boss.find_children("*", "MeshInstance3D", true, false).filter(func(m: MeshInstance3D) -> bool: return m.mesh is PlaneMesh)
	(p.find_children("*", "CombatFeelVfx", true, false)[0] as Node).call("flash_enemy_white", boss, 0.12)
	check(not rings.is_empty() and rings.all(func(m: MeshInstance3D) -> bool: return m.material_overlay == null), "vòng sáng không bị phủ trắng (%d vòng)" % rings.size())
	await shot("8c_flash")
	check(await until(func() -> bool: return float(ar.get("_fog").get("_fade")) < 0.01, 2.0), "sương tan sạch, tắt vẽ")
	check(boss.mode == M.Mode.DAZED and boss.get("_daze_len") == 6.0, "choáng 6 giây")
	boss.set("mode", M.Mode.DAZED)
	boss.set("_mt", 1.0)
	boss.set("hp", 300.0)
	boss.take_hit(10.0, Vector3.FORWARD)
	check(not ar.shade_phase and boss.mode == M.Mode.DAZED, "không còn pha sương thứ hai")
	await frames(50)
	boss.take_hit(9999.0, Vector3.FORWARD)
	await frames(60)
	await shot("9_win")
	await until(func() -> bool: return lvl.find_child("Gate_In", true, false).is_open, 5.0)
	check(ar.done and lvl.find_child("Gate_In", true, false).is_open, "hạ bướm → cửa vào mở")
	check(ar.lit_count() == 4 and not bool(lvl.get("death_handled_externally")), "4 đèn sáng lại, chết về sau theo luật thường")
	check(root.get_node("SaveManager").call("is_cleared", ar), "đã lưu: vào lại không phải đánh nữa")
	h.set("immune", false)


## Trong sân không có nước; mép sân và cổng gai sang bãi Cây Trăng giữ được Foxy cho tới khi thắng
func t_edge() -> void:
	ar.set_physics_process(false)      # chỉ thử mép sân, không vào trận
	var water := INF
	for k in root.find_children("WaterKill_*", "", true, false):
		for cs: CollisionShape3D in k.find_children("*", "CollisionShape3D", true, false):
			var pts: Array = []
			if cs.shape is ConvexPolygonShape3D:
				pts = Array((cs.shape as ConvexPolygonShape3D).points)
			else:
				pts = [Vector3.ZERO]
			for q: Vector3 in pts:
				var g := cs.global_transform * q
				water = minf(water, Vector2(g.x - ar.global_position.x, g.z - ar.global_position.z).length())
	check(water > 25.0, "mặt nước gần nhất cách tâm sân %.1f m" % water)
	var gate := root.find_child("Gate_Out", true, false)
	check(gate != null and not gate.get("is_open"), "cổng gai sang bãi cây đang đóng")
	var worst := 99.0
	var far := 99.0
	for x: float in [153.0, 157.0, 160.0, 161.0, 162.0, 164.0, 166.0, 168.0, 170.0, 170.8, 171.4, 172.0, 173.0, 175.0, 179.0]:
		put(Vector3(x, 1.3, 45.0))
		key(Vector3(0, 0, -1))
		await frames(20)
		Input.action_press("jump")
		await frames(12)
		Input.action_press("dash")
		await frames(4)
		Input.action_release("dash")
		Input.action_release("jump")
		await frames(80)
		worst = minf(worst, p.global_position.y)
		far = minf(far, p.global_position.z)
		if not p.is_on_floor():
			worst = -9.0
	key(Vector3.ZERO)
	check(worst > 0.3 and far > 35.0, "nhảy + lướt về phía bắc ở 15 chỗ: không rơi, không lọt qua cổng gai (thấp nhất y=%.2f, xa nhất z=%.1f)" % [worst, far])


## Chỉ để xem hình: đòn quạt phấn từng nhịp + cặp mắt trong sương (cần cửa sổ, --shots)
## Cái bóng: đèn nào tắt đèn đó có một bóng, đứng yên tại đèn mà bắn theo nhịp riêng, bị phá thì bướm khựng
func t_shade() -> void:
	var h := p.get_node("Health")
	await enter()
	put(Vector3(166, 1.3, 49))
	await until(func() -> bool: return not lamp("N").is_on, 6.0)
	var s: Node3D = ar.shades[0]
	var at := lamp("N").global_position
	check(s.mode == S.Mode.PEEL and s.global_position.distance_to(boss.global_position) < 2.0, "bóng tuột ra từ chỗ bướm")
	await frames(20)
	await shot("s1_peel")
	check(await until(func() -> bool: return s.mode == S.Mode.CLING, 2.0), "quấn lấy đèn")
	# --- bắn ngay, dù Foxy ở ngoài tối; không chờ bướm
	p.set("cinematic_lock", false)
	h.set("immune", false)
	h.call("heal_full")
	var t0 := Engine.get_physics_frames()
	check(await until(func() -> bool: return get_first_node_in_group("enemy_projectile") != null, 6.0), "bắn phát đầu")
	var t1 := (Engine.get_physics_frames() - t0) / 60.0
	print("       phát đầu sau khi quấn xong đèn %.1f s (bướm đang: %s)" % [t1, M.Mode.keys()[boss.mode]])
	boss.process_mode = Node.PROCESS_MODE_DISABLED
	boss.set("mode", M.Mode.APPROACH)
	ar.call("_clear_dust")
	h.call("heal_full")
	h.set("_invuln", 0.0)
	check(await until(func() -> bool: return s.mode == S.Mode.CHARGE, 5.0), "vài giây sau bắn tiếp, không chờ bướm xong đòn")
	check(lamp("N").held_by == s and s.global_position.distance_to(at) < 0.4, "đứng yên tại đèn, lúc bắn đèn vẫn bị giữ")
	await frames(45)
	await shot("s2_charge")
	check(await until(func() -> bool: return get_first_node_in_group("enemy_projectile") != null, 1.0), "phóng quả cầu")
	await frames(18)
	await shot("s3_orb")
	check(await until(func() -> bool: return int(h.hp) < int(h.max_hp), 2.5) and int(h.hp) == int(h.max_hp) - 8, "đứng yên → trúng, −8 máu (%d)" % h.hp)
	check(p.velocity.length() < 1.0 and String(p.fsm.current_state.name).to_lower() != "hurt", "đòn nhẹ: không bị đẩy lùi")
	await until(func() -> bool: return s.mode == S.Mode.CHARGE, 5.0)
	await until(func() -> bool: return get_first_node_in_group("enemy_projectile") != null, 2.0)
	var hp0 := int(h.hp)
	h.set("_invuln", 0.0)
	key(flat(s.global_position - p.global_position).normalized().cross(Vector3.UP))
	await frames(30)
	key(Vector3.ZERO)
	await frames(60)
	check(int(h.hp) == hp0, "bước ngang là né được")
	# --- trú trong vùng sáng của đèn khác cũng bị bắn
	put(lamp("E").global_position + Vector3(-1.0, 0.2, 0.5))
	h.set("_invuln", 0.0)
	check(await until(func() -> bool: return int(h.hp) < hp0, 8.0), "trú trong đèn khác vẫn bị bắn")
	# --- chém lúc đang gom: mất quả cầu
	h.set("immune", true)
	await until(func() -> bool: return s.mode == S.Mode.CHARGE, 6.0)
	await frames(20)
	s.take_hit(1.0, Vector3.FORWARD)
	await frames(60)
	check(s.mode == S.Mode.GONE and get_first_node_in_group("enemy_projectile") == null and lamp("N").held_by == null, "chém lúc đang gom: tan, mất luôn quả cầu, đèn được thả")
	# --- bỏ đi không thắp → tụ lại
	check(await until(func() -> bool: return s.mode == S.Mode.CLING, 10.0), "bỏ đi không thắp: 8 giây sau bóng tụ lại")
	# --- quạt trả đạn
	await until(func() -> bool: return get_first_node_in_group("enemy_projectile") != null, 8.0)
	get_first_node_in_group("enemy_projectile").call("fan_deflect", p.global_position)
	boss.process_mode = Node.PROCESS_MODE_INHERIT
	boss.set("mode", M.Mode.HOVER)
	check(await until(func() -> bool: return s.mode == S.Mode.GONE, 3.0), "quạt trả quả cầu → bóng tan")
	await frames(14)
	await shot("s5_ink")
	check(await until(func() -> bool: return boss.mode == M.Mode.FLINCH, 1.5), "vệt đen chảy về → bướm khựng")
	await frames(16)
	await shot("s6_flinch")
	check(boss.is_in_group("enemy"), "lúc khựng chém được")
	check(await until(func() -> bool: return boss.mode != M.Mode.FLINCH, 2.5), "khựng ngắn rồi bay tiếp")
	put(lamp("N").global_position + Vector3(0, 0.2, 1.6))
	sw.call("obtain")
	check(await until(func() -> bool: return lamp("N").is_on, 4.0), "bóng tan → thắp lại được")
	await frames(3)
	check(ar.shades.is_empty(), "đèn sáng → hết bóng của đèn đó")
	# --- để mặc bướm dập: bao nhiêu đèn tắt là bấy nhiêu bóng, bóng cũ không đi đâu cả
	put(Vector3(166, 1.3, 49))
	var ok := true
	var stay := {}
	var most := 0
	for i in 60 * 40:
		sw.set("count", 8)
		await physics_frame
		var dark: Array = ar.get("_lamps").filter(func(x: Node) -> bool: return not x.is_on)
		var live: Array = ar.shades.filter(func(x: Variant) -> bool: return is_instance_valid(x) and not x.is_queued_for_deletion())
		ok = ok and dark.size() == live.size() and dark.all(func(l: Node) -> bool: return live.any(func(x: Node) -> bool: return x.lamp == l))
		for x in live:
			if x.is_solid():
				ok = ok and x.global_position.distance_to(x.lamp.global_position) < 0.5
				stay[x.lamp] = x if not stay.has(x.lamp) else stay[x.lamp]
				ok = ok and stay[x.lamp] == x
		most = maxi(most, live.size())
		if most >= 3:
			break
	check(ok and most == 3, "số đèn tắt = số bóng ở mọi lúc, bóng nào ở nguyên đèn đó (tới %d bóng)" % most)
	await frames(60)
	await shot("s7_three")
	h.set("immune", false)


## Nhịp đòn quạt: chỉ ánh sáng ngắt được, chém / phá bóng không làm chậm hay hủy; chạy xa thì bị đuổi, ở gần thì được nghỉ
func t_beat() -> void:
	await enter()
	await until(func() -> bool: return not lamp("N").is_on, 6.0)
	p.get_node("Health").set("immune", true)
	await frames(100)
	var telegraph := func(foxy: Vector3) -> void:
		ar.call("_clear_dust")
		put(foxy)
		boss.global_position = Vector3(166, ar.global_position.y, 47)
		boss.set("_alt", 0.4)
		boss.set("hp", 690.0)
		boss.set("_fans_left", 1)
		boss.set("_chain", false)
		boss.set("_chased", false)
		boss.set("_flinch_due", false)
		boss.call("_go", M.Mode.TELEGRAPH)
	for x in ar.shades.duplicate():
		x.recall()
	ar.shades.clear()
	# --- chém liên tục lúc gồng
	await telegraph.call(Vector3(166, 1.3, 51))
	var n := 0
	while boss.mode == M.Mode.TELEGRAPH and n < 180:
		if n % 8 == 4:
			boss.take_hit(5.0, Vector3.FORWARD)
		n += 1
		await physics_frame
	check(boss.mode == M.Mode.FAN and n <= 66 and boss.hp < 670.0, "chém liên tục: vẫn mất máu, gồng đúng nhịp (%.2f s)" % (n / 60.0))
	check(await until(func() -> bool: return not ar.get_children().filter(func(x: Node) -> bool: return x.has_method("running")).is_empty(), 1.0), "và vẫn quạt ra sóng")
	# --- ở gần: đứng thở đủ
	await until(func() -> bool: return boss.mode == M.Mode.RECOVER, 2.0)
	n = 0
	while boss.mode == M.Mode.RECOVER and n < 200:
		n += 1
		await physics_frame
	check(n >= 78 and boss.mode == M.Mode.HOVER, "Foxy ở gần: bướm đứng thở (%.2f s)" % (n / 60.0))
	# --- chạy xa: đuổi theo quạt tiếp, nhưng chỉ một lần
	await telegraph.call(Vector3(166, 1.3, 51))
	await until(func() -> bool: return boss.mode == M.Mode.FAN, 2.0)
	put(Vector3(166, 1.3, 60))
	await until(func() -> bool: return boss.mode == M.Mode.RECOVER, 2.0)
	check(await until(func() -> bool: return boss.mode == M.Mode.APPROACH, 0.6), "Foxy chạy xa: khỏi nghỉ, đuổi theo ngay")
	await until(func() -> bool: return boss.mode == M.Mode.FAN, 5.0)
	put(Vector3(166, 1.3, 39))
	await until(func() -> bool: return boss.mode == M.Mode.RECOVER, 2.0)
	check(not await until(func() -> bool: return boss.mode == M.Mode.APPROACH, 1.0), "chỉ đuổi thêm một lần")
	# --- phá bóng lúc gồng: quạt xong mới khựng
	ar.call("shed_shadow", lamp("N"))
	await frames(60)
	ar.shades[0].set("_cool", 60.0)
	await telegraph.call(Vector3(166, 1.3, 51))
	await frames(5)
	ar.shades[0].take_hit(5.0, Vector3.FORWARD)
	await frames(45)
	check(boss.mode == M.Mode.TELEGRAPH, "phá bóng lúc gồng: không ngắt đòn")
	check(await until(func() -> bool: return boss.mode == M.Mode.FAN, 1.0) and await until(func() -> bool: return boss.mode == M.Mode.FLINCH, 1.0), "quạt xong rồi mới khựng")
	# --- ánh sáng thì ngắt được
	await until(func() -> bool: return boss.mode == M.Mode.HOVER, 3.0)
	await telegraph.call(Vector3(166, 1.3, 51))
	await frames(20)
	boss.global_position = lamp("N").global_position + Vector3(2.5, 0, 3)
	lamp("N").call("_finish_light")
	await frames(3)
	check(boss.mode == M.Mode.DAZED, "thắp đèn ngay cạnh: ngắt đòn, lóa")


## Cảnh chuyển pha: từng nhịp đúng thứ tự, Foxy an toàn, lần đánh lại ngắn hơn
func t_turn() -> void:
	var h := p.get_node("Health")
	await enter()
	await until(func() -> bool: return not lamp("N").is_on, 6.0)
	h.set("immune", true)
	await frames(200)
	for l in ar.get("_lamps"):
		if l != lamp("N"):
			l.call("force_lit")
	h.set("immune", false)
	h.call("heal_full")
	h.set("_invuln", 0.0)
	put(Vector3(173, 1.3, 51))      # đứng gần đèn đông: đèn này phải là ngọn còn lại
	boss.global_position = Vector3(171, ar.global_position.y, 52)
	boss.set("_alt", 0.1)
	boss.call("_go", M.Mode.RECOVER)
	await frames(10)
	sw.call("obtain")
	var n0: int = sw.count
	p.set("camera_focus_enabled", true)
	boss.take_hit(9999.0, Vector3.FORWARD)
	check(ar.turning and boss.mode == M.Mode.ROAR, "chạm mốc 50% → vào cảnh chuyển pha")
	await frames(2)
	check(get_first_node_in_group("enemy_projectile") == null and ar.shades.is_empty(), "cầu, phấn, bóng pha 1 dọn sạch")
	var t := 0
	var log := {}
	var lits := [ar.lit_count()]
	var pics := {50: 1, 88: 2, 100: 3, 121: 4, 140: 5, 163: 6, 176: 7, 200: 8}
	while (ar.turning or p.get("cinematic_lock")) and t < 60 * 8:
		if boss.global_position.distance_to(ar.global_position) < 0.3 and not log.has("tâm"):
			log["tâm"] = t
		if ar.lit_count() != lits[-1]:
			lits.append(ar.lit_count())
			log["đèn%d" % ar.lit_count()] = t
		if ar.shade_phase and not log.has("sương"):
			log["sương"] = t
		if not ar.turning and not log.has("xong"):
			log["xong"] = t
		if dir != "" and pics.has(t):
			await shot("t%02d" % pics[t])
		t += 1
		await physics_frame
	log["trả lại điều khiển"] = t
	print("       ", log)
	check(lits == [3, 2, 1] or lits == [4, 3, 2, 1], "đèn tắt lần lượt từng ngọn (%s)" % [lits])
	check(log.get("tâm", 999) < log.get("đèn2", 0) and log.get("đèn1", 999) < log.get("sương", 0), "thứ tự: về giữa sân → tắt đèn → sương")
	check(lamp("E").is_on and ar.shades.size() == 3, "ngọn còn lại là đèn gần Foxy, ba bóng ở ba đèn kia")
	check(t < 60 * 4.2, "khóa điều khiển ngắn (%.1f s)" % (t / 60.0))
	check(int(h.hp) == int(h.max_hp) and sw.count >= n0, "Foxy không mất máu, ánh sáng không tàn (%d → %d)" % [n0, sw.count])
	check(not p.get("cinematic_lock") and not p.get("is_camera_locked"), "camera trả về Foxy")
	var w := 0
	while get_first_node_in_group("moth_phantom") == null and w < 400:
		w += 1
		await physics_frame
	check(w >= 20 and w < 200, "điều khiển lại được rồi mới tới sóng đầu (%.1f s)" % (w / 60.0))
	# --- lần đánh lại
	p.set("camera_focus_enabled", false)
	ar.call("reset_fight")
	await frames(20)
	put(Vector3(173, 1.3, 50))
	await until(func() -> bool: return ar.fighting, 3.0)
	await frames(120)
	h.set("immune", true)
	boss.call("_go", M.Mode.RECOVER)
	boss.set("_alt", 0.1)
	await frames(3)
	boss.take_hit(9999.0, Vector3.FORWARD)
	t = 0
	while ar.turning and t < 400:
		t += 1
		await physics_frame
	check(t < 60 * 2.6 and ar.shade_phase and ar.lit_count() == 1, "đánh lại: cảnh rút ngắn (%.1f s)" % (t / 60.0))
	h.set("immune", false)


## Pha 1 (góp ý 25/12/2026): bướm chỉ choáng vì đèn người chơi vừa thắp; mọi đèn tắt đều do nó đáp xuống ôm – không có gì tự xảy ra
func t_fair() -> void:
	await enter()
	await until(func() -> bool: return not lamp("N").is_on, 6.0)
	p.get_node("Health").set("immune", true)
	await frames(60)
	put(Vector3(166, 1.3, 49))
	for l in ar.get("_lamps"):
		l.call("force_lit")
	for x in ar.shades.duplicate():
		x.recall()
	ar.shades.clear()
	# giữ đủ 4 đèn 15 giây (không cho nó đi dập)
	var bad := 0
	for i in 60 * 15:
		sw.set("count", 8)
		if boss.mode == M.Mode.TO_LAMP:
			boss.set("_last_snuff", true)
			boss.call("_go", M.Mode.HOVER)
		bad += int(boss.mode == M.Mode.DAZED)
		await physics_frame
	check(bad == 0 and ar.lit_count() == 4, "đủ 4 đèn 15 giây: bướm không tự choáng, đèn không tự tắt (%d)" % ar.lit_count())
	# để nó đánh tự nhiên 40 giây: đèn nào tắt cũng phải qua động tác ôm
	var lits := 4
	var hugged := 0
	var silent := 0
	var pm: int = boss.mode
	for i in 60 * 40:
		sw.set("count", 8)
		boss.set("hp", 690.0)
		var n: int = ar.lit_count()
		if n < lits:
			if pm == M.Mode.COVER and lits - n == 1:
				hugged += 1
			else:
				silent += 1
		if n <= 1:      # thắp lại từ xa để trận còn tiếp
			for l in ar.get("_lamps"):
				l.call("force_lit")
			for x in ar.shades.duplicate():
				x.recall()
			ar.shades.clear()
			n = 4
		lits = n
		pm = boss.mode
		await physics_frame
	check(hugged >= 3 and silent == 0, "đèn chỉ tắt vì bướm ôm, mỗi lần một ngọn (%d lần, tắt im lặng %d)" % [hugged, silent])
	# cuối trận: hết choáng vì trăng quật cũng không thổi tắt đèn
	for l in ar.get("_lamps"):
		l.call("force_lit")
	boss.set("stage", 1)
	boss.call("daze", 0.6, true)
	await until(func() -> bool: return boss.mode == M.Mode.HOVER, 4.0)
	await frames(10)
	check(ar.lit_count() == 4, "vùng dậy sau cú trăng quật: đèn vẫn sáng")


func t_look() -> void:
	await enter()
	await until(func() -> bool: return not lamp("N").is_on, 6.0)
	p.get_node("Health").set("immune", true)
	await frames(330)
	for x in ar.shades.duplicate():
		x.call("burn")
	ar.shades.clear()
	put(Vector3(166, 1.3, 52))
	boss.global_position = Vector3(166, ar.global_position.y, 47)
	boss.set("_facing", 0.0)
	boss.set("_alt", 0.4)
	boss.set("_fans_left", 1)
	boss.set("_chain", false)
	boss.call("_go", M.Mode.TELEGRAPH)
	await frames(18)
	await shot("f1")
	await frames(28)
	await shot("f2")
	await until(func() -> bool: return boss.mode == M.Mode.FAN, 2.0)
	for i in 4:
		await frames(12)
		await shot("f%d" % (3 + i))
	await frames(60)
	await shot("f7")
	boss.set("stage", 0)
	boss.call("_go", M.Mode.RECOVER)
	boss.take_hit(9999.0, Vector3.FORWARD)
	await until(func() -> bool: return ar.shade_phase, 4.0)
	await frames(330)
	var held: Node3D = ar.shades[0].lamp
	put(held.global_position + Vector3(0, 0.2, 6.5))
	sw.call("obtain")
	await frames(40)
	await shot("f8")
	put(held.global_position + Vector3(0.4, 0.2, 1.8))
	sw.call("obtain")
	await until(func() -> bool: return ar.shades[0].get("_squeeze") > 0.8, 3.0)
	await frames(6)
	await shot("f9")
	ar.set("_phantom_t", 60.0)
	(ar.get("_volley") as Array).clear()
	var on: Node3D = ar.get("_lamps").filter(func(x: Node) -> bool: return x.is_on)[0]
	put(on.global_position + Vector3(0, 0.2, 1.5))
	await until(func() -> bool: return ar.shades.any(func(x: Node) -> bool: return x.mode == S.Mode.CHARGE), 9.0)
	await frames(48)
	await shot("f8b")
	await until(func() -> bool: return get_first_node_in_group("enemy_projectile") != null, 2.0)
	await frames(20)
	await shot("f8c")
	put(Vector3(166, 1.3, 49))
	sw.call("obtain")
	await until(func() -> bool:
		sw.set("count", 8)
		return get_first_node_in_group("moth_phantom") == null, 5.0)
	await until(func() -> bool:
		sw.set("count", 8)
		return get_first_node_in_group("moth_phantom") != null, 9.0)
	await frames(70)
	await shot("f10")
	await frames(35)
	await shot("f11")


## Chỉ để xem hình: hai cổng lúc mở / khóa, và cảnh lia camera khi thắng
func t_gates() -> void:
	p.get_node("Health").set("immune", true)
	var gi: Node3D = lvl.find_child("Gate_In", true, false)
	put(gi.global_position + Vector3(1, 0.3, 3.5))
	await frames(60)
	await shot("g1_in_open")
	await enter()
	put(gi.global_position + Vector3(0.5, 0.3, -3.5))
	await frames(70)
	await shot("g3_in_closed")
	await until(func() -> bool: return boss.mode == M.Mode.HOVER, 6.0)
	put(Vector3(166, 1.3, 53))
	await frames(60)
	await shot("g8_arena")


func t_lose() -> void:
	await enter()
	await until(func() -> bool: return not lamp("N").is_on, 6.0)
	var mood: Node = lvl.find_child("ForestMood", true, false)
	var env: Environment = lvl.get_node("Environment/WorldEnvironment").environment
	var sun: DirectionalLight3D = lvl.get_node("Environment/Sun")
	var h := p.get_node("Health")
	h.set("immune", true)
	boss.process_mode = Node.PROCESS_MODE_DISABLED
	for x in ar.shades.duplicate():
		x.queue_free()
	ar.shades.clear()
	lamp("N").call("force_lit")
	await frames(120)
	var amb: float = env.ambient_light_energy
	var sun_e: float = sun.light_energy
	put(Vector3(166, 1.3, 51))
	var lv := [amb]
	await shot("d4")
	for n in ["W", "N", "E"]:
		lamp(n).call("snuff")
		sw.call("obtain")
		await frames(4)
		check(env.ambient_light_energy < lv[-1] * 0.5, "đèn vừa tắt: cả sân chớp tối")
		await frames(130)
		lv.append(env.ambient_light_energy)
		await shot("d%d" % ar.lit_count())
	check(lv[0] > lv[1] and lv[1] > lv[2] and lv[2] > lv[3] and sun.light_energy < sun_e * 0.6, "tối dần theo từng đèn (%s)" % [lv.map(func(v: float) -> float: return snappedf(v, 0.01))])
	# đòn quạt phấn lúc chỉ còn 2 đèn vẫn phải đọc được (xem ảnh d2_fan)
	if dir != "":
		lamp("E").call("force_lit")
		await frames(100)
		boss.process_mode = Node.PROCESS_MODE_INHERIT
		boss.global_position = Vector3(166, ar.global_position.y, 45)
		boss.set("_facing", 0.0)
		boss.set("_alt", 0.4)
		boss.set("_fans_left", 1)
		boss.call("_go", M.Mode.TELEGRAPH)
		await frames(46)
		await shot("d2_fan")
		boss.call("_go", M.Mode.RECOVER)
		boss.process_mode = Node.PROCESS_MODE_DISABLED
		lamp("E").call("snuff")
		await frames(130)
	check(ar.get("_fog").level > 0.2 and ar.get("_fog").thickness_at(p.global_position) < 0.75, "còn 1 đèn: sương mỏng, chưa cắn")
	boss.process_mode = Node.PROCESS_MODE_INHERIT
	boss.call("_go", M.Mode.HOVER)
	lamp("S").call("snuff")
	sw.call("obtain")
	check(await until(func() -> bool: return boss.mode == M.Mode.LOOM, 3.0), "tắt sạch → bướm thôi ra đòn, lượn quanh")
	await frames(110)
	check(ar.get("_arrow") != null and ar.get("_ember").visible, "còn đủ đom đóm: đốm sáng + mũi tên chỉ đèn gần nhất")
	await shot("d0")
	# cứu được
	put(lamp("S").global_position + Vector3(0, 0.2, 1.7))
	sw.call("obtain")
	check(await until(func() -> bool: return lamp("S").is_on, 4.0), "còn ánh sáng: thắp lại được một đèn")
	check(await until(func() -> bool: return boss.mode != M.Mode.LOOM, 2.0), "bướm trở lại đánh")
	for x in ar.get("_lamps"):
		x.call("snuff")
	sw.count = 2
	h.set("immune", false)
	put(Vector3(166, 1.3, 49))
	var t0 := Engine.get_physics_frames()
	check(await until(func() -> bool: return sw.count == 0, 3.5), "hết ánh sáng giữa sân tối")
	check(await until(func() -> bool: return sw.mind > 0.5, 6.0) and boss.mode == M.Mode.LOOM, "mất tỉnh táo dần")
	check(not ar.get("_ember").visible, "hết cách cứu: không chỉ đèn nữa")
	await shot("d0b")
	check(await until(func() -> bool: return boss.mode == M.Mode.EXECUTE, 6.0) and sw.mind >= 0.99, "đỉnh điểm → bướm lao xuống (%.1f s sau khi hết cách cứu)" % ((Engine.get_physics_frames() - t0) / 60.0))
	await frames(30)
	await shot("a_execute")
	check(await until(func() -> bool: return int(h.hp) <= 0, 4.0), "kết liễu")
	check(await until(func() -> bool: return int(h.hp) == int(h.max_hp) and p.global_position.z > 74.0, 12.0), "hồi sinh ở trạm nghỉ, đầy máu (%s)" % p.global_position)
	await frames(90)
	check(absf(env.ambient_light_energy - amb) < 0.01 and absf(sun.light_energy - sun_e) < 0.01 and ar.get("_fog").level == 0.0, "sân sáng lại như cũ, sương tan")
	check(current_scene == lvl and not ar.fighting and ar.lit_count() == 4, "không về Menu, sân về như lúc đầu")
	check(sw.count >= 6, "có sẵn đom đóm để vào lại (%d)" % sw.count)
	check(lvl.find_child("Gate_In", true, false).is_open, "cửa vào mở lại")
	var fsm = p.get("fsm")
	check(String(fsm.current_state.name).to_lower() != "dead", "Foxy đứng dậy (%s)" % fsm.current_state.name)
	await enter()
	await frames(20)
	check(ar.fighting and is_equal_approx(boss.hp, boss.max_hp) and boss.stage == 0, "vào lại: đánh từ đầu, bướm đầy máu")


## Như bot thường nhưng lúc rảnh thì trú trong đèn sáng gần nhất và không đuổi chém bóng đang vây (người chơi thận trọng)
func t_hide() -> void:
	hide = true
	await t_bot()
	hide = false


func t_bot() -> void:
	await enter()
	var h := p.get_node("Health")
	var t := 0
	var tap := 0
	var lost := 0
	var deaths := 0
	var last_hp := int(h.hp)
	var fog_f := 0
	var end_f := 0
	var log := {}
	var pm := -1
	var seen_orb := {}
	var rest := 0.0          # hide: còn nán lại trong đèn bấy nhiêu giây
	var was_in := false
	var sieges := 0
	var was_siege := 0
	var guards := 0
	var dash_cd := 0
	# phản xạ (giây) và tỉ lệ né hụt – gần với người chơi thật hơn một con bot hoàn hảo
	var react := 0.12
	var miss := 0.35
	while not ar.done and t < 60 * 420:
		t += 1
		dash_cd -= 1
		var inn: bool = ar.fighting and ar.call("lit_at", p.global_position)
		if inn and not was_in:
			rest = 4.0
		was_in = inn
		rest -= 1.0 / 60.0
		var sg: int = ar.shades.filter(func(x: Variant) -> bool: return is_instance_valid(x) and x.mode == S.Mode.CHARGE).size()
		sieges += maxi(0, sg - was_siege)
		was_siege = sg
		if ar.fighting and not ar.shade_phase:
			guards += ar.shades.filter(func(x: Variant) -> bool: return is_instance_valid(x) and x.is_solid()).size()
		for x in get_nodes_in_group("enemy_projectile"):
			seen_orb[x.get_instance_id()] = true
		if ar.shade_phase:
			fog_f += 1
		elif boss != null and is_instance_valid(boss) and boss.stage > 0:
			end_f += 1
		var hp := int(h.hp)
		if hp < last_hp:
			lost += last_hp - hp
		if hp <= 0 and last_hp > 0:
			deaths += 1
		last_hp = hp
		if boss != null and is_instance_valid(boss) and boss.mode != pm:
			pm = boss.mode
			log[pm] = int(log.get(pm, 0)) + 1
		if not ar.fighting:
			key(flat(ar.global_position - p.global_position).normalized())
			await physics_frame
			continue
		var goal := Vector3.INF
		var hit := false
		var stop := 0.0
		var lit := []
		var dark := []
		for x in ar.get("_lamps"):
			(lit if x.is_on else dark).append(x)
		var near := func(a: Array) -> Node3D:
			var b: Node3D = null
			for x in a:
				if b == null or x.global_position.distance_to(p.global_position) < b.global_position.distance_to(p.global_position):
					b = x
			return b
		var bpos: Vector3 = boss.global_position
		var bd: float = flat(bpos - p.global_position).length()
		var dodge := Vector3.ZERO
		if boss.mode == M.Mode.FAN and bd < 9.0 and dash_cd <= 0 and boss.get("_mt") > react - 0.2:
			var side: Vector3 = boss.call("forward").cross(Vector3.UP)
			dodge = -side if side.dot(p.global_position - bpos) < 0.0 else side
		for x in get_nodes_in_group("enemy_projectile"):
			var od := flat(p.global_position - x.global_position)
			if od.length() < 3.6 and od.normalized().dot((x.velocity as Vector3).normalized()) > 0.8 and dash_cd <= 0:
				dodge = (x.velocity as Vector3).normalized().cross(Vector3.UP)
		for x in get_nodes_in_group("moth_dust"):
			if x.get("big") == true and x.call("running") and dash_cd <= 0:
				var lp: Vector3 = x.to_local(p.global_position)
				var gap := Vector2(lp.x, lp.z).length() - float(x.get("_front"))
				if gap > 0.0 and gap < 2.2 and absf(atan2(lp.x, lp.z)) < deg_to_rad(21.0):
					dodge = flat(x.global_position - p.global_position).normalized()   # lướt xuyên đầu sóng
		if dodge != Vector3.ZERO and randf() > miss:
			Input.action_release("attack")
			key(dodge)
			Input.action_press("dash")
			await frames(2)
			Input.action_release("dash")
			dash_cd = 45
			await frames(14)
			t += 16
			if ar.shade_phase:
				fog_f += 16
			continue
		elif dodge != Vector3.ZERO:
			dash_cd = 50   # người chơi hụt nhịp né này
		if boss.active and (boss.mode in [M.Mode.DAZED, M.Mode.COVER] or (boss.mode == M.Mode.FLINCH and bd < 9.0)):
			goal = bpos
			stop = 1.5
			hit = bd < 2.7
		elif hide and rest > 0.0 and ar.call("lit_at", p.global_position):
			goal = p.global_position
			stop = 1.0
		elif not dark.is_empty() and (sw.count >= 3 or lit.is_empty()):
			var l: Node3D = near.call(dark)
			goal = l.global_position
			stop = 1.4
			if l.held_by != null:      # bóng ôm đèn: chém nó trước
				goal = l.held_by.global_position
				stop = 1.5
				hit = flat(goal - p.global_position).length() < 2.6
		elif not dark.is_empty():
			goal = near.call(lit).global_position
			stop = 3.0
		elif boss.active and boss.mode in [M.Mode.RECOVER, M.Mode.FAN] and (not hide or bd < 6.0):
			goal = bpos
			stop = 1.5
			hit = bd < 2.7
		elif hide and not lit.is_empty():
			goal = near.call(lit).global_position
			stop = 2.0
		else:
			goal = ar.global_position
			stop = 2.0
		for x in ar.shades:      # bóng đang vây sát bên: bước ra chém
			if not hide and x.is_solid() and x.mode != S.Mode.CLING and flat(x.global_position - p.global_position).length() < 4.5 and not hit:
				goal = x.global_position
				stop = 1.5
				hit = flat(goal - p.global_position).length() < 2.6
		var to := flat(goal - p.global_position)
		key(to.normalized() if to.length() > stop else to.normalized() * (0.3 if hit else 0.0))
		tap = (tap + 1) % 16
		if hit and tap < 3:
			Input.action_press("attack")
		else:
			Input.action_release("attack")
		if dir != "" and t % 600 == 0:
			await shot("bot_%03d" % (t / 60))
		await physics_frame
	key(Vector3.ZERO)
	Input.action_release("attack")
	check(ar.done, "bot thắng trận bằng Kiếm: %.0f s, mất %d máu, gục %d lần" % [t / 60.0, lost, deaths])
	print("       pha 1 %.0f s · pha sương %.0f s · kết %.0f s" % [(t - fog_f - end_f) / 60.0, fog_f / 60.0, end_f / 60.0])
	print("       pha 1: trung bình %.1f bóng cùng lúc" % (guards / maxf(float(t - fog_f - end_f), 1.0)))
	print("       lượt theo trạng thái: ôm đèn %d · quạt %d · lóa %d · gầm %d · bóng gom cầu %d, bắn %d · khựng vì mất bóng %d" % [log.get(M.Mode.COVER, 0), log.get(M.Mode.FAN, 0), log.get(M.Mode.DAZED, 0), log.get(M.Mode.ROAR, 0), sieges, seen_orb.size(), log.get(M.Mode.FLINCH, 0)])


func t_debug() -> void:
	var warp: GDScript = load("res://components/debug/debug_warp.gd")
	check(not lvl.has_node("DebugWarp"), "autotest / game thường không tự có bảng")
	check(not warp.call("wanted", self), "không phải chạy chơi từ editor → tắt")
	set_meta(&"debug_warp", true)
	check(warp.call("wanted", self) == OS.has_feature("editor"), "chỉ bật khi OS.has_feature(\"editor\")")
	var list: Array = warp.call("targets", lvl)
	check(list.size() == 9, "có %d khu để chọn" % list.size())
	for q: Array in list:
		var ok: bool = warp.call("warp_to", lvl, q[1])
		await frames(45)
		var on := p.is_on_floor()
		check(ok and on and sw.count >= 7, "tới '%s' – đứng trên đất, có đom đóm (%s)" % [q[0], p.global_position.snapped(Vector3.ONE * 0.1)])
	# đang đánh mà dịch chuyển: trận trả về như cũ
	await enter()
	await frames(60)
	warp.call("warp_to", lvl, "Checkpoint05")
	await frames(10)
	check(not ar.fighting and ar.lit_count() == 4 and not boss.visible, "dịch chuyển giữa trận → trận tự dừng")
	var d: Node = lvl.get_node("DebugStart")
	d.set("start_at", 7)
	d.call("_go", lvl)
	await frames(30)
	check(p.global_position.distance_to(lvl.get_node("Gameplay/Checkpoint05").global_position) < 4.0, "start_at = trạm nghỉ trước Bướm đêm")
	var bar: Node = warp.new()
	lvl.add_child(bar)
	bar.call("toggle")
	await process_frame
	check(paused and bar.get("_panel").visible, "F1 mở bảng, game dừng")
	await shot("b_panel")
	bar.call("toggle")
	check(not paused, "đóng bảng, chơi tiếp")
	bar.queue_free()
