extends SceneTree
# Kiểm tra tự động màn Rừng rậm bản map lớn (levels/forest/forest_main.tscn) – các đoạn di chuyển và câu đố.
# Chạy: godot --headless --fixed-fps 60 --path . --script res://tests/forest_main_autotest.gd -- all
# Test: stairs_go stairs_hub stairs_suoi stairs_z4 gate_z1 vines_go boulder log_chest root_network rim_edge south_bank
#       channel_jump fall_damage vine mushroom thorn lotus bridge t3 chest zone2_chain lantern squirrel h1 h2 h3 h4
#       arena_gates checkpoint
# In "RESULT <tên> PASS/FAIL"; cuối cùng "DONE fails=<n>". Tọa độ là mét thế giới (giống sơ đồ v3).

var lvl: Node3D
var p: CharacterBody3D
var dn

const ALL := ["gate_focus", "stairs_go", "stairs_hub", "stairs_suoi", "stairs_z4", "gate_z1", "vines_go", "boulder", "log_chest",
	"root_network", "rim_edge", "south_bank", "channel_jump", "fall_damage", "river_bank", "dash_gap", "soft_lock", "enemy_models", "spider", "shrine", "maze_gates", "maze_walk", "vine", "mushroom", "wolf_dodge", "wolf_gate", "bridge", "t3",
	"chest", "zone2_chain", "lantern", "squirrel", "h1", "h2", "h3", "h4", "arena_gates", "checkpoint"]


func _initialize() -> void:
	var which := OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "all"
	lvl = load("res://levels/forest/forest_main.tscn").instantiate()
	get_root().add_child(lvl)
	current_scene = lvl
	p = lvl.get_node("Player")
	# Lia camera khi cổng mở khóa điều khiển ~2,5 s – tắt cho các test di chuyển (bật lại trong t_gate_focus)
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
	for a in ["left", "right", "up", "down", "jump", "attack", "time_switch"]:
		Input.action_release(a)

func set_night(on: bool) -> void:
	for z in get_nodes_in_group_safe("day_night_zone"):
		z.set("zone_night", on)
	dn.set_night(on)
	await secs(2.5)

func get_nodes_in_group_safe(g: String) -> Array:
	return get_root().get_tree().get_nodes_in_group(g)

func reset() -> void:
	release_all()
	if dn.is_night:
		await set_night(false)
	await frames(5)

func node(path: String) -> Node:
	return lvl.get_node(path)


# ---------- di chuyển giữa các tầng ----------
func t_stairs_go() -> bool:
	await tp(53, 111)
	await hold(["up"], 2.0)
	return p.global_position.y > 4.5 and p.global_position.z < 104

func t_stairs_hub() -> bool:
	# Cổng bụi gai chặn lối sang trại cho tới khi giải câu đố dây leo
	await tp(72, 89)
	await hold(["right"], 2.0)
	var blocked: bool = p.global_position.x < 75.5
	node("Gameplay/Z2_BaiHoaOng/VinePuzzle_Go").set("is_on", true)
	await secs(1.0)
	await tp(72, 89)
	await hold(["right"], 3.0)
	var ok: bool = blocked and p.global_position.y > 4.5 and p.global_position.x > 80
	print("  stairs_hub blocked_before=", blocked, " x=", p.global_position.x)
	reset_zone2()
	return ok

## Đưa câu đố khu 2 về trạng thái ban đầu (để các test chạy độc lập)
func reset_zone2() -> void:
	var z2 := "Gameplay/Z2_BaiHoaOng/"
	var puzzle := node(z2 + "VinePuzzle_Go")
	puzzle.set("is_on", false)
	puzzle.set("_progress", 0)
	for i in 3:
		node(z2 + "VinePost%d" % (i + 1)).call("regrow")
	for g in ["Gate_Trai", "Gate_Chest1"]:
		node(z2 + g).set("_locked_open", false)

func t_stairs_suoi() -> bool:
	t_log_drop_quiet()   # tắt quái thung lũng: thỏ chân cầu thang hay húc lệch đường đo
	await tp(143, 107)
	await hold(["up"], 4.0)
	var up_ok: bool = p.global_position.y > 4.5 and p.global_position.z < 96
	await hold(["down"], 3.0)
	return up_ok and p.global_position.y < -2.0

func t_stairs_z4() -> bool:
	await tp(64, 33)
	await hold(["right"], 3.0)
	return p.global_position.y > 4.5 and p.global_position.x > 72


# ---------- câu đố ----------
func t_gate_z1() -> bool:
	var wall := node("Gameplay/Z1_BiaRung/VineWall_Z1") as Node3D
	await tp(36, 121)
	await hold(["up"], 1.5)
	var blocked: bool = p.global_position.z > 115.5
	# Đứng sát mành dây leo → mành sáng nhẹ (InteractHighlight)
	await secs(0.6)
	var glow := highlight_of(wall)
	face(Vector3(0, 0, -1))
	await attack(1)
	await secs(1.5)
	var cut: bool = wall.get("is_cut")
	var glow_after := highlight_of(wall)
	await hold(["up"], 2.0)
	print("  gate_z1 blocked=", blocked, " glow=", glow, "->", glow_after, " cut=", cut, " z=", p.global_position.z)
	return blocked and glow > 0.5 and glow_after < 0.05 and cut and p.global_position.z < 113

## Độ sáng lớn nhất của lớp sáng InteractHighlight trên các mesh của vật
func highlight_of(n: Node) -> float:
	var best := 0.0
	var stack: Array[Node] = [n]
	while not stack.is_empty():
		var c: Node = stack.pop_back()
		stack.append_array(c.get_children())
		if c is MeshInstance3D and (c as MeshInstance3D).material_overlay is ShaderMaterial:
			var v = ((c as MeshInstance3D).material_overlay as ShaderMaterial).get_shader_parameter("strength")
			if v != null:
				best = maxf(best, float(v))
	return best

