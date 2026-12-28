extends Node

## Cài đặt (GDD 8.3) ngoài âm lượng: toàn màn hình, độ rung màn hình, đổi phím.
## Lưu qua SaveManager (mục "settings" / "keys"), áp dụng lại mỗi lần mở game.
## Âm lượng nhạc / SFX nằm ở AudioManager.

signal bindings_changed
signal graphics_changed
signal touch_layout_changed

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
## Điện thoại: Vừa / Cao render tối đa 720 dòng (màn 6–7" mật độ điểm ảnh rất cao, nhìn gần như không khác 1080 mà
## đỡ cho GPU – bóng + glow tốn theo số điểm ảnh). Thấp giữ nguyên 0,6.
const MOBILE_MAX_RENDER_HEIGHT := 720.0
## Điện thoại, mức Thấp: tỉ lệ render 3D 0,5 thay vì 0,6 (12/2026: GPU điện thoại nghẽn ở số điểm ảnh phải tô – khung
## game nhỏ hơn ~30% thì máy thử giữ được 30 FPS đều, p90 ~32 ms)
const MOBILE_LOW_SCALE := 0.5
## Cỡ atlas bóng mặt trời / bóng đèn điểm theo mức (0 = tắt bóng đèn điểm).
const DIR_SHADOW_ATLAS: Array[int] = [256, 2048, 4096]
const POS_SHADOW_ATLAS: Array[int] = [0, 1024, 2048]
const _META_SHADOW := &"gfx_shadow"
const _META_GLOW := &"gfx_glow"
const _META_LIGHT_MASK := &"light_mask_full"

const TOUCH_LAYOUT_SECTION := "touch_layout"
const TOUCH_SCALE_MIN := 0.6
const TOUCH_SCALE_MAX := 1.5

var fullscreen := true
## Hệ số rung màn hình 0..1 (0 = tắt rung). Code rung camera nhân với hệ số này.
var screen_shake := 1.0
## Mức đồ họa hiện tại (Quality). Mặc định chọn theo GPU – xem `_default_quality`.
var graphics_quality: int = Quality.MEDIUM
## Bố cục nút cảm ứng tùy chỉnh: id -> {"x": 0..1, "y": 0..1, "scale": 0.6..1.5}
var touch_layout: Dictionary = {}


func _ready() -> void:
	fullscreen = SaveManager.get_value("settings", "fullscreen", _is_fullscreen_now())
	screen_shake = SaveManager.get_value("settings", "screen_shake", 1.0)
	graphics_quality = clampi(int(SaveManager.get_value("settings", _quality_key(), _default_quality())), 0, 2)
	_apply_fullscreen()
	_apply_mobile_runtime()
	_apply_graphics_global()
	get_tree().root.size_changed.connect(_apply_render_scale)
	if is_mobile():
		get_tree().node_added.connect(_on_node_added)
	for entry in REBINDABLE:
		var saved: Variant = SaveManager.get_value("keys", entry[0], null)
		if saved is Dictionary and InputMap.has_action(entry[0]):
			_set_primary(entry[0], _event_from_dict(saved))
	_load_touch_layout()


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
	SaveManager.set_value("settings", _quality_key(), graphics_quality)
	_apply_graphics_global()
	var scene := get_tree().current_scene
	if scene != null:
		apply_graphics_to(scene)
	_apply_scene_fps()
	graphics_changed.emit()


func graphics_quality_name(value: int = graphics_quality) -> String:
	return QUALITY_NAMES[clampi(value, 0, 2)]


## Tỉ lệ render 3D đang dùng = hệ số theo mức × trần độ phân giải (`MAX_RENDER_HEIGHT`).
func render_scale() -> float:
	var h := float(get_tree().root.size.y)
	var cap := minf(1.0, MAX_RENDER_HEIGHT / h) if h > 0.0 else 1.0
	var s: float = QUALITY_SCALE[graphics_quality] * cap
	if h > 0.0 and is_mobile():
		s = minf(s, MOBILE_MAX_RENDER_HEIGHT / h)
		if graphics_quality == Quality.LOW:
			s = minf(s, MOBILE_LOW_SCALE)
	return clampf(s, 0.25, 1.0)


