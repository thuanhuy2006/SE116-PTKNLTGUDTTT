extends SceneTree

## Kiểm tra tự động TICKET-05 – Pha 2: Bể Lõi Nâng Cao, 4 Lõi Đột biến, Echo 3D hologram, ô Trang bị Echo.
## - Bể Lõi GĐ 5 (chưa có Echo) luôn có ≥ 2 Lõi Echo; GĐ 9+ hết Lõi Nâng Cao → lấp bằng Lõi Thường / Vô Tận.
## - EndlessEcho: Foxy.glb 0,78×, shader hologram (pow an toàn GLES3), bất tử – không va chạm / HurtArea3D,
##   bay theo 4 điểm neo phía sau Foxy; AI Đồng Hành / Bão Tố / Hộ Vệ / Xung Kích; Cộng Hưởng khi Ultimate.
## - Ô Trang bị Echo: đồ tấn công kích hoạt trên đòn Echo; đồ phòng hộ truyền 50% (70% khi Cộng Hưởng) sang Foxy.
## - 4 Lõi Đột biến: Toàn Năng Vũ Khí, Midas Thăng Hoa, Nội Tại Vô Tận, Cộng Hưởng Linh Ảnh.
## - Echo đi theo sang Scene Boss gốc; lưu / Resume ô Echo; Cốt truyện không có Echo.
## Chạy: godot --headless --fixed-fps 60 --path . --script res://tests/endless_echo_autotest.gd

const Rules := preload("res://data/endless/endless_rules.gd")
const Catalog := preload("res://data/endless/endless_catalog.gd")
const DUMMY_SCRIPT := preload("res://tests/endless_test_dummy.gd")
const SHADER_PATH := "res://assets/shaders/endless_echo_hologram.gdshader"
const TEST_SCENE := "res://tests/foxy_3d_test.tscn"
const FOREST_BOSS := "res://levels/forest/forest_boss.tscn"
const ECHO_IDS: Array[String] = ["echo_companion", "echo_storm", "echo_guardian", "echo_striker"]
const MUTATIONS: Array[String] = ["omni_weapon", "midas_ascension", "endless_passive", "echo_resonance"]

var failures: Array[String] = []
var passes: int = 0
var sm: Node
var erm: Node
var scene: Node
var foxy
var mod
var dummies: Array = []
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
	t_pool_stage5()
	t_pool_stage9()
	await t_story_no_echo()
	await t_start_run()
	await t_spawn()
	await t_companion()
	await t_storm()
	await t_guardian()
	await t_striker()
	await t_echo_items()
	await t_defensive_transfer()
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


## Đặt đội hình Echo (mỗi phần tử: [loại, item hoặc null]) rồi đồng bộ lại.
func set_echoes(list: Array) -> void:
	var slots: Array = []
	for x in list:
		slots.append({"echo_id": String(x[0]), "item": x[1]})
	erm.echo_slots = slots
	mod.refresh_stats()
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
		"render_mode unshaded + blend_add + depth_draw_never (không cần tính năng Forward+)")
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


# --- [2] Bể Lõi GĐ 5 ---------------------------------------------------------------------

