extends SceneTree

## Boss Vô Tận hiện thẳng trong Đấu trường Hộ Vệ (không đổi scene): cảnh riêng của Boss trồi lên, mọi thứ nằm trong sân,
## hạ xong thì cảnh rút xuống, sân về như cũ và chơi tiếp ngay.
## Chạy: godot --headless --fixed-fps 60 --path . --script res://tests/endless_boss_in_arena_autotest.gd [-- pharaoh]

const Rules := preload("res://data/endless/endless_rules.gd")
const ARENA := "res://levels/endless/endless_arena.tscn"
const STORY_ROOM := {"pharaoh": "res://levels/desert/pyramid_boss_room.tscn", "elderroot": "res://levels/forest/forest_boss.tscn",
	"mire": "res://levels/swamp/swamp_boss.tscn", "dragon": "res://levels/mountain/mountain_boss.tscn"}
## Số chỉnh riêng cho sân tròn – được phép khác màn cốt truyện
const PLACE_KEYS := ["arena_center", "arena_min", "arena_max", "front_dir", "wave_ring_max_radius",
		"arena_radius", "move_radius", "flower_points", "wall_point", "in_arena", "dark_strength",
		"den_radius", "raft_half", "deck_radius", "water_lift", "p2_camera_tilt", "stage_path",
		"model_scale", "hover_height", "hover_distance", "fire_range", "air_fire_patch_radius", "air_side", "warn_clip_radius",
		"fire_fx_scale", "melee_overreach", "meteor_floor_radius", "meteor_radius"]

var passes := 0
var failures: Array[String] = []
var sm: Node
var erm: Node
var arena: Node
var foxy: Node
var bridge: Node
var boss: Node
var _backup := {}
var _fog0 := 0.0


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, label: String) -> void:
	print("  %s  %s" % ["PASS" if ok else "FAIL", label])
	if ok:
		passes += 1
	else:
		failures.append(label)


func steps(n: int) -> void:
	for i in n:
		await physics_frame


func until(cond: Callable, seconds: float) -> bool:
	for i in int(seconds * 60.0):
		if cond.call():
			return true
		await physics_frame
	return cond.call()


func _run() -> void:
	sm = root.get_node("SaveManager")
	erm = root.get_node("EndlessRunManager")
	var cfg: ConfigFile = sm.get("_cfg")
	for sec in ["endless_run", "endless_record"]:
		_backup[sec] = {}
		if cfg.has_section(sec):
			for k in cfg.get_section_keys(sec):
				_backup[sec][k] = cfg.get_value(sec, k)
				sm.set_value(sec, k, null)
	var only := OS.get_cmdline_user_args()
	if only.is_empty() or only.has("decor"):
		t_same_decor()
	if only.is_empty() or only.has("pharaoh"):
		await t_pharaoh()
	if only.is_empty() or only.has("elderroot"):
		await t_elderroot()
	if only.is_empty() or only.has("mire"):
		await t_mire()
	if only.is_empty() or only.has("dragon"):
		await t_dragon()
	if current_scene != null:
		current_scene.free()
	paused = false
	erm.leave_run()
	for sec in _backup:
		if cfg.has_section(sec):
			for k in cfg.get_section_keys(sec):
				sm.set_value(sec, k, null)
		for k in _backup[sec]:
			sm.set_value(sec, k, _backup[sec][k])
	print("KẾT QUẢ: %d PASS, %d FAIL" % [passes, failures.size()])
	for f in failures:
		print("  - ", f)
	quit(0 if failures.is_empty() else 1)


## Vào trận Boss `kind` của Giai đoạn `st` từ quầy, đúng đường người chơi đi ("Ra sân!").
func _enter(kind: StringName, st: int) -> bool:
	erm.start_new_run(11)
	erm.unlocked_weapons.assign([&"Sword", &"Fan", &"Gun", &"Hammer"])
	erm.current_weapon = &"Sword"
	erm.stage = st
	erm.stage_boss = kind
	erm.round_index = 5
	erm.gold = 60
	erm.state = erm.RunState.SHOP
	change_scene_to_file(ARENA)
	for i in 300:
		await process_frame
		if current_scene != null and current_scene.scene_file_path == ARENA and current_scene.is_node_ready():
			break
	arena = current_scene
	foxy = arena.get_node("Player")
	foxy.camera_focus_enabled = false
	await steps(5)
	_fog0 = arena.world_env.environment.fog_density
	check(erm.boss_in_arena(), "%s đánh ngay trong sân" % erm.boss_name())
	check(arena.start_round(), "bấm Ra sân! → vào trận Boss")
	await steps(3)
	bridge = arena.get_node_or_null("EndlessBossBridge")
	boss = bridge.get("boss") if bridge != null else null
	check(current_scene == arena and boss != null and StringName(bridge.get("kind")) == kind, "không đổi scene, cầu nối nhận đúng Boss")
	return boss != null


