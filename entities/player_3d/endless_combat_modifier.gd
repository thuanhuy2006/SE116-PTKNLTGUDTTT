extends Node

## EndlessCombatModifier – bộ điều phối chỉ số / hiệu ứng combat của Chế độ Vô Tận (TICKET-02).
## Đọc trạng thái run từ EndlessRunManager (Thẻ Chỉ số, Trang bị 1★–3★ của vũ khí đang cầm, Thiên
## Phú 5 mốc, Lõi Tiêu Chuẩn) và áp vào Foxy3D / PlayerHealth qua các hook tối thiểu:
## - Foxy3D.combat_modifier = node này (null ở Cốt truyện → mọi hook là no-op).
## - HurtArea3D.take_damage (đòn của Foxy vào quái) → process_player_hit / after_player_hit.
## - PlayerHealth.damage → modify_incoming_damage / on_fatal_damage_check.
## Mọi hiệu ứng "% ATK" của Trang bị / Lõi tính trên Base Proc ATK = 10 × atk_mult (độc lập vũ khí).
## Không khai báo class_name: Foxy3D nạp bằng preload (CLI --headless --script ổn định).

const DamageNumbers := preload("res://ui/hud/damage_numbers.gd")
const Rules := preload("res://data/endless/endless_rules.gd")
const Catalog := preload("res://data/endless/endless_catalog.gd")

## Quái Tinh Anh (tên file script) – nhận thêm ST từ Ấn Ký Phá Giáp.
const ELITE_SCRIPTS: Array[String] = ["night_wolf", "rhino_beetle", "desert_dune_cobra", "desert_sandstorm_wraith",
	"mountain_lava_golem"]
## Quái có giáp / mai giảm sát thương – Ấn Ký Phá Giáp bỏ qua một phần kháng giáp.
const ARMORED_SCRIPTS: Array[String] = ["armored_beetle", "desert_scorpion", "desert_sandstone_golem", "sandstone_golem_boss",
	"mountain_pangolin", "mountain_crystal_golem", "mountain_lava_golem"]
## Trang bị phòng hộ / hồi máu lắp trên Echo truyền một phần hiệu quả sang Foxy (TICKET-05).
const ECHO_DEFENSIVE_ITEMS: Array[String] = ["badge_endurance", "vampiric_blade", "phoenix_heart"]
const ECHO_SQUAD_SCRIPT := preload("res://entities/endless/endless_echo_squad.gd")
const Vfx := preload("res://entities/endless/endless_vfx_helper.gd")
const DRAGON_PART := preload("res://entities/bosses/mountain/dragon_hit_part.gd")

## Foxy3D (untyped để không phụ thuộc global class cache khi chạy CLI).
var foxy = null
## EndlessRunManager hoặc bản giả lập có cùng thuộc tính (test).
var run = null
var rng := RandomNumberGenerator.new()

# --- Chỉ số hiện hành (refresh_stats) -------------------------------------------
var atk_mult: float = 1.0
var atk_speed_mult: float = 1.0
var crit_chance: float = 0.0
var crit_dmg: float = Rules.BASE_CRIT_DMG
var move_speed_mult: float = 1.0
var max_stamina_bonus: float = 0.0
var stamina_regen_mult: float = 1.0
var passive_gain_mult: float = 1.0
var passive_cost_reduction: int = 0
var damage_reduction: float = 0.0
var lifesteal_ratio: float = 0.0
var _steal_spent := 0.0      # máu đã hút gần đây, vơi dần theo Rules.LIFESTEAL_HEAL_PER_SEC
var _steal_carry := 0.0      # phần lẻ < 1 máu chờ đòn sau
var _gain_frac := 0.0        # phần lẻ năng lượng của đòn vừa tính
var _swing_frac := 0.0
var _gain_carry := 0.0
var armor_pen_ratio: float = 0.0
var elite_boss_bonus: float = 0.0
## Giáp Ảo (Echo Hộ Vệ – Pha 2): trừ trước khi trừ máu.
var virtual_shield: float = 0.0
var _shield_t: float = 0.0   # giây còn lại của Giáp Ảo (0 = không tính giờ)
var max_passive: int = Rules.BASE_MAX_PASSIVE
## Max HP cộng từ Trang bị của vũ khí đang cầm (máu run = player_max_hp gốc + phần này).
var item_max_hp: int = 0
var _applied_item_hp: int = 0   # phần item_max_hp đang nằm trong health.max_hp
var _syncing_hp: bool = false
## Cho phép add_ultimate_charge() của Foxy nhận điểm (chỉ khi chính modifier cộng).
var allow_ult_charge: bool = false
## Ép loại đòn ("basic" / "dash" / "skill_e" / "hold" / "ult") thay vì đọc state FSM – chỉ dùng cho autotest.
var force_attack_kind: String = ""
## Đòn bay / tồn tại lâu hơn trạng thái ra chiêu (lốc, sóng gió, sóng kiếm, chuỗi nổ, đạn cường hóa) tự báo loại đòn +
## vũ khí qua Foxy3D.begin_hit_source – không thì bị tính theo trạng thái Foxy lúc trúng (thành đòn thường).
var _source_kind: String = ""
var _source_weapon: StringName = &""
var _air_regen_t: float = 0.0

# --- Trạng thái chiến đấu ---------------------------------------------------------
var phoenix_used: bool = false
var basic_hit_count: int = 0
var last_hit: Dictionary = {}
var _buffs: Dictionary = {}           # tên → {t, value}
var _weapon_master_cd: float = 0.0
var _burns: Dictionary = {}           # instance_id → {node, t, dps, acc}
var _weakened: Dictionary = {}        # instance_id → giây còn lại
var _lava: Array[Dictionary] = []     # {pos, t, acc}
var _in_proc: bool = false
var _pending: Dictionary = {}
var _cast_seq: int = 0
var _cast_charged: int = 0
var _cast_crest_seq: int = -1
var _cast_anvil_seq: int = -1
var _combo_finisher: bool = false
var _combo_finisher_passive_given: bool = false
var _aftershocks: Array[Dictionary] = []
var _last_state: String = ""
var _last_hp: int = -1
var _passive_regen_acc: float = 0.0
var _refresh_acc: float = 0.0
var _base: Dictionary = {}
var _attached: bool = false
## Đội hình Echo (con của modifier, dựng lại ở mỗi scene có Foxy).
var echo_squad: Node = null


