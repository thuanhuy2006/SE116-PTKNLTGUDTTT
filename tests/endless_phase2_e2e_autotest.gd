extends SceneTree

## Kiểm định tổng hợp Pha 2 – TICKET-06:
## [1] Cửa hàng – Đội hình Echo: ẩn khi chưa có Echo; 4 ô loại Echo (màu / nhãn) + ô Trang bị; lắp / đổi chỗ / tháo
##     bằng chuột (equip_echo_from_bench / unequip_echo); Auto-Merge 1★ → 2★ → 3★ có ô Echo (ô nâng sao nhấn sáng vàng).
## [2] Chú thích chỉ số truyền về Foxy: đồ phòng hộ trên Echo 50% / 70% (Cộng Hưởng), Toàn Năng Vũ Khí 30%.
## [3] Bố cục Cửa hàng nằm trọn trong 1152×648 ở cấu hình đầy nhất (4 vũ khí × 3 ô, 4 Echo, Kho 10 / 10, Boss kế).
## [4] VFX / SFX Endless không lỗi runtime: nâng sao, Hồi sinh Vàng, Tim Phượng Hoàng, vòng Giáp Ảo (Echo Hộ Vệ),
##     proc sét / lửa / băng (Foxy + Echo), chém chéo Kiếm M4, dung nham Búa M5; SFX mua đồ, nâng sao, chọn Lõi,
##     hồi sinh, thắng Boss.
## [5] Save / Resume GĐ 5+: giữ nguyên 100% Vũ khí, Thiên Phú, Trang bị 1★–3★, Lõi, Echo, Vàng.
## Chạy: godot --headless --fixed-fps 60 --path . --script res://tests/endless_phase2_e2e_autotest.gd

const Rules := preload("res://data/endless/endless_rules.gd")
const Catalog := preload("res://data/endless/endless_catalog.gd")
const Vfx := preload("res://entities/endless/endless_vfx_helper.gd")
const UIFlow := preload("res://entities/endless/endless_ui_flow.gd")
const DUMMY_SCRIPT := preload("res://tests/endless_test_dummy.gd")
const SHOP_SCENE := "res://ui/endless/endless_shop_overlay.tscn"
const AUGMENT_SCENE := "res://ui/endless/endless_augment_select.tscn"
const TEST_SCENE := "res://tests/foxy_3d_test.tscn"
const VIEW := Rect2(0, 0, 1152, 648)
const ALL_WEAPONS: Array[StringName] = [&"Sword", &"Fan", &"Gun", &"Hammer"]


## Bắt lỗi runtime (SCRIPT ERROR / push_error) trong lúc chạy VFX / SFX.
class ErrorCatcher extends Logger:
	var errors: Array[String] = []
	var enabled: bool = false

	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool,
			error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if not enabled or error_type == ERROR_TYPE_WARNING:
			return
		var msg := "%s:%d %s %s %s" % [file, line, function, code, rationale]
		# Nhiễu sẵn có của project (không thuộc Endless)
		for noise in ["aqueduct", "font", "uid://", "SaveManager"]:
			if msg.contains(noise):
				return
		errors.append(msg)

	func _log_message(_message: String, _error: bool) -> void:
		pass


var failures: Array[String] = []
var passes: int = 0
var sm: Node
var erm: Node
var shop: Control
var host: Node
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
	root.size = Vector2i(1152, 648)
	_backup_sections()
	_new_run()
	await _open_shop()
	await t_echo_section_hidden()
	await t_echo_equip_ui()
	await t_merge_ui()
	await t_transfer_labels()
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


# --- Cửa hàng ------------------------------------------------------------------------------

func _open_shop() -> void:
	host = Control.new()
	host.name = "ShopHost"
	host.set_anchors_preset(Control.PRESET_FULL_RECT)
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
	paused = false


func _btn(name: String) -> Button:
	return shop.find_child(name, true, false) as Button if shop != null else null


func _press(name: String) -> bool:
	var b := _btn(name)
	if b == null or b.disabled or not b.is_visible_in_tree():
		return false
	b.pressed.emit()
	return true


