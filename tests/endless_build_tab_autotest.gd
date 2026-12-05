extends SceneTree

## Kiểm tra tab "Build Foxy" trong Cửa hàng Endless:
## - Chuyển tab Cửa hàng ↔ Build; mở lại Cửa hàng luôn về tab Cửa hàng.
## - Lõi đang có: đủ tên + mô tả, Lõi Vô Tận chọn lặp gộp "×n", màu theo bể.
## - Thiên Phú: 5 mốc của mỗi vũ khí đã mở, mốc đã mở sáng + mô tả, mốc chưa mở mờ (mô tả ở tooltip).
## - Chỉ số: tách Thẻ & Lõi / Trang bị / Tổng (kể cả Toàn Năng 30%, đồ phòng hộ Echo 50% / 70%), mua Thẻ → cập nhật.
## - Bố cục nằm trọn 1152×648 ở cấu hình đầy nhất.
## Chạy: godot --headless --fixed-fps 60 --path . --script res://tests/endless_build_tab_autotest.gd

const Rules := preload("res://data/endless/endless_rules.gd")
const Catalog := preload("res://data/endless/endless_catalog.gd")
const SHOP_SCENE := "res://ui/endless/endless_shop_overlay.tscn"
const VIEW := Rect2(0, 0, 1152, 648)
const ALL_WEAPONS: Array[StringName] = [&"Sword", &"Fan", &"Gun", &"Hammer"]

var failures: Array[String] = []
var passes: int = 0
var sm: Node
var erm: Node
var shop: Control
var host: Control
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
		await process_frame


func _run() -> void:
	sm = root.get_node_or_null("SaveManager")
	erm = root.get_node_or_null("EndlessRunManager")
	check(sm != null and erm != null, "có autoload SaveManager + EndlessRunManager")
	if sm == null or erm == null:
		_finish()
		return
	root.size = Vector2i(1152, 648)
	_backup_sections()
	_new_run()
	host = Control.new()
	host.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(host)
	shop = (load(SHOP_SCENE) as PackedScene).instantiate()
	host.add_child(shop)
	await frames(1)
	shop.call("open")
	await frames(2)
	await t_tabs()
	await t_augments()
	await t_talents()
	await t_stats()
	await t_layout()
	await t_reopen()
	shop.call("close")
	host.free()
	paused = false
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


func _backup_sections() -> void:
	var cfg: ConfigFile = sm.get("_cfg")
	for sec in ["endless_run", "endless_record"]:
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


func _new_run() -> void:
	var cfg: ConfigFile = sm.get("_cfg")
	for k in (cfg.get_section_keys("endless_run") if cfg.has_section("endless_run") else []):
		sm.set_value("endless_run", k, null)
	erm.start_new_run(5)
	erm.choose_weapon(&"Sword")
	erm.augment_choices[0] = "berserker"
	erm.choose_augment(0)
	erm.state = erm.RunState.SHOP
	erm.gold = 100


func _node(n: String) -> Node:
	return shop.find_child(n, true, false)


func _label(n: String) -> Label:
	return _node(n) as Label


func _press(n: String) -> bool:
	var b := _node(n) as Button
	if b == null or b.disabled or not b.is_visible_in_tree():
		return false
	b.pressed.emit()
	return true


func _refresh() -> void:
	shop.call("refresh")
	await frames(2)


func t_tabs() -> void:
	print("[1] Chuyển tab")
	check(_node("TabShop") != null and _node("TabBuild") != null, "có 2 nút tab Cửa hàng / Build Foxy")
	check(int(shop.tab) == 0 and _node("Offers") != null and _node("BuildPanel") == null, "mặc định mở tab Cửa hàng")
	check(_press("TabBuild"), "bấm tab Build Foxy")
	await frames(2)
	check(int(shop.tab) == 1 and _node("BuildPanel") != null and _node("Offers") == null and _node("Bench") == null,
		"tab Build: hiện bảng Build, ẩn mặt hàng / Kho")
	check(shop.title_label.text == "Build của Foxy", "tiêu đề đổi thành 'Build của Foxy'")
	check((_node("TabBuild") as Button).button_pressed and not (_node("TabShop") as Button).button_pressed, "nút tab đang chọn được nhấn")
	check(_node("StartButton") != null and _node("CloseButton") != null, "tab Build vẫn có nút Chiến trận + Đóng")
	check(_press("TabShop"), "quay về tab Cửa hàng")
	await frames(2)
	check(_node("Offers") != null and _node("BuildPanel") == null, "tab Cửa hàng hiện lại mặt hàng")
	shop.call("set_tab", 1)
	await frames(2)


