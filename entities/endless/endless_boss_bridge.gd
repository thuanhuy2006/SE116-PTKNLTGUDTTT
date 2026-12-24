extends Node

## EndlessBossBridge – nối run Endless vào phòng Boss (TICKET-04). Vòng xoay theo (Stage - 1) % 3:
## 0 Elderroot (levels/forest/forest_boss.tscn) · 1 Vệ Thần Sa Thạch (Đấu trường Endless chế độ Boss) ·
## 2 Pharaoh Khafra (levels/desert/pyramid_boss_room.tscn).
## Gắn vào gốc scene (EndlessRunManager tự gắn khi đổi sang scene Boss; Đấu trường gắn cho Golem) và:
## - Đồng bộ Foxy theo run (EndlessCombatModifier đã gắn sẵn: máu, vũ khí đã mở, Trang bị, Lõi).
## - Level.death_handled_externally = true: chết → Hồi sinh bằng Vàng (giữ nguyên máu Boss) / Tổng kết.
## - Scale Boss: máu × 1,30^(S-1), sát thương × 1,16^(S-1) (Golem: thang 100 máu ×5, 750 máu nền, to ×2,4).
## - Tắt phần thưởng / đích Cốt truyện (WeaponPickup Quạt, Hổ phách, Lõi Sự sống, Rương kho báu, cửa ra).
## - Hạ Boss: Cục Hồi Máu 50% Max HP, chờ 2,5 s → complete_boss() (thưởng 15 + Stage × 3 + Lợi tức + 4 EXP,
##   Stage + 1, Auto-Save) → về Đấu trường.

signal boss_spawned(boss: Node)
signal boss_won(stage: int)

const Rules := preload("res://data/endless/endless_rules.gd")
const UIFlow := preload("res://entities/endless/endless_ui_flow.gd")
const HEAL_ORB_SCRIPT := preload("res://entities/endless/endless_heal_orb.gd")
const GOLEM_SCRIPT := "res://entities/enemies/desert/sandstone_golem_boss.gd"
const GOLEM_BASE_HP := 750.0
const GOLEM_MODEL_SCALE := 2.4
## Thang sát thương cũ (Foxy 20 máu) → thang 100 máu.
const LEGACY_DAMAGE_SCALE := 5
const RETURN_DELAY := 2.5

var kind: StringName = &""
var stage: int = 1
var scene_root: Node = null
var player: Node3D = null
var boss: Node = null
var boss_controller: Node = null
var hp_mult: float = 1.0
var dmg_mult: float = 1.0
var won: bool = false
## false: không tự đổi scene về Đấu trường sau khi thắng (autotest tự gọi).
var auto_return: bool = true
var heal_orb: Node3D = null
var combat_elapsed: float = 0.0
var overtime_tier: int = 0


static func boss_hp_mult(p_stage: int) -> float:
	return Rules.boss_hp_mult(p_stage)


static func boss_dmg_mult(p_stage: int) -> float:
	return Rules.boss_dmg_mult(p_stage)


## Gắn bridge vào `scene` theo Boss của Giai đoạn hiện tại. Trả về bridge (đã setup).
static func attach(scene: Node) -> Node:
	var erm := UIFlow.manager()
	var existing := scene.get_node_or_null("EndlessBossBridge")
	if existing != null:
		return existing
	var b: Node = load("res://entities/endless/endless_boss_bridge.gd").new()
	b.name = "EndlessBossBridge"
	b.kind = StringName(erm.call("boss_kind")) if erm != null else &""
	b.stage = int(erm.get("stage")) if erm != null else 1
	b.scene_root = scene
	scene.add_child(b)
	b.call("setup")
	return b


