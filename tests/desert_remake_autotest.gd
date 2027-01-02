extends SceneTree

## Tự chơi scene thử map Sa mạc làm lại. Chạy từng phần (chạy song song được nếu mỗi phần một thư mục APPDATA riêng):
##   godot --headless --fixed-fps 60 --path . --script res://tests/desert_remake_autotest.gd -- story|pits|lesson|storm|fight|sink|debug|cliff|nosave|slam|khu4|khu5|khu5b|mai|mai2|reward|guide
## fight: luật lúc đang đánh ở khu 1 (quái không vào bão, hố chờ, lia camera)
## story: khu 1 → bão → quái trồi → cát lún → phố ngầm A → lốc → khu 2 · pits: luật hố cát (chỉ nuốt) · lesson: gió làm mẫu, tự đẩy quái xuống hố · storm: luật dải bão

const SCENE := "res://levels/desert/desert_remake.tscn"
var ok := 0
var bad := 0
var lv: Node
var f


func _initialize() -> void:
	_run.call_deferred()


func check(c: bool, what: String) -> void:
	if c:
		ok += 1
	else:
		bad += 1
	print("  %s %s" % ["ĐẠT " if c else "HỎNG", what])


func secs(s: float) -> void:
	for i in int(s * Engine.physics_ticks_per_second):
		await physics_frame


func until(cond: Callable, limit: float) -> bool:
	for i in int(limit * Engine.physics_ticks_per_second):
		if cond.call():
			return true
		await physics_frame
	return cond.call()


func _run() -> void:
	var part := "story"
	for a in OS.get_cmdline_user_args():
		part = a
	set_meta("dialogue_test" if part in ["guide", "khu6c"] else "no_dialogue", true)
	change_scene_to_file(SCENE)
	await until(func() -> bool: return current_scene != null and get_first_node_in_group("player") != null, 20)
	lv = current_scene
	f = get_first_node_in_group("player")
	f.camera_focus_enabled = false
	await secs(0.6)
	print("== ", part)
	await call("t_" + part)
	print("KẾT QUẢ %s: %d đạt, %d hỏng" % [part, ok, bad])
	for a in ["left", "right", "up", "down", "jump", "dash", "attack"]:
		Input.action_release(a)
	quit(1 if bad > 0 else 0)


func put(x: float, z: float, y := INF) -> void:
	f.global_position = Vector3(x, (maxf(ForestTerrain.height_any(x, z), 0.0) if y == INF else y) + 0.1, z)
	f.velocity = Vector3.ZERO
	f.set("_air_top_y", f.global_position.y)


## Đi bộ tới (x, z) bằng phím thật
func walk(x: float, z: float, limit: float, near := 0.5) -> bool:
	var got := false
	for i in int(limit * Engine.physics_ticks_per_second):
		var d := Vector2(x - f.global_position.x, z - f.global_position.z)
		if d.length() < near:
			got = true
			break
		if f.cinematic_lock:      # đã bị cuốn đi – thả phím
			break
		steer(d.normalized())
		await physics_frame
	steer(Vector2.ZERO)
	return got


func steer(d: Vector2) -> void:
	for q in [["right", d.x], ["left", -d.x], ["down", d.y], ["up", -d.y]]:
		if q[1] > 0.05:
			Input.action_press(q[0], q[1])
		else:
			Input.action_release(q[0])


func tap(a: String) -> void:
	Input.action_press(a)
	await physics_frame
	await physics_frame
	Input.action_release(a)


func fan() -> void:
	f.switch_weapon(&"Fan")
	await until(func() -> bool: return f.is_on_floor(), 1.0)      # đang rơi thì bấm chém không ra đòn
	await secs(0.05)
	await tap("attack")


func hp() -> int:
	return int(f.get_node("Health").get("hp"))


func _gems() -> int:
	return int(load("res://scripts/game_materials.gd").count("sand_gem"))


func no_foes() -> void:
	for e in get_nodes_in_group("forest_enemy"):
		if e.active:
			e.set_physics_process(false)
			e.global_position.y -= 60.0


# ---------------------------------------------------------------- mạch chính
func t_story() -> void:
	check(f.max_health == 100 and hp() == 100, "Foxy 100 máu")
	var arena := lv.get_node("Gameplay/Khu1/Arena_K1")
	var sink := lv.get_node("Gameplay/Khu1/BaiLun")
	f.get_node("Health").set("immune", true)
	var far := f.global_position.distance_to(sink.global_position) as float
	check(far > 35.0 and not arena.running, "chỗ xuất phát tách khỏi bãi đánh (%.0f m)" % far)
	check(await walk(-3, 166.6, 4, 1.0) and await walk(10, 167.6, 4, 1.0) and not arena.running, "đi hết đoạn đường, trận chưa bắt đầu")
	check(await walk(22, 168, 4), "vào giữa bãi đánh quái")
	check(absf(f.global_position.y) < 0.15, "bãi phẳng, không lọt xuống phễu (y %.2f)" % f.global_position.y)
	await secs(1.5)
	check(not arena.running, "đứng giữa bãi trống: chưa có quái nào")
	await _into_storm()
	check(await until(func() -> bool: return arena.running, 4), "bị bão thổi ra → đợt 1 bắt đầu")
	for w in 2:
		await until(func() -> bool: return get_nodes_in_group("forest_enemy").any(func(e) -> bool: return arena.is_ancestor_of(e) and e.active and not e.is_dead()), 6)
		await secs(1.2)
		var alive := 0
		for e in _alive(arena):
			alive += 1
			e.call("_die", Vector3.ZERO)
		check(alive == [3, 2][w], "đợt %d ra %d quái" % [w + 1, alive])
		if w == 0:
			await secs(2.0)
			check(sink._open > 0.02 and lv.get_node("Gameplay/Khu1/Go_1").visible, "sau đợt 1 giữa bãi trũng nhẹ, hai gò vẫn còn")
	put(28, 172)
	check(await until(func() -> bool: return f.cinematic_lock, 6), "hạ con cuối → cát lún cuốn Foxy, khóa điều khiển")
	var low := 0.0
	var t := 0.0
	while f.global_position.x < 200.0 and t < 8.0:
		low = minf(low, f.global_position.y)
		await physics_frame
		t += 1.0 / 60.0
	check(f.global_position.x > 280.0, "rơi xuống phố ngầm (sau %.1f s, thấp nhất %.1f m)" % [t, low])
	var under := 99.0
	t = 0.0
	while t < 4.0 and (f.cinematic_lock or not f.is_on_floor()):
		await physics_frame
		t += 1.0 / Engine.physics_ticks_per_second
		under = minf(under, f.global_position.y)
	check(t < 4.0, "chạm đất, điều khiển lại được")
	check(under > -0.5, "không lúc nào tụt dưới sàn phố ngầm (thấp nhất %.1f m)" % under)
	await secs(1.0)
	check(f.global_position.y > -0.5 and f.global_position.y < 2.0 and f.global_position.x > 280.0, "vẫn đứng trên sàn phố ngầm (y %.1f)" % f.global_position.y)
	check(hp() == 100, "không mất máu khi rơi (máu %d)" % hp())
	f.get_node("Health").set("immune", false)
	var ug := lv.get_node("Environment/Underground")
	check(ug.underground and f.get_node("CameraPivot/Camera3D").environment != null, "không khí phố ngầm bật")
	check(f.get_node("VisualRoot").position.length() < 0.01, "hình Foxy trở lại bình thường")

	check(await until(func() -> bool: return lv.respawn_position.x > 280.0, 1.0), "vừa chạm đất là checkpoint dưới hầm tự bật (cách %.1f m)" % f.global_position.distance_to(lv.get_node("Gameplay/Checkpoints/Checkpoint_A").global_position))

	# rương đứng cạnh miệng gió: chưa mở thì chưa có chút cát nào
	var up := lv.get_node("Gameplay/PhoNgam_A/Loc_LenKhu2") as Node3D
	var chest := lv.get_node("Gameplay/PhoNgam_A/Ruong") as Node3D
	var c := up.global_position
	await secs(2.5)
	check(not up.is_open and not up._vortex.visible and up._hint == null, "chưa mở rương thì chưa có trụ cát")
	var beside := chest.global_position.distance_to(c)
	check(beside > 3.0 and beside < 6.0, "rương đứng cạnh trụ cát, không nằm đè lên (cách %.1f m)" % beside)
	check(c.x > 304.0, "trụ cát ở nửa đông phòng (x %.1f)" % c.x)
	# phòng có thử thách: chưa xong thì không mọc, xong là mọc ngay
	var src := Node.new()
	src.set_script(load("res://tests/helpers/fake_source.gd"))
	up.get_parent().add_child(src)
	var other = load("res://components/desert/sand_vortex.gd").new()
	var list: Array[NodePath] = [NodePath("../" + String(src.name))]
	other.sources = list
	other.position = up.position + Vector3(5, 0, 0)
	up.get_parent().add_child(other)
	await secs(1.6)
	check(not other.is_open, "phòng có thử thách: chưa xong thì chưa có lốc")
	src.is_on = true
	check(await until(func() -> bool: return other.is_open, 1.2), "xong thử thách → lốc tự mọc ngay")
	other.queue_free()
	src.queue_free()
	check(await walk(chest.global_position.x - 1.9, chest.global_position.z, 5, 0.4), "đi bộ tới cạnh rương")
	f.face_direction(Vector3(1, 0, 0), true)
	var g0 := _gems()
	await fan()
	check(await until(func() -> bool: return chest.is_open, 1.0), "vung một nhát là mở rương")
	check(await until(func() -> bool: return _gems() >= g0 + 10, 4.0) and not up.is_open, "nhận đủ Ngọc rồi cát mới phun (+%d)" % (_gems() - g0))
	check(await until(func() -> bool: return up.is_open and up._vortex.visible, 3.0) and chest.visible, "mở rương xong trụ cát mới mọc lên, rương vẫn ở đó")
	var zoomed := false
	while not up.is_on:
		zoomed = zoomed or absf(f.get_camera_zoom() - 1.0) > 0.01
		await physics_frame
	check(not zoomed, "trụ cát mọc lên mà camera đứng yên, không lùi ra")
	await secs(1.0)
	check(not f.cinematic_lock and f.global_position.distance_to(chest.global_position) < 3.0, "đứng cạnh rương thì không bị hút đi")
	steer(Vector2(c.x - f.global_position.x, c.z - f.global_position.z).normalized())
	check(await until(func() -> bool: return f.cinematic_lock, 3.0), "bước vào trụ cát thì được đẩy lên")
	steer(Vector2.ZERO)
	var yaw: float = f.get_node("VisualRoot").rotation.y
	var spun := 0.0
	var ticks := 0
	while f.cinematic_lock and ticks < 5 * Engine.physics_ticks_per_second:
		if f.global_position.x > 200.0:
			spun = maxf(spun, absf(angle_difference(yaw, f.get_node("VisualRoot").rotation.y)))
		ticks += 1
		await physics_frame
	var took := ticks / float(Engine.physics_ticks_per_second)
	check(f.global_position.x < 200.0 and took < 1.8, "lên tới mặt đất nhanh (%.2f s)" % took)
	check(spun < 0.1, "không xoay vòng lúc bay lên")
	check(await until(func() -> bool: return f.is_on_floor() and not f.cinematic_lock, 4), "đáp xuống khu 2, điều khiển lại được")
	check(Vector2(f.global_position.x - 143.6, f.global_position.z - 169.2).length() < 1.5, "đáp đúng chỗ (%.1f; %.1f)" % [f.global_position.x, f.global_position.z])
	check(hp() == 100, "không mất máu khi bay lên / rơi xuống (máu %d)" % hp())
	check(not ug.underground and f.get_node("CameraPivot/Camera3D").environment == null, "trời sáng trở lại")
	# nhảy xuống lại giếng ở khu 2
	no_foes()
	check(await walk(141.6, 168.0, 4, 0.5), "đi tới vành giếng")
	steer(Vector2(-1, 0))
	await tap("jump")
	await secs(0.3)
	steer(Vector2.ZERO)
	await until(func() -> bool: return f.global_position.x > 200.0, 4)
	check(f.global_position.x > 280.0, "nhảy vào giếng có vành đá → xuống lại phố ngầm")
	await until(func() -> bool: return f.is_on_floor() and not f.cinematic_lock, 4)
	await secs(1.0)
	check(f.global_position.y > -0.5 and f.global_position.x > 280.0, "đứng trên sàn phố ngầm (y %.1f)" % f.global_position.y)
	check(hp() == 100, "vẫn không mất máu")


# ---------------------------------------------------------------- hố cát
func t_pits() -> void:
	var small: Array = lv.get_node("Gameplay/Khu2/Quai").get_children()
	check(small.size() == 5 and small.all(func(e) -> bool: return e.size_class == ForestEnemy.SizeClass.SMALL), "Bãi xương: %d quái, con nào cũng đủ nhỏ để hố nuốt" % small.size())
	check(small.all(func(e) -> bool: return e.active and e.visible), "cả 5 con có mặt ngay từ đầu, không chia đợt")
	no_foes()
	var pit := lv.get_node("Gameplay/Khu2/Pit_K2b_TayNam") as Node3D
	var c := pit.global_position
	put(c.x - 5.0, c.z)
	lv.respawn_position = Vector3(161.2, 0.3, 164.0)
	await secs(0.3)
	# đứng ở rìa rồi đi ra: thoát được
	await walk(c.x - 1.7, c.z, 2, 0.3)
	await secs(0.4)
	check(pit.sink > 0.1 and pit.sink < 1.0, "bước vào mép: bắt đầu lún (%.2f)" % pit.sink)
	await tap("jump")
	steer(Vector2(-1, 0))
	await secs(0.8)
	steer(Vector2.ZERO)
	check(f.global_position.x < c.x - 2.4 and not f.cinematic_lock, "nhảy ra là thoát (cách tâm %.1f m)" % (c.x - f.global_position.x))
	await secs(0.4)
	check(pit.sink == 0.0 and absf(f.get_node("VisualRoot").position.y) < 0.02, "ra khỏi hố thì trở lại bình thường")
	# lướt thoát từ gần tâm
	put(c.x - 0.8, c.z, -0.9)
	await secs(0.35)
	steer(Vector2(-1, 0))
	await tap("dash")
	await secs(0.6)
	steer(Vector2.ZERO)
	check(f.global_position.x < c.x - 2.3 and not f.cinematic_lock, "lướt từ gần tâm vẫn thoát (cách %.1f m)" % (c.x - f.global_position.x))
	# đứng yên: chìm → checkpoint, không mất máu
	await secs(0.8)
	put(c.x - 1.6, c.z, -0.4)
	var t := 0.0
	while not f.cinematic_lock and t < 4.0:
		await physics_frame
		t += 1.0 / 60.0
	check(t > 0.7 and t < 2.2, "đứng yên trong hố: chìm hẳn sau %.2f s" % t)
	check(await until(func() -> bool: return f.global_position.distance_to(lv.respawn_position) < 1.5 and not f.cinematic_lock, 6), "về checkpoint")
	await until(func() -> bool: return not lv.is_respawning, 4)
	check(hp() == 100, "không mất máu (máu %d)" % hp())
	check(f.is_physics_processing() and f.get_node("VisualRoot").position.length() < 0.01 and f.get_viewport().get_camera_3d() != null, "Foxy trở lại bình thường")
	var x0: float = f.global_position.x
	steer(Vector2(1, 0))
	await secs(0.5)
	steer(Vector2.ZERO)
	check(f.global_position.x > x0 + 1.5, "đi lại được sau khi về (%.1f m)" % (f.global_position.x - x0))
	# hố chỉ có một luật là nuốt: vung Quạt cạnh mép không làm hố phun, Foxy không bị nâng
	put(c.x - 3.4, c.z)
	await secs(0.3)
	f.face_direction(c - f.global_position, true)
	await fan()
	var top := 0.0
	for i in 90:
		top = maxf(top, f.global_position.y)
		await physics_frame
	check(top < 0.6, "vung Quạt sát mép: hố không phun, Foxy đứng yên trên đất (cao nhất %.1f m)" % top)
	put(c.x - 7.0, c.z)
	await secs(0.5)
	# quái
	var foes := []
	for q in [["desert_scarab", 3], ["desert_scorpion", 1]]:
		for i in q[1]:
			var e = load("res://entities/enemies/desert/%s.gd" % q[0]).new()
			e.position = c + Vector3(2.0, 0.2, 5.0 + i)
			lv.add_child(e)
			foes.append(e)
	await secs(0.5)
	put(c.x - 5.5, c.z)
	var e0 = foes[0]
	e0.global_position = c + Vector3(5.0, 0.2, 0.0)
	f.get_node("Health").set("immune", true)
	var inside := 99.0
	for i in 300:
		if e0.state == ForestEnemy.State.ATTACK or e0.is_dead() or e0.has_meta(&"sand_eaten") or float(e0.get("_slam_t")) > 0.0:
			break
		inside = minf(inside, Vector2(e0.global_position.x - c.x, e0.global_position.z - c.z).length())
		await physics_frame
	check(inside > 2.0, "Bọ hung tự đuổi thì đi vòng mép hố (gần nhất %.1f m, cách Foxy %.1f)" % [inside, e0.global_position.distance_to(f.global_position)])
	# một nhát Quạt đẩy cả bầy 3 con sát nhau
	for i in 3:
		if is_instance_valid(foes[i]) and not foes[i].is_dead():
			foes[i].global_position = c + Vector3(2.9 + 0.8 * i, 0.2, 0.25 * i - 0.2)
			foes[i].velocity = Vector3.ZERO
	await secs(0.05)
	for i in 3:
		if is_instance_valid(foes[i]) and not foes[i].is_dead():
			foes[i].weapon_react(&"fan_push", Vector3(-17, 0, 0), 0.4)
	var line := ""
	for k in 5:
		await secs(0.4)
		for i in 3:
			line += "%d:%s " % [i, "xuống" if not is_instance_valid(foes[i]) or foes[i].has_meta(&"sand_eaten") else "%.1f/st%d" % [Vector2(foes[i].global_position.x - c.x, foes[i].global_position.z - c.z).length(), foes[i].state]]
		line += "| "
	print("    ", line)
	var eaten := 0
	for i in 3:
		if not is_instance_valid(foes[i]) or foes[i].is_dead():
			eaten += 1
	check(eaten >= 2, "một nhát Quạt đẩy cả bầy: hố nuốt %d / 3 Bọ hung" % eaten)
	for i in 3:          # con còn sót: đẩy thêm nhát nữa
		for again in 3:
			if not is_instance_valid(foes[i]) or foes[i].is_dead() or foes[i].has_meta(&"sand_eaten"):
				break
			foes[i].global_position = c + Vector3(3.0, 0.2, 0.0)
			foes[i].weapon_react(&"fan_push", Vector3(-17, 0, 0), 0.4)
			await secs(1.6)
	check(pit.eaten >= 3, "hố nuốt cả 3 con")
	await secs(1.0)
	put(c.x - 2.0, c.z, 0.2)
	await walk(c.x, c.z, 1.0, 0.5)
	check(await until(func() -> bool: return f.cinematic_lock, 3), "nuốt 3 con rồi hố vẫn mở, không lấp lại")
	await until(func() -> bool: return not f.cinematic_lock and f.is_on_floor(), 6)
	put(c.x - 5.5, c.z)
	var big = foes[3]
	big.call("_set_burrowed", false, true)
	big.call("_react_stun", 0.2)
	await secs(0.6)
	check(big.is_steady(), "Bọ cạp vừa tỉnh choáng thì đứng vững")
	big.call("_set_burrowed", false, true)      # nó hay vùi cát lại; đang vùi thì gió không đẩy được
	big._steady_t = 0.0
	big.global_position = c + Vector3(2.2, 0.2, 0.0)
	big.weapon_react(&"fan_push", Vector3(-17, 0, 0), 0.4)
	check(await until(func() -> bool: return pit._held.has(big.get_instance_id()), 2.0), "Bọ cạp bị đẩy vào thì kẹt")
	await secs(1.0)
	check(float(big.get("_stun_len")) > 0.0 and not big.is_dead(), "kẹt = choáng, nhận ×1,5, không bị nuốt")
	await secs(2.6)
	await secs(1.0)
	check(Vector2(big.global_position.x - c.x, big.global_position.z - c.z).length() > 2.2, "hết giờ thì vùng ra khỏi hố")


# ---------------------------------------------------------------- bài học đẩy quái xuống hố, không chặn đường
func t_lesson() -> void:
	f.get_node("Health").set("immune", true)
	var les := lv.get_node("Gameplay/Khu2/BaiHoc_HoCat")
	var pit := lv.get_node("Gameplay/Khu2/Pit_K2a")
	var c: Vector3 = pit.global_position
	check(les.step == 0 and les._foe == null, "trước khi Foxy lên khỏi giếng: chưa diễn gì")
	put(143.6, 169.2)
	check(await until(func() -> bool: return les._foe != null and les._foe.active, 2.5), "vừa lên khỏi giếng: một con quái trồi lên")
	var e = les._foe
	var home := e.global_position as Vector3
	check(Vector2(home.x - c.x, home.z - c.z).length() > pit.radius + 1.0 and (home - c).normalized().dot((f.global_position - c).normalized()) < -0.6, "trồi ở bên kia hố so với Foxy (%.1f; %.1f)" % [home.x, home.z])
	check(await until(func() -> bool: return les.step == 4, 3.0), "nó lao về phía Foxy, chạy vào hố cát")
	check(await until(func() -> bool: return e.has_meta(&"sand_eaten"), 2.5) and pit.eaten == 1, "lún dần rồi bị hố nuốt")
	check(f.global_position.distance_to(Vector3(143.6, 0, 169.2)) < 1.0 and not f.cinematic_lock, "Foxy đứng yên, vẫn điều khiển được")
	check(await until(func() -> bool: return not is_instance_valid(e) or e.is_dead(), 2.0), "tính là đã hạ")
	check(get_nodes_in_group("forest_enemy").filter(func(n) -> bool: return n.active and not n.is_dead() and n.global_position.distance_to(c) < 14.0).is_empty(), "chỉ có đúng một con ở đoạn này")
	check(await until(func() -> bool: return f.get_camera_zoom() < 1.05, 3.0), "camera về như cũ")
	check(les.step == 5, "giới thiệu xong là thôi, không nhắc gì thêm")
	check(await walk(154.0, 167.6, 5, 0.8) and await walk(165.0, 164.8, 5, 0.8), "đi thẳng sang Bãi xương được")
	# lần khác: ra đánh nó trước khi nó xuống hố
	await _fresh()
	f.get_node("Health").set("immune", true)
	les = lv.get_node("Gameplay/Khu2/BaiHoc_HoCat")
	put(143.6, 169.2)
	await until(func() -> bool: return les.step == 2, 4.0)
	e = les._foe
	e.take_hit(5, f.global_position)
	await secs(0.3)
	check(les.step == 5 and e.is_physics_processing() and not e.has_meta(&"walks_in"), "bị đánh trước thì thành quái thường")


