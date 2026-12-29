class_name HudHost
extends Node

## Máy chủ HUD — phía GAME: nối signal gameplay vào các
## setter của GameHud. Đây là file duy nhất trong bộ HUD được miễn quét passivity (plan check
## 12) vì nó PHẢI tham chiếu gameplay (Health / DayNight / WeaponHolder); KHÔNG phải UI
## component — không add nó vào scene UI component nào. Mọi scene level chơi được đều nối
## HUD CanvasLayer → GameHud instance + node HudHost này (ADR 0005). Node HudHost trong .tscn
## PHẢI khai báo `node_paths=PackedStringArray("hud", "player")`; thiếu nó thì hai export kiểu
## Node bị null và bind() không chạy.
##
## Tài nguyên vũ khí: Nội Tại khai báo trên chính Foxy3D (passive_changed →
## set_weapon_resource); thanh UltimateMeter giữ nguyên 0/100 cho tới khi có nguồn sạc riêng.
## Boss health: Elderroot phát `boss_health_changed` /
## `boss_active_changed`, BossArena bind qua HudContract (`set_boss_health` / `set_boss_active`);
## khiên boss đi qua cầu nhóm `set_boss_shield` bên dưới.

@export var hud: GameHud
@export var player: Node3D

## Cờ chống nối đôi: bind() idempotent, _ready chỉ tự nối khi scene đã gán đủ hai tham chiếu.
var _bound := false
var _erm: Node = null
var _sm: Node = null
var _dm: Node = null
var _dialogue_box: Node = null
var _autoloads_cached := false


func _cache_autoloads() -> void:
	if _autoloads_cached or not is_inside_tree():
		return
	_autoloads_cached = true
	_erm = get_node_or_null("/root/EndlessRunManager")
	_sm = get_node_or_null("/root/SaveManager")
	_dm = get_node_or_null("/root/DialogueManager")


func _ready() -> void:
	# Cầu nối legacy (ADR 0003): tham gia group "hud" VÔ ĐIỀU KIỆN — 16 call site gameplay
	# call_group("hud", ...) phải tới được host kể cả khi chưa đủ hai tham chiếu để bind.
	add_to_group("hud")
	_cache_autoloads()
	# Scene gán sẵn hai tham chiếu export → tự nối một lần khi vào cây (scene F6 không cần glue).
	if hud != null and player != null:
		bind()


