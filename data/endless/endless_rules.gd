extends RefCounted

## Luật thuần của Chế độ Vô Tận (không phụ thuộc cây scene, dễ unit-test):
## kinh tế Chiến Tranh Tiền Tệ (lương + lợi tức + chuỗi thắng), Cấp Shop & tỉ lệ phẩm chất,
## giá hồi sinh (5 → 20 → 40 → 80), đồng hồ Cường Hóa La Hoàn, tự hợp nhất Trang bị và rút Lõi/Echo.
## Nguồn: docs/superpowers/specs/2026-12-06-endless-mode-redesign-design.md.

const WEAPONS: Array[StringName] = [&"Sword", &"Fan", &"Gun", &"Hammer"]

const RARITY_COMMON := 0
const RARITY_RARE := 1
const RARITY_EPIC := 2
const RARITY_LEGENDARY := 3

## Số ô cố định – giao diện vẽ theo các số này nên KHÔNG nằm trong file cân bằng.
const MAX_STAR := 3
const SHOP_MAX_LEVEL := 6
const BENCH_SIZE := 10
const WEAPON_SLOTS := 3
const MAX_ECHOES := 3
const MAX_SUB_ECHOES := 2
const MAX_TALENT := 5
const WAVE_ROUNDS := 4

# --- Số cân bằng: nạp từ file cân bằng (data/endless/endless_balance.tres) ---------------
# Giữ tên viết hoa như hằng số cũ để code khác không phải sửa. ĐỪNG sửa số ở đây – sửa trong file .tres.
const BALANCE_PATH := "res://data/endless/endless_balance.tres"
const BALANCE_SETTING := "endless/balance_file"

static var balance: Resource
static var RARITY_COSTS: Array[int] = []
static var STAR_MULTS: Array[float] = []
static var START_GOLD: int
static var START_MAX_HP: int
static var INTEREST_STEP: int
static var INTEREST_CAP_DEFAULT: int
static var INTEREST_CAP_KING: int
static var SHOP_EXP_TO_NEXT: Array[int] = []
## Tỉ lệ phẩm chất [Thường, Hiếm, Sử Thi, Huyền Thoại] theo Cấp Shop Lv 1..6.
static var SHOP_ODDS: Array = []
static var BUY_EXP_COST: int
static var BUY_EXP_COST_SCHOLAR: int
static var BUY_EXP_AMOUNT: int
static var EXP_PER_ROUND: int
static var EXP_PER_BOSS: int
static var REROLL_COST: int
static var SHOP_OFFER_COUNT: int
static var OFFER_WEIGHT_ITEM: float
static var OFFER_WEIGHT_STAT: float
static var OFFER_WEIGHT_TALENT: float
static var TALENT_COSTS: Array[int] = []
static var BASE_PROC_ATK: float
## Mức tối đa của các chỉ số lên nữa thì vô lí (tổng thẻ + đồ + Echo + Lõi). `passive_gain_pct` là phần CỘNG THÊM.
static var STAT_CAPS: Dictionary = {}
static var CRIT_OVERFLOW_TO_DMG: float
static var BASE_CRIT_DMG: float
static var LIFESTEAL_HEAL_PER_SEC: float
static var BASE_MAX_PASSIVE: int
static var ULT_GAIN_BASIC: float
static var ULT_GAIN_SKILL: float
static var ULT_GAIN_HURT: float
static var ARMOR_BLOCK: float
static var ECHO_TRANSFER_RATIO: float
static var AUGMENT_CHOICES: int
static var AUGMENT_MAX_STAGE: int
static var ECHO_MIN_STAGE: int
static var ECHO_MAX_STAGE: int
static var MAX_ALIVE: int
static var SUB_WAVE_SIZE: int
static var SUB_WAVE_PAUSE: float
static var TELEGRAPH_TIME: float
static var HEAL_ORB_ROUND: float
static var HEAL_ORB_BOSS: float
static var BOSS_MINIONS_FROM_STAGE: int
static var BOSS_MINION_CAP: int
static var BOSS_MINION_INTERVAL: float
static var AIR_BOSS_ENERGY_INTERVAL: float
static var HEAL_ORB_AUTO_ATTRACT: float
static var OVERTIME_STEP_SEC: float
static var OVERTIME_DMG_PER_TIER: float
static var OVERTIME_SPD_PER_TIER: float
static var OVERTIME_SPD_CAP: float