# ---------------------------------------------------------------- dải bão
## Giữ hướng `dir` trong `limit` giây, ghi: xa nhất về phía `axis`, có bị khóa / khựng / giật cục không
func _storm_walk(dir: Vector2, limit: float, axis: Vector3, moves := false) -> Dictionary:
	var r := {"far": -INF, "stuck": 0, "jump": 0.0}
	var last: Vector3 = f.global_position
	for z in lv.find_children("DaiBao_*", "Node3D", true, false):
		z.time_in = 0.0      # mỗi lần thử là một lần vào mới
		z.push_now = 0.0
	steer(dir)
	for i in int(limit * 60):
		if moves and i % 20 == 0:
			tap("dash")
		if moves and i % 45 == 10:
			tap("jump")
		await physics_frame
		r.far = maxf(r.far, f.global_position.dot(axis))
		r.jump = maxf(r.jump, f.global_position.distance_to(last))
		last = f.global_position
		r.lean = maxf(r.get("lean", 0.0), Vector2(f.visual_root.rotation.x, f.visual_root.rotation.z).length())
		if f.cinematic_lock or f.fsm.current_state == f.fsm.states.hurt:
			r.stuck += 1
	steer(Vector2.ZERO)
	return r


func t_storm() -> void:
	no_foes()
	var st := lv.get_node("Gameplay/Khu1/DaiBao_1") as Node3D
	var wind := lv.get_node("Environment/SandWind")
	var health: Node = f.get_node("Health")
	var full := func() -> void: health.call("heal_full")
	lv.get_node("Gameplay/Khu1/GioLatCat").triggered = true       # ở đây chỉ thử luật bão
	put(4.0, 167.0)
	await secs(2.5)
	check(wind.level < 0.02, "khám phá: không có lớp bụi của bão (%.2f)" % wind.level)
	# nhịp gió chung: có lúc lặng, có lúc thổi
	var calm_n := 0
	var turns := 0
	var was := false
	var lo := 9.0
	var hi := 0.0
	for i in 900:
		await physics_frame
		lo = minf(lo, wind.power)
		hi = maxf(hi, wind.power)
		calm_n += int(wind.gust < 0.02)
		if wind._blowing != was:
			was = wind._blowing
			turns += int(was)
	check(turns >= 1 and turns <= 4 and calm_n > 300, "khám phá: %d cơn gió trong 15 s, có %.0f s lặng" % [turns, calm_n / 60.0])
	check(lo > 0.2 and hi < 0.55 and hi - lo > 0.05, "khu 1: cát bay nhẹ, lên xuống theo cơn gió (%.2f … %.2f)" % [lo, hi])
	check(wind._grain.visible and wind._veil.visible and wind._grain.multimesh.instance_count >= 900, "hạt cát mịn (%d) và màn bụi đang bay" % wind._grain.multimesh.instance_count)
	# chia mức theo chỗ
	var lv_k := []
	for p: Vector3 in [Vector3(4, 0, 167), Vector3(165, 0, 171), Vector3(196, 0, 120)]:
		lv_k.append(wind.base_power(p))
	check(lv_k[0] < lv_k[1] and lv_k[1] < lv_k[2] and lv_k[2] < wind.power_near and wind.power_near < wind.power_angry and wind.base_power(Vector3(300, 0, 0)) == 0.0,
			"cát bay chia mức: khu 1 %.2f < khu 2 %.2f < khu 3 %.2f < sát bão %.2f < bão nổi giận %.2f, phố ngầm 0" % [lv_k[0], lv_k[1], lv_k[2], wind.power_near, wind.power_angry])
	put(4.0, 167.0)
	await secs(1.0)
	check(wind._flags.size() >= 2 and wind._grass.size() > 100, "cờ (%d) và bụi cỏ (%d) ngoài bão được gom để lay theo gió" % [wind._flags.size(), wind._grass.size()])
	put(40.5, 168.0)
	await secs(1.2)
	await secs(1.0)
	check(wind.near > 0.5 and wind.level < 0.05 and wind.power > hi, "sát bão: gió dồn dập, cát bay mạnh hơn (%.2f) nhưng chưa có lớp bụi rìa" % wind.power)
	# đi bộ thẳng vào, giữ mãi phím phải
	await walk(st.global_position.x - 22.0, 168.0, 4)
	await until(func() -> bool: return st.inside, 0.1)
	var t := 0.0
	var calm := -INF
	steer(Vector2(1, 0))
	while not st.blowing and t < 9.0:
		await physics_frame
		t += 1.0 / 60.0
		if st.time_in < 2.0:
			calm = f.global_position.x
	var deep: float = f.global_position.x
	check(wind.level > 0.5 and wind._rect.visible and wind.power > 0.9, "trong bão: bụi lấn vào từ rìa (%.2f), cát bay mạnh nhất (%.2f)" % [wind.level, wind.power])
	check(t > 3.5 and t < 6.5, "đi thẳng vào: %.1f s sau mới bị thổi ra" % t)
	check(deep > 52.0 and deep < 70.0, "đi vào được khá sâu (x %.1f, 2 giây đầu tới x %.1f)" % [deep, calm])
	var r := await _storm_walk(Vector2(1, 0), 2.6, Vector3.RIGHT)
	check(r.stuck == 0, "không khóa điều khiển, không khựng (%d khung)" % r.stuck)
	check(r.jump < 0.5, "không bị giật / dịch chuyển (nhiều nhất %.2f m một khung)" % r.jump)
	check(r.lean > 0.25, "bị thổi thì khom người chống gió (%.2f rad)" % r.lean)
	check(hp() == 100 - st.blow_damage, "cái giá: mất đúng một lần %d máu (còn %d)" % [st.blow_damage, hp()])
	await secs(3.0)
	check(f.is_on_floor() and not st.blowing and Vector2(f.visual_root.rotation.x, f.visual_root.rotation.z).length() < 0.02, "xong thì đứng thẳng lại (x %.1f)" % f.global_position.x)
	# bão nổi giận: ở ngoài mà cát vẫn bay mạnh, vào lại thì bị thổi ra nhanh dần, để yên thì nguôi
	put(41.0, 168.0)
	await secs(1.5)
	check(st.depth_in(f.global_position) < 0.0 and wind.level < 0.1 and wind.power > 0.7, "bị thổi ra rồi: đứng ngoài bão mà gió vẫn dữ (%.2f)" % wind.power)
	var stay := [t]
	for i in 2:
		full.call()
		steer(Vector2(1, 0))
		await until(func() -> bool: return st.inside, 8.0)
		var t2 := 0.0
		while not st.blowing and t2 < 9.0:
			await physics_frame
			t2 += 1.0 / 60.0
		steer(Vector2.ZERO)
		stay.append(t2)
		await until(func() -> bool: return not st.blowing, 5.0)
		await secs(0.6)
	check(stay[1] < stay[0] * 0.6 and stay[2] < stay[1], "cố vào lại thì bị đẩy ra nhanh dần: %.1f s → %.1f s → %.1f s" % stay)
	put(4.0, 167.0)
	await secs(st.forget_time + 1.5)
	check(st.thrown == 0 and wind.angry < 0.05 and wind.power < 0.6, "để yên %.0f s thì bão nguôi, gió về mức nhẹ (%.2f)" % [st.forget_time, wind.power])
	# tự quay ra trước khi bị thổi: không mất gì
	full.call()
	put(41.0, 168.0)
	await secs(2.0)
	await _storm_walk(Vector2(1, 0), 2.4, Vector3.RIGHT)
	await _storm_walk(Vector2(-1, 0), 2.4, Vector3.RIGHT)
	check(hp() == 100 and st.depth_in(f.global_position) < 0.8, "tự quay ra kịp: không mất máu (x %.1f)" % f.global_position.x)
	# lướt + nhảy liên tục (tính cả lần vào đầu tiên)
	st.thrown = 0
	put(41.0, 168.0)
	await secs(2.5)
	r = await _storm_walk(Vector2(1, 0), 14.0, Vector3.RIGHT, true)
	check(r.far < 78.0, "lướt + nhảy liên tục cũng không tới cuối bãi trống (xa nhất x %.1f, hết đất ~84)" % r.far)
	await secs(4.0)
	check(f.global_position.x < 50.0 and f.is_on_floor(), "rồi vẫn về bên tây (x %.1f)" % f.global_position.x)
	# men rìa bắc / nam
	for z in [160.6, 174.6]:
		full.call()
		st.thrown = 0
		put(41.0, 168.0)
		await secs(2.5)
		await walk(50.0, z, 3, 1.0)
		r = await _storm_walk(Vector2(1, 0), 8.0, Vector3.RIGHT, true)
		check(r.far < 80.0, "men theo rìa z %.0f cũng không qua (xa nhất x %.1f)" % [z, r.far])
		await secs(3.0)
	# còn 3 máu không chết
	put(41.0, 168.0)
	await secs(2.5)
	health.set("hp", 3)
	await _storm_walk(Vector2(1, 0), 7.0, Vector3.RIGHT)
	check(hp() >= 1, "bão không giết Foxy (còn %d máu)" % hp())
	full.call()
	# sau lưng khu 2 là cơn bão thứ hai, bị thổi ra về phía đông
	var s2 := lv.get_node("Gameplay/Khu2/DaiBao_K2") as Node3D
	put(131.0, 168.0)
	await secs(1.0)
	r = await _storm_walk(Vector2(-1, 0), 13.0, Vector3.LEFT, true)
	check(-r.far > 92.0, "bão sau lưng khu 2 cũng không băng qua được (xa nhất x %.1f, hết đất ~88)" % -r.far)
	await secs(4.0)
	check(f.global_position.x > 118.0 and s2.depth_in(f.global_position) < 2.0, "bị thổi về đúng phía khu 2 (x %.1f)" % f.global_position.x)


## Đi vào bão khu 1 rồi để gió thổi ra
func _into_storm() -> void:
	var st := lv.get_node("Gameplay/Khu1/DaiBao_1")
	st.thrown = 0
	if f.global_position.x < 40.0:
		await walk(41.0, 168.0, 6, 0.8)
	var amb := lv.get_node("Gameplay/Khu1/GioLatCat")
	var first := not amb.triggered as bool        # lần đầu: gió cuốn thẳng về giữa bãi, không qua mép bão
	steer(Vector2(1, 0))
	await until(func() -> bool: return st.blowing or (first and amb.triggered), 8)
	steer(Vector2.ZERO)
	await until(func() -> bool: return not st.blowing, 5)


func _alive(arena: Node) -> Array:
	return get_nodes_in_group("forest_enemy").filter(func(e) -> bool: return arena.is_ancestor_of(e) and e.active and not e.is_dead())


# ---------------------------------------------------------------- khu 1 lúc đang đánh
func t_fight() -> void:
	var st := lv.get_node("Gameplay/Khu1/DaiBao_1") as Node3D
	var arena := lv.get_node("Gameplay/Khu1/Arena_K1")
	var amb := lv.get_node("Gameplay/Khu1/GioLatCat")
	var sink := lv.get_node("Gameplay/Khu1/BaiLun")
	var health: Node = f.get_node("Health")
	put(30.0, 168.0)
	await secs(1.0)
	# tự quay ra trước 4 giây cũng gọi quái
	await walk(41.0, 168.0, 4, 0.8)
	steer(Vector2(1, 0))
	await until(func() -> bool: return st.time_in > 1.4, 5)
	steer(Vector2(-1, 0))
	await until(func() -> bool: return amb.triggered, 4)
	steer(Vector2.ZERO)
	check(amb.triggered and hp() == 100, "tự quay ra sớm: quái vẫn ra, không mất máu")
	health.set("immune", true)
	check(await until(func() -> bool: return _alive(arena).size() == 3, 5), "đợt 1: ba con trồi lên")
	check(await until(func() -> bool: return _alive(arena).all(func(e) -> bool: return e.is_physics_processing()), 13), "không đụng tới con nào thì sau vài giây cả ba tự đánh")
	_alive(arena)[0].call("_die", Vector3.ZERO)
	var gap := 99.0
	for e in _alive(arena):
		gap = minf(gap, Vector2(e.home.x - f.global_position.x, e.home.z - f.global_position.z).length())      # chỗ trồi lên (con đầu bị bỏ yên thì đã lao vào đánh)
	check(gap > 2.4, "không con nào trồi sát chân Foxy (gần nhất %.1f m)" % gap)
	await secs(5.0)
	check(_alive(arena).filter(func(e) -> bool: return e.is_physics_processing()).size() >= 2 and _alive(arena).all(func(e) -> bool: return absf(e.global_position.y) < 0.4), "trồi xong thì đứng trên mặt đất và ra đánh")
	# đang đánh mà vào bão: bị thổi ra ngay, không mất máu, quái không theo
	health.set("immune", false)
	health.call("heal_full")
	for e in _alive(arena):
		e.damage = 0
	put(42.0, 168.0)
	await secs(0.3)
	steer(Vector2(1, 0))
	var t := 0.0
	while not st.blowing and t < 5.0:
		await physics_frame
		t += 1.0 / 60.0
	steer(Vector2.ZERO)
	check(st.time_in < 0.6, "đang đánh: vào bão %.2f s là bị thổi ra" % st.time_in)
	var far := 0.0
	for i in 240:
		await physics_frame
		for e in _alive(arena):
			far = maxf(far, amb._norm(e.global_position))
	check(hp() == 100, "không mất máu (còn %d)" % hp())
	check(far < 1.04, "quái không ra khỏi bãi (xa nhất %.2f lần bán kính)" % far)
	# Quạt đẩy quái về phía bão
	var e0 = _alive(arena)[0]
	e0.global_position = Vector3(37.0, 0.2, 168.0)
	e0.weapon_react(&"fan_push", Vector3(17, 0, 0), 0.4)
	await secs(1.0)
	check(not is_instance_valid(e0) or amb._norm(e0.global_position) < 1.04, "bị Quạt đẩy vào bão thì bị giữ lại ở mép bãi")
	# chạy ngược ra đường: quái không đuổi theo
	put(4.0, 167.0)
	await secs(4.0)
	check(_alive(arena).size() == 2 and _alive(arena).all(func(e) -> bool: return amb._norm(e.global_position) < 1.04), "chạy ra đường: quái đứng lại trong bãi")
	# chết giữa trận: quay lại đánh tiếp, không phải vào bão lại
	_alive(arena)[0].call("_die", Vector3.ZERO)
	await secs(0.3)
	get_nodes_in_group("arena").map(func(a) -> void: if a.has_method("on_player_respawned"): a.on_player_respawned())
	await secs(0.5)
	check(arena.suspended and _alive(arena).is_empty(), "gục giữa trận: trận tạm dừng")
	put(20.0, 168.0)
	check(await until(func() -> bool: return _alive(arena).size() == 1, 5), "quay lại bãi: đánh tiếp con còn lại, không phải vào bão")
	await secs(0.6)
	# hết đợt 1 lúc Foxy đang trong bão: chờ ra rồi mới trũng
	put(30.0, 168.0)
	for e in _alive(arena):
		e.call("_die", Vector3.ZERO)
	check(await until(func() -> bool: return sink._open > 0.03, 6), "hết đợt 1: giữa bãi trũng nhẹ (%.2f)" % sink._open)
	await secs(2.0)
	check(not f.cinematic_lock and not sink.opened, "chỗ trũng chưa hút Foxy")
	check(await until(func() -> bool: return _alive(arena).size() == 2, 6), "đợt 2 trồi lên")
	await secs(0.8)
	# hạ con cuối lúc đang ở trong bão
	put(50.0, 168.0)
	await physics_frame
	for e in _alive(arena):
		e.call("_die", Vector3.ZERO)
	var early := false
	t = 0.0
	while not f.cinematic_lock and t < 9.0:
		await physics_frame
		t += 1.0 / 60.0
		if sink._open > 0.1 and st.depth_in(f.global_position) > 0.5:
			early = true
	check(not early, "Foxy còn trong bão thì hố chưa sập")
	check(await until(func() -> bool: return f.global_position.x > 280.0, 8), "ra khỏi bão rồi hố mới sập, cuốn xuống phố ngầm")
	check(not st.fierce, "xong trận thì bão dịu lại")

	# hạ con cuối ở ngoài đường: lia camera
	await _fresh()
	f.camera_focus_enabled = true
	sink = lv.get_node("Gameplay/Khu1/BaiLun")
	f.get_node("Health").set("immune", true)
	put(4.0, 167.0)
	await secs(0.5)
	var p0: Vector3 = f.global_position
	sink.debug_sink()
	check(await until(func() -> bool: return f.is_focusing(), 3), "hạ con cuối ở ngoài đường: camera lia đi")
	var cam := f.get_node("CameraPivot") as Node3D
	check(await until(func() -> bool: return cam.global_position.distance_to(sink.global_position) < 2.0, 2), "camera tới giữa bãi")
	check(await until(func() -> bool: return sink.opened, 3) and f.is_focusing(), "thấy hố mở hết trong lúc camera còn ở đó")
	check(await until(func() -> bool: return not f.is_focusing(), 3), "camera quay về Foxy")
	check(f.global_position.distance_to(p0) < 0.4 and not f.cinematic_lock, "Foxy đứng yên tại chỗ, điều khiển lại được")
	await walk(26.0, 168.0, 6, 1.0)
	check(await until(func() -> bool: return f.global_position.x > 280.0, 4), "đi theo đường vào bãi thì bị hút xuống")


# ---------------------------------------------------------------- bắt đầu ở khu bất kỳ (DebugStart + bảng F1)
func t_debug() -> void:
	var warp: GDScript = load("res://components/debug/debug_warp.gd")
	var ds := lv.get_node("DebugStart")
	var pts: Array = warp.call("targets", lv)
	check(pts.size() == 25 and int(ds.start_at) == 0, "có %d khu để chọn, mặc định là chơi bình thường" % pts.size())
	# từng lựa chọn trong Inspector: mở lại màn từ đầu như bấm F6
	for i in range(1, pts.size() + 1):
		var q: Array = pts[i - 1]
		var fresh = (load(SCENE) as PackedScene).instantiate()
		fresh.get_node("DebugStart").start_at = i
		root.remove_child(lv)
		lv.queue_free()
		root.add_child(fresh)
		current_scene = fresh
		lv = fresh
		f = lv.get_node("Player")
		f.camera_focus_enabled = false
		var to: Vector3 = q[1] if q[1] is Vector3 else lv.get_node("Gameplay/Checkpoints/" + str(q[1])).global_position
		await secs(0.3)
		if q.size() > 3 and q[3] == "trigger":          # làn cát cuốn ngay về giữa bãi
			await secs(1.4)
			var amb := lv.get_node(q[2])
			to = amb.global_position + Vector3(amb.land.x, 0, amb.land.y)
		check(Vector2(f.global_position.x - to.x, f.global_position.z - to.z).length() < 3.0, "'%s' – bắt đầu đúng chỗ (%.0f; %.0f)" % [q[0], f.global_position.x, f.global_position.z])
		if q.size() > 2 and q[3] == "trigger":
			check(await until(func() -> bool: return _alive(lv.get_node("Gameplay/Khu1/Arena_K1")).size() == 3, 6), "quái trồi lên ngay, khỏi vào bão")
			continue
		if q.size() > 2:
			check(await until(func() -> bool: return f.global_position.x > 280.0, 9), "bãi sập ngay, rơi xuống phố ngầm mà không phải đánh")
			check(await until(func() -> bool: return f.is_on_floor() and not f.cinematic_lock, 4), "chạm đất, điều khiển lại được")
			continue
		await secs(1.2)
		check(f.is_on_floor() and not f.cinematic_lock and hp() > 60, "đứng trên đất, điều khiển được (máu %d)" % hp())
		check(lv.respawn_position.distance_to(f.global_position) < 9.0, "điểm hồi sinh ở ngay khu đó (cách %.1f m)" % lv.respawn_position.distance_to(f.global_position))
	# bảng F1 trong lúc chơi: đi qua lại giữa mặt đất và phố ngầm
	var ug := lv.get_node("Environment/Underground")
	warp.call("go", lv, pts[4])  # A
	await secs(0.6)
	check(ug.underground and f.is_on_floor(), "F1 xuống phố ngầm: không khí tối bật")
	put(296.0, 168.3)
	lv.get_node("Gameplay/PhoNgam_A/Ruong").open()
	check(await until(func() -> bool: return lv.get_node("Gameplay/PhoNgam_A/Loc_LenKhu2").is_on, 8), "mở rương rồi cát phun như chơi thật")
	warp.call("go", lv, pts[5])
	await secs(0.6)
	check(not ug.underground and f.is_on_floor(), "F1 lên khu 2: trời sáng trở lại")
	# bấm F1 đúng lúc bãi đang sập
	warp.call("go", lv, pts[3])
	await secs(3.0)
	warp.call("go", lv, pts[7])
	check(await until(func() -> bool: return f.is_on_floor() and not f.cinematic_lock and not load("res://components/desert/sand_travel.gd").busy, 8), "F1 giữa lúc bãi sập: vẫn không kẹt điều khiển")