func t_augments() -> void:
	print("[2] Lõi đang có")
	erm.active_augments.assign(["berserker", "echo_storm", "omni_weapon", "infinite_vault", "infinite_vault"])
	await _refresh()
	var box := _node("Augments")
	check(box != null and box.get_child_count() == 4, "4 dòng Lõi (Lõi Vô Tận lặp gộp 1 dòng) – %d" % (box.get_child_count() if box else -1))
	check((_node("AugmentsTitle") as Label).text.contains("(5)"), "tiêu đề đếm 5 Lõi đã chọn")
	var first := box.get_child(0).get_node("Name") as Label
	check(first.text.contains(String(Catalog.augment("berserker").display_name)), "Lõi đầu: Cuồng Chiến Sĩ")
	var desc := box.get_child(0).get_node_or_null("Desc") as Label
	check(desc != null and desc.text == String(Catalog.augment("berserker").description), "kèm mô tả Lõi")
	var last := box.get_child(3).get_node("Name") as Label
	check(last.text.ends_with("×2"), "Lõi Vô Tận chọn 2 lần → '×2' (%s)" % last.text)
	var c0 := first.get_theme_color(&"font_color")
	var c1 := (box.get_child(2).get_node("Name") as Label).get_theme_color(&"font_color")
	var c3 := last.get_theme_color(&"font_color")
	check(c0 != c1 and c1 != c3 and c0 != c3, "màu theo bể: Tiêu Chuẩn / Nâng Cao / Vô Tận")
	check(_label("BuildInfo").text.contains("Lõi: 5"), "dòng thông tin: Lõi 5")
	erm.active_augments.assign([])
	await _refresh()
	check(_node("Augments").get_child_count() == 1 and (_node("Augments").get_child(0) as Label).text.contains("Chưa có"), "chưa có Lõi → dòng nhắc")


func t_talents() -> void:
	print("[3] Thiên Phú vũ khí")
	erm.unlocked_weapons.assign([&"Sword", &"Gun"])
	erm.current_weapon = &"Sword"
	erm.weapon_talents = {&"Sword": 2, &"Gun": 0}
	await _refresh()
	var sword: Resource = Catalog.talent(&"Sword")
	check(_label("TalentHead_Sword").text.contains("2 / 5") and _label("TalentHead_Sword").text.contains("đang cầm"), "Kiếm 2 / 5, đang cầm")
	check(_label("TalentHead_Gun").text.contains("0 / 5") and _node("TalentHead_Fan") == null, "Súng 0 / 5; Quạt chưa mở thì không hiện")
	var m1 := _label("Talent_Sword_1")
	var m2 := _label("Talent_Sword_2")
	var m3 := _label("Talent_Sword_3")
	check(m1 != null and bool(m1.get_meta("unlocked")) and m1.text.contains(String(sword.tier_descriptions[0])), "M1 đã mở: có mô tả hiệu ứng")
	check(bool(m2.get_meta("unlocked")) and m2.text.begins_with("✔ M2"), "M2 đã mở")
	check(not bool(m3.get_meta("unlocked")) and m3.text.begins_with("○ M3") and m3.tooltip_text.contains(String(sword.tier_descriptions[2])),
		"M3 chưa mở: mờ, mô tả ở tooltip")
	check(m1.get_theme_color(&"font_color") != m3.get_theme_color(&"font_color"), "mốc đã mở / chưa mở khác màu")
	var gun_open := 0
	for t in 5:
		if bool(_label("Talent_Gun_%d" % (t + 1)).get_meta("unlocked")):
			gun_open += 1
	check(gun_open == 0, "Súng 0 / 5 → không mốc nào sáng")
	# Mua Thiên Phú ở tab Cửa hàng → tab Build cập nhật
	shop.call("set_tab", 0)
	erm.locked_shop_offers = [{"kind": "talent", "id": "Gun", "weapon": "Gun", "rarity": 0, "cost": 4, "sold": false}]
	await _refresh()
	check(_press("Offer_0"), "mua Thiên Phú Súng ở tab Cửa hàng")
	shop.call("set_tab", 1)
	await frames(2)
	check(_label("TalentHead_Gun").text.contains("1 / 5") and bool(_label("Talent_Gun_1").get_meta("unlocked")), "tab Build: Súng 1 / 5, M1 sáng")


