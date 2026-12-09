extends RefCounted

## Luật thuần của Chế độ Vô Tận (không phụ thuộc cây scene, dễ unit-test): kinh tế lợi tức,
## Cấp Shop & tỉ lệ phẩm chất, giá hồi sinh, hệ số sao và Tự hợp nhất Trang bị.
## Nguồn: GDD Endless (docs/superpowers/specs/2026-11-28-endless-mode-design.md) mục 4, 6, 8.4.
## Dùng: const Rules := preload("res://data/endless/endless_rules.gd"); Rules.compute_interest(37)

const WEAPONS: Array[StringName] = [&"Sword", &"Fan", &"Gun", &"Hammer"]

const RARITY_COMMON := 0
const RARITY_RARE := 1
const RARITY_EPIC := 2
const RARITY_LEGENDARY := 3
const RARITY_COSTS: Array[int] = [3, 5, 8, 12]

## Hệ số chỉ số & hiệu ứng theo sao: 1★ = 1.0x, 2★ = 1.8x, 3★ = 3.0x.
const STAR_MULTS: Array[float] = [1.0, 1.8, 3.0]
const MAX_STAR := 3

const START_GOLD := 10
const START_MAX_HP := 100
const INTEREST_STEP := 10
const INTEREST_CAP_DEFAULT := 50
const INTEREST_CAP_KING := 100

const SHOP_MAX_LEVEL := 6
## EXP cần để lên cấp kế ở Lv 1..5 (Lv 6 là tối đa).
const SHOP_EXP_TO_NEXT: Array[int] = [4, 8, 14, 22, 32]
## Tỉ lệ phẩm chất [Thường, Hiếm, Sử Thi, Huyền Thoại] theo Cấp Shop Lv 1..6.
const SHOP_ODDS: Array = [
	[0.75, 0.25, 0.00, 0.00],
	[0.55, 0.35, 0.10, 0.00],
	[0.40, 0.38, 0.20, 0.02],
	[0.25, 0.38, 0.27, 0.10],
	[0.15, 0.32, 0.35, 0.18],
	[0.10, 0.25, 0.37, 0.28],
]
const BUY_EXP_COST := 4
const BUY_EXP_COST_SCHOLAR := 2
const BUY_EXP_AMOUNT := 4
const EXP_PER_ROUND := 2
const EXP_PER_BOSS := 4
const REROLL_COST := 2
const SHOP_OFFER_COUNT := 5
## Tỉ lệ loại mặt hàng mỗi ô Shop: 40% Thẻ Chỉ số / 40% Trang bị / 20% Thiên Phú.
const OFFER_WEIGHT_STAT := 0.40
const OFFER_WEIGHT_ITEM := 0.40
const OFFER_WEIGHT_TALENT := 0.20

const BENCH_SIZE := 10
const WEAPON_SLOTS := 3
const MAX_ECHOES := 4
const MAX_TALENT := 5
const TALENT_COSTS: Array[int] = [4, 6, 8, 10, 14]

## Nền sát thương cho proc Trang bị / Lõi / Echo, độc lập với vũ khí đang cầm.
const BASE_PROC_ATK := 10.0

const AUGMENT_CHOICES := 3


static func star_mult(star: int) -> float:
	return STAR_MULTS[clampi(star, 1, MAX_STAR) - 1]


## Số bản 1★ tương đương một bản `star`★ (1, 3, 9).
static func star_copies(star: int) -> int:
	return int(pow(3, clampi(star, 1, MAX_STAR) - 1))


# --- Kinh tế ----------------------------------------------------------------

## Lợi tức: mỗi 10 Vàng đang giữ → +1 Vàng, tính tới trần `cap_gold` (mặc định 50 → tối đa +5).
## `locked` (Lõi Đòn Bẩy Tiền Nóng) → luôn 0.
static func compute_interest(gold: int, cap_gold: int = INTEREST_CAP_DEFAULT, locked: bool = false) -> int:
	if locked or gold <= 0 or cap_gold <= 0:
		return 0
	return int(floor(float(mini(gold, cap_gold)) / float(INTEREST_STEP)))


## Trần lợi tức theo danh sách Lõi đang có (Vua Lãi Suất → 100).
static func interest_cap_for(augments: Array) -> int:
	return INTEREST_CAP_KING if augments.has("interest_king") else INTEREST_CAP_DEFAULT


static func interest_locked_for(augments: Array) -> bool:
	return augments.has("hot_money")


## Thưởng qua trận thường X-1..X-4.
static func round_reward(stage: int) -> int:
	return 5 + stage


## Thưởng hạ Boss X-5.
static func boss_reward(stage: int) -> int:
	return 15 + stage * 3


