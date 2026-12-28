extends SceneTree
## Map Rừng đêm: Ong hút sáng (P4). Chạy: godot --headless --fixed-fps 60 --path . --script res://tests/forest_night_bee_autotest.gd
## Kiểm: hút từ xa không mất máu · mỗi lúc một con · no thì bỏ chạy theo lối đi · hạ kịp → trả lại, quá hạn → mất hẳn ·
## bị đánh không đứt sợi · vách chắn · đèn là chỗ an toàn · nấm chỉ thức khi đàn tới gần.

var fails := 0
var lvl: Node3D
var p: CharacterBody3D
var sw: Node3D
var bees: Array = []
var first_bee: Node3D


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
	for e in get_nodes_in_group("enemy"):
		if "stolen" in e and e.global_position.distance_to(Vector3(126.5, 1, 131.5)) < 3.0:
			first_bee = e
	await frames(40)
	sw = get_first_node_in_group("firefly_swarm")
	sw.set("has_swarm", true)
	sw.set("burn_interval", 999.0)
	await _glow()
	var z6 := lvl.get_node("Gameplay/Z6_RungNam")
	for e in get_nodes_in_group("enemy"):
		if z6.is_ancestor_of(e):
			check("stolen" in e, "P4 chỉ có ong (%s)" % e.get("display_name"))
		if "stolen" in e:
			bees.append(e)
		e.process_mode = Node.PROCESS_MODE_DISABLED
	await _first()
	await _steal()
	await _swallow()
	await _cut()
	await _wall_and_lamp()
	await _nest()
	await _popup()
	sm.call("set_value", "progress_world", "cleared_nodes", saved)
	print("DONE fails=%d" % fails)
	quit(1 if fails > 0 else 0)


func _put(x: float, z: float) -> void:
	p.global_position = Vector3(x, 1.1, z)
	p.velocity = Vector3.ZERO


## Lấy một con ong mới, đặt vào chỗ
var _next := 0
func _bee(x: float, z: float) -> Node3D:
	for e in bees:
		if is_instance_valid(e):
			e.process_mode = Node.PROCESS_MODE_DISABLED
	var b: Node3D = load("res://entities/enemies/forest/light_eater.gd").new()
	b.position = Vector3(x, 1.0, z)
	lvl.add_child(b)
	bees.append(b)
	sw.set("count", 8)
	sw.set("drain_rest", 0.0)
	sw.set("weak", 0.0)
	return b


func _glow() -> void:
	var g := lvl.get_node("Gameplay/PathGlow")
	var fog := 0
	var clumps: PackedVector3Array = g.get("clumps")
	for i in int(g.get("first_lamp")):
		fog += int((g.get("_foggy") as PackedFloat32Array)[i] > 0.5)
	check(fog > 12, "nấm dọc đường sáng sẵn trong sương: %d cụm" % fog)
	var rings := clumps.size() - int(g.get("first_lamp"))
	var need := get_nodes_in_group("firefly_lamp").filter(func(l: Node) -> bool: return not l.get("violet_off")).size()
	check(rings == need, "mỗi đèn đúng một cây nấm, trừ 4 đèn sân Bướm (%d)" % rings)
	var arena := lvl.find_child("MothArena", true, false) as Node3D
	var near := INF
	for c in clumps:
		near = minf(near, Vector2(c.x - arena.global_position.x, c.z - arena.global_position.z).length())
	check(near > 14.0, "không cây nấm xanh nào trong sân Bướm (gần nhất %.1f m)" % near)


