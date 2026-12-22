extends SceneTree

## Kiểm định tổng hợp Pha 2 (Redesigned Endless Mode):
## [1] Cửa hàng – Đội hình Echo (1 Chính [Q] + 2 Dự Bị + Đồ Echo):
##     trạng thái chưa mở khóa; hoán đổi Dự Bị <-> Chính (SwapEcho_0); lắp / đổi / tháo / kéo-thả Đồ Echo;
##     Auto-Merge 1★ → 2★ → 3★ gồm cả ô Đồ Echo + nhấn sáng nâng sao + SFX.
## [2] Tag vũ khí lệch (! cảnh báo, chỉ nhận chỉ số nền), 50% truyền phòng hộ từ Echo sang Foxy, Toàn Năng 30%.
## [3] Bố cục Cửa hàng & EndlessHudOverlay (tách GameHud – ADR 0005) nằm trọn và không đè nhau ở 1152×648.
## [4] VFX / SFX Endless & Echo [Q] Chủ động + 2 Dự Bị Bị động (không lỗi runtime).
## [5] Save / Resume SAVE_VERSION = 2 ở GĐ 7+: giữ nguyên 100% Vũ khí, Thiên Phú, Trang bị 1★–3★, Lõi, Echo, Chuỗi, Khóa ô, Vàng.
## Chạy: godot --headless --fixed-fps 60 --path . --script res://tests/endless_phase2_e2e_autotest.gd

const Rules := preload("res://data/endless/endless_rules.gd")
const Catalog := preload("res://data/endless/endless_catalog.gd")
const Vfx := preload("res://entities/endless/endless_vfx_helper.gd")
const UIFlow := preload("res://entities/endless/endless_ui_flow.gd")
const HudOverlay := preload("res://ui/endless/endless_hud_overlay.gd")
const GameHudScene := preload("res://ui/hud/game_hud.tscn")
const DUMMY_SCRIPT := preload("res://tests/endless_test_dummy.gd")
const SHOP_SCENE := "res://ui/endless/endless_shop_overlay.tscn"
const AUGMENT_SCENE := "res://ui/endless/endless_augment_select.tscn"
const TEST_SCENE := "res://tests/foxy_3d_test.tscn"
const VIEW := Rect2(0, 0, 1152, 648)
const ALL_WEAPONS: Array[StringName] = [&"Sword", &"Fan", &"Gun", &"Hammer"]


class ErrorCatcher extends Logger:
	var errors: Array[String] = []
	var enabled: bool = false

	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool,
			error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if not enabled or error_type == ERROR_TYPE_WARNING:
			return
		var msg := "%s:%d %s %s %s" % [file, line, function, code, rationale]
		for noise in ["aqueduct", "font", "uid://", "SaveManager"]:
			if msg.contains(noise):
				return
		errors.append(msg)

	func _log_message(_message: String, _error: bool) -> void:
		pass


class DummyHudTimer extends Node:
	func get_combat_timer_info() -> Dictionary:
		return {"active": true, "elapsed": 76.0, "par_time": 45.0, "overtime_tier": 2, "next_step_in": 14.0}


var failures: Array[String] = []
var passes: int = 0
var sm: Node
var erm: Node
var shop: Control
var host: SubViewport
var scene: Node3D
var foxy
var mod
var dummies: Array = []
var catcher := ErrorCatcher.new()
var _backup: Dictionary = {}


func _initialize() -> void:
	OS.add_logger(catcher)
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


func pframes(n: int) -> void:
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
	_new_run()
	await _open_shop()
	await t_echo_section_hidden()
	await t_echo_equip_ui()
	await t_merge_ui()
	await t_tags_and_transfer_labels()
	await t_layout()
	_close_shop()
	await t_vfx_sfx()
	await t_save_resume()
	erm.leave_run()
	_restore_sections()
	_finish()


func _finish() -> void:
	Catalog.clear_cache()
	OS.remove_logger(catcher)
	print("")
	print("KẾT QUẢ: %d PASS, %d FAIL" % [passes, failures.size()])
	for f in failures:
		print("  - ", f)
	quit(1 if failures.size() > 0 else 0)


func _backup_sections() -> void:
	var cfg: ConfigFile = sm.get("_cfg")
	for sec in ["endless_run", "endless_record", "progress", "progress_world", "resume"]:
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


func _section(sec: String) -> Dictionary:
	var cfg: ConfigFile = sm.get("_cfg")
	var d := {}
	if cfg.has_section(sec):
		for k in cfg.get_section_keys(sec):
			d[k] = cfg.get_value(sec, k)
	return d


func _new_run() -> void:
	var cfg: ConfigFile = sm.get("_cfg")
	for k in (cfg.get_section_keys("endless_run") if cfg.has_section("endless_run") else []):
		sm.set_value("endless_run", k, null)
	erm.start_new_run(42)
	erm.choose_weapon(&"Sword")
	erm.augment_choices[0] = "scholar"
	erm.choose_augment(0)
	erm.stage = 5
	erm.round_index = 2
	erm.gold = 300
	erm.state = erm.RunState.SHOP


# --- Cửa hàng (dựng trong SubViewport 1152×648 chuẩn xác) ------------------------------------

