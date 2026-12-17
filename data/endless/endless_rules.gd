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
const RARITY_COSTS: Array[int] = [3, 5, 8, 12]

## Hệ số chỉ số & hiệu ứng theo sao: 1★ = 1.0x, 2★ = 1.8x, 3★ = 3.0x.
const STAR_MULTS: Array[float] = [1.0, 1.8, 3.0]
const MAX_STAR := 3

const START_GOLD := 8
const START_MAX_HP := 100
const INTEREST_STEP := 10
const INTEREST_CAP_DEFAULT := 50
const INTEREST_CAP_KING := 100

const SHOP_MAX_LEVEL := 6
## EXP cần để lên cấp kế ở Lv 1..5 (Lv 6 là tối đa).
const SHOP_EXP_TO_NEXT: Array[int] = [4, 8, 16, 28, 44]
## Tỉ lệ phẩm chất [Thường, Hiếm, Sử Thi, Huyền Thoại] theo Cấp Shop Lv 1..6.
const SHOP_ODDS: Array = [
	[0.80, 0.20, 0.00, 0.00],
	[0.60, 0.35, 0.05, 0.00],
	[0.42, 0.40, 0.16, 0.02],
	[0.25, 0.40, 0.27, 0.08],
	[0.15, 0.30, 0.37, 0.18],
	[0.08, 0.22, 0.40, 0.30],
]
const BUY_EXP_COST := 4
const BUY_EXP_COST_SCHOLAR := 2
const BUY_EXP_AMOUNT := 4
const EXP_PER_ROUND := 2
const EXP_PER_BOSS := 4
const REROLL_COST := 2
const SHOP_OFFER_COUNT := 5
## Tỉ lệ loại mặt hàng mỗi ô Shop: 50% Trang bị / 30% Thẻ Chỉ số / 20% Thiên Phú.
const OFFER_WEIGHT_ITEM := 0.50
const OFFER_WEIGHT_STAT := 0.30
const OFFER_WEIGHT_TALENT := 0.20

const BENCH_SIZE := 10
const WEAPON_SLOTS := 3
const MAX_ECHOES := 3
const MAX_SUB_ECHOES := 2
const MAX_TALENT := 5
const TALENT_COSTS: Array[int] = [4, 6, 8, 10, 14]

## Nền sát thương cho proc Trang bị / Lõi / Echo, độc lập với vũ khí đang cầm.
const BASE_PROC_ATK := 10.0
## Mức tối đa của các chỉ số lên nữa thì vô lí (tổng mọi nguồn: thẻ + đồ + Echo + Lõi). Máu, sát thương, ST chí mạng
## không giới hạn vì quái cũng mạnh lên mãi. `passive_gain_pct` là phần CỘNG THÊM: +100% → hồi năng lượng 200%.
const STAT_CAPS := {"crit_rate": 1.0, "lifesteal_pct": 0.25, "passive_gain_pct": 1.0, "damage_reduction": 0.60}
## Phần chí mạng vượt 100% đổi thành ST chí mạng theo hệ số này.
const CRIT_OVERFLOW_TO_DMG := 0.5

const AUGMENT_CHOICES := 3
const AUGMENT_MAX_STAGE := 3
const ECHO_MIN_STAGE := 4
const ECHO_MAX_STAGE := 6


static func star_mult(star: int) -> float:
	return STAR_MULTS[clampi(star, 1, MAX_STAR) - 1]


## Số bản 1★ tương đương một bản `star`★ (1, 3, 9).
static func star_copies(star: int) -> int:
	return int(pow(3, clampi(star, 1, MAX_STAR) - 1))


# --- Kinh tế ----------------------------------------------------------------

## Lợi tức: mỗi 10 Vàng đang giữ → +1 Vàng, tính tới trần `cap_gold` (mặc định 50 → tối đa +5).
static func compute_interest(gold: int, cap_gold: int = INTEREST_CAP_DEFAULT, locked: bool = false) -> int:
	if locked or gold <= 0 or cap_gold <= 0:
		return 0
	return int(floor(float(mini(gold, cap_gold)) / float(INTEREST_STEP)))


static func interest_cap_for(augments: Array) -> int:
	return INTEREST_CAP_KING if augments.has("interest_king") else INTEREST_CAP_DEFAULT


