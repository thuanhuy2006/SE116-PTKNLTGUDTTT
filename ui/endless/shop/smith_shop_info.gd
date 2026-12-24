extends RefCounted

## Chữ và số liệu của Quầy Bác Thợ Rèn (không vẽ gì): chỉ số Foxy, số "sau khi mua", mô tả món.
## `focus` = thứ người chơi đang xem:
##   {"kind": "offer", "index"} · {"kind": "item", "loc": {zone, weapon, index}} · {"kind": "talent", "weapon"}
##   {"kind": "echo", "id"} · {"kind": "augment", "id"} · {} (không chọn gì)

const Rules := preload("res://data/endless/endless_rules.gd")
const Catalog := preload("res://data/endless/endless_catalog.gd")
const RunManager := preload("res://autoload/endless_run_manager.gd")

const WEAPON_NAMES := {"Sword": "Kiếm", "Fan": "Quạt", "Gun": "Súng", "Hammer": "Búa"}
## Món phòng thủ: đeo cho Echo thì truyền 50% sang Foxy (khớp EndlessCombatModifier).
const ECHO_DEFENSIVE_ITEMS: Array[String] = ["badge_endurance", "vampiric_blade", "phoenix_heart"]

## Hàng chỉ số ở cột Foxy: [khóa, tên, biểu tượng, hậu tố, luôn hiện]. Hàng "không luôn hiện" chỉ ra khi khác 0.
const STAT_ROWS := [
	["max_hp", "Máu", "stat_max_hp", "", true],
	["atk_pct", "Sát thương", "stat_atk", "%", true],
	["crit_pct", "Chí mạng", "stat_crit_rate", "%", true],
	["crit_dmg_pct", "ST chí mạng", "stat_crit_dmg", "%", true],
	["lifesteal_pct", "Hút máu", "stat_lifesteal", "%", true],
	["energy_pct", "Hồi năng lượng", "stat_passive", "%", true],
	["dr_pct", "Giảm ST nhận", "stat_damage_reduction", "%", false],
	["energy_bonus", "Năng lượng thêm", "stat_energy_bonus", "", false],
	["stamina_bonus", "Thể lực thêm", "swift_feather", "", false],
]

## Hàng có mức tối đa → khóa trong Rules.STAT_CAPS
const CAP_ROWS := {"crit_pct": "crit_rate", "lifesteal_pct": "lifesteal_pct", "energy_pct": "passive_gain_pct", "dr_pct": "damage_reduction"}

## chỉ số nền → [tên trong câu "+6% ...", là phần trăm]
const STAT_WORDS := {
	"max_hp": ["máu", false], "atk_pct": ["sát thương", true], "lifesteal_pct": ["hút máu", true],
	"crit_rate": ["chí mạng", true], "crit_dmg": ["ST chí mạng", true],
	"passive_gain_pct": ["hồi năng lượng", true],
}

