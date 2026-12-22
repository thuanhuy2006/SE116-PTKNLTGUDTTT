@tool
class_name EndlessBalance
extends Resource

## File cân bằng Chế độ Vô Tận – MỌI số chỉnh được của luật Vô Tận nằm ở đây (mở bằng Inspector).
## Luật (`endless_rules.gd`) nạp file này lúc khởi động; sửa số ở đây, KHÔNG sửa code.
## File chính: res://data/endless/endless_balance.tres. Muốn thử bản khác: nhân bản file rồi chạy game với
## `-- balance=res://…/ban_thu.tres` (hoặc đặt Project Setting `endless/balance_file`).
## Số ô (túi đồ 10, 3 ô vũ khí, 3 Echo, 5 thiên phú, 3 sao, 6 cấp cửa hàng) không nằm ở đây – giao diện vẽ theo chúng.
## Trang bị / thẻ chỉ số / thiên phú / Echo / Lõi / bể quái: mỗi thứ là file .tres riêng trong data/endless/.

## Nạp bằng preload (không dựa class_name) để test chạy bằng --script ổn định.
const StageRow := preload("res://data/endless/endless_stage_row.gd")
const RoundRow := preload("res://data/endless/endless_round_row.gd")

const RARITY_COUNT := 4
const SHOP_LEVELS := 6
const ROUND_COUNT := 5

@export_group("Kinh tế")
## Vàng lúc bắt đầu lượt chơi.
@export var start_gold: int = 8
## Máu tối đa gốc của Foxy trong Vô Tận.
@export var start_max_hp: int = 100
## Cứ mỗi bấy nhiêu Vàng đang giữ thì được 1 Vàng lãi cuối trận.
@export var interest_step: int = 10
## Lãi chỉ tính trên tối đa bấy nhiêu Vàng.
@export var interest_cap: int = 50
## Như trên, khi có Lõi "Vua Lãi Suất".
@export var interest_cap_king: int = 100
## Mốc chuỗi thắng nhanh: đạt mỗi mốc được thêm 1 Vàng (vd [2, 4, 6] → chuỗi 4 được 2 Vàng).
@export var streak_bonus_at: PackedInt32Array = PackedInt32Array([2, 4, 6])
## Giá hồi sinh lần 1, 2, 3…; sau phần tử cuối thì nhân "Giá hồi sinh tăng" mỗi lần.
@export var revive_costs: PackedInt32Array = PackedInt32Array([5, 20, 40, 80])
@export var revive_growth: float = 2.0
## Lõi "Bảo Hiểm Sinh Mệnh": lần đầu miễn phí, các lần sau giảm tỉ lệ này.
@export_range(0.0, 1.0, 0.01) var revive_insurance_discount: float = 0.35
## Bán đồ hoàn lại tỉ lệ này của tổng giá các bản 1★ đã gộp (làm tròn lên).
@export_range(0.0, 1.0, 0.01) var sell_refund: float = 0.5

@export_group("Cửa hàng")
## Giá mỗi món theo độ hiếm [Thường, Hiếm, Sử Thi, Huyền Thoại].
@export var rarity_costs: PackedInt32Array = PackedInt32Array([3, 5, 8, 12])
## Hệ số chỉ số / hiệu ứng theo sao [1★, 2★, 3★].
@export var star_mults: PackedFloat64Array = PackedFloat64Array([1.0, 1.8, 3.0])
## EXP cần để lên cấp cửa hàng kế tiếp, ở cấp 1 → 5.
@export var shop_exp_to_next: PackedInt32Array = PackedInt32Array([4, 8, 16, 28, 44])
## Tỉ lệ ra đồ [Thường, Hiếm, Sử Thi, Huyền Thoại] ở cấp cửa hàng 1 → 6 (mỗi dòng cộng đủ 1).
@export var shop_odds: Array[PackedFloat64Array] = [
	PackedFloat64Array([0.80, 0.20, 0.00, 0.00]),
	PackedFloat64Array([0.60, 0.35, 0.05, 0.00]),
	PackedFloat64Array([0.42, 0.40, 0.16, 0.02]),
	PackedFloat64Array([0.25, 0.40, 0.27, 0.08]),
	PackedFloat64Array([0.15, 0.30, 0.37, 0.18]),
	PackedFloat64Array([0.08, 0.22, 0.40, 0.30]),
]
## Giá mua EXP cửa hàng (Vàng) và số EXP mỗi lần mua.
@export var buy_exp_cost: int = 4
## Giá mua EXP khi có Lõi "Học Giả".
@export var buy_exp_cost_scholar: int = 2
@export var buy_exp_amount: int = 4
## EXP cửa hàng tự nhận sau mỗi trận thường / trận Boss.
@export var exp_per_round: int = 2
@export var exp_per_boss: int = 4
## Giá đổi hàng.
@export var reroll_cost: int = 2
## Số ô hàng mỗi lần mở / đổi cửa hàng.
@export var shop_offer_count: int = 5
## Tỉ lệ loại hàng mỗi ô: Trang bị / Thẻ chỉ số / Thiên phú (cộng đủ 1).
@export_range(0.0, 1.0, 0.01) var offer_weight_item: float = 0.50
@export_range(0.0, 1.0, 0.01) var offer_weight_stat: float = 0.30
@export_range(0.0, 1.0, 0.01) var offer_weight_talent: float = 0.20
## Giá nâng Thiên phú vũ khí lên cấp 1 → 5.
@export var talent_costs: PackedInt32Array = PackedInt32Array([4, 6, 8, 10, 14])

