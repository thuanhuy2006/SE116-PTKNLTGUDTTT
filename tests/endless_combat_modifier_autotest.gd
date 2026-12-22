extends SceneTree

## Kiểm tra tự động TICKET-02 – EndlessCombatModifier + hook Foxy3D / PlayerHealth / Ultimate / HurtArea3D:
## - Cốt truyện (không có run): mọi hook no-op (không modifier, đổi mọi vũ khí, sát thương nguyên vẹn, cutscene vẫn chiếu).
## - Endless: allowed_weapons khóa vũ khí chưa mở, Base Proc ATK = 10 độc lập Búa, Chí mạng + tràn Chí mạng,
##   hiệu ứng 12 Trang bị (1★ vs 3★), Tim Phượng Hoàng cứu chết 1 lần / trận, Thiên Phú 5 mốc × 4 vũ khí,
##   Nộ Ultimate 0 → 100 theo luật Endless, bỏ qua cutscene 9,5 s.
## Chạy: godot --headless --fixed-fps 60 --path . --script res://tests/endless_combat_modifier_autotest.gd

const Rules := preload("res://data/endless/endless_rules.gd")
const Catalog := preload("res://data/endless/endless_catalog.gd")
const DUMMY_SCRIPT := preload("res://tests/endless_test_dummy.gd")
const TEST_SCENE := "res://tests/foxy_3d_test.tscn"
const ALL_WEAPONS: Array[StringName] = [&"Sword", &"Fan", &"Gun", &"Hammer"]

var failures: Array[String] = []
var passes: int = 0
var sm: Node
var erm: Node
var scene: Node3D
var foxy
var mod
var dummies: Array = []
var _backup: Dictionary = {}


func _initialize() -> void:
	_run.call_deferred()


func check(cond: bool, label: String) -> void:
	if cond:
		passes += 1
		print("  PASS  ", label)
	else:
		failures.append(label)
		print("  FAIL  ", label)


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func near(a: float, b: float, eps: float = 0.01) -> bool:
	return absf(a - b) <= eps


func _run() -> void:
	sm = root.get_node_or_null("SaveManager")
	erm = root.get_node_or_null("EndlessRunManager")
	check(sm != null and erm != null, "có autoload SaveManager + EndlessRunManager")
	if sm == null or erm == null:
		_finish()
		return
	_backup_sections()
	await t_story_noop()
	await t_attach()
	t_proc_atk()
	t_crit()
	await t_items()
	await t_weapon_tags_and_new_items()
	await t_talents()
	await t_ultimate_charge()
	await t_root_aegis_and_states()
	await t_skip_cutscene()
	_cleanup_scene()
	erm.leave_run()
	_restore_sections()
	_finish()


func _finish() -> void:
	Catalog.clear_cache()
	print("")
	print("KẾT QUẢ: %d PASS, %d FAIL" % [passes, failures.size()])
	for f in failures:
		print("  - ", f)
	quit(1 if failures.size() > 0 else 0)


# --- Save của người chơi: chỉ đụng section Endless rồi trả lại nguyên trạng ---------------

func _backup_sections() -> void:
	var cfg: ConfigFile = sm.get("_cfg")
	for sec in ["endless_run", "endless_record", "progress"]:
		var d := {}
		if cfg.has_section(sec):
			for k in cfg.get_section_keys(sec):
				d[k] = cfg.get_value(sec, k)
		_backup[sec] = d


func _restore_sections() -> void:
	var cfg: ConfigFile = sm.get("_cfg")
	for sec in ["endless_run", "endless_record"]:
		if cfg.has_section(sec):
			for k in cfg.get_section_keys(sec):
				sm.set_value(sec, k, null)
		for k in _backup[sec]:
			sm.set_value(sec, k, _backup[sec][k])


# --- Dựng cảnh ---------------------------------------------------------------------------

func _load_scene() -> void:
	scene = (load(TEST_SCENE) as PackedScene).instantiate()
	root.add_child(scene)
	foxy = scene.get_node("Foxy3D")
	await frames(6)
	foxy.fsm.change_state(foxy.fsm.states.idle)
	await frames(3)


func _cleanup_scene() -> void:
	for d in dummies:
		if is_instance_valid(d):
			d.free()
	dummies.clear()
	if scene != null and is_instance_valid(scene):
		scene.free()
	scene = null
	foxy = null
	mod = null
	paused = false


func _clear_dummies() -> void:
	for d in dummies:
		if is_instance_valid(d):
			d.free()
	dummies.clear()


func _dummy(offset: Vector3) -> Node3D:
	var d: Node3D = DUMMY_SCRIPT.new()
	scene.add_child(d)
	d.global_position = foxy.global_position + offset
	dummies.append(d)
	return d


## Một đòn của Foxy vào bia qua HurtArea3D (đi đúng đường hook). Trả sát thương bia nhận.
## Quái Rừng thật (Thỏ) đứng yên cạnh Foxy để thử apply_slow.
func _rabbit(offset: Vector3) -> Node3D:
	var r: Node3D = load("res://entities/enemies/forest/rabbit.gd").new()
	scene.add_child(r)
	r.global_position = foxy.global_position + offset
	dummies.append(r)
	return r


## Quãng đi theo trục x trong 1 khung khi muốn chạy 4 m/s (đo trực tiếp _move của ForestEnemy).
func _step_x(r: Node3D) -> float:
	r.velocity = Vector3(4.0, 0.0, 0.0)
	var x0: float = r.global_position.x
	r._move(Vector3(4.0, 0.0, 0.0), 1.0 / 60.0)
	return r.global_position.x - x0


func hit(d: Node3D, raw: float = 10.0, kind: String = "basic") -> float:
	if mod != null:
		mod.force_attack_kind = kind
	var before: int = d.received.size()
	d.hurt_area.take_damage(Vector3.FORWARD, raw)
	if mod != null:
		mod.force_attack_kind = ""
	return float(d.received[before]) if d.received.size() > before else -1.0


## Xóa phần hồi còn giữ lại từ đòn trước (trần mỗi giây, phần lẻ).
func _fresh_steal() -> void:
	mod._steal_spent = 0.0
	mod._steal_carry = 0.0


func equip(item_id: String, star: int, weapon: StringName = &"Sword") -> void:
	erm.weapon_items[weapon] = [Rules.make_item(item_id, star)] if item_id != "" else []
	mod.reset_fight()
	mod.refresh_stats()


func set_stat(key: String, value: float) -> void:
	if value == 0.0:
		erm.stat_bonuses.erase(key)
	else:
		erm.stat_bonuses[key] = value
	mod.refresh_stats()