func _set_node() -> Node3D:
	return arena.get_node_or_null("BossSet") as Node3D


func _flat(p: Vector3) -> float:
	return Vector2(p.x, p.z).length()


## Mọi số của Boss trong sân phải bằng màn cốt truyện (trừ chỗ đặt) – nhóm đổi số ở màn thì ở đây đổi theo.
func _same_as_story(kind: String, node_name: String) -> void:
	var room: Node = (load(STORY_ROOM[kind]) as PackedScene).instantiate()
	var set_node: Node = (load("res://levels/endless/bosses/%s_set.tscn" % kind) as PackedScene).instantiate()
	var a: Node = room.find_child(node_name, true, false)
	var b: Node = set_node.find_child(node_name, true, false)
	var diff := []
	for p in a.get_property_list():
		if p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and p.usage & PROPERTY_USAGE_STORAGE and not PLACE_KEYS.has(p.name):
			if a.get(p.name) != b.get(p.name) and not a.get(p.name) is Object:
				diff.append(p.name)
	check(diff.is_empty(), "số của %s trong sân giống màn cốt truyện %s" % [node_name, diff])
	room.free()
	set_node.free()


# --- Pharaoh ------------------------------------------------------------------------------------

func t_pharaoh() -> void:
	print("\n[Pharaoh trong sân]")
	_same_as_story("pharaoh", "PharaohKhafraBoss")
	if not await _enter(&"pharaoh", 2):
		return
	var k := Rules.boss_hp_scale(&"pharaoh") * Rules.boss_hp_mult(2)
	check(is_equal_approx(float(boss.stage1_max_hp), 500.0 * k) and is_equal_approx(float(boss.stage2_max_hp), 750.0 * k), "máu 2 giai đoạn theo hệ số Vô Tận")
	var pillars := get_nodes_in_group("solar_cover_pillar")
	check(pillars.size() == 4, "4 cột che")
	var ctrl: Node = _set_node().find_child("PyramidBossRoomController", true, false)
	check(await until(func() -> bool: return ctrl.fight_active, 7.0), "Pharaoh trồi lên và vào trận trong 7 giây")
	check(not foxy.cinematic_lock, "vào trận thì Foxy điều khiển được")
	check(pillars.all(func(p: Node3D) -> bool: return absf(p.global_position.y) < 0.05 and _flat(p.global_position) + 1.9 < 18.0 - 1.4),
		"4 cột đã trồi hết, còn chỗ đứng giữa cột và rìa sân")
	check(_flat(boss.global_position) < 15.0 and boss.visible and absf(boss.global_position.y) < 0.6, "Pharaoh đứng trong sân")
	check(await until(func() -> bool: return not _set_node().find_child("BossSarcophagus", true, false).visible, 4.0), "quan tài chìm xuống, trả lại mặt sân phẳng")
	var hud := arena.get_node("HUD/GameHud")
	var bar: Array = hud.find_children("*", "", true, false).filter(func(n: Node) -> bool: return "boss_title" in n)
	check(bar.size() == 1 and String(bar[0].boss_title).contains("KHAFRA") and bar[0].is_visible_in_tree(), "thanh máu Boss hiện tên Pharaoh")

	# Quang Pháo 360°: đứng trống thì trúng, nấp sau cột thì không
	var h: Node = foxy.health_node
	boss.stage2_max_hp = 750.0
	boss.boss_stage = 2
	for cover: bool in [false, true]:
		h.heal_full()
		h.set("_invuln", 0.0)
		h.set("_quiet_immune", 0.0)
		boss._supernova_cd_timer = 0.0
		boss.trigger_solar_supernova()
		boss._supernova_timer = 0.4
		await steps(3)
		var bars: Control = arena.find_child("OvertimePanel", true, false)
		var count: Control = hud.get_node("%Counter")
		check(count.is_visible_in_tree() and (bars.modulate.a < 0.01 or not bars.get_global_rect().intersects(count.get_global_rect())), "đếm ngược Quang Pháo không bị thanh thời gian đè")
		var at: Vector3 = pillars[0].global_position
		at += at.normalized() * 2.4 if cover else Vector3(9.0, 0, 0)
		var before: int = h.hp
		await until(func() -> bool:
			foxy.global_position = Vector3(at.x, 0.1, at.z)
			foxy.velocity = Vector3.ZERO
			return not boss.is_supernova_active(), 5.0)
		check((h.hp == before) if cover else (h.hp < before), "Quang Pháo: %s (%d → %d)" % ["nấp sau cột thì không sao" if cover else "đứng trống thì trúng", before, h.hp])
		check(_flat(foxy.global_position) < 17.8, "chỗ đứng đó nằm trong sân")
	await _only_pillars_are_safe(pillars, h)
	boss.boss_stage = 1

	var texts := []
	for t: String in ["Pharaoh Khafra bật Khiên Cát & triệu hồi lính hộ vệ! Phá 3 Trụ Hồi Máu!", "Thần Mặt Trời bật Khiên Nắng Chói! Đánh bật Cầu Cát vào Boss!"]:
		texts.append(String(load("res://ui/hud/hud_host.gd").classify_notice(t)[1]))
	check(texts.all(func(t: String) -> bool: return t != "" and not t.contains("QUẠT")), "thông báo khiên không đòi Quạt %s" % [texts])

	# Trụ Hồi Máu + cầu hồi máu + đòn nổ: đều trong sân
	h.set("_invuln", 99999.0)
	boss._spawn_healing_pillars()
	var heal := boss._active_pillars as Array
	check(heal.size() == 3 and heal.all(func(p: Node3D) -> bool: return _flat(p.global_position) < 16.6), "3 Trụ Hồi Máu nằm trong sân")
	check(heal.all(func(p: Node3D) -> bool: return pillars.all(func(q: Node3D) -> bool: return p.global_position.distance_to(q.global_position) > 3.0)), "Trụ Hồi Máu không dính vào cột che")
	var far := 0.0
	for i in 40:
		var o: Node3D = ctrl._spawn_arena_heal_orb()
		far = maxf(far, _flat(o.global_position))
		ctrl._clear_active_heals()
	check(far < 16.5, "cầu hồi máu rơi trong sân (xa nhất %.1f m)" % far)
	boss.global_position = Vector3(40, 0.1, 0)
	await steps(3)
	check(_flat(boss.global_position) < 18.0, "Pharaoh không ra khỏi sân")

	# Hết máu giữa trận: hộp Hồi sinh, đánh tiếp với đúng Boss đó
	h.set("_invuln", 0.0)
	h.set("_quiet_immune", 0.0)
	h.damage(99999, foxy.global_position + Vector3.FORWARD)
	await steps(4)
	check(erm.state == erm.RunState.REVIVE_PROMPT and current_scene == arena, "hết máu → hộp Hồi sinh ngay trong sân")
	check(erm.revive() and erm.state == erm.RunState.BOSS_COMBAT and is_instance_valid(boss), "hồi sinh, đánh tiếp")
	paused = false
	h.heal_full()
	await steps(2)
	h.set("_invuln", 99999.0)
	await _finish_and_go_on(&"pharaoh", 2)
	await t_preload()


