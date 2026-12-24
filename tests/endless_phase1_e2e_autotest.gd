extends SceneTree

## Kiểm tra trọn vẹn Pha 1 Chế độ Vô Tận (TICKET-04), đi qua giao diện thật:
## Menu chính → Chọn Vũ khí → Chọn Lõi (Reroll miễn phí) → thắng 1-1..1-4 → mua đồ & tự hợp nhất, lắp / tháo / bán
## trong Cửa hàng → Phòng Boss GĐ 1 Elderroot (scene gốc) → Hồi sinh bằng Vàng không reset máu Boss → hạ Boss về GĐ 2 →
## GĐ 2 chọn Búa → Boss Hỏa Long (scene gốc) → GĐ 3 Pharaoh (đặt tay – Boss theo vũ khí thì phải chọn Quạt mới gặp)
## chưa mở Quạt: Trụ / Cầu Cát nhận mọi vũ khí,
## lời nhắc không đòi Quạt, Supernova 85% Max HP một lần / đợt → hết máu, từ chối hồi sinh → Tổng kết + Kỷ lục → Menu.
## Không chạm save Cốt truyện ("progress": không nhận Quạt / Súng, không hoàn thành map).
## Chạy: godot --headless --fixed-fps 60 --path . --script res://tests/endless_phase1_e2e_autotest.gd

const Rules := preload("res://data/endless/endless_rules.gd")
const ARENA := "res://levels/endless/endless_arena.tscn"
const FOREST_BOSS := "res://levels/forest/forest_boss.tscn"
const MOUNTAIN_BOSS := "res://levels/mountain/mountain_boss.tscn"
const TITLE := "res://ui/title/title_screen.tscn"

var failures: Array[String] = []
var passes: int = 0
var sm: Node
var erm: Node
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
	_backup_sections()
	await t_menu_to_arena()
	if _arena() != null:
		await t_weapon_and_augment()
		await t_rounds_and_shop()
		await t_elderroot()
	if _arena() != null:
		await t_dragon()
	if _arena() != null:
		await t_pharaoh_and_summary()
	t_story_untouched()
	if current_scene != null:
		current_scene.free()
	paused = false
	erm.leave_run()
	_restore_sections()
	_finish()


func _finish() -> void:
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
	for sec in ["endless_run", "endless_record"]:
		if cfg.has_section(sec):
			for k in cfg.get_section_keys(sec):
				sm.set_value(sec, k, null)


func _restore_sections() -> void:
	var cfg: ConfigFile = sm.get("_cfg")
	for sec in ["endless_run", "endless_record"]:
		if cfg.has_section(sec):
			for k in cfg.get_section_keys(sec):
				sm.set_value(sec, k, null)
		for k in _backup[sec]:
			sm.set_value(sec, k, _backup[sec][k])


# --- Tiện ích -------------------------------------------------------------------------------

func _arena() -> Node:
	return current_scene if current_scene != null and current_scene.scene_file_path == ARENA else null


func _await_scene(path: String, max_frames: int = 600) -> Node:
	for i in max_frames:
		await process_frame
		if current_scene != null and current_scene.scene_file_path == path and current_scene.is_node_ready():
			await frames(4)
			return current_scene
	return null


func _modal(host: Node, scene_path: String) -> Control:
	var layer := host.get_node_or_null("EndlessUI")
	if layer == null:
		return null
	for c in layer.get_children():
		if c.scene_file_path == scene_path:
			return c as Control
	return null


func _press(modal: Node, button_name: String) -> bool:
	if modal == null:
		return false
	var b := modal.find_child(button_name, true, false) as BaseButton
	if b == null or b.disabled or not b.is_visible_in_tree():
		print("    (không bấm được ", button_name, ")")
		return false
	b.pressed.emit()
	return true


func _button_text(modal: Node, button_name: String) -> String:
	var b := modal.find_child(button_name, true, false) as Button if modal != null else null
	return b.text if b != null else ""