func _open_shop() -> void:
	host = SubViewport.new()
	host.name = "ShopHost"
	host.size = Vector2i(1152, 648)
	host.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(host)
	shop = (load(SHOP_SCENE) as PackedScene).instantiate()
	host.add_child(shop)
	await frames(1)
	shop.call("open")
	await frames(2)


func _close_shop() -> void:
	if shop != null and is_instance_valid(shop):
		shop.call("close")
	if host != null and is_instance_valid(host):
		host.free()
	shop = null
	host = null
	paused = false


func _btn(name: String) -> Button:
	return shop.find_child(name, true, false) as Button if shop != null else null


func _press(name: String) -> bool:
	var b := _btn(name)
	if b == null or b.disabled:
		return false
	b.pressed.emit()
	return true


## Mọi chữ đang hiện trên bảng chi tiết.
func _detail() -> String:
	return " | ".join(shop.find_child("DetailPanel", true, false).find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text))


func _refresh() -> void:
	shop.call("refresh")
	await frames(2)


func t_echo_section_hidden() -> void:
	print("[1] Đội hình Echo (Tab Echo) – trước và sau mở khóa GĐ 4–6")
	shop.call("set_center_tab", "echo")
	erm.unlocked_echoes.assign([])
	erm.main_echo = ""
	erm.sub_echoes.assign([])
	erm.echo_item = null
	await _refresh()
	check(_btn("TabEcho").disabled and shop.active_tab == "weapons" and _btn("EchoItemSlot") == null, "chưa có Echo → tab Echo khóa, không có ô Đồ Echo")
	erm.unlocked_echoes.assign(["echo_sword"])
	erm.main_echo = "echo_sword"
	shop.call("set_center_tab", "echo")
	await _refresh()
	check(shop.find_child("MainEchoCard", true, false) != null and _btn("EchoItemSlot") != null, "có Echo → hiện MainEchoCard + EchoItemSlot")


func t_echo_equip_ui() -> void:
	print("[1b] Đổi Echo Chính <-> Dự Bị + lắp / hoán đổi / tháo / kéo-thả & kéo xuống Shop Bán")
	shop.call("set_center_tab", "echo")
	erm.unlocked_echoes.assign(["echo_sword", "echo_guardian", "echo_striker"])
	erm.main_echo = "echo_sword"
	erm.sub_echoes.assign(["echo_guardian", "echo_striker"])
	erm.echo_item = null
	erm.bench_items = [Rules.make_item("fire_ring", 1), Rules.make_item("badge_endurance", 1), Rules.make_item("whetstone", 1)]
	await _refresh()
	check(_btn("SwapEcho_0") != null and _btn("SwapEcho_1") != null, "hiện nút hoán đổi Lên [Q] cho 2 Echo Dự Bị")
	check(_press("SwapEcho_0") and erm.main_echo == "echo_guardian" and erm.sub_echoes[0] == "echo_sword", "bấm SwapEcho_0 → Hộ Vệ lên Chính [Q]")
	await frames(1)
	check(_press("SwapEcho_0") and erm.main_echo == "echo_sword" and erm.sub_echoes[0] == "echo_guardian", "đổi lại Echo Kiếm lên Chính [Q]")
	await frames(1)

	check(_press("Bench_0") and int(shop.selected_bench) == 0, "chọn Nhẫn Lửa trong Kho")
	check(_press("EchoItemSlot") and erm.echo_item != null and String(erm.echo_item.id) == "fire_ring"
		and erm.bench_items.size() == 2, "bấm EchoItemSlot → lắp Nhẫn Lửa")
	await frames(1)
	_press("EchoItemSlot")
	check(_detail().contains(String(Catalog.item("fire_ring").display_name)) and erm.echo_item != null, "bấm ô Đồ Echo lần đầu: bảng chi tiết hiện Nhẫn Lửa, chưa tháo")
	shop.call("look", {})
	check(_press("Bench_0") and _press("EchoItemSlot") and String(erm.echo_item.id) == "badge_endurance"
		and String(erm.bench_items[0].id) == "fire_ring", "ô đã có đồ + chọn món khác → hoán đổi với Kho")
	await frames(1)
	check(_press("EchoItemSlot") and _press("EchoItemSlot") and erm.echo_item == null and erm.bench_items.size() == 3, "bấm EchoItemSlot hai lần → tháo về Kho")
	await frames(1)
	# Test kéo-thả lên EchoItemSlot & kéo xuống ShopSellDropZone để Bán kiểu ĐTCL
	var b0 := _btn("Bench_0")
	var e_slot := _btn("EchoItemSlot")
	var payload = b0.call("_get_drag_data", Vector2.ZERO)
	check(payload is Dictionary and bool(e_slot.call("_can_drop_data", Vector2.ZERO, payload)), "Drag-drop nhận diện Đồ Echo hợp lệ")
	e_slot.call("_drop_data", Vector2.ZERO, payload)
	await frames(1)
	check(erm.echo_item != null and String(erm.echo_item.id) == "fire_ring", "thả drag-drop lắp Nhẫn Lửa lên Echo Chính")
	var drop_shop := shop.find_child("ShopSellDropZone", true, false)
	var b_sell := _btn("Bench_1") # whetstone (cost 3 -> sell +2G)
	var g_pre := int(erm.gold)
	var sell_payload = b_sell.call("_get_drag_data", Vector2.ZERO)
	check(drop_shop != null and bool(drop_shop.call("_can_drop_data", Vector2.ZERO, sell_payload)), "Dock Shop nhận kéo thả Bán trang bị")
	drop_shop.call("_drop_data", Vector2.ZERO, sell_payload)
	await frames(1)
	check(erm.gold == g_pre + 2 and erm.bench_items.size() == 1, "thả món 3G vào Dock Shop → Bán +2G")
	erm.unequip_echo()
	await _refresh()
	var saved_state: Dictionary = sm.get_value("endless_run", "state", {})
	check(int(saved_state.get("version", 0)) == erm.SAVE_VERSION and String(saved_state.get("main_echo", "")) == "echo_sword",
		"thao tác Echo Auto-Save SAVE_VERSION = 2 vào endless_run")


