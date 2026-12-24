extends Node

## Autoload EndlessRunManager – nguồn sự thật duy nhất của 1 lượt chơi Chế độ Vô Tận (Endless Redesign).
## Giữ máy trạng thái cấp Run, kinh tế Chiến Tranh Tiền Tệ (Vàng, Lợi tức, Chuỗi thắng nhanh, Cấp Shop,
## Khóa từng ô hàng hóa), 4 Vũ khí (Thiên Phú + 3 ô Trang bị / vũ khí), Echo (1 Chính tự tung chiêu + 1 ô Trang bị +
## 2 Dự Bị [Bị động]), Kho Dự Bị 10 ô, tự hợp nhất 1★ → 2★ → 3★, Lõi Nâng Cấp GĐ 1–3, Echo GĐ 4–6,
## và Save / Resume qua SaveManager (CHỈ 2 section "endless_run" và "endless_record", SAVE_VERSION = 2).

signal state_changed(new_state: int, old_state: int)
signal gold_changed(gold: int)
signal shop_changed
signal items_merged(events: Array)
## Món vừa mua đã nằm ở `loc` (ô vũ khí / ô Echo / túi) – Cửa hàng cho tranh món đó bay tới đó.
signal item_placed(id: String, loc: Dictionary)
signal run_started
signal run_ended(summary: Dictionary)

const Rules := preload("res://data/endless/endless_rules.gd")
const Catalog := preload("res://data/endless/endless_catalog.gd")

enum RunState {
	INACTIVE,
	SELECT_WEAPON,
	SELECT_AUGMENT,
	SELECT_ECHO,
	SHOP,
	BOSS_COMBAT,
	COMBAT_WAVE,
	REVIVE_PROMPT,
	RUN_SUMMARY,
}
const STATE_NAMES: Array[String] = [
	"INACTIVE", "SELECT_WEAPON", "SELECT_AUGMENT", "SELECT_ECHO",
	"SHOP", "BOSS_COMBAT", "COMBAT_WAVE", "REVIVE_PROMPT", "RUN_SUMMARY",
]

const SECTION_RUN := "endless_run"
const SECTION_RECORD := "endless_record"
const SAVE_VERSION := 2
const ROUNDS_PER_STAGE := 5
const BOSS_ROUND := 5
const ARENA_SCENE := "res://levels/endless/endless_arena.tscn"
## Boss Vô Tận theo loại: tên + scene. Boss có scene = ARENA_SCENE đánh ngay trên sân: cảnh riêng của nó
## (levels/endless/bosses/<loại>_set.tscn – EndlessBossSet) trồi lên rồi rút xuống. Vệ Thần Sa Thạch (`golem`) đánh ngay trên sân, KHÔNG còn nằm trong vòng
## (giữ để dùng sau / test đặt `stage_boss`).
const BOSS_INFO := {
	&"elderroot": {"name": "Elderroot", "scene": "res://levels/forest/forest_boss.tscn"},
	&"pharaoh": {"name": "Pharaoh Khafra", "scene": ARENA_SCENE},
	&"mire": {"name": "Vua Đầm Lầy", "scene": "res://levels/swamp/swamp_boss.tscn"},
	&"dragon": {"name": "Hỏa Long", "scene": "res://levels/mountain/mountain_boss.tscn"},
	&"golem": {"name": "Vệ Thần Sa Thạch", "scene": ARENA_SCENE},
}
## GĐ 1–4: vũ khí chọn đầu Giai đoạn → Boss cuối Giai đoạn = Boss của màn vũ khí đó thuộc về (GDD).
const WEAPON_BOSS := {&"Sword": &"elderroot", &"Fan": &"pharaoh", &"Gun": &"mire", &"Hammer": &"dragon"}
## GĐ 5+: rút ngẫu nhiên trong các Boss này (không trùng Boss Giai đoạn trước).
const RANDOM_BOSSES: Array[StringName] = [&"elderroot", &"pharaoh", &"mire", &"dragon"]
## Scene Boss riêng (EndlessBossBridge tự gắn khi đổi sang).
const BOSS_SCENES: Array[String] = [
	"res://levels/forest/forest_boss.tscn",
	"res://levels/swamp/swamp_boss.tscn",
	"res://levels/mountain/mountain_boss.tscn",
]
const BOSS_BRIDGE_SCRIPT := "res://entities/endless/endless_boss_bridge.gd"

# --- Trạng thái run ------------------------------------------------------------
var state: int = RunState.INACTIVE
var is_active: bool = false
var stage: int = 1
var round_index: int = 1
var gold: int = Rules.START_GOLD
var win_streak: int = 0
var best_win_streak: int = 0
var shop_level: int = 1
var shop_exp: int = 0
var reroll_free_tokens: int = 0
## Các ô Shop hiện tại; mỗi ô có {kind, id, rarity, cost, weapon?, sold, locked}.
var locked_shop_offers: Array = []
var unlocked_weapons: Array[StringName] = []
## Boss cuối Giai đoạn hiện tại (đặt lúc chọn vũ khí / đầu Giai đoạn ≥ 5) và Boss của Giai đoạn trước.
var stage_boss: StringName = &""
var last_boss: StringName = &""
var current_weapon: StringName = &""
var weapon_talents: Dictionary = {}
var weapon_items: Dictionary = {}
var bench_items: Array = []
## Món vừa ghép từ hai vũ khí, đang ở túi chờ người chơi chọn chỗ (xem _settle_merged)
var _waiting_items: Array = []
var active_augments: Array[String] = []
## Hệ thống Echo (GĐ 4–6): tối đa 3 Echo (1 Chính tự tung chiêu + 2 Dự Bị [Bị động]), 1 ô Đồ trên Echo Chính.
var unlocked_echoes: Array[String] = []
var main_echo: String = ""
var sub_echoes: Array[String] = []
var echo_item: Variant = null

var player_hp: int = Rules.START_MAX_HP
var player_max_hp: int = Rules.START_MAX_HP
var ultimate_charge: float = 0.0
var revives_used: int = 0
var bosses_defeated: int = 0
## Boss đã hạ theo thứ tự (khóa của BOSS_INFO) – vẽ đường đi trên bản đồ Tổng kết
var boss_log: Array[String] = []
var gold_spent_after_midas: int = 0
var stat_bonuses: Dictionary = {}
var total_gold_earned: int = 0
var total_gold_spent: int = 0

## Pha chọn đầu Giai đoạn.
var weapon_choices: Array[StringName] = []
var augment_choices: Array[String] = []
var augment_rerolls_used: Array[bool] = []
var echo_choices: Array[String] = []
var echo_rerolls_used: Array[bool] = []