func t_pool_stage5() -> void:
	print("[2] Bể Lõi Nâng Cao GĐ 5: ≥ 2 Lõi Echo khi chưa có Echo")
	var pools: Dictionary = erm._augment_pools()
	check((pools.echo as Array).size() == 4, "4 Lõi Triệu hồi Echo trong bể")
	var mut_ok := true
	for m in MUTATIONS:
		var def: Resource = Catalog.augment(m)
		if def == null or int(def.pool) != 1 or String(def.category) != "mutation" or not (pools.advanced as Array).has(m):
			mut_ok = false
	check(mut_ok, "4 Lõi Đột biến cao cấp nằm trong Bể Nâng Cao (pool 1, mutation)")
	var all_ok := true
	var rng := RandomNumberGenerator.new()
	for seed_v in 30:
		rng.seed = seed_v
		var choices: Array[String] = Rules.draw_augment_choices(5, pools, [], 0, rng)
		var echo_n := 0
		for c in choices:
			if ECHO_IDS.has(c):
				echo_n += 1
		if echo_n < 2 or choices.size() != 3:
			all_ok = false
	check(all_ok, "30 seed: GĐ 5 luôn có ≥ 2 Lõi Echo trong 3 lựa chọn")
	# Qua EndlessRunManager thật
	erm.start_new_run(11)
	erm.stage = 5
	erm.echo_slots = []
	erm._enter_augment_select()
	var n := 0
	for c in erm.augment_choices:
		if ECHO_IDS.has(c):
			n += 1
	check(n >= 2, "EndlessRunManager GĐ 5 → %d Lõi Echo trong lựa chọn" % n)
	# GĐ 1-4 chỉ có Bể Thường
	rng.seed = 3
	var early: Array[String] = Rules.draw_augment_choices(3, pools, [], 0, rng)
	var only_std := true
	for c in early:
		if not (pools.standard as Array).has(c):
			only_std = false
	check(only_std, "GĐ 3 chỉ rút Bể Thường")
	# Đã đủ 4 Echo → không rút thêm Lõi Echo
	rng.seed = 5
	var full: Array[String] = Rules.draw_augment_choices(6, pools, [], Rules.MAX_ECHOES, rng)
	var has_echo := false
	for c in full:
		if ECHO_IDS.has(c):
			has_echo = true
	check(not has_echo, "đủ 4 Echo → không còn Lõi Echo trong lựa chọn")
	erm.leave_run()


# --- [3] Fallback GĐ 9+ -------------------------------------------------------------------

func t_pool_stage9() -> void:
	print("[3] GĐ 9+: hết Bể Nâng Cao → lấp Bể Thường, hết nữa → Lõi Vô Tận")
	var pools: Dictionary = erm._augment_pools()
	var rng := RandomNumberGenerator.new()
	var owned: Array = (pools.advanced as Array).duplicate()
	rng.seed = 9
	var c1: Array[String] = Rules.draw_augment_choices(9, pools, owned, Rules.MAX_ECHOES, rng)
	var std_only := c1.size() == 3
	for c in c1:
		if not (pools.standard as Array).has(c):
			std_only = false
	check(std_only, "GĐ 9, đã có mọi Đột biến + 4 Echo → 3 Lõi Thường %s" % str(c1))
	owned += (pools.standard as Array)
	rng.seed = 10
	var c2: Array[String] = Rules.draw_augment_choices(10, pools, owned, Rules.MAX_ECHOES, rng)
	var inf_only := c2.size() == 3
	for c in c2:
		if not (pools.infinite as Array).has(c):
			inf_only = false
	check(inf_only, "GĐ 10 hết mọi bể → 3 Lõi Vô Tận %s" % str(c2))
	var dup_ok := true
	for seed_v in 10:
		rng.seed = 100 + seed_v
		var c3: Array[String] = Rules.draw_augment_choices(12, pools, owned + (pools.infinite as Array), Rules.MAX_ECHOES, rng)
		if c3.size() != 3:
			dup_ok = false
	check(dup_ok, "đã có mọi Lõi Vô Tận → vẫn đủ 3 lựa chọn (cho lặp, cộng dồn)")


# --- [4] Cốt truyện: không có Echo ----------------------------------------------------------

func t_story_no_echo() -> void:
	print("[4] Cốt truyện – không có Echo")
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


# --- [5] Bắt đầu run có Echo -------------------------------------------------------------------

func t_start_run() -> void:
	print("[5] Run Endless GĐ 5 – chọn Lõi Echo")
	var cfg: ConfigFile = sm.get("_cfg")
	for k in (cfg.get_section_keys("endless_run") if cfg.has_section("endless_run") else []):
		sm.set_value("endless_run", k, null)
	erm.start_new_run(21)
	erm.choose_weapon(&"Sword")
	erm.stage = 5
	erm._enter_augment_select()
	var idx := -1
	for i in erm.augment_choices.size():
		if ECHO_IDS.has(erm.augment_choices[i]):
			idx = i
			break
	var picked: String = erm.augment_choices[idx] if idx >= 0 else ""
	check(idx >= 0 and erm.choose_augment(idx), "chọn Lõi Echo %s" % picked)
	check(erm.echo_slots.size() == 1 and String(erm.echo_slots[0].echo_id) == picked.trim_prefix("echo_")
		and erm.echo_slots[0].item == null, "echo_slots có 1 Echo loại %s, ô Trang bị trống" % picked.trim_prefix("echo_"))
	erm.start_combat()
	await _load_scene()
	check(mod != null and _squad() != null and _squad().get_parent() == mod, "modifier tạo EchoSquad")
	check(_echoes().size() == 1, "1 Echo xuất hiện cạnh Foxy")


