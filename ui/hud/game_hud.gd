extends CanvasLayer

## HUD chung trong màn chơi (GameManager tự gắn, không cần thêm vào scene màn):
## - Góc trên trái: thanh máu "Máu hiện tại / Máu tối đa" (GDD 8.2), đọc từ node `Health` của Foxy.
## - Góc trên phải: nút bánh răng → mở menu tạm dừng (giống nhấn Esc).

const BAR_SIZE := Vector2(280, 24)

var gear_button: Button
var hp_label: Label
var _hp_fill: Panel
var _hp_lag: Panel
var _health: Node
var _flash := 0.0


func _init() -> void:
	layer = 5
	process_mode = Node.PROCESS_MODE_ALWAYS
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# Thanh máu: nền tối → phần "vừa mất" (vàng, tụt chậm) → phần máu còn lại (đỏ hồng)
	var bar := Panel.new()
	bar.name = "HealthBar"
	bar.position = Vector2(16, 16)
	bar.size = BAR_SIZE + Vector2(8, 8)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_theme_stylebox_override("panel", UITheme.box(Color(0.06, 0.05, 0.07, 0.8), UITheme.PANEL_BORDER, 10, 2, 0))
	root.add_child(bar)
	_hp_lag = _bar_fill(bar, Color(1.0, 0.82, 0.45))
	_hp_fill = _bar_fill(bar, Color(0.92, 0.27, 0.38))
	hp_label = UITheme.label("", 17)
	hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hp_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hp_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	bar.add_child(hp_label)

	gear_button = Button.new()
	gear_button.tooltip_text = "Tạm dừng (Esc)"
	gear_button.focus_mode = Control.FOCUS_NONE
	gear_button.anchor_left = 1.0
	gear_button.anchor_right = 1.0
	gear_button.offset_left = -66
	gear_button.offset_right = -14
	gear_button.offset_top = 12
	gear_button.offset_bottom = 64
	gear_button.add_theme_stylebox_override("normal", UITheme.box(Color(0.06, 0.08, 0.07, 0.55), Color.TRANSPARENT, 26, 0, 0))
	gear_button.add_theme_stylebox_override("hover", UITheme.box(Color(0.15, 0.2, 0.17, 0.8), UITheme.PANEL_BORDER, 26, 2, 0))
	gear_button.add_theme_stylebox_override("pressed", UITheme.box(Color(0.05, 0.06, 0.05, 0.9), UITheme.PANEL_BORDER, 26, 2, 0))
	gear_button.pressed.connect(func() -> void: GameManager.toggle_pause())
	root.add_child(gear_button)
	var gear := GearIcon.new()
	gear.set_anchors_preset(Control.PRESET_FULL_RECT)
	gear_button.add_child(gear)


func _bar_fill(parent: Control, color: Color) -> Panel:
	var p := Panel.new()
	p.position = Vector2(4, 4)
	p.size = BAR_SIZE
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", UITheme.box(color, Color.TRANSPARENT, 7, 0, 0))
	parent.add_child(p)
	return p


func _process(delta: float) -> void:
	if not visible:
		return
	if _health == null or not is_instance_valid(_health):
		_bind_player()
	# Phần máu vừa mất tụt dần theo phần máu còn lại
	_hp_lag.size.x = move_toward(_hp_lag.size.x, _hp_fill.size.x, delta * BAR_SIZE.x * 0.8)
	if _flash > 0.0:
		_flash = maxf(_flash - delta * 3.0, 0.0)
		_hp_fill.modulate = Color(1, 1, 1).lerp(Color(2, 2, 2), _flash)


func _bind_player() -> void:
	_health = null
	var ps := get_tree().get_nodes_in_group("player")
	if ps.is_empty():
		return
	_health = ps[0].get_node_or_null("Health")
	if _health == null:
		return
	_health.changed.connect(_on_health_changed)
	_on_health_changed(_health.hp, _health.max_hp)
	_hp_lag.size.x = _hp_fill.size.x


func _on_health_changed(hp: int, max_hp: int) -> void:
	var k := clampf(float(hp) / maxf(max_hp, 1), 0.0, 1.0)
	if _hp_fill.size.x > BAR_SIZE.x * k + 0.5:
		_flash = 1.0
	_hp_fill.size.x = BAR_SIZE.x * k
	_hp_fill.visible = hp > 0
	hp_label.text = "%d / %d" % [hp, max_hp]


## Biểu tượng bánh răng.
class GearIcon extends Control:
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := size * 0.5
		var col := UITheme.TEXT
		var r := minf(size.x, size.y) * 0.3
		for i in 8:
			var dir := Vector2.RIGHT.rotated(TAU * i / 8.0)
			var side := dir.orthogonal() * r * 0.28
			var base := c + dir * r * 0.8
			var tip := c + dir * r * 1.35
			draw_colored_polygon(PackedVector2Array([base - side, tip - side * 0.75, tip + side * 0.75, base + side]), col)
		draw_circle(c, r, col)
		draw_circle(c, r * 0.42, Color(0.06, 0.08, 0.07))
