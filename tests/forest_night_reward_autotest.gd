extends SceneTree
## Map Rừng đêm: phần thưởng sau mỗi thử thách + Cây Trăng (mở lối mòn cánh hoa sang nửa sau).
## Chạy: godot --headless --fixed-fps 60 --path . --script res://tests/forest_night_reward_autotest.gd -- [amber] [zones] [camp] [tree]
##   amber  đủ / không đủ Hổ phách để chọn chiêu: ít nhất học được BẤT KỲ chiêu nào ở trại, nhiều nhất cũng chưa đủ hai; sau Rừng nấm đủ chiêu còn lại
##   zones  gai cháy nhả Hổ phách bay về Foxy, sương khu vừa qua VẪN CÒN (người dùng chốt 27/12), chỉ quang quanh đèn đã thắp
##   camp   bác trao Bí kíp → rương mở khóa → chém ra Hổ phách → học một chiêu (tự chọn), trong trại không có con quái nào
##   tree   hạ bướm → cây tự nở, cổng gai mở, vùng sáng rộng ra, đúng một thông báo → đi bộ tới gốc cây (không rơi hồ) → rễ rẽ ra, đi hết lối mòn cánh hoa sang nửa sau

var fails := 0
var lvl: Node3D
var p: CharacterBody3D
var sm: Node
var GM: GDScript
var WS: GDScript


## Nghe mọi dòng chữ gửi tới HUD
class HudEar extends Node:
	var log: Array[String] = []
	func flash_message(text: String, _sec := 0.0) -> void:
		log.append(text)


func check(ok: bool, msg: String) -> void:
	print(("  OK   " if ok else "  FAIL ") + msg)
	if not ok:
		fails += 1


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func until(f: Callable, sec: float) -> bool:
	for i in int(sec * 60):
		if f.call():
			return true
		await physics_frame
	return f.call()


func _initialize() -> void:
	_run.call_deferred()


func _load() -> void:
	if lvl and is_instance_valid(lvl):
		lvl.free()
		await frames(2)
	lvl = load("res://levels/forest/forest_night.tscn").instantiate()
	load("res://components/firefly/night_debug_start.gd").call("clean", lvl)      # test: luôn bắt đầu từ đầu
	root.add_child(lvl)
	current_scene = lvl
	for e in get_nodes_in_group("enemy"):
		if e.get("active") != false:
			e.process_mode = Node.PROCESS_MODE_DISABLED
	await frames(20)
	p = lvl.get_node("Player")
	p.set("camera_focus_enabled", false)
	p.get_node("Health").set("immune", true)
	p.call("switch_weapon", "Sword")


func node(n: String) -> Node:
	return lvl.find_child(n, true, false)


func put(x: float, z: float) -> void:
	p.global_position = Vector3(x, 1.3, z)
	p.velocity = Vector3.ZERO


func _run() -> void:
	sm = root.get_node("SaveManager")
	GM = load("res://scripts/game_materials.gd")
	WS = load("res://scripts/weapon_skills.gd")
	var keep := {}
	for k: Array in [["progress_world", "cleared_nodes"], ["progress_chests", "opened"], ["progress", "skill_book"], ["progress", "amber"], ["skills", "unlocked"],
			["resume", "checkpoint"], ["resume", "other_maps"]]:
		keep[k] = sm.call("get_value", k[0], k[1], null)
		sm.call("set_value", k[0], k[1], null)
	set_meta("skill_tree_test", true)
	WS.reset_all()
	GM.set_count("amber", 0)
	var args := OS.get_cmdline_user_args()
	for t: String in ["amber", "zones", "camp", "tree"]:
		if args.is_empty() or args.has(t):
			print("== " + t)
			await _load()
			await call("t_" + t)
	for k: Array in keep:
		sm.call("set_value", k[0], k[1], keep[k])
	print("DONE fails=%d" % fails)
	quit(1 if fails > 0 else 0)


# --------------------------------------------------------------------- Hổ phách

