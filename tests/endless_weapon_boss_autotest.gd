extends SceneTree

## Boss Vô Tận theo vũ khí: Vua Đầm Lầy (Súng) và Hỏa Long (Búa) chạy trong chế độ Vô Tận.
## - Chọn Súng / Búa → Boss Giai đoạn đó là Vua Đầm Lầy / Hỏa Long, đổi đúng sang scene Boss của màn.
## - Cầu nối Boss gắn vào: máu = máu màn × hệ số Boss (file cân bằng) × hệ số Giai đoạn; tắt thưởng / đích / lời thoại
##   cốt truyện; Hỏa Long không có cắt cảnh mở màn, hết máu không nạp lại màn (hộp Hồi sinh của Vô Tận).
## - Hạ Boss → về Đấu trường, sang Giai đoạn sau. GĐ ≥ 5: có quái thường đánh kèm, hạ Boss thì quái kèm tan.
## Không chạm save Cốt truyện.
## Chạy: godot --headless --fixed-fps 60 --path . --script res://tests/endless_weapon_boss_autotest.gd

const Rules := preload("res://data/endless/endless_rules.gd")
const ARENA := "res://levels/endless/endless_arena.tscn"
const MOUNTAIN_BOSS := "res://levels/mountain/mountain_boss.tscn"

var failures: Array[String] = []
var passes: int = 0
var sm: Node
var erm: Node
var _backup: Dictionary = {}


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
		await process_frame


func _run() -> void:
	sm = root.get_node_or_null("SaveManager")
	erm = root.get_node_or_null("EndlessRunManager")
	check(sm != null and erm != null, "có autoload SaveManager + EndlessRunManager")
	if sm == null or erm == null:
		_finish()
		return
	_backup_sections()
	var progress_before = sm.get_value("progress", "weapon_hammer", null)
	await t_mire()
	await t_dragon()
	await t_minions()
	await t_pharaoh_minions()
	check(sm.get_value("progress", "weapon_hammer", null) == progress_before, "không chạm save Cốt truyện (weapon_hammer)")
	if current_scene != null:
		current_scene.free()
	paused = false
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
	for sec in ["endless_run", "endless_record"]:
		var d := {}
		if cfg.has_section(sec):
			for k in cfg.get_section_keys(sec):
				d[k] = cfg.get_value(sec, k)
				sm.set_value(sec, k, null)
		_backup[sec] = d


func _restore_sections() -> void:
	var cfg: ConfigFile = sm.get("_cfg")
	for sec in ["endless_run", "endless_record"]:
		if cfg.has_section(sec):
			for k in cfg.get_section_keys(sec):
				sm.set_value(sec, k, null)
		for k in _backup[sec]:
			sm.set_value(sec, k, _backup[sec][k])


func _await_scene(path: String, max_frames: int = 900) -> Node:
	for i in max_frames:
		await process_frame
		if current_scene != null and current_scene.scene_file_path == path and current_scene.is_node_ready():
			await frames(4)
			return current_scene
	return null


func _player() -> Node:
	return current_scene.get_node_or_null("Player") if current_scene != null else null


func _shield_player() -> void:
	var p := _player()
	if p != null:
		p.get("health_node").set("_invuln", 99999.0)


## Lượt chơi mới, chọn `weapon` ở Giai đoạn `stage_no` rồi vào trận Boss → đổi sang scene Boss.
func _to_boss(weapon: StringName, stage_no: int, path: String) -> Node:
	if current_scene != null:
		current_scene.free()
	paused = false
	erm.start_new_run(11)
	erm.stage = stage_no
	erm.choose_weapon(weapon)
	erm.state = erm.RunState.SHOP
	erm.round_index = 5
	check(erm.start_combat() and erm.state == erm.RunState.BOSS_COMBAT, "GĐ %d chọn %s → vào trận Boss" % [stage_no, weapon])
	check(erm.boss_scene() == path, "Boss là %s (%s)" % [erm.boss_name(), path.get_file()])
	check(erm.go_to_boss_scene(), "đổi sang scene Boss")
	return await _await_scene(path)


