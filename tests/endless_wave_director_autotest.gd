extends SceneTree

## Kiểm tra tự động TICKET-03 – Đấu trường Endless, EndlessWaveDirector (16 quái), Cục Hồi Máu:
## - Bể quái: đủ 16 loại, nạp script / tạo node không null, đúng 4 Tinh Anh.
## - Công thức scale máu / sát thương / tốc độ ở GĐ 1 và GĐ 5 (+ trần tốc độ), bảng Vàng rơi.
## - Kế hoạch đợt: 6–14 quái, X-1..X-3 không Tinh Anh, X-3 nhiều tiểu đợt, X-4 luôn có Tinh Anh.
## - Đấu trường: HUD theo ADR 0005, Ấn sáng theo vùng quái, ánh sáng tím dần, chế độ Boss.
## - Trận thật: quái scale đúng GĐ 5, tối đa 7 quái sống cùng lúc, Vàng rơi + chữ nổi "+XG", dọn sạch →
##   Cục Hồi Máu (tự hút sau 1,5 s, hồi 30%) → thưởng (5 + Stage) + Lợi tức + 2 EXP → Auto-Save → Shop.
## - Không chạm save Cốt truyện (quái Endless không rơi nguyên liệu).
## Chạy: godot --headless --fixed-fps 60 --path . --script res://tests/endless_wave_director_autotest.gd

const Rules := preload("res://data/endless/endless_rules.gd")
const ARENA_SCENE := "res://levels/endless/endless_arena.tscn"
const POOL_PATH := "res://data/endless/enemy_pool.tres"
const EXPECTED_ELITES := ["night_wolf", "rhino_beetle", "desert_dune_cobra", "desert_sandstorm_wraith"]

var failures: Array[String] = []
var passes: int = 0
var sm: Node
var erm: Node
var arena
var director
var foxy
var _backup: Dictionary = {}
var _amber_before: int = 0


func _initialize() -> void:
	_run.call_deferred()


func check(cond: bool, label: String) -> void:
	if cond:
		passes += 1
		print("  PASS  ", label)
	else:
		failures.append(label)
		print("  FAIL  ", label)


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func near(a: float, b: float, eps: float = 0.001) -> bool:
	return absf(a - b) <= eps


func _run() -> void:
	sm = root.get_node_or_null("SaveManager")
	erm = root.get_node_or_null("EndlessRunManager")
	check(sm != null and erm != null, "có autoload SaveManager + EndlessRunManager")
	if sm == null or erm == null:
		_finish()
		return
	_backup_sections()
	t_pool()
	t_scaling()
	t_plans()
	await t_arena_setup()
	await t_wave_round_1()
	await t_concurrency_round_2()
	await t_swarm_round_3()
	await t_elite_round_4()
	await t_vitality_orb()
	await t_overtime_enrage()
	await t_boss_overtime()
	t_viper_scaling()
	t_story_isolation()
	if arena != null and is_instance_valid(arena):
		arena.free()
	erm.leave_run()
	_restore_sections()
	_finish()


func _finish() -> void:
	print("")
	print("KẾT QUẢ: %d PASS, %d FAIL" % [passes, failures.size()])
	for f in failures:
		print("  - ", f)
	quit(1 if failures.size() > 0 else 0)


func _backup_sections() -> void:
	var cfg: ConfigFile = sm.get("_cfg")
	for sec in ["endless_run", "endless_record", "progress", "progress_world"]:
		var d := {}
		if cfg.has_section(sec):
			for k in cfg.get_section_keys(sec):
				d[k] = cfg.get_value(sec, k)
		_backup[sec] = d
	_amber_before = int(load("res://components/pickups/amber_pickup.gd").get("total"))


func _restore_sections() -> void:
	var cfg: ConfigFile = sm.get("_cfg")
	for sec in ["endless_run", "endless_record"]:
		if cfg.has_section(sec):
			for k in cfg.get_section_keys(sec):
				sm.set_value(sec, k, null)
		for k in _backup[sec]:
			sm.set_value(sec, k, _backup[sec][k])


# --- [1] Bể quái --------------------------------------------------------------------------

