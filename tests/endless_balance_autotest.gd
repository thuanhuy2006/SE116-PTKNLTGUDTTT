extends SceneTree

## Kiểm tra file cân bằng Vô Tận (`data/endless/endless_balance.tres`):
## - File nạp được, tự kiểm tra không báo lỗi (tỉ lệ cộng đủ 100%, đủ dòng…).
## - Luật / đợt quái / Boss / chỉ số Foxy đọc số từ file (đổi file → luật đổi theo), không ghi cứng trong code.
## - Giai đoạn sau dòng cuối của bảng vẫn tăng tiếp; file hỏng thì kiểm tra báo lỗi.
## KHÔNG ghi cứng số cân bằng: mọi số so sánh đều lấy từ file.
## Chạy: godot --headless --fixed-fps 60 --path . --script res://tests/endless_balance_autotest.gd

const Rules := preload("res://data/endless/endless_rules.gd")
const BALANCE_PATH := "res://data/endless/endless_balance.tres"
const BRIDGE := "res://entities/endless/endless_boss_bridge.gd"
const DIRECTOR := "res://entities/endless/endless_wave_director.gd"
const MODIFIER := "res://entities/player_3d/endless_combat_modifier.gd"

var failures: Array[String] = []
var passes: int = 0
var main_bal: Resource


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
	main_bal = load(BALANCE_PATH) if ResourceLoader.exists(BALANCE_PATH) else null
	check(main_bal != null, "có file cân bằng %s" % BALANCE_PATH)
	if main_bal == null:
		_finish()
		return
	t_valid()
	t_rules_follow_file()
	t_stage_table()
	t_round_table()
	t_beyond_table()
	t_validate_catches()
	t_boss_tuning()
	Rules.use_balance(main_bal)
	_finish()


func t_valid() -> void:
	var problems: PackedStringArray = main_bal.validate()
	check(problems.is_empty(), "file cân bằng chính không có lỗi: %s" % ", ".join(problems))
	check(Rules.balance == main_bal, "luật Vô Tận đang dùng file cân bằng chính")
	check(Rules.START_GOLD == main_bal.start_gold and Rules.REROLL_COST == main_bal.reroll_cost,
		"số lõi trong luật = số trong file")


## Đổi một bản sao của file → luật, đợt quái, Boss, chỉ số Foxy đổi theo.
func t_rules_follow_file() -> void:
	var b: Resource = main_bal.duplicate(true)
	b.start_gold = main_bal.start_gold + 37
	b.reroll_cost = main_bal.reroll_cost + 3
	b.shop_odds[0] = PackedFloat64Array([0.5, 0.5, 0.0, 0.0])
	b.stat_cap_crit_rate = 0.5
	b.base_crit_dmg = main_bal.base_crit_dmg + 0.75
	b.ult_gain_basic = main_bal.ult_gain_basic + 2.0
	b.max_alive = main_bal.max_alive + 2
	b.heal_orb_boss = 0.5
	Rules.use_balance(b)
	check(Rules.balance == b, "use_balance đổi file đang dùng")
	check(Rules.START_GOLD == b.start_gold, "vàng khởi đầu theo file (%d)" % Rules.START_GOLD)
	check(Rules.REROLL_COST == b.reroll_cost, "giá đổi hàng theo file")
	check(is_equal_approx(float(Rules.shop_level_odds(1)[0]), 0.5), "tỉ lệ ra đồ cấp 1 theo file")
	check(is_equal_approx(float(Rules.STAT_CAPS.crit_rate), 0.5), "mức tối đa chí mạng theo file")
	check(is_equal_approx(Rules.HEAL_ORB_BOSS, 0.5), "cục hồi máu Boss theo file")
	var mod: Object = load(MODIFIER).new()
	check(is_equal_approx(float(mod.get("crit_dmg")), b.base_crit_dmg), "ST chí mạng gốc của Foxy theo file")
	check(is_equal_approx(Rules.ULT_GAIN_BASIC, b.ult_gain_basic), "Nộ mỗi đòn thường theo file")
	if mod is Node:
		mod.free()
	var dir: Node = load(DIRECTOR).new()
	check(int(dir.get("max_alive")) == b.max_alive, "số quái cùng lúc trên sân theo file")
	dir.free()
	Rules.use_balance(main_bal)
	check(Rules.START_GOLD == main_bal.start_gold, "trả lại file chính thì số về như cũ")