func set_talent(weapon: StringName, lv: int) -> void:
	erm.weapon_talents[weapon] = lv
	mod.refresh_stats()


# --- [1] Cốt truyện: hook no-op ----------------------------------------------------------

func t_story_noop() -> void:
	print("[1] Cốt truyện – mọi hook Endless là no-op")
	erm.leave_run()
	await _load_scene()
	var d := _dummy(Vector3(2, 0, 0))
	check(foxy.combat_modifier == null and foxy.get_node_or_null("EndlessCombatModifier") == null,
		"không có run → Foxy3D không gắn EndlessCombatModifier")
	check(foxy.allowed_weapons.is_empty(), "allowed_weapons rỗng (mọi vũ khí như cũ)")
	check(foxy.switch_weapon(&"Hammer") and foxy.switch_weapon(&"Fan") and foxy.switch_weapon(&"Sword"),
		"đổi được mọi vũ khí")
	check(near(hit(d, 10.0), 10.0), "đòn 10 ST vào quái giữ nguyên 10")
	check(near(foxy.get_attack_speed_mult(), 1.0) and near(foxy._endless_param(&"fan_tornado_duration", 3.0), 3.0),
		"tốc đánh 1.0, tham số chiêu giữ nguyên")
	foxy.set_ultimate_charge(0.0)
	foxy.add_ultimate_charge(25.0)
	check(near(foxy.ultimate_charge, 25.0), "Nộ tích bình thường từ add_ultimate_charge (hạ quái)")
	var h = foxy.health_node
	h.max_hp = 100
	h.hp = 100
	h._invuln = 0.0
	h.damage(30, foxy.global_position + Vector3.FORWARD)
	check(h.hp == 70, "PlayerHealth trừ đúng 30 máu (không giảm sát thương)")
	var rb := _rabbit(Vector3(0, 0, 4))
	await frames(2)
	var free_step := _step_x(rb)
	check(free_step > 0.05, "Thỏ đi được (%.3f m / khung)" % free_step)
	foxy.apply_enemy_slow(rb, 2.0, 0.55)
	check(near(float(rb.endless_slow_timer), 0.0) and near(_step_x(rb), free_step, 0.002),
		"ForestEnemy.apply_slow là no-op ở Cốt truyện (Búa không làm chậm – giữ cân bằng cũ)")
	check(foxy.get_passive_hold_cost(&"Sword") == 8 and foxy.get_passive_e_cost(&"Sword") == 6
		and foxy.get_passive_gain_for_hit(&"Sword") == 3, "Nội tại: giá / lượng nhận như cũ")
	# Ultimate Cốt truyện vẫn chiếu cutscene (dừng map)
	h._invuln = 0.0
	foxy.set_ultimate_charge(100.0)
	foxy.fsm.change_state(foxy.fsm.states.ultimate)
	await frames(3)
	var ult = foxy.fsm.states.ultimate
	check(not ult.cutscene_skipped and ult._cutscene_layer != null and paused,
		"Ultimate Cốt truyện vẫn chiếu cutscene và dừng map")
	foxy.fsm.change_state(foxy.fsm.states.idle)
	await frames(3)
	check(not paused, "thoát Ultimate → bỏ dừng map")
	_cleanup_scene()


# --- [2] Gắn vào run Endless ----------------------------------------------------------------

func t_attach() -> void:
	print("[2] Run Endless – gắn modifier, khóa vũ khí")
	var cfg: ConfigFile = sm.get("_cfg")
	for k in (cfg.get_section_keys("endless_run") if cfg.has_section("endless_run") else []):
		sm.set_value("endless_run", k, null)
	erm.start_new_run(7)
	erm.choose_weapon(&"Sword")
	erm.augment_choices[0] = "scholar"  # Lõi kinh tế, không ảnh hưởng chỉ số combat
	erm.choose_augment(0)
	erm.unlocked_weapons.append(&"Gun")
	erm.weapon_talents[&"Gun"] = 0
	erm.weapon_items[&"Gun"] = []
	erm.start_combat()
	var saved_weapon = sm.get_value("progress", "current_weapon", "<none>")
	await _load_scene()
	mod = foxy.combat_modifier
	check(mod != null and foxy.get_node_or_null("EndlessCombatModifier") == mod, "run đang chạy → Foxy3D tự gắn modifier")
	check(erm.combat_modifier == mod, "EndlessRunManager trỏ tới modifier (HurtArea3D tra qua đây)")
	var want: Array[StringName] = [&"Sword", &"Gun"]
	check(foxy.allowed_weapons == want, "allowed_weapons = vũ khí đã mở (Kiếm, Súng)")
	check(not foxy.switch_weapon(&"Hammer") and not foxy.switch_weapon(&"Fan"), "Búa / Quạt chưa mở → không đổi được")
	check(foxy.switch_weapon(&"Gun") and foxy.current_weapon == &"Gun" and erm.current_weapon == &"Gun",
		"đổi sang Súng (đã mở), run ghi lại vũ khí đang cầm")
	check(sm.get_value("progress", "current_weapon", "<none>") == saved_weapon,
		"đổi vũ khí trong Endless không ghi progress/current_weapon")
	foxy.switch_weapon(&"Sword")
	check(foxy.health_node.max_hp == 100 and foxy.health_node.hp == 100, "máu Foxy theo run (100 / 100)")
	check(foxy.ultimate_requires_charge and near(foxy.ultimate_charge, 0.0), "Endless bắt đầu với Nộ 0 / 100")


# --- [3] Base Proc ATK --------------------------------------------------------------------------

func t_proc_atk() -> void:
	print("[3] Base Proc ATK = 10 × atk_mult, độc lập vũ khí")
	check(near(mod.proc_atk(), 10.0), "Base Proc ATK = 10")
	var old: int = foxy.hammer_damage
	foxy.hammer_damage = 999
	mod.refresh_stats()
	check(near(mod.proc_atk(), 10.0), "đổi hammer_damage không đổi Base Proc ATK")
	foxy.hammer_damage = old
	set_stat("atk_pct", 0.5)
	check(near(mod.proc_atk(), 15.0) and near(mod.atk_mult, 1.5), "+50% ATK → Base Proc ATK 15")
	var d := _dummy(Vector3(2, 0, 0))
	check(near(hit(d, 10.0), 15.0), "đòn 10 ST × 1.5 = 15")
	set_stat("atk_pct", 0.0)


# --- [4] Chí mạng -------------------------------------------------------------------------------