## Nối nguồn gameplay → setter HUD (idempotent qua `_bound`):
## - `Health.changed(current, max_hp)` → `set_player_health`: phát ĐẦU TIÊN bị trễ một khung
##   (`_emit_changed.call_deferred` trong player_health.gd) nên nối cùng khung vẫn nhận giá
##   trị khởi tạo — không cần đẩy tay (int→float tự coerce, kiểm chứng trên 4.7.2).
## - `DayNight.time_changed(is_night)` → ĐẢO CỰC → `set_day_phase(is_day)` (autoload phát
##   is_night, setter nhận is_day); đẩy trạng thái hiện tại với animate = false
##   lúc bind để khớp pha tức thì không xoay giữa màn khi màn mở vào ban đêm.
## - `WeaponHolder.weapon_changed(weapon)` → `set_active_weapon(GameHud.weapon_index(...))`;
##   weapon null → -1 (chỉ tắt sáng ô, giữ nguyên màu gauge). Player không có Health /
##   WeaponHolder (không phải Foxy3D) thì bỏ qua nguồn tương ứng, không lỗi.
## - `passive_changed(current, max_value)` khai báo TRÊN CHÍNH player (Foxy3D) →
##   `set_weapon_resource`: thanh tài nguyên vũ khí hiển thị Nội Tại (cấp năng lượng cho Hold và
##   Skill E). Đẩy giá trị khởi tạo một lần lúc bind vì signal chỉ phát khi giá trị ĐỔI (không
##   thì gauge kẹt preview 0/100 đến lần tiêu/hồi đầu). Thanh ultimate giữ nguyên preview 0/100.
##   Player không khai báo signal thì bỏ qua nguồn này, không lỗi.
## - `AmberPickup.total` (static, giữ qua các màn) → `set_amber_total` một lần lúc bind:
##   parity legacy HUD lúc `_ready` (nhãn "Hổ phách rừng: N" hiện ngay từ đầu màn, kể cả 0;
##   trước đây chỉ hiện sau lần nhặt đầu tiên).
func bind() -> void:
	if _bound or hud == null or player == null:
		return
	_bound = true
	_cache_autoloads()
	_ensure_feedback()
	_ensure_damage_numbers()
	_ensure_touch()
	if not hud.resized.is_connected(_sync_overlay_viewport):
		hud.resized.connect(_sync_overlay_viewport)

	var health := player.get_node_or_null("Health")
	if health != null and health.has_signal("changed"):
		health.connect("changed", hud.set_player_health)

	# Map có giờ cố định (MountainMood, group "fixed_time") thì la bàn theo map, không theo DayNight
	var fixed_time := get_tree().get_first_node_in_group(&"fixed_time")
	if fixed_time != null and fixed_time.has_method(&"is_night"):
		hud.set_day_phase(not bool(fixed_time.call(&"is_night")), false)
	else:
		DayNight.time_changed.connect(func(is_night: bool) -> void: hud.set_day_phase(not is_night))
		hud.set_day_phase(not DayNight.is_night, false)

	var holder := player.get_node_or_null("VisualRoot/RightHandAttachment/WeaponHolder")
	if holder != null and holder.has_signal("weapon_changed"):
		holder.connect("weapon_changed", _on_weapon_changed)
		# vũ khí đang cầm lúc bind (map cho cầm sẵn Quạt đổi trước khi nối thì ô Kiếm sáng nhầm)
		var held: Variant = player.get("current_weapon")
		if held != null and GameHud.weapon_index(held) >= 0:
			hud.set_active_weapon(GameHud.weapon_index(held))

	# Nội Tại: nguồn nằm trên chính player, guard `has_signal` cùng mẫu với
	# Health/WeaponHolder — player thường (Node3D trống, test case 8) bỏ qua nguồn này.
	if player.has_signal("passive_changed"):
		player.connect("passive_changed", hud.set_weapon_resource)
		# Đẩy giá trị khởi tạo một lần lúc bind: Foxy3D.set_passive chỉ phát signal khi giá
		# trị ĐỔI, không thì gauge kẹt ở preview (0/100) đến lần tiêu/hồi đầu tiên.
		var stacks: Variant = player.get("passive_stacks")
		var max_stacks: Variant = player.get("max_passive")
		if stacks != null and max_stacks != null:
			hud.set_weapon_resource(stacks, max_stacks)

	# Nộ (chiêu R): tích khi hạ quái – vạch mảnh dưới thanh HP, đầy thì phát sáng
	if player.has_signal("ultimate_charge_changed"):
		player.connect("ultimate_charge_changed", hud.set_ultimate_charge)
		var uc: Variant = player.get("ultimate_charge")
		var um: Variant = player.get("ultimate_charge_max")
		if uc != null and um != null:
			hud.set_ultimate_charge(uc, um)


func _on_weapon_changed(weapon: Node3D) -> void:
	hud.set_active_weapon(GameHud.weapon_index(weapon.name) if weapon != null else -1)


## Cầu nối legacy (ADR 0003): bề mặt `call_group("hud", ...)` cũ, forward thẳng sang setter
## của HUD (passive). Mặc định `seconds := 2.5` giữ nguyên — nhiều call site chỉ truyền text.
## Guard `hud == null`: host nằm trong group có thể chưa gán HUD (test, level chưa đổi) —
## lời gọi tới host thiếu HUD phải im lặng thay vì nổ lỗi.

## Notification (GLOSSARY): một đối số → duration mặc định 2.5 s (parity legacy).
func flash_message(text: String, seconds := 2.5) -> void:
	if hud == null:
		return
	# Camera đang lướt tới chỗ vừa thay đổi (CameraFocus): chờ tới nơi rồi mới hiện chữ, và giữ camera đủ lâu để đọc
	if player != null and player.has_method("is_focus_traveling") and bool(player.call("is_focus_traveling")):
		while is_instance_valid(player) and bool(player.call("is_focus_traveling")):
			await get_tree().process_frame
		if not is_instance_valid(self) or hud == null:
			return
	if player != null and player.has_method("extend_focus_hold"):
		player.call("extend_focus_hold", clampf(0.8 + text.length() * 0.045, 2.5, 5.0))
	if _dialogue_intercept("flash", text):
		return
	_route_notice(_key_words(text), seconds)