var _state_before_revive: int = RunState.COMBAT_WAVE
var last_summary: Dictionary = {}
var rng := RandomNumberGenerator.new()
var combat_modifier: Node = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	rng.randomize()


func is_run_active() -> bool:
	return is_active


func has_weapon(weapon: StringName) -> bool:
	return unlocked_weapons.has(weapon)


func has_augment(id: String) -> bool:
	return active_augments.has(id)


func augment_count(id: String) -> int:
	return active_augments.count(id)


func has_echo(id: String) -> bool:
	return unlocked_echoes.has(id)


# --- Vòng đời run -------------------------------------------------------------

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
	win_streak = 0
	best_win_streak = 0
	shop_level = 1
	shop_exp = 0
	reroll_free_tokens = 0
	locked_shop_offers = []
	unlocked_weapons = []
	stage_boss = &""
	last_boss = &""
	current_weapon = &""
	weapon_talents = {}
	weapon_items = {}
	bench_items = []
	_waiting_items = []
	active_augments = []
	unlocked_echoes = []
	main_echo = ""
	sub_echoes = []
	echo_item = null
	player_max_hp = Rules.START_MAX_HP
	player_hp = player_max_hp
	ultimate_charge = 0.0
	revives_used = 0
	bosses_defeated = 0
	boss_log = []
	gold_spent_after_midas = 0
	stat_bonuses = {}
	total_gold_earned = 0
	total_gold_spent = 0
	weapon_choices = []
	augment_choices = []
	augment_rerolls_used = []
	echo_choices = []
	echo_rerolls_used = []
	last_summary = {}
	_state_before_revive = RunState.COMBAT_WAVE
	state = RunState.INACTIVE


## Pha đầu Giai đoạn: GĐ 1–4 chọn Vũ khí; sau đó GĐ 1–3 Chọn Lõi, GĐ 4–6 Chọn Echo, GĐ 7+ thẳng SHOP.
func _begin_stage() -> void:
	round_index = 1
	if stage_boss != &"":
		last_boss = stage_boss
	stage_boss = &""
	weapon_choices = get_remaining_weapons()
	if stage > 4 or weapon_choices.is_empty():
		stage_boss = _roll_random_boss()
	if stage <= 4 and not weapon_choices.is_empty():
		_set_state(RunState.SELECT_WEAPON)
	else:
		weapon_choices = []
		_enter_post_weapon_select()


func _enter_post_weapon_select() -> void:
	if stage <= Rules.AUGMENT_MAX_STAGE:
		_enter_augment_select()
	elif stage >= Rules.ECHO_MIN_STAGE and stage <= Rules.ECHO_MAX_STAGE and unlocked_echoes.size() < Rules.MAX_ECHOES:
		_enter_echo_select()
	else:
		_open_shop(true)


func _enter_augment_select() -> void:
	augment_choices = Rules.draw_stage_augments(Catalog.augment_ids(), active_augments, rng)
	augment_rerolls_used = []
	for i in augment_choices.size():
		augment_rerolls_used.append(false)
	_set_state(RunState.SELECT_AUGMENT)


func _enter_echo_select() -> void:
	echo_choices = Rules.draw_stage_echoes(Catalog.echo_ids(), unlocked_echoes, rng)
	echo_rerolls_used = []
	for i in echo_choices.size():
		echo_rerolls_used.append(false)
	_set_state(RunState.SELECT_ECHO)


func _set_state(new_state: int) -> void:
	if new_state == state:
		return
	var old := state
	state = new_state
	state_changed.emit(new_state, old)


## Kết thúc run: ghi Kỷ lục (kể cả Chuỗi thắng dài nhất), xóa bản lưu run, sang Tổng kết.
func end_run() -> Dictionary:
	var new_record := _is_better_than_record(stage, round_index)
	_update_record_best()
	last_summary = {
		"stage": stage, "round": round_index, "bosses_defeated": bosses_defeated, "boss_log": boss_log.duplicate(),
		"win_streak": win_streak, "best_win_streak": best_win_streak,
		"gold": gold, "total_gold_earned": total_gold_earned, "total_gold_spent": total_gold_spent,
		"unlocked_weapons": _names_to_strings(unlocked_weapons), "weapon_talents": _talents_to_save(),
		"weapon_items": _weapon_items_to_save(), "augments": _copy_untyped(active_augments),
		"unlocked_echoes": _copy_untyped(unlocked_echoes), "main_echo": main_echo,
		"sub_echoes": _copy_untyped(sub_echoes),
		"echo_item": echo_item.duplicate(true) if echo_item is Dictionary else null,
		"revives_used": revives_used,
		"new_record": new_record,
	}
	clear_saved_run()
	_set_state(RunState.RUN_SUMMARY)
	is_active = false
	run_ended.emit(last_summary)
	return last_summary


func leave_run() -> void:
	is_active = false
	_set_state(RunState.INACTIVE)


# --- Chọn vũ khí / Lõi / Echo --------------------------------------------------

func get_remaining_weapons() -> Array[StringName]:
	var out: Array[StringName] = []
	for w in Rules.WEAPONS:
		if not unlocked_weapons.has(w):
			out.append(w)
	return out


func choose_weapon(weapon: StringName) -> bool:
	if state != RunState.SELECT_WEAPON or not weapon_choices.has(weapon):
		return false
	unlocked_weapons.append(weapon)
	stage_boss = WEAPON_BOSS.get(weapon, _roll_random_boss())
	weapon_talents[weapon] = 0
	weapon_items[weapon] = []
	current_weapon = weapon      # chọn là cầm luôn
	_equip_from_bag(weapon)
	weapon_choices = []
	_enter_post_weapon_select()
	save_run()
	return true


## Vũ khí vừa nhận: đồ hợp với nó đang nằm không trong túi tự lắp vào, món nhiều sao / đắt trước.
func _equip_from_bag(weapon: StringName) -> void:
	var worth := func(it: Dictionary) -> int: return int(it.star) * 1000 + int(Catalog.item(String(it.id)).cost)
	var picks: Array = bench_items.filter(func(it: Dictionary) -> bool:
		return Rules.item_effect_active_for_weapon(Catalog.item(String(it.id)).tags, weapon))
	picks.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return worth.call(a) > worth.call(b))
	for it: Dictionary in picks.slice(0, Rules.WEAPON_SLOTS - (weapon_items[weapon] as Array).size()):
		_bench_to_slot(_find_item(bench_items, it), {"zone": "weapon", "weapon": weapon})


