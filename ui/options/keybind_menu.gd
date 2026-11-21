class_name KeybindMenu
extends Control

## Bảng phím điều khiển.
## - Chế độ đổi phím (`read_only = false`, mở từ Cài đặt): bấm ô phím → nhấn phím / nút chuột mới.
##   Esc hủy. Có nút "Khôi phục mặc định".
## - Chế độ xem (`read_only = true`, mục "Danh sách điều khiển" của menu tạm dừng): chỉ liệt kê.
## Đóng bằng nút "Xong" hoặc Esc → phát `closed`.

signal closed

var read_only := false
var key_buttons := {}  # action → Button
var _waiting_action := ""
var _list: VBoxContainer
var _title: Label
var _reset: Button
var _done: Button


func _init(view_only := false) -> void:
	read_only = view_only
	set_anchors_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(UITheme.dim_layer())
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var p := UITheme.panel(Vector2(600, 0))
	center.add_child(p)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	p.add_child(col)
	_title = UITheme.label("Danh sách điều khiển" if read_only else "Đổi phím", 32, UITheme.PANEL_BORDER)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_title)
	if not read_only:
		var tip := UITheme.label("Bấm vào ô phím rồi nhấn phím hoặc nút chuột mới. Esc để hủy.", 16, Color(0.85, 0.85, 0.8))
		tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(tip)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(540, 340)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	var pad := MarginContainer.new()  # chừa chỗ cho thanh cuộn bên phải
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.add_theme_constant_override("margin_right", 22)
	scroll.add_child(pad)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 8)
	pad.add_child(_list)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 16)
	col.add_child(buttons)
	if not read_only:
		_reset = UITheme.button("Khôi phục mặc định", false, Vector2(240, 48), 20)
		_reset.pressed.connect(func() -> void: SettingsManager.reset_bindings())
		buttons.add_child(_reset)
	_done = UITheme.button("Xong", true, Vector2(160, 48), 22)
	_done.pressed.connect(close)
	buttons.add_child(_done)
	visible = false


func _ready() -> void:
	SettingsManager.bindings_changed.connect(_rebuild)
	_rebuild()


func open() -> void:
	_waiting_action = ""
	_rebuild()
	show()
	_done.grab_focus()


func close() -> void:
	if not visible:
		return
	_waiting_action = ""
	hide()
	closed.emit()


func _rebuild() -> void:
	for c in _list.get_children():
		c.queue_free()
	key_buttons.clear()
	for entry in SettingsManager.rebindable_actions():
		var action: String = entry[0]
		var row := _row(entry[1])
		if read_only:
			row.add_child(_key_label(SettingsManager.binding_text(action)))
		else:
			var b := UITheme.button(SettingsManager.binding_text(action), false, Vector2(250, 40), 18)
			b.pressed.connect(_start_wait.bind(action))
			row.add_child(b)
			key_buttons[action] = b
	if read_only:
		for entry in SettingsManager.FIXED_KEYS:
			_row(entry[1]).add_child(_key_label(entry[0]))


func _row(text: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	_list.add_child(row)
	var l := UITheme.label(text, 20)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	return row


func _key_label(text: String) -> Label:
	var l := UITheme.label(text, 20, UITheme.ACCENT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	return l


func _start_wait(action: String) -> void:
	_waiting_action = action
	var b: Button = key_buttons[action]
	b.text = "Nhấn phím mới…"


func _input(event: InputEvent) -> void:
	if not visible or _waiting_action == "":
		return
	var is_key: bool = event is InputEventKey and event.pressed and not event.echo
	var is_mouse: bool = event is InputEventMouseButton and event.pressed
	if not (is_key or is_mouse):
		return
	get_viewport().set_input_as_handled()
	var action := _waiting_action
	_waiting_action = ""
	if is_key and event.physical_keycode == KEY_ESCAPE:
		key_buttons[action].text = SettingsManager.binding_text(action)  # hủy
		return
	SettingsManager.rebind(action, event)


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()
