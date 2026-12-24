extends SceneTree

## Kiểm tra Cửa hàng mới "Quầy Bác Thợ Rèn" (ui/endless/endless_shop_overlay.gd + ui/endless/shop/):
## [1] chữ và số liệu của quầy (SmithShopInfo); [2] chạm = xem, bấm Mua mới mất vàng, nháy đúp = mua nhanh;
## [3] góc lò rèn (tỉ lệ ra đồ thật); [4] tab Echo khóa tới khi có Echo; [5] bố cục ở nhiều tỉ lệ màn hình.
## Chạy: godot --headless --fixed-fps 60 --path . --script res://tests/endless_smith_shop_autotest.gd

const Rules := preload("res://data/endless/endless_rules.gd")
const Catalog := preload("res://data/endless/endless_catalog.gd")
const INFO := "res://ui/endless/shop/smith_shop_info.gd"
const SHOP_SCENE := "res://ui/endless/endless_shop_overlay.tscn"

var passes := 0
var failures: Array[String] = []
var sm: Node
var erm: Node
var host: SubViewport
var shop: Control
var _backup := {}


func _initialize() -> void:
	_run.call_deferred()


func check(cond: bool, label: String) -> void:
	if cond:
		passes += 1
	else:
		failures.append(label)
	print("  PASS  " if cond else "  FAIL  ", label)


func frames(n: int) -> void:
	for i in n:
		await process_frame


func _run() -> void:
	sm = root.get_node("SaveManager")
	erm = root.get_node("EndlessRunManager")
	_backup_run()
	_new_run()
	t_info()
	t_pictures()
	await _open_shop(Vector2i(1152, 648))
	await t_look_then_buy()
	await t_star_rings()
	await t_stat_caps()
	await t_owned_items()
	await t_forge_corner()
	await t_echo_tab()
	await t_detail_panel()
	_close_shop()
	await t_real_clicks()
	await t_drag_to_sell()
	await t_phone_same_as_pc()
	await t_layouts()
	erm.leave_run()
	_restore_run()
	print("KẾT QUẢ: %d PASS, %d FAIL" % [passes, failures.size()])
	for f in failures:
		print("   - ", f)
	quit(0 if failures.is_empty() else 1)


## Mọi trang bị và Echo có tranh riêng, không món nào trùng tranh món khác; Echo dùng cùng một tranh ở mọi màn.
func t_pictures() -> void:
	print("[1b] Tranh trang bị và Echo")
	var theme: GDScript = load("res://ui/endless/endless_ui_theme.gd")
	var seen := {}
	var missing: Array[String] = []
	var twins: Array[String] = []
	var ids: Array[String] = []
	ids.assign(Catalog.items().keys() + Catalog.echoes().keys())
	for id in ids:
		var tex: Texture2D = theme.item_icon_texture(id)
		if tex == null or tex.get_width() != 256:
			missing.append(id)
			continue
		var h := hash(tex.get_image().get_data())
		if seen.has(h):
			twins.append("%s = %s" % [id, seen[h]])
		seen[h] = id
	check(ids.size() == 26 and missing.is_empty(), "20 trang bị + 6 Echo đều có tranh 256 px (thiếu: %s)" % [missing])
	check(twins.is_empty(), "không có hai món dùng chung một tranh (%s)" % [twins])
	# tranh trang bị phủ kín ô, khung vẽ sẵn theo bậc: đổi bậc trong .tres mà quên dựng lại tranh thì báo ở đây
	var wrong: Array[String] = []
	for id: String in Catalog.items():
		var img: Image = theme.item_icon_texture(id).get_image()
		if img.is_compressed():
			img.decompress()
		var c := img.get_pixel(128, 7)
		var low := img.get_pixel(128, 249)
		var tier := 0 if c.s < 0.2 else (1 if low.h > 0.5 and low.h < 0.68 else (2 if low.h >= 0.68 else 3))
		if tier != int(Catalog.item(id).rarity) or img.get_pixel(40, 40).a < 1.0 or img.get_pixel(128, 2).a < 0.9:
			wrong.append("%s (tranh bậc %d, dữ liệu bậc %d)" % [id, tier, int(Catalog.item(id).rarity)])
	check(wrong.is_empty(), "20 trang bị phủ kín ô, khung đúng bậc xám / lam / tím / vàng (sai: %s)" % [wrong])
	for id: String in Catalog.echoes():
		var ic: Control = theme.create_icon(id, Vector2(36, 36), Color.CYAN)
		check(ic is TextureRect and (ic as TextureRect).texture == theme.item_icon_texture(id) and ic.modulate == Color.WHITE, "%s hiện đúng tranh, giữ nguyên màu" % id)
		ic.free()