func t_pool() -> void:
	print("[1] Bể quái (%d loại)" % (load(POOL_PATH).ids().size() if load(POOL_PATH) else 0))
	var pool = load(POOL_PATH)
	check(pool != null, "nạp được data/endless/enemy_pool.tres")
	var ids: Array = pool.ids()
	check(ids.size() >= 16, "ít nhất 16 loại quái (thực tế %d)" % ids.size())
	var unique := {}
	for id in ids:
		unique[id] = true
	check(unique.size() == ids.size(), "không trùng loại")
	var forest := 0
	var desert := 0
	var load_ok := true
	var node_ok := true
	for e in pool.entries:
		var path := String(e.script)
		var scr: Script = load(path)
		if scr == null:
			load_ok = false
			print("    không nạp được ", path)
			continue
		var n: Node = scr.new()
		if n == null or not n.has_signal("died") or not n.has_method("take_hit") or not ("max_hp" in n):
			node_ok = false
			print("    node không hợp lệ: ", path)
		if n != null:
			n.free()
		if String(e.region) == "forest":
			forest += 1
		elif String(e.region) == "desert":
			desert += 1
	check(load_ok, "nạp được script của mọi loại")
	check(node_ok, "tạo node được, có signal died / take_hit / max_hp (không null)")
	check(forest >= 7 and desert >= 9, "có đủ quái Rừng (%d ≥ 7) + Sa mạc (%d ≥ 9)" % [forest, desert])
	var elites: Array = []
	for e in pool.of_tier(2):
		elites.append(String(e.id))
	elites.sort()
	var want := EXPECTED_ELITES.duplicate()
	want.sort()
	var has_all := true
	for w in want:
		has_all = has_all and elites.has(w)
	check(has_all, "có đủ 4 Tinh Anh gốc: Sói đêm, Bọ sừng, Hổ mang cồn cát, Linh thể bão cát (%s)" % [elites])
	check(not pool.entry_for_script("res://entities/enemies/forest/beetle_larva.gd").is_empty(),
		"quái gọi ra (ấu trùng / hồn bão) có trong bảng tính Vàng")


# --- [2] Công thức scale ------------------------------------------------------------------------

func t_scaling() -> void:
	print("[2] Công thức scale + Vàng rơi")
	check(near(Rules.enemy_hp_mult(1, 1), 1.0) and near(Rules.enemy_dmg_mult(1), 1.0) and near(Rules.enemy_speed_mult(1), 1.0),
		"GĐ 1-1: máu / ST / tốc độ ×1")
	check(near(Rules.enemy_hp_mult(1, 4), 1.24), "GĐ 1-4: máu ×1,24 (+8% mỗi trận)")
	check(near(Rules.enemy_hp_mult(5, 1), pow(1.28, 4)) and near(Rules.enemy_hp_mult(5, 1), 2.68435, 0.0001),
		"GĐ 5-1: máu ×1,28^4 = 2,684")
	check(near(Rules.enemy_hp_mult(5, 3), pow(1.28, 4) * 1.16), "GĐ 5-3: máu ×1,28^4 × 1,16")
	check(near(Rules.enemy_dmg_mult(5), pow(1.16, 4)) and near(Rules.enemy_dmg_mult(5), 1.81064, 0.0001), "GĐ 5: ST ×1,16^4 = 1,811")
	check(near(Rules.enemy_speed_mult(5), 1.12), "GĐ 5: tốc độ ×1,12")
	check(near(Rules.enemy_speed_mult(13), 1.35) and near(Rules.enemy_speed_mult(40), 1.35), "tốc độ chạm trần ×1,35")
	check(Rules.enemy_gold(0, 1) == 0 and Rules.enemy_gold(1, 5) == 0 and Rules.enemy_gold(2, 9) == 0,
		"Vàng hạ quái = 0 ở mọi tầng (kinh tế tập trung sau trận)")
	check(near(Rules.par_time_for(1), 45.0) and near(Rules.par_time_for(3), 55.0) and near(Rules.par_time_for(5), 90.0),
		"Mốc thời gian chuẩn La Hoàn: 45s / 55s / 90s")
	check(Rules.compute_overtime_tier(45.0, 45.0) == 0 and Rules.compute_overtime_tier(45.1, 45.0) == 1
		and Rules.compute_overtime_tier(76.0, 45.0) == 3,
		"bậc Cường hóa tăng mỗi 15 s quá giờ")


# --- [3] Kế hoạch đợt ---------------------------------------------------------------------------