## Câu công dụng theo effect_id: {khóa} = số của đúng số sao đang có; {khóa%} = phần trăm.
const EFFECTS := {
	"armor_pen": "Bỏ qua {armor_pen%} giáp của quái, đánh tinh anh và trùm mạnh hơn {elite_boss_bonus%}.",
	"damage_reduction": "Giảm {reduction%} sát thương nhận vào.",
	"passive_cost_reduction": "Chiêu E và đòn giữ tốn ít hơn {reduction} năng lượng.",
	"missing_hp_damage": "Quái càng ít máu càng đau: thêm {ratio%} số máu nó đã mất.",
	"fan_cyclone_regen": "Chiêu E và đòn giữ hút quái mạnh hơn {pull_bonus%}, hồi {heal_pct_per_sec%} máu mỗi giây.",
	"fan_gale_slash": "Gió đẩy quái xa hơn {push_bonus%}, vệt gió cắt thêm {proc_atk%} sát thương.",
	"burn": "Đốt quái trúng đòn {proc_atk_per_sec%} sát thương mỗi giây, trong 3 giây.",
	"slow": "Quái trúng đòn chậm đi {slow%} trong 2 giây.",
	"gun_mag_burst": "Băng đạn thêm {bonus_ammo} viên, viên cuối mạnh hơn {last_shot_bonus%}.",
	"gun_ricochet": "Đạn nảy sang {bounces} quái gần, gây {ratio%} sát thương.",
	"hammer_crush_cc": "Búa làm chậm lâu hơn {slow_duration_bonus%}. Quái đang chậm hoặc choáng chịu thêm {cc_bonus_dmg%}.",
	"hammer_aftershock": "Chiêu E và đòn giữ nổ thêm một vòng, gây {proc_atk%} sát thương.",
	"chain_lightning": "Cứ 4 đòn phóng tia sét sang 2 quái gần, gây {proc_atk%} sát thương.",
	"cheat_death": "Mỗi trận cứu Foxy một lần: hồi {heal_ratio%} máu và đẩy lùi quái.",
	"crit_wind_burst": "Đòn chí mạng nổ gió quanh quái, gây {proc_atk%} sát thương.",
	"dash_atk": "Lướt xong đánh mạnh hơn {atk_bonus%} trong 2,5 giây.",
	"sword_phantom_follow": "Chém lướt và chiêu E có {chance%} cơ hội ra thêm kiếm ảnh, gây {proc_atk%} sát thương.",
	"sword_finisher": "Nhát cuối combo mạnh hơn {finisher_bonus%} và hồi {passive_gain} năng lượng.",
	"lifesteal": "Hồi máu bằng {ratio%} sát thương gây ra.",
	"true_damage_basic": "Đòn thường gây thêm {true_damage} sát thương, giáp không cản được.",
}
## Dòng thứ hai trên thẻ hàng cho món chỉ có một chỉ số nền.
const CARD_EXTRA := {
	"armor_pen": "Xuyên giáp {armor_pen%}", "damage_reduction": "−{reduction%} ST nhận", "passive_cost_reduction": "Chiêu −{reduction} năng lượng",
	"burn": "Đốt cháy quái", "cheat_death": "Cứu mạng 1 lần", "lifesteal": "Hút máu {ratio%}", "true_damage_basic": "+{true_damage} ST chuẩn",
}

const TALENT_TITLES: Array[String] = ["Đòn thường", "Nhịp đánh", "Chiêu E", "Đòn giữ", "Chiêu R"]
const TALENT_CARDS := {
	"Sword": [["Đòn thường +20%", "thêm sóng kiếm"], ["Chém nhanh +12%", "+1 năng lượng mỗi đòn"], ["Bão kiếm +25%", "rộng hơn 30%"], ["Đòn giữ −2 năng lượng", "thêm 1 nhát nổ"], ["Chiêu R +45%", ""]],
	"Fan": [["Đòn thường +20%", "gió rộng hơn 25%"], ["Tốc chạy +15%", "+1 năng lượng mỗi đòn"], ["Lốc xoáy +35%", "lâu hơn 2 giây"], ["Đòn giữ −2 năng lượng", "làm quái yếu đi"], ["Chiêu R", "thêm 2 lốc nhỏ"]],
	"Gun": [["Băng đạn +8 viên", "nạp nhanh +30%"], ["Bắn nhanh +18%", "đạn thường +15%"], ["Đạn cường hóa +25%", "xuyên thêm 1 quái"], ["Đòn giữ −2 năng lượng", "tụ nhanh +25%"], ["Chiêu R +45%", "nạp đầy đạn"]],
	"Hammer": [["Đòn thường +25%", "chậm lâu hơn"], ["Thu búa nhanh +25%", "+2 năng lượng mỗi đòn"], ["Chấn động +30%", "thêm 2 nhịp nổ"], ["Đòn giữ rộng +35%", "choáng 1,2 giây"], ["Chiêu R", "để lại dung nham"]],
}


static func odds(level: int) -> Array:
	return Rules.shop_level_odds(level).map(func(x: float) -> int: return roundi(x * 100.0))


# --- Chỉ số ------------------------------------------------------------------------------------

## Chỉ số đang có. Trong sân lấy số thật từ EndlessCombatModifier, ngoài ra tự tính từ dữ liệu run.
static func stats(run: Node) -> Dictionary:
	var out := _compute(_snapshot(run))
	var mod = run.get("combat_modifier")
	if mod != null and is_instance_valid(mod):
		out.max_hp = int(run.get("player_max_hp")) + int(mod.get("item_max_hp"))
		out.atk_pct = roundi(float(mod.get("atk_mult")) * 100.0)
		out.crit_pct = roundi(float(mod.get("crit_chance")) * 100.0)
		out.crit_dmg_pct = roundi(float(mod.get("crit_dmg")) * 100.0)
		out.stamina_bonus = roundi(float(mod.get("max_stamina_bonus")))
		out.dr_pct = roundi(float(mod.get("damage_reduction")) * 100.0)
		out.lifesteal_pct = roundi(float(mod.get("lifesteal_ratio")) * 100.0)
		out.energy_pct = roundi(float(mod.get("passive_gain_mult")) * 100.0)
		out.energy_bonus = int(mod.get("max_passive")) - 20
	return out


