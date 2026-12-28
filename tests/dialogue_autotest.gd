extends SceneTree

## Hệ thống lời thoại (DialogueManager + data/dialogue/forest.json) khi chơi thật màn Rừng (current_scene).
## Chạy: godot --headless --fixed-fps 60 --path . --script res://tests/dialogue_autotest.gd
## Có cửa sổ (xvfb) và đối số `-- --shots=<thư mục>` thì chụp ảnh từng bước.

const MAP := "res://levels/forest/forest.tscn"
var _fails := 0
var _shots := ""


func check(n: String, ok: bool, extra := "") -> void:
	print("CHECK %s %s %s" % [n, "PASS" if ok else "FAIL", extra])
	if not ok:
		_fails += 1


func _initialize() -> void:
	set_meta("dialogue_test", true)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			_shots = a.trim_prefix("--shots=")
	_run.call_deferred()


func frames(n: int) -> void:
	for i in n:
		await process_frame


func shot(name: String) -> void:
	if _shots == "":
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [_shots, name])


func dm() -> Node:
	return root.get_node("DialogueManager")


func box() -> Node:
	return root.get_node_or_null("DialogueBox")


func tap() -> void:
	var ev := InputEventAction.new()
	ev.action = "interact"
	ev.pressed = true
	Input.parse_input_event(ev)
	await frames(2)
	var up := InputEventAction.new()
	up.action = "interact"
	up.pressed = false
	Input.parse_input_event(up)
	await frames(2)


func finish_dialogue() -> void:
	await _finish_box()
	# bước hướng dẫn nút bấm (tests/tutorial_autotest.gd kiểm riêng) – bỏ qua
	for i in 30:
		var g := root.get_node_or_null("TutorialOverlay")
		if g != null and g.call("is_open"):
			g.call("press")
		await process_frame


func _finish_box() -> void:
	for i in 40:
		if box() == null or not box().call("is_open"):
			return
		await tap()
		await frames(3)


func _run() -> void:
	var sm := root.get_node_or_null("SaveManager")
	sm.call("clear")
	change_scene_to_file(MAP)
	await frames(30)
	var lv := current_scene
	check("dialogue_map_loaded", dm().get("map_key") == "forest" and (dm().get("lines") as Dictionary).size() > 10)
	var p := lv.get("player") as CharacterBody3D
	p.set("camera_focus_enabled", false)
	# ---- lời mở màn (start, sau ~1,4 s)
	await frames(130)
	await frames(60)
	check("arrive_box_open", box() != null and box().call("is_open"))
	check("arrive_pauses_game", paused)
	check("spirit_shown", is_instance_valid(dm().get("_spirit")) and is_instance_valid(dm().get("_spirit").get("_model")))
	await shot("d1_arrive_typing")
	await frames(20)
	await shot("d1b_arrive_more")
	await tap()          # hiện hết dòng
	await frames(5)
	await shot("d2_arrive_full")
	await finish_dialogue()
	await frames(10)
	check("arrive_closed_unpaused", not box().call("is_open") and not paused)
	check("arrive_seen_saved", dm().call("seen", "forest.arrive"))
	check("restore_saved", is_equal_approx(float(dm().call("restore_of", "sylph")), 0.1))
	# ---- tới gần dây leo → khung thoại
	var vw := lv.get_node("Gameplay/Z1_BiaRung/VineWall_Z1") as Node3D
	p.global_position = vw.global_position + Vector3(-6, 1, 0)
	await frames(30)
	check("near_trigger_vines", box().call("is_open") and dm().get("_current") == "forest.vines", str(dm().get("_current")))
	await finish_dialogue()
	# ---- dòng HUD cũ bị thay bằng lời nhắc nhỏ
	get_root_hud_flash("Dây leo đứt – lối đi đã mở!")
	await frames(10)
	check("flash_replaced_by_toast", box().call("is_toast_visible"))
	await frames(30)
	await shot("d3_toast")
	# ---- gặp quái trong rừng (Lợn rừng): không còn lời nhắc nào (12/2026)
	await frames(400)
	var rabbit: Node3D = null
	for e in get_nodes_in_group("enemy"):
		if (e as Node).get_script() and (e as Node).get_script().get_global_name() == "InfectedBoar":
			rabbit = e
			break
	if rabbit:
		p.global_position = rabbit.global_position + Vector3(0, 1, 6)
		await frames(30)
		check("no_enemy_tip_in_forest", not (dm().get("triggers") as Array).any(func(t: Dictionary) -> bool: return str(t.get("on", "")) == "enemy" and str(t.get("id", "")).contains("tip_")), str(dm().get("_current")))
	# ---- phím H nghe lại
	var k := InputEventKey.new()
	k.physical_keycode = KEY_H
	k.pressed = true
	Input.parse_input_event(k)
	await frames(5)
	check("replay_last_opens_box", box().call("is_open"))
	await finish_dialogue()
	# ---- không chạy ở màn không phải current_scene (autotest khác)
	print("DONE fails=%d" % _fails)
	quit(1 if _fails > 0 else 0)


func get_root_hud_flash(text: String) -> void:
	call_group("hud", "flash_message", text, 2.0)
