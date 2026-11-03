extends SceneTree

## Kiểm tra tự động luồng UI theo GDD 8.1 – 8.3:
##   Menu chính (Chơi mới / Tiếp tục / Cài đặt / Thoát) → Bản đồ thế giới (10 màn, mở khóa dần)
##   → màn chơi (thanh máu, nút bánh răng) ⇄ Tạm dừng (Tiếp tục / Chơi lại từ checkpoint /
##   Danh sách điều khiển / Cài đặt / Về bản đồ); Cài đặt: âm lượng, độ rung, toàn màn hình, đổi phím.
## Chạy: godot --headless --path . --script res://tests/game_ui_autotest.gd
## Lưu ý: test xóa dữ liệu đã lưu (user://save.cfg) ở đầu và cuối.

var _fails := 0
var _checks := 0


func check(cond: bool, msg: String) -> void:
	_checks += 1
	if cond:
		print("  OK   ", msg)
	else:
		_fails += 1
		print("  FAIL ", msg)


func wait_frames(n: int) -> void:
	for i in n:
		await process_frame


func wait_seconds(s: float) -> void:
	await create_timer(s, true).timeout


func autoload(n: String) -> Node:
	return root.get_node(n)


func press_key(code: Key) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.pressed = true
	root.push_input(ev)


func press_esc() -> void:
	var esc := InputEventAction.new()
	esc.action = "ui_cancel"
	esc.pressed = true
	root.push_input(esc)


