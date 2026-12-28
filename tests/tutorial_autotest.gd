extends SceneTree

## Hướng dẫn nút bấm (TutorialOverlay + đoạn "mode": "guide"): chơi thật map Rừng, đi qua 7 bước ở bản máy tính rồi bản điện thoại.
## Chạy: godot --headless --fixed-fps 60 --path . --script res://tests/tutorial_autotest.gd
## Có cửa sổ + `-- --shots=<thư mục>` thì chụp ảnh từng bước. GHI user://save.cfg (tự trả lại khi xong).

const SAVE := "user://save.cfg"
const MAP := "res://levels/forest/forest.tscn"
var _fails := 0
var _shots := ""
var _pre := ""
var p: CharacterBody3D


func check(n: String, ok: bool, extra := "") -> void:
	print("CHECK %s%s %s %s" % [_pre, n, "PASS" if ok else "FAIL", extra])
	if not ok:
		_fails += 1


func _initialize() -> void:
	set_meta("dialogue_test", true)
	set_meta("skill_tree_test", true)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			_shots = a.trim_prefix("--shots=")
	_run.call_deferred()


func frames(n: int) -> void:
	for i in n:
		await process_frame


func shot(n: String) -> void:
	if _shots == "":
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s%s.png" % [_shots, _pre, n])


func dm() -> Node:
	return root.get_node("DialogueManager")


func guide() -> Node:
	return root.get_node_or_null("TutorialOverlay")


func guiding(id: String) -> bool:
	return guide() != null and guide().call("is_open") and dm().get("_current") == id


func wait_guide(id: String, n := 900) -> bool:
	for i in n:
		if guiding(id):
			return true
		await process_frame
	return false


func skip_box() -> void:
	for i in 80:
		var b := root.get_node_or_null("DialogueBox")
		if b == null or not b.call("is_open"):
			return
		b.call("_advance")
		await frames(2)


func key(code: Key, down: bool) -> void:
	var k := InputEventKey.new()
	k.physical_keycode = code
	k.keycode = code
	k.pressed = down
	Input.parse_input_event(k)


func mouse(b: MouseButton, down: bool) -> void:
	var m := InputEventMouseButton.new()
	m.button_index = b
	m.pressed = down
	m.position = root.get_final_transform() * Vector2(600, 300)
	Input.parse_input_event(m)


func touch_controls() -> Control:
	return get_first_node_in_group("touch_host").get("controls")


func touch(id: StringName, down: bool, off := Vector2.ZERO, index := 0) -> void:
	var c := touch_controls().call("control_by_id", id) as Control
	var t := InputEventScreenTouch.new()
	t.index = index
	t.pressed = down
	t.position = root.get_final_transform() * (c.get_global_rect().get_center() + off)
	Input.parse_input_event(t)


func state() -> String:
	var f: Variant = p.get("fsm")
	return str((f.get("current_state") as Node).name).to_lower() if f != null and f.get("current_state") is Node else "?"


## Foxy có vào trạng thái `s` trong vài khung tới không
func enters(s: String, n := 20) -> bool:
	for i in n:
		if state() == s:
			return true
		await process_frame
	return false


## Phần chung của một bước: game dừng, nút khác không có tác dụng
func step_common(id: String, n: String) -> void:
	check(n + "_opens", await wait_guide(id), str(dm().get("_current")))
	check(n + "_pauses", paused)
	await frames(45)
	await shot(n)


func _run() -> void:
	var backup := FileAccess.get_file_as_bytes(SAVE) if FileAccess.file_exists(SAVE) else PackedByteArray()
	var host: Script = load("res://ui/touch/touch_host.gd")
	for mode in [0, 1]:
		host.set("force", mode)
		_pre = "pc_" if mode == 0 else "touch_"
		await _play(mode == 1)
	_pre = ""
	await _veteran()
	host.set("force", -1)
	if backup.is_empty():
		DirAccess.remove_absolute(SAVE)
	else:
		var f := FileAccess.open(SAVE, FileAccess.WRITE)
		f.store_buffer(backup)
		f.close()
	print("TUTORIAL: %s (%d fail)" % ["PASS" if _fails == 0 else "FAIL", _fails])
	quit(1 if _fails > 0 else 0)


func _enter() -> void:
	change_scene_to_file(MAP)
	for i in 1200:
		await process_frame
		if current_scene != null and current_scene.scene_file_path == MAP and not paused:
			break
	p = current_scene.get("player")
	p.set("camera_focus_enabled", false)