func t_plans() -> void:
	print("[3] Kế hoạch đợt quái theo trận")
	var d = load("res://entities/endless/endless_wave_director.gd").new()
	d.pool = load(POOL_PATH)
	var rng := RandomNumberGenerator.new()
	var size_ok := true
	var no_elite_early := true
	var elite_x4 := true
	var swarm_subs := true
	var known := true
	var ids: Array = d.pool.ids()
	for seed in 20:
		rng.seed = seed * 7919 + 3
		for s in range(1, 11):
			for r in range(1, 5):
				var plan: Array = d.build_wave_plan(s, r, rng)
				if plan.size() < 6 or plan.size() > 14:
					size_ok = false
				var elites := 0
				var max_sub := 0
				for e in plan:
					if int(e.tier) == 2:
						elites += 1
					max_sub = maxi(max_sub, int(e.sub_wave))
					if not ids.has(String(e.id)):
						known = false
				if r < 4 and elites > 0:
					no_elite_early = false
				if r == 4 and elites < 1:
					elite_x4 = false
				if r == 3 and max_sub < 1:
					swarm_subs = false
	d.free()
	check(size_ok, "mỗi trận 6–14 quái (GĐ 1–10)")
	check(known, "mọi quái trong kế hoạch thuộc bể 16 loại")
	check(no_elite_early, "X-1..X-3 không có Tinh Anh")
	check(elite_x4, "X-4 luôn có ít nhất 1 Tinh Anh (800 lần rút)")
	check(swarm_subs, "X-3 chia nhiều tiểu đợt nối tiếp")


# --- [4] Đấu trường ---------------------------------------------------------------------------

func t_arena_setup() -> void:
	print("[4] Đấu trường 28 × 28 m")
	var cfg: ConfigFile = sm.get("_cfg")
	for k in (cfg.get_section_keys("endless_run") if cfg.has_section("endless_run") else []):
		sm.set_value("endless_run", k, null)
	erm.start_new_run(11)
	erm.choose_weapon(&"Sword")
	erm.augment_choices[0] = "scholar"
	erm.choose_augment(0)
	arena = (load(ARENA_SCENE) as PackedScene).instantiate()
	root.add_child(arena)
	await frames(6)
	director = arena.get_node("WaveDirector")
	foxy = arena.get_node("Player")
	check(arena.get_node_or_null("HUD/GameHud") != null, "HUD/GameHud có trong đấu trường (ADR 0005)")
	var host = arena.get_node_or_null("HudHost")
	check(host != null and host.get("hud") == arena.get_node("HUD/GameHud") and host.get("player") == foxy,
		"HudHost nối đủ hud + player")
	check(not bool(foxy.get("show_passive_hud")) and foxy.get_node_or_null("PassiveHUD") == null, "Foxy show_passive_hud = false")
	check(foxy.get("combat_modifier") != null, "Foxy gắn EndlessCombatModifier khi vào đấu trường")
	check(arena.get_node("Bounds").radius == 18.0, "sân tròn bán kính 18 m (chi tiết: endless_bounds_autotest)")
	var view: Node3D = arena.get_node("GuardianArena")
	var idx: Array[int] = []
	var lit_ok := true
	for s in range(1, 6):
		arena.apply_theme(s, false)
		idx.append(int(arena.theme_index))
		lit_ok = lit_ok and is_equal_approx((view.call("region_glow") as Vector4)[(s - 1) % 4], 1.0)
	var want_idx: Array[int] = [0, 1, 2, 3, 0]
	check(idx == want_idx and lit_ok, "phần Ấn sáng theo vùng quái của Giai đoạn: %s" % [idx])
	var corr: Array[float] = []
	for s: int in [1, 3, 4, 7, 12]:
		corr.append(arena.corruption_for_stage(s))
	var want_corr: Array[float] = [0.0, 0.0, 0.25, 1.0, 1.0]
	check(corr == want_corr, "mức tha hóa ở GĐ 1, 3, 4, 7, 12: %s" % [corr])
	arena.apply_theme(7, false)
	var sun := arena.get_node("Sun") as DirectionalLight3D
	check(is_equal_approx(view.call("corruption"), 1.0) and sun.light_color.is_equal_approx(arena.THEME_CORRUPT.sun_color),
		"vào thẳng GĐ 7: vết nứt + ánh sáng tím đúng ngay, không chờ chuyển màu")
	arena.apply_theme(1, false)
	check(is_equal_approx(view.call("corruption"), 0.0) and String(arena.current_theme.name) == "Đấu trường Hộ Vệ"
		and sun.light_color.is_equal_approx(arena.THEME_CALM.sun_color), "GĐ 1: nắng ấm, không vết nứt")
	arena.set_mode(arena.Mode.BOSS_MODE, false)
	check(int(arena.mode) == int(arena.Mode.BOSS_MODE) and String(arena.current_theme.name) == "Hoàng hôn"
		and arena.get_node_or_null("GuardianArena") == view, "BOSS_MODE: cùng sân, ánh hoàng hôn cho Golem")
	arena.set_mode(arena.Mode.WAVE_MODE, false)
	check(int(arena.mode) == int(arena.Mode.WAVE_MODE) and int(arena.theme_index) == 0
		and String(arena.current_theme.name) == "Đấu trường Hộ Vệ", "về WAVE_MODE, ánh sáng GĐ 1")
	director.telegraph_time = 0.1
	foxy.health_node._invuln = 9999.0  # quái không hạ được Foxy trong lúc test đợt


