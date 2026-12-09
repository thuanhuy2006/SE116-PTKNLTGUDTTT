class_name LevelTile
extends Button

## Ô màn trên bản đồ thế giới: mã màn, tên màn, trạng thái khu vực và ổ khóa khi chưa mở.
## Scene tác giả toàn bộ cây (VBox chứa Lock, Code, LevelName, Status); script chỉ nhận giá trị
## qua set_level() và set_state(). THỤ ĐỘNG: không autoload, không input, không connect, không
## dựng control, không gán disabled; host quyết định disabled, focus và hành động bấm.
## Đặc tả nguồn: ADR 0004 (component sở hữu bố cục, không sở hữu nội dung hay luồng)
## và ADR 0006 (host của bản đồ là ui/level_select/level_select.gd).

## Chỉ số màn trên bản đồ; host gán khi dựng ô.
@export var level_index: int = 0

## Màu chữ tên màn của ô đã mở khóa.
@export var color_unlocked: Color = Color(1.0, 0.99, 0.96)

## Màu chữ mã số màn của ô đã mở khóa.
@export var color_code_unlocked: Color = Color(1.0, 0.94, 0.77)

## Màu chữ của ô còn khóa.
@export var color_locked: Color = Color(0.60, 0.56, 0.53)

## Màu chữ trạng thái "Bị chiếm".
@export var color_occupied: Color = Color(1.0, 0.94, 0.92)

## Màu chữ trạng thái "Đã hồi sinh".
@export var color_resurrected: Color = Color(0.91, 1.0, 0.95)

## Khung nhãn trạng thái "Bị chiếm".
@export var style_occupied: StyleBox

## Khung nhãn trạng thái "Đã hồi sinh".
@export var style_resurrected: StyleBox

const LOCKED_TEXT := "Chưa mở khóa"
const OCCUPIED_TEXT := "Bị chiếm"
const RESURRECTED_TEXT := "Đã hồi sinh"

## TODO(defect): component đang sở hữu chữ trạng thái; host nên đẩy xuống theo ADR 0006
## (mục Menu text). Giữ tạm theo yêu cầu.

var _code_text := ""
var _level_name := ""
var _unlocked := true
var _completed := false

@onready var _region_tag: Label = get_node_or_null("VBox/RegionTag") as Label
@onready var _lock: Control = $VBox/Lock
@onready var _code: Label = $VBox/Code
@onready var _level_name_label: Label = $VBox/LevelName
@onready var _status: Label = $VBox/Status


func _ready() -> void:
	_apply_level()
	_apply_state()


## Đặt mã và tên màn. Tooltip theo định dạng cũ "mã - tên".
func set_level(code: String, level_name: String) -> void:
	_code_text = code
	_level_name = level_name
	tooltip_text = "%s – %s" % [code, level_name]
	_apply_level()


## Đặt trạng thái mở khóa / đã hoàn thành; đổi ổ khóa, nhãn và màu chữ theo trạng thái.
func set_state(unlocked: bool, completed: bool) -> void:
	_unlocked = unlocked
	_completed = completed
	_apply_state()


func _apply_level() -> void:
	if not is_node_ready():
		return
	_code.text = _code_text
	_level_name_label.text = _level_name if _unlocked else LOCKED_TEXT


func _apply_state() -> void:
	if not is_node_ready():
		return
	var fg := color_unlocked if _unlocked else color_locked
	var code_fg := color_code_unlocked if _unlocked else color_locked
	var status_color := color_resurrected if _completed else color_occupied
	if _region_tag != null:
		_region_tag.visible = _unlocked
	_lock.visible = not _unlocked
	_code.visible = _unlocked
	_code.add_theme_color_override("font_color", code_fg)
	_level_name_label.text = _level_name if _unlocked else LOCKED_TEXT
	_level_name_label.add_theme_color_override("font_color", fg)
	_status.visible = _unlocked
	_status.text = RESURRECTED_TEXT if _completed else OCCUPIED_TEXT
	_status.add_theme_color_override("font_color", status_color)
	var badge_style := style_resurrected if _completed else style_occupied
	if badge_style != null:
		_status.add_theme_stylebox_override("normal", badge_style)
