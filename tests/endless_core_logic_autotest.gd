extends SceneTree

## Kiểm tra tự động TICKET-01 – nền tảng Chế độ Vô Tận (Endless Mode):
## - Dữ liệu: 12 Trang bị, 12 Lõi Tiêu Chuẩn + 8 Nâng Cao + 2 Vô Tận, 4 × 5 Thiên Phú, 7 Thẻ Chỉ số.
## - Kinh tế lợi tức (mặc định / Vua Lãi Suất / Đòn Bẩy Tiền Nóng), bảng tỉ lệ Shop Lv 1–6 + ngưỡng EXP.
## - Tự hợp nhất 1★ → 2★ → 3★ đúng ưu tiên vị trí, kể cả dây chuyền 9 × 1★ → 1 × 3★.
## - Giá hồi sinh 20 → 40 → 70 → 110 → 160 (+ Bảo Hiểm Sinh Mệnh).
## - Rút Lõi: GĐ 1–4 Tiêu Chuẩn, GĐ 5 bảo đảm ≥ 2 Echo, cạn bể GĐ 9+ → Tiêu Chuẩn → Vô Tận.
## - Máy trạng thái run + Save / Reload qua SaveManager không đụng "progress" / "progress_world".
## - Lối vào Menu chính: nút Chế độ Vô Tận, bảng Kỷ lục, Tiếp tục run (GĐ X-Y), Bắt đầu run mới.
## Chạy: godot --headless --fixed-fps 60 --path . --script res://tests/endless_core_logic_autotest.gd

const Rules := preload("res://data/endless/endless_rules.gd")
const Catalog := preload("res://data/endless/endless_catalog.gd")
const ManagerScript := preload("res://autoload/endless_run_manager.gd")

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


func _run() -> void:
	sm = root.get_node_or_null("SaveManager")
	erm = root.get_node_or_null("EndlessRunManager")
	check(sm != null, "autoload SaveManager có trong cây")
	check(erm != null, "autoload EndlessRunManager đã đăng ký trong project.godot")
	if sm == null or erm == null:
		_finish()
		return
	_backup_sections()
	t_data()
	t_interest()
	t_shop_odds()
	t_merge()
	t_revive_cost()
	t_augment_draw()
	t_run_flow()
	t_shop_ops()
	t_save_reload()
	await t_title_entry()
	t_story_isolation()
	_restore_sections()
	_finish()


func _finish() -> void:
	Catalog.clear_cache()
	print("")
	print("KẾT QUẢ: %d PASS, %d FAIL" % [passes, failures.size()])
	for f in failures:
		print("  - ", f)
	quit(1 if failures.size() > 0 else 0)


# --- Sao lưu save của người chơi: test ghi section Endless rồi trả lại nguyên trạng ---

const SECTIONS := ["endless_run", "endless_record", "progress", "progress_world"]


func _backup_sections() -> void:
	var cfg: ConfigFile = sm.get("_cfg")
	for sec in SECTIONS:
		var d := {}
		if cfg.has_section(sec):
			for k in cfg.get_section_keys(sec):
				d[k] = cfg.get_value(sec, k)
		_backup[sec] = d


func _restore_sections() -> void:
	for sec in ["endless_run", "endless_record"]:
		var cfg: ConfigFile = sm.get("_cfg")
		if cfg.has_section(sec):
			for k in cfg.get_section_keys(sec):
				sm.set_value(sec, k, null)
		for k in _backup[sec]:
			sm.set_value(sec, k, _backup[sec][k])


func _clear_endless_sections() -> void:
	var cfg: ConfigFile = sm.get("_cfg")
	for sec in ["endless_run", "endless_record"]:
		if cfg.has_section(sec):
			for k in cfg.get_section_keys(sec):
				sm.set_value(sec, k, null)


# --- [1] Dữ liệu --------------------------------------------------------------