@export_group("Chỉ số Foxy")
## Mức tối đa (tổng thẻ + đồ + Echo + Lõi). Chí mạng 1 = 100%.
@export_range(0.0, 2.0, 0.01) var stat_cap_crit_rate: float = 1.0
## Hút máu tối đa (0,25 = 25%).
@export_range(0.0, 1.0, 0.01) var stat_cap_lifesteal: float = 0.25
## Phần Hồi năng lượng CỘNG THÊM tối đa (1 = +100% → 200%).
@export_range(0.0, 5.0, 0.05) var stat_cap_passive_gain: float = 1.0
## Giảm sát thương nhận tối đa (0,6 = 60%).
@export_range(0.0, 0.95, 0.01) var stat_cap_damage_reduction: float = 0.60
## Phần chí mạng vượt mức tối đa đổi thành ST chí mạng theo hệ số này.
@export var crit_overflow_to_dmg: float = 0.5
## ST chí mạng gốc (1,5 = 150%).
@export var base_crit_dmg: float = 1.5
## Hút máu hồi tối đa bấy nhiêu phần máu tối đa mỗi giây.
@export var lifesteal_heal_per_sec: float = 0.10
## Năng lượng tối đa gốc.
@export var base_max_passive: int = 20
## Nộ nhận được mỗi đòn thường / đòn kỹ năng trúng / mỗi lần bị đánh.
@export var ult_gain_basic: float = 4.0
@export var ult_gain_skill: float = 10.0
@export var ult_gain_hurt: float = 6.0
## Nền sát thương cho hiệu ứng của Trang bị / Lõi / Echo (không theo vũ khí đang cầm).
@export var base_proc_atk: float = 10.0
## Quái có giáp chặn tỉ lệ này sát thương (xuyên giáp gỡ bớt).
@export_range(0.0, 0.95, 0.01) var armor_block: float = 0.7
## Echo nhận tỉ lệ này chỉ số của Foxy.
@export_range(0.0, 2.0, 0.05) var echo_transfer_ratio: float = 0.5

@export_group("Lịch Lõi / Echo")
## Số lựa chọn mỗi lần chọn Lõi / Echo.
@export var augment_choices: int = 3
## Chọn Lõi đến hết Giai đoạn này.
@export var augment_max_stage: int = 3
## Chọn Echo từ Giai đoạn … đến Giai đoạn …
@export var echo_min_stage: int = 4
@export var echo_max_stage: int = 6

@export_group("Trận đấu")
## Số quái tối đa cùng lúc trên sân.
@export var max_alive: int = 7
## Số quái mỗi trận không ít hơn / không nhiều hơn.
@export var wave_size_min: int = 6
@export var wave_size_max: int = 14
## Trận có chia đợt nhỏ: mỗi đợt bấy nhiêu quái, nghỉ bấy nhiêu giây giữa các đợt.
@export var sub_wave_size: int = 4
@export var sub_wave_pause: float = 1.5
## Vòng báo trước chỗ quái ra (giây).
@export var telegraph_time: float = 0.8
## Cục hồi máu cuối trận thường / trận Boss (phần máu tối đa).
@export_range(0.0, 1.0, 0.01) var heal_orb_round: float = 0.10
@export_range(0.0, 1.0, 0.01) var heal_orb_boss: float = 0.25
## Cục hồi máu tự bay về Foxy sau bấy nhiêu giây.
@export var heal_orb_auto_attract: float = 1.5

