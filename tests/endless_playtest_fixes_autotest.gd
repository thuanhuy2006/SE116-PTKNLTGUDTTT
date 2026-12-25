extends SceneTree

## Các lỗi tìm ra khi cho bot chơi thử cân bằng chế độ Vô Tận (12/2026):
## - Tung R đúng lúc đang khựng đòn: thời gian phải trở lại bình thường (trước đây kẹt ở 8% tốc độ).
## - Đạn của R Súng tính là đòn R (không tự nạp Nộ), đạn chém lướt tính là chém lướt.
## - Chỉ có Súng thì không gặp Mạt Từ Thạch (hút mọi đạn – không hạ được).
## - Phân thân Ảo Ảnh Sương đánh bằng con thật (sát thương không nhân theo Giai đoạn 2 lần).
## - Thẻ Thiên Phú cùng vũ khí trong quầy đổi giá theo mốc vừa mua.
## - Chỉ còn quái ẩn nấp thì chúng tự chui ra.
## Chạy: godot --headless --fixed-fps 60 --path . --script res://tests/endless_playtest_fixes_autotest.gd

const Rules := preload("res://data/endless/endless_rules.gd")
const WEAPONS: Array[StringName] = [&"Fan", &"Gun", &"Hammer", &"Sword"]

var failures: Array[String] = []
var passes := 0
var sm: Node
var erm: Node
var _backup: Dictionary = {}
var sc: Node
var foxy
var mod


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
	else:
		failures.append(label)
	print("  PASS  " if ok else "  FAIL  ", label)


func steps(n: int) -> void:
	for i in n:
		await physics_frame


func _run() -> void:
	sm = root.get_node("SaveManager")
	erm = root.get_node("EndlessRunManager")
	_backup_sections()
	t_talent_price()
	t_gun_only_pool()
	await _open_arena()
	await t_hidden_wake()
	await t_mirage_damage()
	await t_gun_hit_kind()
	await t_ult_during_hitstop()
	Engine.time_scale = 1.0
	paused = false
	current_scene = null
	sc.free()
	erm.leave_run()
	_restore_sections()
	print("\nKẾT QUẢ: %d PASS, %d FAIL" % [passes, failures.size()])
	quit(1 if not failures.is_empty() else 0)


func _backup_sections() -> void:
	var cfg: ConfigFile = sm.get("_cfg")
	for sec in ["endless_run", "endless_record"]:
		var d := {}
		if cfg.has_section(sec):
			for k in cfg.get_section_keys(sec):
				d[k] = cfg.get_value(sec, k)
				sm.set_value(sec, k, null)
		_backup[sec] = d


func _restore_sections() -> void:
	var cfg: ConfigFile = sm.get("_cfg")
	for sec in ["endless_run", "endless_record"]:
		if cfg.has_section(sec):
			for k in cfg.get_section_keys(sec):
				sm.set_value(sec, k, null)
		for k in _backup[sec]:
			sm.set_value(sec, k, _backup[sec][k])


func _new_run(stage: int, weapons: Array[StringName]) -> void:
	erm.start_new_run(7)
	for w in weapons:
		erm.unlocked_weapons.append(w)
		erm.weapon_talents[w] = 0
		erm.weapon_items[w] = []
	erm.current_weapon = weapons[-1]
	erm.stage = stage
	erm.stage_boss = &"pharaoh"
	erm.state = erm.RunState.SHOP


func _talent(weapon: String, locked: bool = false) -> Dictionary:
	return {"kind": "talent", "id": weapon, "weapon": weapon, "rarity": 0, "cost": 4, "sold": false, "locked": locked}


