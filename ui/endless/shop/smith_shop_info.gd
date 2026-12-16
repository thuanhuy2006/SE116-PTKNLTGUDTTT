extends RefCounted

## Chữ và số liệu của Quầy Bác Thợ Rèn (không vẽ gì): chỉ số Foxy, số "sau khi mua", mô tả món, câu nói của bác.
## `focus` = thứ người chơi đang xem:
##   {"kind": "offer", "index"} · {"kind": "item", "loc": {zone, weapon, index}} · {"kind": "talent", "weapon"}
##   {"kind": "echo", "id"} · {"kind": "augment", "id"} · {} (không chọn gì)

const Rules := preload("res://data/endless/endless_rules.gd")
const Catalog := preload("res://data/endless/endless_catalog.gd")

const WEAPON_NAMES := {"Sword": "Kiếm", "Fan": "Quạt", "Gun": "Súng", "Hammer": "Búa"}
## Món phòng thủ: đeo cho Echo thì truyền 50% sang Foxy (khớp EndlessCombatModifier).
const ECHO_DEFENSIVE_ITEMS: Array[String] = ["badge_endurance", "vampiric_blade", "phoenix_heart"]

## Hàng chỉ số ở cột Foxy: [khóa, tên, biểu tượng, hậu tố, luôn hiện]. Hàng "không luôn hiện" chỉ ra khi khác 0.
const STAT_ROWS := [
	["max_hp", "Máu", "stat_max_hp", "", true],
	["atk_pct", "Sát thương", "stat_atk", "%", true],
	["atk_spd_pct", "Tốc đánh", "stat_atk_speed", "%", true],
	["crit_pct", "Chí mạng", "stat_crit_rate", "%", true],
	["crit_dmg_pct", "ST chí mạng", "stat_crit_dmg", "%", true],
	["move_spd_pct", "Tốc chạy", "stat_move_stamina", "%", true],
	["max_passive", "Nội tại", "stat_passive", "", true],
	["dr_pct", "Giảm ST nhận", "badge_endurance", "%", false],
	["lifesteal_pct", "Hút máu", "vampiric_blade", "%", false],
	["stamina_bonus", "Thể lực thêm", "swift_feather", "", false],
	["passive_gain_pct", "Hồi nội tại thêm", "energy_core", "%", false],
]

## chỉ số nền → [tên trong câu "+6% ...", là phần trăm]
const STAT_WORDS := {
	"max_hp": ["máu", false], "atk_pct": ["sát thương", true], "atk_speed_pct": ["tốc đánh", true],
	"move_speed_pct": ["tốc chạy", true], "crit_rate": ["chí mạng", true], "crit_dmg": ["ST chí mạng", true],
	"max_stamina": ["thể lực", false], "passive_gain_pct": ["hồi nội tại", true],
}

## Câu công dụng theo effect_id: {khóa} = số của đúng số sao đang có; {khóa%} = phần trăm.
const EFFECTS := {
	"armor_pen": "Bỏ qua {armor_pen%} giáp của quái, đánh tinh anh và trùm mạnh hơn {elite_boss_bonus%}.",
	"damage_reduction": "Giảm {reduction%} sát thương nhận vào.",
	"passive_cost_reduction": "Chiêu E và đòn giữ tốn ít hơn {reduction} nội tại.",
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
	"dash_atk_speed": "Lướt xong đánh nhanh hơn {atk_speed_bonus%} trong 2,5 giây.",
	"sword_phantom_follow": "Chém lướt và chiêu E có {chance%} cơ hội ra thêm kiếm ảnh, gây {proc_atk%} sát thương.",
	"sword_finisher": "Nhát cuối combo mạnh hơn {finisher_bonus%} và hồi {passive_gain} nội tại.",
	"lifesteal": "Hồi máu bằng {ratio%} sát thương gây ra, nhiều nhất {cap_per_hit} mỗi đòn.",
	"true_damage_basic": "Đòn thường gây thêm {true_damage} sát thương, giáp không cản được.",
}
## Dòng thứ hai trên thẻ hàng cho món chỉ có một chỉ số nền.
const CARD_EXTRA := {
	"armor_pen": "Xuyên giáp {armor_pen%}", "damage_reduction": "−{reduction%} ST nhận", "passive_cost_reduction": "Chiêu −{reduction} nội tại",
	"burn": "Đốt cháy quái", "cheat_death": "Cứu mạng 1 lần", "lifesteal": "Hút máu {ratio%}", "true_damage_basic": "+{true_damage} ST chuẩn",
}

