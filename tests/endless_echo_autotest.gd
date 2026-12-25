extends SceneTree

## Kiểm tra tự động Task 3 – Hệ thống Echo mới (1 Chính [Q] + tối đa 2 Dự Bị [Bị động]), 6 loại Echo,
## 16 Lõi Nâng Cấp (pool 0), Lõi Đột biến còn lại, đồ tấn công kích hoạt qua [Q], đồ phòng hộ 50%,
## phim Q không kích hoạt DayNight trong Endless, và Scene Boss / Save Resume.
## Chạy: godot --headless --fixed-fps 60 --path . --script res://tests/endless_echo_autotest.gd

const Rules := preload("res://data/endless/endless_rules.gd")
const Catalog := preload("res://data/endless/endless_catalog.gd")
const DUMMY_SCRIPT := preload("res://tests/endless_test_dummy.gd")
const SHADER_PATH := "res://assets/shaders/endless_echo_hologram.gdshader"
const TEST_SCENE := "res://tests/foxy_3d_test.tscn"
const FOREST_BOSS := "res://levels/forest/forest_boss.tscn"
const ALL_ECHOES: Array[String] = [
	"echo_sword", "echo_fan", "echo_gun", "echo_hammer", "echo_guardian", "echo_striker"
]
const MUTATIONS: Array[String] = ["omni_weapon", "midas_ascension", "endless_passive"]

var failures: Array[String] = []
var passes: int = 0
var sm: Node
var erm: Node
var scene: Node
var foxy
var mod
var dummies: Array = []
var _backup: Dictionary = {}
## Echo tự tung chiêu: tắt ở các mục đo sát thương từng chiêu (gọi tay), bật ở mục tự tung.
var auto_on := false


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


func near(a: float, b: float, eps: float = 0.01) -> bool:
	return absf(a - b) <= eps


func _run() -> void:
	sm = root.get_node_or_null("SaveManager")
	erm = root.get_node_or_null("EndlessRunManager")
	check(sm != null and erm != null, "có autoload SaveManager + EndlessRunManager")
	if sm == null or erm == null:
		_finish()
		return
	_backup_sections()
	t_shader()
	t_stage_schedule_and_draws()
	await t_story_no_echo()
	await t_start_stage4_echo()
	await t_spawn_only_main_hologram()
	await t_auto_cast()
	await t_main_active_q_all_6()
	await t_reserve_passives_all_6()
	await t_echo_item_q_and_cd()
	await t_defensive_transfer_and_swap()
	await t_mutations()
	await t_equip_api()
	await t_boss_scene()
	_cleanup_scene()
	await t_save_resume()
	erm.leave_run()
	_restore_sections()
	_finish()


func _finish() -> void:
	Catalog.clear_cache()
	print("")
	print("KẾT QUẢ: %d PASS, %d FAIL" % [passes, failures.size()])
	for f in failures:
		print("  - ", f)
	quit(1 if failures.size() > 0 else 0)


func _backup_sections() -> void:
	var cfg: ConfigFile = sm.get("_cfg")
	for sec in ["endless_run", "endless_record", "progress", "progress_world", "resume"]:
		var d := {}
		if cfg.has_section(sec):
			for k in cfg.get_section_keys(sec):
				d[k] = cfg.get_value(sec, k)
		_backup[sec] = d


func _restore_sections() -> void:
	var cfg: ConfigFile = sm.get("_cfg")
	for sec in ["endless_run", "endless_record"]:
		if cfg.has_section(sec):
			for k in cfg.get_section_keys(sec):
				sm.set_value(sec, k, null)
		for k in _backup[sec]:
			sm.set_value(sec, k, _backup[sec][k])


func _section(sec: String) -> Dictionary:
	var cfg: ConfigFile = sm.get("_cfg")
	var d := {}
	if cfg.has_section(sec):
		for k in cfg.get_section_keys(sec):
			d[k] = cfg.get_value(sec, k)
	return d


# --- Dựng cảnh ---------------------------------------------------------------------------

func _load_scene() -> void:
	scene = (load(TEST_SCENE) as PackedScene).instantiate()
	root.add_child(scene)
	foxy = scene.get_node("Foxy3D")
	await frames(6)
	foxy.fsm.change_state(foxy.fsm.states.idle)
	await frames(3)
	mod = foxy.combat_modifier


func _cleanup_scene() -> void:
	_clear_dummies()
	if scene != null and is_instance_valid(scene):
		scene.free()
	scene = null
	foxy = null
	mod = null
	paused = false


func _clear_dummies() -> void:
	for d in dummies:
		if is_instance_valid(d):
			d.free()
	dummies.clear()


