extends SceneTree
## P6 map Rừng đêm – Cổng gai cổ (3 khóa – 3 đèn), nhánh sương, bãi đánh 2 đợt.
## Chạy: godot --headless --fixed-fps 60 --path . --script res://tests/forest_night_gate_autotest.gd
## Thêm `-- --shots=<thư mục>` (có renderer) để chụp ảnh từng chỗ.

var fails := 0
var lvl: Node3D
var p: CharacterBody3D
var shots := ""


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
	RenderingServer.render_loop_enabled = true
	for i in 3:
		await process_frame
	root.get_texture().get_image().save_png("%s/%s.png" % [shots, n])
	print("shot ", n)
	RenderingServer.render_loop_enabled = false


func node(n: String) -> Node:
	return lvl.find_child(n, true, false)


func put(x: float, z: float, wait := 50) -> void:
	p.global_position = Vector3(x, 1.3, z)
	p.velocity = Vector3.ZERO
	await frames(wait)


func _initialize() -> void:
	_run.call_deferred()


func _load(fresh := true) -> void:
	lvl = load("res://levels/forest/forest_night.tscn").instantiate()
	for n in lvl.find_children("*", "", true, false):   # map mặc định chơi lại từ đầu mỗi lần mở (NightLock)
		if "fresh_start" in n:
			n.set("fresh_start", fresh)
	root.add_child(lvl)
	current_scene = lvl
	p = lvl.get_node("Player")
	p.get_node("Health").set("immune", true)
	await frames(20)


func _run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			shots = a.trim_prefix("--shots=")
	if shots != "":
		RenderingServer.render_loop_enabled = false
	var sm := root.get_node("SaveManager")
	var saved: Array = (sm.call("get_value", "progress_world", "cleared_nodes", []) as Array).duplicate()
	sm.call("set_value", "progress_world", "cleared_nodes", [])
	await _load()
	_paths()
	await _play()
	# vào lại màn: đèn đã lưu → cổng mở sẵn, bãi đánh xong, gai quanh đèn biến mất
	lvl.free()
	await _load(false)
	await frames(10)
	var g := node("Gate_Ancient")
	check(g.get("is_open") and (g.get("_shape") as CollisionShape3D).disabled, "vào lại màn: cổng vẫn mở")
	check(node("Arena_P6").get("done") and node("LampThorns").get("is_open"), "vào lại màn: bãi đánh đã xong")
	sm.call("set_value", "progress_world", "cleared_nodes", saved)
	print("DONE fails=%d" % fails)
	quit(1 if fails > 0 else 0)


## Lối đi thông (quét hình trụ cỡ Foxy dọc tim đường) và cổng chắn thật
func _paths() -> void:
	var sp := lvl.get_world_3d().direct_space_state
	var cy := CylinderShape3D.new()
	cy.radius = 0.7
	cy.height = 1.4
	var L: Script = load("res://tools/forest_night_layout.gd")
	var routes := {
		"đường chính tới sân": [[86, 41.5], [78, 39.8], [70, 37]],
		"nhánh sương": L.get("P6_BRANCH"),
		"lối bãi đánh": [[64, 38], [60, 37.5], [52, 36], [42, 32], [28.5, 32], [16, 28]],
		"sau cổng → hốc cây": [[70, 26], [70, 19.5]],
		"cổng": [[70, 33], [70, 25]],
		"đường tắt": [[44.5, 11], [52, 10.5]],
	}
	for n: String in routes:
		var hit := ""
		var r: Array = routes[n]
		for i in r.size() - 1:
			var a := Vector2(r[i][0], r[i][1])
			var b := Vector2(r[i + 1][0], r[i + 1][1])
			for k in ceili(a.distance_to(b) / 0.5):
				var q := a.move_toward(b, k * 0.5)
				var ps := PhysicsShapeQueryParameters3D.new()
				ps.shape = cy
				ps.collision_mask = 1
				ps.exclude = [p.get_rid()]
				ps.transform.origin = Vector3(q.x, 2.1, q.y)
				var res := sp.intersect_shape(ps, 1)
				if hit == "" and not res.is_empty():
					hit = "%s tại (%.1f, %.1f)" % [(res[0].collider as Node).name, q.x, q.y]
		if n == "cổng" or n == "đường tắt":
			check(hit.begins_with("Gate_Ancient" if n == "cổng" else "Hedge_P6_Tat"), "%s: đang bị chắn (%s)" % [n, hit])
		else:
			check(hit == "", "%s thông suốt %s" % [n, hit])