func t_crit() -> void:
	print("[4] Chí mạng + tràn Chí mạng")
	_clear_dummies()
	var d := _dummy(Vector3(2, 0, 0.5))
	check(near(mod.crit_chance, 0.0) and near(mod.crit_dmg, 1.5), "gốc: 0% Chí mạng, ST Chí mạng 150%")
	set_stat("crit_rate", 1.0)
	check(near(hit(d, 10.0), 15.0) and bool(mod.last_hit.is_crit), "100% Chí mạng: 10 → 15 (×1.5)")
	set_stat("crit_dmg", 0.5)
	check(near(hit(d, 10.0), 20.0), "+50% ST Chí mạng: 10 → 20")
	set_stat("crit_dmg", 0.0)
	set_stat("crit_rate", 1.4)
	check(near(mod.crit_chance, 1.0) and near(mod.crit_dmg, 1.7), "140% Chí mạng → trần 100%, dư 40% × 0.5 → ST Chí mạng 170%")
	set_stat("crit_rate", 0.0)
	set_stat("passive_gain_pct", 5.0)
	check(near(mod.passive_gain_mult, 2.0), "Hồi năng lượng tối đa 200%% (%.2f)" % mod.passive_gain_mult)
	set_stat("passive_gain_pct", 0.0)
	set_stat("damage_reduction", 5.0)
	check(near(mod.damage_reduction, 0.6), "Giảm sát thương nhận tối đa 60%% (%.2f)" % mod.damage_reduction)
	set_stat("damage_reduction", 0.0)
	set_stat("lifesteal_pct", 5.0)
	check(near(mod.lifesteal_ratio, 0.25), "Hút máu tối đa 25%")
	set_stat("lifesteal_pct", 0.0)
	check(not bool(mod.modify_outgoing_damage(10.0, &"Sword", d, true, false, false, false).is_crit),
		"0% Chí mạng → không bao giờ chí mạng")


# --- [5] 12 Trang bị --------------------------------------------------------------------------