func t_vines_go() -> bool:
	var z2 := "Gameplay/Z2_BaiHoaOng/"
	var puzzle := node(z2 + "VinePuzzle_Go")
	var p3 := node(z2 + "VinePost3")
	# Cọc 3 khép nụ: chém không đứt
	await cut_post(3)
	var closed_ok: bool = not p3.get("is_cut")
	p3.call("restore_item")
	await secs(0.8)
	# Sai thứ tự (hồng trước) → dây mọc lại
	await cut_post(2)
	await secs(1.5)
	var regrow_ok: bool = not node(z2 + "VinePost2").get("is_cut") and not puzzle.get("is_on")
	# Đúng thứ tự: vàng → hồng → xanh
	for i in [1, 2, 3]:
		await cut_post(i)
	await secs(1.0)
	await tp(64, 95)
	await hold(["right"], 1.5)
	var trai_open: bool = node(z2 + "Gate_Trai").get("is_open")
	print("  vines closed=", closed_ok, " regrow=", regrow_ok, " solved=", puzzle.get("is_on"), " chest_x=", p.global_position.x, " gate_trai_open=", trai_open)
	var ok: bool = closed_ok and regrow_ok and bool(puzzle.get("is_on")) and p.global_position.x > 66.5 and trai_open
	reset_zone2()
	(p3 as Node).set("bloomed", false)
	return ok

func cut_post(i: int) -> void:
	var post := node("Gameplay/Z2_BaiHoaOng/VinePost%d" % i) as Node3D
	await tp(post.global_position.x, post.global_position.z + 1.6)
	face(Vector3(0, 0, -1))
	await attack(1)

func t_boulder() -> bool:
	# Tắt quái thung lũng để thỏ / ong không đẩy Foxy lệch đường khi đo
	for c in node("Gameplay/Z3_ThungLung").get_children():
		if c.has_method("set_active"):
			c.set_active(false)
	var sw := node("Gameplay/Z3_ThungLung/Switch_Channel")
	var b := node("Gameplay/Z3_ThungLung/Boulder_Channel") as Node3D
	for i in 2:
		await tp(b.global_position.x, b.global_position.z + 1.7)
		face(Vector3(0, 0, -1))
		await attack(1)
		await secs(0.6)
	await secs(1.0)
	var on: bool = sw.get("is_on")
	await secs(1.5)
	await tp(157.5, 119)
	await hold(["right"], 3.0)
	print("  boulder at ", b.global_position.snapped(Vector3.ONE * 0.1), " switch=", on, " x=", p.global_position.x, " y=", p.global_position.y)
	return on and p.global_position.x > 170.5 and p.global_position.y > -3.5

func t_log_drop_quiet() -> void:
	for c in node("Gameplay/Z3_ThungLung").get_children():
		if c.has_method("set_active"):
			c.set_active(false)

## Rương 2: chém cọc buộc dây → khúc gỗ rơi đè công tắc nặng → bụi gai cửa hang chìm → vào hang
func t_log_chest() -> bool:
	t_log_drop_quiet()
	var z3 := "Gameplay/Z3_ThungLung/"
	var sw := node(z3 + "Switch_Boar")
	var gate := node(z3 + "Gate_Chest2")
	var hl := node(z3 + "HangingLog_Chest2") as Node3D
	# Foxy đứng lên công tắc không có tác dụng
	await tp(sw.global_position.x, sw.global_position.z)
	await secs(0.5)
	var foxy_no: bool = not sw.get("is_on")
	# Cửa hang đóng
	await tp(177, 107)
	await hold(["up"], 1.5)
	var blocked: bool = p.global_position.z > 105
	var stake := hl.get_node("Stake") as Node3D
	await tp(stake.global_position.x + 1.3, stake.global_position.z)
	face(Vector3(-1, 0, 0))
	await attack(1)
	await secs(2.0)
	var on: bool = sw.get("is_on")
	await tp(177, 107)
	await hold(["up"], 2.0)
	print("  log_chest foxy_no=", foxy_no, " blocked=", blocked, " switch=", on, " gate=", gate.get("is_open"), " z=", p.global_position.z)
	return foxy_no and blocked and on and bool(gate.get("is_open")) and p.global_position.z < 102

## Bộ rễ: cổng bắc trại đóng → chém đứt 3 củ rễ → gân rễ khô dần → bụi gai chìm
func t_root_network() -> bool:
	t_log_drop_quiet()
	var z3 := "Gameplay/Z3_ThungLung/"
	var gate := node("Gameplay/Corridor/Gate_HubNorth")
	var net := node(z3 + "RootNetwork_HubNorth")
	await tp(100, 71)
	await hold(["up"], 1.5)
	var blocked: bool = p.global_position.z > 67.5
	var built: int = net.get_child_count()
	for i in 3:
		var k := node(z3 + "RootKnot%d" % (i + 1)) as Node3D
		await tp(k.global_position.x, k.global_position.z + 1.9)
		face(Vector3(0, 0, -1))
		await attack(3)
		await secs(0.3)
	var cut_all := true
	for i in 3:
		cut_all = cut_all and bool(node(z3 + "RootKnot%d" % (i + 1)).get("is_cut"))
	var early: bool = gate.get("is_open")
	await secs(6.0)
	await tp(100, 71)
	await hold(["up"], 2.0)
	print("  root_network blocked=", blocked, " veins=", built, " cut_all=", cut_all, " early_open=", early, " open=", gate.get("is_open"), " z=", p.global_position.z)
	return blocked and built > 20 and cut_all and not early and bool(gate.get("is_open")) and p.global_position.z < 64

## Mép vành: chạy + nhảy + lướt ra mép vành bắc / tây / đông không rơi được xuống thung lũng
func t_rim_edge() -> bool:
	var ok := true
	for spot in [[150, 100, "down"], [128, 120, "right"], [190, 115, "left"], [177, 100, "down"]]:
		await tp(spot[0], spot[1], 20.0)
		await hold([spot[2]], 1.2, 20)
		Input.action_press("dash")
		await frames(3)
		Input.action_release("dash")
		await secs(1.0)
		var y := p.global_position.y
		print("  rim_edge ", spot, " y=", y, " pos=", p.global_position.snapped(Vector3.ONE * 0.1))
		ok = ok and y > 4.5
	return ok

## Bờ nam: hàng bụi chắn, không đi ra bờ nam được; camera không bị vách che (không còn vách cao trong 10 m)
func t_south_bank() -> bool:
	t_log_drop_quiet()
	await tp(145, 145)
	await hold(["down"], 1.5, 20)
	var z := p.global_position.z
	var cam := p.get_viewport().get_camera_3d()
	var q := PhysicsRayQueryParameters3D.create(cam.global_position, p.global_position + Vector3(0, 0.8, 0), 1)
	q.exclude = [p.get_rid()]
	var hit := lvl.get_world_3d().direct_space_state.intersect_ray(q)
	var clear := hit.is_empty() or not (hit.collider is GridMap)
	print("  south_bank z=", z, " cam_clear=", clear, " hit=", hit.get("collider"))
	return z < 148.5 and clear