# --- [6] Hình + đội hình ------------------------------------------------------------------------

func t_spawn() -> void:
	print("[6] EndlessEcho – hologram Foxy.glb 0,78×, bất tử, đội hình 4 điểm neo")
	await set_echoes([["companion", null], ["storm", null], ["guardian", null], ["striker", null]])
	var es := _echoes()
	check(es.size() == 4, "4 Echo (tối đa)")
	var scale_ok := true
	var holo_ok := true
	var no_col := true
	var no_hurt := true
	var not_enemy := true
	var colors := {}
	for e in es:
		var m: Node3D = e.model_node()
		if m == null or not m.scale.is_equal_approx(Vector3.ONE * 0.78):
			scale_ok = false
		var geos := m.find_children("*", "GeometryInstance3D", true, false) if m != null else []
		if geos.is_empty():
			holo_ok = false
		for g in geos:
			var mat = (g as GeometryInstance3D).material_override
			if not (mat is ShaderMaterial) or (mat as ShaderMaterial).shader.resource_path != SHADER_PATH:
				holo_ok = false
		if not e.find_children("*", "CollisionObject3D", true, false).is_empty():
			no_col = false
		if e.find_child("HurtArea3D", true, false) != null:
			no_hurt = false
		if e.is_in_group("enemy"):
			not_enemy = false
		colors[str(e.hologram_material().get_shader_parameter("echo_color"))] = true
	check(scale_ok, "model Foxy thu nhỏ 0,78×")
	check(holo_ok, "mọi mesh phủ shader hologram")
	check(no_col and no_hurt and not_enemy, "không va chạm, không HurtArea3D, không thuộc group enemy (bất tử)")
	check(colors.size() == 4, "4 loại Echo – 4 màu hologram khác nhau")
	check(es[0].top_level, "Echo top_level (bay tự do, không xoay theo Foxy)")
	# Đội hình: Foxy nhìn hướng +Z, đi tới một chỗ mới – Echo bám theo phía sau
	foxy.global_position += Vector3(6, 0, 0)
	await frames(90)
	var fwd: Vector3 = foxy.forward()
	var behind := true
	var close := true
	var anchors := {}
	for e in es:
		var rel: Vector3 = e.global_position - foxy.global_position
		if Vector2(rel.x, rel.z).dot(Vector2(fwd.x, fwd.z)) > 0.05:
			behind = false
		if e.global_position.distance_to(e.anchor_position()) > 0.3:
			close = false
		anchors[str(e.anchor_position().snapped(Vector3.ONE * 0.1))] = true
		if rel.y < 0.2:
			behind = false
	check(close, "Echo bám mượt về điểm neo sau 1,5 s")
	check(behind, "Echo ở phía sau Foxy và lơ lửng cao hơn chân Foxy")
	check(anchors.size() == 4, "4 Echo ở 4 điểm neo khác nhau")
	for e in es:
		var d: float = e.global_position.distance_to(foxy.global_position)
		if d > 3.5:
			close = false
	check(close, "đội hình gọn trong 3,5 m quanh Foxy")


# --- [7] AI từng loại -----------------------------------------------------------------------------