func t_items() -> void:
	print("[5] Hiệu ứng 12 Trang bị (1★ vs 3★)")
	_clear_dummies()
	var a := _dummy(Vector3(2, 0, 0))
	var b := _dummy(Vector3(3, 0, 0))
	var c := _dummy(Vector3(2, 0, 1))
	var h = foxy.health_node

	# Huy Hiệu Bền Bỉ: giảm 6% / 18%, +20 Max HP × sao
	equip("badge_endurance", 1)
	check(mod.modify_incoming_damage(100) == 94 and h.max_hp == 120, "Huy Hiệu 1★: 100 → 94, Max HP 120")
	h.hp = 100
	h._invuln = 0.0
	h.damage(50, foxy.global_position + Vector3.FORWARD)
	check(h.hp == 53, "PlayerHealth: đòn 50 chỉ mất 47 (thực tế còn %d)" % h.hp)
	equip("badge_endurance", 3)
	check(mod.modify_incoming_damage(100) == 82 and h.max_hp == 160, "Huy Hiệu 3★: 100 → 82, Max HP 160")
	equip("", 1)
	check(h.max_hp == 100, "tháo Trang bị → Max HP về 100")

	# Đá Mài: +10% ATK × sao, đòn thường +4 / +12 ST chuẩn
	equip("whetstone", 1)
	check(near(hit(a, 10.0), 15.0), "Đá Mài 1★: 10 × 1.1 + 4 = 15")
	check(near(hit(a, 10.0, "skill_e"), 11.0), "Đá Mài: Skill E không cộng ST chuẩn (11)")
	equip("whetstone", 3)
	check(near(hit(a, 10.0), 25.0), "Đá Mài 3★: 10 × 1.3 + 12 = 25")

	# Lông Vũ: hút máu 3%, sau lướt +12% / +36% sát thương, KHÔNG nhanh hơn
	equip("swift_feather", 1)
	check(near(mod.lifesteal_ratio, 0.03) and near(mod.atk_mult, 1.0), "Lông Vũ 1★: hút máu 3%")
	mod.on_dash_near_enemy()
	check(near(mod.atk_mult, 1.12) and near(mod.atk_speed_mult, 1.0) and near(mod.move_speed_mult, 1.0),
		"Lông Vũ 1★: lướt xong +12% sát thương, tốc đánh / tốc chạy không đổi")
	equip("swift_feather", 3)
	mod.on_dash_near_enemy()
	check(near(mod.atk_mult, 1.36), "Lông Vũ 3★: lướt xong +36% sát thương")
	mod._buffs.clear()

	# Kiếm Hấp Huyết: hút 5% / 15%
	equip("vampiric_blade", 1)
	h.hp = 50
	_fresh_steal()
	hit(a, 100.0)
	check(h.hp == 55, "Hấp Huyết 1★: 110 ST → hồi 5 (còn %d)" % h.hp)
	# đòn yếu: 11 ST × 5% = 0,55 máu – phần lẻ cộng dồn, không bị mất
	h.hp = 50
	_fresh_steal()
	for i in 10:
		hit(a, 3.0)
	check(h.hp == 51, "đòn yếu 3,3 ST × 10: phần lẻ cộng dồn thành 1 máu (còn %d)" % h.hp)
	# trần hồi: 10% máu tối đa mỗi giây
	h.hp = 50
	_fresh_steal()
	for i in 5:
		hit(a, 1000.0)
	check(h.hp == 60, "quét cả bầy cùng lúc: hồi tối đa 10%% máu / giây (còn %d)" % h.hp)
	mod._physics_process(0.5)
	hit(a, 1000.0)
	check(h.hp == 65, "nửa giây sau hồi được thêm 5 (còn %d)" % h.hp)
	equip("vampiric_blade", 3)
	check(near(mod.lifesteal_ratio, 0.15), "Hấp Huyết 3★: hút 15%")
	erm.stat_bonuses["lifesteal_pct"] = 0.08
	mod.refresh_stats()
	check(near(mod.lifesteal_ratio, 0.23), "thẻ Hút máu cộng với trang bị")
	erm.stat_bonuses["lifesteal_pct"] = 0.9
	mod.refresh_stats()
	check(near(mod.lifesteal_ratio, 0.25), "hút máu tối đa 25%")
	erm.stat_bonuses.erase("lifesteal_pct")
	mod.refresh_stats()
	h.hp = 100
	_fresh_steal()

	# Cửa hàng mở thì game dừng (không có nhịp tự tính lại): lắp đồ xong chỉ số vẫn phải đổi ngay
	equip("", 1)
	mod.set_physics_process(false)
	erm.bench_items = [Rules.make_item("vampiric_blade", 1)]
	check(near(mod.atk_mult, 1.0), "trước khi lắp: sát thương 100%")
	erm.weapon_items[&"Sword"] = [erm.bench_items.pop_back()]
	erm._after_item_action()
	check(near(mod.atk_mult, 1.1) and near(mod.lifesteal_ratio, 0.05), "game đang dừng: lắp đồ xong chỉ số đổi ngay")
	mod.set_physics_process(true)

	# Hồi năng lượng: thẻ +15% với Kiếm (3 mỗi đòn) – phần lẻ cộng dồn, 20 đòn = 69 thay vì 60
	equip("", 1)
	foxy.switch_weapon(&"Sword")
	erm.stat_bonuses["passive_gain_pct"] = 0.15
	mod.refresh_stats()
	var got := 0
	for i in 20:
		foxy.set_passive(0)
		foxy.begin_normal_attack_swing(false)
		foxy.award_normal_attack_passive(foxy.get_active_normal_swing_id(), foxy.get_active_normal_passive_gain())
		got += foxy.passive_stacks
	check(got == 69 or got == 68, "Hồi năng lượng +15%%: 20 đòn Kiếm được %d (trước 60)" % got)
	erm.stat_bonuses.erase("passive_gain_pct")
	mod.refresh_stats()

	# Găng Tay Sét: mỗi đòn thường thứ 4 → sét lan 2 quái 45% / 135% Base Proc ATK
	equip("lightning_gauntlet", 1)
	for x in [a, b, c]:
		x.reset_log()
	for i in 3:
		hit(a, 10.0)
	check(b.received.is_empty() and c.received.is_empty(), "Găng Tay Sét: 3 đòn đầu chưa phóng sét")
	hit(a, 10.0)
	check(b.received.size() == 1 and near(b.received[0], 4.5) and c.received.size() == 1 and near(c.received[0], 4.5),
		"Găng Tay Sét 1★: đòn thứ 4 → sét 4.5 vào 2 quái gần")
	equip("lightning_gauntlet", 3)
	for x in [a, b, c]:
		x.reset_log()
	for i in 4:
		hit(a, 10.0)
	check(b.received.size() == 1 and near(b.received[0], 13.5), "Găng Tay Sét 3★: sét 13.5")

	# Nhẫn Lửa: thiêu 20% / 60% Base Proc ATK mỗi giây trong 3 s
	for star in [1, 3]:
		equip("fire_ring", star)
		a.reset_log()
		hit(a, 10.0)
		var first: float = a.received[0]
		check(mod.burning_count() == 1, "Nhẫn Lửa %d★: quái bốc cháy" % star)
		await frames(200)
		var burn: float = a.total_received() - first
		var expect: float = mod.proc_atk() * (0.2 if star == 1 else 0.6) * 3.0
		check(near(burn, expect, 0.6) and mod.burning_count() == 0,
			"Nhẫn Lửa %d★: thiêu ~%.1f ST trong 3 s (thực tế %.1f)" % [star, expect, burn])

	# Mảnh Băng: làm chậm 25% / 45% trong 2 s
	equip("frost_shard", 1)
	hit(a, 10.0)
	check(near(a.slow_mult, 0.75) and near(a.slow_duration, 2.0), "Mảnh Băng 1★: chậm 25% trong 2 s")
	equip("frost_shard", 3)
	hit(a, 10.0)
	check(near(a.slow_mult, 0.55), "Mảnh Băng 3★: chậm 45%")
	# Quái Rừng thật trong Endless: apply_slow có tác dụng
	var rb := _rabbit(Vector3(-3, 0, 3))
	await frames(2)
	var free_step := _step_x(rb)
	check(free_step > 0.05, "Thỏ đi được khi không bị chậm (%.3f m / khung)" % free_step)
	rb.get_node("HurtArea3D").take_damage(Vector3.ZERO, 0.0)
	check(near(float(rb.endless_slow_timer), 2.0, 0.05) and near(float(rb.endless_slow_mult), 0.55),
		"Mảnh Băng 3★ làm chậm Thỏ thật trong Endless (2 s, còn 55% tốc độ)")
	check(near(_step_x(rb), free_step * 0.55, 0.003), "Thỏ bị chậm đi quãng ngắn hơn 45%")
	await frames(130)
	check(near(float(rb.endless_slow_mult), 1.0) and near(_step_x(rb), free_step, 0.003), "hết 2 s → tốc độ về như cũ")

	# Ấn Ký Phá Giáp: +20% / +60% lên Tinh anh / Boss, xuyên giáp quái có mai
	var wolf: Node = load("res://entities/enemies/forest/night_wolf.gd").new()
	var beetle: Node = load("res://entities/enemies/forest/armored_beetle.gd").new()
	equip("armor_breaker", 1)
	check(mod.is_elite_or_boss(wolf) and mod.is_armored(beetle) and not mod.is_elite_or_boss(a), "nhận diện Tinh anh / quái có giáp")
	var plain: float = mod.modify_outgoing_damage(10.0, &"Sword", a, false, false, false, false).damage
	var vs_wolf: float = mod.modify_outgoing_damage(10.0, &"Sword", wolf, false, false, false, false).damage
	var vs_beetle: float = mod.modify_outgoing_damage(10.0, &"Sword", beetle, false, false, false, false).damage
	check(near(plain, 11.8) and near(vs_wolf, 11.8 * 1.2), "Phá Giáp 1★: +18%% ATK, +20%% lên Tinh anh (%.2f)" % vs_wolf)
	check(vs_beetle > plain * 1.3, "Phá Giáp 1★: xuyên giáp – quái có mai nhận nhiều hơn (%.2f)" % vs_beetle)
	equip("armor_breaker", 3)
	vs_wolf = mod.modify_outgoing_damage(10.0, &"Sword", wolf, false, false, false, false).damage
	check(near(vs_wolf, 10.0 * 1.54 * 1.6), "Phá Giáp 3★: +54%% ATK, +60%% lên Tinh anh (%.2f)" % vs_wolf)

	# Mắt Bão: đòn chí mạng nổ gió 2,5 m 35% / 105% Base Proc ATK
	for star in [1, 3]:
		equip("storm_eye", star)
		set_stat("crit_rate", 1.0)
		for x in [a, b, c]:
			x.reset_log()
		hit(a, 10.0)
		var expect: float = (0.35 if star == 1 else 1.05) * mod.proc_atk()
		check(b.received.size() == 1 and near(b.received[0], expect) and c.received.size() == 1,
			"Mắt Bão %d★: chí mạng nổ gió %.1f vào quái trong 2,5 m" % [star, expect])
		set_stat("crit_rate", 0.0)

	# Lõi Nạp Năng Lượng: giảm 2 / 4 Nội tại tiêu thụ (tối thiểu 1)
	equip("energy_core", 1)
	check(foxy.get_passive_hold_cost(&"Sword") == 6 and foxy.get_passive_e_cost(&"Sword") == 4, "Lõi Nạp 1★: Hold 8 → 6, E 6 → 4")
	equip("energy_core", 3)
	check(foxy.get_passive_hold_cost(&"Sword") == 4 and foxy.get_passive_e_cost(&"Sword") == 2, "Lõi Nạp 3★: Hold 8 → 4, E 6 → 2")

	# Vương Miện: +10% / +20% máu đã mất của quái, có trần với Boss / Tinh anh
	equip("eternal_crown", 1)
	a.hp = 40.0
	a.max_hp = 100.0
	check(near(hit(a, 10.0), 12.5 + 6.0), "Vương Miện 1★: 10 × 1.25 + 10% × 60 máu đã mất = 18.5")
	equip("eternal_crown", 3)
	a.hp = 40.0
	check(near(hit(a, 10.0), 17.5 + 12.0), "Vương Miện 3★: 10 × 1.75 + 20% × 60 = 29.5")
	equip("eternal_crown", 1)
	wolf.max_hp = 2000.0
	wolf.hp = 100.0
	var vs_elite: float = mod.modify_outgoing_damage(10.0, &"Sword", wolf, false, false, false, false).damage
	check(near(vs_elite, 12.5 + 3.0 * mod.proc_atk()), "Vương Miện: trần với Tinh anh = 3 × Base Proc ATK (%.1f)" % vs_elite)
	wolf.free()
	beetle.free()
	a.reset_log()

	# Tim Phượng Hoàng: chặn đòn chí tử 1 lần / trận, hồi 35% / 70% Max HP
	var deaths := [0]
	var on_died := func() -> void: deaths[0] += 1
	h.died.connect(on_died)
	equip("phoenix_heart", 1)
	check(h.max_hp == 155, "Tim Phượng Hoàng 1★: +55 Max HP (155)")
	h.hp = 10
	h._invuln = 0.0
	h.damage(50, foxy.global_position + Vector3.FORWARD)
	check(h.hp == 10 + 55 and deaths[0] == 0, "Tim Phượng Hoàng 1★: chặn đòn chí tử, hồi 35%% (còn %d)" % h.hp)
	h._invuln = 0.0
	h.damage(999, foxy.global_position + Vector3.FORWARD)
	check(h.hp == 0 and deaths[0] == 1, "chỉ 1 lần / trận: đòn chí tử thứ 2 → chết")
	h.hp = 50
	equip("phoenix_heart", 3)
	h.hp = 10
	h._invuln = 0.0
	h.damage(50, foxy.global_position + Vector3.FORWARD)
	check(h.hp == 10 + ceili(265 * 0.7) and deaths[0] == 1, "Tim Phượng Hoàng 3★ (trận mới): hồi 70%% (còn %d)" % h.hp)
	h.died.disconnect(on_died)
	equip("", 1)
	h.hp = h.max_hp
	if foxy.fsm.current_state != foxy.fsm.states.idle:
		foxy.fsm.change_state(foxy.fsm.states.idle)
	await frames(3)


