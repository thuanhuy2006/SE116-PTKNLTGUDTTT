class_name OptionsScreen
extends Control

## Lớp phủ Cài đặt (GDD 8.3) - host luồng của màn hình.
## Đọc giá trị từ AudioManager / SettingsManager khi mở, đẩy xuống OptionsPanel, và biến
## thao tác của người chơi thành lời gọi manager. Đóng bằng nút "Xong" hoặc Esc → phát `closed`
## để nơi mở khôi phục focus.
## KeybindOverlay là scene riêng: host đẩy chữ phím xuống từng hàng, giữ trạng thái chờ nhấn
## phím mới và biến phím / nút chuột thành lời gọi SettingsManager.rebind().
## Đặc tả nguồn: ADR 0004 (host sở hữu luồng) + ADR 0006 (một host cho mỗi màn hình menu).

signal closed
## Phát khi lớp phủ tùy chỉnh nút cảm ứng mở hoặc đóng để màn hình chủ ẩn/hiện logo nền.
signal touch_layout_visibility_changed(opened: bool)

## Chuỗi nhắc khi chưa chọn nút cảm ứng (host sở hữu và đẩy xuống TouchLayoutOverlay).
const TOUCH_CLEAR_PROMPT := "Chạm nút để chỉnh"


const TOUCH_CONTROL_NAMES := {
	&"stick": "Joystick di chuyển",
	&"attack": "Đánh thường",
	&"skill_e": "Kỹ năng E",
	&"ultimate": "Chiêu cuối R",
	&"jump": "Nhảy",
	&"dash": "Lướt / né",
	&"time_switch": "Đổi ngày / đêm",
	&"weapon_sword": "Vũ khí: Kiếm",
	&"weapon_fan": "Vũ khí: Quạt",
	&"weapon_gun": "Vũ khí: Súng",
	&"weapon_hammer": "Vũ khí: Búa",
	&"bag": "Túi đồ",
	&"settings": "Cài đặt",
}

@onready var dim: ColorRect = $Dim
@onready var panel: OptionsPanel = %OptionsPanel
@onready var keybinds: KeybindOverlay = %KeybindOverlay
@onready var touch_layout: TouchLayoutOverlay = %TouchLayoutOverlay

## Hành động đang chờ người chơi nhấn phím mới; rỗng khi không chờ.
var _waiting_action: StringName = &""
var _draft_touch_layout: Dictionary = {}
var _selected_touch_id: StringName = &""
var _dragging_touch := false
var _drag_offset := Vector2.ZERO


func _ready() -> void:
	panel.music.slider.value_changed.connect(_on_slider_changed.bind(panel.music, AudioManager.set_music_volume))
	panel.sfx.slider.value_changed.connect(_on_slider_changed.bind(panel.sfx, AudioManager.set_sfx_volume))
	panel.shake.slider.value_changed.connect(_on_slider_changed.bind(panel.shake, SettingsManager.set_screen_shake))
	panel.fullscreen.button.toggled.connect(_on_fullscreen_toggled)
	panel.graphics.button.pressed.connect(_on_graphics_pressed)
	panel.keys_button.pressed.connect(_on_controls_pressed)
	panel.menu_button.pressed.connect(_on_menu_pressed)
	panel.done_button.pressed.connect(close)
	keybinds.reset_button.pressed.connect(SettingsManager.reset_bindings)
	keybinds.done_button.pressed.connect(_close_keybinds)
	touch_layout.canvas.gui_input.connect(_on_touch_canvas_input)
	touch_layout.size_slider.value_changed.connect(_on_touch_size_changed)
	touch_layout.reset_button.pressed.connect(_on_touch_reset)
	touch_layout.cancel_button.pressed.connect(_close_touch_layout)
	touch_layout.apply_button.pressed.connect(_on_touch_apply)
	for child in keybinds.rows.get_children():
		var row := child as KeybindRow
		if row != null:
			row.button.pressed.connect(_start_wait.bind(row.action))
	SettingsManager.bindings_changed.connect(_refresh_bindings)
	_refresh_bindings()


