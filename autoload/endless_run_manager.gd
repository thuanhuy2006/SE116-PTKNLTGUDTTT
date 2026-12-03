extends Node

## Autoload EndlessRunManager – nguồn sự thật duy nhất của 1 lượt chơi Chế độ Vô Tận (Endless).
## Giữ máy trạng thái cấp Run, kinh tế (Vàng, Lợi tức, Cấp Shop), vũ khí đã mở + Thiên Phú, Trang
## bị (3 ô / vũ khí, 1 ô / Echo, Kho Dự Bị 10 ô, tự hợp nhất 1★ → 2★ → 3★), Lõi Công Nghệ, và
## Save / Resume qua SaveManager (CHỈ 2 section "endless_run" và "endless_record").
## TÁCH BIỆT Cốt truyện: không đọc / ghi section progress / progress_world; mọi hook ở script dùng chung
## phải kiểm `EndlessRunManager.is_active` và là no-op khi false.
## Nguồn: docs/tickets/endless_mode_claude_tickets.md (TICKET-01) + GDD Endless 2026-11-28.
## Luật thuần nằm ở data/endless/endless_rules.gd để unit-test không cần cây scene.

signal state_changed(new_state: int, old_state: int)
signal gold_changed(gold: int)
signal shop_changed
signal items_merged(events: Array)
signal run_started
signal run_ended(summary: Dictionary)

const Rules := preload("res://data/endless/endless_rules.gd")
const Catalog := preload("res://data/endless/endless_catalog.gd")

enum RunState { INACTIVE, SELECT_WEAPON, SELECT_AUGMENT, COMBAT_WAVE, SHOP, BOSS_COMBAT, REVIVE_PROMPT, RUN_SUMMARY }
const STATE_NAMES: Array[String] = [
	"INACTIVE", "SELECT_WEAPON", "SELECT_AUGMENT", "COMBAT_WAVE", "SHOP", "BOSS_COMBAT",
	"REVIVE_PROMPT", "RUN_SUMMARY",
]

const SECTION_RUN := "endless_run"
const SECTION_RECORD := "endless_record"
const SAVE_VERSION := 1
const ROUNDS_PER_STAGE := 5
const BOSS_ROUND := 5
## Đấu trường Endless (TICKET-03). Chưa có scene thì enter_arena() trả false.
const ARENA_SCENE := "res://levels/endless/endless_arena.tscn"
## Vòng xoay Boss theo (Stage - 1) % 3 (TICKET-04): Elderroot (scene gốc), Vệ Thần Sa Thạch (đấu trường – chế độ
## Boss), Pharaoh Khafra (scene gốc). Thêm Boss mới: thêm 1 phần tử ở cả 3 mảng.
const BOSS_SCENES: Array[String] = [
	"res://levels/forest/forest_boss.tscn",
	ARENA_SCENE,
	"res://levels/desert/pyramid_boss_room.tscn",
]
const BOSS_NAMES: Array[String] = ["Elderroot", "Vệ Thần Sa Thạch", "Pharaoh Khafra"]
const BOSS_KINDS: Array[StringName] = [&"elderroot", &"golem", &"pharaoh"]
const BOSS_BRIDGE_SCRIPT := "res://entities/endless/endless_boss_bridge.gd"

# --- Trạng thái run ------------------------------------------------------------
var state: int = RunState.INACTIVE
var is_active: bool = false
var stage: int = 1
## Trận trong Giai đoạn (1..5; 5 = phòng Boss). Tên `round_index` tránh che hàm dựng sẵn round();
## khóa lưu là "round".
var round_index: int = 1
var gold: int = Rules.START_GOLD
var shop_level: int = 1
var shop_exp: int = 0
var reroll_free_tokens: int = 0
var shop_locked: bool = false
## Các ô Shop hiện tại; giữ nguyên sang trận sau khi shop_locked.
var locked_shop_offers: Array = []
var unlocked_weapons: Array[StringName] = []
var current_weapon: StringName = &""
## weapon -> 0..5
var weapon_talents: Dictionary = {}
## weapon -> Array (tối đa 3) các {id, star}
var weapon_items: Dictionary = {}
## Kho Dự Bị: tối đa 10 {id, star}
var bench_items: Array = []
var active_augments: Array[String] = []
## Echo (Pha 2): mỗi phần tử {echo_id, item} (item = {id, star} hoặc null).
var echo_slots: Array = []
var player_hp: int = Rules.START_MAX_HP
var player_max_hp: int = Rules.START_MAX_HP
var ultimate_charge: float = 0.0
var revives_used: int = 0
var bosses_defeated: int = 0
var gold_spent_after_midas: int = 0
## stat_key -> tổng cộng thêm từ Thẻ Chỉ số / Lõi (max_hp, atk_pct, crit_rate...).
var stat_bonuses: Dictionary = {}
var total_gold_earned: int = 0
var total_gold_spent: int = 0

## Pha chọn đầu Giai đoạn.
var weapon_choices: Array[StringName] = []
var augment_choices: Array[String] = []
var augment_rerolls_used: Array[bool] = []