## Chọn vũ khí xong là cảnh Boss được nạp sẵn → bấm "Ra sân!" không phải chờ đọc đĩa.
## Mỗi Boss làm biến đổi sân theo cách riêng, ít vật thôi; vùng đánh chỉ có thứ dẹt sát sàn.
func t_same_decor() -> void:
	print("\n[Điểm nhấn từng sân Boss]")
	var tex := {}
	for kind in ["pharaoh", "elderroot", "mire", "dragon"]:
		var s: Node3D = (load("res://levels/endless/bosses/%s_set.tscn" % kind) as PackedScene).instantiate()
		var n := 0
		var blocking := 0
		for d: Dictionary in s.decor:
			var tpl := (d["scene"] as PackedScene).instantiate()
			var h := 0.0
			for m: MeshInstance3D in tpl.find_children("*", "MeshInstance3D", true, false):
				h = maxf(h, m.get_aabb().size.y)
			tpl.free()
			for t: Transform3D in d["at"]:
				n += 1
				if Vector2(t.origin.x, t.origin.z).length() < 18.0 and h * t.basis.get_scale().y > 0.2:
					blocking += 1
		check(blocking == 0, "%s: không vật trang trí nào đứng trong vùng đánh (%d)" % [kind, blocking])
		check(n >= 4 and n <= 24, "%s: chỉ vài điểm nhấn (%d vật)" % [kind, n])
		var over := s.get_node_or_null("Overgrowth") as MeshInstance3D
		check(over != null and s.look().has("river") and not s.motes.is_empty(),
			"%s: có lớp phủ mép sàn, màu sông riêng, hạt bay" % kind)
		tex[(over.material_override as ShaderMaterial).get_shader_parameter("tex")] = true
		check(over.position.y < 0.03 and over.material_override.render_priority < 0, "%s: lớp phủ nằm dưới vòng báo đòn" % kind)
		s.free()
	check(tex.size() == 4, "bốn sân bốn chất liệu khác nhau")