# ---------------------------------------------------------------- hố sập khu 1: phủ kín bãi, đứng đâu cũng bị cuốn, nhanh, không chóng mặt
func _fresh() -> void:
	var fresh = (load(SCENE) as PackedScene).instantiate()
	root.remove_child(lv)
	lv.queue_free()
	root.add_child(fresh)
	current_scene = fresh
	lv = fresh
	f = lv.get_node("Player")
	f.camera_focus_enabled = false
	await secs(0.3)


func t_sink() -> void:
	var sink := lv.get_node("Gameplay/Khu1/BaiLun")
	var c: Vector3 = sink.global_position
	# bãi phẳng lúc chưa sập
	for a in 8:
		var q := Vector2.from_angle(TAU * a / 8.0) * Vector2(sink.radii) * 0.8
		put(c.x + q.x, c.z + q.y, 0.4)
		await secs(0.35)
		check(absf(f.global_position.y) < 0.12 and f.is_on_floor(), "bãi %d°: đất phẳng, đi được (y %.2f)" % [a * 45, f.global_position.y])
	# đi thẳng qua tâm từng khu: không vướng gì vô hình
	no_foes()
	for q in [[26, 168, 0], [146, 168, 0], [177, 162, 0], [192, 137, 0], [190, 119, 4], [190, 105, 8]]:
		put(q[0] - 2.5, q[1], q[2] + 0.3)
		await secs(0.4)
		check(await walk(q[0] + 2.0, q[1], 1.5, 0.4), "đi xuyên tâm (%d; %d) không vướng" % [q[0], q[1]])
	# đứng xa (ngoài đường vào): hố tự mở, không lôi Foxy
	put(-3.0, 166.6)
	await secs(0.4)
	var p0: Vector3 = f.global_position
	sink.debug_sink()
	check(await until(func() -> bool: return sink.opened, 6), "Foxy ở xa: hố tự mở")
	check(f.global_position.distance_to(p0) < 0.3 and not f.cinematic_lock, "không bị kéo từ xa")
	put(8.0, 167.4)
	await secs(0.4)
	await walk(c.x, c.z, 5, 1.0)
	check(await until(func() -> bool: return f.global_position.x > 280.0, 4), "tự đi vào hố thì rơi xuống phố ngầm")
	await until(func() -> bool: return f.is_on_floor() and not f.cinematic_lock, 4)
	await secs(1.0)
	# đứng ở mọi rìa chỗ đi lại đều bị cuốn
	for q in [["mép tây", 12.5, 168.0], ["mép đông", 38.0, 168.5], ["mép bắc", 26.0, 160.4], ["mép nam", 26.0, 175.6], ["giữa bãi", 26.0, 168.0]]:
		await _fresh()
		put(q[1], q[2])
		await secs(0.3)
		lv.get_node("Gameplay/Khu1/BaiLun").debug_sink()
		var t := 0.0
		var turned := 0.0
		var yaw: float = f.visual_root.rotation.y
		var cam := f.get_node("CameraPivot") as Node3D
		var cam_last := cam.global_position
		var cam_fast := 0.0
		while f.global_position.x < 280.0 and t < 8.0:
			await physics_frame
			t += 1.0 / 60.0
			turned += absf(angle_difference(yaw, f.visual_root.rotation.y))
			yaw = f.visual_root.rotation.y
			if f.global_position.x < 200.0:
				cam_fast = maxf(cam_fast, cam_last.distance_to(cam.global_position) * 60.0)
			cam_last = cam.global_position
		check(t < 4.6, "%s: bị cuốn xuống sau %.1f s" % [q[0], t])
		check(turned < TAU * 1.2 and cam_fast < 24.0, "  xoay nhẹ %.2f vòng, camera trôi nhanh nhất %.0f m/s" % [turned / TAU, cam_fast])
		check(await until(func() -> bool: return f.is_on_floor() and not f.cinematic_lock, 4) and hp() == 100, "  chạm đất, không mất máu")
		await secs(0.8)


# ---------------------------------------------------------------- khu 3: vách tầng
## Từ (x, z) lao về phía bắc bằng mọi cách nhảy / lướt; trả về độ cao lớn nhất lúc ĐỨNG được
var _peak := -INF      # lần nhảy cao nhất – để chắc là bài thử có nhảy thật


func _try_climb(x: float, z: float, weapon: StringName, dash_at: float) -> float:
	put(x, z)
	f.switch_weapon(weapon)
	await secs(0.35)
	var top := -INF
	steer(Vector2(0, -1))
	await secs(0.12)
	Input.action_press("jump")
	var t := 0.0
	while t < 1.5:
		await physics_frame
		t += 1.0 / 60.0
		if absf(t - dash_at) < 0.009:
			Input.action_press("dash")
		if t > dash_at + 0.05:
			Input.action_release("dash")
		if t > 0.45:
			Input.action_release("jump")
		_peak = maxf(_peak, f.global_position.y)
		if f.is_on_floor():
			top = maxf(top, f.global_position.y)
	steer(Vector2.ZERO)
	await secs(0.3)
	return maxf(top, f.global_position.y)


## Lốc có sẵn ở chân bậc: bước vào là lên bậc trên
func _ride_up(step: int) -> void:
	var up := lv.get_node("Gameplay/Khu3/Loc_Bac%d" % step) as Node3D
	var c := up.global_position
	check(up.is_on and up.power == 1.0, "bậc %d: lốc có sẵn" % step)
	put(c.x + 2.6, c.z + 1.6)
	await secs(0.3)
	await walk(c.x, c.z, 2.5, 0.8)
	check(await until(func() -> bool: return f.cinematic_lock, 2.0), "bước vào lốc là được cuốn lên")
	var t := 0.0
	while f.cinematic_lock and t < 4.0:
		await physics_frame
		t += 1.0 / Engine.physics_ticks_per_second
	check(t < 1.4, "lên tới nơi nhanh (%.2f s)" % t)
	await until(func() -> bool: return f.is_on_floor(), 2.0)


func t_cliff() -> void:
	# lối vào thông từ khu 2
	no_foes()
	check(lv.get_node("Gameplay/Khu3").get_children().all(func(n: Node) -> bool: return not (n is Area3D)), "khu 3 không còn bãi quái / hố")
	for i in [1, 2]:
		lv.get_node("Gameplay/Khu3/Loc_Bac%d" % i).set_physics_process(false)        # đo leo vách trước, lốc đứng yên
	put(180.0, 156.0)
	await secs(0.4)
	check(await walk(183.5, 152.0, 3) and await walk(192.0, 140.0, 4), "đi bộ từ Bãi xương tới chân vách")
	check(absf(f.global_position.y) < 0.6, "chân vách ngang mặt đất (y %.1f)" % f.global_position.y)
	# không leo được bằng nhảy / lướt
	for tier_i in 2:
		var base := 4.0 * tier_i
		var best := -INF
		_peak = -INF
		for w in [&"Sword", &"Fan"]:
			for x in ([185.6, 189.0, 195.0, 197.6] if tier_i == 0 else [182.6, 185.2, 192.0, 194.6]):
				for dash_at in [0.22, 0.42]:
					best = maxf(best, await _try_climb(x, [130.6, 112.8][tier_i], w, dash_at))
		check(best < base + 2.5 and _peak > base + 2.0, "vách tầng %d: nhảy cao %.1f m, nhảy + lướt không lên được (cao nhất đứng được %.1f)" % [tier_i + 1, _peak - base, best - base])
	# lên bằng lốc
	for i in [1, 2]:
		lv.get_node("Gameplay/Khu3/Loc_Bac%d" % i).set_physics_process(true)
	await _ride_up(1)
	check(absf(f.global_position.y - 4.0) < 0.6 and f.is_on_floor(), "đáp lên tầng 1 (y %.1f)" % f.global_position.y)
	check(hp() == 100, "không mất máu")
	put(191.0, 124.0)
	await secs(0.6)
	check(lv.respawn_position.y > 3.5 and lv.respawn_position.y < 5.0, "tầng 1 có điểm hồi sinh riêng (y %.1f)" % lv.respawn_position.y)
	await _ride_up(2)
	check(absf(f.global_position.y - 8.0) < 0.6 and f.is_on_floor(), "đáp lên đỉnh vách (y %.1f)" % f.global_position.y)
	await walk(183.6, 103.0, 3)
	await secs(0.6)
	check(lv.respawn_position.y > 7.5, "đỉnh vách có điểm hồi sinh (y %.1f)" % lv.respawn_position.y)
	# rơi xuống lại một tầng không đau
	put(187.6, 107.4)
	await secs(0.3)
	await walk(187.6, 112.0, 2)
	await until(func() -> bool: return f.is_on_floor(), 2)
	check(absf(f.global_position.y - 4.0) < 0.6 and hp() == 100, "rơi xuống tầng dưới không mất máu (y %.1f, máu %d)" % [f.global_position.y, hp()])


# ---------------------------------------------------------------- map đang tắt lưu tiến trình
func t_nosave() -> void:
	var sm := root.get_node("SaveManager")
	var read := func() -> Array:
		return [sm.get_value("resume", "checkpoint"), sm.get_value("resume", "other_maps"), sm.get_value("progress_world", "cleared_nodes", []), sm.get_value("progress_world", "node_states", {}), sm.get_value("progress_chests", "opened", [])]
	check(not lv.save_progress, "map đang tắt lưu")
	# điểm lưu của map khác phải còn nguyên
	const OTHER := "res://levels/forest/forest.tscn"
	sm.save_checkpoint(OTHER, "Checkpoint03")
	sm.set_value("progress_world", "cleared_nodes", [OTHER + "::/root/X"])
	var before: Array = read.call().duplicate(true)
	put(195.0, 138.6)
	await secs(1.0)
	check(lv.respawn_position.x > 190.0, "checkpoint vẫn dùng được trong lúc chơi")
	lv.get_node("Gameplay/PhoNgam_A/Ruong").open()
	var foe = lv.get_node("Gameplay/Khu2/Quai").get_child(0)
	foe.call("_die", Vector3.ZERO)
	var gem = load("res://components/pickups/amber_pickup.gd").new()
	gem.position = Vector3(190.0, 0.7, 136.0)
	lv.add_child(gem)
	await secs(0.2)
	put(gem.global_position.x, gem.global_position.z)
	await secs(1.5)
	check(not is_instance_valid(gem) or gem.get("_taken"), "nhặt được Ngọc")
	check(str(read.call()) == str(before), "file lưu không đổi: không ghi checkpoint / quái / Ngọc / rương của map này, map khác còn nguyên")
	# màn khác vẫn lưu
	var other := Node3D.new()
	other.scene_file_path = OTHER
	root.add_child(other)
	var thing := Node3D.new()
	thing.name = "Thu"
	other.add_child(thing)
	sm.mark_cleared(thing)
	check(sm.is_cleared(thing), "map khác vẫn lưu bình thường")
	# màn có lưu, rương đã mở từ lượt trước (chưa mở rương lần này): không được bắt mở lại
	var set_ := Node3D.new()
	set_.name = other.name + "X"
	set_.scene_file_path = OTHER
	sm.set_value("progress_chests", "opened", [OTHER + "::/root/" + String(set_.name) + "/Ruong"])
	var wind = load("res://components/desert/sand_vortex.gd").new()
	wind.name = "Gio"
	wind.chest = NodePath("../Ruong")
	var box = load("res://entities/objects/chests/gold_chest.tscn").instantiate()
	box.name = "Ruong"
	set_.add_child(wind)
	set_.add_child(box)
	set_.position = Vector3(f.global_position.x + 6.0, f.global_position.y, f.global_position.z)
	root.add_child(set_)
	check(await until(func() -> bool: return wind.is_open, 3.0), "rương đã mở từ lượt trước: trụ cát tự mọc lên")
	set_.queue_free()
	other.queue_free()


# ---------------------------------------------------------------- khu 1: vật cản – Quạt đẩy quái đập vào là choáng
func t_slam() -> void:
	f.get_node("Health").set("immune", true)
	var arena := lv.get_node("Gameplay/Khu1/Arena_K1")
	var racks := [lv.get_node("Gameplay/Khu1/Go_1"), lv.get_node("Gameplay/Khu1/Go_2")]
	var door := [lv.get_node("Gameplay/Khu1/XuongRong_1"), lv.get_node("Gameplay/Khu1/XuongRong_2")]
	var mid := (racks[0].global_position + racks[1].global_position) * 0.5 as Vector3
	check(mid.distance_to(lv.get_node("Gameplay/Khu1/BaiLun").global_position) < 1.2 and door.all(func(n) -> bool: return n.global_position.x > 38.0), "hai gò trong bãi quanh tâm hố sập, hai cây ở cửa bão")
	# con đầu trồi một mình trước gò đá, chờ người chơi quạt nó vào đá
	check(f.current_weapon == &"Fan", "vào map là cầm sẵn Quạt")
	await _into_storm()
	check(await until(func() -> bool: return _alive(arena).size() == 3, 8), "vào bão thật, bị thổi ra, ba con trồi lên cùng lúc")
	await secs(1.0)
	var one = _alive(arena)[0]
	var rock := racks[1].global_position as Vector3
	var at0 := one.global_position as Vector3
	check(Vector2(at0.x - rock.x, at0.z - rock.z).length() < 2.7, "con đầu đứng sát gò đá (%.1f m tính từ tâm gò)" % Vector2(at0.x - rock.x, at0.z - rock.z).length())
	var side0 := (Vector3(at0.x - rock.x, 0, at0.z - rock.z).normalized() as Vector3).rotated(Vector3.UP, 0.6)      # quạt lệch ~34°
	put(at0.x + side0.x * 2.2, at0.z + side0.z * 2.2)
	f.face_direction(-side0, true)
	await secs(0.2)
	await fan()
	check(await until(func() -> bool: return one.is_braced(), 1.5), "một nhát Quạt (lệch 34°): đập vào đá và choáng (máu %d / %d)" % [one.hp, one.max_hp])
	await secs(0.1)
	check(root.find_children("*", "Label", true, false).any(func(l) -> bool: return l.text == "CHOÁNG!" and l.visible), "hiện chữ CHOÁNG!")
	check(_alive(arena).filter(func(e) -> bool: return e != one).all(func(e) -> bool: return not e.is_physics_processing()), "đang choáng thì hai con kia còn đứng chờ")
	check(await until(func() -> bool: return _alive(arena).all(func(e) -> bool: return e.is_physics_processing()), 6), "sau bài học hai con kia mới vào đánh")
	# tự làm bằng Quạt thật, cả hai cây
	var foe = _alive(arena)[0]
	for e in _alive(arena):
		if e != foe:
			e.set_physics_process(false)
			e.global_position.y -= 60.0
	await secs(2.0)
	for rk in racks + door:
		for face in [1.0]:                  # mặt quay về tâm bãi
			var side := (Vector3(26.0 - rk.global_position.x, 0, 168.0 - rk.global_position.z).normalized() * face) as Vector3
			var at := rk.global_position as Vector3
			foe.set_physics_process(false)
			foe.hp = foe.max_hp
			foe._steady_t = 0.0          # vừa choáng ở cây trước, bỏ qua lúc đứng vững
			foe.global_position = at + side * 3.6
			foe.velocity = Vector3.ZERO
			put(at.x + side.x * 5.2, at.z + side.z * 5.2)
			f.face_direction(-side, true)
			await secs(0.2)
			await fan()
			await until(func() -> bool: return foe.hp < foe.max_hp, 1.0)      # đứng yên tới lúc trúng nhát Quạt, khỏi lệch hướng
			foe.set_physics_process(true)
			check(await until(func() -> bool: return foe.state == ForestEnemy.State.STUN, 1.2), "%s: đẩy bằng Quạt thật vào thì choáng (máu %d / %d)" % [rk.name, foe.hp, foe.max_hp])
			await secs(1.8)
	# Foxy chạm vào không mất máu
	f.get_node("Health").set("immune", false)
	foe.set_physics_process(false)
	foe.global_position.y -= 60.0
	var c := racks[1].global_position as Vector3
	put(c.x + 3.0, c.z - 1.5)
	await walk(c.x, c.z, 1.2, 0.3)
	check(hp() == 100, "Foxy chạm xương rồng không mất máu")


# ---------------------------------------------------------------- thưởng xen chướng ngại: rương Bãi xương, rương trong bão khu 4
func t_reward() -> void:
	# nền xa chỉ hiện lúc camera lùi xa (chiêu R của Quạt)
	var far := lv.get_node("Terrain_NenXa") as Node3D
	await secs(0.2)
	var shown := [far.visible]
	f.set_camera_zoom(2.0, 0.2)
	await secs(0.4)
	shown.append(far.visible)
	f.set_camera_zoom(1.0, 0.2)
	await secs(0.5)
	shown.append(far.visible)
	check(shown == [false, true, false], "nền xa ẩn, hiện khi camera lùi xa, rồi lại ẩn %s" % [shown])
	var k2 := lv.get_node("Gameplay/Khu2")
	var box := k2.get_node("Ruong_BaiXuong")
	var foes: Array = k2.get_node("Quai").get_children()
	put(163.0, 163.0)
	await secs(0.6)
	check(not box.is_locked and not box.is_open and foes.all(func(e) -> bool: return not e.is_dead()), "quái Bãi xương còn đủ: rương ở chân vách vẫn mở được")
	for e in foes:
		e.call("_die", Vector3.ZERO)
	var moved := false
	f.camera_focus_enabled = true
	for i in 150:
		await physics_frame
		moved = moved or f.is_focusing()
	check(not moved, "hạ hết quái: camera không lia đi đâu")
	f.camera_focus_enabled = false
	var g := _gems()
	var at := box.global_position as Vector3
	put(at.x - 0.4, at.z + 1.7)
	f.face_direction(Vector3(0.2, 0, -1), true)
	await secs(0.3)
	await tap("attack")
	check(await until(func() -> bool: return _gems() - g >= 14, 5.0), "mở rương được 14 Ngọc, tự bay về Foxy (+%d)" % (_gems() - g))
	# rương không thành bệ nhảy thẳng lên bậc vách (phải đi lốc)
	var high := 0.0
	for d in [Vector2(0, -1), Vector2(-0.5, -0.9), Vector2(0.5, -0.9)]:
		put(at.x, at.z, 1.3)
		await secs(0.3)
		steer(d)
		await tap("jump")
		await secs(0.3)
		await tap("dash")
		await secs(1.0)
		steer(Vector2.ZERO)
		high = maxf(high, f.global_position.y)
	check(high < 3.0, "đứng trên rương nhảy + lướt không lên được bậc vách (cao nhất %.1f m)" % high)