func _label(name: String) -> Label:
	return shop.find_child(name, true, false) as Label


func _refresh() -> void:
	shop.call("refresh")
	await frames(2)


func t_echo_section_hidden() -> void:
	print("[1] Đội hình Echo – ẩn khi chưa có Echo")
	erm.echo_slots = []
	await _refresh()
	check(shop.find_child("EchoSquad", true, false) == null and _label("EchoLabel") == null, "chưa triệu hồi Echo → không có khu Đội hình Echo")
	erm.echo_slots = [{"echo_id": "companion", "item": null}]
	await _refresh()
	check(shop.find_child("EchoSquad", true, false) != null and _btn("EchoSlot_0") != null, "1 Echo → hiện khu Đội hình Echo với 1 ô")
	check(_label("EchoLabel").text.contains("1 / 4"), "nhãn Đội hình Echo (1 / 4)")


func t_echo_equip_ui() -> void:
	print("[1b] Lắp / đổi chỗ / tháo Trang bị Echo bằng chuột")
	erm.echo_slots = [{"echo_id": "companion", "item": null}, {"echo_id": "storm", "item": null},
		{"echo_id": "guardian", "item": null}, {"echo_id": "striker", "item": null}]
	erm.bench_items = [Rules.make_item("fire_ring", 1), Rules.make_item("badge_endurance", 1)]
	await _refresh()
	var colors := {}
	var names_ok := true
	for i in 4:
		var tl := _label("EchoType_%d" % i)
		if tl == null:
			names_ok = false
			continue
		colors[str(tl.get_theme_color(&"font_color"))] = true
	check(names_ok and _label("EchoType_0").text.contains("Đồng Hành") and _label("EchoType_1").text.contains("Bão Tố")
		and _label("EchoType_2").text.contains("Hộ Vệ") and _label("EchoType_3").text.contains("Xung Kích"), "4 ô ghi đúng loại Echo")
	check(colors.size() == 4, "4 loại Echo – 4 màu nhãn")
	check(_btn("EchoSlot_0").disabled, "ô Echo trống bị khóa khi chưa chọn món trong Kho")
	check(_press("Bench_0") and int(shop.selected_bench) == 0, "chọn Nhẫn Lửa trong Kho")
	check(not _btn("EchoSlot_0").disabled, "chọn món → ô Echo trống bấm được")
	check(_press("EchoSlot_0") and erm.echo_slots[0].item != null and String(erm.echo_slots[0].item.id) == "fire_ring"
		and erm.bench_items.size() == 1, "bấm ô Echo Đồng Hành → lắp Nhẫn Lửa")
	await frames(1)
	check(_btn("EchoSlot_0").text.begins_with(String(Catalog.item("fire_ring").display_name)), "ô Echo hiện tên Trang bị")
	check(_press("Bench_0") and _press("EchoSlot_0") and String(erm.echo_slots[0].item.id) == "badge_endurance"
		and String(erm.bench_items[0].id) == "fire_ring", "ô đã có đồ + chọn món khác → đổi chỗ với Kho")
	await frames(1)
	check(_press("EchoSlot_0") and erm.echo_slots[0].item == null and erm.bench_items.size() == 2, "không chọn gì, bấm ô Echo → tháo về Kho")
	check(sm.get_value("endless_run", "state", {}).get("echo_slots", []).size() == 4, "thao tác Echo Auto-Save vào endless_run")


