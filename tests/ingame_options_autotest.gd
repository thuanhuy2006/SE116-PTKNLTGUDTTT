extends SceneTree

## Cài đặt trong lúc chơi (Esc – GameManager._open_ingame_options):
## - Esc trong màn chơi mở đúng lớp phủ Cài đặt của menu chính (ui/options/options_screen.tscn), game dừng.
## - Esc lần nữa / nút "Xong" → đóng, game chạy tiếp. Tab (túi đồ) không mở chồng lên Cài đặt.
## - Game đang dừng vì thứ khác (khung thoại, cắt cảnh…) hoặc Foxy đã gục → Esc không mở Cài đặt.
## - Đấu trường Vô tận cũng mở được.
## Chạy: godot --headless --fixed-fps 60 --path . --script res://tests/ingame_options_autotest.gd

const LEVEL := "res://levels/forest/forest_boss.tscn"
const ENDLESS := "res://levels/endless/endless_arena.tscn"
const OPTIONS := "res://ui/options/options_screen.tscn"
var _fails := 0


func check(n: String, ok: bool, extra := "") -> void:
	print("CHECK %s %s %s" % [n, "PASS" if ok else "FAIL", extra])
	if not ok:
		_fails += 1


func _initialize() -> void:
	_run.call_deferred()


func frames(n: int) -> void:
	for i in n:
		await process_frame


func press(code: Key) -> void:
	for down in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = code
		ev.physical_keycode = code
		ev.pressed = down
		Input.parse_input_event(ev)
		await frames(2)


func options_of(scene: Node) -> Control:
	return scene.get_node_or_null("OptionsLayer/OptionsScreen") as Control


func _run() -> void:
	var sm := root.get_node_or_null("SaveManager")
	if sm:
		sm.call("set_value", "resume", "checkpoint", null)
	change_scene_to_file(LEVEL)
	await frames(60)
	var lv := current_scene
	check("level_loaded", lv != null and lv.scene_file_path == LEVEL)
	var p := lv.get("player") as CharacterBody3D
	p.set("camera_focus_enabled", false)

	# ---- Esc mở Cài đặt, dừng game
	await press(KEY_ESCAPE)
	var opts := options_of(lv)
	check("esc_opens_options", opts != null and opts.visible)
	check("same_scene_as_menu", opts != null and opts.scene_file_path == OPTIONS)
	check("game_paused", paused)
	check("foxy_stops_processing", not p.can_process())
	check("options_runs_while_paused", opts != null and opts.can_process())
	check("focus_on_first_row", opts != null and get_root().gui_get_focus_owner() == (opts.get("panel") as Node).get("music").get("slider"))
	check("mouse_visible", Input.mouse_mode == Input.MOUSE_MODE_VISIBLE)

	# ---- Tab không mở túi đồ chồng lên Cài đặt
	await press(KEY_TAB)
	var inv := lv.get_node_or_null("InventoryLayer/InventoryUI") as Control
	check("tab_blocked_while_open", inv == null or not inv.visible)

	# ---- Esc lần nữa đóng, game chạy tiếp
	await press(KEY_ESCAPE)
	check("esc_closes_options", not opts.visible)
	check("game_resumes", not paused and p.can_process())

	# ---- Mở lại, bấm "Xong"
	await press(KEY_ESCAPE)
	check("reopen", opts.visible and paused)
	((opts.get("panel") as Node).get("done_button") as BaseButton).pressed.emit()
	await frames(2)
	check("done_button_closes", not opts.visible and not paused)

	# ---- Đổi âm lượng trong lúc chơi → AudioManager nhận ngay (cùng luồng với menu chính)
	var am := root.get_node("AudioManager")
	var vol0: float = am.get("music_volume")
	await press(KEY_ESCAPE)
	var slider := (opts.get("panel") as Node).get("music").get("slider") as Range
	slider.value = 37.0
	await frames(2)
	check("music_slider_applies", absf(float(am.get("music_volume")) - 0.37) < 0.01, "music=%s" % am.get("music_volume"))
	slider.value = vol0 * 100.0
	await press(KEY_ESCAPE)

	# ---- Game đang dừng vì thứ khác (vd khung thoại) → Esc không mở
	paused = true
	await press(KEY_ESCAPE)
	check("no_open_when_already_paused", not opts.visible and paused)
	paused = false
	await frames(2)

	# ---- Foxy gục → Esc không mở (màn đang tối dần về Menu)
	p.get_node("Health").call("damage", 999.0, p.global_position + Vector3(1, 0, 0))
	await frames(20)
	await press(KEY_ESCAPE)
	check("no_open_when_player_down", not opts.visible)

	# ---- Đấu trường Vô tận
	change_scene_to_file(ENDLESS)
	await frames(90)
	var arena := current_scene
	check("endless_loaded", arena != null and arena.scene_file_path == ENDLESS)
	if arena != null and not paused:
		await press(KEY_ESCAPE)
		var eopts := options_of(arena)
		check("endless_esc_opens_options", eopts != null and eopts.visible and paused)
		await press(KEY_ESCAPE)
		check("endless_esc_closes", eopts != null and not eopts.visible and not paused)

	paused = false
	print("DONE fails=", _fails)
	quit()