func t_talent_price() -> void:
	print("\n[Giá Thiên Phú]")
	_new_run(1, [&"Sword", &"Fan"] as Array[StringName])
	erm.gold = 200
	erm.locked_shop_offers = [_talent("Sword"), _talent("Sword", true), _talent("Fan"), _talent("Sword"), _talent("Sword")]
	erm.buy_offer(0)
	var o: Array = erm.locked_shop_offers
	check(int(o[1].cost) == Rules.TALENT_COSTS[1] and int(o[3].cost) == Rules.TALENT_COSTS[1],
		"mua mốc 1 (4 Vàng) → thẻ Kiếm còn lại lên giá mốc 2 (%d, %d)" % [int(o[1].cost), int(o[3].cost)])
	check(int(o[1].rarity) == 1, "độ hiếm của thẻ cũng theo mốc 2")
	check(int(o[2].cost) == Rules.TALENT_COSTS[0], "thẻ Thiên Phú của vũ khí khác giữ nguyên giá")
	check(bool(o[1].locked), "thẻ đang khóa vẫn khóa")
	for i in [1, 3, 4]:
		erm.buy_offer(i)
	check(200 - int(erm.gold) == 4 + 6 + 8 + 10, "mua liền 4 mốc tốn đúng 28 Vàng (%d)" % (200 - int(erm.gold)))
	# bản lưu cũ giữ thẻ khóa với giá mốc đầu
	erm.locked_shop_offers = [_talent("Sword", true)]
	var d: Dictionary = erm.to_save_dict()
	erm.from_save_dict(d)
	check(int(erm.locked_shop_offers[0].cost) == Rules.TALENT_COSTS[4], "bản lưu cũ: thẻ khóa tính lại giá mốc 5 (%d)" % int(erm.locked_shop_offers[0].cost))


func t_gun_only_pool() -> void:
	print("\n[Mạt Từ Thạch]")
	var d: Node = load("res://entities/endless/endless_wave_director.gd").new()
	root.add_child(d)
	var r := RandomNumberGenerator.new()
	for only_gun in [true, false]:
		var owned: Array[StringName] = [&"Gun"]
		if not only_gun:
			owned.push_front(&"Sword")
		_new_run(4, owned)
		r.seed = 11
		d.rng.seed = 11
		d.stage = 4
		var n := 0
		for i in 150:
			for rd in [1, 2, 3, 4]:
				for e in d.build_wave_plan(4, rd, r):
					n += 1 if String(e.id) == "mountain_lodestone_mite" else 0
			n += 1 if String(d._minion_entry().id) == "mountain_lodestone_mite" else 0
		if only_gun:
			check(n == 0, "chỉ có Súng: không gặp Mạt Từ Thạch (%d lần trong 600 trận)" % n)
		else:
			check(n > 0, "có thêm vũ khí khác: vẫn gặp Mạt Từ Thạch (%d lần)" % n)
	d.free()


func _open_arena() -> void:
	_new_run(5, WEAPONS)
	sc = load("res://levels/endless/endless_arena.tscn").instantiate()
	root.add_child(sc)
	current_scene = sc
	await steps(10)
	sc.close_ui()
	paused = false
	sc._sync_player_weapons()
	foxy = sc.get_node("Player")
	mod = foxy.combat_modifier
	mod.echo_squad.auto_cast = false
	foxy.health_node.immune = true
	erm.state = erm.RunState.COMBAT_WAVE


func _wave(ids: Array, stage: int) -> void:
	sc.director.start_wave(stage, 1)
	var q: Array[Dictionary] = []
	for id in ids:
		var entry: Dictionary = sc.director.pool.entry_for_script("res://entities/enemies/%s.gd" % id).duplicate()
		entry["sub_wave"] = 0
		q.append(entry)
	sc.director._queue = q


func t_hidden_wake() -> void:
	print("\n[Quái ẩn nấp]")
	foxy.global_position = Vector3(0, 0.1, 0)
	_wave(["desert/desert_sand_viper", "mountain/mountain_bat", "forest/rabbit"], 1)
	sc.director.spawn_radius_min = 12.0
	await steps(90)
	var alive: Array = sc.director.alive_enemies()
	var hidden := alive.filter(func(e) -> bool: return e.is_ambush_hidden())
	check(alive.size() == 3 and hidden.size() == 2, "Rắn cát + Dơi đang ẩn, Thỏ thì không (%d / %d)" % [hidden.size(), alive.size()])
	await steps(300)
	check(hidden.all(func(e) -> bool: return is_instance_valid(e) and e.is_ambush_hidden()), "còn quái khác thì vẫn ẩn")
	for e in alive:
		if not hidden.has(e):
			e.take_hit(99999.0, Vector3.BACK)
	await steps(150)
	check(hidden.all(func(e) -> bool: return not is_instance_valid(e) or not e.is_ambush_hidden()), "chỉ còn quái ẩn nấp → tự chui ra")
	sc.director.clear_wave()
	await steps(3)