## Số cao nhất một hàng chỉ số lên được (−1 = không giới hạn).
static func row_cap(row: String) -> int:
	if not CAP_ROWS.has(row):
		return -1
	return roundi(Rules.STAT_CAPS[CAP_ROWS[row]] * 100.0) + (100 if row == "energy_pct" else 0)


## Câu nói về mức tối đa trên thẻ chỉ số ("" = chỉ số không giới hạn).
static func cap_note(run: Node, id: String) -> String:
	var add: Dictionary = Catalog.stat_card(id).call("stats_for", 0)
	var row := ""
	for r: String in CAP_ROWS:
		if add.has(CAP_ROWS[r]):
			row = r
	if row == "":
		return ""
	var cap := row_cap(row)
	if bool(run.call("stat_card_full", id)):
		return "Đã tối đa %d%%, không cần mua thêm." % cap
	var more := " Phần dư đổi một nửa thành ST chí mạng." if row == "crit_pct" else ""
	if int(stats(run)[row]) >= cap:
		return "%s đang ở mức tối đa %d%%.%s" % [WEAPON_NAMES.get(String(run.get("current_weapon")), "Vũ khí này"), cap,
			more if more != "" else " Thẻ này chỉ có ích cho vũ khí khác."]
	return "Tối đa %d%%.%s" % [cap, more]


## Chỉ số sau khi mua / lắp món đang xem vào vũ khí đang cầm. Rỗng = không đổi gì.
static func stats_if(run: Node, focus: Dictionary) -> Dictionary:
	var base := _snapshot(run)
	var next := _snapshot(run)
	if not _apply_focus(run, next, focus):
		return {}
	var a := _compute(base)
	var b := _compute(next)
	var now := stats(run)
	var changed := false
	for k: String in now:
		var d := int(b[k]) - int(a[k])
		changed = changed or d != 0
		now[k] = int(now[k]) + d
	return now if changed else {}


static func _snapshot(run: Node) -> Dictionary:
	var echo = run.get("echo_item")
	return {
		"bonuses": (run.get("stat_bonuses") as Dictionary).duplicate(),
		"items": (run.get("weapon_items") as Dictionary).duplicate(true),
		"bench": (run.get("bench_items") as Array).duplicate(true),
		"talents": (run.get("weapon_talents") as Dictionary).duplicate(),
		"echo_item": echo.duplicate() if echo is Dictionary else null,
		"max_hp": int(run.get("player_max_hp")),
		"weapon": StringName(String(run.get("current_weapon"))),
		"unlocked": run.get("unlocked_weapons"),
		"main": String(run.get("main_echo")),
		"subs": run.get("sub_echoes"),
		"augments": run.get("active_augments"),
	}


static func _apply_focus(run: Node, s: Dictionary, focus: Dictionary) -> bool:
	match String(focus.get("kind", "")):
		"offer":
			var o := offer_at(run, int(focus.get("index", -1)))
			if o.is_empty() or bool(o.get("sold", false)):
				return false
			var id := String(o.id)
			match String(o.kind):
				"stat":
					var add: Dictionary = Catalog.stat_card(id).call("stats_for", int(o.rarity))
					for k in add:
						s.bonuses[String(k)] = float(s.bonuses.get(String(k), 0.0)) + float(add[k])
						if String(k) == "max_hp":
							s.max_hp += int(add[k])
					return true
				"talent":
					s.talents[StringName(id)] = int(s.talents.get(StringName(id), 0)) + 1
					return true
				"item":
					s.bench.append(Rules.make_item(id, 1))
					var merged := _merge(run, s)
					return _auto_place(run, s, id) or merged
		"item":
			var loc: Dictionary = focus.get("loc", {})
			if String(loc.get("zone", "")) == "bench":
				return _equip(s, int(loc.get("index", -1)))
	return false


