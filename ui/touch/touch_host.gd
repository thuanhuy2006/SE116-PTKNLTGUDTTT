class_name TouchHost
extends Node

## Máy chủ điều khiển cảm ứng – phía GAME (như HudHost; ui/touch/touch_controls.tscn chỉ đọc chạm và phát tín hiệu).
## HudHost tạo node này lúc bind khi `wanted()`: web điện thoại (feature `web_android` / `web_ios`), Android / iOS, hoặc
## ép bằng tham số dòng lệnh `touch` (`godot … -- touch`) / `?touch=1` trên URL bản web (`?touch=0` để tắt).
##
## Nối: joystick → action `left` / `right` / `up` / `down` theo độ mạnh (Foxy3D đọc `Input.get_vector`); nút → bắn
## InputEventAction thật qua `Input.parse_input_event` (`attack`, `jump`, `dash`, `skill_e`, `ultimate`, `time_switch`)
## nên cả code đọc Input lẫn handler theo sự kiện (DayNightZone) đều thấy như bấm phím; giữ nút chém = giữ chuột trái
## (`Foxy3D.touch_attack_held` → đòn Hold); cầm Súng thì kéo nút chém = chọn hướng bắn (`Foxy3D.touch_aim`); 4 nút vũ khí → `Foxy3D.switch_weapon`; túi đồ / cài đặt → GameManager.
## Không có nút Tương tác (theo thiết kế bản điện thoại). Vuốt ở chỗ trống nửa phải màn hình → group "touch_look"
## (`touch_look(rel)` – camera trận Rồng).
##
## Đang chơi → tắt giả lập chuột từ chạm (`Input.emulate_mouse_from_touch`): không thì mỗi lần chạm (kể cả chạm
## joystick) thành bấm chuột trái = chém, và Súng ngắm theo chỗ ngón tay. Game dừng (khung thoại, túi đồ, Cài đặt,
## cắt cảnh, chết, màn tải) → ẩn nút, nhả mọi phím đang giữ, bật lại giả lập chuột để chạm được menu.
## Giao diện HUD đổi theo (`GameHud.set_touch_layout`, `HudFeedback.set_touch_layout`): ẩn thanh vũ khí trái, vòng
## ngày đêm, sổ / cây kỹ năng góc phải dưới; thanh máu boss lên trên.

signal button_changed(id: StringName, down: bool)
signal look_dragged(relative: Vector2)

const SCENE := preload("res://ui/touch/touch_controls.tscn")
const ICON_DAY := preload("res://assets/ui/icon-day.svg")
const ICON_NIGHT := preload("res://assets/ui/icon-night.svg")
## Biểu tượng cây kỹ năng vẽ sẵn (tools/build_ui_bakes.gd -- skills): vũ khí → [Đánh thường, E, R]
const WEAPON_TILE := {
	&"Sword": preload("res://assets/ui/hud/weapon_sword.webp"), &"Fan": preload("res://assets/ui/hud/weapon_fan.webp"),
	&"Gun": preload("res://assets/ui/hud/weapon_gun.webp"), &"Hammer": preload("res://assets/ui/hud/weapon_hammer.webp"),
}
const WEAPON_ART := {
	&"Sword": [preload("res://assets/ui/baked/skills/sword_basic.webp"), preload("res://assets/ui/baked/skills/sword_e.webp"),
		preload("res://assets/ui/baked/skills/sword_ult.webp")],
	&"Fan": [preload("res://assets/ui/baked/skills/fan_basic.webp"), preload("res://assets/ui/baked/skills/fan_e.webp"),
		preload("res://assets/ui/baked/skills/fan_ult.webp")],
	&"Gun": [preload("res://assets/ui/baked/skills/gun_basic.webp"), preload("res://assets/ui/baked/skills/gun_e.webp"),
		preload("res://assets/ui/baked/skills/gun_ult.webp")],
	&"Hammer": [preload("res://assets/ui/baked/skills/hammer_basic.webp"), preload("res://assets/ui/baked/skills/hammer_e.webp"),
		preload("res://assets/ui/baked/skills/hammer_ult.webp")],
}
const WEAPON_BUTTONS := {
	&"weapon_sword": &"Sword", &"weapon_fan": &"Fan", &"weapon_gun": &"Gun", &"weapon_hammer": &"Hammer",
}
const AXES: Array[StringName] = [&"left", &"right", &"up", &"down"]
## Action gửi thẳng theo id nút
const ACTION_BUTTONS: Array[StringName] = [&"attack", &"jump", &"dash", &"skill_e", &"ultimate", &"time_switch"]

