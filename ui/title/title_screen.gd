extends Control

## Host luồng màn hình tiêu đề (GDD 8.3): gradient, silhouette, tiêu đề, năm nút,
## hộp xác nhận, bảng Chế độ Vô Tận và lớp phủ Cài đặt đều do scene dựng sẵn; script chỉ nối
## signal và quyết định hiện / ẩn, disabled, focus.
## - Chơi mới: bắt đầu lại từ màn 1 (hỏi xác nhận nếu đang có tiến trình) → Bản đồ thế giới.
## - Tiếp tục: về Bản đồ thế giới với tiến trình đã lưu (mờ đi khi chưa có tiến trình).
## - Chế độ Vô Tận: mở bảng Kỷ lục cá nhân + Tiếp tục run (GĐ X-Y) / Bắt đầu run mới (TICKET-01).
## - Cài đặt: mở lớp phủ Cài đặt; đóng xong trả focus về Cài đặt.
## - Thoát: đóng trò chơi.
## Đặc tả nguồn: ADR 0004 (host sở hữu luồng) + ADR 0006 (một host cho mỗi màn hình menu).

const EndlessEntryOverlayScript := preload("res://ui/title/endless_entry_overlay.gd")

## Thông báo khi Đấu trường Endless chưa có trong bản build (TICKET-03 thêm scene).
const ARENA_MISSING_TEXT := "Đấu trường Vô Tận đang được xây dựng – run đã được lưu."

@onready var menu: TitleMenu = $TitleMenu
@onready var hover_pointer: TextureRect = %HoverPointer
@onready var options_screen: OptionsScreen = %OptionsScreen
@onready var confirm_overlay: ConfirmOverlay = %ConfirmOverlay
@onready var endless_overlay: EndlessEntryOverlayScript = %EndlessEntryOverlay

var _hovered_button: TexturedActionButton = null


func _ready() -> void:
	menu.get_button(&"NewGameButton").pressed.connect(_on_new_game)
	menu.get_button(&"ContinueButton").pressed.connect(GameManager.continue_game)
	menu.get_button(&"EndlessModeButton").pressed.connect(open_endless)
	menu.get_button(&"SettingsButton").pressed.connect(_on_open_options)
	menu.get_button(&"ExitButton").pressed.connect(GameManager.quit_game)
	options_screen.closed.connect(_focus_settings)
	confirm_overlay.confirm_button.pressed.connect(GameManager.new_game)
	confirm_overlay.cancel_button.pressed.connect(_cancel_confirm)
	endless_overlay.continue_button.pressed.connect(_on_endless_continue)
	endless_overlay.new_run_button.pressed.connect(_on_endless_new_run)
	endless_overlay.close_button.pressed.connect(close_endless)
	endless_overlay.confirm_button.pressed.connect(_start_endless_run)
	endless_overlay.cancel_button.pressed.connect(_cancel_endless_confirm)

	var continue_button := menu.get_button(&"ContinueButton")
	continue_button.disabled = not GameManager.has_progress()
	var first := continue_button if not continue_button.disabled else menu.get_button(&"NewGameButton")
	first.grab_focus.call_deferred()

	for btn_name: StringName in [&"NewGameButton", &"ContinueButton", &"EndlessModeButton", &"SettingsButton", &"ExitButton"]:
		var btn := menu.get_button(btn_name)
		if btn != null:
			btn.mouse_entered.connect(_on_menu_button_hovered.bind(btn))
			btn.mouse_exited.connect(_on_menu_button_unhovered.bind(btn))


func _on_menu_button_hovered(btn: TexturedActionButton) -> void:
	if btn == null or btn.disabled:
		return
	_hovered_button = btn
	_position_hover_pointer(btn)
	hover_pointer.show()


func _on_menu_button_unhovered(btn: TexturedActionButton) -> void:
	if _hovered_button == btn:
		_hovered_button = null
		hover_pointer.hide()


func _position_hover_pointer(btn: TexturedActionButton) -> void:
	var btn_rect := btn.get_global_rect()
	var ptr_size := hover_pointer.size
	hover_pointer.global_position = Vector2(
		btn_rect.position.x - ptr_size.x - 10.0,
		btn_rect.position.y + (btn_rect.size.y - ptr_size.y) * 0.5 - 1.0
	)


## Chơi mới: hỏi xác nhận khi đã có tiến trình, ngược lại bắt đầu ngay.
func _on_new_game() -> void:
	hover_pointer.hide()
	if GameManager.has_progress():
		confirm_overlay.show()
		confirm_overlay.cancel_button.grab_focus()
	else:
		GameManager.new_game()