## Hạ ngay mọi quái đang sống (qua _die như khi hết máu).
func kill_all() -> int:
	var n := 0
	for e in director.alive_enemies():
		if is_instance_valid(e) and not bool(e.call("is_dead")):
			e.set("hp", 0.0)
			e.call("_die", Vector3.FORWARD)
			n += 1
	return n


func _prepare_round(stage: int, round_no: int) -> void:
	erm.stage = stage
	erm.round_index = round_no
	erm._set_state(erm.RunState.SHOP)
	foxy.health_node._invuln = 9999.0


# --- [5] Trận thật GĐ 5-1 ---------------------------------------------------------------------

func t_wave_round_1() -> void:
	print("[5] Trận 5-1: scale, Vàng rơi, Cục Hồi Máu, thưởng + Lợi tức + EXP")
	_prepare_round(5, 1)
	erm.gold = 25
	var h = foxy.health_node
	h.hp = 40
	h.changed.emit(h.hp, h.max_hp)
	var spawned: Array = []
	var on_spawn := func(e: Node) -> void: spawned.append(e)
	director.enemy_spawned.connect(on_spawn)
	var gold_events := [0]
	var on_kill := func(_e: Node, g: int) -> void: gold_events[0] += g
	director.enemy_killed.connect(on_kill)
	var gold0: int = erm.gold
	check(arena.start_round() and erm.state == erm.RunState.COMBAT_WAVE and bool(director.running), "vào trận 5-1")
	var plan_size: int = director.last_plan.size()
	var scale_ok := true
	var drops_ok := true
	var checked := {}
	for i in 900:
		await physics_frame
		for e in spawned:
			if not is_instance_valid(e) or checked.has(e.get_instance_id()):
				continue
			checked[e.get_instance_id()] = true
			var base: Dictionary = e.get_meta("endless_base", {})
			if base.is_empty() or not near(float(e.max_hp), float(base.max_hp) * Rules.enemy_hp_mult(5, 1), 0.01) \
					or int(e.damage) != maxi(roundi(float(base.damage) * Rules.enemy_dmg_mult(5)), 1) \
					or not near(float(e.move_speed), float(base.move_speed) * 1.12, 0.001) \
					or not near(float(e.detect_radius), 45.0):
				scale_ok = false
			if bool(e.get("drops_material")):
				drops_ok = false
		kill_all()
		if not bool(director.running):
			break
	director.enemy_spawned.disconnect(on_spawn)
	director.enemy_killed.disconnect(on_kill)
	check(not bool(director.running) and director.spawned_total == plan_size,
		"dọn sạch %d / %d quái theo kế hoạch" % [director.spawned_total, plan_size])
	check(scale_ok and checked.size() == plan_size, "mọi quái scale đúng GĐ 5: máu ×2,684, ST ×1,811, tốc ×1,12, phát hiện 45 m")
	check(drops_ok, "quái Endless không rơi nguyên liệu Cốt truyện")
	check(erm.gold == gold0 and director.gold_awarded == 0 and gold_events[0] == 0,
		"hạ quái không rơi Vàng (cộng +0G)")
	check(int(director.popups_spawned) == 0, "không tạo chữ nổi +XG khi hạ quái")
	var orb = arena.heal_orb
	check(orb != null and is_instance_valid(orb) and Vector2(orb.global_position.x, orb.global_position.z).length() < 0.5,
		"dọn sạch → Cục Hồi Máu rơi giữa sân")
	check(erm.state == erm.RunState.COMBAT_WAVE and erm.round_index == 1, "chưa nhặt → chưa tính thưởng trận")
	var gold_at_clear: int = erm.gold
	var exp_before: int = erm.shop_exp
	var lv_before: int = erm.shop_level
	foxy.global_position = Vector3(10, 0.3, 10)
	await frames(60)
	check(is_instance_valid(orb) and not bool(orb.is_collected), "Foxy ở xa: chưa tới 1,5 s thì cục máu chưa bay tới")
	for i in 240:
		await physics_frame
		if not is_instance_valid(orb) or bool(orb.is_collected):
			break
	check(not is_instance_valid(orb) or bool(orb.is_collected), "sau 1,5 s Cục Hồi Máu tự hút về Foxy")
	check(h.hp == 40 + 10, "hồi 10%% Max HP (40 → %d)" % h.hp)
	var expect_gold := gold_at_clear + Rules.round_reward(5) + Rules.compute_interest(gold_at_clear)
	check(erm.gold == expect_gold and erm.win_streak >= 1,
		"thưởng %d + lãi %d → %d Vàng, Chuỗi thắng %d" % [Rules.round_reward(5), Rules.compute_interest(gold_at_clear), erm.gold, erm.win_streak])
	var applied := Rules.apply_shop_exp(lv_before, exp_before, 2)
	check(erm.shop_level == applied.x and erm.shop_exp == applied.y, "+2 EXP Shop")
	check(erm.state == erm.RunState.SHOP and erm.round_index == 2, "mở Cửa hàng, sang trận 5-2")
	var saved: Dictionary = erm.get_saved_run_summary()
	check(int(saved.get("stage", 0)) == 5 and int(saved.get("round", 0)) == 2, "Auto-Save sau khi nhặt (GĐ 5-2)")