## Kênh rộng 12 m: chạy + nhảy + lướt trên không + chém lướt không qua được
func t_channel_jump() -> bool:
	t_log_drop_quiet()
	await tp(150, 112)
	face(Vector3(1, 0, 0))
	Input.action_press("right")
	await secs(1.05)
	Input.action_press("jump")
	await frames(3)
	Input.action_release("jump")
	await frames(24)
	Input.action_press("dash")
	await frames(3)
	Input.action_release("dash")
	await frames(4)
	Input.action_press("attack")
	await frames(2)
	Input.action_release("attack")
	await secs(1.5)
	Input.action_release("right")
	var reached: float = p.global_position.x
	var y := p.global_position.y
	# Khe hẹp vẫn nhảy + lướt qua được: đo tầm bay trên nền phẳng
	await tp(140, 125)
	var x0 := p.global_position.x
	face(Vector3(1, 0, 0))
	Input.action_press("right")
	await frames(20)
	x0 = p.global_position.x
	Input.action_press("jump")
	await frames(3)
	Input.action_release("jump")
	await frames(24)
	Input.action_press("dash")
	await frames(3)
	Input.action_release("dash")
	var land_x := 0.0
	for i in 120:
		await physics_frame
		if p.is_on_floor() and i > 5:
			land_x = p.global_position.x
			break
	Input.action_release("right")
	var reach := land_x - x0
	print("  channel_jump reached_x=", reached, " y=", y, " flat_reach=", reach)
	return y < -3.2 or reached < 170.0

## Hỗ trợ nhắm khi chém: không giữ phím → quay về quái gần nhất (kể cả sau lưng); quái cách ~3 m → hút lại gần
## rồi chém trúng; giữ phím hướng ngược phía quái → không nhắm (chém theo hướng bấm)
func t_soft_lock() -> bool:
	var r := node("Gameplay/Z1_BiaRung/Rabbit1") as Node3D
	var home := r.global_position
	var cases := [[Vector3(90, 0, 81.3), Vector3(0, 0, -1), ""], [Vector3(93, 0, 80), Vector3(-1, 0, 0), ""], [Vector3(91.4, 0, 80), Vector3(-1, 0, 0), "left"]]
	var res: Array = []
	for c in cases:
		await tp(90, 80)
		r.set_physics_process(false)
		r.set("hp", 100.0)
		r.global_position = ground(c[0].x, c[0].z) - Vector3(0, 0.05, 0)
		face(c[1])
		await frames(10)
		if c[2] != "":
			Input.action_press(c[2])
			await frames(2)
		var x0 := p.global_position.x
		await attack(1)
		release_all()
		await frames(20)
		res.append([float(r.get("hp")), p.global_position.x - x0])
	r.global_position = home
	r.set("hp", 20.0)
	r.set_physics_process(true)
	print("  soft_lock behind=", res[0], " pull=", res[1], " input_away=", res[2])
	return res[0][0] < 100.0 and res[1][0] < 100.0 and res[1][1] > 0.8 and res[2][0] == 100.0

## Lướt không để lại quán tính: chạy tới mép suối đỉnh thác (rộng ~12 m), nhảy + lướt trên không ở nhiều thời điểm
## → không sang được bờ đông; lướt trên đất dừng gọn (không trượt thêm)
func t_dash_gap() -> bool:
	var best := 0.0
	for ad in [16, 24, 32, 40]:
		await tp(150, 95)
		face(Vector3(1, 0, 0))
		Input.action_press("right")
		var g := 0
		while g < 300:
			await physics_frame
			g += 1
			var q := PhysicsRayQueryParameters3D.create(p.global_position + Vector3(0.2, 1.0, 0), p.global_position + Vector3(0.2, -1.5, 0), 1)
			q.exclude = [p.get_rid()]
			if lvl.get_world_3d().direct_space_state.intersect_ray(q).is_empty():
				break
		Input.action_press("jump")
		await frames(3)
		Input.action_release("jump")
		for i in 200:
			await physics_frame
			if i == ad:
				Input.action_press("dash")
				await frames(2)
				Input.action_release("dash")
			if i > 5 and (p.is_on_floor() or p.global_position.y < 1.0):
				break
		Input.action_release("right")
		best = maxf(best, p.global_position.x)
		await frames(10)
	# Lướt trên đất rồi thả phím: đứng lại gọn
	await tp(90, 80)
	face(Vector3(1, 0, 0))
	var x0 := p.global_position.x
	Input.action_press("dash")
	await frames(2)
	Input.action_release("dash")
	await secs(1.0)
	var ground_dash := p.global_position.x - x0
	print("  dash_gap best_x=", best, " ground_dash=", ground_dash)
	return best < 170.0 and ground_dash > 4.0 and ground_dash < 6.0

## Suối đỉnh thác: lòng suối trũng – đứng sát mép bờ không bị về checkpoint; đi qua đá kê được; rơi xuống lòng suối thì về
func t_river_bank() -> bool:
	t_log_drop_quiet()
	await tp(157.6, 92, 20.0)
	await secs(1.0)
	var edge_ok: bool = p.global_position.distance_to(Vector3(157.6, 5.1, 92)) < 0.6
	# Nhảy theo đá kê sang bờ đông
	await tp(157.4, 94.8, 20.0)
	face(Vector3(1, 0, 0))
	for st in ["StepStone1", "StepStone2", "StepStone3", "StepStone4", "StepStone5"]:
		var s := node("Water/StepStones/" + st) as Node3D
		p.global_position = s.global_position + Vector3(0, 0.6, 0)
		p.velocity = Vector3.ZERO
		await frames(20)
	var on_stone: bool = p.global_position.y > 4.4
	# Rơi xuống lòng suối → về checkpoint
	await tp(164, 90, 20.0)
	await secs(1.5)
	var reset: bool = p.global_position.distance_to(Vector3(164, 3, 90)) > 5.0
	print("  river_bank edge_ok=", edge_ok, " on_stone=", on_stone, " reset=", reset, " pos=", p.global_position.snapped(Vector3.ONE * 0.1))
	return edge_ok and on_stone and reset