# ---------------------------------------------------------------- khu 4: cửa hầm ngay trên đỉnh vách, rồi hầm dài
func t_khu4() -> void:
	var k4 := lv.get_node("Gameplay/Khu4")
	var ham := lv.get_node("Gameplay/Ham_B1")
	check(k4.get_children().all(func(n: Node) -> bool: return not n.is_in_group("sand_pit")), "trước cửa hầm không có hố cát")
	# bãi kín
	var sealed := true
	for d in [Vector2(-1, 0), Vector2(-0.6, -0.8), Vector2(0.0, 1.0), Vector2(-0.6, 0.8)]:
		put(181.6, 103.4)
		steer(d)
		for k in 4:
			await tap("jump")
			await secs(0.25)
			await tap("dash")
			await secs(0.5)
		steer(Vector2.ZERO)
		if f.global_position.x < 230.0:            # chui trúng cầu thang thì xuống hầm là đúng
			sealed = sealed and f.global_position.x > 173.0 and f.global_position.y < 11.5
		await until(func() -> bool: return not f.cinematic_lock and f.is_on_floor(), 6.0)
	check(sealed, "bãi kín, chỉ ra bằng cầu thang")
	f.get_node("Health").call("heal_full")
	var stairs := k4.get_node("CauThang_Xuong") as Node3D
	check(k4.get_node_or_null("DaiBao_4") == null, "trước cửa hầm không có bão")
	var land := lv.get_node("Gameplay/Khu3/ChoDap_Bac2") as Node3D
	put(land.global_position.x, land.global_position.z)
	await secs(0.5)
	var t0 := Engine.get_physics_frames()
	await walk(stairs.global_position.x, stairs.global_position.z + 1.0, 3, 0.3)
	steer(Vector2(0, -1))
	check(await until(func() -> bool: return f.global_position.x > 230.0, 3.0), "đáp lên đỉnh vách là đi thẳng vào hầm, %.1f giây" % ((Engine.get_physics_frames() - t0) / float(Engine.physics_ticks_per_second)))
	steer(Vector2.ZERO)
	await until(func() -> bool: return not f.cinematic_lock, 2.0)
	await secs(0.3)
	steer(Vector2(0, -1))
	check(await until(func() -> bool: return f.global_position.x < 230.0, 3.0), "đi ngược cầu thang thì lên lại mặt đất")
	steer(Vector2.ZERO)
	await until(func() -> bool: return not f.cinematic_lock, 2.0)
	await secs(0.3)
	check(f.is_on_floor() and Vector2(f.global_position.x - stairs.global_position.x, f.global_position.z - stairs.global_position.z).length() < 3.0, "đứng ngay trước miệng cầu thang")

	# --- hầm dài: đầu hầm quái thường, cuối hầm tinh anh
	var mobs: Array = ham.get_node("Quai").get_children()
	var e = ham.get_node("Quai/TinhAnh")
	check(mobs.size() == 6 and mobs.filter(func(m) -> bool: return m.has_method("is_exposed")).size() == 1 and e.display_name == "Thú đội sọ", "hầm có 5 quái thường, chỉ con cuối là tinh anh")
	for m in mobs:
		m.set_physics_process(false)
	var rest := Vector3(352.0, 0, 78.6)
	check(mobs.all(func(m) -> bool: return m.global_position.distance_to(rest) > 14.0), "phòng nghỉ không có quái trong 14 m")
	f.get_node("Health").set("immune", true)
	var hit := func(m, w: StringName, at: Vector3, side: Vector3, far: float) -> void:
		f.switch_weapon(w)
		m.set_physics_process(false)                 # đứng yên tới lúc Foxy đáp đất và vung
		m.global_position = at
		m.velocity = Vector3.ZERO
		m._knock = Vector3.ZERO                     # hết đà của cú đẩy trước
		f.global_position = at + side * far + Vector3.UP * 0.1
		f.velocity = Vector3.ZERO
		await secs(0.2)
		await until(func() -> bool: return f.is_on_floor(), 1.0)
		await secs(0.05)
		f.face_direction(-side, true)
		if m.state != ForestEnemy.State.STUN:
			m._set_state(ForestEnemy.State.IDLE)     # bỏ đòn đang dở của lượt trước
		m._attack_cd = 3.0                          # không tự lao đi đúng lúc bị quạt
		m.set_physics_process(true)
		await tap("attack")
		await secs(0.7)
	# phòng 1: con đầu đứng thẳng hàng với cột, quạt từ lối vào là trúng cột
	var first = mobs[0]
	var at0: Vector3 = first.home                # chỗ đặt trong map; lúc này nó đã đi lang thang, mỗi lượt chạy một khác
	var tries := 0
	var slam1 := false
	while tries < 3 and not slam1:
		tries += 1
		first.hp = first.max_hp
		first._wall_dmg_ms = -100000
		first._steady_t = 0.0
		await hit.call(first, &"Fan", at0, Vector3(-1, 0, 0), 1.6)
		slam1 = await until(func() -> bool: return first.state == ForestEnemy.State.STUN and first.hp < first.max_hp - 10.0, 0.4)
	check(slam1, "phòng 1: quạt từ lối vào, con đầu văng trúng cột và choáng (nhát thứ %d)" % tries)
	# đang choáng thì ghì đất: quạt vẫn ăn sát thương nhưng không đẩy; hết choáng lại đẩy được
	await until(func() -> bool: return first._knock.length() < 0.2, 1.0)
	first.hp = first.max_hp
	first._react_stun(3.0)
	var stay: Vector3 = first.global_position
	f.global_position = stay + Vector3(0, 0.1, 1.5)
	f.velocity = Vector3.ZERO
	await secs(0.3)
	f.face_direction(Vector3(0, 0, -1), true)
	await tap("attack")
	await secs(0.6)
	check(first.is_braced() and first.hp < first.max_hp and first.global_position.distance_to(stay) < 0.4, "bọ hung đang choáng: quạt mất máu mà không văng (xê dịch %.2f m)" % first.global_position.distance_to(stay))
	await until(func() -> bool: return first.state != ForestEnemy.State.STUN, 4.0)
	stay = first.global_position
	first.set_physics_process(false)
	await secs(0.3)
	first.set_physics_process(true)
	first.weapon_react(&"fan_push", Vector3(-17.0, 0, 0))
	check(first.is_steady() and first._slam_t <= 0.0, "vừa tỉnh choáng thì đứng vững, quạt không hất văng")
	first._steady_t = 0.0
	stay = first.global_position
	first.weapon_react(&"fan_push", Vector3(-17.0, 0, 0))
	await secs(0.5)
	check(first.global_position.distance_to(stay) > 1.5, "hết choáng thì quạt lại đẩy được (%.1f m)" % first.global_position.distance_to(stay))
	for m in mobs:
		if m != e:
			m.set_physics_process(false)
			m.global_position.y -= 60.0
	var lid := ham.get_node("Ruong") as Node3D
	lid.call("open")
	check(not lid.is_open and lid.is_locked, "chưa hạ tinh anh thì rương cuối hầm không mở được")
	# Foxy đứng góc nào trong phòng nó cũng bắn, và không giật tới giật lui
	f.get_node("Health").set("immune", true)
	e.set_physics_process(true)
	for spot: Vector3 in [Vector3(345.0, 0.05, 95.8), Vector3(345.0, 0.05, 107.2), Vector3(362.0, 0.05, 95.8), Vector3(362.0, 0.05, 107.2), Vector3(362.4, 0.05, 105.2), Vector3(352.6, 0.05, 93.0)]:
		e.global_position = e.home
		e.velocity = Vector3.ZERO
		e._set_state(ForestEnemy.State.CHASE)
		e._attack_cd = 0.8
		var turns := 0
		var last := Vector3.ZERO
		var shot_t := 0.0
		while shot_t < 5.0 and not (e.state == ForestEnemy.State.ATTACK and e._fired):
			f.global_position = spot
			f.velocity = Vector3.ZERO
			await physics_frame
			shot_t += 1.0 / 60.0
			var go: Vector3 = e.velocity * Vector3(1, 0, 1)
			if go.length() > 0.5:
				turns += int(last.length() > 0.5 and go.normalized().dot(last.normalized()) < -0.2)
				last = go
		check(shot_t < 4.0 and turns == 0, "Foxy ở (%.0f; %.0f): Thú đội sọ bắn sau %.1f s, đổi chiều %d lần" % [spot.x, spot.z, shot_t, turns])
		await secs(1.8)
	e.global_position = e.home
	e.velocity = Vector3.ZERO
	e._set_state(ForestEnemy.State.IDLE)
	e.set_physics_process(false)
	# phòng cuối: luật của Thú đội sọ – vũ khí nào cũng bị giáp chặn, không gì đẩy được nó, quạt phản khối cát mới lộ điểm yếu, lộ rồi thì vũ khí nào cũng ăn
	var mid := Vector3(352.6, 0.05, 100.6)
	var blocked := true
	for w: StringName in [&"Sword", &"Gun", &"Hammer"]:
		e._clink_t = -1.0
		await hit.call(e, w, mid, Vector3(0, 0, -1), 2.0)
		blocked = blocked and e._clink_t > 0.0 and e.hp == e.max_hp and not e.is_exposed()
	check(blocked, "tinh anh: Kiếm, Súng, Búa đều bị giáp chặn (máu %.0f)" % e.hp)
	await hit.call(e, &"Fan", mid, Vector3(0, 0, 1), 2.0)
	check(e.global_position.distance_to(mid) < 0.15 and e.hp == e.max_hp and not e.is_exposed(), "quạt thường: đứng nguyên chỗ (xê dịch %.2f m), không choáng, không mất máu" % e.global_position.distance_to(mid))
	e._attack_cd = 9.0
	e.global_position = mid
	for k: StringName in [&"fan_push", &"fan_pull", &"hammer", &"hammer_launch", &"hammer_slam", &"launch"]:
		e.weapon_react(k, Vector3(0, 8, 17.0), 1.5)
		f.apply_enemy_displacement(e, Vector3(0, 6, 17.0), 1.0, k)
		await secs(0.1)
	e.apply_stun(2.0)
	e._react_stun(2.0)
	await secs(0.2)
	check(e.global_position.distance_to(mid) < 0.15 and not e.is_exposed() and e.state != ForestEnemy.State.STUN, "Quạt, lốc, Búa đều không xô được nó, không làm nó choáng (xê dịch %.2f m)" % e.global_position.distance_to(mid))
	check(lv.get_node("Props/Ham_B1").get_children().filter(func(n) -> bool: return String(n.name).begins_with("CotTap")).is_empty(), "phòng cuối không còn ba cột")
	var clear := lv.get_node("Props/Ham_B1").get_children() + [lid]
	check(clear.all(func(n) -> bool: return Vector2(n.global_position.x - e.home.x, n.global_position.z - e.home.z).length() > 6.0), "quanh chỗ con thú đứng 6 m không có vật nào")
	var ate := []
	for w: StringName in [&"Sword", &"Gun", &"Hammer", &"Fan"]:
		await until(func() -> bool: return not e.is_exposed(), 6.0)
		e.set_physics_process(true)
		e.global_position = mid
		e._open_up()
		e.hp = e.max_hp
		await secs(0.3)                             # hit() giữ nó đứng yên nên giờ choáng không chạy: chờ giáp bật ra xong đã
		await hit.call(e, w, mid, Vector3(0, 0, -1), 2.0)
		ate.append(int(e.max_hp - e.hp))
	check(ate.all(func(n) -> bool: return n == 1), "lộ điểm yếu rồi thì một nhát Kiếm, Súng, Búa hay Quạt đều mất đúng một ô %s" % [ate])
	# ba vạch máu: mỗi lần choáng chỉ mất một vạch, vỡ vạch là khép giáp sớm
	await until(func() -> bool: return not e.is_exposed(), 6.0)
	e.global_position = mid
	e.hp = e.max_hp
	e._open_up()
	await secs(0.3)
	e.take_hit(9999.0, Vector3(0, 0, 1))
	var one_bar: float = e.max_hp / 3.0
	check(is_equal_approx(e.hp, one_bar * 2.0) and e.hit_feel() == &"block", "một lần choáng, đòn mạnh cỡ nào cũng chỉ mất một ô (còn %.0f)" % e.hp)
	e.take_hit(50.0, Vector3(0, 0, 1))
	check(is_equal_approx(e.hp, one_bar * 2.0), "vỡ vạch rồi thì giáp lại chặn")
	check(await until(func() -> bool: return not e.is_exposed(), 1.4), "vỡ vạch là khép giáp ngay, không chờ hết 4,5 giây")
	# vỡ vạch xong thì về giữa phòng, bắn liền phát kế
	e.hp = e.max_hp
	e.global_position = Vector3(349.6, 0.05, 99.0)
	e.velocity = Vector3.ZERO
	put(353.0, 104.4)
	e._open_up()
	await secs(0.3)
	e.take_hit(9999.0, Vector3(-1, 0, 0))
	await until(func() -> bool: return not e.is_exposed(), 1.4)
	e._fired = false
	var home_shot := await until(func() -> bool: return e._fired, 6.0)
	check(home_shot and e.global_position.distance_to(e.home) < 1.6, "mất một ô thì nó về giữa phòng bắn tiếp (cách giữa phòng %.1f m)" % e.global_position.distance_to(e.home))
	e.hp = e.max_hp
	e.global_position = mid
	e._open_up()
	e.weapon_react(&"fan_push", Vector3(0, 0, 17.0))
	await secs(0.5)
	check(e.global_position.distance_to(mid) < 0.4, "tinh anh đang choáng cũng ghì đất (xê dịch %.2f m)" % e.global_position.distance_to(mid))
	await secs(2.7)
	check(e.is_exposed(), "bung giáp 3,2 giây rồi vẫn còn đánh được")
	e.sand_back(Vector3(0, 0, 1))
	check(await until(func() -> bool: return not e.is_exposed(), 1.7), "đang bung giáp thì không cộng dồn choáng, hết 4,5 giây là khép giáp")
	# bị đánh dồn dập (mỗi nhát đứng hình một chút) thì giáp vẫn mở đúng tới lúc hết choáng
	e._open_up()
	var synced := true
	while e.is_exposed():
		e._freeze = 0.06
		await secs(0.12)
		synced = synced and (not e.is_exposed() or absf(e.anim.current_animation_position - e._state_time) < 0.1)
	check(synced, "giáp mở khớp với lúc ăn sát thương kể cả khi bị đánh liên tục")
	e.hp = e.max_hp
	var h0: float = e.hp
	await hit.call(e, &"Sword", mid, Vector3(0, 0, -1), 2.0)
	check(e.hp == h0, "khép giáp rồi thì lại chặn")
	# gầm cát: khối cát cuốn Foxy vào vật là choáng; né ngang, núp sau cột, quạt ngược lại đều được
	f.get_node("Health").set("immune", false)
	var roar := func(from: Vector3, at: Vector3, how: String) -> void:
		await until(func() -> bool: return not e.is_exposed() and e.shot.mode == 0, 5.0)
		f.switch_weapon(&"Fan")
		f.get_node("Health").call("heal_full")
		f.get_node("Health").set("_invuln", 0.0)
		e.hp = e.max_hp
		e._set_state(ForestEnemy.State.CHASE)
		e._attack_cd = 0.0
		e._fired = false
		e._knock = Vector3.ZERO
		e.global_position = from
		f.global_position = at
		f.velocity = Vector3.ZERO
		var d := at - from
		e._facing = atan2(d.x, d.z)
		e._target_facing = e._facing
		f.face_direction(-d, true)
		await until(func() -> bool: return e.state == ForestEnemy.State.WINDUP, 3.0)
		if how == "bấm":
			for k in 34:
				await tap("attack")
				await secs(0.06)
		await until(func() -> bool: return e._fired, 3.0)
		if how == "né":
			steer(Vector2(1, 0))
			await tap("dash")
		elif how == "quạt":
			await until(func() -> bool: return e.shot.global_position.distance_to(f.global_position) < 4.2, 1.0)
			await tap("attack")
		await secs(1.0)
		await until(func() -> bool: return e.shot.mode != 2, 1.0)
		steer(Vector2.ZERO)
	var n0: int = e.shot.slams
	await roar.call(Vector3(355.0, 0.05, 100.4), Vector3(348.6, 0.1, 100.4), "")
	check(e.shot.slams == n0 + 1 and hp() == 86 and f.global_position.x < 345.5, "gầm cát: cuốn Foxy đập vách, mất 14 (máu %d, tới x %.1f)" % [hp(), f.global_position.x])
	check(await until(func() -> bool: return f.fsm.current_state.name == "Idle", 1.5) and f.get_node_or_null("StunStars") == null, "choáng ngắn rồi điều khiển lại được, không sót sao choáng")
	await roar.call(Vector3(352.6, 0.05, 103.0), Vector3(352.6, 0.1, 96.8), "")
	check(e.shot.slams == n0 + 1 and hp() == 94, "sau lưng trống thì chỉ bị đẩy lùi, mất 6 (máu %d)" % hp())
	await roar.call(Vector3(352.6, 0.05, 103.0), Vector3(352.6, 0.1, 96.8), "né")
	check(hp() == 100, "lướt ngang thì thoát")
	var at_shot := Vector3(352.6, 0.05, 102.8)
	await roar.call(at_shot, Vector3(352.6, 0.1, 96.4), "quạt")
	check(e.is_exposed() and hp() == 100 and e.hp == e.max_hp, "quạt phản: khối cát làm chính nó choáng, bung giáp (máu nó %.0f, Foxy %d)" % [e.hp, hp()])
	check(e.global_position.distance_to(at_shot) < 0.3, "ăn khối cát phản vẫn đứng nguyên chỗ (xê dịch %.2f m)" % e.global_position.distance_to(at_shot))
	check(root.find_children("*", "Label", true, false).any(func(l) -> bool: return l.text == "CHOÁNG!"), "hiện chữ CHOÁNG!")
	await roar.call(Vector3(352.6, 0.05, 101.6), Vector3(352.6, 0.1, 98.2), "quạt")
	check(hp() == 100 and e.is_exposed() and e.shot.slams == n0 + 1, "đứng gần 3,4 m, thấy bắn mới quạt vẫn kịp phản (máu %d)" % hp())
	await roar.call(Vector3(347.6, 0.05, 101.4), Vector3(355.4, 0.1, 101.4), "quạt")
	check(e.is_exposed() and hp() == 100, "phản được từ mọi hướng, sau lưng nó không cần có vật")
	await until(func() -> bool: return e.shot.mode == 0 and not e.is_exposed(), 6.0)
	await roar.call(at_shot, Vector3(352.6, 0.1, 95.6), "bấm")
	check(not e.is_exposed() and hp() == 100 and e.hp == e.max_hp, "bấm quạt liên tục: cát vỡ trước mặt, không mất máu, không làm nó choáng")
	await until(func() -> bool: return e.shot.mode == 0, 3.0)
	f.get_node("Health").set("immune", true)
	# hạ gục: diễn xong thì biến mất, không để lại vật chắn
	e.global_position = mid
	e._set_state(ForestEnemy.State.CHASE)
	e._open_up()
	e.hp = 1.0
	await secs(0.3)
	await hit.call(e, &"Sword", mid, Vector3(0, 0, -1), 2.0)
	check(e.state == ForestEnemy.State.DEAD and e.collision_layer == 0, "hạ được tinh anh")
	var eid: int = e.get_instance_id()
	f.camera_focus_enabled = true
	var pan := false
	for i in 90:
		await physics_frame
		pan = pan or f.is_focusing()
	f.camera_focus_enabled = false
	check(not lid.is_locked and not lid.is_open and not pan, "hạ tinh anh xong thì rương mở được ngay, camera không lia")
	check(await until(func() -> bool: return not is_instance_id_valid(eid), 6.0), "xác chìm vào cát rồi biến mất")
	f.get_node("Health").set("immune", false)
	f.get_node("Health").call("heal_full")
	# --- đi hết hầm
	f.global_position = Vector3(297.0, 0.1, 100.6)
	await secs(0.4)
	var through := true
	for w in [[308.5, 101.0], [320.0, 100.8], [324.0, 96.0], [324.0, 87.0], [324.2, 81.0]]:
		through = await walk(w[0], w[1], 4, 0.8) and through
	check(through, "sảnh → phòng 1 → hành lang → phòng cột")
	check(await walk(314.0, 79.0, 4, 0.8) and await walk(309.2, 79.4, 3, 0.6), "nhánh phụ vào ngách có rương")
	f.face_direction(Vector3(-1, 0, 0), true)
	await fan()
	check(await until(func() -> bool: return ham.get_node("Ruong_NgachPhu").is_open, 1.5), "mở được rương ngách")
	through = true
	for w in [[322.6, 78.0], [330.0, 77.4], [341.0, 78.4], [346.6, 78.6]]:
		through = await walk(w[0], w[1], 5, 0.8) and through
	check(through, "phòng cột → phòng nghỉ")
	f.get_node("Health").call("damage", 40, f.global_position + Vector3(1, 0, 0))
	await secs(1.2)
	var h1 := hp()
	through = await walk(348.2, 80.4, 3, 0.7) and await walk(351.0, 81.9, 3, 0.7) and await walk(354.6, 80.8, 3, 0.7)
	steer(Vector2(0, -1))
	await until(func() -> bool: return hp() > h1, 0.6)
	steer(Vector2.ZERO)
	check(through and hp() > h1, "phòng nghỉ có bình máu (%d → %d)" % [h1, hp()])
	check(lv.respawn_position.distance_to(rest) < 6.0, "phòng nghỉ có điểm hồi sinh, ngay trước tinh anh")
	f.get_node("Health").call("heal_full")
	through = true
	for w in [[352.6, 83.6], [352.6, 92.0], [352.4, 97.4], [352.4, 102.6]]:
		through = await walk(w[0], w[1], 5, 0.8) and through
	check(through, "phòng nghỉ → hành lang → phòng cuối")
	var up := ham.get_node("Loc") as Node3D
	var box := ham.get_node("Ruong")
	var g0 := _gems()
	check(not up._vortex.visible and up.global_position.distance_to(box.global_position) > 3.0, "chưa mở rương thì chưa có trụ cát, rương đứng bên cạnh")
	check(await walk(box.global_position.x - 1.9, box.global_position.z, 4, 0.5), "tới rương cuối hầm")
	f.face_direction(Vector3(1, 0, 0), true)
	await fan()
	check(await until(func() -> bool: return box.is_open and _gems() >= g0 + 12, 5.0), "mở rương thưởng, +%d Ngọc" % (_gems() - g0))
	await until(func() -> bool: return up.is_on, 5.0)
	await secs(0.6)
	steer(Vector2(up.global_position.x - f.global_position.x, up.global_position.z - f.global_position.z).normalized())
	await until(func() -> bool: return f.cinematic_lock, 3.0)
	steer(Vector2.ZERO)
	check(await until(func() -> bool: return f.global_position.x < 230.0, 7.0) and await until(func() -> bool: return f.is_on_floor() and not f.cinematic_lock, 4.0) and f.global_position.y > 11.5, "lốc đưa thẳng lên gờ trên (cao %.1f)" % f.global_position.y)
	await secs(0.8)
	check(lv.respawn_position.distance_to(f.global_position) < 6.0 and hp() == 100, "có điểm hồi sinh ngay chỗ lên")
	check(await walk(93.8, 80.0, 3, 0.8), "đi được tới đường lát khu 5")


# ---------------------------------------------------------------- khu 5: bão chặn trên thì đi bên dưới
## Chạy tới mép bậc đang đứng rồi nhảy sang `to`. `early` = nhảy sớm bao nhiêu mét trước mép; `hold` = giữ nút nhảy bao lâu
func _leap(from: Vector3, r_from: float, to: Vector3, early: float, hold: float) -> bool:
	var flat := func(a: Vector3) -> Vector2: return Vector2(a.x, a.z)
	var dir: Vector2 = (flat.call(to) - flat.call(from)).normalized()
	var held := -1.0
	for i in 200:
		var here: Vector2 = flat.call(f.global_position)
		if f.cinematic_lock or f.global_position.y < 9.5:
			break
		if held < 0.0 and (here - flat.call(from)).dot(dir) > r_from - early:
			held = 0.0
			Input.action_press("jump")
		elif held >= 0.0:
			held += 1.0 / 60.0
			if held > hold:
				Input.action_release("jump")
			if held > 0.2 and f.is_on_floor():
				break
		var left: Vector2 = flat.call(to) - here
		steer(left.normalized() if left.length() > 0.5 else Vector2.ZERO)
		await physics_frame
	Input.action_release("jump")
	steer(Vector2.ZERO)
	await secs(0.12)
	return f.is_on_floor() and absf(f.global_position.y - to.y) < 0.5 and Vector2(f.global_position.x - to.x, f.global_position.z - to.z).length() < 4.0