## ── phân loại thông báo theo data/ui/notice_rules.json (12/2026) ──
## hide → bỏ · title → tiêu đề lớn · warn → cảnh báo ngắn · track → thẻ tiến độ · replace → rút gọn chữ;
## còn lại → thẻ thông báo kem (hàng đợi bên dưới). Chưa có HudFeedback (test dựng tay) → mọi dòng vào thẻ kem.
const NOTICE_RULES := "res://data/ui/notice_rules.json"
const EndlessHooks := preload("res://data/endless/endless_hooks.gd")      # Vô Tận: lời nhắc không đòi riêng Quạt
const HUD_FEEDBACK_SCENE := preload("res://ui/hud/hud_feedback.tscn")
const DAMAGE_NUMBERS_SCENE := preload("res://ui/hud/damage_numbers.tscn")
static var _rules: Dictionary = {}
static var _rules_loaded := false
var _fx: HudFeedback
var _dn: DamageNumbers
var _dmg_worlds: Dictionary = {}
var _touch: TouchHost


static func notice_rules() -> Dictionary:
	if not _rules_loaded:
		_rules_loaded = true
		if FileAccess.file_exists(NOTICE_RULES):
			var j := JSON.new()
			if j.parse(FileAccess.get_file_as_string(NOTICE_RULES)) == OK and j.data is Dictionary:
				_rules = j.data
			else:
				push_warning("HudHost: lỗi JSON %s dòng %d: %s" % [NOTICE_RULES, j.get_error_line(), j.get_error_message()])
	return _rules


static var _regex_cache := {}

static func _rule_hit(pattern: String, text: String) -> bool:
	if pattern.begins_with("re:"):
		var re: RegEx = _regex_cache.get(pattern)
		if re == null and not _regex_cache.has(pattern):
			re = RegEx.create_from_string(pattern.substr(3))
			_regex_cache[pattern] = re
		return re != null and re.is_valid() and re.search(text) != null
	return text.contains(pattern)


## Trả về [kiểu, chữ hiển thị]: kiểu = "hide" | "title" | "warn" | "track" | "notice".
static func classify_notice(text: String) -> Array:
	var r := notice_rules()
	for p in r.get("hide", []):
		if _rule_hit(str(p), text):
			return ["hide", text]
	for p in r.get("title", []):
		if _rule_hit(str(p), text):
			return ["title", text]
	var w: Dictionary = r.get("warn", {})
	for p in w:
		if _rule_hit(str(p), text):
			return ["warn", EndlessHooks.boss_prompt(str(w[p]))]
	for p in r.get("track", []):
		if _rule_hit(str(p), text):
			return ["track", text]
	var rp: Dictionary = r.get("replace", {})
	for p in rp:
		if _rule_hit(str(p), text):
			return ["notice", EndlessHooks.boss_prompt(str(rp[p]))]
	return ["notice", text]


## Tách tiêu đề: phần tới dấu "!" đầu tiên (hoặc trước " – " / " — ") là dòng lớn, phần còn lại là dòng nhỏ.
static func split_title(text: String) -> Array:
	var t := text.strip_edges()
	var i := t.find("!")
	if i >= 0 and i < t.length() - 1:
		return [t.substr(0, i + 1).strip_edges(), t.substr(i + 1).strip_edges()]
	for sep in [" – ", " — "]:
		var k := t.find(sep)
		if k > 0 and not t.ends_with("!") :
			return [t.substr(0, k).strip_edges(), t.substr(k + sep.length()).strip_edges()]
	return [t, ""]


func _route_notice(text: String, seconds: float) -> void:
	var c := classify_notice(text) if _fx != null else ["notice", text]
	match c[0]:
		"hide":
			return
		"title":
			var parts := split_title(text)
			_fx.title(parts[0], parts[1], maxf(seconds, 3.0))
		"warn":
			_fx.warn(c[1], clampf(seconds, 2.0, 3.0))
		"track":
			_fx.track(text)
		_:
			_queue_notice(c[1], seconds)


