class_name OptionsPanel
extends PanelContainer

## Bảng Cài đặt (GDD 8.3): âm lượng nhạc và SFX, độ rung màn hình, toàn màn hình, đổi phím.
## THỤ ĐỘNG: chỉ dựng bố cục và hiển thị giá trị host đẩy xuống; không đọc autoload,
## không nối signal, không xử lý input, không tạo control.
## Scene là đặc tả: Title, ba LabeledSlider, một ToggleRow, nút Đổi phím và nút Xong.
## Đặc tả nguồn: ADR 0004 (component sở hữu bố cục) + ADR 0006 (host nối signal control con).

@onready var music: LabeledSlider = $Content/Music
@onready var sfx: LabeledSlider = $Content/Sfx
@onready var shake: LabeledSlider = $Content/Shake
@onready var fullscreen: ToggleRow = $Content/Fullscreen
@onready var keys_button: TexturedActionButton = $Content/KeysButton
@onready var done_button: TexturedActionButton = $Content/DoneButton