## Khu 5: nhảy qua các cột đá trên vực bão (chữ C, 6 bậc chính + 2 bậc phụ có rương), rồi xuống giếng
func t_khu5() -> void:
	no_foes()
	var k := lv.get_node("Gameplay/Khu5")
	var gorge := k.get_node("VucBao")
	k.get_node("BacCuoiSap").enabled = false   # bậc cuối đổ: thử riêng ở khu5b
	var steps := k.get_node("BacNhay").get_children()
	var health: Node = f.get_node("Health")
	health.call("heal_full")
	var main := steps.filter(func(q: Node) -> bool: return not q.small)
	var side := steps.filter(func(q: Node) -> bool: return q.small)
	check(main.size() == 6 and side.size() == 2, "6 bậc chính, 2 bậc phụ")
	check(side.all(func(q: Node) -> bool: return q.radius() < main[0].radius() * 0.7), "bậc phụ nhỏ hơn hẳn bậc chính (%.1f và %.1f so với %.1f m)" % [side[0].radius(), side[1].radius(), main[0].radius()])
	check(k.find_children("*", "CharacterBody3D", true, false).is_empty(), "khu 5 không có quái")
	# hình chữ C mở về bên phải: vào từ đuôi dưới, vòng sang trái, lên phía bắc, ra ở đầu trên rồi nhảy sang phải
	var at := main.map(func(q: Node3D) -> Vector3: return q.global_position)
	var start := Vector3(100.4, 12.0, 82.9)
	var goal := Vector3(103.4, 12.0, 52.6)
	check(at[0].x > at[1].x and at[3].x < at[1].x and at[3].x < at[4].x and at[4].x < at[5].x and at[5].x < goal.x, "chữ C lệch: từ đuôi dưới sang trái, rồi vòng lại sang phải")
	check(side.all(func(q: Node3D) -> bool: return q.global_position.x < at.map(func(v: Vector3) -> float: return v.x).min() - 3.0), "bậc rương nằm phía ngoài các bậc chính")
	check(absf(at[0].z - start.z) < 1.5 and start.x - at[0].x > 8.0, "cú đầu nhảy ngang từ bãi đáp sang trái")
	check(range(5).all(func(i: int) -> bool: return at[i + 1].z < at[i].z), "rồi đi từ dưới lên trên")
	# cao thấp, nghiêng nhẹ như bị bão xô
	var tops := main.map(func(q: Node3D) -> float: return q.global_position.y)
	var lean := steps.map(func(q: Node3D) -> float: return rad_to_deg(q.global_basis.y.angle_to(Vector3.UP)))
	check(tops.max() - tops.min() > 0.5 and tops.max() - tops.min() < 1.0, "bậc cao bậc thấp, chênh %.2f m" % (tops.max() - tops.min()))
	check(lean.filter(func(v: float) -> bool: return v > 4.0).size() in [3, 4, 5] and lean.max() < 10.0, "vài bậc nghiêng nhẹ (độ): %s" % [lean.map(func(v: float) -> int: return roundi(v))])
	var slid := 0.0
	for q: Node3D in steps:
		put(q.global_position.x, q.global_position.z, q.global_position.y)
		await secs(0.35)
		var rest: Vector3 = f.global_position
		await secs(0.5)
		slid = maxf(slid, rest.distance_to(f.global_position))
	check(slid < 0.05, "đứng yên trên bậc nghiêng không bị trượt (%.2f m)" % slid)
	# va chạm bám đúng mép đá: chỗ nào có đá thì đứng được, ngoài mép thì không
	var off := []
	for q: StepPillar in main + side:
		var line: PackedVector2Array = (q.get_child(0) as MeshInstance3D).mesh.get_meta(&"outline")
		for v in line:
			for e: Array in [[0.93, true], [1.12, false]]:
				var p := q.to_global(Vector3(v.x * q.wide, 0, v.y * q.wide).rotated(Vector3.UP, deg_to_rad(q.turn)) * float(e[0]))
				var ray := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.8, p + Vector3.DOWN * 0.5, 1)
				if f.get_world_3d().direct_space_state.intersect_ray(ray).is_empty() == e[1]:
					off.append([q.name, v, e[0]])
	check(off.size() <= 6, "mặt đứng khớp với mép đá (lệch %d chỗ) %s" % [off.size(), off.slice(0, 3)])
	check(k.get_node("VaiDay").find_children("*", "CollisionObject3D", true, false).is_empty(), "vải rách, dây thừng chỉ là hình, không vướng người")
	# khoảng trống giữa các bậc (mép tới mép)
	var gaps := []
	for i in 5:
		gaps.append((at[i] as Vector3).distance_to(at[i + 1]) - main[i].radius() - main[i + 1].radius())
	check(gaps.all(func(g: float) -> bool: return g > 3.6 and g < 5.6), "khe giữa các bậc chính %s m" % [gaps.map(func(g: float) -> float: return snappedf(g, 0.1))])
	# nhảy cả tuyến: đúng mép, nhảy sớm, bấm nhả nhanh; cầm Kiếm và cầm Quạt
	for mode in [["đúng mép", 0.3, 0.6, &"Sword"], ["nhảy sớm 1,5 m", 1.5, 0.6, &"Sword"], ["cầm Quạt", 0.6, 0.6, &"Fan"]]:
		f.switch_weapon(mode[3])
		put(103.6, 83.4)
		await secs(0.4)
		await walk(start.x, start.z, 3.0)
		var miss := []
		var t0 := Engine.get_physics_frames()
		var from := start
		var rf := 3.3
		var way := at + [goal]
		for i in way.size():
			if not await _leap(from, rf, way[i], mode[1], mode[2]):
				miss.append(i + 1)
				await until(func() -> bool: return not f.cinematic_lock and not lv.is_respawning, 6.0)
				put(way[i].x, way[i].z, way[i].y)
				await secs(0.3)
			from = way[i]
			rf = main[mini(i, 5)].radius()
		check(miss.is_empty(), "%s: qua hết 6 bậc rồi tới bờ bên kia, %.0f giây (hụt: %s)" % [mode[0], (Engine.get_physics_frames() - t0) / 60.0, miss])
	check(hp() == 100, "nhảy cả tuyến không mất máu")
	# nhánh phụ phía ngoài: bậc 2 → phụ 1 → phụ 2 → khu đất có rương, rồi nhảy ngược lại đúng hai bậc đó về bậc 2
	f.switch_weapon(&"Sword")
	var box := k.get_node("Ruong_KhuDat")
	var b0: Vector3 = side[0].global_position
	var b1: Vector3 = side[1].global_position
	var bank := Vector3(68.0, 12.0, 63.8)
	put(at[1].x, at[1].z, at[1].y)
	await secs(0.3)
	var ok1 := await _leap(at[1], main[1].radius(), b0, 0.4, 0.6)
	var ok2 := await _leap(b0, side[0].radius(), b1, 0.4, 0.6)
	check(ok1 and ok2, "nhảy được sang hai bậc phụ")
	check(await _leap(b1, side[1].radius(), bank, 0.4, 0.6), "từ bậc phụ nhảy được sang khu đất có rương")
	check(side.all(func(q: Node3D) -> bool: return q.global_position.distance_to(box.global_position) > 7.0), "hai bậc nhỏ trống, rương nằm trên khu đất")
	var g0 := _gems()
	await walk(box.global_position.x + 0.6, box.global_position.z + 1.5, 3.0, 0.3)
	f.face_direction(box.global_position - f.global_position)
	for i in 4:
		if not box.is_open:
			await tap("attack")
			await secs(0.7)
	await secs(2.5)
	check(box.is_open and _gems() >= g0 + 6, "mở được rương trên khu đất (+%d Ngọc)" % (_gems() - g0))
	await walk(bank.x, bank.z, 3.0, 0.3)
	var ok3 := await _leap(bank, 3.6, b1, 0.3, 0.6)
	var ok4 := await _leap(b1, side[1].radius(), b0, 0.4, 0.6)
	check(ok3 and ok4 and await _leap(b0, side[0].radius(), at[1], 0.4, 0.6), "nhảy ngược hai bậc nhỏ về tuyến chính (bậc 2)")
	# rơi xuống bão
	put(103.6, 83.4)
	await secs(0.5)
	var n0: int = gorge.falls
	put(95.0, 66.0, 12.0)
	var low := INF
	var drift := 0.0
	for i in 60 * 5:
		await physics_frame
		low = minf(low, f.global_position.y)
		if gorge.falls > n0 and f.cinematic_lock and f.global_position.y < 10.0:
			drift = maxf(drift, f.global_position.z - 66.0)
		if gorge.falls > n0 and not f.cinematic_lock and not lv.is_respawning and f.is_on_floor():
			break
	check(gorge.falls == n0 + 1 and low > 3.0, "rơi xuống vực thì bị bão cuốn đi")
	check(drift > 2.0, "bão cuốn Foxy về phía nam (%.1f m)" % drift)
	check(f.global_position.distance_to(lv.respawn_position) < 3.0 and f.global_position.z > 80.0, "về lại trụ hồi sinh ở bãi đáp")
	check(hp() == 100 and f.visual_root.rotation.x == 0.0, "không mất máu, đứng thẳng lại")
	# vách đá giữa bãi đáp và bờ có giếng: cầm Quạt chạy + lướt + nhảy cũng không vượt được
	f.switch_weapon(&"Fan")
	var near_goal := INF
	for x in [99.0, 103.0, 107.0, 111.0]:
		await until(func() -> bool: return not f.cinematic_lock and not lv.is_respawning, 6.0)
		put(x, 80.0, 12.0)
		await secs(0.1)
		steer(Vector2(0, -1))
		for i in 150:
			if i % 20 == 0:
				tap("dash")
			if i % 45 == 10:
				tap("jump")
			await physics_frame
			if f.global_position.y > 11.0:
				near_goal = minf(near_goal, f.global_position.z)
		steer(Vector2.ZERO)
	check(near_goal > 64.0, "không đi tắt qua vách đá được (lên bắc xa nhất z %.1f, bờ có giếng ở z 59)" % near_goal)
	f.switch_weapon(&"Sword")
	# quanh phía đất liền của bãi đáp và bờ có giếng: đất liền, không có khe tụt xuống đáy vực
	var deep := []
	for e: Array in [[Vector2(107.0, 83.4), Vector2(10.0, 7.6)], [Vector2(109.5, 52.6), Vector2(9.0, 6.4)], [Vector2(66.4, 63.0), Vector2(6.2, 4.8)]]:
		for i in 90:
			for m in [0.9, 1.0, 1.08, 1.16, 1.25, 1.4]:
				var p: Vector2 = e[0] + Vector2.from_angle(TAU * i / 90.0) * e[1] * m
				if (p.x > 104.0 or p.x < 69.0) and p.y < 92.0 and p.distance_to(Vector2(111.5, 52.6)) > 4.0 and ForestTerrain.height_any(p.x, p.y) < 11.4:
					deep.append(p.round())
	check(deep.is_empty(), "không có hố / khe quanh ba bãi %s" % [deep.slice(0, 6)])
	# mép vực và hai bờ: chạy + lướt + nhảy mọi hướng không lọt ra ngoài
	var out := 0
	for c: Vector2 in [Vector2(104.0, 84.0), Vector2(at[1].x, at[1].z), Vector2(at[4].x, at[4].z), Vector2(104.0, 53.6), Vector2(66.0, 63.0)]:
		for i in 6:
			await until(func() -> bool: return not f.cinematic_lock and not lv.is_respawning, 6.0)
			put(c.x, c.y, 12.7)
			await secs(0.05)
			var d := Vector2.from_angle(TAU * i / 6.0 + 0.2)
			await _storm_walk(d, 1.3, Vector3(d.x, 0, d.y), true)
			var q := Vector2(f.global_position.x, f.global_position.z)
			if q.x < 200.0 and (q.x < 57.0 or q.x > 124.0 or q.y < 20.0 or q.y > 103.0 or f.global_position.y < 3.0):
				out += 1
				print("    lọt: ", f.global_position)
	check(out == 0, "không lọt ra ngoài vách vực")


func t_khu5b() -> void:
	no_foes()
	var k := lv.get_node("Gameplay/Khu5")
	var health: Node = f.get_node("Health")
	health.call("heal_full")
	# nhảy từ bậc cuối sang bờ: lưu ngay khi chạm đất, rồi bậc cuối đổ sập; không khóa điều khiển, không đụng camera
	var fall := k.get_node("BacCuoiSap")
	var last: Node3D = k.get_node("BacNhay/Bac_6")
	var cam: Camera3D = f.get_viewport().get_camera_3d()
	var zoom: float = f.get_camera_zoom()
	var spot: Vector3 = last.global_position
	put(last.global_position.x, last.global_position.z, last.global_position.y)
	await secs(0.8)
	check(not fall.done and last.visible, "đứng trên bậc cuối thì bậc chưa đổ")
	check(await _leap(last.global_position, last.radius(), Vector3(103.0, 12.0, 52.6), 0.3, 0.6), "nhảy được từ bậc cuối sang bờ")
	await secs(0.1)
	check(fall.done and lv.respawn_position.distance_to(f.global_position) < 6.0, "vừa chạm bờ là lưu điểm hồi sinh")
	var moved := false
	var t1 := 0.0
	while last.visible and t1 < 4.0:
		await physics_frame
		t1 += 1.0 / Engine.physics_ticks_per_second
		moved = moved or f.cinematic_lock or f.get_viewport().get_camera_3d() != cam or absf(f.get_camera_zoom() - zoom) > 0.001
	check(t1 < 3.0 and last.process_mode == Node.PROCESS_MODE_DISABLED, "bậc cuối đổ sập xuống bão (%.1f giây)" % t1)
	check(not moved, "không khóa điều khiển, không zoom / lia camera")
	await secs(1.2)
	var left := 0
	for m: MeshInstance3D in lv.find_children("*", "MeshInstance3D", true, false):
		var g := m.global_position - spot
		if m.is_visible_in_tree() and m.mesh and "remake_kit" in m.mesh.resource_path and Vector2(g.x, g.z).length() < 3.5 and g.y > -7.0:
			left += 1
	check(left == 0, "bậc cuối rơi mất hẳn, không còn tảng đá nào nhô lên (%d)" % left)
	check(f.is_on_floor() and hp() == 100, "Foxy đứng yên trên bờ, không mất máu")
	put(102.8, 52.6)
	await secs(0.4)
	var p0: Vector3 = f.global_position
	await secs(0.6)
	check(p0.distance_to(f.global_position) < 0.1, "đứng cạnh giếng: không bị kéo")
	await walk(107.5, 52.6, 2.0, 0.4)
	tap("jump")
	steer(Vector2(1, 0))
	await secs(0.42)
	steer(Vector2.ZERO)
	var t := 0.0
	while f.global_position.x < 200.0 and t < 5.0:
		await physics_frame
		t += 1.0 / 60.0
	check(f.global_position.x > 280.0, "nhảy vào giếng ở bờ bên kia là rơi xuống")
	check(await until(func() -> bool: return f.is_on_floor() and not f.cinematic_lock, 4.0), "chạm đất ở khu phố, điều khiển lại được")
	check(not k.has_node("Ngoc/Ngoc_5"), "nhặt được viên Ngọc trên miệng giếng")
	check(hp() == 100, "nhảy xuống giếng không mất máu")
	await secs(1.0)
	check(lv.respawn_position.distance_to(f.global_position) < 9.0, "điểm hồi sinh chuyển xuống khu phố")
	check(lv.get_node("Environment/Underground").underground, "không khí tối bật")


# ---------------------------------------------------------------- khu hầm cuối: đi trên mái nhà
func _pb() -> Node:
	return lv.get_node("Gameplay/PhoNgam_B")


func _roof(n: String) -> Node:
	return _pb().get_node("MaiNha/" + n)


func _on(r: Node) -> bool:
	return f.is_on_floor() and r.holds(f.global_position, 0.4) and absf(f.global_position.y - r.global_position.y) < 0.5


## Chạy lấy đà từ chỗ đang đứng rồi nhảy sang `to`; `edge` = còn cách tâm mái đích bao xa (m) thì bật nhảy
func _hop(to: Vector3, edge: float) -> void:
	var t := 0.0
	var up := false
	while t < 2.6:
		var d := Vector2(to.x - f.global_position.x, to.z - f.global_position.z)
		if f.cinematic_lock:
			break
		if not up and d.length() < edge:
			up = true
			Input.action_press("jump")
			t = 0.0
		if up and t > 0.55:
			Input.action_release("jump")
			if f.is_on_floor():
				break
		steer(d.normalized() if d.length() > 0.5 else Vector2.ZERO)
		await physics_frame
		t += 1.0 / 60.0
	Input.action_release("jump")
	steer(Vector2.ZERO)
	await secs(0.1)


func _back_up() -> void:
	await until(func() -> bool: return not f.cinematic_lock and not lv.is_respawning and f.is_on_floor(), 6.0)
	await secs(0.2)


## Bố cục + một lượt đi hết khu: nhảy mái, canh sóng, trụ cát, mái gỗ, ba hang, mái đền, rương, trụ cát ra
func t_mai() -> void:
	var pb := _pb()
	var foes: Array = pb.get_node("Quai").get_children()
	check(foes.size() == 5 and pb.get_node("Arena_MaiDen").find_children("*", "CharacterBody3D", true, false).size() == 6, "5 quái rải rác + 6 quái ở mái đền")
	check((foes + pb.get_node("Arena_MaiDen").find_children("*", "CharacterBody3D", true, false)).all(func(e: Node) -> bool: var p := String(e.get_script().resource_path); return p.contains("scarab") or p.contains("viper")), "chỉ Bọ hung và Rắn cát")
	for e: Node in foes:
		e.set_physics_process(false)
		e.global_position.y -= 60.0
	f.get_node("Health").call("heal_full")
	var s1: Node = pb.get_node("CatTran_1")
	var s2: Node = pb.get_node("CatTran_2")
	# mỗi chặng: [từ mái, tới, bật nhảy khi còn cách (m), làn sóng phải canh]
	var y := 2.6
	put(286.0, 21.4, y)
	await secs(0.4)
	check(_on(_roof("Mai_1")) and lv.respawn_position.distance_to(f.global_position) < 6.0, "đứng trên mái đầu tiên, đã có điểm hồi sinh")
	var t0 := Engine.get_physics_frames()
	var falls := []
	var go := func(n: String, from: Vector2, to: Vector3, edge: float, ok: Callable) -> void:
		for i in 3:
			await walk(from.x, from.y, 3.0, 0.35)
			await _hop(to, edge)
			if ok.call():
				return
			falls.append(n)
			await _back_up()
			put(from.x, from.y, y)
			await secs(0.3)
		check(false, "không qua được chặng " + n)
	var cave := func(x0: float, x1: float) -> Callable: return func() -> bool: return f.is_on_floor() and f.global_position.x > x0 and f.global_position.x < x1 and f.global_position.y > 2.0
	await go.call("1→3", Vector2(286.4, 22.0), Vector3(297.0, 0, 24.6), 8.4, func() -> bool: return _on(_roof("Mai_3")))
	await go.call("3→hang 1", Vector2(297.0, 24.4), Vector3(309.4, 0, 23.6), 8.0, cave.call(305.5, 320.5))
	check(await walk(312.6, 27.4, 4.0, 0.8) and await walk(317.0, 25.6, 4.0, 0.8), "hang 1 đi bộ xuyên qua được")
	check(lv.respawn_position.x > 308.0 and lv.respawn_position.x < 318.0, "hang 1 là điểm hồi sinh")
	await go.call("hang 1→4", Vector2(315.4, 26.2), Vector3(326.4, 0, 24.8), 6.8, func() -> bool: return _on(_roof("Mai_4")))
	# dòng cát đầu: đứng cách mép, chờ cát vừa qua rồi nhảy
	await walk(328.0, 24.4, 3.0, 0.4)
	check(await until(func() -> bool: return s1.pours > 0, 6.0), "cát trên vách đổ xuống khi Foxy tới gần")
	await until(func() -> bool: var h: float = s1.next_hit(0, 24.0); return h > 2.0, 8.0)
	await go.call("4→5 (cát đổ)", Vector2(327.4, 24.6), Vector3(337.8, 0, 23.4), 7.6, func() -> bool: return _on(_roof("Mai_5")))
	await walk(339.6, 21.6, 3.0, 0.4)
	await _hop(Vector3(340.4, 0, 16.0), 3.7)
	check(await until(func() -> bool: return _on(_roof("MaiCao_1")) and not f.cinematic_lock, 4.0), "nhảy sang trụ cát giữa hai nhà: được đưa lên mái cao")
	y = 6.9
	await go.call("mái cao→mái gỗ", Vector2(344.4, 9.6), Vector3(346.8, 0, 17.6), 6.4, func() -> bool: return _on(_roof("MaiGo_1")))
	y = 6.9
	await _hop(Vector3(355.0, 0, 18.2), 6.9)
	await until(func() -> bool: return f.is_on_floor(), 1.5)
	check(cave.call(350.5, 367.0).call(), "từ mái gỗ nhảy xuống hang 2 (%s)" % f.global_position)
	y = 2.6
	check(await walk(358.8, 22.6, 4.0, 0.8) and await walk(364.0, 20.8, 4.0, 0.8), "hang 2 đi bộ xuyên qua được")
	check(lv.respawn_position.x > 355.0 and lv.respawn_position.x < 366.0, "hang 2 là điểm hồi sinh")
	await go.call("hang 2→6", Vector2(362.0, 21.2), Vector3(372.6, 0, 22.4), 7.6, func() -> bool: return _on(_roof("Mai_6")))
	var lane := [[Vector2(372.8, 23.4), Vector3(382.6, 0, 23.2), "Mai_7"], [Vector2(381.4, 23.0), Vector3(390.8, 0, 21.0), "MaiGo_2"], [Vector2(389.8, 21.0), Vector3(399.6, 0, 22.0), ""]]
	for i in 3:
		if i < 2:
			await walk((lane[i][0] as Vector2).x, (lane[i][0] as Vector2).y, 3.0, 0.4)
		await until(func() -> bool: return s2.next_hit(i, 21.5) > (1.5 if i < 2 else 1.0), 6.0 if i < 2 else 0.9)
		var ok: Callable = (func() -> bool: return _on(_roof(lane[i][2]))) if i < 2 else cave.call(396.0, 414.5)
		await go.call("dòng cát %d" % (i + 1), lane[i][0], lane[i][1], 7.7, ok)
	check(await walk(404.0, 27.0, 4.0, 0.8) and await walk(410.2, 24.4, 4.0, 0.8), "hang 3 đi bộ xuyên qua được")
	check(lv.respawn_position.x > 399.0 and lv.respawn_position.x < 412.0, "hang 3 là điểm hồi sinh")
	await go.call("hang 3→mái đền", Vector2(408.4, 25.0), Vector3(421.0, 0, 21.0), 9.4, func() -> bool: return _on(_roof("MaiDen")))
	check(falls.size() <= 3, "đi hết khu trong %.0f giây, hụt %d lần %s" % [(Engine.get_physics_frames() - t0) / 60.0, falls.size(), falls])
	check(hp() == 100, "rơi xuống cát không mất máu")
	await t_maiden_fight()


