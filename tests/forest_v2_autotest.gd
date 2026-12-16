extends SceneTree
# Kiểm tra tự động quái + câu đố map rừng mới (levels/forest/forest.tscn) – tọa độ theo bố cục RÚT GỌN v3 12/2026 (bãi thỏ / bãi ong / thung lũng thu nhỏ).
# Chạy: godot --headless --fixed-fps 60 --path . --script res://tests/forest_v2_autotest.gd -- all
# Test: ground stones gate_z1 vines zone2_chain rescue root_network maze wolves bridge logs arena goal hidden_leaf hidden_tower
# In "RESULT <tên> PASS/FAIL"; cuối cùng "DONE fails=<n>". Tọa độ là mét thế giới (giống forest_v2_layout.gd).

var lvl: Node3D
var p: CharacterBody3D
var dn

const ALL := ["ground", "stones", "gate_z1", "zone2_chain", "bud_gate", "rescue", "root_network", "wind_vent", "maze", "wolves", "bridge", "logs", "arena", "goal", "hidden_leaf", "hidden_tower"]


func _initialize() -> void:
	var which := OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "all"
	# màn sạch: cờ đã xong (sóc, tổ ong, cổng…) lưu từ lần chạy trước không được làm sai kết quả
	get_root().get_node("SaveManager").call("clear")
	lvl = load("res://levels/forest/forest.tscn").instantiate()
	get_root().add_child(lvl)
	current_scene = lvl
	p = lvl.get_node("Player")
	p.set("camera_focus_enabled", false)
	# không sang màn boss khi vào hốc Cổ thụ Mẹ (test goal chỉ kiểm tra vào được hốc; màn add tay nên RegionTravel cũng bỏ qua)
	lvl.get_node("Gameplay/Smith_Boss/TreeTunnel_ToBoss").set("target_scene", "")
	dn = get_root().get_node("DayNight")
	await frames(10)
	var names: Array = ALL if which == "all" else which.split(",")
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

func ground(x: float, z: float, from_y := 40.0) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, from_y, z), Vector3(x, -20, z), 1)
	q.exclude = [p.get_rid()]
	var hit := lvl.get_world_3d().direct_space_state.intersect_ray(q)
	return Vector3(x, (hit.position.y if hit else 1.0) + 0.1, z)

func tp(x: float, z: float, from_y := 40.0) -> void:
	p.global_position = ground(x, z, from_y)
	p.velocity = Vector3.ZERO
	p.get_node("Health").heal_full()
	await frames(20)

func face(dir: Vector3) -> void:
	p.face_direction(dir, true)

func face_to(pos: Vector3) -> void:
	var d := pos - p.global_position
	d.y = 0.0
	if d.length_squared() > 0.001:
		face(d.normalized())

func attack(n := 1) -> void:
	for i in n:
		Input.action_press("attack")
		await frames(2)
		Input.action_release("attack")
		await frames(30)

func hold(actions: Array, s: float, jump_every := 0) -> void:
	for a in actions:
		Input.action_press(a)
	var n := int(s * 60)
	for i in n:
		if jump_every > 0 and i % jump_every == 0:
			Input.action_press("jump")
		elif jump_every > 0 and i % jump_every == 3:
			Input.action_release("jump")
		await physics_frame
	for a in actions:
		Input.action_release(a)
	Input.action_release("jump")

func release_all() -> void:
	for a in ["left", "right", "up", "down", "jump", "attack", "dash", "time_switch"]:
		Input.action_release(a)

func reset() -> void:
	release_all()
	await frames(5)

func node(path: String) -> Node:
	return lvl.get_node(path)

## Tắt quái của một nhóm (để quái không húc lệch đường đo)
func quiet(group_path: String) -> void:
	for c in node(group_path).get_children():
		if c.has_method("set_active"):
			c.set_active(false)


# ---------- test ----------

## Mọi quái / sóc / checkpoint đứng trên mặt đất (không rơi xuống vực, không lơ lửng / chìm)
func t_ground() -> bool:
	await secs(2.0)
	var terrain: Node = lvl.get_node("Terrain")
	var bad := 0
	var n := 0
	for e in get_root().get_tree().get_nodes_in_group("enemy"):
		var e3 := e as Node3D
		n += 1
		var gy: float = terrain.call("height_at", e3.global_position.x, e3.global_position.z)
		var dy := e3.global_position.y - gy
		if dy < -0.6 or dy > 3.5:
			bad += 1
			print("  lệch đất: ", e3.name, " ", e3.global_position.snapped(Vector3.ONE * 0.1), " dy=", snappedf(dy, 0.1))
	print("  ground enemies=", n, " bad=", bad)
	return n > 0 and bad == 0