func t_preload() -> void:
	print("\n[Nạp trước cảnh Boss]")
	var Set: GDScript = load("res://entities/endless/endless_boss_set.gd")
	check(Set.preload_set(&"golem") == null, "Boss không có cảnh riêng: bỏ qua")
	erm.start_new_run(4)
	arena = null
	change_scene_to_file(ARENA)
	await steps(30)
	erm.weapon_choices.assign([&"Fan"])
	var m: Control = current_scene.open_state_ui()
	await steps(5)
	var path := "res://levels/endless/bosses/pharaoh_set.tscn"
	erm.choose_weapon(&"Fan")
	m.emit_signal("weapon_chosen", &"Fan")
	await steps(5)
	check(erm.boss_kind() == &"pharaoh" and (current_scene._boss_scene != null or ResourceLoader.has_cached(path)), "chọn Quạt → cảnh Pharaoh nạp sẵn")


## Quang Pháo: CHỈ sau 4 cột mới an toàn. Tảng đá của Búa, Trụ Hồi Máu, Cầu Cát đứng giữa đường không được tạo chỗ nấp
## (cả phần nhìn thấy lẫn sát thương), cũng không được làm hỏng chỗ nấp sau cột.
func _only_pillars_are_safe(pillars: Array, h: Node) -> void:
	var junk: Array[Node3D] = []
	var rock: Node3D = load("res://entities/bosses/mountain/dragon_rock_wall.gd").new()
	var orb: Node3D = load("res://entities/enemies/desert/solar_sand_orb.gd").new()
	var heal: Node3D = load("res://entities/objects/desert/tomb_healing_pillar.tscn").instantiate()
	var before_pillar: Node3D = load("res://entities/bosses/mountain/dragon_rock_wall.gd").new()
	for x: Array in [[rock, Vector3(6, 0, 0)], [orb, Vector3(0, 1.35, 6)], [heal, Vector3(-6, 0, 0)], [before_pillar, Vector3(4.5, 0, 4.5)]]:
		arena.add_child(x[0])
		x[0].global_position = x[1]
		junk.append(x[0])
	await steps(30)
	boss._supernova_cd_timer = 0.0
	boss.trigger_solar_supernova()
	boss._supernova_timer = 60.0
	await steps(2)
	var vis: Dictionary = boss._supernova_vis
	var fake := []
	var wrong := []
	for i in 180:
		var ang := TAU * i / 180.0
		var dir := Vector3(sin(ang), 0, cos(ang))
		var k := int(round(float(vis.ray_count) * i / 180.0)) % int(vis.ray_count)
		var looks_safe: bool = float(vis.dists[k]) < 16.0
		var behind: bool = pillars.any(func(p: Node3D) -> bool:
			return dir.angle_to(Vector3(p.global_position.x, 0, p.global_position.z).normalized()) < 0.09)
		if looks_safe and not pillars.any(func(p: Node3D) -> bool: return dir.angle_to(Vector3(p.global_position.x, 0, p.global_position.z).normalized()) < 0.2):
			fake.append(i * 2)
		foxy.global_position = dir * 16.6 + Vector3(0, 0.1, 0)
		if boss._is_player_covered_by_pillar() != looks_safe or (behind and not looks_safe):
			wrong.append(i * 2)
	check(fake.is_empty(), "không có vệt an toàn nào ngoài 4 cột (góc %s)" % [fake])
	check(wrong.is_empty(), "chỗ trông an toàn = chỗ thật sự an toàn, mọi góc (sai ở %s)" % [wrong])
	for n in junk:
		if is_instance_valid(n):
			n.free()
	# đang bất tử thoáng qua (vừa lướt / vừa trúng đòn) lúc bắt đầu nổ: hết bất tử mà vẫn đứng trống thì vẫn trúng
	h.heal_full()
	h.set("_invuln", 0.5)
	h.set("_quiet_immune", 0.0)
	var hp0: int = h.hp
	boss._supernova_timer = 0.02
	await until(func() -> bool:
		foxy.global_position = Vector3(9.0, 0.1, 0.0)
		return not boss.is_supernova_active(), 5.0)
	check(h.hp < hp0, "bất tử nửa giây lúc nổ không miễn được cả đợt (%d → %d)" % [hp0, h.hp])
	h.heal_full()