## Giá hồi sinh lần thứ n + 1 (n = số lần đã hồi sinh): 20 → 40 → 70 → 110 → 160 Vàng.
## Công thức khớp dãy này là 20 + 5·n·(n + 3) (bước tăng 20, 30, 40, 50). Ticket / GDD ghi
## "20 + 10·n·(n + 1)" nhưng công thức đó cho 20 → 40 → 80 → 140 → 220, mâu thuẫn với dãy số đã
## chốt – giữ theo dãy số.
## Bảo Hiểm Sinh Mệnh: lần đầu miễn phí, các lần sau giảm 35% (làm tròn).
static func revive_cost(n: int, has_insurance: bool = false) -> int:
	var count := maxi(n, 0)
	var base := 20 + 5 * count * (count + 3)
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

## Bản sao tỉ lệ phẩm chất ở Cấp Shop `level` (kẹp 1..6).
static func shop_level_odds(level: int) -> Array:
	return (SHOP_ODDS[clampi(level, 1, SHOP_MAX_LEVEL) - 1] as Array).duplicate()


## EXP cần để lên cấp kế từ `level`; 0 khi đã Lv 6.
static func shop_exp_to_next(level: int) -> int:
	if level >= SHOP_MAX_LEVEL:
		return 0
	return SHOP_EXP_TO_NEXT[clampi(level, 1, SHOP_MAX_LEVEL - 1) - 1]


## Cộng EXP và lên cấp dây chuyền. Trả Vector2i(level, exp) mới; Lv 6 giữ exp = 0.
static func apply_shop_exp(level: int, exp_now: int, amount: int) -> Vector2i:
	var lv := clampi(level, 1, SHOP_MAX_LEVEL)
	var xp := maxi(exp_now, 0) + maxi(amount, 0)
	while lv < SHOP_MAX_LEVEL and xp >= shop_exp_to_next(lv):
		xp -= shop_exp_to_next(lv)
		lv += 1
	if lv >= SHOP_MAX_LEVEL:
		xp = 0
	return Vector2i(lv, xp)


## Rút phẩm chất theo bảng tỉ lệ của Cấp Shop `level`.
static func roll_rarity(level: int, rng: RandomNumberGenerator) -> int:
	var odds := shop_level_odds(level)
	var r := rng.randf()
	var acc := 0.0
	for i in odds.size():
		acc += float(odds[i])
		if r < acc:
			return i
	# Sai số làm tròn: lấy phẩm chất cao nhất có tỉ lệ > 0.
	for i in range(odds.size() - 1, -1, -1):
		if float(odds[i]) > 0.0:
			return i
	return RARITY_COMMON


# --- Trang bị & Tự hợp nhất --------------------------------------------------

static func make_item(id: String, star: int = 1) -> Dictionary:
	return {"id": id, "star": clampi(star, 1, MAX_STAR)}


## Tự hợp nhất trên các "kho" xếp theo ưu tiên giảm dần (Vũ khí đang cầm > Vũ khí khác > Echo > Kho
## Dự Bị). Mỗi kho là Array các Dictionary {id, star} (có thể chứa null cho ô trống). Khi có ≥ 3 bản
## cùng id và cùng sao (< 3★): giữ bản ở vị trí ưu tiên cao nhất và nâng +1★, bỏ 2 bản ở vị trí ưu
## tiên thấp nhất. Lặp tới khi hết cặp gộp (gộp dây chuyền 9 × 1★ → 1 × 3★).
## Sửa trực tiếp các mảng truyền vào (ô trống giữ null); trả danh sách sự kiện
## [{id, star, container, index}] với star là sao MỚI.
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
		# Gộp sao thấp trước để dây chuyền 1★ → 2★ → 3★ đi đúng thứ tự.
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


## Bỏ null khỏi kho dạng danh sách gọn (Kho Dự Bị / ô Vũ khí).
static func compact(arr: Array) -> Array:
	var out: Array = []
	for it in arr:
		if it != null:
			out.append(it)
	return out


## Đếm số bản cùng id + sao trong các kho.
static func count_copies(containers: Array, id: String, star: int) -> int:
	var n := 0
	for arr in containers:
		for it in arr:
			if it != null and String(it.get("id", "")) == id and int(it.get("star", 1)) == star:
				n += 1
	return n


# --- Rút Lõi Công Nghệ ----------------------------------------------------------