func set_current_weapon(weapon: StringName) -> bool:
	if not unlocked_weapons.has(weapon):
		return false
	if current_weapon == weapon:
		return true
	current_weapon = weapon
	if is_active:
		_after_item_action()
	return true


func reroll_augment_choice(index: int) -> bool:
	if state != RunState.SELECT_AUGMENT or index < 0 or index >= augment_choices.size():
		return false
	if augment_rerolls_used[index]:
		return false
	var others: Array = []
	for i in augment_choices.size():
		if i != index:
			others.append(augment_choices[i])
	var picked := Rules.draw_stage_augments(Catalog.augment_ids(), active_augments, rng, 1, others, augment_choices[index])
	if picked.is_empty():
		return false
	augment_choices[index] = picked[0]
	augment_rerolls_used[index] = true
	save_run()
	return true


func choose_augment(index: int) -> bool:
	if state != RunState.SELECT_AUGMENT or index < 0 or index >= augment_choices.size():
		return false
	var id := augment_choices[index]
	_apply_augment(id)
	augment_choices = []
	augment_rerolls_used = []
	round_index = 1
	_open_shop(true)
	save_run()
	return true


func reroll_echo_choice(index: int) -> bool:
	if state != RunState.SELECT_ECHO or index < 0 or index >= echo_choices.size():
		return false
	if echo_rerolls_used[index]:
		return false
	var others: Array = []
	for i in echo_choices.size():
		if i != index:
			others.append(echo_choices[i])
	var picked := Rules.draw_stage_echoes(Catalog.echo_ids(), unlocked_echoes, rng, 1, others, echo_choices[index])
	if picked.is_empty():
		return false
	echo_choices[index] = picked[0]
	echo_rerolls_used[index] = true
	save_run()
	return true


func choose_echo(index: int) -> bool:
	if state != RunState.SELECT_ECHO or index < 0 or index >= echo_choices.size():
		return false
	var id := echo_choices[index]
	if Catalog.echo(id) == null:
		return false
	if not unlocked_echoes.has(id):
		unlocked_echoes.append(id)
		if main_echo == "":
			main_echo = id
		elif sub_echoes.size() < Rules.MAX_SUB_ECHOES and not sub_echoes.has(id):
			sub_echoes.append(id)
	echo_choices = []
	echo_rerolls_used = []
	round_index = 1
	_open_shop(true)
	save_run()
	return true


## Hoán đổi Echo Dự Bị `echo_id` lên Ô Echo Chính (giữ nguyên echo_item trên Ô Chính).
func set_main_echo(echo_id: String) -> bool:
	if not _can_manage_items():
		return false
	if echo_id == "" or echo_id == main_echo or not sub_echoes.has(echo_id):
		return false
	var idx := sub_echoes.find(echo_id)
	var old_main := main_echo
	main_echo = echo_id
	if old_main != "":
		sub_echoes[idx] = old_main
	else:
		sub_echoes.remove_at(idx)
	_after_item_action()
	return true


func _apply_augment(id: String) -> void:
	active_augments.append(id)
	var def: Resource = Catalog.augment(id)
	if def == null:
		return
	var p: Dictionary = def.effect_params
	if p.has("instant_gold"):
		add_gold(int(p.instant_gold))
	if id == "root_aegis" and p.has("max_hp"):
		add_stat_bonus("max_hp", int(p.max_hp))
	if id == "midas_ascension":
		gold_spent_after_midas = 0


# --- Trận đấu -----------------------------------------------------------------

func start_combat() -> bool:
	if not is_active or state != RunState.SHOP:
		return false
	_equip_waiting_items()
	_set_state(RunState.BOSS_COMBAT if round_index >= BOSS_ROUND else RunState.COMBAT_WAVE)
	return true


func is_boss_round() -> bool:
	return round_index >= BOSS_ROUND


## Thắng trận thường X-1..X-4: tính Chuỗi thắng (reset nếu overtime_tier >= 1) + Lương + Lãi + 2 EXP.
func complete_round(overtime_tier: int = 0) -> Dictionary:
	if state != RunState.COMBAT_WAVE:
		return {}
	var streak_gold := _resolve_streak(overtime_tier)
	var interest := current_interest()
	var reward := Rules.round_reward(stage)
	add_gold(reward + interest + streak_gold)
	add_shop_exp(Rules.EXP_PER_ROUND)
	round_index += 1
	_open_shop()
	_update_record_best()
	save_run()
	return {"reward": reward, "interest": interest, "streak": streak_gold, "win_streak": win_streak}


## Hạ Boss X-5: Chuỗi thắng + Lương Boss + Lãi + 4 EXP, sang Giai đoạn kế, Auto-Save.
func complete_boss(overtime_tier: int = 0) -> Dictionary:
	if state != RunState.BOSS_COMBAT:
		return {}
	var streak_gold := _resolve_streak(overtime_tier)
	var interest := current_interest()
	var reward := Rules.boss_reward(stage)
	add_gold(reward + interest + streak_gold)
	add_shop_exp(Rules.EXP_PER_BOSS)
	bosses_defeated += 1
	boss_log.append(String(boss_kind()))
	var rec := get_record()
	_set_record_value("total_bosses_defeated", int(rec.total_bosses_defeated) + 1)
	if has_augment("vip_customer"):
		reroll_free_tokens += 2 * augment_count("vip_customer")
	stage += 1
	_begin_stage()
	_update_record_best()
	save_run()
	return {"reward": reward, "interest": interest, "streak": streak_gold, "win_streak": win_streak}


func _resolve_streak(overtime_tier: int) -> int:
	if overtime_tier > 0:
		win_streak = 0
		return 0
	win_streak += 1
	best_win_streak = maxi(best_win_streak, win_streak)
	return Rules.streak_bonus(win_streak)


func current_interest() -> int:
	return Rules.compute_interest(gold, Rules.interest_cap_for(active_augments),
		Rules.interest_locked_for(active_augments))


func on_player_died() -> void:
	if state == RunState.COMBAT_WAVE or state == RunState.BOSS_COMBAT:
		_state_before_revive = state
		_set_state(RunState.REVIVE_PROMPT)


func next_revive_cost() -> int:
	return Rules.revive_cost(revives_used, has_augment("life_insurance"))