# --- Elderroot ----------------------------------------------------------------------------------

func t_elderroot() -> void:
	print("\n[Elderroot trong sân]")
	_same_as_story("elderroot", "Elderroot")
	if not await _enter(&"elderroot", 2):
		return
	check(is_equal_approx(float(boss.max_hp), 900.0 * Rules.boss_hp_scale(&"elderroot") * Rules.boss_hp_mult(2)), "máu theo hệ số Vô Tận")
	check(await until(func() -> bool: return boss.state == boss.State.CHASE, 4.5), "Elderroot trồi lên và vào trận trong 4,5 giây")
	check(not foxy.cinematic_lock and foxy.camera_pivot.get_node("Camera3D").current, "Foxy điều khiển được, camera chơi như thường")
	var hud := arena.get_node("HUD/GameHud")
	var bar: Array = hud.find_children("*", "", true, false).filter(func(n: Node) -> bool: return "boss_title" in n)
	check(bar.size() == 1 and String(bar[0].boss_title).contains("Elderroot") and bar[0].is_visible_in_tree(), "thanh máu Boss hiện tên Elderroot")
	var rim := _set_node().find_children("*", "MultiMeshInstance3D", false, false)
	check(rim.size() >= 2 and rim.all(func(r: Node3D) -> bool: return r.visible and absf(r.position.y) < 0.01), "trang trí quanh rìa đã trồi lên đúng chỗ (%d nhóm)" % rim.size())
	var h: Node = foxy.health_node
	h.set("_invuln", 99999.0)
	# rễ trồi chạy tới sát rìa sân, không tràn lên khán đài
	foxy.global_position = Vector3(12, 0.1, 9)
	boss.global_position = Vector3(0, 0, -5)
	boss.set_physics_process(false)
	boss.cast_roots(3)
	boss._add_bulge_lane(Vector3(0, 0, -10), Vector3(1, 0, 0), minf(boss.erupt_length, boss._to_rim(Vector3(0, 0, -10), Vector3(1, 0, 0))))
	var ends: Array = boss._lanes.map(func(L: Dictionary) -> float: return _flat(L.origin + L.dir * L.len))
	check(ends.size() == 4 and ends.all(func(r: float) -> bool: return r > 16.5 and r < 17.6), "rễ trồi dừng ở mép sân %s" % [ends])
	boss._clear_lanes()
	boss.set_physics_process(true)
	# hết nửa máu → pha 2 ở mép Bắc, vẫn trong sân
	boss.take_hit(boss.hp * 0.6, Vector3.FORWARD)
	var cut := [false]
	check(await until(func() -> bool:
		cut[0] = cut[0] or foxy.cinematic_lock or not foxy.camera_pivot.get_node("Camera3D").current
		return boss.state == boss.State.PLANT, 2.5), "nửa máu → pha 2 cắm rễ ở mép Bắc trong 2,5 giây")
	check(not cut[0], "chuyển pha không khóa Foxy, không cắt camera")
	check(_flat(boss.global_position) < 15.0 and not foxy.cinematic_lock, "Boss đứng trong sân, Foxy điều khiển được")
	h.set("_invuln", 0.0)
	h.set("_quiet_immune", 0.0)
	h.damage(99999, foxy.global_position + Vector3.FORWARD)
	await steps(4)
	check(erm.state == erm.RunState.REVIVE_PROMPT and erm.revive() and is_instance_valid(boss), "hết máu giữa pha 2 → hồi sinh, đánh tiếp")
	paused = false
	h.heal_full()
	await steps(2)
	h.set("_invuln", 99999.0)
	# đòn cuối: chết ngay, không cảnh kết liễu
	foxy.switch_weapon(&"Gun")
	await steps(2)
	boss.take_hit(99999.0, Vector3.FORWARD)
	check(boss.is_dead(), "đòn cuối hạ luôn, không cảnh kết liễu")
	cut[0] = false
	check(await until(func() -> bool:
		if erm.stage == 2:
			cut[0] = cut[0] or foxy.cinematic_lock or not foxy.camera_pivot.get_node("Camera3D").current
		return erm.stage == 3, 4.0), "→ Giai đoạn 3 trong 4 giây")
	check(not cut[0], "lúc Boss gục không khóa Foxy, không cắt camera")
	await steps(5)
	check(foxy.camera_pivot.get_node("Camera3D").current and not foxy.cinematic_lock and is_equal_approx(Engine.time_scale, 1.0), "trả lại camera, điều khiển, tốc độ game")
	check(String(foxy.current_weapon) == "Gun", "vẫn cầm vũ khí đang chơi (%s)" % foxy.current_weapon)
	check(arena.find_children("FinisherCamera", "", true, false).is_empty() and arena.find_children("BossCineCamera", "", true, false).is_empty(), "không sót camera cảnh")
	await _after_boss(3)


