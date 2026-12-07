extends SceneTree
# Kiểm tra quái Núi (entities/enemies/mountain/) trong phòng thử phẳng tests/foxy_3d_test.tscn.
# Chạy: godot --headless --fixed-fps 60 --path . --script res://tests/mountain_enemies_autotest.gd
# Kiểm: model + clip + file thông số + cỡ + bảng rơi · Dơi bổ nhào · Chuột chũi đào đất / né / cào / ẩn giữa lúc đang đào ·
#       Tê tê cuộn chặn kiếm, Búa lật ngửa, đâm vách choáng · Thú pha lê bắn 3 mảnh / né khe / bung gai / đứng yên ·
#       Golem pha lê hàng gai / né ngang / vách chắn · Golem dung nham sóng + vũng lửa, hồi giáp, ngắt hồi giáp ·
#       2 chúa: cả hai đòn, không chờ lượt · mọi loại chết thì biến mất.

const DIR := "res://entities/enemies/mountain/"
# tên script → [máu, sát thương, cao tối thiểu, cao tối đa, nguyên liệu]
const ROSTER := {
	"mountain_bat": [20.0, 5, 1.0, 1.8, 1],
	"mountain_mole": [40.0, 10, 1.3, 1.9, 2],
	"mountain_pangolin": [80.0, 15, 1.5, 2.0, 3],
	"mountain_crystal_beast": [50.0, 10, 1.7, 2.3, 2],
	"mountain_crystal_golem": [130.0, 20, 2.6, 3.2, 4],
	"mountain_lava_golem": [160.0, 20, 2.6, 3.2, 5],
	"mountain_crystal_titan": [260.0, 20, 3.4, 4.1, 8],
	"mountain_lava_titan": [280.0, 20, 3.4, 4.1, 8],
}

var lvl: Node3D
var p: CharacterBody3D
var hp: PlayerHealth
var fails := 0
var _slot := 0


func check(ok: bool, msg: String) -> void:
	print(("  OK   " if ok else "  FAIL ") + msg)
	if not ok:
		fails += 1


func frames(n: int) -> void:
	for i in n:
		await physics_frame


## Chờ tới khi `cond` đúng (tối đa `secs` giây game)
func until(cond: Callable, secs: float) -> bool:
	for i in int(secs * 60.0):
		if cond.call():
			return true
		await physics_frame
	return cond.call()


func spawn(n: String, at: Vector3) -> ForestEnemy:
	var e: ForestEnemy = (load(DIR + n + ".gd") as Script).new()
	e.sleep_distance = 0.0
	e.patrol_radius = 0.0
	e.heal_drop_chance = 0.0
	lvl.add_child(e)
	e.global_position = at
	e.home = at
	return e


## Bài mới: chỗ trống riêng, Foxy đầy máu đứng cách quái `dist` m về phía +Z
func begin(n: String, dist: float, weapon := &"Sword") -> ForestEnemy:
	for e in get_nodes_in_group("enemy"):
		(e as Node).queue_free()
	await frames(3)
	_slot += 1
	var o := Vector3(-120.0 + 40.0 * float(_slot % 7), 0.1, -120.0 + 40.0 * float(_slot / 7))
	put(o + Vector3(0, 0, dist))
	p.set("current_weapon", weapon)
	await frames(80)          # hết bất tử sau đòn trước
	hp.heal_full()
	put(o + Vector3(0, 0, dist))
	var e := spawn(n, o)
	await frames(2)
	return e


func put(at: Vector3) -> void:
	p.global_position = at
	p.velocity = Vector3.ZERO


func lost() -> int:
	return 100 - int(hp.hp)


func _initialize() -> void:
	lvl = load("res://tests/foxy_3d_test.tscn").instantiate()
	for n in ["WaveSpawner", "TrainingDummy", "Wall", "Platform", "HighPlatform", "Pillar"]:
		var c := lvl.get_node_or_null(n)
		if c:
			lvl.remove_child(c)
			c.free()
	_box(Vector3(0, -0.5, 0), Vector3(500, 1, 500))
	get_root().add_child(lvl)
	current_scene = lvl
	p = lvl.get_node("Foxy3D")
	p.set("max_health", 100)
	if not p.is_in_group("player"):
		p.add_to_group("player")
	p.set("camera_focus_enabled", false)
	hp = p.get_node("Health")
	await frames(10)
	await t_roster()
	await t_bat()
	await t_mole()
	await t_pangolin()
	await t_beast()
	await t_crystal_golem()
	await t_lava_golem()
	await t_titans()
	await t_death()
	print("DONE fails=%d" % fails)
	quit(1 if fails > 0 else 0)


