extends SceneTree
# Kiểm tra bộ moveset mới (12/2026): 8 loài mới + Đỉa bám người + Kền kền thả xương, trong phòng thử phẳng.
# Chạy: godot --headless --fixed-fps 60 --path . --script res://tests/movesets_autotest.gd
# Kiểm: nạp model + thông số + bảng rơi · Bọ Ngựa Liềm ném liềm vòng về (trúng, tay không x1,6, liềm về tay) ·
#       Gác Gai thế thủ phản đòn / Búa phá thế thủ / roi xoay · Mắt Hải Đăng tia quét (đứng thì trúng, nhảy thì không) ·
#       Bọ Song Sinh ghép cặp, dây siết, mất bạn thì hóa điên, một mình (Vô tận) tự gọi thêm bạn ·
#       Mẹ Trứng ném trứng, trứng nở Đỉa, dẫm trứng bị vỡ · Ảo Ảnh Sương phân thân (1 nhát tan, không thưởng, chết theo chủ) ·
#       Thầy Cột Đá dựng lồng chừa khe, Búa 1 nhát / Kiếm 3 nhát vỡ cột · Kỳ Nhông Than phi vòng để lại vệt lửa ·
#       Đỉa bám hút máu (không hút chết) + nhảy rũ ra · Kền kền thả xương theo dải.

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


func spawn(script_path: String, at: Vector3) -> ForestEnemy:
	var e: ForestEnemy = (load(script_path) as Script).new()
	e.sleep_distance = 0.0
	e.patrol_radius = 0.0
	e.heal_drop_chance = 0.0
	lvl.add_child(e)
	e.global_position = at
	e.home = at
	return e


func next_origin() -> Vector3:
	_slot += 1
	return Vector3(-80.0 + 40.0 * float(_slot % 5), 0.3, -80.0 + 40.0 * float(_slot / 5))


func put_player(at: Vector3) -> void:
	p.global_position = at
	p.velocity = Vector3.ZERO


func reset_player(at: Vector3) -> void:
	put_player(at)
	await frames(75)
	hp.heal_full()
	put_player(at)


func clear_enemies() -> void:
	for e in get_nodes_in_group("enemy"):
		(e as Node).queue_free()
	for n in lvl.get_children():
		if n is EnemyFx.Blast or n is ForestSickleMantis.SickleBlade or n is MountainMenhirCaller.MenhirPillar \
				or n is MountainEmberSalamander.FirePatch:
			n.queue_free()
	await frames(3)


## Chờ tới khi `cond` đúng (tối đa `limit` khung hình); trả về đúng / sai
func wait_until(cond: Callable, limit := 600) -> bool:
	for i in limit:
		if cond.call():
			return true
		await physics_frame
	return cond.call()


func weapon(w: StringName) -> void:
	p.set("current_weapon", w)


func hit_with(e: ForestEnemy, w: StringName, amount := 10.0, dir := Vector3(0, 0, -1)) -> float:
	weapon(w)
	var h0 := e.hp
	e.take_hit(amount, dir)
	weapon(&"Sword")
	return h0 - e.hp


func _initialize() -> void:
	lvl = load("res://tests/foxy_3d_test.tscn").instantiate()
	for n in ["WaveSpawner", "TrainingDummy", "Wall", "Platform", "HighPlatform", "Pillar"]:
		var c := lvl.get_node_or_null(n)
		if c:
			lvl.remove_child(c)
			c.free()
	var ground := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(400, 1, 400)
	cs.shape = box
	cs.position.y = -0.5
	ground.add_child(cs)
	lvl.add_child(ground)
	get_root().add_child(lvl)
	current_scene = lvl
	p = lvl.get_node("Foxy3D")
	p.set("max_health", 100)
	if not p.is_in_group("player"):
		p.add_to_group("player")
	p.set("camera_focus_enabled", false)
	hp = p.get_node("Health")
	await frames(10)
	await t_setup()
	await t_mantis()
	await t_warden()
	await t_beacon()
	await t_twins()
	await t_brood()
	await t_mirage()
	await t_menhir()
	await t_salamander()
	await t_leech()
	await t_vulture()
	print("DONE fails=%d" % fails)
	quit(1 if fails > 0 else 0)