func t_maiden_fight() -> void:
	var pb := _pb()
	var arena := pb.get_node("Arena_MaiDen")
	var box := pb.get_node("Ruong")
	var stairs = pb.get_node("CauThang_Len")
	f.get_node("Health").set("immune", true)
	put(425.6, 21.4, 2.6)
	check(await until(func() -> bool: return arena.running, 3.0), "lên mái đền thì đợt 1 bắt đầu")
	put(431.6, 14.6, 2.6)
	await fan()
	await secs(0.8)
	check(not box.is_open, "đang đánh thì chưa mở được rương")
	for w in 2:
		await until(func() -> bool: return _alive(arena).size() == 3, 7.0)
		check(_alive(arena).size() == 3, "đợt %d đủ 3 quái" % (w + 1))
		for e in _alive(arena):
			e.call("_die", Vector3.ZERO)
	check(await until(func() -> bool: return arena.is_on, 4.0), "hạ hết hai đợt")
	var fz: float = stairs.global_position.z
	put(427.0, fz + 3.0, 2.6)
	await secs(0.2)
	await walk(427.0, fz - 2.4, 1.6, 0.3)
	check(f.global_position.x > 400.0 and f.global_position.z > fz - 0.4, "chưa mở rương: cát lấp cầu thang, chưa lên được")
	var g0 := _gems()
	put(431.6, 15.0, 2.6)
	f.face_direction(box.global_position - f.global_position)
	for i in 4:
		if not box.is_open:
			await fan()
			await secs(0.7)
	check(box.is_open, "mở được rương")
	check(await until(func() -> bool: return stairs._plug.disabled, 8.0), "mở rương xong cát rút, lộ cầu thang")
	await secs(0.6)
	check(_gems() - g0 >= 8, "nhận Ngọc (%d)" % (_gems() - g0))
	await walk(427.0, fz + 2.4, 3.0, 0.3)
	await walk(427.0, fz - 3.2, 2.0, 0.2)
	check(await until(func() -> bool: return f.global_position.x < 240.0 and f.is_on_floor() and not f.cinematic_lock, 6.0), "đi lên cầu thang thì ra mặt đất, đầu đường vào sân Nhân Sư")
	await secs(0.5)
	var down := pb.get_node("CauThang_Xuong") as Node3D
	check(f.is_on_floor() and f.global_position.distance_to(down.global_position) < 3.5, "  đứng ngay trước miệng cầu thang (%.1f; %.1f)" % [f.global_position.x, f.global_position.z])
	await walk(down.global_position.x, down.global_position.z - 4.0, 2.0, 0.2)
	check(await until(func() -> bool: return f.global_position.x > 400.0 and not f.cinematic_lock, 4.0), "  đi ngược xuống thì về lại mái đền")


## Luật: cát lún, cát đổ, mái gỗ, quái trên mái, nhánh phụ, không lọt ra ngoài
func t_mai2() -> void:
	var pb := _pb()
	var sea: Node = pb.get_node("BienCat")
	var foes: Array = pb.get_node("Quai").get_children()
	f.get_node("Health").call("heal_full")
	# quái trên mái tự đi không rơi, quạt một nhát ra phía mép thì rơi và tính là hạ
	var m3 := _roof("Mai_3")
	var e: Node = foes[0]
	put(286.0, 21.4, 2.6)
	await secs(5.0)
	check(is_instance_valid(e) and not e.is_dead() and m3.holds(e.global_position, 0.1), "Foxy đứng mái bên kia: quái không tự lao xuống cát")
	f.get_node("Health").set("immune", true)
	for q: Array in [[foes[2], 342.4, 10.4, 6.9, "MaiCao_1"], [foes[4], 372.4, 23.4, 2.6, "Mai_6"]]:
		put(q[1], q[2], q[3])
		await secs(7.0)
		check(is_instance_valid(q[0]) and not q[0].is_dead() and _roof(q[4]).holds(q[0].global_position, 0.3), "%s lao đòn nhiều lần mà không tự rơi" % q[0].name)
	put(297.0, 25.0, 2.6)
	await secs(0.2)
	var fell := func() -> bool: return not is_instance_valid(e) or e.is_dead() or e.has_meta(&"sand_eaten")
	for i in 3:                      # con bọ đang chạy: trượt thì đặt lại rồi quạt lại
		if fell.call():
			break
		put(297.0, 25.0, 2.6)
		await secs(0.45)             # đứng hẳn trên mái rồi mới vung: bấm lúc đang tiếp đất thì cú vung bị bỏ qua
		e.global_position = Vector3(299.6, 2.7, 25.2)
		f.face_direction(Vector3(1, 0, 0), true)
		await fan()
		await until(fell, 1.8)
	check(fell.call() and sea.eaten >= 1, "quạt quái văng khỏi mái: cát nuốt, tính là hạ")
	f.get_node("Health").set("immune", false)
	for q: Node in foes.slice(1):
		q.set_physics_process(false)
		q.global_position.y -= 60.0
	# rơi xuống cát
	put(292.0, 20.0, 1.0)
	check(await until(func() -> bool: return sea.falls == 1, 2.0), "rơi xuống cát là chìm")
	await _back_up()
	check(f.global_position.distance_to(lv.respawn_position) < 3.0 and hp() == 100, "về trụ hồi sinh, không mất máu")
	# đứng mép mái sát dòng cát: an toàn; đang nhảy qua lúc cát tới: bị cuốn xuống
	var s1: Node = pb.get_node("CatTran_1")
	for p: Vector3 in [Vector3(330.4, 2.6, 24.4), Vector3(335.4, 2.6, 23.0)]:
		put(p.x, p.z, p.y)
		var n0: int = s1.pours
		await until(func() -> bool: return s1.pours >= n0 + 2, 10.0)
		await secs(1.4)
	check(sea.falls == 1, "đứng sát mép mái hai bên dòng cát: không sao")
	put(328.0, 24.4, 2.6)
	await secs(0.3)
	await until(func() -> bool: var h: float = s1.next_hit(0, 24.0); return h > 0.30 and h < 0.36, 8.0)
	put(332.8, 24.0, 4.4)
	f.velocity = Vector3(4, 6, 0)
	check(await until(func() -> bool: return sea.falls == 2, 1.0), "đang nhảy qua mà cát tới: bị cuốn xuống")
	await _back_up()
	check(hp() == 100, "bị cát cuốn cũng không mất máu")
	# độ khó vừa phải: lúc nào cũng có báo trước, phần lớn thời gian nhảy qua được, nhưng nhảy bừa thì có lúc dính
	for s: Node in [s1, pb.get_node("CatTran_2")]:
		check(s.WARN >= 1.2, "%s: cát dày lên trước khi đổ %.1f giây" % [s.name, s.WARN])
		for i in s.lanes.size():
			var hit := 0
			for k in 100:                                 # nhảy lúc bất kỳ: ở trong khe từ 0,3 tới 0,7 giây sau khi bật
				s._t = 20.0 + s.period * k / 100.0
				s._t += 0.3
				var h2: float = s.next_hit(i, 22.0)          # từ lúc vào khe
				if h2 <= 0.4:
					hit += 1
			check(hit >= 12 and hit <= 30, "%s dòng %d: nhảy bừa dính %d%%" % [s.name, i + 1, hit])
	# mái gỗ: đứng bao lâu cũng không sập
	var c := _roof("MaiGo_2")
	var c0: Transform3D = c.global_transform
	var hull: CollisionShape3D = c.get_children().filter(func(n: Node) -> bool: return n is CollisionShape3D)[0]
	var house: Node3D = c.get_node("Nha")
	put(390.8, 20.8, 2.6)
	await secs(4.0)
	check(_on(c) and c.global_transform.is_equal_approx(c0) and house.position == Vector3.ZERO and house.visible and not hull.disabled,
			"mái gỗ đứng cố định, không rung, không sập (Foxy %s)" % f.global_position)
	# nhảy từ trên cao xuống: không mất máu
	f.get_node("Health").call("heal_full")
	for top: float in [9.9, 11.4, 14.6]:       # đỉnh cú nhảy từ mái cao xuống mái thấp · từ đỉnh vách khu 3 · rơi thẳng 12 m
		put(338.4, 23.0, top)
		await secs(0.2)
		await until(func() -> bool: return f.is_on_floor(), 4.0)
		await secs(0.3)
		check(_on(_roof("Mai_5")) and hp() == 100, "rơi %.1f m xuống mái: không mất máu (%d)" % [top - 2.6, hp()])
	# trụ cát giữa hai nhà: đứng ở mép mái cạnh đó thì không bị kéo
	var tw: Node = pb.get_node("Loc_1")
	put(339.8, 19.6, 2.6)
	await secs(1.0)
	check(not f.cinematic_lock and _on(_roof("Mai_5")), "đứng cạnh trụ cát: không bị kéo đi")
	check(tw.global_position.y + tw.height > 6.9 + 3.0, "trụ cát cao hơn hẳn mái cao")
	# hai nhánh phụ
	for q: Array in [["RuongPhu_1", Vector3(327.2, 2.6, 24.4), Vector3(328.0, 0, 34.4), 6.9, "MaiPhu"], ["RuongPhu_2", Vector3.ZERO, Vector3.ZERO, 0.0, "MaiCao_2"]]:
		var box: Node3D = pb.get_node(q[0])
		if q[3] > 0.0:
			put(q[1].x, q[1].z, 2.6)
			await secs(0.2)
			await _hop(q[2], q[3])
		else:
			put(372.4, 22.6, 2.6)
			await secs(0.2)
			await walk(371.6, 19.8, 3.0, 0.4)
			await _hop(Vector3(371.6, 0, 14.3), 3.7)
			await until(func() -> bool: return _on(_roof(q[4])) and not f.cinematic_lock, 4.0)
		check(_on(_roof(q[4])), "tới được mái có %s" % q[0])
		var g0 := _gems()
		f.face_direction(box.global_position - f.global_position)
		await walk(box.global_position.x + 0.2, box.global_position.z + (1.5 if q[3] == 0.0 else -1.5), 2.0, 0.3)
		f.face_direction(box.global_position - f.global_position, true)
		for i in 4:
			if not box.is_open:
				await fan()
				await secs(0.6)
		await until(func() -> bool: return _gems() - g0 >= 4, 3.0)
		check(box.is_open and _gems() - g0 == 4, "mở %s được 4 Ngọc (%d)" % [q[0], _gems() - g0])
	await walk(374.2, 9.2, 2.0, 0.4)
	await _hop(Vector3(375.0, 0, 22.0), 13.4)
	await until(func() -> bool: return f.is_on_floor(), 2.0)
	check(_on(_roof("Mai_6")), "từ mái cao nhảy trở lại tuyến chính (%s)" % f.global_position)
	# không nhảy tắt từ mái 5 sang hang 2 (kể cả lướt), không trèo lên vách
	for w in [&"Sword", &"Fan"]:
		f.switch_weapon(w)
		put(337.0, 22.6, 2.6)
		await secs(0.3)
		Input.action_press("right")
		await until(func() -> bool: return f.global_position.x > 340.9, 1.5)
		Input.action_press("jump")
		await secs(0.34)
		await tap("dash")
		await secs(1.1)
		Input.action_release("jump")
		steer(Vector2.ZERO)
		var reached: bool = f.global_position.x > 343.0 and f.is_on_floor() and f.global_position.y > 2.8
		check(not reached, "cầm %s: không nhảy tắt được sang mái gỗ / hang 2 (tới x %.1f, cao %.1f)" % [w, f.global_position.x, f.global_position.y])
		await _back_up()
	var out := 0
	for q: Vector3 in [Vector3(283, 2.6, 18), Vector3(296, 2.6, 12), Vector3(312.6, 2.6, 27), Vector3(343, 6.9, 8), Vector3(359, 2.6, 22.6), Vector3(328, 2.6, 35.4), Vector3(372, 6.9, 8), Vector3(404, 2.6, 27), Vector3(434, 2.6, 13), Vector3(427, 2.6, 27.6)]:
		for i in 4:
			put(q.x, q.z, q.y)
			await secs(0.05)
			steer(Vector2.from_angle(TAU * i / 4.0 + 0.4))
			await secs(0.35)
			tap("jump")
			await secs(0.9)
			steer(Vector2.ZERO)
			if f.global_position.y < -2.6 and not f.cinematic_lock or f.global_position.x < 272.0 or f.global_position.x > 446.0 or f.global_position.z < -2.0 or f.global_position.z > 43.0:
				out += 1
				print("    lọt: ", q, " → ", f.global_position)
			await until(func() -> bool: return not f.cinematic_lock and not lv.is_respawning, 4.0)
	check(out == 0, "không lọt ra ngoài hầm")


# ---------------------------------------------------------------- hướng dẫn dừng game: con quái đầu, Destina dạy quạt vào vật cản
func _guide_open() -> bool:
	return root.get_node("DialogueManager").call("is_guiding")


func _press(ev: InputEvent) -> void:
	for down in [true, false]:
		var e := ev.duplicate()
		e.pressed = down
		Input.parse_input_event(e)
		await secs(0.05)


func _click() -> void:
	var m := InputEventMouseButton.new()
	m.button_index = MOUSE_BUTTON_LEFT
	m.position = Vector2(600, 400)
	m.global_position = m.position
	await _press(m)


func t_guide() -> void:
	var dm := root.get_node("DialogueManager")
	root.size = Vector2i(1152, 648)          # headless mặc định cửa sổ vuông → khung hình hẹp hơn thật
	for k in ["pages", "touch", "pages2", "touch2"]:
		var said := str(dm.lines["desert.guide_fan_pair" if k.ends_with("2") else "desert.guide_fan_wall"][k.trim_suffix("2")][0][1]).replace("{attack}", "chuột trái")
		said = RegEx.create_from_string("\\[[^\\]]*\\]").sub(said, "", true)
		check(said.split(" ", false).size() <= 8, "câu hướng dẫn tối đa 8 chữ: %s" % said)
	# ở đâu lúc làn cát quét tới cũng bị cuốn về cùng một chỗ giữa bãi, con quái đầu trồi đúng một chỗ, không lặn đi đâu nữa
	# [tên, x, z, vũ khí, giữ phím hướng] – "bão" = vào bão thật rồi bị thổi ra
	var spots: Array[Vector3] = []
	for c in [["bão", 0.0, 0.0, &"Fan", Vector2.ZERO], ["mép bão phía nam, giữ phím phải, cầm Kiếm", 41.0, 173.0, &"Sword", Vector2.RIGHT],
			["mép bão phía bắc, giữ phím trái", 41.0, 163.0, &"Fan", Vector2.LEFT], ["trong bãi, phía tây", 17.0, 171.0, &"Fan", Vector2.UP], ["Esc", 40.0, 167.5, &"Fan", Vector2.ZERO]]:
		await _fresh()
		f.get_node("Health").set("immune", true)
		var arena := lv.get_node("Gameplay/Khu1/Arena_K1")
		var amb := lv.get_node("Gameplay/Khu1/GioLatCat")
		var stand := amb.global_position + Vector3(amb.land.x, 0, amb.land.y) as Vector3
		if c[0] == "bão":
			await _into_storm()
		else:
			put(c[1], c[2])
			await secs(0.2)
			amb.trigger()
		f.switch_weapon(c[3])
		steer(c[4])
		check(await until(func() -> bool: return Vector2(f.global_position.x - stand.x, f.global_position.z - stand.z).length() < 0.3, 1.6), "%s: làn cát cuốn Foxy về giữa bãi" % c[0])
		check(absf(f.global_position.y) < 1.3 and f.global_position.distance_to(lv.get_node("Gameplay/Khu1/Go_1").global_position) > 2.0, "  không chui vào gò đá")
		# giữ phím hướng suốt: từ lúc bị hất tới lúc popup hiện không nhúc nhích được, quái trồi xong gần như cùng lúc Foxy đáp
		var land_at := f.global_position as Vector3
		var free := 0
		var wait := 0.0
		check(_alive(arena).is_empty(), "%s: vừa về tới nơi thì quái chưa trồi" % c[0])
		while not _guide_open() and wait < 3.0:
			free += int(not f.cinematic_lock)
			await physics_frame
			wait += 1.0 / 60.0
		check(_guide_open() and wait > 1.0 and wait < 2.0, "%s: hướng dẫn mở %.2f s sau khi về tới nơi" % [c[0], wait])
		check(free == 0 and f.global_position.distance_to(land_at) < 0.45, "  trong lúc chờ không di chuyển được")
		if not _guide_open():
			continue
		steer(Vector2.ZERO)
		var foe = amb._lesson_foe
		var sp = dm.get("_spirit")
		check(paused and _alive(arena).size() == 3 and sp != null and str(sp.model_script).contains("destina"), "  game dừng, đủ ba con quái, Destina hiện ra")
		check(f.current_weapon == &"Fan", "  tự đổi sang Quạt")
		var d := f.global_position.distance_to(foe.global_position) as float
		spots.append(foe.global_position)
		check(f.global_position.distance_to(stand) < 0.6 and foe.global_position.distance_to(spots[0]) < 0.1, "  Foxy đứng yên chỗ đáp, con quái trồi đúng một chỗ")
		check(d < 5.0 and amb._mark != null, "  Foxy cách %.1f m, có vùng sáng" % d)
		var hp0 := foe.hp as float
		await secs(1.0)
		check(foe.hp == hp0 and _guide_open(), "  chưa bấm thì mọi thứ đứng yên")
		if c[0] == "Esc":
			var k := InputEventKey.new()
			k.keycode = KEY_ESCAPE
			k.physical_keycode = KEY_ESCAPE
			await _press(k)
			check(not _guide_open() and not paused and not foe.is_braced(), "  Esc: chơi tiếp, không tự ra đòn")
			await secs(0.6)
			check(not _guide_open(), "  không mở lại")
			await tap("attack")
		else:
			await _click()
		check(await until(func() -> bool: return foe.is_braced(), 1.6), "  đánh thường một nhát: đập vào vật cản, choáng (máu %d / %d)" % [foe.hp, foe.max_hp])
		check(not paused, "  hết dừng")
		var by := {}
		for e in _alive(arena):
			for g in ["Go_1", "Go_2"]:
				if e != foe and e.home.distance_to(lv.get_node("Gameplay/Khu1/" + g).global_position) < 3.2:
					by[g] = true
		check(by.size() == 1 and by.has("Go_1"), "  hai con kia đứng sát gò còn lại")
		check(await until(func() -> bool: return _alive(arena).all(func(e) -> bool: return e.is_physics_processing()), 6), "  bài xong thì cả ba cùng đánh")
		await secs(0.5)
		check(not _guide_open() and not f.cinematic_lock, "  không hướng dẫn lại lần nữa, điều khiển bình thường")
		# đợt 2: hai rắn trồi sát nhau, hướng dẫn quạt con này đập vào con kia
		for e in _alive(arena):
			e.call("_die", Vector3.ZERO)
		if c[0] == "mép bão phía bắc, giữ phím trái":
			put(4.0, 167.0)                 # đứng ngoài đường: chờ quay lại mới trồi
			await secs(4.0)
			check(_alive(arena).is_empty(), "  Foxy ở ngoài bãi: hai rắn chưa ra")
			put(24.0, 170.0)
		check(await until(_guide_open, 6), "  hai rắn trồi, hướng dẫn thứ hai mở")
		var two := _alive(arena)
		if not _guide_open() or two.size() != 2:
			continue
		check(two.all(func(e) -> bool: return e.visual.is_visible_in_tree()) and two[0].global_position.distance_to(two[1].global_position) < 2.2, "  thấy rõ cả hai con, sát nhau")
		await secs(0.5)
		if c[0] == "Esc":
			var k2 := InputEventKey.new()
			k2.keycode = KEY_ESCAPE
			k2.physical_keycode = KEY_ESCAPE
			await _press(k2)
			await secs(0.3)
			await tap("attack")
		else:
			await _click()
		check(await until(func() -> bool: return two.all(func(e) -> bool: return e.is_braced()), 1.6), "  một nhát quạt: hai con đập vào nhau, cả hai choáng")
		check(await until(func() -> bool: return amb._pair_done and amb._pair.is_empty(), 2.0) and not f.cinematic_lock, "  xong bài, hai rắn đánh như thường")


# ---------------------------------------------------------------- khu 6: sân Nhân Sư trong mắt bão
func _k6() -> Node:
	return lv.get_node("Gameplay/Khu6")


## Bỏ qua sóng chào: cho Nhân Sư xuống sân luôn, vào trận
func _k6_down(e) -> void:
	if not e._sat and f.global_position.distance_to(e.home) > 25.0:      # xa quá thì nó còn ngủ
		put(196.0, 50.0)
	await until(func() -> bool: return e._sat, 2.0)
	e._greeting = true
	e._wall_land()


func _k7() -> Node:
	return lv.get_node("Gameplay/Khu7")


## Hạ hết các đợt của một bãi khu 7, kiểm số quái mỗi đợt
func _clear7(arena: Node, sizes: Array) -> void:
	var c: Vector3 = arena.global_position
	f.get_node("Health").set("immune", true)
	for w: int in sizes:
		check(await until(func() -> bool: return _alive(arena).size() == w, 5.0), "%s: đợt ra đủ %d quái (%d)" % [arena.title, w, _alive(arena).size()])
		await secs(1.0)
		check(_alive(arena).all(func(e) -> bool: return absf(e.global_position.y) < 2.0 and Vector2(e.global_position.x - c.x, e.global_position.z - c.z).length() < 19.0), "  đều đứng trong bãi")
		for e in _alive(arena):
			e.call("_die", Vector3.ZERO)
	check(await until(func() -> bool: return arena.done, 5.0), "%s: xong" % arena.title)
	f.get_node("Health").set("immune", false)