func _dummy(world_pos: Vector3) -> Node3D:
	var d: Node3D = DUMMY_SCRIPT.new()
	scene.add_child(d)
	d.global_position = world_pos
	dummies.append(d)
	return d


func _squad() -> Node:
	return mod.echo_squad if mod != null else null


func _echoes() -> Array:
	var s := _squad()
	if s == null:
		return []
	var out: Array = []
	for e in s.echoes:
		if is_instance_valid(e) and not e.is_queued_for_deletion():
			out.append(e)
	return out


func set_formation(p_main: String, p_subs: Array[String], p_item: Variant = null) -> void:
	var unlocked: Array[String] = []
	if p_main != "":
		unlocked.append(p_main)
	for s in p_subs:
		if s != "" and not unlocked.has(s):
			unlocked.append(s)
	erm.unlocked_echoes = unlocked
	erm.main_echo = p_main
	erm.sub_echoes = p_subs.duplicate()
	erm.echo_item = p_item
	mod.refresh_stats()
	if _squad() != null:
		_squad().auto_cast = auto_on
	await frames(2)


func first_echo():
	var e := _echoes()
	return e[0] if not e.is_empty() else null


# --- [1] Shader hologram ------------------------------------------------------------------

func t_shader() -> void:
	print("[1] Shader hologram tương thích GL Compatibility")
	var sh := load(SHADER_PATH) as Shader
	check(sh != null, "nạp được endless_echo_hologram.gdshader")
	var code := ""
	for ln in (sh.code if sh != null else "").split("\n"):
		code += ln.split("//")[0] + "\n"
	check(code.contains("unshaded") and code.contains("blend_add") and code.contains("depth_draw_never"),
		"render_mode unshaded + blend_add + depth_draw_never")
	var ok := true
	var idx := code.find("pow(")
	var count := 0
	while idx >= 0:
		count += 1
		if not code.substr(idx, 12).begins_with("pow(max("):
			ok = false
		idx = code.find("pow(", idx + 1)
	check(count > 0 and ok, "mọi pow(...) đều kẹp cơ số bằng max(..., 0.0001) – %d chỗ" % count)
	for bad in ["SCREEN_TEXTURE", "hint_screen_texture", "RenderingDevice", "sdfgi"]:
		check(not code.contains(bad), "không dùng %s" % bad)


# --- [2] Lịch trình Lõi GĐ 1–3 & Echo GĐ 4–6 ------------------------------------------------

func t_stage_schedule_and_draws() -> void:
	print("[2] Dữ liệu 6 Echo, 16 Lõi (pool 0), 3 Lõi Đột biến còn lại")
	check(Catalog.echo_ids().size() == 6 and Catalog.augment_ids().size() == 16,
		"6 Echo & 16 Lõi trong Catalog")
	var mut_ok := true
	for m in MUTATIONS:
		var def: Resource = Catalog.augment(m)
		if def == null or int(def.pool) != 0 or String(def.category) != "mutation":
			mut_ok = false
	check(mut_ok, "3 Lõi Đột biến đều ở pool 0, category mutation")
	var rng := RandomNumberGenerator.new()
	var stage4 := Rules.draw_stage_echoes(Catalog.echo_ids(), [], rng)
	check(stage4.size() == 3, "GĐ 4 rút đủ 3 Echo khác nhau")
	var stage6 := Rules.draw_stage_echoes(Catalog.echo_ids(), ["echo_sword", "echo_fan"], rng)
	var reroll6 := Rules.draw_stage_echoes(Catalog.echo_ids(), ["echo_sword", "echo_fan"], rng, 1,
		[stage6[1], stage6[2]], stage6[0])
	check(stage6.size() == 3 and reroll6.size() == 1 and reroll6[0] != stage6[0],
		"GĐ 6 (đã mở 2/6 Echo) vẫn rút 3 thẻ và đổi lại được")


# --- [3] Cốt truyện: không có Echo ----------------------------------------------------------

func t_story_no_echo() -> void:
	print("[3] Cốt truyện – không có Echo")
	erm.leave_run()
	await _load_scene()
	check(foxy.combat_modifier == null and foxy.find_child("EchoSquad", true, false) == null,
		"không có run → không có modifier / EchoSquad")
	var holo := 0
	for n in scene.find_children("*", "GeometryInstance3D", true, false):
		var m = (n as GeometryInstance3D).material_override
		if m is ShaderMaterial and (m as ShaderMaterial).shader != null and (m as ShaderMaterial).shader.resource_path == SHADER_PATH:
			holo += 1
	check(holo == 0, "không có mesh hologram nào trong cảnh Cốt truyện")
	_cleanup_scene()


