extends RefCounted

## Danh mục dữ liệu Chế độ Vô Tận: nạp (và cache) toàn bộ Resource trong data/endless/.
## Danh sách đường dẫn ghi tường minh (không quét thư mục) để chạy đúng cả khi export đã
## đổi .tres thành .res / .remap.

const ITEM_PATHS: Array[String] = [
	"res://data/endless/items/badge_endurance.tres",
	"res://data/endless/items/whetstone.tres",
	"res://data/endless/items/swift_feather.tres",
	"res://data/endless/items/vampiric_blade.tres",
	"res://data/endless/items/lightning_gauntlet.tres",
	"res://data/endless/items/fire_ring.tres",
	"res://data/endless/items/frost_shard.tres",
	"res://data/endless/items/armor_breaker.tres",
	"res://data/endless/items/storm_eye.tres",
	"res://data/endless/items/energy_core.tres",
	"res://data/endless/items/eternal_crown.tres",
	"res://data/endless/items/phoenix_heart.tres",
]

const AUGMENT_PATHS: Array[String] = [
	"res://data/endless/augments/interest_king.tres",
	"res://data/endless/augments/hot_money.tres",
	"res://data/endless/augments/scholar.tres",
	"res://data/endless/augments/vip_customer.tres",
	"res://data/endless/augments/greedy_treasure.tres",
	"res://data/endless/augments/life_insurance.tres",
	"res://data/endless/augments/thunder_step.tres",
	"res://data/endless/augments/berserker.tres",
	"res://data/endless/augments/weapon_master.tres",
	"res://data/endless/augments/chain_crit.tres",
	"res://data/endless/augments/abundant_vitality.tres",
	"res://data/endless/augments/enduring_gladiator.tres",
	"res://data/endless/augments/echo_companion.tres",
	"res://data/endless/augments/echo_storm.tres",
	"res://data/endless/augments/echo_guardian.tres",
	"res://data/endless/augments/echo_striker.tres",
	"res://data/endless/augments/echo_resonance.tres",
	"res://data/endless/augments/omni_weapon.tres",
	"res://data/endless/augments/midas_ascension.tres",
	"res://data/endless/augments/endless_passive.tres",
	"res://data/endless/augments/ultimate_boost.tres",
	"res://data/endless/augments/infinite_vault.tres",
]

const TALENT_PATHS: Dictionary = {
	&"Sword": "res://data/endless/talents/sword.tres",
	&"Fan": "res://data/endless/talents/fan.tres",
	&"Gun": "res://data/endless/talents/gun.tres",
	&"Hammer": "res://data/endless/talents/hammer.tres",
}

const STAT_CARD_PATHS: Array[String] = [
	"res://data/endless/stat_cards/stat_max_hp.tres",
	"res://data/endless/stat_cards/stat_atk.tres",
	"res://data/endless/stat_cards/stat_atk_speed.tres",
	"res://data/endless/stat_cards/stat_crit_rate.tres",
	"res://data/endless/stat_cards/stat_crit_dmg.tres",
	"res://data/endless/stat_cards/stat_move_stamina.tres",
	"res://data/endless/stat_cards/stat_passive.tres",
]

static var _items: Dictionary = {}
static var _augments: Dictionary = {}
static var _talents: Dictionary = {}
static var _stat_cards: Dictionary = {}


## id -> Resource (endless_item_def.gd), giữ thứ tự ITEM_PATHS.
static func items() -> Dictionary:
	if _items.is_empty():
		_items = _load_by_id(ITEM_PATHS)
	return _items


static func augments() -> Dictionary:
	if _augments.is_empty():
		_augments = _load_by_id(AUGMENT_PATHS)
	return _augments


## weapon (StringName) -> Resource (endless_talent_def.gd).
static func talents() -> Dictionary:
	if _talents.is_empty():
		for weapon in TALENT_PATHS:
			var res: Resource = load(TALENT_PATHS[weapon])
			if res != null:
				_talents[weapon] = res
	return _talents


static func stat_cards() -> Dictionary:
	if _stat_cards.is_empty():
		_stat_cards = _load_by_id(STAT_CARD_PATHS)
	return _stat_cards


static func item(id: String) -> Resource:
	return items().get(id)


static func augment(id: String) -> Resource:
	return augments().get(id)


static func talent(weapon: StringName) -> Resource:
	return talents().get(weapon)


static func stat_card(id: String) -> Resource:
	return stat_cards().get(id)


## Danh sách id Lõi thuộc bể `pool` (0 STANDARD, 1 ADVANCED, 2 INFINITE), giữ thứ tự khai báo.
static func augment_ids_in_pool(pool: int) -> Array[String]:
	var out: Array[String] = []
	var all := augments()
	for id in all:
		if int(all[id].pool) == pool:
			out.append(id)
	return out


## id Trang bị theo phẩm chất.
static func item_ids_of_rarity(rarity: int) -> Array[String]:
	var out: Array[String] = []
	var all := items()
	for id in all:
		if int(all[id].rarity) == rarity:
			out.append(id)
	return out


static func _load_by_id(paths: Array[String]) -> Dictionary:
	var out := {}
	for path in paths:
		var res: Resource = load(path)
		if res == null:
			push_error("EndlessCatalog: không nạp được %s" % path)
			continue
		out[String(res.get("id"))] = res
	return out


## Bỏ cache (dùng ở cuối autotest để không giữ Resource tới lúc thoát).
static func clear_cache() -> void:
	_items = {}
	_augments = {}
	_talents = {}
	_stat_cards = {}
