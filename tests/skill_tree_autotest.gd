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
	t_words()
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

## Thanh dưới máu gọi thống nhất là "năng lượng" ở mọi chữ người chơi đọc.
func t_words() -> void:
	var old: Array[String] = []
	if str(WeaponSkills.TREES).to_lower().contains("nội tại"):
		old.append("cây kỹ năng")
	for f in DirAccess.get_files_at("res://data/dialogue"):
		if f.ends_with(".json") and FileAccess.get_file_as_string("res://data/dialogue/" + f).to_lower().contains("nội tại"):
			old.append(f)
	check(old.is_empty() and str(WeaponSkills.TREES).contains("6 điểm năng lượng"), "không còn chữ Nội tại (%s)" % [old])


## Giá hiện tại của một ô (đọc từ game)
func price(w: StringName, id: String) -> int:
	var c: Dictionary = WeaponSkills.node(w, id)["cost"]
	return int(c.values()[0]) if not c.is_empty() else 0


func t_prices() -> void:
	# Không ghi cứng giá (nhóm cân bằng ngay trong WeaponSkills.TREES) – chỉ giữ luật: mỗi cây 1 loại nguyên liệu
	print("[1] Giá cây: mỗi vũ khí chỉ dùng nguyên liệu của map mình")
	var want := {&"Sword": "amber", &"Fan": "sand_gem", &"Gun": "swamp_scale", &"Hammer": "fire_stone"}
	for w in want:
		var got := WeaponSkills.total_cost(w)
		check(got.keys() == [want[w]], "%s: %s" % [w, got])
		for id in ["e", "hold", "ult", "dash"]:
			check(price(w, id) > 0, "%s/%s: có giá (%d)" % [w, id, price(w, id)])
	for w in WeaponSkills.WEAPONS:
		var basic := WeaponSkills.node(w, "basic")
		check(basic["cost"].is_empty() and basic["req"].is_empty(), "%s: ô Cơ bản mở sẵn" % w)
		check(WeaponSkills.node(w, "ult")["req"] == ["e"], "%s: R chỉ cần mở E" % w)
		check(WeaponSkills.nodes(w).size() == 5, "%s: chỉ có Cơ bản + E, Hold, Chém lướt, R" % w)
		check(WeaponSkills.node(w, "e")["req"] == ["basic"] and WeaponSkills.node(w, "hold")["req"] == ["basic"], "%s: E và Hold sau Cơ bản" % w)
		check(WeaponSkills.node(w, "dash")["req"] == ["hold"], "%s: Chém lướt sau Hold" % w)
		var pe: Vector2 = WeaponSkills.node(w, "e")["pos"]
		var ph: Vector2 = WeaponSkills.node(w, "hold")["pos"]
		check(pe.x == ph.x, "%s: E và Hold cùng cột" % w)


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
	var base: Foxy3D = (load(p.scene_file_path) as PackedScene).instantiate()   # số gốc của Foxy, chưa qua cây kỹ năng
	check(p.sword_damage == base.sword_damage and p.fan_damage == base.fan_damage and p.hammer_damage == base.hammer_damage, "không còn giảm sát thương khi cây khóa")
	check(is_equal_approx(p.gun_fire_interval, base.gun_fire_interval) and p.gun_max_ammo == base.gun_max_ammo, "Súng giữ tốc bắn / băng đạn gốc")
	base.free()
	p.passive_stacks = p.max_passive
	p.ultimate_charge = p.ultimate_charge_max
	check(not p.can_afford_e_passive(), "E bị khóa (đủ năng lượng vẫn không dùng được)")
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
	var c_e := price(&"Sword", "e")
	var c_hold := price(&"Sword", "hold")
	var c_ult := price(&"Sword", "ult")
	var c_dash := price(&"Sword", "dash")
	give("amber", c_e + c_hold + c_ult + 15)
	check(not WeaponSkills.unlock(&"Sword", "ult"), "R chưa mở E → không mở được")
	check(not WeaponSkills.unlock(&"Sword", "dash"), "Chém lướt chưa mở Hold → không mở được")
	check(WeaponSkills.unlock(&"Sword", "e") and GameMaterials.count("amber") == c_hold + c_ult + 15, "mở E trừ %d Hổ phách (còn %d)" % [c_e, GameMaterials.count("amber")])
	check(WeaponSkills.unlock(&"Sword", "ult"), "mở E xong là mở được R ngay")
	check(not WeaponSkills.unlock(&"Sword", "e"), "đã mở thì không mở lại")
	check(WeaponSkills.unlock(&"Sword", "hold"), "mở Hold")
	check(GameMaterials.count("amber") == 15, "E + R + Hold trừ đúng Hổ phách (còn %d)" % GameMaterials.count("amber"))
	give("amber", c_dash - 1)
	give("sand_gem", 999)
	check(not WeaponSkills.unlock(&"Sword", "dash"), "Chém lướt cần %d Hổ phách – có Ngọc sa thạch cũng không mở được" % c_dash)
	give("amber", c_dash)
	check(WeaponSkills.unlock(&"Sword", "dash") and GameMaterials.count("amber") == 0, "đủ Hổ phách → mở Chém lướt")
	check(WeaponSkills.count_owned(&"Sword") == 5, "Kiếm mở đủ 5 ô")
	sm().call("set_value", "progress", "weapon_fan", null)
	give("sand_gem", 999)
	check(not WeaponSkills.unlock(&"Fan", "e"), "chưa có Quạt → không mở được cây Quạt")
	# lưu qua save
	WeaponSkills.load_saved()
	check(WeaponSkills.owned(&"Sword", "dash"), "nạp lại từ save vẫn còn")