## Rút `count` Lõi không trùng cho đầu Giai đoạn `stage`.
## pools: {"standard": [...], "advanced": [... Lõi Đột biến], "echo": [... Lõi Triệu hồi Echo],
##         "infinite": [...]} (id String). `owned` = Lõi đã có; `exclude` = id không được ra (đang hiện
## ở các ô khác khi Reroll).
## - GĐ 1–4: Bể Tiêu Chuẩn chưa sở hữu.
## - GĐ 5+: Bể Nâng Cao (Đột biến chưa sở hữu + Triệu hồi Echo khi còn < 4 Echo). Riêng GĐ 5 khi
##   chưa có Echo nào: bảo đảm tối thiểu 2 Lõi Triệu hồi Echo.
## - Cạn bể: lấp ô thiếu bằng Lõi Tiêu Chuẩn chưa sở hữu, rồi Lõi Vô Tận (cộng dồn, được lặp lại).
static func draw_augment_choices(stage: int, pools: Dictionary, owned: Array, echo_count: int,
		rng: RandomNumberGenerator, count: int = AUGMENT_CHOICES, exclude: Array = []) -> Array[String]:
	var out: Array[String] = []
	var std_avail := _not_in(pools.get("standard", []), owned + exclude)
	if stage <= 4:
		_take_random(std_avail, out, count, rng)
	else:
		var echo_avail: Array = []
		if echo_count < MAX_ECHOES:
			echo_avail = _not_in(pools.get("echo", []), exclude)
		var mut_avail := _not_in(pools.get("advanced", []), owned + exclude)
		if stage == 5 and echo_count == 0 and exclude.is_empty():
			_take_random(echo_avail, out, mini(2, count), rng)
		var adv_rest: Array = _not_in(echo_avail + mut_avail, out)
		_take_random(adv_rest, out, count, rng)
		_take_random(_not_in(std_avail, out), out, count, rng)
	# Lõi Vô Tận: không trùng nếu còn đủ, hết thì được lặp lại (cộng dồn).
	var inf: Array = _not_in(pools.get("infinite", []), exclude)
	if inf.is_empty():
		inf = (pools.get("infinite", []) as Array).duplicate()
	_take_random(_not_in(inf, out), out, count, rng)
	var guard := 0
	while out.size() < count and not inf.is_empty() and guard < 16:
		guard += 1
		out.append(String(inf[rng.randi_range(0, inf.size() - 1)]))
	return out


static func _not_in(src: Array, blocked: Array) -> Array:
	var out: Array = []
	for x in src:
		if not blocked.has(x):
			out.append(x)
	return out


## Lấy ngẫu nhiên từ `src` (không lặp) vào `out` cho tới khi out đủ `target` phần tử.
static func _take_random(src: Array, out: Array[String], target: int, rng: RandomNumberGenerator) -> void:
	var pool := src.duplicate()
	while out.size() < target and not pool.is_empty():
		var i := rng.randi_range(0, pool.size() - 1)
		var id := String(pool[i])
		pool.remove_at(i)
		if not out.has(id):
			out.append(id)


# --- Đấu trường & đợt quái (TICKET-03) --------------------------------------------------

## Tối đa quái sống đồng thời trên sân (phần dư chờ ra tiếp khi có quái bị hạ).
const MAX_ALIVE := 7
const WAVE_ROUNDS := 4
## Cục Hồi Máu cuối trận: % Max HP (trận thường / Boss); Sinh Lực Dồi Dào nhân đôi + 5 Max HP vĩnh viễn.
const HEAL_ORB_ROUND := 0.30
const HEAL_ORB_BOSS := 0.50
const HEAL_ORB_AUTO_ATTRACT := 1.5


## Hệ số máu quái theo Giai đoạn S (≥ 1) và trận R (1..4): 1,28^(S-1) × (1 + 0,08 × (R-1)).
static func enemy_hp_mult(stage: int, round_no: int) -> float:
	return pow(1.28, maxi(stage, 1) - 1) * (1.0 + 0.08 * (clampi(round_no, 1, 5) - 1))


## Hệ số sát thương quái: 1,16^(S-1).
static func enemy_dmg_mult(stage: int) -> float:
	return pow(1.16, maxi(stage, 1) - 1)


## Hệ số tốc độ quái: 1 + 0,03 × (S-1), trần 1,35.
static func enemy_speed_mult(stage: int) -> float:
	return minf(1.0 + 0.03 * (maxi(stage, 1) - 1), 1.35)


## Vàng rơi khi hạ quái: nhỏ 1 (GĐ 3+: 2), trung / nặng 3, Tinh Anh 7.
static func enemy_gold(tier: int, stage: int) -> int:
	match tier:
		0:
			return 2 if stage >= 3 else 1
		1:
			return 3
		2:
			return 7
	return 1


## Số quái của trận X-R (6–14): X-1 nhẹ, X-2 hỗn hợp, X-3 bầy đông, X-4 Tinh Anh; tăng dần theo Giai đoạn.
static func wave_size(stage: int, round_no: int) -> int:
	var base: int = [6, 8, 11, 7][clampi(round_no, 1, WAVE_ROUNDS) - 1]
	return clampi(int(base) + mini(maxi(stage, 1) - 1, 3), 6, 14)
