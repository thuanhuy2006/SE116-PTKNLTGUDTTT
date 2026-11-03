extends CanvasLayer

## Menu tạm dừng (GDD 8.3). GameManager tự gắn khi đang ở trong màn chơi.
## Esc hoặc nút bánh răng → dừng mọi thứ (SceneTree.paused), các lựa chọn ở giữa màn hình:
##   Tiếp tục                – chơi tiếp, ẩn menu
##   Chơi lại từ checkpoint  – về checkpoint mới nhất, hồi đầy máu
##   Danh sách điều khiển    – xem các phím đang dùng
##   Cài đặt                 – âm lượng, đổi phím, toàn màn hình, độ rung
##   Về bản đồ               – về Bản đồ thế giới (chọn màn)

## Chỉ bật khi đang ở trong màn chơi (GameManager đặt).
var enabled := false
var resume_button: Button
var checkpoint_button: Button
var controls_button: Button
var settings_button: Button
var map_button: Button
var options_menu: OptionsMenu
var controls_menu: KeybindMenu

var _root: Control
var _paused_by_us := false


func _init() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	_root.add_child(UITheme.dim_layer())
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)
	var p := UITheme.panel(Vector2(400, 0))
	center.add_child(p)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	p.add_child(col)
	var title := UITheme.label("Tạm dừng", 36, UITheme.PANEL_BORDER)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(title)
	resume_button = _add(col, "Tiếp tục", true, close)
	checkpoint_button = _add(col, "Chơi lại từ checkpoint", false, func() -> void: GameManager.restart_from_checkpoint())
	controls_button = _add(col, "Danh sách điều khiển", false, _open_controls)
	settings_button = _add(col, "Cài đặt", false, _open_settings)
	map_button = _add(col, "Về bản đồ", false, func() -> void: GameManager.go_to_level_select())
	options_menu = OptionsMenu.new()
	options_menu.closed.connect(_focus_if_open.bind(settings_button))
	_root.add_child(options_menu)
	controls_menu = KeybindMenu.new(true)
	controls_menu.closed.connect(_focus_if_open.bind(controls_button))
	_root.add_child(controls_menu)
	_root.visible = false


func _add(parent: Node, text: String, primary: bool, action: Callable) -> Button:
	var b := UITheme.button(text, primary, Vector2(340, 52), 24)
	b.pressed.connect(action)
	parent.add_child(b)
	return b


func is_open() -> bool:
	return _root.visible


func open() -> void:
	if not enabled or is_open():
		return
	# Đang có thứ khác dừng game (ví dụ cutscene tuyệt chiêu) thì không mở
	if get_tree().paused:
		return
	get_tree().paused = true
	_paused_by_us = true
	_root.visible = true
	resume_button.grab_focus()


func close() -> void:
	if not is_open():
		return
	options_menu.hide()
	controls_menu.hide()
	_root.visible = false
	if _paused_by_us:
		get_tree().paused = false
	_paused_by_us = false


func toggle() -> void:
	if is_open():
		close()
	else:
		open()


func _unhandled_input(event: InputEvent) -> void:
	# Bảng con (Cài đặt, Đổi phím, Danh sách điều khiển) tự xử lý Esc trước khi tới đây
	if not enabled or not event.is_action_pressed("ui_cancel"):
		return
	get_viewport().set_input_as_handled()
	toggle()


func _open_settings() -> void:
	options_menu.open()


func _open_controls() -> void:
	controls_menu.open()


func _focus_if_open(button: Button) -> void:
	if is_open():
		button.grab_focus()