## Vòng sáng quanh thẻ kiểu Đấu Trường Chân Lý: mua xong lên 2 sao / 3 sao; không còn chữ "×2".
func t_star_rings() -> void:
	print("[2b] Vòng báo lên sao")
	var one := func(star: int) -> Dictionary: return Rules.make_item("whetstone", star)
	var cases := [
		[[], 0, "chưa có món nào: không vòng"],
		[[one.call(1)], 0, "có 1 món: không vòng, không chữ ×2"],
		[[one.call(1), one.call(1)], 2, "có 2 món 1 sao: vòng 2 sao"],
		[[one.call(2), one.call(2), one.call(1)], 0, "có 2 món 2 sao nhưng thiếu món 1 sao: chưa có vòng"],
		[[one.call(2), one.call(2), one.call(1), one.call(1)], 3, "mua xong ghép liền hai nấc: vòng 3 sao"],
		[[one.call(3), one.call(3), one.call(1)], 0, "đã 3 sao: món 1 sao lẻ không tính nhầm"],
	]
	for c: Array in cases:
		await _restock()
		(erm.get("bench_items") as Array).assign(c[0])
		shop.call("refresh")
		await frames(2)
		var card: Node = shop.find_child("OfferCard_0", true, false)
		var r2 := card.find_child("StarRing2", true, false) != null
		var r3 := card.find_child("StarRing3", true, false) != null
		check(r2 == (c[1] == 2) and r3 == (c[1] == 3) and not _texts("OfferCard_0").contains("×"), c[2])
	await _restock()
	(erm.get("bench_items") as Array).assign([one.call(2), one.call(2), one.call(1), one.call(1)])
	shop.call("refresh")
	_press("Offer_0")
	await frames(2)
	check(shop.find_child("OfferCard_0", true, false).find_child("StarRing3", true, false) != null, "đang xem thẻ vẫn thấy vòng")
	await create_timer(0.45, true, false, true).timeout
	_press("BuyButton")
	check(erm.bench_items.is_empty() and int(erm.weapon_items[&"Sword"][0].star) == 3, "mua thẻ có vòng 3 sao: đúng là ra món 3 sao")
	await _restock()


func _backup_run() -> void:
	var cfg: ConfigFile = sm.get("_cfg")
	for sec in ["endless_run", "endless_record"]:
		_backup[sec] = {}
		for k in (cfg.get_section_keys(sec) if cfg.has_section(sec) else PackedStringArray()):
			_backup[sec][k] = cfg.get_value(sec, k)


func _restore_run() -> void:
	var cfg: ConfigFile = sm.get("_cfg")
	for sec in _backup:
		for k in (cfg.get_section_keys(sec) if cfg.has_section(sec) else PackedStringArray()):
			sm.set_value(sec, k, null)
		for k in _backup[sec]:
			sm.set_value(sec, k, _backup[sec][k])


func _offer(kind: String, id: String, rarity: int, cost: int) -> Dictionary:
	var o := {"kind": kind, "id": id, "rarity": rarity, "cost": cost, "sold": false, "locked": false}
	if kind == "talent":
		o["weapon"] = id
	return o


func _new_run() -> void:
	erm.start_new_run(42)
	erm.choose_weapon(&"Sword")
	erm.augment_choices[0] = "berserker"
	erm.choose_augment(0)
	erm.gold = 100
	erm.locked_shop_offers = [
		_offer("item", "whetstone", 0, 3), _offer("item", "gun_powder_pouch", 0, 3), _offer("stat", "stat_max_hp", 1, 5),
		_offer("talent", "Sword", 0, 4), _offer("item", "badge_endurance", 0, 3)]


# --- [1] ------------------------------------------------------------------------------------------

