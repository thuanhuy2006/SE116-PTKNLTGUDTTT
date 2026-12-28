extends SceneTree
## Map Rừng đêm: trạm nghỉ + P5 sóng sương.
## Chạy: godot --headless --fixed-fps 60 --path . --script res://tests/forest_night_wave_autotest.gd
## Kiểm: trạm nghỉ không sương · nhịp sóng (sóng → dày → tan) · trúng sóng mất 2 con + bị đẩy, hết con thì mất máu · đá / đèn
## chắn được · đom đóm vẫn tàn sau đá, đèn thắp thì nạp · quái không bị sóng đẩy · bot chạy hết khu theo vài kiểu chơi.

var fails := 0
var lvl: Node3D
var p: CharacterBody3D
var sw: Node3D
var fog: Node3D
var L


func check(ok: bool, msg: String) -> void:
	print(("  OK   " if ok else "  FAIL ") + msg)
	if not ok:
		fails += 1


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	L = load("res://tools/forest_night_2_layout.gd")
	var sm := root.get_node("SaveManager")
	var saved: Array = (sm.call("get_value", "progress_world", "cleared_nodes", []) as Array).duplicate()
	sm.call("set_value", "progress_world", "cleared_nodes", [])
	lvl = load("res://levels/forest/forest_night_2.tscn").instantiate()
	load("res://components/firefly/night_debug_start.gd").call("clean", lvl)      # test: luôn bắt đầu từ đầu
	root.add_child(lvl)
	current_scene = lvl
	p = lvl.get_node("Player")
	for e in get_nodes_in_group("enemy"):
		e.process_mode = Node.PROCESS_MODE_DISABLED
	await frames(30)
	sw = get_first_node_in_group("firefly_swarm")
	sw.set("has_swarm", true)
	fog = lvl.find_child("Fog_Z8", true, false)
	await _station()
	await _rhythm()
	await _hits()
	await _shelter()
	await _bots()
	sm.call("set_value", "progress_world", "cleared_nodes", saved)
	print("DONE fails=%d" % fails)
	quit(1 if fails > 0 else 0)


func _put(x: float, z: float) -> void:
	p.global_position = Vector3(x, 1.1, z)
	p.velocity = Vector3.ZERO


func _clear() -> void:
	fog.get("fronts").clear()
	fog.set("_until_next", 999.0)


func _launch() -> void:
	fog.set("_row_period", fog.call("period_at", p.global_position))
	fog.set("_until_next", 0.0)
	await frames(1)
	fog.set("_until_next", 999.0)


func _station() -> void:
	_put(158, 80)
	await frames(5)
	var fogged := false
	for x in range(150, 169, 2):
		for z in range(75, 85, 2):
			for f in get_nodes_in_group("night_fog"):
				var r: Vector4 = f.get("rect")
				fogged = fogged or (x > r.x and x < r.z and z > r.y and z < r.w)
	check(not fogged, "trạm nghỉ không nằm trong vùng sương nào")
	var near := 0
	for e in get_nodes_in_group("enemy"):
		near += int(e.global_position.distance_to(p.global_position) < 18.0)
	check(near == 0, "trạm nghỉ không có quái")
	check(lvl.find_child("Checkpoint05", true, false).global_position.distance_to(p.global_position) < 6.0, "CP5 ở trạm nghỉ")
	_clear()
	await _launch()
	await frames(120)
	check(fog.get("fronts").size() == 1 and fog.get("hits") == 0, "đứng ở trạm nghỉ: thấy sóng chạy, không bị trúng")


func _rhythm() -> void:
	_put(190, 65.5)
	sw.set("burn_interval", 999.0)
	_clear()
	await frames(5)
	var here := Vector3(190, 1, 65.5)
	check(fog.call("thickness_at", here) > 0.9, "không có sóng: sương dày thường trực (%.2f)" % fog.call("thickness_at", here))
	await _launch()
	var open := 0
	var hit_t := -1
	var last_open := -1
	for i in 500:
		await physics_frame
		if fog.call("wave_env", 190.0) < 0.1:
			open += 1
			last_open = i
		if hit_t < 0 and fog.call("eta", here) == INF:
			hit_t = i
	check(absf(open / 60.0 - 2.0) < 0.25 and absi(last_open - hit_t) < 10, "gió hút: quang %.1f s, ngay trước lúc sóng chạm" % (open / 60.0))
	check(fog.call("thickness_at", here) > 0.9, "sóng qua: sương phủ lại ngay")
	check([fog.call("period_at", Vector3(180, 1, 65)), fog.call("period_at", Vector3(180, 1, 52)), fog.call("period_at", Vector3(180, 1, 38)), fog.call("period_at", Vector3(180, 1, 25))] == [13.0, 10.0, 13.0, 8.0], "chu kỳ theo hàng 13 / 10 / 13 / 8 s")