const MAX_TOUCHES := 10

## -1 = tự nhận (mặc định) · 0 = tắt · 1 = bật (test)
static var force := -1

var player: Node3D
var hud: Control
var feedback: Control
var controls: TouchControls
## Kéo nút Đánh thường xa hơn bán kính nút × hệ số này mới tính là ngắm; kéo về gần hơn 60% quãng đó thì thôi ngắm.
var aim_dead_zone: float = 0.3
## Thử trên máy tính: chuột trái = ngón chạm số 0.
var mouse_as_touch: bool = false
## Bước hướng dẫn đang mở: chỉ nhận nút có id này (cần xoay luôn nhận). "" = bình thường, "-" = chưa nhận nút nào.
var only: StringName = &"":
	set(v):
		if only != v:
			only = v
			if v != &"":
				_release_buttons()

var _shown := false
var _stick_v := Vector2.ZERO
var _held := {}                 # action đang giữ (InputEventAction pressed đã gửi)
var _touch := {}                # index chạm -> TouchButton hoặc TouchStick
var _stick_index := -1
var _aim_index := -1            # ngón đang giữ nút Đánh thường
var _aim_origin := Vector2.ZERO
var _aim_dir := Vector2.ZERO
var _look_index := -1
var _mouse_down := false
var _region_travel: Script
var _desktop_test := false
var _stripped := {}             # action -> [InputEvent chuột đã gỡ] (chỉ khi thử trên máy tính)


static func wanted() -> bool:
	if force >= 0:
		return force == 1
	var url := _url_flag()
	if url != "":
		return url == "1"
	var args := OS.get_cmdline_user_args()
	if args.has("touch") or args.has("--touch") or OS.get_cmdline_args().has("--touch"):
		return true
	return OS.has_feature("web_android") or OS.has_feature("web_ios") or OS.has_feature("android") or OS.has_feature("ios")


## `?touch=…` trên URL bản web ("" nếu không có / không phải web)
static func _url_flag() -> String:
	if not OS.has_feature("web"):
		return ""
	var v: Variant = JavaScriptBridge.eval("new URLSearchParams(window.location.search).get('touch') || ''", true)
	return str(v) if v != null else ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group(&"touch_host")
	_region_travel = load("res://components/region_travel.gd")
	controls = SCENE.instantiate() as TouchControls
	controls.visible = false
	controls.process_mode = Node.PROCESS_MODE_ALWAYS   # bước hướng dẫn nhận chạm lúc game đang dừng
	controls.visibility_changed.connect(_on_controls_visibility_changed)
	# máy không có màn cảm ứng (ép bằng tham số `touch` để thử): chuột trái đóng vai ngón tay
	_desktop_test = not DisplayServer.is_touchscreen_available()
	mouse_as_touch = _desktop_test
	var layer := hud.get_parent() if hud != null else null
	if layer != null:
		layer.add_child.call_deferred(controls)
	else:
		add_child(controls)
	_init_controls_visibility.call_deferred()
	if player != null:
		player.set("gun_mouse_aim_enabled", false)
		player.set("touch_mode", true)
	if hud != null and hud.has_method("set_touch_layout"):
		hud.call("set_touch_layout", true)
	if feedback != null and feedback.has_method("set_touch_layout"):
		feedback.call("set_touch_layout", true)
	if _desktop_test:
		_strip_mouse_actions()
	var sm := get_node_or_null("/root/SettingsManager")
	if sm != null and sm.has_signal(&"touch_layout_changed"):
		sm.connect(&"touch_layout_changed", _apply_saved_layout)
	_apply_saved_layout.call_deferred()


func _exit_tree() -> void:
	var sm := get_node_or_null("/root/SettingsManager")
	if sm != null and sm.has_signal(&"touch_layout_changed") and sm.is_connected(&"touch_layout_changed", _apply_saved_layout):
		sm.disconnect(&"touch_layout_changed", _apply_saved_layout)
	if controls != null and is_instance_valid(controls) and controls.visibility_changed.is_connected(_on_controls_visibility_changed):
		controls.visibility_changed.disconnect(_on_controls_visibility_changed)
	_release_all()
	Input.emulate_mouse_from_touch = true
	_restore_mouse_actions()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_release_all()