## Trả vàng hồi sinh: hồi 50% Max HP, quay lại đúng trận đang đánh.
func revive() -> bool:
	if state != RunState.REVIVE_PROMPT:
		return false
	var cost := next_revive_cost()
	if gold < cost:
		return false
	if cost > 0:
		spend_gold(cost, false)
	revives_used += 1
	player_hp = mini(maxi(player_hp, ceili(float(player_max_hp) * 0.5)), player_max_hp)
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


func add_stat_bonus(key: String, amount: Variant) -> void:
	stat_bonuses[key] = stat_bonuses.get(key, 0) + amount
	if key == "max_hp":
		player_max_hp += int(amount)
		player_hp = mini(player_hp + int(amount), player_max_hp)


func get_stat_bonus(key: String) -> float:
	return float(stat_bonuses.get(key, 0.0))


# --- Cửa hàng (Khóa từng ô & lọc Tag vũ khí đã mở) ----------------------------

func _open_shop(stage_entry: bool = false) -> void:
	if not stage_entry and has_augment("vip_customer"):
		reroll_free_tokens += 2 * augment_count("vip_customer")
	locked_shop_offers = roll_shop_offers(locked_shop_offers)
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


func reroll_shop() -> bool:
	if not _can_shop():
		return false
	if reroll_free_tokens > 0:
		reroll_free_tokens -= 1
	elif not spend_gold(Rules.REROLL_COST):
		return false
	locked_shop_offers = roll_shop_offers(locked_shop_offers)
	_after_shop_action()
	return true


## Khóa hoặc mở khóa riêng từng ô hàng hóa (không khóa được ô đã mua).
func toggle_offer_lock(index: int) -> bool:
	if not _can_shop() or index < 0 or index >= locked_shop_offers.size():
		return false
	var offer: Dictionary = locked_shop_offers[index]
	if bool(offer.get("sold", false)):
		return false
	offer["locked"] = not bool(offer.get("locked", false))
	_after_shop_action()
	return true


## Roll 5 ô, giữ nguyên mọi ô đang `locked == true and not sold`.
func roll_shop_offers(existing: Array = []) -> Array:
	var out: Array = []
	for i in Rules.SHOP_OFFER_COUNT:
		if i < existing.size() and existing[i] is Dictionary:
			var prev: Dictionary = existing[i]
			if bool(prev.get("locked", false)) and not bool(prev.get("sold", false)):
				out.append(prev.duplicate(true))
				continue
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
		var offer := {"kind": "talent", "id": String(w), "weapon": String(w), "rarity": 0,
			"cost": 0, "sold": false, "locked": false}
		_price_talent_offer(offer)
		return offer
	var rarity := Rules.roll_rarity(shop_level, rng)
	if r < talent_w + stat_w:
		var ids: Array = Catalog.stat_cards().keys().filter(func(c: String) -> bool: return not stat_card_full(c))
		var cid := String(ids[rng.randi_range(0, ids.size() - 1)])
		return {"kind": "stat", "id": cid, "rarity": rarity,
			"cost": Rules.RARITY_COSTS[rarity], "sold": false, "locked": false}
	var pool := Catalog.item_ids_for_weapons(rarity, unlocked_weapons)
	var iid := String(pool[rng.randi_range(0, pool.size() - 1)])
	return {"kind": "item", "id": iid, "rarity": rarity, "cost": Rules.RARITY_COSTS[rarity],
		"sold": false, "locked": false}


## Giá + độ hiếm của thẻ Thiên Phú theo mốc SẮP mua của vũ khí đó (đã đủ mốc thì để nguyên – thẻ không mua được nữa).
func _price_talent_offer(offer: Dictionary) -> void:
	var w := StringName(String(offer.get("weapon", "")))
	var lv := int(weapon_talents.get(w, 0))
	if lv >= Rules.MAX_TALENT:
		return
	var tdef: Resource = Catalog.talent(w)
	offer["rarity"] = int(tdef.tier_rarities[lv]) if tdef != null else 0
	offer["cost"] = Rules.talent_cost(lv)


## Mốc Thiên Phú vừa đổi (mua / nạp bản lưu): mọi thẻ Thiên Phú còn trong quầy, kể cả ô đang khóa, tính lại giá.
func _reprice_talent_offers() -> void:
	for o in locked_shop_offers:
		if o is Dictionary and String(o.get("kind", "")) == "talent" and not bool(o.get("sold", false)):
			_price_talent_offer(o)


## Thẻ chỉ số đã cộng đủ mức tối đa (chỉ tính phần thẻ cộng mãi, không tính đồ – đồ tháo ra được).
func stat_card_full(id: String) -> bool:
	var card: Resource = Catalog.stat_card(id)
	if card == null:
		return false
	for key in card.stats_for(0):
		if not Rules.STAT_CAPS.has(String(key)) or get_stat_bonus(String(key)) < Rules.STAT_CAPS[String(key)] - 0.0001:
			return false
	return true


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
			_receive_bought_item(String(offer.id))
		"talent":
			var w := StringName(String(offer.weapon))
			if not unlocked_weapons.has(w) or int(weapon_talents.get(w, 0)) >= Rules.MAX_TALENT:
				return false
			spend_gold(cost)
			weapon_talents[w] = int(weapon_talents.get(w, 0)) + 1
		"stat":
			if stat_card_full(String(offer.id)):
				return false
			spend_gold(cost)
			var card: Resource = Catalog.stat_card(String(offer.id))
			if card != null:
				var stats: Dictionary = card.stats_for(int(offer.rarity))
				for key in stats:
					add_stat_bonus(String(key), stats[key])
		_:
			return false
	offer["sold"] = true
	offer["locked"] = false
	_reprice_talent_offers()
	_after_shop_action()
	return true


func _can_shop() -> bool:
	return is_active and state == RunState.SHOP


func _after_shop_action() -> void:
	shop_changed.emit()
	save_run()


# --- Trang bị & Kho đồ ---------------------------------------------------------

## Mua món này có chỗ để không: ô đồ còn trống, hoặc túi nhận được.
func _can_receive_item(id: String) -> bool:
	return not auto_slot_for(id).is_empty() or _bag_can_take(id)


## Túi còn ô, hoặc món này là bản thứ ba nên gộp ngay.
func _bag_can_take(id: String) -> bool:
	if bench_items.size() < Rules.BENCH_SIZE:
		return true
	return Rules.count_copies(_containers(_weapon_priority()), id, 1) >= 2


## Ô trống mà món `id` tự lắp vào khi mua: vũ khí hợp với nó (đang cầm trước), rồi ô Echo Chính (món chung).
## {"zone", "weapon", "index"}; rỗng = hết chỗ, để trong túi.
func auto_slot_for(id: String) -> Dictionary:
	return auto_slot(id, _weapon_priority(), weapon_items, main_echo != "" and echo_item == null)