## Bản điện thoại: điều khiển cảm ứng (ui/touch/) – joystick + nút, đổi bố cục HUD theo. Máy tính không tạo.
func _ensure_touch() -> void:
	if _touch != null or not TouchHost.wanted():
		return
	_touch = TouchHost.new()
	_touch.name = "TouchHost"
	_touch.player = player
	_touch.hud = hud
	_touch.feedback = _fx
	add_child.call_deferred(_touch)


func _ensure_feedback() -> void:
	if _fx != null or hud == null:
		return
	var layer := hud.get_parent()
	if layer == null:
		return
	_fx = HUD_FEEDBACK_SCENE.instantiate() as HudFeedback
	_fx.name = "HudFeedback"
	layer.add_child.call_deferred(_fx)
	_wire_feedback.call_deferred()


func _wire_feedback() -> void:
	if _fx == null or not is_instance_valid(_fx):
		return
	if _fx.bag != null and not _fx.bag.pressed.is_connected(_on_bag_pressed):
		_fx.bag.pressed.connect(_on_bag_pressed)
	if _fx.skill_btn != null and not _fx.skill_btn.pressed.is_connected(_toggle_skill_panel):
		_fx.skill_btn.pressed.connect(_toggle_skill_panel)
	_sync_overlay_viewport()
	_sync_feedback_visibility(false)


func _ensure_damage_numbers() -> void:
	if _dn != null or hud == null:
		return
	var layer := hud.get_parent()
	if layer == null:
		return
	_dn = DAMAGE_NUMBERS_SCENE.instantiate() as DamageNumbers
	_dn.name = "DamageNumbers"
	_dn.process_mode = Node.PROCESS_MODE_ALWAYS
	layer.add_child.call_deferred(_dn)
	_sync_overlay_viewport.call_deferred()


func _sync_overlay_viewport() -> void:
	if hud == null or not is_instance_valid(hud):
		return
	var vp := hud.layout_viewport_size
	if _fx != null and is_instance_valid(_fx):
		_fx.apply_viewport_size(vp)
	if _dn != null and is_instance_valid(_dn):
		_dn.apply_viewport_size(vp)


func _unhandled_key_input(ev: InputEvent) -> void:
	var k := ev as InputEventKey
	if k == null or not k.pressed or k.echo:
		return
	if k.physical_keycode == KEY_K and _fx != null and is_instance_valid(_fx) and _fx.skill_btn != null and _fx.skill_btn.visible and not get_tree().paused:
		_toggle_skill_panel()
		get_viewport().set_input_as_handled()


func _on_bag_pressed() -> void:
	var gm := get_node_or_null("/root/GameManager")
	if gm != null and gm.has_method("toggle_inventory"):
		gm.call("toggle_inventory")


func _toggle_skill_panel() -> void:
	var gm := get_node_or_null("/root/GameManager")
	if gm != null and gm.has_method("toggle_skill_tree"):
		gm.call("toggle_skill_tree")
	var box := get_node_or_null("/root/DialogueBox")
	if box != null and box.has_method("hide_toast"):
		box.call("hide_toast")


func _endless_fight() -> bool:
	_cache_autoloads()
	return is_instance_valid(_erm) and bool(_erm.get(&"is_active")) \
		and not int(_erm.get(&"state")) in [int(_erm.RunState.SHOP), int(_erm.RunState.COMBAT_WAVE)]


func _endless_boss() -> bool:
	_cache_autoloads()
	return is_instance_valid(_erm) and bool(_erm.get(&"is_active")) and int(_erm.get(&"state")) == int(_erm.RunState.BOSS_COMBAT)


func _has_skill_book() -> bool:
	_cache_autoloads()
	return is_instance_valid(_sm) and _sm.call(&"get_value", "progress", "skill_book", false) == true


func _sync_feedback_visibility(bounce_skill: bool) -> void:
	if _fx == null or not is_instance_valid(_fx):
		return
	var touch_on := _fx.touch_layout
	var endless_boss := _endless_boss()
	_fx.visible = not _dialogue_box_open()
	_fx.set_endless_boss(endless_boss)
	_fx.set_bag_visible(not touch_on and not _endless_fight())
	_fx.set_skill_visible(_has_skill_book() and not touch_on and not endless_boss, bounce_skill)