func setup() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	combat_elapsed = 0.0
	overtime_tier = 0
	hp_mult = boss_hp_mult(stage)
	dmg_mult = boss_dmg_mult(stage)
	player = _find_player()
	for n in scene_root.find_children("*", "Node", true, false):
		if "handle_input" in n:
			n.set("handle_input", false)
	if "death_handled_externally" in scene_root:
		scene_root.set("death_handled_externally", true)
	if player != null:
		var health = player.get("health_node")
		if health != null and not health.died.is_connected(_on_player_died):
			health.died.connect(_on_player_died)
	match kind:
		&"elderroot":
			_setup_arena_boss("Elderroot")
		&"mire":
			_setup_arena_boss("MireSovereign")
			_open_mire_to_all_weapons()
		&"dragon":
			_setup_dragon()
		&"golem":
			_setup_golem()
		&"pharaoh":
			_setup_pharaoh()
	_setup_minions()
	load("res://ui/endless/endless_hud_overlay.gd").mount(scene_root, self)
	get_tree().call_group("hud", "flash_message", "Giai đoạn %d – Boss: %s" % [stage, _boss_title()], 3.0)


func _physics_process(delta: float) -> void:
	if won or boss == null or not is_instance_valid(boss):
		return
	var tree := get_tree()
	if tree != null and tree.paused:
		return
	combat_elapsed += delta
	if kind == &"mire" and minions != null and int(boss.get("phase")) >= 2 and bool(minions.get("running")):
		_stop_minions()   # pha 2: hang sụp, đánh trên bè giữa sông – quái kèm không đứng được
	var par := Rules.par_time_for(EndlessRunManager.BOSS_ROUND)
	var next_tier := Rules.compute_overtime_tier(combat_elapsed, par)
	if next_tier != overtime_tier:
		overtime_tier = next_tier
		_apply_overtime(boss, kind, overtime_tier)


func get_combat_timer_info() -> Dictionary:
	var par := Rules.par_time_for(EndlessRunManager.BOSS_ROUND)
	var next_threshold := par if overtime_tier == 0 else (par + float(overtime_tier) * Rules.OVERTIME_STEP_SEC)
	return {
		"active": not won,
		"elapsed": combat_elapsed,
		"par_time": par,
		"overtime_tier": overtime_tier,
		"next_step_in": maxf(next_threshold - combat_elapsed, 0.0),
	}


func set_combat_elapsed_for_test(t: float) -> void:
	combat_elapsed = maxf(t, 0.0)
	var par := Rules.par_time_for(EndlessRunManager.BOSS_ROUND)
	overtime_tier = Rules.compute_overtime_tier(combat_elapsed, par)
	if boss != null and is_instance_valid(boss):
		_apply_overtime(boss, kind, overtime_tier)


func apply_boss_overtime_for_test(b_node: Node, b_kind: StringName, tier: int) -> void:
	_capture_boss_base(b_node, b_kind)
	_apply_overtime(b_node, b_kind, tier)


func _boss_title() -> String:
	var erm := UIFlow.manager()
	return String(erm.call("boss_name", stage)) if erm != null else String(kind)


func _find_player() -> Node3D:
	var p := scene_root.get_node_or_null("Player") as Node3D
	if p == null:
		p = scene_root.get_tree().get_first_node_in_group("player") as Node3D
	return p


# --- Boss có BossArena: Elderroot (forest_boss.tscn), Vua Đầm Lầy (swamp_boss.tscn) -------------

func _setup_arena_boss(boss_name: String) -> void:
	boss = scene_root.find_child(boss_name, true, false)
	boss_controller = scene_root.find_child("BossArena", true, false)
	if boss_controller != null:
		boss_controller.set("reward_weapon", &"")
		boss_controller.set("reward_amber", 0)
		var goal := boss_controller.get_node_or_null(boss_controller.get("goal"))
		boss_controller.set("goal", NodePath(""))
		_disable_goal(goal)
		boss_controller.connect("boss_defeated", _on_boss_defeated)
	_disable_goal(scene_root.find_child("Goal_LifeCore", true, false))
	if boss != null:
		var mhp := float(boss.get("max_hp")) * hp_mult * Rules.boss_hp_scale(kind)
		boss.set("max_hp", mhp)
		boss.set("hp", mhp)
		_capture_boss_base(boss, kind)
		_apply_overtime(boss, kind, overtime_tier)
		boss_spawned.emit(boss)