func t_merge_ui() -> void:
	print("[1c] Auto-Merge có ô Echo + nhấn sáng nâng sao")
	Vfx.reset_stats()
	erm.weapon_items[&"Sword"] = [Rules.make_item("whetstone", 1), Rules.make_item("whetstone", 1)]
	erm.bench_items = [Rules.make_item("whetstone", 1)]
	for s in erm.echo_slots:
		s["item"] = null
	await _refresh()
	_press("Bench_0")
	check(_press("EchoSlot_1"), "lắp Đá Mài 1★ thứ 3 vào Echo Bão Tố")
	await frames(2)
	var sw: Array = erm.weapon_items[&"Sword"]
	check(sw.size() == 1 and int(sw[0].star) == 2 and erm.echo_slots[1].item == null, "3 bản 1★ (2 Kiếm + 1 Echo) → 2★ trên Kiếm đang cầm")
	check(int(Vfx.counts.get(&"star_up_2", 0)) >= 1, "nhấn sáng vàng nâng sao 2★")
	check(String(shop.last_merge_text).contains("★★") and _label("MergeMessage").text.contains("Hợp nhất"), "dòng báo hợp nhất 2★")
	check(Vfx.sfx_log.has(&"star_up"), "SFX nâng sao")
	var slot := _btn("Slot_Sword_0")
	check(slot != null and slot.modulate.r > 1.05, "ô Kiếm vừa nâng sao đang sáng vàng (modulate %s)" % str(slot.modulate if slot else ""))
	check(slot.get_theme_color(&"font_color").is_equal_approx(Vfx.star_color(2)), "Trang bị 2★ chữ màu vàng")
	# 2★ ×3 → 3★: 1 bản 2★ trên Kiếm + 1 trên Echo + 1 trong Kho
	erm.echo_slots[2]["item"] = Rules.make_item("whetstone", 2)
	erm.bench_items = [Rules.make_item("whetstone", 2)]
	await _refresh()
	_press("Bench_0")
	check(_press("Slot_Sword_1"), "lắp Đá Mài 2★ thứ 2 vào Kiếm")
	await frames(2)
	sw = erm.weapon_items[&"Sword"]
	check(sw.size() == 1 and int(sw[0].star) == 3 and erm.echo_slots[2].item == null and erm.bench_items.is_empty(),
		"3 bản 2★ (Kiếm + Echo Hộ Vệ + Kho) → 3★")
	check(int(Vfx.counts.get(&"star_up_3", 0)) >= 1 and String(shop.last_merge_text).contains("★★★"), "nhấn sáng nâng sao 3★")
	check(_btn("Slot_Sword_0").get_theme_color(&"font_color").is_equal_approx(Vfx.star_color(3)), "Trang bị 3★ chữ màu vàng cam")
	erm.weapon_items[&"Sword"] = []


func t_transfer_labels() -> void:
	print("[2] Chú thích chỉ số truyền về Foxy")
	erm.echo_slots[2]["item"] = Rules.make_item("badge_endurance", 2)
	erm.echo_slots[0]["item"] = Rules.make_item("fire_ring", 1)
	await _refresh()
	check(_label("EchoLabel").text.contains("50%"), "nhãn Đội hình: đồ phòng hộ → Foxy 50%")
	check(_label("EchoType_2").text.contains("→ Foxy 50%"), "Echo Hộ Vệ mang Huy Hiệu: '→ Foxy 50%'")
	check(not _label("EchoType_0").text.contains("Foxy"), "Echo mang đồ tấn công không ghi truyền về Foxy")
	check(_btn("EchoSlot_2").tooltip_text.contains("truyền 50%"), "tooltip đồ phòng hộ: truyền 50%")
	check(_btn("EchoSlot_0").tooltip_text.contains("kích hoạt trên đòn của Echo"), "tooltip đồ tấn công: kích hoạt trên đòn Echo")
	erm.active_augments.append("echo_resonance")
	await _refresh()
	check(_label("EchoLabel").text.contains("70%") and _label("EchoType_2").text.contains("→ Foxy 70%"), "Cộng Hưởng Linh Ảnh → 70%")
	check(_btn("EchoSlot_2").tooltip_text.contains("70%") and _btn("EchoSlot_0").tooltip_text.contains("×1,4"), "tooltip 70% / ×1,4")
	erm.active_augments.erase("echo_resonance")
	for w in [&"Fan", &"Gun", &"Hammer"]:
		if not erm.unlocked_weapons.has(w):
			erm.unlocked_weapons.append(w)
		erm.weapon_talents[w] = 0
		erm.weapon_items[w] = []
	erm.weapon_items[&"Gun"] = [Rules.make_item("whetstone", 1)]
	await _refresh()
	check(not _label("Talent_Gun").text.contains("30%"), "chưa có Toàn Năng: vũ khí phụ không ghi 30%")
	erm.active_augments.append("omni_weapon")
	await _refresh()
	check(_label("Talent_Gun").text.contains("30%") and not _label("Talent_Sword").text.contains("30%"), "Toàn Năng: vũ khí phụ ghi (30%), vũ khí đang cầm không")
	check(_label("WeaponsLabel").text.contains("30%") and _btn("Slot_Gun_0").tooltip_text.contains("30%"), "nhãn + tooltip Toàn Năng 30%")
	erm.active_augments.erase("omni_weapon")
	erm.weapon_items[&"Gun"] = []


