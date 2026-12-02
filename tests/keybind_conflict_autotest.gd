extends SceneTree

## Kiểm tra tự động chính sách đổi phím trùng (ticket 06):
## - Trùng phím bàn phím → đổi chỗ phím chính hai hành động, báo hành động cũ trong overlay.
## - Trùng nút chuột → đổi chỗ, kể cả khi hành động kia giữ nút đó ở phím phụ.
## - Đổi phím về đúng phím chính hiện tại của chính nó → không làm gì.
## - Esc lúc đang chờ → giữ nguyên cả hai hành động.
## - Trạng thái đã đổi chỗ được lưu và khôi phục khi mở lại game.
## Chạy: godot --headless --fixed-fps 60 --path . --script res://tests/keybind_conflict_autotest.gd

var _fails := 0
var _checks := 0
var sm: Node


func check(cond: bool, msg: String) -> void:
	_checks += 1
	if cond:
		print("  OK   ", msg)
	else:
		_fails += 1
		print("  FAIL ", msg)


func frames(n: int) -> void:
	for i in n:
		await process_frame


func key_event(code: Key) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.pressed = true
	return ev


func mouse_event(button: MouseButton) -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	ev.pressed = true
	return ev


## Khóa so sánh một sự kiện input (bàn phím / chuột) để dò trùng giữa các hành động.
func input_key(ev: InputEvent) -> String:
	if ev is InputEventKey:
		return "key:%d" % ev.physical_keycode
	if ev is InputEventMouseButton:
		return "mouse:%d" % ev.button_index
	return ""


## Danh sách input bị hai hành động trở lên cùng dùng (mọi phím, không chỉ phím chính).
func duplicate_inputs() -> Array[String]:
	var seen := {}
	var dups: Array[String] = []
	for entry: Array in sm.rebindable_actions():
		var action: String = entry[0]
		for ev: InputEvent in InputMap.action_get_events(action):
			var k := input_key(ev)
			if k.is_empty():
				continue
			if seen.has(k) and seen[k] != action:
				dups.append("%s: %s / %s" % [k, seen[k], action])
			else:
				seen[k] = action
	return dups


func primary_key(action: String) -> String:
	var ev: InputEvent = sm.primary_event(action)
	return input_key(ev) if ev != null else ""