func _play() -> void:
	var tn := node("TreeTunnel_ToBoss") as Node3D
	var tree := node("Ancient_70_14") as Node3D
	check(tn.global_position.distance_to(tree.global_position) < 4.0, "lối sang màn boss nằm trong hốc cây")
	var gi := node("Gate_Out") as Node3D
	check(gi.global_position.distance_to((node("Checkpoint06") as Node3D).global_position) < 16.0, "ra khỏi sân Bướm là gặp ngay điểm lưu")
	var g := node("Gate_Ancient")
	var l1 := node("Lamp_P6_1")
	var l2 := node("Lamp_P6_2")
	var l3 := node("Lamp_P6_3")
	var ar := node("Arena_P6")
	var th := node("LampThorns")
	var sw := get_first_node_in_group("firefly_swarm")
	check(get_nodes_in_group("enemy").filter(func(e: Node) -> bool: return e.get_script().resource_path.get_file() in ["lamp_snuffer.gd", "night_wolf.gd"]).is_empty(), "map không còn Mắt Dập Đèn đặt sẵn / Sói đêm")
	await put(84, 41.5)
	await shot("a_vao_san")
	sw.call("obtain")
	await put(70, 36)
	await shot("b_truoc_cong")
	p.set("camera_focus_enabled", shots != "")
	# đèn 1
	l1.call("_finish_light")
	await frames(60)
	await shot("c_re_heo")
	await frames(200)
	check(g.get("broken") == [false, false, true] and not (g.get("_knots")[2] as Node3D).visible, "đèn 1 → khóa phải rụng")
	check(not g.get("is_open") and not (g.get("_shape") as CollisionShape3D).disabled, "mới 1 khóa: cổng vẫn chắn")
	await shot("d_mot_khoa")
	# nhánh sương
	for e in get_nodes_in_group("enemy"):
		e.process_mode = Node.PROCESS_MODE_DISABLED
	await put(52, 18)
	await shot("e_suong_1")
	await put(43, 9.5)
	await shot("f_den_lon")
	await _ferry()
	# bãi đánh
	for e in get_nodes_in_group("enemy"):
		e.process_mode = Node.PROCESS_MODE_INHERIT
	await put(51, 35.6)
	await shot("g_cua_bai")
	sw.call("obtain")
	var had: int = sw.get("count")
	await frames(5)
	check(had == 8 and float(l3.get("progress")) == 0.0 and not l3.get("is_on"), "đèn 3 còn gai: chưa thắp được")
	var mg := node("Gate_BaiDanh")
	check(mg.get("is_open"), "chưa vào bãi: lối mở")
	await put(28, 30, 120)
	check(ar.get("running") and not mg.get("is_open"), "vào bãi → gai khép, trận bắt đầu")
	check(ar.call("remaining") == 1 and th.get("layers_left") == 3, "đợt 1: một mình Thầy Gai, gai còn 3 lớp")
	await _warden(ar.get_node("Wave1").get_child(0))
	# gục giữa trận → mở cổng, tạm dừng
	ar.call("on_player_respawned")
	check(mg.get("is_open") and ar.get("suspended"), "gục giữa trận: mở lối, tạm dừng")
	await put(60, 37)
	await put(28, 30, 120)
	check(ar.get("running") and int(ar.get("wave")) == 0, "quay lại: đánh tiếp đợt 1")
	await _kill(ar.get_node("Wave1"))
	await frames(100)
	var w2 := ar.get_node("Wave2").get_children()
	check(int(ar.get("wave")) == 1 and th.get("layers_left") == 2, "đợt 2: rụng lớp gai ngoài")
	check(w2[0].get("active") and not w2[2].get("active"), "đợt 2: Thỏ ra trước")
	await frames(130)
	check(w2[2].get("active"), "Lợn rừng ra sau 2 giây")
	for e in w2:
		e.process_mode = Node.PROCESS_MODE_DISABLED
	await _lash(th)
	await _kill(ar.get_node("Wave2"))
	await frames(100)
	check(int(ar.get("wave")) == 2 and th.get("layers_left") == 1, "đợt 3: còn một lớp gai")
	await frames(60)
	await shot("i_dot_3")
	await _kill(ar.get_node("Wave3"))
	await frames(170)
	check(ar.get("done") and mg.get("is_open") and th.get("is_open"), "hạ hết → mở lối, gai quanh đèn rút")
	await put(30, 29.2)
	await shot("j_den_3")
	sw.call("lose")
	await put(l3.global_position.x, l3.global_position.z + 1.7, 5)
	for i in 200:
		if l3.get("is_on"):
			break
		await physics_frame
	check(l3.get("is_on"), "đèn 3: hết ánh sáng, chỉ lại gần là sáng (gai đã trả đom đóm vào đèn)")
	await frames(230)
	await shot("l_khoa_cuoi")
	await frames(45)
	await shot("m_dang_mo")
	await frames(120)
	await shot("n_lia_hoc_cay")
	await frames(300)
	check(g.get("is_open") and (g.get("_shape") as CollisionShape3D).disabled, "đủ 3 khóa → cổng mở")
	await put(70, 27)
	await shot("o_sau_cong")