## Gắn vào Foxy: ghi nhớ thông số gốc, đồng bộ máu / vũ khí từ run, áp chỉ số.
func setup(p_foxy: Node, p_run: Node) -> void:
	foxy = p_foxy
	run = p_run
	rng.randomize()
	_capture_base()
	foxy.combat_modifier = self
	if run != null and "combat_modifier" in run:
		run.combat_modifier = self
	var allowed: Array[StringName] = []
	for w in _run_get("unlocked_weapons", []):
		allowed.append(StringName(w))
	if allowed.is_empty():
		allowed.append(&"_none")  # chưa mở vũ khí nào (đầu GĐ 1): khóa đổi vũ khí – mảng rỗng nghĩa là "mọi vũ khí"
	foxy.allowed_weapons = allowed
	var cw0 := StringName(String(_run_get("current_weapon", "")))
	if cw0 != &"" and cw0 != foxy.current_weapon:
		foxy.switch_weapon(cw0)
	refresh_stats()  # tính item_max_hp trước khi đặt máu (chưa _attached: không ghi lên Foxy giữa lúc _ready)
	_attached = true
	var health = foxy.health_node
	if health != null:
		health.max_hp = maxi(int(_run_get("player_max_hp", health.max_hp)), 1) + item_max_hp
		_applied_item_hp = item_max_hp
		health.hp = clampi(int(_run_get("player_hp", health.max_hp)), 1, health.max_hp)
		foxy.health = health.hp
		_last_hp = health.hp
		if not health.changed.is_connected(_on_health_changed):
			health.changed.connect(_on_health_changed)
		health.changed.emit(health.hp, health.max_hp)
	# Cửa hàng mở thì game dừng, _physics_process không chạy → mua / lắp đồ xong phải tự tính lại
	if run != null and run.has_signal(&"shop_changed") and not run.is_connected(&"shop_changed", refresh_stats):
		run.connect(&"shop_changed", refresh_stats)
	foxy.ultimate_requires_charge = true
	foxy.set_ultimate_charge(float(_run_get("ultimate_charge", 0.0)))
	refresh_stats()
	_last_state = _state_name()
	_setup_echo_squad()


func _setup_echo_squad() -> void:
	if echo_squad != null and is_instance_valid(echo_squad):
		return
	echo_squad = ECHO_SQUAD_SCRIPT.new()
	echo_squad.name = "EchoSquad"
	add_child(echo_squad)
	echo_squad.call("setup", self, foxy)
	if get_node_or_null("ShieldRing") == null:
		Vfx.attach_shield_ring(self, foxy)


## Tháo modifier: trả thông số gốc cho Foxy (dùng khi rời run giữa scene / test).
func detach() -> void:
	if not _attached:
		return
	_attached = false
	if run != null and run.has_signal(&"shop_changed") and run.is_connected(&"shop_changed", refresh_stats):
		run.disconnect(&"shop_changed", refresh_stats)
	if echo_squad != null and is_instance_valid(echo_squad):
		echo_squad.queue_free()
	echo_squad = null
	if foxy != null and is_instance_valid(foxy):
		for key in _base:
			if key == "hold_charge_duration":
				var hold = _hold_state()
				if hold != null:
					hold.charge_duration = _base[key]
			else:
				foxy.set(key, _base[key])
		foxy.allowed_weapons = [] as Array[StringName]
		foxy.combat_modifier = null
		var health = foxy.health_node
		if health != null and health.changed.is_connected(_on_health_changed):
			health.changed.disconnect(_on_health_changed)
		foxy._refresh_movement_speed()
	if run != null and "combat_modifier" in run and run.combat_modifier == self:
		run.combat_modifier = null


func _exit_tree() -> void:
	if run != null and is_instance_valid(run) and "combat_modifier" in run and run.combat_modifier == self:
		run.combat_modifier = null


func _capture_base() -> void:
	for key in ["max_stamina", "stamina_regen_per_sec", "max_passive", "gun_max_ammo",
			"gun_reload_duration", "gun_fire_interval", "gun_enhanced_fire_interval", "hammer_slow_duration",
			"ultimate_requires_charge"]:
		_base[key] = foxy.get(key)
	var hold = _hold_state()
	if hold != null:
		_base["hold_charge_duration"] = hold.charge_duration


func _run_get(key: String, default: Variant) -> Variant:
	if run == null or not is_instance_valid(run) or not (key in run):
		return default
	return run.get(key)


# --- Tra cứu build ------------------------------------------------------------------

func talent(weapon: StringName) -> int:
	var t: Dictionary = _run_get("weapon_talents", {})
	return int(t.get(weapon, t.get(String(weapon), 0)))


func current_weapon() -> StringName:
	return StringName(foxy.current_weapon) if foxy != null else &""


## Trang bị đang lắp trên vũ khí `weapon` (mảng {id, star}).
func items_on(weapon: StringName) -> Array:
	var all: Dictionary = _run_get("weapon_items", {})
	return all.get(weapon, all.get(String(weapon), []))


## Kiểm tra Tag trang bị có khớp vũ khí `weapon` (hoặc chứa "universal").
func item_tag_active(def: Resource, weapon: StringName) -> bool:
	if def == null:
		return false
	if not ("tags" in def):
		return true
	var tags: PackedStringArray = def.tags
	if tags.is_empty() or tags.has("universal"):
		return true
	return tags.has(String(weapon).to_lower())


## Tổng tham số hiệu ứng `param` của các Trang bị `item_id` đang kích hoạt trên vũ khí đang cầm.
## Trang bị sai Tag vẫn cộng 100% chỉ số nền, NHƯNG hiệu ứng đặc biệt không kích hoạt.
func item_effect(item_id: String, param: String) -> float:
	var total := 0.0
	var cw := current_weapon()
	for it in items_on(cw):
		if it == null or String(it.get("id", "")) != item_id:
			continue
		var def: Resource = Catalog.item(item_id)
		if def == null or not item_tag_active(def, cw):
			continue
		var v = def.effect_params.get(param)
		var star := int(it.get("star", 1))
		if v is Array:
			total += float(v[clampi(star, 1, 3) - 1])
		elif v != null:
			total += float(v)
	if ECHO_DEFENSIVE_ITEMS.has(item_id):
		var ratio := echo_transfer_ratio()
		for it in echo_items():
			if String(it.get("id", "")) != item_id:
				continue
			var def2: Resource = Catalog.item(item_id)
			var v2 = def2.effect_params.get(param) if def2 != null else null
			if v2 is Array:
				total += float(v2[clampi(int(it.get("star", 1)), 1, 3) - 1]) * ratio
			elif v2 != null:
				total += float(v2) * ratio
	return total


## Trang bị đang lắp trên Ô Echo Chính (mảng 0 hoặc 1 phần tử {id, star}).
func echo_items() -> Array:
	var it = _run_get("echo_item", null)
	return [it] if it is Dictionary and not (it as Dictionary).is_empty() else []


## Tỉ lệ truyền đồ phòng hộ Echo Chính → Foxy: 50%.
func echo_transfer_ratio() -> float:
	return Rules.ECHO_TRANSFER_RATIO


func has_item(item_id: String) -> bool:
	var cw := current_weapon()
	for it in items_on(cw):
		if it != null and String(it.get("id", "")) == item_id:
			if item_tag_active(Catalog.item(item_id), cw):
				return true
	if ECHO_DEFENSIVE_ITEMS.has(item_id):
		for it in echo_items():
			if String(it.get("id", "")) == item_id:
				return true
	return false


func has_augment(id: String) -> bool:
	return (_run_get("active_augments", []) as Array).has(id)


func augment_param(id: String, key: String, default: float) -> float:
	var def: Resource = Catalog.augment(id)
	if def == null:
		return default
	return float(def.effect_params.get(key, default))


## Base Proc ATK = 10 × atk_mult (proc Trang bị / Lõi / Echo).
func proc_atk() -> float:
	return Rules.BASE_PROC_ATK * atk_mult


# --- Tính chỉ số -----------------------------------------------------------------------