## Quái rừng dùng model .glb + AnimationPlayer (thỏ, ong, lợn rừng, bọ giáp, sói, nhện)
func enemy_models_check() -> Dictionary:
	var seen := {}
	for e in get_nodes_in_group_safe("forest_enemy"):
		var sc := (e.get_script() as Script).resource_path.get_file()
		if not seen.has(sc):
			seen[sc] = e.get("model") != null and e.get("anim") != null
	return seen

func t_enemy_models() -> bool:
	var seen := enemy_models_check()
	# Sói chỉ hiện ban đêm nhưng vẫn có trong cây (ẩn)
	var ok := true
	for sc in ["rabbit.gd", "bee.gd", "boar.gd", "armored_beetle.gd", "night_wolf.gd", "spider.gd"]:
		ok = ok and seen.get(sc, false)
	# Clip đổi theo trạng thái: thỏ đuổi Foxy → Move / Telegraph / Attack
	var r := node("Gameplay/Z1_BiaRung/Rabbit2") as Node3D
	await tp(r.global_position.x + 4.0, r.global_position.z)
	var clips := {}
	for i in 120:
		await physics_frame
		var a: AnimationPlayer = r.get("anim")
		if a and a.current_animation != "":
			clips[a.current_animation] = true
	print("  enemy_models ", seen, " clips=", clips.keys())
	r.call("trap_hit", 100.0, p.global_position)
	await secs(3.0)
	return ok and clips.size() >= 2 and not is_instance_valid(r)

## Nhện rừng: phun tơ trúng → Foxy chậm; chém chết → ngất rồi chạy đi biến mất
func t_spider() -> bool:
	var sp := node("Gameplay/Corridor/Spider4") as Node3D
	await tp(sp.global_position.x, sp.global_position.z + 5.0)
	var slowed := false
	var hp0: int = p.get_node("Health").hp
	for i in 60 * 8:
		await physics_frame
		if p.call("is_slowed"):
			slowed = true
			break
	var snare := p.get_node_or_null("WebSnare") != null
	var speed_slow: float = p.get("movement_speed")
	var hp1: int = p.get_node("Health").hp
	await secs(2.5)
	var speed_back: float = p.get("movement_speed")
	sp.call("trap_hit", 100.0, p.global_position)
	await secs(3.0)
	print("  spider slowed=", slowed, " snare=", snare, " speed ", speed_slow, "->", speed_back, " hp ", hp0, "->", hp1, " gone=", not is_instance_valid(sp))
	p.get_node("Health").heal_full()
	return slowed and snare and speed_slow < speed_back and hp1 < hp0 and not is_instance_valid(sp)

## Rơi cao mất máu (≥ 6 m), nhảy thường / rơi thấp thì không
func t_fall_damage() -> bool:
	t_log_drop_quiet()
	await tp(145, 125)
	var hp0: int = p.get_node("Health").hp
	Input.action_press("jump")
	await frames(3)
	Input.action_release("jump")
	await secs(1.5)
	var hp_jump: int = p.get_node("Health").hp
	p.global_position += Vector3(0, 4.0, 0)
	await frames(1)
	p.global_position += Vector3(0, 0.0, 0)
	await secs(1.5)
	var hp_low: int = p.get_node("Health").hp
	# Rơi 12 m: 2 + 1 = 3 máu (dịch chuyển từng bước nhỏ để không bị tính là dịch chuyển tức thời)
	for i in 5:
		p.global_position += Vector3(0, 2.4, 0)
		p.velocity = Vector3.ZERO
		await frames(1)
	await secs(2.5)
	var hp_high: int = p.get_node("Health").hp
	print("  fall_damage hp ", hp0, " jump=", hp_jump, " low(4m)=", hp_low, " high(12m)=", hp_high)
	p.get_node("Health").heal_full()
	return hp_jump == hp0 and hp_low == hp0 and hp_high == hp0 - 15

func t_vine() -> bool:
	# Dây leo ở hõm cuối mê cung (vách bắc, x 21)
	await tp(21, 31)
	await hold(["up"], 4.0, 24)
	print("  vine y=", p.global_position.y, " z=", p.global_position.z)
	return p.global_position.y > 4.5 and p.global_position.z < 28

func t_mushroom() -> bool:
	await tp(41, 21)
	await set_night(true)
	await tp(41, 21)
	await hold(["right"], 0.35)
	await hold(["right"], 2.0)
	print("  mushroom y=", p.global_position.y, " x=", p.global_position.x)
	return p.global_position.y > 8.5 and p.global_position.x > 48

## Đền Nhật Nguyệt: chưa nạp thì Q không đổi giờ; đứng lên đền → nạp 1 nấc; Q tiêu nấc; hết nấc thì chặn;
## trong mê cung (sương) khóa đổi giờ
func t_shrine() -> bool:
	var zone := node("Gameplay/Z4_RungTrang/DayNightZone")
	var shrine := node("Gameplay/Z4_RungTrang/Shrine_MazeEntry") as Node3D
	zone.set("charges", 0)
	await tp(58, 58)
	zone.call("toggle")
	await secs(2.5)
	var empty_blocks: bool = not dn.is_night
	await tp(shrine.global_position.x, shrine.global_position.z)
	await secs(0.6)
	var on_top: bool = p.global_position.y > shrine.global_position.y + 0.4
	var charged: bool = int(zone.get("charges")) == 1
	await tp(58, 58)
	zone.call("toggle")
	await secs(2.5)
	var to_night: bool = dn.is_night and int(zone.get("charges")) == 0
	zone.call("toggle")
	await secs(2.5)
	var still_night: bool = dn.is_night
	# Mê cung: có nấc cũng không đổi được
	await tp(20, 42)
	zone.call("recharge")
	zone.call("toggle")
	await secs(2.5)
	var locked: bool = dn.is_night and int(zone.get("charges")) == 1
	await tp(58, 58)
	zone.call("toggle")
	await secs(2.5)
	var back_day: bool = not dn.is_night
	print("  shrine empty_blocks=", empty_blocks, " on_top=", on_top, " charged=", charged, " to_night=", to_night,
		" still_night=", still_night, " locked=", locked, " back_day=", back_day)
	return empty_blocks and on_top and charged and to_night and still_night and locked and back_day

