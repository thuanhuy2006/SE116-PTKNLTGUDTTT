extends SceneTree

## Kiểm tra tự động sân Đấu trường Hộ Vệ (Chế độ Vô Tận): vùng đánh phẳng, Foxy / quái / boss không ra khỏi
## bán kính 18 m, không lọt xuống dưới sàn.
## Trước khi có EndlessArenaBounds: Ong, Kền kền bay xuyên tường rồi rơi tới y -12 → đợt không bao giờ xong.
## Chạy: godot --headless --fixed-fps 60 --path . --script res://tests/endless_bounds_autotest.gd [-- bee,desert_vulture]

const ARENA := "res://levels/endless/endless_arena.tscn"
const POOL := "res://data/endless/enemy_pool.tres"
const RADIUS := 18.0
const MIN_Y := -0.5
const SECONDS := 10
## Chỗ Foxy đứng (sát mép) – dụ quái ra rìa.
const SPOTS := [Vector3(12, 0.2, 12), Vector3(-17, 0.2, 0), Vector3(0, 0.2, -17), Vector3(12, 0.2, -12),
	Vector3(0, 0.2, 17), Vector3(-12, 0.2, 12)]

var passes := 0
var failures: Array[String] = []
var arena: Node3D
var foxy: Node3D


func _initialize() -> void:
	_run.call_deferred()


func check(cond: bool, label: String) -> void:
	if cond:
		passes += 1
	else:
		failures.append(label)
	print("  PASS  " if cond else "  FAIL  ", label)


## Chạy n bước vật lý; hộp chọn vũ khí của chế độ Vô Tận dừng game nên phải bỏ dừng mỗi bước.
func step(n: int = 1) -> void:
	for i in n:
		paused = false
		await physics_frame


func flat(p: Vector3) -> float:
	return Vector2(p.x, p.z).length()


func make_enemy(script_path: String, pos: Vector3, props: Dictionary = {}) -> Node3D:
	var e: Node3D = load(script_path).new()
	e.set("drops_material", false)
	for p in props:
		e.set(p, props[p])
	e.position = pos
	arena.add_child(e)
	e.set("detect_radius", 60.0)
	e.set("leash_radius", 200.0)
	return e


func clear_enemies() -> void:
	for e in get_nodes_in_group("level_enemy"):
		e.queue_free()
	await step(3)


func _run() -> void:
	var erm := root.get_node("EndlessRunManager")
	erm.start_new_run(11)
	erm.choose_weapon(&"Sword")
	arena = (load(ARENA) as PackedScene).instantiate()
	root.add_child(arena)
	await step(6)
	foxy = arena.get_node("Player")
	foxy.health_node._invuln = 99999.0
	await t_flat()
	await t_foxy()
	await t_ultimate()
	await t_boss()
	await t_dead()
	await t_airborne()
	await t_pool()
	print("KẾT QUẢ: %d PASS, %d FAIL" % [passes, failures.size()])
	for f in failures:
		print("   - ", f)
	quit(0 if failures.is_empty() else 1)


func t_flat() -> void:
	var space := arena.get_world_3d().direct_space_state
	var worst := 0.0
	var missed := 0
	for x in range(-17, 18):
		for z in range(-17, 18):
			if Vector2(x, z).length() > 17.5:
				continue
			var q := PhysicsRayQueryParameters3D.create(Vector3(x, 9, z), Vector3(x, -3, z), 1)
			q.exclude = [foxy.get_rid()]
			var hit := space.intersect_ray(q)
			if hit.is_empty():
				missed += 1
			else:
				worst = maxf(worst, absf(hit.position.y))
	check(missed == 0 and worst < 0.001, "vùng đánh phẳng y = 0 ở mọi chỗ (lệch nhất %.3f, hụt %d)" % [worst, missed])


func t_foxy() -> void:
	var worst := 0.0
	for k in 16:
		var d := Vector3(cos(TAU * k / 16.0), 0, sin(TAU * k / 16.0))
		foxy.global_position = d * 17.0 + Vector3.UP * 0.2
		for i in 25:
			foxy.velocity = d * 30.0 + Vector3.UP * (6.0 if i < 5 else 0.0)
			await step()
			worst = maxf(worst, flat(foxy.global_position))
	check(worst <= RADIUS, "Foxy lao 30 m/s ra ngoài theo 16 hướng vẫn trong sân (xa nhất %.2f)" % worst)
	foxy.global_position = Vector3(0, -4, 0)
	await step(3)
	check(foxy.global_position.y >= MIN_Y, "Foxy lọt dưới sàn được đưa lên (y %.2f)" % foxy.global_position.y)
	foxy.global_position = Vector3(0, 0.2, 0)
	foxy.velocity = Vector3.ZERO
	await step(5)