## Món vừa mua (nằm cuối túi, hoặc bản vừa gộp) tự lắp vào ô như EndlessRunManager._receive_bought_item, trên bản sao.
static func _auto_place(run: Node, s: Dictionary, id: String) -> bool:
	var at: int = s.bench.rfind_custom(func(it: Variant) -> bool: return it is Dictionary and String(it.id) == id)
	if at < 0:
		return false
	var loc: Dictionary = RunManager.auto_slot(id, run.call("_weapon_priority"), s.items, s.main != "" and s.echo_item == null)
	if loc.is_empty():
		return false
	if String(loc.zone) == "echo":
		s.echo_item = s.bench.pop_at(at)
		return true
	var slots: Array = s.items.get(loc.weapon, [])
	slots.append(s.bench.pop_at(at))
	s.items[loc.weapon] = slots
	return true


static func _equip(s: Dictionary, bench_index: int) -> bool:
	if bench_index < 0 or bench_index >= s.bench.size() or not s.bench[bench_index] is Dictionary:
		return false
	var it: Dictionary = s.bench[bench_index]
	var slots: Array = s.items.get(s.weapon, [])
	if slots.size() >= Rules.WEAPON_SLOTS or not fits(String(it.id), s.weapon):
		return false
	slots.append(it)
	s.items[s.weapon] = slots
	return true


## Mua thẻ `o` xong thì món đó ghép lên mấy sao (0 = chưa ghép được).
static func star_after_buy(run: Node, o: Dictionary) -> int:
	if String(o.get("kind", "")) != "item" or int(run.call("count_owned_copies", String(o.id), 1)) < 2:
		return 0
	return 3 if int(run.call("count_owned_copies", String(o.id), 2)) >= 2 else 2


## Gộp sao như EndlessRunManager.try_auto_merge_items, trên bản sao.
static func _merge(run: Node, s: Dictionary) -> bool:
	var order: Array = run.call("_weapon_priority")
	var boxes: Array = order.map(func(w: StringName) -> Array: return s.items.get(w, []))
	boxes.append([s.echo_item] if s.echo_item != null else [])
	boxes.append(s.bench)
	if Rules.merge_items(boxes).is_empty():
		return false
	for i in order.size():
		s.items[order[i]] = Rules.compact(boxes[i])
	var e := Rules.compact(boxes[order.size()])
	s.echo_item = e[0] if not e.is_empty() else null
	s.bench = Rules.compact(boxes[order.size() + 1])
	return true


static func _compute(s: Dictionary) -> Dictionary:
	var sum: Dictionary = s.bonuses.duplicate()
	sum.erase("max_hp")      # đã nằm sẵn trong player_max_hp
	var steal := 0.0
	var dr := float(sum.get("damage_reduction", 0.0))
	var omni: bool = (s.augments as Array).has("omni_weapon")
	for w in s.unlocked:
		var held: bool = StringName(w) == s.weapon
		var ratio := 1.0 if held else (0.3 if omni else 0.0)
		for it in (s.items.get(StringName(w), []) if ratio > 0.0 else []):
			if it is Dictionary:
				_add_stats(sum, Catalog.item(String(it.id)).base_stats, Rules.star_mult(int(it.star)) * ratio)
				if held and fits(String(it.id), s.weapon):
					dr += _param(String(it.id), "badge_endurance", "reduction", int(it.star))
					steal += _param(String(it.id), "vampiric_blade", "ratio", int(it.star))
	if s.echo_item is Dictionary and ECHO_DEFENSIVE_ITEMS.has(String(s.echo_item.id)):
		var id := String(s.echo_item.id)
		var star := int(s.echo_item.star)
		_add_stats(sum, Catalog.item(id).base_stats, Rules.star_mult(star) * 0.5)
		dr += _param(id, "badge_endurance", "reduction", star) * 0.5
		steal += _param(id, "vampiric_blade", "ratio", star) * 0.5
	for sid in s.subs:
		var def: Resource = Catalog.echo(String(sid))
		if def != null and String(sid) != s.main:
			_add_stats(sum, def.passive_stats, 1.0)
			dr += float(def.passive_stats.get("damage_reduction", 0.0))
	var crit := float(sum.get("crit_rate", 0.0))
	if (s.augments as Array).has("root_aegis"):
		dr += 0.10
	var cap := Rules.STAT_CAPS
	return {
		"max_hp": s.max_hp + roundi(float(sum.get("max_hp", 0.0))),
		"atk_pct": roundi((1.0 + float(sum.get("atk_pct", 0.0))) * 100.0),
		"crit_pct": roundi(clampf(crit, 0.0, cap.crit_rate) * 100.0),
		"crit_dmg_pct": roundi((Rules.BASE_CRIT_DMG + float(sum.get("crit_dmg", 0.0)) + maxf(crit - cap.crit_rate, 0.0) * Rules.CRIT_OVERFLOW_TO_DMG) * 100.0),
		"energy_pct": roundi((1.0 + minf(float(sum.get("passive_gain_pct", 0.0)), cap.passive_gain_pct)) * 100.0),
		"energy_bonus": 10 if (s.augments as Array).has("endless_passive") else 0,
		"dr_pct": roundi(clampf(dr, 0.0, cap.damage_reduction) * 100.0),
		"lifesteal_pct": roundi(clampf(steal + float(sum.get("lifesteal_pct", 0.0)), 0.0, cap.lifesteal_pct) * 100.0),
		"stamina_bonus": 30 if (s.augments as Array).has("enduring_gladiator") else 0,
	}


