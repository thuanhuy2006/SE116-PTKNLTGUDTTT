extends SceneTree

## Boss Vô Tận: vũ khí nào cũng đánh được, dù cơ chế ở cốt truyện đòi đúng một vũ khí (12/2026).
## - Pharaoh: Trụ Hồi Máu / Cầu Cát nhận mọi vũ khí kể cả khi đã mở Quạt (Quạt vẫn nhanh hơn), lời nhắc không đòi QUẠT.
## - Elderroot: hoa hạt – vũ khí nào cũng chém đứt nhanh, Súng tự nhắm được hoa.
## - Vua Đầm Lầy: họng há ra là điểm yếu với mọi vũ khí, bơi sát bè (cận chiến với tới), bớt kháng khi ở dưới nước.
## - Hỏa Long: táp xong đuối sức nằm thấp cho cận chiến đánh; thổi gió thì có đá trồi lên để nấp (không cần Búa).
## - Cốt truyện (không trong lượt Vô Tận): giữ nguyên.
## Chạy: godot --headless --fixed-fps 60 --path . --script res://tests/endless_boss_any_weapon_autotest.gd [-- small|pharaoh|mire|dragon|final|ult]

const Rules := preload("res://data/endless/endless_rules.gd")
const WEAPONS: Array[StringName] = [&"Sword", &"Fan", &"Gun", &"Hammer"]
const SWAMP := "res://levels/swamp/swamp_boss.tscn"
const ARENA := "res://levels/endless/endless_arena.tscn"
const MOUNTAIN := "res://levels/mountain/mountain_boss.tscn"

var passes := 0
var failures: Array[String] = []
var sm: Node
var erm: Node
var foxy
var boss
var bridge
var _held := {}
var _tick := 0
var _backup := {}


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
	else:
		failures.append(label)
	print("  PASS  " if ok else "  FAIL  ", label)


func steps(n: int) -> void:
	for i in n:
		await physics_frame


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
	if only.is_empty() or only.has("small"):
		await t_pillar_and_orb()
		await t_flower()
	if only.is_empty() or only.has("pharaoh"):
		await t_pharaoh()
	if only.is_empty() or only.has("mire"):
		await t_mire()
	if only.is_empty() or only.has("dragon"):
		await t_dragon()
	if only.is_empty() or only.has("final"):
		await t_dragon_final()
	if only.is_empty() or only.has("ult"):
		await t_dragon_ult()
	_release()
	Engine.time_scale = 1.0
	paused = false
	if current_scene != null:
		current_scene.free()
	erm.leave_run()
	for sec in _backup:
		if cfg.has_section(sec):
			for k in cfg.get_section_keys(sec):
				sm.set_value(sec, k, null)
		for k in _backup[sec]:
			sm.set_value(sec, k, _backup[sec][k])
	print("\nKẾT QUẢ: %d PASS, %d FAIL" % [passes, failures.size()])
	quit(1 if not failures.is_empty() else 0)


func _new_run(stage_boss: StringName) -> void:
	erm.start_new_run(11)
	erm.stage = 6
	erm.unlocked_weapons.assign(WEAPONS)
	for w in WEAPONS:
		erm.weapon_talents[w] = 0
		erm.weapon_items[w] = []
	erm.current_weapon = &"Sword"
	erm.stage_boss = stage_boss
	erm.round_index = 5
	erm.state = erm.RunState.BOSS_COMBAT


## Người chơi giả đứng trong group "player" cầm `weapon` (Trụ / Cầu Cát / hoa hỏi vũ khí đang cầm)
class FakePlayer extends Node3D:
	var current_weapon: StringName = &"Sword"