func t_mirage_damage() -> void:
	print("\n[Ảo Ảnh Sương]")
	_wave(["swamp/swamp_mirage_wisp"], 10)
	var clones: Array = []
	for i in 400:
		await physics_frame
		clones = sc.director.alive_enemies().filter(func(e) -> bool: return bool(e.get("is_clone")))
		if clones.size() >= 2:
			break
	await steps(3)
	var real: Array = sc.director.alive_enemies().filter(func(e) -> bool: return not bool(e.get("is_clone")))
	check(clones.size() == 2 and real.size() == 1, "con thật tách 2 phân thân")
	var expect := roundi(10.0 * Rules.enemy_dmg_mult(10))
	for e in real + clones:
		check(int(e.damage) == expect, "%s gây %d (cần %d)" % ["phân thân" if e.is_clone else "con thật", int(e.damage), expect])
	sc.director.clear_wave()
	await steps(3)


func _dummy(at: Vector3) -> Node3D:
	var e: Node3D = load("res://entities/enemies/forest/rabbit.gd").new()
	e.set("weapon_reactions", false)
	e.set("knockback_immune", true)
	e.set("interruptible", false)
	e.set("patrol_radius", 0.0)
	e.position = at
	sc.add_child(e)
	e.set("detect_radius", 0.1)
	e.set("max_hp", 1e6)
	e.set("hp", 1e6)
	return e


func t_gun_hit_kind() -> void:
	print("\n[Đạn Súng]")
	foxy.touch_mode = true
	foxy.global_position = Vector3(0, 0.1, 0)
	foxy.switch_weapon(&"Gun")
	var e := _dummy(Vector3(0, 0.1, 5))
	await steps(5)
	var kinds := {}
	e.get_node("HurtArea3D").hurt.connect(func(_dir, _dmg) -> void: kinds[String(mod._pending.get("kind", "?"))] = true)
	for enhanced in [false, true]:
		kinds.clear()
		foxy.global_position = Vector3(0, 0.1, 0)
		e.global_position = Vector3(0, 0.1, 5)
		e.velocity = Vector3.ZERO
		await steps(30)
		foxy.set_passive(20)
		foxy.set_gun_enhanced(enhanced)
		foxy.face_direction(Vector3.BACK, true)
		foxy.set_ultimate_charge(100.0)
		Input.action_press("ultimate")
		await steps(3)
		Input.action_release("ultimate")
		check(foxy.ultimate_charge == 0.0, "vào R thì Nộ về 0")
		for i in 900:
			await physics_frame
			if String(foxy.fsm.current_state.name) != "Ultimate":
				break
		await steps(20)
		check(kinds.keys() == ["ult"] and foxy.ultimate_charge == 0.0,
			"R Súng%s không tự nạp Nộ (%.0f Nộ, đòn tính là %s)" % [" lúc bật đạn cường hóa" if enhanced else "", foxy.ultimate_charge, kinds.keys()])
	foxy.set_gun_enhanced(false)
	# đạn chém lướt / đạn thường
	for kind in ["dash", "basic"]:
		kinds.clear()
		foxy.global_position = Vector3(0, 0.1, 0)
		e.global_position = Vector3(0, 0.1, 5)
		await steps(5)
		mod.force_attack_kind = kind
		var b: Node3D = foxy.spawn_gun_bullet(Vector3.BACK)
		mod.force_attack_kind = ""
		b.global_position = Vector3(0, 0.9, 1)
		await steps(30)
		check(kinds.keys() == [kind], "đạn bắn lúc %s tính là %s (%s)" % [kind, kind, kinds.keys()])
	e.queue_free()
	await steps(3)


func t_ult_during_hitstop() -> void:
	print("\n[R lúc đang khựng đòn]")
	var e := _dummy(Vector3(0, 0.1, 3))
	for w in WEAPONS:
		foxy.switch_weapon(w)
		foxy.global_position = Vector3(0, 0.1, 0)
		Engine.time_scale = 1.0
		await steps(40)
		foxy.set_ultimate_charge(100.0)
		foxy.trigger_hitstop(0.12, 0.08)
		var before := Engine.time_scale
		Input.action_press("ultimate")
		await steps(3)
		Input.action_release("ultimate")
		var left := -1
		for i in 1500:
			await physics_frame
			if left < 0 and String(foxy.fsm.current_state.name) != "Ultimate":
				left = i
			if left >= 0 and i > left + 30:
				break
		check(before < 0.1 and left >= 0 and is_equal_approx(Engine.time_scale, 1.0),
			"%s: khựng %.2f → tung R → xong chiêu thời gian về %.2f" % [w, before, Engine.time_scale])
		Engine.time_scale = 1.0
		for i in 900:
			if String(foxy.fsm.current_state.name) != "Ultimate" and not foxy.is_thunder_awakened():
				break
			await physics_frame
	e.queue_free()