func refresh_stats() -> void:
	var s := {}
	var bonuses: Dictionary = _run_get("stat_bonuses", {})
	for k in bonuses:
		# Max HP của Thẻ Chỉ số / Lõi đã nằm sẵn trong player_max_hp của run
		if String(k) != "max_hp":
			s[String(k)] = float(s.get(String(k), 0.0)) + float(bonuses[k])
	var cw := current_weapon()
	_add_item_stats(s, cw, 1.0)
	_add_echo_defensive_stats(s)
	_add_sub_echo_passive_stats(s)
	if has_augment("omni_weapon"):
		var ratio := augment_param("omni_weapon", "offhand_ratio", 0.3)
		for w in _run_get("unlocked_weapons", []):
			if StringName(w) != cw:
				_add_item_stats(s, StringName(w), ratio)
	var atk := float(s.get("atk_pct", 0.0))
	if has_augment("greedy_treasure"):
		var step := augment_param("greedy_treasure", "gold_step", 5.0)
		var per := augment_param("greedy_treasure", "atk_per_step", 0.01)
		atk += minf(floorf(float(_run_get("gold", 0)) / maxf(step, 1.0)) * per,
			augment_param("greedy_treasure", "max_atk", 0.6))
	var missing_steps := 0.0
	var health = foxy.health_node if foxy != null else null
	if health != null and health.max_hp > 0:
		missing_steps = floorf((1.0 - float(health.hp) / float(health.max_hp)) * 10.0 + 0.0001)
	if has_augment("berserker"):
		atk += missing_steps * augment_param("berserker", "atk_per_10pct_missing", 0.07)
	atk += _buff_value("weapon_master") + _buff_value("dash_atk")
	atk_mult = 1.0 + atk

	# Tốc đánh / tốc chạy chỉ đến từ Thiên Phú (mức cố định) – đồ và thẻ không cộng, game không bị nhanh dần.
	var spd := _buff_value("sword_ult_speed")
	if cw == &"Sword" and talent(&"Sword") >= 2:
		spd += 0.12
	if cw == &"Hammer" and talent(&"Hammer") >= 2:
		spd += 0.25  # giảm 25% thời gian thu chiêu sau đập ≈ nhanh hơn 25% cả đòn
	atk_speed_mult = maxf(1.0 + spd, 0.2)

	var crit := float(s.get("crit_rate", 0.0))
	crit_dmg = Rules.BASE_CRIT_DMG + float(s.get("crit_dmg", 0.0))
	var crit_cap: float = Rules.STAT_CAPS.crit_rate
	crit_dmg += maxf(crit - crit_cap, 0.0) * Rules.CRIT_OVERFLOW_TO_DMG
	crit_chance = clampf(crit, 0.0, crit_cap)

	move_speed_mult = 1.0
	if cw == &"Fan" and talent(&"Fan") >= 2:
		move_speed_mult += 0.15
	max_stamina_bonus = 0.0
	stamina_regen_mult = 1.0
	if has_augment("enduring_gladiator"):
		max_stamina_bonus += augment_param("enduring_gladiator", "max_stamina", 30.0)
		stamina_regen_mult += augment_param("enduring_gladiator", "stamina_regen_pct", 0.4)
	passive_gain_mult = 1.0 + minf(float(s.get("passive_gain_pct", 0.0)), Rules.STAT_CAPS.passive_gain_pct)
	passive_cost_reduction = int(item_effect("energy_core", "reduction"))
	var root_dr := augment_param("root_aegis", "damage_reduction", 0.10) if has_augment("root_aegis") else 0.0
	damage_reduction = clampf(item_effect("badge_endurance", "reduction") + float(s.get("damage_reduction", 0.0)) + root_dr, 0.0, Rules.STAT_CAPS.damage_reduction)
	lifesteal_ratio = item_effect("vampiric_blade", "ratio") + float(s.get("lifesteal_pct", 0.0))
	if has_augment("berserker"):
		lifesteal_ratio += missing_steps * augment_param("berserker", "lifesteal_per_10pct_missing", 0.015)
	lifesteal_ratio = clampf(lifesteal_ratio, 0.0, Rules.STAT_CAPS.lifesteal_pct)
	armor_pen_ratio = clampf(item_effect("armor_breaker", "armor_pen") + float(s.get("armor_pen_pct", 0.0)), 0.0, 1.0)
	if cw == &"Hammer" and talent(&"Hammer") >= 5:
		armor_pen_ratio = clampf(armor_pen_ratio + 0.35, 0.0, 1.0)
	elite_boss_bonus = item_effect("armor_breaker", "elite_boss_bonus")
	max_passive = 30 if has_augment("endless_passive") else Rules.BASE_MAX_PASSIVE
	item_max_hp = int(round(float(s.get("max_hp", 0.0))))
	if foxy != null and _attached:
		_apply_to_foxy()
	if echo_squad != null and is_instance_valid(echo_squad):
		echo_squad.call("sync")


func _add_item_stats(s: Dictionary, weapon: StringName, ratio: float) -> void:
	for it in items_on(weapon):
		if it == null:
			continue
		var def: Resource = Catalog.item(String(it.get("id", "")))
		if def == null:
			continue
		var mult := Rules.star_mult(int(it.get("star", 1))) * ratio
		for k in def.base_stats:
			s[String(k)] = float(s.get(String(k), 0.0)) + float(def.base_stats[k]) * mult


func _add_echo_defensive_stats(s: Dictionary) -> void:
	var ratio := echo_transfer_ratio()
	for it in echo_items():
		var id := String(it.get("id", ""))
		if not ECHO_DEFENSIVE_ITEMS.has(id):
			continue
		var def: Resource = Catalog.item(id)
		if def == null:
			continue
		var mult := Rules.star_mult(int(it.get("star", 1))) * ratio
		for k in def.base_stats:
			s[String(k)] = float(s.get(String(k), 0.0)) + float(def.base_stats[k]) * mult


func _add_sub_echo_passive_stats(s: Dictionary) -> void:
	var main_id := String(_run_get("main_echo", ""))
	var count := 0
	for raw_sid in _run_get("sub_echoes", []):
		var sid := String(raw_sid)
		if sid == "" or sid == main_id:
			continue
		var def: Resource = Catalog.echo(sid)
		if def == null:
			continue
		for k in def.passive_stats:
			s[String(k)] = float(s.get(String(k), 0.0)) + float(def.passive_stats[k])
		count += 1
		if count >= Rules.MAX_SUB_ECHOES:
			break