func t_stats() -> void:
	print("[4] Chỉ số hiện tại")
	erm.active_augments.assign([])
	erm.stat_bonuses = {}
	erm.player_max_hp = 100
	erm.player_hp = 80
	erm.weapon_items = {&"Sword": [], &"Gun": []}
	erm.echo_slots = []
	await _refresh()
	check(_label("Stat_atk_pct_cards").text == "–" and _label("Stat_atk_pct_total").text == "–", "chưa có gì: Tấn công '–'")
	check(_label("Stat_max_hp_total").text == "100" and _label("Stat_crit_dmg_total").text == "150%", "gốc: Máu 100, ST Chí mạng 150%")
	check(_label("CurrentHp").text.contains("80 / 100"), "Máu hiện tại 80 / 100")
	# Mua Thẻ Tấn công Tím (+22%) ở tab Cửa hàng
	shop.call("set_tab", 0)
	erm.locked_shop_offers = [{"kind": "stat", "id": "stat_atk", "rarity": 2, "cost": 8, "sold": false},
		{"kind": "stat", "id": "stat_max_hp", "rarity": 1, "cost": 5, "sold": false}]
	await _refresh()
	check(_press("Offer_0") and _press("Offer_1"), "mua Thẻ Tấn công Tím + Thẻ Máu Xanh")
	shop.call("set_tab", 1)
	await frames(2)
	check(_label("Stat_atk_pct_cards").text == "+22%" and _label("Stat_atk_pct_total").text == "+22%", "Thẻ Tấn công Tím → Thẻ & Lõi +22%")
	check(_label("Stat_max_hp_cards").text == "+28" and _label("Stat_max_hp_total").text == "128", "Thẻ Máu Xanh: +28 → Máu 128")
	# Trang bị: Đá Mài 2★ trên Kiếm (+18% ATK)
	erm.weapon_items[&"Sword"] = [Rules.make_item("whetstone", 2)]
	await _refresh()
	check(_label("Stat_atk_pct_items").text == "+18%" and _label("Stat_atk_pct_total").text == "+40%", "Đá Mài 2★: Trang bị +18%, Tổng +40%")
	check(_label("ProcAtk").text.contains("14.0"), "Base Proc ATK = 10 × 1,40 = 14,0")
	# Đồ trên vũ khí không cầm: chỉ tính khi có Toàn Năng
	erm.weapon_items[&"Gun"] = [Rules.make_item("badge_endurance", 1)]
	await _refresh()
	check(_label("Stat_max_hp_items").text == "–", "Huy Hiệu trên Súng (không cầm) → không tính")
	erm.active_augments.assign(["omni_weapon"])
	await _refresh()
	check(_label("Stat_max_hp_items").text == "+6" and _label("StatNotes").text.contains("30%"), "Toàn Năng: Huy Hiệu trên Súng tính 30% (+6 Máu)")
	erm.active_augments.assign([])
	erm.weapon_items[&"Gun"] = []
	# Đồ phòng hộ trên Echo: 50% / 70%
	erm.echo_slots = [{"echo_id": "guardian", "item": Rules.make_item("badge_endurance", 1)}]
	await _refresh()
	check(_label("Stat_max_hp_items").text == "+10" and _label("Stat_max_hp_total").text == "138" and _label("StatNotes").text.contains("50%"),
		"Huy Hiệu trên Echo: +10 Máu (50%) → 138")
	erm.active_augments.assign(["echo_resonance"])
	await _refresh()
	check(_label("Stat_max_hp_items").text == "+14" and _label("StatNotes").text.contains("70%"), "Cộng Hưởng: +14 Máu (70%)")
	erm.active_augments.assign([])
	erm.echo_slots = []
	# Chí mạng tràn 100%
	erm.stat_bonuses["crit_rate"] = 1.2
	await _refresh()
	check(_label("Stat_crit_rate_total").text.begins_with("100%") and _label("Stat_crit_rate_total").text.contains("10%"), "Chí mạng 120% → 100% (+10% ST CM)")
	erm.stat_bonuses.erase("crit_rate")
	# Thẻ Tốc chạy & Thể lực
	erm.stat_bonuses["move_speed_pct"] = 0.09
	erm.stat_bonuses["max_stamina"] = 15
	await _refresh()
	check(_label("Stat_move_speed_pct_total").text == "+9%" and _label("Stat_max_stamina_total").text == "+15", "Tốc chạy +9%%, Thể lực +15 (%s, %s)" % [_label("Stat_move_speed_pct_total").text, _label("Stat_max_stamina_total").text])


