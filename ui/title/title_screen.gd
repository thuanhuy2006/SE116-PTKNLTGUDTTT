extends Control

## Host luồng màn hình tiêu đề (GDD 8.3): gradient, silhouette, tiêu đề, bốn nút,
## hộp xác nhận và lớp phủ Cài đặt đều do scene dựng sẵn; script chỉ nối signal và
## quyết định hiện / ẩn, disabled, focus.
## - Chơi mới: bắt đầu lại từ màn 1 (hỏi xác nhận nếu đang có tiến trình) → Bản đồ thế giới.
## - Tiếp tục: về Bản đồ thế giới với tiến trình đã lưu (mờ đi khi chưa có tiến trình).
## - Cài đặt: mở lớp phủ Cài đặt; đóng xong trả focus về Cài đặt.
## - Thoát: đóng trò chơi.
## Đặc tả nguồn: ADR 0004 (host sở hữu luồng) + ADR 0006 (một host cho mỗi màn hình menu).

@onready var menu: TitleMenu = $TitleMenu
@onready var options_screen: OptionsScreen = %OptionsScreen
@onready var confirm_overlay: ConfirmOverlay = %ConfirmOverlay


func _ready() -> void:
	menu.get_button(&"NewGameButton").pressed.connect(_on_new_game)
	menu.get_button(&"ContinueButton").pressed.connect(GameManager.continue_game)
	menu.get_button(&"SettingsButton").pressed.connect(options_screen.open)
	menu.get_button(&"ExitButton").pressed.connect(GameManager.quit_game)
	options_screen.closed.connect(_focus_settings)
	confirm_overlay.confirm_button.pressed.connect(GameManager.new_game)
	confirm_overlay.cancel_button.pressed.connect(_cancel_confirm)

	var continue_button := menu.get_button(&"ContinueButton")
	continue_button.disabled = not GameManager.has_progress()
	var first := continue_button if not continue_button.disabled else menu.get_button(&"NewGameButton")
	first.grab_focus.call_deferred()


## Chơi mới: hỏi xác nhận khi đã có tiến trình, ngược lại bắt đầu ngay.
func _on_new_game() -> void:
	if GameManager.has_progress():
		confirm_overlay.show()
		confirm_overlay.cancel_button.grab_focus()
	else:
		GameManager.new_game()


## Đóng hộp xác nhận và trả focus về Chơi mới.
func _cancel_confirm() -> void:
	confirm_overlay.hide()
	menu.get_button(&"NewGameButton").grab_focus()


## Lớp phủ Cài đặt đóng xong (nút Xong hoặc Esc) → trả focus về Cài đặt.
func _focus_settings() -> void:
	menu.get_button(&"SettingsButton").grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	# Esc chỉ đóng hộp xác nhận; lớp phủ Cài đặt tự xử lý Esc của nó.
	if confirm_overlay.visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_cancel_confirm()