## Trạng thái trận trước khi mở hộp Hồi sinh (để quay lại đúng pha).
var _state_before_revive: int = RunState.COMBAT_WAVE
var last_summary: Dictionary = {}

var rng := RandomNumberGenerator.new()
## EndlessCombatModifier đang gắn trên Foxy3D (TICKET-02); HurtArea3D tra qua đây.
var combat_modifier: Node = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	rng.randomize()


## Alias theo GDD (mục 8.3): hook ở file dùng chung có thể gọi is_run_active().
func is_run_active() -> bool:
	return is_active


func has_weapon(weapon: StringName) -> bool:
	return unlocked_weapons.has(weapon)


func has_augment(id: String) -> bool:
	return active_augments.has(id)


func augment_count(id: String) -> int:
	return active_augments.count(id)


# --- Vòng đời run -------------------------------------------------------------

## Bắt đầu run mới hoàn toàn (xóa run dở nếu có), tính +1 lượt chơi vào Kỷ lục.
func start_new_run(seed_value: int = -1) -> void:
	_reset_run_state()
	if seed_value >= 0:
		rng.seed = seed_value
	else:
		rng.randomize()
	is_active = true
	var rec := get_record()
	_set_record_value("total_runs", int(rec.total_runs) + 1)
	_begin_stage()
	run_started.emit()
	save_run()


func _reset_run_state() -> void:
	is_active = false
	stage = 1
	round_index = 1
	gold = Rules.START_GOLD
	shop_level = 1
	shop_exp = 0
	reroll_free_tokens = 0
	shop_locked = false
	locked_shop_offers = []
	unlocked_weapons = []
	current_weapon = &""
	weapon_talents = {}
	weapon_items = {}
	bench_items = []
	active_augments = []
	echo_slots = []
	player_max_hp = Rules.START_MAX_HP
	player_hp = player_max_hp
	ultimate_charge = 0.0
	revives_used = 0
	bosses_defeated = 0
	gold_spent_after_midas = 0
	stat_bonuses = {}
	total_gold_earned = 0
	total_gold_spent = 0
	weapon_choices = []
	augment_choices = []
	augment_rerolls_used = []
	last_summary = {}
	_state_before_revive = RunState.COMBAT_WAVE
	state = RunState.INACTIVE


## Pha đầu Giai đoạn: GĐ 1–4 chọn vũ khí (khi còn vũ khí chưa mở), rồi chọn Lõi.
func _begin_stage() -> void:
	round_index = 1
	weapon_choices = get_remaining_weapons()
	if stage <= 4 and not weapon_choices.is_empty():
		_set_state(RunState.SELECT_WEAPON)
	else:
		weapon_choices = []
		_enter_augment_select()


func _enter_augment_select() -> void:
	augment_choices = Rules.draw_augment_choices(stage, _augment_pools(), active_augments,
		echo_slots.size(), rng)
	augment_rerolls_used = []
	for i in augment_choices.size():
		augment_rerolls_used.append(false)
	_set_state(RunState.SELECT_AUGMENT)


func _set_state(new_state: int) -> void:
	if new_state == state:
		return
	var old := state
	state = new_state
	state_changed.emit(new_state, old)


## Kết thúc run (từ chối / không đủ vàng hồi sinh): ghi Kỷ lục, xóa bản lưu run, sang Tổng kết.
func end_run() -> Dictionary:
	var new_record := _is_better_than_record(stage, round_index)
	_update_record_best()
	last_summary = {
		"stage": stage, "round": round_index, "bosses_defeated": bosses_defeated,
		"gold": gold, "total_gold_earned": total_gold_earned, "total_gold_spent": total_gold_spent,
		"unlocked_weapons": _names_to_strings(unlocked_weapons), "weapon_talents": _talents_to_save(),
		"weapon_items": _weapon_items_to_save(), "augments": active_augments.duplicate(),
		"echoes": echo_slots.size(), "revives_used": revives_used,
		"new_record": new_record,
	}
	clear_saved_run()
	_set_state(RunState.RUN_SUMMARY)
	is_active = false
	run_ended.emit(last_summary)
	return last_summary


## Rời run về Menu mà không kết thúc (bản lưu giữ nguyên để Tiếp tục).
func leave_run() -> void:
	is_active = false
	_set_state(RunState.INACTIVE)


# --- Chọn vũ khí / Lõi -------------------------------------------------------

func get_remaining_weapons() -> Array[StringName]:
	var out: Array[StringName] = []
	for w in Rules.WEAPONS:
		if not unlocked_weapons.has(w):
			out.append(w)
	return out


## Mở khóa vũ khí `weapon` ở pha SELECT_WEAPON (Thiên Phú 0/5, 3 ô Trang bị trống). GĐ 1 tự cầm.
func choose_weapon(weapon: StringName) -> bool:
	if state != RunState.SELECT_WEAPON or not weapon_choices.has(weapon):
		return false
	unlocked_weapons.append(weapon)
	weapon_talents[weapon] = 0
	weapon_items[weapon] = []
	if current_weapon == &"":
		current_weapon = weapon
	weapon_choices = []
	_enter_augment_select()
	save_run()
	return true