func _on_open_options() -> void:
	hover_pointer.hide()
	options_screen.open()


## Đóng hộp xác nhận và trả focus về Chơi mới.
func _cancel_confirm() -> void:
	confirm_overlay.hide()
	menu.get_button(&"NewGameButton").grab_focus()


## Lớp phủ Cài đặt đóng xong (nút Xong hoặc Esc) → trả focus về Cài đặt.
func _focus_settings() -> void:
	menu.get_button(&"SettingsButton").grab_focus()


# --- Chế độ Vô Tận ------------------------------------------------------------

## Mở bảng Chế độ Vô Tận với Kỷ lục cá nhân và trạng thái run đang lưu.
func open_endless() -> void:
	hover_pointer.hide()
	_refresh_endless()
	endless_overlay.confirm_box.hide()
	endless_overlay.show()
	var focus_target := endless_overlay.continue_button if endless_overlay.continue_button.visible \
			else endless_overlay.new_run_button
	focus_target.grab_focus()


func close_endless() -> void:
	endless_overlay.confirm_box.hide()
	endless_overlay.hide()
	menu.get_button(&"EndlessModeButton").grab_focus()


## Đẩy Kỷ lục + nhãn "Tiếp tục run (GĐ X-Y)" vào bảng; nút Tiếp tục chỉ hiện khi có run hợp lệ.
func _refresh_endless() -> void:
	var rec: Dictionary = EndlessRunManager.get_record()
	var best_stage := int(rec.best_stage)
	var stage_text := "Giai đoạn cao nhất: —"
	if best_stage > 0:
		stage_text = "Giai đoạn cao nhất: %d-%d" % [best_stage, int(rec.best_round)]
	endless_overlay.set_record(stage_text,
		"Số Boss đã hạ: %d" % int(rec.total_bosses_defeated),
		"Tổng số lượt chơi: %d" % int(rec.total_runs),
		"Chuỗi thắng dài nhất: %d" % int(rec.get("best_win_streak", 0)))
	var saved: Dictionary = EndlessRunManager.get_saved_run_summary()
	var has_run := not saved.is_empty()
	endless_overlay.continue_button.visible = has_run
	endless_overlay.continue_button.disabled = not has_run
	if has_run:
		endless_overlay.set_continue_text("Tiếp tục run (GĐ %d-%d)" % [int(saved.stage), int(saved.round)])
		endless_overlay.set_confirm_text("Bắt đầu run mới sẽ xóa run đang dở (GĐ %d-%d).\nBạn có chắc không?"
			% [int(saved.stage), int(saved.round)])


func _on_endless_continue() -> void:
	if not EndlessRunManager.resume_run():
		_refresh_endless()
		return
	_enter_endless_arena()


## Bắt đầu run mới: hỏi xác nhận nếu đang có run dở.
func _on_endless_new_run() -> void:
	if EndlessRunManager.has_saved_run():
		endless_overlay.confirm_box.show()
		endless_overlay.cancel_button.grab_focus()
	else:
		_start_endless_run()


func _start_endless_run() -> void:
	endless_overlay.confirm_box.hide()
	EndlessRunManager.start_new_run()
	_enter_endless_arena()


func _cancel_endless_confirm() -> void:
	endless_overlay.confirm_box.hide()
	endless_overlay.new_run_button.grab_focus()


## Vào Đấu trường; khi scene chưa có (trước TICKET-03) giữ run đã lưu, tắt cờ active ở Menu.
func _enter_endless_arena() -> void:
	if EndlessRunManager.enter_arena():
		return
	EndlessRunManager.leave_run()
	_refresh_endless()
	endless_overlay.notice.set_message(ARENA_MISSING_TEXT, 3.0)
	var focus_target := endless_overlay.continue_button if endless_overlay.continue_button.visible \
			else endless_overlay.new_run_button
	focus_target.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel"):
		return
	# Esc: đóng hộp xác nhận trước, rồi tới bảng Vô Tận; lớp phủ Cài đặt tự xử lý Esc của nó.
	if confirm_overlay.visible:
		get_viewport().set_input_as_handled()
		_cancel_confirm()
	elif endless_overlay.visible and endless_overlay.confirm_box.visible:
		get_viewport().set_input_as_handled()
		_cancel_endless_confirm()
	elif endless_overlay.visible:
		get_viewport().set_input_as_handled()
		close_endless()