## Gai sắt ở 2 cửa mê cung: ngày chắn (chém không đứt), đêm cuộn lại cho đi qua
func t_maze_gates() -> bool:
	var gin := node("Gameplay/Z4_RungTrang/ThornGate_MazeIn") as Node3D
	await tp(gin.global_position.x + 2.5, gin.global_position.z)
	face(Vector3(-1, 0, 0))
	await attack(1)
	await secs(0.5)
	var day_block: bool = gin.get("is_active")
	await hold(["left"], 1.5)
	var stopped: bool = p.global_position.x > gin.global_position.x
	await set_night(true)
	await tp(gin.global_position.x + 2.5, gin.global_position.z)
	await hold(["left"], 1.2)
	var passed: bool = p.global_position.x < gin.global_position.x - 1.0
	var gout := node("Gameplay/Z4_RungTrang/ThornGate_MazeOut") as Node3D
	var out_open: bool = not gout.get("is_active")
	print("  maze_gates day_block=", day_block, " stopped=", stopped, " passed_night=", passed, " out_open_night=", out_open)
	return day_block and stopped and passed and out_open

## Đi bộ hết mê cung theo lời giải (đường lồng đom đóm) ban đêm: từ cửa đông ra tới hõm cuối mê cung
func t_maze_walk() -> bool:
	var lan := node("Gameplay/Z4_RungTrang/FireflyLantern_Entry")
	var path: PackedVector3Array = lan.get("path")
	await set_night(true)
	# Chỉ kiểm tra đường đi được: tạm tắt nhện đêm trong mê cung
	for sp in node("Gameplay/Z4_RungTrang/MazeSpiders").get_children():
		sp.call("set_active", false)
	await tp(path[0].x + 1.0, path[0].z)
	var stuck := -1
	for i in range(1, path.size()):
		var t := path[i]
		var guard := 0
		while guard < 60 * 4:
			var d := t - p.global_position
			d.y = 0.0
			if d.length() < 0.7:
				break
			release_all()
			if absf(d.x) > 0.3:
				Input.action_press("right" if d.x > 0 else "left", clampf(absf(d.x), 0.3, 1.0))
			if absf(d.z) > 0.3:
				Input.action_press("down" if d.z > 0 else "up", clampf(absf(d.z), 0.3, 1.0))
			await physics_frame
			guard += 1
		if guard >= 60 * 4:
			stuck = i
			var q := PhysicsShapeQueryParameters3D.new()
			var sph := SphereShape3D.new()
			sph.radius = 0.9
			q.shape = sph
			q.transform = Transform3D(Basis(), p.global_position + Vector3(0, 0.8, 0))
			q.exclude = [p.get_rid()]
			for h in lvl.get_world_3d().direct_space_state.intersect_shape(q, 8):
				print("    blocker ", (h.collider as Node).get_path(), " ", (h.collider as Node3D).global_position)
			break
	release_all()
	var end := p.global_position
	print("  maze_walk points=", path.size(), " stuck_at=", stuck, " end=", end.snapped(Vector3.ONE * 0.1))
	return stuck < 0 and end.z < 38.0 and end.x < 20.0

## Sói tinh anh: thấy vệt hướng vồ khóa lại thì lướt ngang → né được cả 2 cú vồ; đứng yên thì dính đòn
func t_wolf_dodge() -> bool:
	var wolves := node("Gameplay/Z4_RungTrang/CanopyWolves").get_children()
	var w := wolves[0] as Node3D
	(wolves[1] as Node).call("set_active", false)
	var res: Array = []
	for dodge in [true, false]:
		await tp(60, 16)
		w.global_position = ground(56, 16)
		w.set("velocity", Vector3.ZERO)
		w.set("hp", 20.0)
		w.set("_howl_cd", 999.0)   # 12/2026: sói tru gọi thỏ định kỳ – tắt để chỉ thử né cú vồ
		for c in node("Gameplay/Z4_RungTrang/CanopyWolves").get_children():
			if not c in wolves:
				c.queue_free()   # thỏ sói tru gọi ra từ trước (đêm ở test trước) – thỏ được thêm cạnh sói
		w.call("_set_state", 2)   # CHASE
		w.set("_stalk_t", 0.0)   # 12/2026: sói vờn 2–3,6 s rồi mới vồ – thử né ngay cú vồ đầu
		var hp0: int = p.get_node("Health").hp
		var locks := 0
		var was_locked := false
		var saw_attack := false
		var mind := 99.0
		var g := 0
		while g < 60 * 6:
			await physics_frame
			g += 1
			var st: int = w.get("state")
			if st == 4:   # ATTACK
				saw_attack = true
				var dd := w.global_position - p.global_position
				dd.y = 0.0
				mind = minf(mind, dd.length())
			if saw_attack and st == 5:   # RECOVER
				break
			var lk: bool = w.call("is_aim_locked")
			var new_lock := lk and not was_locked
			was_locked = lk
			if dodge and new_lock:
				locks += 1
				var f: Vector3 = w.call("forward")
				var a := ("up" if p.global_position.z < w.global_position.z - 0.5 else "down") if absf(f.x) > absf(f.z) else ("right" if p.global_position.x > w.global_position.x else "left")
				Input.action_press(a)
				Input.action_press("dash")
				await frames(3)
				Input.action_release("dash")
				await frames(14)
				Input.action_release(a)
		release_all()
		res.append([hp0 - int(p.get_node("Health").hp), locks, saw_attack, snappedf(mind, 0.01)])
		await secs(1.5)
		p.get_node("Health").heal_full()
	(wolves[1] as Node).call("set_active", true)
	print("  wolf_dodge dodge(dmg,locks)=", res[0], " stand(dmg)=", res[1])
	return res[0][2] and res[0][0] == 0 and res[0][1] >= 1 and res[1][0] > 0

## Cổng bụi đầu cầu treo: đóng khi còn sói, hạ hết 2 sói thì mở
func t_wolf_gate() -> bool:
	var gate := node("Gameplay/Z4_RungTrang/Gate_WolfBridge")
	var wolves := node("Gameplay/Z4_RungTrang/CanopyWolves").get_children()
	await tp(68, 16)
	var closed0: bool = not gate.get("is_open")
	await hold(["right"], 1.5)
	var blocked: bool = p.global_position.x < 71.0
	await tp(60, 20)
	(wolves[0] as Node).call("take_hit", 1000.0, Vector3(0, 0, 1))
	await secs(1.0)
	var closed1: bool = not gate.get("is_open")
	(wolves[1] as Node).call("take_hit", 1000.0, Vector3(0, 0, 1))
	await secs(3.0)
	var open_now: bool = gate.get("is_open")
	print("  wolf_gate closed0=", closed0, " blocked=", blocked, " closed_after_one=", closed1, " open=", open_now)
	return closed0 and blocked and closed1 and open_now