func _box(at: Vector3, size: Vector3) -> StaticBody3D:
	var b := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	cs.shape = s
	b.add_child(cs)
	b.position = at
	lvl.add_child(b)
	return b


func t_roster() -> void:
	print("== Danh sách quái Núi")
	for n: String in ROSTER:
		var want: Array = ROSTER[n]
		var e := await begin(n, 60.0)
		check(e.type_stats() != null and e.max_hp == want[0] and e.damage == want[1],
			"%s: thông số %s / %s" % [n, e.max_hp, e.damage])
		check(e.model != null and e.anim != null and e.anim.has_animation(&"Telegraph") and e.anim.has_animation(&"Attack"),
			"%s: có model + clip" % n)
		var h := model_height(e)
		check(h >= want[2] and h <= want[3], "%s: cao %.2f m" % [n, h])
		var d := GameMaterials.enemy_drop(e)
		check(str(d[0]) == GameMaterials.AMBER and int(d[1]) == want[4], "%s: rơi %s" % [n, d])


func model_height(e: ForestEnemy) -> float:
	var top := 0.0
	var bottom := INF
	for m in e.model.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if String(mi.name).contains("Star"):
			continue
		var b := mi.get_aabb()
		top = maxf(top, b.end.y)
		bottom = minf(bottom, b.position.y)
	return (top - bottom) * e.model_scale * e.total_scale()


func t_bat() -> void:
	print("== Dơi hang")
	var e := await begin("mountain_bat", 4.0)
	check(await until(func() -> bool: return lost() > 0, 8.0), "bổ nhào trúng Foxy đứng yên (mất %d)" % lost())
	check(lost() == 5, "mất đúng 5 máu")
	check(e.global_position.y < 1.2, "cắn xong ở sát đất (y %.2f)" % e.global_position.y)


func t_mole() -> void:
	print("== Chuột chũi")
	var e := await begin("mountain_mole", 6.0) as MountainMole
	check(await until(func() -> bool: return e.is_underground(), 5.0), "Foxy ở xa → đào đất")
	check(e.get_node("HurtArea3D").collision_layer == 0, "dưới đất không nhận đòn")
	check(await until(func() -> bool: return lost() > 0, 4.0) and lost() == 10, "trồi lên trúng Foxy đứng yên (mất %d)" % lost())
	check(not e.is_underground() and e.get_node("HurtArea3D").collision_layer == 16, "trồi lên thì đánh được")

	e = await begin("mountain_mole", 6.0) as MountainMole
	await until(func() -> bool: return e.is_underground() and e._phase == 2, 6.0)
	put(p.global_position + Vector3(3.5, 0, 0))
	await until(func() -> bool: return not e.is_underground(), 2.0)
	await frames(5)
	check(lost() == 0, "chạy khỏi vòng đỏ thì không trúng")

	e = await begin("mountain_mole", 1.6) as MountainMole
	await until(func() -> bool: return e.state == ForestEnemy.State.ATTACK, 4.0)
	check(e._cur_move == MountainMole.Move.CLAW, "Foxy áp sát → cào")
	check(await until(func() -> bool: return lost() > 0, 1.0), "cào trúng (mất %d)" % lost())

	# Trận tạm dừng (Foxy chết) đúng lúc đang ở dưới đất
	e = await begin("mountain_mole", 6.0) as MountainMole
	await until(func() -> bool: return e.is_underground(), 5.0)
	e.set_active(false)
	await frames(5)
	check(not e.is_underground() and e.get_node("HurtArea3D").collision_layer == 0, "ẩn giữa lúc đào: thôi đào, không nhận đòn")
	e.spawn_in()
	await frames(30)
	check(e.get_node("HurtArea3D").collision_layer == 16 and absf(e.body_pivot.position.y) < 0.05, "hiện lại: đứng trên mặt đất, đánh được")