# --- [6] Giới hạn 7 quái sống ----------------------------------------------------------------

func t_concurrency_round_2() -> void:
	print("[6] Trận 5-2: tối đa 7 quái sống đồng thời")
	_prepare_round(5, 2)
	# chỉ đếm quái của đợt: vài loài tự gọi thêm con (Bọ Song Sinh, Bọc Bùn tách…) – con gọi thêm vượt 7 là đúng
	var own: Array = []
	var on_own := func(e: Node) -> void: own.append(e)
	var own_alive := func() -> int: return director.alive_enemies().filter(func(e) -> bool: return own.has(e)).size()
	director.enemy_spawned.connect(on_own)
	arena.start_round()
	var total: int = director.last_plan.size()
	var peak := 0
	var full := false
	var queued_while_full := false
	for i in 120:
		await physics_frame
		var alive: int = director.alive_count()
		peak = maxi(peak, own_alive.call())
		full = full or alive >= 7
		if alive >= 7 and int(director.queued_count()) > 0:
			queued_while_full = true
	check(total > 7, "trận 5-2 có %d quái (> 7)" % total)
	check(full and peak <= 7 and queued_while_full, "sân đầy 7 con, phần dư chờ (đỉnh %d)" % peak)
	for i in 900:
		await physics_frame
		peak = maxi(peak, own_alive.call())
		if i % 20 == 0:
			kill_all()
		if not bool(director.running):
			break
	director.enemy_spawned.disconnect(on_own)
	check(peak <= 7, "không lúc nào quá 7 quái của đợt (đỉnh %d)" % peak)
	check(not bool(director.running) and director.spawned_total == total, "phần dư ra dần khi quái bị hạ → đủ %d con" % total)
	await _collect_orb()


func _collect_orb() -> void:
	var orb = arena.heal_orb
	if orb != null and is_instance_valid(orb):
		orb.collect(foxy)
	await frames(2)


# --- [7] Bầy đông X-3 ---------------------------------------------------------------------------

func t_swarm_round_3() -> void:
	print("[7] Trận 5-3: bầy đông nhiều tiểu đợt")
	_prepare_round(5, 3)
	arena.start_round()
	var subs := {}
	for e in director.last_plan:
		subs[int(e.sub_wave)] = true
	check(subs.size() >= 3, "kế hoạch chia %d tiểu đợt" % subs.size())
	# chỉ đếm quái director tự gọi ra (quái gọi thêm giữa trận – ấu trùng, bạn Song Sinh, trứng, phân thân… – không tính)
	var own: Array = []
	var on_spawn := func(e: Node) -> void: own.append(e)
	director.enemy_spawned.connect(on_spawn)
	var peak := 0
	for i in 1500:
		await physics_frame
		var n := 0
		for e in own:
			if is_instance_valid(e) and not (e.has_method("is_dead") and bool(e.call("is_dead"))):
				n += 1
		peak = maxi(peak, n)
		if i % 30 == 15:
			kill_all()
		if not bool(director.running):
			break
	director.enemy_spawned.disconnect(on_spawn)
	check(peak <= int(director.sub_wave_size), "mỗi tiểu đợt ra tối đa %d con (đỉnh %d)" % [director.sub_wave_size, peak])
	check(not bool(director.running) and director.spawned_total == director.last_plan.size(), "hạ hết các tiểu đợt nối tiếp")
	await _collect_orb()