## Boss đánh ngay trong Đấu trường: mở sân ở Cửa hàng trận 5 rồi bấm "Ra sân!".
func _arena_boss(kind: StringName) -> Node:
	erm.state = erm.RunState.SHOP
	erm.round_index = 5
	check(erm.boss_kind() == kind, "Boss là %s" % erm.boss_name())
	change_scene_to_file(ARENA)
	var scene := await _await_scene(ARENA)
	check(scene != null and scene.call("start_round") and erm.state == erm.RunState.BOSS_COMBAT, "bấm Ra sân! → vào trận Boss")
	await frames(3)
	check(current_scene == scene and scene.get_node_or_null("BossSet") != null, "Boss ra ngay trong sân, không đổi scene")
	return scene


# --- Vua Đầm Lầy --------------------------------------------------------------------------------

func t_mire() -> void:
	print("[1] Súng → Vua Đầm Lầy")
	erm.start_new_run(11)
	erm.stage = 1
	erm.choose_weapon(&"Gun")
	var scene := await _arena_boss(&"mire")
	if scene == null:
		return
	var bridge := scene.get_node_or_null("EndlessBossBridge")
	check(bridge != null and StringName(bridge.get("kind")) == &"mire", "cầu nối Boss gắn (mire)")
	var boss: Node = scene.find_child("MireSovereign", true, false)
	check(boss != null and bridge != null and bridge.get("boss") == boss, "cầu nối nhận đúng Vua Đầm Lầy")
	if boss == null:
		return
	var expect := 1500.0 * Rules.boss_hp_scale(&"mire") * Rules.boss_hp_mult(1)
	check(is_equal_approx(float(boss.get("max_hp")), expect), "máu %.0f = 1500 × %.2f × GĐ 1" % [float(boss.get("max_hp")), Rules.boss_hp_scale(&"mire")])
	var arena_node: Node = scene.find_child("BossArena", true, false)
	check(StringName(arena_node.get("reward_weapon")) == &"" and int(arena_node.get("reward_amber")) == 0
		and arena_node.get("goal") == NodePath(""), "tắt thưởng Búa / nguyên liệu / đích cốt truyện")
	var dm := root.get_node_or_null("DialogueManager")
	check(dm == null or not bool(dm.call("is_active")), "lời thoại cốt truyện không chạy trong Vô Tận")
	check(scene.get_node_or_null("EndlessHUD") != null, "có HUD Vô Tận")
	_shield_player()
	boss.set("hp", 0.0)
	boss.call("_die")
	for i in 1200:
		await process_frame
		if erm.stage == 2:
			break
	check(current_scene == scene and erm.stage == 2 and erm.bosses_defeated == 1, "hạ Vua Đầm Lầy → vẫn ở sân, GĐ 2")


# --- Hỏa Long -----------------------------------------------------------------------------------