## Đá kê: từ bãi xuất phát nhảy qua suối lên Bìa rừng (giữ hướng lên + nhảy đều)
func t_stones() -> bool:
	# nhảy từ bờ nam lên đá kê giữa suối rồi lên bờ bắc (rơi xuống suối = về checkpoint)
	await tp(12.5, 130.5)
	var dry := true
	for i in 2:
		Input.action_press("up")
		Input.action_press("jump")
		await frames(3)
		Input.action_release("jump")
		for k in 40:
			await physics_frame
			dry = dry and p.visible
		Input.action_release("up")
		for k in 12:
			await physics_frame
			dry = dry and p.visible
	await hold(["up"], 0.8)
	print("  stones pos=", p.global_position.snapped(Vector3.ONE * 0.1), " dry=", dry)
	return dry and p.global_position.z < 122.5 and p.global_position.y > 0.6

## Mành dây leo chắn lối Bìa rừng → bãi hoa ong: chặn, chém 1 nhát thì đứt
func t_gate_z1() -> bool:
	quiet("Gameplay/Z1_BiaRung")
	var wall := node("Gameplay/Z1_BiaRung/VineWall_Z1") as Node3D
	await tp(32.2, 107.5)
	await hold(["up"], 1.5)
	var blocked: bool = p.global_position.z > 103.6
	face(Vector3(0, 0, -1))
	await attack(1)
	await secs(1.5)
	var cut: bool = wall.get("is_cut")
	await hold(["up"], 2.0)
	print("  gate_z1 blocked=", blocked, " cut=", cut, " z=", p.global_position.z)
	return blocked and cut and p.global_position.z < 101.5

## Bãi ong (12/2026): cổng Ngã ba đóng → Foxy tới gần bụi nụ hoa → sóc nhảy khỏi cành (tổ ong rơi, ong bay ra),
## ngắt nụ, chạy tới cổng gặm hàng rào → cổng mở, sóc biến mất (S1 xong) – không cần đánh ong
func t_bud_gate() -> bool:
	quiet("Gameplay/Z2_BaiHoaOng")
	var z2 := "Gameplay/Z2_BaiHoaOng/"
	var s1 := node("Gameplay/Squirrel/Squirrel_S1") as Node3D
	var hive := node(z2 + "BeehiveTrap")
	var gate := node(z2 + "Gate_NgaBa")
	await tp(50.0, 80.0)
	await hold(["right"], 1.5)
	var blocked: bool = p.global_position.x < 51.3 and not gate.get("is_open")
	var bud: Vector3 = s1.get("bud_point")
	# Foxy đứng phía nam nụ hoa ~6 m (nụ nằm trong khung hình) → sóc giật nụ ngay
	await tp(bud.x, bud.z + 6.0)
	await secs(0.8)
	var started: bool = int(s1.get("_phase")) >= 1
	await secs(1.2)
	var disturbed: bool = int(hive.get("state")) != 0
	var guard := 0
	while not s1.call("is_finished") and guard < 60 * 20:
		p.get_node("Health").heal_full()
		await frames(10)
		guard += 10
	var bud_taken: bool = not (s1.get("_bud") as Node3D).visible
	await secs(1.0)
	await tp(50.0, 80.0)
	await hold(["right"], 3.5)
	var open: bool = gate.get("is_open")
	print("  bud_gate blocked=", blocked, " started=", started, " disturbed=", disturbed, " bud_taken=", bud_taken,
		" s1_done=", s1.call("is_finished"), " gate=", open, " x=", p.global_position.x)
	return blocked and started and disturbed and bud_taken and bool(s1.call("is_finished")) and open and p.global_position.x > 56