func t_pillar_and_orb() -> void:
	print("\n[Pharaoh – Trụ Hồi Máu, Cầu Cát]")
	var hooks := load("res://data/endless/endless_hooks.gd")
	var host := Node3D.new()
	root.add_child(host)
	var fp := FakePlayer.new()
	fp.add_to_group("player")
	host.add_child(fp)
	for endless in [true, false]:
		if endless:
			_new_run(&"pharaoh")
		else:
			erm.leave_run()
		for w in WEAPONS:
			fp.current_weapon = w
			var pillar = load("res://entities/objects/desert/tomb_healing_pillar.tscn").instantiate()
			host.add_child(pillar)
			pillar.set_attackable(true)
			await steps(2)
			var before: int = pillar.get_wind_hits_left()
			pillar.on_tail_hit(Vector3(0, 0, 3), false)
			var lost: int = before - pillar.get_wind_hits_left()
			var orb = load("res://entities/enemies/desert/solar_sand_orb.gd").new()
			orb.target_boss = host
			host.add_child(orb)
			orb.on_tail_hit(Vector3(0, 0, 3), false)
			if endless:
				check(lost == 1, "%s: đánh Trụ mất %d nấc" % [w, lost])
				check(bool(orb.reflected), "%s: đánh bật được Cầu Cát" % w)
			else:
				check((lost > 0) == (w == &"Fan") and bool(orb.reflected) == (w == &"Fan"), "cốt truyện: %s %s" % [w, "phá được" if w == &"Fan" else "không phá được (chỉ Quạt)"])
			pillar.free()
			orb.free()
		var prompt: String = hooks.boss_prompt("Dùng QUẠT thổi tan 3 Trụ Hồi Máu")
		check(prompt.contains("QUẠT") != endless, "lời nhắc %s: \"%s\"" % ["Vô Tận" if endless else "cốt truyện", prompt])
	host.free()


func t_flower() -> void:
	print("\n[Elderroot – hoa hạt]")
	var host := Node3D.new()
	root.add_child(host)
	var fp := FakePlayer.new()
	fp.add_to_group("player")
	host.add_child(fp)
	for endless in [true, false]:
		if endless:
			_new_run(&"elderroot")
		else:
			erm.leave_run()
		for w in WEAPONS:
			fp.current_weapon = w
			var f := BossSeedFlower.new()
			f.hits = 6
			host.add_child(f)
			f.on_tail_hit(Vector3.ZERO, false)
			check(6 - f._hp == 1, "%s: %s mỗi nhát %d" % ["Vô Tận" if endless else "cốt truyện", w, 6 - f._hp])
			if w == &"Gun":
				check(f.is_in_group("gun_target") == endless, "Súng %s tự nhắm hoa" % ("được" if endless else "không"))
				if endless:
					check(f.is_aimable(), "hoa đang nở thì nhắm được")
					f.closed = true
					check(not f.is_aimable(), "hoa khép nụ thì thôi nhắm")
			f.free()
	host.free()


# --- vào trận thật ------------------------------------------------------------------------------

func _enter(kind: StringName, path: String) -> bool:
	if current_scene != null:
		current_scene.free()
	_new_run(kind)
	if path == ARENA:
		erm.state = erm.RunState.SHOP
	change_scene_to_file(path)
	for i in 900:
		await process_frame
		if current_scene != null and current_scene.scene_file_path == path and current_scene.is_node_ready():
			break
	await steps(8)
	if path == ARENA:
		current_scene.start_round()
		await steps(400)      # cảnh Boss trồi lên + Boss vào trận
	bridge = current_scene.get_node_or_null("EndlessBossBridge")
	if bridge == null:
		bridge = load("res://entities/endless/endless_boss_bridge.gd").attach(current_scene)
	boss = bridge.boss
	foxy = current_scene.get_node("Player")
	foxy.touch_mode = true
	check(boss != null and foxy != null, "vào trận %s" % kind)
	return boss != null


func _calm() -> void:
	foxy.health_node.hp = foxy.health_node.max_hp
	foxy.health_node.immune = true
	foxy.set_passive(0)
	foxy.ultimate_charge = 0.0
	bridge._stop_minions()


func _hold(a: String, on: bool, st: float = 1.0) -> void:
	if on:
		Input.action_press(a, st)
	elif _held.get(a, false):
		Input.action_release(a)
	_held[a] = on


func _release() -> void:
	for a in _held.keys():
		_hold(a, false)


func _move(d: Vector3) -> void:
	_hold("right", d.x > 0.15, absf(d.x))
	_hold("left", d.x < -0.15, absf(d.x))
	_hold("down", d.z > 0.15, absf(d.z))
	_hold("up", d.z < -0.15, absf(d.z))