# --- [8] Trận Tinh Anh X-4 ------------------------------------------------------------------

func t_elite_round_4() -> void:
	print("[8] Trận 5-4: luôn có Tinh Anh, sau đó là phòng Boss")
	_prepare_round(5, 4)
	var spawned_tiers: Array[int] = []
	var on_spawn := func(e: Node) -> void: spawned_tiers.append(int(e.get_meta("endless_tier", 0)))
	director.enemy_spawned.connect(on_spawn)
	arena.start_round()
	for i in 900:
		await physics_frame
		kill_all()
		if not bool(director.running):
			break
	director.enemy_spawned.disconnect(on_spawn)
	check(spawned_tiers.has(2), "trận X-4 gọi ra Tinh Anh (tầng %s)" % [spawned_tiers])
	check(not bool(director.running), "hạ hết trận Tinh Anh")
	await _collect_orb()
	check(erm.round_index == 5 and bool(erm.is_boss_round()), "sau 5-4 → trận 5-5 là Boss")
	var asked := [0]
	var on_boss := func(_s: int) -> void: asked[0] += 1
	arena.boss_round_requested.connect(on_boss)
	erm.stage_boss = &"golem"   # Boss ngay trên sân (Vệ Thần – đặt tay, không còn trong vòng Boss)
	check(arena.start_round() and erm.state == erm.RunState.BOSS_COMBAT, "vào trận Boss")
	check(asked[0] == 1 and int(arena.mode) == int(arena.Mode.BOSS_MODE) and not bool(director.running),
		"BOSS_MODE: không gọi đợt quái, phát boss_round_requested cho EndlessBossBridge")
	arena.boss_round_requested.disconnect(on_boss)
	arena.set_mode(arena.Mode.WAVE_MODE, false)


# --- [9] Sinh Lực Dồi Dào ---------------------------------------------------------------------

func t_vitality_orb() -> void:
	print("[9] Cục Hồi Máu + Sinh Lực Dồi Dào")
	erm._set_state(erm.RunState.SHOP)
	erm.active_augments.append("abundant_vitality")
	var h = foxy.health_node
	var max0: int = h.max_hp
	h.hp = 20
	h.changed.emit(h.hp, h.max_hp)
	var orb = arena.spawn_heal_orb(Rules.HEAL_ORB_ROUND)
	check(near(float(orb.heal_ratio), 0.2) and int(orb.max_hp_bonus) == 5, "hồi ×2 (10%% -> 20%%) và +5 Max HP")
	var old = orb
	var orb2 = arena.spawn_heal_orb(Rules.HEAL_ORB_BOSS)
	await frames(1)
	check(not is_instance_valid(old) and near(float(orb2.heal_ratio), 0.5), "cục mới xóa cục cũ; sau Boss 25%% × 2 = 50%%")
	orb2.heal_ratio = 0.2
	orb2.collect(foxy)
	await frames(2)
	check(h.max_hp == max0 + 5 and erm.player_max_hp == max0 + 5, "+5 Max HP vĩnh viễn (%d → %d)" % [max0, h.max_hp])
	check(h.hp == mini(20 + 5 + ceili(float(h.max_hp) * 0.2), h.max_hp), "hồi 20%% Max HP (còn %d)" % h.hp)
	erm.active_augments.erase("abundant_vitality")
	h.max_hp = max0
	erm.player_max_hp = max0
	h.hp = max0