func chase(sq: Node3D, timeout_s: float) -> void:
	var guard := 0
	while not sq.call("is_finished") and guard < int(timeout_s * 60):
		var st: int = sq.get("state")
		if sq.visible and sq.call("is_hittable") and st != 1:
			var sp := sq.global_position
			var back: Vector3 = (p.global_position - sp)
			back.y = 0.0
			if back.length_squared() < 0.01:
				back = Vector3(0, 0, 1)
			p.global_position = sp + back.normalized() * 1.4 + Vector3(0, 0.3, 0)
			p.velocity = Vector3.ZERO
			face_to(sp)
			Input.action_press("attack")
			await frames(2)
			Input.action_release("attack")
			await frames(28)
			guard += 30
		else:
			if sq.visible and st in [2, 5, 7, 8, 9]:
				var sp2 := sq.global_position
				p.global_position = sp2 + Vector3(0, 0.5, 4.0)
				p.velocity = Vector3.ZERO
			p.get_node("Health").heal_full()
			await frames(6)
			guard += 6

## Tổ ong (không giữ đồ): chém tổ → rơi, 3 đợt ong → hạ hết → sáp ong (Hổ phách), không có món đồ rơi ra
func t_zone2_chain() -> bool:
	quiet("Gameplay/Z2_BaiHoaOng")
	var z2 := "Gameplay/Z2_BaiHoaOng/"
	var hive := node(z2 + "BeehiveTrap") as Node3D
	var hv: Vector3 = hive.call("item_point")
	# bãi ong v3 nhỏ: đứng đánh ong cạnh tổ là sóc (nụ hoa gần đó) đã thấy Foxy – tạm tắt sóc, test bud_gate chạy sau
	var s1z := node("Gameplay/Squirrel/Squirrel_S1")
	s1z.process_mode = Node.PROCESS_MODE_DISABLED
	for i in 3:
		if int(hive.get("state")) != 0:
			break
		await tp(hv.x, hv.z + 1.4)
		face(Vector3(0, 0, -1))
		await attack(1)
	await secs(1.5)
	var swarm: bool = hive.get("running")
	var guard := 0
	while int(hive.get("state")) == 2 and guard < 60 * 50:
		for bb in get_root().get_tree().get_nodes_in_group("enemy"):
			if String(bb.name).begins_with("HiveBee") and bb.get("active") and not bb.call("is_dead"):
				bb.call("trap_hit", 80.0, bb.global_position + Vector3(1, 0, 0))   # máu ong 70 (cân bằng 12/2026)
				break
		p.get_node("Health").heal_full()
		await frames(20)
		guard += 20
	await secs(0.5)
	var item := false
	for c in lvl.get_children():
		if String(c.name).begins_with("ItemPickup"):
			item = true
	var done: bool = int(hive.get("state")) == 4
	s1z.process_mode = Node.PROCESS_MODE_INHERIT
	print("  zone2 swarm=", swarm, " waves=", hive.get("_wave"), " done=", done, " item=", item)
	return swarm and int(hive.get("_wave")) == 3 and done and not item

## Bộ rễ: cổng bắc Ngã ba đóng → chém 3 củ rễ (củ 3 trong hang – mở cửa hang trước) → gân rễ khô → cổng mở
func t_root_network() -> bool:
	quiet("Gameplay/Z3_ThungLung")
	var z3 := "Gameplay/Z3_ThungLung/"
	var gate := node("Gameplay/NgaBa/Gate_North")
	var net := node(z3 + "RootNetwork_NgaBaNorth")
	await tp(62.0, 68.0)
	await hold(["up"], 1.5)
	var blocked: bool = p.global_position.z > 63.0
	var built: int = net.get_child_count()
	node(z3 + "Gate_Cave").set("_locked_open", true)
	for i in 3:
		var k := node(z3 + "RootKnot%d" % (i + 1)) as Node3D
		for n in 5:
			if k.get("is_cut"):
				break
			await tp(k.global_position.x, k.global_position.z + 1.9)
			face(Vector3(0, 0, -1))
			await attack(1)
		await secs(0.3)
	var cut_all := true
	for i in 3:
		var kc: bool = node(z3 + "RootKnot%d" % (i + 1)).get("is_cut")
		if not kc:
			print("  knot ", i + 1, " chưa đứt, hits=", node(z3 + "RootKnot%d" % (i + 1)).get("_hits"))
		cut_all = cut_all and kc
	await secs(10.0)
	await tp(62.0, 68.0)
	await hold(["up"], 2.0)
	print("  root_network blocked=", blocked, " veins=", built, " cut_all=", cut_all, " open=", gate.get("is_open"), " z=", p.global_position.z)
	return blocked and built > 20 and cut_all and bool(gate.get("is_open")) and p.global_position.z < 60

