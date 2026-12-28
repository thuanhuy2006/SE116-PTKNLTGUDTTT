extends SceneTree
## Quái không bị khóa choáng (28/12/2026): tỉnh choáng thì đứng vững một lúc – không choáng lại, không bị ngắt đòn, Quạt chỉ xê dịch nhẹ;
## đánh xong một đòn là hết. Chạy: godot --headless --fixed-fps 60 --path . --script res://tests/stun_guard_autotest.gd

const S := ForestEnemy.State

var fails := 0
var lvl: Node3D
var p: CharacterBody3D


func check(n: String, ok: bool, info := "") -> void:
	print("CHECK ", n, " ", "PASS" if ok else "FAIL", "  ", info)
	if not ok:
		fails += 1


func _initialize() -> void:
	_run.call_deferred()


func frames(n: int) -> void:
	for i in n:
		await physics_frame


## Chờ tới khi quái vào / ra trạng thái, trả về số giây đã chờ (−1 = quá hạn)
func until(e: ForestEnemy, s: int, inside := true, limit := 6.0) -> float:
	for i in int(limit * 60.0):
		if (int(e.state) == s) == inside:
			return i / 60.0
		await physics_frame
	return -1.0


func spawn(script: String, pos: Vector3, sees := false) -> ForestEnemy:
	var e: ForestEnemy = load(script).new()
	e.patrol_radius = 0.0
	lvl.add_child(e)
	e.global_position = pos
	e.detect_radius = 30.0 if sees else 0.1
	e.max_hp = 9999.0
	e.hp = 9999.0
	return e


func _run() -> void:
	lvl = load("res://levels/test/enemy_lab.tscn").instantiate()
	root.add_child(lvl)
	p = lvl.get_node("Player")
	p.set("camera_focus_enabled", false)
	p.get_node("Health").set("immune", true)
	await frames(20)
	p.global_position = Vector3(-12, 0.2, 14)
	var push := Vector3(17, 0, 0)

	# 1. choáng do đập vách → tỉnh → đứng vững
	var e := spawn("res://entities/enemies/desert/desert_scarab.gd", Vector3(-12, 0.1, 0))
	await frames(10)
	e._wall_slam(Vector3(-1, 0, 0), null)
	check("slam_stuns", e.state == S.STUN and e.is_braced())
	await until(e, S.STUN, false)
	check("steady_after_stun", e.is_steady())
	await frames(3)
	check("outline_on", e._tint_mat.next_pass != null)
	# bị đẩy lúc đứng vững: xê dịch ít, không choáng khi va vào vách
	var x0 := e.global_position.x
	e.weapon_react(&"fan_push", push)
	await frames(30)
	var moved := absf(e.global_position.x - x0)
	check("steady_push_small", moved < 1.6, "%.2f m" % moved)
	e._wall_slam(Vector3(-1, 0, 0), null)
	check("steady_no_restun", e.state != S.STUN)
	e.weapon_react(&"hammer_slam", Vector3(4, 9, 0), 1.5)
	e.apply_stun(1.5)
	check("steady_no_hammer_stun", e.state != S.STUN)
	# hết giờ thì choáng lại được
	await frames(int(e.steady_time * 60.0) + 10)
	check("steady_ends", not e.is_steady())
	check("outline_off", e._tint_mat.next_pass == null)
	x0 = e.global_position.x
	await frames(20)
	e.weapon_react(&"fan_push", push)
	await frames(40)
	var free_move := absf(e.global_position.x - x0)
	check("normal_push_after", free_move > moved * 2.0, "%.2f m" % free_move)
	e._wall_slam(Vector3(-1, 0, 0), null)
	check("stun_again_after", e.state == S.STUN)
	e.queue_free()

	# 2. Foxy ở gần: tỉnh ra là đánh, bị quạt không đứt đòn; đánh xong thì choáng lại được
	p.global_position = Vector3(-12, 0.2, 0)
	# (thỏ: bọ hung chờ lượt theo đồng hồ thật, chạy headless nhanh hơn đồng hồ thì không đo được)
	e = spawn("res://entities/enemies/forest/rabbit.gd", Vector3(-10, 0.1, 0), true)
	await frames(5)
	e._wall_slam(Vector3(-1, 0, 0), null)
	await until(e, S.STUN, false)
	var t := await until(e, S.WINDUP, true, 4.0)
	check("fights_back", t >= 0.0 and t < 2.5, "%.1f s" % t)
	e.weapon_react(&"fan_push", Vector3(3, 0, 0))
	e.take_hit(7.0, Vector3(1, 0, 0))
	check("attack_not_cut", e.state == S.WINDUP)
	await until(e, S.ATTACK, true, 3.0)
	await until(e, S.ATTACK, false, 3.0)
	await frames(25)
	check("open_after_attack", not e.is_steady())
	e.queue_free()

	# 3. ngắt đòn: lần đầu ngắt được, đòn kế ngay sau thì không
	e = spawn("res://entities/enemies/desert/desert_scarab.gd", Vector3(-10, 0.1, 0))
	await frames(5)
	e._set_state(S.WINDUP)
	e.weapon_react(&"fan_push", Vector3(3, 0, 0))
	check("first_cut", e.state != S.WINDUP)
	await frames(40)
	e._set_state(S.WINDUP)
	e.weapon_react(&"fan_push", Vector3(3, 0, 0))
	check("second_not_cut", e.state == S.WINDUP)
	e.queue_free()

	# 4. Búa không tung lại mãi
	e = spawn("res://entities/enemies/desert/desert_scarab.gd", Vector3(-12, 0.1, 6))
	await frames(5)
	var locked := 0
	for i in 480:
		if i % 40 == 0:
			e.weapon_react(&"hammer", Vector3(2, 0, 0))
		if e.state == S.STUN:
			locked += 1
		await physics_frame
	check("hammer_not_endless", locked < 480 * 0.6, "%d%%" % (locked * 100 / 480))
	e.queue_free()

	# chết lúc đang đứng vững thì hết viền
	e = spawn("res://entities/enemies/desert/desert_scarab.gd", Vector3(-12, 0.1, 6))
	await frames(5)
	e._react_stun(0.2)
	await until(e, S.STUN, false)
	await frames(3)
	e.take_hit(99999.0, Vector3(1, 0, 0))
	check("outline_off_dead", e.is_dead() and e._tint_mat.next_pass == null)

	# 5. tinh anh giữ luật riêng
	e = spawn("res://entities/enemies/desert/desert_skull_beast.gd", Vector3(-12, 0.1, 0))
	await frames(5)
	e._react_stun(1.0)
	await until(e, S.STUN, false, 9.0)
	check("elite_untouched", not e.is_steady())
	e.queue_free()
	await frames(5)
	print("ALL PASS" if fails == 0 else "FAILS: %d" % fails)
	quit(fails)
