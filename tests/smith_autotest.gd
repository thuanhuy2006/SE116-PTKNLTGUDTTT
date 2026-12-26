extends SceneTree

## Bác Thợ Rèn ở Ngã ba + Bí kíp Hộ Vệ + nút Cây kỹ năng (K) + bộ đếm ong chỉ hiện khi ở gần (12/2026).
## Chạy: godot --headless --fixed-fps 60 --path . --script res://tests/smith_autotest.gd
## Có cửa sổ (xvfb) + `-- --shots=<thư mục>` thì bật lời thoại thật và chụp ảnh khung thoại.

const MAP := "res://levels/forest/forest.tscn"
var _fails := 0
var _shots := ""


func check(n: String, ok: bool, extra := "") -> void:
	print("CHECK %s %s %s" % [n, "PASS" if ok else "FAIL", extra])
	if not ok:
		_fails += 1


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			_shots = a.trim_prefix("--shots=")
	if _shots != "":
		set_meta("dialogue_test", true)
	_run.call_deferred()


func frames(n: int) -> void:
	for i in n:
		await process_frame


func shot(name: String) -> void:
	if _shots == "":
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [_shots, name])


func key(code: Key) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	ev.pressed = true
	Input.parse_input_event(ev)
	await frames(3)
	var up := ev.duplicate() as InputEventKey
	up.pressed = false
	Input.parse_input_event(up)
	await frames(3)


## Lật hết các trang khung thoại đang mở (chụp trang đầu)
func read_dialogue(tag: String) -> void:
	var box := root.get_node_or_null("DialogueBox")
	if box == null:
		return
	var i := 0
	while box.call("is_open") and i < 30:
		await frames(25)
		if i < 6:
			await shot("%s_%d" % [tag, i])
		var ev := InputEventAction.new()
		ev.action = "interact"
		ev.pressed = true
		Input.parse_input_event(ev)
		await frames(3)
		ev = ev.duplicate()
		ev.pressed = false
		Input.parse_input_event(ev)
		await frames(3)
		i += 1


func _run() -> void:
	var sm := root.get_node("SaveManager")
	sm.call("clear")
	sm.call("set_value", "progress", "skill_book", null)
	change_scene_to_file(MAP)
	await frames(40)
	var lv := current_scene
	# có lời thoại thật (chụp ảnh): qua hết lời mở màn trước
	if _shots != "":
		await frames(150)
		await read_dialogue("a")
	var p := lv.get("player") as CharacterBody3D
	p.set("camera_focus_enabled", false)
	var smith := lv.get_node("Gameplay/NgaBa/Smith") as Node3D
	var s1 := lv.get_node("Gameplay/Squirrel/Squirrel_S1")
	var s2 := lv.get_node("Gameplay/Squirrel/Squirrel_S2_Rescue")
	var host: Node = get_first_node_in_group("hud")
	var fx: Node = host.get("_fx")
	var counter := (host.get("hud") as Node).get_node("%Counter") as Label
	check("smith_exists", smith != null and smith.get_script() != null)
	check("old_placeholder_gone", lv.get_node_or_null("Gameplay/Smith_Boss/Blacksmith_NPC") == null)
	check("skill_button_hidden_at_start", not (fx.get("skill_btn") as Control).visible)
	# ---- bộ đếm ong: gần tổ thì hiện, đi xa thì ẩn
	var hive := lv.get_node("Gameplay/Z2_BaiHoaOng/BeehiveTrap")
	var hc: Vector3 = hive.call("counter_center")
	p.global_position = hc + Vector3(0, 1, 6)
	hive.call("disturb")
	await frames(90)
	check("bee_counter_near", counter.visible and counter.text.contains("ong"), counter.text)
	p.global_position = smith.global_position + Vector3(0, 1, -12)   # v3: Ngã ba sát bãi ong – đi lên phía bắc cho đủ xa tổ ong
	await frames(30)
	check("bee_counter_hidden_far", not counter.visible, counter.text)
	# ---- chưa gặp sóc: bác không có chuyện gì (không "!")
	await frames(10)
	check("no_mark_before_squirrel", not (smith.get("_mark") as Node3D).visible)
	# ---- đã gặp sóc ở bãi ong → bác lo lắng, có "!"
	s1.set("_phase", 5)
	await frames(10)
	check("mark_when_worried", (smith.get("_mark") as Node3D).visible)
	p.global_position = smith.global_position + Vector3(1.0, 1, 2.5)
	await frames(60)
	await read_dialogue("w")
	await frames(20)
	check("no_book_yet", sm.call("get_value", "progress", "skill_book", false) != true)
	# ---- cứu sóc xong → sóc về cạnh bác, bác trao Bí kíp
	p.global_position = smith.global_position + Vector3(0, 1, 14)
	s2.set("_phase", 5)
	await frames(30)
	check("companion_spawned", smith.get("_companion") != null and (smith.get("_companion") as Node3D).visible)
	p.global_position = smith.global_position + Vector3(1.0, 1, 2.5)
	await frames(60)
	await read_dialogue("r")
	await frames(30)
	await shot("after_reward")
	check("book_given", sm.call("get_value", "progress", "skill_book", false) == true)
	check("skill_button_shown", (fx.get("skill_btn") as Control).visible)
	check("no_mark_after", not (smith.get("_mark") as Node3D).visible)
	# ---- túi đồ có Bí kíp
	var gm := root.get_node("GameManager")
	var inv := lv.get_node_or_null("InventoryLayer/InventoryUI")
	if inv == null:
		inv = gm.call("_ensure_inventory_layer", lv)
	if inv:
		gm.call("bind_inventory", inv, inv.get_parent() as CanvasLayer)
		gm.call("sync_inventory_state", -1)
		var has := false
		for m in inv.get("_materials"):
			if m["id"] == "skill_book":
				has = true
		check("inventory_has_book", has)
	# ---- K mở tab Cây kỹ năng của túi đồ (dừng game), K đóng
	await key(KEY_K)
	await frames(10)
	inv = lv.get_node_or_null("InventoryLayer/InventoryUI")
	await shot("skill_panel")
	check("skill_panel_open", inv != null and inv.visible and inv.get("tab") == "skills" and paused)
	await key(KEY_K)
	await frames(30)
	check("skill_panel_closed", inv != null and not inv.visible and not paused)
	# ---- Chơi mới → mất Bí kíp (nhận lại theo cốt truyện)
	root.get_node("GameManager").call("reset_progress")
	check("new_game_clears_book", sm.call("get_value", "progress", "skill_book", false) != true)
	call_group("hud", "refresh_skill_button")
	check("new_game_hides_skill_button", not (fx.get("skill_btn") as Control).visible)
	print("DONE fails=%d" % _fails)
	sm.call("set_value", "progress", "skill_book", null)
	quit(1 if _fails > 0 else 0)