func _project_world(world_pos: Vector3) -> Dictionary:
	var cam := get_viewport().get_camera_3d() if get_viewport() != null else null
	if world_pos == Vector3.INF or cam == null or cam.is_position_behind(world_pos):
		return {"pos": Vector2.INF, "in_front": false}
	return {"pos": cam.unproject_position(world_pos), "in_front": true}


func _sync_damage_numbers() -> void:
	if _dn == null or not is_instance_valid(_dn) or not _dn.has_active_entries():
		_dmg_worlds.clear()
		return
	var active := _dn.active_entry_ids()
	for entry_id: int in active:
		if not _dmg_worlds.has(entry_id):
			continue
		var proj := _project_world(_dmg_worlds[entry_id] as Vector3)
		_dn.set_entry_screen_pos(entry_id, proj["pos"] as Vector2, bool(proj["in_front"]))
	for key: int in _dmg_worlds.keys():
		if not active.has(key):
			_dmg_worlds.erase(key)


## Số sát thương / hồi máu nổi chiếu từ tọa độ thế giới 3D sang DamageNumbers thụ động.
func pop_damage(world: Vector3, value: float, prefix: String, col: Color, base_size: int, key: int = 0, suffix := "", icon: Texture2D = null) -> void:
	if _dn == null or not is_instance_valid(_dn):
		return
	var proj := _project_world(world)
	var eid := _dn.pop_screen(proj["pos"] as Vector2, bool(proj["in_front"]), value, prefix, col, base_size, key, suffix, icon)
	if eid > 0:
		_dmg_worlds[eid] = world


## Dòng chữ nổi chiếu từ tọa độ thế giới 3D sang DamageNumbers thụ động.
func pop_text(world: Vector3, msg: String, col: Color, base_size := 20, big := false) -> void:
	if _dn == null or not is_instance_valid(_dn):
		return
	var proj := _project_world(world)
	var eid := _dn.text_screen(proj["pos"] as Vector2, bool(proj["in_front"]), msg, col, base_size, big)
	if eid > 0:
		_dmg_worlds[eid] = world


## Nhặt nguyên liệu (amber_pickup): icon bay vào túi đồ + dòng "+N tên · tổng" nhỏ cạnh túi.
func pickup_feed(kind: String, amount: int, total: int, world_pos := Vector3.INF) -> void:
	if hud == null or amount <= 0:
		return
	if _fx != null:
		var proj := _project_world(world_pos)
		_fx.pickup(kind, GameMaterials.display_name(kind), amount, total, proj["pos"] as Vector2)
	else:
		_queue_notice("+%d %s (%d)" % [amount, GameMaterials.display_name(kind), total], 1.2)


## Vừa nhận Bí kíp Hộ Vệ (SmithNPC) -> hiện nút Cây kỹ năng.
func refresh_skill_button() -> void:
	_sync_feedback_visibility(true)


## Hồi máu (health_pickup): số "+N" xanh cạnh rãnh HP thay cho dòng chữ giữa màn hình.
func heal_feedback(amount: int) -> void:
	if hud == null:
		return
	if _fx != null:
		var r := hud.get_hp_trough_global_rect()
		var anchor := Vector2(r.end.x + hud.layout_viewport_size.y * 0.012, r.position.y + r.size.y * 0.5)
		hud.flash_player_heal()
		_fx.heal(amount, anchor)
	else:
		_queue_notice("+%d máu" % amount, 1.0)


## ── hàng đợi thông báo (12/2026): không để các dòng chồng / cướp chỗ nhau ──
## - Khung thoại đang mở → thông báo chờ tới khi đóng.
## - Đang hiện một dòng → dòng mới xếp hàng (trùng thì bỏ, tối đa 4), hiện lần lượt;
##   dòng đang hiện được rút ngắn còn ≤ 1,6 s khi có dòng chờ.
## - Dòng nhặt đồ ("+…") thay thế ngay dòng nhặt đồ đang hiện (nhặt liền tay không dồn hàng) – chỉ còn dùng khi
##   chưa có HudFeedback; bình thường nhặt đồ / hồi máu đi qua pickup_feed / heal_feedback.
const NOTICE_MAX_QUEUE := 4
var _notice_queue: Array = []        # [[text, seconds], …]
var _notice_text := ""
var _notice_left := 0.0              # giây còn lại của dòng đang hiện (đếm theo thời gian game trong _process)