func t_foxy_unlocked() -> void:
	print("[5] Foxy3D sau khi mở")
	await _spawn_foxy()
	check(p.skill_ok("dash", Foxy3D.WEAPON_SWORD, false), "chém lướt dùng được")
	p.passive_stacks = p.max_passive
	p.ultimate_charge = p.ultimate_charge_max
	check(p.can_afford_e_passive() and p.can_afford_hold_passive() and p.can_cast_ultimate(), "E / Hold / R dùng được")
	# mở 1 ô lúc đang chơi → dùng được ngay
	sm().call("set_value", "progress", "weapon_gun", true)
	give("swamp_scale", 999)
	p.current_weapon = Foxy3D.WEAPON_GUN
	check(not p.toggle_gun_enhancement(), "Súng: E chưa mở")
	WeaponSkills.unlock(&"Gun", "e")
	check(p.toggle_gun_enhancement() and p.is_gun_enhanced, "mở E Súng → bật đạn đại bác ngay")
	p.toggle_gun_enhancement()
	# Quạt: ô "dash" = Lướt gió (cú lướt bung vòng gió) – chưa mở thì lướt thường
	sm().call("set_value", "progress", "weapon_fan", true)
	give("sand_gem", 999)
	p.current_weapon = Foxy3D.WEAPON_FAN
	var dst = p.fsm.states.dash
	dst.fan_dash_burst_count = 0
	p.fsm.change_state(dst)
	await frames(30)
	check(dst.fan_dash_burst_count == 0, "Quạt: chưa mở Lướt gió → lướt không bung gió")
	WeaponSkills.unlock(&"Fan", "hold")
	WeaponSkills.unlock(&"Fan", "dash")
	p.fsm.change_state(p.fsm.states.idle)
	await frames(5)
	p.fsm.change_state(dst)
	await frames(30)
	check(dst.fan_dash_burst_count > 0, "Quạt: mở Lướt gió → lướt bung vòng gió (%d)" % dst.fan_dash_burst_count)
	p.fsm.change_state(p.fsm.states.idle)
	await frames(5)
	p.current_weapon = Foxy3D.WEAPON_SWORD
	# Vô tận / autotest: không khóa
	remove_meta("skill_tree_test")
	WeaponSkills.reset_all()
	await _spawn_foxy()
	check(p.skill_ok("dash", Foxy3D.WEAPON_HAMMER, false), "không khóa → mọi kỹ năng dùng được")
	set_meta("skill_tree_test", true)


