@tool
class_name OptionsPanel
extends PanelContainer

## Bảng Cài đặt (GDD 8.3): âm lượng nhạc và SFX, độ rung màn hình, toàn màn hình, chất lượng đồ họa, đổi phím.
## THỤ ĐỘNG: chỉ dựng bố cục và hiển thị giá trị host đẩy xuống; không đọc autoload,
## không nối signal, không xử lý input, không tạo control.
## Scene là đặc tả: Title, ba LabeledSlider, một ToggleRow, một ChoiceRow (đồ họa), nút Đổi phím,
## nút Về Menu (MenuButton, ẩn mặc định ở menu chính) và nút Xong.
## Đặc tả nguồn: ADR 0004 (component sở hữu bố cục) + ADR 0006 (host nối signal control con)
## + ADR 0008 (chuyển tiếp export xem trước theo nhóm hàng).

@export_group("Music")
## Âm lượng nhạc nền xem trước trong editor (thang 0..100).
@export_range(0.0, 100.0, 1.0) var music_value: float = 80.0:
	set(v):
		music_value = v
		_apply_music()

@export_group("Sfx")
## Âm lượng hiệu ứng xem trước trong editor (thang 0..100).
@export_range(0.0, 100.0, 1.0) var sfx_value: float = 80.0:
	set(v):
		sfx_value = v
		_apply_sfx()

@export_group("Shake")
## Độ rung màn hình xem trước trong editor (thang 0..100).
@export_range(0.0, 100.0, 1.0) var shake_value: float = 100.0:
	set(v):
		shake_value = v
		_apply_shake()

@export_group("Fullscreen")
## Trạng thái toàn màn hình xem trước trong editor.
@export var fullscreen_on: bool = false:
	set(v):
		fullscreen_on = v
		_apply_fullscreen()

@export_group("Graphics")
## Mức đồ họa xem trước trong editor (0 Thấp, 1 Vừa, 2 Cao).
@export_range(0, 2, 1) var graphics_index: int = 1:
	set(v):
		graphics_index = v
		_apply_graphics()
@export_group("")

@onready var music: LabeledSlider = $Content/Music
@onready var sfx: LabeledSlider = $Content/Sfx
@onready var shake: LabeledSlider = $Content/Shake
@onready var fullscreen: ToggleRow = $Content/Fullscreen
@onready var graphics: ChoiceRow = $Content/Graphics
@onready var keys_button: TexturedActionButton = $Content/KeysButton
@onready var menu_button: TexturedActionButton = $Content/MenuButton
@onready var done_button: TexturedActionButton = $Content/DoneButton


func _ready() -> void:
	_apply_music()
	_apply_sfx()
	_apply_shake()
	_apply_fullscreen()
	_apply_graphics()


func _apply_music() -> void:
	if not is_node_ready():
		return
	music.set_value(music_value)


func _apply_sfx() -> void:
	if not is_node_ready():
		return
	sfx.set_value(sfx_value)


func _apply_shake() -> void:
	if not is_node_ready():
		return
	shake.set_value(shake_value)


func _apply_fullscreen() -> void:
	if not is_node_ready():
		return
	fullscreen.set_on(fullscreen_on)


func _apply_graphics() -> void:
	if not is_node_ready():
		return
	graphics.set_index(graphics_index)