## Đi tới quầy Bác Thợ Rèn (vòng sáng trước cổng Bắc) → Cửa hàng tự mở.
func _visit_smith() -> Control:
	var arena := _arena()
	for i in 200:
		if bool(arena.get("stall").get("is_open")):
			break
		await process_frame
	await frames(70)
	_player().global_position = arena.get("stall").call("ring_center") + Vector3(0, 0.1, 0)
	_player().reset_physics_interpolation()
	await frames(8)
	var shop := _modal(arena, "res://ui/endless/endless_shop_overlay.tscn")
	check(shop != null and bool(shop.get("is_open")) and paused, "tới quầy → Cửa hàng mở (trận %d-%d)" % [erm.stage, erm.round_index])
	return shop


## Chạm thẻ rồi bấm Mua.
func _buy(shop: Control, i: int) -> bool:
	return _press(shop, "Offer_%d" % i) and _press(shop, "BuyButton")


func _label_text(modal: Node, label_name: String) -> String:
	var l := modal.find_child(label_name, true, false) as Label if modal != null else null
	return l.text if l != null else ""


func _player() -> Node:
	return current_scene.get_node_or_null("Player") if current_scene != null else null


func _kill_wave(arena: Node) -> void:
	var director: Node = arena.get_node("WaveDirector")
	director.set("telegraph_time", 0.05)
	for i in 1200:
		await process_frame
		for e in director.call("alive_enemies"):
			if is_instance_valid(e) and not bool(e.call("is_dead")):
				e.set("hp", 0.0)
				e.call("_die", Vector3.FORWARD)
		if not bool(director.get("running")):
			return


func _collect_orb(arena: Node) -> void:
	for i in 10:
		await process_frame
		var orb = arena.get("heal_orb")
		if orb != null and is_instance_valid(orb):
			orb.call("collect", _player())
			await frames(3)
			return


func _shield_player() -> void:
	var p := _player()
	if p != null:
		p.get("health_node").set("_invuln", 99999.0)


# --- [1] Menu → Đấu trường ----------------------------------------------------------------------

func t_menu_to_arena() -> void:
	print("[1] Menu chính → Chế độ Vô Tận → Bắt đầu run mới")
	var title: Node = (load(TITLE) as PackedScene).instantiate()
	root.add_child(title)
	await frames(3)
	title.menu.get_button(&"EndlessModeButton").pressed.emit()
	await frames(1)
	var overlay = title.get("endless_overlay")
	check(overlay.visible, "mở bảng Chế độ Vô Tận")
	overlay.new_run_button.pressed.emit()
	var arena := await _await_scene(ARENA)
	title.free()
	check(arena != null, "vào Đấu trường Endless")
	check(erm.is_active and erm.stage == 1 and erm.state == erm.RunState.SELECT_WEAPON, "run mới: GĐ 1, chọn vũ khí")


# --- [2] Chọn Vũ khí / Lõi ----------------------------------------------------------------------