static func interest_locked_for(augments: Array) -> bool:
	return augments.has("hot_money")


## Lương cơ bản qua trận thường X-1..X-4: 5 + floor((Stage - 1)/2), trần 9.
static func round_reward(stage: int) -> int:
	return mini(5 + int((maxi(stage, 1) - 1) / 2), 9)


## Lương cơ bản hạ Boss X-5: 10 + Stage × 2.
static func boss_reward(stage: int) -> int:
	return 10 + maxi(stage, 1) * 2


## Thưởng Chuỗi Thắng Nhanh (tính sau khi cộng chuỗi): 0..1→0, 2..3→1, 4..5→2, 6+→3.
static func streak_bonus(streak: int) -> int:
	if streak >= 6:
		return 3
	if streak >= 4:
		return 2
	if streak >= 2:
		return 1
	return 0


## Giá hồi sinh lần thứ n + 1 (n = số lần đã hồi sinh): 5 → 20 → 40 → 80 → 160...
## Bảo Hiểm Sinh Mệnh: lần đầu miễn phí, các lần sau giảm 35% (làm tròn).
static func revive_cost(n: int, has_insurance: bool = false) -> int:
	var count := maxi(n, 0)
	var base := 5
	if count == 1:
		base = 20
	elif count == 2:
		base = 40
	elif count >= 3:
		base = 80 * int(pow(2, count - 3))
	if not has_insurance:
		return base
	if count == 0:
		return 0
	return int(round(base * 0.65))


## Giá bán: hoàn 50% tổng giá gốc các bản 1★ đã gộp (làm tròn lên).
static func sell_price(cost: int, star: int) -> int:
	return int(ceil(cost * star_copies(star) * 0.5))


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

const MAX_ALIVE := 7
const WAVE_ROUNDS := 4
## Cục Hồi Máu cuối trận: 10% trận thường, 25% Boss.
const HEAL_ORB_ROUND := 0.10
const HEAL_ORB_BOSS := 0.25
const HEAL_ORB_AUTO_ATTRACT := 1.5

const PAR_TIME_EARLY := 45.0
const PAR_TIME_LATE := 55.0
const PAR_TIME_BOSS := 90.0
const OVERTIME_STEP_SEC := 15.0
const OVERTIME_DMG_PER_TIER := 0.25
const OVERTIME_SPD_PER_TIER := 0.12
const OVERTIME_SPD_CAP := 1.60


static func par_time_for(round_no: int) -> float:
	if round_no >= 5:
		return PAR_TIME_BOSS
	if round_no >= 3:
		return PAR_TIME_LATE
	return PAR_TIME_EARLY


static func compute_overtime_tier(elapsed: float, par_time: float) -> int:
	if elapsed <= par_time:
		return 0
	return 1 + int(floor((elapsed - par_time) / OVERTIME_STEP_SEC))


static func overtime_dmg_mult(tier: int) -> float:
	return 1.0 + OVERTIME_DMG_PER_TIER * float(maxi(tier, 0))


static func overtime_speed_mult(tier: int) -> float:
	return minf(1.0 + OVERTIME_SPD_PER_TIER * float(maxi(tier, 0)), OVERTIME_SPD_CAP)


static func enemy_hp_mult(stage: int, round_no: int) -> float:
	return pow(1.28, maxi(stage, 1) - 1) * (1.0 + 0.08 * (clampi(round_no, 1, 5) - 1))


static func enemy_dmg_mult(stage: int) -> float:
	return pow(1.16, maxi(stage, 1) - 1)


static func enemy_speed_mult(stage: int) -> float:
	return minf(1.0 + 0.03 * (maxi(stage, 1) - 1), 1.35)


## Quái thường trong trận không rơi vàng lẻ (dồn thu nhập tập trung cuối trận kiểu Chiến Tranh Tiền Tệ).
static func enemy_gold(_tier: int, _stage: int) -> int:
	return 0


static func wave_size(stage: int, round_no: int) -> int:
	var base: int = [6, 8, 11, 7][clampi(round_no, 1, WAVE_ROUNDS) - 1]
	return clampi(int(base) + mini(maxi(stage, 1) - 1, 3), 6, 14)