func _kill(w: Node) -> void:
	for e in w.get_children():
		if e.has_method("is_dead") and not e.call("is_dead"):
			e.set("hp", 1)
			e.call("take_hit", 5000, e.global_position + Vector3(0, 0, 1))
			await frames(4)
			if not e.call("is_dead"):
				e.set("hp", 0)
				e.call("_die", Vector3.ZERO) if e.get_method_argument_count("_die") > 0 else e.call("_die")


## Ba tư thế Thầy Gai: thủ không có "!", quất có "!" + roi, hở thì gục
func _warden(w: Node3D) -> void:
	var seen := {}
	p.global_position = w.global_position + Vector3(0.5, 0.2, 3.0)
	for i in 700:
		await physics_frame
		var st: int = w.get("state")
		var alert: bool = w.get("_alert_sign") != null and (w.get("_alert_sign") as Node3D).visible
		var k := ""
		if w.call("is_guarding"):
			k = "thu"
			if float(w.get("_state_time")) > 0.6 and not seen.has(k):
				check((w.get("_quills") as Node3D).visible and not alert, "Thầy Gai THỦ: cầu gai xù, không có dấu !")
				seen[k] = 1
				await shot("w1_thu")
		elif st == 3 and seen.has("thu") and float(w.get("windup_time")) - float(w.get("_state_time")) < 0.4 and not seen.has("quat"):
			check((w.get("_whips") as Node3D).visible and alert, "Thầy Gai sắp QUẤT: roi giơ cao, có dấu !")
			seen["quat"] = 1
			await shot("w2_sap_quat")
		elif st == 4 and seen.has("quat") and float(w.get("_state_time")) > 0.12 and not seen.has("vut"):
			seen["vut"] = 1
			await shot("w3_quat")
		elif st == 5 and seen.has("vut") and float(w.get("_state_time")) > 0.7:
			check((w.get("_pose") as Node3D).scale.y < 0.75, "Thầy Gai HỞ: gục bẹp")
			await shot("w4_ho")
			return
	check(false, "Thầy Gai không đi hết vòng đòn (%s)" % seen)


