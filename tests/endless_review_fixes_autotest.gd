extends SceneTree

## Các lỗi tìm ra khi rà soát chế độ Vô Tận (12/2026):
## - Đổi vũ khí / tháo lắp đồ cộng máu không hồi máu; Giáp Ảo hết hạn; danh sách tinh anh / có giáp đủ loài Núi.
## - Lốc Quạt tính là Skill E (Nộ 1 lần / lượt); Thiên Phú mốc 3 của Súng / Kiếm có tác dụng.
## - Hỏa Long: mọi nhát của Echo đều tính, nhận là Boss; rồng bay thì năng lượng tự hồi; không mở được túi đồ cốt truyện.
## Chạy: godot --headless --fixed-fps 60 --path . --script res://tests/endless_review_fixes_autotest.gd

const Rules := preload("res://data/endless/endless_rules.gd")
const WEAPONS: Array[StringName] = [&"Fan", &"Gun", &"Hammer", &"Sword"]

var failures: Array[String] = []
var passes := 0
var sm: Node
var erm: Node
var _backup: Dictionary = {}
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


func _new_run(stage: int, boss: StringName) -> void:
	erm.start_new_run(7)
	for w in WEAPONS:
		erm.unlocked_weapons.append(w)
		erm.weapon_talents[w] = 0
		erm.weapon_items[w] = []
	erm.current_weapon = &"Sword"
	erm.stage = stage
	erm.stage_boss = boss
	erm.unlocked_echoes.assign(["echo_sword"])
	erm.main_echo = "echo_sword"


func _run() -> void:
	sm = root.get_node("SaveManager")
	erm = root.get_node("EndlessRunManager")
	_backup_sections()
	await t_arena()
	await t_dragon()
	if current_scene != null:
		current_scene.free()
	paused = false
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


func _close_modals(sc: Node) -> void:
	for m in sc.find_children("*", "Control", true, false):
		if m.has_method("close") and m.get("is_open"):
			m.call("close")
	paused = false


func _dummy(sc: Node, at: Vector3) -> Node3D:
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


func t_arena() -> void:
	print("\n[Sân Vô Tận]")
	_new_run(3, &"pharaoh")
	erm.state = erm.RunState.SHOP
	var sc: Node = load("res://levels/endless/endless_arena.tscn").instantiate()
	root.add_child(sc)
	current_scene = sc
	await steps(10)
	_close_modals(sc)
	foxy = sc.get_node("Player")
	mod = foxy.combat_modifier
	mod.echo_squad.auto_cast = false
	var hn = foxy.health_node

	# máu của đồ
	erm.weapon_items[&"Hammer"] = [{"id": "hammer_seismic_anvil", "star": 3}]
	hn.hp = 10
	hn.changed.emit(10, hn.max_hp)
	for i in 6:
		foxy.switch_weapon(&"Hammer")
		await steps(2)
		foxy.switch_weapon(&"Sword")
		await steps(2)
	check(hn.hp <= 11 and hn.hp >= 9, "đổi vũ khí qua lại 6 lần không hồi máu (10 → %d)" % hn.hp)
	foxy.switch_weapon(&"Hammer")
	await steps(2)
	check(hn.max_hp == 235 and hn.hp >= 21 and hn.hp <= 25, "cầm Búa có đồ: máu tối đa 235, giữ tỉ lệ máu (%d)" % hn.hp)
	erm.bench_items = []
	for i in 4:
		erm.unequip_to_bench(&"Hammer", 0)
		await steps(2)
		erm.equip_from_bench(0, &"Hammer")
		await steps(2)
	check(hn.hp <= 26, "tháo / lắp đồ 4 lần không hồi máu (%d)" % hn.hp)
	var before: int = hn.hp
	erm.add_stat_bonus("max_hp", 20)
	mod.refresh_stats()
	check(hn.hp == before + 20 and hn.max_hp == 255, "thẻ Máu tối đa vẫn hồi ngay phần tăng (%d → %d)" % [before, hn.hp])
	erm.weapon_items[&"Hammer"] = []
	foxy.switch_weapon(&"Sword")

	# giáp ảo
	mod.add_virtual_shield(30.0, 1.0)
	await steps(30)
	check(mod.virtual_shield == 30.0, "Giáp Ảo còn khi chưa hết giờ")
	mod.add_virtual_shield(8.0, 9.0)
	check(mod.virtual_shield == 30.0, "giáp mỏng không thay giáp dày")
	await steps(40)
	check(mod.virtual_shield == 0.0, "Giáp Ảo hết giờ thì mất")

	# tinh anh + giáp
	for id in ["mountain_lava_golem", "mountain_pangolin", "mountain_crystal_golem"]:
		var n: Node = load("res://entities/enemies/mountain/%s.gd" % id).new()
		check(mod.is_armored(n), "%s được tính là có giáp" % id)
		if id == "mountain_lava_golem":
			check(mod.is_elite_or_boss(n), "Golem dung nham được tính là tinh anh")
		n.free()

	# lốc Quạt
	erm.state = erm.RunState.COMBAT_WAVE
	erm.weapon_talents[&"Fan"] = 0
	foxy.global_position = Vector3(0, 0.1, 0)
	foxy.switch_weapon(&"Fan")
	hn.immune = true
	var d := [_dummy(sc, Vector3(0, 0.1, 2.2)), _dummy(sc, Vector3(1.2, 0.1, 2.6))]
	await steps(5)
	foxy.face_direction(Vector3.BACK, true)
	foxy.set_ultimate_charge(0.0)
	foxy.set_passive(20)
	var kinds := {}
	for e in d:
		e.get_node("HurtArea3D").hurt.connect(func(_dir, _dmg) -> void: kinds[String(mod._pending.get("kind", "?"))] = true)
	for i in 10:
		Input.action_press("skill_e")
		await steps(4)
		Input.action_release("skill_e")
		await steps(4)
		if String(foxy.fsm.current_state.name).to_lower() == "skill_e":
			break
	await steps(300)
	check(kinds.keys() == ["skill_e"], "mọi nhịp lốc Quạt tính là Skill E (%s)" % [kinds.keys()])
	check(is_equal_approx(foxy.ultimate_charge, Rules.ULT_GAIN_SKILL), "một lần tung lốc cho đúng %d Nộ (%.0f)" % [Rules.ULT_GAIN_SKILL, foxy.ultimate_charge])

	# Súng mốc 3: đạn cường hóa mạnh hơn 25%
	foxy.switch_weapon(&"Gun")
	var raw := []
	for lv in [2, 3]:
		erm.weapon_talents[&"Gun"] = lv
		mod.refresh_stats()
		mod.begin_hit_source("gun_e", &"Gun")
		raw.append(mod.process_player_hit(d[0].get_node("HurtArea3D"), 100.0))
		mod.end_hit_source()
	check(is_equal_approx(raw[1], raw[0] * 1.25), "Thiên Phú Súng mốc 3: đạn cường hóa ×1,25 (%.1f → %.1f)" % raw)
	mod.begin_hit_source("basic", &"Gun")
	check(is_equal_approx(mod.process_player_hit(d[0].get_node("HurtArea3D"), 100.0), raw[0]), "đạn thường không được cộng 25%")
	mod.end_hit_source()
	mod._pending = {}

	# Kiếm mốc 3: giữ bão kiếm lâu hơn 1,5 s
	foxy.switch_weapon(&"Sword")
	var held := []
	for lv in [2, 3]:
		erm.weapon_talents[&"Sword"] = lv
		await steps(60)
		for e in d:
			e.position = Vector3(0, 0.1, -12)
		foxy.set_passive(10)
		Input.action_press("skill_e")
		var t := 0
		await steps(5)
		while t < 900 and foxy.get_passive() > 0:
			await physics_frame
			t += 1
		Input.action_release("skill_e")
		held.append(t / 60.0)
		await steps(90)
	check(absf(held[1] - held[0] - 1.5) < 0.15, "Thiên Phú Kiếm mốc 3: giữ bão kiếm lâu hơn 1,5 s (%.2f → %.2f)" % held)
	current_scene = null
	sc.free()