## Đi tới mục tiêu gần nhất và chỉ đánh thường (không E, không R).
func _fight(targets: Array) -> void:
	_tick += 1
	_calm()
	var best: Node3D = null
	var bd := INF
	for t in targets:
		var v: Vector3 = t.global_position - foxy.global_position
		var d := Vector2(v.x, v.z).length() - float(t.call("body_radius") if t.has_method("body_radius") else 0.6)
		if v.y > 4.5:
			d += 8.0
		if d < bd:
			bd = d
			best = t
	if best == null or bool(foxy.cinematic_lock):
		_release()
		return
	var dir: Vector3 = best.global_position - foxy.global_position
	dir.y = 0.0
	dir = dir.normalized()
	var reach := 8.0 if foxy.current_weapon == &"Gun" else 1.4
	_move(dir if bd > reach or foxy.current_weapon != &"Gun" or _tick % 30 < 4 else Vector3.ZERO)   # cận chiến: giữ hướng về mục tiêu khi chém
	_hold("attack", bd < reach + 1.5 and _tick % 10 < 5)


## Đánh thường `secs` giây, giữ máu Boss ở `keep`; trả về số lần Boss mất máu.
func _plain_hits(secs: float, keep: float, targets: Callable, each: Callable = Callable()) -> int:
	var n := 0
	for i in int(secs * Engine.physics_ticks_per_second):
		boss.hp = keep
		await physics_frame
		if each.is_valid():
			each.call()
		_fight(targets.call())
		if boss.hp < keep - 0.01:
			n += 1
	_release()
	return n


## Đánh thật (đòn thường) vào Trụ Hồi Máu và Cầu Cát trong phòng Pharaoh
func t_pharaoh() -> void:
	print("\n[Pharaoh – đánh thật]")
	if not await _enter(&"pharaoh", ARENA):
		return
	boss.set_physics_process(false)
	# đúng lúc cần phá Trụ: Boss đứng ngay cạnh và đang có khiên → tự ngắm phải bỏ qua Boss
	boss._shield_active = true
	boss.global_position = Vector3(10.0, 0.1, 0.0)      # đứng tránh ra khỏi đường đi tới Trụ / Cầu Cát
	for w in WEAPONS:
		foxy.switch_weapon(w)
		foxy.global_position = Vector3(boss.arena_center.x, 0.2, 6.0)
		var pillar: Node3D = load("res://entities/objects/desert/tomb_healing_pillar.tscn").instantiate()
		pillar.wind_hits_required = boss.s1_pillar_wind_hits
		current_scene.add_child(pillar)
		pillar.global_position = Vector3(boss.arena_center.x, 0.0, 0.0)
		pillar.set_attackable(true)
		var t := 0
		while t < 900 and is_instance_valid(pillar) and not pillar.is_dispersed:
			await physics_frame
			t += 1
			_fight([pillar])
		_release()
		check(not is_instance_valid(pillar) or pillar.is_dispersed, "%s: đánh thường phá được Trụ (%.1f s)" % [w, t / 60.0])
		if is_instance_valid(pillar):
			pillar.queue_free()
		await steps(40)
		# hoa hạt của Elderroot, dựng ở chỗ trống này cho gọn
		foxy.global_position = Vector3(boss.arena_center.x, 0.2, 6.0)
		var flower := BossSeedFlower.new()
		flower.hits = 6
		current_scene.add_child(flower)
		flower.global_position = Vector3(boss.arena_center.x, 0.0, 0.0)
		t = 0
		while t < 720 and is_instance_valid(flower) and not flower.dead:
			await physics_frame
			t += 1
			_fight([flower])
		_release()
		check(not is_instance_valid(flower) or flower.dead, "%s: đánh thường chém đứt hoa hạt (%.1f s)" % [w, t / 60.0])
		if is_instance_valid(flower):
			flower.queue_free()
		await steps(10)
		var orb = load("res://entities/enemies/desert/solar_sand_orb.gd").new()
		orb.target_boss = boss
		current_scene.add_child(orb)
		orb.global_position = foxy.global_position + Vector3(0, 1.25, -6.0)
		var done := false
		for i in 300:
			await physics_frame
			if not is_instance_valid(orb):
				break
			if orb.reflected:
				done = true
				orb.queue_free()
				break
			_fight([orb])
		_release()
		check(done, "%s: đánh thường bật được Cầu Cát" % w)
		if is_instance_valid(orb):
			orb.queue_free()
		await steps(10)


	# Súng: Boss có khiên đứng gần hơn Trụ, Foxy nhìn hướng khác → vẫn phải ngắm Trụ
	foxy.switch_weapon(&"Gun")
	var far: Node3D = load("res://entities/objects/desert/tomb_healing_pillar.tscn").instantiate()
	current_scene.add_child(far)
	far.set_attackable(true)
	foxy.global_position = Vector3(boss.global_position.x + 4.0, 0.2, boss.global_position.z)
	far.global_position = Vector3(boss.global_position.x + 4.0, 0.0, boss.global_position.z + 6.0)
	await steps(5)
	foxy.face_direction(Vector3.LEFT, true)
	check(foxy.aim_at_nearest_enemy() == far, "Súng: tự ngắm Trụ, bỏ qua Pharaoh đang có khiên (%s)" % foxy.last_gun_target)
	boss._shield_active = false
	foxy.face_direction(Vector3.LEFT, true)
	check(foxy.aim_at_nearest_enemy() == boss, "hết khiên → ngắm lại Pharaoh")
	far.queue_free()