# --- Vua Đầm Lầy --------------------------------------------------------------------------------

func t_mire() -> void:
	print("\n[Vua Đầm Lầy trong sân]")
	_same_as_story("mire", "MireSovereign")
	if not await _enter(&"mire", 2):
		return
	check(is_equal_approx(float(boss.max_hp), 1500.0 * Rules.boss_hp_scale(&"mire") * Rules.boss_hp_mult(2)), "máu theo hệ số Vô Tận")
	check(await until(func() -> bool: return boss.state == boss.State.CHASE, 4.5), "Vua Đầm Lầy trồi lên và vào trận trong 4,5 giây")
	check(not foxy.cinematic_lock and foxy.camera_pivot.get_node("Camera3D").current, "Foxy điều khiển được, camera chơi như thường")
	check(arena.find_children("Shield*", "StaticBody3D", true, false).all(func(b: Node3D) -> bool: return b.get_child(0).disabled), "pha 1 giữa sân trống, chưa có khiên")
	var h: Node = foxy.health_node
	h.set("_invuln", 99999.0)
	# nửa máu lúc Foxy đứng ngoài rìa: nước dâng, Foxy được đưa vào đảo, không khóa, không cắt camera
	foxy.global_position = Vector3(16, 0.1, 5)
	boss.take_hit(boss.hp * 0.6, Vector3.FORWARD)
	var cut := [false]
	check(await until(func() -> bool:
		cut[0] = cut[0] or foxy.cinematic_lock or not foxy.camera_pivot.get_node("Camera3D").current
		return boss.state == boss.State.SWIM, 4.0), "nửa máu → pha 2 trong 4 giây")
	check(not cut[0], "chuyển pha không khóa Foxy, không cắt camera")
	await steps(30)
	var R: float = boss.deck_radius
	check(_flat(foxy.global_position) < R and foxy.global_position.y > -0.3, "Foxy ở trên đảo (cách tâm %.1f / %.1f m)" % [_flat(foxy.global_position), R])
	check(_flat(boss.global_position) > R + 1.0 and _flat(boss.global_position) < 17.0 and boss.global_position.y < -0.5, "Boss bơi ngoài đảo, trong sân")
	foxy.global_position = Vector3(0, 0.1, 15)
	await steps(3)
	check(_flat(foxy.global_position) < R, "không lội ra nước được")
	check(is_equal_approx(boss.swim_dist, R + Rules.balance.mire_swim_dist - 9.0), "khoảng bơi sát mép theo file cân bằng")
	# trèo lên đảo đánh rồi lặn lại
	foxy.global_position = Vector3(0, 0.1, 3)
	boss._chase_t = 999.0
	check(await until(func() -> bool: return boss.state == boss.State.DECK, 6.0), "trèo lên đảo")
	check(_flat(boss.global_position) < R and absf(boss.global_position.y) < 0.4, "đứng trên đảo, không lún (y %.2f)" % boss.global_position.y)
	var far := [0.0]
	boss._deck_t = -3.0
	await until(func() -> bool:
		if boss.state in [boss.State.DECK, boss.State.LUNGE]:
			far[0] = maxf(far[0], _flat(boss.global_position))
		return boss.state == boss.State.SWIM, 40.0)      # 9 giây trên đảo không tính lúc lao cắn → thường 17–22 giây
	check(boss.state == boss.State.SWIM and far[0] < R + 0.3, "đánh trên đảo rồi lặn lại, không bước ra nước (xa nhất %.1f m, state %d)" % [far[0], boss.state])
	h.set("_invuln", 0.0)
	h.set("_quiet_immune", 0.0)
	h.damage(99999, foxy.global_position + Vector3.FORWARD)
	await steps(4)
	check(erm.state == erm.RunState.REVIVE_PROMPT and erm.revive() and is_instance_valid(boss), "hết máu giữa pha 2 → hồi sinh, đánh tiếp")
	paused = false
	h.heal_full()
	await steps(2)
	h.set("_invuln", 99999.0)
	boss.take_hit(99999.0, Vector3.FORWARD)
	check(boss.is_dead() and await until(func() -> bool: return erm.stage == 3, 4.0), "đòn cuối hạ luôn → Giai đoạn 3 trong 4 giây")
	await steps(5)
	check(not foxy.cinematic_lock and is_equal_approx(foxy.gun_range_mult, 1.0) and is_equal_approx(foxy.get_camera_tilt(), 0.0), "trả lại điều khiển, tầm Súng, góc camera")
	await _after_boss(3)
	foxy.global_position = Vector3(16, 0.1, 0)
	await steps(5)
	check(_flat(foxy.global_position) > 14.0, "nước rút, đi lại khắp sân được")