## Ghi các thông số đã tính lên Foxy3D (từ giá trị gốc đã lưu – không cộng dồn).
func _apply_to_foxy() -> void:
	foxy.max_stamina = float(_base.max_stamina) + max_stamina_bonus
	foxy.stamina_regen_per_sec = float(_base.stamina_regen_per_sec) * stamina_regen_mult
	if foxy.stamina > foxy.max_stamina:
		foxy.set_stamina(foxy.max_stamina)
	foxy.max_passive = max_passive
	var gun_t := talent(&"Gun")
	foxy.gun_max_ammo = int(_base.gun_max_ammo) + (8 if gun_t >= 1 else 0) + roundi(item_effect("gun_powder_pouch", "bonus_ammo"))
	if foxy.gun_ammo > foxy.gun_max_ammo:
		foxy.gun_ammo = foxy.gun_max_ammo
	foxy.gun_reload_duration = float(_base.gun_reload_duration) * (0.7 if gun_t >= 1 else 1.0)
	var gun_spd := atk_speed_mult if current_weapon() == &"Gun" else 1.0
	var interval_mult := (0.82 if gun_t >= 2 else 1.0) / maxf(gun_spd, 0.2)
	foxy.gun_fire_interval = float(_base.gun_fire_interval) * interval_mult
	foxy.gun_enhanced_fire_interval = float(_base.gun_enhanced_fire_interval) * interval_mult
	var base_slow := 1.8 if talent(&"Hammer") >= 1 else float(_base.hammer_slow_duration)
	foxy.hammer_slow_duration = base_slow * (1.0 + item_effect("hammer_heavy_core", "slow_duration_bonus"))
	var hold = _hold_state()
	if hold != null and _base.has("hold_charge_duration"):
		var gun_hold := current_weapon() == &"Gun" and gun_t >= 4
		hold.charge_duration = float(_base.hold_charge_duration) * (0.75 if gun_hold else 1.0)
	foxy._refresh_movement_speed()
	var health = foxy.health_node
	if health != null:
		var target := maxi(int(_run_get("player_max_hp", health.max_hp - item_max_hp)) + item_max_hp, 1)
		if health.max_hp != target:
			_syncing_hp = true
			# Thẻ / Lõi (máu gốc) tăng thì hồi ngay phần tăng; máu của ĐỒ đổi (lắp, tháo, đổi vũ khí) thì giữ tỉ lệ máu –
			# cộng / trừ thẳng thì đổi vũ khí qua lại là hồi máu miễn phí.
			var with_old_items := maxi(target - item_max_hp + _applied_item_hp, 1)
			if health.max_hp != with_old_items:
				health.set_max_hp(with_old_items, true)
			if health.max_hp != target:
				health.set_max_hp(target, false)
			_applied_item_hp = item_max_hp
			_syncing_hp = false
			_last_hp = health.hp


func _hold_state():
	if foxy == null or foxy.fsm == null or not foxy.fsm.states.has("hold"):
		return null
	return foxy.fsm.states.hold


# --- Hook Foxy3D -------------------------------------------------------------------------

func get_attack_speed_mult() -> float:
	return atk_speed_mult


## Năng lượng nhận mỗi đòn (phần lẻ cộng dồn – xem passive_gain_carry): nhân Hồi năng lượng + Thiên Phú M2 (Kiếm / Quạt +1, Búa +2).
func modify_passive_gain(weapon: StringName, base_gain: int) -> int:
	if base_gain <= 0:
		return base_gain
	var exact := float(base_gain) * passive_gain_mult
	var gain := floori(exact + 0.0001)
	_gain_frac = maxf(exact - float(gain), 0.0)
	if talent(weapon) >= 2:
		match weapon:
			&"Sword", &"Fan":
				gain += 1
			&"Hammer":
				gain += 2
	return gain


## Đòn vừa trúng: điểm năng lượng thêm do phần lẻ cộng dồn (+15% của 3 điểm vẫn có ích).
func passive_gain_carry() -> int:
	_gain_carry += _swing_frac
	var whole := floori(_gain_carry + 0.0001)
	_gain_carry -= float(whole)
	return whole


## Năng lượng tiêu thụ của Hold: Lõi Nạp Năng Lượng + Thiên Phú M4 (Kiếm / Quạt / Súng −2), tối thiểu 1.
func modify_hold_cost(weapon: StringName, base_cost: int) -> int:
	if base_cost <= 0:
		return base_cost
	var red := passive_cost_reduction
	if weapon != &"Hammer" and talent(weapon) >= 4:
		red += 2
	return maxi(base_cost - red, 1)


func modify_e_cost(_weapon: StringName, base_cost: int) -> int:
	if base_cost <= 0:
		return base_cost
	return maxi(base_cost - passive_cost_reduction, 1)


## Tham số chiêu theo Thiên Phú (bán kính / thời lượng / số mắt xích...). `base` = giá trị gốc.
func adjust_param(key: StringName, base: float) -> float:
	match key:
		&"sword_storm_radius":
			return base * (1.3 if talent(&"Sword") >= 3 else 1.0)
		&"sword_storm_free_hold":
			return 1.5 if talent(&"Sword") >= 3 else base
		&"fan_wave_scale":
			return base * (1.25 if talent(&"Fan") >= 1 else 1.0)
		&"fan_tornado_duration":
			return base + (2.0 if talent(&"Fan") >= 3 else 0.0)
		&"fan_tornado_pull":
			return base * (1.35 if talent(&"Fan") >= 3 else 1.0) * (1.0 + item_effect("fan_cyclone_jade", "pull_bonus"))
		&"fan_tornado_push", &"fan_wave_push":
			return base * (1.0 + item_effect("fan_gale_charm", "push_bonus"))
		&"hammer_chain_count":
			return base + (2.0 if talent(&"Hammer") >= 3 else 0.0)
		&"hammer_slam_radius":
			return base * (1.35 if talent(&"Hammer") >= 4 else 1.0)
		&"hammer_slam_stun":
			return maxf(base, 1.2) if talent(&"Hammer") >= 4 else base
		&"gun_beam_radius":
			return base * (1.3 if talent(&"Gun") >= 4 else 1.0)
		&"gun_enhanced_pierce":
			return 1.0 if talent(&"Gun") >= 3 else base
	return base


## Thanh Nộ trong Endless: chỉ modifier được cộng (đòn thường +4, Skill E / Hold +10, mất máu +6).
func gain_ultimate(amount: float) -> void:
	if foxy == null or amount <= 0.0:
		return
	allow_ult_charge = true
	foxy.add_ultimate_charge(amount)
	allow_ult_charge = false
	if run != null and "ultimate_charge" in run:
		run.ultimate_charge = foxy.ultimate_charge


func on_weapon_switched(prev: StringName, new_weapon: StringName) -> void:
	if prev == new_weapon:
		return
	if run != null and "current_weapon" in run and (run.unlocked_weapons as Array).has(new_weapon):
		run.current_weapon = new_weapon
	if has_augment("weapon_master") and _weapon_master_cd <= 0.0 and _in_combat():
		_buffs["weapon_master"] = {"t": augment_param("weapon_master", "duration", 3.5),
			"value": augment_param("weapon_master", "atk_bonus", 0.3)}
		_weapon_master_cd = augment_param("weapon_master", "cooldown", 6.0)
	basic_hit_count = 0
	refresh_stats()


## Foxy vừa lướt: Lông Vũ Nhanh Nhẹn (+sát thương 2,5 s), Bước Nhảy Lôi Điện (sét quanh Foxy + 1 năng lượng).
func on_dash_near_enemy() -> void:
	if has_item("swift_feather"):
		_buffs["dash_atk"] = {"t": 2.5, "value": item_effect("swift_feather", "atk_bonus")}
		refresh_stats()
	if has_augment("thunder_step"):
		var hit := false
		for e in _enemies_near(foxy.global_position, 3.0):
			_deal_proc(e, augment_param("thunder_step", "proc_atk", 0.6) * proc_atk())
			hit = true
		if hit:
			foxy.add_passive(int(augment_param("thunder_step", "passive_gain", 1.0)))


## Bắt đầu đòn đánh thường (gọi từ Foxy3D): giữ cờ combo finisher cho Tua Kiếm Khí.
func notify_normal_swing(is_combo_finisher: bool) -> void:
	_combo_finisher = is_combo_finisher
	_combo_finisher_passive_given = false
	_swing_frac = _gain_frac