## Pha 2 ở cốt truyện dành cho Súng (bơi xa bè 21 m, nửa sát thương, chỉ đạn trúng họng mới đau). Vô Tận: bơi sát mép
## bè, bớt kháng, họng há là điểm yếu với mọi vũ khí, trèo lên bè sớm hơn. Số ở file cân bằng.
func _open_mire_to_all_weapons() -> void:
	if boss == null:
		return
	boss.set("gland_any_weapon", true)
	# số trong file tính cho bè (mép bắc cách tâm 9 m); đảo tròn trong sân thì giữ nguyên khoảng cách tới mép
	var deck := float(boss.get("deck_radius"))
	boss.set("swim_dist", Rules.balance.mire_swim_dist + (deck - 9.0 if deck > 0.0 else 0.0))
	boss.set("swim_side", Rules.balance.mire_swim_side)
	boss.set("chase_time", Rules.balance.mire_swim_time)
	boss.set("swim_mult", Rules.balance.mire_swim_mult)


# --- Hỏa Long (mountain_boss.tscn) ----------------------------------------------------------------

## Bộ điều khiển trận (`MountainBossController`) tự nhận Vô Tận (`endless_mode()`): bỏ cắt cảnh, lời thoại,
## nạp lại màn khi thua, thưởng Đá hỏa tinh. Cầu nối chỉnh máu 2 pha + sát thương và nghe `defeated`.
func _setup_dragon() -> void:
	boss = scene_root.find_child("RedDragon", true, false)
	for n in scene_root.find_children("*", "Node3D", true, false):
		if n.has_method("endless_mode"):
			boss_controller = n
			break
	if boss == null:
		return
	var k := hp_mult * Rules.boss_hp_scale(&"dragon")
	for key in ["phase1_hp", "phase2_hp"]:
		boss.set(key, float(boss.get(key)) * k)
	# pha bay + thổi gió: không cần Súng / Búa mới đánh được
	boss.set("air_rest_time", Rules.balance.dragon_air_rest)
	boss.set("air_fire_chance", Rules.balance.dragon_air_fire_chance)
	boss.set("wind_natural_rocks", Rules.balance.dragon_wind_rocks)
	boss.set("final_near_ratio", Rules.balance.dragon_blast_near)
	boss.set("final_far_ratio", Rules.balance.dragon_blast_far)
	_capture_boss_base(boss, &"dragon")
	_apply_overtime(boss, &"dragon", overtime_tier)
	var hud := scene_root.get_node_or_null("HUD/GameHud")
	if hud != null:
		hud.call("set_boss_title", _boss_title())   # màn cốt truyện không ghi tên rồng trên thanh máu
	boss.connect("defeated", _on_boss_defeated)
	boss_spawned.emit(boss)


# --- Quái kèm Boss (GĐ ≥ Rules.BOSS_MINIONS_FROM_STAGE) ---------------------------------------------

## Bộ gọi quái kèm (EndlessWaveDirector chế độ kèm Boss); null nếu Giai đoạn này Boss đánh một mình.
var minions: Node = null


## Tạo bộ gọi quái kèm; bắt đầu gọi khi Boss vào trận (`boss_active_changed(true)`), Vua Đầm Lầy sang pha bè thì thôi.
func _setup_minions() -> void:
	if not Rules.boss_has_minions(stage) or boss == null:
		return
	var d: Node3D = load("res://entities/endless/endless_wave_director.gd").new()
	d.name = "EndlessBossMinions"
	(boss as Node).get_parent().add_child(d)
	d.global_position = _minion_center()
	minions = d
	if boss.has_signal("boss_active_changed"):
		boss.connect("boss_active_changed", func(active: bool) -> void:
			if active and not won and is_instance_valid(d) and not bool(d.get("running")):
				d.call("start_minions", stage, Rules.BOSS_MINION_CAP, Rules.BOSS_MINION_INTERVAL))
	else:
		d.call("start_minions", stage, Rules.BOSS_MINION_CAP, Rules.BOSS_MINION_INTERVAL)