# --- Hỏa Long ------------------------------------------------------------------------------------

func t_dragon() -> void:
	print("\n[Hỏa Long trong sân]")
	_same_as_story("dragon", "RedDragon")
	var aim0 := 0.0
	if not await _enter(&"dragon", 2):
		return
	aim0 = _set_node()._aim_radius
	check(is_equal_approx(float(boss.phase1_hp), 1000.0 * Rules.boss_hp_scale(&"dragon") * Rules.boss_hp_mult(2)), "máu theo hệ số Vô Tận")
	check(await until(func() -> bool: return boss.stage == boss.Stage.P1, 5.5), "Hỏa Long bay vào, đáp xuống, vào trận trong 5,5 giây")
	check(not foxy.cinematic_lock and foxy.camera_pivot.get_node("Camera3D").current, "Foxy điều khiển được, camera chơi như thường")
	check(arena.find_children("BossCam", "", true, false).is_empty() and arena.find_children("Crosshair", "", true, false).is_empty() and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED, "không camera riêng, không tâm ngắm, không khóa chuột")
	check(absf(boss.altitude()) < 0.1 and _flat(boss.global_position) < 13.0, "rồng đứng trên sàn, trong sân")
	var h: Node = foxy.health_node
	h.set("_invuln", 99999.0)
	# mở màn: phun lửa, đá trồi trong sân cho nấp, không cắt cảnh
	foxy.global_position = Vector3(0, 0.1, 6)
	check(await until(func() -> bool: return boss.act == boss.Act.FIRE, 3.0) and not foxy.cinematic_lock and foxy.camera_pivot.get_node("Camera3D").current, "mở màn phun lửa, không cắt cảnh dạy dựng đá")
	check(await until(func() -> bool: return get_nodes_in_group("dragon_rock").size() > 0, 1.0) and get_nodes_in_group("dragon_rock").all(func(q: Node3D) -> bool: return _flat(q.global_position) < 17.5), "đá trồi trong sân cho nấp lửa")
	# mọi đòn dưới đất: rồng không ra khỏi sân
	var ground := [0.0]
	for step: StringName in [&"lunge", &"slam", &"tail", &"fire", &"meteor"]:
		foxy.global_position = Vector3(0, 0.1, 15)
		boss._cancel_attack_fx()
		boss._steps.assign([step, &"pant"] as Array[StringName])
		boss._start_idle(0.0)
		await steps(3)
		check(await until(func() -> bool:
			ground[0] = maxf(ground[0], _flat(boss.global_position))
			if is_instance_valid(boss._rain):
				for w: Dictionary in boss._rain._live:
					for q: Vector3 in w["pts"]:
						ground[0] = maxf(ground[0], _flat(q) if _flat(q) > 17.0 else 0.0)
			return boss.act == boss.Act.PANT, 16.0), "ra đòn %s xong thì thở dốc" % step)
	check(ground[0] <= 15.1, "đánh dưới đất vẫn trong sân (xa nhất %.1f m), thiên thạch rơi trong sân" % ground[0])
	# hết pha 1 → bay
	foxy.global_position = Vector3(0, 0.1, 6)
	boss._apply_damage(99999.0)
	await steps(2)
	check(get_nodes_in_group("boss_heal_orb").size() == 1 and _flat(get_nodes_in_group("boss_heal_orb")[0].global_position) < 15.0, "rơi bình máu trong sân")
	var far := [0.0]
	var south := [-99.0]
	check(await until(func() -> bool: return boss.act == boss.Act.HOVER, 6.0), "pha 2: khuỵu một nhịp rồi cất cánh")
	check(arena.view.visible and boss.altitude() > 3.0, "đang bay (cao %.1f m)" % boss.altitude())
	await until(func() -> bool:
		far[0] = maxf(far[0], _flat(boss.global_position))
		if boss.act == boss.Act.HOVER:
			south[0] = maxf(south[0], boss.global_position.z - foxy.global_position.z)
		return boss.act == boss.Act.DIVE and boss._sub == 4 and boss.altitude() < 0.3, 14.0)
	check(boss.act == boss.Act.DIVE and boss.altitude() < 0.3, "táp xong đáp xuống thở cho đánh gần")
	check(await until(func() -> bool:
		far[0] = maxf(far[0], _flat(boss.global_position))
		return boss.act == boss.Act.AIR_FIRE, 14.0), "bay lên phun lửa")
	check(far[0] < 17.8 and south[0] <= 0.0, "bay trong sân (xa nhất %.1f m), luôn ở phía Bắc Foxy" % far[0])
	h.set("_invuln", 0.0)
	h.set("_quiet_immune", 0.0)
	h.damage(99999, foxy.global_position + Vector3.FORWARD)
	await steps(4)
	check(erm.state == erm.RunState.REVIVE_PROMPT and erm.revive() and is_instance_valid(boss), "hết máu lúc rồng bay → hồi sinh, đánh tiếp")
	paused = false
	h.heal_full()
	await steps(2)
	h.set("_invuln", 99999.0)
	boss._apply_damage(99999.0)
	check(await until(func() -> bool: return boss.is_dead(), 2.6) and absf(boss.altitude()) < 0.1, "hết máu lúc bay → rơi xuống gục luôn, không cảnh kết liễu")
	check(await until(func() -> bool: return erm.stage == 3, 4.0), "→ Giai đoạn 3 trong 4 giây")
	await steps(5)
	check(not foxy.cinematic_lock and is_equal_approx(foxy.gun_auto_aim_radius, aim0) and get_nodes_in_group("dragon_rock").filter(func(q: Node) -> bool: return not q._broken).is_empty(), "trả lại điều khiển, tầm ngắm; đá đã vỡ")
	await _after_boss(3)