const TALENT_TITLES: Array[String] = ["Đòn thường", "Nhịp đánh", "Chiêu E", "Đòn giữ", "Chiêu R"]
const TALENT_CARDS := {
	"Sword": [["Đòn thường +20%", "thêm sóng kiếm"], ["Chém nhanh +12%", "+1 nội tại mỗi đòn"], ["Bão kiếm +25%", "rộng hơn 30%"], ["Đòn giữ −2 nội tại", "thêm 1 nhát nổ"], ["Chiêu R +45%", ""]],
	"Fan": [["Đòn thường +20%", "gió rộng hơn 25%"], ["Tốc chạy +15%", "+1 nội tại mỗi đòn"], ["Lốc xoáy +35%", "lâu hơn 2 giây"], ["Đòn giữ −2 nội tại", "làm quái yếu đi"], ["Chiêu R", "thêm 2 lốc nhỏ"]],
	"Gun": [["Băng đạn +8 viên", "nạp nhanh +30%"], ["Bắn nhanh +18%", "đạn thường +15%"], ["Đạn cường hóa +25%", "xuyên thêm 1 quái"], ["Đòn giữ −2 nội tại", "tụ nhanh +25%"], ["Chiêu R +45%", "nạp đầy đạn"]],
	"Hammer": [["Đòn thường +25%", "chậm lâu hơn"], ["Thu búa nhanh +25%", "+2 nội tại mỗi đòn"], ["Chấn động +30%", "thêm 2 nhịp nổ"], ["Đòn giữ rộng +35%", "choáng 1,2 giây"], ["Chiêu R", "để lại dung nham"]],
}

