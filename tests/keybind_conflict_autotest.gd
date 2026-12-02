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


## Mọi sự kiện đã lưu của action, đúng thứ tự (phím chính trước). Hỗ trợ cả bản lưu cũ
## (một Dictionary) lẫn bản mới (Array event dictionary).
func saved_events(action: String) -> Array[String]:
	var out: Array[String] = []
	var d: Variant = root.get_node("SaveManager").get_value("keys", action, null)
	if d is Dictionary:
		out.append("%s:%d" % [d.get("type", "?"), int(d.get("code", 0))])
	elif d is Array:
		for entry: Variant in d:
			if entry is Dictionary:
				out.append("%s:%d" % [entry.get("type", "?"), int(entry.get("code", 0))])
	return out


func saved_key(action: String) -> String:
	var events := saved_events(action)
	return events[0] if not events.is_empty() else ""


## Mọi phím của action, giữ đúng thứ tự (phím chính trước) – dùng so cả bộ chính lẫn phụ.
func events_of(action: String) -> Array[String]:
	var out: Array[String] = []
	for ev: InputEvent in InputMap.action_get_events(action):
		var k := input_key(ev)
		if not k.is_empty():
			out.append(k)
	return out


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

	# --- Chủ phím không đổi phím được: từ chối rõ ràng, không đụng phím nào ----
	print("== Chủ phím không đổi phím được")
	var jump_before_refusal := events_of("jump")
	var attack2_before := events_of("attack2")
	var saved_jump_before := saved_events("jump")
	jump_row.button.pressed.emit()
	await frames(1)
	root.push_input(key_event(KEY_I))
	await frames(2)
	check(events_of("jump") == jump_before_refusal,
		"Nhảy giữ nguyên phím khi chủ phím không đổi được: %s" % str(events_of("jump")))
	check(events_of("attack2") == attack2_before and attack2_before == ["key:%d" % KEY_I],
		"attack2 giữ nguyên phím I: %s" % str(events_of("attack2")))
	check(saved_events("jump") == saved_jump_before,
		"không ghi đè dữ liệu lưu khi bị từ chối (%s)" % str(saved_events("jump")))
	check(options.keybinds.notice.visible and options.keybinds.notice.text.contains("attack2")
			and options.keybinds.notice.text.contains("giữ nguyên"),
		"overlay giải thích vì sao không đổi được: %s" % options.keybinds.notice.text)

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
	# Khôi phục đúng như mở lại game: InputMap nạp lại toàn bộ từ Project Settings rồi
	# SettingsManager mới áp dữ liệu đã lưu (không xóa tay từng action như bản test cũ).
	InputMap.load_from_project_settings()
	var fresh: Node = load("res://autoload/settings_manager.gd").new()
	root.add_child(fresh)
	await frames(2)
	check(primary_key("jump") == "key:%d" % KEY_SPACE and primary_key("attack") == "mouse:%d" % MOUSE_BUTTON_RIGHT,
		"mở lại game khôi phục đúng hai phím đã đổi chỗ")
	check(events_of("jump") == ["key:%d" % KEY_SPACE, "key:%d" % KEY_K],
		"Nhảy khôi phục đúng cả phím phụ K: %s" % str(events_of("jump")))
	check(events_of("dash") == ["mouse:%d" % MOUSE_BUTTON_LEFT],
		"Lướt khôi phục đúng bộ phím đã lưu, không lấy lại Chuột phải của Project Settings: %s"
			% str(events_of("dash")))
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

	# --- Chủ phím phụ: đổi phím phụ phải lưu cả bộ, sống qua lần mở game sau ----
	print("== Chủ phím phụ sống qua lần mở game sau")
	sm.reset_bindings()
	check(events_of("jump") == ["key:%d" % KEY_SPACE, "key:%d" % KEY_K]
			and events_of("dash") == ["key:%d" % KEY_SHIFT, "mouse:%d" % MOUSE_BUTTON_RIGHT],
		"khởi đầu: Nhảy [Phím cách, K], Lướt [Shift, Chuột phải]")
	owner = sm.rebind("jump", mouse_event(MOUSE_BUTTON_RIGHT))
	check(owner == &"dash", "Nhảy lấy Chuột phải (phím phụ của Lướt), nhận %s" % str(owner))
	check(events_of("jump") == ["mouse:%d" % MOUSE_BUTTON_RIGHT, "key:%d" % KEY_K],
		"Nhảy nhận Chuột phải và giữ K: %s" % str(events_of("jump")))
	check(events_of("dash") == ["key:%d" % KEY_SPACE],
		"Lướt nhận phím chính cũ của Nhảy và mất Chuột phải: %s" % str(events_of("dash")))
	check(saved_events("jump") == ["mouse:%d" % MOUSE_BUTTON_RIGHT, "key:%d" % KEY_K],
		"lưu nguyên bộ phím của Nhảy: %s" % str(saved_events("jump")))
	check(saved_events("dash") == ["key:%d" % KEY_SPACE],
		"lưu nguyên bộ phím của Lướt (không có Chuột phải): %s" % str(saved_events("dash")))
	InputMap.load_from_project_settings()
	fresh = load("res://autoload/settings_manager.gd").new()
	root.add_child(fresh)
	await frames(2)
	check(events_of("jump") == ["mouse:%d" % MOUSE_BUTTON_RIGHT, "key:%d" % KEY_K],
		"mở lại game: Nhảy vẫn đúng [Chuột phải, K]: %s" % str(events_of("jump")))
	check(events_of("dash") == ["key:%d" % KEY_SPACE],
		"mở lại game: Lướt vẫn đúng [Phím cách], không lấy lại Chuột phải: %s" % str(events_of("dash")))
	check(duplicate_inputs().is_empty(),
		"mở lại game: không action nào giữ Chuột phải hai lần: %s" % str(duplicate_inputs()))
	fresh.queue_free()
	await frames(2)
	fresh = null

	# --- Bản lưu cũ (một Dictionary) vẫn đọc được ------------------------------
	print("== Bản lưu cũ một Dictionary")
	sm.reset_bindings()
	save.set_value("keys", "jump", {"type": "key", "code": KEY_H})
	InputMap.load_from_project_settings()
	fresh = load("res://autoload/settings_manager.gd").new()
	root.add_child(fresh)
	await frames(2)
	check(primary_key("jump") == "key:%d" % KEY_H and events_of("jump") == ["key:%d" % KEY_H, "key:%d" % KEY_K],
		"bản lưu cũ chỉ có phím chính vẫn nạp được, giữ phím phụ Project Settings: %s"
			% str(events_of("jump")))
	check(duplicate_inputs().is_empty(), "bản lưu cũ không sinh input trùng")
	fresh.queue_free()
	await frames(2)
	fresh = null

	sm.reset_bindings()
	save.clear()
	print("\nKẾT QUẢ: %d PASS, %d FAIL" % [_checks - _fails, _fails])
	print("DONE fails=%d" % _fails)
	quit(1 if _fails > 0 else 0)