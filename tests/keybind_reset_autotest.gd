extends SceneTree

## Kiểm tra tự động đặt lại phím (ticket 07):
## - `reset_action()` chỉ trả MỘT hành động về phím trong Project Settings; hành động khác,
##   kể cả phím phụ và phím đã đổi của hành động khác, giữ nguyên.
## - `reset_bindings()` vẫn trả TẤT CẢ hành động về phím gốc.
## - Mỗi hàng trong bảng đổi phím có nút "Mặc định" bấm được và chỉ đặt lại đúng hàng đó.
## - Bấm "Mặc định" lúc đang chờ phím thì hủy lần chờ, không biến cú bấm thành phím mới.
## - Esc lúc đang chờ phím giữ nguyên phím hiện tại.
## - Phím tự đổi, phím đặt lại riêng và phím đặt lại tất cả đều sống qua lần mở game sau.
## Chạy: godot --headless --fixed-fps 60 --path . --script res://tests/keybind_reset_autotest.gd

var _fails := 0
var _checks := 0
var sm: Node
## Hàng Nhảy nằm trong vùng cuộn nhìn thấy được nên bấm chuột thật lên nút của nó được.
const CLICK_ACTION := "jump"
## Phím tự đổi dùng trong bài: H / P / X / Y, đều không trùng phím mặc định nào của game.
const CUSTOM_FIRST := KEY_H
const CUSTOM_SECOND := KEY_P
const CUSTOM_THIRD := KEY_X
const CUSTOM_FOURTH := KEY_Y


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


## Khóa so sánh một sự kiện input (bàn phím / chuột) để đối chiếu với Project Settings.
func input_key(ev: InputEvent) -> String:
	if ev is InputEventKey:
		return "key:%d" % ev.physical_keycode
	if ev is InputEventMouseButton:
		return "mouse:%d" % ev.button_index
	return ""


## Mọi phím của action, đã sắp xếp – dùng để so cả bộ phím chính lẫn phím phụ.
func events_of(action: String) -> Array[String]:
	var out: Array[String] = []
	for ev: InputEvent in InputMap.action_get_events(action):
		var k := input_key(ev)
		if not k.is_empty():
			out.append(k)
	out.sort()
	return out


## Bộ phím mà Project Settings quy định cho action (nguồn sự thật của "phím gốc").
func default_events(action: String) -> Array[String]:
	var out: Array[String] = []
	var setting: Variant = ProjectSettings.get_setting("input/" + action)
	if setting is Dictionary:
		for ev: InputEvent in setting["events"]:
			var k := input_key(ev)
			if not k.is_empty():
				out.append(k)
	out.sort()
	return out


func primary_key(action: String) -> String:
	var ev: InputEvent = sm.primary_event(action)
	return input_key(ev) if ev != null else ""


## Phím chính (sự kiện đầu tiên) mà Project Settings quy định cho action.
func default_primary(action: String) -> String:
	var setting: Variant = ProjectSettings.get_setting("input/" + action)
	if setting is Dictionary:
		for ev: InputEvent in setting["events"]:
			var k := input_key(ev)
			if not k.is_empty():
				return k
	return ""


func saved_key(action: String) -> String:
	var events := saved_events(action)
	return events[0] if not events.is_empty() else ""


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


## Bấm chuột trái thật vào một điểm trên màn hình (như người chơi bấm nút).
## `push_input(..., true)` dùng toạ độ viewport, cùng hệ với `Control.get_global_rect()`.
func click_at(pos: Vector2) -> void:
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = pos
	press.global_position = pos
	root.push_input(press, true)
	var release := press.duplicate() as InputEventMouseButton
	release.pressed = false
	root.push_input(release, true)


## Giả lập mở lại game: InputMap nạp lại từ Project Settings rồi SettingsManager mới áp phím đã lưu.
func restart_manager() -> Node:
	InputMap.load_from_project_settings()
	var fresh: Node = load("res://autoload/settings_manager.gd").new()
	root.add_child(fresh)
	await frames(2)
	return fresh


