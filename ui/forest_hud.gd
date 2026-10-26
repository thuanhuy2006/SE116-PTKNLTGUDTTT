class_name ForestHud
extends CanvasLayer

## HUD đơn giản: máu, trạng thái Echo, ngày/đêm, gợi ý của Tinh linh và thông báo.

var _hearts: Label
var _echo: Label
var _time: Label
var _seeds: Label
var _hint: Label
var _msg: Label
var _hint_owner := ""
var _player: Node
var _msg_left := 0.0


func _ready() -> void:
	add_to_group("hud")
	var box := VBoxContainer.new()
	box.position = Vector2(16, 12)
	add_child(box)
	_hearts = _label(box, 30, Color(1, 0.45, 0.5))
	_echo = _label(box, 20, Color(0.6, 0.9, 1))
	_time = _label(box, 20, Color(1, 0.95, 0.7))
	_seeds = _label(box, 18, Color(0.6, 1, 0.7))
	_label(box, 14, Color(1, 1, 1, 0.7)).text = "WASD: di chuyển · Space: nhảy · L: lướt · J: chém · I: bắn · Q/O: Echo (nhấn nhanh 2 lần = tĩnh, nhấn – đi – nhấn = ghi) · R: hủy Echo · U: ngày/đêm"
	_hint = _label(self, 22, Color(0.85, 1, 0.8))
	_hint.anchor_left = 0.15
	_hint.anchor_right = 0.85
	_hint.anchor_top = 0.78
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_msg = _label(self, 34, Color(1, 1, 0.7))
	_msg.anchor_left = 0.0
	_msg.anchor_right = 1.0
	_msg.anchor_top = 0.3
	_msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _label(parent: Node, size: int, color: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("outline_size", 6)
	parent.add_child(l)
	return l


func _process(delta: float) -> void:
	if _player == null:
		var ps := get_tree().get_nodes_in_group("player")
		if ps.is_empty():
			return
		_player = ps[0]
	var h = _player.get_node_or_null("Health")
	if h:
		_hearts.text = "♥".repeat(h.hp) + "♡".repeat(h.max_hp - h.hp)
	var ea = _player.get_node_or_null("EchoAbility")
	if ea:
		_echo.text = ea.status_text()
	elif _player.has_method("echo_status_text"):
		_echo.text = _player.echo_status_text()
	_time.text = "Đêm 🌙" if DayNight.is_night else "Ngày ☀"
	var all_seeds := get_tree().get_nodes_in_group("seed")
	var got := 0
	for sd in all_seeds:
		if sd.get("_taken"):
			got += 1
	_seeds.text = "Hạt mầm: %d / %d" % [got, all_seeds.size()] if all_seeds.size() > 0 else ""
	if _msg_left > 0.0:
		_msg_left -= delta
		_msg.modulate.a = clampf(_msg_left, 0.0, 1.0)


func show_hint(text: String) -> void:
	_hint_owner = text
	_hint.text = text


func hide_hint(text: String) -> void:
	if _hint_owner == text:
		_hint.text = ""


func flash_message(text: String, seconds := 2.5) -> void:
	_msg.text = text
	_msg_left = seconds