## Tâm sân Boss để gọi quái kèm: BossArena (Elderroot / Vua Đầm Lầy), tâm sàn (Hỏa Long) hoặc chỗ Boss.
func _minion_center() -> Vector3:
	var y := (boss as Node3D).global_position.y
	if (kind == &"elderroot" or kind == &"mire") and boss_controller is Node3D:
		var c := (boss_controller as Node3D).global_position
		return Vector3(c.x, y, c.z)
	if "arena_center" in boss:
		return boss.get("arena_center")
	return (boss as Node3D).global_position


func _stop_minions() -> void:
	if minions != null and is_instance_valid(minions):
		minions.call("clear_wave")


func _disable_goal(goal: Node) -> void:
	if goal == null:
		return
	if goal is Area3D:
		(goal as Area3D).set_deferred("monitoring", false)
	if goal is Node3D:
		(goal as Node3D).hide()
	if goal.is_in_group("level_goal"):
		goal.remove_from_group("level_goal")


# --- Vệ Thần Sa Thạch (Đấu trường chế độ Boss) ---------------------------------------------------

func _setup_golem() -> void:
	var g: Node3D = load(GOLEM_SCRIPT).new()
	g.name = "SandstoneGolemBoss"
	g.set("model_scale", GOLEM_MODEL_SCALE)
	g.set("drops_material", false)
	var spawn := scene_root.get_node_or_null("BossSpawnPoint") as Node3D
	g.position = spawn.position if spawn != null else Vector3(0, 0.3, -7)
	scene_root.add_child(g)
	var mhp := GOLEM_BASE_HP * hp_mult
	g.set("max_hp", mhp)
	g.set("hp", mhp)
	var base_dmg := int(g.get("damage"))
	if base_dmg < 5:
		g.set("damage", base_dmg * LEGACY_DAMAGE_SCALE)
	boss = g
	_capture_boss_base(boss, &"golem")
	_apply_overtime(boss, &"golem", overtime_tier)
	if g.has_signal(&"phase_changed"):
		g.connect(&"phase_changed", _on_golem_phase_changed.bind(g))
	g.call("begin_combat")
	var hud := scene_root.get_node_or_null("HUD/GameHud")
	if hud != null:
		hud.call("set_boss_title", _boss_title())
		hud.call("set_boss_active", true)
		hud.call("set_boss_health", mhp, mhp)
		g.connect("hp_changed", func(cur: float, mx: float) -> void:
			if is_instance_valid(hud):
				hud.call("set_boss_health", cur, mx))
	g.connect("died", func(_e: Node) -> void:
		if hud != null and is_instance_valid(hud):
			hud.call("set_boss_active", false)
		_on_boss_defeated())
	boss_spawned.emit(g)


# --- Pharaoh Khafra (pyramid_boss_room.tscn) ----------------------------------------------------

func _setup_pharaoh() -> void:
	boss_controller = scene_root.find_child("PyramidBossRoomController", true, false)
	boss = scene_root.find_child("PharaohKhafraBoss", true, false)
	if boss != null:
		boss.set("drops_material", false)
		for key in ["stage1_max_hp", "stage2_max_hp"]:
			boss.set(key, float(boss.get(key)) * hp_mult * Rules.boss_hp_scale(&"pharaoh"))
		boss.set("max_hp", float(boss.get("stage1_max_hp")))
		boss.set("hp", float(boss.get("stage1_max_hp")))
		var legacy := int(boss.get("s1_slam_damage")) < 5
		if legacy:
			for key in ["damage", "s1_slam_damage", "s1_wave_damage", "s1_pillar_damage", "s1_lunge_damage",
					"s2_nova_damage", "s2_pillar_damage", "s2_barrage_damage"]:
				boss.set(key, int(boss.get(key)) * LEGACY_DAMAGE_SCALE)
		boss.set("s2_supernova_instant_kill", false)
		_capture_boss_base(boss, &"pharaoh")
		_apply_overtime(boss, &"pharaoh", overtime_tier)
		if boss.has_signal(&"stage_changed"):
			boss.connect(&"stage_changed", _on_pharaoh_changed)
		if boss.has_signal(&"phase_changed"):
			boss.connect(&"phase_changed", _on_pharaoh_changed)
		boss_spawned.emit(boss)
	if boss_controller != null:
		boss_controller.connect("boss_defeated", _on_boss_defeated)