func t_data() -> void:
	print("[1] Dữ liệu data/endless")
	var items := Catalog.items()
	check(items.size() == 12, "đủ 12 Trang bị (thực tế %d)" % items.size())
	var rarity_count := [0, 0, 0, 0]
	var cost_ok := true
	for id in items:
		var it: Resource = items[id]
		rarity_count[int(it.rarity)] += 1
		if int(it.cost) != Rules.RARITY_COSTS[int(it.rarity)]:
			cost_ok = false
	check(rarity_count == [3, 4, 3, 2], "phân bậc 3 Trắng / 4 Xanh / 3 Tím / 2 Vàng (thực tế %s)" % [rarity_count])
	check(cost_ok, "giá Trang bị 3 / 5 / 8 / 12 Vàng theo phẩm chất")
	check(items.has("phoenix_heart") and String(items["phoenix_heart"].effect_id) == "cheat_death",
		"Tim Phượng Hoàng có effect cheat_death")
	check(Catalog.augment_ids_in_pool(0).size() == 12, "12 Lõi Tiêu Chuẩn")
	check(Catalog.augment_ids_in_pool(1).size() == 8, "8 Lõi Nâng Cao")
	var inf := Catalog.augment_ids_in_pool(2)
	check(inf.size() == 2 and inf.has("ultimate_boost") and inf.has("infinite_vault"),
		"2 Lõi Vô Tận dự phòng GĐ 9+ (Tăng Cường Tối Thượng, Kho Vàng Vô Tận)")
	var boost: Resource = Catalog.augment("ultimate_boost")
	check(boost != null and is_equal_approx(float(boost.effect_params.atk_pct), 0.25)
		and int(boost.effect_params.max_hp) == 35 and bool(boost.stackable),
		"Tăng Cường Tối Thượng: +25% ATK & +35 Max HP, cộng dồn")
	var talents := Catalog.talents()
	var talents_ok := talents.size() == 4
	for w in Rules.WEAPONS:
		var t: Resource = talents.get(w)
		if t == null or Array(t.tier_costs) != [4, 6, 8, 10, 14] or t.tier_descriptions.size() != 5:
			talents_ok = false
	check(talents_ok, "4 vũ khí × 5 mốc Thiên Phú, giá 4 / 6 / 8 / 10 / 14 Vàng")
	var cards := Catalog.stat_cards()
	check(cards.size() == 7, "7 loại Thẻ Chỉ số")
	var atk_card: Resource = cards.get("stat_atk")
	check(atk_card != null and is_equal_approx(float(atk_card.stats_for(3).atk_pct), 0.35)
		and atk_card.cost_for(2) == 8, "Thẻ Tấn công Vàng +35%, giá Tím 8 Vàng")


# --- [2] Lợi tức --------------------------------------------------------------

func t_interest() -> void:
	print("[2] Kinh tế lợi tức")
	check(Rules.compute_interest(0) == 0 and Rules.compute_interest(9) == 0, "dưới 10 Vàng → 0 lãi")
	check(Rules.compute_interest(10) == 1 and Rules.compute_interest(37) == 3, "10 → +1, 37 → +3")
	check(Rules.compute_interest(50) == 5 and Rules.compute_interest(999) == 5, "trần mặc định 50 Vàng (+5)")
	check(Rules.compute_interest(100, Rules.interest_cap_for(["interest_king"])) == 10
		and Rules.compute_interest(250, Rules.interest_cap_for(["interest_king"])) == 10,
		"Vua Lãi Suất: trần 100 Vàng (+10)")
	check(Rules.compute_interest(80, Rules.interest_cap_for(["hot_money"]),
		Rules.interest_locked_for(["hot_money"])) == 0, "Đòn Bẩy Tiền Nóng: lãi luôn 0")
	check(Rules.round_reward(1) == 6 and Rules.round_reward(4) == 9, "thưởng trận thường 5 + Stage")
	check(Rules.boss_reward(1) == 18 and Rules.boss_reward(3) == 24, "thưởng Boss 15 + Stage × 3")
	check(Rules.sell_price(5, 1) == 3 and Rules.sell_price(3, 2) == 5 and Rules.sell_price(12, 3) == 54,
		"bán hoàn 50% giá gốc làm tròn lên (5 → 3, 2★ Trắng → 5, 3★ Vàng → 54)")


# --- [3] Cấp Shop ---------------------------------------------------------------

