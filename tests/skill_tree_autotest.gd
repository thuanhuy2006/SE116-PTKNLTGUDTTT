extends SceneTree
## Kiểm tra Cây kỹ năng vũ khí (WeaponSkills + Foxy3D + tab Kỹ năng trong túi đồ).
## godot --headless --fixed-fps 60 --path . --script res://tests/skill_tree_autotest.gd
## Test tự lưu / trả lại mục "skills", nguyên liệu, cờ Bí kíp / vũ khí trong save.

var fails := 0
var lvl: Node
var p: Foxy3D
var _saved := {}


func check(ok: bool, what: String) -> void:
	print("  %s  %s" % ["PASS" if ok else "FAIL", what])
	if not ok:
		fails += 1


func frames(n: int) -> void:
	for i in n:
		await process_frame


func sm() -> Node:
	return root.get_node_or_null("SaveManager")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_backup()
	t_prices()
	t_enforce_switch()
	await t_foxy_locked()
	t_unlock_rules()
	await t_foxy_unlocked()
	await t_ui()
	_restore()
	print("DONE fails=%d" % fails)
	quit(1 if fails > 0 else 0)


func _backup() -> void:
	_saved["skills"] = sm().call("get_value", "skills", "unlocked", null)
	for k in ["skill_book", "weapon_fan", "weapon_gun", "weapon_hammer"]:
		_saved[k] = sm().call("get_value", "progress", k, null)
	_saved["mats"] = GameMaterials.snapshot()


func _restore() -> void:
	sm().call("set_value", "skills", "unlocked", _saved["skills"])
	for k in ["skill_book", "weapon_fan", "weapon_gun", "weapon_hammer"]:
		sm().call("set_value", "progress", k, _saved[k])
	GameMaterials.restore(_saved["mats"])
	WeaponSkills.load_saved()
	remove_meta("skill_tree_test")


func give(kind: String, n: int) -> void:
	GameMaterials.set_count(kind, n)


# ---------------------------------------------------------------------------

func t_prices() -> void:
	print("[1] Giá cây theo quy tắc 85% map của vũ khí + 15% map sau")
	var want := {
		&"Sword": {"amber": 148, "sand_gem": 26},
		&"Fan": {"sand_gem": 150, "swamp_scale": 26},
		&"Gun": {"swamp_scale": 126, "fire_stone": 22},
		&"Hammer": {"fire_stone": 852},
	}
	for w in want:
		var got := WeaponSkills.total_cost(w)
		check(got == want[w], "%s: %s" % [w, got])
	for w in WeaponSkills.WEAPONS:
		var basic := WeaponSkills.node(w, "basic")
		check(basic["cost"].is_empty() and basic["req"].is_empty(), "%s: ô Cơ bản mở sẵn" % w)
		check(WeaponSkills.node(w, "ult")["req"] == ["e"], "%s: R chỉ cần mở E" % w)
		for id in ["e", "dash", "hold", "hold_plus", "ult"]:
			check(not WeaponSkills.node(w, id).is_empty(), "%s có ô %s" % [w, id])
	for id in ["trigger", "mag", "reload"]:
		check(WeaponSkills.node(&"Gun", id)["req"] == ["dash"], "Súng: %s một nấc, sau Lướt bắn" % id)


func t_enforce_switch() -> void:
	print("[2] Khóa chỉ áp dụng khi chơi thật")
	check(not WeaponSkills.enforced(), "autotest (--script) không khóa")
	check(WeaponSkills.is_unlocked(&"Sword", "ult"), "autotest: R dùng được")
	set_meta("skill_tree_test", true)
	check(WeaponSkills.enforced(), "meta skill_tree_test → khóa")
	WeaponSkills.reset_all()
	sm().call("set_value", "progress", "skill_book", null)
	check(not WeaponSkills.tree_available(), "chưa có Bí kíp → cây bị phong ấn")
	give("amber", 999)
	check(not WeaponSkills.unlock(&"Sword", "e"), "chưa có Bí kíp thì không mở được")
	sm().call("set_value", "progress", "skill_book", true)
	check(WeaponSkills.tree_available(), "có Bí kíp → mở cây")
	give("amber", 0)