## Nhát cuối combo đòn thường – Kiếm Mốc 1: phóng thêm sóng kiếm.
func on_combo_finisher() -> void:
	_combo_finisher = true
	_combo_finisher_passive_given = false
	if current_weapon() == &"Sword" and talent(&"Sword") >= 1:
		foxy.spawn_sword_getsuga_wave(Vector3.ZERO, float(foxy.sword_damage), 9.0)


func trigger_main_echo_active() -> bool:
	if echo_squad != null and is_instance_valid(echo_squad):
		return bool(echo_squad.call("trigger_active_skill"))
	return false


func get_echo_hud_state() -> Dictionary:
	if echo_squad != null and is_instance_valid(echo_squad):
		return echo_squad.call("get_hud_state")
	return {"main_echo": "", "main_cd_left": 0.0, "main_cd_total": 0.0, "sub_echoes": []}


func on_hammer_slam(slam_pos: Vector3) -> void:
	if current_weapon() == &"Hammer" and has_item("hammer_seismic_anvil") and _cast_anvil_seq != _cast_seq:
		_cast_anvil_seq = _cast_seq
		_schedule_aftershock(slam_pos)


func _schedule_aftershock(center: Vector3) -> void:
	_aftershocks.append({
		"pos": center,
		"t": _static_param("hammer_seismic_anvil", "delay", 0.5),
		"radius": _static_param("hammer_seismic_anvil", "radius", 4.2),
		"dmg": item_effect("hammer_seismic_anvil", "proc_atk") * proc_atk(),
	})


## Tim Phượng Hoàng: chặn đòn chí tử 1 lần / trận, hồi 35%–70% Max HP, nổ đẩy lùi. true = đã cứu.
func on_fatal_damage_check() -> bool:
	if phoenix_used or not has_item("phoenix_heart"):
		return false
	phoenix_used = true
	var health = foxy.health_node
	var heal_amt := ceili(float(health.max_hp) * item_effect("phoenix_heart", "heal_ratio"))
	health.heal(heal_amt)
	Vfx.phoenix_burst(foxy, foxy.global_position)
	for e in _enemies_near(foxy.global_position, 4.0):
		var away: Vector3 = e.global_position - foxy.global_position
		away.y = 0.0
		if away.length_squared() < 0.001:
			away = Vector3.FORWARD
		foxy.apply_enemy_displacement(e, away.normalized() * 14.0 + Vector3.UP * 3.0, 0.6)
	if foxy.has_method("trigger_screen_shake"):
		foxy.trigger_screen_shake(0.25, 0.3)
	return true


## Sát thương Foxy nhận: Giáp Ảo trừ trước, rồi giảm theo damage_reduction.
func modify_incoming_damage(amount: int) -> int:
	var dmg := float(amount) * (1.0 - damage_reduction)
	if virtual_shield > 0.0:
		var absorbed := minf(virtual_shield, dmg)
		virtual_shield -= absorbed
		dmg -= absorbed
	return maxi(roundi(dmg), 0)


## Bọc Giáp Ảo `amount` trong `seconds` giây; đang có giáp dày hơn thì giữ giáp cũ.
func add_virtual_shield(amount: float, seconds: float) -> void:
	if amount < virtual_shield:
		return
	virtual_shield = amount
	_shield_t = seconds


func begin_hit_source(kind: String, weapon: StringName) -> void:
	_source_kind = kind
	_source_weapon = weapon


func end_hit_source() -> void:
	_source_kind = ""
	_source_weapon = &""


## Bắt đầu trận mới (đấu trường / Boss gọi): Tim Phượng Hoàng dùng lại được.
func reset_fight() -> void:
	phoenix_used = false
	basic_hit_count = 0
	_burns.clear()
	_weakened.clear()
	_aftershocks.clear()
	_combo_finisher = false
	_combo_finisher_passive_given = false


# --- Sát thương đi ra (hook HurtArea3D) ------------------------------------------------

## Gọi từ HurtArea3D.take_damage trước khi phát `hurt`. Trả sát thương đã điều chỉnh.
func process_player_hit(area: Node, raw: float) -> float:
	_pending = {}
	if _in_proc or foxy == null or not is_instance_valid(foxy) or area == null:
		return raw
	if area.get_parent() == foxy or area == foxy.get("hurt_area"):
		return raw  # đòn đánh vào chính Foxy
	var target: Node = area.get_parent()
	var kind := _attack_kind()
	var weapon := _source_weapon if _source_weapon != &"" else current_weapon()
	# đạn cường hóa (E của Súng): vẫn là đạn thường, thêm phần Thiên Phú của Skill E
	var gun_e := kind == "gun_e"
	if gun_e:
		kind = "basic"
	var res := modify_outgoing_damage(raw, weapon, target,
		kind == "basic" or kind == "dash", kind == "skill_e" or gun_e, kind == "hold", kind == "ult")
	var dmg: float = res.damage
	if kind == "dash" and has_augment("enduring_gladiator"):
		dmg *= 1.0 + augment_param("enduring_gladiator", "dash_attack_dmg", 0.35)
	_pending = {"target": target, "is_crit": res.is_crit, "kind": kind}
	DamageNumbers.crit = res.is_crit
	return dmg


## Gọi từ HurtArea3D.take_damage sau khi quái đã nhận sát thương.
func after_player_hit(area: Node, dealt: float) -> void:
	DamageNumbers.crit = false
	if _pending.is_empty():
		return
	var p := _pending
	_pending = {}
	last_hit = {"damage": dealt, "is_crit": p.is_crit, "kind": p.kind}
	on_hit_enemy(p.target, dealt, bool(p.is_crit), p.kind == "basic" or p.kind == "dash")
	if p.kind == "basic" or p.kind == "dash":
		gain_ultimate(Rules.ULT_GAIN_BASIC)
	elif (p.kind == "skill_e" or p.kind == "hold") and _cast_charged != _cast_seq:
		_cast_charged = _cast_seq
		gain_ultimate(Rules.ULT_GAIN_SKILL)
	if p.kind == "hold" and current_weapon() == &"Fan" and talent(&"Fan") >= 4 and p.target != null:
		_weakened[foe_of(p.target).get_instance_id()] = 4.0
	if current_weapon() == &"Sword" and has_item("sword_echo_crest") and (p.kind == "dash" or (p.kind == "skill_e" and _cast_crest_seq != _cast_seq)):
		if p.kind == "skill_e":
			_cast_crest_seq = _cast_seq
		if rng.randf() < item_effect("sword_echo_crest", "chance") and p.target != null and is_instance_valid(p.target):
			_deal_proc(p.target, item_effect("sword_echo_crest", "proc_atk") * proc_atk())
			if p.target is Node3D:
				Vfx.cross_slash(foxy, (p.target as Node3D).global_position, foxy.forward())