## Cứu sóc: sóc S2 chỉ hiện khi S1 xong; cửa hang đóng; hạ 3 quái vây sóc → sóc dẫn đường, gặm bụi gai → cửa hang mở
func t_rescue() -> bool:
	var z3 := "Gameplay/Z3_ThungLung/"
	var s1 := node("Gameplay/Squirrel/Squirrel_S1")
	var sq := node("Gameplay/Squirrel/Squirrel_S2_Rescue") as Node3D
	var gate := node(z3 + "Gate_Cave")
	if not s1.call("is_finished"):
		s1.set("_phase", 5)   # SquirrelBudRunner: xong
	await frames(5)
	var shown: bool = sq.visible
	quiet(z3.trim_suffix("/"))
	# v3: hang sóc là hốc ở mép BẮC thung lũng – đi lên (bắc) qua cổng
	await tp(104.6, 88.0)
	await hold(["up"], 1.5)
	var blocked: bool = p.global_position.z > 84.4 and not gate.get("is_open")
	# Hạ bầy quái vây sóc
	for path in sq.get("guards"):
		var e := sq.get_node(path)
		e.call("set_active", true)
		var guard := 0
		while not e.call("is_dead") and guard < 20:
			e.call("trap_hit", 50.0, (e as Node3D).global_position + Vector3(1, 0, 0))
			await frames(10)
			guard += 1
	var dead := []
	for path in sq.get("guards"):
		dead.append(sq.get_node(path).call("is_dead"))
	print("  guards dead=", dead, " phase=", sq.get("_phase"))
	# Đi theo sóc
	var guard2 := 0
	while not gate.get("is_open") and guard2 < 60 * 15:
		var sp := sq.global_position
		p.global_position = ground(sp.x - 2.0, sp.z + 2.0)
		p.velocity = Vector3.ZERO
		await frames(10)
		guard2 += 10
	await secs(1.0)
	await tp(104.6, 88.0)
	await hold(["up"], 2.0)
	print("  rescue shown=", shown, " blocked=", blocked, " squirrel_on=", sq.get("is_on"), " gate=", gate.get("is_open"), " pos=", p.global_position)
	return shown and blocked and bool(sq.get("is_on")) and bool(gate.get("is_open")) and p.global_position.z < 82.6


# ---------- đợt 2: Rừng trăng, cầu treo, đấu trường, đích ----------

## Bấm phím hướng về điểm t (WASD theo trục x / z)
func steer(t: Vector3) -> void:
	var dx := t.x - p.global_position.x
	var dz := t.z - p.global_position.z
	for a in ["left", "right", "up", "down"]:
		Input.action_release(a)
	if dx > 0.3: Input.action_press("right")
	elif dx < -0.3: Input.action_press("left")
	if dz > 0.3: Input.action_press("down")
	elif dz < -0.3: Input.action_press("up")

func kill(e: Node) -> void:
	e.call("set_active", true)
	var guard := 0
	while not e.call("is_dead") and guard < 30:
		e.call("trap_hit", 50.0, (e as Node3D).global_position + Vector3(1, 0, 0))
		await frames(8)
		guard += 1

## Mạch gió Sylph (v3, 12/2026): đứt hết củ rễ → rễ héo tới giếng → gió bung (trước cổng bắc mở); bước vào luồng gió
## → bay về bệ đáp ở Ngã ba, đứng vững trên mặt đất, không mất máu
func t_wind_vent() -> bool:
	var z3 := "Gameplay/Z3_ThungLung/"
	var vent := node(z3 + "WindVent_ToNgaBa") as Node3D
	var land := node("Gameplay/NgaBa/WindLanding") as Node3D
	var net := node(z3 + "RootNetwork_NgaBaNorth")
	var closed0: bool = not vent.get("is_open")
	if not bool(net.get("is_on")):
		for i in 3:
			var k := node(z3 + "RootKnot%d" % (i + 1)) as Node3D
			for n in 5:
				if k.get("is_cut"):
					break
				await tp(k.global_position.x, k.global_position.z + 1.9)
				face(Vector3(0, 0, -1))
				await attack(1)
			await secs(0.3)
		await secs(10.0)
	var opened: bool = vent.get("is_open")
	var hp0: int = p.get_node("Health").hp
	await tp(vent.global_position.x + 0.3, vent.global_position.z + 0.3)
	await secs(4.0)
	var d := Vector2(p.global_position.x - land.global_position.x, p.global_position.z - land.global_position.z).length()
	print("  wind_vent closed0=", closed0, " opened=", opened, " land_dist=", snappedf(d, 0.1), " y=", snappedf(p.global_position.y, 0.1), " hp ", hp0, "→", p.get_node("Health").hp)
	return opened and d < 2.5 and absf(p.global_position.y - land.global_position.y) < 1.0 and p.get_node("Health").hp == hp0