func t_setup() -> void:
	print("— nạp model / thông số / bảng rơi")
	var o := next_origin()
	put_player(o + Vector3(0, 0, 30))
	var list := [
		["res://entities/enemies/forest/sickle_mantis.gd", 1.35, "amber", 2],
		["res://entities/enemies/forest/bramble_warden.gd", 1.55, "amber", 3],
		["res://entities/enemies/desert/desert_beacon_eye.gd", 1.2, "sand_gem", 2],
		["res://entities/enemies/desert/desert_twin_linker.gd", 1.1, "sand_gem", 1],
		["res://entities/enemies/swamp/swamp_brood_mother.gd", 1.35, "swamp_scale", 3],
		["res://entities/enemies/swamp/swamp_mirage_wisp.gd", 0.9, "swamp_scale", 2],
		["res://entities/enemies/mountain/mountain_menhir_caller.gd", 1.0, "amber", 4],
		["res://entities/enemies/mountain/mountain_ember_salamander.gd", 1.3, "amber", 3],
	]
	for i in list.size():
		var it: Array = list[i]
		var e := spawn(it[0], o + Vector3(i * 4.0, 0, 0))
		e.detect_radius = 0.0
		await frames(2)
		var clips_ok := e.anim != null
		for c in [&"Idle", &"Move", &"Alert", &"Telegraph", &"Attack", &"Hurt", &"Stun", &"Faint", &"Flee"]:
			clips_ok = clips_ok and e.anim.has_animation(c)
		check(e.model != null and clips_ok, "%s: model + đủ 9 clip" % e.display_name)
		check(is_equal_approx(e.total_scale(), it[1]), "%s: cỡ theo file thông số (%.2f)" % [e.display_name, e.total_scale()])
		var drop := GameMaterials.enemy_drop(e)
		check(drop[0] == it[2] and int(drop[1]) == it[3], "%s: rơi %s × %d (%s)" % [e.display_name, it[2], it[3], drop])
		if e is ForestBrambleWarden:
			check(e.anim.has_animation(&"Guard"), "Gác Gai: có clip Guard (thế thủ)")
	check(int(GameMaterials.DROPS.get("swamp_brood_egg", -1)) == 0, "trứng của Mẹ Trứng không rơi nguyên liệu")
	await clear_enemies()


func t_mantis() -> void:
	print("— Bọ Ngựa Liềm")
	var o := next_origin()
	await reset_player(o + Vector3(0, 0, 6.0))
	var e: ForestSickleMantis = spawn("res://entities/enemies/forest/sickle_mantis.gd", o)
	var hp0 := hp.hp
	check(await wait_until(func() -> bool: return e.state == ForestEnemy.State.WINDUP, 300), "thấy Foxy ở 6 m thì gồng ném")
	check(await wait_until(func() -> bool: return e.is_unarmed(), 200), "ném ra 2 lưỡi liềm → tay không")
	check(is_equal_approx(e.damage_multiplier(Vector3.ZERO), e.unarmed_mult), "tay không nhận x%.1f" % e.unarmed_mult)
	put_player(o + Vector3(0, 0, 6.0))
	await wait_until(func() -> bool: return hp.hp < hp0, 120)
	check(hp.hp < hp0, "đứng yên ở chỗ khóa → bị liềm chém (%d → %d)" % [hp0, hp.hp])
	check(await wait_until(func() -> bool: return not e.is_unarmed(), 200), "liềm bay về tay")
	# áp sát → chém chéo thay vì ném
	await reset_player(o + Vector3(0, 0, 30))
	e.global_position = o
	put_player(o + Vector3(0, 0, 1.8))
	e._attack_cd = 0.0
	await wait_until(func() -> bool: return e.state == ForestEnemy.State.WINDUP, 300)
	check(e._slash, "Foxy đứng sát (< %.1f m) → chém chéo" % e.slash_range)
	await clear_enemies()