func _overflow(node: Node) -> Array[String]:
	var bad: Array[String] = []
	for c in node.find_children("*", "Control", true, false):
		var ctrl := c as Control
		if not ctrl.is_visible_in_tree() or ctrl.get_global_rect().size == Vector2.ZERO:
			continue
		var r := ctrl.get_global_rect()
		if r.position.x < VIEW.position.x - 0.5 or r.position.y < VIEW.position.y - 0.5 or r.end.x > VIEW.end.x + 0.5 or r.end.y > VIEW.end.y + 0.5:
			bad.append("%s %s" % [ctrl.name, str(r)])
	return bad


func t_layout() -> void:
	print("[3] Bố cục Cửa hàng vừa 1152×648")
	check(Vector2(root.get_visible_rect().size) == VIEW.size, "viewport 1152×648 (%s)" % str(root.get_visible_rect().size))
	# Cấu hình đầy nhất
	erm.round_index = 5
	erm.gold = 9999
	for w in ALL_WEAPONS:
		erm.weapon_items[w] = [Rules.make_item("eternal_crown", 3), Rules.make_item("lightning_gauntlet", 2), Rules.make_item("armor_breaker", 1)]
		erm.weapon_talents[w] = 5
	erm.bench_items = []
	for i in Rules.BENCH_SIZE:
		erm.bench_items.append(Rules.make_item(["eternal_crown", "lightning_gauntlet", "phoenix_heart", "vampiric_blade"][i % 4], 1 + i % 3))
	erm.echo_slots = [{"echo_id": "companion", "item": Rules.make_item("eternal_crown", 3)}, {"echo_id": "storm", "item": Rules.make_item("lightning_gauntlet", 2)},
		{"echo_id": "guardian", "item": Rules.make_item("phoenix_heart", 3)}, {"echo_id": "striker", "item": Rules.make_item("vampiric_blade", 1)}]
	erm.active_augments.append("echo_resonance")
	erm.active_augments.append("omni_weapon")
	erm.locked_shop_offers = [
		{"kind": "item", "id": "eternal_crown", "rarity": 3, "cost": 9, "sold": false},
		{"kind": "item", "id": "lightning_gauntlet", "rarity": 2, "cost": 6, "sold": false},
		{"kind": "stat", "id": "stat_atk", "rarity": 1, "cost": 5, "sold": false},
		{"kind": "talent", "id": "Hammer", "weapon": "Hammer", "rarity": 0, "cost": 4, "sold": false},
		{"kind": "item", "id": "whetstone", "rarity": 0, "cost": 3, "sold": false},
	]
	shop.selected_bench = 0
	await _refresh()
	await frames(3)
	var panel := shop.get_node("Center/Panel") as Control
	var pr := panel.get_global_rect()
	check(VIEW.encloses(pr), "khung Cửa hàng %s nằm trọn trong 1152×648" % str(pr))
	var bad := _overflow(shop.get_node("Center"))
	check(bad.is_empty(), "không phần tử nào tràn khung (%s)" % ", ".join(bad.slice(0, 3)))
	var start := _btn("StartButton")
	check(start != null and VIEW.encloses(start.get_global_rect()) and start.text.contains("Boss"), "nút Vào Phòng Boss hiện đủ phía dưới")
	for n in ["SellButton", "CloseButton", "Bench_9", "EchoSlot_3", "Slot_Hammer_2", "Offer_4", "LockButton", "BuyExpButton"]:
		var b := _btn(n)
		check(b != null and b.is_visible_in_tree() and VIEW.encloses(b.get_global_rect()), "%s trong khung" % n)
	check(pr.size.y <= 640.0, "chiều cao khung %.0f ≤ 640" % pr.size.y)
	# Các ô / nhãn không chồng nhau: hàng Kho, hàng Echo
	var e3 := _btn("EchoSlot_3").get_global_rect()
	var b0 := _btn("Bench_0").get_global_rect()
	check(not e3.intersects(b0), "khu Echo không đè Kho Dự Bị")
	erm.active_augments.erase("echo_resonance")
	erm.active_augments.erase("omni_weapon")
	# Cấu hình ít (1 vũ khí, không Echo) vẫn gọn
	erm.unlocked_weapons.assign([&"Sword"])
	erm.echo_slots = []
	erm.round_index = 2
	shop.selected_bench = -1
	await _refresh()
	check(_overflow(shop.get_node("Center")).is_empty(), "cấu hình 1 vũ khí, không Echo: không tràn")