func t_info() -> void:
	print("[1] Chữ và số liệu của quầy")
	var info: GDScript = load(INFO) if ResourceLoader.exists(INFO) else null
	check(info != null, "có SmithShopInfo")
	if info == null:
		return
	for lv in range(1, 7):
		var want: Array = Rules.SHOP_ODDS[lv - 1].map(func(x: float) -> int: return roundi(x * 100.0))
		check(info.odds(lv) == want, "tỉ lệ ra đồ cấp %d: %s" % [lv, want])
	# Mọi món: có tên, 1–2 dòng số trên thẻ, câu công dụng không còn chữ kỹ thuật
	var bad: Array[String] = []
	for id: String in Catalog.items():
		for star in [1, 2, 3]:
			var d: Dictionary = info.describe_item(id, star)
			var txt := "%s | %s" % [d.effect, " ".join(PackedStringArray(d.card_lines))]
			if String(d.name) == "" or d.card_lines.size() < 1 or d.card_lines.size() > 2 or String(d.effect) == "":
				bad.append(id + " thiếu")
			for w in ["Proc", "ATK", "HP", "Skill", "Hold", "Max", "{", "%s", "%d"]:
				if txt.contains(w):
					bad.append("%s còn '%s'" % [id, w])
	var old: Array[String] = []
	for group: Dictionary in [Catalog.items(), Catalog.echoes(), Catalog.augments(), Catalog.talents(), Catalog.stat_cards()]:
		for id in group:
			for prop in ["display_name", "description", "active_description", "passive_description", "tier_names", "tier_descriptions"]:
				if prop in group[id] and str(group[id].get(prop)).to_lower().contains("nội tại"):
					old.append("%s.%s" % [id, prop])
	check(old.is_empty(), "chế độ Vô Tận gọi chung là Năng lượng, không còn chữ Nội tại (%s)" % [old])
	for w: StringName in Catalog.talents():
		for lv in 5:
			if info.talent_card_lines(w, lv).is_empty():
				bad.append("%s bậc %d thiếu chữ thẻ" % [w, lv + 1])
	check(bad.is_empty(), "20 món × 3 sao + 20 bậc thiên phú đủ chữ, không chữ kỹ thuật %s" % [bad.slice(0, 4)])
	var wh: Dictionary = info.describe_item("whetstone", 2)
	check(wh.lines == ["+18% sát thương"], "Đá Mài 2★ ghi số đã nhân sao: %s" % [wh.lines])
	# Trước → sau
	var now: Dictionary = info.stats(erm)
	var then: Dictionary = info.stats_if(erm, {"kind": "offer", "index": 0})
	check(int(now.atk_pct) == 100 and int(then.get("atk_pct", 0)) == 110, "Đá Mài lắp vào Kiếm: sát thương 100 → 110")
	check(info.stats_if(erm, {"kind": "offer", "index": 1}).is_empty(), "đồ của Súng khi cầm Kiếm: không hứa đổi chỉ số")
	check(int(info.stats_if(erm, {"kind": "offer", "index": 2}).get("max_hp", 0)) == int(now.max_hp) + 28, "thẻ Máu bậc Hiếm: +28")
	var badge: Dictionary = info.stats_if(erm, {"kind": "offer", "index": 4})
	check(int(badge.get("max_hp", 0)) == int(now.max_hp) + 20 and int(badge.get("dr_pct", 0)) == 6, "Huy Hiệu: +20 máu, giảm 6% sát thương nhận")
	erm.weapon_items[&"Sword"] = [Rules.make_item("fire_ring", 1), Rules.make_item("frost_shard", 1), Rules.make_item("storm_eye", 1)]
	check(info.stats_if(erm, {"kind": "offer", "index": 0}).is_empty(), "ba ô đã kín: không có số 'sau'")
	erm.weapon_items[&"Sword"] = [Rules.make_item("whetstone", 1), Rules.make_item("whetstone", 1)]
	check(int(info.stats_if(erm, {"kind": "offer", "index": 0}).get("atk_pct", 0)) == 118, "mua bản thứ ba: tính luôn gộp thành 2★ (120 → 118)")
	erm.weapon_items[&"Sword"] = []


# --- Cửa hàng --------------------------------------------------------------------------------------

func _open_shop(size: Vector2i) -> void:
	host = SubViewport.new()
	host.size = size
	host.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(host)
	shop = (load(SHOP_SCENE) as PackedScene).instantiate()
	host.add_child(shop)
	await frames(1)
	shop.call("open")
	await frames(2)


func _close_shop() -> void:
	shop.call("close")
	host.free()
	paused = false


func _btn(n: String) -> Button:
	return shop.find_child(n, true, false) as Button


func _press(n: String) -> bool:
	var b := _btn(n)
	if b == null or b.disabled or not b.is_visible_in_tree():
		return false
	b.pressed.emit()
	return true


func _texts(n: String) -> String:
	var node := shop.find_child(n, true, false)
	if node == null:
		return ""
	var out := PackedStringArray()
	for c in node.find_children("*", "", true, false) + [node]:
		if c is Label or c is Button:
			out.append(c.text)
		elif c is RichTextLabel:
			out.append(c.get_parsed_text())
	return " | ".join(out)


func _restock() -> void:
	erm.gold = 100
	erm.bench_items = []
	erm.weapon_items[&"Sword"] = []
	erm.weapon_talents[&"Sword"] = 0
	for o in erm.locked_shop_offers:
		o.sold = false
		o.locked = false
	shop.set("focus", {})
	shop.call("refresh")
	await frames(1)