func _open7(chest: String, want: int) -> void:
	var c := _k7().get_node(chest) as Node3D
	await secs(1.6)                          # Ngọc quái rơi bay về xong đã
	var g0 := _gems()
	var to := Vector2(c.global_position.x, c.global_position.z)
	var here := Vector2(f.global_position.x, f.global_position.z)
	var near := to + (here - to).normalized() * 1.7
	check(await walk(near.x, near.y, 6.0, 0.7), "đi bộ tới được %s (%s)" % [chest, f.global_position])
	f.switch_weapon(&"Sword")
	f.face_direction(c.global_position - f.global_position, true)
	for i in 4:
		await tap("attack")
		await secs(0.5)
	check(await until(func() -> bool: return _gems() - g0 >= want, 4.0), "  mở %s được Ngọc (+%d)" % [chest, _gems() - g0])


## Khu 7: đi bộ cả chặng – bãi đầu, bãi giữa, chỗ nghỉ, sân lớn, trụ cát, thềm, cửa boss – nhặt đủ quà
func t_khu7() -> void:
	var k := _k7()
	var a1 := k.get_node("Arena_K7_Dau")
	var a2 := k.get_node("Arena_K7_Giua")
	var a3 := k.get_node("Arena_K7")
	var lift := k.get_node("Loc")
	var goal := k.get_node("CuaBoss")
	goal.auto_change_scene = false
	put(150.4, 21.0)
	await secs(0.5)
	var g0 := _gems()
	check(await walk(149.6, 12.0, 4.0, 0.8) and lv.respawn_position.distance_to(lv.get_node("Gameplay/Checkpoints/Checkpoint_7").global_position) < 4.0, "đi bộ từ khe núi vào, qua trụ hồi sinh thì tự lưu")
	await walk(148.4, 8.6, 3.0, 0.6)
	check(_gems() - g0 == 2 and not a1.running, "nhặt 2 Ngọc dẫn đường, bãi đầu chưa có quái")
	await walk(146.4, 3.6, 3.0, 0.8)
	check(await until(func() -> bool: return a1.running, 1.0), "vào bãi đầu")
	await _clear7(a1, [3])
	check(not a2.running and not a3.running, "bãi sau chưa chạy")
	await _open7("Ruong_Dau", 4)
	g0 = _gems()
	await walk(145.0, -1.4, 4.0, 0.9)
	await walk(141.8, -5.6, 4.0, 0.8)
	await walk(137.4, -13.0, 4.0, 0.8)
	check(await walk(133.6, -19.0, 4.0, 0.8) and _gems() - g0 == 2, "đường sang bãi giữa, nhặt 2 Ngọc (+%d)" % (_gems() - g0))
	await walk(130.0, -25.0, 4.0, 0.9)
	check(await until(func() -> bool: return a2.running, 1.0), "vào bãi giữa")
	await _clear7(a2, [3, 4])
	await walk(128.0, -25.0, 4.0, 0.9)
	await _open7("Ruong_Giua", 8)
	f.get_node("Health").set("hp", 50)
	await walk(128.0, -25.0, 4.0, 0.9)
	check(await walk(138.6, -23.4, 4.0, 0.4) and hp() > 50, "nhặt bình máu ở mép bãi giữa (%d máu)" % hp())
	await walk(131.8, -29.0, 4.0, 0.9)
	await walk(132.8, -36.4, 4.0, 0.8)
	check(await walk(138.0, -46.0, 5.0, 1.0) and lv.respawn_position.distance_to(lv.get_node("Gameplay/Checkpoints/Checkpoint_7b").global_position) < 4.0 and hp() == 100, "chỗ nghỉ: tự lưu, hồi đầy máu")
	check(not a3.running and get_nodes_in_group("enemy").filter(func(e) -> bool: return e is ForestEnemy and e.active and e.global_position.distance_to(f.global_position) < 22.0).is_empty(), "  quanh chỗ nghỉ không có quái")
	check(not lift.is_open, "trụ cát chưa mọc")
	await walk(141.4, -56.0, 4.0, 0.8)
	await walk(144.0, -63.6, 4.0, 0.9)
	check(await until(func() -> bool: return a3.running, 1.0), "vào sân lớn")
	await _clear7(a3, [5, 6])
	check(await until(func() -> bool: return lift.is_on, 4.0), "hạ hết: trụ cát tự mọc")
	await walk(145.0, -73.0, 5.0, 0.9)
	await walk(141.0, -77.0, 5.0, 0.8)
	await walk(139.0, -79.4, 3.0, 0.4)
	check(await until(func() -> bool: return f.global_position.y > 3.4 and f.is_on_floor() and f.global_position.z < -84.0 and not f.cinematic_lock, 6.0), "bước vào trụ cát, lên tới thềm (%s)" % f.global_position)
	check(await until(func() -> bool: return is_equal_approx(f.get_camera_zoom(), 1.45), 2.0), "trên thềm camera lùi ra")
	check(await walk(150.0, -92.0, 5.0, 0.9) and lv.respawn_position.distance_to(lv.get_node("Gameplay/Checkpoints/Checkpoint_7c").global_position) < 4.0, "qua trụ hồi sinh trên thềm thì tự lưu")
	await walk(151.0, -90.6, 4.0, 0.8)
	await walk(143.0, -91.0, 5.0, 0.9)
	await _open7("Ruong", 14)
	var hit := [0]
	goal.reached.connect(func() -> void: hit[0] += 1)
	await walk(139.0, -91.0, 4.0, 0.8)
	await walk(143.0, -94.0, 5.0, 0.6)
	await walk(143.0, -103.0, 4.0, 0.5)
	check(hit[0] == 1, "đi vào lòng cửa là sang màn boss (%s)" % f.global_position)
	check(ResourceLoader.exists(goal.target_scene_path) and goal.one_way and goal.target_portal == "SpawnPoint", "cửa trỏ đúng màn Pharaoh, một chiều")


## Khu 7: hố nuốt quái, Foxy rơi hố thì về trụ hồi sinh, chết giữa trận thì đánh tiếp đợt đang dở; vòng quanh bãi không lọt ra ngoài
func t_khu7b() -> void:
	var k := _k7()
	var arena := k.get_node("Arena_K7")
	k.get_node("CuaBoss").auto_change_scene = false
	put(140.6, -48.0)
	await secs(0.6)
	put(144.6, -63.4)
	check(await until(func() -> bool: return _alive(arena).size() == 5, 5.0), "đợt 1 ra")
	f.get_node("Health").set("immune", true)
	var e = _alive(arena)[0]
	var pit := k.get_node("Pit_K7_Tay") as Node3D
	e.global_position = pit.global_position + Vector3(3.4, 0.1, 0.0)
	e.velocity = Vector3.ZERO
	for i in 6:
		if not is_instance_valid(e) or e.is_dead():
			break
		f.apply_enemy_displacement(e, Vector3(-16, 0, 0), 0.0, "fan_push")
		await secs(0.35)
	check(await until(func() -> bool: return not is_instance_valid(e) or e.is_dead(), 3.0), "quạt Bọ hung xuống hố là hạ")
	check(arena.running and _alive(arena).size() == 4, "  tính vào số quái của đợt")
	# Foxy rơi hố
	var h0 := hp()
	put(pit.global_position.x + 0.3, pit.global_position.z)
	check(await until(func() -> bool: return f.global_position.distance_to(Vector3(142.0, 0, -45.4)) < 5.0 and not f.cinematic_lock, 8.0) and hp() == h0, "rơi hố: về trụ hồi sinh, không mất máu")
	check(await until(func() -> bool: return arena.suspended, 2.0) and _alive(arena).is_empty(), "  trận tạm dừng")
	put(144.6, -63.4)
	check(await until(func() -> bool: return _alive(arena).size() == 4, 5.0), "  vào lại thì đánh tiếp đợt dở")
	for q in _alive(arena):
		q.set_physics_process(false)
		q.global_position.y -= 60.0
	# mép vùng chơi: chạy nhảy ra mọi hướng đều bị chặn
	k.get_node("Arena_K7_Dau").set("done", true)
	k.get_node("Arena_K7_Giua").set("done", true)
	var out := 0
	for a in 12:
		var d := Vector2.from_angle(TAU * a / 12.0)
		for at: Vector2 in [Vector2(146.4, 1.0), Vector2(129.4, -27.0), Vector2(137.0, -46.6), Vector2(143.6, -66.0), Vector2(143.0, -92.0)]:
			put(at.x, at.y)
			await secs(0.15)
			steer(d)
			for t in 100:
				await physics_frame
				if t % 30 == 20:
					Input.action_press("jump")
				elif t % 30 == 29:
					Input.action_release("jump")
			steer(Vector2.ZERO)
			Input.action_release("jump")
			var p: Vector3 = f.global_position
			var e7: float = load("res://tools/desert_remake_builder.gd").edge7(Vector2(p.x, p.z))
			if e7 > 3.4 or p.y > 9.0 or p.y < -6.0:
				out += 1
				print("    lọt ra: ", at, " hướng ", d, " tới ", p, " cách mép ", e7)
	check(out == 0, "chạy nhảy ra 12 hướng từ năm chỗ: không lọt ra ngoài")
	put(139.4, -78.6)
	steer(Vector2(0, -1))
	Input.action_press("jump")
	await secs(1.2)
	Input.action_release("jump")
	steer(Vector2.ZERO)
	check(f.global_position.y < 3.0, "chưa có trụ cát thì nhảy không lên được thềm")


## Khu 7: rơi hố đúng lúc vừa hạ hết một đợt (đợt sau chưa ra), đi bộ quay lại thì trận vẫn tiếp tục
func t_khu7d() -> void:
	var arena := _k7().get_node("Arena_K7")
	var pit := _k7().get_node("Pit_K7_Dong") as Node3D
	put(140.6, -48.0)
	await secs(0.6)
	for wait: float in [0.6]:
		await walk(141.6, -57.0, 5.0, 0.8)
		await walk(144.0, -63.4, 5.0, 0.8)
		check(await until(func() -> bool: return not _alive(arena).is_empty(), 5.0), "có quái ra (đợt %d)" % (arena.wave + 1))
		f.get_node("Health").set("immune", true)
		var w0: int = arena.wave
		for e in _alive(arena):
			e.call("_die", Vector3.ZERO)
		await secs(wait)
		put(pit.global_position.x + 0.3, pit.global_position.z)
		check(await until(func() -> bool: return f.global_position.distance_to(Vector3(142.0, 0, -45.4)) < 5.0 and not f.cinematic_lock, 8.0), "  rơi hố, về trụ hồi sinh")
		await secs(0.5)
		await walk(140.0, -50.0, 5.0, 0.8)
		await walk(141.6, -57.0, 5.0, 0.8)
		await walk(144.0, -63.4, 5.0, 0.8)
		check(await until(func() -> bool: return arena.wave == w0 + 1 and not _alive(arena).is_empty(), 6.0), "  đi bộ quay lại: đợt kế ra (đợt %d, tạm dừng %s)" % [arena.wave + 1, arena.suspended])


## Khu 7: bước vào cửa thì sang màn Pharaoh thật, giữ máu
func t_khu7c() -> void:
	put(143.0, -97.0)
	await secs(0.5)
	f.get_node("Health").set("hp", 63)
	steer(Vector2(0, -1))
	var moved := await until(func() -> bool: return current_scene != null and current_scene != lv and String(current_scene.scene_file_path).ends_with("pyramid_boss_room.tscn"), 30.0)
	steer(Vector2.ZERO)
	check(moved, "bước vào cửa: sang màn boss Pharaoh")
	if not moved:
		return
	var at: Node3D = current_scene.find_child("SpawnPoint", true, false)
	f = get_first_node_in_group("player")
	check(f.global_position.distance_to(at.global_position) < 3.0, "  Foxy đứng ở chỗ bắt đầu của màn boss")
	check(absf(hp() - 63) <= 1, "  giữ nguyên máu (%d)" % hp())


## Hai tinh anh chết kiểu Bướm đêm: gục tại chỗ, sáng lên, tan thành đốm sáng rồi được gỡ hẳn
func t_chet() -> void:
	for path in ["desert_skull_beast", "desert_sand_sphinx"]:
		var e: ForestEnemy = load("res://entities/enemies/desert/%s.gd" % path).new()
		e.position = Vector3(196, ForestTerrain.height_any(196, 30), 30)
		lv.add_child(e)
		await secs(0.3)
		var gone := [0]
		e.purified.connect(func(_x) -> void: gone[0] += 1)
		var at := e.global_position
		e.call("_die", Vector3.RIGHT)
		await secs(1.5)
		check(is_instance_valid(e) and e.visual.visible and gone[0] == 0, "%s: gục, thân còn thấy lúc đang sáng lên" % path)
		await secs(1.1)
		check(is_instance_valid(e) and not e.visual.visible and gone[0] == 1 and e.global_position.distance_to(at) < 0.6, "%s: tan tại chỗ, không chạy đi" % path)
		await secs(1.6)
		check(not is_instance_valid(e), "%s: gỡ hẳn khỏi màn" % path)


## Đồ lớn trên mặt đất không cắm vào vách đá (đo bằng lưới thật: nửa trên của vật phải nằm trên mặt đất)
func t_props() -> void:
	var bad := []
	var seen := 0
	for g in ["Khu1_DoanBuon", "Khu2_BaiXuong", "Khu3_VachTang", "Khu4", "Khu6", "Khu7"]:
		for n: Node3D in lv.get_node("Props/" + g).get_children():
			for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false) + ([n] if n is MeshInstance3D else []):
				if mi.mesh == null or not mi.is_visible_in_tree() or (mi.global_transform * mi.mesh.get_aabb()).size.y < 0.9:
					continue
				var box := mi.global_transform * mi.mesh.get_aabb()
				var f := mi.mesh.get_faces()
				var up := 0
				var sunk := 0
				for i in range(0, f.size(), maxi(1, f.size() / 400)):
					var w := mi.global_transform * f[i]
					if w.y > box.position.y + box.size.y * 0.5:
						up += 1
						sunk += int(ForestTerrain.height_any(w.x, w.z) > w.y + 0.06)
				seen += 1
				if up > 0 and float(sunk) / up > 0.1:
					bad.append("%s %d%%" % [lv.get_path_to(n), 100.0 * sunk / up])
	check(seen > 40 and bad.is_empty(), "%d món đồ lớn, không món nào cắm vào vách %s" % [seen, bad])


## Luật của Nhân Sư (như Thú đội sọ, thanh máu liền) và bão vây quanh sân
func t_khu6() -> void:
	var k6 := _k6()
	var e = k6.get_node("NhanSu")
	var storm := k6.get_node("BaoVay")
	var box := k6.get_node("Ruong")
	var up: Node3D = _pb().get_node("CauThang_Xuong")
	check(up.global_position.distance_to(Vector3(216, 0, 61)) < 5.0, "miệng cầu thang mái đền ở đầu đường dẫn vào sân")
	check(e.display_name == "Nhân Sư" and e.max_hp > 100.0 and e._segs.is_empty() and e._bar_fill.visible and not e.is_in_group("boss"), "thanh máu liền trên đầu như quái thường, không phải thanh boss / ba vạch")
	var off := 0.0
	for i in 60:
		var q := Vector2.from_angle(i * 2.4) * sqrt(i / 60.0) * 10.0
		off = maxf(off, absf(ForestTerrain.height_any(196.0 + q.x, 30.0 + q.y)))
	check(off < 0.05, "mặt sân phẳng (lệch nhiều nhất %.3f m)" % off)
	put(196.0, 51.0)
	await secs(1.0)
	check(e.state in [ForestEnemy.State.IDLE, ForestEnemy.State.PATROL], "đứng ở chỗ hồi sinh: Nhân Sư chưa đánh")
	check(e._wall == 4 and e.global_position.y > 5.0 and e._hurt_area.collision_layer == 0, "  nó chờ sẵn trên tường bắc")
	await _k6_down(e)
	# bão: chạy ra hướng nào cũng bị thổi về sân, không mất máu
	e.set_physics_process(false)
	e.global_position.y -= 60.0
	for deg: float in [0.0, 180.0, 200.0, 250.0, 290.0, 340.0, 125.0]:      # tránh hướng có cột đá
		var d := Vector2.from_angle(deg_to_rad(deg))
		put(196.0 + d.x * 8.5, 30.0 + d.y * 7.0)
		await secs(0.2)
		steer(d)
		var far := 0.0
		for i in 60 * 5:
			await physics_frame
			far = maxf(far, storm.eye_out(f.global_position))
			if storm.blowing:
				break
		steer(Vector2.ZERO)
		var back := await until(func() -> bool: return not storm.blowing and storm.eye_out(f.global_position) < 0.5, 3.0)
		check(back and far < 8.0 and hp() == 100, "hướng %d°: vào bão sâu %.1f m rồi bị thổi về sân (máu %d)" % [deg, far, hp()])
	e.global_position = e.home
	# thân không giáp: đánh lúc nào cũng mất máu, nhưng không gì đẩy được
	f.get_node("Health").set("immune", true)
	for w: StringName in [&"Sword", &"Fan", &"Hammer"]:
		put(e.home.x, e.home.z + 2.6)
		f.switch_weapon(w)
		await secs(0.4)
		f.face_direction(Vector3(0, 0, -1), true)
		e.hp = e.max_hp
		e.set_physics_process(true)
		e._attack_cd = 3.0
		await tap("attack")
		await secs(0.9)
		e.set_physics_process(false)
		check(e.hp < e.max_hp and not e.is_exposed() and e.global_position.distance_to(e.home) < 0.6, "cầm %s: trúng là mất máu (%d), không bị đẩy (lệch %.2f m)" % [w, e.max_hp - e.hp, e.global_position.distance_to(e.home)])
	e.hp = e.max_hp
	check(not e.weapon_react(&"hammer_slam", Vector3(10, 0, 0)) or not e.is_exposed(), "sóng chấn Búa không làm choáng")
	# Foxy đứng đâu nó cũng vồ tới, đứng yên thì trúng một lần; đáp xuống trong sân, đuối sức, bốn chân trên mặt sàn
	e.set_physics_process(true)
	for spot: Vector3 in [Vector3(187.0, 0.05, 33.0), Vector3(205.0, 0.05, 33.0), Vector3(196.0, 0.05, 38.0), Vector3(199.6, 0.05, 24.6), Vector3(196.0, 0.05, 31.6), Vector3(204.5, 0.05, 30.0)]:
		f.get_node("Health").set("immune", false)
		f.get_node("Health").call("heal_full")
		put(spot.x, spot.z)
		var p0: int = e.pounces
		var far: float = e.global_position.distance_to(spot)
		e._set_state(ForestEnemy.State.CHASE)
		e._attack_cd = 1.1
		var hurt_at := -1.0
		var out := 0.0
		var t := 0.0
		while t < 6.0 and not (e.is_exposed() and e._state_time > 0.5):
			await physics_frame
			t += 1.0 / 60.0
			out = maxf(out, Vector2(e.global_position.x - e.home.x, e.global_position.z - e.home.z).length())
			if hurt_at < 0.0 and hp() < 100:
				hurt_at = t
		var near := far < 10.5                 # xa hơn thì cú vồ chỉ thu hẹp khoảng cách
		check(e.is_exposed() and e.pounces == p0 + 1 and hp() == (86 if near else 100), "Foxy ở (%.0f; %.0f), cách %.1f m: nó vồ %s (còn %d máu, %.1f s)" % [spot.x, spot.z, far, "trúng một lần" if near else "chưa tới", hp(), t])
		check(out < 9.6 and absf(e.global_position.y) < 0.2, "  đáp trong sân (cách giữa sân nhiều nhất %.1f m)" % out)
		await until(func() -> bool: return not e.is_exposed(), 3.0)
	f.get_node("Health").set("immune", true)
	e.set_physics_process(false)
	put(box.global_position.x + 0.2, box.global_position.z + 1.6)
	await fan()
	await secs(0.5)
	box.open()
	check(not box.is_open and box.is_locked, "chưa hạ Nhân Sư thì rương chưa mở")


## Né cú vồ như người chơi: thấy nó bật lên `late` giây rồi mới chạy ngang, về phía còn rộng chỗ. Trả về đang né hay không
func _k6_dodge(e, late := 0.05) -> bool:
	if e._wall > 0 or e.state != ForestEnemy.State.ATTACK:
		return false
	var t: float = e.COIL + e._state_time
	if t < e.OFF + late or t > e.THUD:
		return false
	var side: Vector3 = e._leap_dir.cross(Vector3.UP)
	if side.dot(e.home + Vector3(0.3, 0, 3) - e._leap_to) < 0.0:
		side = -side
	steer(Vector2(side.x, side.z))
	return true