# --- VFX / SFX ----------------------------------------------------------------------------------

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
	print("[4] VFX / SFX Endless")
	catcher.errors.clear()
	catcher.enabled = true
	Vfx.reset_stats()
	erm.unlocked_weapons.assign(ALL_WEAPONS)
	for w in ALL_WEAPONS:
		erm.weapon_items[w] = []
		erm.weapon_talents[w] = 0
	erm.current_weapon = &"Sword"
	erm.echo_slots = [{"echo_id": "guardian", "item": Rules.make_item("frost_shard", 1)},
		{"echo_id": "companion", "item": Rules.make_item("lightning_gauntlet", 1)}]
	erm.state = erm.RunState.SHOP
	erm.start_combat()
	await _load_scene()
	check(mod != null and mod.get_node_or_null("ShieldRing") != null, "modifier gắn vòng Giáp Ảo (ẩn khi chưa có giáp)")
	var ring: Node3D = mod.get_node_or_null("ShieldRing")
	check(ring != null and not ring.visible, "chưa có giáp → vòng ẩn")
	var d := _dummy(foxy.global_position + Vector3(0, 0, 2.5))
	var d2 := _dummy(foxy.global_position + Vector3(1.4, 0, 2.5))
	await pframes(2)
	# Echo Hộ Vệ tạo Giáp Ảo → vòng sáng quanh Foxy
	var guardian = mod.echo_squad.echoes[0]
	guardian._timer = 0.0
	await frames(3)
	check(mod.virtual_shield > 0.0 and ring.visible and int(Vfx.counts.get(&"shield", 0)) == 1, "Echo Hộ Vệ tạo Giáp Ảo → vòng Giáp Ảo hiện quanh Foxy")
	check(ring.global_position.distance_to(foxy.global_position) < 1.5, "vòng bám theo Foxy")
	mod.virtual_shield = 0.0
	await frames(2)
	check(not ring.visible, "Giáp Ảo hết → vòng ẩn")
	# Proc Trang bị Foxy: Nhẫn Lửa / Mảnh Băng / Găng Sét
	erm.weapon_items[&"Sword"] = [Rules.make_item("fire_ring", 1), Rules.make_item("frost_shard", 1), Rules.make_item("lightning_gauntlet", 1)]
	mod.refresh_stats()
	for i in 4:
		mod.on_hit_enemy(d, 10.0, false, true)
	check(int(Vfx.counts.get(&"proc_fire", 0)) >= 4 and int(Vfx.counts.get(&"proc_frost", 0)) >= 4, "Nhẫn Lửa / Mảnh Băng → bùng lửa + tinh thể băng")
	check(int(Vfx.counts.get(&"proc_lightning", 0)) >= 1, "Găng Sét đòn 4 → tia sét")
	erm.weapon_items[&"Sword"] = []
	mod.refresh_stats()
	# Proc trên Echo (Găng Sét trên Echo Đồng Hành, Mảnh Băng trên Echo Hộ Vệ)
	var light0 := int(Vfx.counts.get(&"proc_lightning", 0))
	var comp = mod.echo_squad.echoes[1]
	for i in 4:
		comp._cd = 0.0
		comp.on_foxy_attack_landed(d)
	check(int(Vfx.counts.get(&"proc_lightning", 0)) > light0, "Găng Sét trên Echo → tia sét")
	var frost0 := int(Vfx.counts.get(&"proc_frost", 0))
	guardian.strike(d, 1.0)
	check(int(Vfx.counts.get(&"proc_frost", 0)) > frost0, "Mảnh Băng trên Echo → tinh thể băng")
	check(_fx_alive(&"proc_fire") + _fx_alive(&"proc_frost") + _fx_alive(&"proc_lightning") > 0, "hiệu ứng proc có trong cảnh")
	await pframes(40)
	check(_fx_alive(&"proc_fire") + _fx_alive(&"proc_frost") + _fx_alive(&"proc_lightning") == 0, "hiệu ứng proc tự hủy sau < 0,7 s")
	# Kiếm Mốc 4: chém chéo
	mod._sword_cross_slash()
	check(int(Vfx.counts.get(&"cross_slash", 0)) == 2 and _fx_alive(&"cross_slash") == 2, "Kiếm Mốc 4 → 2 vệt chém chéo")
	# Búa Mốc 5: dung nham 5 s
	erm.weapon_talents[&"Hammer"] = 5
	foxy.switch_weapon(&"Hammer")
	mod.refresh_stats()
	mod._on_ultimate_finished()
	check(mod.lava_count() == 1 and _fx_alive(&"lava") == 1, "Búa Mốc 5 sau Ultimate → vùng dung nham")
	await pframes(150)
	check(_fx_alive(&"lava") == 1, "dung nham còn sau 2,5 s")
	await pframes(170)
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
	# Hồi sinh bằng Vàng: vòng xung chấn 3D
	UIFlow.revive_player(foxy)
	check(int(Vfx.counts.get(&"revive", 0)) == 1 and _fx_alive(&"revive") == 1 and Vfx.sfx_log.has(&"revive"), "Hồi sinh Vàng → vòng xung chấn + cột sáng + SFX")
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
	# Chọn Lõi
	erm.state = erm.RunState.SHOP
	erm.stage = 6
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
	# Mua đồ ở Cửa hàng
	await _open_shop()
	erm.gold = 50
	erm.bench_items = []
	erm.locked_shop_offers = [{"kind": "item", "id": "whetstone", "rarity": 0, "cost": 3, "sold": false}]
	await _refresh()
	check(_press("Offer_0") and Vfx.sfx_log.has(&"buy"), "mua đồ → SFX")
	_close_shop()
	# AudioManager phát được mọi SFX sự kiện (file có trong assets/audio/SFX)
	var am_node := root.get_node_or_null("AudioManager")
	var missing: Array[String] = []
	for ev in Vfx.SFX_EVENTS:
		var id: StringName = Vfx.SFX_EVENTS[ev]
		if not ResourceLoader.exists("res://assets/audio/SFX/sfx_%s.wav" % String(id)):
			missing.append(String(id))
	check(missing.is_empty(), "file SFX của mọi sự kiện đều có (%s)" % ", ".join(missing))
	check(am_node != null, "có autoload AudioManager")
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