## Ẩn nút Ngày đêm lúc khởi tạo runtime (scene gốc vẫn hiện để xem trước trong editor).
func _init_controls_visibility() -> void:
	if controls == null or not is_instance_valid(controls):
		return
	var dn := controls.button(&"time_switch")
	if dn != null:
		dn.visible = false


func _on_controls_visibility_changed() -> void:
	if controls != null and is_instance_valid(controls) and not controls.is_visible_in_tree():
		_release_all()


## Số ngón đang giữ nút hoặc joystick.
func active_touches() -> int:
	return _touch.size()


func _apply_saved_layout() -> void:
	if controls == null or not is_instance_valid(controls):
		return
	var sm := get_node_or_null("/root/SettingsManager")
	if sm != null and sm.has_method(&"get_touch_layout"):
		controls.apply_layout(sm.call(&"get_touch_layout") as Dictionary)


func _process(_delta: float) -> void:
	if controls == null or not is_instance_valid(controls):
		return
	var play := _can_play()
	if play != _shown:
		_shown = play
		controls.visible = play
		if not play:
			_release_all()
			Input.emulate_mouse_from_touch = true
		else:
			_stop_mouse_emulation()
	if play:
		_refresh_buttons()
		var g := _guide()
		if g == null:
			only = &""
		else:
			only = g.touch_id() if g.is_ready() else &"-"


## Bước hướng dẫn nút bấm đang mở (TutorialOverlay – game dừng nhưng nút vẫn hiện để bấm), null nếu không có
func _guide() -> TutorialOverlay:
	var g := get_tree().get_first_node_in_group(&"tutorial_overlay") as TutorialOverlay
	return g if g != null and g.is_open() else null


## Nút / cần xoay trên màn hình của bước hướng dẫn (TutorialOverlay vẽ vòng sáng quanh nó)
func guide_control(id: StringName) -> Control:
	return controls.control_by_id(id) if controls != null and is_instance_valid(controls) else null


## Tắt giả lập chuột khi vào chơi. Ngón tay có thể CÒN trên màn hình (vừa chạm để qua lời thoại / màn tải): tắt ngay thì
## engine không bao giờ thấy chuột giả nhấc lên → chuột trái (= `attack`) kẹt ở trạng thái giữ, bấm nút Chém không còn
## "vừa bấm", Foxy cứ tụ lực. Vì vậy báo nhấc mọi ngón TRƯỚC khi tắt – ngón đang đóng vai chuột thì chuột giả nhả theo,
## ngón khác không ảnh hưởng.
func _stop_mouse_emulation() -> void:
	if not Input.emulate_mouse_from_touch:
		return
	for i in MAX_TOUCHES:
		var up := InputEventScreenTouch.new()
		up.index = i
		up.pressed = false
		Input.parse_input_event(up)
	Input.flush_buffered_events()
	Input.emulate_mouse_from_touch = false


## Đang chơi được (hiện nút): màn của Foxy là màn hiện tại, game không dừng, không cắt cảnh / chết / chuyển màn
func _can_play() -> bool:
	if player == null or not is_instance_valid(player) or not player.is_inside_tree():
		return false
	var tree := get_tree()
	if (tree.paused and _guide() == null) or tree.current_scene == null or not tree.current_scene.is_ancestor_of(player):
		return false
	if player.get("cinematic_lock") == true:
		return false
	if player.has_method("is_dead") and bool(player.call("is_dead")):
		return false
	var gm := get_node_or_null("/root/GameManager")
	if gm != null and bool(gm.call("is_loading_open")):
		return false
	return not (_region_travel != null and _region_travel.get("busy") == true)


func _weapon_unlocked(wn: StringName) -> bool:
	var allowed: Variant = player.get("allowed_weapons")
	if allowed is Array and not (allowed as Array).is_empty():
		return (allowed as Array).has(wn)
	if player.get("combat_modifier") == null and WeaponSkills.enforced():
		return WeaponSkills.has_weapon(wn)
	return true