## Áp mức đồ họa cho một màn vừa nạp: bóng mặt trời (tắt ở mức Thấp) và glow (tắt ở mức Thấp).
## Giá trị gốc của scene giữ trong meta nên đổi mức qua lại không làm mất thiết lập của màn.
func apply_graphics_to(scene: Node) -> void:
	var low := graphics_quality == Quality.LOW
	var mob := is_mobile()
	var stack: Array[Node] = [scene]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		if mob and (n is OmniLight3D or n is SpotLight3D):
			_apply_point_light(n)
		elif n is DirectionalLight3D:
			var light := n as DirectionalLight3D
			if not light.has_meta(_META_SHADOW):
				light.set_meta(_META_SHADOW, light.shadow_enabled)
			light.shadow_enabled = bool(light.get_meta(_META_SHADOW)) and not low
		elif n is WorldEnvironment:
			var env := (n as WorldEnvironment).environment
			if env == null:
				continue
			if not env.has_meta(_META_GLOW):
				env.set_meta(_META_GLOW, env.glow_enabled)
			env.glow_enabled = bool(env.get_meta(_META_GLOW)) and not low


## Điện thoại mức Thấp + Vừa: đèn điểm / đèn rọi (OmniLight3D, SpotLight3D) không chiếu lên vật nào (mức Vừa thêm 12/2026:
## đo REDMI ở Lòng chảo Sa mạc – 14 đèn đuốc / lửa quanh Foxy, tắt đi 30 → 45 FPS, p90 56 → 32 ms; mức Vừa vẫn hơn Thấp ở
## bóng mặt trời, glow, khung 3D 720 dòng). Chỉ mức Cao giữ đèn điểm.
## Renderer Compatibility có biến thể shader riêng cho "vật có đèn điểm gần": vật nào lần đầu lọt vào tầm một đèn (đèn
## checkpoint, đèn của chiêu thức, 49 script tạo đèn lúc chơi…) là biên dịch lại shader → giật 100–460 ms mỗi vật liệu.
## Đặt `light_cull_mask` = 0 (không đụng visible / energy – các script vẫn bật tắt, tween như thường) thì không có biến
## thể đó; ShaderWarmup cũng khỏi vẽ lượt có đèn → vào màn nhanh hơn. Quầng sáng / lửa tự phát sáng giữ nguyên.
func point_lights_off() -> bool:
	return is_mobile() and graphics_quality <= Quality.MEDIUM and not get_tree().has_meta(&"keep_point_lights")


func _on_node_added(n: Node) -> void:
	if n is Light3D:
		_apply_point_light(n)


func _apply_point_light(n: Node) -> void:
	if not (n is OmniLight3D or n is SpotLight3D):
		return
	var light := n as Light3D
	if point_lights_off():
		if not light.has_meta(_META_LIGHT_MASK):
			light.set_meta(_META_LIGHT_MASK, light.light_cull_mask)
		light.light_cull_mask = 0
	elif light.has_meta(_META_LIGHT_MASK):
		light.light_cull_mask = int(light.get_meta(_META_LIGHT_MASK))
		light.remove_meta(_META_LIGHT_MASK)


func _apply_graphics_global() -> void:
	var root := get_tree().root
	root.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	root.positional_shadow_atlas_size = POS_SHADOW_ATLAS[graphics_quality]
	RenderingServer.directional_shadow_atlas_set_size(DIR_SHADOW_ATLAS[graphics_quality], true)
	_apply_render_scale()


func _apply_render_scale() -> void:
	get_tree().root.scaling_3d_scale = render_scale()