## Mê cung: ban ngày gai sắt chắn cửa đông; ban đêm qua được; lồng đom đóm có đường dẫn; đường giải đi tới cửa bắc
func t_maze() -> bool:
	var z4 := "Gameplay/Z4_RungTrang/"
	quiet(z4.trim_suffix("/"))
	dn.call("set_night", false)
	await tp(62.0, 44.0)
	await secs(1.0)
	await hold(["left"], 1.6)
	var blocked_day: bool = p.global_position.x > 57.5
	dn.call("set_night", true)
	await secs(2.5)
	await tp(62.0, 44.0)
	await hold(["left"], 1.6)
	var passed_night: bool = p.global_position.x < 56.0
	var lan := node(z4 + "FireflyLantern_Entry")
	var path: PackedVector3Array = lan.get("path")
	# Đi theo đường giải (đêm): từng đoạn thẳng giữa tâm các ô
	var reached := true
	for i in range(1, path.size()):
		var t := path[i]
		var guard := 0
		while Vector2(p.global_position.x - t.x, p.global_position.z - t.z).length() > 0.8 and guard < 240:
			steer(t)
			await physics_frame
			guard += 1
		release_all()
		if guard >= 240:
			reached = false
			print("  kẹt ở đoạn ", i, " tới ", t.snapped(Vector3.ONE * 0.1), " pos=", p.global_position.snapped(Vector3.ONE * 0.1))
			break
	dn.call("set_night", false)
	await secs(1.5)
	print("  maze blocked_day=", blocked_day, " passed_night=", passed_night, " path=", path.size(), " reached=", reached)
	return blocked_day and passed_night and path.size() > 8 and reached

## Bãi sói: ra khỏi mê cung vẫn là đêm; bụi gai chắn lối xuống cầu (cả ngày lẫn đêm) tới khi hạ cả 2 Sói đêm
## → trời tự sáng, bụi gai rút, đi xuống cầu được
func t_wolves() -> bool:
	var z4 := "Gameplay/Z4_RungTrang/"
	var thorn := node(z4 + "ThornGate_WolfBridge")
	var zone := node(z4 + "DayNightZone")
	await tp(28.0, 21.0)
	zone.call("force_time", true)
	await secs(2.5)
	await tp(61.0, -3.0)
	var night_block: bool = thorn.get("is_active") and bool(dn.get("is_night"))
	var guard := 0
	while guard < 150:
		steer(Vector3(71, 0, -11))
		await physics_frame
		guard += 1
	release_all()
	var blocked: bool = p.global_position.z > -8.0
	var wolves := node(z4 + "NightWolves").get_children()
	var shown := 0
	for w in wolves:
		# chỉ đếm Sói đêm (thỏ do sói tru gọi ra cũng là con của NightWolves)
		if (w as Node3D).visible and String(w.name).begins_with("NightWolf"):
			shown += 1
	for w in wolves:
		await kill(w)
	await secs(4.0)
	var day_now: bool = not dn.get("is_night")
	await tp(61.0, -3.0)
	guard = 0
	while guard < 180 and Vector2(p.global_position.x - 71, p.global_position.z + 11).length() > 1.0:
		steer(Vector3(71, 0, -11))
		await physics_frame
		guard += 1
	release_all()
	print("  wolves night_block=", night_block, " blocked=", blocked, " wolves_shown=", shown, " day=", day_now, " thorn_active=", thorn.get("is_active"), " pos=", p.global_position.snapped(Vector3.ONE * 0.1))
	return night_block and blocked and shown == 2 and day_now and not thorn.get("is_active") and p.global_position.z < -9.0

## Cầu treo: đi từ đầu tây sang đầu đông (tắt khúc gỗ lăn)
func t_bridge() -> bool:
	var logs := node("Gameplay/RopeBridge/RollingLogs_Bridge")
	logs.process_mode = Node.PROCESS_MODE_DISABLED
	for l in logs.get("_logs"):
		l.queue_free()
	logs.get("_logs").clear()
	await tp(72.0, -14.0)
	await hold(["right"], 9.0)
	var ok: bool = p.global_position.x > 105.0 and p.global_position.y > 7.0 and p.get_node("Health").hp == p.get_node("Health").max_hp
	print("  bridge pos=", p.global_position.snapped(Vector3.ONE * 0.1))
	logs.process_mode = Node.PROCESS_MODE_INHERIT
	return ok