## Hạ Boss → sang Giai đoạn sau ngay tại sân này: cảnh Boss biến mất, sân về như thường, đánh trận mới được.
func _finish_and_go_on(_kind: StringName, st: int) -> void:
	boss.set("hp", 0.0)
	if boss is ForestEnemy:
		boss.call("_die", Vector3.BACK)
	else:
		boss.call("_die")
	check(await until(func() -> bool: return get_nodes_in_group("solar_cover_pillar").all(func(p: Node3D) -> bool: return not p.visible), 2.3), "cột rút hết xuống sàn trước khi chốt trận")
	check(await until(func() -> bool: return erm.stage == st + 1, 12.0), "hạ Boss → Giai đoạn %d" % (st + 1))
	await _after_boss(st + 1)


## Sân sau trận Boss: sạch cảnh Boss, về tông thường, vào được trận đầu Giai đoạn `st`.
func _after_boss(st: int) -> void:
	check(await until(func() -> bool: return _set_node() == null and arena.get_node_or_null("EndlessBossBridge") == null, 6.0), "cảnh Boss và cầu nối đã gỡ")
	check(current_scene == arena, "vẫn là sân cũ, không đổi scene")
	check(get_nodes_in_group("solar_cover_pillar").is_empty() and get_nodes_in_group("boss").is_empty(), "không còn cột, Boss sót lại")
	check(arena.mode == arena.Mode.WAVE_MODE and not foxy.cinematic_lock, "sân về chế độ thường")
	# đi tiếp: chọn vũ khí / Lõi / Echo mặc định rồi vào trận đầu Giai đoạn sau
	for i in 6:
		if erm.state == erm.RunState.COMBAT_WAVE:
			break
		arena.close_ui()
		arena.advance_with_defaults()
		await steps(10)
	check(erm.state == erm.RunState.COMBAT_WAVE and erm.round_index == 1, "vào được trận %d-1 ngay" % st)
	var env: Environment = arena.world_env.environment
	await steps(90)
	check(env.ambient_light_color.is_equal_approx(arena.current_theme.ambient) and is_equal_approx(env.fog_density, _fog0) and is_equal_approx(arena.sun.light_energy, arena.current_theme.sun_energy)
		and is_equal_approx(foxy.get_camera_zoom(), 1.0), "ánh sáng, sương, camera về như thường")
	check(await until(func() -> bool: return int(arena.director.alive_count()) > 0, 8.0), "quái trận mới ra")