## Điện thoại: vật lý 30 lần / giây + khóa 30 FPS (đo trên máy thật 12/2026: mỗi bước vật lý ~3 ms, ở ~20 FPS mỗi khung
## phải chạy 3 bước → 30 Hz nhanh hơn ~5 ms / khung). Hai thứ đi đôi: vật lý 30 Hz mà khung hình cao hơn 30 thì chuyển
## động trông giật (chưa bật nội suy vật lý). Code đếm theo bước vật lý phải quy theo `Engine.physics_ticks_per_second`.
const MOBILE_PHYSICS_TICKS := 30
const MOBILE_MAX_FPS := 30
## Khung chậm (hiệu ứng nặng) không được chạy bù quá 2 bước vật lý: mặc định 8 làm 1 khung 130 ms kéo theo khung sau gánh
## 4 bước (~14 ms / bước lúc đánh) → khựng dây chuyền. Dưới 15 FPS thì game chậm lại thay vì giật.
const MOBILE_MAX_PHYSICS_STEPS := 2


func _apply_mobile_runtime() -> void:
	set_process(is_mobile())
	if not is_mobile():
		return
	# KHÔNG bật nội suy vật lý (thử 12/2026: vật lý 30 Hz + khóa 45 FPS + nội suy → vật dời trong _process / tween khựng,
	# map ngoài trời không giữ nổi 45 nên khung hình không đều). Số bước vật lý luôn = khóa FPS của màn: mỗi khung 1 bước.
	get_tree().physics_interpolation = false
	Engine.physics_ticks_per_second = MOBILE_PHYSICS_TICKS
	Engine.max_fps = MOBILE_MAX_FPS
	Engine.max_physics_steps_per_frame = MOBILE_MAX_PHYSICS_STEPS


## Màn nhẹ chạy 45 FPS trên điện thoại (12/2026, đo trên máy thật mức Thấp, bỏ khóa: boss Rừng ~55–60 FPS, trận Rồng
## ~50, 3 đấu trường hang Núi ~58–60). Vật lý đi cùng (45 lần / giây – mỗi khung đúng 1 bước, chuyển động đều); màn
## này ít vật thể nên mỗi bước vật lý chỉ ~1,5–4 ms. Map ngoài trời giữ 30: đo 13/12 mức Vừa khóa 45 → map Rừng chạy
## 19–44 FPS (trung bình 36), khung hình không đều – khóa 30 đều hơn. Chỉ ở mức đồ họa ≤ `MOBILE_FAST_MAX_QUALITY`.
const MOBILE_FAST_FPS := 45
const MOBILE_FAST_MAX_QUALITY := Quality.LOW
const MOBILE_FAST_SCENES: PackedStringArray = [
	"res://levels/forest/forest_boss.tscn",
	"res://levels/mountain/mountain_boss.tscn",
	"res://levels/mountain/mountain_caves.tscn",
]
var _fps_scene: Node = null


## (chỉ chạy trên điện thoại) màn hiện tại đổi → đặt lại khóa FPS + số bước vật lý theo màn
func _process(_delta: float) -> void:
	var cs := get_tree().current_scene
	if cs != _fps_scene:
		_fps_scene = cs
		_apply_scene_fps()


func mobile_fps_for(scene: Node) -> int:
	if scene != null and graphics_quality <= MOBILE_FAST_MAX_QUALITY and scene.scene_file_path in MOBILE_FAST_SCENES:
		return MOBILE_FAST_FPS
	return MOBILE_MAX_FPS


func _apply_scene_fps() -> void:
	if not is_mobile() or not is_inside_tree():
		return
	var fps := mobile_fps_for(get_tree().current_scene)
	Engine.physics_ticks_per_second = fps
	Engine.max_fps = fps


## Điện thoại / máy tính bảng (bản web trên trình duyệt di động hoặc bản Android / iOS).
## Thử trên máy tính: `?mobile=1` / `?mobile=0` trên URL bản web, `-- mobile=1` khi chạy Godot. Kết quả nhớ lại (mỗi
## cây gọi hàm này).
static var _mobile := -1