func _refresh_buttons() -> void:
	var w: Variant = player.get("current_weapon")
	for id: StringName in WEAPON_BUTTONS:
		var b := controls.button(id)
		if b != null:
			var wn: StringName = WEAPON_BUTTONS[id]
			b.visible = _weapon_unlocked(wn)
			b.set_active(w == wn)
			b.set_progress(1.0 if w == wn else -1.0)   # vòng vàng quanh vũ khí đang cầm
			b.colored_icon = true
			b.icon_ratio = 0.86
			b.set_icon(WEAPON_TILE[wn])   # tranh vũ khí thật → khỏi cần nhãn chữ
	if WEAPON_ART.has(w):
		_refresh_combat(w)
	var bag := controls.button(&"bag")
	if feedback != null and is_instance_valid(feedback) and bag != null:
		feedback.set("touch_bag_target", bag.get_global_rect().get_center())
		bag.visible = not bool(feedback.call("_endless_boss"))
	var dn := controls.button(&"time_switch")
	if dn != null:
		var inside := false
		for z in get_tree().get_nodes_in_group("day_night_zone"):
			if z.get("player_inside") == true:
				inside = true
				break
		dn.visible = inside
		if inside:
			var day_night := get_node_or_null("/root/DayNight")
			var night: bool = day_night != null and day_night.get("is_night") == true
			dn.set_icon(ICON_NIGHT if night else ICON_DAY)


## Đánh thường / E / R theo vũ khí đang cầm: biểu tượng + màu của cây kỹ năng; chiêu chưa học → ổ khóa, chưa đủ nội tại /
## Nộ → xám; Súng đang bật đạn đại bác → nút E sáng nhịp
func _refresh_combat(w: StringName) -> void:
	var art: Array = WEAPON_ART[w]
	var glow := SkillIcons.glow_color(w)
	var atk := controls.button(&"attack")
	if atk != null:
		atk.set_icon(art[0])
		atk.set_core(glow)
	paint_skills(player, w, controls.button(&"skill_e"), controls.button(&"ultimate"))


## Vẽ trạng thái chiêu E / R lên hai nút tròn (nút cảm ứng, hoặc hai ô chiêu của HUD Vô Tận trên máy tính)
static func paint_skills(p: Node, w: StringName, sk: TouchButton, ult: TouchButton) -> void:
	var art: Array = WEAPON_ART[w]
	var glow := SKILL_ICONS.glow_color(w)
	if sk != null:
		sk.set_icon(art[1])
		sk.set_core(glow)
		if sk.accent != glow:
			sk.accent = glow
		var known := skill_known(p, "e", w)
		var enhanced: bool = w == &"Gun" and p.get("is_gun_enhanced") == true
		sk.set_locked(not known)
		sk.set_dimmed(not known or not (enhanced or can_pay_e(p, w)))
		sk.set_glow(known and enhanced)
	if ult != null:
		ult.set_icon(art[2])
		ult.set_core(glow)
		var known := skill_known(p, "ult", w)
		ult.set_locked(not known)
		var c: Variant = p.get("ultimate_charge")
		var m: Variant = p.get("ultimate_charge_max")
		if c != null and m != null and float(m) > 0.0:
			var k := clampf(float(c) / float(m), 0.0, 1.0)
			ult.set_progress(k)
			ult.set_glow(known and k >= 1.0)
			ult.set_dimmed(not known or k < 1.0)


static func skill_known(p: Node, id: String, w: StringName) -> bool:
	return not p.has_method("skill_ok") or bool(p.call("skill_ok", id, w, false))


## Đủ nội tại cho chiêu E (Súng: bật đạn đại bác chỉ cần đủ 1 viên)
static func can_pay_e(p: Node, w: StringName) -> bool:
	if not p.has_method("get_passive_e_cost"):
		return true
	var cost := int(p.call("get_passive_e_cost", w))
	if w == &"Gun" and cost > 0:
		cost = int(p.get("gun_enhanced_shot_cost"))
	return int(p.call("get_passive")) >= cost


func _on_stick(v: Vector2) -> void:
	_axis(&"left", -v.x)
	_axis(&"right", v.x)
	_axis(&"up", -v.y)
	_axis(&"down", v.y)


func _axis(action: StringName, s: float) -> void:
	if not InputMap.has_action(action):
		return
	if s > 0.001:
		Input.action_press(action, minf(s, 1.0))
	else:
		Input.action_release(action)


