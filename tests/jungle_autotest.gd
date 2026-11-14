extends SceneTree
# Kiểm tra tự động màn Rừng rậm (levels/forest/jungle.tscn) với Foxy3D.
# Chạy: godot --headless --fixed-fps 60 --path . --script res://tests/jungle_autotest.gd -- all
# Test: hp vine rabbit bee boar beetle log thorn zone boulder arena
# In "RESULT <tên> PASS/FAIL"; cuối cùng "DONE fails=<n>".

var lvl: Node3D
var p: CharacterBody3D
var dn


func _initialize() -> void:
	var which := OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "all"
	lvl = load("res://levels/forest/jungle.tscn").instantiate()
	get_root().add_child(lvl)
	current_scene = lvl
	p = lvl.get_node("Player")
	p.set("camera_focus_enabled", false)   # lia camera khi cổng mở khóa điều khiển – tắt cho test
	dn = get_root().get_node("DayNight")
	await frames(10)
	var names := ["hp", "vine", "rabbit", "bee", "boar", "beetle", "log", "thorn", "zone", "boulder", "arena"] if which == "all" else [which]
	var fails := 0
	for n in names:
		await reset()
		var ok: bool = await call("t_" + n)
		print("RESULT ", n, " ", "PASS" if ok else "FAIL", " pos=", p.global_position.snapped(Vector3.ONE * 0.1), " hp=", p.get_node("Health").hp)
		if not ok:
			fails += 1
	print("DONE fails=", fails)
	quit()


# ---------- hỗ trợ ----------
func frames(n: int) -> void:
	for i in n:
		await physics_frame

func secs(s: float) -> void:
	await frames(int(s * 60))

## Tọa độ ô → thế giới (tâm ô, trên mặt đất)
func cell(cx: float, cz: float) -> Vector3:
	var x := cx * 2.0
	var z := cz * 2.0
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, 30, z), Vector3(x, -10, z), 1)
	q.exclude = [p.get_rid()]
	var hit := lvl.get_world_3d().direct_space_state.intersect_ray(q)
	return Vector3(x, (hit.position.y if hit else 1.0) + 0.1, z)

func tp(cx: float, cz: float) -> void:
	p.global_position = cell(cx, cz)
	p.velocity = Vector3.ZERO
	p.get_node("Health").heal_full()
	await frames(20)

func face(dir: Vector3) -> void:
	p.face_direction(dir, true)

func attack(n := 1) -> void:
	for i in n:
		Input.action_press("attack")
		await frames(2)
		Input.action_release("attack")
		await frames(30)

func release_all() -> void:
	for a in ["left", "right", "up", "down", "jump", "attack", "time_switch"]:
		Input.action_release(a)

func reset() -> void:
	release_all()
	if dn.is_night:
		dn.set_night(false)
		await secs(2.5)
	for z in get_nodes_in_group_safe("day_night_zone"):
		z.zone_night = false
	await tp(8.5, 42.5)
	await secs(0.3)

func get_nodes_in_group_safe(g: String) -> Array:
	return get_root().get_tree().get_nodes_in_group(g)

func node(path: String) -> Node:
	return lvl.get_node(path)

func alive(e: Node) -> bool:
	return is_instance_valid(e) and not e.is_dead()

## Chém tới khi quái bị thanh tẩy (tối đa `max_swings` nhát), luôn quay về phía quái
func fight(e: Node, max_swings := 30) -> bool:
	for i in max_swings:
		if not alive(e):
			return true
		var d: Vector3 = e.global_position - p.global_position
		d.y = 0.0
		if d.length() > 1.6:
			p.global_position = e.global_position - d.normalized() * 1.3 + Vector3.UP * 0.1
		face(d)
		await attack(1)
		p.get_node("Health").heal_full()
	return not alive(e)


# ---------- test ----------

func t_hp() -> bool:
	var h = p.get_node("Health")
	return h.max_hp == 20 and h.hp == 20


## Dây leo chắn lối bìa rừng: 2 nhát thì đứt, đi qua được
func t_vine() -> bool:
	var v = node("Gameplay/S1_BiaRung/VineGate_A")
	await tp(8.5, 38.6)
	face(Vector3.FORWARD)
	Input.action_press("up")
	await secs(0.6)
	Input.action_release("up")
	var blocked := p.global_position.z > 74.5
	face(Vector3.FORWARD)
	await attack(2)
	await secs(0.5)
	Input.action_press("up")
	await secs(1.2)
	Input.action_release("up")
	print("  vine blocked=", blocked, " z=", p.global_position.z)
	return blocked and p.global_position.z < 72.0


