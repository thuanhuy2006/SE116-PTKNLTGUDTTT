extends Node

## Cài đặt (GDD 8.3) ngoài âm lượng: toàn màn hình, độ rung màn hình, đổi phím.
## Đổi phím trùng thì đổi chỗ phím chính hai hành động (không để hai hành động dùng chung input).
## Mỗi lần đổi phím lưu NGUYÊN bộ sự kiện (phím chính + phím phụ) của cả hai hành động, dưới
## dạng Array event dictionary; bản lưu cũ chỉ có một Dictionary vẫn đọc được (chỉ phím chính).
## Chủ phím không nằm trong danh sách đổi phím (ví dụ `attack2`) thì từ chối, không đụng phím nào.
## Đặt lại phím có hai mức: `reset_action()` chỉ trả MỘT hành động về phím Project Settings,
## `reset_bindings()` trả TẤT CẢ. Cả hai xóa dữ liệu lưu của phần mình đặt lại.
## Lưu qua SaveManager (mục "settings" / "keys"), áp dụng lại mỗi lần mở game.
## Âm lượng nhạc / SFX nằm ở AudioManager.

signal bindings_changed

## Các hành động cho phép đổi phím: [tên action, tên hiển thị]. Action nào không có trong
## Input Map của project thì tự bỏ qua.
const REBINDABLE: Array = [
	["up", "Đi lên"], ["down", "Đi xuống"], ["left", "Sang trái"], ["right", "Sang phải"],
	["jump", "Nhảy"], ["attack", "Đánh thường"], ["dash", "Lướt / né"],
	["skill_e", "Skill"], ["ultimate", "Ultimate"], ["time_switch", "Đổi ngày / đêm"],
	["interact", "Tương tác"],
]
## Phím cố định (không qua Input Map) – chỉ để hiện trong danh sách điều khiển.
const FIXED_KEYS: Array = [
	["1 / 2 / 3 / 4", "Đổi vũ khí: Kiếm / Quạt / Súng / Búa"],
	["Tab / B", "Túi nguyên liệu (Inventory)"],
	["Esc", "Tạm dừng / Đóng bảng"],
]

const MOUSE_NAMES := {
	MOUSE_BUTTON_LEFT: "Chuột trái", MOUSE_BUTTON_RIGHT: "Chuột phải", MOUSE_BUTTON_MIDDLE: "Chuột giữa",
	MOUSE_BUTTON_WHEEL_UP: "Cuộn lên", MOUSE_BUTTON_WHEEL_DOWN: "Cuộn xuống",
}
const KEY_NAMES := {
	"Space": "Phím cách", "Up": "Mũi tên lên", "Down": "Mũi tên xuống", "Left": "Mũi tên trái",
	"Right": "Mũi tên phải", "Escape": "Esc", "Enter": "Enter", "Shift": "Shift", "Ctrl": "Ctrl",
	"Alt": "Alt", "Tab": "Tab", "Backspace": "Xóa lùi",
}

var fullscreen := true
## Hệ số rung màn hình 0..1 (0 = tắt rung). Code rung camera nhân với hệ số này.
var screen_shake := 1.0

## Hành động đang giữ input mà lần `rebind()` / `reset_action()` gần nhất không lấy được
## (rỗng khi lần gần nhất thành công hoặc không có trùng). Host đọc để giải thích cho người chơi.
var blocked_owner: StringName = &""


func _ready() -> void:
	fullscreen = SaveManager.get_value("settings", "fullscreen", _is_fullscreen_now())
	screen_shake = SaveManager.get_value("settings", "screen_shake", 1.0)
	_apply_fullscreen()
	for entry in REBINDABLE:
		var action: String = entry[0]
		if not InputMap.has_action(action):
			continue
		var saved: Variant = SaveManager.get_value("keys", action, null)
		if saved is Array:
			_apply_saved_events(action, saved)
		elif saved is Dictionary:
			# Bản lưu cũ: chỉ có phím chính, giữ nguyên các phím phụ của Project Settings.
			_set_primary(action, _event_from_dict(saved))


# --- Toàn màn hình / rung --------------------------------------------------

func set_fullscreen(value: bool) -> void:
	fullscreen = value
	SaveManager.set_value("settings", "fullscreen", value)
	_apply_fullscreen()


func set_screen_shake(value: float) -> void:
	screen_shake = clampf(value, 0.0, 1.0)
	SaveManager.set_value("settings", "screen_shake", screen_shake)


func _is_fullscreen_now() -> bool:
	var mode := DisplayServer.window_get_mode()
	return mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN


func _apply_fullscreen() -> void:
	if DisplayServer.get_name() == "headless":
		return
	if fullscreen:
		if not _is_fullscreen_now():
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	elif _is_fullscreen_now():
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)


# --- Đổi phím --------------------------------------------------------------

## Danh sách [action, tên hiển thị] có thật trong Input Map.
func rebindable_actions() -> Array:
	return REBINDABLE.filter(func(e: Array) -> bool: return InputMap.has_action(e[0]))


## Tên các phím của action bằng tiếng Việt (tối đa 2, ví dụ "Mũi tên trái / A").
## Phím đầu tiên là phím chính – phím bị thay khi đổi phím.
func binding_text(action: String) -> String:
	if not InputMap.has_action(action):
		return "—"
	var names: Array[String] = []
	for ev in InputMap.action_get_events(action):
		var t := event_text(ev)
		if t != "—" and not names.has(t):
			names.append(t)
	return " / ".join(names.slice(0, 2)) if names.size() > 0 else "—"


## Đổi phím chính của action thành `event` (phím bàn phím hoặc nút chuột) và lưu lại.
## Nếu phím đã thuộc hành động khác thì đổi chỗ: action nhận phím mới, hành động cũ nhận
## phím chính cũ của action. Chỉ đổi chỗ được khi chủ phím cũng đổi phím được; nếu chủ phím
## không đổi phím được (ví dụ `attack2`) thì từ chối, không đụng tới phím nào và `blocked_owner`
## giữ tên chủ phím. Trả về hành động đã nhường phím (rỗng nếu không trùng).
func rebind(action: String, event: InputEvent) -> StringName:
	blocked_owner = &""
	var clean := _clean_event(event)
	if clean == null or not InputMap.has_action(action):
		return &""
	var previous := primary_event(action)
	if previous != null and _same_input(previous, clean):
		return &""  # đổi về đúng phím chính hiện tại → không làm gì
	var owner := owner_of(clean, action)
	if owner != &"" and not is_rebindable(String(owner)):
		blocked_owner = owner
		return owner
	# `drop` = phím vừa chuyển cho action, gỡ khỏi cả phím phụ của chính action.
	_set_primary(action, clean, clean)
	if owner != &"":
		if previous != null:
			_set_primary(String(owner), previous, clean)
		else:
			_remove_input(String(owner), clean)
		_save_events(String(owner))
	_save_events(action)
	bindings_changed.emit()
	return owner


## Phím chính của action (sự kiện đầu tiên), null nếu action không có phím.
func primary_event(action: String) -> InputEvent:
	if not InputMap.has_action(action):
		return null
	var events := InputMap.action_get_events(action)
	return events[0] if events.size() > 0 else null


## Hành động trong Input Map đang giữ `event`, trừ `exclude`. Rỗng nếu không ai giữ.
## Quét MỌI hành động của game, kể cả hành động không đổi phím được (`attack2`) để không bỏ
## sót trùng phím; bỏ qua các hành động điều hướng giao diện dựng sẵn `ui_*` vì game không
## bao giờ đọc chúng cùng một hành động chơi.
func owner_of(event: InputEvent, exclude: String = "") -> StringName:
	if event == null:
		return &""
	for raw_action: StringName in InputMap.get_actions():
		var action := String(raw_action)
		if action == exclude or action.begins_with("ui_"):
			continue
		for ev in InputMap.action_get_events(action):
			if _same_input(ev, event):
				return StringName(action)
	return &""


## Tên hiển thị (tiếng Việt) của một hành động đổi phím; không có trong danh sách thì trả tên gốc.
func action_title(action: String) -> String:
	for entry in REBINDABLE:
		if entry[0] == action:
			return entry[1]
	return action


## Trả MỘT hành động về đúng phím trong Project Settings (cả phím chính lẫn phím phụ) và xóa
## dữ liệu lưu của riêng hành động đó; mọi hành động khác giữ nguyên phím đang dùng.
## Từ chối (trả false, `blocked_owner` = chủ phím) nếu phím chính mặc định đang thuộc hành động
## khác, để không tạo hai hành động cùng một phím chính.
func reset_action(action: String) -> bool:
	blocked_owner = &""
	if not is_rebindable(action):
		return false
	var default_primary := _project_default_primary(action)
	if default_primary != null:
		var holder := owner_of(default_primary, action)
		if holder != &"":
			blocked_owner = holder
			return false
	_apply_project_default(action)
	SaveManager.set_value("keys", action, null)
	bindings_changed.emit()
	return true