## Vuốt xoay camera – màn nào cần (trận Rồng) thì vào group "touch_look" và có hàm `touch_look(rel)`
func _on_look(rel: Vector2) -> void:
	get_tree().call_group(&"touch_look", &"touch_look", rel)


## Kéo nút Đánh thường khi cầm Súng = bắn theo hướng kéo. Màn ngắm bằng tâm màn hình (trận Rồng) thì kéo nút = rê tâm
## ngắm, vừa giữ bắn vừa ngắm được bằng một ngón.
func _on_attack_dragged(dir: Vector2, rel: Vector2) -> void:
	if player == null or not is_instance_valid(player) or player.get("current_weapon") != &"Gun":
		return
	if player.get("gun_mouse_aim_enabled") == true:
		_on_look(rel)
		return
	player.set("touch_aim", dir)
	controls.button(&"attack").set_aim(dir)


func _on_button(id: StringName, down: bool) -> void:
	var g := _guide()
	if g != null and down and id == g.touch_id():
		var dm := get_node_or_null("/root/DialogueManager")
		if dm != null and dm.has_method("complete_guide"):
			dm.call("complete_guide")
		else:
			g.press()   # game chạy lại trước, nút có tác dụng ngay
	if WEAPON_BUTTONS.has(id):
		if down and player != null and player.has_method("switch_weapon"):
			player.call("switch_weapon", WEAPON_BUTTONS[id])
		return
	match id:
		&"bag":
			if down:
				_game_manager_call(&"toggle_inventory")
		&"settings":
			if down:
				_game_manager_call(&"open_pause_menu")
		_:
			if id == &"attack" and player != null:
				player.set("touch_attack_held", down)
				# nhấc ngón vẫn giữ hướng vừa kéo (vuốt nhanh rồi thả: viên đạn ra sau đó vẫn đúng hướng); lần nhấn sau mới bỏ
				if down:
					player.set("touch_aim", Vector2.ZERO)
				controls.button(&"attack").set_aim(Vector2.ZERO)
			if id in ACTION_BUTTONS:
				_send(id, down)


func _send(action: StringName, down: bool) -> void:
	if not InputMap.has_action(action):
		return
	if not down and not _held.has(action):
		return
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = down
	ev.strength = 1.0 if down else 0.0
	Input.parse_input_event(ev)
	if down:
		_held[action] = true
	else:
		_held.erase(action)


func _game_manager_call(method: StringName) -> void:
	var gm := get_node_or_null("/root/GameManager")
	if gm != null and gm.has_method(method):
		gm.call(method)


func _input(event: InputEvent) -> void:
	if controls == null or not is_instance_valid(controls) or controls.edit_mode or not controls.is_visible_in_tree():
		return
	if mouse_as_touch and (event is InputEventMouseButton or event is InputEventMouseMotion):
		event = _mouse_to_touch(event)
		if event == null:
			return
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed:
			if _press(t.index, t.position):
				get_viewport().set_input_as_handled()
		elif t.index == _look_index:
			_look_index = -1
		elif _touch.has(t.index):
			_release(t.index)
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if d.index == _look_index:
			look_dragged.emit(d.relative)
			_on_look(d.relative)
		elif d.index == _stick_index:
			_move_stick(controls.to_controls_local(d.position))
			get_viewport().set_input_as_handled()
		elif d.index == _aim_index:
			_move_aim(controls.to_controls_local(d.position), d.relative)
			get_viewport().set_input_as_handled()
		elif _touch.has(d.index):
			get_viewport().set_input_as_handled()


func _mouse_to_touch(event: InputEvent) -> InputEvent:
	var mb := event as InputEventMouseButton
	if mb != null and mb.button_index == MOUSE_BUTTON_LEFT:
		var t := InputEventScreenTouch.new()
		t.index = 0
		t.pressed = mb.pressed
		t.position = mb.position
		_mouse_down = mb.pressed
		return t
	var mm := event as InputEventMouseMotion
	if mm != null and _mouse_down:
		var d := InputEventScreenDrag.new()
		d.index = 0
		d.position = mm.position
		d.relative = mm.relative
		return d
	return null