func t_merge_ui() -> void:
	print("[1c] Auto-Merge có EchoItemSlot + nhấn sáng nâng sao")
	Vfx.reset_stats()
	shop.call("set_center_tab", "echo")
	erm.weapon_items[&"Sword"] = [Rules.make_item("whetstone", 1), Rules.make_item("whetstone", 1)]
	erm.bench_items = [Rules.make_item("whetstone", 1)]
	erm.echo_item = null
	await _refresh()
	_press("Bench_0")
	check(_press("EchoItemSlot"), "lắp Đá Mài 1★ thứ 3 vào EchoItemSlot")
	await frames(2)
	var sw: Array = erm.weapon_items[&"Sword"]
	check(sw.size() == 1 and int(sw[0].star) == 2 and erm.echo_item == null, "3 bản 1★ (2 Kiếm + 1 Echo) → 2★ trên Kiếm đang cầm")
	check(int(Vfx.counts.get(&"star_up_2", 0)) >= 1, "nhấn sáng vàng nâng sao 2★")
	check(String(shop.last_merge_text).contains("lên 2 sao"), "dòng báo gộp 2★")
	check(Vfx.sfx_log.has(&"star_up"), "SFX nâng sao")
	shop.call("set_center_tab", "weapons")
	await frames(2)
	var slot := _btn("Slot_Sword_0")
	check(slot != null, "chuyển Tab Vũ Khí thấy Slot_Sword_0 mang bản 2★")
	# 2★ ×3 → 3★: 1 bản 2★ trên Kiếm + 1 trên Echo + 1 trong Kho
	erm.echo_item = Rules.make_item("whetstone", 2)
	erm.bench_items = [Rules.make_item("whetstone", 2)]
	await _refresh()
	_press("Bench_0")
	check(_press("Slot_Sword_1"), "lắp Đá Mài 2★ thứ 2 vào Kiếm")
	await frames(2)
	sw = erm.weapon_items[&"Sword"]
	check(sw.size() == 1 and int(sw[0].star) == 3 and erm.echo_item == null and erm.bench_items.is_empty(),
		"3 bản 2★ (Kiếm + Echo + Kho) → 3★")
	check(int(Vfx.counts.get(&"star_up_3", 0)) >= 1 and String(shop.last_merge_text).contains("lên 3 sao"), "nhấn sáng nâng sao 3★")
	erm.weapon_items[&"Sword"] = []


func t_tags_and_transfer_labels() -> void:
	print("[2] Cảnh báo lệch Tag (!), truyền 50%% phòng hộ Echo")
	shop.call("set_center_tab", "weapons")
	erm.weapon_items[&"Sword"] = [Rules.make_item("gun_powder_pouch", 1)]
	erm.echo_item = Rules.make_item("badge_endurance", 2)
	await _refresh()
	_press("Slot_Sword_0")
	check(_detail().contains("Không hợp vũ khí này"), "lắp đồ [Súng] lên [Kiếm] → cảnh báo không hợp")
	shop.call("set_center_tab", "echo")
	shop.call("look", {})
	_press("EchoItemSlot")
	check(_detail().contains("50%"), "chi tiết đồ phòng hộ trên Echo: truyền 50%%")
	erm.echo_item = Rules.make_item("fire_ring", 1)
	shop.call("look", {})
	_press("EchoItemSlot")
	check(_detail().contains("chạy khi Echo ra chiêu"), "chi tiết đồ công trên Echo: chạy khi Echo ra chiêu")
	erm.weapon_items[&"Sword"] = []
	erm.echo_item = null


func _overflow(node: Node) -> Array[String]:
	var bad: Array[String] = []
	for c in node.find_children("*", "Control", true, false):
		var ctrl := c as Control
		if not (ctrl is BaseButton or ctrl is Label or ctrl is Panel) or not ctrl.is_visible_in_tree() or ctrl.get_global_rect().size == Vector2.ZERO:
			continue
		var r := ctrl.get_global_rect()
		if r.position.x < VIEW.position.x - 1.5 or r.position.y < VIEW.position.y - 1.5 \
				or r.end.x > VIEW.end.x + 1.5 or r.end.y > VIEW.end.y + 1.5:
			bad.append("%s %s" % [ctrl.name, str(r)])
	return bad