func t_weapon_tags_and_new_items() -> void:
	print("[5b] Quy tắc Tag vũ khí & 8 Trang bị mới (1★ vs 3★)")
	_clear_dummies()
	for w in ALL_WEAPONS:
		if not erm.unlocked_weapons.has(w):
			erm.unlocked_weapons.append(w)
		erm.weapon_items[w] = []
		erm.weapon_talents[w] = 0
	foxy.allowed_weapons = ALL_WEAPONS.duplicate()
	var a := _dummy(Vector3(2, 0, 0))
	var b := _dummy(Vector3(3.5, 0, 0))
	var c := _dummy(Vector3(4.5, 0, 0))
	var h = foxy.health_node
	h.max_hp = 100
	h.hp = 100

	# Tag lệch: Tua Kiếm Khí (tag "sword") lắp trên Quạt khi cầm Quạt → giữ base_stats, KHÔNG kích nội tại Kiếm
	foxy.switch_weapon(&"Fan")
	equip("sword_tassel", 1, &"Fan")
	check(near(mod.atk_mult, 1.06) and near(mod.lifesteal_ratio, 0.02),
		"Tag lệch: Tua Kiếm trên Quạt vẫn +6%% ATK & +2%% Hút máu (base_stats)")
	foxy.set_passive(0)
	foxy.begin_normal_attack_swing(true)
	check(near(hit(a, 10.0), 10.6) and foxy.passive_stacks == 0,
		"Tag lệch: Tua Kiếm trên Quạt không kích nội tại finisher Kiếm")
	equip("", 1, &"Fan")

	# Tua Kiếm Khí 1★/3★ trên Kiếm
	foxy.switch_weapon(&"Sword")
	equip("sword_tassel", 1, &"Sword")
	foxy.set_passive(0)
	foxy.begin_normal_attack_swing(true)
	check(near(hit(a, 10.0), 10.6 * 1.25) and foxy.passive_stacks == 1,
		"Tua Kiếm Khí 1★ trên Kiếm: finisher +25%% ST (%.2f) & +1 Nội tại" % mod.last_hit.get("damage", 0.0))
	equip("sword_tassel", 3, &"Sword")
	foxy.set_passive(0)
	foxy.begin_normal_attack_swing(true)
	check(near(hit(a, 10.0), 11.8 * 1.75) and foxy.passive_stacks == 3,
		"Tua Kiếm Khí 3★ trên Kiếm: finisher +75%% ST & +3 Nội tại")
	foxy.begin_normal_attack_swing(false)

	# Kiếm Ấn Liên Hoàn 3★ (chance = 1.0): Dash / Skill E tung thêm kiếm ảnh 90% Proc ATK
	equip("sword_echo_crest", 3, &"Sword")
	a.reset_log()
	mod.notify_cast_started()
	hit(a, 10.0, "skill_e")
	var expect_crest: float = 10.0 * (1.0 + 0.14 * 3.0) * 0.90
	check(a.received.size() == 2 and near(a.received[1], expect_crest),
		"Kiếm Ấn Liên Hoàn 3★: Skill E tung thêm kiếm ảnh %.2f ST (%s)" % [expect_crest, str(a.received)])
	equip("", 1, &"Sword")

	# Bùa Gió Cuộn 1★/3★ trên Quạt
	foxy.switch_weapon(&"Fan")
	equip("fan_gale_charm", 1, &"Fan")
	check(near(foxy._endless_param(&"fan_wave_push", 1.0), 1.18), "Bùa Gió Cuộn 1★: đẩy lùi +18%%")
	a.reset_log()
	hit(a, 10.0)
	check(a.received.size() == 2 and near(a.received[1], mod.proc_atk() * 0.25),
		"Bùa Gió Cuộn 1★: vết gió cắt 25%% Proc ATK (%s)" % str(a.received))
	equip("fan_gale_charm", 3, &"Fan")
	a.reset_log()
	hit(a, 10.0)
	check(a.received.size() == 2 and near(a.received[1], mod.proc_atk() * 0.75),
		"Bùa Gió Cuộn 3★: vết gió cắt 75%% Proc ATK")

	# Ngọc Bội Lốc Xoáy 3★ trên Quạt
	equip("fan_cyclone_jade", 3, &"Fan")
	check(near(foxy._endless_param(&"fan_tornado_pull", 10.0), 10.0 * 1.90), "Ngọc Bội Lốc Xoáy 3★: hút mạnh hơn +90%%")
	h.hp = 50
	mod.notify_cast_started()
	await frames(70)
	check(h.hp > 50, "Ngọc Bội Lốc Xoáy 3★: sau chiêu Quạt hồi HP theo giây (hp=%d)" % h.hp)
	h.hp = h.max_hp
	equip("", 1, &"Fan")

	# Bao Thuốc Súng 1★/3★ trên Súng
	foxy.switch_weapon(&"Gun")
	var base_ammo: int = int(mod._base.gun_max_ammo)
	equip("gun_powder_pouch", 1, &"Gun")
	check(foxy.gun_max_ammo == base_ammo + 4, "Bao Thuốc Súng 1★: +4 đạn (%d)" % foxy.gun_max_ammo)
	foxy.gun_ammo = 0
	mod.crit_chance = 0.0 # món này cộng chí mạng – bỏ may rủi khỏi phép đo
	check(near(hit(a, 10.0), 10.0 * 1.08 * 1.45), "Bao Thuốc Súng 1★: viên cuối +45%% ST")
	equip("gun_powder_pouch", 3, &"Gun")
	check(foxy.gun_max_ammo == base_ammo + 12, "Bao Thuốc Súng 3★: +12 đạn (%d)" % foxy.gun_max_ammo)
	foxy.gun_ammo = 0
	mod.crit_chance = 0.0 # món này cộng chí mạng – bỏ may rủi khỏi phép đo
	var last_shot := hit(a, 10.0)
	check(near(last_shot, 10.0 * 1.24 * 2.35), "Bao Thuốc Súng 3★: viên cuối +135%% ST (%.3f)" % last_shot)
	foxy.gun_ammo = foxy.gun_max_ammo

	# Ống Ngắm Nảy Đạn 1★/3★ trên Súng
	equip("gun_ricochet_scope", 1, &"Gun")
	b.reset_log()
	c.reset_log()
	var d1 := hit(a, 10.0)
	check(b.received.size() == 1 and near(b.received[0], d1 * 0.40) and c.received.is_empty(),
		"Ống Ngắm Nảy Đạn 1★: nảy 1 quái 40%% ST đạn")
	equip("gun_ricochet_scope", 3, &"Gun")
	b.reset_log()
	c.reset_log()
	var d3 := hit(a, 10.0)
	check(b.received.size() == 1 and c.received.size() == 1 and near(b.received[0], d3 * 0.75),
		"Ống Ngắm Nảy Đạn 3★: nảy 2 quái 75%% ST đạn")
	equip("", 1, &"Gun")

	# Lõi Sắt Nặng 1★/3★ trên Búa
	foxy.switch_weapon(&"Hammer")
	equip("hammer_heavy_core", 1, &"Hammer")
	check(near(foxy.hammer_slow_duration, float(mod._base.hammer_slow_duration) * 1.20),
		"Lõi Sắt Nặng 1★: thời gian chậm +20%%")
	a.slow_duration = 2.0
	a.slow_mult = 0.6
	check(near(hit(a, 10.0), 10.0 * 1.12 * 1.15), "Lõi Sắt Nặng 1★: +15%% ST lên quái đang chậm")
	equip("hammer_heavy_core", 3, &"Hammer")
	check(near(hit(a, 10.0), 10.0 * 1.36 * 1.45), "Lõi Sắt Nặng 3★: +45%% ST lên quái đang chậm")
	a.slow_duration = 0.0

	# Đe Chấn Địa 1★/3★ trên Búa
	equip("hammer_seismic_anvil", 3, &"Hammer")
	a.reset_log()
	a.global_position = foxy.global_position + Vector3(1.5, 0, 0)
	foxy.fsm.change_state(foxy.fsm.states.skill_e)
	await frames(4)
	foxy.fsm.change_state(foxy.fsm.states.idle)
	var before_aftershock: int = a.received.size()
	await frames(40)
	check(a.received.size() > before_aftershock, "Đe Chấn Địa 3★: Skill E tạo dư chấn sau 0,5 s")
	equip("", 1, &"Hammer")
	foxy.switch_weapon(&"Sword")