func t_warden() -> void:
	print("— Gác Gai")
	var o := next_origin()
	await reset_player(o + Vector3(0, 0, 2.2))
	var e: ForestBrambleWarden = spawn("res://entities/enemies/forest/bramble_warden.gd", o)
	check(await wait_until(func() -> bool: return e.is_guarding(), 300), "tới gần thì vào thế thủ")
	var hp0 := hp.hp
	var lost := hit_with(e, &"Sword")
	check(lost == 0.0 and hp.hp < hp0, "chém vào thế thủ: không mất máu, Foxy bị phản (%d → %d)" % [hp0, hp.hp])
	check(hit_with(e, &"Gun") < 10.0 * 0.2, "đạn chỉ gây %d%% lúc thủ" % int(e.guard_ranged_mult * 100))
	hit_with(e, &"Hammer")
	check(e.state == ForestEnemy.State.STUN, "Búa phá thế thủ → choáng")
	await clear_enemies()
	# không phá thủ → hết thủ thì quất roi xoay trúng Foxy đứng trong vòng
	await reset_player(o + Vector3(0, 0, 2.2))
	var e2: ForestBrambleWarden = spawn("res://entities/enemies/forest/bramble_warden.gd", o)
	hp0 = hp.hp
	check(await wait_until(func() -> bool: return e2.state == ForestEnemy.State.RECOVER, 500), "hết thế thủ → quất roi → đứng thở")
	check(hp.hp < hp0, "đứng trong vòng roi thì bị quất (%d → %d)" % [hp0, hp.hp])
	check(is_equal_approx(e2.damage_multiplier(Vector3.ZERO), e2.open_mult), "lúc đứng thở nhận x%.1f" % e2.open_mult)
	await clear_enemies()


func t_beacon() -> void:
	print("— Mắt Hải Đăng")
	var o := next_origin()
	await reset_player(o + Vector3(0, 0, 5.0))
	var e: DesertBeaconEye = spawn("res://entities/enemies/desert/desert_beacon_eye.gd", o)
	var hp0 := hp.hp
	check(await wait_until(func() -> bool: return e.state == ForestEnemy.State.ATTACK, 400), "gồng rồi bắn tia quét")
	put_player(o + Vector3(0, 0, 5.0))
	await wait_until(func() -> bool: return e.state != ForestEnemy.State.ATTACK, 200)
	check(hp.hp < hp0, "đứng dưới đất → tia quét trúng (%d → %d)" % [hp0, hp.hp])
	# lần sau: giữ Foxy lơ lửng cao 1,4 m (nhảy) suốt lúc quét → không trúng
	await reset_player(o + Vector3(0, 0, 5.0))
	e._attack_cd = 0.0
	await wait_until(func() -> bool: return e.state == ForestEnemy.State.WINDUP, 400)
	hp0 = hp.hp
	while e.state == ForestEnemy.State.WINDUP or e.state == ForestEnemy.State.ATTACK:
		put_player(o + Vector3(0, 1.4, 5.0))
		await physics_frame
	check(hp.hp == hp0, "nhảy qua tia → không trúng (%d → %d)" % [hp0, hp.hp])
	await clear_enemies()


func _twins() -> Array:
	return get_nodes_in_group("twin_linker").filter(func(n: Node) -> bool: return not (n as ForestEnemy).is_dead())


func t_twins() -> void:
	print("— Bọ Song Sinh")
	var o := next_origin()
	await reset_player(o + Vector3(0, 0, 7.0))
	var a: DesertTwinLinker = spawn("res://entities/enemies/desert/desert_twin_linker.gd", o + Vector3(-1, 0, 0))
	var b: DesertTwinLinker = spawn("res://entities/enemies/desert/desert_twin_linker.gd", o + Vector3(1, 0, 0))
	check(await wait_until(func() -> bool: return a.linked(), 200), "đặt 2 con cạnh nhau → tự ghép cặp")
	check(a.partner == b and b.partner == a and _twins().size() == 2, "ghép đúng với nhau, không gọi thêm con")
	var hp0 := hp.hp
	await wait_until(func() -> bool: return hp.hp < hp0, 900)
	check(hp.hp < hp0, "dây điện / dây siết trúng Foxy đứng yên (%d → %d)" % [hp0, hp.hp])
	b.take_hit(999.0, Vector3.FORWARD)
	await frames(3)
	check(a._solo and not a.linked(), "hạ một con → con còn lại hóa điên")
	await clear_enemies()
	# một mình (Vô tận) → tự gọi bạn
	await reset_player(o + Vector3(0, 0, 7.0))
	var s: DesertTwinLinker = spawn("res://entities/enemies/desert/desert_twin_linker.gd", o)
	check(await wait_until(func() -> bool: return s.linked(), 200), "chỉ có 1 con → thấy Foxy thì gọi thêm 1 con")
	check(_twins().size() == 2, "đúng 2 con (%d)" % _twins().size())
	await clear_enemies()


func _eggs() -> Array:
	return get_nodes_in_group("brood_egg").filter(func(n: Node) -> bool: return not (n as ForestEnemy).is_dead())