## Đổi vũ khí đang cầm (chỉ trong số đã mở).
func set_current_weapon(weapon: StringName) -> bool:
	if not unlocked_weapons.has(weapon):
		return false
	current_weapon = weapon
	return true


## Reroll miễn phí 1 lần cho mỗi ô Lõi trong Giai đoạn.
func reroll_augment_choice(index: int) -> bool:
	if state != RunState.SELECT_AUGMENT or index < 0 or index >= augment_choices.size():
		return false
	if augment_rerolls_used[index]:
		return false
	var others: Array = augment_choices.duplicate()
	var picked := Rules.draw_augment_choices(stage, _augment_pools(), active_augments,
		echo_slots.size(), rng, 1, others)
	if picked.is_empty():
		return false
	augment_choices[index] = picked[0]
	augment_rerolls_used[index] = true
	save_run()
	return true


## Chốt Lõi ở ô `index`: áp hiệu ứng tức thời, vào bước chuẩn bị trận X-1, Auto-Save.
func choose_augment(index: int) -> bool:
	if state != RunState.SELECT_AUGMENT or index < 0 or index >= augment_choices.size():
		return false
	var id := augment_choices[index]
	_apply_augment(id)
	augment_choices = []
	augment_rerolls_used = []
	round_index = 1
	_set_state(RunState.SHOP)
	save_run()
	return true


func _apply_augment(id: String) -> void:
	active_augments.append(id)
	var def: Resource = Catalog.augment(id)
	if def == null:
		return
	var p: Dictionary = def.effect_params
	if p.has("instant_gold"):
		add_gold(int(p.instant_gold))
	match String(def.category):
		"echo_summon":
			if echo_slots.size() < Rules.MAX_ECHOES:
				echo_slots.append({"echo_id": String(p.get("echo_type", id)), "item": null})
		"infinite":
			if p.has("atk_pct"):
				add_stat_bonus("atk_pct", float(p.atk_pct))
			if p.has("max_hp"):
				add_stat_bonus("max_hp", int(p.max_hp))
	if id == "midas_ascension":
		gold_spent_after_midas = 0


func _augment_pools() -> Dictionary:
	var std := Catalog.augment_ids_in_pool(0)
	var adv_all := Catalog.augment_ids_in_pool(1)
	var echo: Array = []
	var mut: Array = []
	for id in adv_all:
		if String(Catalog.augment(id).category) == "echo_summon":
			echo.append(id)
		else:
			mut.append(id)
	return {"standard": std, "advanced": mut, "echo": echo, "infinite": Catalog.augment_ids_in_pool(2)}


# --- Trận đấu -----------------------------------------------------------------

## Vào trận hiện tại: X-1..X-4 → COMBAT_WAVE, X-5 → BOSS_COMBAT. Không Auto-Save giữa trận.
func start_combat() -> bool:
	if not is_active or state != RunState.SHOP:
		return false
	_set_state(RunState.BOSS_COMBAT if round_index >= BOSS_ROUND else RunState.COMBAT_WAVE)
	return true


func is_boss_round() -> bool:
	return round_index >= BOSS_ROUND


## Thắng trận thường X-1..X-4: Lợi tức (trên Vàng đang giữ) + Thưởng (5 + Stage) + 2 EXP Shop,
## sang trận kế, roll Shop (trừ khi Khóa), Auto-Save. Trả {reward, interest}.
func complete_round() -> Dictionary:
	if state != RunState.COMBAT_WAVE:
		return {}
	var interest := current_interest()
	var reward := Rules.round_reward(stage)
	add_gold(reward + interest)
	add_shop_exp(Rules.EXP_PER_ROUND)
	round_index += 1
	_open_shop()
	_update_record_best()
	save_run()
	return {"reward": reward, "interest": interest}


## Hạ Boss X-5: Thưởng (15 + Stage × 3) + Lợi tức + 4 EXP, sang Giai đoạn kế, Auto-Save.
func complete_boss() -> Dictionary:
	if state != RunState.BOSS_COMBAT:
		return {}
	var interest := current_interest()
	var reward := Rules.boss_reward(stage)
	add_gold(reward + interest)
	add_shop_exp(Rules.EXP_PER_BOSS)
	bosses_defeated += 1
	var rec := get_record()
	_set_record_value("total_bosses_defeated", int(rec.total_bosses_defeated) + 1)
	stage += 1
	_begin_stage()
	_update_record_best()
	save_run()
	return {"reward": reward, "interest": interest}


func current_interest() -> int:
	return Rules.compute_interest(gold, Rules.interest_cap_for(active_augments),
		Rules.interest_locked_for(active_augments))


## Foxy hết máu trong trận → hộp Hồi sinh.
func on_player_died() -> void:
	if state == RunState.COMBAT_WAVE or state == RunState.BOSS_COMBAT:
		_state_before_revive = state
		_set_state(RunState.REVIVE_PROMPT)


func next_revive_cost() -> int:
	return Rules.revive_cost(revives_used, has_augment("life_insurance"))


