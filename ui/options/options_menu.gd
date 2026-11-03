class_name OptionsMenu
extends Control

## Bảng Cài đặt (GDD 8.3): âm lượng nhạc và SFX, đổi phím, toàn màn hình, độ rung màn hình.
## Mọi thay đổi được lưu ngay. Dùng chung cho menu chính và menu tạm dừng.
## Đóng bằng nút "Xong" hoặc Esc → phát `closed`.

signal closed

var _music: HSlider
var _sfx: HSlider
var _shake: HSlider
var _fullscreen: Button
var _keys_button: Button
var _done: Button
var keybind_menu: KeybindMenu


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS  # vẫn dùng được khi game đang tạm dừng
	add_child(UITheme.dim_layer())
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var p := UITheme.panel(Vector2(540, 0))
	center.add_child(p)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	p.add_child(col)
	var title := UITheme.label("Cài đặt", 34, UITheme.PANEL_BORDER)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(title)
	_music = _slider_row(col, "Nhạc nền", AudioManager.music_volume, AudioManager.set_music_volume)
	_sfx = _slider_row(col, "Hiệu ứng âm thanh", AudioManager.sfx_volume, AudioManager.set_sfx_volume)
	_shake = _slider_row(col, "Độ rung màn hình", SettingsManager.screen_shake, SettingsManager.set_screen_shake)

	var fs_row := HBoxContainer.new()
	col.add_child(fs_row)
	var fs_label := UITheme.label("Toàn màn hình", 22)
	fs_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fs_row.add_child(fs_label)
	# Nút bật / tắt (to, dễ bấm hơn CheckButton mặc định)
	_fullscreen = UITheme.button("", false, Vector2(130, 42), 20)
	_fullscreen.toggle_mode = true
	_fullscreen.add_theme_stylebox_override("pressed", UITheme.box(UITheme.ACCENT, UITheme.PANEL_BORDER, 16, 3))
	_fullscreen.add_theme_color_override("font_pressed_color", UITheme.TEXT_DARK)
	_fullscreen.toggled.connect(func(on: bool) -> void:
		_fullscreen.text = "Bật" if on else "Tắt"
		SettingsManager.set_fullscreen(on))
	fs_row.add_child(_fullscreen)
	_set_fullscreen_button(SettingsManager.fullscreen)

	_keys_button = UITheme.button("Đổi phím", false, Vector2(460, 48), 22)
	_keys_button.pressed.connect(_open_keys)
	col.add_child(_keys_button)
	_done = UITheme.button("Xong", true, Vector2(200, 50), 24)
	_done.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_done.pressed.connect(close)
	col.add_child(_done)

	keybind_menu = KeybindMenu.new(false)
	keybind_menu.closed.connect(_keys_button.grab_focus)
	add_child(keybind_menu)
	visible = false


## Hiện bảng, đồng bộ với giá trị đang lưu.
func open() -> void:
	_set_slider(_music, AudioManager.music_volume)
	_set_slider(_sfx, AudioManager.sfx_volume)
	_set_slider(_shake, SettingsManager.screen_shake)
	_set_fullscreen_button(SettingsManager.fullscreen)
	keybind_menu.hide()
	show()
	_music.grab_focus()


func close() -> void:
	if not visible:
		return
	keybind_menu.hide()
	hide()
	closed.emit()


func _open_keys() -> void:
	keybind_menu.open()


func _unhandled_input(event: InputEvent) -> void:
	if visible and not keybind_menu.visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


func _set_fullscreen_button(on: bool) -> void:
	_fullscreen.set_pressed_no_signal(on)
	_fullscreen.text = "Bật" if on else "Tắt"


func _set_slider(s: HSlider, value: float) -> void:
	s.set_value_no_signal(value * 100.0)
	s.get_meta("value_label").text = "%d%%" % int(value * 100.0)


func _slider_row(parent: Node, text: String, value: float, setter: Callable) -> HSlider:
	var row := VBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	parent.add_child(row)
	var head := HBoxContainer.new()
	row.add_child(head)
	var name_label := UITheme.label(text, 22)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(name_label)
	var value_label := UITheme.label("", 22, UITheme.ACCENT)
	head.add_child(value_label)
	var s := HSlider.new()
	s.min_value = 0
	s.max_value = 100
	s.step = 1
	s.custom_minimum_size = Vector2(460, 26)
	s.add_theme_stylebox_override("slider", UITheme.box(Color(0.06, 0.09, 0.07), UITheme.PANEL_BORDER, 8, 2, 4))
	s.add_theme_stylebox_override("grabber_area", UITheme.box(UITheme.ACCENT, Color.TRANSPARENT, 8, 0, 4))
	s.add_theme_stylebox_override("grabber_area_highlight", UITheme.box(UITheme.ACCENT_HOVER, Color.TRANSPARENT, 8, 0, 4))
	s.set_meta("value_label", value_label)
	s.value_changed.connect(func(v: float) -> void:
		value_label.text = "%d%%" % int(v)
		setter.call(v / 100.0))
	row.add_child(s)
	_set_slider(s, value)
	return s