func t_look_then_buy() -> void:
	print("[2] Chạm = xem, Mua mới mất vàng")
	await _restock()
	check(_btn("BuyButton") == null, "chưa chọn gì: không có nút Mua")
	check(_press("Offer_0") and erm.gold == 100 and erm.bench_items.is_empty(), "chạm thẻ: vàng không đổi")
	check(_texts("DetailPanel").contains("Đá Mài Sắc Bén"), "bảng chi tiết hiện Đá Mài")
	var rows := _texts("StatsPanel")
	check(rows.contains("Hút máu") and rows.contains("Hồi năng lượng") and not rows.contains("Tốc") and not rows.contains("ội tại"),
		"cột Foxy: có Hút máu, Hồi năng lượng; không còn Tốc đánh / Tốc chạy / Nội tại")
	check(_texts("StatsPanel").contains("110%"), "cột Foxy hiện sát thương sau khi lắp: 110%")
	await create_timer(0.45, true, false, true).timeout
	check(_press("BuyButton") and erm.gold == 97 and erm.bench_items.is_empty() and erm.weapon_items[&"Sword"].size() == 1, "bấm Mua: trừ 3 vàng, đồ lắp luôn vào Kiếm")
	check(_btn("BuyButton") == null and not bool(_btn("Offer_0") != null and not _btn("Offer_0").disabled), "mua xong bỏ chọn, thẻ đã bán khóa lại")
	await _restock()
	_press("Offer_0")
	check(_press("Offer_0") and erm.gold == 97, "nháy đúp cùng một thẻ: mua nhanh")
	await _restock()
	_press("Offer_0")
	_press("Offer_4")
	check(erm.gold == 100 and int(shop.get("focus").get("index", -1)) == 4, "nháy hai thẻ khác nhau: chỉ xem, không mua nhầm")
	_press("Offer_2")
	check(_press("BuyButton") and not erm.stat_bonuses.is_empty(), "mua được thẻ chỉ số")
	_press("Offer_3")
	check(_press("BuyButton") and int(erm.weapon_talents[&"Sword"]) == 1, "mua được thẻ thiên phú")
	await _restock()
	_press("Offer_4")
	erm.gold = 2
	shop.call("refresh")
	check(_btn("BuyButton") != null and _btn("BuyButton").disabled, "thiếu vàng: nút Mua tắt")
	erm.gold = 100
	var ids := ["fire_ring", "frost_shard", "storm_eye", "energy_core", "armor_breaker", "lightning_gauntlet", "swift_feather", "phoenix_heart", "eternal_crown", "vampiric_blade"]
	erm.bench_items = ids.map(func(id: String) -> Dictionary: return Rules.make_item(id, 1))
	shop.call("refresh")
	check(not _btn("BuyButton").disabled, "túi đầy nhưng Kiếm còn ô trống: vẫn mua được")
	erm.weapon_items[&"Sword"] = ["fire_ring", "frost_shard", "storm_eye"].map(func(id: String) -> Dictionary: return Rules.make_item(id, 3))
	shop.call("refresh")
	check(_btn("BuyButton").disabled, "túi và ô đồ đều đầy: nút Mua tắt")
	_press("Offer_4")
	_press("Offer_4")
	check(erm.gold == 100, "túi và ô đồ đều đầy: nháy đúp cũng không mất vàng")
	await _restock()
	_press("Offer_0")
	_press("RerollButton")
	check(shop.get("focus").is_empty() and _btn("BuyButton") == null, "đổi hàng: bỏ món đang xem")
	erm.locked_shop_offers = [_offer("item", "whetstone", 0, 3), _offer("item", "gun_powder_pouch", 0, 3), _offer("stat", "stat_max_hp", 1, 5),
		_offer("talent", "Sword", 0, 4), _offer("item", "badge_endurance", 0, 3)]