static func auto_slot(id: String, order: Array, items: Dictionary, echo_free: bool) -> Dictionary:
	var def: Resource = Catalog.item(id)
	if def == null:
		return {}
	for w in order:
		var n: int = (items.get(w, []) as Array).size()
		if n < Rules.WEAPON_SLOTS and Rules.item_effect_active_for_weapon(def.tags, w):
			return {"zone": "weapon", "weapon": w, "index": n}
	return {"zone": "echo", "index": 0} if echo_free and Rules.item_is_universal(def.tags) else {}


## Mua xong: gộp sao nếu đủ ba bản, rồi lắp luôn vào ô trống hợp nhất; hết ô thì nằm trong túi. Món ghép từ hai vũ khí
## khác nhau thì để trong túi cho người chơi chọn (loc.choose) – quên lắp thì `start_combat` tự lắp.
func _receive_bought_item(id: String) -> void:
	bench_items.append(Rules.make_item(id, 1))
	var events := try_auto_merge_items()
	var loc := {"zone": "bench", "index": bench_items.size() - 1}
	if not events.is_empty():
		loc = (events[-1].loc as Dictionary).duplicate()
	if String(loc.zone) != "bench" or bool(loc.get("choose", false)):
		item_placed.emit(id, loc)
		return
	var to := auto_slot_for(id)
	if not to.is_empty():
		_bench_to_slot(int(loc.index), to)
		loc = to
	item_placed.emit(id, loc)


func _bench_to_slot(index: int, to: Dictionary) -> void:
	var it: Dictionary = bench_items.pop_at(index)
	if String(to.zone) == "echo":
		echo_item = it
		return
	var slots: Array = weapon_items.get(to.weapon, [])
	slots.append(it)
	weapon_items[to.weapon] = slots


## Món ghép còn chờ trong túi mà đã ra sân: lắp vào ô hợp nhất như món mới mua.
func _equip_waiting_items() -> void:
	for w: Dictionary in _waiting_items:
		var at := _find_item(bench_items, w)
		var to := auto_slot_for(String(w.id)) if at >= 0 else {}
		if not to.is_empty():
			_bench_to_slot(at, to)
	_waiting_items = []


static func _find_item(arr: Array, it: Dictionary) -> int:
	return arr.rfind_custom(func(x: Variant) -> bool:
		return x is Dictionary and String(x.id) == String(it.id) and int(x.star) == int(it.star))


## Đếm số bản đang sở hữu của `item_id` (trên Vũ khí, Echo Chính và Kho); star = -1 đếm mọi sao.
func count_owned_copies(item_id: String, star: int = -1) -> int:
	var n := 0
	for arr in _containers(_weapon_priority()):
		for it in arr:
			if it is Dictionary and String(it.get("id", "")) == item_id:
				if star < 0 or int(it.get("star", 1)) == star:
					n += 1
	return n


func add_item_to_bench(id: String, star: int = 1) -> bool:
	if Catalog.item(id) == null:
		return false
	if bench_items.size() >= Rules.BENCH_SIZE and not (star == 1 and _bag_can_take(id)):
		return false
	bench_items.append(Rules.make_item(id, star))
	try_auto_merge_items()
	return true


## Gộp ba bản giống nhau. Sự kiện: {id, star, loc (chỗ món gộp nằm), from (các ô vũ khí / Echo / túi góp bản)}.
func try_auto_merge_items() -> Array:
	var order := _weapon_priority()
	var containers := _containers(order)
	var before := containers.map(func(c: Array) -> Array: return c.duplicate(true))
	var events := Rules.merge_items(containers)
	if events.is_empty():
		return events
	for e in events:
		e["from"] = _merge_sources(order, before, e)
		_settle_merged(order, containers, before, e)
	_write_back_containers(order, containers)
	for e in events:
		var ci := int(e.container)
		var loc := _describe_container(order, ci)
		var arr: Array = bench_items if String(loc.zone) == "bench" else ([echo_item] if String(loc.zone) == "echo" else weapon_items[order[ci]])
		loc["index"] = maxi(_find_item(arr, e), 0)
		if bool(e.get("choose", false)):
			loc["choose"] = true
			_waiting_items.append({"id": e.id, "star": e.star})
		e["loc"] = loc
	items_merged.emit(events)
	return events


## Ô đang giữ các bản góp vào món gộp `e` (bản thấp sao hơn), trước khi gộp.
func _merge_sources(order: Array[StringName], before: Array, e: Dictionary) -> Array:
	var out: Array = []
	for ci in before.size():
		for i in before[ci].size():
			var it: Dictionary = before[ci][i]
			if String(it.id) == String(e.id) and int(it.star) < int(e.star):
				out.append(_describe_container(order, ci).merged({"index": i, "container": ci}))
	return out


## Món gộp nằm đâu: vũ khí (hợp với nó) giữ nhiều bản nhất; hai chỗ giữ bằng nhau → vào túi cho người chơi chọn,
## túi đầy thì lên vũ khí đang cầm (hoặc vũ khí đầu tiên có bản đó).
func _settle_merged(order: Array[StringName], containers: Array, before: Array, e: Dictionary) -> void:
	var tags: PackedStringArray = Catalog.item(String(e.id)).tags
	var homes: Array[int] = []      # các chỗ cùng giữ nhiều bản nhất
	var count := {}
	for s: Dictionary in e.from:
		var ci := int(s.container)
		var ok := Rules.item_effect_active_for_weapon(tags, order[ci]) if ci < order.size() else ci == order.size()
		if ok:
			count[ci] = int(count.get(ci, 0)) + 1
	for ci: int in count:
		if count[ci] == count.values().max():
			homes.append(ci)
	var bag := containers.size() - 1
	var to := int(e.container)
	if homes.size() == 1:
		to = homes[0]
	elif homes.size() > 1:
		to = bag if Rules.compact(containers[bag]).size() < Rules.BENCH_SIZE else homes[0]
		e["choose"] = to == bag
	if to == int(e.container):
		return
	var from: Array = containers[int(e.container)]
	var at := _find_item(from, e)
	if at < 0:
		return      # đã gộp tiếp lên nấc trên
	(containers[to] as Array).append(from[at])
	from[at] = null
	e["container"] = to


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
	out.append([echo_item] if echo_item != null else [])
	out.append(bench_items.duplicate())
	return out