func t_pangolin() -> void:
	print("== Tê tê")
	var e := await begin("mountain_pangolin", 6.0) as MountainPangolin
	await until(func() -> bool: return e.is_curled(), 4.0)
	var h0 := e.hp
	e.take_hit(10.0, Vector3(0, 0, -1))
	check(is_equal_approx(h0 - e.hp, 3.0) and e.is_curled(), "đang cuộn: kiếm chỉ còn 30%% (%.1f)" % (h0 - e.hp))
	check(await until(func() -> bool: return lost() > 0, 4.0) and lost() == 15, "lăn trúng Foxy đứng yên (mất %d)" % lost())
	var st: Array = []
	for i in 60:
		await physics_frame
		if not st.has(e.state):
			st.append(e.state)
	check(not st.has(ForestEnemy.State.STUN), "lăn trúng Foxy không bị tính là đâm vách (%s)" % [st])

	e = await begin("mountain_pangolin", 6.0, &"Hammer") as MountainPangolin
	await until(func() -> bool: return e.is_curled(), 4.0)
	p.set("current_weapon", &"Hammer")
	h0 = e.hp
	e.take_hit(30.0, Vector3(0, 0, -1))
	check(is_equal_approx(h0 - e.hp, 30.0) and e.state == ForestEnemy.State.STUN, "Búa lúc đang cuộn: đủ sát thương + lật ngửa")
	p.set("current_weapon", &"Sword")
	h0 = e.hp
	e.take_hit(10.0, Vector3(0, 0, -1))
	check(is_equal_approx(h0 - e.hp, 15.0), "lật ngửa nhận ×1,5")

	e = await begin("mountain_pangolin", 5.0) as MountainPangolin
	var wall := _box(e.global_position + Vector3(0, 1.5, 8.0), Vector3(10, 4, 1))
	await until(func() -> bool: return e.state == ForestEnemy.State.ATTACK, 4.0)
	put(p.global_position + Vector3(4.0, 0, 0))
	check(await until(func() -> bool: return e.state == ForestEnemy.State.STUN, 3.0), "né → đâm vách thì choáng")
	check(lost() == 0, "lướt ngang khỏi vệt thì không trúng")
	wall.queue_free()


func t_beast() -> void:
	print("== Thú pha lê")
	var e := await begin("mountain_crystal_beast", 7.0) as MountainCrystalBeast
	var at := e.global_position
	check(await until(func() -> bool: return lost() > 0, 5.0) and lost() == 10, "mảnh pha lê trúng Foxy đứng yên (mất %d)" % lost())
	await frames(60)
	check(Vector2(e.global_position.x - at.x, e.global_position.z - at.z).length() < 0.05, "mọc tại chỗ, không di chuyển")

	e = await begin("mountain_crystal_beast", 7.0) as MountainCrystalBeast
	await until(func() -> bool: return e.windup_locked(), 5.0)
	put(e.global_position + e.forward().rotated(Vector3.UP, deg_to_rad(10.0)) * 7.0)
	await frames(70)
	check(lost() == 0, "đứng vào khe giữa hai vệt thì không trúng")

	e = await begin("mountain_crystal_beast", 1.8) as MountainCrystalBeast
	await until(func() -> bool: return e.state == ForestEnemy.State.ATTACK, 4.0)
	check(e._cur_move == MountainCrystalBeast.Move.BURST, "Foxy áp sát → bung gai")
	check(await until(func() -> bool: return lost() > 0, 1.0), "bung gai trúng (mất %d)" % lost())


func t_crystal_golem() -> void:
	print("== Golem pha lê")
	var e := await begin("mountain_crystal_golem", 5.5) as MountainCrystalGolem
	check(await until(func() -> bool: return lost() > 0, 6.0) and lost() == 20, "hàng gai trúng Foxy đứng yên (mất %d)" % lost())

	e = await begin("mountain_crystal_golem", 5.5) as MountainCrystalGolem
	await until(func() -> bool: return e.windup_locked(), 5.0)
	put(p.global_position + Vector3(2.5, 0, 0))
	await until(func() -> bool: return e.state == ForestEnemy.State.RECOVER, 3.0)
	check(lost() == 0, "bước ngang khỏi vệt thì không trúng")

	e = await begin("mountain_crystal_golem", 5.5) as MountainCrystalGolem
	await until(func() -> bool: return e.windup_locked(), 5.0)
	var mid := (e.global_position + p.global_position) * 0.5 + (p.global_position - e.global_position).normalized() * 0.6
	var wall := _box(mid + Vector3.UP * 1.5, Vector3(6, 4, 0.4))
	await until(func() -> bool: return e.state == ForestEnemy.State.RECOVER, 3.0)
	check(lost() == 0, "vách đá chắn được hàng gai")
	wall.queue_free()
	var h0 := e.hp
	e.take_hit(10.0, Vector3(0, 0, -1))
	check(is_equal_approx(h0 - e.hp, 3.0), "còn giáp: kiếm còn 30%")


