extends SceneTree
## Map Rừng đêm: Ong hút sáng (P4). Chạy: godot --headless --fixed-fps 60 --path . --script res://tests/forest_night_bee_autotest.gd
## Kiểm: hút từ xa không mất máu · mỗi lúc một con · no thì bỏ chạy theo lối đi · hạ kịp → trả lại, quá hạn → mất hẳn ·
## chém đứt sợi · vách chắn · đèn là chỗ an toàn · nấm chỉ thức khi đàn tới gần.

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
	await _sockets()
	await _first()
	await _steal()
	await _swallow()
	await _cut()
	await _wall_and_lamp()
	await _nest()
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
	sw.get("thieves").clear()
	sw.set("weak", 0.0)
	return b


func _glow() -> void:
	var g := lvl.get_node("Gameplay/PathGlow")
	var clumps: PackedVector3Array = g.get("clumps")
	var on := func(lit_only := false) -> int:
		var n := 0
		for i in clumps.size():
			var c := clumps[i]
			if c.x > 104 and c.x < 182 and c.z > 86 and c.z < 148 and g.call("level_of", i) > 0.05:
				n += 1
		return n
	check(on.call() == 0, "chưa tới P4: %d cụm nấm P4 sáng" % on.call())
	lvl.find_child("Lamp_P4_2", true, false).call("_finish_light")
	await frames(90)
	var mid: int = on.call()
	await frames(420)
	check(mid > 0 and on.call() == 0, "thắp đèn: %d cụm loé rồi ngủ lại (%d)" % [mid, on.call()])
	sw.set("count", 8)
	_put(121, 126)
	await frames(60)
	var near: int = on.call()
	_put(102, 95)
	await frames(200)
	check(near > 0 and on.call() >= near, "đàn tới gần: %d cụm thức và giữ sáng" % near)
	lvl.find_child("Lamp_P4_2", true, false).call("snuff")


## Vòng tròn trên đèn (cần mấy con): trong sương chỉ hiện khi ánh sáng của đàn chạm tới
func _sockets() -> void:
	var l := lvl.find_child("Lamp_P4_2", true, false)
	var shown := func() -> bool: return (l.get("_sockets")[0] as Node3D).visible
	_put(121, 132)
	sw.set("count", 8)
	await frames(5)
	check(not shown.call(), "đèn trong sương cách 8 m: không thấy vòng tròn")
	_put(129, 131)
	await frames(5)
	check(shown.call(), "ánh sáng đàn chạm tới đèn: hiện vòng tròn")
	sw.set("count", 0)
	await frames(5)
	check(not shown.call(), "hết đom đóm, cách 3,5 m: không thấy")
	sw.set("count", 8)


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
		check(at != Vector3.INF and at.distance_to(l.global_position) > 8.0, "tốc độ %d%%: bị hút ở (%.0f, %.0f), cách đèn 1 %.1f m · ong lao %.1f m/s · mất %d con" % [speed * 100, at.x, at.z, at.distance_to(l.global_position), top, b.get("stolen")])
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
	check(at > 0 and sw.get("count") == 6 and b.get("stolen") == 2 and b.get("fleeing") and d0 > 3.0, "giật một phát 2 con sau %.1f s từ xa %.1f m rồi trốn ngay" % [at / 60.0, d0])
	await frames(40)
	check(sw.call("radius") < r8 * 0.55, "mất con đầu đàn: vùng sáng %.1f → %.1f m" % [r8, sw.call("radius")])
	check(h.get("hp") == hp0, "không mất máu")
	await frames(100)
	check(b.global_position.distance_to(p.global_position) > 7.5, "chạy xa %.1f m" % b.global_position.distance_to(p.global_position))
	sw.set("count", 4)
	for i in 3:
		b.call("take_hit", 13.0, Vector3.FORWARD)
		await frames(8)
	await frames(150)
	check(sw.get("count") == 8 and sw.get("weak") == 0.0 and sw.call("radius") > r8 * 0.99, "hạ kịp: 4 + 2 bị cướp + 2 thưởng = %d con, vùng sáng trở lại" % sw.get("count"))


func _swallow() -> void:
	_put(121, 125)
	var b := _bee(121, 131)
	for i in 600:
		await physics_frame
		if b.get("fleeing"):
			break
	await frames(200)
	check(b.get("stolen") == 2 and sw.get("weak") == 1.0, "3,3 s sau vẫn còn giữ, vùng sáng vẫn yếu")
	await frames(190)
	check(b.get("stolen") == 0 and sw.get("weak") == 0.0 and sw.get("count") == 6, "quá 6 s: nuốt mất 2 con, vùng sáng hồi theo số còn lại")
	b.call("take_hit", 99.0, Vector3.FORWARD)
	await frames(150)
	check(sw.get("count") == 6, "hạ muộn: không lấy lại được (%d con)" % sw.get("count"))


func _cut() -> void:
	_put(121, 125)
	var b := _bee(121, 131)
	for i in 600:
		await physics_frame
		if (b.get("_thread") as Node3D).visible:
			break
	await frames(10)
	b.call("take_hit", 13.0, Vector3.FORWARD)
	await frames(3)
	check(not (b.get("_thread") as Node3D).visible and sw.get("drainer") == null and sw.get("count") == 8, "chém trúng trước lúc giật: đứt sợi, không mất con nào")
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
	sw.set("burn_interval", 1.5)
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
	check(t > 240, "đứng yên cạnh tổ: đàn cầm cự %.1f s" % (t / 60.0))