## Thỏ: phát hiện, đuổi, cắn Foxy; chém thì bị thanh tẩy
func t_rabbit() -> bool:
	var r = node("Gameplay/S2_BaiTho").get_children().filter(func(n): return n is InfectedRabbit)[0]
	await tp(r.home.x / 2.0 + 2.0, r.home.z / 2.0)
	var hp0: int = p.get_node("Health").hp
	var t := 0
	while p.get_node("Health").hp == hp0 and t < 400:
		await frames(1)
		t += 1
	var bitten: bool = p.get_node("Health").hp < hp0
	var killed := await fight(r)
	print("  rabbit bitten=", bitten, " after=", t, "f killed=", killed)
	return bitten and killed


## Ong: bổ nhào xuống rồi bị chém
func t_bee() -> bool:
	var bees = node("Gameplay/S3_BaiCo").get_children().filter(func(n): return n is InfectedBee)
	await tp(28.5, 36.5)
	var dove := false
	for i in 300:
		await frames(1)
		for b in bees:
			if b.state == ForestEnemy.State.ATTACK:
				dove = true
	var killed := 0
	for b in bees:
		if await fight(b, 40):
			killed += 1
	print("  bee dove=", dove, " killed=", killed)
	return dove and killed == bees.size()


## Lợn rừng: báo đòn, lao; đứng trước cột cây thì lợn đâm cây → choáng
func t_boar() -> bool:
	var b = node("Gameplay/S6_LoiLon").get_children().filter(func(n): return n is InfectedBoar)[0]
	# Foxy đứng ngay sau cây (40,18) nhìn từ phía lợn: cây ở giữa → lợn lao đâm vào cây
	await tp(39.5, 18.5)
	b.global_position = cell(43.5, 18.5)
	b.home = b.global_position
	var charged := false
	var stunned := false
	for i in 600:
		await frames(1)
		p.global_position = cell(39.0, 18.5)
		p.velocity = Vector3.ZERO
		if b.state == ForestEnemy.State.ATTACK:
			charged = true
		if b.state == ForestEnemy.State.STUN:
			stunned = true
			break
	var killed := await fight(b, 40)
	print("  boar charged=", charged, " stunned=", stunned, " killed=", killed)
	return charged and stunned and killed


## Bọ giáp: đánh trước mặt chỉ 30%, sau lưng đủ sát thương
func t_beetle() -> bool:
	var b = node("Gameplay/S7_BaiBo").get_children().filter(func(n): return n is ArmoredBeetle)[0]
	b.set_physics_process(false)
	var f: Vector3 = b.forward()
	var hp0: float = b.hp
	b.take_hit(1.0, -f)          # đòn từ phía trước (hướng đánh ngược forward)
	var front: float = hp0 - b.hp
	hp0 = b.hp
	b.take_hit(1.0, f)           # đòn từ phía sau
	var back: float = hp0 - b.hp
	b.set_physics_process(true)
	print("  beetle front=", front, " back=", back)
	return absf(front - 0.3) < 0.01 and absf(back - 1.0) < 0.01


## Khúc gỗ: 3 nhát vỡ, rơi bình máu
func t_log() -> bool:
	var l = node("Gameplay/S1_BiaRung").get_children().filter(func(n): return n is ChoppableLog)[0]
	var before := get_nodes_in_group_safe("pickup").size()
	await tp(l.global_position.x / 2.0, l.global_position.z / 2.0 - 1.0)
	face(l.global_position - p.global_position)
	await attack(3)
	await frames(10)
	var after := get_nodes_in_group_safe("pickup").size()
	print("  log broken=", l._done, " pickups ", before, "->", after)
	return l._done and after > before


## Dây gai lối vào Rừng trăng: ban ngày chắn, chém thì rút, 10 s mọc lại
func t_thorn() -> bool:
	var t = node("Gameplay/S5_RungTrang/ThornHedge_Loi")
	var solid0: bool = t.is_active
	await tp(22.0, 20.5)
	face(Vector3.LEFT)
	await attack(1)
	await frames(10)
	var cut: bool = not t.is_active
	await tp(26, 20.5)
	await secs(10.5)
	var regrown: bool = t.is_active
	print("  thorn solid=", solid0, " cut=", cut, " regrown=", regrown)
	return solid0 and cut and regrown