func t_amber() -> void:
	var cost_e: int = WS.node(&"Sword", "e")["cost"]["amber"]
	var cost_h: int = WS.node(&"Sword", "hold")["cost"]["amber"]
	var before := 0      # mọi thứ nhặt được trước khi mở rương ở trại
	var after := 0       # thêm được trong Rừng nấm
	for n in lvl.get_node("Gameplay").find_children("*", "", true, false):
		var at := n as Node3D
		if at == null or n.name in [&"Chest_HocChieu1", &"Chest_HocChieu2"]:
			continue
		var v := 0
		if n is ForestEnemy and n.get("drops_material"):
			v = int(GM.enemy_drop(n)[1])
		elif n.get_script() != null and (n.get_script() as Script).resource_path.get_file() in ["treasure_chest.gd", "shadow_bramble.gd"]:
			v = int(n.get("amber"))
		elif n.get_script() != null and (n.get_script() as Script).resource_path.ends_with("amber_pickup.gd"):
			v = int(n.get("amount"))
		if at.global_position.x < 104.0 or at.global_position.z > 149.0:
			before += v
		else:
			after += v
	var c1: int = node("Chest_HocChieu1").get("amber")
	var c2: int = node("Chest_HocChieu2").get("amber")
	var sure: int = int(node("Bramble_P1").get("amber")) + int(node("Bramble_P3").get("amber"))     # gai bay về tận tay – ai cũng có
	check(sure + c1 >= maxi(cost_e, cost_h), "đi thẳng, không nhặt gì: tới trại có %d ≥ %d – học được bất kỳ chiêu nào" % [sure + c1, maxi(cost_e, cost_h)])
	check(before + c1 < cost_e + cost_h, "vơ sạch dọc đường: %d < %d – vẫn phải chọn một" % [before + c1, cost_e + cost_h])
	var left := sure + c1 - maxi(cost_e, cost_h) + int(node("Bramble_P4").get("amber")) + c2
	check(left >= mini(cost_e, cost_h) and sure + c1 - mini(cost_e, cost_h) + int(node("Bramble_P4").get("amber")) + c2 >= maxi(cost_e, cost_h),
		"sau Rừng nấm đủ chiêu còn lại dù trước đó chọn chiêu nào (Rừng nấm còn nhặt thêm được %d)" % after)


# --------------------------------------------------------------------- gai + sương

func t_zones() -> void:
	var ear := HudEar.new()
	ear.add_to_group("hud")
	root.add_child(ear)
	for q: Array in [["Bramble_P1", "Lamp_P1", "Fog_Z2"], ["Bramble_P3", "Lamp_P3_B", "Fog_Z4"], ["Bramble_P4", "Lamp_P4_Cong", "Fog_Z6"]]:
		var br := node(q[0]) as Node3D
		var l := node(q[1]) as Node3D
		var fog := node(q[2])
		check(fog.get("_fade") > 0.9, "%s: đang phủ sương" % q[2])
		var to := (l.global_position - br.global_position).normalized()
		put(br.global_position.x + to.x * 3.0, br.global_position.z + to.z * 3.0)
		var had: int = GM.count("amber")
		l.call("_finish_light")
		check(await until(func() -> bool: return br.get("is_open"), 6.0), "%s cháy tan" % q[0])
		await until(func() -> bool: return GM.count("amber") - had >= int(br.get("amber")), 4.0)
		check(GM.count("amber") - had == int(br.get("amber")), "gai nhả %d Hổ phách, tự bay về Foxy" % (GM.count("amber") - had))
		await frames(60 * 5)
		check(fog.get("_fade") > 0.99 and (fog.get_child(0) as Node3D).visible, "qua khu rồi %s vẫn còn nguyên" % q[2])
		check(l.get("is_on") and l.call("fog_clear_points").size() > 0, "chỉ quang quanh đèn đã thắp (%.0f m)" % float(l.get("clear_radius")))
	check(not ear.log.any(func(x: String) -> bool: return x.contains("thanh tẩy")), "qua khu không hiện chữ \"đã thanh tẩy\"")
	ear.queue_free()
	# vào lại màn (không chơi lại từ đầu): khu đã qua vẫn thoáng, không trả Hổ phách lần nữa
	var had2: int = GM.count("amber")
	lvl.free()
	lvl = load("res://levels/forest/forest_night.tscn").instantiate()
	lvl.get_node("DebugStart").set("start_at", 0)
	root.add_child(lvl)
	current_scene = lvl
	await frames(30)
	check(node("Bramble_P3").get("is_open") and float(node("Fog_Z4").get("_fade")) > 0.99 and GM.count("amber") == had2, "vào lại: gai mở, sương vẫn còn, không trả thêm")
	sm.call("set_value", "progress_world", "cleared_nodes", null)


# --------------------------------------------------------------------- trại thợ rèn