func t_mire() -> void:
	print("\n[Vua Đầm Lầy]")
	if not await _enter(&"mire", SWAMP):
		return
	var arena: Node3D = current_scene.find_child("BossArena", true, false)
	foxy.global_position = arena.global_position + Vector3(0, 0.5, 8)
	arena.call("_on_enter", foxy)
	for i in 1500:
		await physics_frame
		_calm()
		if i > 60 and not boss.is_invulnerable() and not bool(foxy.cinematic_lock):
			break
	boss.hp = boss.max_hp * boss.phase2_at + 1.0
	boss.take_hit(50.0, Vector3.BACK)
	for i in 1800:
		await physics_frame
		_calm()
		if boss.state == boss.State.SWIM and not bool(foxy.cinematic_lock):
			break
	check(boss.phase == 2 and boss.state == boss.State.SWIM, "sang pha 2 (trên bè)")
	var keep: float = boss.max_hp * boss.phase2_at * 0.9
	# họng há = điểm yếu với mọi vũ khí
	boss.set_physics_process(false)
	for w in WEAPONS:
		foxy.switch_weapon(w)
		boss.state = boss.State.SPIT
		boss._t = 0.5
		boss.hp = keep
		boss.take_hit(10.0, Vector3.BACK)
		var mouth := keep - float(boss.hp)
		boss.state = boss.State.SWIM
		boss.hp = keep
		boss.take_hit(10.0, Vector3.BACK)
		var swim := keep - float(boss.hp)
		check(is_equal_approx(mouth, 10.0 * boss.gland_mult), "%s: họng há nhận ×%.1f" % [w, mouth / 10.0])
		check(swim >= 7.5, "%s: đang bơi nhận ×%.2f (cốt truyện ×0,5)" % [w, swim / 10.0])
	boss.set_physics_process(true)
	# bơi (chưa trèo lên bè) vẫn chém tới
	for w in WEAPONS:
		foxy.switch_weapon(w)
		foxy.global_position = boss._deck_center() + Vector3(0.0, 0.3, -7.5)   # mép bắc bè, trước hàng khiên
		var hits := await _plain_hits(8.0, keep, func() -> Array: return [boss], func() -> void: boss._chase_t = 0.0)
		check(hits >= 3, "%s: đánh thường trúng lúc nó đang bơi (%d lần / 8 s)" % [w, hits])