func texts(buttons: Array) -> Array[String]:
	var out: Array[String] = []
	for b: Button in buttons:
		out.append(b.text)
	return out


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var gm := autoload("GameManager")
	var am := autoload("AudioManager")
	var sm := autoload("SettingsManager")
	autoload("SaveManager").clear()
	gm.reset_progress()
	sm.reset_bindings()

	print("== Menu chính")
	gm.go_to_title()
	await wait_frames(5)
	var title := current_scene
	var vp: Vector2 = title.get_viewport_rect().size
	check(title.scene_file_path == gm.TITLE_SCENE, "mở game → menu chính")
	var menu_buttons := [title.new_game_button, title.continue_button, title.settings_button, title.quit_button]
	check(texts(menu_buttons) == ["Chơi mới", "Tiếp tục", "Cài đặt", "Thoát"], "4 nút theo GDD: %s" % ", ".join(texts(menu_buttons)))
	check(absf(title.new_game_button.get_global_rect().get_center().x - vp.x * 0.5) < 4.0, "cột nút ở giữa màn hình")
	check(title.continue_button.disabled, "chưa có tiến trình → Tiếp tục bị mờ")
	check(title.quit_button.pressed.is_connected(gm.quit_game), "nút Thoát đóng trò chơi")
	check(not gm.get_node("GameHud").visible, "menu chính không hiện HUD")

	print("== Cài đặt")
	title.settings_button.pressed.emit()
	await wait_frames(2)
	var om = title.options_menu
	check(om.visible, "bấm Cài đặt → bảng Cài đặt hiện")
	om._music.value = 30
	om._sfx.value = 0
	om._shake.value = 50
	check(is_equal_approx(am.music_volume, 0.3), "kéo Nhạc nền → âm lượng nhạc 30%")
	check(AudioServer.is_bus_mute(AudioServer.get_bus_index("SFX")), "Hiệu ứng âm thanh 0% → tắt tiếng bus SFX")
	check(absf(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Music")) - linear_to_db(0.3)) < 0.01, "bus Music đổi âm lượng")
	check(is_equal_approx(sm.screen_shake, 0.5), "Độ rung màn hình 50%")
	var fs_before: bool = sm.fullscreen
	om._fullscreen.button_pressed = not fs_before
	check(sm.fullscreen == not fs_before, "bật / tắt Toàn màn hình")
	om._fullscreen.button_pressed = fs_before
	var saved_shake = autoload("SaveManager").get_value("settings", "screen_shake", -1.0)
	check(saved_shake is float and is_equal_approx(saved_shake, 0.5), "cài đặt được lưu (%s)" % str(saved_shake))

	print("== Đổi phím")
	om._keys_button.pressed.emit()
	await wait_frames(2)
	var km = om.keybind_menu  # không khai kiểu: tránh biên dịch lớp UI trước khi autoload sẵn sàng
	check(km.visible, "bấm Đổi phím → bảng Đổi phím hiện")
	check(km.key_buttons.has("jump") and km.key_buttons.has("attack"), "có các hành động Nhảy, Đánh thường…")
	var jump_count := InputMap.action_get_events("jump").size()
	km.key_buttons["jump"].pressed.emit()
	await wait_frames(1)
	check(km.key_buttons["jump"].text == "Nhấn phím mới…", "chờ nhấn phím mới")
	press_key(KEY_M)
	await wait_frames(2)
	check(InputMap.action_get_events("jump")[0].physical_keycode == KEY_M, "phím Nhảy đổi thành M")
	check(km.key_buttons["jump"].text.begins_with("M"), "ô phím hiện M (%s)" % km.key_buttons["jump"].text)
	check(InputMap.action_get_events("jump").size() == jump_count, "giữ các phím phụ của Nhảy")
	km.key_buttons["attack"].pressed.emit()
	await wait_frames(1)
	press_key(KEY_ESCAPE)
	await wait_frames(2)
	check(km.visible and km.key_buttons["attack"].text != "Nhấn phím mới…", "Esc khi đang chờ → hủy, giữ phím cũ")
	km._reset.pressed.emit()
	await wait_frames(2)
	check(InputMap.action_get_events("jump")[0].physical_keycode != KEY_M, "Khôi phục mặc định → phím Nhảy trở lại như cũ")
	press_esc()
	await wait_frames(2)
	check(not km.visible and om.visible, "Esc → đóng bảng Đổi phím, về Cài đặt")
	press_esc()
	await wait_frames(2)
	check(not om.visible, "Esc → đóng Cài đặt")
	am.set_sfx_volume(0.8)

	print("== Chơi mới → Bản đồ thế giới")
	title.new_game_button.pressed.emit()
	await wait_frames(5)
	var sel := current_scene
	check(sel.scene_file_path == gm.LEVEL_SELECT_SCENE, "Chơi mới → Bản đồ thế giới")
	check(gm.has_progress(), "đã có tiến trình để Tiếp tục")
	check(sel.tiles.size() == 10, "có 10 màn")
	check(not sel.tiles[0].disabled, "màn 1 mở sẵn")
	var others_locked := true
	for i in range(1, 10):
		others_locked = others_locked and sel.tiles[i].disabled
	check(others_locked, "màn 2–10 còn khóa")
	check(sel.tiles[0].find_child("Status", true, false).text == "Bị chiếm", "màn 1: khu vực Bị chiếm")
	gm.unlock_up_to(1)
	await wait_frames(1)
	sel.tiles[1].pressed.emit()
	await wait_frames(2)
	check(current_scene == sel and sel._toast.text.contains("sắp ra mắt"), "màn chưa có scene → báo sắp ra mắt")
	gm.reset_progress()
	autoload("SaveManager").set_value("progress", "started", true)

	print("== Vào màn 1")
	sel.tiles[0].pressed.emit()
	await wait_frames(20)
	var level := current_scene
	check(level is Level and level.scene_file_path == gm.LEVELS[0]["scene"], "bấm màn 1 → màn Rừng rậm")
	var hud := gm.get_node("GameHud")
	check(hud.visible, "HUD trong màn hiện")
	var player: Node = get_nodes_in_group("player")[0]
	var health: PlayerHealth = player.get_node("Health")
	await wait_frames(3)
	check(hud.hp_label.text == "%d / %d" % [health.hp, health.max_hp], "thanh máu ghi Máu hiện tại / Máu tối đa (%s)" % hud.hp_label.text)
	var bar_rect: Rect2 = hud.find_child("HealthBar", true, false).get_global_rect()
	check(bar_rect.position.x < 40 and bar_rect.position.y < 40, "thanh máu ở góc trên trái")
	var gear_rect: Rect2 = hud.gear_button.get_global_rect()
	check(gear_rect.end.x > vp.x - 40 and gear_rect.position.y < 40, "nút bánh răng ở góc trên phải")
	health.damage(3, player.global_position + Vector3(1, 0, 0))
	await wait_frames(2)
	check(hud.hp_label.text == "%d / %d" % [health.max_hp - 3, health.max_hp], "trúng đòn → thanh máu giảm")

	print("== Tạm dừng")
	var pm := gm.get_node("PauseMenu")
	press_esc()
	await wait_frames(2)
	check(paused and pm.is_open(), "Esc → mọi thứ tạm dừng, menu hiện")
	var pause_buttons := [pm.resume_button, pm.checkpoint_button, pm.controls_button, pm.settings_button, pm.map_button]
	check(texts(pause_buttons) == ["Tiếp tục", "Chơi lại từ checkpoint", "Danh sách điều khiển", "Cài đặt", "Về bản đồ"],
			"5 lựa chọn theo GDD: %s" % ", ".join(texts(pause_buttons)))
	check(absf(pm.settings_button.get_global_rect().get_center().x - vp.x * 0.5) < 4.0, "các lựa chọn ở giữa màn hình")
	pm.resume_button.pressed.emit()
	await wait_frames(2)
	check(not paused and not pm.is_open(), "Tiếp tục → chơi tiếp, menu ẩn")
	hud.gear_button.pressed.emit()
	await wait_frames(2)
	check(paused and pm.is_open(), "bấm bánh răng → mở menu tạm dừng")
	pm.controls_button.pressed.emit()
	await wait_frames(2)
	check(pm.controls_menu.visible and pm.controls_menu.read_only, "Danh sách điều khiển → bảng phím (chỉ xem)")
	check(pm.controls_menu.key_buttons.is_empty() and pm.controls_menu._list.get_child_count() > 5, "liệt kê phím, không đổi được")
	press_esc()
	await wait_frames(2)
	check(not pm.controls_menu.visible and pm.is_open() and paused, "Esc → đóng danh sách, vẫn tạm dừng")
	pm.settings_button.pressed.emit()
	await wait_frames(2)
	check(pm.options_menu.visible, "Cài đặt trong menu tạm dừng")
	press_esc()
	await wait_frames(2)
	check(not pm.options_menu.visible and pm.is_open(), "Esc → đóng Cài đặt, vẫn tạm dừng")
	press_esc()
	await wait_frames(2)
	check(not paused and not pm.is_open(), "Esc lần nữa → chơi tiếp")

	print("== Chơi lại từ checkpoint")
	var lv: Level = current_scene
	var cp_pos: Vector3 = player.global_position + Vector3(4, 0, 0)
	lv.respawn_position = cp_pos  # giả lập vừa chạm checkpoint mới
	gm.toggle_pause()
	await wait_frames(2)
	pm.checkpoint_button.pressed.emit()
	await wait_frames(2)
	check(not paused and not pm.is_open(), "bấm Chơi lại từ checkpoint → hết tạm dừng")
	await wait_seconds(lv.respawn_delay + 0.3)
	check(player.global_position.distance_to(cp_pos) < 1.5, "Foxy về checkpoint mới nhất")
	check(health.hp == health.max_hp, "hồi đầy máu")

	print("== Hoàn thành màn")
	current_scene.level_completed.emit()
	await wait_frames(2)
	check(gm.unlocked_count == 2 and gm.is_level_completed(0), "hoàn thành màn 1 → mở khóa màn 2")
	await wait_seconds(gm.RETURN_DELAY + 0.5)
	check(current_scene.scene_file_path == gm.LEVEL_SELECT_SCENE, "sau khi hoàn thành → về Bản đồ thế giới")
	check(not current_scene.tiles[1].disabled, "ô màn 2 đã mở")
	check(current_scene.tiles[0].find_child("Status", true, false).text == "Đã hồi sinh", "màn 1: khu vực Đã hồi sinh")

	print("== Về bản đồ / Tiếp tục")
	current_scene.tiles[0].pressed.emit()
	await wait_frames(20)
	gm.toggle_pause()
	await wait_frames(2)
	pm.map_button.pressed.emit()
	await wait_frames(5)
	check(current_scene.scene_file_path == gm.LEVEL_SELECT_SCENE, "Về bản đồ → Bản đồ thế giới")
	check(not paused and not gm.get_node("GameHud").visible, "hết tạm dừng, ẩn HUD")
	current_scene.back_button.pressed.emit()
	await wait_frames(5)
	title = current_scene
	check(title.scene_file_path == gm.TITLE_SCENE, "Về menu chính")
	check(not title.continue_button.disabled, "đã có tiến trình → Tiếp tục bấm được")
	title.continue_button.pressed.emit()
	await wait_frames(5)
	check(current_scene.scene_file_path == gm.LEVEL_SELECT_SCENE and not current_scene.tiles[1].disabled, "Tiếp tục → giữ tiến trình")
	gm.go_to_title()
	await wait_frames(5)
	title = current_scene
	title.new_game_button.pressed.emit()
	await wait_frames(2)
	check(title.confirm_panel.visible and current_scene == title, "Chơi mới khi đã có tiến trình → hỏi xác nhận")
	title.confirm_panel.find_child("Cancel", true, false).pressed.emit()
	check(not title.confirm_panel.visible and gm.unlocked_count == 2, "Hủy → giữ nguyên tiến trình")
	title.new_game_button.pressed.emit()
	title.confirm_panel.find_child("Confirm", true, false).pressed.emit()
	await wait_frames(5)
	check(current_scene.scene_file_path == gm.LEVEL_SELECT_SCENE and gm.unlocked_count == 1, "xác nhận Chơi mới → về màn 1")

	autoload("SaveManager").clear()
	sm.reset_bindings()
	print("\nKẾT QUẢ: %d/%d đạt" % [_checks - _fails, _checks])
	quit(1 if _fails > 0 else 0)
