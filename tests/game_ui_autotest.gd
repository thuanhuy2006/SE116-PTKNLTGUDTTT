extends SceneTree

## Kiểm tra tự động luồng UI theo GDD 8.1 – 8.3:
##   Menu chính (Chơi mới / Tiếp tục / Cài đặt / Thoát) → Bản đồ thế giới (10 màn, mở khóa dần) → vào màn;
##   Cài đặt: âm lượng, độ rung, toàn màn hình, đổi phím. (HUD / menu tạm dừng không thuộc nhánh này.)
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


## Vào màn qua menu có màn tải (LoadingScreen mờ dần 0,3 s rồi mới nạp) – chờ tới khi màn tải đóng, GameManager đã nối màn
func wait_level_loaded() -> void:
	await wait_frames(2)
	var gm := root.get_node_or_null("GameManager")
	var n := 0
	while gm != null and bool(gm.call("is_loading_open")) and n < 1800:
		await process_frame
		n += 1
	await wait_frames(5)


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
	var new_game_button = title.menu.get_button(&"NewGameButton")
	var continue_button = title.menu.get_button(&"ContinueButton")
	var endless_button = title.menu.get_button(&"EndlessModeButton")
	var settings_button = title.menu.get_button(&"SettingsButton")
	var exit_button = title.menu.get_button(&"ExitButton")
	var menu_buttons := [new_game_button, continue_button, endless_button, settings_button, exit_button]
	check(texts(menu_buttons) == ["Chơi mới", "Tiếp tục", "Chế độ Vô Tận", "Cài đặt", "Thoát"], "5 nút (GDD + Chế độ Vô Tận): %s" % ", ".join(texts(menu_buttons)))
	var ng_rect: Rect2 = new_game_button.get_global_rect()
	check(ng_rect.position.x > vp.x * 0.5 and absf(ng_rect.end.x - (vp.x - 48.0)) < 4.0,
		"cột nút neo phải màn hình (cách mép phải 48 px)")
	check(continue_button.disabled, "chưa có tiến trình → Tiếp tục bị mờ")
	check(exit_button.pressed.is_connected(gm.quit_game), "nút Thoát đóng trò chơi")
	settings_button.mouse_entered.emit()
	await wait_frames(1)
	check(title.get_viewport().gui_get_focus_owner() == settings_button,
		"di chuột vào nút đổi focus thực sang nút đó")
	continue_button.mouse_entered.emit()
	await wait_frames(1)
	check(title.get_viewport().gui_get_focus_owner() == settings_button,
		"di chuột qua nút bị mờ không cướp focus")
	settings_button.mouse_exited.emit()
	await wait_frames(1)
	check(title.get_viewport().gui_get_focus_owner() == settings_button
		and title.menu.get_node("%ActiveIndicator").visible,
		"rời chuột khỏi cụm menu giữ nguyên focus và chỉ báo")
	var accept_ev := InputEventAction.new()
	accept_ev.action = "ui_accept"
	accept_ev.pressed = true
	root.push_input(accept_ev)
	await wait_frames(1)
	var accept_rel := InputEventAction.new()
	accept_rel.action = "ui_accept"
	accept_rel.pressed = false
	root.push_input(accept_rel)
	await wait_frames(2)
	check(title.options_screen.visible,
		"nhấn Enter kích hoạt đúng nút đang hover/focus (Cài đặt)")
	press_esc()
	await wait_frames(2)
	check(not title.options_screen.visible,
		"Esc đóng Cài đặt sau khi kiểm tra Enter")

	print("== Cấu trúc Cài đặt")
	var options_scene := load("res://ui/options/options_screen.tscn") as PackedScene
	check(options_scene != null, "load được options_screen.tscn")
	var options_probe = options_scene.instantiate() if options_scene != null else null
	check(options_probe != null and options_probe.get_node_or_null("Center/OptionsPanel") != null,
		"options_screen.tscn chứa panel dựng sẵn trong scene")
	if options_probe != null:
		options_probe.free()

	print("== Cài đặt")
	settings_button.pressed.emit()
	await wait_frames(2)
	var om = title.options_screen
	check(om.visible, "bấm Cài đặt → bảng Cài đặt hiện")
	check(is_equal_approx(om.panel.music.slider.value, am.music_volume * 100.0)
		and is_equal_approx(om.panel.sfx.slider.value, am.sfx_volume * 100.0)
		and is_equal_approx(om.panel.shake.slider.value, sm.screen_shake * 100.0),
		"mở Cài đặt → slider nhận giá trị hiện tại từ manager")
	check(om.panel.fullscreen.button.button_pressed == sm.fullscreen,
		"nút Toàn màn hình nhận trạng thái hiện tại")
	var saved_music_vol: float = am.music_volume
	var saved_fs: bool = sm.fullscreen
	if "music_value" in om.panel and "fullscreen_on" in om.panel:
		om.panel.music_value = 42.0
		om.panel.fullscreen_on = not saved_fs
		check(is_equal_approx(om.panel.music.slider.value, 42.0)
			and om.panel.fullscreen.button.button_pressed == not saved_fs
			and is_equal_approx(am.music_volume, saved_music_vol)
			and sm.fullscreen == saved_fs,
			"sửa export panel đẩy xuống control con không kích hoạt AudioManager / SettingsManager")
		om.panel.music_value = saved_music_vol * 100.0
		om.panel.fullscreen_on = saved_fs
	else:
		check(false, "sửa export panel đẩy xuống control con không kích hoạt AudioManager / SettingsManager")
	om.panel.music.slider.value = 30.0
	om.panel.sfx.slider.value = 0.0
	om.panel.shake.slider.value = 50.0
	check(is_equal_approx(am.music_volume, 0.3), "kéo Nhạc nền → âm lượng nhạc 30%")
	check(AudioServer.is_bus_mute(AudioServer.get_bus_index("SFX")), "Hiệu ứng âm thanh 0% → tắt tiếng bus SFX")
	check(absf(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Music")) - linear_to_db(0.3)) < 0.01, "bus Music đổi âm lượng")
	check(is_equal_approx(sm.screen_shake, 0.5), "Độ rung màn hình 50%")
	var fs_before: bool = sm.fullscreen
	om.panel.fullscreen.button.button_pressed = not fs_before
	check(sm.fullscreen == not fs_before, "bật / tắt Toàn màn hình")
	check("on" in om.panel.fullscreen and om.panel.fullscreen.on == not fs_before,
		"ToggleRow.on đồng bộ theo tương tác Toàn màn hình")
	om.panel.fullscreen.button.button_pressed = fs_before
	var saved_shake = autoload("SaveManager").get_value("settings", "screen_shake", -1.0)
	check(saved_shake is float and is_equal_approx(saved_shake, 0.5), "cài đặt được lưu (%s)" % str(saved_shake))

	print("== Đổi phím")
	var keybind_scene := load("res://ui/options/keybind_overlay.tscn") as PackedScene
	check(keybind_scene != null, "load được keybind_overlay.tscn")
	var keybind_probe = keybind_scene.instantiate() if keybind_scene != null else null
	var rows_probe = keybind_probe.get_node_or_null("Center/Panel/Content/Scroll/Pad/Rows") if keybind_probe != null else null
	check(rows_probe != null and rows_probe.get_child_count() == 13,
		"keybind_overlay.tscn chứa 11 hành động + 2 hàng cố định")
	if keybind_probe != null:
		keybind_probe.free()
	om.panel.keys_button.pressed.emit()
	await wait_frames(2)
	var km = om.keybinds  # không khai kiểu: tránh biên dịch lớp UI trước khi autoload sẵn sàng
	check(km.visible, "bấm Đổi phím → bảng Đổi phím hiện")
	var jump_row = km.get_row(&"jump")
	var attack_row = km.get_row(&"attack")
	check(jump_row != null and attack_row != null, "có các hành động Nhảy, Đánh thường…")
	check(om.get_viewport().gui_get_focus_owner() == km.done_button, "mở bảng Đổi phím → focus vào nút Xong")
	var jump_count := InputMap.action_get_events("jump").size()
	jump_row.button.pressed.emit()
	await wait_frames(1)
	check(jump_row.button.text == "Nhấn phím mới…" and "binding_text" in jump_row and jump_row.binding_text == "Nhấn phím mới…",
		"chờ nhấn phím mới")
	attack_row.button.pressed.emit()
	await wait_frames(1)
	check(jump_row.button.text == sm.binding_text("jump") and attack_row.button.text == "Nhấn phím mới…",
		"đổi hàng khi đang chờ → hàng cũ khôi phục, hàng mới hiện chờ")
	jump_row.button.pressed.emit()
	await wait_frames(1)
	check(attack_row.button.text == sm.binding_text("attack") and jump_row.button.text == "Nhấn phím mới…",
		"đổi lại hàng Nhảy → chỉ hàng Nhảy chờ")
	press_key(KEY_M)
	await wait_frames(2)
	check(InputMap.action_get_events("jump")[0].physical_keycode == KEY_M, "phím Nhảy đổi thành M")
	check(jump_row.button.text.begins_with("M") and "binding_text" in jump_row and jump_row.binding_text == jump_row.button.text,
		"ô phím hiện M (%s)" % jump_row.button.text)
	check(InputMap.action_get_events("jump").size() == jump_count, "giữ các phím phụ của Nhảy")
	attack_row.button.pressed.emit()
	await wait_frames(1)
	press_key(KEY_ESCAPE)
	await wait_frames(2)
	check(km.visible and attack_row.button.text != "Nhấn phím mới…", "Esc khi đang chờ → hủy, giữ phím cũ")
	km.reset_button.pressed.emit()
	await wait_frames(2)
	check(InputMap.action_get_events("jump")[0].physical_keycode != KEY_M, "Khôi phục mặc định → phím Nhảy trở lại như cũ")
	press_esc()
	await wait_frames(2)
	check(not km.visible and om.visible, "Esc → đóng bảng Đổi phím, về Cài đặt")
	check(om.get_viewport().gui_get_focus_owner() == om.panel.keys_button,
		"đóng bảng Đổi phím → focus về nút Đổi phím")
	om.panel.done_button.pressed.emit()
	await wait_frames(2)
	check(not om.visible, "Xong → đóng Cài đặt")
	settings_button.pressed.emit()
	await wait_frames(2)
	check(om.visible, "mở lại Cài đặt để kiểm tra Esc")
	press_esc()
	await wait_frames(2)
	check(not om.visible, "Esc → đóng Cài đặt")
	am.set_sfx_volume(0.8)

	print("== Chơi mới → Bản đồ thế giới")
	new_game_button.pressed.emit()
	await wait_frames(5)
	var sel := current_scene
	check(sel.scene_file_path == gm.LEVEL_SELECT_SCENE, "Chơi mới → Bản đồ thế giới")
	check(not gm.has_progress(), "chưa chọn màn → chưa lưu tiến trình để Tiếp tục")
	var grid: GridContainer = sel.tiles[0].get_parent()
	var preview_left := false
	for child in grid.get_children():
		var code_label: Label = child.find_child("Code", true, false)
		var name_label: Label = child.find_child("LevelName", true, false)
		preview_left = preview_left or code_label.text == "Preview" or name_label.text == "Preview"
	check(grid.get_child_count() == gm.LEVELS.size() and sel.tiles.size() == gm.LEVELS.size()
			and not preview_left, "lưới runtime đúng %d ô theo LEVELS, không còn Preview" % gm.LEVELS.size())
	check(not sel.tiles[0].disabled, "màn 1 mở sẵn")
	var others_locked := true
	for i in range(1, gm.LEVELS.size()):
		others_locked = others_locked and sel.tiles[i].disabled
	check(others_locked, "các màn sau còn khóa")
	check(sel.tiles[0].find_child("Status", true, false).text == "Bị chiếm", "màn 1: khu vực Bị chiếm")
	check(sel.tiles[2].disabled, "màn 3 còn khóa")
	sel.tiles[2].pressed.emit()
	await wait_frames(1)
	check(current_scene == sel and sel.notice.text == "", "ô khóa không báo sắp ra mắt")
	gm.unlock_up_to(1)
	await wait_frames(1)
	check(not sel.tiles[1].disabled and sel.tiles[2].disabled and sel.tiles[3].disabled,
			"mở tới map 2 → ô Sa mạc mở, Đầm lầy + Núi còn khóa")
	gm.unlock_up_to(2)
	await wait_frames(1)
	check(not sel.tiles[2].disabled and sel.tiles[3].disabled,
			"mở tới map 3 → Đầm lầy mở, Núi còn khóa")
	gm.unlock_up_to(3)
	await wait_frames(1)
	check(not sel.tiles[3].disabled, "mở tới map 4 → Núi mở")
	var all_scenes := true
	for i in gm.LEVELS.size():
		all_scenes = all_scenes and gm.has_scene(i)
	check(gm.LEVELS.size() == 4 and all_scenes, "4 map: Rừng rậm, Sa mạc, Đầm lầy, Núi – đều có scene")
	gm.reset_progress()

	print("== Vào màn 1")
	sel.tiles[0].pressed.emit()
	await wait_level_loaded()
	var level := current_scene
	check(gm.has_progress(), "vào màn 1 → đã có tiến trình để Tiếp tục")
	check(level is Level and level.scene_file_path == gm.LEVELS[0]["scene"], "bấm màn 1 → màn Rừng rậm")
	var player: Node = get_nodes_in_group("player")[0]
	check(player != null, "màn có Foxy")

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
	await wait_level_loaded()
	gm.go_to_level_select()
	await wait_frames(5)
	check(current_scene.scene_file_path == gm.LEVEL_SELECT_SCENE, "từ màn chơi về Bản đồ thế giới")
	press_esc()
	await wait_frames(5)
	check(current_scene.scene_file_path == gm.TITLE_SCENE, "Esc → về màn hình tiêu đề")
	gm.go_to_level_select()
	await wait_frames(5)
	current_scene.back_button.pressed.emit()
	await wait_frames(5)
	title = current_scene
	check(title.scene_file_path == gm.TITLE_SCENE, "Về màn hình tiêu đề")
	check(not title.menu.get_button(&"ContinueButton").disabled, "đã có tiến trình → Tiếp tục bấm được")
	title.menu.get_button(&"ContinueButton").pressed.emit()
	await wait_frames(5)
	check(current_scene.scene_file_path == gm.LEVEL_SELECT_SCENE and not current_scene.tiles[1].disabled, "Tiếp tục → giữ tiến trình")
	gm.go_to_title()
	await wait_frames(5)
	title = current_scene
	title.menu.get_button(&"NewGameButton").pressed.emit()
	await wait_frames(2)
	check(title.confirm_overlay.visible and current_scene == title, "Chơi mới khi đã có tiến trình → hỏi xác nhận")
	title.confirm_overlay.cancel_button.pressed.emit()
	check(not title.confirm_overlay.visible and gm.unlocked_count == 2, "Hủy → giữ nguyên tiến trình")
	title.menu.get_button(&"NewGameButton").pressed.emit()
	title.confirm_overlay.confirm_button.pressed.emit()
	await wait_frames(5)
	check(current_scene.scene_file_path == gm.LEVEL_SELECT_SCENE and gm.unlocked_count == 1, "xác nhận Chơi mới → về màn 1")

	autoload("SaveManager").clear()
	sm.reset_bindings()
	print("\nKẾT QUẢ: %d/%d đạt" % [_checks - _fails, _checks])
	quit(1 if _fails > 0 else 0)