func _dialogue_box_open() -> bool:
	_cache_autoloads()
	if not is_instance_valid(_dialogue_box):
		if is_instance_valid(_dm):
			var dm_box: Variant = _dm.get(&"_box")
			if dm_box is Node and is_instance_valid(dm_box):
				_dialogue_box = dm_box as Node
		elif is_inside_tree():
			_dialogue_box = get_node_or_null("/root/DialogueBox")
	return is_instance_valid(_dialogue_box) and _dialogue_box.has_method(&"is_open") and bool(_dialogue_box.call(&"is_open"))


func _queue_notice(text: String, seconds: float) -> void:
	var showing := _notice_left > 0.0
	if not showing and _notice_queue.is_empty() and not _dialogue_box_open():
		_show_notice(text, seconds)
		return
	if showing and text.begins_with("+") and _notice_text.begins_with("+") and _notice_queue.is_empty():
		_show_notice(text, seconds)
		return
	if text == _notice_text and showing:
		return
	for q in _notice_queue:
		if q[0] == text:
			return
	if _notice_queue.size() >= NOTICE_MAX_QUEUE:
		_notice_queue.pop_front()
	_notice_queue.append([text, seconds])
	# đang có dòng chờ → dòng hiện tại không giữ quá lâu
	_notice_left = minf(_notice_left, 1.6)


## Khung thoại vừa mở (DialogueManager gọi): giấu ngay dòng đang hiện – game tạm dừng nên dòng đó sẽ đứng yên
## sau khung thoại; còn đủ lâu thì xếp lại đầu hàng để hiện tiếp khi khung đóng.
func hide_notice() -> void:
	if hud == null:
		return
	if _notice_left > 0.4 and _notice_text != "":
		_notice_queue.push_front([_notice_text, minf(_notice_left, 2.0)])
	_notice_left = 0.0
	_notice_text = ""
	hud.set_message("", 0.0)


func _show_notice(text: String, seconds: float) -> void:
	_notice_text = text
	_notice_left = seconds
	hud.set_message(text, seconds)


func _pump_notices(delta: float) -> void:
	_notice_left = maxf(_notice_left - delta, 0.0)
	if _notice_queue.is_empty() or _dialogue_box_open():
		return
	if _notice_left > 0.0:
		return
	var q: Array = _notice_queue.pop_front()
	_show_notice(str(q[0]), float(q[1]))


func show_hint(text: String) -> void:
	if hud == null:
		return
	if _dialogue_intercept("hint", text):
		return
	text = _key_words(text)
	# 12/2026: bia đá gợi ý → Foxy tự đọc thành bong bóng nhắc (không còn dòng chữ trắng dưới màn hình);
	# cùng một bia trong 25 s thì không nhắc lại. Lời thoại không chạy (autotest) → dòng Hint cũ.
	var dm := get_node_or_null("/root/DialogueManager")
	if dm != null and bool(dm.call("is_active")):
		var now := Time.get_ticks_msec()
		if now - int(_hint_said.get(text, -100000)) > 25000:
			_hint_said[text] = now
			dm.call("say", "foxy", text, true)
		return
	hud.show_hint(text)


var _hint_said := {}


## Điện thoại: tên phím viết sẵn trong dòng chữ → tên nút trên màn hình
func _key_words(text: String) -> String:
	var dm := get_node_or_null("/root/DialogueManager")
	return str(dm.call("touch_text", text)) if dm != null else text


## Dòng hướng dẫn cũ đã được chuyển thành lời nhân vật (data/dialogue/<map>.json) → DialogueManager phát thay
func _dialogue_intercept(kind: String, text: String) -> bool:
	var dm := get_node_or_null("/root/DialogueManager")
	return dm != null and bool(dm.call("intercept", kind, text))


## Owner-match legacy xử lý phía GameHud: chỉ xóa khi `text` khớp lần show gần nhất.
func hide_hint(text: String) -> void:
	if hud == null:
		return
	hud.hide_hint(_key_words(text))


