class_name JungleHud
extends CanvasLayer

## HUD màn Rừng rậm (GDD 8.2, bản rút gọn): thanh máu góc trên trái, vũ khí đang cầm,
## biểu tượng ngày/đêm góc trên phải (CHỈ hiện khi đứng trong DayNightZone), số quái còn lại khi đang trong
## đấu trường, thông báo ngắn ở giữa dưới. Cùng API với ForestHud: `flash_message`, `show_hint`, `hide_hint`.

var _weapon: Label
var _time: Label
var _arena: Label
var _msg: Label
var _hint: Label
var _msg_left := 0.0
var _hint_owner := ""
var _player: Node
var _keys: Label

const WEAPON_NAMES := {&"Sword": "Kiếm", &"Fan": "Quạt", &"Gun": "Súng", &"Hammer": "Búa"}


func _ready() -> void:
	add_to_group("hud")
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	# Máu (trái tim) và nút bánh răng do GameHud chung vẽ (ui/hud/game_hud.gd) → ở đây chừa chỗ
	_weapon = _label(root, 17, Color(0.75, 0.92, 1.0))
	_weapon.position = Vector2(18, 70)
	_time = _label(root, 22, Color(1, 0.95, 0.7))
	_time.anchor_left = 1.0
	_time.anchor_right = 1.0
	_time.offset_left = -400
	_time.offset_right = -80
	_time.offset_top = 14
	_time.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_arena = _label(root, 20, Color(1, 0.7, 0.6))
	_arena.anchor_left = 0.5
	_arena.anchor_right = 0.5
	_arena.offset_left = -200
	_arena.offset_right = 200
	_arena.offset_top = 14
	_arena.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_msg = _label(root, 24, Color(1, 1, 1))
	_msg.anchor_left = 0.1
	_msg.anchor_right = 0.9
	_msg.anchor_top = 0.72
	_msg.anchor_bottom = 0.72
	_msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint = _label(root, 20, Color(0.85, 1, 0.8))
	_hint.anchor_left = 0.15
	_hint.anchor_right = 0.85
	_hint.anchor_top = 0.82
	_hint.anchor_bottom = 0.82
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var keys := _label(root, 13, Color(1, 1, 1, 0.65))
	keys.anchor_top = 1.0
	keys.anchor_bottom = 1.0
	keys.offset_top = -28
	keys.offset_left = 16
	_keys = keys
	_update_keys_text()
	var settings := get_node_or_null("/root/SettingsManager")
	if settings:
		settings.bindings_changed.connect(_update_keys_text)


## Dòng hướng dẫn phím lấy theo phím đang gán (đổi phím trong Cài đặt thì cập nhật theo).
func _update_keys_text() -> void:
	var settings := get_node_or_null("/root/SettingsManager")
	var k := func(action: String, fallback: String) -> String:
		return settings.binding_text(action) if settings else fallback
	_keys.text = "WASD: di chuyển · %s: nhảy · %s: đánh (combo 3 nhát) · %s: lướt · %s: skill · %s: ultimate · 1–4: đổi vũ khí · %s: ngày ↔ đêm (trong khu ngày đêm) · Esc: tạm dừng" % [
		k.call("jump", "Space"), k.call("attack", "J"), k.call("dash", "L"), k.call("skill_e", "E"),
		k.call("ultimate", "Q"), k.call("time_switch", "U")]


func _label(parent: Node, font_size: int, color: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", 6)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


func _process(delta: float) -> void:
	if _player == null or not is_instance_valid(_player):
		var ps := get_tree().get_nodes_in_group("player")
		if ps.size() > 0:
			_player = ps[0]
	if _player:
		var w = _player.get("current_weapon")
		_weapon.text = "Vũ khí: %s" % WEAPON_NAMES.get(w, "Kiếm")
	# Ngày / đêm: chỉ hiện trong khu ngày đêm
	var zone: Node = null
	for z in get_tree().get_nodes_in_group("day_night_zone"):
		if z.get("player_inside"):
			zone = z
	if zone:
		var night: bool = DayNight.is_night
		var key := "U"
		var settings := get_node_or_null("/root/SettingsManager")
		if settings:
			key = settings.binding_text("time_switch")
		_time.text = "%s  %s%s" % [zone.get("zone_name"), "☾ Đêm" if night else "☀ Ngày", "  …" if DayNight.is_switching else "  [%s]" % key]
		_time.visible = true
	else:
		_time.visible = false
	# Đấu trường đang diễn ra
	_arena.visible = false
	for a in get_tree().get_nodes_in_group("arena"):
		if a.get("running"):
			_arena.visible = true
			_arena.text = "%s – còn %d quái" % [a.get("title"), a.call("remaining")]
	if _msg_left > 0.0:
		_msg_left -= delta
		_msg.modulate.a = clampf(_msg_left / 0.4, 0.0, 1.0)


func flash_message(text: String, seconds := 2.5) -> void:
	_msg.text = text
	_msg_left = seconds
	_msg.modulate.a = 1.0


func show_hint(text: String) -> void:
	_hint_owner = text
	_hint.text = text


func hide_hint(text: String) -> void:
	if _hint_owner == text:
		_hint_owner = ""
		_hint.text = ""
