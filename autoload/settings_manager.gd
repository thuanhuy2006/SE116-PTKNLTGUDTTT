extends Node

## Cài đặt (GDD 8.3) ngoài âm lượng: toàn màn hình, độ rung màn hình, đổi phím.
## Lưu qua SaveManager (mục "settings" / "keys"), áp dụng lại mỗi lần mở game.
## Âm lượng nhạc / SFX nằm ở AudioManager.

signal bindings_changed
signal graphics_changed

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

## Mức đồ họa (12/2026 – game lag trên web / máy yếu). Áp dụng:
## - toàn cục (`_apply_graphics_global`): tỉ lệ render 3D của cửa sổ (UI 2D vẫn nét), cỡ atlas bóng đổ;
## - từng màn (`apply_graphics_to`, Level / đấu trường Vô tận gọi lúc `_ready`): bóng mặt trời, glow.
enum Quality { LOW, MEDIUM, HIGH }
const QUALITY_NAMES: PackedStringArray = ["Thấp", "Vừa", "Cao"]
## Tỉ lệ render 3D theo mức (nhân thêm hệ số trần độ phân giải bên dưới).
const QUALITY_SCALE: Array[float] = [0.6, 0.8, 1.0]
## Không render 3D cao hơn số pixel này: màn 1440p / 4K vẫn render ~1080p rồi phóng lên
## (laptop màn phân giải cao + GPU tích hợp là trường hợp lag nhất).
const MAX_RENDER_HEIGHT := 1080.0
## Cỡ atlas bóng mặt trời / bóng đèn điểm theo mức (0 = tắt bóng đèn điểm).
const DIR_SHADOW_ATLAS: Array[int] = [2048, 2048, 4096]
const POS_SHADOW_ATLAS: Array[int] = [0, 1024, 2048]
const _META_SHADOW := &"gfx_shadow"
const _META_GLOW := &"gfx_glow"

var fullscreen := true
## Hệ số rung màn hình 0..1 (0 = tắt rung). Code rung camera nhân với hệ số này.
var screen_shake := 1.0
## Mức đồ họa hiện tại (Quality). Mặc định chọn theo GPU – xem `_default_quality`.
var graphics_quality: int = Quality.MEDIUM


func _ready() -> void:
	fullscreen = SaveManager.get_value("settings", "fullscreen", _is_fullscreen_now())
	screen_shake = SaveManager.get_value("settings", "screen_shake", 1.0)
	graphics_quality = clampi(int(SaveManager.get_value("settings", "graphics_quality", _default_quality())), 0, 2)
	_apply_fullscreen()
	_apply_graphics_global()
	get_tree().root.size_changed.connect(_apply_render_scale)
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


# --- Đồ họa ------------------------------------------------------------------

func set_graphics_quality(value: int) -> void:
	graphics_quality = clampi(value, 0, 2)
	SaveManager.set_value("settings", "graphics_quality", graphics_quality)
	_apply_graphics_global()
	var scene := get_tree().current_scene
	if scene != null:
		apply_graphics_to(scene)
	graphics_changed.emit()


func graphics_quality_name(value: int = graphics_quality) -> String:
	return QUALITY_NAMES[clampi(value, 0, 2)]


## Tỉ lệ render 3D đang dùng = hệ số theo mức × trần độ phân giải (`MAX_RENDER_HEIGHT`).
func render_scale() -> float:
	var h := float(get_tree().root.size.y)
	var cap := minf(1.0, MAX_RENDER_HEIGHT / h) if h > 0.0 else 1.0
	return clampf(QUALITY_SCALE[graphics_quality] * cap, 0.25, 1.0)


## Áp mức đồ họa cho một màn vừa nạp: bóng mặt trời (tắt ở mức Thấp) và glow (tắt ở mức Thấp).
## Giá trị gốc của scene giữ trong meta nên đổi mức qua lại không làm mất thiết lập của màn.
func apply_graphics_to(scene: Node) -> void:
	var low := graphics_quality == Quality.LOW
	for n in scene.find_children("*", "DirectionalLight3D", true, false):
		var light := n as DirectionalLight3D
		if not light.has_meta(_META_SHADOW):
			light.set_meta(_META_SHADOW, light.shadow_enabled)
		light.shadow_enabled = bool(light.get_meta(_META_SHADOW)) and not low
	for n in scene.find_children("*", "WorldEnvironment", true, false):
		var env := (n as WorldEnvironment).environment
		if env == null:
			continue
		if not env.has_meta(_META_GLOW):
			env.set_meta(_META_GLOW, env.glow_enabled)
		env.glow_enabled = bool(env.get_meta(_META_GLOW)) and not low


func _apply_graphics_global() -> void:
	var root := get_tree().root
	root.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	root.positional_shadow_atlas_size = POS_SHADOW_ATLAS[graphics_quality]
	RenderingServer.directional_shadow_atlas_set_size(DIR_SHADOW_ATLAS[graphics_quality], true)
	_apply_render_scale()


func _apply_render_scale() -> void:
	get_tree().root.scaling_3d_scale = render_scale()


## Mặc định: GPU rời (tên có GeForce / Radeon RX / Arc…) → Cao, còn lại (GPU tích hợp, trình duyệt
## không cho biết tên GPU) → Vừa. Renderer Compatibility luôn báo loại GPU là "khác" nên phải đoán theo tên.
func _default_quality() -> int:
	var gpu := RenderingServer.get_video_adapter_name().to_lower()
	for key in ["geforce", "rtx", "gtx", "quadro", "radeon rx", "radeon pro", "arc a", "arc b"]:
		if gpu.contains(key):
			return Quality.HIGH
	return Quality.MEDIUM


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
func rebind(action: String, event: InputEvent) -> void:
	var clean := _clean_event(event)
	if clean == null or not InputMap.has_action(action):
		return
	_set_primary(action, clean)
	SaveManager.set_value("keys", action, _event_to_dict(clean))
	bindings_changed.emit()


## Trả mọi phím về như trong Project Settings.
func reset_bindings() -> void:
	for entry in rebindable_actions():
		var action: String = entry[0]
		InputMap.action_erase_events(action)
		var setting: Variant = ProjectSettings.get_setting("input/" + action)
		if setting is Dictionary:
			for ev in setting["events"]:
				InputMap.action_add_event(action, ev)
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


func _set_primary(action: String, event: InputEvent) -> void:
	if event == null:
		return
	var events := InputMap.action_get_events(action)
	InputMap.action_erase_events(action)
	InputMap.action_add_event(action, event)
	for i in range(1, events.size()):  # giữ các phím phụ (ví dụ mũi tên cạnh WASD)
		if not _same_input(events[i], event):
			InputMap.action_add_event(action, events[i])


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