## Counter (GLOSSARY — spec §Step 2): poll group "arena" mỗi khung, cùng nhịp HUD legacy:
## đấu trường nào `running` thì đẩy chuỗi compose sẵn (nhiều arena đang
## chạy thì bãi GẦN Foxy nhất thắng; bằng nhau / node không đo được khoảng cách → bản khớp CUỐI); không có → đẩy rỗng (GameHud
## tự ẩn). Duck-type get()/call() vì poll phải hoạt động với mọi node trong group, không phụ
## thuộc class ArenaEncounter.
## quét TIẾP group "challenge" NGAY SAU group "arena" — thử thách nào `running` thì
## đẩy chuỗi `status_text()` compose sẵn phía node (parity BeeRainChallenge / BeehiveTrap; vòng
## lặp challenge của HUD legacy chạy SAU vòng arena nên khi cả hai cùng chạy, bản
## challenge thắng last-wins). Không có arena/challenge nào chạy → text rỗng, GameHud tự ẩn.
func _process(_delta: float) -> void:
	if hud == null:
		return
	_poll_counter()
	_poll_zone_readout()
	_pump_notices(_delta)
	_poll_weapon_locks(_delta)
	_sync_feedback_visibility(false)
	_sync_damage_numbers()


## Poll group "arena" rồi "challenge" (last-wins) → một slot counter; tách khỏi `_process`
## để mỗi vòng poll giữ một trách nhiệm (chuỗi compose sẵn, host không tự đặt chữ).
## Thử thách (group "challenge") – Foxy rời xa nơi đang diễn ra (quá `COUNTER_RANGE` m, đo mặt phẳng XZ) thì thôi hiện bộ đếm
## – ví dụ bỏ bầy ong ở bãi ong đi khu khác. Đấu trường `ArenaEncounter` tự trả lời `player_engaged()` (bãi mở bỏ dở ở xa
## thì không hiện; nhiều bãi cùng dở → bãi gần Foxy nhất); node "arena" khác (bè, đợt quái Đầm lầy) không lọc. Node tự đặt tầm bằng thuộc tính `counter_range` (≤ 0 = luôn hiện). Node không phải Node3D luôn hiện.
const COUNTER_RANGE := 28.0


func _counter_near(n: Node) -> bool:
	if not (n is Node3D) or player == null or not is_instance_valid(player) or not player.is_inside_tree():
		return true
	var r: Variant = n.get("counter_range")
	var rr := float(r) if r != null else COUNTER_RANGE
	if rr <= 0.0:
		return true
	var c: Vector3 = n.call("counter_center") if n.has_method("counter_center") else (n as Node3D).global_position
	var d := player.global_position - c
	d.y = 0.0
	return d.length() <= rr


func _poll_counter() -> void:
	var text := ""
	var best := INF
	for a in get_tree().get_nodes_in_group("arena"):
		if a.get("running") == true:
			var dist := 0.0
			if a.has_method("player_engaged"):
				if not a.call("player_engaged"):
					continue
				dist = float(a.call("player_distance"))
			if dist > best:
				continue
			best = dist
			var waves: Variant = a.get("_waves")
			var w: Variant = a.get("wave")
			if waves is Array and (waves as Array).size() > 1 and w is int and int(w) >= 0:
				text = "%s – Đợt %d/%d – còn %d quái" % [a.get("title"), mini(int(w) + 1, (waves as Array).size()),
					(waves as Array).size(), a.call("remaining")]
			else:
				text = "%s – còn %d quái" % [a.get("title"), a.call("remaining")]
	for c in get_tree().get_nodes_in_group("challenge"):
		if c.get("running") == true and _counter_near(c):
			text = c.call("status_text")
	hud.set_counter(text)


## ── cầu nối legacy add_amber ────────────────────────────────────────

## Parity legacy `add_amber`: đẩy tổng mới sang counter hổ phách; flash băng tin
## "+N Hổ phách rừng" 1.2 s CHỈ khi amount > 0 — call site resync region-travel
## (components/region_travel.gd) truyền amount 0 để đồng bộ lại tổng khi về khu và KHÔNG được
## flash. Guard `hud == null` cùng quy tắc ba phương thức cầu nối phía trên.
func add_amber(amount: int, total: int, world_pos := Vector3.INF) -> void:
	if hud == null:
		return
	if amount > 0:
		pickup_feed("amber", amount, total, world_pos)