func _play(t: bool) -> void:
	root.get_node("GameManager").call("reset_progress")
	await _enter()
	# --- di chuyển
	for i in 400:
		if root.get_node_or_null("DialogueBox") != null and root.get_node("DialogueBox").call("is_open"):
			break
		await process_frame
	check("arrive_first", dm().get("_current") == "forest.arrive")
	await skip_box()
	await step_common("forest.guide_move", "1_move")
	if t:
		check("button_still_shown", touch_controls().visible)
		var sp: Array = guide().call("spotlight")
		var st := touch_controls().get("stick") as Control
		check("spotlight_on_stick", sp[1] > 40.0 and (sp[0] as Vector2).distance_to(st.get_global_rect().get_center()) < 2.0)
		touch(&"attack", true)
		await frames(6)
		check("wrong_button_ignored", guiding("forest.guide_move"))
		touch(&"attack", false)
		await frames(3)
		touch(&"stick", true, Vector2(0, -60))
	else:
		check("no_spotlight", guide().call("spotlight")[1] == 0.0)
		key(KEY_SPACE, true)
		await frames(6)
		check("wrong_key_ignored", guiding("forest.guide_move"))
		key(KEY_SPACE, false)
		await frames(3)
		key(KEY_W, true)
	var z0 := p.global_position.z
	await frames(40)
	check("move_resumes", not paused and not guide().call("is_open"))
	check("move_foxy_runs", z0 - p.global_position.z > 1.0, "%.2f" % (z0 - p.global_position.z))
	if t:
		touch(&"stick", false)
	else:
		key(KEY_W, false)
	await frames(20)
	# --- nhảy
	p.global_position = (current_scene.get_node("Landmarks/DesertLogBridge") as Node3D).global_position + Vector3(1, 0.6, 5.2)
	await step_common("forest.guide_jump", "2_jump")
	if t:
		touch(&"jump", true)
	else:
		key(KEY_SPACE, true)
	check("jump_works", await enters("jump"), state())
	if t:
		touch(&"jump", false)
	else:
		key(KEY_SPACE, false)
	await frames(80)
	# --- đánh thường
	p.global_position = (current_scene.get_node("Gameplay/Z1_BiaRung/Log4") as Node3D).global_position + Vector3(-2, 0.6, 2)
	await step_common("forest.guide_attack", "3_attack")
	if t:
		touch(&"attack", true)
	else:
		mouse(MOUSE_BUTTON_LEFT, true)
	check("attack_works", await enters("attack"), state())
	if t:
		touch(&"attack", false)
	else:
		mouse(MOUSE_BUTTON_LEFT, false)
	await frames(80)
	# --- lướt lúc thỏ báo đòn
	var rb := current_scene.get_node("Gameplay/Z1_BiaRung/Rabbit1") as Node3D
	p.global_position = rb.global_position + Vector3(-3, 0.5, 2)
	await step_common("forest.guide_dash", "4_dash")
	check("rabbit_is_winding", get_nodes_in_group("enemy").any(func(e: Node) -> bool: return e.has_method("is_winding_up") and e.call("is_winding_up")))
	if t:
		touch(&"dash", true)
	else:
		mouse(MOUSE_BUTTON_RIGHT, true)
	check("dash_works", await enters("dash"), state())
	if t:
		touch(&"dash", false)
	else:
		mouse(MOUSE_BUTTON_RIGHT, false)
	for e in get_nodes_in_group("enemy"):
		e.queue_free()
	await frames(80)
	# --- Bí kíp → Cây kỹ năng
	root.get_node("SaveManager").call("set_value", "progress", "skill_book", true)
	call_group("hud", "refresh_skill_button")
	dm().call("start", "forest.smith_reward")
	await frames(5)
	await skip_box()
	await step_common("forest.guide_book", "5_book")
	if t:
		touch(&"bag", true)
		await frames(3)
		touch(&"bag", false)
	else:
		key(KEY_K, true)
		await frames(3)
		key(KEY_K, false)
	await frames(10)
	var inv := current_scene.get_node_or_null("InventoryLayer/InventoryUI") as Control
	check("book_opens", inv != null and inv.visible and (t or str(inv.get("tab")) == "skills"))
	await shot("5b_book_open")
	# --- học E → bấm E
	GameMaterials.add("amber", 400)
	check("learn_e", WeaponSkills.unlock(&"Sword", "e"))
	await frames(20)
	check("skill_waits_for_book_closed", not guide().call("is_open"))
	if inv != null:
		root.get_node("GameManager").call("close_inventory")
	await frames(10)
	p.call("set_passive", 20)
	await step_common("common.guide_skill", "6_skill")
	if t:
		touch(&"skill_e", true)
	else:
		key(KEY_E, true)
	check("skill_works", await enters("skill_e"), state())
	if t:
		touch(&"skill_e", false)
	else:
		key(KEY_E, false)
	await frames(240)
	# --- học R, Nộ đầy → bấm R
	p.set("ultimate_charge", 0.0)
	check("learn_r", WeaponSkills.unlock(&"Sword", "ult"))
	await frames(40)
	check("ult_waits_for_rage", not guide().call("is_open"))
	p.call("add_ultimate_charge", 1000.0)
	await step_common("common.guide_ult", "7_ult")
	if t:
		touch(&"ultimate", true)
	else:
		key(KEY_R, true)
	check("ult_works", await enters("ultimate"), state())
	if t:
		touch(&"ultimate", false)
	else:
		key(KEY_R, false)
	await frames(30)
	check("guides_once", not dm().call("start", "forest.guide_move") and not dm().call("start", "common.guide_ult"))
	# chờ chiêu cuối (cắt cảnh video) xong hẳn rồi mới sang lượt sau
	var t0 := Time.get_ticks_msec()
	while state() == "ultimate" and Time.get_ticks_msec() - t0 < 40000:
		await process_frame
	await frames(60)


## Save cũ (đã qua bìa rừng trước khi có hướng dẫn) không bị nhắc; Esc bỏ qua được một bước
func _veteran() -> void:
	var sm := root.get_node("SaveManager")
	root.get_node("GameManager").call("reset_progress")
	for id in ["forest.arrive", "forest.vines"]:
		sm.call("set_value", "dialogue", id, true)
	load("res://ui/touch/touch_host.gd").set("force", 0)
	await _enter()
	await frames(200)
	check("veteran_not_bothered", not guide().call("is_open"))
	root.get_node("GameManager").call("reset_progress")
	sm.call("set_value", "dialogue", "forest.arrive", true)
	await _enter()
	check("guide_for_new", await wait_guide("forest.guide_move"))
	await frames(40)
	key(KEY_ESCAPE, true)
	await frames(3)
	key(KEY_ESCAPE, false)
	await frames(5)
	check("esc_skips", not guide().call("is_open") and not paused)