func t_layout() -> void:
	print("[3] Bố cục 2 Tab Cửa hàng & EndlessHudOverlay vừa 1152×648")
	check(Vector2(host.size) == VIEW.size, "viewport 1152×648 (%s)" % str(host.size))
	erm.round_index = 5
	erm.gold = 9999
	for w in ALL_WEAPONS:
		if not erm.unlocked_weapons.has(w):
			erm.unlocked_weapons.append(w)
		erm.weapon_items[w] = [Rules.make_item("eternal_crown", 3), Rules.make_item("lightning_gauntlet", 2), Rules.make_item("armor_breaker", 1)]
		erm.weapon_talents[w] = 5
	erm.bench_items = []
	for i in Rules.BENCH_SIZE:
		erm.bench_items.append(Rules.make_item(["eternal_crown", "lightning_gauntlet", "phoenix_heart", "vampiric_blade"][i % 4], 1 + i % 3))
	erm.unlocked_echoes.assign(["echo_sword", "echo_guardian", "echo_striker"])
	erm.main_echo = "echo_sword"
	erm.sub_echoes.assign(["echo_guardian", "echo_striker"])
	erm.echo_item = Rules.make_item("eternal_crown", 3)
	erm.active_augments.append("omni_weapon")
	erm.locked_shop_offers = [
		{"kind": "item", "id": "eternal_crown", "rarity": 3, "cost": 12, "sold": false, "locked": true},
		{"kind": "item", "id": "lightning_gauntlet", "rarity": 2, "cost": 8, "sold": false, "locked": false},
		{"kind": "stat", "id": "stat_atk", "rarity": 1, "cost": 5, "sold": false, "locked": false},
		{"kind": "talent", "id": "Hammer", "weapon": "Hammer", "rarity": 0, "cost": 4, "sold": false, "locked": false},
		{"kind": "item", "id": "whetstone", "rarity": 0, "cost": 3, "sold": false, "locked": false},
	]
	shop.call("set_center_tab", "weapons")
	await _refresh()
	_press("Bench_0")
	await frames(2)
	var bad_w := _overflow(shop)
	check(bad_w.is_empty(), "Tab Vũ Khí vừa 1152×648 (%s)" % ", ".join(bad_w.slice(0, 3)))
	var start := _btn("StartButton")
	check(start != null and VIEW.encloses(start.get_global_rect()) and start.text == "Gặp trùm!", "nút Gặp trùm! hiện đủ")
	check(_btn("SellButton") != null and _btn("EquipButton") != null, "đang chọn đồ trong túi → bảng chi tiết có nút Lắp, Bán")
	check(_btn("PeekButton") == null, "đã bỏ nút Ẩn (đóng quầy bằng nút X)")
	for n in ["CloseButton", "Bench_9", "Slot_Hammer_2", "EquipWeapon_Sword", "EquipWeapon_Hammer", "Offer_4", "Lock_4", "BuyExpButton", "RerollButton"]:
		var b := _btn(n)
		check(b != null and VIEW.encloses(b.get_global_rect().grow(-1.0)), "%s nằm gọn trong khung" % n)
	_btn("Slot_Sword_0").mouse_entered.emit()
	check(_detail().contains(String(Catalog.item("eternal_crown").display_name)), "rê vào đồ đang lắp → bảng chi tiết hiện tạm món đó")
	_btn("Slot_Sword_0").mouse_exited.emit()
	# Nút chọn vũ khí không đè các ô trang bị
	var ew_r := _btn("EquipWeapon_Sword").get_global_rect()
	var sw2_r := _btn("Slot_Sword_2").get_global_rect()
	check(not ew_r.intersects(sw2_r), "nút chọn vũ khí không đè Slot_Sword_2")

	var old_w: StringName = erm.current_weapon
	check(_press("EquipWeapon_Fan") and erm.current_weapon == &"Fan", "bấm khung Quạt để cầm Quạt")
	_press("EquipWeapon_" + String(old_w))
	check(erm.current_weapon == old_w, "đổi lại vũ khí ban đầu trong Shop")

	# Kiểm tra Tab Echo không tràn và không đè Bench
	shop.call("set_center_tab", "echo")
	await frames(2)
	var bad_e := _overflow(shop)
	check(bad_e.is_empty() and _btn("EchoItemSlot") != null and _btn("SwapEcho_1") != null, "Tab Echo vừa 1152×648 (%s)" % ", ".join(bad_e.slice(0, 3)))
	var esq := (shop.find_child("EchoSquad", true, false) as Control).get_global_rect()
	var b0 := _btn("Bench_0").get_global_rect()
	check(not esq.intersects(b0), "Tab Echo không đè hàng 10 ô Dự Bị")

	var sp := shop.find_child("StatsPanel", true, false) as Control
	check(sp != null and VIEW.encloses(sp.get_global_rect().grow(-1.0)), "cột chỉ số Foxy nằm gọn 1152×648")
	shop.call("set_center_tab", "weapons")
	erm.active_augments.erase("omni_weapon")

	# Kiểm tra HUD tách biệt ADR 0005 không đè GameHud ở 1152×648
	var hud_vp := SubViewport.new()
	hud_vp.size = Vector2i(1152, 648)
	hud_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(hud_vp)
	var dt := DummyHudTimer.new()
	hud_vp.add_child(dt)
	var gh: Control = GameHudScene.instantiate()
	hud_vp.add_child(gh)
	var eh: Control = HudOverlay.mount(hud_vp, dt)
	var bb := gh.find_child("BossBar", true, false) as Control
	if bb != null:
		bb.visible = true
	await frames(3)
	var pc_r := (gh.find_child("PlayerCluster", true, false) as Control).get_global_rect()
	var dn_ctrl := gh.find_child("DayNightIndicator", true, false) as Control
	var bb_r := bb.get_global_rect()
	var ot_r := (eh.find_child("OvertimePanel", true, false) as Control).get_global_rect()
	var eb_r := (eh.find_child("EchoHudBox", true, false) as Control).get_global_rect()
	check(eh.find_child("EconomyPanel", true, false) == null, "HUD Endless đã bỏ cụm Vàng góc trên phải")
	check(dn_ctrl != null and not dn_ctrl.visible, "HUD Endless tắt biểu tượng Mặt Trời (1152×648)")
	check(not ot_r.intersects(pc_r) and not eb_r.intersects(bb_r),
		"EndlessHudOverlay không đè GameHud (Overtime %s / Echo %s vs Player %s / BossBar %s)" % [ot_r, eb_r, pc_r, bb_r])
	hud_vp.queue_free()
	await frames(1)

	# Kiểm tra HUD tách biệt ở 1920x1080
	var hud_fhd := SubViewport.new()
	hud_fhd.size = Vector2i(1920, 1080)
	hud_fhd.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(hud_fhd)
	var dt_f := DummyHudTimer.new()
	hud_fhd.add_child(dt_f)
	var gh_f: Control = GameHudScene.instantiate()
	hud_fhd.add_child(gh_f)
	var eh_f: Control = HudOverlay.mount(hud_fhd, dt_f)
	await frames(3)
	var dn_f := gh_f.find_child("DayNightIndicator", true, false) as Control
	var ot_f := (eh_f.find_child("OvertimePanel", true, false) as Control).get_global_rect()
	check(dn_f != null and not dn_f.visible and ot_f.size.x > 0.0,
		"1920x1080 Endless tắt Mặt Trời & OvertimePanel gọn sạch")
	hud_fhd.queue_free()
	await frames(1)

	# Bản điện thoại: thanh máu Boss lên giữa-trên → thanh tiến độ xuống dưới nó; ô Echo không che nút cảm ứng
	for sz: Vector2i in [Vector2i(1440, 648), Vector2i(1152, 648)]:
		var tvp := SubViewport.new()
		tvp.size = sz
		root.add_child(tvp)
		var dt_t := DummyHudTimer.new()
		tvp.add_child(dt_t)
		var gh_t: Control = GameHudScene.instantiate()
		gh_t.process_mode = Node.PROCESS_MODE_ALWAYS   # Cửa hàng đang mở (game dừng) – thẻ thông báo vẫn phải tự tắt
		tvp.add_child(gh_t)
		gh_t.call("set_touch_layout", true)
		var tc: Control = (load("res://ui/touch/touch_controls.tscn") as PackedScene).instantiate()
		tvp.add_child(tc)
		var eh_t: Control = HudOverlay.mount(tvp, dt_t)
		var bb_t := gh_t.find_child("BossBar", true, false) as Control
		var ot := eh_t.find_child("OvertimePanel", true, false) as Control
		var eb := eh_t.find_child("EchoHudBox", true, false) as Control
		bb_t.visible = false
		await frames(4)
		var top_no_boss := ot.get_global_rect()
		bb_t.visible = true
		await frames(4)
		var r_ot := ot.get_global_rect()
		var r_pc := (gh_t.find_child("PlayerCluster", true, false) as Control).get_global_rect()
		check(ot.visible and not r_ot.intersects(bb_t.get_global_rect()) and not r_ot.intersects(r_pc),
			"điện thoại %s: thanh tiến độ %s không đè thanh máu Boss %s" % [sz, r_ot, bb_t.get_global_rect()])
		check(r_ot.size.y <= 34.0 and top_no_boss.position.y < 20.0, "thanh tiến độ mảnh (%.0f px), không có Boss thì nằm sát mép trên" % r_ot.size.y)
		var hit: Array[String] = []
		for b in tc.find_children("*", "", true, false):
			if b is TouchButton and (b as Control).is_visible_in_tree() and (b as Control).get_global_rect().intersects(eb.get_global_rect()):
				hit.append(String(b.name))
		check(eb.visible and hit.is_empty() and not eb.get_global_rect().intersects(r_ot) and not eb.get_global_rect().intersects(r_pc),
			"điện thoại %s: ô Echo không che nút / thanh nào %s" % [sz, hit])
		if sz.x == 1440:
			check(ot.modulate.a > 0.9, "không có thông báo → thanh tiến độ hiện")
			gh_t.call("set_message", "Giai đoạn 5 – Boss: Vua Đầm Lầy", 0.3)
			await frames(6)
			var banner := gh_t.get_node("%MessageBanner") as Control
			check(banner.is_visible_in_tree() and (ot.modulate.a < 0.1 or not banner.get_global_rect().intersects(ot.get_global_rect())),
				"thẻ thông báo và thanh tiến độ không đè nhau")
			for i in 120:
				await process_frame
				if ot.modulate.a > 0.9:
					break
			check(ot.modulate.a > 0.9, "thông báo tắt → thanh tiến độ hiện lại")
		tvp.queue_free()
		await frames(1)