## Hiện bảng và đồng bộ với giá trị đang lưu trong các manager.
func open(in_game: bool = false) -> void:
	panel.music.set_value(AudioManager.music_volume * 100.0)
	panel.sfx.set_value(AudioManager.sfx_volume * 100.0)
	panel.shake.set_value(SettingsManager.screen_shake * 100.0)
	panel.fullscreen.set_on(SettingsManager.fullscreen)
	panel.graphics.set_index(SettingsManager.graphics_quality)
	panel.fullscreen.visible = not SettingsManager.is_mobile()
	panel.menu_button.visible = in_game
	panel.keys_button.text = "Tùy chỉnh nút" if _use_touch_controls() else "Đổi phím"
	dim.visible = true
	panel.visible = true
	_hide_keybinds()
	_hide_touch_layout()
	show()
	panel.music.slider.grab_focus()


func close() -> void:
	if not visible:
		return
	_hide_keybinds()
	_hide_touch_layout()
	dim.visible = true
	panel.visible = true
	hide()
	closed.emit()


func _use_touch_controls() -> bool:
	return SettingsManager.is_touch_enabled()


func _on_controls_pressed() -> void:
	if _use_touch_controls():
		_open_touch_layout()
	else:
		_open_keybinds()


func _on_menu_pressed() -> void:
	_hide_keybinds()
	_hide_touch_layout()
	dim.visible = true
	panel.visible = true
	hide()
	GameManager.exit_to_title()


func _open_keybinds() -> void:
	_waiting_action = &""
	_refresh_bindings()
	panel.visible = false
	keybinds.show()
	keybinds.done_button.grab_focus()


func _close_keybinds() -> void:
	if not keybinds.visible:
		return
	_hide_keybinds()
	panel.visible = true
	panel.keys_button.grab_focus()


func _hide_keybinds() -> void:
	_waiting_action = &""
	keybinds.hide()


func _open_touch_layout() -> void:
	_draft_touch_layout = SettingsManager.get_touch_layout()
	_dragging_touch = false
	_selected_touch_id = &"attack"
	dim.visible = false
	panel.visible = false
	touch_layout.show()
	touch_layout_visibility_changed.emit(true)
	touch_layout.preview_controls.set_edit_mode(true)
	touch_layout.preview_controls.apply_layout(_draft_touch_layout)
	_select_touch_control(_selected_touch_id)
	_refresh_touch_preview.call_deferred()


func _refresh_touch_preview() -> void:
	if not touch_layout.visible:
		return
	touch_layout.preview_controls.apply_layout(_draft_touch_layout)
	if _selected_touch_id != &"":
		_select_touch_control(_selected_touch_id)


func _close_touch_layout() -> void:
	if not touch_layout.visible:
		return
	_hide_touch_layout()
	dim.visible = true
	panel.visible = true
	panel.keys_button.grab_focus()


func _hide_touch_layout() -> void:
	var was_visible := touch_layout.visible
	_dragging_touch = false
	_selected_touch_id = &""
	touch_layout.clear_selection_display(TOUCH_CLEAR_PROMPT)
	touch_layout.hide()
	if was_visible:
		touch_layout_visibility_changed.emit(false)


func _select_touch_control(id: StringName) -> void:
	_selected_touch_id = id
	if id == &"":
		touch_layout.clear_selection_display(TOUCH_CLEAR_PROMPT)
		return
	var sc: float = _draft_scale(id)
	var rect: Rect2 = touch_layout.preview_controls.control_rect_local(id)
	var title: String = String(TOUCH_CONTROL_NAMES.get(id, String(id)))
	touch_layout.set_selected_display(title, int(round(sc * 100.0)), rect)


func _draft_scale(id: StringName) -> float:
	var key := String(id)
	if _draft_touch_layout.has(key) and _draft_touch_layout[key] is Dictionary:
		return clampf(float((_draft_touch_layout[key] as Dictionary).get("scale", 1.0)),
			SettingsManager.TOUCH_SCALE_MIN, SettingsManager.TOUCH_SCALE_MAX)
	return touch_layout.preview_controls.control_scale(id)


