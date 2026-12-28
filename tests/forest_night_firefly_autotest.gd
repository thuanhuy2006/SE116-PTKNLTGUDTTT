extends SceneTree
## Map Rừng đêm: đom đóm + đèn trạm (P3 – Thung lũng sương, P4 – Rừng nấm).
## Chạy: godot --headless --fixed-fps 60 --path . --script res://tests/forest_night_firefly_autotest.gd
## Kiểm: còn sáng là thắp được, chỉ cần đứng gần · ánh sáng 10 giây, tụt mượt · lồng mở một lần · đứng trong ánh đèn thì sáng đầy lại · làn sáng không
## phải chỗ trú · bot chạy hết lối P3, P4: bỏ qua đèn thì tới cổng đã tắt sáng, đi từ đèn tới đèn thì đủ.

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
	load("res://components/firefly/night_debug_start.gd").call("clean", lvl)      # test: luôn bắt đầu từ đầu
	root.add_child(lvl)
	current_scene = lvl
	p = lvl.get_node("Player")
	var lift_ready: int = (get_first_node_in_group("firefly_swarm").get("_lift").get("_mats") as Array).size()
	p.get_node("Health").set("immune", true)
	for e in get_nodes_in_group("enemy"):
		e.process_mode = Node.PROCESS_MODE_DISABLED
	await frames(30)
	sw = get_first_node_in_group("firefly_swarm")
	sw.set("has_swarm", true)
	check(lift_ready >= 8, "vật liệu tự sáng của Foxy có sẵn ngay lúc vào màn (%d mảng màu) – kịp cho màn tải vẽ trước shader" % lift_ready)
	await _first_cage()
	await _visible_fog()
	await _foxy_lift()
	await _light_rules()
	await _sanity()
	await _bots()
	sm.call("set_value", "progress_world", "cleared_nodes", saved)
	print("DONE fails=%d" % fails)
	quit(1 if fails > 0 else 0)


## Lồng: đóng thì ánh sáng bị nhốt (không trú, không hắt ra đất), tự kêu gọi; mở thì sáng rộng 5 m như đèn. Lồng đầu có đom đóm lạc dẫn tới
func _first_cage() -> void:
	var c := lvl.find_child("Cage01", true, false) as Node3D
	var o := c.global_position
	var lamp := _lamp("Lamp_P1")
	check(is_equal_approx(c.get("clear_radius"), lamp.get("clear_radius")), "vùng sáng lồng = vùng sáng đèn (%.1f m)" % c.get("clear_radius"))
	var near := INF
	for q: Vector3 in lvl.get_node("Gameplay/PathGlow").get("clumps"):
		for k in get_nodes_in_group("firefly_cage"):
			near = minf(near, Vector2(q.x - k.global_position.x, q.z - k.global_position.z).length())
	check(near > 5.5, "không cụm nấm xanh nào nằm trong vùng sáng của lồng (gần nhất %.1f m)" % near)
	_put(o.x + 34.0, o.z + 11.0)
	await frames(60)
	check(c.get("_stray_t") < 0.0, "còn xa lồng: đom đóm lạc chưa bay")
	_put(o.x + 22.0, o.z + 9.0)
	await frames(20)
	var s0: Vector3 = o + (c.call("_stray_at", 0) as Vector3)
	await frames(260)
	var s1: Vector3 = o + (c.call("_stray_at", 0) as Vector3)
	check(s0.distance_to(p.global_position) < 6.0 and s1.distance_to(o) < 3.0 and c.get("_stray_k") == 1.0,
		"tới gần: đom đóm lạc tách ra từ chỗ Foxy (cách %.1f m) bay tới lượn quanh lồng (cách %.1f m)" % [s0.distance_to(p.global_position), s1.distance_to(o)])
	check(c.get("_bumps") == 0, "đứng xa: đom đóm trong lồng chưa đập nan")
	_put(o.x + 2.6, o.z + 1.0)
	await frames(100)
	check(c.get("_bumps") >= 2 and c.get("_want") == 1.0 and (c.get("_dir") as Vector3).dot(Vector3(2.6, 0, 1).normalized()) > 0.95, "lại gần: đom đóm dồn về phía Foxy, đập nan (%d nhịp)" % c.get("_bumps"))
	check(not c.call("lights_point", p.global_position) and c.get("_pool").scale.x < 2.0 and not c.get("_beam").visible, "lồng đóng: chưa trú được, đất quanh lồng tối")
	var hint := lvl.find_child("HintZone_82_146", true, false)
	check(hint.get_node_or_null(hint.get("until_path")) == c and not hint.call("_done"), "lời nhắc chém lồng còn hiện khi lồng chưa mở")
	_put(o.x - 18.0, o.z - 11.0)
	await frames(660)
	var back: float = c.get("_stray_t")
	check(back >= 0.0 and back < 11.0, "bỏ qua lồng đi vào sương: đom đóm lại bay từ Foxy về lồng")
	_put(o.x + 2.6, o.z + 1.0)
	c.call("on_tail_hit", p.global_position)
	await frames(120)
	check(c.call("lights_point", o + Vector3(4.9, 0, 0)) and not c.call("lights_point", o + Vector3(5.2, 0, 0)) and c.get("_pool").scale.x > 5.0 and c.get("_beam").visible,
		"mở lồng: ánh sáng tràn ra đúng 5 m")
	check(c.get("_stray_k") == 0.0 and hint.call("_done"), "mở rồi: đom đóm lạc tan, đi ngang không nhắc chém nữa")