func t_bridge() -> bool:
	node("Gameplay/Z4_RungTrang/WolfClear").set("is_on", true)
	await secs(2.0)
	await tp(70, 16)
	await hold(["right"], 14.0, 50)
	print("  bridge x=", p.global_position.x, " y=", p.global_position.y)
	return p.global_position.x > 112 and p.global_position.y > 8.0

func t_t3() -> bool:
	node("Gameplay/Z5_DauTruong/Gate_T3").call("open")
	await secs(1.0)
	await tp(122, 57)
	await hold(["down"], 1.6)
	var dropped: bool = p.global_position.y > 4.5 and p.global_position.y < 6.0 and p.global_position.z > 62
	await hold(["down", "left"], 2.5)
	print("  t3 dropped=", dropped, " pos=", p.global_position)
	return dropped and p.global_position.z > 68 and p.global_position.x < 118


# ---------- phần thêm: rương, Mưa ong, đom đóm + sương, sóc, khu ẩn ----------
func face_to(target: Vector3) -> void:
	var d := target - p.global_position
	d.y = 0.0
	if d.length_squared() > 0.001:
		face(d.normalized())

func strike_at(target: Vector3, dist := 1.6, from_y := INF) -> void:
	var d := p.global_position - target
	d.y = 0.0
	if d.length_squared() < 0.01:
		d = Vector3(0, 0, 1)
	var at := target + d.normalized() * dist
	await tp(at.x, at.z, (target.y + 1.5) if from_y == INF else from_y)
	face_to(target)
	await attack(1)

func collect_amber() -> void:
	await secs(2.0)
	for pass_i in 2:
		for a in get_nodes_in_group_safe("amber_pickup"):
			if is_instance_valid(a) and (a as Node3D).global_position.distance_to(p.global_position) < 16.0:
				p.global_position = (a as Node3D).global_position + Vector3(0, 0.3, 0)
				p.velocity = Vector3.ZERO
				await frames(8)

func t_chest() -> bool:
	var chest := node("Gameplay/Z2_BaiHoaOng/Chest_68_95")
	var before := AmberPickup.total
	await tp(68, 97, 6.0)
	face(Vector3(0, 0, -1))
	await attack(1)
	var opened: bool = chest.get("is_open")
	await collect_amber()
	print("  chest opened=", opened, " amber ", before, " -> ", AmberPickup.total)
	return opened and AmberPickup.total >= before + 10

func t_zone2_chain() -> bool:
	var z2 := "Gameplay/Z2_BaiHoaOng/"
	var s1 := node("Gameplay/Squirrel/Squirrel_S1") as Node3D
	var hive := node(z2 + "BeehiveTrap") as Node3D
	var p3 := node(z2 + "VinePost3")
	# 1. Tổ ong chưa có nụ hoa: chém không có tác dụng
	var hv: Vector3 = hive.call("item_point")
	await tp(hv.x, hv.z + 1.4)
	face(Vector3(0, 0, -1))
	await attack(1)
	var idle_ok: bool = int(hive.get("state")) == 0 and not hive.get("armed")
	var socket_before: bool = (p3.get_node("BudSocket") as Node3D).visible
	# 2. Đuổi sóc S1 → sóc ném nụ hoa lên tổ ong
	await tp(60, 101, 7.0)
	await secs(0.5)
	await chase(s1, 60)
	await secs(0.5)
	var armed: bool = hive.get("armed")
	var icon_ok: bool = (hive.get_node("Icon") as Node3D).visible
	# 3. Chém tổ ong 2 nhát → tổ rơi, 3 đợt ong
	for i in 3:
		if int(hive.get("state")) != 0:
			break
		await tp(hv.x, hv.z + 1.4)
		face(Vector3(0, 0, -1))
		await attack(1)
	await secs(1.5)
	var swarm: bool = hive.get("running")
	var seal: Node3D = hive.get_node_or_null("SealedItem")
	var orbs0: int = 0
	if seal:
		for o in seal.get_children():
			if String(o.name).begins_with("Orb"):
				orbs0 += 1
	var killed_mid := -1
	var guard := 0
	while int(hive.get("state")) == 2 and guard < 60 * 50:
		for b in get_nodes_in_group_safe("enemy"):
			if String(b.name).begins_with("HiveBee") and b.get("active") and not b.call("is_dead"):
				b.call("trap_hit", 50.0, b.global_position + Vector3(1, 0, 0))
				break
		if killed_mid < 0 and int(hive.call("killed_bees")) >= 4:
			killed_mid = int(hive.call("killed_bees"))
		p.get_node("Health").heal_full()
		await frames(20)
		guard += 20
	var bloom_before: bool = p3.get("bloomed")
	# 4. Nhặt nụ hoa
	await secs(0.5)
	for c in lvl.get_children():
		if String(c.name).begins_with("ItemPickup"):
			await tp((c as Node3D).global_position.x, (c as Node3D).global_position.z)
			await secs(0.5)
	var bloom_after: bool = p3.get("bloomed")
	var socket_after: bool = (p3.get_node("BudSocket") as Node3D).visible
	print("  zone2 hive_idle=", idle_ok, " armed=", armed, " icon=", icon_ok, " swarm=", swarm, " waves=", hive.get("_wave"),
		" orbs=", orbs0, "/", hive.call("total_bees"), " killed_mid=", killed_mid, " bloom ", bloom_before, "->", bloom_after,
		" socket ", socket_before, "->", socket_after)
	return idle_ok and armed and icon_ok and swarm and int(hive.get("_wave")) == 3 and not bloom_before and bloom_after \
		and socket_before and not socket_after and orbs0 == int(hive.call("total_bees")) and killed_mid >= 4

func jump_attack() -> void:
	Input.action_press("jump")
	await frames(3)
	Input.action_release("jump")
	await frames(14)
	Input.action_press("attack")
	await frames(2)
	Input.action_release("attack")
	await frames(40)