# --- [6] Thiên Phú 5 mốc × 4 vũ khí -------------------------------------------------------

func t_talents() -> void:
	print("[6] Thiên Phú 5 mốc × 4 vũ khí")
	_clear_dummies()
	for w in ALL_WEAPONS:
		if not erm.unlocked_weapons.has(w):
			erm.unlocked_weapons.append(w)
		erm.weapon_talents[w] = 0
		erm.weapon_items[w] = []
	foxy.allowed_weapons = ALL_WEAPONS.duplicate()
	var a := _dummy(Vector3(2, 0, -1))
	var host: Node = foxy.get_parent()

	# --- Kiếm
	foxy.switch_weapon(&"Sword")
	var g0: int = foxy.get_passive_gain_for_hit(&"Sword")
	set_talent(&"Sword", 1)
	check(near(hit(a, 10.0), 12.0), "Kiếm M1: đòn thường +20%")
	foxy.last_getsuga_wave = null
	foxy.begin_normal_attack_swing(true)
	check(foxy.last_getsuga_wave != null, "Kiếm M1: nhát cuối combo phóng sóng kiếm")
	set_talent(&"Sword", 2)
	check(near(mod.atk_speed_mult, 1.12) and foxy.get_passive_gain_for_hit(&"Sword") == g0 + 1,
		"Kiếm M2: chuỗi chém +12%, +1 Nội tại mỗi đòn")
	set_talent(&"Sword", 3)
	check(near(foxy._endless_param(&"sword_storm_radius", 2.85), 2.85 * 1.3) and near(hit(a, 10.0, "skill_e"), 12.5),
		"Kiếm M3: SwordStorm +30% bán kính, Skill E +25% ST")
	set_talent(&"Sword", 4)
	check(foxy.get_passive_hold_cost(&"Sword") == 6, "Kiếm M4: Hold giảm 2 Nội tại")
	a.reset_log()
	var a_pos: Vector3 = a.global_position
	a.global_position = foxy.global_position + foxy.forward() * 1.6
	mod._sword_cross_slash()
	check(a.received.size() == 1, "Kiếm M4: Hold thêm 1 nhát chém nổ chéo")
	a.global_position = a_pos
	set_talent(&"Sword", 5)
	check(near(hit(a, 10.0, "ult"), 14.5), "Kiếm M5: Ultimate +45% ST")
	mod._on_ultimate_finished()
	mod.refresh_stats()
	check(near(mod.atk_speed_mult, 1.42), "Kiếm M5: sau Ultimate +30% Tốc đánh")
	mod._buffs.clear()
	set_talent(&"Sword", 0)

	# --- Quạt
	foxy.switch_weapon(&"Fan")
	var fan_speed0: float = foxy.get_weapon_movement_speed()
	var fg0: int = foxy.get_passive_gain_for_hit(&"Fan")
	set_talent(&"Fan", 1)
	check(near(hit(a, 10.0), 12.0), "Quạt M1: đòn thường +20%")
	var wave: Node3D = foxy.spawn_fan_wind_wave(true)
	check(near(float(wave.max_distance), 10.5 * 1.25) and near(float(wave.base_half_width), 1.9 * 1.25),
		"Quạt M1: sóng gió xa & rộng hơn 25%")
	wave.free()
	set_talent(&"Fan", 2)
	check(near(foxy.get_weapon_movement_speed(), fan_speed0 * 1.15) and foxy.get_passive_gain_for_hit(&"Fan") == fg0 + 1,
		"Quạt M2: tốc chạy +15%, +1 Nội tại mỗi đòn")
	set_talent(&"Fan", 3)
	var tor: Node3D = foxy.spawn_fan_tornado()
	check(near(float(tor.duration), 5.0) and near(float(tor.pull_speed), 11.5 * 1.35) and near(hit(a, 10.0, "skill_e"), 13.5),
		"Quạt M3: FanTornado +2 s, hút mạnh hơn, Skill E +35%")
	tor.free()
	set_talent(&"Fan", 4)
	check(foxy.get_passive_hold_cost(&"Fan") == 6, "Quạt M4: Hold giảm 2 Nội tại")
	hit(a, 10.0, "hold")
	check(near(hit(a, 10.0), 12.0 * 1.2), "Quạt M4: quái trúng Hold bị Suy Yếu (+20% ST nhận vào)")
	mod._weakened.clear()
	set_talent(&"Fan", 5)
	var tor_before := _count_named(host, "FanTornado")
	mod._on_ultimate_finished()
	check(_count_named(host, "FanTornado") == tor_before + 2, "Quạt M5: sau Ultimate triệu hồi thêm 2 lốc xoáy")
	_free_named(host, "FanTornado")
	set_talent(&"Fan", 0)

	# --- Súng
	foxy.switch_weapon(&"Gun")
	var base_ammo: int = mod._base.gun_max_ammo
	set_talent(&"Gun", 1)
	check(foxy.gun_max_ammo == base_ammo + 8 and near(foxy.gun_reload_duration, float(mod._base.gun_reload_duration) * 0.7),
		"Súng M1: băng đạn +8 (%d), nạp nhanh hơn 30%%" % foxy.gun_max_ammo)
	set_talent(&"Gun", 2)
	check(near(foxy.gun_fire_interval, float(mod._base.gun_fire_interval) * 0.82, 0.001) and near(hit(a, 10.0), 11.5),
		"Súng M2: bắn nhanh hơn 18%, đạn thường +15%")
	set_talent(&"Gun", 3)
	foxy.is_gun_enhanced = true
	var bullet: Node3D = foxy.spawn_gun_bullet()
	check(bool(bullet.piercing) and near(hit(a, 10.0, "skill_e"), 12.5), "Súng M3: đạn cường hóa xuyên mục tiêu, Skill E +25%")
	bullet.free()
	foxy.is_gun_enhanced = false
	set_talent(&"Gun", 4)
	var hold = foxy.fsm.states.hold
	var beam: Node3D = foxy.spawn_gun_kameha_beam(Vector3.ZERO, 18.0, 1.15)
	check(near(float(hold.charge_duration), float(mod._base.hold_charge_duration) * 0.75)
		and near(float(beam.beam_radius), 1.15 * 1.3) and foxy.get_passive_hold_cost(&"Gun") == 8,
		"Súng M4: Kameha tụ nhanh 25%, tia rộng 30%, Hold giảm 2 Nội tại (10 → 8)")
	beam.free()
	set_talent(&"Gun", 5)
	foxy.gun_ammo = 0
	mod._on_ultimate_started()
	check(foxy.gun_ammo == foxy.gun_max_ammo and near(hit(a, 10.0, "ult"), 14.5), "Súng M5: Ultimate nạp đầy băng đạn, +45% ST")
	set_talent(&"Gun", 0)
	check(near(float(hold.charge_duration), float(mod._base.hold_charge_duration)) and foxy.gun_max_ammo == base_ammo,
		"Súng về mốc 0 → thông số về gốc")

	# --- Búa
	foxy.switch_weapon(&"Hammer")
	var hg0: int = foxy.get_passive_gain_for_hit(&"Hammer")
	set_talent(&"Hammer", 1)
	check(near(foxy.hammer_slow_duration, 1.8) and near(hit(a, 10.0), 12.5), "Búa M1: làm chậm 1,0 → 1,8 s, đòn thường +25%")
	set_talent(&"Hammer", 2)
	check(near(mod.atk_speed_mult, 1.25) and foxy.get_passive_gain_for_hit(&"Hammer") == hg0 + 2,
		"Búa M2: thu chiêu nhanh 25%, +2 Nội tại mỗi đòn")
	set_talent(&"Hammer", 3)
	var chain: Node3D = foxy.spawn_hammer_shockwave_chain()
	check(int(chain.explosion_count) == 9 and near(hit(a, 10.0, "skill_e"), 13.0), "Búa M3: chuỗi chấn động +2 mắt xích, Skill E +30%")
	chain.free()
	set_talent(&"Hammer", 4)
	foxy.hammer_knockup_slam(3.0, 10.0)
	check(foxy.last_hammer_crater != null and near(float(foxy.last_hammer_crater.crater_radius), 3.0 * 1.35)
		and near(foxy._endless_param(&"hammer_slam_stun", 0.0), 1.2), "Búa M4: hố nổ Hold +35% bán kính, Choáng 1,2 s")
	set_talent(&"Hammer", 5)
	check(near(mod.armor_pen_ratio, 0.35), "Búa M5: tăng mạnh phá giáp")
	a.reset_log()
	a.global_position = foxy.global_position + Vector3(1, 0, 0)
	mod._on_ultimate_finished()
	check(mod.lava_count() == 1, "Búa M5: sau Ultimate để lại vùng dung nham")
	await frames(70)
	check(a.received.size() >= 2, "vùng dung nham đốt quái đứng trong đó (%d lần)" % a.received.size())
	await frames(260)
	check(mod.lava_count() == 0, "vùng dung nham tan sau 5 s")
	set_talent(&"Hammer", 0)
	foxy.switch_weapon(&"Sword")