func t_stage_table() -> void:
	var rows: Array = main_bal.stages
	check(rows.size() >= 5, "bảng Giai đoạn có ít nhất 5 dòng (%d)" % rows.size())
	var Bridge = load(BRIDGE)
	for i in rows.size():
		var s := i + 1
		var r: Resource = rows[i]
		var ok: bool = is_equal_approx(Rules.enemy_dmg_mult(s), r.enemy_dmg) \
			and is_equal_approx(Rules.enemy_speed_mult(s), r.enemy_speed) \
			and is_equal_approx(Rules.enemy_hp_mult(s, 1), r.enemy_hp * main_bal.rounds[0].enemy_hp) \
			and Rules.round_reward(s) == r.round_reward and Rules.boss_reward(s) == r.boss_reward \
			and is_equal_approx(Bridge.boss_hp_mult(s), r.boss_hp) and is_equal_approx(Bridge.boss_dmg_mult(s), r.boss_dmg)
		check(ok, "Giai đoạn %d: luật đọc đúng dòng của bảng" % s)
	# đổi một ô trong bản sao → luật đổi theo
	var b: Resource = main_bal.duplicate(true)
	b.stages[1].enemy_hp = 7.0
	b.stages[1].round_reward = 42
	b.stages[1].extra_enemies = 0
	b.rounds[0].wave_size = b.wave_size_min + 1
	Rules.use_balance(b)
	check(is_equal_approx(Rules.enemy_hp_mult(2, 1), 7.0 * b.rounds[0].enemy_hp), "sửa máu × Giai đoạn 2 → quái đổi theo")
	check(Rules.round_reward(2) == 42, "sửa lương Giai đoạn 2 → lương đổi theo")
	check(Rules.wave_size(2, 1) == b.wave_size_min + 1, "sửa số quái trận 1 → đợt đổi theo")
	Rules.use_balance(main_bal)


func t_round_table() -> void:
	check(main_bal.rounds.size() == 5, "bảng trận có 5 dòng (trận 1–4 + Boss)")
	for i in main_bal.rounds.size():
		check(is_equal_approx(Rules.par_time_for(i + 1), main_bal.rounds[i].par_time), "thời gian chuẩn trận %d theo file" % (i + 1))
	# số tinh anh: bản sao có 2 tinh anh ở trận 2 → kế hoạch đợt có đúng 2 + thêm của Giai đoạn
	var b: Resource = main_bal.duplicate(true)
	b.rounds[1].elites = 2
	b.stages[0].extra_elites = 0
	b.rounds[1].small_ratio = 1.0
	Rules.use_balance(b)
	var dir: Node = load(DIRECTOR).new()
	dir.set("pool", load("res://data/endless/enemy_pool.tres"))
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var plan: Array = dir.build_wave_plan(1, 2, rng)
	var elites := 0
	var mediums := 0
	for e in plan:
		elites += 1 if int(e.get("tier", 0)) == 2 else 0
		mediums += 1 if int(e.get("tier", 0)) == 1 else 0
	check(elites == 2, "trận 2 có đúng số tinh anh trong file (%d)" % elites)
	check(mediums == 0, "tỉ lệ quái nhỏ 100% → không có quái vừa")
	check(plan.size() == Rules.wave_size(1, 2), "đợt có đúng số quái theo file")
	dir.free()
	Rules.use_balance(main_bal)