# --- Chết / Hồi sinh --------------------------------------------------------------------------

func _on_player_died() -> void:
	if won:
		return
	UIFlow.handle_player_death(scene_root, player)


# --- Thắng Boss -----------------------------------------------------------------------------

func _on_boss_defeated() -> void:
	if won:
		return
	won = true
	_stop_minions()
	if scene_root.has_method("on_boss_down"):
		scene_root.call("on_boss_down")
	var erm := UIFlow.manager()
	var vitality := erm != null and bool(erm.call("has_augment", "abundant_vitality"))
	heal_orb = HEAL_ORB_SCRIPT.new()
	heal_orb.name = "BossHealOrb"
	heal_orb.heal_ratio = Rules.HEAL_ORB_BOSS * (2.0 if vitality else 1.0)
	heal_orb.max_hp_bonus = 5 if vitality else 0
	heal_orb.auto_attract_delay = 0.6
	var host: Node = player.get_parent() if player != null else scene_root
	host.add_child(heal_orb)
	if player != null:
		heal_orb.global_position = player.global_position + Vector3(1.5, 0.0, 1.5)
	get_tree().call_group("hud", "flash_message", "Đã hạ %s!" % _boss_title(), 2.5)
	await get_tree().create_timer(RETURN_DELAY).timeout
	if not is_inside_tree():
		return
	finish_boss()


## Chốt thắng Boss (gọi sau 2,5 s): nhặt nốt Cục Hồi Máu, thưởng + Stage + 1 + Auto-Save, về Đấu trường.
func finish_boss() -> Dictionary:
	if heal_orb != null and is_instance_valid(heal_orb) and not bool(heal_orb.get("is_collected")) and player != null:
		heal_orb.call("collect", player)
	var erm := UIFlow.manager()
	if erm == null or int(erm.get("state")) != int(erm.RunState.BOSS_COMBAT):
		return {}
	var res: Dictionary = erm.call("complete_boss", overtime_tier)
	boss_won.emit(stage)
	load("res://entities/endless/endless_vfx_helper.gd").sfx(&"boss_win")
	get_tree().call_group("hud", "flash_message", "+%d Vàng" % (
		int(res.get("reward", 0)) + int(res.get("interest", 0))), 2.5)
	if auto_return:
		if scene_root.has_method("on_boss_round_finished"):
			scene_root.call("on_boss_round_finished")
		else:
			erm.call("return_to_arena")
	return res


func _on_golem_phase_changed(phase: int, g_node: Node) -> void:
	if g_node == null or not is_instance_valid(g_node):
		return
	var base: Dictionary = g_node.get_meta("endless_boss_base", {})
	if phase >= 2 and not base.is_empty():
		base.spds["move_speed"] = float(g_node.get("move_speed"))
		base.recs["recover_time"] = float(g_node.get("recover_time"))
		g_node.set_meta("endless_boss_base", base)
	_apply_overtime(g_node, &"golem", overtime_tier)


func _on_pharaoh_changed(_a = null, _b = null) -> void:
	if boss != null and is_instance_valid(boss):
		_apply_overtime(boss, &"pharaoh", overtime_tier)