func t_companion() -> void:
	print("[7] Đồng Hành: đánh phụ khi Foxy trúng đòn, hồi 0,45 s")
	_clear_dummies()
	await set_echoes([["companion", null]])
	var e = first_echo()
	var d := _dummy(foxy.global_position + Vector3(0, 0, 3))
	await frames(2)
	foxy.attack_landed.emit(d)
	check(d.received.size() == 1 and near(d.received[0], 5.5), "Foxy trúng đòn → Echo đánh 55%% × 10 = 5,5 (%s)" % str(d.received))
	foxy.attack_landed.emit(d)
	check(d.received.size() == 1, "trong 0,45 s hồi chiêu không đánh lại")
	await frames(30)
	foxy.attack_landed.emit(d)
	check(d.received.size() == 2, "hết hồi chiêu → đánh tiếp")
	d.reset_log()
	e._timer = 0.0
	await frames(2)
	check(d.received.size() == 1, "rảnh tay → tự đánh mỗi 1,5 s")
	d.global_position = foxy.global_position + Vector3(0, 0, 20)
	d.reset_log()
	foxy.attack_landed.emit(d)
	await frames(30)
	foxy.attack_landed.emit(d)
	check(d.received.is_empty(), "quái ngoài bán kính quét 14 m → không đánh")
	erm.stat_bonuses["atk_pct"] = 1.0
	mod.refresh_stats()
	d.global_position = foxy.global_position + Vector3(0, 0, 3)
	await frames(30)
	foxy.attack_landed.emit(d)
	check(d.received.size() == 1 and near(d.received[0], 11.0), "ATK +100% → Echo theo Base Proc ATK: 11")
	erm.stat_bonuses.erase("atk_pct")
	mod.refresh_stats()


func t_storm() -> void:
	print("[7b] Bão Tố: sóng gió xuyên thấu mỗi 1,2 s")
	_clear_dummies()
	await set_echoes([["storm", null]])
	var e = first_echo()
	await frames(60)
	var o: Vector3 = e.global_position
	var a := _dummy(Vector3(o.x + 3, foxy.global_position.y, o.z))
	var b := _dummy(Vector3(o.x + 6, foxy.global_position.y, o.z))
	var c := _dummy(Vector3(o.x + 3, foxy.global_position.y, o.z + 5))
	e.set_physics_process(false)
	var n: int = e.storm_wave()
	check(n == 2 and a.received.size() == 1 and b.received.size() == 1, "sóng xuyên thấu trúng 2 quái thẳng hàng")
	check(c.received.is_empty(), "quái lệch ngang 5 m không trúng")
	check(near(e.STORM_INTERVAL, 1.2), "chu kỳ 1,2 s")
	e.set_physics_process(true)
	a.reset_log()
	e._timer = 0.0
	await frames(2)
	check(a.received.size() == 1, "tới chu kỳ → tự bắn sóng")


func t_guardian() -> void:
	print("[7c] Hộ Vệ: Giáp Ảo 20% Max HP mỗi 10 s + xung chấn")
	_clear_dummies()
	await set_echoes([["guardian", null]])
	var e = first_echo()
	mod.virtual_shield = 0.0
	check(near(e._timer, 10.0, 0.1), "đếm 10 s")
	var r: Node3D = load("res://entities/enemies/forest/rabbit.gd").new()
	scene.add_child(r)
	r.global_position = foxy.global_position + Vector3(2, 0, 0)
	dummies.append(r)
	await frames(2)
	e._timer = 0.0
	await frames(2)
	var mx: int = foxy.health_node.max_hp
	check(near(mod.virtual_shield, mx * 0.2), "Giáp Ảo = 20%% × %d = %.1f" % [mx, mod.virtual_shield])
	var kb = r.get("_knock")
	check(kb is Vector3 and (kb as Vector3).length() > 0.1,
		"quái trong 3,5 m bị đẩy lùi")
	foxy.health_node._invuln = 0.0
	var hp0: int = foxy.health_node.hp
	foxy.health_node.damage(10, foxy.global_position + Vector3.FORWARD)
	check(foxy.health_node.hp == hp0, "Giáp Ảo đỡ 10 sát thương")
	foxy.health_node.hp = foxy.health_node.max_hp
	mod.virtual_shield = 0.0