## Trả vàng hồi sinh: hồi 100% HP, quay lại đúng trận đang đánh. false nếu thiếu vàng.
func revive() -> bool:
	if state != RunState.REVIVE_PROMPT:
		return false
	var cost := next_revive_cost()
	if gold < cost:
		return false
	if cost > 0:
		spend_gold(cost, false)
	revives_used += 1
	player_hp = player_max_hp
	_set_state(_state_before_revive)
	return true


# --- Vàng / EXP / Chỉ số -----------------------------------------------------

func add_gold(amount: int) -> void:
	if amount == 0:
		return
	gold = maxi(gold + amount, 0)
	if amount > 0:
		total_gold_earned += amount
	gold_changed.emit(gold)


## Trừ vàng; false nếu không đủ. `shop_spend` = tiêu trong Shop (tính cho Hóa Thần Kim Tiền).
func spend_gold(amount: int, shop_spend: bool = true) -> bool:
	if amount < 0 or gold < amount:
		return false
	gold -= amount
	total_gold_spent += amount
	if shop_spend and has_augment("midas_ascension"):
		_apply_midas(amount)
	gold_changed.emit(gold)
	return true


func _apply_midas(amount: int) -> void:
	var before := gold_spent_after_midas / 25
	gold_spent_after_midas += amount
	var steps := gold_spent_after_midas / 25 - before
	for i in steps:
		add_stat_bonus("atk_pct", 0.05)
		add_stat_bonus("max_hp", 12)


func add_shop_exp(amount: int) -> void:
	var r := Rules.apply_shop_exp(shop_level, shop_exp, amount)
	shop_level = r.x
	shop_exp = r.y


## Cộng chỉ số vĩnh viễn trong run; max_hp tăng cả máu hiện tại.
func add_stat_bonus(key: String, amount: Variant) -> void:
	stat_bonuses[key] = stat_bonuses.get(key, 0) + amount
	if key == "max_hp":
		player_max_hp += int(amount)
		player_hp = mini(player_hp + int(amount), player_max_hp)


func get_stat_bonus(key: String) -> float:
	return float(stat_bonuses.get(key, 0.0))


# --- Cửa hàng -----------------------------------------------------------------

func _open_shop() -> void:
	if has_augment("vip_customer"):
		reroll_free_tokens += 2 * augment_count("vip_customer")
	if not shop_locked or locked_shop_offers.is_empty():
		locked_shop_offers = roll_shop_offers()
	_set_state(RunState.SHOP)
	shop_changed.emit()


func buy_exp_cost() -> int:
	return Rules.BUY_EXP_COST_SCHOLAR if has_augment("scholar") else Rules.BUY_EXP_COST


func buy_exp() -> bool:
	if not _can_shop() or shop_level >= Rules.SHOP_MAX_LEVEL:
		return false
	if not spend_gold(buy_exp_cost()):
		return false
	add_shop_exp(Rules.BUY_EXP_AMOUNT)
	_after_shop_action()
	return true


## Làm mới 5 ô: ưu tiên token miễn phí, không thì 2 Vàng.
func reroll_shop() -> bool:
	if not _can_shop():
		return false
	if reroll_free_tokens > 0:
		reroll_free_tokens -= 1
	elif not spend_gold(Rules.REROLL_COST):
		return false
	locked_shop_offers = roll_shop_offers()
	_after_shop_action()
	return true


func toggle_shop_lock() -> bool:
	if not _can_shop():
		return false
	shop_locked = not shop_locked
	_after_shop_action()
	return true


## Roll 5 ô theo tỉ lệ 40% Thẻ Chỉ số / 40% Trang bị / 20% Thiên Phú và phẩm chất theo Cấp Shop.
## Mỗi ô: {kind: "stat"|"item"|"talent", id, rarity, cost, weapon?, sold: false}.
func roll_shop_offers() -> Array:
	var out: Array = []
	for i in Rules.SHOP_OFFER_COUNT:
		out.append(_roll_offer())
	return out


func _roll_offer() -> Dictionary:
	var talent_targets: Array[StringName] = []
	for w in unlocked_weapons:
		if int(weapon_talents.get(w, 0)) < Rules.MAX_TALENT:
			talent_targets.append(w)
	var r := rng.randf()
	var talent_w := Rules.OFFER_WEIGHT_TALENT if not talent_targets.is_empty() else 0.0
	var stat_w := Rules.OFFER_WEIGHT_STAT
	var total := stat_w + Rules.OFFER_WEIGHT_ITEM + talent_w
	r *= total
	if r < talent_w:
		var w: StringName = talent_targets[rng.randi_range(0, talent_targets.size() - 1)]
		var lv := int(weapon_talents.get(w, 0))
		var tdef: Resource = Catalog.talent(w)
		var rarity := int(tdef.tier_rarities[lv]) if tdef != null else 0
		return {"kind": "talent", "id": String(w), "weapon": String(w), "rarity": rarity,
			"cost": Rules.talent_cost(lv), "sold": false}
	var rarity := Rules.roll_rarity(shop_level, rng)
	if r < talent_w + stat_w:
		var ids: Array = Catalog.stat_cards().keys()
		var cid := String(ids[rng.randi_range(0, ids.size() - 1)])
		return {"kind": "stat", "id": cid, "rarity": rarity,
			"cost": Rules.RARITY_COSTS[rarity], "sold": false}
	var pool := Catalog.item_ids_of_rarity(rarity)
	var iid := String(pool[rng.randi_range(0, pool.size() - 1)])
	return {"kind": "item", "id": iid, "rarity": rarity, "cost": Rules.RARITY_COSTS[rarity], "sold": false}