func _hits() -> void:
	var h := p.get_node("Health")
	_put(196, 65.5)
	sw.set("count", 8)
	var spider: Node3D = null
	for e in get_nodes_in_group("enemy"):
		if e.global_position.distance_to(Vector3(184, 1, 53.5)) < 4.0:
			spider = e
	var sp := spider.global_position
	_clear()
	await _launch()
	await frames(480)
	check(sw.get("count") == 4 and p.global_position.x < 195.0, "trúng sóng: mất nửa ánh sáng (còn %d / 8), bị đẩy về tây %.1f m" % [sw.get("count"), 196.0 - p.global_position.x])
	check(spider.global_position.distance_to(sp) < 0.1, "sóng không đẩy quái")
	_put(196, 65.5)
	sw.set("count", 0)
	var hp0: int = h.get("hp")
	_clear()
	await _launch()
	var mind := 0.0
	for i in 480:
		await physics_frame
		mind = maxf(mind, sw.get("mind"))
	check(h.get("hp") <= hp0 - 5 and mind > 0.55, "hết đom đóm mà trúng sóng: %d → %d máu, tối ngay (%.2f)" % [hp0, h.get("hp"), mind])
	h.call("heal_full")


func _shelter() -> void:
	var c := Vector2(L.WAVE_SHELTERS[0][0], L.WAVE_SHELTERS[0][1])
	_put(c.x - 0.6, c.y + 0.6)
	var l0 := lvl.find_child("Lamp_P5_1", true, false)
	sw.set("burn_interval", 1.25)
	sw.set("count", 8)
	_clear()
	await _launch()
	fog.set("hits", 0)
	await frames(480)
	check(fog.get("hits") == 0, "nấp trong hốc cây: không trúng sóng")
	check(l0.get("is_on") == true and sw.get("count") == 8, "vào hốc còn ánh sáng: đèn trong hốc tự thắp, sáng đầy lại")
	lvl.find_child("Lamp_P5_1", true, false).call("snuff")
	_put(c.x + 4.6, c.y + 1.0)
	sw.set("count", 8)
	_clear()
	await _launch()
	await frames(480)
	check(fog.get("hits") == 1, "đứng phía ĐÔNG gốc cây thì trúng")
	var l := lvl.find_child("Lamp_P5_1", true, false)
	if not l.get("is_on"):
		l.call("_finish_light")
	_put(c.x - 1.0, c.y + 3.2)
	fog.set("hits", 0)
	_clear()
	await _launch()
	await frames(480)
	check(fog.get("hits") == 0 and sw.get("count") == 8, "đèn đã thắp: cả vùng sáng chắn sóng và nạp đầy (%d)" % sw.get("count"))
	l.call("snuff")
	# vào được trong hốc từ phía tây, không đi xuyên lưng cây
	_put(c.x - 5.0, c.y)
	await _walk(c, 1.0)
	var got := Vector2(p.global_position.x, p.global_position.z).distance_to(c)
	_put(c.x + 5.5, c.y)
	for i in 60:
		Input.action_press("left")
		await physics_frame
	Input.action_release("left")
	check(got < 1.0 and p.global_position.x > c.x + 2.0, "miệng hốc mở về tây (vào sâu còn %.1f m), lưng đông chắn" % got)