const QUOTES := {
	"": ["Vào đi, lò đang đỏ lửa đây!", "Đánh hay lắm! Nâng đồ chứ?", "Có gì cần mài giũa không?"],
	"sword": ["Món này hợp Kiếm của cậu lắm!", "Đeo vào Kiếm là thấy khác ngay."],
	"fan": ["Quạt có món này thì gió phải nể.", "Cầm Quạt thì đừng bỏ qua món này."],
	"gun": ["Súng mà có nó thì khỏi lại gần.", "Bắn sướng tay hơn hẳn, tin bác đi."],
	"hammer": ["Búa nặng phải đi với đồ nặng.", "Nện một phát là quái nhớ đời."],
	"universal": ["Vũ khí nào đeo cũng hợp.", "Đồ tốt, bác tự tay rèn đấy."],
	"stat": ["Bồi bổ một chút, đánh bền hơn.", "Cái này dùng mãi, không mất đi đâu."],
	"talent": ["Thêm một đuôi là thêm một ngón nghề!", "Đủ năm đuôi thì bác cũng phải gọi thầy."],
	"echo": ["Cái bóng này chém còn bén hơn cậu!", "Bóng nào ra trận là do cậu chọn."],
	"augment": ["Lõi này đi theo cậu tới cuối trận.", "Lõi quý đấy, bác không rèn nổi đâu."],
	"own": ["Giữ cho kỹ. Đủ ba cái bác gộp cho.", "Đồ cũ bác vẫn mua lại nửa giá."],
	"poor": ["Chưa đủ vàng rồi, đánh thêm trận nữa nhé."],
	"full": ["Túi đầy rồi, bán bớt đi đã."],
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
		out.atk_spd_pct = roundi(float(mod.get("atk_speed_mult")) * 100.0)
		out.move_spd_pct = roundi(float(mod.get("move_speed_mult")) * 100.0)
		out.crit_pct = roundi(float(mod.get("crit_chance")) * 100.0)
		out.crit_dmg_pct = roundi(float(mod.get("crit_dmg")) * 100.0)
		out.stamina_bonus = roundi(float(mod.get("max_stamina_bonus")))
		out.dr_pct = roundi(float(mod.get("damage_reduction")) * 100.0)
		out.lifesteal_pct = roundi(float(mod.get("lifesteal_ratio")) * 100.0)
		out.max_passive = int(mod.get("max_passive"))
	return out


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
					if _merge(run, s):
						return true
					return _equip(s, s.bench.size() - 1)
		"item":
			var loc: Dictionary = focus.get("loc", {})
			if String(loc.get("zone", "")) == "bench":
				return _equip(s, int(loc.get("index", -1)))
	return false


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
	var spd := float(sum.get("atk_speed_pct", 0.0))
	var run_spd := float(sum.get("move_speed_pct", 0.0))
	if int(s.talents.get(s.weapon, 0)) >= 2:
		match s.weapon:
			&"Sword": spd += 0.12
			&"Hammer": spd += 0.25
			&"Fan": run_spd += 0.15
	var crit := float(sum.get("crit_rate", 0.0))
	if (s.augments as Array).has("root_aegis"):
		dr += 0.10
	return {
		"max_hp": s.max_hp + roundi(float(sum.get("max_hp", 0.0))),
		"atk_pct": roundi((1.0 + float(sum.get("atk_pct", 0.0))) * 100.0),
		"atk_spd_pct": roundi(maxf(1.0 + spd, 0.2) * 100.0),
		"crit_pct": roundi(clampf(crit, 0.0, 1.0) * 100.0),
		"crit_dmg_pct": roundi((1.5 + float(sum.get("crit_dmg", 0.0)) + maxf(crit - 1.0, 0.0)) * 100.0),
		"move_spd_pct": roundi((1.0 + run_spd) * 100.0),
		"max_passive": 30 if (s.augments as Array).has("endless_passive") else 20,
		"dr_pct": roundi(clampf(dr, 0.0, 0.75) * 100.0),
		"lifesteal_pct": roundi(steal * 100.0),
		"stamina_bonus": roundi(float(sum.get("max_stamina", 0.0))) + (30 if (s.augments as Array).has("enduring_gladiator") else 0),
		"passive_gain_pct": roundi(float(sum.get("passive_gain_pct", 0.0)) * 100.0),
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
				"card_lines": lines.slice(0, 2), "effect": ""}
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


static func describe_augment(id: String) -> Dictionary:
	var def: Resource = Catalog.augment(id)
	return {"name": String(def.display_name), "icon": id, "sub": "Lõi", "weapon": "", "rarity": 3, "lines": [],
		"effect": String(def.description).replace("Max HP", "máu tối đa").replace("ATK", "sát thương").replace("HP", "máu")}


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
			return describe_augment(String(focus.id))
	return {}


static func quote(run: Node, focus: Dictionary) -> String:
	var key := String(focus.get("kind", ""))
	var seed_text := str(focus) + str(run.get("stage")) + str(run.get("round_index"))
	match key:
		"offer":
			var o := offer_at(run, int(focus.get("index", -1)))
			if o.is_empty():
				key = ""
			elif int(run.get("gold")) < int(o.cost):
				key = "poor"
			elif String(o.kind) == "item":
				key = "universal" if item_weapon(String(o.id)) == "" else item_weapon(String(o.id)).to_lower()
				if not bool(run.call("_can_receive_item", String(o.id))):
					key = "full"
			else:
				key = String(o.kind)
		"item":
			key = "own"
	var list: Array = QUOTES.get(key, QUOTES[""])
	return list[absi(seed_text.hash()) % list.size()]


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