## Sát thương ra = gốc × atk_mult × Thiên Phú × Suy Yếu × Tinh anh/Boss × xuyên giáp + Vương Miện
## + Đá Mài, rồi gieo Chí mạng. Trả {damage, is_crit}.
func modify_outgoing_damage(raw_dmg: float, weapon: StringName, target: Node, is_basic: bool,
		is_skill_e: bool, is_hold: bool, is_ult: bool) -> Dictionary:
	var d := raw_dmg * atk_mult
	var t := talent(weapon)
	match weapon:
		&"Sword":
			if is_basic and t >= 1: d *= 1.2
			if is_basic and _combo_finisher and has_item("sword_tassel"):
				d *= 1.0 + item_effect("sword_tassel", "finisher_bonus")
			if is_skill_e and t >= 3: d *= 1.25
			if is_ult and t >= 5: d *= 1.45
		&"Fan":
			if is_basic and t >= 1: d *= 1.2
			if is_skill_e and t >= 3: d *= 1.35
		&"Gun":
			if is_basic and t >= 2: d *= 1.15
			if is_basic and has_item("gun_powder_pouch") and foxy != null and int(foxy.gun_ammo) <= 0:
				d *= 1.0 + item_effect("gun_powder_pouch", "last_shot_bonus")
			if is_skill_e and t >= 3: d *= 1.25
			if is_ult and t >= 5: d *= 1.45
		&"Hammer":
			if is_basic and t >= 1: d *= 1.25
			if is_skill_e and t >= 3: d *= 1.3
			if has_item("hammer_heavy_core") and is_crowd_controlled(target):
				d *= 1.0 + item_effect("hammer_heavy_core", "cc_bonus_dmg")
	if target != null and _weakened.has(foe_of(target).get_instance_id()):
		d *= 1.2
	var elite := is_elite_or_boss(target)
	if elite:
		d *= 1.0 + elite_boss_bonus
	if armor_pen_ratio > 0.0 and is_armored(target):
		# Mai / giáp chặn ~70% ST: trả lại phần bị chặn theo tỉ lệ xuyên giáp
		d *= 1.0 + armor_pen_ratio * Rules.ARMOR_BLOCK / (1.0 - Rules.ARMOR_BLOCK) * 0.5
	var crown_ratio := item_effect("eternal_crown", "ratio")
	if crown_ratio > 0.0:
		var bonus := missing_hp(target) * crown_ratio
		if elite:
			bonus = minf(bonus, item_effect("eternal_crown", "boss_cap_proc_atk") * proc_atk())
		d += maxf(bonus, 0.0)
	if is_basic:
		d += item_effect("whetstone", "true_damage")
	var is_crit := crit_chance > 0.0 and rng.randf() < crit_chance
	if is_crit:
		d *= crit_dmg
	return {"damage": d, "is_crit": is_crit}


## Hút máu: phần lẻ cộng dồn sang đòn sau; trần hồi Rules.LIFESTEAL_HEAL_PER_SEC máu tối đa mỗi giây.
func _steal_life(damage_dealt: float) -> void:
	var hn = foxy.health_node if foxy != null else null
	if lifesteal_ratio <= 0.0 or damage_dealt <= 0.0 or hn == null:
		return
	if int(hn.hp) >= int(hn.max_hp):
		_steal_carry = 0.0
		return
	var heal := minf(damage_dealt * lifesteal_ratio, maxf(float(hn.max_hp) * Rules.LIFESTEAL_HEAL_PER_SEC - _steal_spent, 0.0))
	_steal_spent += heal
	_steal_carry += heal
	var whole := floori(_steal_carry + 0.0001)
	if whole > 0:
		_steal_carry -= float(whole)
		hn.heal(whole)


## Hiệu ứng khi trúng: Hút máu, Găng Tay Sét, Nhẫn Lửa, Mảnh Băng, Mắt Bão, Bạo Kích Dây Chuyền.
func on_hit_enemy(target: Node, damage_dealt: float, is_crit: bool, is_basic: bool) -> void:
	_steal_life(damage_dealt)
	if target == null or not is_instance_valid(target):
		return
	if is_basic and _combo_finisher and not _combo_finisher_passive_given and current_weapon() == &"Sword" and has_item("sword_tassel"):
		_combo_finisher_passive_given = true
		foxy.add_passive(roundi(item_effect("sword_tassel", "passive_gain")))
	if current_weapon() == &"Fan" and has_item("fan_gale_charm"):
		_deal_proc(target, item_effect("fan_gale_charm", "proc_atk") * proc_atk())
		if target is Node3D:
			Vfx.proc_fx(foxy, (target as Node3D).global_position, &"frost")
	if is_basic and current_weapon() == &"Gun" and has_item("gun_ricochet_scope") and damage_dealt > 0.0 and target is Node3D:
		var bounces := roundi(item_effect("gun_ricochet_scope", "bounces"))
		var ratio := item_effect("gun_ricochet_scope", "ratio")
		var rad := _static_param("gun_ricochet_scope", "radius", 6.0)
		var b_count := 0
		for e in _enemies_near((target as Node3D).global_position, rad):
			if foe_of(e) == foe_of(target) or b_count >= bounces:
				continue
			_deal_proc(e, damage_dealt * ratio)
			Vfx.proc_fx(foxy, (e as Node3D).global_position, &"lightning")
			b_count += 1
	if is_basic and has_item("lightning_gauntlet"):
		basic_hit_count += 1
		if basic_hit_count % int(_static_param("lightning_gauntlet", "every_n_hits", 4.0)) == 0:
			var n := 0
			for e in _enemies_near(target.global_position, 6.0):
				if foe_of(e) == foe_of(target) or n >= int(_static_param("lightning_gauntlet", "targets", 2.0)):
					continue
				_deal_proc(e, item_effect("lightning_gauntlet", "proc_atk") * proc_atk())
				Vfx.proc_fx(foxy, e.global_position, &"lightning")
				n += 1
	if has_item("fire_ring"):
		_burns[foe_of(target).get_instance_id()] = {"node": target, "t": _static_param("fire_ring", "duration", 3.0),
			"dps": item_effect("fire_ring", "proc_atk_per_sec") * proc_atk(), "acc": 0.0}
		Vfx.proc_fx(foxy, target.global_position, &"fire")
	if has_item("frost_shard") and target is Node3D:
		foxy.apply_enemy_slow(target, _static_param("frost_shard", "duration", 2.0),
			1.0 - clampf(item_effect("frost_shard", "slow"), 0.0, 0.9))
		Vfx.proc_fx(foxy, (target as Node3D).global_position, &"frost")
	if is_crit:
		if has_item("storm_eye"):
			for e in _enemies_near(target.global_position, 2.5):
				if foe_of(e) != foe_of(target):
					_deal_proc(e, item_effect("storm_eye", "proc_atk") * proc_atk())
					Vfx.proc_fx(foxy, e.global_position, &"lightning")
		if has_augment("chain_crit"):
			foxy.add_passive(int(augment_param("chain_crit", "passive_on_crit", 1.0)))
			foxy._stamina_regen_delay_timer = maxf(foxy._stamina_regen_delay_timer - augment_param("chain_crit", "stamina_delay_cut", 0.2), 0.0)


## Tham số không theo sao của Trang bị (thời lượng, số mục tiêu...).
func _static_param(item_id: String, key: String, default: float) -> float:
	var def: Resource = Catalog.item(item_id)
	if def == null:
		return default
	var v = def.effect_params.get(key, default)
	return float(v[0]) if v is Array else float(v)