static func _add_stats(sum: Dictionary, stats_in: Dictionary, mult: float) -> void:
	for k in stats_in:
		if String(k) != "damage_reduction":
			sum[String(k)] = float(sum.get(String(k), 0.0)) + float(stats_in[k]) * mult


static func _param(id: String, only: String, key: String, star: int) -> float:
	if id != only:
		return 0.0
	var arr: Array = Catalog.item(id).effect_params.get(key, [0.0])
	return float(arr[clampi(star - 1, 0, arr.size() - 1)])


# --- Mô tả ---------------------------------------------------------------------------------------

static func offer_at(run: Node, i: int) -> Dictionary:
	var offers: Array = run.get("locked_shop_offers")
	return offers[i] if i >= 0 and i < offers.size() and offers[i] is Dictionary else {}


static func item_at(run: Node, loc: Dictionary) -> Variant:
	var i := int(loc.get("index", -1))
	var arr: Array = []
	match String(loc.get("zone", "")):
		"bench":
			arr = run.get("bench_items")
		"weapon":
			arr = (run.get("weapon_items") as Dictionary).get(StringName(String(loc.get("weapon", ""))), [])
		"echo":
			return run.get("echo_item")
	return arr[i] if i >= 0 and i < arr.size() else null


## Món hợp với vũ khí (tác dụng riêng hoạt động)?
static func fits(id: String, weapon: StringName) -> bool:
	var def: Resource = Catalog.item(id)
	return def == null or def.tags.is_empty() or Rules.item_effect_active_for_weapon(def.tags, weapon)


## Vũ khí riêng của món ("" = vũ khí nào cũng được).
static func item_weapon(id: String) -> String:
	var def: Resource = Catalog.item(id)
	var tag := String(def.tags[0]).capitalize() if def != null and not def.tags.is_empty() else ""
	return tag if WEAPON_NAMES.has(tag) else ""


static func describe_item(id: String, star: int) -> Dictionary:
	var def: Resource = Catalog.item(id)
	var lines := stat_lines(def.base_stats, Rules.star_mult(star))
	var card := lines.slice(0, 2)
	if card.size() < 2 and CARD_EXTRA.has(String(def.effect_id)):
		card.append(_fill(CARD_EXTRA[String(def.effect_id)], def.effect_params, star))
	var w := item_weapon(id)
	return {"name": String(def.display_name), "icon": id, "rarity": int(def.rarity), "star": star,
		"sub": "Chỉ cho " + WEAPON_NAMES[w] if w != "" else "Mọi vũ khí", "weapon": w,
		"lines": lines, "card_lines": card, "effect": _fill(String(EFFECTS.get(String(def.effect_id), def.description)), def.effect_params, star)}


static func describe_offer(run: Node, o: Dictionary) -> Dictionary:
	var id := String(o.id)
	var out := {}
	match String(o.kind):
		"item":
			out = describe_item(id, 1)
		"stat":
			var def: Resource = Catalog.stat_card(id)
			var lines := stat_lines(def.call("stats_for", int(o.rarity)), 1.0)
			out = {"name": String(def.display_name), "icon": id, "sub": "Cộng mãi cho Foxy", "weapon": "", "lines": lines,
				"card_lines": ["Đã tối đa"] if bool(run.call("stat_card_full", id)) else lines.slice(0, 2), "effect": cap_note(run, id)}
		"talent":
			var lv := int((run.get("weapon_talents") as Dictionary).get(StringName(id), 0))
			out = describe_talent(StringName(id), lv)
			out["name"] = "Đuôi %s thứ %d" % [WEAPON_NAMES[id], mini(lv + 1, Rules.MAX_TALENT)]
			out["card_lines"] = talent_card_lines(StringName(id), mini(lv, Rules.MAX_TALENT - 1))
			out["tails"] = mini(lv + 1, Rules.MAX_TALENT)
	out["rarity"] = int(o.rarity)
	out["cost"] = int(o.cost)
	return out