static func _static_init() -> void:
	use_balance(load(_balance_path()))


## File cân bằng đang chọn: tham số dòng lệnh `-- balance=res://…` > Project Setting `endless/balance_file` > file chính.
static func _balance_path() -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("balance="):
			var p := a.substr(8)
			if ResourceLoader.exists(p):
				return p
			push_warning("Vô Tận: không thấy file cân bằng %s – dùng file chính" % p)
	var setting := str(ProjectSettings.get_setting(BALANCE_SETTING, ""))
	if setting != "" and ResourceLoader.exists(setting):
		return setting
	return BALANCE_PATH


## Dùng file cân bằng `b` cho cả luật Vô Tận (test / bản thử). File hỏng thì cảnh báo, vẫn dùng.
static func use_balance(b: Resource) -> void:
	if b == null:
		push_error("Vô Tận: không nạp được file cân bằng")
		return
	for problem in b.validate():
		push_warning("File cân bằng Vô Tận: " + problem)
	balance = b
	RARITY_COSTS.assign(Array(b.rarity_costs))
	STAR_MULTS.assign(Array(b.star_mults))
	START_GOLD = b.start_gold
	START_MAX_HP = b.start_max_hp
	INTEREST_STEP = maxi(b.interest_step, 1)
	INTEREST_CAP_DEFAULT = b.interest_cap
	INTEREST_CAP_KING = b.interest_cap_king
	SHOP_EXP_TO_NEXT.assign(Array(b.shop_exp_to_next))
	SHOP_ODDS = []
	for row in b.shop_odds:
		SHOP_ODDS.append(Array(row))
	BUY_EXP_COST = b.buy_exp_cost
	BUY_EXP_COST_SCHOLAR = b.buy_exp_cost_scholar
	BUY_EXP_AMOUNT = b.buy_exp_amount
	EXP_PER_ROUND = b.exp_per_round
	EXP_PER_BOSS = b.exp_per_boss
	REROLL_COST = b.reroll_cost
	SHOP_OFFER_COUNT = b.shop_offer_count
	OFFER_WEIGHT_ITEM = b.offer_weight_item
	OFFER_WEIGHT_STAT = b.offer_weight_stat
	OFFER_WEIGHT_TALENT = b.offer_weight_talent
	TALENT_COSTS.assign(Array(b.talent_costs))
	BASE_PROC_ATK = b.base_proc_atk
	STAT_CAPS = {"crit_rate": b.stat_cap_crit_rate, "lifesteal_pct": b.stat_cap_lifesteal,
		"passive_gain_pct": b.stat_cap_passive_gain, "damage_reduction": b.stat_cap_damage_reduction}
	CRIT_OVERFLOW_TO_DMG = b.crit_overflow_to_dmg
	BASE_CRIT_DMG = b.base_crit_dmg
	LIFESTEAL_HEAL_PER_SEC = b.lifesteal_heal_per_sec
	BASE_MAX_PASSIVE = b.base_max_passive
	ULT_GAIN_BASIC = b.ult_gain_basic
	ULT_GAIN_SKILL = b.ult_gain_skill
	ULT_GAIN_HURT = b.ult_gain_hurt
	ARMOR_BLOCK = b.armor_block
	ECHO_TRANSFER_RATIO = b.echo_transfer_ratio
	AUGMENT_CHOICES = b.augment_choices
	AUGMENT_MAX_STAGE = b.augment_max_stage
	ECHO_MIN_STAGE = b.echo_min_stage
	ECHO_MAX_STAGE = b.echo_max_stage
	MAX_ALIVE = b.max_alive
	SUB_WAVE_SIZE = b.sub_wave_size
	SUB_WAVE_PAUSE = b.sub_wave_pause
	TELEGRAPH_TIME = b.telegraph_time
	HEAL_ORB_ROUND = b.heal_orb_round
	HEAL_ORB_BOSS = b.heal_orb_boss
	BOSS_MINIONS_FROM_STAGE = b.boss_minions_from_stage
	BOSS_MINION_CAP = b.boss_minion_cap
	BOSS_MINION_INTERVAL = b.boss_minion_interval
	AIR_BOSS_ENERGY_INTERVAL = b.air_boss_energy_interval
	HEAL_ORB_AUTO_ATTRACT = b.heal_orb_auto_attract
	OVERTIME_STEP_SEC = b.overtime_step_sec
	OVERTIME_DMG_PER_TIER = b.overtime_dmg_per_tier
	OVERTIME_SPD_PER_TIER = b.overtime_spd_per_tier
	OVERTIME_SPD_CAP = b.overtime_spd_cap


