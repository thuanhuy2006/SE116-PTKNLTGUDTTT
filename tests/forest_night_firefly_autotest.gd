extends SceneTree
## Map Rừng đêm: đom đóm + đèn trạm (P3 – Thung lũng sương, P4 – Rừng nấm).
## Chạy: godot --headless --fixed-fps 60 --path . --script res://tests/forest_night_firefly_autotest.gd
## Kiểm: góp dần từng con, luôn giữ lại 1 con, hốc giữ nguyên · đứng trong ánh đèn thì đàn hồi đầy · làn sáng không phải chỗ
## trú · bot chạy hết lối P3, P4: bỏ qua đèn thì tới cổng không đủ con, đi từ đèn tới đèn thì đủ.

var fails := 0
var lvl: Node3D
var p: CharacterBody3D
var sw: Node3D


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
	var sm := root.get_node("SaveManager")
	var saved: Array = (sm.call("get_value", "progress_world", "cleared_nodes", []) as Array).duplicate()
	sm.call("set_value", "progress_world", "cleared_nodes", [])
	lvl = load("res://levels/forest/forest_night.tscn").instantiate()
	root.add_child(lvl)
	current_scene = lvl
	p = lvl.get_node("Player")
	p.get_node("Health").set("immune", true)
	for e in get_nodes_in_group("enemy"):
		e.process_mode = Node.PROCESS_MODE_DISABLED
	await frames(30)
	sw = get_first_node_in_group("firefly_swarm")
	sw.set("has_swarm", true)
	await _visible_fog()
	await _partial()
	await _sanity()
	await _bots()
	sm.call("set_value", "progress_world", "cleared_nodes", saved)
	print("DONE fails=%d" % fails)
	quit(1 if fails > 0 else 0)


func _lamp(n: String) -> Node3D:
	return lvl.find_child(n, true, false)


func _put(x: float, z: float) -> void:
	p.global_position = Vector3(x, 1.1, z)
	p.velocity = Vector3.ZERO


func _hit(l: Node3D) -> void:
	l.call("on_tail_hit", p.global_position)
	await frames(130)


## "Trong sương" (mất tỉnh táo) = chỗ NHÌN THẤY sương; đom đóm thì tàn ở mọi nơi ngoài ánh đèn / lồng
func _visible_fog() -> void:
	var R: Array = load("res://tools/forest_night_layout.gd").MAIN_ROUTE
	var bad := 0
	var strip := 0.0
	var inside := 0.0
	for i in R.size() - 1:
		var a := Vector2(R[i][0], R[i][1])
		var c := Vector2(R[i + 1][0], R[i + 1][1])
		var n := int(a.distance_to(c) / 0.5)
		for k in n:
			var q := a.lerp(c, float(k) / n)
			var w := Vector3(q.x, 1, q.y)
			var thick := 0.0
			var in_rect := false
			for f in get_nodes_in_group("night_fog"):
				thick = maxf(thick, f.call("thickness_at", w))
				var r: Vector4 = f.get("rect")
				in_rect = in_rect or (q.x >= r.x and q.x <= r.z and q.y >= r.y and q.y <= r.w)
			var burns: bool = sw.call("_in_fog", w)
			bad += int(burns and thick < 0.7)
			if burns:
				inside += 0.5
			elif in_rect:
				strip += 0.5
				if OS.get_cmdline_user_args().has("strip"):
					print("   mép ", q.round(), " dày ", snappedf(thick, 0.01))
	check(bad == 0 and inside > 200.0, "chỉ mất tỉnh táo trong sương nhìn thấy (%.0f m đường có sương; %.0f m sát mép thì không)" % [inside, strip])
	sw.set("count", 8)
	_put(70, 74)
	await frames(600)
	check(sw.get("count") == 2, "đứng 10 s ở đường không sương: đàn tàn còn %d" % sw.get("count"))
	await frames(400)
	check(sw.get("count") == 0 and sw.get("mind") == 0.0, "ngoài sương hết đom đóm: không mất tỉnh táo")
	var cage := lvl.find_child("Cage03", true, false) as Node3D
	_put(cage.global_position.x - 1.6, cage.global_position.z)
	await frames(5)
	cage.call("on_tail_hit", p.global_position)
	await frames(600)
	check(sw.get("count") == 8, "chém lồng: đầy đàn, đứng cạnh lồng không tàn (%d)" % sw.get("count"))
	# từ lồng gần nhất tới mép mỗi vùng sương trên đường chính còn mấy con
	var cages: Array = load("res://tools/forest_night_gameplay.gd").CAGES
	var was := false
	for i in R.size() - 1:
		var a := Vector2(R[i][0], R[i][1])
		var c := Vector2(R[i + 1][0], R[i + 1][1])
		for k in 20:
			var q := a.lerp(c, k / 20.0)
			var now: bool = sw.call("_in_fog", Vector3(q.x, 1, q.y))
			if now and not was:
				var best := INF
				for cg: Array in cages:
					best = minf(best, q.distance_to(Vector2(cg[0], cg[1])))
				var left := 8 - int(maxf(best - 3.5, 0.0) / 4.8 / float(sw.get("burn_interval")))
				check(left >= 5, "vào sương ở (%.0f, %.0f): lồng cách %.0f m, đi chậm tới nơi còn ~%d con" % [q.x, q.y, best, left])
			was = now