func _press(index: int, pos: Vector2) -> bool:
	if _touch.has(index):   # trình duyệt nuốt mất tín hiệu nhấc ngón → nhả nút cũ, không thì ngón này chết luôn
		_release(index)
	var b := controls.button_at(pos)
	if b != null and only != &"" and b.id != only:
		return true
	if b != null:
		_touch[index] = b
		b.set_down(true)
		if b.id == &"attack":
			_aim_index = index
			_aim_origin = controls.to_controls_local(pos)
			_aim_dir = Vector2.ZERO
		button_changed.emit(b.id, true)
		_on_button(b.id, true)
		return true
	var p := controls.to_controls_local(pos)
	var stick := controls.stick
	var on_stick := stick != null and p.distance_to(stick.base_center()) <= stick.radius() * controls.stick_home_reach
	var in_zone := p.x <= controls.size.x * controls.stick_zone_width and p.y >= controls.size.y * controls.stick_zone_top
	if stick != null and _stick_index < 0 and (on_stick or in_zone):
		_stick_index = index
		_touch[index] = stick
		var r := stick.radius()
		if p.distance_to(stick.base_center()) > r * controls.stick_home_reach:
			var m := r * 0.15
			stick.set_base_center(Vector2(clampf(p.x, r + m, controls.size.x - r - m), clampf(p.y, r + m, controls.size.y - r - m)))
		stick.set_active(true)
		_move_stick(p)
		return true
	if _look_index < 0 and p.x > controls.size.x * 0.5:
		_look_index = index
	return false


func _move_stick(p: Vector2) -> void:
	if controls == null or not is_instance_valid(controls) or controls.stick == null:
		return
	var stick := controls.stick
	var r := stick.radius()
	var c := stick.base_center()
	var v := ((p - c) / maxf(1.0, r * controls.stick_reach)).limit_length(1.0)
	stick.set_knob(v)
	_on_stick(v)


func _move_aim(p: Vector2, relative: Vector2) -> void:
	if controls == null or not is_instance_valid(controls):
		return
	var b := controls.button(&"attack")
	if b == null:
		return
	var off := p - _aim_origin
	var dead := b.radius() * aim_dead_zone * (0.6 if _aim_dir != Vector2.ZERO else 1.0)
	_aim_dir = off.normalized() if off.length() > dead else Vector2.ZERO
	_on_attack_dragged(_aim_dir, relative)


func _release(index: int) -> void:
	if index == _aim_index:
		_aim_index = -1
	var o: Variant = _touch.get(index)
	_touch.erase(index)
	if index == _stick_index:
		_stick_index = -1
		if controls != null and is_instance_valid(controls) and controls.stick != null:
			controls.stick.reset_base()
		_on_stick(Vector2.ZERO)
	elif o is TouchButton:
		var btn := o as TouchButton
		if is_instance_valid(btn):
			btn.set_down(false)
			button_changed.emit(btn.id, false)
			_on_button(btn.id, false)


## Nhả các nút đang giữ, giữ nguyên cần xoay.
func _release_buttons() -> void:
	for idx in _touch.keys():
		if _touch[idx] is TouchButton:
			_release(idx)


func _release_touches() -> void:
	for idx in _touch.keys():
		_release(idx)
	_mouse_down = false
	_look_index = -1


## Nhả mọi phím đang giữ (ẩn nút giữa chừng / rời màn) – không để Foxy chạy mãi hay giữ chém
func _release_all() -> void:
	_release_touches()
	for action: StringName in _held.keys():
		_send(action, false)
	for a in AXES:
		if InputMap.has_action(a):
			Input.action_release(a)
	if player != null and is_instance_valid(player):
		player.set("touch_attack_held", false)


## Thử trên máy tính (chuột = ngón tay): gỡ chuột khỏi các action chiến đấu để bấm nút trên màn không bị tính là
## chém / lướt bằng chuột. Trả lại khi rời màn.
func _strip_mouse_actions() -> void:
	for action: StringName in [&"attack", &"dash", &"attack2"]:
		if not InputMap.has_action(action):
			continue
		var removed: Array[InputEvent] = []
		for ev in InputMap.action_get_events(action):
			if ev is InputEventMouseButton:
				removed.append(ev)
				InputMap.action_erase_event(action, ev)
		if not removed.is_empty():
			_stripped[action] = removed


func _restore_mouse_actions() -> void:
	for action: StringName in _stripped:
		if InputMap.has_action(action):
			for ev: InputEvent in _stripped[action]:
				InputMap.action_add_event(action, ev)
	_stripped.clear()