static func star_mult(star: int) -> float:
	return STAR_MULTS[clampi(star, 1, MAX_STAR) - 1]


## Số bản 1★ tương đương một bản `star`★ (1, 3, 9).
static func star_copies(star: int) -> int:
	return int(pow(3, clampi(star, 1, MAX_STAR) - 1))


# --- Kinh tế ----------------------------------------------------------------

## Lợi tức: mỗi 10 Vàng đang giữ → +1 Vàng, tính tới trần `cap_gold` (mặc định 50 → tối đa +5).
static func compute_interest(gold: int, cap_gold: int = -1, locked: bool = false) -> int:
	if cap_gold < 0:
		cap_gold = INTEREST_CAP_DEFAULT
	if locked or gold <= 0 or cap_gold <= 0:
		return 0
	return int(floor(float(mini(gold, cap_gold)) / float(INTEREST_STEP)))


static func interest_cap_for(augments: Array) -> int:
	return INTEREST_CAP_KING if augments.has("interest_king") else INTEREST_CAP_DEFAULT


static func interest_locked_for(augments: Array) -> bool:
	return augments.has("hot_money")


## Lương cơ bản trận thường X-1..X-4: cột "Lương trận" của bảng Giai đoạn (sau bảng giữ như dòng cuối).
static func round_reward(stage: int) -> int:
	return balance.stage_row(stage).round_reward


## Lương cơ bản hạ Boss X-5: cột "Lương Boss" (sau bảng cộng thêm mỗi Giai đoạn).
static func boss_reward(stage: int) -> int:
	return balance.stage_row(stage).boss_reward + balance.boss_reward_step * balance.stages_past_table(stage)


## Thưởng Chuỗi Thắng Nhanh (tính sau khi cộng chuỗi): +1 Vàng mỗi mốc đã đạt trong "Mốc chuỗi thắng".
static func streak_bonus(streak: int) -> int:
	var n := 0
	for at in balance.streak_bonus_at:
		if streak >= at:
			n += 1
	return n


## Giá hồi sinh lần thứ n + 1 (n = số lần đã hồi sinh): theo "Giá hồi sinh", sau phần tử cuối nhân "Giá hồi sinh tăng".
## Bảo Hiểm Sinh Mệnh: lần đầu miễn phí, các lần sau giảm theo file (làm tròn).
static func revive_cost(n: int, has_insurance: bool = false) -> int:
	var count := maxi(n, 0)
	var costs: PackedInt32Array = balance.revive_costs
	var last := costs.size() - 1
	var base := costs[mini(count, last)]
	if count > last:
		base = int(base * pow(balance.revive_growth, count - last))
	if not has_insurance:
		return base
	if count == 0:
		return 0
	return int(round(base * (1.0 - balance.revive_insurance_discount)))


## Giá bán: hoàn "Hoàn tiền khi bán" tổng giá gốc các bản 1★ đã gộp (làm tròn lên).
static func sell_price(cost: int, star: int) -> int:
	return int(ceil(cost * star_copies(star) * balance.sell_refund))


static func talent_cost(current_level: int) -> int:
	if current_level < 0 or current_level >= TALENT_COSTS.size():
		return -1
	return TALENT_COSTS[current_level]


# --- Cấp Shop ---------------------------------------------------------------

static func shop_level_odds(level: int) -> Array:
	return (SHOP_ODDS[clampi(level, 1, SHOP_MAX_LEVEL) - 1] as Array).duplicate()


static func shop_exp_to_next(level: int) -> int:
	if level >= SHOP_MAX_LEVEL:
		return 0
	return SHOP_EXP_TO_NEXT[clampi(level, 1, SHOP_MAX_LEVEL - 1) - 1]


static func apply_shop_exp(level: int, exp_now: int, amount: int) -> Vector2i:
	var lv := clampi(level, 1, SHOP_MAX_LEVEL)
	var xp := maxi(exp_now, 0) + maxi(amount, 0)
	while lv < SHOP_MAX_LEVEL and xp >= shop_exp_to_next(lv):
		xp -= shop_exp_to_next(lv)
		lv += 1
	if lv >= SHOP_MAX_LEVEL:
		xp = 0
	return Vector2i(lv, xp)