## Con ong đầu của P4: đi theo đường chính từ đèn 1 (chạy / dò dẫm) – phải bị hút khi đã ở hẳn trong sương
func _first() -> void:
	var b: Node3D = null
	for e in bees:
		if e == first_bee:
			b = e
	check(b != null, "có ong đầu ở khúc quanh")
	b.process_mode = Node.PROCESS_MODE_INHERIT
	for speed: float in [0.65, 1.0]:
		b.global_position = Vector3(126.5, 1.0, 131.5)
		b.set("home", b.global_position)
		b.set("stolen", 0)
		b.set("fleeing", false)
		b.set("_steal_cd", 0.0)
		b.call("_set_state", 1)
		sw.set("count", 8)
		sw.set("drain_rest", 0.0)
		_put(121, 113)
		var top := 0.0
		var at := Vector3.INF
		var t := 0
		var last := b.global_position
		for to: Vector2 in [Vector2(121, 127), Vector2(125, 132), Vector2(133, 132), Vector2(136, 127)]:
			for i in 300:
				var d := to - Vector2(p.global_position.x, p.global_position.z)
				if d.length() < 1.2:
					break
				d = d.normalized() * speed
				for q: Array in [["right", d.x], ["left", -d.x], ["down", d.y], ["up", -d.y]]:
					if q[1] > 0.02: Input.action_press(q[0], q[1])
					else: Input.action_release(q[0])
				await physics_frame
				t += 1
				top = maxf(top, (b.global_position - last).length() * 60.0)
				last = b.global_position
				if at == Vector3.INF and b.get("stolen") > 0:
					at = p.global_position
		for q: String in ["right", "left", "up", "down"]:
			Input.action_release(q)
		var l := lvl.find_child("Lamp_P4_1", true, false)
		check(at != Vector3.INF and at.distance_to(l.global_position) > 8.0, "tốc độ %d%%: bị hút ở (%.0f, %.0f), cách đèn 1 %.1f m · ong lao %.1f m/s · cướp hết (%d đốm)" % [speed * 100, at.x, at.z, at.distance_to(l.global_position), top, b.get("stolen")])
	await _chase_first(b)
	if is_instance_valid(b):
		b.process_mode = Node.PROCESS_MODE_DISABLED
	sw.set("drainer", null)


## Đứng cho ong đầu hút no rồi đuổi theo chém bằng phím thật: phải đuổi một quãng, và lấy lại được
func _chase_first(b: Node3D) -> void:
	b.global_position = Vector3(126.5, 1.0, 131.5)
	b.set("stolen", 0)
	b.set("fleeing", false)
	b.set("_steal_cd", 0.0)
	b.call("_set_state", 1)
	sw.set("count", 8)
	sw.set("drain_rest", 0.0)
	sw.set("drainer", null)
	_put(122, 127)
	for i in 600:
		await physics_frame
		if b.get("fleeing"):
			break
	await frames(25)   # người chơi phản ứng ~0,4 s
	var from := p.global_position
	var t := 0
	while t < 420 and is_instance_valid(b) and b.get("stolen") > 0:
		var d := Vector2(b.global_position.x - p.global_position.x, b.global_position.z - p.global_position.z)
		var v := d.normalized()
		for q: Array in [["right", v.x], ["left", -v.x], ["down", v.y], ["up", -v.y]]:
			if q[1] > 0.02: Input.action_press(q[0], q[1])
			else: Input.action_release(q[0])
		if d.length() < 2.6 and t % 8 == 0: Input.action_press("attack")
		elif t % 8 == 4: Input.action_release("attack")
		await physics_frame
		t += 1
	for q: String in ["right", "left", "up", "down", "attack"]:
		Input.action_release(q)
	var run := p.global_position.distance_to(from)
	await frames(120)
	check(run > 6.0 and sw.get("count") == 8, "đuổi ong đầu: chạy %.1f m, %.1f s, đàn về %d con" % [run, t / 60.0, sw.get("count")])