## Đếm lốc xoáy Quạt trong `host` (tên trùng nhau bị Godot đổi thành @Node3D@…, nên đếm theo script).
func _count_named(host: Node, _prefix: String) -> int:
	var FAN_TORNADO_SCRIPT: Script = load("res://entities/player_3d/fan_tornado.gd")
	var n := 0
	for ch in host.get_children():
		if ch.get_script() == FAN_TORNADO_SCRIPT and not ch.is_queued_for_deletion():
			n += 1
	return n


func _free_named(host: Node, _prefix: String) -> void:
	var FAN_TORNADO_SCRIPT: Script = load("res://entities/player_3d/fan_tornado.gd")
	for ch in host.get_children():
		if ch.get_script() == FAN_TORNADO_SCRIPT:
			ch.free()


# --- [7] Nộ Ultimate ------------------------------------------------------------------------

func t_ultimate_charge() -> void:
	print("[7] Nộ Ultimate 0 → 100 trong Endless")
	_clear_dummies()
	var a := _dummy(Vector3(2, 0, 2))
	foxy.set_ultimate_charge(0.0)
	hit(a, 10.0)
	check(near(foxy.ultimate_charge, 4.0), "đòn thường trúng: +4 Nộ")
	foxy.add_ultimate_charge(35.0)
	check(near(foxy.ultimate_charge, 4.0), "Nộ từ hạ quái (add_ultimate_charge ngoài) bị bỏ qua trong Endless")
	mod.notify_cast_started()
	hit(a, 10.0, "skill_e")
	hit(a, 10.0, "skill_e")
	check(near(foxy.ultimate_charge, 14.0), "Skill E: +10 Nộ một lần mỗi lượt tung")
	mod.notify_cast_started()
	hit(a, 10.0, "hold")
	check(near(foxy.ultimate_charge, 24.0), "Hold: +10 Nộ")
	var h = foxy.health_node
	h.heal_full()  # đồng bộ máu qua signal changed
	h.damage(5, foxy.global_position + Vector3.FORWARD)
	check(near(foxy.ultimate_charge, 30.0), "mất máu: +6 Nộ")
	check(near(erm.ultimate_charge, 30.0), "run lưu lượng Nộ hiện có (mang sang trận sau)")
	check(not foxy.can_cast_ultimate(), "chưa đầy 100 → chưa bấm được R")
	foxy.set_ultimate_charge(100.0)
	check(foxy.can_cast_ultimate(), "đầy 100 → bấm được R")
	h.hp = h.max_hp
	h._invuln = 0.0
	await frames(3)