## Chơi trọn trận như người chơi: né cú vồ, nó đuối thì chém, nhảy qua sóng từ trên tường; hạ → bão tan → rương → đường ra
func t_khu6b() -> void:
	var k6 := _k6()
	var e = k6.get_node("NhanSu")
	var box := k6.get_node("Ruong")
	put(196.0, 51.0)
	f.switch_weapon(&"Sword")
	await secs(0.5)
	steer(Vector2(0, -1))                      # chạy thẳng vào sân, nhảy qua sóng chào như người chơi
	for i in 60 * 8:
		await physics_frame
		if e.all_crests().any(func(w) -> bool: return w.live and w.gap_to(f.global_position) < 3.3 and w.gap_to(f.global_position) > 0.0) and f.is_on_floor():
			Input.action_press("jump")
		elif f.velocity.y < 0.0:
			Input.action_release("jump")
		if f.global_position.z < 37.0:
			steer(Vector2.ZERO)
		if f.global_position.z < 37.0 and f.is_on_floor() and e._wall == 0:
			break
	steer(Vector2.ZERO)
	Input.action_release("jump")
	check(f.global_position.z < 37.5 and hp() == 100 and e.wall_dodged == 1 and e._wall == 0, "chạy vào sân, nhảy qua sóng chào, nó lao xuống sân; không mất máu")
	await walk(196.0, 36.0, 3.0)
	var opened := 0
	var walls := 0
	var grounds := 0
	var t := 0.0
	while is_instance_valid(e) and not e.is_dead() and t < 120.0:
		# nhảy khi sóng tới gần
		while t < 120.0 and not e.is_exposed():
			await physics_frame
			t += 1.0 / 60.0
			if not _k6_dodge(e, -0.12):
				steer(Vector2.ZERO)
			var due: bool = e.all_crests().any(func(w) -> bool: return w.live and w.gap_to(f.global_position) < 2.2 and w.gap_to(f.global_position) > 0.0)
			if due and f.is_on_floor():
				Input.action_press("jump")
			elif not f.is_on_floor() and f.velocity.y < 0.0:
				Input.action_release("jump")
		steer(Vector2.ZERO)
		Input.action_release("jump")
		opened += 1
		var up: bool = e.wall_rounds > walls        # lượt này né tia cát thổi từ trên tường
		walls = e.wall_rounds
		grounds += 0 if up else 1
		await secs(0.2)
		check(hp() == 100, "lượt %d (%s): né hết, không mất máu (né %d cú vồ + %d sóng, máu %d)" % [opened, "trên tường" if up else "dưới sân", e.dodged, e.wall_dodged, hp()])
		var h0: float = e.hp
		var on := 0.0
		while is_instance_valid(e) and not e.is_dead() and e.is_exposed() and on < 8.0:
			var to: Vector3 = (e.global_position - f.global_position) * Vector3(1, 0, 1)
			if to.length() > 2.5:
				steer(Vector2(to.x, to.z).normalized())
				await physics_frame
				on += 1.0 / 60.0
			else:
				steer(Vector2.ZERO)
				await tap("attack")
				await secs(0.1)
				on += 0.13
		steer(Vector2.ZERO)
		t += on
		if is_instance_valid(e):
			check(e.is_dead() or not e.is_exposed(), "  đuối %.1f s, mất %d máu rồi đánh tiếp" % [on, h0 - e.hp])
			if not e.is_dead():
				await walk(196.0, 34.0, 0.9)
	check(not is_instance_valid(e) or e.is_dead(), "hạ được Nhân Sư sau %d lượt, ~%.0f giây" % [opened, t])
	check(opened >= 4 and opened <= 14 and walls == 1, "không quá nhanh cũng không quá lâu, lên tường đúng một lần")
	await secs(4.5)
	check(get_nodes_in_group("sand_storm").all(func(z: Node) -> bool: return z.name != "BaoVay"), "bão tan hẳn")
	var g0 := _gems()
	put(box.global_position.x + 0.2, box.global_position.z + 1.6)
	f.face_direction(box.global_position - f.global_position, true)
	for i in 4:
		if not box.is_open:
			await fan()
			await secs(0.7)
	await until(func() -> bool: return _gems() - g0 >= 10, 3.0)
	check(box.is_open and _gems() - g0 == 10, "rương mở được, nhận 10 Ngọc (%d)" % (_gems() - g0))
	check(await _walk_all([[189.0, 29.8], [177.0, 29.4], [167.0, 27.0], [158.6, 23.6], [151.0, 21.0]]), "bão tan: đi bộ một mạch theo đường lát ra khe núi phía tây (%.0f; %.0f)" % [f.global_position.x, f.global_position.z])
	check(hp() == 100, "  không mất máu dọc đường")


## Quạt không đẩy được Nhân Sư, không bẻ được hướng vồ, đánh liên tục cũng không làm nó vồ chậm lại
func t_khu6d() -> void:
	var e = _k6().get_node("NhanSu")
	f.get_node("Health").set("immune", true)
	f.switch_weapon(&"Fan")
	put(196.0, 36.0)
	await _k6_down(e)
	for state: int in [ForestEnemy.State.CHASE, ForestEnemy.State.WINDUP, ForestEnemy.State.STUN]:
		await until(func() -> bool: return e.state == state and e._state_time >= 0.3, 9.0)
		var p0: Vector3 = e.global_position
		e.hp = e.max_hp
		put(p0.x, p0.z + 2.7, p0.y + 0.05)
		f.face_direction(Vector3(0, 0, -1), true)
		await tap("attack")
		await secs(0.3)
		check(e.global_position.distance_to(p0) < 0.45 and e.hp < e.max_hp, "quạt lúc %s: mất %d máu, không bị đẩy (lệch %.2f m)" % [ForestEnemy.State.keys()[state], e.max_hp - e.hp, e.global_position.distance_to(p0)])
	await until(func() -> bool: return e.state == ForestEnemy.State.WINDUP, 9.0)
	var t := 0.0
	while e.state == ForestEnemy.State.WINDUP and t < 3.0:
		e.hp = e.max_hp
		e.take_hit(1.0, Vector3.FORWARD)
		await physics_frame
		t += 1.0 / 60.0
	check(t < 1.0, "đánh dồn dập lúc nó rình: vẫn vồ đúng nhịp (%.2f s)" % t)
	# giữa cú bay mà máu tới mốc: đáp xuống đã rồi mới lên tường
	await until(func() -> bool: return e.state == ForestEnemy.State.ATTACK and e._state_time > 0.3, 4.0)
	e.take_hit(5000.0, Vector3.FORWARD)
	check(is_equal_approx(e.hp, e.max_hp * 0.5) and e._wall == 0, "đang bay thì tới mốc máu: chưa lên tường giữa chừng")
	check(await until(func() -> bool: return e._wall == 1, 0.6) and absf(e.global_position.y) < 0.3, "  đáp xuống rồi mới bay lên tường")


## Đi vào bão ngay sau lưng từng cột đá: gió thổi về sân không bị cột chặn lại
func t_khu6f() -> void:
	var e = _k6().get_node("NhanSu")
	var storm := _k6().get_node("BaoVay")
	e.set_physics_process(false)
	e.global_position.y -= 60.0
	var cols := lv.get_node("Props/Khu6").get_children().filter(func(n: Node) -> bool: return String(n.name).begins_with("CourtColumn") and not String(n.name).contains("Fallen") and n.global_position.distance_to(Vector3(196, 0, 29.6)) < 13.0)
	check(cols.size() == 4, "bốn cột quanh sân (%d)" % cols.size())
	for c in cols:
		var d: Vector3 = ((c.global_position - Vector3(196, 0, 30)) * Vector3(1, 0, 1)).normalized()
		for side: float in [-0.5, 0.0, 0.5]:
			var at: Vector3 = c.global_position + d * 1.7 + d.cross(Vector3.UP) * side
			put(at.x, at.z)
			await secs(0.2)
			steer(Vector2(d.x, d.z))
			await until(func() -> bool: return storm.blowing, 5.0)
			steer(Vector2.ZERO)
			var back := await until(func() -> bool: return not storm.blowing and storm.eye_out(f.global_position) < 0.5, 3.5)
			check(back and hp() == 100, "sau cột (%.0f; %.0f) lệch %.1f: gió thổi về sân (còn cách sân %.1f m)" % [c.global_position.x, c.global_position.z, side, storm.eye_out(f.global_position)])


func _walk_all(pts: Array) -> bool:
	for q: Array in pts:
		if not await walk(q[0], q[1], 5.0, 0.8):
			return false
	return true


## Đường từ chỗ lên khỏi hầm tới sân, và đường ra bị bão chặn lúc chưa hạ Nhân Sư
func t_khu6h() -> void:
	var e = _k6().get_node("NhanSu")
	var storm := _k6().get_node("BaoVay")
	var land: Vector3 = _pb().get_node("CauThang_Xuong").spot(1.6)
	var cp: Vector3 = lv.get_node("Gameplay/Checkpoints/Checkpoint_6").global_position
	put(land.x, land.z)
	await secs(0.4)
	var g0 := _gems()
	var t := 0.0
	var inside := false
	for q: Array in [[206.0, 63.0], [194.4, 61.6], [187.6, 56.4], [189.6, 50.0], [195.6, 44.8]]:
		var from: Vector3 = f.global_position
		check(await walk(q[0], q[1], 5.0, 0.8), "đi bộ theo đường lát tới (%.0f; %.0f)" % [q[0], q[1]])
		t += from.distance_to(f.global_position)
		inside = inside or storm.eye_out(f.global_position) > 0.0
	check(t > 38.0 and t < 60.0, "đoạn đường vào dài %.0f m" % t)
	check(not inside and hp() == 100, "  không vướng bão, không mất máu")
	check(_gems() - g0 == 3, "  nhặt được 3 Ngọc dọc đường (%d)" % (_gems() - g0))
	check(e.hp == e.max_hp and lv.respawn_position.distance_to(cp) < 4.0, "  qua trụ hồi sinh, nó tự lưu trước khi vào sân")
	# chưa hạ Nhân Sư: đi ra lối tây thì bị thổi về
	e.set_physics_process(false)
	e.global_position.y -= 60.0
	put(188.0, 30.0)
	await secs(0.3)
	steer(Vector2(-1, 0))
	var far := 0.0
	for i in 60 * 5:
		await physics_frame
		far = maxf(far, 188.0 - f.global_position.x)
		if storm.blowing:
			break
	steer(Vector2.ZERO)
	check(await until(func() -> bool: return not storm.blowing and storm.eye_out(f.global_position) < 0.5, 3.0) and far < 16.0 and hp() == 100, "chưa hạ Nhân Sư: đường phía tây bị bão chặn, thổi về sân (ra được %.0f m)" % far)


## Nhân Sư bay lên tường bắc lúc còn nửa máu: không bỏ lỡ được, không đánh trúng được, tia cát nhắm vào Foxy, camera thấy cả hai
func t_khu6g() -> void:
	root.size = Vector2i(1280, 720)
	var e = _k6().get_node("NhanSu")
	var perch = get_first_node_in_group("sphinx_perch")
	var cam = f.camera_pivot.get_node("Camera3D")
	var hitter = f.get_node("Health")
	e._told = true
	await _k6_down(e)
	put(195.0, 34.0)
	await secs(0.4)
	e.exposed_time = 6.0
	e._set_state(ForestEnemy.State.CHASE)
	e._open_up()
	await secs(0.3)
	hitter.set("hp", 100)
	e.take_hit(5000.0, Vector3.FORWARD)
	check(is_equal_approx(e.hp, e.max_hp * 0.5) and e.on_wall(), "đánh mạnh mấy cũng dừng ở nửa máu (%d), nó bay lên tường" % int(e.hp))
	var h0: float = e.hp
	check(await until(func() -> bool: return e._wall == 2, 3.0), "  đứng trên tường")
	check(e.global_position.distance_to(perch.global_position) < 0.2 and e.global_position.y > 5.0, "  đúng bệ giữa tường, cao %.1f m" % e.global_position.y)
	e.take_hit(200.0, Vector3.FORWARD)
	check(e.hp == h0 and e._hurt_area.collision_layer == 0 and not e.is_in_group("enemy"), "  miễn sát thương, vũ khí không nhắm vào")
	await secs(0.35)
	var seen := {}
	var holes := 0
	var at_time := {}
	var spots := [Vector2(195, 34), Vector2(189, 27), Vector2(203, 31)]
	var in_view := true
	var lost := ""
	var last := -1
	while e._wall == 2:
		if e._wall_i != last:                  # mỗi lần thổi đứng một chỗ khác
			last = e._wall_i
		for w in e._wall_crests:
			if w.live and not seen.has([w, last]) and w.radius < w.start + 1.6:
				seen[[w, last]] = true
				at_time[last] = e._wall_t
				for x: float in [186.0, 191.0, 196.0, 201.0, 206.0]:
					holes += int(is_inf(w.gap_to(Vector3(x, 0.0, 30.0))))
		if e._wall_t > 0.6:
			for q: Vector3 in [e.global_position + Vector3.UP * 2.6, f.global_position]:
				var at: Vector2 = cam.unproject_position(q) / root.get_visible_rect().size
				if in_view and not Rect2(0, 0, 1, 1).has_point(at):
					in_view = false
					lost = "%s ở khung hình %s, Foxy %s" % ["Nhân Sư" if q.y > 5.0 else "Foxy", at, f.global_position]
		await physics_frame
		# sóng của lần thổi này qua hết thì sang chỗ khác
		if last > 0 and last < 3 and seen.size() == last and not e._wall_crests.any(func(w) -> bool: return w.live and w.gap_to(f.global_position) > -1.0 and w.gap_to(f.global_position) < 90.0):
			var q: Vector2 = spots[last]
			if f.global_position.distance_to(Vector3(q.x, f.global_position.y, q.y)) > 1.0:
				put(q.x, q.y)
	check(seen.size() == 3, "  thổi 3 lần, mỗi lần một sóng (đếm được %d)" % seen.size())
	var beat: float = (at_time[3] - at_time[1]) * 0.5
	check(holes == 0, "  sóng nào cũng dài hết bề ngang nền sân")
	check(seen.keys().all(func(q: Array) -> bool: return is_inf(q[0].gap_to(Vector3(214.0, 0.0, 30.0)))), "  nhưng không tràn ra ngoài vùng bão")
	check(in_view, "  camera thấy cả Nhân Sư lẫn Foxy suốt %s" % lost)
	check(hp() < 100 and hp() >= 100 - 14 * 3, "  đứng yên thì trúng (còn %d máu)" % hp())
	check(await until(func() -> bool: return e._wall == 0, 2.0) and e.global_position.distance_to(e.home) < 0.5, "  xong thì đáp xuống giữa sân")
	await physics_frame
	check(e.is_exposed() and e.exposed_time > 2.0 and e.is_in_group("enemy") and e._hurt_area.collision_layer != 0, "  thở dốc %.1f s, đánh được" % e.exposed_time)
	await secs(1.4)
	check(is_equal_approx(f.get_camera_zoom(), 1.0) and f.camera_pivot.position.length() < 0.3, "  camera về như cũ")
	check(absf(beat - 1.8) < 0.15, "các sóng cách nhau %.1f s" % beat)
	# bước sang bên không thoát được; nhảy đúng lúc thì qua – sớm muộn một chút vẫn được
	e._player = f
	e.set_physics_process(false)               # chỉ thử sóng trên tường, nó không tự đánh xen vào
	for c in [["bước sang bên", 9.0, -1.0, true], ["nhảy sát sóng", 9.0, 1.5, false], ["nhảy sớm", 9.0, 5.5, false], ["nhảy sát sóng", 9.5, 1.6, false], ["nhảy sớm", 9.5, 5.6, false]]:
		for w in e.all_crests():
			w.stop()
		put(192.0, 34.0)
		await secs(1.1)
		hitter.set("hp", 100)
		e._wall_wave(Vector3(0, 0, 1), c[1])
		var first = e._wall_crests[0]
		if c[2] < 0.0:
			steer(Vector2(1, 0))
			await secs(1.5)
			steer(Vector2.ZERO)
		else:
			await until(func() -> bool: return first.gap_to(f.global_position) < c[2], 3.0)
			Input.action_press("jump")
			await secs(0.4)
			Input.action_release("jump")
			await secs(1.0)
		check((hp() < 100) == c[3], "sóng %.1f m/s, %s: %s (còn %d máu)" % [c[1], c[0], "trúng" if c[3] else "qua được", hp()])
	e.set_physics_process(true)
	e.take_hit(9999.0, Vector3.FORWARD)
	if not e.is_dead():
		e._open_up()
		await secs(0.2)
		e.take_hit(9999.0, Vector3.FORWARD)
	check(e.is_dead() and e.wall_rounds == 1, "xuống rồi thì hạ được, không lên tường lần nữa")


## Người chơi trung bình, chỉ dùng Quạt (vũ khí cầm sẵn khi vào map): thấy nó đuối 0,35 s mới chạy vào, đánh nhát một, nó rình là lùi ra
func t_khu6e() -> void:
	await _k6_average(&"Fan", 35.0, 70.0)


## Như trên nhưng dùng Kiếm
func t_khu6i() -> void:
	await _k6_average(&"Sword", 22.0, 50.0)


func _k6_average(weapon: StringName, least: float, most: float) -> void:
	var e = _k6().get_node("NhanSu")
	f.switch_weapon(weapon)
	put(196.0, 36.0)
	await secs(0.4)
	var t := 0.0
	var opened := 0
	var seen := -1.0
	var h0: float = e.hp
	while is_instance_valid(e) and not e.is_dead() and t < 200.0:
		await physics_frame
		t += 1.0 / 60.0
		var to: Vector3 = (e.global_position - f.global_position) * Vector3(1, 0, 1)
		if e.is_exposed():
			if seen < 0.0:
				seen = t
				opened += 1
				h0 = e.hp
			if t - seen < 0.35:
				steer(Vector2.ZERO)
			elif to.length() > 2.5:
				steer(Vector2(to.x, to.z).normalized())
			else:
				steer(Vector2.ZERO)
				var k := Engine.get_physics_frames()
				await tap("attack")
				await secs(0.22)
				t += (Engine.get_physics_frames() - k) / 60.0
			continue
		if seen >= 0.0:
			seen = -1.0
			print("    lượt %d: mất %d máu, còn %d, tới giây %.0f" % [opened, h0 - e.hp, e.hp, t])
		var due: bool = e.all_crests().any(func(w) -> bool: return w.live and w.gap_to(f.global_position) < 2.2 and w.gap_to(f.global_position) > 0.0)
		if due and f.is_on_floor():
			Input.action_press("jump")
		elif f.is_on_floor() or f.velocity.y < 0.0:
			Input.action_release("jump")
		var back := Vector2(196.0 - f.global_position.x, 36.0 - f.global_position.z)
		if not _k6_dodge(e, 0.08):
			steer(back.normalized() if back.length() > 0.8 and not due else Vector2.ZERO)
	steer(Vector2.ZERO)
	Input.action_release("jump")
	check((not is_instance_valid(e) or e.is_dead()) and t > least and t < most, "%s, tay trung bình: hạ sau %d lượt, ~%.0f giây" % [weapon, opened, t])
	check(hp() >= 50, "  còn %d máu" % hp())


## Hướng dẫn sóng cát: game dừng đúng lúc sóng tới, bấm nhảy là qua luôn; chỉ nhắc một lần
func t_khu6c() -> void:
	var dm := root.get_node("DialogueManager")
	root.size = Vector2i(1152, 648)
	for id in ["desert.guide_sand_wave"]:
		for m in ["pages", "touch"]:
			var said := str(dm.lines[id][m][0][1]).replace("{jump}", "Space").replace("{attack}", "chuột trái")
			said = RegEx.create_from_string("\\[[^\\]]*\\]").sub(said, "", true)
			check(said.split(" ", false).size() <= 8, "câu hướng dẫn tối đa 8 chữ: %s" % said)
	var e = _k6().get_node("NhanSu")
	put(196.0, 50.0)
	await secs(0.5)
	check(e._wall == 4, "chưa vào sân: nó đứng yên trên tường")
	steer(Vector2(0, -1))                      # cứ thế chạy thẳng vào sân như người chơi
	f.camera_focus_enabled = true
	check(await until(func() -> bool: return f.is_focusing(), 3.0), "vừa vào sân: camera lia tới Nhân Sư")
	var cam = f.camera_pivot.get_node("Camera3D")
	var stood: float = f.global_position.z
	check(await until(func() -> bool: return e._wall_crests.any(func(w) -> bool: return w.live), 4.0), "  nó quạt sóng")
	var at: Vector2 = cam.unproject_position(e.global_position + Vector3.UP * 2.0) / root.get_visible_rect().size
	check(Rect2(0.05, 0.05, 0.9, 0.9).has_point(at) and f.cinematic_lock, "  lúc quạt camera đang nhìn nó (%.2f; %.2f), Foxy đứng chờ" % [at.x, at.y])
	check(stood < e.home.z + 12.0, "  Foxy đã vào tới mép nền sân (cách giữa sân %.1f m)" % (stood - e.home.z))
	check(await until(func() -> bool: return not f.is_focusing(), 4.0), "  camera về tới Foxy")
	check(await until(_guide_open, 0.15) and paused, "  sóng vừa tới, game dừng, hướng dẫn mở ngay")
	var gap: float = e._wall_crests.filter(func(w) -> bool: return w.live)[0].gap_to(f.global_position)
	check(gap > 1.8 and gap < 4.3, "  sóng còn cách Foxy %.1f m" % gap)
	check(f.camera_pivot.position.length() < 0.3 and not f.cinematic_lock and absf(f.global_position.z - stood) < 1.0, "  lúc hướng dẫn mở camera đã ở Foxy")
	steer(Vector2.ZERO)
	f.camera_focus_enabled = false
	check(e._greeting and e._wall == 2 and e.pounces == 0, "  sóng từ trên tường xuống, chưa có đòn nào khác")
	var sp = dm.get("_spirit")
	check(sp != null and str(sp.model_script).contains("destina"), "  Destina hiện ra")
	await secs(1.0)
	var k := InputEventKey.new()
	k.keycode = KEY_SPACE
	k.physical_keycode = KEY_SPACE
	k.pressed = true
	Input.parse_input_event(k)
	await secs(0.35)
	check(not paused and f.global_position.y > 0.6, "  bấm nhảy: chơi tiếp, Foxy nhảy lên")
	k = k.duplicate()
	k.pressed = false
	Input.parse_input_event(k)
	await secs(0.5)
	check(hp() == 100 and e.wall_dodged == 1, "  nhảy qua được sóng, không mất máu (còn %d máu)" % hp())
	check(await until(func() -> bool: return e._wall == 0, 4.0) and e.global_position.distance_to(e.home) < 1.0 and not e.is_exposed(), "  rồi nó lao xuống giữa sân, vào trận")
	check(e.is_in_group("enemy") and e._hurt_area.collision_layer != 0, "  xuống sân rồi thì đánh được")
	await secs(0.3)
	var again := false
	var t := 0.0
	while t < 11.0 and not e.is_exposed():
		if not _k6_dodge(e):
			steer(Vector2.ZERO)
		await physics_frame
		again = again or _guide_open()
		t += 1.0 / 60.0
	steer(Vector2.ZERO)
	Input.action_release("jump")
	check(not again and e.is_exposed(), "  chỉ nhắc một lần, rồi nó vồ hụt, đuối sức cho đánh")