func _steal() -> void:
	_put(121, 125)
	var h := p.get_node("Health")
	var hp0: int = h.get("hp")
	var b := _bee(121, 131)
	var r8: float = sw.call("radius")
	var at := -1
	var d0 := 0.0
	for i in 600:
		await physics_frame
		if sw.get("count") < 8:
			at = i
			d0 = b.global_position.distance_to(p.global_position)
			break
	check(at > 0 and sw.get("count") == 0 and b.get("stolen") > 0 and b.get("fleeing") and d0 > 3.0, "cướp HẾT ánh sáng sau %.1f s từ xa %.1f m rồi trốn ngay" % [at / 60.0, d0])
	await frames(40)
	check(sw.call("radius") == 0.0 and float(sw.get("mind")) > 0.0, "quanh Foxy tối hẳn (vùng sáng %.1f → 0 m), đồng hồ mất tỉnh táo chạy" % r8)
	var hole: Array = b.call("fog_clear_points")
	check(hole.size() == 1 and hole[0].z < 1.2 and not b.is_in_group("firefly_light"), "ong chỉ lộ thân, không soi đường / không phải chỗ sáng")
	check(h.get("hp") == hp0, "không mất máu")
	await frames(100)
	check(b.global_position.distance_to(p.global_position) > 7.5, "chạy xa %.1f m" % b.global_position.distance_to(p.global_position))
	for i in 3:
		b.call("take_hit", 13.0, Vector3.FORWARD)
		await frames(8)
	await frames(150)
	check(sw.get("count") == 8 and sw.call("radius") > r8 * 0.8, "hạ kịp: ánh sáng đầy lại (%d / 8)" % sw.get("count"))


## Lần đầu bị cướp: game dừng, Sylph chỉ con ong; bấm chém thì chơi tiếp. Lần sau thôi
func _popup() -> void:
	var dm := root.get_node("DialogueManager")
	var smg := root.get_node("SaveManager")
	for e in bees:      # ong của các bài trước (có con đang ôm ánh sáng)
		if is_instance_valid(e):
			e.free()
	bees.clear()
	await frames(40)
	for id in dm.get("lines"):
		smg.call("set_value", "dialogue", id, true)
	smg.call("set_value", "dialogue", "forest.guide_bee", null)
	set_meta("dialogue_test", true)
	for round in 2:
		_put(121, 125)
		await frames(10)
		var b := _bee(121, 131)
		var n := 0
		while not bool(b.get("fleeing")) and n < 600:
			n += 1
			await physics_frame
		await frames(50)
		var open := bool(dm.call("is_guiding"))
		if round == 0:
			var ov := root.get_node_or_null("TutorialOverlay")
			check(open and paused and dm.get("_current") == "forest.guide_bee", "lần đầu bị cướp: game dừng, Sylph nhắc đuổi theo hạ ong")
			var mark := Vector3.ZERO
			if ov != null:
				mark = ((ov.get("_dim") as ColorRect).material as ShaderMaterial).get_shader_parameter(&"mark")
			var seen := root.get_camera_3d().unproject_position(b.global_position + Vector3.UP * 0.6)
			check(dm.get("_guide_target_node") == b and mark.z > 1.0 and Vector2(mark.x, mark.y).distance_to(seen) < 4.0, "khoanh đúng con ong vừa cướp")
			var at := b.global_position
			await frames(60)
			check(b.global_position.distance_to(at) < 0.01, "đang đọc thì ong không chạy mất")
			var ev := InputEventAction.new()
			ev.action = "attack"
			ev.pressed = true
			Input.parse_input_event(ev)
			await frames(6)
			check(not paused and not bool(dm.call("is_guiding")) and int(b.get("stolen")) > 0, "bấm chém: chơi tiếp, ong vẫn đang giữ ánh sáng")
			ev = InputEventAction.new()
			ev.action = "attack"
			ev.pressed = false
			Input.parse_input_event(ev)
		else:
			check(not open and not paused, "lần sau không nhắc nữa")
		b.call("take_hit", 99.0, Vector3.FORWARD)
		await frames(150)
	remove_meta("dialogue_test")
	smg.call("clear_section", "dialogue")


