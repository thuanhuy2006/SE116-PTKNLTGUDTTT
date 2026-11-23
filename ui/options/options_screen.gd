class_name OptionsScreen
extends Control

## Lớp phủ Cài đặt (GDD 8.3) - host luồng của màn hình.
## Đọc giá trị từ AudioManager / SettingsManager khi mở, đẩy xuống OptionsPanel, và biến
## thao tác của người chơi thành lời gọi manager. Đóng bằng nút "Xong" hoặc Esc → phát `closed`
## để nơi mở khôi phục focus.
## KeybindMenu tạm thời còn dựng bằng code; lớp phủ phím sẽ chuyển sang scene sau.
## Đặc tả nguồn: ADR 0004 (host sở hữu luồng) + ADR 0006 (một host cho mỗi màn hình menu).

signal closed

@onready var panel: OptionsPanel = %OptionsPanel

## Danh sách phím tạm thời, dựng trong host; lớp phủ phím sẽ chuyển sang scene sau.
var keybinds: KeybindMenu


func _ready() -> void:
	keybinds = KeybindMenu.new(false)
	keybinds.closed.connect(panel.keys_button.grab_focus)
	add_child(keybinds)
	panel.music.slider.value_changed.connect(_on_music_changed)
	panel.sfx.slider.value_changed.connect(_on_sfx_changed)
	panel.shake.slider.value_changed.connect(_on_shake_changed)
	panel.fullscreen.button.toggled.connect(_on_fullscreen_toggled)
	panel.keys_button.pressed.connect(keybinds.open)
	panel.done_button.pressed.connect(close)


## Hiện bảng và đồng bộ với giá trị đang lưu trong các manager.
func open() -> void:
	panel.music.set_value(AudioManager.music_volume * 100.0)
	panel.sfx.set_value(AudioManager.sfx_volume * 100.0)
	panel.shake.set_value(SettingsManager.screen_shake * 100.0)
	panel.fullscreen.set_on(SettingsManager.fullscreen)
	keybinds.hide()
	show()
	panel.music.slider.grab_focus()


func close() -> void:
	if not visible:
		return
	keybinds.hide()
	hide()
	closed.emit()


func _on_music_changed(value: float) -> void:
	panel.music.set_value(value)
	AudioManager.set_music_volume(value / 100.0)


func _on_sfx_changed(value: float) -> void:
	panel.sfx.set_value(value)
	AudioManager.set_sfx_volume(value / 100.0)


func _on_shake_changed(value: float) -> void:
	panel.shake.set_value(value)
	SettingsManager.set_screen_shake(value / 100.0)


func _on_fullscreen_toggled(on: bool) -> void:
	panel.fullscreen.set_on(on)
	SettingsManager.set_fullscreen(on)


func _unhandled_input(event: InputEvent) -> void:
	# Esc khi bảng phím đang mở để bảng phím tự xử lý.
	if visible and not keybinds.visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()