## Chiêu R của Kiếm đưa Foxy lên tàu bay ngoài sân: không được kéo Foxy khỏi tàu; xong chiêu phải đứng trong sân.
func t_ultimate() -> void:
	var dummy := make_enemy("res://entities/enemies/forest/boar.gd", Vector3(0, 0.2, -16.5))
	dummy.set("max_hp", 99999.0)
	dummy.set("hp", 99999.0)
	foxy.global_position = Vector3(0, 0.2, -12)
	await step(5)
	foxy.set("ultimate_requires_charge", false)
	var ult: Node = foxy.fsm.states.ultimate
	foxy.fsm.change_state(ult)
	var bounds := arena.get_node("Bounds")
	var pulled := 0
	var top := 0.0
	var ran := 0
	for i in 60 * 14:
		var before: int = bounds.corrections
		await step()
		if foxy.fsm.current_state == ult:
			ran += 1
			top = maxf(top, foxy.global_position.y)
			dummy.global_position = Vector3(0, 0.2, -16.5)
			if bounds.corrections > before:
				pulled += 1
		elif ran > 0:
			break
	await step(90)
	check(ran > 60 and top > 5.0, "chiêu R Kiếm chạy thật (%d bước, bay cao %.1f m)" % [ran, top])
	check(pulled == 0, "đang tung R không bị giữ biên kéo đi (%d lần)" % pulled)
	check(flat(foxy.global_position) <= RADIUS and foxy.global_position.y < 1.0,
		"xong chiêu R Foxy đứng trong sân (r %.2f, y %.2f)" % [flat(foxy.global_position), foxy.global_position.y])
	await clear_enemies()


func t_boss() -> void:
	var g := make_enemy("res://entities/enemies/desert/sandstone_golem_boss.gd", Vector3(0, 0.3, -7))
	g.set("visual_scale", 2.4)
	await step(5)
	g.global_position = Vector3(23, 0.3, 0)
	await step(2)
	var r := flat(g.global_position)
	check(r <= RADIUS - 0.5, "Golem boss bị đặt ra ngoài được kéo vào, thân không chìm hẳn ra ngoài (r %.2f)" % r)
	await clear_enemies()


func t_dead() -> void:
	var e := make_enemy("res://entities/enemies/forest/rabbit.gd", Vector3(0, 0.2, -9))
	await step(5)
	e.call("_die", Vector3.FORWARD)
	e.global_position = Vector3(0, 0.2, -19.5)
	await step(1)
	check(is_instance_valid(e) and flat(e.global_position) > 19.0, "quái đã hạ đang chạy đi không bị kéo giật vào sân")
	await clear_enemies()


func t_airborne() -> void:
	var e := make_enemy("res://entities/enemies/forest/rabbit.gd", Vector3(16.5, 0.2, 0))
	await step(10)
	e.call("weapon_react", "hammer_launch", Vector3(14, 0, 0), 0.0)
	var worst := 0.0
	var top := 0.0
	for i in 120:
		await step()
		worst = maxf(worst, flat(e.global_position))
		top = maxf(top, e.global_position.y)
	check(worst <= RADIUS and top > 0.5 and e.global_position.y < 0.6,
		"quái bị Búa hất tung ở mép: bay lên %.1f m, không ra ngoài (r %.2f), rơi lại xuống sàn" % [top, worst])
	await clear_enemies()


func t_pool() -> void:
	var only: PackedStringArray = []
	for a in OS.get_cmdline_user_args():
		only = a.split(",")
	var pool = load(POOL)
	for en in pool.entries:
		if not only.is_empty() and not only.has(String(en.id)):
			continue
		for k in 4:
			var a := TAU * k / 4.0 + 0.4
			make_enemy(en.script, Vector3(cos(a) * 14, 0.3, sin(a) * 14), en.get("props", {}))
		var far := 0.0
		var low := 0.0
		for f in 60 * SECONDS:
			if f % 100 == 0:
				foxy.global_position = SPOTS[(f / 100) % SPOTS.size()]
				foxy.velocity = Vector3.ZERO
			if f % 150 == 75:
				for e in get_nodes_in_group("level_enemy"):
					if not e.is_dead():
						e.weapon_react("fan_push", Vector3(e.global_position.x, 0, e.global_position.z).normalized() * 22.0, 0.5)
			await step()
			for e in get_nodes_in_group("level_enemy"):
				if not e.is_inside_tree() or e.is_dead():
					continue
				far = maxf(far, flat(e.global_position))
				low = minf(low, e.global_position.y)
		check(far <= RADIUS and low >= MIN_Y, "%s ở trong sân (xa nhất %.2f, thấp nhất %.2f)" % [en.id, far, low])
		await clear_enemies()