func _overflow() -> Array[String]:
	var bad: Array[String] = []
	for c in shop.get_node("Center").find_children("*", "Control", true, false):
		var ctrl := c as Control
		if not ctrl.is_visible_in_tree() or ctrl.get_global_rect().size == Vector2.ZERO:
			continue
		# phần nằm trong vùng cuộn được phép dài hơn khung (ScrollContainer cắt)
		var p := ctrl.get_parent()
		var in_scroll := false
		while p != null and p != shop:
			if p is ScrollContainer:
				in_scroll = true
				break
			p = p.get_parent()
		if in_scroll:
			continue
		if not VIEW.grow(0.5).encloses(ctrl.get_global_rect()):
			bad.append("%s %s" % [ctrl.name, str(ctrl.get_global_rect())])
	return bad


func t_layout() -> void:
	print("[5] Bố cục tab Build vừa 1152×648")
	erm.unlocked_weapons.assign(ALL_WEAPONS)
	erm.weapon_talents = {&"Sword": 5, &"Fan": 3, &"Gun": 4, &"Hammer": 5}
	var many: Array[String] = []
	for id in Catalog.augment_ids_in_pool(0) + Catalog.augment_ids_in_pool(1):
		many.append(id)
	erm.active_augments.assign(many)
	erm.echo_slots = [{"echo_id": "guardian", "item": Rules.make_item("phoenix_heart", 3)}]
	erm.round_index = 5
	await _refresh()
	await frames(2)
	var pr := (shop.get_node("Center/Panel") as Control).get_global_rect()
	check(VIEW.encloses(pr), "khung %s nằm trọn trong 1152×648" % str(pr))
	var bad := _overflow()
	check(bad.is_empty(), "không phần tử nào tràn khung (%s)" % ", ".join(bad.slice(0, 3)))
	for n in ["AugmentsScroll", "TalentsScroll", "StatsScroll", "StartButton", "CloseButton", "TabShop", "TabBuild"]:
		var c := _node(n) as Control
		check(c != null and VIEW.encloses(c.get_global_rect()), "%s trong khung" % n)
	var sc := _node("AugmentsScroll") as ScrollContainer
	check(sc != null and (_node("Augments") as Control).size.y > sc.size.y, "danh sách Lõi dài → cuộn được trong cột")
	var a := _node("AugmentsScroll") as Control
	var t := _node("TalentsScroll") as Control
	var s := _node("StatsScroll") as Control
	check(not a.get_global_rect().intersects(t.get_global_rect()) and not t.get_global_rect().intersects(s.get_global_rect()), "3 cột không đè nhau")


func t_reopen() -> void:
	print("[6] Mở lại Cửa hàng")
	shop.call("close")
	await frames(1)
	shop.call("open")
	await frames(2)
	check(int(shop.tab) == 0 and _node("Offers") != null, "đóng rồi mở lại → về tab Cửa hàng")
	check(not paused or shop.get("pause_game"), "pause theo modal như cũ")