func t_shop_odds() -> void:
	print("[3] Bảng tỉ lệ Shop Lv 1–6")
	var expected := [
		[0.75, 0.25, 0.0, 0.0], [0.55, 0.35, 0.10, 0.0], [0.40, 0.38, 0.20, 0.02],
		[0.25, 0.38, 0.27, 0.10], [0.15, 0.32, 0.35, 0.18], [0.10, 0.25, 0.37, 0.28],
	]
	var match_ok := true
	var sum_ok := true
	for lv in range(1, 7):
		var odds := Rules.shop_level_odds(lv)
		var s := 0.0
		for i in 4:
			s += float(odds[i])
			if not is_equal_approx(float(odds[i]), float(expected[lv - 1][i])):
				match_ok = false
		if not is_equal_approx(s, 1.0):
			sum_ok = false
	check(match_ok, "tỉ lệ phẩm chất Lv 1..6 đúng bảng GDD")
	check(sum_ok, "mỗi cấp tổng tỉ lệ = 100%")
	check(Rules.shop_level_odds(0) == Rules.shop_level_odds(1) and Rules.shop_level_odds(9) == Rules.shop_level_odds(6),
		"cấp ngoài khoảng kẹp về 1..6")
	var th := []
	for lv in range(1, 7):
		th.append(Rules.shop_exp_to_next(lv))
	check(th == [4, 8, 14, 22, 32, 0], "ngưỡng EXP 4 / 8 / 14 / 22 / 32 (Lv 6 tối đa) – thực tế %s" % [th])
	check(Rules.apply_shop_exp(1, 0, 2) == Vector2i(1, 2), "+2 EXP ở Lv 1 → Lv 1 (2/4)")
	check(Rules.apply_shop_exp(1, 2, 4) == Vector2i(2, 2), "Lv 1 (2/4) +4 → Lv 2 (2/8)")
	check(Rules.apply_shop_exp(1, 0, 4 + 8 + 14) == Vector2i(4, 0), "lên cấp dây chuyền 1 → 4")
	check(Rules.apply_shop_exp(5, 30, 50) == Vector2i(6, 0), "Lv 6 là tối đa, EXP về 0")
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var never_epic := true
	for i in 400:
		if Rules.roll_rarity(1, rng) >= 2:
			never_epic = false
	check(never_epic, "Shop Lv 1 không bao giờ ra Sử Thi / Huyền Thoại")
	var counts := [0, 0, 0, 0]
	for i in 4000:
		counts[Rules.roll_rarity(6, rng)] += 1
	check(absf(counts[3] / 4000.0 - 0.28) < 0.04, "Shop Lv 6 ~28%% Huyền Thoại (thực tế %.3f)" % (counts[3] / 4000.0))


# --- [4] Tự hợp nhất ---------------------------------------------------------------

func t_merge() -> void:
	print("[4] Tự hợp nhất 1★ → 2★ → 3★")
	# Kho theo ưu tiên: [Vũ khí đang cầm, Vũ khí khác, Echo, Kho Dự Bị].
	var cur: Array = [Rules.make_item("whetstone")]
	var other: Array = [Rules.make_item("whetstone")]
	var echo: Array = []
	var bench: Array = [Rules.make_item("whetstone"), Rules.make_item("fire_ring")]
	var ev := Rules.merge_items([cur, other, echo, bench])
	check(ev.size() == 1 and int(ev[0].star) == 2 and int(ev[0].container) == 0,
		"3 × 1★ → 2★ giữ ở Vũ khí đang cầm")
	check(cur[0] != null and int(cur[0].star) == 2 and other[0] == null and bench[0] == null
		and bench[1] != null, "2 bản ở vị trí ưu tiên thấp bị gộp mất, đồ khác giữ nguyên")

	var o2: Array = [Rules.make_item("fire_ring")]
	var e2: Array = [Rules.make_item("fire_ring")]
	var b2: Array = [Rules.make_item("fire_ring"), Rules.make_item("fire_ring")]
	Rules.merge_items([[], o2, e2, b2])
	check(o2[0] != null and int(o2[0].star) == 2 and e2[0] != null and int(e2[0].star) == 1,
		"không có ở vũ khí đang cầm → giữ ở Vũ khí khác; còn dư 1 bản 1★ (Echo) không gộp")

	var e3: Array = [Rules.make_item("frost_shard")]
	var b3: Array = [Rules.make_item("frost_shard"), Rules.make_item("frost_shard")]
	Rules.merge_items([[], [], e3, b3])
	check(int(e3[0].star) == 2 and Rules.compact(b3).is_empty(), "Echo ưu tiên hơn Kho Dự Bị")

	var b4: Array = []
	for i in 9:
		b4.append(Rules.make_item("storm_eye"))
	var cur4: Array = []
	var ev4 := Rules.merge_items([cur4, b4])
	var left := Rules.compact(b4)
	check(left.size() == 1 and int(left[0].star) == 3, "dây chuyền 9 × 1★ → 1 × 3★ (thực tế %s)" % [left])
	check(ev4.size() == 4, "4 lần gộp (3 lên 2★, 1 lên 3★)")

	var b5: Array = [Rules.make_item("badge_endurance", 3), Rules.make_item("badge_endurance", 3),
		Rules.make_item("badge_endurance", 3)]
	check(Rules.merge_items([b5]).is_empty(), "3★ không gộp thêm")
	var b6: Array = [Rules.make_item("whetstone", 2), Rules.make_item("whetstone", 1),
		Rules.make_item("whetstone", 2)]
	check(Rules.merge_items([b6]).is_empty(), "khác sao không gộp chung")
	check(is_equal_approx(Rules.star_mult(1), 1.0) and is_equal_approx(Rules.star_mult(2), 1.8)
		and is_equal_approx(Rules.star_mult(3), 3.0), "hệ số sao 1.0 / 1.8 / 3.0")

	# Qua EndlessRunManager: vũ khí đang cầm ưu tiên hơn vũ khí mở trước.
	var m: Node = ManagerScript.new()
	m.is_active = true
	m.unlocked_weapons.assign([&"Sword", &"Gun"])
	m.current_weapon = &"Gun"
	m.weapon_items = {&"Sword": [Rules.make_item("energy_core")], &"Gun": [Rules.make_item("energy_core")]}
	m.bench_items = []
	m.add_item_to_bench("energy_core")
	check((m.weapon_items[&"Gun"] as Array).size() == 1 and int(m.weapon_items[&"Gun"][0].star) == 2
		and (m.weapon_items[&"Sword"] as Array).is_empty() and m.bench_items.is_empty(),
		"Manager: mua bản thứ 3 → 2★ nằm ở Súng (đang cầm), Kiếm & Kho trống")
	m.free()