# --- VFX / SFX & Echo [Q] -----------------------------------------------------------------------

func _load_scene() -> void:
	scene = (load(TEST_SCENE) as PackedScene).instantiate()
	root.add_child(scene)
	foxy = scene.get_node("Foxy3D")
	await pframes(6)
	foxy.fsm.change_state(foxy.fsm.states.idle)
	await pframes(3)
	mod = foxy.combat_modifier


func _dummy(world_pos: Vector3) -> Node3D:
	var d: Node3D = DUMMY_SCRIPT.new()
	scene.add_child(d)
	d.global_position = world_pos
	dummies.append(d)
	return d


func _fx_alive(kind: StringName) -> int:
	var n := 0
	for x in get_nodes_in_group(Vfx.GROUP):
		if is_instance_valid(x) and not x.is_queued_for_deletion() and x.get_meta("fx", &"") == kind:
			n += 1
	return n


func t_vfx_sfx() -> void:
	print("[4] VFX / SFX Endless & Echo [Q]")
	catcher.errors.clear()
	catcher.enabled = true
	Vfx.reset_stats()
	erm.unlocked_weapons.assign(ALL_WEAPONS)
	for w in ALL_WEAPONS:
		erm.weapon_items[w] = []
		erm.weapon_talents[w] = 0
	erm.current_weapon = &"Sword"
	erm.unlocked_echoes.assign(["echo_sword", "echo_guardian", "echo_striker"])
	erm.main_echo = "echo_sword"
	erm.sub_echoes.assign(["echo_guardian", "echo_striker"])
	erm.echo_item = Rules.make_item("frost_shard", 1)
	erm.state = erm.RunState.SHOP
	erm.start_combat()
	await _load_scene()
	check(mod != null and mod.echo_squad.echoes.size() == 1 and mod.echo_squad.sub_echoes.size() == 2,
		"trận chỉ gọi 1 Hologram Echo Chính + 2 Dự Bị thụ động")
	check(mod.get_node_or_null("ShieldRing") != null, "modifier gắn vòng Giáp Ảo")
	var ring: Node3D = mod.get_node_or_null("ShieldRing")
	mod.virtual_shield = 0.0
	await frames(2)
	check(ring != null and not ring.visible, "chưa có giáp → vòng ẩn")
	var d := _dummy(foxy.global_position + Vector3(0, 0, 2.5))
	var d2 := _dummy(foxy.global_position + Vector3(1.4, 0, 2.5))
	await pframes(2)

	# Dự Bị Echo Hộ Vệ kích hoạt Giáp Ảo
	var sh0 := int(Vfx.counts.get(&"shield", 0))
	mod.echo_squad._trigger_sub_guardian()
	await frames(3)
	check(mod.virtual_shield > 0.0 and ring.visible and int(Vfx.counts.get(&"shield", 0)) == sh0 + 1,
		"Dự Bị Echo Hộ Vệ → vòng Giáp Ảo hiện quanh Foxy")
	mod.virtual_shield = 0.0
	await frames(2)
	check(not ring.visible, "Giáp Ảo hết → vòng ẩn")

	# Echo Chính tự tung chiêu khi có quái gần (không cần bấm phím) + Đồ trên Echo
	var hstate: Dictionary = mod.get_echo_hud_state()
	check(String(hstate.get("main_echo", "")) == "echo_sword" and float(hstate.get("main_cd_left", 0.0)) > 0.0,
		"Echo Chính (echo_sword) tự tung chiêu khi có quái gần, đang đếm hồi chiêu")
	var frost0 := int(Vfx.counts.get(&"proc_frost", 0))
	mod.echo_squad.echoes[0].strike(d, 1.0)
	check(int(Vfx.counts.get(&"proc_frost", 0)) > frost0, "Mảnh Băng trên Echo → tinh thể băng")

	# Proc Trang bị Foxy: Nhẫn Lửa / Mảnh Băng / Găng Sét
	erm.weapon_items[&"Sword"] = [Rules.make_item("fire_ring", 1), Rules.make_item("frost_shard", 1), Rules.make_item("lightning_gauntlet", 1)]
	mod.refresh_stats()
	for i in 4:
		mod.on_hit_enemy(d, 10.0, false, true)
	check(int(Vfx.counts.get(&"proc_fire", 0)) >= 4 and int(Vfx.counts.get(&"proc_frost", 0)) >= 4, "Nhẫn Lửa / Mảnh Băng → bùng lửa + tinh thể băng")
	check(int(Vfx.counts.get(&"proc_lightning", 0)) >= 1, "Găng Sét đòn 4 → tia sét")
	erm.weapon_items[&"Sword"] = []
	mod.refresh_stats()
	await pframes(40)
	check(_fx_alive(&"proc_fire") + _fx_alive(&"proc_frost") + _fx_alive(&"proc_lightning") == 0, "hiệu ứng proc tự hủy sau < 0,7 s")

	# Kiếm M4 & Búa M5
	var cs0 := int(Vfx.counts.get(&"cross_slash", 0))
	mod._sword_cross_slash()
	check(int(Vfx.counts.get(&"cross_slash", 0)) - cs0 == 2 and _fx_alive(&"cross_slash") >= 2, "Kiếm Mốc 4 → 2 vệt chém chéo")
	erm.weapon_talents[&"Hammer"] = 5
	foxy.switch_weapon(&"Hammer")
	mod.refresh_stats()
	mod._on_ultimate_finished()
	check(mod.lava_count() == 1 and _fx_alive(&"lava") == 1, "Búa Mốc 5 sau Ultimate → vùng dung nham")
	await pframes(320)
	check(_fx_alive(&"lava") == 0 and mod.lava_count() == 0, "dung nham tắt sau 5 s")
	foxy.switch_weapon(&"Sword")

	# Tim Phượng Hoàng
	erm.weapon_items[&"Sword"] = [Rules.make_item("phoenix_heart", 1)]
	mod.reset_fight()
	mod.refresh_stats()
	var h = foxy.health_node
	h._invuln = 0.0
	h.hp = 3
	h.damage(80, foxy.global_position + Vector3.FORWARD)
	check(h.hp > 0 and int(Vfx.counts.get(&"phoenix", 0)) == 1 and Vfx.sfx_log.has(&"phoenix"), "Tim Phượng Hoàng → quả cầu lửa + SFX")
	erm.weapon_items[&"Sword"] = []
	mod.refresh_stats()

	# Hồi sinh 50%% + VFX
	h.hp = 1
	UIFlow.revive_player(foxy)
	check(h.hp == ceili(float(h.max_hp) * 0.5) and int(Vfx.counts.get(&"revive", 0)) == 1 and _fx_alive(&"revive") == 1 and Vfx.sfx_log.has(&"revive"),
		"Hồi sinh Vàng 50%% HP → vòng xung chấn + SFX")
	await pframes(60)
	check(_fx_alive(&"revive") == 0 and _fx_alive(&"revive_pillar") == 0, "vòng xung chấn tự hủy")

	# Thắng Boss
	var bridge: Node = load("res://entities/endless/endless_boss_bridge.gd").new()
	bridge.set("auto_return", false)
	bridge.set("stage", int(erm.stage))
	scene.add_child(bridge)
	erm.state = erm.RunState.BOSS_COMBAT
	var stage0: int = erm.stage
	var res: Dictionary = bridge.call("finish_boss")
	check(not res.is_empty() and erm.stage == stage0 + 1 and Vfx.sfx_log.has(&"boss_win"), "thắng Boss → SFX chiến thắng")
	bridge.free()

	# Chọn Lõi (GĐ 3) & Chọn Echo (GĐ 4)
	erm.state = erm.RunState.SHOP
	erm.stage = 3
	erm._enter_augment_select()
	var am: Control = (load(AUGMENT_SCENE) as PackedScene).instantiate()
	root.add_child(am)
	await frames(1)
	am.call("open")
	await frames(1)
	var pick := am.find_child("Pick_0", true, false) as BaseButton
	if pick != null:
		pick.pressed.emit()
	check(Vfx.sfx_log.has(&"augment") and erm.state == erm.RunState.SHOP, "chọn Lõi → SFX")
	am.free()
	paused = false

	erm.stage = 6
	erm._enter_echo_select()
	var em: Control = (load(AUGMENT_SCENE) as PackedScene).instantiate()
	root.add_child(em)
	await frames(1)
	em.call("open")
	await frames(1)
	var epick := em.find_child("Pick_0", true, false) as BaseButton
	if epick != null:
		epick.pressed.emit()
	check(erm.state == erm.RunState.SHOP and erm.unlocked_echoes.size() >= 3, "chọn Echo qua UI → về Shop")
	em.free()
	paused = false

	# AudioManager + không lỗi runtime
	var missing: Array[String] = []
	for ev in Vfx.SFX_EVENTS:
		var id: StringName = Vfx.SFX_EVENTS[ev]
		if not ResourceLoader.exists("res://assets/audio/SFX/sfx_%s.wav" % String(id)):
			missing.append(String(id))
	check(missing.is_empty(), "file SFX của mọi sự kiện đều có (%s)" % ", ".join(missing))
	check(root.get_node_or_null("AudioManager") != null, "có autoload AudioManager")
	await pframes(5)
	catcher.enabled = false
	check(catcher.errors.is_empty(), "không có lỗi runtime trong lúc chạy VFX / SFX (%s)" % " | ".join(catcher.errors.slice(0, 3)))
	for x in dummies:
		if is_instance_valid(x):
			x.free()
	dummies.clear()
	scene.free()
	scene = null
	paused = false