func t_root_aegis_and_states() -> void:
	print("[7b] Lõi Giáp Rễ Cổ Thụ, _in_combat enum mới & Hồi sinh 50% HP")
	_clear_dummies()
	var UIFlow := load("res://entities/endless/endless_ui_flow.gd")
	var rb := _rabbit(Vector3(2, 0, 0))
	await frames(2)
	erm.active_augments.append("root_aegis")
	erm.add_stat_bonus("max_hp", 45)
	mod.refresh_stats()
	var h = foxy.health_node
	check(h.max_hp >= 145 and mod.modify_incoming_damage(100) == 90,
		"Giáp Rễ Cổ Thụ: +45 Max HP & giảm 10%% ST (100 -> %d)" % mod.modify_incoming_damage(100))
	h.hp = h.max_hp
	h._invuln = 0.0
	h.damage(20, foxy.global_position + Vector3.FORWARD)
	check(near(float(rb.endless_slow_timer), 2.0, 0.1) and near(float(rb.endless_slow_mult), 0.70, 0.02),
		"Giáp Rễ Cổ Thụ: mất máu tỏa gai làm chậm quái 30%% trong 2 s")
	erm.active_augments.erase("root_aegis")
	erm.player_max_hp -= 45
	mod.refresh_stats()

	# _in_combat theo RunState mới
	erm.state = erm.RunState.SELECT_ECHO
	check(not mod._in_combat(), "_in_combat() == false ở SELECT_ECHO (enum 3)")
	erm.state = erm.RunState.SHOP
	check(not mod._in_combat(), "_in_combat() == false ở SHOP (enum 4)")
	erm.state = erm.RunState.BOSS_COMBAT
	check(mod._in_combat(), "_in_combat() == true ở BOSS_COMBAT (enum 5)")
	erm.state = erm.RunState.COMBAT_WAVE
	check(mod._in_combat(), "_in_combat() == true ở COMBAT_WAVE (enum 6)")

	# UIFlow.revive_player hồi 50% Max HP
	h.max_hp = 120
	h.hp = 1
	UIFlow.revive_player(foxy)
	check(h.hp == 60, "EndlessUIFlow.revive_player hồi 50%% Max HP (120 -> %d)" % h.hp)
	h.hp = h.max_hp


# --- [8] Bỏ qua cutscene Ultimate ------------------------------------------------------------

func t_skip_cutscene() -> void:
	print("[8] Ultimate trong Endless bỏ qua cutscene 9,5 s")
	foxy.fsm.change_state(foxy.fsm.states.idle)
	await frames(3)
	foxy.set_ultimate_charge(100.0)
	foxy.fsm.change_state(foxy.fsm.states.ultimate)
	await frames(3)
	var ult = foxy.fsm.states.ultimate
	check(foxy.fsm.current_state == ult and near(foxy.ultimate_charge, 0.0), "vào Ultimate, tiêu hết Nộ")
	check(ult.cutscene_skipped and ult._cutscene_layer == null and not paused, "không chiếu video, không dừng map")
	await frames(40)
	check(ult._phase != ult.Phase.CUTSCENE, "sau ~0,35 s vào thẳng pha tàu hải tặc")
	foxy.fsm.change_state(foxy.fsm.states.idle)
	await frames(5)
	check(not paused and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "không kẹt pause / chuột sau Ultimate")