func t_weapon_and_augment() -> void:
	print("[2] Modal Chọn Vũ khí → Chọn Lõi (Reroll miễn phí)")
	var arena := _arena()
	var wm := _modal(arena, "res://ui/endless/endless_weapon_select.tscn")
	check(wm != null and bool(wm.get("is_open")) and paused, "modal Chọn Vũ khí mở, game tạm dừng")
	check(wm.find_child("Choices", true, false).get_child_count() == 4, "GĐ 1: 4 vũ khí để chọn")
	var medal := func(n: String) -> String: return (wm.find_child("Boss_" + n, true, false) as TextureRect).texture.resource_path
	check(medal.call("Hammer").contains("boss_dragon") and medal.call("Sword").contains("boss_elderroot") and medal.call("Fan").contains("boss_pharaoh")
		and medal.call("Gun").contains("boss_mire"), "mỗi vũ khí có chân dung đúng Boss sẽ gặp")
	check(_press(wm, "Pick_Sword"), "bấm chọn Kiếm")
	await frames(3)
	check(erm.has_weapon(&"Sword") and _player().current_weapon == &"Sword", "mở Kiếm, Foxy cầm Kiếm")
	var am := _modal(arena, "res://ui/endless/endless_augment_select.tscn")
	check(am != null and bool(am.get("is_open")) and paused and not bool(wm.get("is_open")), "chuyển sang modal Chọn Lõi")
	check(am.find_child("Choices", true, false).get_child_count() == 3, "3 thẻ Lõi")
	check(_press(am, "PeekButton") and bool(am.get("is_peeking")), "bấm Soi Sân Thu Nhỏ")
	check(_press(am, "PeekButton") and not bool(am.get("is_peeking")), "quay lại modal Chọn Lõi")
	var before: String = erm.augment_choices[0]
	check(_press(am, "Reroll_0"), "bấm Đổi miễn phí ô 1")
	await frames(1)
	check(erm.augment_choices[0] != before and (am.find_child("Reroll_0", true, false) as BaseButton).disabled,
		"ô 1 đổi Lõi khác, nút Đổi mờ đi (1 lần / ô)")
	erm.augment_choices[1] = "berserker"  # Lõi chiến đấu, không đổi kinh tế → số liệu test ổn định
	am.call("refresh")
	check(_press(am, "Pick_1"), "chọn Lõi ô 2")
	await frames(3)
	check(erm.has_augment("berserker") and erm.state == erm.RunState.SHOP, "chốt Lõi → bước chuẩn bị trận 1-1 (Auto-Save)")
	check(_button_text(await _visit_smith(), "StartButton") == "Ra sân!", "Cửa hàng mở với nút Ra sân!")


# --- [3] 4 trận + Cửa hàng ---------------------------------------------------------------------

func t_rounds_and_shop() -> void:
	print("[3] Thắng 1-1..1-4, quái 0G, chuỗi thắng & thao tác Cửa hàng")
	var arena := _arena()
	check(arena.get_node_or_null("EndlessHUD") != null, "Đấu trường gắn EndlessHUD (tách GameHud)")
	var shop := _modal(arena, "res://ui/endless/endless_shop_overlay.tscn")
	for r in range(1, 5):
		shop = _modal(arena, "res://ui/endless/endless_shop_overlay.tscn")
		check(_press(shop, "StartButton"), "bấm Ra sân! (1-%d)" % r)
		await frames(2)
		check(not paused and erm.state == erm.RunState.COMBAT_WAVE and erm.round_index == r, "đang đánh trận 1-%d (không dừng game)" % r)
		var g_before_wave: int = erm.gold
		_shield_player()
		await _kill_wave(arena)
		check(erm.gold == g_before_wave, "hạ quái trong trận rơi 0 Vàng (%d = %d)" % [erm.gold, g_before_wave])
		await _collect_orb(arena)
		await frames(3)
		check(erm.state == erm.RunState.SHOP and erm.round_index == r + 1 and not bool(shop.get("is_open")),
			"thắng 1-%d → quầy mở cổng, sang trận %d" % [r, r + 1])
		await _visit_smith()
		if r == 1:
			check(erm.win_streak == 1, "thắng nhanh 1-1 tăng Chuỗi Thắng = 1")
			await _shop_actions(shop)
	check(_button_text(shop, "StartButton") == "Gặp trùm!" and _label_text(shop, "BossLabel") == "Elderroot", "sau 1-4: nút Gặp trùm! ghi tên Elderroot")