func _swallow() -> void:
	_put(121, 125)
	var b := _bee(121, 131)
	for i in 600:
		await physics_frame
		if b.get("fleeing"):
			break
	await frames(200)
	check(b.get("stolen") > 0 and sw.get("count") == 0, "3,3 s sau ong vẫn giữ, Foxy vẫn tối")
	await frames(190)
	check(b.get("stolen") == 0 and sw.get("count") == 0, "quá 6 s: ong nuốt mất, vẫn tối – phải tìm đèn / lồng")
	b.call("take_hit", 99.0, Vector3.FORWARD)
	await frames(150)
	check(sw.get("count") == 0, "hạ muộn: không lấy lại được (%d)" % sw.get("count"))


func _cut() -> void:
	_put(121, 125)
	var b := _bee(121, 131)
	for i in 600:
		await physics_frame
		if (b.get("_thread") as Node3D).visible:
			break
	await frames(10)
	# đánh giữa lúc hút (chém thường, gió Quạt, sóng Búa): không ngắt được, vẫn mất ánh sáng
	b.call("take_hit", 13.0, Vector3.FORWARD)
	b.call("weapon_react", &"fan_push", Vector3(17, 0, 0))
	await frames(3)
	b.call("weapon_react", &"hammer_slam", Vector3(8, 6, 0), 1.2)
	await frames(3)
	check((b.get("_thread") as Node3D).visible and sw.get("drainer") == b and b.call("is_draining"), "bị đánh lúc đang hút: không ngắt")
	await frames(75)
	check(sw.get("count") == 0 and b.get("stolen") > 0, "… và vẫn cướp được ánh sáng")
	b.call("take_hit", 99.0, Vector3.FORWARD)
	await frames(150)
	check(sw.get("count") == 8, "hạ nó thì lấy lại đủ (%d)" % sw.get("count"))
	if is_instance_valid(b):
		b.queue_free()
	sw.set("drainer", null)


func _wall_and_lamp() -> void:
	_put(136, 124)   # nhánh 2; ong ở nhánh 3, cách một vách
	var b := _bee(151, 124)
	b.set("lit_detect", 30.0)
	b.set("detect_radius", 30.0)
	b.set("tether_max", 30.0)
	b.set("drain_range", 20.0)
	await frames(240)
	check(sw.get("count") == 8, "có vách chen giữa: không hút được")
	b.queue_free()
	_put(121, 118)   # trong vùng sáng đèn 1
	b = _bee(121, 126)
	var l := lvl.find_child("Lamp_P4_1", true, false)
	var worst := INF
	for i in 400:
		await physics_frame
		worst = minf(worst, Vector2(b.global_position.x - l.global_position.x, b.global_position.z - l.global_position.z).length())
	check(sw.get("count") == 8 and worst > 6.5, "Foxy trong ánh đèn: an toàn, ong ở ngoài (gần nhất %.1f m)" % worst)
	b.queue_free()


## Chạy qua tổ 4 ong không đánh trả, sương vẫn đốt đom đóm
func _nest() -> void:
	sw.set("burn_interval", 1.25)
	sw.set("count", 8)
	sw.set("drain_rest", 0.0)
	var mine: Array = []
	for e in bees:
		if is_instance_valid(e) and e.get_parent().name == "Z6_RungNam" and e.global_position.x > 160:
			e.process_mode = Node.PROCESS_MODE_INHERIT
			mine.append(e)
	_put(167, 118)
	var both := 0
	var t := 0
	for i in 900:
		await physics_frame
		t = i
		var n := 0
		for e in mine:
			n += int((e.get("_thread") as Node3D).visible)
		both = maxi(both, n)
		if sw.get("count") == 0:
			break
	check(mine.size() == 4 and both == 1, "tổ 4 ong: mỗi lúc %d sợi" % both)
	check(t > 50, "đứng yên cạnh tổ: %.1f s là bị cướp sạch" % (t / 60.0))