## Sát thương proc (đã tính sẵn theo Base Proc ATK) – đi thẳng qua HurtArea, không qua lại modifier.
func _deal_proc(enemy: Node, amount: float) -> void:
	if enemy == null or not is_instance_valid(enemy) or amount <= 0.0:
		return
	# `attack_landed` của đòn chém mang vùng nhận đòn chứ không phải con quái
	var hurt: Node = enemy if enemy is HurtArea3D else enemy.get_node_or_null("HurtArea3D")
	if enemy is HurtArea3D and enemy.get_parent() != null:
		enemy = enemy.get_parent()
	if enemy.has_method("is_dead") and bool(enemy.call("is_dead")):
		return
	_in_proc = true
	var dir := Vector3.ZERO
	if enemy is Node3D and foxy != null:
		dir = (enemy as Node3D).global_position - foxy.global_position
		dir.y = 0.0
		dir = dir.normalized() if dir.length_squared() > 0.001 else Vector3.ZERO
	if hurt != null and hurt.has_method("take_damage"):
		hurt.take_damage(dir, amount)
	elif enemy.has_method("take_damage"):
		enemy.call("take_damage", amount)
	_in_proc = false


## Bản công khai cho Echo / hệ thống ngoài: sát thương proc đi thẳng, không qua lại modifier.
func deal_proc(enemy: Node, amount: float) -> void:
	_deal_proc(enemy, amount)


## Thiêu đốt (Nhẫn Lửa) – dùng chung cho đòn Echo.
func apply_burn(target: Node, dps: float, duration: float) -> void:
	if target == null or not is_instance_valid(target) or dps <= 0.0:
		return
	_burns[foe_of(target).get_instance_id()] = {"node": target, "t": duration, "dps": dps, "acc": 0.0}


func enemies_near(center: Vector3, radius: float) -> Array:
	return _enemies_near(center, radius)


func is_processing_proc() -> bool:
	return _in_proc


## Con quái / Boss thật của một mục tiêu: Hỏa Long có nhiều điểm trúng (DragonHitPart) → trả về con rồng.
static func foe_of(target: Node) -> Node:
	if is_instance_of(target, DRAGON_PART) and is_instance_valid(target.boss):
		return target.boss
	return target


## Máu đã mất của mục tiêu (Vương Miện Vĩnh Cửu).
func missing_hp(target: Node) -> float:
	if target == null or not is_instance_valid(target):
		return 0.0
	var foe := foe_of(target)
	var mx = foe.get("max_hp") if "max_hp" in foe else foe.get("hp_max")
	return maxf(float(mx) - float(foe.get("hp")), 0.0) if mx != null and "hp" in foe else 0.0


func is_elite_or_boss(target: Node) -> bool:
	if target == null or not is_instance_valid(target):
		return false
	target = foe_of(target)
	if target.is_in_group("boss"):
		return true
	var file := _script_file(target)
	return ELITE_SCRIPTS.has(file) or file.ends_with("_boss")


func is_armored(target: Node) -> bool:
	return target != null and is_instance_valid(target) and ARMORED_SCRIPTS.has(_script_file(target))


func is_crowd_controlled(target: Node) -> bool:
	if target == null or not is_instance_valid(target):
		return false
	if "endless_slow_timer" in target and float(target.get("endless_slow_timer")) > 0.0:
		return true
	if "slow_duration" in target and float(target.get("slow_duration")) > 0.0:
		return true
	if "_stun_timer" in target and float(target.get("_stun_timer")) > 0.0:
		return true
	if "stun_timer" in target and float(target.get("stun_timer")) > 0.0:
		return true
	if target.has_method("is_stunned") and bool(target.call("is_stunned")):
		return true
	return false


func _script_file(n: Node) -> String:
	var s: Script = n.get_script()
	return s.resource_path.get_file().get_basename() if s != null else ""


func _enemies_near(center: Vector3, radius: float) -> Array:
	var out: Array = []
	var parts := {}   # Boss nhiều điểm trúng: chỉ lấy điểm gần tâm nhất
	if foxy == null or not foxy.is_inside_tree():
		return out
	for e in foxy.get_tree().get_nodes_in_group("enemy"):
		if not (e is Node3D) or not is_instance_valid(e):
			continue
		if e.has_method("is_dead") and bool(e.call("is_dead")):
			continue
		var d := (e as Node3D).global_position.distance_to(center)
		if d > radius:
			continue
		var foe := foe_of(e)
		if foe == e:
			out.append(e)
		elif not parts.has(foe) or d < float(parts[foe][1]):
			parts[foe] = [e, d]
	for foe in parts:
		out.append(parts[foe][0])
	return out


# --- Nhịp mỗi khung --------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if not _attached or foxy == null or not is_instance_valid(foxy):
		return
	var changed := false
	for name in _buffs.keys():
		var b: Dictionary = _buffs[name]
		b.t = float(b.t) - delta
		if float(b.t) <= 0.0:
			_buffs.erase(name)
			changed = true
	_weapon_master_cd = maxf(_weapon_master_cd - delta, 0.0)
	if _steal_spent > 0.0 and foxy.health_node != null:
		_steal_spent = maxf(_steal_spent - float(foxy.health_node.max_hp) * Rules.LIFESTEAL_HEAL_PER_SEC * delta, 0.0)
	if _shield_t > 0.0:
		_shield_t -= delta
		if _shield_t <= 0.0:
			virtual_shield = 0.0
	_tick_air_regen(delta)
	_tick_burns(delta)
	for id in _weakened.keys():
		_weakened[id] = float(_weakened[id]) - delta
		if float(_weakened[id]) <= 0.0:
			_weakened.erase(id)
	_tick_lava(delta)
	_tick_aftershocks(delta)
	_tick_cyclone_regen(delta)
	_track_state()
	if has_augment("endless_passive") and _in_combat():
		_passive_regen_acc += delta
		var iv := augment_param("endless_passive", "regen_interval", 1.5)
		while _passive_regen_acc >= iv:
			_passive_regen_acc -= iv
			foxy.add_passive(1)
	_refresh_acc += delta
	if changed or _refresh_acc >= 0.25:
		_refresh_acc = 0.0
		refresh_stats()


## Hỏa Long đang bay: vũ khí cận chiến khó trúng → năng lượng tự hồi chậm để luôn còn chiêu E (không thì kẹt trận).
func _tick_air_regen(delta: float) -> void:
	var dragon := get_tree().get_first_node_in_group("red_dragon")
	if dragon == null or not _in_combat() or bool(dragon.call("is_dead")) or not bool(dragon.call("is_airborne")):
		_air_regen_t = 0.0
		return
	_air_regen_t += delta
	while _air_regen_t >= Rules.AIR_BOSS_ENERGY_INTERVAL:
		_air_regen_t -= Rules.AIR_BOSS_ENERGY_INTERVAL
		foxy.add_passive(1)


func _tick_burns(delta: float) -> void:
	for id in _burns.keys():
		var b: Dictionary = _burns[id]
		var node = b.node
		if node == null or not is_instance_valid(node):
			_burns.erase(id)
			continue
		var step := minf(delta, float(b.t))
		b.t = float(b.t) - delta
		b.acc = float(b.acc) + float(b.dps) * step
		if float(b.acc) >= 1.0 or float(b.t) <= 0.0:
			_deal_proc(node, float(b.acc))
			b.acc = 0.0
		if float(b.t) <= 0.0:
			_burns.erase(id)