func saved_key(action: String) -> String:
	var d: Variant = root.get_node("SaveManager").get_value("keys", action, null)
	if d is Dictionary:
		return "%s:%d" % [d.get("type", "?"), int(d.get("code", 0))]
	return ""


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	sm = root.get_node("SettingsManager")
	var save := root.get_node("SaveManager")
	save.clear()
	sm.reset_bindings()
	await frames(1)

	check(sm.primary_event("jump") != null and input_key(sm.primary_event("jump")) == "key:%d" % KEY_SPACE,
		"phím Nhảy mặc định là Phím cách")
	check(input_key(sm.primary_event("attack")) == "mouse:%d" % MOUSE_BUTTON_LEFT,
		"phím Đánh thường mặc định là Chuột trái")

	# --- Trùng phím bàn phím: Đánh thường lấy Phím cách của Nhảy --------------
	print("== Trùng phím bàn phím")
	var owner = sm.rebind("attack", key_event(KEY_SPACE))
	check(owner == &"jump", "rebind trả về hành động đang giữ phím (Nhảy), nhận %s" % str(owner))
	check(primary_key("attack") == "key:%d" % KEY_SPACE, "Đánh thường nhận Phím cách")
	check(primary_key("jump") == "mouse:%d" % MOUSE_BUTTON_LEFT,
		"Nhảy nhận lại phím chính cũ của Đánh thường (Chuột trái)")
	check(duplicate_inputs().is_empty(), "không còn input nào bị hai hành động dùng: %s" % str(duplicate_inputs()))
	check(saved_key("attack") == "key:%d" % KEY_SPACE and saved_key("jump") == "mouse:%d" % MOUSE_BUTTON_LEFT,
		"lưu cả hai phía sau khi đổi chỗ")

	# --- Trùng nút chuột: Nhảy lấy Chuột phải (phím phụ của Lướt) --------------
	print("== Trùng nút chuột")
	check(input_key(InputMap.action_get_events("dash")[1]) == "mouse:%d" % MOUSE_BUTTON_RIGHT,
		"Lướt đang giữ Chuột phải ở phím phụ")
	owner = sm.rebind("jump", mouse_event(MOUSE_BUTTON_RIGHT))
	check(owner == &"dash", "rebind chuột trả về hành động giữ nút (Lướt), nhận %s" % str(owner))
	check(primary_key("jump") == "mouse:%d" % MOUSE_BUTTON_RIGHT, "Nhảy nhận Chuột phải")
	check(primary_key("dash") == "mouse:%d" % MOUSE_BUTTON_LEFT,
		"Lướt nhận lại phím chính cũ của Nhảy (Chuột trái)")
	check(duplicate_inputs().is_empty(),
		"phím phụ trùng cũng bị gỡ khỏi Lướt: %s" % str(duplicate_inputs()))
	var jump_events := InputMap.action_get_events("jump").size()
	check(jump_events == 2, "Nhảy vẫn giữ phím phụ K (2 phím)")

	# --- Tự đổi về đúng phím chính của mình → không làm gì ---------------------
	print("== Tự đổi phím")
	var before_jump := primary_key("jump")
	var before_saved := saved_key("jump")
	owner = sm.rebind("jump", mouse_event(MOUSE_BUTTON_RIGHT))
	check(owner == &"", "tự đổi phím trả về rỗng, nhận %s" % str(owner))
	check(primary_key("jump") == before_jump and saved_key("jump") == before_saved,
		"tự đổi phím không đổi phím chính lẫn dữ liệu lưu")
	check(duplicate_inputs().is_empty(), "tự đổi phím không sinh input trùng")

	# --- Overlay: báo hành động đang giữ phím, Esc giữ nguyên hai hành động ----
	print("== Overlay và hủy bằng Esc")
	var scene: PackedScene = load("res://ui/options/options_screen.tscn")
	var options: Control = scene.instantiate()
	root.add_child(options)
	await frames(2)
	options.open()
	await frames(1)
	options.panel.keys_button.pressed.emit()
	await frames(1)
	var jump_row: KeybindRow = options.keybinds.get_row(&"jump")
	var attack_row: KeybindRow = options.keybinds.get_row(&"attack")
	check(jump_row != null and attack_row != null, "overlay có hàng Nhảy và Đánh thường")
	jump_row.button.pressed.emit()
	await frames(1)
	root.push_input(key_event(KEY_SPACE))
	await frames(2)
	check(primary_key("jump") == "key:%d" % KEY_SPACE and primary_key("attack") == "mouse:%d" % MOUSE_BUTTON_RIGHT,
		"đổi phím trên overlay cũng đổi chỗ hai hành động")
	check(options.keybinds.notice.visible and not options.keybinds.notice.text.is_empty()
			and options.keybinds.notice.text.contains("Đánh thường"),
		"overlay báo hành động đang giữ phím: %s" % options.keybinds.notice.text)
	check(duplicate_inputs().is_empty(), "overlay không để lại input trùng: %s" % str(duplicate_inputs()))

	var jump_after_swap := primary_key("jump")
	var attack_after_swap := primary_key("attack")
	var jump_count_before_cancel := InputMap.action_get_events("jump").size()
	jump_row.button.pressed.emit()
	await frames(1)
	root.push_input(key_event(KEY_ESCAPE))
	await frames(2)
	check(primary_key("jump") == jump_after_swap and primary_key("attack") == attack_after_swap,
		"Esc lúc chờ giữ nguyên cả hai hành động")
	check(InputMap.action_get_events("jump").size() == jump_count_before_cancel,
		"Esc không làm mất phím phụ của Nhảy")
	check(not options.keybinds.notice.visible and options.keybinds.notice.text.is_empty(),
		"Esc xóa thông báo trùng phím")

	# --- Lưu và khôi phục khi mở lại game -------------------------------------
	print("== Lưu và khôi phục")
	var saved_jump := saved_key("jump")
	var saved_attack := saved_key("attack")
	check(saved_jump == "key:%d" % KEY_SPACE and saved_attack == "mouse:%d" % MOUSE_BUTTON_RIGHT,
		"trạng thái đổi chỗ đã lưu (%s / %s)" % [saved_jump, saved_attack])
	InputMap.action_erase_events("jump")
	InputMap.action_erase_events("attack")
	var fresh: Node = load("res://autoload/settings_manager.gd").new()
	root.add_child(fresh)
	await frames(2)
	check(primary_key("jump") == "key:%d" % KEY_SPACE and primary_key("attack") == "mouse:%d" % MOUSE_BUTTON_RIGHT,
		"mở lại game khôi phục đúng hai phím đã đổi chỗ")
	check(duplicate_inputs().is_empty(), "sau khi khôi phục không có input trùng")
	fresh.queue_free()
	options.queue_free()
	await frames(3)
	fresh = null
	options = null
	scene = null
	jump_row = null
	attack_row = null
	await frames(2)
	sm.reset_bindings()
	save.clear()
	print("\nKẾT QUẢ: %d PASS, %d FAIL" % [_checks - _fails, _fails])
	quit(1 if _fails > 0 else 0)