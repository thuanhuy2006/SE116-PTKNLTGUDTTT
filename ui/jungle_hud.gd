class_name JungleHud
extends CanvasLayer

## HUD màn Rừng rậm (GDD 8.2, bản rút gọn): thanh máu góc trên trái, vũ khí đang cầm,
## biểu tượng ngày/đêm góc trên phải (CHỈ hiện khi đứng trong DayNightZone), số quái còn lại khi đang trong
## đấu trường, thông báo ngắn ở giữa dưới. Cùng API với ForestHud: `flash_message`, `show_hint`, `hide_hint`.

var _hp_fill: ColorRect
var _hp_label: Label
var _weapon: Label
var _time: Label
var _arena: Label
var _msg: Label
var _amber: Label
var _hint: Label
var _msg_left := 0.0
var _hint_owner := ""
var _boss_box: Control
var _boss_fill: ColorRect
var _boss_name: Label
var _boss_shield := false
var _player: Node
var _health: Node

const BAR_W := 260.0
const BOSS_W := 480.0


func _ready() -> void:
	add_to_group("hud")
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	# Thanh máu
	var bg := ColorRect.new()
	bg.color = Color(0.08, 0.05, 0.1, 0.75)
	bg.position = Vector2(16, 16)
	bg.size = Vector2(BAR_W + 8, 26)
	root.add_child(bg)
	_hp_fill = ColorRect.new()
	_hp_fill.color = Color(0.92, 0.3, 0.42)
	_hp_fill.position = Vector2(20, 20)
	_hp_fill.size = Vector2(BAR_W, 18)
	root.add_child(_hp_fill)
	_hp_label = _label(root, 15, Color.WHITE)
	_hp_label.position = Vector2(26, 18)
	_weapon = _label(root, 17, Color(0.75, 0.92, 1.0))
	_weapon.position = Vector2(18, 48)
	_time = _label(root, 22, Color(1, 0.95, 0.7))
	_time.anchor_left = 1.0
	_time.anchor_right = 1.0
	_time.offset_left = -330
	_time.offset_right = -16
	_time.offset_top = 14
	_time.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_amber = _label(root, 17, Color(1.0, 0.78, 0.35))
	_amber.position = Vector2(18, 72)
	_amber.text = "Hổ phách rừng: %d" % AmberPickup.total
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
	# Thanh máu boss (giữa trên, ẩn tới khi đánh boss – set_boss_active / set_boss_health qua HudContract)
	_boss_box = Control.new()
	_boss_box.anchor_left = 0.5
	_boss_box.anchor_right = 0.5
	_boss_box.offset_left = -BOSS_W * 0.5 - 4
	_boss_box.offset_right = BOSS_W * 0.5 + 4
	_boss_box.offset_top = 46
	_boss_box.offset_bottom = 90
	_boss_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_box.visible = false
	root.add_child(_boss_box)
	var bbg := ColorRect.new()
	bbg.color = Color(0.08, 0.05, 0.1, 0.8)
	bbg.position = Vector2(0, 22)
	bbg.size = Vector2(BOSS_W + 8, 20)
	_boss_box.add_child(bbg)
	_boss_fill = ColorRect.new()
	_boss_fill.color = Color(0.72, 0.3, 0.95)
	_boss_fill.position = Vector2(4, 26)
	_boss_fill.size = Vector2(BOSS_W, 12)
	_boss_box.add_child(_boss_fill)
	_boss_name = _label(_boss_box, 17, Color(0.92, 0.85, 1.0))
	_boss_name.position = Vector2(4, 0)
	_boss_name.text = "Elderroot – Hộ vệ Cổ thụ"
	var keys := _label(root, 13, Color(1, 1, 1, 0.65))
	keys.anchor_top = 1.0
	keys.anchor_bottom = 1.0
	keys.offset_top = -28
	keys.offset_left = 16
	keys.text = "WASD: di chuyển · Space: nhảy · Chuột trái: chém · Chuột phải: lướt · E: skill · R: tuyệt kỹ · 1 / 2 / 3 / 4: kiếm / quạt / súng / búa · Q: ngày ↔ đêm (trong khu ngày đêm)"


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
			_health = _player.get_node_or_null("Health")
			if _health:
				_health.changed.connect(_on_hp)
				_on_hp(_health.hp, _health.max_hp)
	if _player:
		var w = _player.get("current_weapon")
		_weapon.text = "Vũ khí: %s" % ("Búa" if w == &"Hammer" else ("Quạt" if w == &"Fan" else "Kiếm"))
	# Ngày / đêm: chỉ hiện trong khu ngày đêm
	var zone: Node = null
	for z in get_tree().get_nodes_in_group("day_night_zone"):
		if z.get("player_inside"):
			zone = z
	if zone:
		var dn: Node = get_node_or_null("/root/DayNight") if is_inside_tree() else null
		var night: bool = bool(dn.get("is_night")) if dn != null else false
		var switching: bool = bool(dn.get("is_switching")) if dn != null else false
		var q := "  …" if switching else "  [Q]"
		if zone.get("use_charges") and not switching:
			var c: int = zone.get("charges")
			q = "  [Q] %s" % ("◆" if c > 0 else "◇ cần nạp ở đền")
			if zone.call("is_locked", _player_pos()):
				q = "  [Q khóa trong sương]"
		_time.text = "%s  %s%s" % [zone.get("zone_name"), "☾ Đêm" if night else "☀ Ngày", q]
		_time.visible = true
	else:
		_time.visible = false
	# Đấu trường đang diễn ra
	_arena.visible = false
	for a in get_tree().get_nodes_in_group("arena"):
		if a.get("running"):
			_arena.visible = true
			_arena.text = "%s – còn %d quái" % [a.get("title"), a.call("remaining")]
	for c in get_tree().get_nodes_in_group("challenge"):
		if c.get("running"):
			_arena.visible = true
			_arena.text = c.call("status_text")
	if _msg_left > 0.0:
		_msg_left -= delta
		_msg.modulate.a = clampf(_msg_left / 0.4, 0.0, 1.0)


func _on_hp(hp: int, max_hp: int) -> void:
	var k := clampf(float(hp) / maxf(max_hp, 1), 0.0, 1.0)
	_hp_fill.size.x = BAR_W * k
	_hp_fill.color = Color(0.92, 0.3, 0.42) if k > 0.3 else Color(1.0, 0.15, 0.15)
	_hp_label.text = "%d / %d" % [hp, max_hp]


func set_boss_active(active: bool) -> void:
	_boss_box.visible = active


func set_boss_health(current: float, max_val: float) -> void:
	_boss_fill.size.x = BOSS_W * clampf(current / maxf(max_val, 1.0), 0.0, 1.0)


## Boss đang ở trạng thái không nhận sát thương → thanh máu xám
func set_boss_shield(on: bool) -> void:
	_boss_shield = on
	_boss_fill.color = Color(0.55, 0.6, 0.65) if on else Color(0.72, 0.3, 0.95)


func set_boss_name(text: String) -> void:
	_boss_name.text = text


func add_amber(amount: int, total: int) -> void:
	_amber.text = "Hổ phách rừng: %d" % total
	flash_message("+%d Hổ phách rừng" % amount, 1.2)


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


func _player_pos() -> Vector3:
	var ps := get_tree().get_nodes_in_group("player")
	return (ps[0] as Node3D).global_position if ps.size() > 0 else Vector3.INF