static func talent_card_lines(weapon: StringName, tier: int) -> Array:
	return (TALENT_CARDS[String(weapon)][tier] as Array).filter(func(x: String) -> bool: return x != "")


## Năm bậc thiên phú của một vũ khí: tiers = [[tên, mô tả, đã có]]
static func describe_talent(weapon: StringName, lv: int) -> Dictionary:
	var def: Resource = Catalog.talent(weapon)
	var tiers: Array = []
	for i in def.tier_descriptions.size():
		tiers.append([TALENT_TITLES[i], String(def.tier_descriptions[i]), i < lv])
	return {"name": "Thiên phú " + WEAPON_NAMES[String(weapon)], "icon": "", "tails": lv, "sub": "", "weapon": String(weapon),
		"rarity": 1, "lines": [], "effect": "", "tiers": tiers}


static func describe_echo(id: String) -> Dictionary:
	var def: Resource = Catalog.echo(id)
	return {"name": String(def.display_name), "echo": id, "icon": "", "sub": "", "weapon": "", "rarity": 1, "lines": [],
		"effect": _after_colon(def.active_description), "passive": _after_colon(def.passive_description)}


## `slot` = thứ tự ô; ô trống thì nói bao giờ có (mỗi giai đoạn 1 → AUGMENT_MAX_STAGE được chọn một Lõi).
static func describe_augment(id: String, slot: int = 0) -> Dictionary:
	if id == "":
		return {"name": "Ô Lõi trống", "icon": "", "sub": "Lõi", "weapon": "", "rarity": 0, "lines": [],
			"effect": "Được chọn một Lõi khi vào giai đoạn %d." % (slot + 1)}
	var def: Resource = Catalog.augment(id)
	return {"name": String(def.display_name), "icon": id, "sub": "Lõi", "weapon": "", "rarity": 3, "lines": [],
		"effect": String(def.description)}


## Mô tả thứ đang xem, rỗng nếu thứ đó không còn (đã bán, đã đổi hàng).
static func describe(run: Node, focus: Dictionary) -> Dictionary:
	match String(focus.get("kind", "")):
		"offer":
			var o := offer_at(run, int(focus.get("index", -1)))
			return {} if o.is_empty() or bool(o.get("sold", false)) else describe_offer(run, o)
		"item":
			var it = item_at(run, focus.get("loc", {}))
			return describe_item(String(it.id), int(it.star)) if it is Dictionary else {}
		"talent":
			var w := StringName(String(focus.get("weapon", "")))
			return describe_talent(w, int((run.get("weapon_talents") as Dictionary).get(w, 0)))
		"echo":
			return describe_echo(String(focus.id))
		"augment":
			return describe_augment(String(focus.id), int(focus.get("index", 0)))
	return {}



static func stat_lines(values: Dictionary, mult: float) -> Array:
	var out: Array = []
	for k in values:
		var w: Array = STAT_WORDS.get(String(k), [String(k), false])
		out.append("+%s %s" % [_num(float(values[k]) * mult, w[1]), w[0]])
	return out


static func _num(v: float, pct: bool) -> String:
	var x := v * 100.0 if pct else v
	var t := str(roundi(x)) if absf(x - roundf(x)) < 0.05 else ("%.1f" % x).replace(".", ",")
	return t + ("%" if pct else "")


static func _fill(text: String, params: Dictionary, star: int) -> String:
	for k in params:
		var raw = params[k]
		var v := float(raw[clampi(star - 1, 0, raw.size() - 1)]) if raw is Array else float(raw)
		text = text.replace("{%s%%}" % k, _num(v, true)).replace("{%s}" % k, _num(v, false))
	return text


static func _after_colon(text: String) -> String:
	return text.get_slice("): ", 1) if text.contains("): ") else text