# --- [4] Run Endless GĐ 4 vào SELECT_ECHO -----------------------------------------------------

func t_start_stage4_echo() -> void:
	print("[4] Run Endless GĐ 4 – chọn 1 trong 3 Echo")
	var cfg: ConfigFile = sm.get("_cfg")
	for k in (cfg.get_section_keys("endless_run") if cfg.has_section("endless_run") else []):
		sm.set_value("endless_run", k, null)
	erm.start_new_run(21)
	erm.stage = 4
	erm.unlocked_weapons.assign([&"Sword", &"Fan", &"Gun"])
	erm.weapon_talents = {&"Sword": 0, &"Fan": 0, &"Gun": 0}
	erm.weapon_items = {&"Sword": [], &"Fan": [], &"Gun": []}
	erm.current_weapon = &"Sword"
	erm._begin_stage()
	check(erm.state == erm.RunState.SELECT_WEAPON, "GĐ 4 chọn vũ khí thứ 4 trước")
	erm.choose_weapon(&"Hammer")
	check(erm.state == erm.RunState.SELECT_ECHO and erm.echo_choices.size() == 3,
		"sau vũ khí thứ 4 → vào SELECT_ECHO với 3 lựa chọn Echo")
	var picked: String = erm.echo_choices[0]
	check(erm.choose_echo(0) and erm.main_echo == picked and erm.sub_echoes.is_empty(),
		"Echo đầu tiên tự động vào Ô Chính (%s)" % picked)
	erm.start_combat()
	await _load_scene()
	check(mod != null and _squad() != null and _squad().get_parent() == mod, "modifier tạo EchoSquad")
	check(_echoes().size() == 1, "chỉ spawn đúng 1 hologram 3D cho Echo Chính")


# --- [5] Hình 3D: CHỈ Echo Chính mới xuất hiện ------------------------------------------------

func t_spawn_only_main_hologram() -> void:
	print("[5] Hologram 3D: chỉ Echo Chính 0,78×, bất tử, Dự Bị không spawn thân 3D")
	await set_formation("echo_sword", ["echo_fan", "echo_guardian"], null)
	var es := _echoes()
	check(es.size() == 1, "1 Chính + 2 Dự Bị → CHỈ 1 thân 3D duy nhất (thực tế %d)" % es.size())
	var e = es[0]
	var m: Node3D = e.model_node()
	check(m != null and m.scale.is_equal_approx(Vector3.ONE * 0.78), "model thu nhỏ 0,78×")
	check(e.find_children("*", "CollisionObject3D", true, false).is_empty()
		and e.find_child("HurtArea3D", true, false) == null
		and not e.is_in_group("enemy"), "bất tử – không va chạm / HurtArea3D / enemy")
	check(e.top_level, "Echo top_level bay tự do")
	# 6 màu khác nhau theo 6 Echo
	var colors := {}
	for eid in ALL_ECHOES:
		await set_formation(eid, [], null)
		var ec = first_echo()
		if ec != null and ec.hologram_material() != null:
			colors[str(ec.hologram_material().get_shader_parameter("echo_color"))] = true
	check(colors.size() == 6, "6 Echo có 6 màu hologram phân biệt (%d)" % colors.size())
	# Echo Chính không theo đòn thường của Foxy (chỉ tự tung chiêu – xem [5b])
	await set_formation("echo_sword", [], null)
	var d := _dummy(foxy.global_position + Vector3(0, 0, 3))
	foxy.attack_landed.emit(d)
	await frames(70)
	check(d.received.is_empty(), "Echo Chính không đánh theo đòn thường của Foxy")
	_clear_dummies()


# --- [5b] Echo tự tung chiêu: hiện ra chỗ tung, đánh, rồi biến mất ---------------------------