# --- Save / Resume SAVE_VERSION = 2 -------------------------------------------------------------

func t_save_resume() -> void:
	print("[5] Save / Resume v2 GĐ 7+ giữ nguyên toàn bộ build")
	var story_before := [_section("progress"), _section("progress_world"), _section("resume")]
	erm.state = erm.RunState.SHOP
	erm.stage = 7
	erm.round_index = 3
	erm.gold = 137
	erm.win_streak = 4
	erm.best_win_streak = 5
	erm.unlocked_weapons.assign(ALL_WEAPONS)
	erm.current_weapon = &"Gun"
	erm.weapon_talents = {&"Sword": 5, &"Fan": 2, &"Gun": 3, &"Hammer": 1}
	erm._reprice_talent_offers()   # quầy còn hàng từ phần trước, giá thẻ Thiên Phú phải theo mốc vừa đặt
	erm.weapon_items = {
		&"Sword": [Rules.make_item("eternal_crown", 3), Rules.make_item("whetstone", 1)],
		&"Fan": [Rules.make_item("storm_eye", 2)],
		&"Gun": [Rules.make_item("lightning_gauntlet", 1), Rules.make_item("fire_ring", 2), Rules.make_item("frost_shard", 3)],
		&"Hammer": [],
	}
	erm.bench_items = [Rules.make_item("phoenix_heart", 2), Rules.make_item("energy_core", 1)]
	erm.active_augments.assign(["scholar", "omni_weapon", "midas_ascension", "endless_passive"])
	erm.unlocked_echoes.assign(["echo_fan", "echo_guardian", "echo_sword"])
	erm.main_echo = "echo_fan"
	erm.sub_echoes.assign(["echo_guardian", "echo_sword"])
	erm.echo_item = Rules.make_item("badge_endurance", 2)
	erm.stat_bonuses = {"atk_pct": 0.35, "max_hp": 24}
	erm.gold_spent_after_midas = 17
	erm.save_run()
	var before: Dictionary = erm.to_save_dict()
	erm.leave_run()
	erm._reset_run_state()
	check(erm.unlocked_echoes.is_empty() and erm.weapon_items.is_empty(), "xóa trạng thái run trong bộ nhớ")
	check(erm.has_saved_run() and erm.resume_run(), "Resume run GĐ 7")
	var after: Dictionary = erm.to_save_dict()
	var changed := before.keys().filter(func(k) -> bool: return str(after.get(k)) != str(before[k]))
	check(str(after) == str(before) and int(after.get("version", 0)) == 2,
		"toàn bộ dữ liệu run v2 khớp 100%% sau Resume %s" % ["" if changed.is_empty() else str(changed)])
	for key in ["stage", "round", "gold", "win_streak", "best_win_streak", "unlocked_weapons", "current_weapon",
			"weapon_talents", "weapon_items", "bench_items", "active_augments", "unlocked_echoes",
			"main_echo", "sub_echoes", "echo_item", "stat_bonuses", "gold_spent_after_midas"]:
		check(str(after.get(key)) == str(before.get(key)), "giữ nguyên %s" % key)
	var stars := []
	for it in erm.weapon_items[&"Gun"]:
		stars.append(int(it.star))
	check(stars == [1, 2, 3] and int(erm.weapon_items[&"Sword"][0].star) == 3, "Trang bị 1★–3★ đúng sao")
	check(int(erm.gold) == 137 and erm.current_weapon == &"Gun" and int(erm.weapon_talents[&"Sword"]) == 5, "Vàng 137, cầm Súng, Thiên Phú Kiếm 5/5")
	check(erm.main_echo == "echo_fan" and erm.sub_echoes.size() == 2 and String(erm.echo_item.id) == "badge_endurance" and int(erm.echo_item.star) == 2,
		"1 Echo Chính + 2 Dự Bị + Đồ Echo đúng")
	check(erm.is_active and erm.state == erm.RunState.SHOP, "Resume về SHOP")

	# Thoát giữa trận → Resume về SHOP cùng trận
	erm.start_combat()
	erm.save_run()
	erm.leave_run()
	check(erm.resume_run() and erm.state == erm.RunState.SHOP and erm.round_index == 3, "thoát giữa trận → Resume về chuẩn bị trận 7-3")

	# Foxy sau Resume: 1 Hologram Chính + 2 Dự Bị + 50%% phòng hộ Echo
	erm.start_combat()
	await _load_scene()
	check(mod.echo_squad.echoes.size() == 1 and mod.echo_squad.sub_echoes.size() == 2 and foxy.current_weapon == &"Gun",
		"Foxy sau Resume: 1 Echo Chính + 2 Dự Bị, cầm Súng")
	check(near(mod.damage_reduction, 0.108 * 0.5 + 0.06, 0.001), "Huy Hiệu 2★ trên Echo (50%%) + Dự Bị Hộ Ảnh (+6%%): Giảm ST %.1f%%" % [mod.damage_reduction * 100.0])
	check(mod.max_passive == 30, "Nội Tại Vô Tận còn hiệu lực")
	scene.free()
	scene = null
	check(story_before == [_section("progress"), _section("progress_world"), _section("resume")],
		"không đụng progress / progress_world / resume của Cốt truyện")