func _spawn_foxy() -> void:
	if is_instance_valid(lvl):
		lvl.queue_free()
		await frames(2)
	lvl = load("res://tests/foxy_3d_test.tscn").instantiate()
	for n in ["WaveSpawner", "TrainingDummy"]:
		var c := lvl.get_node_or_null(n)
		if c:
			lvl.remove_child(c)
			c.free()
	root.add_child(lvl)
	p = lvl.get_node("Foxy3D")
	await frames(5)


func t_foxy_locked() -> void:
	print("[3] Foxy3D khi cây còn khóa")
	WeaponSkills.reset_all()
	await _spawn_foxy()
	check(p.sword_damage == 10, "Kiếm 75%% sát thương (13 → %d)" % p.sword_damage)
	check(is_equal_approx(p.sword_hold_wave_mult, 1.6), "sóng chém 50%% (%.2f)" % p.sword_hold_wave_mult)
	check(p.fan_damage == 4 and is_equal_approx(p.fan_swing_push, 17.0 * 0.7), "Quạt 75%% sát thương (%d), lực đẩy 70%% (%.1f)" % [p.fan_damage, p.fan_swing_push])
	check(is_equal_approx(p.fan_hold_damage_mult, 3.0), "gió nặng 50%")
	check(is_equal_approx(p.gun_fire_interval, 0.2) and p.gun_max_ammo == 12 and is_equal_approx(p.gun_reload_duration, 1.4),
		"Súng 0,20 s/viên, băng 12, nạp 1,4 s")
	check(p.gun_ammo <= 12, "đạn trong băng không vượt băng mới")
	check(is_equal_approx(p.gun_kameha_mult, 0.5), "Kameha 50%")
	check(p.hammer_damage == 34 and p.hammer_max_charge_tier == 2, "Búa 75%% (%d), tích lực tối đa mức 2" % p.hammer_damage)
	p.passive_stacks = p.max_passive
	p.ultimate_charge = p.ultimate_charge_max
	check(not p.can_afford_e_passive(), "E bị khóa (đủ nội tại vẫn không dùng được)")
	check(not p.can_afford_hold_passive(), "Hold bị khóa")
	check(not p.can_cast_ultimate(), "R bị khóa (đủ Nộ vẫn không dùng được)")
	check(not p.skill_ok("dash", Foxy3D.WEAPON_SWORD, false), "chém lướt bị khóa")
	p.current_weapon = Foxy3D.WEAPON_GUN
	check(not p.toggle_gun_enhancement() and not p.is_gun_enhanced, "Súng: E (đạn đại bác) bị khóa")
	p.current_weapon = Foxy3D.WEAPON_SWORD


func t_unlock_rules() -> void:
	print("[4] Quy tắc mở khóa")
	WeaponSkills.reset_all()
	give("amber", 0)
	give("sand_gem", 0)
	check(not bool(WeaponSkills.check(&"Sword", "e")[0]), "thiếu nguyên liệu → không mở được")
	give("amber", 200)
	check(not WeaponSkills.unlock(&"Sword", "ult"), "R chưa mở E → không mở được")
	check(not WeaponSkills.unlock(&"Sword", "power"), "Lưỡi bén chưa mở Chém lướt → không mở được")
	check(WeaponSkills.unlock(&"Sword", "e") and GameMaterials.count("amber") == 181, "mở E trừ 19 Hổ phách (còn %d)" % GameMaterials.count("amber"))
	check(WeaponSkills.unlock(&"Sword", "ult"), "mở E xong là mở được R ngay")
	check(not WeaponSkills.unlock(&"Sword", "e"), "đã mở thì không mở lại")
	for id in ["dash", "power", "hold"]:
		check(WeaponSkills.unlock(&"Sword", id), "mở %s" % id)
	check(not WeaponSkills.unlock(&"Sword", "hold_plus"), "Sóng chém+ cần Ngọc sa thạch (map sau)")
	give("sand_gem", 26)
	check(WeaponSkills.unlock(&"Sword", "hold_plus") and GameMaterials.count("sand_gem") == 0, "có Ngọc sa thạch → mở Sóng chém+")
	check(WeaponSkills.count_owned(&"Sword") == 7, "Kiếm mở đủ 7 ô")
	check(GameMaterials.count("amber") == 200 - 148, "tổng Hổ phách đã dùng = 148")
	sm().call("set_value", "progress", "weapon_fan", null)
	give("sand_gem", 999)
	check(not WeaponSkills.unlock(&"Fan", "e"), "chưa có Quạt → không mở được cây Quạt")
	# lưu qua save
	WeaponSkills.load_saved()
	check(WeaponSkills.owned(&"Sword", "hold_plus"), "nạp lại từ save vẫn còn")