## Mua ô Shop `index`. Thẻ Chỉ số áp ngay; Thiên Phú +1 mốc; Trang bị vào Kho Dự Bị rồi tự hợp nhất.
func buy_offer(index: int) -> bool:
	if not _can_shop() or index < 0 or index >= locked_shop_offers.size():
		return false
	var offer: Dictionary = locked_shop_offers[index]
	if bool(offer.get("sold", false)):
		return false
	var cost := int(offer.cost)
	if gold < cost:
		return false
	match String(offer.kind):
		"item":
			if not _can_receive_item(String(offer.id)):
				return false
			spend_gold(cost)
			add_item_to_bench(String(offer.id))
		"talent":
			var w := StringName(String(offer.weapon))
			if not unlocked_weapons.has(w) or int(weapon_talents.get(w, 0)) >= Rules.MAX_TALENT:
				return false
			spend_gold(cost)
			weapon_talents[w] = int(weapon_talents.get(w, 0)) + 1
		"stat":
			spend_gold(cost)
			var card: Resource = Catalog.stat_card(String(offer.id))
			if card != null:
				var stats: Dictionary = card.stats_for(int(offer.rarity))
				for key in stats:
					add_stat_bonus(String(key), stats[key])
		_:
			return false
	offer["sold"] = true
	_after_shop_action()
	return true


func _can_shop() -> bool:
	return is_active and state == RunState.SHOP


func _after_shop_action() -> void:
	shop_changed.emit()
	save_run()


# --- Trang bị & Kho đồ ---------------------------------------------------------

## Còn nhận thêm được 1 bản 1★ `id` không (Kho đầy vẫn nhận nếu bản mới sẽ tự gộp ngay).
func _can_receive_item(id: String) -> bool:
	if bench_items.size() < Rules.BENCH_SIZE:
		return true
	return Rules.count_copies(_containers(_weapon_priority()), id, 1) >= 2


## Thêm 1 bản 1★ vào Kho Dự Bị rồi tự hợp nhất. false nếu không còn chỗ.
func add_item_to_bench(id: String, star: int = 1) -> bool:
	if Catalog.item(id) == null:
		return false
	if bench_items.size() >= Rules.BENCH_SIZE and not (star == 1 and _can_receive_item(id)):
		return false
	bench_items.append(Rules.make_item(id, star))
	try_auto_merge_items()
	return true


## Tự hợp nhất 3 bản cùng id + sao trên Vũ khí đang cầm > Vũ khí khác > Echo > Kho Dự Bị.
func try_auto_merge_items() -> Array:
	var order := _weapon_priority()
	var containers := _containers(order)
	var events := Rules.merge_items(containers)
	if events.is_empty():
		return events
	_write_back_containers(order, containers)
	var located: Array = []
	for e in events:
		located.append(_describe_container(order, int(e.container)).merged(e, true))
	items_merged.emit(located)
	return located


## Thứ tự ưu tiên vũ khí: đang cầm trước, rồi theo thứ tự mở khóa.
func _weapon_priority() -> Array[StringName]:
	var order: Array[StringName] = []
	if current_weapon != &"" and unlocked_weapons.has(current_weapon):
		order.append(current_weapon)
	for w in unlocked_weapons:
		if not order.has(w):
			order.append(w)
	return order


func _containers(order: Array[StringName]) -> Array:
	var out: Array = []
	for w in order:
		out.append((weapon_items.get(w, []) as Array).duplicate())
	for slot in echo_slots:
		out.append([slot.get("item")] if slot.get("item") != null else [])
	out.append(bench_items.duplicate())
	return out


func _write_back_containers(order: Array[StringName], containers: Array) -> void:
	var ci := 0
	for w in order:
		weapon_items[w] = Rules.compact(containers[ci])
		ci += 1
	for slot in echo_slots:
		var arr: Array = Rules.compact(containers[ci])
		slot["item"] = arr[0] if not arr.is_empty() else null
		ci += 1
	bench_items = Rules.compact(containers[ci])


func _describe_container(order: Array[StringName], ci: int) -> Dictionary:
	if ci < order.size():
		return {"zone": "weapon", "key": String(order[ci])}
	ci -= order.size()
	if ci < echo_slots.size():
		return {"zone": "echo", "key": ci}
	return {"zone": "bench", "key": ""}