# --- [5] Hồi sinh -------------------------------------------------------------------

func t_revive_cost() -> void:
	print("[5] Giá hồi sinh")
	var seq := []
	for n in 5:
		seq.append(Rules.revive_cost(n))
	check(seq == [20, 40, 70, 110, 160], "20 → 40 → 70 → 110 → 160 (thực tế %s)" % [seq])
	check(Rules.revive_cost(0, true) == 0, "Bảo Hiểm Sinh Mệnh: lần đầu miễn phí")
	check(Rules.revive_cost(1, true) == 26 and Rules.revive_cost(2, true) == 46,
		"Bảo Hiểm Sinh Mệnh: lần sau -35% (40 → 26, 70 → 46)")


# --- [6] Rút Lõi -----------------------------------------------------------------

func _pools() -> Dictionary:
	var echo: Array = []
	var mut: Array = []
	for id in Catalog.augment_ids_in_pool(1):
		if String(Catalog.augment(id).category) == "echo_summon":
			echo.append(id)
		else:
			mut.append(id)
	return {"standard": Catalog.augment_ids_in_pool(0), "advanced": mut, "echo": echo,
		"infinite": Catalog.augment_ids_in_pool(2)}


func t_augment_draw() -> void:
	print("[6] Rút Lõi Công Nghệ")
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var pools := _pools()
	var std: Array = pools.standard
	var c1 := Rules.draw_augment_choices(1, pools, [], 0, rng)
	var all_std := c1.size() == 3
	for id in c1:
		if not std.has(id):
			all_std = false
	check(all_std and c1[0] != c1[1] and c1[1] != c1[2] and c1[0] != c1[2], "GĐ 1: 3 Lõi Tiêu Chuẩn không trùng")
	var owned_std: Array = std.slice(0, 10)
	var c4 := Rules.draw_augment_choices(4, pools, owned_std, 0, rng)
	var ok4 := c4.size() == 3
	for id in c4:
		if owned_std.has(id):
			ok4 = false
	check(ok4, "không rút lại Lõi đã sở hữu")
	var echo_ok := true
	for i in 30:
		var c5 := Rules.draw_augment_choices(5, pools, std, 0, rng)
		var n := 0
		for id in c5:
			if (pools.echo as Array).has(id):
				n += 1
		if n < 2 or c5.size() != 3:
			echo_ok = false
	check(echo_ok, "GĐ 5 chưa có Echo: luôn ≥ 2 Lõi Triệu hồi Echo (30 lần rút)")
	# GĐ 9+: sở hữu hết Nâng Cao (4 Echo + 4 Đột biến) → rơi về Tiêu Chuẩn chưa sở hữu.
	var owned_adv: Array = (pools.advanced as Array).duplicate()
	var owned_9: Array = owned_adv + std.slice(0, 11)
	var c9 := Rules.draw_augment_choices(9, pools, owned_9, 4, rng)
	var left_std: String = std[11]
	check(c9.size() == 3 and c9.has(left_std), "GĐ 9 cạn Nâng Cao → lấp bằng Lõi Tiêu Chuẩn còn lại (%s)" % [c9])
	var others_inf := true
	for id in c9:
		if id != left_std and not (pools.infinite as Array).has(id):
			others_inf = false
	check(others_inf, "ô còn thiếu lấp bằng Lõi Vô Tận")
	var owned_all: Array = owned_adv + std + ["ultimate_boost", "infinite_vault"]
	var c10 := Rules.draw_augment_choices(10, pools, owned_all, 4, rng)
	var all_inf := c10.size() == 3
	for id in c10:
		if not (pools.infinite as Array).has(id):
			all_inf = false
	check(all_inf, "cả hai bể đều hết → 3 ô đều là Lõi Vô Tận cộng dồn (%s)" % [c10])
	var c_echo_full := Rules.draw_augment_choices(6, pools, [], 4, rng)
	var no_echo := true
	for id in c_echo_full:
		if (pools.echo as Array).has(id):
			no_echo = false
	check(no_echo, "đã đủ 4 Echo → không ra Lõi Triệu hồi Echo")