func _tick_lava(delta: float) -> void:
	for i in range(_lava.size() - 1, -1, -1):
		var z := _lava[i]
		z.t = float(z.t) - delta
		z.acc = float(z.acc) + delta
		if float(z.acc) >= 0.5:
			z.acc = 0.0
			for e in _enemies_near(z.pos, 3.5):
				_deal_proc(e, 0.4 * proc_atk())
		if float(z.t) <= 0.0:
			_lava.remove_at(i)


func _tick_aftershocks(delta: float) -> void:
	for i in range(_aftershocks.size() - 1, -1, -1):
		var a := _aftershocks[i]
		a.t = float(a.t) - delta
		if float(a.t) <= 0.0:
			var center: Vector3 = a.pos
			var radius := float(a.radius)
			var dmg := float(a.dmg)
			for e in _enemies_near(center, radius):
				_deal_proc(e, dmg)
			Vfx.proc_fx(foxy, center, &"aftershock")
			_aftershocks.remove_at(i)


func _tick_cyclone_regen(delta: float) -> void:
	if not _buffs.has("fan_cyclone_regen") or foxy == null or foxy.health_node == null:
		return
	var b: Dictionary = _buffs["fan_cyclone_regen"]
	var rate := float(b.get("rate", 0.0))
	if rate <= 0.0:
		return
	b["acc"] = float(b.get("acc", 0.0)) + float(foxy.health_node.max_hp) * rate * delta
	if float(b["acc"]) >= 1.0:
		var heal_i := int(floor(float(b["acc"])))
		b["acc"] = float(b["acc"]) - float(heal_i)
		foxy.health_node.heal(heal_i)


func burning_count() -> int:
	return _burns.size()


func lava_count() -> int:
	return _lava.size()


## Theo dõi state FSM: đánh số lượt tung Skill E / Hold (Nộ +10 một lần / lượt) và hiệu ứng sau Ultimate.
func _track_state() -> void:
	var s := _state_name()
	if s == _last_state:
		return
	var prev := _last_state
	_last_state = s
	if s in ["skill_e", "hold", "knockup"] and not (prev in ["skill_e", "hold", "knockup"]):
		notify_cast_started()
		if s == "hold" and current_weapon() == &"Sword" and talent(&"Sword") >= 4:
			_sword_cross_slash.call_deferred()
		if s == "skill_e" and current_weapon() == &"Hammer" and has_item("hammer_seismic_anvil") and _cast_anvil_seq != _cast_seq:
			_cast_anvil_seq = _cast_seq
			_schedule_aftershock(foxy.global_position + foxy.forward() * 1.5)
	if s == "ultimate":
		_on_ultimate_started()
	elif prev == "ultimate":
		_on_ultimate_finished()


## Bắt đầu một lượt tung Skill E / Hold: lượt này trúng lần đầu thì Nộ +10, kích hoạt Echo Lôi Ảnh Dự Bị & Ngọc Bội Lốc Xoáy.
func notify_cast_started() -> void:
	_cast_seq += 1
	if current_weapon() == &"Fan" and has_item("fan_cyclone_jade"):
		_buffs["fan_cyclone_regen"] = {"t": 3.0, "acc": 0.0, "rate": item_effect("fan_cyclone_jade", "heal_pct_per_sec")}
	if echo_squad != null and is_instance_valid(echo_squad):
		echo_squad.call("on_cast_started")


func _state_name() -> String:
	if foxy == null or foxy.fsm == null or foxy.fsm.current_state == null:
		return ""
	return String(foxy.fsm.current_state.name).to_lower()


func _attack_kind() -> String:
	if force_attack_kind != "":
		return force_attack_kind
	if _source_kind != "":
		return _source_kind
	match _state_name():
		"skill_e":
			return "skill_e"
		"hold", "knockup":
			return "hold"
		"ultimate":
			return "ult"
		"attack_dash":
			return "dash"
	return "basic"


func _on_ultimate_started() -> void:
	if current_weapon() == &"Gun" and talent(&"Gun") >= 5:
		foxy.gun_ammo = foxy.gun_max_ammo
		foxy.is_reloading_gun = false


func _on_ultimate_finished() -> void:
	var cw := current_weapon()
	if talent(cw) < 5:
		return
	match cw:
		&"Sword":
			_buffs["sword_ult_speed"] = {"t": 6.0, "value": 0.3}
			refresh_stats()
		&"Fan":
			foxy.spawn_fan_tornado(3.0)
			foxy.spawn_fan_tornado(6.5)
		&"Hammer":
			_lava.append({"pos": foxy.global_position, "t": 5.0, "acc": 0.0})
			Vfx.lava_zone(foxy, foxy.global_position, 3.5, 5.0)


## Kiếm Mốc 4: Hold tạo thêm 1 nhát chém nổ chéo trước mặt.
func _sword_cross_slash() -> void:
	if foxy == null or not is_instance_valid(foxy):
		return
	var center: Vector3 = foxy.global_position + foxy.forward() * 1.6
	Vfx.cross_slash(foxy, center, foxy.forward())
	for e in _enemies_near(center, 2.6):
		_deal_proc(e, float(foxy.sword_damage) * 1.5 * atk_mult)


func _in_combat() -> bool:
	if run == null or not is_instance_valid(run) or not ("state" in run):
		return true
	var st := int(run.state)
	var wave_st := int(run.RunState.COMBAT_WAVE) if "RunState" in run else 6
	var boss_st := int(run.RunState.BOSS_COMBAT) if "RunState" in run else 5
	return st == wave_st or st == boss_st


func _input(event: InputEvent) -> void:
	if not _attached or foxy == null or not is_instance_valid(foxy) or event == null:
		return
	var tree := get_tree()
	if tree != null and tree.paused:
		return
	if not event.is_pressed() or event.is_echo():
		return
	var is_q := (InputMap.has_action("time_switch") and event.is_action("time_switch")) \
		or (event is InputEventKey and (event as InputEventKey).keycode == KEY_Q)
	if not is_q:
		return
	# Echo tự tung chiêu (EchoSquad.auto_cast) – phím Q chỉ bị nuốt để không đổi ngày / đêm trong Vô Tận.
	var vp := get_viewport()
	if vp != null:
		vp.set_input_as_handled()


func _buff_value(name: String) -> float:
	return float((_buffs.get(name, {}) as Dictionary).get("value", 0.0))


func _on_health_changed(hp: int, max_hp: int) -> void:
	if not _syncing_hp and _last_hp >= 0 and hp < _last_hp and hp > 0:
		gain_ultimate(Rules.ULT_GAIN_HURT)
		if has_augment("root_aegis") and foxy != null and is_instance_valid(foxy):
			var r := augment_param("root_aegis", "radius", 3.5)
			var slow_dur := augment_param("root_aegis", "slow_duration", 2.0)
			var slow_ratio := augment_param("root_aegis", "slow_ratio", 0.30)
			for e in _enemies_near(foxy.global_position, r):
				if foxy.has_method("apply_enemy_slow"):
					foxy.apply_enemy_slow(e, slow_dur, clampf(1.0 - slow_ratio, 0.1, 1.0))
			Vfx.proc_fx(foxy, foxy.global_position, &"root")
	_last_hp = hp
	if run != null and is_instance_valid(run) and "player_hp" in run:
		run.player_max_hp = maxi(max_hp - item_max_hp, 1)
		run.player_hp = clampi(hp, 0, run.player_max_hp + item_max_hp)