func t_striker() -> void:
	print("[7d] Xung Kích: Skill E / Hold → lao vào cụm quái nổ AoE 120%")
	_clear_dummies()
	await set_echoes([["striker", null]])
	var e = first_echo()
	var base: Vector3 = foxy.global_position + Vector3(0, 0, 6)
	var a := _dummy(base)
	var b := _dummy(base + Vector3(1.2, 0, 0))
	var far_d := _dummy(base + Vector3(0, 0, 7))
	await frames(2)
	foxy.attack_landed.emit(a)
	check(a.received.is_empty(), "Xung Kích không đánh theo đòn thường")
	mod.notify_cast_started()
	check(a.received.size() == 1 and b.received.size() == 1 and near(a.received[0], 12.0),
		"Foxy tung chiêu → nổ 120%% × 10 = 12 cho cả cụm (%s)" % str(a.received))
	check(far_d.received.is_empty(), "quái ngoài bán kính nổ 3 m không trúng")
	check(e.global_position.distance_to(base) < 2.0, "Echo lao tới cụm quái")
	# Qua FSM thật: vào Skill E
	a.reset_log()
	foxy.set_passive(100)
	foxy.fsm.change_state(foxy.fsm.states.skill_e)
	await frames(6)
	check(a.received.size() >= 1, "đổi state sang skill_e → Echo Xung Kích kích hoạt")
	foxy.fsm.change_state(foxy.fsm.states.idle)
	await frames(30)


# --- [8] Trang bị trên Echo ------------------------------------------------------------------

func t_echo_items() -> void:
	print("[8] Ô Trang bị Echo – đồ tấn công kích hoạt trên đòn Echo")
	_clear_dummies()
	await set_echoes([["companion", Rules.make_item("whetstone", 1)]])
	var e = first_echo()
	var d := _dummy(foxy.global_position + Vector3(0, 0, 3))
	await frames(2)
	var hit := func() -> float:
		var ec = first_echo()
		ec._cd = 0.0
		var n: int = d.received.size()
		ec.on_foxy_attack_landed(d)
		return float(d.received[n]) if d.received.size() > n else -1.0
	# 5,5 × (1 + 0,1 ATK) + 4 sát thương chuẩn
	check(near(hit.call(), 5.5 * 1.1 + 4.0), "Đá Mài 1★: 5,5 × 1,1 + 4 = %.2f" % (5.5 * 1.1 + 4.0))
	check(near(mod.atk_mult, 1.0), "chỉ số tấn công trên Echo không cộng vào Foxy")
	await set_echoes([["companion", Rules.make_item("whetstone", 3)]])
	e = first_echo()
	check(near(hit.call(), 5.5 * (1.0 + 0.1 * Rules.star_mult(3)) + 12.0), "Đá Mài 3★: + 12 sát thương chuẩn")
	await set_echoes([["companion", Rules.make_item("fire_ring", 1)]])
	e = first_echo()
	hit.call()
	check(mod.burning_count() >= 1, "Nhẫn Lửa trên Echo → quái bị thiêu")
	var before: float = d.total_received()
	await frames(70)
	check(d.total_received() > before, "thiêu đốt gây sát thương theo thời gian")
	await set_echoes([["companion", Rules.make_item("frost_shard", 1)]])
	e = first_echo()
	hit.call()
	check(d.slow_duration > 0.0 and d.slow_mult < 1.0, "Mảnh Băng trên Echo → quái bị làm chậm")
	check(foxy.health_node.max_hp == int(erm.player_max_hp), "Mảnh Băng (không phải đồ phòng hộ) không cộng Max HP cho Foxy")
	await set_echoes([["companion", Rules.make_item("lightning_gauntlet", 1)]])
	e = first_echo()
	var d2 := _dummy(d.global_position + Vector3(1.5, 0, 0))
	for i in 3:
		hit.call()
	check(d2.received.is_empty(), "Găng Sét: 3 đòn đầu chưa phóng sét")
	hit.call()
	check(d2.received.size() == 1 and near(d2.received[0], 4.5), "Găng Sét: đòn thứ 4 phóng sét 45% × 10 = 4,5 sang quái bên cạnh")
	await set_echoes([["companion", Rules.make_item("badge_endurance", 1)]])
	e = first_echo()
	check(near(hit.call(), 5.5), "đồ phòng hộ không đổi đòn Echo (5,5)")
	# Cộng Hưởng: đồ tấn công trên Echo +40% hiệu quả
	erm.active_augments.append("echo_resonance")
	await set_echoes([["companion", Rules.make_item("whetstone", 1)]])
	e = first_echo()
	check(near(e.item_efficiency(), 1.4), "Cộng Hưởng Linh Ảnh → hiệu quả Trang bị Echo ×1,4")
	check(near(hit.call(), 5.5 * (1.0 + 0.14) + 5.6), "Đá Mài 1★ với Cộng Hưởng: 5,5 × 1,14 + 5,6")
	erm.active_augments.erase("echo_resonance")
	await set_echoes([])
	check(_echoes().is_empty(), "echo_slots rỗng → gỡ hết Echo")