## Lắp Trang bị từ Kho Dự Bị (`bench_index`) vào vũ khí `weapon` (miễn phí, giữa các trận).
func equip_from_bench(bench_index: int, weapon: StringName) -> bool:
	if not _can_manage_items() or bench_index < 0 or bench_index >= bench_items.size():
		return false
	if not unlocked_weapons.has(weapon):
		return false
	var slots: Array = weapon_items.get(weapon, [])
	if slots.size() >= Rules.WEAPON_SLOTS:
		return false
	slots.append(bench_items[bench_index])
	weapon_items[weapon] = slots
	bench_items.remove_at(bench_index)
	try_auto_merge_items()
	_after_item_action()
	return true


## Tháo Trang bị ô `slot_index` của `weapon` về Kho Dự Bị.
func unequip_to_bench(weapon: StringName, slot_index: int) -> bool:
	if not _can_manage_items() or bench_items.size() >= Rules.BENCH_SIZE:
		return false
	var slots: Array = weapon_items.get(weapon, [])
	if slot_index < 0 or slot_index >= slots.size():
		return false
	bench_items.append(slots[slot_index])
	slots.remove_at(slot_index)
	weapon_items[weapon] = slots
	_after_item_action()
	return true


## Lắp Trang bị từ Kho Dự Bị vào ô Trang bị riêng của Echo `echo_index` (mỗi Echo 1 ô; ô đã có đồ → đổi chỗ).
func equip_echo_from_bench(bench_index: int, echo_index: int) -> bool:
	if not _can_manage_items() or bench_index < 0 or bench_index >= bench_items.size():
		return false
	if echo_index < 0 or echo_index >= echo_slots.size():
		return false
	var slot: Dictionary = echo_slots[echo_index]
	var old = slot.get("item")
	slot["item"] = bench_items[bench_index]
	bench_items.remove_at(bench_index)
	if old != null:
		bench_items.insert(mini(bench_index, bench_items.size()), old)
	try_auto_merge_items()
	_after_item_action()
	return true


## Tháo Trang bị của Echo `echo_index` về Kho Dự Bị.
func unequip_echo(echo_index: int) -> bool:
	if not _can_manage_items() or bench_items.size() >= Rules.BENCH_SIZE:
		return false
	if echo_index < 0 or echo_index >= echo_slots.size():
		return false
	var slot: Dictionary = echo_slots[echo_index]
	if slot.get("item") == null:
		return false
	bench_items.append(slot.get("item"))
	slot["item"] = null
	_after_item_action()
	return true


## Bán Trang bị trong Kho Dự Bị: hoàn 50% giá gốc (làm tròn lên). Trả số Vàng nhận (0 nếu lỗi).
func sell_bench_item(bench_index: int) -> int:
	if not _can_manage_items() or bench_index < 0 or bench_index >= bench_items.size():
		return 0
	var it: Dictionary = bench_items[bench_index]
	var def: Resource = Catalog.item(String(it.id))
	var price := Rules.sell_price(int(def.cost) if def != null else 0, int(it.star))
	bench_items.remove_at(bench_index)
	add_gold(price)
	_after_item_action()
	return price


func _can_manage_items() -> bool:
	return is_active and (state == RunState.SHOP or state == RunState.SELECT_WEAPON \
			or state == RunState.SELECT_AUGMENT)


func _after_item_action() -> void:
	shop_changed.emit()
	save_run()


# --- Save / Resume ----------------------------------------------------------------

## Pha lưu: thoát giữa trận → Resume về bước chuẩn bị trước trận đó (SHOP cùng round).
func _resume_state_for(s: int) -> int:
	match s:
		RunState.COMBAT_WAVE, RunState.BOSS_COMBAT, RunState.REVIVE_PROMPT:
			return RunState.SHOP
	return s


## Run state → Dictionary thuần (chỉ int / float / bool / String / Array / Dictionary).
func to_save_dict() -> Dictionary:
	return {
		"version": SAVE_VERSION,
		"state": STATE_NAMES[_resume_state_for(state)],
		"stage": stage,
		"round": round_index,
		"gold": gold,
		"shop_level": shop_level,
		"shop_exp": shop_exp,
		"reroll_free_tokens": reroll_free_tokens,
		"shop_locked": shop_locked,
		"locked_shop_offers": locked_shop_offers.duplicate(true),
		"unlocked_weapons": _names_to_strings(unlocked_weapons),
		"current_weapon": String(current_weapon),
		"weapon_talents": _talents_to_save(),
		"weapon_items": _weapon_items_to_save(),
		"bench_items": bench_items.duplicate(true),
		"active_augments": Array(active_augments),
		"echo_slots": echo_slots.duplicate(true),
		"player_hp": player_hp,
		"player_max_hp": player_max_hp,
		"ultimate_charge": ultimate_charge,
		"revives_used": revives_used,
		"bosses_defeated": bosses_defeated,
		"gold_spent_after_midas": gold_spent_after_midas,
		"stat_bonuses": stat_bonuses.duplicate(true),
		"total_gold_earned": total_gold_earned,
		"total_gold_spent": total_gold_spent,
		"weapon_choices": _names_to_strings(weapon_choices),
		"augment_choices": Array(augment_choices),
		"augment_rerolls_used": Array(augment_rerolls_used),
	}