func _write_back_containers(order: Array[StringName], containers: Array) -> void:
	var ci := 0
	for w in order:
		weapon_items[w] = Rules.compact(containers[ci])
		ci += 1
	var echo_arr: Array = Rules.compact(containers[ci])
	echo_item = echo_arr[0] if not echo_arr.is_empty() else null
	ci += 1
	bench_items = Rules.compact(containers[ci])


func _describe_container(order: Array[StringName], ci: int) -> Dictionary:
	if ci < order.size():
		return {"zone": "weapon", "weapon": order[ci]}
	return {"zone": "echo" if ci == order.size() else "bench"}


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


## Lắp Trang bị từ Kho Dự Bị vào ô Trang bị riêng của Echo Chính (đã có đồ → đổi chỗ).
func equip_echo_from_bench(bench_index: int) -> bool:
	if not _can_manage_items() or bench_index < 0 or bench_index >= bench_items.size():
		return false
	if main_echo == "":
		return false
	var old = echo_item
	echo_item = bench_items[bench_index]
	bench_items.remove_at(bench_index)
	if old != null:
		bench_items.insert(mini(bench_index, bench_items.size()), old)
	try_auto_merge_items()
	_after_item_action()
	return true


func unequip_echo() -> bool:
	if not _can_manage_items() or bench_items.size() >= Rules.BENCH_SIZE or echo_item == null:
		return false
	bench_items.append(echo_item)
	echo_item = null
	_after_item_action()
	return true


## Di chuyển hoặc hoán đổi Trang bị giữa Kho Dự Bị / Ô Vũ khí / Ô Đồ Echo (dùng cho kéo thả & click).
## loc = {"zone": "bench"|"weapon"|"echo", "weapon": StringName?, "index": int}
func swap_or_move_item(src: Dictionary, dst: Dictionary) -> bool:
	if not _can_manage_items():
		return false
	var s_zone := String(src.get("zone", ""))
	var d_zone := String(dst.get("zone", ""))
	if s_zone == d_zone and s_zone == "echo":
		return false
	if s_zone == "bench" and d_zone == "weapon":
		var w := StringName(String(dst.get("weapon", "")))
		var si := int(src.get("index", -1))
		var di := int(dst.get("index", -1))
		var slots: Array = weapon_items.get(w, [])
		if si < 0 or si >= bench_items.size() or not unlocked_weapons.has(w):
			return false
		if di >= 0 and di < slots.size():
			var old = slots[di]
			slots[di] = bench_items[si]
			bench_items[si] = old
			weapon_items[w] = slots
			try_auto_merge_items()
			_after_item_action()
			return true
		return equip_from_bench(si, w)
	if s_zone == "weapon" and d_zone == "bench":
		return unequip_to_bench(StringName(String(src.get("weapon", ""))), int(src.get("index", -1)))
	if s_zone == "bench" and d_zone == "echo":
		return equip_echo_from_bench(int(src.get("index", -1)))
	if s_zone == "echo" and d_zone == "bench":
		return unequip_echo()
	if s_zone == "weapon" and d_zone == "echo":
		if main_echo == "":
			return false
		var w := StringName(String(src.get("weapon", "")))
		var si := int(src.get("index", -1))
		var slots: Array = weapon_items.get(w, [])
		if si < 0 or si >= slots.size():
			return false
		var old_echo = echo_item
		echo_item = slots[si]
		if old_echo != null:
			slots[si] = old_echo
		else:
			slots.remove_at(si)
		weapon_items[w] = slots
		try_auto_merge_items()
		_after_item_action()
		return true
	if s_zone == "echo" and d_zone == "weapon":
		if echo_item == null:
			return false
		var w := StringName(String(dst.get("weapon", "")))
		var di := int(dst.get("index", -1))
		if not unlocked_weapons.has(w):
			return false
		var slots: Array = weapon_items.get(w, [])
		if di >= 0 and di < slots.size():
			var tmp = slots[di]
			slots[di] = echo_item
			echo_item = tmp
			weapon_items[w] = slots
			try_auto_merge_items()
			_after_item_action()
			return true
		if slots.size() < Rules.WEAPON_SLOTS:
			slots.append(echo_item)
			weapon_items[w] = slots
			echo_item = null
			try_auto_merge_items()
			_after_item_action()
			return true
		return false
	if s_zone == "weapon" and d_zone == "weapon":
		var sw := StringName(String(src.get("weapon", "")))
		var dw := StringName(String(dst.get("weapon", "")))
		var si := int(src.get("index", -1))
		var di := int(dst.get("index", -1))
		if not unlocked_weapons.has(sw) or not unlocked_weapons.has(dw):
			return false
		var s_slots: Array = weapon_items.get(sw, [])
		var d_slots: Array = weapon_items.get(dw, [])
		if si < 0 or si >= s_slots.size():
			return false
		if sw == dw:
			if di >= 0 and di < d_slots.size() and di != si:
				var tmp = d_slots[di]
				d_slots[di] = s_slots[si]
				s_slots[si] = tmp
				weapon_items[sw] = s_slots
				_after_item_action()
				return true
			return false
		if di >= 0 and di < d_slots.size():
			var tmp2 = d_slots[di]
			d_slots[di] = s_slots[si]
			s_slots[si] = tmp2
			weapon_items[sw] = s_slots
			weapon_items[dw] = d_slots
			_after_item_action()
			return true
		if d_slots.size() < Rules.WEAPON_SLOTS:
			d_slots.append(s_slots[si])
			s_slots.remove_at(si)
			weapon_items[sw] = s_slots
			weapon_items[dw] = d_slots
			_after_item_action()
			return true
		return false
	if s_zone == "bench" and d_zone == "bench":
		var si := int(src.get("index", -1))
		var di := int(dst.get("index", -1))
		if si >= 0 and si < bench_items.size() and di >= 0 and di < bench_items.size() and si != di:
			var tmp3 = bench_items[di]
			bench_items[di] = bench_items[si]
			bench_items[si] = tmp3
			_after_item_action()
			return true
	return false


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