func t_auto_cast() -> void:
	print("[5b] Echo tự tung chiêu khi có quái, hiện ra rồi biến mất, không đi theo Foxy")
	_clear_dummies()
	auto_on = true
	await set_formation("echo_sword", [], null)
	var sq := _squad()
	var e = first_echo()
	check(sq.auto_cast, "Echo tự tung chiêu là mặc định của trò chơi")
	check(e != null and not e.is_shown(), "chưa có quái: Echo không hiện")
	# Foxy đi xa: Echo không đi theo
	var p0: Vector3 = e.global_position
	foxy.global_position += Vector3(6, 0, 0)
	await frames(30)
	check(e.global_position.distance_to(p0) < 0.01 and not e.is_shown(), "Echo không bay theo Foxy")
	foxy.global_position -= Vector3(6, 0, 0)
	await frames(2)
	# có quái trong tầm → tự tung, không cần bấm gì
	sq._main_cd_left = 0.0
	var a := _dummy(foxy.global_position + Vector3(0, 0, 4))
	await frames(4)
	check(a.received.size() > 0, "có quái trong tầm → Echo tự tung chiêu (%d đòn)" % a.received.size())
	check(e.is_shown(), "lúc tung chiêu Echo hiện ra")
	check(e.global_position.distance_to(a.global_position) < 2.5, "Echo hiện ngay chỗ quái")
	check(float(sq.get_hud_state().get("main_cd_left", 0.0)) > 1.0, "tung xong vào thời gian hồi (HUD thấy được)")
	await frames(int(Engine.physics_ticks_per_second * 1.6))
	check(not e.is_shown(), "tung chiêu xong Echo tự biến mất")
	# trong lúc hồi không tung lại
	a.reset_log()
	await frames(30)
	check(a.received.is_empty(), "đang hồi chiêu thì không tung lại")
	# quái ngoài tầm → không tung
	sq._main_cd_left = 0.0
	a.global_position = foxy.global_position + Vector3(0, 0, 40)
	a.reset_log()
	await frames(10)
	check(a.received.is_empty() and not e.is_shown(), "quái ngoài tầm → Echo không tung chiêu")
	# ngoài trận (Cửa hàng) → không tung
	a.global_position = foxy.global_position + Vector3(0, 0, 4)
	var st0 = erm.state
	erm.state = erm.RunState.SHOP
	await frames(10)
	check(a.received.is_empty(), "ngoài trận (Cửa hàng) Echo không tung chiêu")
	erm.state = st0
	await frames(4)
	check(a.received.size() > 0, "vào lại trận → tự tung tiếp")
	# Hộ Ảnh: tung khi có quái gần Foxy
	await set_formation("echo_guardian", [], null)
	_squad()._main_cd_left = 0.0
	mod.virtual_shield = 0.0
	a.global_position = foxy.global_position + Vector3(0, 0, 3)
	await frames(4)
	check(mod.virtual_shield > 0.0, "Hộ Ảnh tự bọc giáp cho Foxy khi quái đến gần")
	mod.virtual_shield = 0.0
	_clear_dummies()
	auto_on = false
	await set_formation("echo_sword", [], null)
	await frames(int(Engine.physics_ticks_per_second * 1.6))


# --- [6] 6 Chiêu Chủ Động [Q] ---------------------------------------------------------------