func t_stat_caps() -> void:
	print("[2c] Chỉ số đã tối đa")
	await _restock()
	var keep: Array = erm.locked_shop_offers.duplicate(true)
	var old: Dictionary = erm.stat_bonuses.duplicate()
	erm.locked_shop_offers = [_offer("stat", "stat_crit_rate", 3, 12), _offer("stat", "stat_max_hp", 0, 3), _offer("item", "storm_eye", 2, 8)]
	erm.stat_bonuses = {"crit_rate": 0.1}
	shop.call("refresh")
	check(not _texts("StatsPanel").contains("Tối đa"), "chưa đầy: cột Foxy không có chữ Tối đa")
	_press("Offer_0")
	check(_texts("DetailPanel").contains("Tối đa 100%"), "xem thẻ Chí mạng: nói rõ tối đa 100%")
	_press("Offer_1")
	check(not _texts("DetailPanel").contains("%"), "thẻ Máu: không có mức tối đa")
	erm.stat_bonuses = {"crit_rate": 1.4}
	shop.set("focus", {})
	shop.call("refresh")
	check(_texts("StatsPanel").contains("Tối đa") and _texts("StatsPanel").contains("100%") and not _texts("StatsPanel").contains("140%"),
		"đầy: cột Foxy ghi 100% + Tối đa")
	var info: GDScript = load("res://ui/endless/shop/smith_shop_info.gd")
	check(int(info.call("_compute", info.call("_snapshot", erm)).crit_dmg_pct) == 170, "phần dư 40% đổi thành +20% ST chí mạng, đúng như lúc đánh")
	_press("Offer_0")
	check(_btn("BuyButton").disabled and _texts("DetailPanel").contains("Đã tối đa"), "đầy: nút Mua tắt, ghi Đã tối đa")
	erm.stat_bonuses = {"passive_gain_pct": 9.0, "lifesteal_pct": 9.0}
	var c: Dictionary = info.call("_compute", info.call("_snapshot", erm))
	check(int(c.energy_pct) == 200 and int(c.lifesteal_pct) == 25, "Hồi năng lượng 200%, Hút máu 25%")
	erm.stat_bonuses = old
	erm.locked_shop_offers = keep
	await _restock()


func t_owned_items() -> void:
	print("[2b] Đồ của mình: xem, lắp, tháo, bán")
	await _restock()
	erm.bench_items = [Rules.make_item("whetstone", 1), Rules.make_item("gun_powder_pouch", 1)]
	shop.call("refresh")
	check(_press("Bench_0") and _btn("SellButton") != null and _btn("EquipButton") != null, "chọn đồ trong túi: có nút Lắp và Bán")
	check(_press("EquipButton") and erm.weapon_items[&"Sword"].size() == 1, "Lắp: vào vũ khí đang cầm")
	check(_press("Slot_Sword_0") and erm.weapon_items[&"Sword"].size() == 1 and _texts("DetailPanel").contains("Đá Mài"), "bấm ô đang lắp lần 1: chỉ xem")
	check(_press("Slot_Sword_0") and erm.weapon_items[&"Sword"].is_empty() and erm.bench_items.size() == 2, "bấm lần 2: tháo về túi")
	var g: int = erm.gold
	_press("Bench_0")
	var id := String(erm.bench_items[0].id)
	check(_press("SellButton") and erm.gold > g and erm.bench_items.size() == 1 and String(erm.bench_items[0].id) != id, "nút Bán: được vàng, món biến mất")
	erm.weapon_items[&"Sword"] = [Rules.make_item("gun_powder_pouch", 1)]
	shop.call("refresh")
	_press("Slot_Sword_0")
	check(_texts("DetailPanel").contains("Không hợp"), "đồ Súng trên Kiếm: bảng chi tiết báo không hợp")
	_press("UnequipButton")
	check(erm.weapon_items[&"Sword"].is_empty(), "nút Tháo")


func t_forge_corner() -> void:
	print("[3] Góc lò rèn")
	await _restock()
	erm.shop_level = 4
	erm.shop_exp = 12
	shop.call("refresh")
	var t := _texts("ForgeCorner")
	check(t.contains("Cấp 4") and t.contains("12/28"), "cấp và EXP bằng số: %s" % t)
	for p in ["25%", "40%", "27%", "8%"]:
		check(_texts("OddsRow").contains(p), "tỉ lệ cấp 4 có %s" % p)
	check(not _texts("OddsRow").contains("18%"), "bình thường chưa hiện cấp kế")
	_btn("BuyExpButton").mouse_entered.emit()
	for p in ["15%", "30%", "37%", "18%"]:
		check(_texts("OddsRow").contains(p), "rê vào Nâng lò: có %s của cấp 5" % p)
	_btn("BuyExpButton").mouse_exited.emit()
	check(not _texts("OddsRow").contains("18%"), "rời ra: về như cũ")
	check(_press("OddsRow") and _texts("OddsRow").contains("18%"), "chạm bảng tỉ lệ cũng hiện cấp kế")
	erm.shop_level = 6
	shop.call("refresh")
	check(_btn("BuyExpButton").disabled and _texts("ForgeCorner").contains("Tối đa"), "cấp 6: nâng lò tắt, ghi Tối đa")
	erm.shop_level = 1
	erm.shop_exp = 0
	erm.reroll_free_tokens = 2
	shop.call("refresh")
	check(_texts("ForgeCorner").contains("Miễn phí"), "có lượt đổi miễn phí thì ghi Miễn phí")
	erm.reroll_free_tokens = 0