static func is_mobile() -> bool:
	if _mobile < 0:
		_mobile = 1 if _detect_mobile() else 0
	return _mobile == 1


static func _detect_mobile() -> bool:
	for arg in OS.get_cmdline_user_args():   # thử trên máy tính: godot … -- mobile=1
		if arg == "mobile=1":
			return true
	if OS.has_feature("web"):
		var forced: Variant = JavaScriptBridge.eval("new URLSearchParams(window.location.search).get('mobile') || ''", true)
		if str(forced) == "1":
			return true
		if str(forced) == "0":
			return false
	return OS.has_feature("web_android") or OS.has_feature("web_ios") or OS.has_feature("android") or OS.has_feature("ios")


## Có bật điều khiển cảm ứng hay không (tham số URL `?touch=1/0`, dòng lệnh `touch` / `--touch`, hoặc thiết bị di động).
static func is_touch_enabled() -> bool:
	if OS.has_feature("web"):
		var forced: Variant = JavaScriptBridge.eval("new URLSearchParams(window.location.search).get('touch') || ''", true)
		var flag := str(forced) if forced != null else ""
		if flag != "":
			return flag == "1"
	var args := OS.get_cmdline_user_args()
	if args.has("touch") or args.has("--touch") or OS.get_cmdline_args().has("--touch"):
		return true
	return is_mobile()


## Mức đồ họa lưu riêng cho điện thoại ("graphics_quality_mobile", 12/2026): bản điện thoại trước đây dùng chung khóa
## với máy tính nên có máy đã lưu mức Cao (~7 FPS) – khóa mới cho mọi điện thoại về mặc định Thấp một lần.
static func _quality_key() -> String:
	return "graphics_quality_mobile" if is_mobile() else "graphics_quality"


## Mặc định: điện thoại → Thấp (đo trên máy thật 12/2026: mức Vừa bật bóng mặt trời, bóng vẽ lại toàn bộ tán lá thêm
## một lượt – GPU điện thoại nghẽn ở xử lý đỉnh nên chỉ còn ~9 FPS, Thấp ~17); GPU rời (tên có GeForce / Radeon RX /
## Arc…) → Cao; còn lại (GPU tích hợp, trình duyệt không cho biết tên GPU) → Vừa. Renderer Compatibility luôn báo
## loại GPU là "khác" nên phải đoán theo tên.
func _default_quality() -> int:
	if is_mobile():
		return Quality.LOW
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


# --- Bố cục nút cảm ứng ------------------------------------------------------

func get_touch_layout() -> Dictionary:
	return touch_layout.duplicate(true)


func set_touch_layout(layout: Dictionary) -> void:
	touch_layout = _sanitize_touch_layout(layout)
	SaveManager.set_value(TOUCH_LAYOUT_SECTION, "items", touch_layout if not touch_layout.is_empty() else null)
	SaveManager.flush()
	touch_layout_changed.emit()


func reset_touch_layout() -> void:
	set_touch_layout({})


func _load_touch_layout() -> void:
	var raw: Variant = SaveManager.get_value(TOUCH_LAYOUT_SECTION, "items", {})
	touch_layout = _sanitize_touch_layout(raw)


func _sanitize_touch_layout(raw: Variant) -> Dictionary:
	var out: Dictionary = {}
	if not (raw is Dictionary):
		return out
	for k in (raw as Dictionary).keys():
		var v: Variant = (raw as Dictionary)[k]
		if not (v is Dictionary):
			continue
		var d := v as Dictionary
		if not (d.has("x") and d.has("y")):
			continue
		out[String(k)] = {
			"x": clampf(float(d.get("x", 0.5)), 0.0, 1.0),
			"y": clampf(float(d.get("y", 0.5)), 0.0, 1.0),
			"scale": clampf(float(d.get("scale", 1.0)), TOUCH_SCALE_MIN, TOUCH_SCALE_MAX),
		}
	return out