## Action có trong danh sách đổi phím và có thật trong Input Map không.
func is_rebindable(action: String) -> bool:
	for entry in REBINDABLE:
		if entry[0] == action:
			return InputMap.has_action(action)
	return false


## Trả mọi phím về như trong Project Settings.
func reset_bindings() -> void:
	blocked_owner = &""
	for entry in rebindable_actions():
		var action: String = entry[0]
		_apply_project_default(action)
		SaveManager.set_value("keys", action, null)
	bindings_changed.emit()


func event_text(event: InputEvent) -> String:
	if event is InputEventMouseButton:
		return MOUSE_NAMES.get(event.button_index, "Chuột %d" % event.button_index)
	if event is InputEventKey:
		var code: Key = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
		var name := OS.get_keycode_string(code)
		return KEY_NAMES.get(name, name)
	return "—"


## Nạp lại đúng bộ sự kiện (phím chính + phím phụ) của action trong Project Settings.
func _apply_project_default(action: String) -> void:
	InputMap.action_erase_events(action)
	var setting: Variant = ProjectSettings.get_setting("input/" + action)
	if setting is Dictionary:
		for ev in setting["events"]:
			InputMap.action_add_event(action, ev)


## Phím chính (sự kiện đầu tiên) mà Project Settings quy định cho action; null nếu không có.
func _project_default_primary(action: String) -> InputEvent:
	var setting: Variant = ProjectSettings.get_setting("input/" + action)
	if setting is Dictionary:
		for ev in setting["events"]:
			if ev is InputEventKey or ev is InputEventMouseButton:
				return ev
	return null


## Ghi nguyên bộ sự kiện hiện tại của action vào SaveManager (Array event dictionary, phím chính
## trước). Ghi cả bộ để lần mở sau không lấy lại phím phụ đã bị đổi chỗ lấy mất.
func _save_events(action: String) -> void:
	var list: Array[Dictionary] = []
	for ev in InputMap.action_get_events(action):
		if ev is InputEventKey or ev is InputEventMouseButton:
			list.append(_event_to_dict(ev))
	SaveManager.set_value("keys", action, list)


## Áp một bản lưu Array event dictionary: thay toàn bộ sự kiện của action, đúng thứ tự.
func _apply_saved_events(action: String, saved: Array) -> void:
	InputMap.action_erase_events(action)
	for entry: Variant in saved:
		if entry is Dictionary:
			var ev := _event_from_dict(entry)
			if ev != null:
				InputMap.action_add_event(action, ev)


## Đặt phím chính, giữ các phím phụ; `drop` (nếu có) bị gỡ khỏi cả phím phụ.
func _set_primary(action: String, event: InputEvent, drop: InputEvent = null) -> void:
	if event == null:
		return
	var events := InputMap.action_get_events(action)
	InputMap.action_erase_events(action)
	InputMap.action_add_event(action, event)
	for i in range(1, events.size()):  # giữ các phím phụ (ví dụ mũi tên cạnh WASD)
		if not _same_input(events[i], event) and (drop == null or not _same_input(events[i], drop)):
			InputMap.action_add_event(action, events[i])


## Gỡ mọi sự kiện trùng `event` khỏi action (giữ nguyên thứ tự các sự kiện còn lại).
func _remove_input(action: String, event: InputEvent) -> void:
	var events := InputMap.action_get_events(action)
	InputMap.action_erase_events(action)
	for ev in events:
		if not _same_input(ev, event):
			InputMap.action_add_event(action, ev)


func _clean_event(event: InputEvent) -> InputEvent:
	if event is InputEventKey:
		var k := InputEventKey.new()
		k.physical_keycode = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
		return k
	if event is InputEventMouseButton:
		var m := InputEventMouseButton.new()
		m.button_index = event.button_index
		return m
	return null


func _same_input(a: InputEvent, b: InputEvent) -> bool:
	if a is InputEventKey and b is InputEventKey:
		return a.physical_keycode == b.physical_keycode
	if a is InputEventMouseButton and b is InputEventMouseButton:
		return a.button_index == b.button_index
	return false


func _event_to_dict(event: InputEvent) -> Dictionary:
	if event is InputEventMouseButton:
		return {"type": "mouse", "code": event.button_index}
	return {"type": "key", "code": event.physical_keycode}


func _event_from_dict(d: Dictionary) -> InputEvent:
	if d.get("type") == "mouse":
		var m := InputEventMouseButton.new()
		m.button_index = d.get("code", MOUSE_BUTTON_LEFT)
		return m
	var k := InputEventKey.new()
	k.physical_keycode = d.get("code", KEY_NONE)
	return k