## Boss shield: bridge legacy `call_group("hud", "set_boss_shield", ...)` của
## Elderroot (bật khi khoác vỏ, tắt khi vỡ vỏ) — forward thẳng sang setter của HUD.
## Guard `hud == null` cùng quy tắc với ba phương thức cầu nối phía trên.
func set_boss_shield(on: bool) -> void:
	if hud == null:
		return
	hud.set_boss_shield(on)


## Tên boss / dấu giai đoạn trên BossBar: bridge `call_group("hud", "set_boss_title" | "set_boss_stages", ...)`
## của Elderroot (rework 2 pha) — forward thẳng sang setter của HUD.
func set_boss_title(title: String) -> void:
	if hud == null:
		return
	hud.set_boss_title(title)


func set_boss_stages(current_stage: int, stage_count: int) -> void:
	if hud == null:
		return
	hud.set_boss_stages(current_stage, stage_count)


## ── Vùng đọc khu ngày-đêm ──────────────────────────────────────────
## Poll group "day_night_zone" mỗi khung, cùng nhịp HUD legacy: zone nào
## `player_inside` (bản KHỚP CUỐI cùng thắng — parity vòng lặp legacy) thì compose chuỗi đọc
## từ trạng thái zone + DayNight; không có zone → đẩy rỗng (GameHud tự ẩn). Duck-type get()/call()
## vì poll phải hoạt động với mọi node trong group, không phụ thuộc class DayNightZone
## (stub test: tests/day_night_zone_stub.gd). Chuỗi q parity legacy: "  …" đang đổi |
## "  [Q]" thường | "  [Q] ◆"/"  [Q] ◇ cần nạp ở đền" theo charges (zone dùng charge, KHÔNG
## đang đổi) | "  [Q khóa trong sương]" khi is_locked(pos player) đè lên hết.
func _poll_zone_readout() -> void:
	var zone: Node = null
	for z in get_tree().get_nodes_in_group("day_night_zone"):
		if z.get("player_inside"):
			zone = z
	if zone == null:
		hud.set_zone_readout("")
		return
	var switching: bool = DayNight.is_switching
	var q := "  …" if switching else "  [Q]"
	if bool(zone.get("use_charges")) and not switching:
		var c: int = int(zone.get("charges"))
		q = "  [Q] %s" % ("◆" if c > 0 else "◇ cần nạp ở đền")
		if zone.call("is_locked", _player_pos()):
			q = "  [Q khóa trong sương]"
	hud.set_zone_readout("%s  %s%s" % [zone.get("zone_name"),
		"☾ Đêm" if DayNight.is_night else "☀ Ngày", q])


## Vị trí player cho is_locked phía zone (parity legacy `_player_pos`); INF khi chưa có player
## hoặc player chưa vào cây (global_position cần node trong tree) — so rect phía zone với INF
## luôn cho kết quả "không khóa" an toàn, khớp hành vi legacy khi group player rỗng.
func _player_pos() -> Vector3:
	return player.global_position \
		if player != null and is_instance_valid(player) and player.is_inside_tree() \
		else Vector3.INF


var _lock_t := 0.0
var _locks_sent: Array = []


## Ô vũ khí chưa nhận hiện ổ khóa (Cốt truyện; Vô tận dùng allowed_weapons của Foxy). Kiểm 2 lần / giây – nhận vũ khí
## giữa màn (bệ vũ khí, Sylph trao Quạt) thì ô tự mở khóa.
func _poll_weapon_locks(delta: float) -> void:
	_lock_t -= delta
	if _lock_t > 0.0 or not hud.has_method("set_weapon_locks"):
		return
	_lock_t = 0.5
	var locks: Array = []
	var allowed: Variant = player.get("allowed_weapons") if player != null else null
	for w in GameHud.WEAPON_ORDER:
		if allowed is Array and not (allowed as Array).is_empty():
			locks.append(not (allowed as Array).has(w))
		else:
			locks.append(WeaponSkills.enforced() and not WeaponSkills.has_weapon(w))
	if locks != _locks_sent:
		_locks_sent = locks
		hud.set_weapon_locks(locks)