func t_beyond_table() -> void:
	var n: int = main_bal.stages.size()
	var last: Resource = main_bal.stages[n - 1]
	check(Rules.enemy_hp_mult(n + 1, 1) > Rules.enemy_hp_mult(n, 1), "sau bảng máu quái vẫn tăng")
	check(Rules.enemy_dmg_mult(n + 3) > Rules.enemy_dmg_mult(n), "sau bảng sát thương quái vẫn tăng")
	check(Rules.enemy_speed_mult(n + 30) <= main_bal.enemy_speed_cap + 0.0001, "tốc độ quái không vượt trần")
	check(Rules.boss_reward(n + 1) >= Rules.boss_reward(n), "sau bảng lương Boss không giảm")
	check(Rules.round_reward(n + 5) == last.round_reward, "sau bảng lương trận giữ như dòng cuối")
	check(is_equal_approx(Rules.enemy_hp_mult(n + 1, 1), last.enemy_hp * main_bal.enemy_hp_growth * main_bal.rounds[0].enemy_hp),
		"Giai đoạn sau bảng = dòng cuối × hệ số tăng")


func t_validate_catches() -> void:
	var b: Resource = main_bal.duplicate(true)
	b.shop_odds[2] = PackedFloat64Array([0.2, 0.2, 0.2, 0.2])
	check(not b.validate().is_empty(), "tỉ lệ ra đồ không đủ 100% → báo lỗi")
	b = main_bal.duplicate(true)
	b.offer_weight_item = 0.9
	check(not b.validate().is_empty(), "tỉ lệ loại mặt hàng không đủ 100% → báo lỗi")
	b = main_bal.duplicate(true)
	b.stages.clear()
	check(not b.validate().is_empty(), "bảng Giai đoạn rỗng → báo lỗi")
	b = main_bal.duplicate(true)
	b.rounds.resize(3)
	check(not b.validate().is_empty(), "bảng trận thiếu dòng → báo lỗi")


func t_boss_tuning() -> void:
	print("[Boss] hệ số máu từng Boss + quái kèm Boss đọc từ file")
	for k in [&"elderroot", &"pharaoh", &"mire", &"dragon"]:
		check(Rules.boss_hp_scale(k) == float(main_bal.boss_hp_scale(k)) and Rules.boss_hp_scale(k) > 0.0,
			"Boss %s: máu × %.2f (file)" % [k, Rules.boss_hp_scale(k)])
	check(Rules.boss_hp_scale(&"khong_co") == 1.0, "Boss không có trong file → × 1")
	check(Rules.BOSS_MINIONS_FROM_STAGE == int(main_bal.boss_minions_from_stage)
		and Rules.BOSS_MINION_CAP == int(main_bal.boss_minion_cap)
		and is_equal_approx(Rules.BOSS_MINION_INTERVAL, float(main_bal.boss_minion_interval)),
		"quái kèm Boss: từ GĐ %d, tối đa %d con, %.1f s / con" % [Rules.BOSS_MINIONS_FROM_STAGE, Rules.BOSS_MINION_CAP, Rules.BOSS_MINION_INTERVAL])
	var b: Resource = main_bal.duplicate(true)
	b.boss_hp_mire = 2.5
	b.boss_minion_cap = 9
	Rules.use_balance(b)
	check(Rules.boss_hp_scale(&"mire") == 2.5 and Rules.BOSS_MINION_CAP == 9, "đổi file → luật đổi theo")
	Rules.use_balance(main_bal)
	b = main_bal.duplicate(true)
	b.boss_hp_dragon = 0.0
	check(not b.validate().is_empty(), "hệ số máu Boss = 0 → báo lỗi")


func _finish() -> void:
	print("")
	print("KẾT QUẢ: %d PASS, %d FAIL" % [passes, failures.size()])
	for f in failures:
		print("  - ", f)
	quit(1 if failures.size() > 0 else 0)