# --- [7] Máy trạng thái run ----------------------------------------------------------

func t_run_flow() -> void:
	print("[7] Máy trạng thái run (autoload)")
	_clear_endless_sections()
	var progress_before = sm.get_value("progress", "started", "<none>")
	erm.start_new_run(123)
	check(erm.is_active and erm.state == erm.RunState.SELECT_WEAPON, "run mới → SELECT_WEAPON, is_active")
	check(erm.stage == 1 and erm.round_index == 1 and erm.gold == 10, "GĐ 1-1, 10 Vàng khởi đầu")
	check(erm.weapon_choices.size() == 4, "GĐ 1: chọn 1 trong 4 vũ khí")
	check(int(erm.get_record().total_runs) == 1, "Kỷ lục: tổng số lượt chơi +1")
	check(erm.has_saved_run(), "Auto-Save ngay khi bắt đầu run")
	check(not erm.choose_weapon(&"Bow"), "vũ khí không hợp lệ bị từ chối")
	check(erm.choose_weapon(&"Gun"), "chọn Súng")
	check(erm.current_weapon == &"Gun" and erm.has_weapon(&"Gun") and int(erm.weapon_talents[&"Gun"]) == 0,
		"GĐ 1 tự cầm vũ khí vừa chọn, Thiên Phú 0/5")
	check(erm.state == erm.RunState.SELECT_AUGMENT and erm.augment_choices.size() == 3, "sang chọn 1/3 Lõi")
	var before: Array = erm.augment_choices.duplicate()
	check(erm.reroll_augment_choice(0), "Reroll miễn phí ô 1")
	check(not erm.reroll_augment_choice(0), "mỗi ô chỉ Reroll 1 lần")
	check(not erm.augment_choices.slice(1).has(erm.augment_choices[0]), "Lõi sau Reroll không trùng ô khác")
	# Chọn Lõi Vua Lãi Suất (+8 Vàng) để kiểm hiệu ứng tức thời.
	erm.augment_choices[1] = "interest_king"
	check(erm.choose_augment(1), "chốt Lõi")
	check(erm.has_augment("interest_king") and erm.gold == 18, "Vua Lãi Suất: +8 Vàng ngay (18)")
	check(erm.state == erm.RunState.SHOP, "sau khi chọn Lõi → bước chuẩn bị trận X-1")
	check(erm.start_combat() and erm.state == erm.RunState.COMBAT_WAVE, "vào trận 1-1 (COMBAT_WAVE)")
	erm.add_gold(3)  # vàng rơi khi hạ quái
	var res: Dictionary = erm.complete_round()
	check(int(res.reward) == 6 and int(res.interest) == 2 and erm.gold == 21 + 6 + 2,
		"thắng 1-1: +6 thưởng + 2 lãi (trên 21 Vàng) = 29")
	check(erm.round_index == 2 and erm.state == erm.RunState.SHOP and erm.shop_exp == 2,
		"sang 1-2, mở Shop, +2 EXP")
	check(erm.locked_shop_offers.size() == 5, "Shop roll 5 ô")
	for r in 3:
		erm.start_combat()
		erm.complete_round()
	check(erm.round_index == 5 and erm.is_boss_round(), "sau 1-4 → trận 1-5 là Boss")
	check(erm.start_combat() and erm.state == erm.RunState.BOSS_COMBAT, "vào phòng Boss (BOSS_COMBAT)")
	erm.on_player_died()
	check(erm.state == erm.RunState.REVIVE_PROMPT and erm.next_revive_cost() == 20, "hết máu → hộp Hồi sinh 20 Vàng")
	var g: int = erm.gold
	erm.player_hp = 1
	check(erm.revive() and erm.gold == g - 20 and erm.player_hp == erm.player_max_hp
		and erm.state == erm.RunState.BOSS_COMBAT, "Hồi sinh: -20 Vàng, đầy máu, quay lại đúng trận Boss")
	check(erm.next_revive_cost() == 40, "lần hồi sinh kế 40 Vàng")
	var bosses_before := int(erm.get_record().total_bosses_defeated)
	erm.complete_boss()
	check(erm.stage == 2 and erm.round_index == 1 and erm.bosses_defeated == 1, "hạ Boss → GĐ 2-1")
	check(int(erm.get_record().total_bosses_defeated) == bosses_before + 1, "Kỷ lục: Boss đã hạ +1")
	check(erm.state == erm.RunState.SELECT_WEAPON and erm.weapon_choices.size() == 3,
		"GĐ 2: chọn 1 trong 3 vũ khí còn lại")
	check(erm.choose_weapon(&"Sword") and erm.current_weapon == &"Gun", "GĐ 2 giữ vũ khí đang cầm (Súng)")
	check(sm.get_value("progress", "started", "<none>") == progress_before,
		"luồng run không ghi section progress")