## Khúc gỗ lăn có xuất hiện trên cầu và đẩy / làm mất máu Foxy đứng giữa cầu
func t_logs() -> bool:
	var logs := node("Gameplay/RopeBridge/RollingLogs_Bridge")
	await tp(96.0, -14.0)
	var hp0: int = p.get_node("Health").hp
	await secs(8.0)
	var hp1: int = p.get_node("Health").hp
	print("  logs count=", logs.call("log_count"), " hp ", hp0, " → ", hp1)
	return hp1 < hp0

## Đấu trường: bước vào → cổng vào đóng, 3 đợt; hạ hết → mở cổng vào + lối lên bãi thợ rèn
func t_arena() -> bool:
	var z5 := "Gameplay/Z5_DauTruong/"
	var arena := node(z5 + "Arena")
	var gin := node(z5 + "Gate_Entry")
	# Đứng ở rìa (ngay sau cổng vào) không kích hoạt
	await tp(122.0, 2.0)
	await secs(2.0)
	var rim_idle: bool = not arena.get("running") and bool(gin.get("is_open"))
	var gout := node(z5 + "Gate_Smith")
	var open0: bool = gin.get("is_open") and not gout.get("is_open")
	# Đi bộ qua cổng vào lõi bãi: cổng khóa sau lưng, Foxy ở trong
	var guard0 := 0
	while not arena.get("running") and guard0 < 300:
		steer(Vector3(139, 0, 15))
		await physics_frame
		guard0 += 1
	release_all()
	await secs(1.5)
	var inside: bool = p.global_position.x > 127.0 and p.global_position.z > 6.0
	var locked: bool = arena.get("running") and not gin.get("is_open") and inside and not node(z5 + "Gate_East").get("is_open")
	# Foxy chết giữa trận → hồi sinh ở checkpoint: trận tạm dừng, cổng mở; quay lại lõi bãi → khóa cổng, đánh tiếp
	await secs(1.0)
	lvl.call("_on_player_fell", p)
	await secs(2.0)
	var paused: bool = arena.get("suspended") and not arena.get("running") and bool(gin.get("is_open")) and bool(node(z5 + "Gate_East").get("is_open"))
	await tp(139.0, 15.0)
	await secs(1.5)
	var resumed: bool = arena.get("running") and not arena.get("suspended") and not gin.get("is_open") and arena.call("remaining") > 0
	var waves := 0
	var guard := 0
	while not arena.get("done") and guard < 10:
		guard += 1
		await secs(1.0)
		var w: Node = arena.get_node_or_null("Wave%d" % (int(arena.get("wave")) + 1))
		if w == null:
			continue
		waves = maxi(waves, int(arena.get("wave")) + 1)
		for e in w.get_children():
			if e.has_method("is_dead") and not e.call("is_dead"):
				await kill(e)
		await secs(1.0)
	await secs(2.0)
	print("  arena rim_idle=", rim_idle, " inside=", inside, " open0=", open0, " locked=", locked, " paused=", paused, " resumed=", resumed, " waves=", waves, " done=", arena.get("done"), " in=", gin.get("is_open"), " out=", gout.get("is_open"))
	return rim_idle and open0 and locked and paused and resumed and waves == 3 and bool(arena.get("done")) and bool(gin.get("is_open")) and bool(gout.get("is_open")) and node_or_null_gate_boss_gone()

## Đường tới hốc Cổ thụ Mẹ (đường hầm sang màn boss): cổng boss → bãi Cổ thụ Mẹ → đi thẳng vào hốc cây
func node_or_null_gate_boss_gone() -> bool:
	return lvl.get_node_or_null("Gameplay/Z5_DauTruong/Gate_Boss") == null