func t_main_active_q_all_6() -> void:
	print("[6] Chiêu Chủ Động [Q] của cả 6 Echo & chặn time_switch")
	_clear_dummies()
	var a := _dummy(foxy.global_position + Vector3(0, 0, 3))
	var b := _dummy(foxy.global_position + Vector3(1.2, 0, 3))
	var c := _dummy(foxy.global_position + Vector3(-1.2, 0, 3))

	# 1. Kiếm Ảnh: 4 nhát kiếm khí tổng 220% Proc ATK
	await set_formation("echo_sword", [], null)
	a.reset_log()
	check(mod.trigger_main_echo_active(), "bấm Q kích hoạt Kiếm Ảnh")
	check(not mod.trigger_main_echo_active(), "trong hồi chiêu không bấm Q lại được")
	check(a.received.size() == 4 and near(a.total_received(), 2.2 * mod.proc_atk()),
		"Kiếm Ảnh [Q]: 4 nhát tổng %.1f ST" % a.total_received())
	var hud: Dictionary = mod.get_echo_hud_state()
	check(String(hud.get("main_echo", "")) == "echo_sword" and float(hud.get("main_cd_left", 0.0)) > 7.5,
		"HUD state trả cooldown Chính chính xác")

	# 2. Phong Ảnh: cuồng phong xuyên thấu 11m đẩy lùi + làm chậm 35% + 180% Proc ATK (xuyên cả tuyến 3m..9m, bỏ lệch trục)
	await set_formation("echo_fan", [], null)
	a.global_position = foxy.global_position + Vector3(0, 0, 3.0)
	b.global_position = foxy.global_position + Vector3(0, 0, 9.0)
	c.global_position = foxy.global_position + Vector3(5.0, 0, 5.0)
	for x in [a, b, c]:
		x.reset_log()
	check(mod.trigger_main_echo_active(), "Phong Ảnh [Q]")
	check(near(a.total_received(), 1.8 * mod.proc_atk()) and near(b.total_received(), 1.8 * mod.proc_atk())
		and a.slow_duration > 0.0 and c.total_received() == 0.0,
		"Phong Ảnh [Q]: xuyên tuyến 3m..9m (a=%.1f b=%.1f & làm chậm), bỏ lệch trục 5m (c=%.1f)" % [a.total_received(), b.total_received(), c.total_received()])
	b.global_position = foxy.global_position + Vector3(1.2, 0, 3.0)
	c.global_position = foxy.global_position + Vector3(-1.2, 0, 3.0)

	# 3. Xạ Ảnh: 5 phát đạn ưu tiên Tinh anh/Boss tổng 240% Proc ATK
	await set_formation("echo_gun", [], null)
	var wolf: Node3D = load("res://entities/enemies/forest/night_wolf.gd").new()
	scene.add_child(wolf)
	wolf.global_position = foxy.global_position + Vector3(0, 0, 6)
	dummies.append(wolf)
	var hp_w0: float = float(wolf.hp)
	check(mod.trigger_main_echo_active(), "Xạ Ảnh [Q]")
	check(float(wolf.hp) < hp_w0, "Xạ Ảnh [Q] ưu tiên bắn mục tiêu Tinh anh")
	wolf.queue_free()
	dummies.erase(wolf)

	# 4. Nham Ảnh: đập AoE 250% Proc ATK
	await set_formation("echo_hammer", [], null)
	for x in [a, b]:
		x.reset_log()
	check(mod.trigger_main_echo_active(), "Nham Ảnh [Q]")
	check(near(a.total_received(), 2.5 * mod.proc_atk()) and near(b.total_received(), 2.5 * mod.proc_atk()),
		"Nham Ảnh [Q]: AoE 250%% Proc ATK lên cả cụm")

	# 5. Hộ Ảnh: Giáp Ảo 25% Max HP + đẩy lùi + 120% Proc ATK
	await set_formation("echo_guardian", [], null)
	a.reset_log()
	mod.virtual_shield = 0.0
	check(mod.trigger_main_echo_active(), "Hộ Ảnh [Q]")
	check(near(mod.virtual_shield, float(foxy.health_node.max_hp) * 0.25)
		and near(a.total_received(), 1.2 * mod.proc_atk()),
		"Hộ Ảnh [Q]: Giáp Ảo 25%% Max HP + 120%% Proc ATK")
	mod.virtual_shield = 0.0

	# 6. Lôi Ảnh: thiên lôi 210% AoE + giật lan 65%
	await set_formation("echo_striker", [], null)
	for x in [a, b, c]:
		x.reset_log()
	var far_d := _dummy(foxy.global_position + Vector3(0, 0, 9.0))
	a.global_position = foxy.global_position + Vector3(0, 0, 3)
	b.global_position = foxy.global_position + Vector3(1.0, 0, 3)
	c.global_position = foxy.global_position + Vector3(5.0, 0, 3)
	check(mod.trigger_main_echo_active(), "Lôi Ảnh [Q]")
	check(near(a.total_received(), 2.1 * mod.proc_atk()) and near(c.total_received(), 0.65 * mod.proc_atk()),
		"Lôi Ảnh [Q]: AoE 210%% & giật lan 65%% sang quái kế (%s)" % str(c.received))

	# Phím Q không làm DayNightCycle đổi ngày/đêm trong Endless
	var dn := root.get_node_or_null("DayNight")
	var night0: bool = bool(dn.is_night) if dn != null else false
	await set_formation("echo_sword", [], null)
	a.reset_log()
	_squad()._main_cd_left = 0.0
	var ev := InputEventKey.new()
	ev.keycode = KEY_Q
	ev.pressed = true
	mod._input(ev)
	check(a.received.is_empty(), "bấm Q không tung chiêu Echo (Echo tự tung)")
	if dn != null:
		check(bool(dn.is_night) == night0, "bấm Q trong Endless không đảo DayNight")


# --- [7] Bị Động Của 2 Echo Dự Bị ----------------------------------------------------------

