extends Control

## Bảng vào Chế độ Vô Tận trên Menu chính: Kỷ lục cá nhân, Tiếp tục run (GĐ X-Y), Bắt đầu run mới,
## Đóng; kèm hộp xác nhận khi bắt đầu run mới mà đang có run dở và một dòng thông báo ngắn.
## THỤ ĐỘNG: chỉ dựng bố cục; không đọc autoload, không nối signal, không xử lý input, không tạo
## control. Nội dung động (kỷ lục, nhãn Tiếp tục, lời xác nhận) do host đẩy qua setter.
## Host (ui/title/title_screen.gd) quyết định hiện / ẩn, disabled, focus và nối signal các nút con.
## Đặc tả nguồn: ADR 0004 + ADR 0006; TICKET-01 (Endless Mode). Không khai báo class_name: host
## tham chiếu qua preload để CLI --headless --script không phụ thuộc global class cache.

@onready var continue_button: TexturedActionButton = %ContinueRunButton
@onready var new_run_button: TexturedActionButton = %NewRunButton
@onready var close_button: TexturedActionButton = %CloseButton
@onready var confirm_box: Control = %ConfirmBox
@onready var confirm_button: TexturedActionButton = %ConfirmNewRunButton
@onready var cancel_button: TexturedActionButton = %CancelNewRunButton
@onready var notice: MenuNotice = %Notice
@onready var _record_stage: Label = %RecordStage
@onready var _record_bosses: Label = %RecordBosses
@onready var _record_runs: Label = %RecordRuns
@onready var _record_streak: Label = %RecordStreak
@onready var _confirm_message: Label = %ConfirmMessage


## Bốn dòng Kỷ lục cá nhân (host định dạng sẵn chữ).
func set_record(stage_text: String, bosses_text: String, runs_text: String, streak_text: String = "") -> void:
	_record_stage.text = stage_text
	_record_bosses.text = bosses_text
	_record_runs.text = runs_text
	if _record_streak != null:
		_record_streak.text = streak_text


## Nhãn nút Tiếp tục run (ví dụ "Tiếp tục run (GĐ 2-3)").
func set_continue_text(text: String) -> void:
	continue_button.text = text


## Lời nhắn của hộp xác nhận Bắt đầu run mới.
func set_confirm_text(text: String) -> void:
	_confirm_message.text = text