func t_camp() -> void:
	GM.set_count("amber", 6)
	var ch := node("Chest_HocChieu1")
	check(ch.get("is_locked"), "rương cạnh bác đang khóa")
	put(80, 88)
	await frames(10)
	put(90, 92)
	check(await until(func() -> bool: return sm.call("get_value", "progress", "skill_book", false) == true, 5.0), "bác gọi lại, trao Bí kíp")
	await frames(20)
	check(not ch.get("is_locked"), "có Bí kíp → rương mở khóa")
	put(ch.global_position.x, ch.global_position.z + 1.6)
	await frames(20)
	ch.call("on_tail_hit", p.global_position)
	await until(func() -> bool: return GM.count("amber") >= 51, 6.0)
	check(GM.count("amber") == 51, "chém rương: Hổ phách tự bay hết về Foxy (%d)" % GM.count("amber"))
	check(WS.check(&"Sword", "e")[0] and WS.check(&"Sword", "hold")[0], "cả hai chiêu đều mở được – người chơi tự chọn")
	check(WS.unlock(&"Sword", "hold") and not WS.check(&"Sword", "e")[0], "học sóng chém → không đủ học bão kiếm nữa (còn %d)" % GM.count("amber"))
	var foes := get_nodes_in_group("enemy").filter(func(e: Node) -> bool:
		var d: Vector3 = (e as Node3D).global_position
		return Rect2(74, 79, 30, 24).has_point(Vector2(d.x, d.z)))
	check(foes.is_empty() and node("ThuChieu") == null, "trại thợ rèn: không có quái (%s)" % [foes])
	await _guide()
	var ch2 := node("Chest_HocChieu2")
	WS.set_owned(&"Sword", "hold", true)
	GM.add("amber", 3 + int(ch2.get("amber")))
	check(WS.unlock(&"Sword", "e"), "rương sau Rừng nấm: học nốt bão kiếm")


## Lời thoại thật: mở rương xong, đủ Hổ phách thì mới chỉ cách mở Bí kíp (trước đây chỉ ngay lúc chưa có viên nào)
func _guide() -> void:
	var s := node("Smith")
	var had: int = GM.count("amber")
	GM.set_count("amber", 1)
	WS.reset_all()
	for id in ["forest.arrive", "forest.guide_move", "forest.guide_jump_log", "forest.guide_attack", "forest.guide_dash", "forest.smith_night", "common.guide_skill"]:
		sm.call("set_value", "dialogue", id, true)
	sm.call("set_value", "dialogue", "forest.guide_book", null)
	set_meta("dialogue_test", true)
	s.set("_book_told", false)
	put(90, 92)
	var open := func() -> bool:
		var o := root.get_node_or_null("TutorialOverlay")
		return o != null and o.call("is_open")
	for i in 200:
		await process_frame
	check(not open.call(), "chưa đủ Hổ phách: chưa chỉ mở Bí kíp")
	GM.set_count("amber", 45)
	var ok := false
	for i in 300:
		await process_frame
		if open.call():
			ok = true
			break
	check(ok, "đủ Hổ phách cho chiêu đầu tiên → Sylph chỉ cách mở Bí kíp")
	remove_meta("dialogue_test")
	paused = false
	if root.has_node("TutorialOverlay"):
		root.get_node("TutorialOverlay").queue_free()
	await frames(5)
	GM.set_count("amber", had)
	WS.reset_all()


# --------------------------------------------------------------------- Cây Trăng

func key(d: Vector3) -> void:
	for a: Array in [["right", d.x], ["left", -d.x], ["down", d.z], ["up", -d.z]]:
		if a[1] > 0.05:
			Input.action_press(a[0], minf(a[1], 1.0))
		else:
			Input.action_release(a[0])


