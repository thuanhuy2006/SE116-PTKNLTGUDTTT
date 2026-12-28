extends Node
var fails := 0
func ok(n, c, i = ""):
	print(("PASS " if c else "FAIL ") + n + " " + str(i))
	if not c: fails += 1
func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()
func _w(s): await get_tree().create_timer(s, true, false, true).timeout
func _process(_d):
	if DialogueManager.map_key != "" or get_tree().paused:
		DialogueManager.map_key = ""; get_tree().paused = false
func _hp(pl): return pl.get_node("Health").hp
func _wait_state(boss, st, tmax):
	var t := 0.0
	while boss.state != st and t < tmax:
		await _w(0.05); t += 0.05
	return boss.state == st
func _click():
	var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.pressed = true
	Input.parse_input_event(e)
	var e2 := InputEventMouseButton.new(); e2.button_index = MOUSE_BUTTON_LEFT; e2.pressed = false
	Input.parse_input_event(e2)
func _run():
	var gm = GameManager
	var d0 := Node.new(); get_tree().root.add_child(d0); get_tree().current_scene = d0
	SaveManager.clear(); gm.reset_progress()
	gm.complete_level(0); gm.complete_level(1)
	ok("boss_path_known", gm._index_of_scene("res://levels/swamp/swamp_boss.tscn") == 2)
	# --- portal in swamp
	if OS.get_environment("SKIP_SWAMP") == "":
		gm.start_level(2)
		await _w(8.0)
		var lv0 = get_tree().current_scene
		var portal = lv0.find_child("Portal_BossTunnel", true, false)
		var face = lv0.find_child("SealFace", true, false)
		ok("portal_exists_disabled", portal != null and portal.enabled == false)
		face.set_state(true, false)
		await face.open_mouth(false)
		await _w(0.3)
		ok("portal_enabled_on_mouth", portal.enabled == true)
		var pl0 = get_tree().get_first_node_in_group("player")
		pl0.global_position = portal.global_position + Vector3(0, 0.6, 2.5)
		await _w(0.3)
		pl0.global_position = portal.global_position + Vector3(0, 0.6, -0.3)
		await _w(5.0)
		ok("travel_to_boss", get_tree().current_scene.scene_file_path == "res://levels/swamp/swamp_boss.tscn", get_tree().current_scene.scene_file_path)
		ok("swamp_not_done_yet", not gm.is_level_completed(2))
		# thua ở màn boss → nạp lại Đầm lầy ở checkpoint: miệng tượng vẫn mở, hầm boss vẫn vào được
		get_tree().change_scene_to_file("res://levels/swamp/swamp.tscn")
		await _w(8.0)
		var lv1 = get_tree().current_scene
		var face1 = lv1.find_child("SealFace", true, false)
		var portal1 = lv1.find_child("Portal_BossTunnel", true, false)
		var tide1 = lv1.find_child("TideTree", true, false)
		ok("reload_mouth_open", face1.mouth_open and portal1.enabled and tide1.drained, [face1.mouth_open, portal1.enabled, tide1.drained])
		var pl1 = get_tree().get_first_node_in_group("player")
		pl1.global_position = portal1.global_position + Vector3(0, 0.6, 2.5)
		await _w(0.3)
		pl1.global_position = portal1.global_position + Vector3(0, 0.6, -0.3)
		await _w(5.0)
		ok("reload_travel_to_boss", get_tree().current_scene.scene_file_path == "res://levels/swamp/swamp_boss.tscn")
	else:
		gm.current_level = 2
		get_tree().change_scene_to_file("res://levels/swamp/swamp_boss.tscn")
		await _w(3.0)
	var tl := 0.0
	while bool(gm.call("is_loading_open")) and tl < 120.0:
		await _w(0.25); tl += 0.25
	var lv = get_tree().current_scene
	var pl = get_tree().get_first_node_in_group("player")
	var boss = lv.find_child("MireSovereign", true, false)
	ok("no_crates_on_raft", lv.get_node("Stage")._raft.crates == false)
	ok("stone_door", lv.find_child("Gate_Boss", true, false) is StoneDoorGate)
	ok("spawn_south", pl.global_position.z > 20.0, pl.global_position)
	# walk into arena
	pl.global_position = Vector3(0, 0.5, 11)
	ok("intro_started", await _wait_state(boss, boss.State.INTRO, 8.0))
	await _w(0.5)
	print("LS open at skip: ", bool(gm.call("is_loading_open")), " skippable ", boss._intro_skippable, " paused ", get_tree().paused)
	var e := InputEventKey.new(); e.keycode = KEY_SPACE; e.pressed = true
	Input.parse_input_event(e)
	await _w(0.3)
	ok("intro_skipped", boss.state == boss.State.CHASE, boss.state)
	pl.get_node("Health").heal_full()
	# pounce -> grab
	boss._pounce_cd_t = 0.0; boss._atk_cd = 0.0; boss._roar_cd_t = 99
	boss.global_position = Vector3(0, 0, -6)
	pl.global_position = Vector3(0, 0.3, 5)
	var got = await _wait_state(boss, boss.State.POUNCE, 3.0)
	ok("pounce_started", got)
	var g2 = await _wait_state(boss, boss.State.GRAB, 2.5)
	ok("grabbed", g2, boss.state)
	var h0 = _hp(pl)
	await _w(1.2)
	ok("grab_locks_and_drains", pl.cinematic_lock == true and _hp(pl) < h0, [pl.cinematic_lock, h0, _hp(pl)])
	var p_before = pl.global_position
	Input.action_press("move_up"); await _w(0.5); Input.action_release("move_up")
	ok("cannot_escape", pl.global_position.distance_to(p_before) < 0.6 and boss.state == boss.State.GRAB)
	await _w(1.4)
	ok("released", boss.state != boss.State.GRAB and pl.cinematic_lock == false, boss.state)
	pl.get_node("Health").heal_full()
	# pounce miss -> stuck
	await _w(0.8)
	boss._pounce_cd_t = 0.0; boss._atk_cd = 0.0
	boss.global_position = Vector3(-6, 0, -6)
	pl.global_position = Vector3(5, 0.3, 4)
	pl.velocity = Vector3.ZERO
	boss._lunges_left = 0
	boss._set_state(boss.State.CHASE)
	var ps = await _wait_state(boss, boss.State.POUNCE, 3.0)
	print("pounce2 ", ps, " ", boss.state)
	await _w(boss.pounce_windup - 0.05)
	print("pounce2b ", boss.state, " t ", boss._t)
	pl.global_position = Vector3(-8, 0.3, 9)
	var st = await _wait_state(boss, boss.State.STUCK, 2.0)
	ok("miss_stuck", st, boss.state)
	var b0 = boss.hp
	boss.take_hit(20, Vector3.FORWARD)
	ok("stuck_bonus", absf((b0 - boss.hp) - 32.0) < 0.1, b0 - boss.hp)
	# roar + gun gland
	await _w(2.2)
	boss._start_roar()
	await _w(0.5)
	pl.switch_weapon(&"Gun")
	b0 = boss.hp
	boss.take_hit(20, Vector3.FORWARD)
	ok("gland_gun_x2", absf((b0 - boss.hp) - 40.0) < 0.1, b0 - boss.hp)
	pl.switch_weapon(&"Sword")
	# phase 2
	await _w(1.6)
	boss.take_hit(boss.hp - boss.max_hp * 0.5 + 5, Vector3.FORWARD)
	ok("transition", boss.state == boss.State.TRANSITION and boss.phase == 2)
	await _w(4.5)
	ok("floor_collapsed", lv.get_node("Stage")._floor_shape.disabled)
	var tr_ok = await _wait_state(boss, boss.State.SWIM, 14.0)
	ok("transition_done", tr_ok)
	ok("no_fall_damage_reset", int(pl.no_fall_damage) == 0 and pl.ignore_gravity == false and pl.cinematic_lock == false)
	var rc = lv.get_node("Stage").raft_center()
	ok("on_raft", pl.global_position.distance_to(rc) < 6.0, pl.global_position)
	ok("swim", boss.state in [boss.State.SWIM, boss.State.SPIT, boss.State.BARRAGE], boss.state)
	pl.get_node("Health").heal_full()
	ok("p2_gun_range_x2", is_equal_approx(pl.gun_range_mult, 2.0))
	# Súng bắn tới boss đang bơi từ sau khiên bắc
	pl.switch_weapon(&"Gun")
	boss._p2_attack_cd = 99.0
	boss.global_position = boss._swim_point(1.0)
	await _w(0.3)
	pl.global_position = rc + Vector3(0, 1.0, -5.5)
	var hb = boss.hp
	var to_b = boss.global_position - pl.global_position
	print("gun dist to boss ", Vector2(to_b.x, to_b.z).length())
	pl.spawn_gun_bullet(Vector3(to_b.x, 0, to_b.z).normalized())
	await _w(1.2)
	ok("gun_reaches_swimming_boss", boss.hp < hb, [hb, boss.hp])
	boss._p2_attack_cd = 1.0
	pl.switch_weapon(&"Sword")
	# underwater reduced damage (sword)
	await _wait_state(boss, boss.State.SWIM, 4.0)
	b0 = boss.hp
	boss.take_hit(20, Vector3.FORWARD)
	ok("underwater_half", absf((b0 - boss.hp) - 10.0) < 0.1, b0 - boss.hp)
	# straight spit blocked behind shield
	pl.global_position = rc + Vector3(0, 1.0, -3.6)
	pl.velocity = Vector3.ZERO
	boss._swim_phase = 0.0
	boss.global_position = boss._swim_point(0.0)
	boss._p2_toggle = false; boss._p2_attack_cd = 0.0; boss._chase_t = 0.0
	var h1 = _hp(pl)
	await _wait_state(boss, boss.State.SPIT, 2.0)
	var t := 0.0
	var blocked := false
	while t < 2.8:
		pl.global_position = rc + Vector3(0, 1.0, -3.6)
		await _w(0.05); t += 0.05
	ok("spit_blocked_by_shield", _hp(pl) >= h1, [h1, _hp(pl)])
	# unshielded spit hits
	pl.get_node("Health").heal_full()
	await _w(1.2)
	boss.global_position = boss._swim_point(0.0)
	boss._p2_toggle = false; boss._p2_attack_cd = 0.0
	await _wait_state(boss, boss.State.SPIT, 3.0)
	h1 = _hp(pl)
	t = 0.0
	while t < 2.5:
		pl.global_position = rc + Vector3(3.0, 1.0, -1.5)
		await _w(0.05); t += 0.05
	ok("spit_hits_in_open", _hp(pl) < h1, [h1, _hp(pl)])
	# fall into river
	pl.get_node("Health").heal_full()
	pl.global_position = rc + Vector3(12, -2.0, 0)
	await _w(0.2)
	ok("river_catch", pl.global_position.distance_to(rc) < 6.0 and get_tree().current_scene == lv, pl.global_position)
	# climb onto raft
	boss._chase_t = boss.chase_time
	var dk = await _wait_state(boss, boss.State.DECK, 6.0)
	ok("climbed_deck", dk, boss.state)
	boss._deck_t = 0.0
	ok("boss_on_deck", absf(boss.global_position.y - (rc.y + 0.5)) < 1.0 and absf(boss.global_position.z - rc.z) < 9.5, boss.global_position)
	# boss không đứng chờ: Foxy ở xa phía nam sau khiên giữa → boss tiến lại và ra đòn
	pl.global_position = rc + Vector3(0, 1.0, 6.0)
	var d_start = boss.global_position.distance_to(pl.global_position)
	var attacked := false
	var tt := 0.0
	while tt < 5.0 and boss.state in [boss.State.DECK, boss.State.LUNGE]:
		pl.global_position = rc + Vector3(0, 1.0, 6.0)
		if boss.state == boss.State.LUNGE: attacked = true
		await _w(0.1); tt += 0.1
	ok("deck_approaches_and_attacks", attacked, [d_start, boss.global_position.distance_to(pl.global_position)])
	await _wait_state(boss, boss.State.DECK, 3.0)
	b0 = boss.hp
	boss.take_hit(20, Vector3.FORWARD)
	ok("deck_full_dmg", absf((b0 - boss.hp) - 20.0) < 0.1)
	boss._deck_t = boss.deck_time
	var sw = await _wait_state(boss, boss.State.SWIM, 4.0)
	ok("dived_back", sw)
	# final
	await _w(0.5)
	boss.take_hit(boss.hp * 10.0, Vector3.FORWARD)
	ok("gun_range_reset", is_equal_approx(pl.gun_range_mult, 1.0))
	ok("defeated_immediately", boss.state == boss.State.DEAD and boss.hp == 0.0)
	await _w(4.5)
	ok("boss_sunk", not boss._model.visible)
	await _w(3.0)
	var wp = lv.find_child("WeaponReward", true, false)
	ok("hammer_pickup_on_raft", wp != null and wp.global_position.distance_to(rc) < 7.0, wp.global_position if wp else null)
	if wp:
		pl.global_position = wp.global_position + Vector3(0, 0.3, 0)
		await _w(4.0)
	var kinds := {}
	for pk in get_tree().get_nodes_in_group("amber_pickup"): kinds[str(pk.kind)] = true
	ok("boss_drops_swamp_scale", kinds.has("swamp_scale") and not kinds.has("amber"), kinds.keys())
	var goal = lv.find_child("Goal_LifeCore", true, false)
	ok("goal_active_on_raft", goal.monitoring and goal.global_position.distance_to(rc) < 8.0, goal.global_position)
	pl.global_position = goal.global_position + Vector3(0, 0, 0)
	await _w(2.5)
	ok("swamp_completed", gm.is_level_completed(2))
	ok("hammer_granted", WeaponSkills.has_weapon(&"Hammer"))
	print("DONE fails=", fails)
	get_tree().quit()