func t_lava_golem() -> void:
	print("== Golem dung nham")
	var e := await begin("mountain_lava_golem", 3.0) as MountainLavaGolem
	check(await until(func() -> bool: return lost() > 0, 6.0) and lost() == 20, "sóng lửa trúng Foxy đứng yên (mất %d)" % lost())
	var pud := get_nodes_in_group("lava_puddle")
	check(pud.size() == 3, "văng 3 vũng lửa (%d)" % pud.size())
	if pud.size() > 0:
		e.set_active(false)
		hp.heal_full()
		var before := int(hp.hp)
		put((pud[0] as Node3D).global_position)
		for i in 170:
			if is_instance_valid(pud[0]):
				put((pud[0] as Node3D).global_position)
			await physics_frame
		check(int(hp.hp) < before, "đứng trong vũng lửa thì bỏng (mất %d)" % (before - int(hp.hp)))
		await frames(120)
		check(get_nodes_in_group("lava_puddle").is_empty(), "vũng lửa tự tắt")

	e = await begin("mountain_lava_golem", 3.0) as MountainLavaGolem
	e.attack_cooldown = 60.0
	e._attack_cd = 60.0
	e.take_hit(60.0, Vector3(0, 0, -1))
	check(e.armor <= 0.0, "đánh đủ thì vỡ giáp")
	check(await until(func() -> bool: return e.is_regenerating(), e.regen_delay + 2.0), "bị bỏ lâu → đứng hồi giáp")
	e.take_hit(10.0, Vector3(0, 0, -1))
	check(not e.is_regenerating() and e.armor <= 0.0, "trúng đòn thì ngắt hồi giáp")
	check(await until(func() -> bool: return e.armor >= e.armor_max, e.regen_delay + e.regen_time + 2.0), "không ai đánh → giáp đầy lại")


func t_titans() -> void:
	print("== Hai chúa")
	var e := await begin("mountain_crystal_titan", 6.5) as MountainCrystalTitan
	for m in 2:
		hp.heal_full()
		await until(func() -> bool: return e.state == ForestEnemy.State.ATTACK, 10.0)
		var mv: int = e._cur_move
		check(await until(func() -> bool: return lost() > 0, 2.0), "Chúa Pha Lê đòn %s trúng Foxy đứng yên" % ["BA HÀNG GAI", "VƯỜN GAI"][mv])
		await until(func() -> bool: return e.state == ForestEnemy.State.RECOVER, 3.0)
		put(e.global_position + e.forward() * 6.5)
		await frames(70)
	e = await begin("mountain_crystal_titan", 6.5) as MountainCrystalTitan
	await until(func() -> bool: return e.state == ForestEnemy.State.WINDUP, 8.0)
	e._cur_move = MountainCrystalTitan.Move.FIELD
	await until(func() -> bool: return e.windup_locked(), 8.0)
	put(e._field[0] + (e._field[1] - e._field[0]).rotated(Vector3.UP, PI / 4.0).normalized() * 2.4)
	await until(func() -> bool: return e.state == ForestEnemy.State.RECOVER, 3.0)
	check(lost() == 0, "đứng giữa các vòng của VƯỜN GAI thì không trúng")

	var l := await begin("mountain_lava_titan", 7.0) as MountainLavaTitan
	await until(func() -> bool: return l.state == ForestEnemy.State.ATTACK, 8.0)
	check(l._cur_move == MountainLavaTitan.Move.RAIN, "Chúa Dung Nham: Foxy ở xa → mưa dung nham")
	check(await until(func() -> bool: return lost() > 0, 2.0) and lost() == 15, "cục dung nham trúng Foxy đứng yên (mất %d)" % lost())
	await frames(5)
	check(get_nodes_in_group("lava_puddle").size() == 5, "mỗi cục thành một vũng lửa")
	l = await begin("mountain_lava_titan", 3.2) as MountainLavaTitan
	await until(func() -> bool: return l.state == ForestEnemy.State.ATTACK, 8.0)
	check(l._cur_move == MountainLavaTitan.Move.SLAM, "Foxy ở gần → đấm đất")

	# Không chờ lượt: 2 quái thường giữ hết lượt, chúa vẫn đánh
	l = await begin("mountain_lava_titan", 7.0) as MountainLavaTitan
	ForestEnemy._attackers.clear()
	var a := spawn("mountain_crystal_beast", l.global_position + Vector3(4, 0, 0))
	var b := spawn("mountain_crystal_beast", l.global_position + Vector3(-4, 0, 0))
	a._take_token()
	b._take_token()
	check(await until(func() -> bool: return l.state == ForestEnemy.State.WINDUP, 5.0), "chúa không phải chờ lượt của bầy")


func t_death() -> void:
	print("== Hạ quái")
	for n: String in ROSTER:
		var e := await begin(n, 7.0)
		await until(func() -> bool: return e.state == ForestEnemy.State.WINDUP, 5.0)
		e._die(Vector3(0, 0, -1))
		await frames(240)
		check(not is_instance_valid(e), "%s: chết rồi biến mất" % n)