func t_tree() -> void:
	var ar := node("MothArena") as Node3D
	var mt := node("MoonTree") as Node3D
	var portal := node("Portal_NuaSau") as Node3D
	var sw := get_first_node_in_group("firefly_swarm")
	sw.call("obtain")
	var gate := node("Gate_Out") as Node3D
	var ear := HudEar.new()
	ear.add_to_group("hud")
	root.add_child(ear)
	var veil := node("RootVeil") as Node3D
	var lane := node("PetalLane") as Node3D
	check(mt != null and portal.get("enabled") == false and not gate.get("is_open") and not veil.get("is_open") and not lane.visible, "lúc chưa đánh: cây khô, cổng gai đóng, rễ chắn lối mòn, chưa có cánh hoa")
	# rễ chắn thật: đứng trong bãi cây, lao vào đầu lối 9 kiểu
	var past := false
	for k in 9:
		put(158.5, 30.4)
		key(Vector3(-1, 0, -0.55 + 0.14 * k).normalized())
		await frames(12)
		Input.action_press("jump")
		await frames(10)
		Input.action_press("dash")
		await frames(4)
		Input.action_release("dash")
		Input.action_release("jump")
		await frames(60)
		past = past or p.global_position.x < 153.0
	key(Vector3.ZERO)
	check(not past, "rễ chưa rẽ thì không qua được đầu lối mòn")
	# thân cây liền, không còn hốc để chui
	put(166, 31)
	key(Vector3(0, 0, -1))
	await frames(70)
	key(Vector3.ZERO)
	check(p.global_position.z > 26.6, "thân cây liền, không chui vào được (z=%.1f)" % p.global_position.z)
	put(166, 41)
	key(Vector3(0, 0, -1))
	await frames(140)
	key(Vector3.ZERO)
	check(p.global_position.z > 35.4 and p.is_on_floor(), "chưa hạ bướm: cổng gai chặn lại (z=%.1f)" % p.global_position.z)
	put(166, 45)
	ar.get("boss").global_position = ar.global_position
	ar.get("boss").process_mode = Node.PROCESS_MODE_DISABLED
	ar.set_physics_process(false)
	ear.log.clear()
	ar.call("_on_defeated")
	ar.get("boss").visible = false
	var t0 := Engine.get_physics_frames()
	check(await until(func() -> bool: return gate.get("is_open") and portal.get("enabled") == true, 9.0), "hạ bướm → cây tự nở, cổng gai mở, lối mòn mở – Foxy không phải làm gì (%.1f s)" % ((Engine.get_physics_frames() - t0) / 60.0))
	var seen := {"last": 0.0, "shrunk": false, "red": 0.0}      # chỉ được nở ra, không nở quá rồi co lại; không chớp đỏ (tín hiệu bị cướp ánh sáng)
	check(await until(func() -> bool:
		seen.shrunk = seen.shrunk or float(sw.get("radius_full")) < float(seen.last) - 0.001
		seen.last = sw.get("radius_full")
		seen.red = maxf(seen.red, sw.get("_flash"))
		return is_equal_approx(sw.get("radius_full"), 5.2), 6.0) and absf(float(sw.get("burn_interval")) * int(sw.get("max_count")) - 13.0) < 0.01,
		"ánh sáng từ cây về với Foxy: vùng sáng 3,8 → %.1f m, tàn sau %.0f s (xong sau %.1f s)" % [sw.get("radius_full"), float(sw.get("burn_interval")) * 8.0, (Engine.get_physics_frames() - t0) / 60.0])
	await frames(60)
	check(not seen.shrunk and seen.red < 0.01 and is_equal_approx(sw.get("radius_full"), 5.2), "lúc nhận: vùng sáng chỉ nở ra, không chớp đỏ")
	check(sw.get("_moon") == 1.0 and sw.get("_petal_mm").visible and (sw.get("_dot_mat") as StandardMaterial3D).albedo_color.b > 0.9, "ánh sáng đổi sang màu trăng, có cánh hoa bay cùng")
	var bi: float = sw.get("burn_interval")
	var rs: Array = []
	for t: float in [0.0, 6.0, 11.0]:      # giây đã rời đèn
		var c := ceili((1.0 - t / 13.0) * 8.0)
		sw.set("count", c)
		sw.set("_burn_t", (c - (1.0 - t / 13.0) * 8.0) * bi)
		rs.append(snappedf(sw.call("radius"), 0.1))
	check(is_equal_approx(rs[0], 5.2) and rs[1] > 5.1 and rs[2] < 3.0, "giữ rộng nửa thời gian đầu rồi mới co: 0 / 6 / 11 giây → %s m" % [rs])
	sw.call("refill_full")
	var foggy := lvl.find_children("Fog_*", "", true, false).filter(func(n: Node) -> bool:
		return n.has_method("thickness_at") and [Vector3(156, 1, 30), Vector3(147, 1, 27), Vector3(140, 1, 26)].any(func(v: Vector3) -> bool: return float(n.call("thickness_at", v)) > 0.01))
	check(foggy.is_empty(), "lối mòn cánh hoa không có sương %s" % [foggy])
	check(veil.get("is_open") and lane.visible and lane.get("shown"), "rễ rẽ ra, cánh hoa rải dọc lối mòn")
	check(get_nodes_in_group("firefly_lamp").all(func(l: Node) -> bool: return not String(l.name).begins_with("Lamp_CayTrang")), "không còn ngọn đèn phải thắp bên cây")
	check(sm.call("is_cleared", mt), "đã lưu")
	await frames(240)
	var said := ear.log.filter(func(x: String) -> bool: return not x.contains("Hổ phách"))
	check(said == ["Đã hạ Bướm Đêm!"], "chỉ có đúng một thông báo: %s" % [said])
	ear.queue_free()
	# đi bộ từ sân qua cổng gai tới gốc cây, lạng hai bên + nhảy
	put(166, 42)
	var low := 9.0
	var i := 0
	while p.global_position.z > 30.0 and i < 400:
		key(Vector3(1.0 if (i / 24) % 2 == 0 else -1.0, 0, -0.8))
		if i % 60 == 30:
			Input.action_press("jump")
		elif i % 60 == 36:
			Input.action_release("jump")
		await physics_frame
		low = minf(low, p.global_position.y)
		i += 1
	Input.action_release("jump")
	check(p.global_position.z <= 30.0 and low > 0.7, "qua cổng tới gốc cây trên đất liền (thấp nhất y=%.2f)" % low)
	# lao ra mọi phía từ bãi cây: không với tới Hồ Trăng
	portal.call("set_enabled", false)      # đang thử mép bãi, đừng sang màn
	var fell := false
	for k in 12:
		put(166 + 6.0 * cos(TAU * k / 12.0), 31.0 + 2.0 * sin(TAU * k / 12.0))
		var d := Vector3(cos(TAU * k / 12.0), 0, sin(TAU * k / 12.0) - 0.4).normalized()
		key(d)
		await frames(20)
		Input.action_press("jump")
		await frames(12)
		Input.action_press("dash")
		await frames(4)
		Input.action_release("dash")
		Input.action_release("jump")
		await frames(70)
		fell = fell or p.global_position.y < 0.6 or p.global_position.z < 19.0
	key(Vector3.ZERO)
	portal.call("set_enabled", true)
	check(not fell, "nhảy + lướt ra 12 phía quanh cây: không tới được hồ")
	# trong lối mòn: lạng ra hai bên + nhảy lướt về phía bắc cũng không tới hồ
	portal.call("set_enabled", false)
	for q: Array in [[151, 28.4], [146, 27], [140, 26], [134, 25.6]]:
		put(q[0], q[1])
		key(Vector3(0.2, 0, -1).normalized())
		await frames(16)
		Input.action_press("jump")
		await frames(12)
		Input.action_press("dash")
		await frames(4)
		Input.action_release("dash")
		Input.action_release("jump")
		await frames(60)
		fell = fell or p.global_position.y < 0.6 or p.global_position.z < 19.0
	key(Vector3.ZERO)
	portal.call("set_enabled", true)
	check(not fell, "trong lối mòn cũng không tới được hồ")
	put(166, 32)
	await frames(10)
	p.get_node("Health").set("hp", 63)
	var lane_pts: PackedVector3Array = lane.get("points")
	var at := 1
	i = 0
	while current_scene == lvl and i < 600:
		if at < lane_pts.size() - 1 and Vector2(p.global_position.x - lane_pts[at].x, p.global_position.z - lane_pts[at].z).length() < 1.2:
			at += 1
		var d := lane_pts[at] - p.global_position
		key(Vector3(d.x, 0, d.z).normalized())
		await physics_frame
		i += 1
		if not is_instance_valid(p):
			break
	key(Vector3.ZERO)
	check(await until(func() -> bool: return current_scene != null and current_scene.scene_file_path.ends_with("forest_night_2.tscn"), 15.0), "đi dọc lối mòn cánh hoa (%.1f s) → sang nửa sau" % (i / 60.0))
	lvl = current_scene
	await frames(40)
	p = lvl.get_node("Player")
	sw = lvl.find_child("FireflySwarm", true, false)
	var sp := node("SpawnPoint") as Node3D
	check(p.global_position.distance_to(sp.global_position) < 2.5 and p.is_on_floor(), "bước ra trên lối mòn cánh hoa ở nửa sau")
	check(int(p.get_node("Health").get("hp")) >= 63 and sw.call("is_lit") and is_equal_approx(sw.get("radius_full"), 5.2), "giữ máu, đàn đom đóm và vùng sáng rộng theo cùng")
	check(root.get_children().filter(func(n: Node) -> bool: return String(n.name) == "ForestNight").is_empty(), "nửa đầu đã được giải phóng")
	check(root.get_node("DayNight").get("is_night") == true, "nửa sau vẫn là ban đêm")