func t_reserve_passives_all_6() -> void:
	print("[7] Bị Động & chỉ số nền của tối đa 2 Echo Dự Bị")
	_clear_dummies()
	erm.unlocked_weapons.assign([&"Sword", &"Fan", &"Gun", &"Hammer"])
	foxy.allowed_weapons.assign([&"Sword", &"Fan", &"Gun", &"Hammer"])
	var a := _dummy(foxy.global_position + Vector3(0, 0, 3))

	# Kiếm Ảnh + Hộ Ảnh ở Dự Bị: +2% Hút máu & +6% Giảm ST
	await set_formation("echo_striker", ["echo_sword", "echo_guardian"], null)
	check(near(mod.lifesteal_ratio, 0.02) and near(mod.damage_reduction, 0.06),
		"Dự Bị Kiếm + Hộ Ảnh: +2%% Hút máu & +6%% Giảm ST")
	foxy.switch_weapon(&"Sword")
	a.reset_log()
	foxy.attack_landed.emit(a)
	check(a.received.size() == 1 and near(a.received[0], 0.65 * mod.proc_atk()),
		"Kiếm Ảnh Dự Bị: chém Kiếm bồi 65%% Proc ATK")

	# Dự Bị Lôi Ảnh: Skill E/Hold giáng sét 75% Proc ATK + 1 Nội tại
	await set_formation("echo_sword", ["echo_striker", "echo_gun"], null)
	check(near(mod.crit_chance, 0.05), "Dự Bị Xạ Ảnh: +5%% Chí mạng")
	a.reset_log()
	foxy.set_passive(0)
	mod.notify_cast_started()
	check(a.received.size() == 1 and near(a.received[0], 0.75 * mod.proc_atk()) and foxy.passive_stacks == 1,
		"Lôi Ảnh Dự Bị: Skill E/Hold giáng 75%% Proc ATK + 1 Nội tại")

	# Hộ Ảnh Dự Bị: mỗi 12s tạo Giáp Ảo 8% Max HP khi ở trong combat
	await set_formation("echo_sword", ["echo_guardian"], null)
	mod.virtual_shield = 0.0
	_squad()._sub_cds["echo_guardian"] = 0.01
	await frames(3)
	check(near(mod.virtual_shield, float(foxy.health_node.max_hp) * 0.08),
		"Hộ Ảnh Dự Bị: định kỳ tạo Giáp Ảo 8%% Max HP (%.1f)" % mod.virtual_shield)
	mod.virtual_shield = 0.0
	foxy.switch_weapon(&"Sword")


# --- [8] Đồ tấn công trên Echo Chính kích hoạt qua [Q] + Hồi năng lượng giảm CD ---------------

func t_echo_item_q_and_cd() -> void:
	print("[8] Đồ Echo Chính kích hoạt khi bấm [Q] & Hồi năng lượng giảm hồi chiêu Q")
	_clear_dummies()
	var d := _dummy(foxy.global_position + Vector3(0, 0, 3))
	var d2 := _dummy(d.global_position + Vector3(3.5, 0, 0))

	# Đá Mài 1★: mỗi đòn [Q] của echo_sword (4 nhát) cộng ATK + Đá Mài
	await set_formation("echo_sword", [], Rules.make_item("whetstone", 1))
	check(near(mod.atk_mult, 1.0), "đồ trên Echo Chính không cộng ATK sang Foxy")
	d.reset_log()
	mod.trigger_main_echo_active()
	var expect_sword := (2.2 * 10.0 * 1.1) + 4.0 * 4.0
	check(near(d.total_received(), expect_sword, 0.2),
		"Đá Mài 1★ qua [Q] Kiếm Ảnh: %.1f (kỳ vọng %.1f)" % [d.total_received(), expect_sword])

	# Găng Tay Sét 1★ trên Echo: kích hoạt thẳng tia sét lan mỗi nhát [Q] trúng (cả 1-hit lẫn 4-hit)
	d2.global_position = d.global_position + Vector3(5.2, 0, 0)
	await set_formation("echo_hammer", [], Rules.make_item("lightning_gauntlet", 1))
	_squad()._main_cd_left = 0.0
	d2.reset_log()
	mod.trigger_main_echo_active()
	check(d2.received.size() == 1 and near(d2.received[0], 4.5),
		"Găng Tay Sét 1★ trên Nham Ảnh [Q] 1-hit: nổ sét lan 4.5 ngay lần đầu")
	d2.global_position = d.global_position + Vector3(3.5, 0, 0)

	await set_formation("echo_sword", [], Rules.make_item("lightning_gauntlet", 1))
	_squad()._main_cd_left = 0.0
	d2.reset_log()
	mod.trigger_main_echo_active()
	check(d2.received.size() == 4 and near(d2.received[0], 4.5),
		"Găng Tay Sét 1★ qua [Q] 4 nhát Kiếm Ảnh: sét lan mỗi nhát (4 lần)")
	await set_formation("echo_sword", [], Rules.make_item("energy_core", 1))
	var hud_spd: Dictionary = mod.get_echo_hud_state()
	check(float(hud_spd.get("main_cd_total", 8.0)) < 8.0,
		"Lõi Nạp Năng Lượng trên Echo giảm nhẹ hồi chiêu [Q] (8.0 -> %.2f s)" % float(hud_spd.get("main_cd_total", 8.0)))

	# Vương Miện Vĩnh Cửu trên Echo: tôn trọng trần boss_cap_proc_atk trước Tinh Anh / Boss
	await set_formation("echo_hammer", [], Rules.make_item("eternal_crown", 1))
	var elite_d := _dummy(foxy.global_position + Vector3(0, 0, 3))
	elite_d.add_to_group("boss")
	elite_d.max_hp = 100000.0
	elite_d.hp = 1000.0
	elite_d.reset_log()
	_echoes()[0].strike(elite_d, 1.0)
	check(elite_d.total_received() < 100.0,
		"Vương Miện trên Echo áp trần Boss cap (ST=%.1f < 100)" % elite_d.total_received())
	elite_d.queue_free()
	dummies.erase(elite_d)

	# Nhẫn Lửa + Mảnh Băng qua [Q]
	await set_formation("echo_hammer", [], Rules.make_item("fire_ring", 1))
	mod.trigger_main_echo_active()
	check(mod.burning_count() >= 1, "Nhẫn Lửa trên Echo → quái bị thiêu sau [Q]")
	await set_formation("echo_sword", [], Rules.make_item("frost_shard", 1))
	d.slow_duration = 0.0
	mod.trigger_main_echo_active()
	check(d.slow_duration > 0.0, "Mảnh Băng trên Echo → quái bị chậm sau [Q]")
	await set_formation("", [], null)
	check(_echoes().is_empty(), "gỡ Echo Chính → 0 hologram")