func _shop_actions(shop: Control) -> void:
	erm.gold = 200
	erm.locked_shop_offers = [
		{"kind": "item", "id": "whetstone", "rarity": 0, "cost": 3, "sold": false, "locked": false},
		{"kind": "item", "id": "whetstone", "rarity": 0, "cost": 3, "sold": false, "locked": false},
		{"kind": "item", "id": "whetstone", "rarity": 0, "cost": 3, "sold": false, "locked": false},
		{"kind": "stat", "id": "stat_atk", "rarity": 1, "cost": 5, "sold": false, "locked": false},
		{"kind": "talent", "id": "Sword", "weapon": "Sword", "rarity": 0, "cost": 4, "sold": false, "locked": false},
	]
	shop.call("refresh")
	check(shop.find_child("Offers", true, false).get_child_count() == 5, "5 ô mặt hàng")
	for i in 3:
		_buy(shop, i)
	await frames(1)
	check(erm.bench_items.is_empty() and erm.weapon_items[&"Sword"].size() == 1 and int(erm.weapon_items[&"Sword"][0].star) == 2,
		"mua 3 Đá Mài 1★ → tự hợp nhất thành 2★, nằm sẵn trên Kiếm")
	check(String(shop.get("last_merge_text")).contains("Gộp"), "hiện thông báo gộp sao")
	check(_press(shop, "Slot_Sword_0") and _press(shop, "Slot_Sword_0") and erm.bench_items.size() == 1, "bấm hai lần: tháo Đá Mài 2★ về Kho")
	check(_press(shop, "Bench_0") and int(shop.get("selected_bench")) == 0, "chọn Đá Mài 2★ trong Kho")
	check(_press(shop, "Slot_Sword_0") and erm.weapon_items[&"Sword"][0] is Dictionary \
			and String(erm.weapon_items[&"Sword"][0].id) == "whetstone" and erm.bench_items.is_empty(),
		"lắp vào ô 1 của Kiếm")
	await frames(1)
	var mod = _player().get("combat_modifier")
	check(mod != null and is_equal_approx(float(mod.get("atk_mult")), 1.18), "Foxy nhận +18%% ATK từ Đá Mài 2★")
	var shown: Array = shop.find_child("StatsPanel", true, false).find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)
	check(shown.has("118%"), "cột Foxy ở quầy hiện ngay 118%% sát thương")
	check(_buy(shop, 3) and erm.stat_bonuses.has("atk_pct"), "mua Thẻ Tấn công")
	check(_buy(shop, 4) and int(erm.weapon_talents[&"Sword"]) == 1, "mua Thiên Phú Kiếm → 1/5")
	check(int(shop.find_child("Talent_Sword", true, false).get_meta("tier", -1)) == 1, "cụm đuôi Kiếm sáng 1 đuôi")
	var exp0: int = erm.shop_level * 100 + erm.shop_exp
	check(_press(shop, "BuyExpButton") and erm.shop_level * 100 + erm.shop_exp > exp0, "Mua EXP")
	var g: int = erm.gold
	check(_press(shop, "RerollButton") and erm.gold == g - 2, "Làm mới tốn 2 Vàng")
	check(_press(shop, "Lock_0") and bool(erm.locked_shop_offers[0].get("locked", false)), "khóa riêng ô 0 Shop")
	_press(shop, "Lock_0")
	check(_press(shop, "Slot_Sword_0") and _press(shop, "Slot_Sword_0") and (erm.weapon_items[&"Sword"] as Array).is_empty() and erm.bench_items.size() == 1, "bấm ô đang lắp hai lần → tháo về Kho")
	g = erm.gold
	shop.call("_on_quick_sell", {"zone": "bench", "index": 0})
	check(erm.gold == g + 5 and erm.bench_items.is_empty(), "bán nhanh Đá Mài 2★ ở Kho hoàn 5 Vàng (50%% × 9)")
	check(erm.has_saved_run(), "mọi thao tác Shop đều Auto-Save")


# --- [4] Elderroot + Hồi sinh ------------------------------------------------------------------------