func t_lantern() -> bool:
	await tp(52, 42)
	await set_night(true)
	var fog := node("Gameplay/Z4_RungTrang/NightFog")
	var lan := node("Gameplay/Z4_RungTrang/FireflyLantern_Entry") as Node3D
	await strike_at(lan.global_position, 1.6, 4.0)
	var released: bool = lan.call("is_active")
	var path: PackedVector3Array = lan.get("path")
	var guard := 0
	while lan.call("is_active") and int(lan.get("_idx")) < path.size() and guard < 60 * 40:
		var sp: Vector3 = lan.call("swarm_position")
		if sp != Vector3.INF:
			p.global_position = Vector3(sp.x, sp.y - 1.0, sp.z)
			p.velocity = Vector3.ZERO
		await frames(10)
		guard += 10
	var reached: bool = int(lan.get("_idx")) >= path.size()
	var holes: int = fog.get("_mats")[0].get_shader_parameter("hole_count")
	# Sương phủ kín Foxy (không có lỗ quanh Foxy), đàn đom đóm bay qua không để lại vệt sáng
	var no_player_hole: bool = float(fog.get("player_radius")) <= 0.0
	var no_trail: bool = (lan.get("_trail") as Array).is_empty()
	print("  lantern released=", released, " reached_end=", reached, " foggy=", fog.call("is_foggy"), " holes=", holes,
		" no_player_hole=", no_player_hole, " no_trail=", no_trail)
	return released and reached and bool(fog.call("is_foggy")) and holes >= 1 and no_player_hole and no_trail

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

func t_squirrel() -> bool:
	var s1 := node("Gameplay/Squirrel/Squirrel_S1") as Node3D
	var s2 := node("Gameplay/Squirrel/Squirrel_S2") as Node3D
	var s3 := node("Gameplay/Squirrel/Squirrel_S3") as Node3D
	# S1 có thể đã bị bắt ở t_zone2_chain (chạy trước) – khi đó S2 đã được phép xuất hiện
	var hidden_before: bool = not s2.visible or s1.call("is_finished")
	await tp(60, 101, 7.0)
	await secs(0.5)
	await chase(s1, 60)
	var ok1: bool = s1.call("is_finished") and int(s1.get("hits")) == 1
	await tp(139, 106)
	await secs(0.5)
	await chase(s2, 80)
	var ok2: bool = s2.call("is_finished") and int(s2.get("hits")) == 2
	var day_hidden: bool = not s3.visible
	await tp(52, 50)
	await set_night(true)
	await tp(52, 50)
	await secs(0.5)
	var before := AmberPickup.total
	await chase(s3, 120)
	var ok3: bool = s3.call("is_finished") and int(s3.get("hits")) == 3
	await secs(4.0)
	var at_camp: bool = s3.global_position.distance_to(Vector3(111, 5, 80)) < 2.0
	print("  squirrel s2_hidden_first=", hidden_before, " s1=", ok1, " s2=", ok2, " s3_hidden_day=", day_hidden, " s3=", ok3, " at_camp=", at_camp)
	return hidden_before and ok1 and ok2 and day_hidden and ok3 and at_camp

func t_h1() -> bool:
	p.call("switch_weapon", &"Fan")
	var leaf := node("Gameplay/H1_HangGioLa/LeafPile_H1_Quat")
	await strike_at(Vector3(5, 1, 92) + Vector3(1.2, 0, 0), 1.6)
	await tp(7.5, 92)
	face(Vector3(-1, 0, 0))
	await attack(1)
	var leaf_ok: bool = leaf.get("is_on")
	var b := node("Gameplay/H1_HangGioLa/FanBoulder_H1") as Node3D
	await tp(b.global_position.x + 1.7, b.global_position.z)
	face(Vector3(-1, 0, 0))
	await attack(1)
	await secs(1.2)
	var sw_on: bool = node("Gameplay/H1_HangGioLa/Switch_H1").get("is_on")
	var mill := node("Gameplay/H1_HangGioLa/Windmill_H1") as Node3D
	await tp(mill.global_position.x, mill.global_position.z + 1.8)
	face(Vector3(0, 0, -1))
	await attack(1)
	var mill_on: bool = mill.get("is_on")
	await tp(-23.5, 107, 2.5)
	await secs(3.0)
	var y := p.global_position.y
	p.call("switch_weapon", &"Sword")
	print("  h1 leaf=", leaf_ok, " boulder_x=", b.global_position.x, " switch=", sw_on, " mill=", mill_on, " lift_y=", y)
	return leaf_ok and sw_on and mill_on and y > 4.5

func t_h2() -> bool:
	var eye := node("Gameplay/Z3_ThungLung/EyeSwitch_H2_Sung")
	eye.call("on_shot", Vector3.ZERO)
	await secs(1.5)
	await tp(192, 121)
	await hold(["right"], 3.0)
	var on_a: bool = p.global_position.x > 205.5 and p.global_position.y > 4.5
	for i in 3:
		node("Gameplay/H2_QuanDaoVuc/ShootBell%d" % (i + 1)).call("on_shot", p.global_position)
		await frames(10)
	await secs(1.5)
	var solved: bool = node("Gameplay/H2_QuanDaoVuc/BellPuzzle_H2").get("is_on")
	await tp(212, 118)
	await hold(["right"], 3.0)
	print("  h2 on_a=", on_a, " bells=", solved, " x=", p.global_position.x, " y=", p.global_position.y)
	return on_a and solved and p.global_position.x > 226 and p.global_position.y > 4.5

func t_h3() -> bool:
	p.call("switch_weapon", &"Hammer")
	var rock := node("Gameplay/Z4_RungTrang/CrackedRock_H3_Bua")
	await tp(11.2, 27)
	face(Vector3(-1, 0, 0))
	await attack(1)
	var rock_ok: bool = rock.get("is_on")
	for c in node("Gameplay/H3_HamRe").get_children():
		if c.has_method("set_active"):
			c.call("set_active", false)
	var b := node("Gameplay/H3_HamRe/HammerBoulder_H3") as Node3D
	for i in 2:
		await tp(b.global_position.x, b.global_position.z + 1.7, 0.0)
		face(Vector3(0, 0, -1))
		await attack(1)
		await secs(1.0)
	var sw_on: bool = node("Gameplay/H3_HamRe/Switch_H3").get("is_on")
	var gate_open: bool = node("Gameplay/H3_HamRe/Gate_H3").get("is_open")
	p.call("switch_weapon", &"Sword")
	print("  h3 rock=", rock_ok, " boulder_z=", b.global_position.z, " switch=", sw_on, " gate=", gate_open)
	return rock_ok and sw_on and gate_open

