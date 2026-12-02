class_name OptionsScreen
extends Control

## Lớp phủ Cài đặt (GDD 8.3) - host luồng của màn hình.
## Đọc giá trị từ AudioManager / SettingsManager khi mở, đẩy xuống OptionsPanel, và biến
## thao tác của người chơi thành lời gọi manager. Đóng bằng nút "Xong" hoặc Esc → phát `closed`
## để nơi mở khôi phục focus.
## KeybindOverlay là scene riêng: host đẩy chữ phím xuống từng hàng, giữ trạng thái chờ nhấn
## phím mới và biến phím / nút chuột thành lời gọi SettingsManager.rebind(). Phím trùng được
## đổi chỗ và host báo hành động đang giữ phím qua KeybindOverlay.set_notice().
## Mỗi hàng có nút "Mặc định" riêng: host nối nó vào SettingsManager.reset_action() để chỉ trả
## hành động đó về phím gốc; nút "Khôi phục mặc định" của bảng vẫn gọi reset_bindings() cho tất cả.
## Đặc tả nguồn: ADR 0004 (host sở hữu luồng) + ADR 0006 (một host cho mỗi màn hình menu).

signal closed

@onready var panel: OptionsPanel = %OptionsPanel
@onready var keybinds: KeybindOverlay = %KeybindOverlay

## Hành động đang chờ người chơi nhấn phím mới; rỗng khi không chờ.
var _waiting_action: StringName = &""


func _ready() -> void:
	panel.music.slider.value_changed.connect(_on_slider_changed.bind(panel.music, AudioManager.set_music_volume))
	panel.sfx.slider.value_changed.connect(_on_slider_changed.bind(panel.sfx, AudioManager.set_sfx_volume))
	panel.shake.slider.value_changed.connect(_on_slider_changed.bind(panel.shake, SettingsManager.set_screen_shake))
	panel.fullscreen.button.toggled.connect(_on_fullscreen_toggled)
	panel.keys_button.pressed.connect(_open_keybinds)
	panel.done_button.pressed.connect(close)
	keybinds.reset_button.pressed.connect(_reset_all_bindings)
	keybinds.done_button.pressed.connect(_close_keybinds)
	for child in keybinds.rows.get_children():
		var row := child as KeybindRow
		if row != null:
			row.button.pressed.connect(_start_wait.bind(row.action))
			row.reset_button.pressed.connect(_reset_action.bind(row.action))
	SettingsManager.bindings_changed.connect(_refresh_bindings)
	_refresh_bindings()


## Hiện bảng và đồng bộ với giá trị đang lưu trong các manager.
func open() -> void:
	panel.music.set_value(AudioManager.music_volume * 100.0)
	panel.sfx.set_value(AudioManager.sfx_volume * 100.0)
	panel.shake.set_value(SettingsManager.screen_shake * 100.0)
	panel.fullscreen.set_on(SettingsManager.fullscreen)
	_hide_keybinds()
	show()
	panel.music.slider.grab_focus()


func close() -> void:
	if not visible:
		return
	_hide_keybinds()
	hide()
	closed.emit()


func _open_keybinds() -> void:
	_waiting_action = &""
	keybinds.set_notice("")
	_refresh_bindings()
	keybinds.show()
	keybinds.done_button.grab_focus()


func _close_keybinds() -> void:
	if not keybinds.visible:
		return
	_hide_keybinds()
	panel.keys_button.grab_focus()


func _hide_keybinds() -> void:
	_waiting_action = &""
	keybinds.set_notice("")
	keybinds.hide()


## Bắt đầu chờ phím mới cho `action`; hàng đang chờ trước đó được trả lại chữ cũ.
func _start_wait(action: StringName) -> void:
	_cancel_wait()
	_waiting_action = action
	keybinds.set_notice("")
	var row := keybinds.get_row(action)
	if row != null:
		row.set_binding("Nhấn phím mới…")


## Hủy lần chờ phím hiện tại: trả hàng đang chờ về chữ phím đang dùng và xóa thông báo.
func _cancel_wait() -> void:
	if _waiting_action == &"":
		return
	var row := keybinds.get_row(_waiting_action)
	_waiting_action = &""
	if row != null:
		row.set_binding(SettingsManager.binding_text(String(row.action)))
	keybinds.set_notice("")


## Đặt lại phím của RIÊNG hành động `action` (nút "Mặc định" ở hàng đó); hàng khác giữ nguyên.
## Bị chặn thì báo rõ hành động đang giữ phím mặc định, không đổi phím nào.
func _reset_action(action: StringName) -> void:
	_cancel_wait()
	var title := SettingsManager.action_title(String(action))
	if SettingsManager.reset_action(String(action)):
		keybinds.set_notice("%s đã trở về phím mặc định." % title)
	elif SettingsManager.blocked_owner != &"":
		keybinds.set_notice("%s không thể về mặc định vì %s đang giữ phím đó." % [
			title, SettingsManager.action_title(String(SettingsManager.blocked_owner))])


## Trả TẤT CẢ hành động về phím gốc (nút "Khôi phục mặc định" của bảng).
func _reset_all_bindings() -> void:
	_cancel_wait()
	SettingsManager.reset_bindings()
	keybinds.set_notice("Đã khôi phục mọi phím về mặc định.")


## Cú bấm có rơi vào nút nào của bảng đổi phím không (ô phím, nút "Mặc định", Khôi phục, Xong).
## Có thì nhường cú bấm cho nút, thay vì biến nút chuột thành phím mới của hàng đang chờ.
func _panel_button_at(pos: Vector2) -> bool:
	for child in keybinds.rows.get_children():
		var row := child as KeybindRow
		if row == null:
			continue
		if _hit(row.button, pos) or _hit(row.reset_button, pos):
			return true
	return _hit(keybinds.reset_button, pos) or _hit(keybinds.done_button, pos)


## Control đang hiện và chứa điểm `pos` (toạ độ viewport).
func _hit(control: Control, pos: Vector2) -> bool:
	return control.is_visible_in_tree() and control.get_global_rect().has_point(pos)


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
	if is_key and event.physical_keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		_cancel_wait()  # hủy: giữ nguyên phím đang dùng của hành động
		return
	if is_mouse and _panel_button_at(event.position):
		_cancel_wait()  # nhường cú bấm cho nút của bảng
		return
	get_viewport().set_input_as_handled()
	var action := _waiting_action
	_waiting_action = &""
	var owner := SettingsManager.rebind(String(action), event)
	_refresh_bindings()
	if SettingsManager.blocked_owner != &"":
		keybinds.set_notice("%s đang thuộc %s (không đổi phím được) → giữ nguyên." % [
			SettingsManager.event_text(event),
			SettingsManager.action_title(String(SettingsManager.blocked_owner))])
	elif owner != &"":
		keybinds.set_notice("%s đang thuộc %s → đã đổi chỗ." % [
			SettingsManager.event_text(event), SettingsManager.action_title(String(owner))])
	else:
		keybinds.set_notice("")


func _on_slider_changed(value: float, row: LabeledSlider, setter: Callable) -> void:
	row.set_value(value)
	setter.call(value / 100.0)


func _on_fullscreen_toggled(on: bool) -> void:
	panel.fullscreen.set_on(on)
	SettingsManager.set_fullscreen(on)


func _unhandled_input(event: InputEvent) -> void:
	if not visible or not event.is_action_pressed("ui_cancel"):
		return
	get_viewport().set_input_as_handled()
	if keybinds.visible and _waiting_action == &"":
		_close_keybinds()
	else:
		close()
