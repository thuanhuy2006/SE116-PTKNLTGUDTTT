extends Node

## Cài đặt (GDD 8.3) ngoài âm lượng: toàn màn hình, độ rung màn hình, đổi phím.
## Đổi phím trùng thì đổi chỗ phím chính hai hành động (không để hai hành động dùng chung input).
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


func _ready() -> void:
	fullscreen = SaveManager.get_value("settings", "fullscreen", _is_fullscreen_now())
	screen_shake = SaveManager.get_value("settings", "screen_shake", 1.0)
	_apply_fullscreen()
	for entry in REBINDABLE:
		var saved: Variant = SaveManager.get_value("keys", entry[0], null)
		if saved is Dictionary and InputMap.has_action(entry[0]):
			_set_primary(entry[0], _event_from_dict(saved))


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
## phím chính cũ của action. Trả về hành động đã nhường phím (rỗng nếu không trùng).
## Chỉ xét các hành động trong danh sách đổi phím (`rebindable_actions()`).
func rebind(action: String, event: InputEvent) -> StringName:
	var clean := _clean_event(event)
	if clean == null or not InputMap.has_action(action):
		return &""
	var previous := primary_event(action)
	if previous != null and _same_input(previous, clean):
		return &""  # đổi về đúng phím chính hiện tại → không làm gì
	var owner := owner_of(clean, action)
	_set_primary(action, clean)
	if owner != &"":
		if previous != null:
			# `drop` = phím vừa chuyển cho action, gỡ khỏi cả phím phụ của chủ cũ.
			_set_primary(String(owner), previous, clean)
			SaveManager.set_value("keys", String(owner), _event_to_dict(previous))
		else:
			_remove_input(String(owner), clean)
	SaveManager.set_value("keys", action, _event_to_dict(clean))
	bindings_changed.emit()
	return owner


## Phím chính của action (sự kiện đầu tiên), null nếu action không có phím.
func primary_event(action: String) -> InputEvent:
	if not InputMap.has_action(action):
		return null
	var events := InputMap.action_get_events(action)
	return events[0] if events.size() > 0 else null


## Hành động trong danh sách đổi phím đang giữ `event`, trừ `exclude`. Rỗng nếu không ai giữ.
func owner_of(event: InputEvent, exclude: String = "") -> StringName:
	if event == null:
		return &""
	for entry in rebindable_actions():
		var action: String = entry[0]
		if action == exclude:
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
## Trả false nếu action không nằm trong danh sách đổi phím.
func reset_action(action: String) -> bool:
	if not is_rebindable(action):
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