func t_echo_tab() -> void:
	print("[4] Tab Echo")
	shop.call("set_center_tab", "echo")
	check(String(shop.get("active_tab")) == "weapons" and _btn("TabEcho").disabled, "chưa có Echo: tab khóa")
	erm.stage = 5
	erm.unlocked_echoes.assign(["echo_sword", "echo_striker"])
	erm.main_echo = "echo_sword"
	erm.sub_echoes.assign(["echo_striker"])
	shop.call("refresh")
	check(_press("TabEcho") and String(shop.get("active_tab")) == "echo", "có Echo: mở được tab")
	check(_texts("EchoSquad").contains("Kiếm Ảnh") and _texts("EchoSquad").contains("Lôi Ảnh") and _texts("EchoSquad").contains("giai đoạn 6"), "Echo chính, Echo sau, chỗ trống ghi giai đoạn 6")
	check(_press("SwapEcho_0") and erm.main_echo == "echo_striker", "nút đổi chỗ")
	check(_press("MainEchoCard") and _texts("DetailPanel").contains("Lôi Ảnh") and _texts("DetailPanel").contains("210%"), "bấm Echo: xem chiêu")
	shop.call("set_center_tab", "weapons")


func t_detail_panel() -> void:
	print("[4b] Bảng chi tiết")
	erm.weapon_talents[&"Sword"] = 2
	shop.call("refresh")
	check(_press("Talent_Sword") and _texts("DetailPanel").count("giây") >= 2, "bấm cụm đuôi: hiện cả năm bậc")
	check(int(_btn("Talent_Sword").get_meta("tier", -1)) == 2, "cụm đuôi có 2 đuôi sáng")
	check(_press("Core_0") and _texts("DetailPanel").contains("Cuồng Chiến Sĩ"), "bấm ô Lõi: xem Lõi")
	shop.set("focus", {})
	shop.call("refresh")
	check(_texts("DetailPanel").contains("Lương"), "không chọn gì: hiện vàng nhận sau trận")
	var st: int = erm.state
	erm.state = erm.RunState.COMBAT_WAVE
	shop.call("refresh")
	_press("Offer_0")
	check(_btn("BuyButton").disabled and _btn("RerollButton").disabled and _btn("BuyExpButton").disabled and _btn("StartButton").disabled,
		"mở lúc đang đánh: xem được, không mua / đổi / ra sân được")
	erm.state = st
	shop.call("refresh")
	check(_btn("CloseButton") != null and _press("CloseButton") and not bool(shop.get("is_open")), "nút đóng quầy")
	shop.call("open")


func t_layouts() -> void:
	print("[5] Bố cục ở nhiều tỉ lệ màn hình")
	for w: StringName in [&"Sword", &"Fan", &"Gun", &"Hammer"]:
		if not erm.unlocked_weapons.has(w):
			erm.unlocked_weapons.append(w)
		erm.weapon_items[w] = [Rules.make_item("eternal_crown", 3), Rules.make_item("lightning_gauntlet", 2), Rules.make_item("armor_breaker", 1)]
		erm.weapon_talents[w] = 5
	erm.bench_items = []
	for i in Rules.BENCH_SIZE:
		erm.bench_items.append(Rules.make_item(["eternal_crown", "lightning_gauntlet"][i % 2], 1 + i % 3))
	erm.gold = 9999
	erm.round_index = 5
	for size: Vector2i in [Vector2i(1152, 648), Vector2i(1152, 864), Vector2i(1440, 648), Vector2i(1404, 648), Vector2i(1920, 1080)]:
		await _open_shop(size)
		for tab in ["weapons", "echo"]:
			shop.call("set_center_tab", tab)
			_press("Offer_3")
			await frames(1)
			var view := Rect2(Vector2.ZERO, size).grow(1.5)
			var bad: Array[String] = []
			for c: Control in shop.find_children("*", "Control", true, false):
				if c.is_visible_in_tree() and (c is BaseButton or c is Label) and not view.encloses(c.get_global_rect()):
					bad.append("%s '%s' %s" % [c.name, c.get("text"), c.get_global_rect()])
				if c is Label and c.is_visible_in_tree() and c.autowrap_mode == TextServer.AUTOWRAP_OFF \
						and c.get_minimum_size().x > c.size.x + 1.5:
					bad.append("chữ tràn: " + c.text)
			check(bad.is_empty(), "%s tab %s: mọi nút và chữ trong khung %s" % [size, tab, bad.slice(0, 4)])
			var hits: Array[String] = []
			var list: Array = shop.find_children("*", "BaseButton", true, false).filter(func(b: Control) -> bool: return b.is_visible_in_tree())
			for a in list.size():
				for b in range(a + 1, list.size()):
					if not (list[a].is_ancestor_of(list[b]) or list[b].is_ancestor_of(list[a])) \
							and list[a].get_global_rect().grow(-2.0).intersects(list[b].get_global_rect().grow(-2.0)) \
							and not String(list[b].name).begins_with("Lock_"):
						hits.append("%s/%s" % [list[a].name, list[b].name])
			check(hits.is_empty(), "%s tab %s: không nút nào đè nhau %s" % [size, tab, hits.slice(0, 4)])
		_close_shop()