# --- [8] Thao tác Shop / Kho --------------------------------------------------------

func t_shop_ops() -> void:
	print("[8] Thao tác Shop / Kho đồ")
	erm.augment_choices[0] = "berserker"  # Lõi không đổi giá Shop để kiểm giá chuẩn
	erm.choose_augment(0)
	erm.start_combat()
	erm.complete_round()
	check(erm.state == erm.RunState.SHOP, "ở Shop GĐ 2")
	erm.gold = 100
	var lv_before: int = erm.shop_level
	var exp_before: int = erm.shop_exp
	check(erm.buy_exp() and erm.gold == 96, "Mua EXP: -4 Vàng")
	check(erm.shop_level * 100 + erm.shop_exp > lv_before * 100 + exp_before, "Mua EXP: +4 EXP")
	erm.reroll_free_tokens = 1
	var g: int = erm.gold
	check(erm.reroll_shop() and erm.gold == g and erm.reroll_free_tokens == 0, "Làm mới dùng token miễn phí trước")
	check(erm.reroll_shop() and erm.gold == g - 2, "Làm mới tốn 2 Vàng")
	check(erm.toggle_shop_lock() and erm.shop_locked, "Khóa Shop")
	var locked: Array = erm.locked_shop_offers.duplicate(true)
	erm.start_combat()
	erm.complete_round()
	check(erm.locked_shop_offers == locked, "Shop khóa → giữ nguyên 5 ô sang trận kế")
	erm.toggle_shop_lock()
	erm.locked_shop_offers = [{"kind": "item", "id": "whetstone", "rarity": 0, "cost": 3, "sold": false},
		{"kind": "talent", "id": "Gun", "weapon": "Gun", "rarity": 0, "cost": 4, "sold": false},
		{"kind": "stat", "id": "stat_max_hp", "rarity": 3, "cost": 12, "sold": false}]
	g = erm.gold
	check(erm.buy_offer(0) and erm.gold == g - 3 and erm.bench_items.size() == 1, "mua Trang bị → Kho Dự Bị")
	check(not erm.buy_offer(0), "ô đã bán không mua lại được")
	check(erm.buy_offer(1) and int(erm.weapon_talents[&"Gun"]) == 1, "mua Thiên Phú Súng → 1/5")
	var hp_max: int = erm.player_max_hp
	check(erm.buy_offer(2) and erm.player_max_hp == hp_max + 75, "Thẻ Máu Vàng: +75 Max HP")
	check(erm.equip_from_bench(0, &"Sword") and (erm.weapon_items[&"Sword"] as Array).size() == 1,
		"lắp Đá Mài vào Kiếm miễn phí")
	check(erm.unequip_to_bench(&"Sword", 0) and erm.bench_items.size() == 1, "tháo về Kho Dự Bị")
	g = erm.gold
	check(erm.sell_bench_item(0) == 2 and erm.gold == g + 2, "bán Đá Mài (3 Vàng) → hoàn 2 Vàng")
	for i in 10:
		erm.bench_items.append(Rules.make_item("fire_ring" if i < 2 else "badge_endurance", 1 if i < 2 else 3))
	check(erm.bench_items.size() == 10, "Kho Dự Bị đầy 10 ô")
	check(not erm.add_item_to_bench("storm_eye"), "Kho đầy → không nhận Trang bị mới")
	check(erm.add_item_to_bench("fire_ring") and erm.bench_items.size() == 9,
		"Kho đầy vẫn nhận bản thứ 3 vì tự gộp ngay (còn 9 ô)")
	erm.bench_items.clear()


# --- [9] Save / Reload --------------------------------------------------------------