## Foxy tự sáng nhẹ ở chỗ tối, về màu gốc ở chỗ sáng (đèn / lồng / đàn đom đóm còn nhiều)
func _foxy_lift() -> void:
	var f: Node = sw.get("_lift")
	var hat: StandardMaterial3D = f.get("_hat")
	var m0: StandardMaterial3D = (f.get("_mats") as Array)[0]
	var was: float = sw.get("burn_interval")
	sw.set("burn_interval", 9999.0)
	_put(70, 74)
	sw.set("count", 8)
	await frames(60)
	check(f.get("amount") == 0.0 and hat.albedo_color.is_equal_approx(f.get("_hat_base")) and m0.emission_energy_multiplier < 0.01, "đàn đom đóm đầy: Foxy đúng màu gốc")
	sw.set("count", 2)
	await frames(60)
	var half: float = f.get("amount")
	sw.set("count", 0)
	await frames(60)
	check(half > 0.2 and half < 0.8 and f.get("amount") == 1.0 and hat.albedo_color.b > 0.8 and m0.emission_energy_multiplier > 0.3,
		"cạn dần thì sáng lên dần (%.2f), hết sáng thì sáng hết mức" % half)
	var l := _lamp("Lamp_P3_1")
	l.call("_finish_light")
	_put(l.global_position.x + 3.0, l.global_position.z + 1.0)
	sw.set("count", 0)
	await frames(6)
	var mid: float = f.get("amount")
	await frames(60)
	check(mid > 0.5 and f.get("amount") == 0.0, "vào vùng đèn: dịu về màu gốc, chuyển êm chứ không nháy")
	var src := (p.get_node("VisualRoot/Model").find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh.surface_get_material(2) as StandardMaterial3D
	check(not src.emission_enabled, "vật liệu gốc của model dùng chung không bị sửa")
	l.call("snuff") if l.has_method("snuff") else l.set("is_on", false)
	sw.set("burn_interval", was)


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
	await frames(300)
	check(sw.get("count") in [4, 5], "đứng 5 s ở đường không sương: còn nửa ánh sáng (%d)" % sw.get("count"))
	await frames(500)
	check(sw.get("count") == 0 and sw.get("mind") == 0.0, "ngoài sương hết đom đóm: không mất tỉnh táo")
	var cage := lvl.find_child("Cage03", true, false) as Node3D
	_put(cage.global_position.x - 1.6, cage.global_position.z)
	await frames(5)
	await frames(120)
	check(sw.get("count") == 0 and not cage.get("is_open"), "lồng còn đóng: đứng cạnh không được gì")
	cage.call("on_tail_hit", p.global_position)
	await frames(300)
	check(sw.get("count") == 8 and cage.get("is_open") and not cage.is_in_group("tail_hittable"), "chém lồng một lần: mở hẳn, sáng đầy, đứng cạnh không tàn")
	sw.call("lose")
	_put(cage.global_position.x + 12.0, cage.global_position.z)
	await frames(30)
	_put(cage.global_position.x - 1.6, cage.global_position.z)
	await frames(150)
	check(sw.get("has_swarm") and sw.get("count") == 8, "hồi sinh mất đàn: chỉ lại gần lồng đã mở là đầy lại (%d)" % sw.get("count"))
	# từ lồng gần nhất tới mép mỗi vùng sương trên đường chính còn mấy con
	var cages: Array = load("res://tools/forest_night_layout.gd").CAGES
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
				var left := 8 - int(maxf(best - 5.0, 0.0) / 4.8 / float(sw.get("burn_interval")))
				check(left >= 4, "vào sương ở (%.0f, %.0f): lồng cách %.0f m, đi chậm tới nơi còn ~%d / 8" % [q.x, q.y, best, left])
			was = now


func _light_rules() -> void:
	var l := _lamp("Lamp_P3_B")
	var at := l.global_position
	_put(at.x - 5.0, at.z)
	sw.set("count", 8)
	sw.set("_burn_t", 0.0)
	await frames(60)
	check(float(l.get("progress")) == 0.0, "đứng cách đèn 5 m: không thắp")
	_put(at.x - 1.8, at.z)
	sw.set("count", 1)
	sw.set("_burn_t", 0.6)
	await frames(24)
	var k: float = l.get("progress")
	check(k > 0.2 and k < 0.6 and l.call("is_lighting"), "còn chút ánh sáng, đứng gần: vòng đầy dần (%.2f)" % k)
	await frames(40)
	var k2: float = l.get("progress")
	check(sw.get("count") == 0 and not l.get("is_on") and k2 < 0.65, "tắt sáng giữa chừng: chưa thắp được, vòng tụt dần (%.2f)" % k2)
	sw.set("count", 1)
	sw.set("_burn_t", 0.0)
	var lit0: float = sw.call("level")
	var t := 0
	while not l.get("is_on") and t < 200:
		t += 1
		await physics_frame
	check(l.get("is_on") == true and t < 80, "chỉ còn 1 nấc sáng vẫn thắp được, mất %.1f s, không cần bấm / chém" % (t / 60.0))
	check(lit0 > 0.0, "ánh sáng vẫn tụt trong lúc thắp")
	await frames(300)
	check(sw.get("count") == sw.get("max_count"), "đứng trong ánh đèn: sáng đầy lại (%d)" % sw.get("count"))
	var far: Vector3 = l.call("_point_at", 14.0)
	check(not l.call("lights_point", far), "dải làn sáng chạy qua không phải chỗ trú")
	l.call("snuff")
	check(float(l.get("progress")) == 0.0 and not l.get("is_on"), "đèn bị dập → về chưa thắp")
	await frames(100)
	check(l.get("is_on") == true, "đứng cạnh đèn vừa bị dập: thắp lại được ngay, không phải chờ")
	l.call("snuff")
	_put(at.x - 5.0, at.z)
	# vùng sáng co lại liên tục, đầy → tắt = 10 giây
	_put(70, 74)
	sw.set("count", 8)
	sw.set("_burn_t", 0.0)
	var n := 0
	var last: float = sw.call("level")
	var smooth := true
	while sw.call("is_lit") and n < 900:
		n += 1
		await physics_frame
		var v: float = sw.call("level")
		smooth = smooth and v <= last + 0.001 and last - v < 0.03
		last = v
	check(absf(n / 60.0 - 10.0) < 0.3 and smooth, "đầy sáng → tắt hẳn: %.1f s, tụt mượt" % (n / 60.0))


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
	# máu tụt phải ÊM: không khựng, không đứng hình, không chớp đỏ
	var vfx: Object = p.get("combat_vfx")
	var stops: int = vfx.get("player_hurt_hitstop_count")
	var hp1: int = h.get("hp")
	var jerk := 0
	for i in 180:
		await physics_frame
		jerk += int(str(p.get("fsm").current_state.name).to_lower() == "hurt" or float(vfx.get("_damage_flash")) > 0.01)
	check(h.get("hp") < hp1 and jerk == 0 and vfx.get("player_hurt_hitstop_count") == stops, "máu tụt êm: %d → %d, khung bị khựng / chớp đỏ %d" % [hp1, h.get("hp"), jerk])
	check(h.get("hp") < hp0, "sau 6 s máu mới tụt (%d → %d máu)" % [hp0, h.get("hp")])
	sw.set("count", 8)
	await frames(75)
	check(sw.get("mind") == 0.0, "có ánh sáng lại → tỉnh sau ~1 s")
	h.set("immune", true)


const ZONES := {
	"P3": {"from": [33, 88], "to": [56, 63.5], "start": [33, 87], "lamps": ["Lamp_P3_1", "Lamp_P3_2", "Lamp_P3_3"], "lit": []},
	"P4": {"from": [103, 94], "to": [149, 90.5], "start": [99.5, 96.5], "lamps": ["Lamp_P4_1", "Lamp_P4_2", "Lamp_P4_3", "Lamp_P4_4", "Lamp_P4_Moi", "Lamp_P4_Cut"], "lit": ["Lamp_P4_1"]},
}


## Chạy dọc đường chính một khu từ lồng cửa vào tới đèn cổng. `lamps`: ghé thắp đèn trú và đứng hồi đầy.
## `detour`: rẽ nhầm [điểm route, các điểm ngõ cụt…] rồi quay ra
func _bot(zone: String, speed: float, lamps: bool, detour := []) -> Dictionary:
	var zd: Dictionary = ZONES[zone]
	for n: String in zd.lamps:
		if _lamp(n).get("is_on") and not zd.lit.has(n):
			_lamp(n).call("snuff")
		_lamp(n).set("progress", 1.0 if zd.lit.has(n) else 0.0)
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
					if n == "Lamp_P4_Cut" and detour.is_empty():
						continue
					var l := _lamp(n)
					if not visited.has(n) and p.global_position.distance_to(l.global_position) < 6.5:   # thấy cây nấm cạnh đèn là ghé
						# ghé lại sát đèn, đứng tới khi đèn sáng và sáng đầy lại
						var back := p.global_position
						var w := await _walk(l.global_position, speed, 2.0)
						t += w
						visited[n] = sw.get("count")
						var g := 0
						while (not l.get("is_on") or sw.get("count") < 8) and g < 500:
							g += 1
							await physics_frame
						if not l.get("is_on"):
							stuck = true
							print("   không thắp được ", n)
						await _walk(back, speed, 1.0)
						sw.set("count", 8)
						sw.set("_burn_t", 0.0)
		if i >= 900:
			stuck = true
			print("   kẹt ở ", p.global_position, " đi tới ", to)
			break
	for q: String in ["right", "left", "up", "down"]:
		Input.action_release(q)
	return {"count": sw.get("count"), "t": t / 60.0, "dark": dark / 60.0, "at": visited, "stuck": stuck}


func _walk(to: Vector3, speed: float, stop: float) -> int:
	var i := 0
	while i < 300:
		i += 1
		var d := Vector2(to.x - p.global_position.x, to.z - p.global_position.z)
		if d.length() < stop:
			break
		d = d.normalized() * speed
		for q: Array in [["right", d.x], ["left", -d.x], ["down", d.y], ["up", -d.y]]:
			if q[1] > 0.02:
				Input.action_press(q[0], q[1])
			else:
				Input.action_release(q[0])
		await physics_frame
	for q: String in ["right", "left", "up", "down"]:
		Input.action_release(q)
	return i


func _bots() -> void:
	for zone: String in ZONES:
		var n: int = ZONES[zone].lamps.filter(func(q: String) -> bool: return q != "Lamp_P4_Cut").size()
		var r := await _bot(zone, 1.0, false)
		check(not r.stuck and r.count == 0, "%s · thuộc đường, chạy hết tốc, KHÔNG thắp đèn: %.1f s, tới cổng còn %d / 8, tối %.1f s → không thắp nổi đèn cổng" % [zone, r.t, r.count, r.dark])
		r = await _bot(zone, 1.0, true)
		check(not r.stuck and r.count >= 3 and r.at.size() == n, "%s · chạy hết tốc, từ đèn tới đèn: còn %d / 8 · lúc tới từng đèn %s" % [zone, r.count, r.at])
		r = await _bot(zone, 0.65, true)
		check(not r.stuck and r.dark == 0.0 and r.at.size() == n, "%s · dò dẫm (65%% tốc độ), từ đèn tới đèn: còn %d / 8, tối %.1f s · %s" % [zone, r.count, r.dark, r.at])
	var r := await _bot("P4", 0.65, true, [[136, 112], [136, 119], [139.5, 119]])
	check(not r.stuck and r.dark < 6.0, "P4 · dò dẫm + lạc ngõ cụt giữa mê cung (ngõ cụt có đèn nhỏ): tối %.1f s · còn %d / 8 · %s" % [r.dark, r.count, r.at])