func t_brood() -> void:
	print("— Mẹ Trứng")
	var o := next_origin()
	await reset_player(o + Vector3(0, 0, 6.5))
	var m: SwampBroodMother = spawn("res://entities/enemies/swamp/swamp_brood_mother.gd", o)
	check(await wait_until(func() -> bool: return _eggs().size() >= m.eggs_per_throw, 500), "ném %d trứng quanh Foxy" % m.eggs_per_throw)
	var eggs := _eggs()
	check(eggs.all(func(x: Node) -> bool: return x.has_meta("no_reward") and not (x as ForestEnemy).drops_material),
		"trứng không thưởng / không rơi đồ")
	m.detect_radius = 0.0
	m.set_active(false)
	# dẫm vào trứng
	var egg: SwampBroodEgg = eggs[0]
	await reset_player(egg.global_position + Vector3(0, 0, 3.0))
	var hp0 := hp.hp
	put_player(egg.global_position + Vector3(0, 0.2, 0))
	await frames(4)
	check(not is_instance_valid(egg) and hp.hp < hp0, "dẫm vào trứng → vỡ, mất máu (%d → %d)" % [hp0, hp.hp])
	# để trứng nở
	put_player(o + Vector3(0, 0, 25))
	eggs = _eggs()
	var e2: SwampBroodEgg = eggs[0]
	e2._age = e2.hatch_time - 0.05
	await frames(4)
	var leeches := get_nodes_in_group("enemy").filter(func(n: Node) -> bool: return n is SwampLeech)
	check(not is_instance_valid(e2) and leeches.size() >= 1, "trứng nằm yên quá lâu → nở Đỉa con")
	await clear_enemies()


func t_mirage() -> void:
	print("— Ảo Ảnh Sương")
	var o := next_origin()
	await reset_player(o + Vector3(0, 0, 6.0))
	var w: SwampMirageWisp = spawn("res://entities/enemies/swamp/swamp_mirage_wisp.gd", o)
	check(await wait_until(func() -> bool: return w.clones.size() == w.clone_count, 200), "thấy Foxy → tách %d phân thân" % w.clone_count)
	await frames(3)
	var c: SwampMirageWisp = w.clones[0]
	check(c.has_meta("no_reward") and not c.drops_material, "phân thân không thưởng / không rơi đồ")
	var shadow_off := true
	for mi in c.visual.find_children("*", "GeometryInstance3D", true, false):
		shadow_off = shadow_off and (mi as GeometryInstance3D).cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	check(shadow_off, "phân thân không đổ bóng (cách nhận ra con thật)")
	c.take_hit(10.0, Vector3.FORWARD)
	await frames(2)
	check(not is_instance_valid(c) or c.is_dead(), "phân thân 1 nhát là tan")
	var h0 := w.hp
	w.take_hit(10.0, Vector3.FORWARD)
	check(w.hp == h0 - 10.0 and not w.is_dead(), "con thật mất máu bình thường")
	w._shuffle_t = 0.0
	await frames(3)
	check(w.clones.filter(func(x) -> bool: return is_instance_valid(x) and not x.is_dead()).size() == w.clone_count,
		"đổi chỗ → gọi lại phân thân đã tan")
	var all := w.clones.duplicate()
	w.take_hit(999.0, Vector3.FORWARD)
	await frames(3)
	check(all.all(func(x) -> bool: return not is_instance_valid(x) or (x as ForestEnemy).is_dead()), "hạ con thật → phân thân tan theo")
	await clear_enemies()


func _pillars() -> Array:
	return lvl.get_children().filter(func(n: Node) -> bool: return n is MountainMenhirCaller.MenhirPillar and not n.get("_gone"))


func t_menhir() -> void:
	print("— Thầy Cột Đá")
	var o := next_origin()
	await reset_player(o + Vector3(0, 0, 6.0))
	var m: MountainMenhirCaller = spawn("res://entities/enemies/mountain/mountain_menhir_caller.gd", o)
	check(await wait_until(func() -> bool: return _pillars().size() > 0, 500), "dựng lồng cột đá quanh Foxy")
	await frames(2)
	check(_pillars().size() == m.pillar_count - 1, "lồng chừa đúng 1 khe (%d / %d cột)" % [_pillars().size(), m.pillar_count])
	var pl: MountainMenhirCaller.MenhirPillar = _pillars()[0]
	weapon(&"Hammer")
	pl.on_tail_hit(p.global_position, false)
	weapon(&"Sword")
	check(pl.get("_gone"), "Búa 1 nhát vỡ cột")
	var pl2: MountainMenhirCaller.MenhirPillar = _pillars()[0]
	pl2.on_tail_hit(p.global_position, false)
	pl2.on_tail_hit(p.global_position, false)
	check(not pl2.get("_gone"), "Kiếm 2 nhát chưa vỡ")
	pl2.on_tail_hit(p.global_position, false)
	check(pl2.get("_gone"), "Kiếm nhát thứ 3 vỡ cột")
	check(m.cage_up(), "lồng còn dựng → lần đánh sau ném tảng đá")
	m._attack_cd = 0.0
	await wait_until(func() -> bool: return m.state == ForestEnemy.State.WINDUP, 400)
	check(not m._cage, "lồng đang dựng thì chuyển sang ném đá")
	await clear_enemies()


