extends SceneTree
## Map Rừng đêm: luật "vùng sáng phủ kín gai thì cổng mở" + nấm dẫn đường.
## Chạy: godot --headless --fixed-fps 60 --path . --script res://tests/forest_night_light_autotest.gd
## Kiểm: gai không còn chấm / danh sách đèn · thắp đúng đèn cạnh gai → mở · mê cung P4 không đi tắt được · đèn khác không mở nhầm gai · gai chắn hết bề ngang lối · nấm viền đường chính sáng cả trong sương.

## Theo nửa map: 1 = forest_night, 2 = forest_night_2
const PARTS := {
	1: {"Bramble_P1": ["Lamp_P1"], "Bramble_P3": ["Lamp_P3_B"], "Bramble_P4": ["Lamp_P4_Cong"]},
	2: {"Bramble_P5": ["Lamp_P5_Cong"]},
}
var part := 1
var GATES := {}
var fails := 0
var lvl: Node3D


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
	# giữ save của người chạy: cất rồi trả lại danh sách vật đã phá
	var sm := root.get_node("SaveManager")
	var saved: Array = (sm.call("get_value", "progress_world", "cleared_nodes", []) as Array).duplicate()
	sm.call("set_value", "progress_world", "cleared_nodes", [])
	for k: int in PARTS:
		part = k
		GATES = PARTS[k]
		print("-- nửa %d" % k)
		lvl = load("res://levels/forest/forest_night%s.tscn" % ("" if k == 1 else "_2")).instantiate()
		load("res://components/firefly/night_debug_start.gd").call("clean", lvl)      # test: luôn bắt đầu từ đầu
		root.add_child(lvl)
		current_scene = lvl
		for e in get_nodes_in_group("enemy"):
			e.process_mode = Node.PROCESS_MODE_DISABLED
		await frames(20)
		if k == 1:
			await _chop_first()
		await _no_jump()
		for g: String in GATES:
			await _gate(g, GATES[g])
		_width()
		if k == 1:
			_shrooms()
		lvl.free()
		await frames(3)
	sm.call("set_value", "progress_world", "cleared_nodes", saved)
	print("DONE fails=%d" % fails)
	quit(1 if fails > 0 else 0)


## Không nhảy / lướt / bám qua được gai: chạy + nhảy + lướt trên không bằng phím thật, mọi vũ khí nhảy xa nhất (Quạt)
func _no_jump() -> void:
	var p: CharacterBody3D = lvl.get_node("Player")
	p.get_node("Health").set("immune", true)
	var sw := get_first_node_in_group("firefly_swarm")
	for g: String in GATES:
		var br: Node3D = lvl.find_child(g, true, false)
		var l: Node3D = lvl.find_child(GATES[g][-1], true, false)
		var side := signf(br.to_local(l.global_position).z)
		var over := 0
		var top := 0.0
		for x: float in [-0.35, 0.0, 0.35]:
			for lead: int in [6, 16]:
				p.global_position = br.to_global(Vector3(x * float(br.get("width")), 0.2, 4.2 * side))
				p.velocity = Vector3.ZERO
				sw.set("count", 0)      # còn ánh sáng thì đứng cạnh đèn là đèn tự thắp, cổng mở
				var d := -br.global_basis.z * side
				p.call("face_direction", d, true)
				await frames(12)
				for a: Array in [["right", d.x], ["left", -d.x], ["down", d.z], ["up", -d.z]]:
					if a[1] > 0.05:
						Input.action_press(a[0], a[1])
				await frames(lead)
				Input.action_press("jump")
				await frames(16)
				Input.action_press("dash")
				await frames(3)
				Input.action_release("dash")
				for i in 60:
					await physics_frame
					top = maxf(top, p.global_position.y - br.global_position.y)
					if br.to_local(p.global_position).z * side < -0.9 and absf(br.to_local(p.global_position).x) < float(br.get("width")) * 0.5 + 1.0:
						over += 1
						break
				for a: String in ["right", "left", "up", "down", "jump"]:
					Input.action_release(a)
				await frames(10)
		check(not br.get("is_open") and over == 0, "%s: chạy + nhảy + lướt không qua được (cao nhất %.1f m)" % [g, top])