## Đi hết P5. `mode`: "rush" chạy thẳng không nấp · "hide" thắp đèn, nạp đầy, nấp sóng xong đi ngay
func _bot(mode: String, speed: float) -> Dictionary:
	_clear()
	fog.set("_until_next", 1.0)
	fog.set("hits", 0)
	for i in 6:
		var l := lvl.find_child("Lamp_P5_%d" % (i + 1), true, false)
		if l.get("is_on"):
			l.call("snuff")
		l.set("progress", 0.0)
	_put(163, 73)
	sw.set("count", 8)
	var h := p.get_node("Health")
	h.call("heal_full")
	var hp0: int = h.get("hp")
	var pts: Array = []
	var R: Array = L.MAIN_ROUTE
	var a := R.find([166, 65.5])
	var z := R.find([150, 25])
	var stops: Array = L.WAVE_SHELTERS
	var si := 0
	var order := [[166, 65.5], "0", [179, 67.6], [186.5, 67.6], [202.5, 66], "1", [202.8, 52], "2", [165, 52], [165, 39.5], "3", [175, 40.6], [182.5, 40.6], [202.5, 39], "4", [202.8, 26.5], "5", [150, 25]]
	var t := 0
	var dark := 0
	var low := 8
	var seen := 0
	var log: Array = []
	var where: Array = []
	for o in order:
		if o is String and mode == "rush":
			continue
		var to: Vector2
		var stop := o is String
		if stop:
			var r: Array = stops[int(o)]
			# đi về phía tây thì vòng qua phía nam gốc cây tới trước miệng hốc rồi chui vào
			for q: Array in ([[r[0] + 2.0, r[1] + 4.0], [r[0] - 3.4, r[1] + 3.6]] if p.global_position.x > r[0] + 1.0 else []):
				var w0: Array = await _walk(Vector2(q[0], q[1]), speed)
				t += w0[0]
				dark += w0[1]
			to = Vector2(r[0] - 0.8, r[1] + 0.5)
		else:
			to = Vector2(o[0], o[1])
		var w: Array = await _walk(to, speed)
		t += w[0]
		dark += w[1]
		low = mini(low, sw.get("count"))
		if fog.get("hits") > seen:
			seen = fog.get("hits")
			where.append(o)
		if stop:
			log.append(sw.get("count"))
		if stop and mode != "rush":
			# chờ sóng qua: rồi chỉ đi khi còn đủ `need` giây trước sóng kế
			var n := 0
			var passed := -999
			var coming := false
			while n < 1600:
				await physics_frame
				n += 1
				t += 1
				low = mini(low, sw.get("count"))
				var e: float = fog.call("eta", p.global_position)
				if e < 0.3:
					coming = true
				elif coming:
					coming = false
					passed = n
				if sw.get("count") >= 7 and n - passed > 45 and n - passed < 100:   # thân sóng quét hết hẳn rồi mới ló ra
					break
			var rr: Array = stops[int(o)]
			var w3: Array = await _walk(Vector2(rr[0] - 3.8, rr[1] + 0.6), speed)   # ra bằng miệng hốc
			t += w3[0]
			dark += w3[1]
	return {"t": t / 60.0, "hits": fog.get("hits"), "count": sw.get("count"), "low": low, "hp0": hp0, "where": where, "tới từng đèn": log, "dark": dark / 60.0, "hp": h.get("hp") - hp0, "at": p.global_position.round()}


func _walk(to: Vector2, speed: float) -> Array:
	var i := 0
	var dark := 0
	while i < 900:
		var d := to - Vector2(p.global_position.x, p.global_position.z)
		if d.length() < 0.8:
			break
		d = d.normalized() * speed
		for q: Array in [["right", d.x], ["left", -d.x], ["down", d.y], ["up", -d.y]]:
			if q[1] > 0.02: Input.action_press(q[0], q[1])
			else: Input.action_release(q[0])
		await physics_frame
		i += 1
		dark += int(sw.get("count") == 0)
	for q: String in ["right", "left", "up", "down"]:
		Input.action_release(q)
	if i >= 900:
		print("   kẹt ở ", p.global_position, " đi tới ", to, " state ", p.get("fsm").current_state.name, " v ", p.velocity, " va ", p.get_last_slide_collision().get_collider() if p.get_last_slide_collision() else null, " paused ", paused)
		check(false, "bot kẹt")
	return [i, dark]


func _bots() -> void:
	var h := p.get_node("Health")
	var r := await _bot("rush", 1.0)
	check(r.at.x < 153 and r.hits >= 1 and r.count == 0, "chạy thẳng không nấp, không thắp đèn → tới cổng tắt sáng, không mở được: %s" % r)
	h.call("heal_full")
	r = await _bot("hide", 1.0)
	check(r.at.x < 153 and r.hits <= 1 and r.count >= 3 and r.dark == 0.0, "chạy hết tốc, nấp – thắp đèn: %s" % r)
	r = await _bot("hide", 0.8)
	check(r.at.x < 153 and r.hits <= 2 and r.count >= 2, "đi 80%%, nấp – thắp đèn: %s" % r)
	r = await _bot("hide", 0.65)
	check(r.at.x < 153 and r.hits <= 3 and r.count >= 1, "đi chậm (65%%), nấp – thắp đèn: %s" % r)