func t_defensive_transfer() -> void:
	print("[9] Đồ phòng hộ trên Echo truyền 50% sang Foxy")
	_clear_dummies()
	var base_max := int(erm.player_max_hp)
	await set_echoes([["guardian", Rules.make_item("badge_endurance", 1)]])
	await frames(20)
	check(near(mod.damage_reduction, 0.03, 0.0005), "Huy Hiệu 1★ trên Echo: Giảm ST 6%% × 50%% = 3%% (%.3f)" % mod.damage_reduction)
	check(mod.item_max_hp == 10 and foxy.health_node.max_hp == base_max + 10, "Huy Hiệu 1★: +20 Max HP × 50%% = +10 (%d)" % foxy.health_node.max_hp)
	await set_echoes([["guardian", Rules.make_item("badge_endurance", 3)]])
	await frames(20)
	check(near(mod.damage_reduction, 0.09, 0.0005), "Huy Hiệu 3★: 18% × 50% = 9%")
	erm.weapon_items[&"Sword"] = [Rules.make_item("badge_endurance", 1)]
	mod.refresh_stats()
	check(near(mod.damage_reduction, 0.06 + 0.09, 0.0005), "cộng với Huy Hiệu trên vũ khí đang cầm: 6% + 9%")
	erm.weapon_items[&"Sword"] = []
	erm.active_augments.append("echo_resonance")
	mod.refresh_stats()
	check(near(mod.echo_transfer_ratio(), 0.7), "Cộng Hưởng: tỉ lệ truyền 50% × 1,4 = 70%")
	check(near(mod.damage_reduction, 0.18 * 0.7, 0.0005), "Huy Hiệu 3★ + Cộng Hưởng: 18% × 70%")
	erm.active_augments.erase("echo_resonance")
	await set_echoes([["companion", Rules.make_item("vampiric_blade", 1)]])
	check(near(mod.lifesteal_ratio, 0.015, 0.0005) and near(mod.lifesteal_cap, 4.0), "Kiếm Hấp Huyết 1★ trên Echo: hút 1,5%, trần 4 / đòn")
	await set_echoes([["companion", Rules.make_item("phoenix_heart", 1)]])
	await frames(20)
	check(mod.has_item("phoenix_heart"), "Tim Phượng Hoàng trên Echo vẫn cứu Foxy")
	var h = foxy.health_node
	mod.phoenix_used = false
	h._invuln = 0.0
	h.hp = 5
	h.damage(50, foxy.global_position + Vector3.FORWARD)
	var expect := ceili(float(h.max_hp) * 0.35 * 0.5)
	check(h.hp == 5 + expect, "Tim Phượng Hoàng (50%%): hồi thêm %d / %d máu thay vì chết (hp %d)" % [expect, h.max_hp, h.hp])
	h.hp = h.max_hp
	await set_echoes([])
	await frames(20)
	check(foxy.health_node.max_hp == base_max and near(mod.damage_reduction, 0.0), "tháo Echo → Max HP / Giảm ST về như cũ")


# --- [10] 4 Lõi Đột biến -------------------------------------------------------------------------