## Mọi input bị hai hành động trở lên cùng dùng (mọi phím, không chỉ phím chính).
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


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	sm = root.get_node("SettingsManager")
	var save := root.get_node("SaveManager")
	save.clear()
	sm.reset_bindings()
	await frames(1)

	check(events_of("attack") == default_events("attack") and primary_key("attack") == "mouse:1",
		"Đánh thường khởi đầu đúng phím gốc (Chuột trái)")
	check(events_of("jump") == default_events("jump") and events_of("jump").size() == 2,
		"Nhảy khởi đầu đúng hai phím gốc (Phím cách + K)")

	# --- Đặt lại riêng một hành động, hành động khác giữ nguyên -----------------
	print("== Đặt lại riêng một hành động")
	sm.rebind("attack", key_event(CUSTOM_FIRST))
	sm.rebind("dash", key_event(CUSTOM_SECOND))
	check(primary_key("attack") == "key:%d" % CUSTOM_FIRST and primary_key("dash") == "key:%d" % CUSTOM_SECOND,
		"hai hành động đã đổi phím riêng (%s / %s)" % [primary_key("attack"), primary_key("dash")])
	check(saved_key("attack") == "key:%d" % CUSTOM_FIRST, "phím tự đổi được lưu")

	var signals := [0]
	var on_changed := func() -> void: signals[0] += 1
	sm.bindings_changed.connect(on_changed)
	var dash_before := events_of("dash")
	var jump_before := events_of("jump")
	var reset_ok: bool = sm.reset_action("attack")
	sm.bindings_changed.disconnect(on_changed)
	check(reset_ok, "reset_action() trả true cho hành động đổi phím được")
	check(events_of("attack") == default_events("attack") and primary_key("attack") == "mouse:1",
		"Đánh thường về đúng phím gốc (Chuột trái)")
	check(signals[0] == 1, "reset_action() phát bindings_changed đúng một lần (%d)" % signals[0])
	check(events_of("dash") == dash_before and primary_key("dash") == "key:%d" % CUSTOM_SECOND,
		"Lướt giữ phím tự đổi sau khi đặt lại hành động khác")
	check(events_of("jump") == jump_before, "Nhảy không bị đụng tới")
	check(saved_key("attack").is_empty(), "xóa dữ liệu lưu của hành động vừa đặt lại")
	check(saved_key("dash") == "key:%d" % CUSTOM_SECOND, "giữ dữ liệu lưu của hành động khác")

	# --- Đặt lại khôi phục cả phím phụ mặc định --------------------------------
	print("== Đặt lại giữ phím phụ gốc")
	sm.rebind("jump", key_event(CUSTOM_THIRD))
	var jump_custom: Array[String] = ["key:%d" % KEY_K, "key:%d" % CUSTOM_THIRD]
	check(events_of("jump") == jump_custom,
		"Nhảy sau khi đổi giữ phím phụ K: %s" % str(events_of("jump")))
	sm.reset_action("jump")
	check(events_of("jump") == default_events("jump"),
		"Nhảy về đúng bộ phím gốc (Phím cách + K): %s" % str(events_of("jump")))

	# --- Đặt lại không được tạo phím chính trùng ------------------------------
	print("== Đặt lại không tạo phím chính trùng")
	# Đánh thường lấy Phím cách của Nhảy; Nhảy nhận lại Chuột trái cũ của Đánh thường.
	sm.rebind("attack", key_event(KEY_SPACE))
	check(primary_key("attack") == "key:%d" % KEY_SPACE and primary_key("jump") == "mouse:1",
		"dựng cảnh trùng: Đánh thường giữ Phím cách, Nhảy giữ Chuột trái (%s / %s)" % [
			primary_key("attack"), primary_key("jump")])
	var jump_before_conflict := events_of("jump")
	var jump_saved_before := saved_events("jump")
	check(not sm.reset_action("jump"),
		"reset_action(Nhảy) bị từ chối vì Phím cách đang thuộc Đánh thường")
	check(sm.blocked_owner == &"attack", "reset_action báo chủ phím đang giữ: %s" % str(sm.blocked_owner))
	check(events_of("jump") == jump_before_conflict,
		"Nhảy giữ nguyên phím khi đặt lại bị từ chối: %s" % str(events_of("jump")))
	check(saved_events("jump") == jump_saved_before,
		"không xóa dữ liệu lưu của hành động bị từ chối: %s" % str(saved_events("jump")))
	check(not sm.reset_action("attack") and sm.blocked_owner == &"jump",
		"Đánh thường cũng không đặt lại được vì Chuột trái đang thuộc Nhảy")
	check(duplicate_inputs().is_empty(), "không có input trùng sau hai lần từ chối: %s" % str(duplicate_inputs()))
	sm.reset_bindings()
	check(events_of("jump") == default_events("jump") and events_of("attack") == default_events("attack"),
		"Khôi phục mặc định cả bảng gỡ được cảnh trùng")

	# --- Hành động không đổi phím được ---------------------------------------
	print("== Hành động không đổi phím được")
	var time_before := events_of("time_switch")
	check(not sm.reset_action("ui_accept"), "reset_action() trả false cho hành động ngoài danh sách")
	check(events_of("time_switch") == time_before and saved_key("time_switch").is_empty(),
		"đặt lại hành động ngoài danh sách không đổi phím nào")

	# --- Overlay: nút "Mặc định" của từng hàng ---------------------------------
	print("== Nút Mặc định trên từng hàng")
	sm.rebind(CLICK_ACTION, key_event(CUSTOM_FIRST))
	sm.rebind("skill_e", key_event(CUSTOM_FOURTH))
	sm.rebind("interact", key_event(CUSTOM_THIRD))
	check(primary_key(CLICK_ACTION) == "key:%d" % CUSTOM_FIRST,
		"hàng %s đang dùng phím tự đổi trước khi bấm Mặc định" % CLICK_ACTION)
	var scene: PackedScene = load("res://ui/options/options_screen.tscn")
	var options: Control = scene.instantiate()
	root.add_child(options)
	await frames(2)
	options.open()
	await frames(1)
	options.panel.keys_button.pressed.emit()
	await frames(2)
	check(options.keybinds.visible, "bảng đổi phím mở")
	var tip := options.keybinds.get_node("Center/Panel/Content/Tip") as Label
	check(tip != null and tip.text.contains("Mặc định") and tip.text.contains("tất cả"),
		"dòng hướng dẫn mô tả cả đặt lại từng hàng lẫn đặt lại tất cả: %s" % tip.text)

	var click_row: KeybindRow = options.keybinds.get_row(StringName(CLICK_ACTION))
	check(click_row != null and click_row.reset_button != null and click_row.reset_button.is_visible_in_tree(),
		"hàng %s có nút Mặc định hiện ra" % CLICK_ACTION)
	var reset_rect: Rect2 = click_row.reset_button.get_global_rect()
	check(reset_rect.size.x > 8.0 and reset_rect.size.y > 8.0,
		"nút Mặc định có kích thước bấm được (%.1f x %.1f)" % [reset_rect.size.x, reset_rect.size.y])
	click_at(reset_rect.get_center())
	await frames(2)
	check(primary_key(CLICK_ACTION) == default_primary(CLICK_ACTION),
		"bấm Mặc định trả riêng hàng đó về phím gốc (%s)" % primary_key(CLICK_ACTION))
	check(events_of(CLICK_ACTION) == default_events(CLICK_ACTION),
		"hàng vừa đặt lại có đúng bộ phím gốc: %s" % str(events_of(CLICK_ACTION)))
	check(primary_key("skill_e") == "key:%d" % CUSTOM_FOURTH
			and primary_key("interact") == "key:%d" % CUSTOM_THIRD,
		"nút Mặc định không đụng hàng khác (Skill %s / Tương tác %s)" % [
			primary_key("skill_e"), primary_key("interact")])
	check(options.keybinds.notice.visible and not options.keybinds.notice.text.is_empty(),
		"có thông báo sau khi đặt lại: %s" % options.keybinds.notice.text)
	check(saved_key(CLICK_ACTION).is_empty(), "xóa dữ liệu lưu của hàng vừa đặt lại")

	# --- Nút Mặc định bị chặn khi tạo phím chính trùng -----------------------
	print("== Nút Mặc định báo khi không đặt lại được")
	sm.rebind("attack", key_event(KEY_SPACE))
	var jump_before_blocked := events_of("jump")
	click_at(click_row.reset_button.get_global_rect().get_center())
	await frames(2)
	check(events_of("jump") == jump_before_blocked,
		"hàng Nhảy giữ nguyên phím khi đặt lại bị chặn: %s" % str(events_of("jump")))
	check(options.keybinds.notice.visible and options.keybinds.notice.text.contains("Đánh thường")
			and options.keybinds.notice.text.contains("không"),
		"overlay giải thích vì sao không đặt lại được: %s" % options.keybinds.notice.text)
	sm.reset_bindings()
	sm.rebind("skill_e", key_event(CUSTOM_FOURTH))
	sm.rebind("interact", key_event(CUSTOM_THIRD))

	# --- Bấm Mặc định lúc đang chờ phím ---------------------------------------
	print("== Bấm Mặc định lúc đang chờ phím")
	sm.rebind(CLICK_ACTION, key_event(CUSTOM_FIRST))
	var dash_row: KeybindRow = options.keybinds.get_row(&"dash")
	var dash_key := primary_key("dash")
	dash_row.button.pressed.emit()
	await frames(1)
	click_at(click_row.reset_button.get_global_rect().get_center())
	await frames(2)
	check(primary_key("dash") == dash_key and primary_key("dash") != "mouse:1",
		"cú bấm nút Mặc định không thành phím mới của hàng đang chờ (%s)" % primary_key("dash"))
	check(events_of(CLICK_ACTION) == default_events(CLICK_ACTION),
		"hàng được bấm vẫn đặt lại được dù đang chờ phím ở hàng khác")
	check(click_row.button.text == sm.binding_text(CLICK_ACTION),
		"hàng đang chờ được trả lại chữ phím hiện tại")

	# --- Esc giữ nguyên phím đang dùng ---------------------------------------
	print("== Esc giữ nguyên phím đang dùng")
	var skill_row: KeybindRow = options.keybinds.get_row(&"skill_e")
	var skill_before := events_of("skill_e")
	skill_row.button.pressed.emit()
	await frames(1)
	root.push_input(key_event(KEY_ESCAPE))
	await frames(2)
	check(primary_key("skill_e") == "key:%d" % CUSTOM_FOURTH and events_of("skill_e") == skill_before,
		"Esc lúc chờ giữ nguyên phím hiện tại của Skill: %s" % str(events_of("skill_e")))
	check(not options.keybinds.notice.visible, "Esc xóa thông báo")

	# --- Sống qua lần mở game sau --------------------------------------------
	print("== Sống qua lần mở game sau")
	scene = null
	var dash_saved := primary_key("dash")
	var skill_saved := primary_key("skill_e")
	var interact_saved := primary_key("interact")
	check(saved_key(CLICK_ACTION).is_empty() and not dash_saved.is_empty()
			and not skill_saved.is_empty() and not interact_saved.is_empty(),
		"dữ liệu lưu: hàng đặt lại sạch, ba hàng tự đổi còn nguyên")

	var fresh: Node = await restart_manager()
	check(primary_key("dash") == dash_saved and primary_key("skill_e") == skill_saved
			and primary_key("interact") == interact_saved,
		"mở lại game giữ ba phím tự đổi (%s / %s / %s)" % [
			primary_key("dash"), primary_key("skill_e"), primary_key("interact")])
	check(events_of(CLICK_ACTION) == default_events(CLICK_ACTION),
		"mở lại game vẫn thấy hàng đã đặt lại ở phím gốc")
	check(duplicate_inputs().is_empty(), "không có input trùng sau khi khôi phục: %s" % str(duplicate_inputs()))
	fresh.queue_free()
	await frames(2)
	fresh = null

	# --- Đặt lại tất cả, vẫn sống qua lần mở game sau -------------------------
	print("== Đặt lại tất cả")
	var all_changed := [0]
	var on_all := func() -> void: all_changed[0] += 1
	sm.bindings_changed.connect(on_all)
	sm.reset_bindings()
	sm.bindings_changed.disconnect(on_all)
	check(all_changed[0] == 1, "reset_bindings() phát bindings_changed đúng một lần (%d)" % all_changed[0])
	var all_default := true
	for entry: Array in sm.rebindable_actions():
		var action: String = entry[0]
		if events_of(action) != default_events(action):
			all_default = false
			print("    - %s còn %s, phải là %s" % [action, str(events_of(action)), str(default_events(action))])
	check(all_default, "mọi hành động về đúng bộ phím Project Settings")
	check(saved_key("dash").is_empty() and saved_key("skill_e").is_empty()
			and saved_key("interact").is_empty(), "xóa dữ liệu lưu của mọi hành động")

	fresh = await restart_manager()
	all_default = true
	for entry: Array in sm.rebindable_actions():
		if events_of(entry[0]) != default_events(entry[0]):
			all_default = false
	check(all_default, "mở lại game sau khi đặt lại tất cả vẫn đúng phím gốc")
	check(duplicate_inputs().is_empty(), "sau khi đặt lại tất cả không có input trùng")
	fresh.queue_free()
	await frames(2)
	fresh = null

	# --- Nút "Khôi phục mặc định" của cả bảng ---------------------------------
	print("== Nút Khôi phục mặc định của cả bảng")
	sm.rebind("ultimate", key_event(CUSTOM_FOURTH))
	check(primary_key("ultimate") == "key:%d" % CUSTOM_FOURTH,
		"Ultimate đang dùng phím tự đổi trước khi khôi phục cả bảng")
	var reset_all_rect: Rect2 = options.keybinds.reset_button.get_global_rect()
	check(reset_all_rect.size.x > 8.0 and reset_all_rect.size.y > 8.0,
		"nút Khôi phục mặc định có kích thước bấm được (%.1f x %.1f)" % [
			reset_all_rect.size.x, reset_all_rect.size.y])
	click_at(reset_all_rect.get_center())
	await frames(2)
	all_default = true
	for entry: Array in sm.rebindable_actions():
		if events_of(entry[0]) != default_events(entry[0]):
			all_default = false
	check(all_default, "bấm Khôi phục mặc định trả mọi hành động về phím gốc")
	check(saved_key("ultimate").is_empty() and options.keybinds.notice.visible,
		"nút Khôi phục mặc định xóa dữ liệu lưu và báo đã khôi phục")

	options.queue_free()
	await frames(3)
	options = null
	click_row = null
	dash_row = null
	skill_row = null

	sm.reset_bindings()
	save.clear()
	print("\nKẾT QUẢ: %d PASS, %d FAIL" % [_checks - _fails, _fails])
	print("DONE fails=%d" % _fails)
	quit(1 if _fails > 0 else 0)