func _on_touch_canvas_input(event: InputEvent) -> void:
	if not touch_layout.visible:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		if mb.pressed:
			var hit_id: StringName = touch_layout.preview_controls.hit_editable(mb.position)
			if hit_id != &"":
				_select_touch_control(hit_id)
				_dragging_touch = true
				_drag_offset = touch_layout.preview_controls.control_center_local(hit_id) - mb.position
			else:
				_dragging_touch = false
		else:
			_dragging_touch = false
	elif event is InputEventMouseMotion and _dragging_touch and _selected_touch_id != &"":
		var mm := event as InputEventMouseMotion
		var sc: float = _draft_scale(_selected_touch_id)
		var entry: Dictionary = touch_layout.preview_controls.set_control_center_and_scale(
			_selected_touch_id, mm.position + _drag_offset, sc)
		if not entry.is_empty():
			_draft_touch_layout[String(_selected_touch_id)] = entry
		touch_layout.update_selection_rect(
			touch_layout.preview_controls.control_rect_local(_selected_touch_id),
			int(round(sc * 100.0)))


func _on_touch_size_changed(value: float) -> void:
	if not touch_layout.visible or _selected_touch_id == &"":
		return
	var sc: float = clampf(value / 100.0, SettingsManager.TOUCH_SCALE_MIN, SettingsManager.TOUCH_SCALE_MAX)
	var center: Vector2 = touch_layout.preview_controls.control_center_local(_selected_touch_id)
	var entry: Dictionary = touch_layout.preview_controls.set_control_center_and_scale(_selected_touch_id, center, sc)
	if not entry.is_empty():
		_draft_touch_layout[String(_selected_touch_id)] = entry
	touch_layout.update_selection_rect(
		touch_layout.preview_controls.control_rect_local(_selected_touch_id),
		int(round(sc * 100.0)))


func _on_touch_reset() -> void:
	_draft_touch_layout.clear()
	_dragging_touch = false
	touch_layout.preview_controls.apply_layout({})
	if _selected_touch_id == &"":
		_selected_touch_id = &"attack"
	_select_touch_control(_selected_touch_id)


func _on_touch_apply() -> void:
	SettingsManager.set_touch_layout(_draft_touch_layout)
	_close_touch_layout()


## Bắt đầu chờ phím mới cho `action`; hàng đang chờ trước đó được trả lại chữ cũ.
func _start_wait(action: StringName) -> void:
	if _waiting_action != &"":
		var previous := keybinds.get_row(_waiting_action)
		if previous != null:
			previous.set_binding(SettingsManager.binding_text(String(_waiting_action)))
	_waiting_action = action
	var row := keybinds.get_row(action)
	if row != null:
		row.set_binding("Nhấn phím mới…")


## Đẩy chữ phím hiện tại của mọi hành động xuống các hàng.
func _refresh_bindings() -> void:
	for child in keybinds.rows.get_children():
		var row := child as KeybindRow
		if row != null:
			row.set_binding(SettingsManager.binding_text(String(row.action)))


func _input(event: InputEvent) -> void:
	if _waiting_action == &"" or not keybinds.visible:
		return
	var is_key: bool = event is InputEventKey and event.pressed and not event.echo
	var is_mouse: bool = event is InputEventMouseButton and event.pressed
	if not (is_key or is_mouse):
		return
	get_viewport().set_input_as_handled()
	var action := _waiting_action
	_waiting_action = &""
	var row := keybinds.get_row(action)
	if is_key and event.physical_keycode == KEY_ESCAPE:
		if row != null:
			row.set_binding(SettingsManager.binding_text(String(action)))  # hủy
		return
	SettingsManager.rebind(String(action), event)
	_refresh_bindings()


func _on_slider_changed(value: float, row: LabeledSlider, setter: Callable) -> void:
	row.set_value(value)
	setter.call(value / 100.0)


func _on_fullscreen_toggled(on: bool) -> void:
	panel.fullscreen.set_on(on)
	SettingsManager.set_fullscreen(on)


## Bấm nút đồ họa → sang mức kế tiếp (Thấp → Vừa → Cao → Thấp), áp dụng và lưu ngay.
func _on_graphics_pressed() -> void:
	var next := panel.graphics.next_index()
	panel.graphics.set_index(next)
	SettingsManager.set_graphics_quality(next)


func _unhandled_input(event: InputEvent) -> void:
	if not visible or not event.is_action_pressed("ui_cancel"):
		return
	get_viewport().set_input_as_handled()
	if touch_layout.visible:
		_close_touch_layout()
	elif keybinds.visible and _waiting_action == &"":
		_close_keybinds()
	else:
		close()