## Khu ngày đêm: U chỉ có tác dụng trong khu; đêm: gai cuộn, đá trăng rắn, sói ra; rời khu → ngày; quay lại → đêm
func t_zone() -> bool:
	var zone = node("Gameplay/S5_RungTrang/DayNightZone")
	var hedge = node("Gameplay/S5_RungTrang/ThornHedge_Ring1")
	var tile = node("Gameplay/S5_RungTrang/MoonPath/MoonStone_6_11")
	var wolves = node("Gameplay/S5_RungTrang/NightWolves")
	# Ngoài khu: bấm U không đổi
	await tp(29.5, 22.5)
	Input.action_press("time_switch")
	await frames(3)
	Input.action_release("time_switch")
	await secs(2.5)
	var outside_ok: bool = not dn.is_night
	await tp(10, 18)
	await secs(0.5)
	var ev := InputEventAction.new()
	ev.action = "time_switch"
	ev.pressed = true
	Input.parse_input_event(ev)
	await frames(3)
	var ev2 := InputEventAction.new()
	ev2.action = "time_switch"
	ev2.pressed = false
	Input.parse_input_event(ev2)
	await secs(2.5)
	var night_ok: bool = dn.is_night and not hedge.is_active and tile.is_active
	var wolves_on := 0
	for w in wolves.get_children():
		if w is NightWolf and w.active:
			wolves_on += 1
	# Đi trên đá trăng qua vực
	await tp(7, 12.5)
	await secs(0.5)
	var on_tile: bool = p.global_position.y > 2.5
	# Rời khu → ngày, quay lại → đêm
	await tp(29.5, 22.5)
	await secs(3.0)
	var left_day: bool = not dn.is_night
	await tp(10, 18)
	await secs(3.0)
	var back_night: bool = dn.is_night
	print("  zone outside_ok=", outside_ok, " night_ok=", night_ok, " wolves=", wolves_on, " on_tile=", on_tile, " left_day=", left_day, " back_night=", back_night)
	return outside_ok and night_ok and wolves_on == 2 and on_tile and left_day and back_night


## Tảng đá chắn hang: kiếm không phá được, búa (phím 4) phá được
func t_boulder() -> bool:
	var b = node("Gameplay/S7_BaiBo/Boulder_Bua")
	await tp(50, 33.3)
	face(Vector3.BACK)
	await attack(1)
	var sword_ok: bool = not b._done
	p.switch_weapon(&"Hammer")
	await frames(5)
	face(Vector3.BACK)
	await attack(1)
	await frames(10)
	p.switch_weapon(&"Sword")
	print("  boulder sword_blocked=", sword_ok, " hammer_broke=", b._done)
	return sword_ok and b._done


## Đấu trường: vào thì cổng đóng, 2 đợt quái; hạ hết thì mở đường tắt và cổng boss
func t_arena() -> bool:
	var arena = node("Gameplay/S8_DauTruong/Arena")
	var gs = node("Gameplay/S8_DauTruong/Gate_South")
	var gw = node("Gameplay/S8_DauTruong/Gate_Shortcut")
	var gn = node("Gameplay/S8_DauTruong/Gate_Boss")
	var closed0: bool = not gw.is_open and not gn.is_open and gs.is_open
	await tp(50.5, 16.5)
	Input.action_press("up")
	await secs(1.6)
	Input.action_release("up")
	await secs(0.5)
	var started: bool = arena.running and not gs.is_open
	var w1: int = arena.remaining()
	# Hạ đợt 1 bằng kiếm thật (1–2 con), còn lại gây sát thương trực tiếp cho nhanh
	var first = arena.get_node("Wave1").get_children()[0]
	var real := await fight(first, 30)
	for e in arena.get_node("Wave1").get_children():
		if alive(e):
			e.take_hit(99.0, Vector3.FORWARD)
	await secs(2.0)
	var w2: int = arena.remaining()
	for e in arena.get_node("Wave2").get_children():
		if alive(e):
			e.take_hit(99.0, Vector3.FORWARD)
	await secs(2.5)
	print("  arena closed0=", closed0, " started=", started, " w1=", w1, " real_kill=", real, " w2=", w2,
		" done=", arena.done, " shortcut=", gw.is_open, " boss=", gn.is_open, " south=", gs.is_open)
	return closed0 and started and w1 == 6 and real and w2 == 3 and arena.done and gw.is_open and gn.is_open and gs.is_open