static func roll_rarity(level: int, rng: RandomNumberGenerator) -> int:
	var odds := shop_level_odds(level)
	var r := rng.randf()
	var acc := 0.0
	for i in odds.size():
		acc += float(odds[i])
		if r < acc:
			return i
	for i in range(odds.size() - 1, -1, -1):
		if float(odds[i]) > 0.0:
			return i
	return RARITY_COMMON


# --- Trang bị & Tự hợp nhất --------------------------------------------------

static func make_item(id: String, star: int = 1) -> Dictionary:
	return {"id": id, "star": clampi(star, 1, MAX_STAR)}


## Kiểm tra nội tại của món đồ có kích hoạt khi lắp lên `weapon` không.
## Món `"universal"` kích hoạt trên mọi vũ khí; món Tag vũ khí chỉ kích hoạt khi trùng Tag.
static func item_effect_active_for_weapon(tags: PackedStringArray, weapon: StringName) -> bool:
	if tags.is_empty():
		return true
	var w_tag := String(weapon).to_lower()
	for t in tags:
		var s := String(t).to_lower()
		if s == "universal" or (w_tag != "" and s == w_tag):
			return true
	return false


static func item_is_universal(tags: PackedStringArray) -> bool:
	if tags.is_empty():
		return true
	for t in tags:
		if String(t).to_lower() == "universal":
			return true
	return false


## Tự hợp nhất trên các kho xếp theo ưu tiên giảm dần (Vũ khí đang cầm > Vũ khí khác > Echo > Kho Dự Bị).
static func merge_items(containers: Array) -> Array:
	var events: Array = []
	var guard := 0
	while guard < 64:
		guard += 1
		var groups := {}
		var order: Array = []
		for ci in containers.size():
			var arr: Array = containers[ci]
			for ii in arr.size():
				var it = arr[ii]
				if it == null or not (it is Dictionary):
					continue
				var star := int(it.get("star", 1))
				if star >= MAX_STAR:
					continue
				var key := "%s|%d" % [String(it.get("id", "")), star]
				if not groups.has(key):
					groups[key] = []
					order.append(key)
				(groups[key] as Array).append(Vector2i(ci, ii))
		var pick := ""
		var pick_star := MAX_STAR + 1
		for key in order:
			if (groups[key] as Array).size() >= 3:
				var s := int(String(key).get_slice("|", 1))
				if s < pick_star:
					pick_star = s
					pick = key
		if pick == "":
			break
		var locs: Array = groups[pick]
		var keep: Vector2i = locs[0]
		var drops: Array = [locs[locs.size() - 1], locs[locs.size() - 2]]
		var kept_item: Dictionary = containers[keep.x][keep.y]
		kept_item["star"] = int(kept_item["star"]) + 1
		for d in drops:
			containers[d.x][d.y] = null
		events.append({"id": String(kept_item["id"]), "star": int(kept_item["star"]),
			"container": keep.x, "index": keep.y})
	return events


static func compact(arr: Array) -> Array:
	var out: Array = []
	for it in arr:
		if it != null:
			out.append(it)
	return out


static func count_copies(containers: Array, id: String, star: int) -> int:
	var n := 0
	for arr in containers:
		for it in arr:
			if it != null and String(it.get("id", "")) == id and int(it.get("star", 1)) == star:
				n += 1
	return n


# --- Rút Lõi (GĐ 1–3) & Rút Echo (GĐ 4–6) ----------------------------------------

static func draw_stage_augments(pool_ids: Array, owned: Array, rng: RandomNumberGenerator,
		count: int = AUGMENT_CHOICES, exclude: Array = [], reroll_avoid: String = "") -> Array[String]:
	return _draw_unique_from_pool(pool_ids, owned, rng, count, exclude, reroll_avoid)


static func draw_stage_echoes(pool_ids: Array, owned: Array, rng: RandomNumberGenerator,
		count: int = AUGMENT_CHOICES, exclude: Array = [], reroll_avoid: String = "") -> Array[String]:
	return _draw_unique_from_pool(pool_ids, owned, rng, count, exclude, reroll_avoid)


static func _draw_unique_from_pool(pool_ids: Array, owned: Array, rng: RandomNumberGenerator,
		count: int, exclude: Array, reroll_avoid: String) -> Array[String]:
	var out: Array[String] = []
	var blocked := owned + exclude
	if reroll_avoid != "":
		blocked.append(reroll_avoid)
	var avail := _not_in(pool_ids, blocked)
	_take_random(avail, out, count, rng)
	if out.size() < count and reroll_avoid != "":
		var fallback := _not_in(pool_ids, owned + exclude)
		_take_random(fallback, out, count, rng)
	return out


