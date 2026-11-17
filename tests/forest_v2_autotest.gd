extends SceneTree
# Kiểm tra tự động quái + câu đố map rừng mới (levels/forest/forest_v2.tscn).
# Chạy: godot --headless --fixed-fps 60 --path . --script res://tests/forest_v2_autotest.gd -- all
# Test: ground stones gate_z1 vines zone2_chain rescue root_network
# In "RESULT <tên> PASS/FAIL"; cuối cùng "DONE fails=<n>". Tọa độ là mét thế giới (giống forest_v2_layout.gd).

var lvl: Node3D
var p: CharacterBody3D
var dn

const ALL := ["ground", "stones", "gate_z1", "vines", "zone2_chain", "rescue", "root_network"]


func _initialize() -> void:
	var which := OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "all"
	lvl = load("res://levels/forest/forest_v2.tscn").instantiate()
	get_root().add_child(lvl)
	current_scene = lvl
	p = lvl.get_node("Player")
	p.set("camera_focus_enabled", false)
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
	await tp(11.2, 137.2)
	for i in 3:
		Input.action_press("up")
		Input.action_press("jump")
		await frames(3)
		Input.action_release("jump")
		await frames(40)
		Input.action_release("up")
		await frames(12)
	await hold(["up"], 0.8)
	print("  stones pos=", p.global_position.snapped(Vector3.ONE * 0.1))
	return p.global_position.z < 128.0 and p.global_position.y > 0.6

## Mành dây leo chắn lối Bìa rừng → bãi hoa ong: chặn, chém 1 nhát thì đứt
func t_gate_z1() -> bool:
	quiet("Gameplay/Z1_BiaRung")
	var wall := node("Gameplay/Z1_BiaRung/VineWall_Z1") as Node3D
	await tp(34, 114)
	await hold(["up"], 1.5)
	var blocked: bool = p.global_position.z > 108.5
	face(Vector3(0, 0, -1))
	await attack(1)
	await secs(1.5)
	var cut: bool = wall.get("is_cut")
	await hold(["up"], 2.0)
	print("  gate_z1 blocked=", blocked, " cut=", cut, " z=", p.global_position.z)
	return blocked and cut and p.global_position.z < 106

func cut_post(i: int) -> void:
	var post := node("Gameplay/Z2_BaiHoaOng/VinePost%d" % i) as Node3D
	await tp(post.global_position.x, post.global_position.z + 1.6)
	face(Vector3(0, 0, -1))
	await attack(1)

## 3 cọc dây leo: cọc 3 khép nụ, sai thứ tự mọc lại, đúng thứ tự → cổng sang Ngã ba mở
func t_vines() -> bool:
	quiet("Gameplay/Z2_BaiHoaOng")
	var z2 := "Gameplay/Z2_BaiHoaOng/"
	var puzzle := node(z2 + "VinePuzzle")
	var p3 := node(z2 + "VinePost3")
	await tp(64, 77)
	await hold(["right"], 1.5)
	var blocked: bool = p.global_position.x < 69.8
	await cut_post(3)
	var closed_ok: bool = not p3.get("is_cut")
	p3.call("restore_item")
	await secs(0.8)
	await cut_post(2)
	await secs(1.5)
	var regrow_ok: bool = not node(z2 + "VinePost2").get("is_cut") and not puzzle.get("is_on")
	for i in [1, 2, 3]:
		await cut_post(i)
	await secs(2.0)
	await tp(64, 77)
	await hold(["right"], 2.5)
	var open: bool = node(z2 + "Gate_NgaBa").get("is_open")
	print("  vines blocked=", blocked, " closed=", closed_ok, " regrow=", regrow_ok, " solved=", puzzle.get("is_on"), " gate=", open, " x=", p.global_position.x)
	return blocked and closed_ok and regrow_ok and bool(puzzle.get("is_on")) and open and p.global_position.x > 73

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