## Bán thẳng món đang lắp trên vũ khí hoặc Echo Chính (tiện khi kéo thả vào vùng Bán).
func sell_equipped_item(loc: Dictionary) -> int:
	if not _can_manage_items():
		return 0
	var zone := String(loc.get("zone", ""))
	if zone == "bench":
		return sell_bench_item(int(loc.get("index", -1)))
	var it: Variant = null
	if zone == "echo":
		if echo_item == null:
			return 0
		it = echo_item
		echo_item = null
	elif zone == "weapon":
		var w := StringName(String(loc.get("weapon", "")))
		var idx := int(loc.get("index", -1))
		var slots: Array = weapon_items.get(w, [])
		if idx < 0 or idx >= slots.size():
			return 0
		it = slots[idx]
		slots.remove_at(idx)
		weapon_items[w] = slots
	if it == null:
		return 0
	var def: Resource = Catalog.item(String(it.id))
	var price := Rules.sell_price(int(def.cost) if def != null else 0, int(it.star))
	add_gold(price)
	_after_item_action()
	return price


func _can_manage_items() -> bool:
	return is_active and (state == RunState.SHOP or state == RunState.SELECT_WEAPON \
			or state == RunState.SELECT_AUGMENT or state == RunState.SELECT_ECHO)


func _after_item_action() -> void:
	shop_changed.emit()
	save_run()


# --- Save / Resume (SAVE_VERSION = 2) ------------------------------------------

func _resume_state_for(s: int) -> int:
	match s:
		RunState.COMBAT_WAVE, RunState.BOSS_COMBAT, RunState.REVIVE_PROMPT:
			return RunState.SHOP
	return s


func to_save_dict() -> Dictionary:
	return {
		"version": SAVE_VERSION,
		"state": STATE_NAMES[_resume_state_for(state)],
		"stage": stage,
		"round": round_index,
		"stage_boss": String(stage_boss),
		"last_boss": String(last_boss),
		"gold": gold,
		"win_streak": win_streak,
		"best_win_streak": best_win_streak,
		"shop_level": shop_level,
		"shop_exp": shop_exp,
		"reroll_free_tokens": reroll_free_tokens,
		"locked_shop_offers": locked_shop_offers.duplicate(true),
		"unlocked_weapons": _names_to_strings(unlocked_weapons),
		"current_weapon": String(current_weapon),
		"weapon_talents": _talents_to_save(),
		"weapon_items": _weapon_items_to_save(),
		"bench_items": bench_items.duplicate(true),
		"active_augments": _copy_untyped(active_augments),
		"unlocked_echoes": _copy_untyped(unlocked_echoes),
		"main_echo": main_echo,
		"sub_echoes": _copy_untyped(sub_echoes),
		"echo_item": echo_item.duplicate(true) if echo_item is Dictionary else null,
		"player_hp": player_hp,
		"player_max_hp": player_max_hp,
		"ultimate_charge": ultimate_charge,
		"revives_used": revives_used,
		"bosses_defeated": bosses_defeated,
		"boss_log": boss_log.duplicate(),
		"gold_spent_after_midas": gold_spent_after_midas,
		"stat_bonuses": stat_bonuses.duplicate(true),
		"total_gold_earned": total_gold_earned,
		"total_gold_spent": total_gold_spent,
		"weapon_choices": _names_to_strings(weapon_choices),
		"augment_choices": _copy_untyped(augment_choices),
		"augment_rerolls_used": _copy_untyped(augment_rerolls_used),
		"echo_choices": _copy_untyped(echo_choices),
		"echo_rerolls_used": _copy_untyped(echo_rerolls_used),
	}


func _compute_item_max_hp() -> int:
	var hp_add := 0.0
	for w in unlocked_weapons:
		var ratio := 1.0 if w == current_weapon else (0.3 if has_augment("omni_weapon") else 0.0)
		if ratio <= 0.0:
			continue
		for it in weapon_items.get(w, []):
			if not (it is Dictionary):
				continue
			var def: Resource = Catalog.item(String(it.get("id", "")))
			if def != null and "base_stats" in def:
				hp_add += float(def.base_stats.get("max_hp", 0.0)) * Rules.star_mult(int(it.get("star", 1))) * ratio
	if echo_item is Dictionary:
		var eid := String(echo_item.get("id", ""))
		if eid in ["badge_endurance", "vampiric_blade", "phoenix_heart"]:
			var edef: Resource = Catalog.item(eid)
			if edef != null and "base_stats" in edef:
				hp_add += float(edef.base_stats.get("max_hp", 0.0)) * Rules.star_mult(int(echo_item.get("star", 1))) * 0.5
	return maxi(roundi(hp_add), 0)


func _copy_untyped(src: Array) -> Array:
	var out: Array = []
	for v in src:
		out.append(v)
	return out