static func _not_in(src: Array, blocked: Array) -> Array:
	var out: Array = []
	for x in src:
		if not blocked.has(x):
			out.append(x)
	return out


static func _take_random(src: Array, out: Array[String], target: int, rng: RandomNumberGenerator) -> void:
	var pool := src.duplicate()
	while out.size() < target and not pool.is_empty():
		var i := rng.randi_range(0, pool.size() - 1)
		var id := String(pool[i])
		pool.remove_at(i)
		if not out.has(id):
			out.append(id)


# --- Đấu trường, Đợt Quái & Đồng Hồ Cường Hóa La Hoàn ----------------------------

static func par_time_for(round_no: int) -> float:
	return balance.round_row(round_no).par_time


static func compute_overtime_tier(elapsed: float, par_time: float) -> int:
	if elapsed <= par_time:
		return 0
	return 1 + int(floor((elapsed - par_time) / OVERTIME_STEP_SEC))


static func overtime_dmg_mult(tier: int) -> float:
	return 1.0 + OVERTIME_DMG_PER_TIER * float(maxi(tier, 0))


static func overtime_speed_mult(tier: int) -> float:
	return minf(1.0 + OVERTIME_SPD_PER_TIER * float(maxi(tier, 0)), OVERTIME_SPD_CAP)


static func enemy_hp_mult(stage: int, round_no: int) -> float:
	var past: int = balance.stages_past_table(maxi(stage, 1))
	return balance.stage_row(stage).enemy_hp * pow(balance.enemy_hp_growth, past) * balance.round_row(round_no).enemy_hp


static func enemy_dmg_mult(stage: int) -> float:
	return balance.stage_row(stage).enemy_dmg * pow(balance.enemy_dmg_growth, balance.stages_past_table(maxi(stage, 1)))


static func enemy_speed_mult(stage: int) -> float:
	var v: float = balance.stage_row(stage).enemy_speed + balance.enemy_speed_step * balance.stages_past_table(maxi(stage, 1))
	return minf(v, maxf(balance.enemy_speed_cap, balance.stage_row(stage).enemy_speed))


## Quái thường trong trận không rơi vàng lẻ (dồn thu nhập tập trung cuối trận kiểu Chiến Tranh Tiền Tệ).
static func enemy_gold(_tier: int, _stage: int) -> int:
	return 0


static func wave_size(stage: int, round_no: int) -> int:
	var base: int = balance.round_row(clampi(round_no, 1, WAVE_ROUNDS)).wave_size
	return clampi(base + balance.stage_row(stage).extra_enemies, balance.wave_size_min, balance.wave_size_max)


## Số tinh anh của trận: cột "Tinh anh" của bảng trận + "Thêm tinh anh" của Giai đoạn (chỉ khi trận có tinh anh).
static func wave_elites(stage: int, round_no: int) -> int:
	var base: int = balance.round_row(round_no).elites
	return base + balance.stage_row(stage).extra_elites if base > 0 else 0


## Tỉ lệ quái nhỏ của trận (phần còn lại là quái vừa).
static func wave_small_ratio(round_no: int) -> float:
	return balance.round_row(round_no).small_ratio


## Trận có chia đợt nhỏ không.
static func wave_has_sub_waves(round_no: int) -> bool:
	return balance.round_row(round_no).sub_waves


## Hệ số máu / sát thương Boss theo Giai đoạn (bảng Giai đoạn, sau bảng nhân tiếp).
static func boss_hp_mult(stage: int) -> float:
	return balance.stage_row(stage).boss_hp * pow(balance.boss_hp_growth, balance.stages_past_table(maxi(stage, 1)))


## Hệ số máu riêng từng Boss (file cân bằng, nhóm Boss).
static func boss_hp_scale(kind: StringName) -> float:
	return float(balance.boss_hp_scale(kind))


## Giai đoạn này trận Boss có quái thường đánh kèm không.
static func boss_has_minions(stage: int) -> bool:
	return stage >= BOSS_MINIONS_FROM_STAGE and BOSS_MINION_CAP > 0


static func boss_dmg_mult(stage: int) -> float:
	return balance.stage_row(stage).boss_dmg * pow(balance.boss_dmg_growth, balance.stages_past_table(maxi(stage, 1)))