func _capture_boss_base(b_node: Node, b_kind: StringName) -> void:
	if b_node == null or not is_instance_valid(b_node) or b_node.has_meta("endless_boss_base"):
		return
	var base := {"kind": String(b_kind), "dmgs": {}, "spds": {}, "recs": {}, "seeds": [], "seed_intervals": []}
	var dmg_keys: Array[String] = []
	var spd_keys: Array[String] = []
	var rec_keys: Array[String] = []
	match b_kind:
		&"elderroot":
			dmg_keys = ["claw_damage", "root_damage", "leap_damage", "root_touch_damage", "stomp_damage"]
			spd_keys = ["move_speed"]
			rec_keys = ["leap_recover", "leap_cooldown", "root_cooldown", "stomp_cooldown", "attack_gap"]
			var seeds = b_node.get("seed_damage")
			if seeds != null:
				for sv in seeds:
					base.seeds.append(int(sv))
			var seed_ivs = b_node.get("seed_interval")
			if seed_ivs != null:
				for iv in seed_ivs:
					base.seed_intervals.append(float(iv))
		&"golem":
			dmg_keys = ["damage"]
			spd_keys = ["move_speed", "charge_speed"]
			rec_keys = ["recover_time"]
		&"mire":
			dmg_keys = ["lunge_damage", "grab_tick_damage", "grab_end_damage", "spit_damage", "arc_damage",
				"tail_damage", "fall_damage"]
			spd_keys = ["run_speed", "stalk_speed"]
			rec_keys = ["pounce_cd", "roar_cd"]
		&"dragon":
			dmg_keys = ["claw_damage", "slam_damage", "fire_tick_damage", "dive_damage", "roar_strike_damage"]
			spd_keys = ["move_speed", "air_speed"]
			rec_keys = ["rage_cooldown", "fire_cooldown_high", "fire_cooldown_low", "wind_cooldown"]
		&"pharaoh":
			dmg_keys = ["damage", "s1_slam_damage", "s1_wave_damage", "s1_pillar_damage", "s1_lunge_damage",
				"s2_nova_damage", "s2_pillar_damage", "s2_barrage_damage"]
			spd_keys = ["s1_speed_p1", "s1_speed_p2", "s2_speed_p1", "s2_speed_p2"]
			rec_keys = ["s2_supernova_cooldown", "s1_minion_reinforce_interval"]
	for k in dmg_keys:
		if k in b_node:
			base.dmgs[k] = float(b_node.get(k))
	for k in spd_keys:
		if k in b_node:
			base.spds[k] = float(b_node.get(k))
	for k in rec_keys:
		if k in b_node:
			base.recs[k] = float(b_node.get(k))
	b_node.set_meta("endless_boss_base", base)


func _apply_overtime(b_node: Node, b_kind: StringName, tier: int) -> void:
	if b_node == null or not is_instance_valid(b_node):
		return
	if not b_node.has_meta("endless_boss_base"):
		_capture_boss_base(b_node, b_kind)
	var base: Dictionary = b_node.get_meta("endless_boss_base", {})
	if base.is_empty():
		return
	var ot_dmg := Rules.overtime_dmg_mult(tier)
	var ot_spd := Rules.overtime_speed_mult(tier)
	var total_dmg_mult := dmg_mult * ot_dmg
	for k in base.dmgs:
		b_node.set(String(k), maxi(roundi(float(base.dmgs[k]) * total_dmg_mult), 1))
	for k in base.spds:
		b_node.set(String(k), float(base.spds[k]) * ot_spd)
	for k in base.recs:
		b_node.set(String(k), float(base.recs[k]) / ot_spd)
	if b_kind == &"pharaoh" and "boss_stage" in b_node and "boss_phase" in b_node and "move_speed" in b_node:
		var stg_n := int(b_node.get("boss_stage"))
		var ph_n := int(b_node.get("boss_phase"))
		var sp_key := ("s%d_speed_p%d" % [clampi(stg_n, 1, 2), clampi(ph_n, 1, 2)])
		if base.spds.has(sp_key):
			b_node.set("move_speed", float(base.spds[sp_key]) * ot_spd)
	var seed_arr: Array = base.get("seeds", [])
	if not seed_arr.is_empty() and "seed_damage" in b_node:
		var seeds := PackedInt32Array()
		for sv in seed_arr:
			seeds.append(maxi(roundi(float(sv) * total_dmg_mult), 1))
		b_node.set("seed_damage", seeds)
	var iv_arr: Array = base.get("seed_intervals", [])
	if not iv_arr.is_empty() and "seed_interval" in b_node:
		var ivs := PackedFloat32Array()
		for iv in iv_arr:
			ivs.append(float(iv) / ot_spd)
		b_node.set("seed_interval", ivs)