func t_elderroot() -> void:
	print("[4] Phòng Boss GĐ 1: Elderroot (scene gốc), Hồi sinh bằng Vàng")
	var shop := _modal(_arena(), "res://ui/endless/endless_shop_overlay.tscn")
	check(_press(shop, "StartButton"), "bấm Vào Phòng Boss")
	var scene := await _await_scene(FOREST_BOSS, 900)
	check(scene != null, "chuyển sang scene gốc forest_boss.tscn")
	if scene == null:
		return
	await frames(4)
	var bridge := scene.get_node_or_null("EndlessBossBridge")
	check(bridge != null and StringName(bridge.get("kind")) == &"elderroot", "EndlessBossBridge tự gắn (Elderroot)")
	check(scene.get_node_or_null("EndlessHUD") != null, "scene Boss gắn EndlessHUD")
	check(bool(scene.get("death_handled_externally")), "Level.death_handled_externally = true")
	var arena_node: Node = scene.find_child("BossArena", true, false)
	check(StringName(arena_node.get("reward_weapon")) == &"" and int(arena_node.get("reward_amber")) == 0
		and arena_node.get("goal") == NodePath(""), "tắt phần thưởng Quạt / Hổ phách / LevelGoal Cốt truyện")
	var boss: Node = scene.find_child("Elderroot", true, false)
	check(is_equal_approx(float(boss.get("max_hp")), 900.0), "GĐ 1: Elderroot 900 máu (×1,30^0)")
	var p := _player()
	check(p.get("combat_modifier") != null and p.health_node.max_hp == erm.player_max_hp, "Foxy mang build run sang scene Boss")
	arena_node.call("_on_enter", p)
	_shield_player()
	# Chờ hết đoạn Spawn_Intro (Boss không nhận đòn lúc gầm mở màn) rồi đánh 1 đòn
	for i in 900:
		await process_frame
		boss.call("take_hit", 120.0, Vector3.FORWARD)
		if float(boss.get("hp")) < 900.0:
			break
	await frames(2)
	var boss_hp: float = float(boss.get("hp"))
	check(boss_hp < 900.0, "Boss mất máu (%.0f)" % boss_hp)
	var gold0: int = erm.gold
	var cost: int = erm.next_revive_cost()
	var h = p.get("health_node")
	h.set("_invuln", 0.0)
	h.set("_quiet_immune", 0.0) # lia camera giới thiệu Boss còn bất tử thêm vài giây
	h.damage(99999, p.global_position + Vector3.FORWARD)
	await frames(3)
	var rm := _modal(scene, "res://ui/endless/endless_revive_modal.tscn")
	check(rm != null and bool(rm.get("is_open")) and paused and erm.state == erm.RunState.REVIVE_PROMPT,
		"hết máu → hộp Hồi sinh, game tạm dừng")
	check(cost == 0 or rm.find_child("ReviveButton", true, false).find_children("*", "Label", true, false).any(func(l: Label) -> bool: return l.text == str(cost)), "hiện giá hồi sinh %d Vàng" % cost)
	check(_press(rm, "ReviveButton"), "bấm Hồi sinh")
	await frames(3)
	check(erm.gold == gold0 - cost and erm.revives_used == 1, "trừ %d Vàng" % cost)
	var half_hp := clampi(ceili(float(h.max_hp) * 0.5), 1, int(h.max_hp))
	check(h.hp == half_hp and float(h.get("_invuln")) > 2.5, "hồi 50%% máu (%d/%d) + bất tử 3 s" % [h.hp, h.max_hp])
	check(is_equal_approx(float(boss.get("hp")), boss_hp), "máu Boss giữ nguyên sau hồi sinh (%.0f)" % float(boss.get("hp")))
	check(not paused and erm.state == erm.RunState.BOSS_COMBAT and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE,
		"đánh tiếp đúng trận Boss, không kẹt pause / chuột")
	await frames(5)
	check(String(p.fsm.current_state.name).to_lower() != "dead", "Foxy đứng dậy")
	var gold1: int = erm.gold
	boss.set("hp", 0.0)
	boss.call("_die")
	var back := await _await_scene(ARENA, 900)
	check(back != null, "hạ Boss → 2,5 s sau về Đấu trường")
	check(erm.stage == 2 and erm.bosses_defeated == 1 and int(erm.get_record().total_bosses_defeated) == 1,
		"sang GĐ 2, Kỷ lục Boss đã hạ +1")
	check(erm.gold >= gold1 + 12, "thưởng Boss 10 + 1 × 2 = 12 Vàng + lãi / chuỗi (%d → %d)" % [gold1, erm.gold])