func t_foxy_unlocked() -> void:
	print("[5] Foxy3D sau khi mở")
	await _spawn_foxy()
	check(p.sword_damage == 13 and is_equal_approx(p.sword_hold_wave_mult, 3.2), "Kiếm đủ sức mạnh")
	p.passive_stacks = p.max_passive
	p.ultimate_charge = p.ultimate_charge_max
	check(p.can_afford_e_passive() and p.can_afford_hold_passive() and p.can_cast_ultimate(), "E / Hold / R dùng được")
	# mở 1 ô lúc đang chơi → chỉ số đổi ngay
	sm().call("set_value", "progress", "weapon_gun", true)
	give("swamp_scale", 999)
	check(p.gun_max_ammo == 12, "Súng chưa nâng băng: 12")
	WeaponSkills.unlock(&"Gun", "dash")
	WeaponSkills.unlock(&"Gun", "mag")
	check(p.gun_max_ammo == 20, "mở Băng đạn lớn → 20 ngay")
	# Vô tận / autotest: không khóa và không đụng chỉ số
	remove_meta("skill_tree_test")
	WeaponSkills.reset_all()
	await _spawn_foxy()
	check(p.sword_damage == 13 and p.gun_max_ammo == 20, "không khóa → chỉ số gốc")
	set_meta("skill_tree_test", true)


func t_ui() -> void:
	print("[6] Tab Kỹ năng trong túi đồ")
	WeaponSkills.reset_all()
	sm().call("set_value", "progress", "weapon_fan", null)
	sm().call("set_value", "progress", "weapon_gun", true)
	give("amber", 30)
	var layer := CanvasLayer.new()
	root.add_child(layer)
	var inv: Control = load("res://ui/inventory/inventory_ui.tscn").instantiate()
	inv.visible = false
	layer.add_child(inv)
	await frames(2)
	inv.call("open_skills")
	await frames(2)
	var page: Control = inv.get("_skill_page")
	check(inv.visible and page.visible and inv.get("tab") == "skills", "K mở thẳng tab Kỹ năng")
	var tabs: Dictionary = page.get("_tabs")
	check(tabs[&"Fan"].disabled and tabs[&"Hammer"].disabled, "tab Quạt / Búa chưa có vũ khí → khóa")
	check(not tabs[&"Gun"].disabled, "tab Súng đã có vũ khí → mở")
	var btn: Button = page.get("_unlock_btn")
	page.call("select_node", "basic")
	check(btn.disabled, "ô Cơ bản: nút mở khóa tắt")
	page.call("select_node", "ult")
	check(btn.disabled, "R chưa mở E: nút tắt")
	page.call("select_node", "e")
	check(not btn.disabled, "đủ Hổ phách cho E: nút sáng")
	btn.pressed.emit()
	await frames(1)
	check(WeaponSkills.owned(&"Sword", "e") and GameMaterials.count("amber") == 11, "bấm Mở khóa → mở E, trừ nguyên liệu")
	page.call("select_node", "ult")
	check(btn.disabled, "R: đã mở E nhưng thiếu nguyên liệu → nút tắt")
	tabs[&"Gun"].pressed.emit()
	await frames(1)
	check(page.get("weapon") == &"Gun" and (page.get("_node_btns") as Dictionary).has("trigger"), "chuyển sang cây Súng")
	inv.call("set_tab", "items")
	check(not page.visible, "về tab Túi đồ")
	inv.call("close")
	await frames(2)
	layer.queue_free()