func t_mutations() -> void:
	print("[10] 4 Lõi Đột biến cao cấp")
	_clear_dummies()
	# Toàn Năng Vũ Khí: 30% chỉ số Trang bị của vũ khí khác
	if not erm.unlocked_weapons.has(&"Gun"):
		erm.unlocked_weapons.append(&"Gun")
	erm.weapon_items[&"Gun"] = [Rules.make_item("whetstone", 1)]
	mod.refresh_stats()
	check(near(mod.atk_mult, 1.0), "chưa có Toàn Năng: Đá Mài trên Súng không tính khi cầm Kiếm")
	erm.active_augments.append("omni_weapon")
	mod.refresh_stats()
	check(near(mod.atk_mult, 1.03), "Toàn Năng Vũ Khí: +10%% ATK × 30%% = +3%% (%.3f)" % mod.atk_mult)
	erm.active_augments.erase("omni_weapon")
	erm.weapon_items[&"Gun"] = []
	mod.refresh_stats()
	# Midas Thăng Hoa: mỗi 25 Vàng tiêu ở Cửa hàng → +5% ATK, +12 Max HP
	erm.state = erm.RunState.SHOP
	erm.active_augments.append("midas_ascension")
	erm.gold_spent_after_midas = 0
	erm.gold = 200
	var atk0 := float(erm.stat_bonuses.get("atk_pct", 0.0))
	var hp0 := int(erm.player_max_hp)
	erm.spend_gold(30, true)
	erm.spend_gold(24, true)
	check(near(float(erm.stat_bonuses.get("atk_pct", 0.0)) - atk0, 0.10) and int(erm.player_max_hp) - hp0 == 24,
		"Midas: tiêu 54 Vàng ở Cửa hàng → 2 mốc: +10% ATK, +24 Max HP")
	erm.spend_gold(10, false)
	check(int(erm.player_max_hp) - hp0 == 24, "tiêu Vàng ngoài Cửa hàng (hồi sinh) không tính Midas")
	erm.active_augments.erase("midas_ascension")
	erm.stat_bonuses["atk_pct"] = atk0
	if atk0 == 0.0:
		erm.stat_bonuses.erase("atk_pct")
	erm.player_max_hp = hp0
	erm.state = erm.RunState.COMBAT_WAVE
	mod.refresh_stats()
	# Nội Tại Vô Tận: trần 30, hồi 1 điểm / 1,5 s trong trận
	check(mod.max_passive == 20, "gốc: trần Nội tại 20")
	erm.active_augments.append("endless_passive")
	mod.refresh_stats()
	check(mod.max_passive == 30, "Nội Tại Vô Tận: trần Nội tại 30")
	foxy.set_passive(0)
	await frames(95)
	var p := int(foxy.passive_stacks)
	check(p >= 1 and p <= 2, "trong trận hồi 1 Nội tại / 1,5 s (1,58 s → %d)" % p)
	erm.active_augments.erase("endless_passive")
	mod.refresh_stats()
	# Cộng Hưởng Linh Ảnh: Ultimate → mọi Echo tung đòn cường hóa 200%
	await set_echoes([["companion", null], ["guardian", null]])
	var d := _dummy(foxy.global_position + Vector3(0, 0, 3))
	await frames(2)
	mod._on_ultimate_started()
	check(d.received.is_empty(), "chưa có Cộng Hưởng: Ultimate không kích hoạt Echo")
	erm.active_augments.append("echo_resonance")
	mod._on_ultimate_started()
	check(d.received.size() == 2 and near(d.received[0], 11.0), "Cộng Hưởng: Ultimate → 2 Echo đánh 55%% × 200%% = 11 (%s)" % str(d.received))
	erm.active_augments.erase("echo_resonance")
	await set_echoes([])


# --- [11] API lắp Trang bị cho Echo ----------------------------------------------------------