## Sóc S1 trộm nụ hoa → ném lên tổ ong → chém tổ (3 đợt ong) → nhặt nụ hoa → cọc 3 nở
func t_zone2_chain() -> bool:
	quiet("Gameplay/Z2_BaiHoaOng")
	var z2 := "Gameplay/Z2_BaiHoaOng/"
	var s1 := node("Gameplay/Squirrel/Squirrel_S1") as Node3D
	var hive := node(z2 + "BeehiveTrap") as Node3D
	var p3 := node(z2 + "VinePost3")
	await tp(36, 94)
	await secs(0.5)
	await chase(s1, 60)
	await secs(0.5)
	var armed: bool = hive.get("armed")
	var hv: Vector3 = hive.call("item_point")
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
				bb.call("trap_hit", 5.0, bb.global_position + Vector3(1, 0, 0))
				break
		p.get_node("Health").heal_full()
		await frames(20)
		guard += 20
	await secs(0.5)
	for c in lvl.get_children():
		if String(c.name).begins_with("ItemPickup"):
			await tp((c as Node3D).global_position.x, (c as Node3D).global_position.z)
			await secs(0.5)
	var bloom: bool = p3.get("bloomed")
	print("  zone2 s1_done=", s1.call("is_finished"), " armed=", armed, " swarm=", swarm, " waves=", hive.get("_wave"), " bloom=", bloom)
	return armed and swarm and int(hive.get("_wave")) == 3 and bloom

## Bộ rễ: cổng bắc Ngã ba đóng → chém 3 củ rễ (củ 3 trong hang – mở cửa hang trước) → gân rễ khô → cổng mở
func t_root_network() -> bool:
	quiet("Gameplay/Z3_ThungLung")
	var z3 := "Gameplay/Z3_ThungLung/"
	var gate := node("Gameplay/NgaBa/Gate_North")
	var net := node(z3 + "RootNetwork_NgaBaNorth")
	await tp(91, 66)
	await hold(["up"], 1.5)
	var blocked: bool = p.global_position.z > 61.0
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
	await tp(91, 66)
	await hold(["up"], 2.0)
	print("  root_network blocked=", blocked, " veins=", built, " cut_all=", cut_all, " open=", gate.get("is_open"), " z=", p.global_position.z)
	return blocked and built > 20 and cut_all and bool(gate.get("is_open")) and p.global_position.z < 58

## Cứu sóc: sóc S2 chỉ hiện khi S1 xong; cửa hang đóng; hạ 3 quái vây sóc → sóc dẫn đường, gặm bụi gai → cửa hang mở
func t_rescue() -> bool:
	var z3 := "Gameplay/Z3_ThungLung/"
	var s1 := node("Gameplay/Squirrel/Squirrel_S1")
	var sq := node("Gameplay/Squirrel/Squirrel_S2_Rescue") as Node3D
	var gate := node(z3 + "Gate_Cave")
	if not s1.call("is_finished"):
		s1.set("state", 8)   # SquirrelThief.State.DONE
	await frames(5)
	var shown: bool = sq.visible
	quiet(z3.trim_suffix("/"))
	await tp(170.5, 101.5)
	await hold(["right"], 1.5)
	var blocked: bool = p.global_position.x < 174.2 and not gate.get("is_open")
	# Hạ bầy quái vây sóc
	for path in sq.get("guards"):
		var e := sq.get_node(path)
		e.call("set_active", true)
		var guard := 0
		while not e.call("is_dead") and guard < 20:
			e.call("trap_hit", 5.0, (e as Node3D).global_position + Vector3(1, 0, 0))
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
	await tp(170.5, 101.5)
	await hold(["right", "up"], 2.0)
	print("  rescue shown=", shown, " blocked=", blocked, " squirrel_on=", sq.get("is_on"), " gate=", gate.get("is_open"), " x=", p.global_position.x)
	return shown and blocked and bool(sq.get("is_on")) and bool(gate.get("is_open")) and p.global_position.x > 175