func t_overtime_enrage() -> void:
	print("[9b] Đồng hồ Cường Hóa La Hoàn (đợt quái) & reset Chuỗi thắng")
	_prepare_round(2, 1)
	erm.win_streak = 4
	arena.start_round()
	for i in 90:
		await physics_frame
		if director.alive_count() >= 2:
			break
	var info0: Dictionary = director.get_combat_timer_info()
	check(bool(info0.get("active")) and near(float(info0.get("par_time", 0.0)), 45.0)
		and int(info0.get("overtime_tier", -1)) == 0,
		"khởi đầu 2-1: par_time = 45s, overtime_tier = 0")
	# Dừng cây scene -> elapsed không tăng
	paused = true
	var el_before: float = float(director.get_combat_timer_info().elapsed)
	for i in 12:
		await create_timer(0.016, true).timeout
	paused = false
	check(near(float(director.get_combat_timer_info().elapsed), el_before, 0.005),
		"tạm dừng cây → đồng hồ La Hoàn dừng")
	var alive: Array = director.alive_enemies()
	# Rắn cát đang mổ phủ đầu đánh đau hơn trong chốc lát → lấy con khác làm mẫu
	alive = alive.filter(func(e) -> bool: return not ("_ambush_strike" in e))
	var sample = alive[0] if not alive.is_empty() else null
	check(sample != null, "có quái đang sống trên sân")
	if sample != null:
		var base: Dictionary = sample.get_meta("endless_base", {})
		var base_windup := float(base.get("windup_time", sample.get("windup_time")))
		var base_rec := float(base.get("recover_time", sample.get("recover_time")))
		# Bật Overtime Cấp 2 (45s + 20s = 65s)
		director.set_combat_elapsed_for_test(65.0)
		await frames(2)
		var tier_now := int(director.get_combat_timer_info().overtime_tier)
		var want_dmg := maxi(roundi(float(base.damage) * Rules.enemy_dmg_mult(2) * Rules.overtime_dmg_mult(2)), 1)
		var want_spd := float(base.move_speed) * Rules.enemy_speed_mult(2) * Rules.overtime_speed_mult(2)
		var want_rec := base_rec / Rules.overtime_speed_mult(2)
		check(tier_now == 2 and int(sample.damage) == want_dmg and near(float(sample.move_speed), want_spd, 0.01)
			and near(float(sample.recover_time), want_rec, 0.01),
			"Overtime cấp 2: ST=%d, tốc=%.2f, hồi=%.2f" % [int(sample.damage), float(sample.move_speed), float(sample.recover_time)])
		check(near(float(sample.windup_time), base_windup, 0.001),
			"KHÔNG rút ngắn windup telegraph (%.2f)" % float(sample.windup_time))
	for i in 900:
		await physics_frame
		kill_all()
		if not bool(director.running):
			break
	await _collect_orb()
	check(erm.win_streak == 0, "quá giờ (tier >= 1) → reset Chuỗi thắng về 0")


## Rắn cát mổ phủ đầu xong phải về đúng sát thương đã tăng theo Giai đoạn (trước đây về số gốc).
func t_viper_scaling() -> void:
	print("[9b2] Rắn cát giữ sát thương theo Giai đoạn sau cú mổ phủ đầu")
	director.start_minions(8, 0, 5.0)
	var v: Node = director.call("_spawn", {"id": "viper", "script": "res://entities/enemies/desert/desert_sand_viper.gd", "tier": 0}, Vector3(5, 0.3, 5))
	var base := int(v.get_meta("endless_base").damage)
	var scaled := int(v.get("damage"))
	check(scaled > base, "GĐ 8: sát thương %d → %d" % [base, scaled])
	v.call("_ambush")
	check(int(v.get("damage")) == roundi(scaled * float(v.get("ambush_damage_mult"))), "mổ phủ đầu nhân từ số đã tăng (%d)" % int(v.get("damage")))
	v.call("_end_ambush_strike")
	check(int(v.get("damage")) == scaled, "mổ xong về %d" % scaled)
	director.clear_wave()
	director.minion_mode = false