func t_ui() -> void:
	print("[6] Tab Kỹ năng trong túi đồ")
	WeaponSkills.reset_all()
	sm().call("set_value", "progress", "weapon_fan", null)
	sm().call("set_value", "progress", "weapon_gun", true)
	give("amber", price(&"Sword", "e") + 8)
	var layer := CanvasLayer.new()
	root.add_child(layer)
	var gm := root.get_node("GameManager")
	var inv := load("res://ui/inventory/inventory_ui.tscn").instantiate() as InventoryUI
	inv.visible = false
	layer.add_child(inv)
	await frames(2)
	gm.call("bind_inventory", inv, layer)
	gm.call("open_inventory", "skills")
	await frames(2)
	var page: SkillTreePage = inv.get_skill_page()
	check(inv.visible and page.visible and inv.tab == "skills", "K mở thẳng tab Kỹ năng")
	var tabs: Dictionary = page.get_weapon_tabs()
	check((tabs[&"Fan"] as Button).disabled and (tabs[&"Hammer"] as Button).disabled, "tab Quạt / Búa chưa có vũ khí → khóa")
	check(not (tabs[&"Gun"] as Button).disabled, "tab Súng đã có vũ khí → mở")
	var btn: Button = page.unlock_button
	check(btn is TexturedActionButton, "nút Mở khóa dùng TexturedActionButton")
	gm.call("select_skill_node", "basic")
	check(btn.disabled, "ô Cơ bản: nút mở khóa tắt")
	gm.call("select_skill_node", "ult")
	check(btn.disabled, "R chưa mở E: nút tắt")
	gm.call("select_skill_node", "e")
	check(not btn.disabled, "đủ Hổ phách cho E: nút sáng")
	btn.pressed.emit()
	await frames(1)
	check(WeaponSkills.owned(&"Sword", "e") and GameMaterials.count("amber") == 8, "bấm Mở khóa → mở E, trừ nguyên liệu")
	gm.call("select_skill_node", "ult")
	check(btn.disabled, "R: đã mở E nhưng thiếu nguyên liệu → nút tắt")
	var info_icon := page.get_info_icon()
	check(info_icon != null and info_icon.icon_only and info_icon.icon_texture != null
		and page.find_children("*", "VideoStreamPlayer", true, false).is_empty(),
		"chi tiết kỹ năng giữ ô ảnh tĩnh phóng lớn (không VideoStreamPlayer)")
	var all_icons_ok := true
	for w: StringName in WeaponSkills.WEAPONS:
		for id: String in ["basic", "e", "hold", "ult", "dash"]:
			var tex := WeaponSkills.icon_texture(w, id)
			if tex == null or not tex.resource_path.ends_with(".webp"):
				all_icons_ok = false
	check(all_icons_ok, "đủ 20 icon WebP kỹ năng cho cả 4 vũ khí")
	(tabs[&"Gun"] as Button).pressed.emit()
	await frames(1)
	var nb: Dictionary = page.get_node_buttons()
	check(page.weapon == &"Gun" and nb.size() == 5, "chuyển sang cây Súng (5 ô)")
	check(nb["e"].position.x == nb["hold"].position.x and nb["e"].position.y < nb["hold"].position.y, "cây ngang: E trên, Hold dưới cùng cột")
	check(nb["ult"].position.x > nb["e"].position.x and nb["dash"].position.x == nb["ult"].position.x, "cây ngang: R / Chém lướt ở cột 3")
	var s_tex: Dictionary = {}
	for id in nb:
		var b := nb[id] as SkillNodeCard
		s_tex[id] = [b.owned, b.learnable(), b.bright()]
	check(s_tex["basic"][0] and s_tex["basic"][2], "ô Cơ bản: đã học (sáng)")
	check(not s_tex["ult"][2], "Súng R chưa học được → tối + khóa")
	var ult_lock := (nb["ult"] as SkillNodeCard).get_node_or_null("SquareRoot/IconFrame/LockIcon") as TextureRect
	check(ult_lock != null and ult_lock.visible and ult_lock.texture != null
		and ult_lock.texture.resource_path == "res://assets/ui/icon-lock.svg",
		"ô bị khóa dùng res://assets/ui/icon-lock.svg")
	var right_edge := 0.0
	for id in nb:
		right_edge = maxf(right_edge, nb[id].position.x + nb[id].size.x)
	check(right_edge < 706.0, "cây nằm gọn trang trái (mép phải %d)" % int(right_edge))
	var mats: Array = inv.get("_page_rects")
	var col: Color = (mats[0].material as ShaderMaterial).get_shader_parameter("base_color") if mats[0].material is ShaderMaterial else (mats[0] as CanvasItem).modulate
	check(col.r < 0.85, "tab Kỹ năng: giấy sậm hơn túi đồ")
	gm.call("set_inventory_tab", "items")
	check(not page.visible, "về tab Túi đồ")
	col = (mats[0].material as ShaderMaterial).get_shader_parameter("base_color") if mats[0].material is ShaderMaterial else (mats[0] as CanvasItem).modulate
	check(col.r > 0.86, "tab Túi đồ: giấy về màu cũ")
	gm.call("close_inventory")
	await frames(2)
	layer.queue_free()