func t_goal() -> bool:
	var goal := node("Gameplay/Smith_Boss/TreeTunnel_ToBoss")
	var hit := [false]
	goal.connect("body_entered", func(b: Node3D) -> void:
		if b == p:
			hit[0] = true)
	# đã bỏ bụi rào Gate_Boss: lối từ bãi Smith lên bãi Cổ thụ Mẹ thông suốt
	var blocked: bool = lvl.get_node_or_null("Gameplay/Z5_DauTruong/Gate_Boss") == null
	await tp(146.0, -14.0)
	await hold(["up"], 2.0)
	await tp(144.0, -24.0)
	await hold(["up"], 4.0)
	if not hit[0]:
		# vòng qua checkpoint / lửa trại đứng giữa bãi
		await tp(144.0, -33.0)
		await hold(["up"], 2.0)
	print("  goal blocked=", blocked)
	print("  goal reached=", hit[0], " pos=", p.global_position.snapped(Vector3.ONE * 0.1))
	return blocked and hit[0]


## H1: đống lá chặn khe mép tây Bãi hoa ong – Kiếm không phá được, gió Quạt (từ xa) thổi bay; vào được bãi kín
func t_hidden_leaf() -> bool:
	quiet("Gameplay/Z2_BaiHoaOng")
	var pile := node("Gameplay/HiddenAreas/LeafPile_H1_Quat")
	await tp(20.37, 85.43)
	await hold(["left"], 1.5)
	var blocked: bool = p.global_position.x > 14.5
	# Nhảy + lướt trên không cũng không qua được (đống lá cao hơn tầm nhảy)
	await tp(20.37, 85.43)
	Input.action_press("left")
	await frames(12)
	Input.action_press("jump")
	await frames(16)
	Input.action_press("dash")
	await frames(4)
	Input.action_release("dash")
	Input.action_release("jump")
	await secs(1.5)
	release_all()
	blocked = blocked and p.global_position.x > 14.5
	face(Vector3(-1, 0, 0))
	await attack(2)
	var sword_ok: bool = not pile.get("is_on")
	# Quạt từ xa ~5 m (ngoài tầm chém): đòn 3 của combo thả làn gió → đống lá bay
	p.call("switch_weapon", &"Fan")
	await tp(20.0, 85.43)
	face(Vector3(-1, 0, 0))
	for i in 3:
		Input.action_press("attack")
		await frames(2)
		Input.action_release("attack")
		await frames(14)
	await secs(1.5)
	var fan_ok: bool = pile.get("is_on")
	p.call("switch_weapon", &"Sword")
	# Vào bãi kín → phục kích (không khóa lối vào): 2 đợt quái từ các đống lá; thắng → rương hết phong ấn
	var hd := "Gameplay/HiddenAreas/"
	var arena := node(hd + "Arena_H1")
	var chest := node(hd + "Chest_H1")
	var locked0: bool = chest.get("is_locked")
	await hold(["left"], 3.6)
	await secs(1.5)
	var x_in := p.global_position.x
	var ambush: bool = arena.get("running")
	var waves := 0
	var guard := 0
	while not arena.get("done") and guard < 12:
		guard += 1
		var w: Node = arena.get_node_or_null("Wave%d" % (int(arena.get("wave")) + 1))
		if w != null:
			waves = maxi(waves, int(arena.get("wave")) + 1)
			for e in w.get_children():
				if e.has_method("is_dead") and not e.call("is_dead"):
					await kill(e)
		await secs(1.5)
	await secs(1.0)
	var unlocked: bool = not chest.get("is_locked")
	print("  hidden_leaf blocked=", blocked, " sword_kept=", sword_ok, " fan_wind_cleared=", fan_ok, " x_in=", snappedf(x_in, 0.1),
		" locked0=", locked0, " ambush=", ambush, " waves=", waves, " chest_unlocked=", unlocked)
	return blocked and sword_ok and fan_ok and x_in < 0.0 and locked0 and ambush and waves == 2 and unlocked