func t_equip_api() -> void:
	print("[11] Lắp / tháo Trang bị Echo ở Cửa hàng")
	erm.state = erm.RunState.SHOP
	erm.echo_slots = [{"echo_id": "companion", "item": null}, {"echo_id": "guardian", "item": null}]
	erm.bench_items = [Rules.make_item("whetstone", 1), Rules.make_item("badge_endurance", 1)]
	check(erm.equip_echo_from_bench(1, 1), "lắp Huy Hiệu từ Kho vào Echo Hộ Vệ")
	check(erm.echo_slots[1].item != null and String(erm.echo_slots[1].item.id) == "badge_endurance" and erm.bench_items.size() == 1,
		"ô Echo nhận đồ, Kho bớt 1")
	check(erm.equip_echo_from_bench(0, 1) and String(erm.echo_slots[1].item.id) == "whetstone"
		and erm.bench_items.size() == 1 and String(erm.bench_items[0].id) == "badge_endurance", "ô đã có đồ → đổi chỗ với Kho")
	check(not erm.equip_echo_from_bench(0, 5), "Echo không tồn tại → từ chối")
	check(erm.unequip_echo(1) and erm.echo_slots[1].item == null and erm.bench_items.size() == 2, "tháo đồ Echo về Kho")
	check(not erm.unequip_echo(1), "ô trống → không tháo được")
	# Ghép 3 bản: 2 Đá Mài trên vũ khí + 1 trên Echo → hợp nhất lên vũ khí đang cầm
	erm.weapon_items[&"Sword"] = [Rules.make_item("whetstone", 1), Rules.make_item("whetstone", 1)]
	erm.bench_items = [Rules.make_item("whetstone", 1)]
	erm.equip_echo_from_bench(0, 0)
	var sw: Array = erm.weapon_items[&"Sword"]
	check(sw.size() == 1 and int(sw[0].star) == 2 and erm.echo_slots[0].item == null, "3 Đá Mài (2 vũ khí + 1 Echo) → hợp nhất 2★ trên vũ khí đang cầm")
	erm.weapon_items[&"Sword"] = []
	erm.bench_items = []
	erm.state = erm.RunState.COMBAT_WAVE
	check(not erm.equip_echo_from_bench(0, 0), "trong trận không lắp đồ được")
	mod.refresh_stats()


# --- [12] Echo theo sang Scene Boss gốc ------------------------------------------------------

func t_boss_scene() -> void:
	print("[12] Echo đi theo sang Scene Boss gốc (forest_boss.tscn)")
	erm.echo_slots = [{"echo_id": "companion", "item": Rules.make_item("badge_endurance", 1)},
		{"echo_id": "storm", "item": null}, {"echo_id": "guardian", "item": null}, {"echo_id": "striker", "item": null}]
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
	var n_echo := 0
	if sq != null:
		for e in sq.echoes:
			if is_instance_valid(e):
				n_echo += 1
	check(n_echo == 4, "4 Echo xuất hiện cạnh Foxy ở màn boss")
	check(f != null and near(f.combat_modifier.damage_reduction, 0.03, 0.0005), "đồ phòng hộ Echo vẫn truyền sang Foxy ở màn boss")
	await frames(60)
	var ok := sq != null
	if sq != null:
		for e in sq.echoes:
			if (e as Node3D).global_position.distance_to((f as Node3D).global_position) > 3.5:
				ok = false
	check(ok, "Echo bám theo Foxy ở màn boss")
	boss_scene.free()
	paused = false
	await frames(2)


# --- [13] Lưu / Resume ----------------------------------------------------------------------

func t_save_resume() -> void:
	print("[13] Lưu / Resume ô Echo, cách ly Cốt truyện")
	var story_before := [_section("progress"), _section("progress_world"), _section("resume")]
	erm.state = erm.RunState.SHOP
	erm.echo_slots = [{"echo_id": "storm", "item": Rules.make_item("fire_ring", 2)}, {"echo_id": "guardian", "item": null}]
	erm.save_run()
	erm.echo_slots = []
	erm.is_active = false
	check(erm.resume_run(), "Resume run đã lưu")
	check(erm.echo_slots.size() == 2 and String(erm.echo_slots[0].echo_id) == "storm"
		and String(erm.echo_slots[0].item.id) == "fire_ring" and int(erm.echo_slots[0].item.star) == 2
		and erm.echo_slots[1].item == null, "echo_slots khôi phục đủ loại + Trang bị + sao")
	var saved = sm.get_value("endless_run", "state", {})
	check(saved is Dictionary and (saved.get("echo_slots", []) as Array).size() == 2, "lưu trong section endless_run")
	check(story_before == [_section("progress"), _section("progress_world"), _section("resume")],
		"không đụng progress / progress_world / resume của Cốt truyện")