## P1: chém vào gai (cả bề ngang) không lỡ tay thắp đèn, và gai báo "phải dùng ánh sáng"
func _chop_first() -> void:
	var p: CharacterBody3D = lvl.get_node("Player")
	var sw := get_first_node_in_group("firefly_swarm")
	sw.set("has_swarm", true)
	sw.set("count", 8)
	var br: Node3D = lvl.find_child("Bramble_P1", true, false)
	var l: Node3D = lvl.find_child("Lamp_P1", true, false)
	var side := signf(br.to_local(l.global_position).z)
	var rung := 0
	for i in 7:
		p.global_position = br.to_global(Vector3(-5.4 + i * 1.8, 0.1, 1.7 * side))
		var d := br.global_basis.z * -side
		p.call("face_direction", d, true)
		await frames(25)
		p.call("strike_objects")
		rung += int(float(br.get("_hit")) > 0.0)
		await frames(2)
	check(float(l.get("progress")) == 0.0 and not l.get("is_on") and sw.get("count") > 0, "chém gai P1 khắp bề ngang: không lỡ thắp đèn")
	check(rung == 7 and not br.get("is_open"), "gai dội lại mỗi nhát (%d / 7), không mở" % rung)
	check(l.global_position.distance_to(br.global_position) > 5.5, "đèn P1 cách gai %.1f m" % l.global_position.distance_to(br.global_position))


func _gate(g: String, lamps: Array) -> void:
	var br: Node3D = lvl.find_child(g, true, false)
	var shape: CollisionShape3D = br.find_children("*", "CollisionShape3D", true, false)[0]
	check(not ("lamps" in br) and br.find_children("*", "MeshInstance3D", true, false).size() <= 2 * br.get("_segs").size(), "%s: không còn danh sách đèn / chuỗi chấm" % g)
	# mọi đèn KHÁC sáng hết vẫn không mở
	var others: Array = get_nodes_in_group("firefly_light").filter(func(l: Node) -> bool: return l.has_method("covers") and not lamps.has(String(l.name)))
	var hit := ""
	for l in others:
		var was: bool = l.get("is_on")
		l.set("is_on", true)
		for sg: Dictionary in br.get("_segs"):
			if l.call("covers", (sg.node as Node3D).global_position):
				hit = String(l.name)
		l.set("is_on", was)
	check(hit == "", "%s: đèn khác không soi tới gai %s" % [g, hit])
	for i in lamps.size():
		var l: Node3D = lvl.find_child(lamps[i], true, false)
		l.call("_finish_light")
		await frames(200)
		var last := i == lamps.size() - 1
		check(bool(br.get("is_open")) == last, "%s: thắp %d / %d đèn → %s (phủ %d%%)" % [g, i + 1, lamps.size(), "mở" if br.get("is_open") else "còn chắn", int(100 * float(br.call("covered_ratio")))])
		if not last:
			check(not shape.disabled, "%s: chưa phủ kín thì vẫn chắn thật" % g)
			if i == 0:
				var before: float = br.call("covered_ratio")
				l.call("snuff")
				await frames(150)
				var regrown := true
				for s: Dictionary in br.get("_segs"):
					regrown = regrown and float(s.wither) <= 0.0
				check(before > 0.0 and br.call("covered_ratio") == 0.0 and regrown, "%s: đèn bị dập → đoạn gai mọc lại" % g)
				l.call("_finish_light")
				await frames(150)
	check(shape.disabled, "%s: mở rồi hết va chạm" % g)


## Hai đầu gai không hở: dò tia ngang từ mỗi đầu gai ra ngoài phải chạm cây / vách trong 1,6 m, hoặc đất ngoài đó là vùng cấm
func _width() -> void:
	var b = load("res://tools/forest_night_builder.gd").new(part)
	b._rng.seed = 2611
	b._parse_v2()
	b._build_fine()
	var w: int = b._fw
	var d: int = b._fd
	var blocked := {}
	var all := GATES.keys() + (["Gate_Ancient"] if part == 2 else [])   # Cổng gai cổ P6: chỉ kiểm lối vòng ở đây, cách mở xem forest_night_gate_autotest
	for g: String in all:
		var br: Node3D = lvl.find_child(g, true, false)
		var hw: float = br.get("width") * 0.5
		for j in d:
			for i in w:
				var lp := br.to_local(Vector3(i * b.FS - b.V_OX, br.global_position.y, j * b.FS - b.V_OZ))
				if absf(lp.x) <= hw + 0.3 and absf(lp.z) <= 1.1:
					blocked[j * w + i] = g
	# loang từ điểm xuất phát; lần lượt gỡ từng gai theo thứ tự đi – suối coi như qua được (cầu cây đổ)
	var goal := {"Bramble_P1": [38, 112], "Bramble_P3": [70, 74], "Bramble_P4": [158, 79], "Bramble_P5": [100, 22], "Gate_Ancient": [70, 21]}
	var opened := []
	for g: String in all:
		var gi := int((goal[g][0] + b.V_OX) / b.FS)
		var gj := int((goal[g][1] + b.V_OZ) / b.FS)
		check(not _reach(b, blocked, opened, gj * w + gi), "%s: chưa mở thì không có lối vòng" % g)
		opened.append(g)
		if OS.get_cmdline_user_args().has("probe"):
			for q: Array in L_ROUTE():
				if not _reach(b, blocked, opened, int((q[1] + b.V_OZ) / b.FS) * w + int((q[0] + b.V_OX) / b.FS)):
					print("   probe %s chưa tới %s" % [g, q])
					break
		check(_reach(b, blocked, opened, gj * w + gi), "%s: mở ra là đi tiếp được" % g)
	# mê cung P4: chặn ngang mỗi nhánh một chỗ thì không còn đường nào khác tới cổng (vách không thủng, không đi tắt)
	var cuts := {"nhánh 1": [121, 125], "nhánh 2": [136, 124], "nối 2-3": [144, 107], "nhánh 3": [151, 122], "nhánh 4": [167, 121]}
	for c: String in (cuts if part == 1 else {}):
		var wall := {}
		var at := Vector2(cuts[c][0], cuts[c][1])
		for j in d:
			for i in w:
				var q := Vector2(i * b.FS - b.V_OX, j * b.FS - b.V_OZ)
				var hit := absf(q.x - at.x) < 1.0 and absf(q.y - at.y) < 6.5 if c == "nối 2-3" else absf(q.y - at.y) < 1.0 and absf(q.x - at.x) < 5.0
				if hit:
					wall[j * w + i] = c
		var gate := int((91 + b.V_OZ) / b.FS) * w + int((149 + b.V_OX) / b.FS)
		check(not _reach(b, wall, [], gate) and _reach(b, wall, [c], gate), "P4: chặn %s là không tới được cổng" % c)
	b._root = null