# --- Save / Resume ----------------------------------------------------------------------------

func t_save_resume() -> void:
	print("[5] Save / Resume GĐ 5+ giữ nguyên toàn bộ build")
	var story_before := [_section("progress"), _section("progress_world"), _section("resume")]
	erm.state = erm.RunState.SHOP
	erm.stage = 7
	erm.round_index = 3
	erm.gold = 137
	erm.unlocked_weapons.assign(ALL_WEAPONS)
	erm.current_weapon = &"Gun"
	erm.weapon_talents = {&"Sword": 5, &"Fan": 2, &"Gun": 3, &"Hammer": 1}
	erm.weapon_items = {
		&"Sword": [Rules.make_item("eternal_crown", 3), Rules.make_item("whetstone", 1)],
		&"Fan": [Rules.make_item("storm_eye", 2)],
		&"Gun": [Rules.make_item("lightning_gauntlet", 1), Rules.make_item("fire_ring", 2), Rules.make_item("frost_shard", 3)],
		&"Hammer": [],
	}
	erm.bench_items = [Rules.make_item("phoenix_heart", 2), Rules.make_item("energy_core", 1)]
	erm.active_augments.assign(["scholar", "echo_storm", "echo_guardian", "omni_weapon", "echo_resonance", "midas_ascension", "endless_passive"])
	erm.echo_slots = [{"echo_id": "storm", "item": Rules.make_item("vampiric_blade", 3)}, {"echo_id": "guardian", "item": null},
		{"echo_id": "companion", "item": Rules.make_item("badge_endurance", 2)}]
	erm.stat_bonuses = {"atk_pct": 0.35, "max_hp": 24}
	erm.gold_spent_after_midas = 17
	erm.save_run()
	var before: Dictionary = erm.to_save_dict()
	erm.leave_run()
	erm._reset_run_state()
	check(erm.echo_slots.is_empty() and erm.weapon_items.is_empty(), "xóa trạng thái run trong bộ nhớ")
	check(erm.has_saved_run() and erm.resume_run(), "Resume run GĐ 7")
	var after: Dictionary = erm.to_save_dict()
	check(after == before, "toàn bộ dữ liệu run khớp 100% sau Resume")
	for key in ["stage", "round", "gold", "unlocked_weapons", "current_weapon", "weapon_talents", "weapon_items",
			"bench_items", "active_augments", "echo_slots", "stat_bonuses", "gold_spent_after_midas"]:
		check(str(after.get(key)) == str(before.get(key)), "giữ nguyên %s" % key)
	var stars := []
	for it in erm.weapon_items[&"Gun"]:
		stars.append(int(it.star))
	check(stars == [1, 2, 3] and int(erm.weapon_items[&"Sword"][0].star) == 3, "Trang bị 1★–3★ đúng sao")
	check(int(erm.gold) == 137 and erm.current_weapon == &"Gun" and int(erm.weapon_talents[&"Sword"]) == 5, "Vàng 137, đang cầm Súng, Thiên Phú Kiếm 5 / 5")
	check(erm.echo_slots.size() == 3 and String(erm.echo_slots[0].item.id) == "vampiric_blade" and int(erm.echo_slots[0].item.star) == 3
		and erm.echo_slots[1].item == null, "3 Echo + Trang bị Echo đúng")
	check(erm.is_active and erm.state == erm.RunState.SHOP, "Resume về bước chuẩn bị trận (SHOP)")
	# Resume giữa trận → về SHOP cùng trận
	erm.start_combat()
	erm.save_run()
	erm.leave_run()
	check(erm.resume_run() and erm.state == erm.RunState.SHOP and erm.round_index == 3, "thoát giữa trận → Resume về chuẩn bị trận 7-3")
	# Foxy mới sau Resume: 3 Echo + modifier đọc đúng build
	erm.start_combat()
	await _load_scene()
	var n := 0
	for e in mod.echo_squad.echoes:
		if is_instance_valid(e):
			n += 1
	check(n == 3 and foxy.current_weapon == &"Gun", "Foxy sau Resume: 3 Echo theo sau, cầm Súng")
	check(near(mod.damage_reduction, 0.108 * 0.7, 0.001), "Huy Hiệu 2★ trên Echo + Cộng Hưởng: Giảm ST 10,8% × 70%")
	check(mod.max_passive == 30, "Nội Tại Vô Tận còn hiệu lực")
	scene.free()
	scene = null
	check(story_before == [_section("progress"), _section("progress_world"), _section("resume")],
		"không đụng progress / progress_world / resume của Cốt truyện")