## Nạp run state từ Dictionary đã lưu. false nếu bản lưu hỏng / khác phiên bản.
func from_save_dict(d: Dictionary) -> bool:
	if int(d.get("version", -1)) != SAVE_VERSION:
		return false
	var state_idx := STATE_NAMES.find(String(d.get("state", "")))
	if state_idx <= RunState.INACTIVE or state_idx == RunState.RUN_SUMMARY:
		return false
	_reset_run_state()
	stage = maxi(int(d.get("stage", 1)), 1)
	round_index = clampi(int(d.get("round", 1)), 1, ROUNDS_PER_STAGE)
	gold = maxi(int(d.get("gold", 0)), 0)
	shop_level = clampi(int(d.get("shop_level", 1)), 1, Rules.SHOP_MAX_LEVEL)
	shop_exp = maxi(int(d.get("shop_exp", 0)), 0)
	reroll_free_tokens = maxi(int(d.get("reroll_free_tokens", 0)), 0)
	shop_locked = bool(d.get("shop_locked", false))
	locked_shop_offers = (d.get("locked_shop_offers", []) as Array).duplicate(true)
	for w in d.get("unlocked_weapons", []):
		var sw := StringName(String(w))
		if Rules.WEAPONS.has(sw) and not unlocked_weapons.has(sw):
			unlocked_weapons.append(sw)
	current_weapon = StringName(String(d.get("current_weapon", "")))
	if not unlocked_weapons.has(current_weapon):
		current_weapon = unlocked_weapons[0] if not unlocked_weapons.is_empty() else &""
	var talents: Dictionary = d.get("weapon_talents", {})
	var items: Dictionary = d.get("weapon_items", {})
	for w in unlocked_weapons:
		weapon_talents[w] = clampi(int(talents.get(String(w), 0)), 0, Rules.MAX_TALENT)
		weapon_items[w] = _sanitize_items(items.get(String(w), []), Rules.WEAPON_SLOTS)
	bench_items = _sanitize_items(d.get("bench_items", []), Rules.BENCH_SIZE)
	for a in d.get("active_augments", []):
		active_augments.append(String(a))
	for e in d.get("echo_slots", []):
		if e is Dictionary and echo_slots.size() < Rules.MAX_ECHOES:
			var item = e.get("item")
			var clean := _sanitize_items([item] if item != null else [], 1)
			echo_slots.append({"echo_id": String(e.get("echo_id", "")),
				"item": clean[0] if not clean.is_empty() else null})
	player_max_hp = maxi(int(d.get("player_max_hp", Rules.START_MAX_HP)), 1)
	player_hp = clampi(int(d.get("player_hp", player_max_hp)), 1, player_max_hp)
	ultimate_charge = clampf(float(d.get("ultimate_charge", 0.0)), 0.0, 100.0)
	revives_used = maxi(int(d.get("revives_used", 0)), 0)
	bosses_defeated = maxi(int(d.get("bosses_defeated", 0)), 0)
	gold_spent_after_midas = maxi(int(d.get("gold_spent_after_midas", 0)), 0)
	stat_bonuses = (d.get("stat_bonuses", {}) as Dictionary).duplicate(true)
	total_gold_earned = int(d.get("total_gold_earned", 0))
	total_gold_spent = int(d.get("total_gold_spent", 0))
	for w in d.get("weapon_choices", []):
		weapon_choices.append(StringName(String(w)))
	for a in d.get("augment_choices", []):
		augment_choices.append(String(a))
	for b in d.get("augment_rerolls_used", []):
		augment_rerolls_used.append(bool(b))
	while augment_rerolls_used.size() < augment_choices.size():
		augment_rerolls_used.append(false)
	is_active = true
	state = RunState.INACTIVE
	_set_state(state_idx)
	return true


func _sanitize_items(src: Variant, limit: int) -> Array:
	var out: Array = []
	if not (src is Array):
		return out
	for it in src:
		if out.size() >= limit:
			break
		if it is Dictionary and Catalog.item(String(it.get("id", ""))) != null:
			out.append(Rules.make_item(String(it.id), int(it.get("star", 1))))
	return out


## Auto-Save run hiện tại vào section "endless_run" (không chạm section khác).
func save_run() -> void:
	if not is_active:
		return
	var d := to_save_dict()
	_save().set_value(SECTION_RUN, "state", d)
	_save().set_value(SECTION_RUN, "stage", stage)
	_save().set_value(SECTION_RUN, "round", round_index)
	_save().set_value(SECTION_RUN, "active", true)


func has_saved_run() -> bool:
	if not bool(_save().get_value(SECTION_RUN, "active", false)):
		return false
	var d = _save().get_value(SECTION_RUN, "state", null)
	return d is Dictionary and int(d.get("version", -1)) == SAVE_VERSION \
			and STATE_NAMES.find(String(d.get("state", ""))) > RunState.INACTIVE


## {stage, round} của run đang lưu (cho nút "Tiếp tục run (GĐ X-Y)"); rỗng nếu không có.
func get_saved_run_summary() -> Dictionary:
	if not has_saved_run():
		return {}
	return {"stage": int(_save().get_value(SECTION_RUN, "stage", 1)),
		"round": int(_save().get_value(SECTION_RUN, "round", 1))}