@export_group("Boss")
## Máu Boss gốc trong Vô Tận = máu của Boss ở màn cốt truyện × hệ số này (rồi × hệ số Giai đoạn).
## Mặc định cho 4 Boss xấp xỉ nhau ở cùng Giai đoạn: Elderroot 900, Pharaoh 500 + 750, Vua Đầm Lầy 1500 × 0,7,
## Hỏa Long (1000 + 1500) × 0,45.
@export_range(0.05, 5.0, 0.01) var boss_hp_elderroot: float = 1.0
@export_range(0.05, 5.0, 0.01) var boss_hp_pharaoh: float = 1.0
@export_range(0.05, 5.0, 0.01) var boss_hp_mire: float = 0.7
@export_range(0.05, 5.0, 0.01) var boss_hp_dragon: float = 0.45
## Từ Giai đoạn này, trận Boss có thêm quái thường đánh kèm (Giai đoạn 1–4 Boss đánh một mình).
@export var boss_minions_from_stage: int = 5
## Số quái kèm sống cùng lúc tối đa, và cứ bấy nhiêu giây thêm 1 con (khi chưa đủ).
@export var boss_minion_cap: int = 3
@export var boss_minion_interval: float = 6.0
## Hỏa Long đang bay: cứ bấy nhiêu giây Foxy tự hồi 1 năng lượng (để vũ khí cận chiến luôn còn chiêu E).
@export var air_boss_energy_interval: float = 1.5

@export_group("Boss – vũ khí nào cũng đánh được")
## Vua Đầm Lầy bơi quanh bè: khoảng cách tới giữa bè (mép bè 9 m; cốt truyện 21), lượn sang hai bên bấy nhiêu mét
## (cốt truyện 9), bơi bấy nhiêu giây rồi trèo lên (cốt truyện 15), hệ số sát thương nhận khi thân dưới nước (cốt truyện 0,5).
@export var mire_swim_dist: float = 11.2
@export var mire_swim_side: float = 5.0
@export var mire_swim_time: float = 9.0
@export_range(0.1, 1.0, 0.05) var mire_swim_mult: float = 0.8
## Hỏa Long pha bay: táp xong là đà sát đất bấy nhiêu giây (cốt truyện 0); tỉ lệ phun lửa sau một cú táp.
@export var dragon_air_rest: float = 4.0
@export_range(0.0, 1.0, 0.05) var dragon_air_fire_chance: float = 0.35
## Hỏa Long sắp thổi gió thì đá tự trồi lên cho nấp (cốt truyện: chỉ Búa dựng được đá).
@export var dragon_wind_rocks: bool = true
## Hỏa Long tự nổ ở 10% máu: phần máu tối đa mất khi đứng trong vòng 7 m / đã chạy ra ngoài. Nấp sau đá thì không mất
## (cốt truyện: trong vòng chết ngay, ngoài vòng còn 1 máu).
@export_range(0.0, 1.0, 0.05) var dragon_blast_near: float = 0.6
@export_range(0.0, 1.0, 0.05) var dragon_blast_far: float = 0.25

@export_group("Đồng hồ (quá giờ)")
## Quá thời gian chuẩn của trận: cứ mỗi bấy nhiêu giây quái lên 1 bậc.
@export var overtime_step_sec: float = 15.0
## Mỗi bậc: sát thương quái +, tốc độ quái + (tốc độ không quá trần).
@export var overtime_dmg_per_tier: float = 0.25
@export var overtime_spd_per_tier: float = 0.12
@export var overtime_spd_cap: float = 1.60

@export_group("Từng trận")
## 5 dòng: trận 1, 2, 3, 4, trận Boss.
@export var rounds: Array[RoundRow] = []

@export_group("Từng Giai đoạn")
## Dòng 1 = Giai đoạn 1. Giai đoạn sau dòng cuối: dùng dòng cuối + các hệ số "Sau bảng".
@export var stages: Array[StageRow] = []

@export_group("Sau bảng Giai đoạn")
## Mỗi Giai đoạn sau dòng cuối: máu / sát thương quái nhân thêm…
@export var enemy_hp_growth: float = 1.28
@export var enemy_dmg_growth: float = 1.16
## …tốc độ quái cộng thêm, không quá trần.
@export var enemy_speed_step: float = 0.03
@export var enemy_speed_cap: float = 1.35
## …máu / sát thương Boss nhân thêm.
@export var boss_hp_growth: float = 1.30
@export var boss_dmg_growth: float = 1.16
## …lương Boss cộng thêm (lương trận thường, thêm quái, thêm tinh anh giữ như dòng cuối).
@export var boss_reward_step: int = 2


