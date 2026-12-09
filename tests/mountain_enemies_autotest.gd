extends SceneTree
# Kiểm tra bộ 11 quái Núi (entities/enemies/mountain/) trên nền tảng hệ thống quái dev trong tests/foxy_3d_test.tscn.
# Chạy: godot --headless --fixed-fps 60 --path . --script res://tests/mountain_enemies_autotest.gd

const DIR := "res://entities/enemies/mountain/"
# tên script → [máu, sát thương, nguyên liệu] (theo data/enemies/mountain/*.tres & GameMaterials.DROPS)
const ROSTER := {
	"mountain_bat": [45.0, 6, 1],
	"mountain_mole": [70.0, 9, 1],
	"mountain_pangolin": [170.0, 14, 2],
	"mountain_crystal_beast": [110.0, 10, 2],
	"mountain_crystal_golem": [340.0, 20, 4],
	"mountain_lava_golem": [600.0, 22, 8],
	"mountain_ember_salamander": [70.0, 10, 3],
	"mountain_lodestone_mite": [90.0, 12, 3],
	"mountain_menhir_caller": [100.0, 15, 4],
	"mountain_prism_tortoise": [120.0, 15, 4],
	"mountain_spike_roller": [80.0, 15, 3],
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


func spawn(n: String, at: Vector3, props := {}) -> ForestEnemy:
	var e: ForestEnemy = (load(DIR + n + ".gd") as Script).new()
	e.sleep_distance = 0.0
	e.patrol_radius = 0.0
	e.heal_drop_chance = 0.0
	for k in props:
		e.set(k, props[k])
	lvl.add_child(e)
	e.global_position = at
	e.home = at
	return e


## Bài mới: chỗ trống riêng, Foxy đầy máu đứng cách quái `dist` m về phía +Z
func begin(n: String, dist: float, weapon := &"Sword", props := {}) -> ForestEnemy:
	for e in get_nodes_in_group("enemy"):
		(e as Node).queue_free()
	for node in lvl.get_children():
		if node is Node3D and node.name in ["CrystalShard", "LavaBlob", "DirtHole", "PoisonPuddle"]:
			node.queue_free()
	await frames(3)
	_slot += 1
	var o := Vector3(-120.0 + 40.0 * float(_slot % 7), 0.1, -120.0 + 40.0 * float(_slot / 7))
	put(o + Vector3(0, 0, dist))
	p.set("current_weapon", weapon)
	await frames(80)          # hết bất tử sau đòn trước
	hp.heal_full()
	put(o + Vector3(0, 0, dist))
	var e := spawn(n, o, props)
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
	print("== Danh sách 11 quái Núi")
	for n: String in ROSTER:
		var want: Array = ROSTER[n]
		var e := await begin(n, 60.0)
		check(e.type_stats() != null and e.max_hp == want[0] and e.damage == want[1],
			"%s: thông số %s / %s" % [n, e.max_hp, e.damage])
		check(e.model != null and e.anim != null and e.anim.has_animation(&"Telegraph") and e.anim.has_animation(&"Attack"),
			"%s: có model + clip" % n)
		var d := GameMaterials.enemy_drop(e)
		check(str(d[0]) == GameMaterials.AMBER and int(d[1]) == want[2], "%s: rơi %s" % [n, d])


func t_bat() -> void:
	print("== Dơi hang")
	var e := await begin("mountain_bat", 12.0) as MountainBat
	check(e.is_ambush_hidden(), "hang=true: treo trần ẩn phục kích")
	check(e.ambush_hit(&"hammer", e.global_position) and not e.is_ambush_hidden(), "Búa đập dưới bóng → rơi xuống")

	e = await begin("mountain_bat", 4.0, &"Sword", {"hang": false}) as MountainBat
	check(not e.is_ambush_hidden(), "hang=false (ngoài trời): không treo trần")
	check(await until(func() -> bool: return lost() > 0, 8.0), "bổ nhào trúng Foxy đứng yên (mất %d)" % lost())
	check(lost() == 6, "mất đúng 6 máu")


func t_mole() -> void:
	print("== Chuột chũi")
	var e := await begin("mountain_mole", 6.0) as MountainMole
	check(e.is_ambush_hidden() and e.get_node("HurtArea3D").collision_layer == 0, "mới vào vùi đất, không nhận đòn")
	check(e.ambush_hit(&"hammer", e.global_position) and not e.is_ambush_hidden(), "Búa đập gò → trồi lên lộ diện")
	check(e.state == ForestEnemy.State.STUN and e.get_node("HurtArea3D").collision_layer == 16, "trồi lên choáng và đánh được")
	check(lvl.get_node_or_null("DirtHole") != null, "để lại DirtHole sau khi trồi")

	e = await begin("mountain_mole", 2.8) as MountainMole
	check(await until(func() -> bool: return not e.is_ambush_hidden(), 3.0), "Foxy vào emerge_radius → tự trồi")
	check(await until(func() -> bool: return lost() > 0, 6.0) and lost() == 9, "cắn trúng Foxy đứng yên (mất %d)" % lost())


func t_pangolin() -> void:
	print("== Tê tê")
	var e := await begin("mountain_pangolin", 8.0, &"Sword") as MountainPangolin
	await frames(5)
	var h0 := e.hp
	e.take_hit(20.0, Vector3(0, 0, -1))
	check(is_equal_approx(h0 - e.hp, 6.0) and e._curl_t > 0.0, "vảy trước giảm 70%% và cuộn phòng thủ (%.1f)" % (h0 - e.hp))

	p.set("current_weapon", &"Hammer")
	h0 = e.hp
	e.take_hit(20.0, Vector3(0, 0, -1))
	check(e._flipped and e.state == ForestEnemy.State.STUN, "Búa đập lúc cuộn → lật ngửa choáng")
	p.set("current_weapon", &"Sword")
	h0 = e.hp
	e.take_hit(10.0, Vector3(0, 0, -1))
	check(is_equal_approx(h0 - e.hp, 20.0), "lật ngửa nhận ×2 (%.1f)" % (h0 - e.hp))

	e = await begin("mountain_pangolin", 5.0) as MountainPangolin
	var wall := _box(e.global_position + Vector3(0, 1.5, 6.0), Vector3(10, 4, 1))
	wall.add_to_group("dragon_rock")
	await until(func() -> bool: return e.state == ForestEnemy.State.ATTACK, 5.0)
	put(p.global_position + Vector3(4.0, 0, 0))
	check(await until(func() -> bool: return e.state == ForestEnemy.State.STUN, 3.0), "lăn đâm tường đá Búa → choáng")
	wall.queue_free()


func t_beast() -> void:
	print("== Thú pha lê")
	var e := await begin("mountain_crystal_beast", 7.0, &"Gun") as MountainCrystalBeast
	var at := e.global_position
	var h0 := e.hp
	e.take_hit(10.0, Vector3(0, 0, -1))
	check(is_equal_approx(h0 - e.hp, 2.0), "lăng kính trước mặt: đạn Súng chỉ 20%% (%.1f)" % (h0 - e.hp))
	check(await until(func() -> bool: return lost() > 0, 6.0) and lost() == 10, "gai pha lê trúng Foxy đứng yên (mất %d)" % lost())
	await frames(45)
	check(Vector2(e.global_position.x - at.x, e.global_position.z - at.z).length() < 0.05, "mọc tại chỗ, không di chuyển")


func t_crystal_golem() -> void:
	print("== Golem pha lê")
	var e := await begin("mountain_crystal_golem", 5.5, &"Gun") as MountainCrystalGolem
	var h0 := e.hp
	var a0 := e.armor
	e.take_hit(10.0, Vector3(0, 0, -1))
	check(e.hp == h0 and e.armor == a0, "còn giáp: Súng bắn trước bị phản xạ, không mất máu/giáp")
	check(lvl.get_node_or_null("CrystalShard") != null, "bắn ra CrystalShard phản xạ")

	p.set("current_weapon", &"Hammer")
	e.take_hit(40.0, Vector3(0, 0, -1))
	check(e.armor <= 0.0 and e._broken and e.state == ForestEnemy.State.STUN, "vỡ giáp → đổ quỵ choáng")


func t_lava_golem() -> void:
	print("== Golem dung nham")
	var e := await begin("mountain_lava_golem", 3.5, &"Hammer") as MountainLavaGolem
	e.attack_cooldown = 60.0
	e._attack_cd = 60.0
	e.take_hit(50.0, Vector3(0, 0, -1))
	check(e.armor <= 0.0, "Búa phá giáp 120")
	check(await until(func() -> bool: return e._armor_regen_t >= 0.0, e.regen_delay + 2.0), "không bị đánh → bắt đầu hồi giáp")
	e.take_hit(10.0, Vector3(0, 0, -1))
	check(e._armor_regen_t < 0.0 and e.armor < e.armor_max, "trúng đòn → ngắt hồi giáp")

	e.hp = e.max_hp * 0.45
	await frames(4)
	check(e._core_open and e.weak_point_active(), "dưới 50%% máu → lộ lõi nóng (điểm yếu bật)")


func t_death() -> void:
	print("== Hạ 11 quái")
	for n: String in ROSTER:
		var e := await begin(n, 7.0)
		if e.has_method("ambush_hit") and e.is_ambush_hidden():
			e.ambush_hit(&"hammer", e.global_position)
		await frames(5)
		e._die(Vector3(0, 0, -1))
		await frames(240)
		check(not is_instance_valid(e), "%s: chết rồi biến mất" % n)