func t_dragon() -> void:
	print("\n[Hỏa Long]")
	if not await _enter(&"dragon", MOUNTAIN):
		return
	var ctrl: Node = bridge.boss_controller
	foxy.global_position = bridge._minion_center() + Vector3(0, 0.6, 14)
	ctrl.call("_on_trigger", foxy)
	await steps(90)
	_calm()
	# thổi gió: đá trồi lên cho nấp
	boss._start_wind()
	await steps(3)
	var rocks := get_nodes_in_group("dragon_rock")
	check(rocks.size() >= 1, "thổi gió → %d tảng đá trồi lên" % rocks.size())
	if not rocks.is_empty():
		var r: Node3D = rocks[0]
		var away: Vector3 = r.global_position - boss.global_position
		away.y = 0.0
		var need: float = foxy.global_position.distance_to(r.global_position + away.normalized() * 1.6)
		check(need < 8.0, "chỗ nấp gần Foxy (%.1f m)" % need)
		foxy.global_position = r.global_position + away.normalized() * 1.6
		var blown := [false]
		boss.player_blown_off.connect(func(_d) -> void: blown[0] = true)
		for i in 600:
			await physics_frame
			_calm()
			if boss._struck:
				break
		check(boss._struck and not blown[0], "nấp sau đá → không bị thổi bay")
	for r in get_nodes_in_group("dragon_rock"):
		r.shatter()
	# bay: chỉ đánh thường vẫn trúng
	boss._begin_phase2()
	for i in 1500:
		await physics_frame
		_calm()
		if boss.act == boss.Act.HOVER:
			break
	var keep: float = boss.hp_max * 0.95
	for w in WEAPONS:
		foxy.switch_weapon(w)
		boss._next_air_dive = true
		boss._air_cd = 0.0
		boss._set_act(boss.Act.HOVER)
		var hits := await _plain_hits(14.0, keep, func() -> Array: return boss._parts.filter(func(q) -> bool: return q.active))
		check(hits >= (4 if w == &"Hammer" or w == &"Gun" else 8), "%s: đánh thường trúng rồng đang bay (%d lần / 14 s)" % [w, hits])
	boss.hp = keep
	var off: float = boss._parts.map(func(q) -> float: return q.position.length()).max()
	check(off < 0.1, "đánh thường xong: điểm trúng đòn còn trên xương rồng (lệch nhất %.1f m)" % off)
	# tụt xuống 10% giữa cú táp (đang bay thấp): ngã tới sàn là dừng, không lún xuống dưới
	boss._set_stage(boss.Stage.AIR_C)
	boss._next_air_dive = true
	boss._air_cd = 0.0
	boss._set_act(boss.Act.HOVER)
	for i in 900:
		await physics_frame
		_calm()
		if boss.act == boss.Act.DIVE and boss._sub == 2:
			break
	boss.hp = boss.hp_max * 0.12
	boss.take_hit(boss.hp_max * 0.05, Vector3.BACK)
	var bite_lo := 0.0
	for i in 300:
		await physics_frame
		_calm()
		bite_lo = minf(bite_lo, boss._alt)
	check(boss.act == boss.Act.DOWN_WAIT and bite_lo > -1.5, "ngã giữa cú táp → nằm trên sàn (thấp nhất %.1f)" % bite_lo)
	# qua mốc máu đúng lúc rồng đang đáp dưới đất thở: không bay vọt lên rồi đáp lại, không rơi xuyên sàn
	for low in [false, true]:
		boss._set_stage(boss.Stage.AIR_C if low else boss.Stage.AIR_A)
		boss._next_air_dive = true
		boss._air_cd = 0.0
		boss._set_act(boss.Act.HOVER)
		for i in 900:
			await physics_frame
			_calm()
			if boss.act == boss.Act.DIVE and boss._sub == 4 and boss._alt < 0.1:
				break
		boss.hp = boss.hp_max * (0.12 if low else 0.77)
		boss.take_hit(boss.hp_max * 0.05, Vector3.BACK)
		var lo := 0.0
		var hi := 0.0
		for i in 240:
			await physics_frame
			_calm()
			lo = minf(lo, boss._alt)
			hi = maxf(hi, boss._alt)
		check(boss.stage == (boss.Stage.DOWNED if low else boss.Stage.GROUND_B) and lo > -1.0 and hi < 3.0,
			"đang ở dưới đất mà tụt xuống %d%% máu → ở yên trên sàn (độ cao %.1f … %.1f)" % [10 if low else 75, lo, hi])
		for r in get_nodes_in_group("dragon_rock"):
			r.shatter()