# --- [9] Đồ phòng hộ 50% + Đổi Chính↔Dự Bị giữ nguyên echo_item ---------------------------

func t_defensive_transfer_and_swap() -> void:
	print("[9] Đồ phòng hộ Echo truyền 50%% sang Foxy & Đổi Chính↔Dự Bị")
	_clear_dummies()
	var base_max := int(erm.player_max_hp)
	await set_formation("echo_guardian", ["echo_sword"], Rules.make_item("badge_endurance", 1))
	await frames(5)
	check(near(mod.damage_reduction, 0.03, 0.001) and mod.item_max_hp == 10,
		"Huy Hiệu 1★ trên Echo Chính: 3%% Giảm ST + 10 Max HP")
	# Hoán đổi Dự Bị Kiếm lên Chính khi đang ở SHOP: giữ nguyên echo_item!
	erm.state = erm.RunState.SHOP
	check(erm.set_main_echo("echo_sword"), "set_main_echo đổi Kiếm Ảnh lên Chính")
	erm.state = erm.RunState.COMBAT_WAVE
	mod.refresh_stats()
	await frames(3)
	check(erm.main_echo == "echo_sword" and Array(erm.sub_echoes) == ["echo_guardian"]
		and erm.echo_item != null and String(erm.echo_item.id) == "badge_endurance",
		"hoán đổi xong giữ nguyên echo_item và đảo Hộ Ảnh về Dự Bị")
	check(near(mod.damage_reduction, 0.06 + 0.03, 0.001),
		"Hộ Ảnh ở Dự Bị (+6%%) + Huy Hiệu trên Echo Chính (+3%%) = 9%%")
	await set_formation("", [], null)
	check(foxy.health_node.max_hp == base_max and near(mod.damage_reduction, 0.0),
		"gỡ sạch Echo → Max HP / Giảm ST về gốc")


# --- [10] 3 Lõi Đột biến còn lại -------------------------------------------------------------

func t_mutations() -> void:
	print("[10] 3 Lõi Đột biến: Toàn Năng Vũ Khí, Midas, Nội Tại Vô Tận")
	_clear_dummies()
	erm.weapon_items[&"Gun"] = [Rules.make_item("whetstone", 1)]
	mod.refresh_stats()
	check(near(mod.atk_mult, 1.0), "chưa có Toàn Năng: Đá Mài trên Súng không tính khi cầm Kiếm")
	erm.active_augments.append("omni_weapon")
	mod.refresh_stats()
	check(near(mod.atk_mult, 1.03), "Toàn Năng Vũ Khí: +10%% ATK × 30%% = +3%%")
	erm.active_augments.erase("omni_weapon")
	erm.weapon_items[&"Gun"] = []
	mod.refresh_stats()

	erm.state = erm.RunState.SHOP
	erm.active_augments.append("midas_ascension")
	erm.gold_spent_after_midas = 0
	erm.gold = 200
	var atk0 := float(erm.stat_bonuses.get("atk_pct", 0.0))
	var hp0 := int(erm.player_max_hp)
	erm.spend_gold(54, true)
	check(near(float(erm.stat_bonuses.get("atk_pct", 0.0)) - atk0, 0.10) and int(erm.player_max_hp) - hp0 == 24,
		"Midas: tiêu 54 Vàng → +10%% ATK, +24 Max HP")
	erm.active_augments.erase("midas_ascension")
	erm.player_max_hp = hp0
	erm.state = erm.RunState.COMBAT_WAVE
	mod.refresh_stats()

	erm.active_augments.append("endless_passive")
	mod.refresh_stats()
	check(mod.max_passive == 30, "Nội Tại Vô Tận: trần 30")
	erm.active_augments.erase("endless_passive")
	mod.refresh_stats()