func t_boss_overtime() -> void:
	print("[9c] Đồng hồ Cường Hóa La Hoàn trên Boss (Golem & Pharaoh Supernova cố định 85%)")
	var BridgeScript := load("res://entities/endless/endless_boss_bridge.gd")
	_prepare_round(2, 5)
	erm.stage_boss = &"golem"
	erm.win_streak = 3
	erm.state = erm.RunState.BOSS_COMBAT
	arena.set_mode(arena.Mode.BOSS_MODE, false)
	var b: Node = BridgeScript.attach(arena)
	b.auto_return = false
	var golem = b.boss
	var info0: Dictionary = b.get_combat_timer_info()
	check(near(float(info0.get("par_time", 0.0)), 90.0) and int(info0.get("overtime_tier", -1)) == 0,
		"Boss par_time = 90s, tier = 0")
	var w0 := float(golem.windup_time)
	var r0 := float(golem.recover_time)
	var s0 := float(golem.move_speed)
	var d0 := int(golem.damage)
	b.set_combat_elapsed_for_test(110.0) # > 90s + 15s = tier 2
	await frames(2)
	check(int(b.get_combat_timer_info().overtime_tier) == 2, "110s -> Boss Overtime cấp 2")
	check(int(golem.damage) == maxi(roundi(float(d0) * Rules.overtime_dmg_mult(2)), 1)
		and near(float(golem.move_speed), s0 * Rules.overtime_speed_mult(2), 0.02)
		and near(float(golem.recover_time), r0 / Rules.overtime_speed_mult(2), 0.01),
		"Golem cấp 2: ST=%d, tốc=%.2f, hồi=%.2f" % [int(golem.damage), float(golem.move_speed), float(golem.recover_time)])
	check(near(float(golem.windup_time), w0, 0.001), "Golem giữ nguyên windup_time (%.2f)" % float(golem.windup_time))
	# Chuyển sang Pha 2 của Golem không làm mất Overtime speed / recover
	golem.hp = golem.max_hp * 0.4
	golem.take_hit(10.0, Vector3.FORWARD)
	await frames(2)
	check(int(golem.boss_phase) == 2 and near(float(golem.move_speed), 5.4 * Rules.overtime_speed_mult(2), 0.02)
		and near(float(golem.recover_time), 0.62 / Rules.overtime_speed_mult(2), 0.01),
		"Golem sang Pha 2 giữ nguyên Overtime tốc %.2f, hồi %.2f" % [float(golem.move_speed), float(golem.recover_time)])
	var res: Dictionary = b.finish_boss()
	check(erm.win_streak == 0 and int(res.get("streak", -1)) == 0,
		"hạ Boss quá giờ → reset Chuỗi thắng về 0")
	# Pharaoh Supernova 85% cố định dù Overtime cấp 2, cộng move_speed & cooldown
	var pharaoh = load("res://entities/enemies/desert/pharaoh_mummy_boss.gd").new()
	check(near(float(pharaoh.ENDLESS_SUPERNOVA_RATIO), 0.85), "Pharaoh ENDLESS_SUPERNOVA_RATIO = 85%% cố định")
	var p_spd0 := float(pharaoh.s1_speed_p1)
	var p_cd0 := float(pharaoh.s2_supernova_cooldown)
	b.apply_boss_overtime_for_test(pharaoh, &"pharaoh", 2)
	check(near(float(pharaoh.ENDLESS_SUPERNOVA_RATIO), 0.85), "Sau Overtime cấp 2 vẫn giữ Supernova 85%%")
	check(near(float(pharaoh.move_speed), p_spd0 * Rules.overtime_speed_mult(2), 0.02)
		and near(float(pharaoh.s2_supernova_cooldown), p_cd0 / Rules.overtime_speed_mult(2), 0.02),
		"Pharaoh Overtime cấp 2 tăng move_speed và rút cooldown")
	pharaoh.free()
	var elder = load("res://entities/bosses/forest/elderroot_boss.gd").new()
	var e_gap0 := float(elder.attack_gap)
	var e_iv0 := float(elder.seed_interval[0])
	b.apply_boss_overtime_for_test(elder, &"elderroot", 2)
	check(near(float(elder.attack_gap), e_gap0 / Rules.overtime_speed_mult(2), 0.01)
		and near(float(elder.seed_interval[0]), e_iv0 / Rules.overtime_speed_mult(2), 0.01),
		"Elderroot Overtime cấp 2 rút attack_gap và seed_interval")
	elder.free()
	b.queue_free()
	arena.boss_bridge = null
	arena.set_mode(arena.Mode.WAVE_MODE, false)


# --- [10] Cốt truyện ----------------------------------------------------------------------------

func t_story_isolation() -> void:
	print("[10] Không chạm save Cốt truyện")
	var cfg: ConfigFile = sm.get("_cfg")
	for sec in ["progress", "progress_world"]:
		var now := {}
		if cfg.has_section(sec):
			for k in cfg.get_section_keys(sec):
				now[k] = cfg.get_value(sec, k)
		check(now == _backup[sec], "section \"%s\" giữ nguyên" % sec)
	check(int(load("res://components/pickups/amber_pickup.gd").get("total")) == _amber_before, "Hổ phách Cốt truyện không đổi")