## Rễ trồi: đứng yên thì trúng, bước ngang thì né được
func _lash(th: Node) -> void:
	var h := p.get_node("Health")
	h.set("immune", false)
	var lash: Node = th.get("lash")
	for dodge: bool in [false, true]:
		for i in 400:
			if not lash.get("busy"):
				break
			await physics_frame
		await put(32, 33, 1)
		for i in 400:
			await physics_frame
			if lash.get("busy"):
				break
		h.call("heal_full")
		var hp0: int = h.get("hp")
		await frames(30)
		if not dodge:
			await shot("l1_dat_nut")
		if dodge:
			p.global_position += (lash as Node3D).global_basis.x * 2.0
		await frames(40)
		if not dodge:
			await shot("l2_re_troi")
		await frames(30)
		check((int(h.get("hp")) == hp0) == dodge, "rễ trồi: %s" % ("bước ngang thì né được" if dodge else "đứng yên thì trúng (−%d)" % (hp0 - int(h.get("hp")))))
	h.set("immune", true)


## Nhánh sương không quái: từ lồng → đèn trú 1 → đèn trú 2 → đèn lớn 8 con; đếm số chuyến
func _ferry() -> void:
	var sw := get_first_node_in_group("firefly_swarm")
	var route: Array = (load("res://tools/forest_night_layout.gd").get("P6_BRANCH") as Array).duplicate()
	sw.call("obtain")
	await put(68.5, 40.8, 5)
	sw.call("obtain")
	var legs := [["Lamp_P6_Tru1", [[60, 34.5], [53, 30], [52, 25]]], ["Lamp_P6_Tru2", [[52, 6], [50.3, -2]]], ["Lamp_P6_Tru3", [[38, -2.2], [25.5, -2], [23.2, 3.2]]]]
	var a := 0
	for lg: Array in legs:
		await _walk(lg[1])
		a = sw.get("count")
		await put(node(lg[0]).global_position.x + 1.6, node(lg[0]).global_position.z + 0.6, 2)
		await frames(300)
		check(node(lg[0]).get("is_on") and sw.call("is_full") and a >= 4, "%s: tới nơi còn %d / 8, thắp xong sáng đầy lại" % [lg[0], a])
		await shot("e2_" + String(lg[0]))
	await _walk([[26, 8.2], [32, 8.8], [43, 9.8]])
	a = sw.get("count")
	var big := node("Lamp_P6_2")
	await put(big.global_position.x - 1.4, big.global_position.z + 1.0, 2)
	await frames(240)
	check(big.get("is_on") and a >= 4, "đèn lớn: tới nơi còn %d / 8" % a)
	check(node("Hedge_P6_Tat").get("is_open"), "đèn lớn sáng → bụi đường tắt rẽ ra")
	await shot("f2_lia_re")
	await frames(120)
	await shot("f3_lia_re")
	await frames(200 if shots != "" else 1)
	await _walk([[52, 10.5], [52, 24], [53, 30], [60, 34.5]])
	var g := node("Gate_Ancient")
	await frames(300)
	check(g.get("broken") == [true, false, true], "đèn 2 → khóa trái rụng")


func _walk(pts: Array) -> void:
	for q: Array in pts:
		var to := Vector2(q[0], q[1])
		for guard in 900:
			if guard == 899:
				check(false, "kẹt đường tới (%.1f, %.1f), đang ở (%.1f, %.1f)" % [to.x, to.y, p.global_position.x, p.global_position.z])
			var at := Vector2(p.global_position.x, p.global_position.z)
			if at.distance_to(to) < 0.15:
				break
			at = at.move_toward(to, 7.4 / 60.0)
			p.global_position = Vector3(at.x, 1.05, at.y)
			p.velocity = Vector3.ZERO
			await physics_frame