# --- [11] API lắp Đồ Echo Chính -------------------------------------------------------------

func t_equip_api() -> void:
	print("[11] Lắp / tháo / hoán đổi Đồ Echo Chính ở Cửa hàng")
	erm.state = erm.RunState.SHOP
	await set_formation("echo_sword", ["echo_fan"], null)
	erm.bench_items = [Rules.make_item("whetstone", 1), Rules.make_item("badge_endurance", 1)]
	check(erm.equip_echo_from_bench(1) and String(erm.echo_item.id) == "badge_endurance",
		"lắp Huy Hiệu từ Kho lên Echo Chính")
	check(erm.equip_echo_from_bench(0) and String(erm.echo_item.id) == "whetstone"
		and erm.bench_items.size() == 1 and String(erm.bench_items[0].id) == "badge_endurance", "đổi chỗ với Đá Mài trong Kho")
	check(erm.unequip_echo() and erm.echo_item == null and erm.bench_items.size() == 2,
		"tháo đồ Echo về Kho")
	erm.bench_items = []
	erm.state = erm.RunState.COMBAT_WAVE
	mod.refresh_stats()


# --- [12] Echo sang Scene Boss gốc -----------------------------------------------------------

func t_boss_scene() -> void:
	print("[12] Echo đi theo sang Scene Boss gốc (forest_boss.tscn)")
	erm.unlocked_echoes.assign(["echo_guardian", "echo_sword"])
	erm.main_echo = "echo_guardian"
	erm.sub_echoes.assign(["echo_sword"])
	erm.echo_item = Rules.make_item("badge_endurance", 1)
	_cleanup_scene()
	var boss_scene: Node = (load(FOREST_BOSS) as PackedScene).instantiate()
	root.add_child(boss_scene)
	await frames(10)
	var f: Node = null
	for n in boss_scene.find_children("*", "CharacterBody3D", true, false):
		if n.has_method("forward") and "combat_modifier" in n:
			f = n
			break
	check(f != null and f.combat_modifier != null, "Foxy3D ở màn boss gắn modifier")
	var sq = f.combat_modifier.echo_squad if f != null and f.combat_modifier != null else null
	check(sq != null and sq.echoes.size() == 1, "màn boss có đúng 1 hologram 3D cho Echo Chính")
	check(f != null and near(f.combat_modifier.damage_reduction, 0.03, 0.001),
		"đồ phòng hộ Echo truyền sang Foxy ở màn boss")
	boss_scene.free()
	paused = false
	await frames(2)


# --- [13] Lưu / Resume ----------------------------------------------------------------------

func t_save_resume() -> void:
	print("[13] Lưu / Resume đội hình Echo Chính + Dự Bị, cách ly Cốt truyện")
	var story_before := [_section("progress"), _section("progress_world"), _section("resume")]
	erm.state = erm.RunState.SHOP
	erm.unlocked_echoes.assign(["echo_fan", "echo_guardian", "echo_sword"])
	erm.main_echo = "echo_fan"
	erm.sub_echoes.assign(["echo_guardian", "echo_sword"])
	erm.echo_item = Rules.make_item("fire_ring", 2)
	erm.save_run()
	erm.unlocked_echoes.clear()
	erm.main_echo = ""
	erm.sub_echoes.clear()
	erm.echo_item = null
	erm.is_active = false
	check(erm.resume_run(), "Resume run đã lưu")
	check(erm.main_echo == "echo_fan" and Array(erm.sub_echoes) == ["echo_guardian", "echo_sword"]
		and erm.echo_item != null and String(erm.echo_item.id) == "fire_ring" and int(erm.echo_item.star) == 2,
		"khôi phục Chính / Dự Bị / Echo Item đúng sao (got main=%s subs=%s item=%s)" % [erm.main_echo, str(erm.sub_echoes), str(erm.echo_item)])
	check(story_before == [_section("progress"), _section("progress_world"), _section("resume")],
		"không đụng section của Cốt truyện")