func t_salamander() -> void:
	print("— Kỳ Nhông Than")
	var o := next_origin()
	await reset_player(o + Vector3(0, 0, 5.0))
	var s: MountainEmberSalamander = spawn("res://entities/enemies/mountain/mountain_ember_salamander.gd", o)
	var hp0 := hp.hp
	check(await wait_until(func() -> bool: return s.state == ForestEnemy.State.ATTACK, 400), "báo đòn xong thì phi vòng")
	await wait_until(func() -> bool: return s.state == ForestEnemy.State.RECOVER, 200)
	var fires := lvl.get_children().filter(func(n: Node) -> bool: return n is MountainEmberSalamander.FirePatch)
	check(fires.size() >= 10, "để lại vệt lửa (%d mảng)" % fires.size())
	check(is_equal_approx(s.damage_multiplier(Vector3.ZERO), s.tired_mult), "phi xong nằm thở nhận x%.1f" % s.tired_mult)
	# đứng trong lửa
	await reset_player(o + Vector3(0, 0, 30))
	var f: Node3D = fires.filter(func(n) -> bool: return is_instance_valid(n))[0] if fires.size() > 0 else null
	if f:
		var h1 := hp.hp
		put_player(f.global_position + Vector3(0, 0.05, 0))
		await frames(4)
		check(hp.hp < h1, "đứng trong vệt lửa thì mất máu (%d → %d)" % [h1, hp.hp])
	await clear_enemies()


func t_leech() -> void:
	print("— Đỉa bám người")
	var o := next_origin()
	await reset_player(o + Vector3(0, 0, 2.0))
	var l: SwampLeech = spawn("res://entities/enemies/swamp/swamp_leech.gd", o)
	l.latch_time = 30.0
	check(await wait_until(func() -> bool: return l.is_latched(), 500), "cắn trúng → bám lên người Foxy")
	var h1 := hp.hp
	await frames(100)
	check(hp.hp < h1 and l.global_position.distance_to(p.global_position) < 1.5, "đang bám: hút máu dần (%d → %d)" % [h1, hp.hp])
	hp.hp = 2
	await frames(150)
	check(hp.hp >= 1, "không hút chết (còn %d)" % hp.hp)
	hp.heal_full()
	l._latch_t = 0.0
	# nhảy lên → rũ ra
	for i in 6:
		put_player(p.global_position + Vector3(0, 1.4, 0) if i == 0 else p.global_position)
		await physics_frame
	await frames(2)
	check(not l.is_latched() and l.state == ForestEnemy.State.STUN, "nhảy lên → rũ đỉa ra, đỉa choáng")
	check(is_equal_approx(l.damage_multiplier(Vector3.ZERO), 1.5), "đỉa bị rũ ra nhận x1,5")
	await clear_enemies()


func _blasts() -> Array:
	return lvl.get_children().filter(func(n: Node) -> bool: return n is EnemyFx.Blast)


func t_vulture() -> void:
	print("— Kền kền thả xương")
	var o := next_origin()
	await reset_player(o + Vector3(0, 0, 6.0))
	var v: DesertVulture = spawn("res://entities/enemies/desert/desert_vulture.gd", o)
	var hp0 := hp.hp
	check(await wait_until(func() -> bool: return v.state == ForestEnemy.State.ATTACK, 500), "báo đòn (dải đỏ) rồi bay ném bom")
	var most := 0
	for i in 120:
		most = maxi(most, _blasts().size())
		await physics_frame
	check(most >= 3, "thả xương nổ dọc đường bay (%d quả cùng lúc)" % most)
	check(hp.hp < hp0, "Foxy đứng trên dải bị nổ trúng (%d → %d)" % [hp0, hp.hp])
	check(await wait_until(func() -> bool: return v.state != ForestEnemy.State.ATTACK, 300), "bay hết dải → đáp xuống nghỉ rồi bay lên")
	await clear_enemies()