func _partial() -> void:
	var l := _lamp("Lamp_P3_B")
	var burn: float = sw.get("burn_interval")
	_put(55.5, 64)
	await frames(5)
	sw.set("count", 3)
	sw.set("burn_interval", 999.0)
	await _hit(l)
	check(l.get("_filled") == 2 and sw.get("count") == 1 and not l.get("is_on"), "đèn 4 con, đàn 3 con: góp 2, giữ lại 1, chưa sáng (góp %d, đàn %d)" % [l.get("_filled"), sw.get("count")])
	await _hit(l)
	check(l.get("_filled") == 2 and sw.get("count") == 1 and not l.get("is_on"), "đàn còn 1 con: không lấy nốt, hốc đã góp giữ nguyên")
	sw.set("count", 2)
	await _hit(l)
	check(l.get("is_on") == true, "thiếu 2 con và mang đúng 2 con → góp nốt, đèn sáng")
	await frames(300)
	check(sw.get("count") == sw.get("max_count"), "đứng trong ánh đèn: đàn hồi đầy (%d)" % sw.get("count"))
	var far: Vector3 = l.call("_point_at", 14.0)
	check(not l.call("lights_point", far), "dải làn sáng chạy qua không phải chỗ trú")
	l.call("snuff")
	check(l.get("_filled") == 0 and not l.get("is_on"), "đèn bị dập → hốc trống lại")
	sw.set("burn_interval", burn)


## Mất tỉnh táo: màn tối dần TRƯỚC, sau `dark_hurt` giây mới mất máu; có ánh sáng lại thì tan nhanh
func _sanity() -> void:
	for f: String in ["sanity_dark", "sanity_dark_lite"]:   # shader_type đặt trong file include → màn trắng xóa
		var code := (load("res://assets/shaders/%s.gdshader" % f) as Shader).code
		check(code.contains("shader_type canvas_item;"), "%s khai báo shader_type ở file chính" % f)
	var h := p.get_node("Health")
	h.set("immune", false)
	_put(24, 81)
	sw.set("count", 0)
	await frames(90)
	var m1: float = sw.get("mind")
	var hp0: int = h.get("hp")
	await frames(240)
	var m2: float = sw.get("mind")
	check(m1 > 0.15 and m2 > 0.85 and h.get("hp") == hp0, "tối 1,5 s → %.2f, 5,5 s → %.2f, chưa mất máu" % [m1, m2])
	await frames(150)
	check(h.get("hp") < hp0, "sau 6 s mới bị cào (%d → %d máu)" % [hp0, h.get("hp")])
	sw.set("count", 8)
	await frames(75)
	check(sw.get("mind") == 0.0, "có ánh sáng lại → tỉnh sau ~1 s")
	h.set("immune", true)


const ZONES := {
	"P3": {"from": [33, 88], "to": [56, 63.5], "start": [33, 87], "lamps": ["Lamp_P3_1", "Lamp_P3_2", "Lamp_P3_3"], "lit": []},
	"P4": {"from": [103, 94], "to": [149, 90.5], "start": [99.5, 96.5], "lamps": ["Lamp_P4_1", "Lamp_P4_2", "Lamp_P4_3", "Lamp_P4_4", "Lamp_P4_Moi"], "lit": ["Lamp_P4_1"]},
}