func from_save_dict(d: Dictionary) -> bool:
	if int(d.get("version", -1)) != SAVE_VERSION:
		return false
	var state_idx := STATE_NAMES.find(String(d.get("state", "")))
	if state_idx <= RunState.INACTIVE or state_idx == RunState.RUN_SUMMARY:
		return false
	_reset_run_state()
	stage = maxi(int(d.get("stage", 1)), 1)
	round_index = clampi(int(d.get("round", 1)), 1, ROUNDS_PER_STAGE)
	stage_boss = StringName(String(d.get("stage_boss", "")))
	last_boss = StringName(String(d.get("last_boss", "")))
	gold = maxi(int(d.get("gold", 0)), 0)
	win_streak = maxi(int(d.get("win_streak", 0)), 0)
	best_win_streak = maxi(int(d.get("best_win_streak", 0)), win_streak)
	shop_level = clampi(int(d.get("shop_level", 1)), 1, Rules.SHOP_MAX_LEVEL)
	shop_exp = maxi(int(d.get("shop_exp", 0)), 0)
	reroll_free_tokens = maxi(int(d.get("reroll_free_tokens", 0)), 0)
	locked_shop_offers = (d.get("locked_shop_offers", []) as Array).duplicate(true)
	for o in locked_shop_offers:
		if o is Dictionary and not o.has("locked"):
			o["locked"] = false
		if o is Dictionary and String(o.get("id", "")) in ["stat_atk_speed", "stat_move_stamina"]:
			o["id"] = "stat_lifesteal"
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
	_reprice_talent_offers()
	bench_items = _sanitize_items(d.get("bench_items", []), Rules.BENCH_SIZE)
	for a in d.get("active_augments", []):
		active_augments.append(String(a))
	for eid in d.get("unlocked_echoes", []):
		var se := String(eid)
		if Catalog.echo(se) != null and not unlocked_echoes.has(se) and unlocked_echoes.size() < Rules.MAX_ECHOES:
			unlocked_echoes.append(se)
	main_echo = String(d.get("main_echo", ""))
	if main_echo != "" and not unlocked_echoes.has(main_echo):
		main_echo = ""
	for sid in d.get("sub_echoes", []):
		var ss := String(sid)
		if unlocked_echoes.has(ss) and ss != main_echo and not sub_echoes.has(ss) and sub_echoes.size() < Rules.MAX_SUB_ECHOES:
			sub_echoes.append(ss)
	if main_echo == "" and not unlocked_echoes.is_empty():
		main_echo = unlocked_echoes[0]
		sub_echoes.erase(main_echo)
	var clean_echo_item := _sanitize_items([d.get("echo_item")] if d.get("echo_item") != null else [], 1)
	echo_item = clean_echo_item[0] if not clean_echo_item.is_empty() else null
	player_max_hp = maxi(int(d.get("player_max_hp", Rules.START_MAX_HP)), 1)
	player_hp = clampi(int(d.get("player_hp", player_max_hp)), 1, player_max_hp + _compute_item_max_hp())
	ultimate_charge = clampf(float(d.get("ultimate_charge", 0.0)), 0.0, 100.0)
	revives_used = maxi(int(d.get("revives_used", 0)), 0)
	bosses_defeated = maxi(int(d.get("bosses_defeated", 0)), 0)
	boss_log = []
	for k in d.get("boss_log", []):
		boss_log.append(String(k))
	# bản lưu cũ chưa ghi Boss đã hạ: 4 Giai đoạn đầu suy được từ thứ tự vũ khí
	if boss_log.is_empty():
		for i in mini(bosses_defeated, unlocked_weapons.size()):
			boss_log.append(String(WEAPON_BOSS.get(unlocked_weapons[i], &"")))
	gold_spent_after_midas = maxi(int(d.get("gold_spent_after_midas", 0)), 0)
	stat_bonuses = _upgrade_stats(d.get("stat_bonuses", {}))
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
	for ec in d.get("echo_choices", []):
		echo_choices.append(String(ec))
	for eb in d.get("echo_rerolls_used", []):
		echo_rerolls_used.append(bool(eb))
	while echo_rerolls_used.size() < echo_choices.size():
		echo_rerolls_used.append(false)
	# bản lưu trước khi có Boss theo vũ khí: GĐ 1–4 lấy theo vũ khí đã chọn, GĐ 5+ rút ngẫu nhiên
	if stage_boss == &"" and STATE_NAMES[state_idx] != "SELECT_WEAPON":
		stage_boss = boss_kind()
		if stage_boss == &"":
			stage_boss = _roll_random_boss()
	is_active = true
	state = RunState.INACTIVE
	_set_state(state_idx)
	return true


## Bản lưu trước 12/2026 còn tốc đánh / tốc chạy / thể lực → quy sang Hút máu (thẻ 6% tốc đánh ≈ thẻ 2% hút máu).
func _upgrade_stats(src: Dictionary) -> Dictionary:
	var out := src.duplicate(true)
	var speed := float(out.get("atk_speed_pct", 0.0)) + float(out.get("move_speed_pct", 0.0))
	for k in ["atk_speed_pct", "move_speed_pct", "max_stamina"]:
		out.erase(k)
	if speed > 0.0:
		out["lifesteal_pct"] = float(out.get("lifesteal_pct", 0.0)) + roundf(speed * 30.0) / 100.0
	return out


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


func get_saved_run_summary() -> Dictionary:
	if not has_saved_run():
		return {}
	return {"stage": int(_save().get_value(SECTION_RUN, "stage", 1)),
		"round": int(_save().get_value(SECTION_RUN, "round", 1))}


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
		"best_win_streak": int(_save().get_value(SECTION_RECORD, "best_win_streak", 0)),
	}


func _is_better_than_record(s: int, r: int) -> bool:
	var rec := get_record()
	return s > int(rec.best_stage) or (s == int(rec.best_stage) and r > int(rec.best_round))


func _update_record_best() -> void:
	if _is_better_than_record(stage, round_index):
		_set_record_value("best_stage", stage)
		_set_record_value("best_round", round_index)
	var rec := get_record()
	if best_win_streak > int(rec.best_win_streak):
		_set_record_value("best_win_streak", best_win_streak)


func _set_record_value(key: String, value: int) -> void:
	_save().set_value(SECTION_RECORD, key, value)


func _save() -> Node:
	return (Engine.get_main_loop() as SceneTree).root.get_node("SaveManager")


# --- Vòng xoay Boss -----------------------------------------------------------------

func _roll_random_boss() -> StringName:
	var pool: Array[StringName] = []
	for k in RANDOM_BOSSES:
		if k != last_boss:
			pool.append(k)
	return pool[rng.randi_range(0, pool.size() - 1)] if not pool.is_empty() else RANDOM_BOSSES[0]


## Boss của Giai đoạn `p_stage` (−1 = hiện tại). GĐ ≤ 4 đã chọn vũ khí → theo vũ khí; GĐ hiện tại → `stage_boss`;
## GĐ chưa biết → &"".
func boss_kind(p_stage: int = -1) -> StringName:
	var s := stage if p_stage < 0 else p_stage
	if s == stage and stage_boss != &"":
		return stage_boss
	if s >= 1 and s <= 4 and unlocked_weapons.size() >= s:
		return WEAPON_BOSS.get(unlocked_weapons[s - 1], &"")
	if s == stage - 1 and last_boss != &"":
		return last_boss
	return &""


func boss_name(p_stage: int = -1) -> String:
	return boss_name_of(boss_kind(p_stage))


static func boss_name_of(kind: StringName) -> String:
	return String((BOSS_INFO.get(kind, {}) as Dictionary).get("name", "?"))


## Tên Boss người chơi sẽ gặp nếu chọn vũ khí `weapon` ở Giai đoạn 1–4 (màn chọn vũ khí).
func boss_name_for_weapon(weapon: StringName) -> String:
	return boss_name_of(WEAPON_BOSS.get(weapon, &""))


func boss_of_weapon(weapon: StringName) -> StringName:
	return WEAPON_BOSS.get(weapon, &"")


func boss_scene(p_stage: int = -1) -> String:
	return String((BOSS_INFO.get(boss_kind(p_stage), {}) as Dictionary).get("scene", ""))


func boss_in_arena(p_stage: int = -1) -> bool:
	return boss_scene(p_stage) == ARENA_SCENE


func go_to_boss_scene() -> bool:
	if not is_active or state != RunState.BOSS_COMBAT or boss_in_arena():
		return false
	var path := boss_scene()
	if not ResourceLoader.exists(path):
		return false
	get_tree().paused = false
	get_tree().change_scene_to_file(path)
	return true


func return_to_arena() -> bool:
	return enter_arena()


var _watched_scene: Node = null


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