func t_h4() -> bool:
	p.call("switch_weapon", &"Hammer")
	for st_name in ["Stake_205_31", "Stake_225_31", "Stake_215_21"]:
		var st := node("Gameplay/H4_NgonCoThu/" + st_name) as Node3D
		await tp(st.global_position.x, st.global_position.z + 1.6, 16.0)
		face(Vector3(0, 0, -1))
		await attack(1)
	await secs(1.0)
	var gate_open: bool = node("Gameplay/H4_NgonCoThu/Gate_H4Shrine").get("is_open")
	p.call("switch_weapon", &"Sword")
	print("  h4 gate=", gate_open)
	return gate_open


func t_arena_gates() -> bool:
	# Cổng tường bụi của đấu trường: vào sàn đấu thì cổng vào trồi lên chắn; thắng thì cổng boss + T3 chìm xuống
	var arena := node("Gameplay/Z5_DauTruong/Arena")
	var gin := node("Gameplay/Z5_DauTruong/Gate_Entry")
	var gboss := node("Gameplay/Z5_DauTruong/Gate_Boss")
	var open_before: bool = gin.get("is_open")
	await tp(158, 37)
	await secs(1.0)
	var locked: bool = not gin.get("is_open")
	var guard := 0
	while arena.get("running") and guard < 60 * 60:
		for e in get_root().get_tree().get_nodes_in_group("enemy"):
			if e.get("active") and (e as Node3D).global_position.distance_to(Vector3(158, 9, 37)) < 30.0:
				e.call("trap_hit", 300.0, (e as Node3D).global_position + Vector3(1, 0, 0))
		p.get_node("Health").heal_full()
		await frames(20)
		guard += 20
	await secs(1.0)
	var boss_open: bool = gboss.get("is_open")
	var hedge_y: float = (gboss.get_node("Hedge") as Node3D).global_position.y
	print("  arena open_before=", open_before, " locked=", locked, " boss_open=", boss_open, " hedge_y=", hedge_y)
	return open_before and locked and boss_open and hedge_y < 6.0


## Cổng mở do câu đố: camera lia tới cổng (khóa điều khiển), rồi về lại Foxy; cổng đã trong khung hình thì không lia
func t_gate_focus() -> bool:
	p.set("camera_focus_enabled", true)
	var gate := node("Gameplay/Z4_RungTrang/Gate_WolfBridge") as Node3D
	var clear := node("Gameplay/Z4_RungTrang/WolfClear")
	var pv := p.get_node("CameraPivot") as Node3D
	gate.set("_locked_open", false)
	gate.set("_announced", false)
	clear.set("is_on", false)
	await tp(56, 28)
	await secs(1.2)   # cổng chỉ lia khi mở sau 1 s đầu màn
	clear.set("is_on", true)
	await frames(80)
	var locked: bool = p.get("cinematic_lock")
	var d := pv.global_position - gate.global_position
	d.y = 0.0
	var at_gate := d.length() < 1.0
	var g := 0
	while p.call("is_focusing") and g < 600:
		await physics_frame
		g += 1
	var back: bool = pv.position.length() < 0.05 and not p.get("cinematic_lock")
	# Cổng ngay cạnh Foxy (đang trong khung hình): không lia
	clear.set("is_on", false)
	gate.set("_locked_open", false)
	gate.set("_announced", false)
	await frames(10)
	await tp(68.5, 16)
	clear.set("is_on", true)
	await frames(10)
	var no_pan: bool = not p.call("is_focusing")
	clear.set("is_on", false)
	gate.set("_locked_open", false)
	await frames(10)
	p.set("camera_focus_enabled", false)
	print("  gate_focus locked=", locked, " at_gate=", at_gate, " frames=", g, " back=", back, " no_pan_near=", no_pan, " closed_again=", not gate.get("is_open"))
	return locked and at_gate and back and no_pan and not gate.get("is_open")

func t_checkpoint() -> bool:
	# Trụ checkpoint (model nhóm): chạm vào thì kích hoạt, viên đá trên đỉnh sáng lên; trụ có va chạm
	var cp := node("Gameplay/Checkpoint03") as Node3D
	var cp2 := node("Gameplay/Checkpoint02") as Node3D
	await tp(cp2.global_position.x + 2.2, cp2.global_position.z, cp2.global_position.y + 2.0)
	await secs(0.5)
	p.get_node("Health").damage(5, p.global_position)
	await tp(cp.global_position.x + 8.0, cp.global_position.z, cp.global_position.y + 2.0)
	p.get_node("Health").set("_invuln", 0.0)
	p.get_node("Health").damage(5, p.global_position)
	var hp_low: int = p.get_node("Health").hp
	p.global_position = Vector3(cp.global_position.x + 2.2, p.global_position.y, cp.global_position.z)
	await secs(0.5)
	var act: bool = cp.get("activated")
	var healed: bool = int(p.get_node("Health").hp) > hp_low
	var cur_ok: bool = cp.call("is_current") and not cp2.call("is_current") and bool(cp2.get("activated"))
	var flame_ok: bool = (cp.get_node("Flame") as Node3D).visible and (cp2.get_node("Flame") as Node3D).visible
	var light_ok: bool = float((cp.get_node("Glow") as OmniLight3D).light_energy) > float((cp2.get_node("Glow") as OmniLight3D).light_energy)
	var gem := cp.get("stone") as MeshInstance3D
	var glow: bool = gem.material_override != null and (gem.material_override as StandardMaterial3D).emission_enabled
	await hold(["left"], 1.0)
	var blocked: bool = p.global_position.x > cp.global_position.x + 0.5
	var rp: Vector3 = lvl.get("respawn_position")
	var respawn_ok: bool = rp.distance_to(cp.global_position + Vector3(0, 0.3, 2.2)) < 0.1
	print("  checkpoint activated=", act, " glow=", glow, " blocked=", blocked, " respawn=", rp, " healed=", healed,
		" current=", cur_ok, " flames=", flame_ok, " brighter=", light_ok)
	return act and glow and blocked and respawn_ok and healed and cur_ok and flame_ok and light_ok