func _names() -> Array:
	var out: Array = shop.find_children("*", "BaseButton", true, false).map(func(b: Node) -> String: return String(b.name))
	out.sort()
	return out


## Điện thoại dùng đúng bố cục PC (mua + lắp đồ trên cùng màn hình), chỉ to hơn; không còn lời bác thợ rèn.
func t_phone_same_as_pc() -> void:
	print("[5a] Điện thoại giống PC, chữ và ô to hơn")
	erm.gold = 100
	erm.stage = 1
	for o in erm.locked_shop_offers:
		o.sold = false
	erm.bench_items = [Rules.make_item("storm_eye", 2)]
	var pc := {}
	for size: Vector2i in [Vector2i(1152, 648), Vector2i(1440, 648)]:
		await _open_shop(size)
		_press("Offer_0")
		await frames(1)
		check(_btn("Offer_4") != null and _btn("Bench_9") != null and _btn("Slot_Sword_0") != null and _btn("BuyButton") != null,
			"%s: hàng bán, túi đồ, ô trang bị, nút Mua cùng một màn hình" % size)
		check(not _texts("DetailPanel").contains("“"), "%s: không còn lời bác thợ rèn" % size)
		if size.x == 1152:
			pc = {"names": _names(), "slot": _btn("Slot_Sword_0").size.x}
		else:
			check(_names() == pc.names, "điện thoại có đúng các nút như PC")
			check(_btn("Slot_Sword_0").size.x >= 54.0 and _btn("Slot_Sword_0").size.x > float(pc.slot), "ô trang bị to hơn PC (%.0f)" % _btn("Slot_Sword_0").size.x)
			for n in ["Bench_0", "BuyButton", "BuyExpButton", "RerollButton", "CloseButton", "TabEcho"]:
				check(minf(_btn(n).size.x, _btn(n).size.y) >= 44.0, "%s đủ to để chạm (%s)" % [n, _btn(n).size])
			var small: Array[String] = []
			for w: String in ["Sword", "Fan", "Gun", "Hammer"]:
				shop.call("look", {"kind": "talent", "weapon": w})
				for l: Label in shop.find_child("DetailPanel", true, false).find_children("*", "Label", true, false):
					if l.get_theme_font_size(&"font_size") < 13:
						small.append("%s (%d)" % [l.text, l.get_theme_font_size(&"font_size")])
			_press("Offer_0")
			for l: Label in shop.find_children("*", "Label", true, false):
				if l.is_visible_in_tree() and l.text != "" and l.text != "100%" and l.get_theme_font_size(&"font_size") < 14: # "100%" nhỏ = số cũ cạnh số mới
					small.append("%s (%d)" % [l.text, l.get_theme_font_size(&"font_size")])
			check(small.is_empty(), "chữ đủ to: thường ≥ 14, năm bậc thiên phú ≥ 13 %s" % [small])
		_close_shop()


func _mouse(at: Vector2, press: bool) -> void:
	var mv := InputEventMouseMotion.new()
	mv.position = at
	mv.global_position = at
	host.push_input(mv, true)
	if not press:
		return
	for down in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = down
		ev.position = at
		ev.global_position = at
		host.push_input(ev, true)
		await frames(1)


func _center(n: String) -> Vector2:
	var c := shop.find_child(n, true, false) as Control
	return c.get_global_rect().get_center() if c != null else Vector2(-1, -1)