func t_dragon() -> void:
	print("[2] Búa → Hỏa Long")
	var scene := await _to_boss(&"Hammer", 2, MOUNTAIN_BOSS)
	check(scene != null, "vào mountain_boss.tscn")
	if scene == null:
		return
	var bridge := scene.get_node_or_null("EndlessBossBridge")
	check(bridge != null and StringName(bridge.get("kind")) == &"dragon", "cầu nối Boss gắn (dragon)")
	var boss: Node = scene.find_child("RedDragon", true, false)
	check(boss != null and bridge.get("boss") == boss, "cầu nối nhận đúng Hỏa Long")
	if boss == null:
		return
	var k := Rules.boss_hp_scale(&"dragon") * Rules.boss_hp_mult(2)
	check(is_equal_approx(float(boss.get("phase1_hp")), 1000.0 * k) and is_equal_approx(float(boss.get("phase2_hp")), 1500.0 * k),
		"máu 2 pha %.0f + %.0f = (1000 + 1500) × %.2f × GĐ 2" % [float(boss.get("phase1_hp")), float(boss.get("phase2_hp")), Rules.boss_hp_scale(&"dragon")])
	var ctrl: Node = scene.find_child("BossController", true, false)
	if ctrl == null:
		for n in scene.find_children("*", "Node", true, false):
			if n.get_script() != null and String(n.get_script().resource_path).ends_with("mountain_boss_controller.gd"):
				ctrl = n
	check(ctrl != null and bool(ctrl.call("endless_mode")), "bộ điều khiển trận biết đang ở Vô Tận")
	var p := _player()
	ctrl.call("_on_trigger", p)
	await frames(3)
	check(not bool(ctrl.get("_cutscene")) and bool(ctrl.get("_fighting")), "vào sân là đánh ngay, không cắt cảnh mở màn")
	check(int(boss.get("stage")) != 0, "Hỏa Long đã vào trận")
	var bar := scene.get_node("HUD/GameHud").find_children("*", "", true, false).filter(func(n: Node) -> bool: return "boss_title" in n)
	check(bar.size() == 1 and String(bar[0].get("boss_title")) == "Hỏa Long", "thanh máu ghi tên Hỏa Long")
	var h = p.get("health_node")
	h.set("_invuln", 0.0)
	h.set("_quiet_immune", 0.0)
	h.set("immune", false)
	h.damage(99999, p.global_position + Vector3.FORWARD)
	await frames(4)
	check(not bool(ctrl.get("_lost")) and erm.state == erm.RunState.REVIVE_PROMPT and current_scene == scene,
		"hết máu → hộp Hồi sinh Vô Tận, không nạp lại màn")
	check(erm.revive() and erm.state == erm.RunState.BOSS_COMBAT, "hồi sinh bằng Vàng, đánh tiếp")
	paused = false
	h.heal_full()
	await frames(2)
	_shield_player()
	boss.set("hp", 0.0)
	boss.call("_die")
	var back := await _await_scene(ARENA, 1200)
	check(back != null and erm.stage == 3, "hạ Hỏa Long → về Đấu trường, GĐ 3")


# --- Quái kèm Boss (GĐ ≥ 5) ---------------------------------------------------------------------