func t_save_reload() -> void:
	print("[9] Save / Reload qua SaveManager")
	erm.weapon_items[&"Sword"] = [Rules.make_item("phoenix_heart", 2)]
	erm.bench_items = [Rules.make_item("storm_eye")]
	erm.echo_slots = [{"echo_id": "guardian", "item": Rules.make_item("badge_endurance", 3)}]
	erm.ultimate_charge = 42.0
	erm.save_run()
	var snapshot: Dictionary = erm.to_save_dict()
	# Bản lưu chỉ gồm primitive / Array / Dictionary.
	check(_is_plain(snapshot), "endless_run chỉ chứa primitive / Array / Dictionary")
	# Đọc lại file thật trên đĩa (không qua bộ nhớ của SaveManager).
	var disk := ConfigFile.new()
	check(disk.load("user://save.cfg") == OK, "đọc được user://save.cfg")
	check(bool(disk.get_value("endless_run", "active", false)), "file có endless_run/active")
	var on_disk: Dictionary = disk.get_value("endless_run", "state", {})
	check(on_disk == snapshot, "dữ liệu run trên đĩa khớp to_save_dict()")
	# Manager mới (giả lập mở lại game) nạp lại.
	var fresh: Node = ManagerScript.new()
	check(fresh.from_save_dict(on_disk), "manager mới nạp bản lưu")
	check(fresh.stage == erm.stage and fresh.round_index == erm.round_index and fresh.gold == erm.gold
		and fresh.shop_level == erm.shop_level and fresh.shop_exp == erm.shop_exp,
		"khôi phục Stage / Round / Vàng / Cấp Shop")
	check(fresh.unlocked_weapons == erm.unlocked_weapons and fresh.current_weapon == erm.current_weapon
		and fresh.weapon_talents == erm.weapon_talents, "khôi phục Vũ khí, vũ khí đang cầm, Thiên Phú")
	check(int(fresh.weapon_items[&"Sword"][0].star) == 2 and String(fresh.bench_items[0].id) == "storm_eye"
		and int(fresh.echo_slots[0].item.star) == 3, "khôi phục Trang bị 1★–3★ (Vũ khí, Kho, Echo)")
	check(fresh.active_augments == erm.active_augments and is_equal_approx(fresh.ultimate_charge, 42.0)
		and fresh.player_max_hp == erm.player_max_hp and fresh.revives_used == erm.revives_used,
		"khôi phục Lõi, Nộ, Máu, số lần hồi sinh")
	fresh.free()
	# Thoát giữa trận → Resume về bước chuẩn bị trước trận đó.
	erm.start_combat()
	var mid: Dictionary = erm.to_save_dict()
	check(String(mid.state) == "SHOP" and int(mid.round) == erm.round_index,
		"lưu giữa trận → pha Resume là SHOP cùng trận (chuẩn bị trước trận)")
	var g_before: int = erm.gold
	erm.add_gold(50)  # vàng nhặt giữa trận không được Auto-Save
	erm.leave_run()
	check(not erm.is_active, "rời run → is_active = false (hook Story no-op)")
	var summary: Dictionary = erm.get_saved_run_summary()
	check(int(summary.stage) == erm.stage, "Menu đọc được GĐ của run đang lưu")
	check(erm.resume_run() and erm.is_active and erm.state == erm.RunState.SHOP and erm.gold == g_before,
		"Resume: vào lại SHOP trước trận, Vàng như lúc Auto-Save")
	# Bản lưu hỏng / sai phiên bản bị từ chối.
	var bad: Node = ManagerScript.new()
	check(not bad.from_save_dict({"version": 99, "state": "SHOP"}), "bản lưu sai phiên bản bị từ chối")
	check(not bad.from_save_dict({"version": 1, "state": "INACTIVE"}), "bản lưu trạng thái INACTIVE bị từ chối")
	bad.free()
	# Kết thúc run → ghi Kỷ lục, xóa endless_run.
	var st: int = erm.stage
	var out: Dictionary = erm.end_run()
	check(erm.state == erm.RunState.RUN_SUMMARY and not erm.is_active, "Kết thúc Run → RUN_SUMMARY")
	check(not erm.has_saved_run() and sm.get_value("endless_run", "state", null) == null, "xóa bản lưu run")
	var rec: Dictionary = erm.get_record()
	check(int(rec.best_stage) >= st and int(out.stage) == st, "Kỷ lục giữ Giai đoạn cao nhất")


func _is_plain(v: Variant) -> bool:
	match typeof(v):
		TYPE_NIL, TYPE_BOOL, TYPE_INT, TYPE_FLOAT, TYPE_STRING:
			return true
		TYPE_ARRAY:
			for x in v:
				if not _is_plain(x):
					return false
			return true
		TYPE_DICTIONARY:
			for k in v:
				if typeof(k) != TYPE_STRING or not _is_plain(v[k]):
					return false
			return true
	return false


# --- [10] Tách biệt Story -----------------------------------------------------------

func t_story_isolation() -> void:
	print("[10] Không đụng section Cốt truyện")
	var cfg: ConfigFile = sm.get("_cfg")
	for sec in ["progress", "progress_world"]:
		var now := {}
		if cfg.has_section(sec):
			for k in cfg.get_section_keys(sec):
				now[k] = cfg.get_value(sec, k)
		check(now == _backup[sec], "section \"%s\" giữ nguyên sau toàn bộ test" % sec)
	var src := FileAccess.get_file_as_string("res://autoload/endless_run_manager.gd")
	check(not src.contains("\"progress\"") and not src.contains("\"progress_world\""),
		"EndlessRunManager không tham chiếu section progress / progress_world")


var _arena_opened := false