func t_dragon() -> void:
	print("\n[Hỏa Long]")
	_new_run(1, &"dragon")
	erm.round_index = 5
	erm.state = erm.RunState.SHOP
	change_scene_to_file("res://levels/endless/endless_arena.tscn")
	for i in 600:
		await process_frame
		if current_scene != null and current_scene.is_node_ready():
			break
	await steps(5)
	check(current_scene.start_round(), "vào trận Hỏa Long trong sân")
	await steps(3)
	var dragon = current_scene.get_node("EndlessBossBridge").boss
	foxy = current_scene.get_node("Player")
	mod = foxy.combat_modifier
	mod.echo_squad.auto_cast = false
	foxy.health_node.immune = true
	await steps(20)
	foxy.global_position = Vector3(0, 0.6, 12)
	for i in 900:
		await physics_frame
		if dragon._parts_on and not foxy.cinematic_lock and dragon._can_be_hit() and dragon.act != dragon.Act.ROAR:
			break
	var part: Node3D = null
	for q in dragon._parts:
		if q.active and (part == null or q.global_position.y < part.global_position.y):
			part = q
	check(mod.is_elite_or_boss(part), "điểm trúng của Hỏa Long được tính là Boss")
	check(mod.enemies_near(part.global_position, 8.0).size() == 1, "vùng nổ chỉ lấy 1 điểm trúng của rồng")
	foxy.global_position = part.global_position + Vector3(0, 0, 4)
	foxy.global_position.y = 0.5
	var e = mod.echo_squad.echoes[0]
	var h0: float = dragon.hp
	e.cast_active_skill()
	var lost: float = h0 - dragon.hp
	check(e.hits_dealt == 4 and lost >= e.last_damage * 4.0 * 0.75, "Kiếm Ảnh chém rồng: 4 nhát đều tính (mất %.0f, mỗi nhát %.1f)" % [lost, e.last_damage])
	check(mod.missing_hp(part) >= lost - 0.1, "Vương Miện đọc được máu đã mất của rồng")

	var gm := root.get_node("GameManager")
	check(not gm.toggle_inventory() and not gm.toggle_skill_tree() and not paused, "không mở được túi đồ / cây kỹ năng cốt truyện trong màn Boss")
	var fb := current_scene.find_child("HudFeedback", true, false)
	if fb != null:
		check(not fb.bag.visible and not fb.skill_btn.visible, "nút túi đồ / cây kỹ năng ẩn trong màn Boss")

	foxy.set_passive(0)
	await steps(200)
	check(foxy.get_passive() == 0, "rồng ở dưới đất: năng lượng không tự hồi")
	for i in 1200:
		await physics_frame
		if dragon.stage == dragon.Stage.P1 and dragon._can_be_hit():
			dragon._apply_damage(99999.0)
		if dragon.is_airborne() and dragon.act == dragon.Act.HOVER:
			break
	foxy.set_passive(0)
	await steps(roundi(Rules.AIR_BOSS_ENERGY_INTERVAL * 60.0 * 3.0) + 3)
	check(foxy.get_passive() >= 2, "rồng đang bay: năng lượng tự hồi (%d sau 3 nhịp)" % foxy.get_passive())