## Hỏa Long tự nổ ở 10% máu: đứng sát mất 60% máu tối đa, chạy kịp mất 25%, nấp sau đá không mất. Cốt truyện: sát thì chết,
## chạy kịp còn 1 máu.
func t_dragon_final() -> void:
	print("\n[Hỏa Long – tự nổ]")
	if not await _enter(&"dragon", MOUNTAIN):
		return
	foxy.global_position = bridge._minion_center() + Vector3(0, 0.6, 14)
	bridge.boss_controller.call("_on_trigger", foxy)
	await steps(90)
	_calm()
	var h = foxy.health_node
	var c: Vector3 = boss.arena_center
	# [chỗ rồng đứng, chỗ Foxy so với rồng, cách né, phần máu còn lại]
	for sc in [[Vector3.ZERO, Vector3(0, 0, 4), "near", 0.4], [Vector3.ZERO, Vector3(0, 0, 4), "far", 0.75],
			[Vector3.ZERO, Vector3(0, 0, 4), "rock", 1.0], [Vector3(33, 0, 0), Vector3(4, 0, 2), "rock", 1.0],
			[Vector3(0, 0, -33), Vector3(-3, 0, -3), "rock", 1.0], [Vector3.ZERO, Vector3(0, 0, 4), "story_far", 0.0]]:
		for r in get_nodes_in_group("dragon_rock"):
			r.shatter()
		await steps(20)
		var how: String = sc[2]
		if how == "story_far":
			boss.final_near_ratio = -1.0
			boss.final_far_ratio = -1.0
		boss.global_position = c + sc[0]
		foxy.global_position = boss.global_position + sc[1] + Vector3.UP * 0.1
		boss._set_stage(boss.Stage.DOWNED)
		await steps(2)
		h.immune = false
		h._invuln = 0.0
		h.hp = h.max_hp
		boss._start_final()
		await steps(3)
		if how == "rock":
			var rocks := get_nodes_in_group("dragon_rock").filter(func(r) -> bool: return not r._broken)
			check(rocks.size() == 1, "sắp nổ → đá trồi lên (rồng ở %s)" % sc[0])
			if rocks.is_empty():
				continue
			var away: Vector3 = rocks[0].global_position - boss.global_position
			away.y = 0.0
			var spot: Vector3 = rocks[0].global_position + away.normalized() * 1.7
			check(foxy.global_position.distance_to(spot) < 22.0 and Vector2(spot.x - c.x, spot.z - c.z).length() < 43.0,
				"chạy tới chỗ nấp kịp và nằm trong sân (%.1f m)" % foxy.global_position.distance_to(spot))
			foxy.global_position = spot + Vector3.UP * 0.1
		elif how != "near":
			foxy.global_position = boss.global_position + Vector3(0, 0.1, 20)
			for r in get_nodes_in_group("dragon_rock"):
				r.shatter()
		boss._final_resolved = false
		for i in 400:
			await physics_frame
			foxy.velocity = Vector3.ZERO
			if boss._final_resolved:
				break
		var left := float(h.hp) / float(h.max_hp)
		if how == "story_far":
			check(int(h.hp) == 1, "cách tính cốt truyện: chạy kịp còn 1 máu")
		else:
			check(absf(left - float(sc[3])) < 0.02, "%s → còn %d%% máu" % [{"near": "đứng sát", "far": "chạy kịp", "rock": "nấp sau đá"}[how], roundi(left * 100.0)])
		for n in [boss._final_shell, boss._final_ring, boss._final_wall]:
			if is_instance_valid(n):
				n.queue_free()


## Tung R của từng vũ khí vào Hỏa Long: điểm trúng đòn phải còn nằm trên xương (R Quạt từng cuốn chúng đi như quái thường,
## từ đó không đòn nào trúng rồng nữa).
func t_dragon_ult() -> void:
	print("\n[Hỏa Long – chiêu R]")
	if not await _enter(&"dragon", MOUNTAIN):
		return
	foxy.global_position = bridge._minion_center() + Vector3(0, 0.6, 14)
	bridge.boss_controller.call("_on_trigger", foxy)
	await steps(90)
	_calm()
	var keep: float = boss.hp_max * 0.95
	for w in WEAPONS:
		foxy.switch_weapon(w)
		foxy.global_position = boss.global_position + Vector3(0, 0.1, 5)
		boss.hp = keep
		await steps(5)
		foxy.ultimate_charge = foxy.ultimate_charge_max
		foxy.fsm.change_state(foxy.fsm.states.ultimate)
		var lost := 0.0
		var off := 0.0
		for i in 60 * 11:
			await physics_frame
			lost += maxf(keep - boss.hp, 0.0)
			boss.hp = keep
			for q in boss._parts:
				off = maxf(off, q.position.length())
		check(off < 0.1, "R %s: điểm trúng đòn còn trên xương rồng (lệch nhất %.1f m)" % [w, off])
		if w != &"Hammer": # R Búa chỉ cường hóa đòn đánh, tự nó không gây sát thương
			check(lost > 0.0, "R %s: rồng có mất máu (%d)" % [w, lost])
		_calm()