## Kiểm tra file; trả về danh sách lỗi (rỗng = ổn). Luật in cảnh báo khi nạp, test kiểm file chính.
## Hệ số máu Boss theo loại (Boss không có trong file → 1).
func boss_hp_scale(kind: StringName) -> float:
	match kind:
		&"elderroot":
			return boss_hp_elderroot
		&"pharaoh":
			return boss_hp_pharaoh
		&"mire":
			return boss_hp_mire
		&"dragon":
			return boss_hp_dragon
	return 1.0


func validate() -> PackedStringArray:
	var out := PackedStringArray()
	for k in [&"elderroot", &"pharaoh", &"mire", &"dragon"]:
		if boss_hp_scale(k) <= 0.0:
			out.append("Hệ số máu Boss %s phải lớn hơn 0" % k)
	if air_boss_energy_interval <= 0.0:
		out.append("Hồi năng lượng lúc Hỏa Long bay phải lớn hơn 0 giây")
	if mire_swim_dist < 10.0 or mire_swim_time <= 0.0 or mire_swim_mult <= 0.0:
		out.append("Vua Đầm Lầy: bơi cách giữa bè ≥ 10 m (gần hơn là lấn vào bè), thời gian bơi và hệ số sát thương > 0")
	if dragon_blast_far < 0.0 or dragon_blast_near < dragon_blast_far or dragon_blast_near > 1.0:
		out.append("Hỏa Long tự nổ: 0 ≤ chạy kịp ≤ đứng gần ≤ 1")
	if dragon_air_rest < 0.0:
		out.append("Hỏa Long: thời gian là đà phải ≥ 0")
	if boss_minion_cap < 0 or boss_minion_interval <= 0.0:
		out.append("Quái kèm Boss: số con ≥ 0, nhịp ra quái > 0 giây")
	if shop_odds.size() != SHOP_LEVELS:
		out.append("Tỉ lệ ra đồ phải có %d dòng (cấp cửa hàng 1–%d), đang có %d" % [SHOP_LEVELS, SHOP_LEVELS, shop_odds.size()])
	for i in shop_odds.size():
		var row: PackedFloat64Array = shop_odds[i]
		var sum := 0.0
		for v in row:
			sum += v
		if row.size() != RARITY_COUNT or absf(sum - 1.0) > 0.001:
			out.append("Tỉ lệ ra đồ cấp %d phải có %d số cộng đủ 1 (đang %.3f)" % [i + 1, RARITY_COUNT, sum])
	if absf(offer_weight_item + offer_weight_stat + offer_weight_talent - 1.0) > 0.001:
		out.append("Tỉ lệ loại hàng (Trang bị + Thẻ + Thiên phú) phải cộng đủ 1")
	if rarity_costs.size() != RARITY_COUNT:
		out.append("Giá theo độ hiếm phải có %d số" % RARITY_COUNT)
	if star_mults.size() != 3:
		out.append("Hệ số theo sao phải có 3 số (1★, 2★, 3★)")
	if shop_exp_to_next.size() != SHOP_LEVELS - 1:
		out.append("EXP lên cấp cửa hàng phải có %d số (cấp 1 → 5)" % (SHOP_LEVELS - 1))
	if talent_costs.size() != 5:
		out.append("Giá Thiên phú phải có 5 số (cấp 1 → 5)")
	if revive_costs.is_empty():
		out.append("Giá hồi sinh phải có ít nhất 1 số")
	if rounds.size() != ROUND_COUNT:
		out.append("Bảng trận phải có %d dòng (trận 1–4 + Boss), đang có %d" % [ROUND_COUNT, rounds.size()])
	for i in rounds.size():
		if rounds[i] == null:
			out.append("Bảng trận: dòng %d trống" % (i + 1))
	if stages.is_empty():
		out.append("Bảng Giai đoạn phải có ít nhất 1 dòng")
	for i in stages.size():
		if stages[i] == null:
			out.append("Bảng Giai đoạn: dòng %d trống" % (i + 1))
	if wave_size_min > wave_size_max:
		out.append("Số quái tối thiểu lớn hơn tối đa")
	if echo_min_stage > echo_max_stage:
		out.append("Echo: Giai đoạn bắt đầu lớn hơn Giai đoạn kết thúc")
	return out


## Dòng của Giai đoạn `stage` (1 trở lên); sau bảng trả về dòng cuối (luật tự cộng / nhân tiếp).
func stage_row(stage: int) -> StageRow:
	return stages[clampi(stage, 1, stages.size()) - 1]


## Dòng của trận `round_no` (1–5).
func round_row(round_no: int) -> RoundRow:
	return rounds[clampi(round_no, 1, rounds.size()) - 1]


## Số Giai đoạn vượt quá dòng cuối của bảng (0 nếu còn trong bảng).
func stages_past_table(stage: int) -> int:
	return maxi(stage - stages.size(), 0)