## H2: tháp canh – bắn đối trọng hạ cầu kéo, qua vực, bắn bia đủ 12 → cửa bậc mở, leo bậc lên sân thượng,
## hạ 2 đợt quái → rương vàng hết phong ấn
func t_hidden_tower() -> bool:
	var hd := "Gameplay/HiddenAreas/H2_Tower/"
	var bridge := node(hd + "DrawBridge_H2")
	var weight := node(hd + "Counterweight_H2_Sung")
	var gal := node(hd + "ShootingGallery_H2")
	var door := node(hd + "Portcullis_Tower")
	var tower := node(hd + "Watchtower") as Node3D
	var chest := node(hd + "Chest_H2")
	await tp(179.0, 26.0)
	var up0: bool = not bridge.get("is_down")
	p.call("switch_weapon", &"Gun")
	await frames(10)
	var guard := 0
	while not weight.get("is_on") and guard < 6:
		face(Vector3(0, 0, -1))
		await attack(1)
		await secs(0.4)
		guard += 1
	var shot: bool = weight.get("is_on")
	await secs(3.0)
	var down: bool = bridge.get("is_down")
	await tp(179.0, 26.0)
	await hold(["up"], 3.5)
	var crossed: bool = p.global_position.z < 10.0 and p.global_position.y > 8.0
	# Bắn bia khi chưa đứng lên bệ: không tính
	for t in gal.get_children():
		if t.has_method("is_aimable"):
			t.call("on_shot", Vector3.ZERO)
	var pre_score: int = gal.get("score")
	# Trường bắn: đứng lên bệ gỗ → camera lùi, bắt đầu đếm giờ; bắn thật bằng Súng vài phát
	var st := gal as Node3D
	await tp(st.global_position.x, st.global_position.z)
	await secs(0.9)
	var running: bool = gal.get("running")
	var zoomed: bool = absf(float(p.call("get_camera_zoom")) - 1.4) < 0.01
	# bia bật lên theo đợt; Súng chỉ tự nhắm trong nón hẹp → quay mặt về bia đang dựng rồi mới bắn
	var down0 := 0
	for t in gal.get_children():
		if t.has_method("is_aimable") and not bool(t.get("up")):
			down0 += 1
	var miss_far := true
	for i in 14:
		var tgt: Node3D = null
		for t in gal.get_children():
			if t.has_method("is_aimable") and t.call("is_aimable"):
				tgt = t
				break
		if tgt:
			# lệch hẳn khỏi bia (> nón hẹp): bắn không trúng
			if i == 0:
				var d0 := tgt.global_position - p.global_position
				d0.y = 0.0
				face(d0.normalized().rotated(Vector3.UP, deg_to_rad(40.0)))
				var s0: int = gal.get("score")
				await attack(1)
				await secs(0.35)
				miss_far = int(gal.get("score")) == s0
			var d := tgt.global_position - p.global_position
			d.y = 0.0
			face(d.normalized())
			await attack(1)
		await secs(0.35)
	var real_hits: int = gal.get("score")
	var g2 := 0
	while not gal.get("is_on") and g2 < 60 * 30:
		for t in gal.get_children():
			if t.has_method("is_aimable") and t.call("is_aimable"):
				t.call("on_shot", Vector3.ZERO)
				break
		await frames(10)
		g2 += 10
	await secs(1.8)
	var opened: bool = door.get("is_open")
	p.call("switch_weapon", &"Sword")
	# Vào tháp qua cửa vòm, leo 3 dốc men tường (đông → bắc → tây) lên sân thượng
	var o := tower.global_position
	await tp(o.x, o.z + 5.5)
	var zoom_back: bool = absf(float(p.call("get_camera_zoom")) - 1.0) < 0.01
	var path := [Vector3(0, 0, 2.6), Vector3(2.6, 0, 2.6), Vector3(2.6, 0, -2.6), Vector3(-2.6, 0, -2.6), Vector3(-2.6, 0, 2.7)]
	var inside_seen := false
	for wp in path:
		var tgt: Vector3 = o + wp
		var gw := 0
		while Vector2(p.global_position.x - tgt.x, p.global_position.z - tgt.z).length() > 0.45 and gw < 300:
			steer(tgt)
			await physics_frame
			gw += 1
			if tower.call("is_player_inside"):
				inside_seen = true
	release_all()
	await secs(0.5)
	var on_roof: bool = p.global_position.y > o.y + float(tower.get("height")) - 0.3
	print("  hidden_tower up0=", up0, " shot=", shot, " down=", down, " crossed=", crossed, " pre_score=", pre_score, " gallery_run=", running,
		" zoom=", zoomed, " real_hits=", real_hits, " gallery_win=", gal.get("is_on"), " door=", opened, " zoom_back=", zoom_back, " inside=", inside_seen,
		" on_roof=", on_roof, " chest_unlocked=", not chest.get("is_locked"), " pos=", p.global_position.snapped(Vector3.ONE * 0.1))
	print("  gallery popup down0=", down0, " miss_far=", miss_far)
	return up0 and shot and down and crossed and pre_score == 0 and running and zoomed and real_hits > 0 and bool(gal.get("is_on")) and opened \
		and down0 >= 10 and miss_far \
		and zoom_back and inside_seen and on_roof and not chest.get("is_locked")