# --- [5] Vệ Thần Sa Thạch trên Đấu trường -----------------------------------------------------------

func _pick_weapon_and_augment(weapon: String) -> void:
	var arena := _arena()
	await frames(3)
	var wm := _modal(arena, "res://ui/endless/endless_weapon_select.tscn")
	check(wm != null and bool(wm.get("is_open")), "GĐ %d: modal Chọn Vũ khí (%d lựa chọn)" % [erm.stage, erm.weapon_choices.size()])
	_press(wm, "Pick_%s" % weapon)
	await frames(3)
	var am := _modal(arena, "res://ui/endless/endless_augment_select.tscn")
	var safe := ["scholar", "thunder_step", "chain_crit", "enduring_gladiator", "weapon_master", "abundant_vitality"]
	for id in safe:
		if not erm.active_augments.has(id):
			erm.augment_choices[0] = id
			break
	am.call("refresh")
	_press(am, "Pick_0")
	await frames(3)


func t_dragon() -> void:
	print("[5] GĐ 2: chọn Búa → Boss Hỏa Long (scene gốc)")
	await _pick_weapon_and_augment("Hammer")
	check(erm.has_weapon(&"Hammer") and erm.state == erm.RunState.SHOP, "mở Búa, chọn Lõi GĐ 2")
	erm.round_index = 5  # tua nhanh tới trận Boss
	var shop := await _visit_smith()
	check(_label_text(shop, "BossLabel") == "Hỏa Long", "nút Gặp trùm! ghi tên Hỏa Long")
	_press(shop, "StartButton")
	var scene := await _await_scene(MOUNTAIN_BOSS, 900)
	check(scene != null, "chuyển sang scene gốc mountain_boss.tscn")
	if scene == null:
		return
	await frames(4)
	var bridge := scene.get_node_or_null("EndlessBossBridge")
	check(bridge != null and StringName(bridge.get("kind")) == &"dragon", "EndlessBossBridge gắn (Hỏa Long)")
	var boss: Node = scene.find_child("RedDragon", true, false)
	var k := Rules.boss_hp_scale(&"dragon") * Rules.boss_hp_mult(2)
	check(boss != null and is_equal_approx(float(boss.get("phase1_hp")), 1000.0 * k), "GĐ 2: máu pha 1 = 1000 × hệ số Boss × GĐ 2")
	if boss == null:
		return
	_shield_player()
	boss.set("hp", 0.0)
	boss.call("_die")
	var back := await _await_scene(ARENA, 900)
	check(back != null and erm.stage == 3 and erm.bosses_defeated == 2, "hạ Hỏa Long → về Đấu trường, GĐ 3")


# --- [6] Pharaoh chưa có Quạt → Tổng kết ----------------------------------------------------------