func _reach(b, blocked: Dictionary, opened: Array, goal: int) -> bool:
	var w: int = b._fw
	var start := roundi(((158 if part == 1 else 79) + b.V_OZ) / b.FS) * w + roundi(((140 if part == 1 else 152) + b.V_OX) / b.FS)
	var seen := PackedByteArray()
	seen.resize(b._fk.size())
	var q := PackedInt32Array([start])
	seen[start] = 1
	var k := 0
	while k < q.size():
		var c := q[k]
		k += 1
		if c == goal:
			return true
		for n: int in [c - 1, c + 1, c - w, c + w]:
			if n < 0 or n >= seen.size() or seen[n] == 1:
				continue
			if b._fk[n] != 0 and b._fk[n] != b.K_WATER:
				continue
			if blocked.has(n) and not opened.has(blocked[n]):
				continue
			seen[n] = 1
			q.append(n)
	return false


func _shrooms() -> void:
	var g: Node3D = lvl.get_node("Gameplay/PathGlow")
	var clumps: PackedVector3Array = g.get("clumps")
	check(g.has_node("Glow_Cast") and g.has_node("Glow_Halo"), "nấm có lớp hắt sáng + quầng xuyên sương")
	var L = load("res://tools/forest_night%s_layout.gd" % ("" if part == 1 else "_2"))
	var p3: Vector4 = lvl.find_child("Fog_Z4", true, false).get("rect")
	var in_p3 := 0
	for i in int(g.get("first_lamp")):
		in_p3 += int(clumps[i].x > p3.x and clumps[i].x < p3.z and clumps[i].z > p3.y and clumps[i].z < p3.w)
	check(in_p3 == 0, "P3: không có nấm dọc đường, chỉ có cây cạnh đèn (%d)" % in_p3)
	var worst := 0.0
	var at := Vector2.ZERO
	for i in L.MAIN_ROUTE.size() - 1:
		var a := Vector2(L.MAIN_ROUTE[i][0], L.MAIN_ROUTE[i][1])
		var c := Vector2(L.MAIN_ROUTE[i + 1][0], L.MAIN_ROUTE[i + 1][1])
		for s in 5:
			var p := a.lerp(c, s / 5.0)
			var foggy := false
			for f in get_nodes_in_group("night_fog"):
				if f.get("dynamic") == true:
					continue   # sương trận Bướm đêm – chỉ có lúc đánh
				var r: Vector4 = f.get("rect")
				if f.name == &"Fog_Z4":
					continue   # P3: chỉ có nấm cạnh đèn
				foggy = foggy or (p.x > r.x and p.x < r.z and p.y > r.y and p.y < r.w)
			if not foggy:
				continue
			var best := INF
			for m in clumps:
				best = minf(best, p.distance_to(Vector2(m.x, m.z)))
			if best > worst:
				worst = best
				at = p
	check(worst < 17.0, "đường chính trong sương (trừ P3): nấm thưa, chỗ xa nấm nhất %.1f m (tại %.0f, %.0f) – %d cụm" % [worst, at.x, at.y, clumps.size()])


func L_ROUTE() -> Array:
	return load("res://tools/forest_night%s_layout.gd" % ("" if part == 1 else "_2")).MAIN_ROUTE