## Bấm chuột thật (không gọi nút bằng lệnh) vào cụm đuôi thiên phú và ô Lõi → bảng bên phải hiện thông tin như trang bị.
## Kéo thả bằng chuột thật (không gọi thẳng hàm): thả ở bất kỳ chỗ nào trên vùng cam đều bán được.
func t_drag_to_sell() -> void:
	print("[4d] Kéo đồ xuống quầy để bán")
	for size: Vector2i in [Vector2i(1152, 648), Vector2i(1440, 648)]:
		erm.state = erm.RunState.SHOP
		await _open_shop(size)
		for c: Array in [["Bench_0", 0.5, "trong túi, thả giữa thẻ hàng"], ["Slot_Sword_0", 0.3, "trên Kiếm, thả lên thẻ hàng"], ["Bench_0", 0.402, "trong túi, thả vào khe giữa hai thẻ"],
				["Bench_0", 0.97, "trong túi, thả sát mép vùng cam"]]:
			await _restock()
			erm.bench_items = [Rules.make_item("fire_ring", 1)]
			erm.weapon_items[&"Sword"] = [Rules.make_item("storm_eye", 1)]
			erm.locked_shop_offers[1].sold = true
			shop.call("refresh")
			await frames(2)
			var gold: int = erm.gold
			var n: int = erm.bench_items.size() + erm.weapon_items[&"Sword"].size()
			await _mouse(_center(c[0]), false)
			await _hold(_center(c[0]), true)
			await _drag(_center(c[0]) + Vector2(0, 24))
			var veil := shop.find_child("SellDropOverlay", true, false) as Control
			await _drag(_center("Bench_0") + Vector2(0, 60))
			await frames(2)
			check(host.gui_is_dragging() and veil.visible, "%s: đang kéo món %s → vùng cam hiện" % [size, c[2]])
			var r := veil.get_global_rect()
			var at := r.position + r.size * Vector2(c[1], 0.5)
			await _drag(at)
			await _hold(at, false)
			await frames(2)
			check(erm.gold > gold and erm.bench_items.size() + erm.weapon_items[&"Sword"].size() == n - 1, "%s: kéo món %s → bán được (+%d)" % [size, c[2], erm.gold - gold])
		_close_shop()


func _hold(at: Vector2, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	e.position = at
	e.global_position = at
	host.push_input(e, true)
	await frames(1)


func _drag(to: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.button_mask = MOUSE_BUTTON_MASK_LEFT
	e.position = to
	e.global_position = to
	e.relative = Vector2(0, 24)
	host.push_input(e, true)
	await frames(1)


func t_real_clicks() -> void:
	print("[4c] Bấm thật vào thiên phú và Lõi")
	erm.stage = 1
	erm.unlocked_weapons.assign([&"Sword", &"Fan"])
	erm.active_augments.assign(["berserker"])
	erm.weapon_talents[&"Sword"] = 2
	for size: Vector2i in [Vector2i(1152, 648), Vector2i(1440, 648)]:
		await _open_shop(size)
		for w: Array in [["Sword", "Thiên phú Kiếm"], ["Fan", "Thiên phú Quạt"], ["Gun", "Thiên phú Súng"], ["Hammer", "Thiên phú Búa"]]:
			await _mouse(_center("Talent_" + w[0]), true)
			await _mouse(Vector2(2, 300), false)
			check(_texts("DetailPanel").contains(w[1]), "%s: bấm cụm đuôi → %s (%s)" % [size, w[1], "đã mở" if erm.has_weapon(StringName(w[0])) else "chưa mở"])
			check(shop.find_child("Picked", true, false) != null, "cụm đuôi đang xem có viền sáng")
		await _mouse(_center("Core_0"), true)
		await _mouse(Vector2(2, 300), false)
		check(_texts("DetailPanel").contains("Cuồng Chiến Sĩ") and shop.find_child("Picked", true, false) != null, "%s: bấm ô Lõi → thông tin Lõi" % size)
		await _mouse(_center("Core_1"), true)
		await _mouse(Vector2(2, 300), false)
		check(_texts("DetailPanel").contains("Ô Lõi trống") and _texts("DetailPanel").contains("giai đoạn 2"), "bấm ô Lõi trống → nói khi nào có Lõi")
		shop.call("look", {})
		await _mouse(_center("Talent_Fan"), false)
		await frames(1)
		check(_texts("DetailPanel").contains("Thiên phú Quạt") and shop.get("focus").is_empty(), "rê chuột vào cụm đuôi: xem tạm")
		await _mouse(_center("Core_0"), false)
		await frames(3)
		check(_texts("DetailPanel").contains("Cuồng Chiến Sĩ"), "rê chuột vào ô Lõi: xem tạm")
		await _mouse(_center("Core_0"), true)
		check(String(shop.get("focus").get("id", "")) == "berserker", "đang rê mà bấm thì vẫn ăn")
		await _mouse(Vector2(2, 300), false)
		shop.call("look", {})
		await frames(2)
		check(not _texts("DetailPanel").contains("Cuồng Chiến Sĩ"), "rời ra thì bảng về như cũ")
		_close_shop()