func t_pharaoh_and_summary() -> void:
	print("[6] GĐ 3: Pharaoh (trong sân), chưa mở Quạt → chống soft-lock; Kết thúc Run → Tổng kết")
	await _pick_weapon_and_augment("Gun")
	check(erm.boss_kind() == &"mire", "chọn Súng → Boss Vua Đầm Lầy")
	erm.stage_boss = &"pharaoh"   # thử Pharaoh khi chưa có Quạt (chống kẹt) – chơi thật chỉ gặp sau khi có Quạt
	check(not erm.has_weapon(&"Fan"), "run chưa mở Quạt")
	erm.round_index = 5
	var shop := await _visit_smith()
	check(_label_text(shop, "BossLabel") == "Pharaoh Khafra", "nút Gặp trùm! ghi tên Pharaoh Khafra")
	_press(shop, "StartButton")
	await frames(4)
	var scene := current_scene
	check(scene != null and scene.scene_file_path == ARENA and scene.get_node_or_null("BossSet") != null, "Pharaoh hiện ngay trong sân, không đổi scene")
	if scene == null:
		return
	for i in 420:
		if scene.get_node("BossSet/PyramidBossRoomController").fight_active:
			break
		await process_frame
	var bridge := scene.get_node_or_null("EndlessBossBridge")
	check(bridge != null and StringName(bridge.get("kind")) == &"pharaoh", "EndlessBossBridge gắn (Pharaoh)")
	var boss: Node = scene.find_child("PharaohKhafraBoss", true, false)
	check(is_equal_approx(float(boss.get("stage1_max_hp")), 500.0 * 1.69), "GĐ 3: Pharaoh 845 máu (500 × 1,30²)")
	check(not bool(boss.get("s2_supernova_instant_kill")) and not bool(boss.get("drops_material")), "Supernova không chết ngay, không rơi nguyên liệu")
	var p := _player()
	var hooks: Script = load("res://data/endless/endless_hooks.gd")
	check(bool(hooks.call("any_weapon")), "cơ chế Boss nhận mọi vũ khí")
	var pillar: Node3D = load("res://entities/enemies/desert/tomb_healing_pillar.gd").new()
	scene.add_child(pillar)
	pillar.global_position = p.global_position + Vector3(2, 0, 0)
	await frames(2)
	pillar.call("set_attackable", true)
	var left0 := int(pillar.call("get_wind_hits_left"))
	pillar.call("on_tail_hit", p.global_position, true)
	check(int(pillar.call("get_wind_hits_left")) == left0 - 1, "Kiếm / Súng phá được Trụ Hồi Máu (1 hit mỗi đòn: %d → %d)" % [left0, int(pillar.call("get_wind_hits_left"))])
	pillar.queue_free()
	var orb: Node3D = load("res://entities/enemies/desert/solar_sand_orb.gd").new()
	scene.add_child(orb)
	orb.global_position = p.global_position + Vector3(0, 1, 3)
	await frames(2)
	orb.call("on_tail_hit", p.global_position, false)
	check(bool(orb.get("reflected")), "đánh bật được Cầu Cát Mặt Trời không cần Quạt")
	orb.queue_free()
	var prompts: Array[String] = []
	var on_shield := func(_a: bool, text: String, _p: int, _r: int) -> void: prompts.append(text)
	boss.connect("shield_state_changed", on_shield)
	boss.call("_emit_shield_state", true, "Dùng QUẠT thổi tan 3 Trụ Hồi Máu (0/3)", 0, 3)
	boss.call("_emit_shield_state", true, "Dùng QUẠT phản lại Cầu Cát Mặt Trời vào Boss (0/3)", 0, 3)
	boss.disconnect("shield_state_changed", on_shield)
	check(prompts.size() == 2 and prompts[0].begins_with("Phá 3 Trụ Hồi Máu") and prompts[1].begins_with("Đánh bật Cầu Cát")
		and not prompts[0].contains("QUẠT") and not prompts[1].contains("QUẠT"), "lời nhắc không đòi Quạt: %s" % [prompts])
	var h = p.get("health_node")
	h.call("heal_full")
	h.set("_invuln", 0.0); h.set("_quiet_immune", 0.0)
	boss.set("_player", p)
	boss.set("_supernova_endless_hit", false)
	boss.call("_deal_supernova_lethal_damage")
	var after_first := int(h.hp)
	h.set("_invuln", 0.0); h.set("_quiet_immune", 0.0)
	boss.call("_deal_supernova_lethal_damage")
	check(after_first == h.max_hp - ceili(float(h.max_hp) * 0.85) and int(h.hp) == after_first and int(h.hp) > 0,
		"Supernova: 85%% Max HP đúng 1 lần mỗi đợt nổ (còn %d / %d)" % [h.hp, h.max_hp])
	var best_before := int(erm.get_record().best_stage)
	h.set("_invuln", 0.0); h.set("_quiet_immune", 0.0)
	h.damage(99999, p.global_position + Vector3.FORWARD)
	await frames(3)
	var rm := _modal(scene, "res://ui/endless/endless_revive_modal.tscn")
	check(rm != null and bool(rm.get("is_open")), "hết máu → hộp Hồi sinh")
	erm.gold = maxi(erm.gold, int(rm.get("cost")))
	rm.call("refresh")
	check(_press(rm, "EndRunButton") and bool(rm.get("is_open")) and erm.state == erm.RunState.REVIVE_PROMPT, "bấm Kết thúc → hỏi lại, chưa kết thúc")
	await frames(1)
	check(_press(rm, "KeepButton") and rm.find_child("ReviveButton", true, false) != null, "Chơi tiếp → quay lại hộp Hồi sinh")
	await frames(1)
	_press(rm, "EndRunButton")
	await frames(1)
	check(_press(rm, "ConfirmEndButton"), "xác nhận kết thúc lượt")
	await frames(3)
	var sum := _modal(scene, "res://ui/endless/endless_summary_screen.tscn")
	check(sum != null and bool(sum.get("is_open")) and erm.state == erm.RunState.RUN_SUMMARY and not erm.is_active,
		"màn Tổng kết Run")
	check((sum.find_child("ReachLabel", true, false) as Label).text == "Giai đoạn 3 – Trận 5", "Tổng kết: đạt GĐ 3 – Trận 5")
	var nums := sum.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)
	check(nums.find("Boss đã hạ") > 0 and nums[nums.find("Boss đã hạ") - 1] == "2", "Tổng kết: 2 Boss đã hạ")
	check(sum.find_child("NewRecordLabel", true, false) != null, "báo Kỷ lục mới")
	var log: Array = erm.last_summary.boss_log
	check(log.size() == 2 and sum.find_child("Beaten_1", true, false) != null and sum.find_child("Beaten_2", true, false) == null
		and (sum.find_child("Beaten_0", true, false) as TextureRect).texture.resource_path.contains("boss_" + String(log[0])),
		"bản đồ Tổng kết: 2 Boss đã hạ đúng thứ tự %s" % [log])
	var rec: Dictionary = erm.get_record()
	check(int(rec.best_stage) == 3 and int(rec.best_round) == 5 and int(rec.total_bosses_defeated) == 2 and best_before >= 1,
		"lưu Kỷ lục: GĐ 3-5, 2 Boss")
	check(int(rec.get("best_win_streak", 0)) >= 1, "lưu Kỷ lục Chuỗi thắng tốt nhất (%d)" % int(rec.get("best_win_streak", 0)))
	check(not erm.has_saved_run(), "xóa bản lưu run sau Tổng kết")
	check(_press(sum, "MenuButton"), "bấm Về Menu chính")
	var title := await _await_scene(TITLE, 300)
	check(title != null and not paused, "về Menu chính, bỏ tạm dừng")


# --- [7] Cốt truyện ---------------------------------------------------------------------------

func t_story_untouched() -> void:
	print("[7] Không chạm save Cốt truyện")
	var cfg: ConfigFile = sm.get("_cfg")
	for sec in ["progress", "progress_world", "resume"]:
		var now := {}
		if cfg.has_section(sec):
			for k in cfg.get_section_keys(sec):
				now[k] = cfg.get_value(sec, k)
		check(now == _backup[sec], "section \"%s\" giữ nguyên (không nhận Quạt / Súng, không hoàn thành map)" % sec)