func t_minions() -> void:
	print("[3] GĐ %d: quái thường đánh kèm Boss" % Rules.BOSS_MINIONS_FROM_STAGE)
	if current_scene != null:
		current_scene.free()
	paused = false
	erm.start_new_run(5)
	for w in [&"Sword", &"Fan", &"Gun", &"Hammer"]:
		erm.unlocked_weapons.append(w)
	erm.stage = Rules.BOSS_MINIONS_FROM_STAGE - 1
	erm.state = erm.RunState.BOSS_COMBAT
	erm.complete_boss(0)
	check(erm.stage == Rules.BOSS_MINIONS_FROM_STAGE and erm.RANDOM_BOSSES.has(erm.boss_kind()), "GĐ %d: Boss ngẫu nhiên (%s)" % [erm.stage, erm.boss_name()])
	erm.stage_boss = &"mire"
	if erm.state != erm.RunState.SHOP:
		if erm.state == erm.RunState.SELECT_AUGMENT:
			erm.choose_augment(0)
		elif erm.state == erm.RunState.SELECT_ECHO:
			erm.choose_echo(0)
	var scene := await _arena_boss(&"mire")
	if scene == null:
		return
	var bridge := scene.get_node_or_null("EndlessBossBridge")
	var minions: Node = bridge.get("minions") if bridge != null else null
	check(minions != null, "có bộ gọi quái kèm")
	if minions == null:
		return
	_shield_player()
	var p := _player()
	for i in 600:
		await process_frame
		if bool(minions.get("running")):
			break
	check(bool(minions.get("running")), "Boss vào trận → bắt đầu gọi quái kèm")
	check(not bool(p.get("cinematic_lock")) or int(minions.call("alive_count")) == 0, "cảnh mở màn: chưa có quái kèm")
	for i in 1200:
		if not bool(p.get("cinematic_lock")):
			break
		await process_frame
	check(not bool(p.get("cinematic_lock")), "hết cảnh mở màn")
	minions.set("telegraph_time", 0.05)
	minions.set("minion_interval", 0.1)
	minions.set("_minion_t", 0.0)
	var most := 0
	for i in 300:
		await process_frame
		most = maxi(most, int(minions.call("alive_count")) + int(minions.call("queued_count")))
	var n := int(minions.call("alive_count"))
	check(n == Rules.BOSS_MINION_CAP and most <= Rules.BOSS_MINION_CAP,
		"quái kèm ra đủ %d con, không hơn (%d, nhiều nhất %d)" % [Rules.BOSS_MINION_CAP, n, most])
	var e: Node = minions.call("alive_enemies")[0] if n > 0 else null
	check(e != null and float(e.get("max_hp")) > 0.0 and e.has_meta("endless_base"), "quái kèm mạnh theo Giai đoạn như trận thường")
	check(erm.state == erm.RunState.BOSS_COMBAT, "quái kèm không làm xong trận")
	# quái kèm gọi thêm con (Bọ Song Sinh…): cũng thành quái kèm, không rơi nguyên liệu vào save Cốt truyện
	var twin: Node3D = load("res://entities/enemies/desert/desert_scarab.gd").new()
	twin.position = Vector3(3, 0.3, 3)
	minions.add_child(twin)
	await frames(3)
	check(not bool(twin.get("drops_material")) and twin.has_meta("endless_base"), "con do quái kèm gọi ra: theo Giai đoạn, không rơi nguyên liệu")
	# Boss khóa Foxy (cắt cảnh / bị ngoạm) → quái kèm đứng im, hết khóa đánh tiếp
	p.set("cinematic_lock", true)
	await physics_frame
	await physics_frame
	check(twin.process_mode == Node.PROCESS_MODE_DISABLED, "Boss khóa Foxy → quái kèm đứng im")
	p.set("cinematic_lock", false)
	await physics_frame
	await physics_frame
	check(twin.process_mode == Node.PROCESS_MODE_INHERIT, "hết khóa → quái kèm đánh tiếp")
	twin.position = Vector3(60, -30, 0)
	await physics_frame
	await physics_frame
	check(twin.position.length() < 20.0, "quái kèm lọt ra ngoài / rơi → kéo về sân")
	var boss: Node = bridge.get("boss")
	boss.set("hp", 0.0)
	boss.call("_die")
	await frames(6)
	check(int(minions.call("alive_count")) == 0 and not bool(minions.get("running")), "hạ Boss → quái kèm tan, thôi gọi thêm")
	await _await_scene(ARENA, 1200)


## Pharaoh lúc đầu nằm trong hầm mộ ở mép phòng: quái kèm vẫn phải hiện giữa sân.
func t_pharaoh_minions() -> void:
	print("[4] Pharaoh GĐ 5+: quái kèm hiện trong sân")
	erm.start_new_run(6)
	erm.stage = Rules.BOSS_MINIONS_FROM_STAGE
	erm.stage_boss = &"pharaoh"
	erm.state = erm.RunState.SHOP
	erm.round_index = 5
	erm.start_combat()
	erm.state = erm.RunState.SHOP
	change_scene_to_file(ARENA)
	var scene := await _await_scene(ARENA)
	check(scene != null and bool(scene.call("start_round")), "vào trận Pharaoh trong sân")
	if scene == null:
		return
	await frames(3)
	var bridge := scene.get_node("EndlessBossBridge")
	var d: Node3D = bridge.get("minions")
	var boss = bridge.get("boss")
	var worst := 0.0
	d.call("start_minions", erm.stage, 3, 6.0)
	for i in 200:
		var g: Vector3 = d.to_global(d.call("_pick_spawn_point"))
		var c: Vector3 = boss._clamp_arena(g)
		worst = maxf(worst, Vector2(g.x - c.x, g.z - c.z).length())
	check(worst < 0.01, "mọi chỗ quái kèm ra nằm trong sân (lệch %.2f m)" % worst)
	d.call("clear_wave")