## Chờ change_scene_to_file sang Đấu trường (đổi scene có hiệu lực ở khung sau).
func _await_arena() -> void:
	_arena_opened = false
	for i in 10:
		await process_frame
		if current_scene != null and current_scene.scene_file_path == "res://levels/endless/endless_arena.tscn":
			_arena_opened = true
			return


## Đóng Đấu trường (về Menu) và tắt cờ run như khi người chơi thoát ra.
func _close_arena() -> void:
	if current_scene != null and current_scene.scene_file_path == "res://levels/endless/endless_arena.tscn":
		current_scene.free()
	erm.leave_run()


# --- [11] Lối vào Menu chính ------------------------------------------------------------

func t_title_entry() -> void:
	print("[11] Menu chính: nút Chế độ Vô Tận + bảng vào chế độ")
	_clear_endless_sections()
	sm.set_value("endless_record", "best_stage", 3)
	sm.set_value("endless_record", "best_round", 4)
	sm.set_value("endless_record", "total_bosses_defeated", 2)
	sm.set_value("endless_record", "total_runs", 5)
	erm.leave_run()
	var title: Control = (load("res://ui/title/title_screen.tscn") as PackedScene).instantiate()
	root.add_child(title)
	for i in 3:
		await process_frame
	var overlay: Control = title.get_node_or_null("%EndlessEntryOverlay")
	var button: Button = title.menu.get_button(&"EndlessModeButton")
	check(button != null and button.text == "Chế độ Vô Tận", "Menu chính có nút Chế độ Vô Tận")
	check(overlay != null and not overlay.visible, "bảng Vô Tận ẩn khi mở Menu")
	if overlay == null or button == null:
		title.free()
		return
	button.pressed.emit()
	await process_frame
	check(overlay.visible, "bấm nút → mở bảng Vô Tận")
	check((overlay.get_node("%RecordStage") as Label).text == "Giai đoạn cao nhất: 3-4"
		and (overlay.get_node("%RecordBosses") as Label).text == "Số Boss đã hạ: 2"
		and (overlay.get_node("%RecordRuns") as Label).text == "Tổng số lượt chơi: 5",
		"hiển thị Kỷ lục cá nhân từ endless_record")
	check(not overlay.continue_button.visible, "chưa có run lưu → ẩn nút Tiếp tục run")
	check(overlay.new_run_button.has_focus(), "focus vào Bắt đầu run mới")
	overlay.new_run_button.pressed.emit()
	await _await_arena()
	check(erm.has_saved_run() and int(erm.get_record().total_runs) == 6, "Bắt đầu run mới → tạo run + lưu, lượt chơi 6")
	check(erm.is_active and _arena_opened, "Bắt đầu run mới → vào Đấu trường Endless")
	_close_arena()
	title.close_endless()
	title.open_endless()
	check(overlay.continue_button.visible and overlay.continue_button.text == "Tiếp tục run (GĐ 1-1)",
		"quay lại Menu: nút Tiếp tục run (GĐ 1-1) hiện ra")
	overlay.new_run_button.pressed.emit()
	await process_frame
	check(overlay.confirm_box.visible and int(erm.get_record().total_runs) == 6,
		"đang có run dở → hỏi xác nhận, chưa tạo run")
	var esc := InputEventAction.new()
	esc.action = &"ui_cancel"
	esc.pressed = true
	title._unhandled_input(esc)
	check(not overlay.confirm_box.visible and overlay.visible, "Esc đóng hộp xác nhận trước")
	overlay.new_run_button.pressed.emit()
	overlay.confirm_button.pressed.emit()
	await _await_arena()
	check(int(erm.get_record().total_runs) == 7 and not overlay.confirm_box.visible, "xác nhận → run mới (lượt 7)")
	_close_arena()
	erm.resume_run()
	erm.choose_weapon(&"Fan")
	erm.choose_augment(0)
	erm.start_combat()
	erm.complete_round()
	erm.leave_run()
	title.close_endless()
	title.open_endless()
	check(overlay.continue_button.text == "Tiếp tục run (GĐ 1-2)", "nhãn Tiếp tục theo run đang lưu (GĐ 1-2)")
	overlay.continue_button.pressed.emit()
	await _await_arena()
	check(erm.has_saved_run() and erm.round_index == 2 and erm.has_weapon(&"Fan") and _arena_opened,
		"Tiếp tục run nạp đúng bản lưu và vào Đấu trường")
	_close_arena()
	check(not title.get_tree().paused and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE,
		"không kẹt pause / chuột ở Menu")
	title._unhandled_input(esc)
	check(not overlay.visible and button.has_focus(), "Esc đóng bảng, focus về nút Chế độ Vô Tận")
	title.free()
	erm.leave_run()