## Nạp run đã lưu. false nếu không có / hỏng.
func resume_run() -> bool:
	if not has_saved_run():
		return false
	var d: Dictionary = _save().get_value(SECTION_RUN, "state", {})
	if not from_save_dict(d):
		return false
	run_started.emit()
	return true


func clear_saved_run() -> void:
	_save().set_value(SECTION_RUN, "active", null)
	_save().set_value(SECTION_RUN, "state", null)
	_save().set_value(SECTION_RUN, "stage", null)
	_save().set_value(SECTION_RUN, "round", null)


# --- Kỷ lục -----------------------------------------------------------------------

func get_record() -> Dictionary:
	return {
		"best_stage": int(_save().get_value(SECTION_RECORD, "best_stage", 0)),
		"best_round": int(_save().get_value(SECTION_RECORD, "best_round", 0)),
		"total_bosses_defeated": int(_save().get_value(SECTION_RECORD, "total_bosses_defeated", 0)),
		"total_runs": int(_save().get_value(SECTION_RECORD, "total_runs", 0)),
	}


func _is_better_than_record(s: int, r: int) -> bool:
	var rec := get_record()
	return s > int(rec.best_stage) or (s == int(rec.best_stage) and r > int(rec.best_round))


func _update_record_best() -> void:
	if _is_better_than_record(stage, round_index):
		_set_record_value("best_stage", stage)
		_set_record_value("best_round", round_index)


func _set_record_value(key: String, value: int) -> void:
	_save().set_value(SECTION_RECORD, key, value)


## Autoload SaveManager tra qua cây (không dùng định danh toàn cục) để script này biên dịch được cả
## khi được preload trước khi autoload đăng ký (CLI --headless --script, instance thử nghiệm).
func _save() -> Node:
	return (Engine.get_main_loop() as SceneTree).root.get_node("SaveManager")


# --- Vòng xoay Boss -----------------------------------------------------------------

static func boss_rotation_index(p_stage: int) -> int:
	return (maxi(p_stage, 1) - 1) % BOSS_SCENES.size()


func boss_name(p_stage: int = -1) -> String:
	return BOSS_NAMES[boss_rotation_index(stage if p_stage < 0 else p_stage)]


func boss_kind(p_stage: int = -1) -> StringName:
	return BOSS_KINDS[boss_rotation_index(stage if p_stage < 0 else p_stage)]


func boss_scene(p_stage: int = -1) -> String:
	return BOSS_SCENES[boss_rotation_index(stage if p_stage < 0 else p_stage)]


## Boss trên chính đấu trường (Vệ Thần Sa Thạch) – không đổi scene.
func boss_in_arena(p_stage: int = -1) -> bool:
	return boss_scene(p_stage) == ARENA_SCENE


## Vào phòng Boss bằng scene gốc (đã ở BOSS_COMBAT). EndlessBossBridge tự gắn khi scene đổi xong.
func go_to_boss_scene() -> bool:
	if not is_active or state != RunState.BOSS_COMBAT or boss_in_arena():
		return false
	var path := boss_scene()
	if not ResourceLoader.exists(path):
		return false
	get_tree().paused = false
	get_tree().change_scene_to_file(path)
	return true


## Về Đấu trường (sau khi hạ Boss / Chơi lại).
func return_to_arena() -> bool:
	return enter_arena()


var _watched_scene: Node = null


## Theo dõi đổi scene: vào scene Boss gốc trong lúc BOSS_COMBAT → gắn EndlessBossBridge vào gốc scene.
func _process(_delta: float) -> void:
	if not is_inside_tree():
		return
	var scene := get_tree().current_scene
	if scene == _watched_scene:
		return
	_watched_scene = scene
	if scene == null or not is_active or state != RunState.BOSS_COMBAT:
		return
	var path := scene.scene_file_path
	if path != ARENA_SCENE and BOSS_SCENES.has(path) and scene.get_node_or_null("EndlessBossBridge") == null:
		load(BOSS_BRIDGE_SCRIPT).call("attach", scene)


# --- Điều hướng scene ------------------------------------------------------------

## Chuyển sang Đấu trường Endless nếu scene đã có (TICKET-03). false khi chưa có.
func enter_arena() -> bool:
	if not ResourceLoader.exists(ARENA_SCENE):
		return false
	get_tree().paused = false
	get_tree().change_scene_to_file(ARENA_SCENE)
	return true


# --- Tiện ích serialize -----------------------------------------------------------

func _names_to_strings(arr: Array) -> Array:
	var out: Array = []
	for x in arr:
		out.append(String(x))
	return out


func _talents_to_save() -> Dictionary:
	var out := {}
	for w in weapon_talents:
		out[String(w)] = int(weapon_talents[w])
	return out


func _weapon_items_to_save() -> Dictionary:
	var out := {}
	for w in weapon_items:
		out[String(w)] = (weapon_items[w] as Array).duplicate(true)
	return out