## Chạy dọc đường chính một khu từ lồng cửa vào tới đèn cổng. `lamps`: ghé thắp đèn trú và đứng hồi đầy.
## `detour`: rẽ nhầm [điểm route, các điểm ngõ cụt…] rồi quay ra
func _bot(zone: String, speed: float, lamps: bool, detour := []) -> Dictionary:
	var zd: Dictionary = ZONES[zone]
	for n: String in zd.lamps:
		_lamp(n).set("_filled", 0)
		if _lamp(n).get("is_on") and not zd.lit.has(n):
			_lamp(n).call("snuff")
	var R: Array = (load("res://tools/forest_night_layout.gd").MAIN_ROUTE as Array).duplicate()
	if not detour.is_empty():
		var f := R.find(detour[0])
		var side: Array = detour.slice(1)
		var back := side.duplicate()
		back.reverse()
		var ins: Array = side + back.slice(1) + [detour[0]]
		for k in ins.size():
			R.insert(f + 1 + k, ins[k])
	var a := R.find(zd.from)
	var z := R.find(zd.to)
	_put(zd.start[0], zd.start[1])
	await frames(10)
	sw.set("count", 8)
	sw.set("_burn_t", 0.0)
	var t := 0
	var dark := 0
	var stuck := false
	var visited := {}
	for k in range(a, z + 1):
		var to := Vector2(R[k][0], R[k][1])
		var i := 0
		while i < 900:
			i += 1
			t += 1
			var d := to - Vector2(p.global_position.x, p.global_position.z)
			if d.length() < 1.2:
				break
			d = d.normalized() * speed
			for q: Array in [["right", d.x], ["left", -d.x], ["down", d.y], ["up", -d.y]]:
				if q[1] > 0.02:
					Input.action_press(q[0], q[1])
				else:
					Input.action_release(q[0])
			await physics_frame
			if sw.get("count") == 0:
				dark += 1
			if lamps:
				for n: String in zd.lamps:
					var l := _lamp(n)
					if not visited.has(n) and p.global_position.distance_to(l.global_position) < float(l.get("clear_radius")) - 1.1:
						visited[n] = sw.get("count")
						for q: String in ["right", "left", "up", "down"]:
							Input.action_release(q)
						l.call("on_tail_hit", p.global_position)
						await frames(330)
		if i >= 900:
			stuck = true
			print("   kẹt ở ", p.global_position, " đi tới ", to)
			break
	for q: String in ["right", "left", "up", "down"]:
		Input.action_release(q)
	return {"count": sw.get("count"), "t": t / 60.0, "dark": dark / 60.0, "at": visited, "stuck": stuck}


func _bots() -> void:
	for zone: String in ZONES:
		var n: int = ZONES[zone].lamps.size()
		var r := await _bot(zone, 1.0, false)
		check(not r.stuck and r.count < 5, "%s · thuộc đường, chạy hết tốc, KHÔNG thắp đèn: %.1f s, tới cổng còn %d con, tối %.1f s → chưa đủ mở cổng" % [zone, r.t, r.count, r.dark])
		r = await _bot(zone, 1.0, true)
		check(not r.stuck and r.count >= 4 and r.at.size() == n, "%s · chạy hết tốc, từ đèn tới đèn: còn %d con · lúc tới từng đèn %s" % [zone, r.count, r.at])
		r = await _bot(zone, 0.65, true)
		check(not r.stuck and r.dark == 0.0 and r.at.size() == n, "%s · dò dẫm (65%% tốc độ), từ đèn tới đèn: còn %d con, tối %.1f s · %s" % [zone, r.count, r.dark, r.at])
	var r := await _bot("P4", 0.65, true, [[136, 112], [136, 119], [139.5, 119]])
	check(not r.stuck and r.dark < 6.0, "P4 · dò dẫm + lạc ngõ cụt giữa mê cung (không đèn): tối %.1f s · còn %d con · %s" % [r.dark, r.count, r.at])
