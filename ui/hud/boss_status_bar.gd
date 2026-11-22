@tool
class_name BossStatusBar
extends Control

## Thanh máu boss (phải-dưới, ẩn mặc định): host một GaugeWidget giữ nguyên mặc định component
## — cùng màu, cùng hoạt ảnh hai giai đoạn như máu người chơi (stories 10, 14). set_value
## chuyển tiếp thẳng; set_active bật/tắt visible. Gauge vẫn cập nhật khi thanh đang ẩn, nên
## giá trị xếp hàng hiện ngay lập tức khi trận gặp boss bắt đầu (story 15).
## Đặc tả nguồn: ADR 0004 (component sở hữu bố cục, không sở hữu nội dung hay luồng).
## Trạng thái khiên boss: set_shield(on) chuyển fill gauge sang shield_fill_color
## khi boss không nhận sát thương, tắt thì khôi phục màu authored của gauge — parity legacy
## jungle_hud.set_boss_shield. Màu shield là export authored trong scene (ADR 0004: màu là
## scene property, không phải hằng script); màu khôi phục là export fill_color của gauge.
##
## Tool script: trong editor _ready CHỈ seed chiều cao canvas cơ sở để giải layout của gauge;
## runtime không giải layout trong _ready, GameHud vẫn đẩy apply_viewport_height. Setter của
## hai tỷ lệ kích thước giải lại hình học rồi phát layout_changed để GameHud đặt lại vị trí;
## margin_ratio chỉ lưu và phát layout_changed. Root giữ visible = false đã authored — KHÔNG
## bật visible trong editor, hoặc thao tác lưu scene của editor sẽ ghi đè trạng thái ẩn.

## Báo chủ sở hữu giải lại bố cục khi một tham số do nó đọc đổi; không mang dữ liệu
## (ADR 0004 Rule 1).
signal layout_changed

## Khóa ProjectSettings cho chiều cao viewport cơ sở. Project KHÔNG ghi đè khóa này: Godot
## đăng ký nó với mặc định của engine (1152x648), nên seed preview khi mở scene trong editor
## dùng đúng mặc định đó.
const VIEWPORT_HEIGHT_SETTING := "display/window/size/viewport_height"

@export var bar_width_ratio: float = 0.3889:
	set(v):
		if v == bar_width_ratio:
			return
		bar_width_ratio = v
		_reapply_layout()
		layout_changed.emit()
@export var bar_height_ratio: float = 0.0222:
	set(v):
		if v == bar_height_ratio:
			return
		bar_height_ratio = v
		_reapply_layout()
		layout_changed.emit()
## Chỉ lưu rồi phát layout_changed: GameHud đọc khi đặt vị trí thanh, setter không đụng cây
## cha. Chỉ phát khi giá trị thực sự đổi.
@export var margin_ratio: float = 0.0185:
	set(v):
		if v == margin_ratio:
			return
		margin_ratio = v
		layout_changed.emit()

## Màu fill khi boss đang khiên (không nhận sát thương): parity legacy jungle_hud
## `set_boss_shield` — xám Color(0.55, 0.6, 0.65). Authored trong boss_status_bar.tscn
## (ADR 0004). Đổi khi đang khiên thì nạp lại ngay; khi tắt khiên không đụng fill.
@export var shield_fill_color: Color = Color(0.55, 0.6, 0.65):
	set(v):
		shield_fill_color = v
		if _shielded and _gauge != null:
			_gauge.fill_color = v

## Chiều cao viewport chủ sở hữu đẩy xuống lần gần nhất; setter export giải lại từ số này.
var _viewport_height := 0.0

## Trạng thái khiên hiện tại (true = fill gauge đang mang màu shield).
var _shielded := false
## Màu fill authored của gauge ghi nhớ lúc bật khiên để khôi phục đúng lúc tắt.
var _shield_restore := Color()

@onready var _gauge: GaugeWidget = %Gauge


## Chỉ trong editor: seed chiều cao canvas cơ sở để giải layout gauge. Không đụng
## visible — root phải giữ trạng thái ẩn đã authored.
func _ready() -> void:
	if Engine.is_editor_hint():
		apply_viewport_height(float(ProjectSettings.get_setting(VIEWPORT_HEIGHT_SETTING)))


## Đặt cỡ gauge theo chiều cao viewport; trả về size thanh cho GameHud đặt vị trí bottom-right.
func apply_viewport_height(h: float) -> Vector2:
	_viewport_height = h
	_gauge.custom_minimum_size = Vector2(bar_width_ratio * h, bar_height_ratio * h)
	size = _gauge.custom_minimum_size
	return size


## Nạp lại hình học từ chiều cao đã lưu (setter export gọi). Chưa có chiều cao hoặc chưa vào
## tree thì không làm gì: runtime chờ GameHud đẩy apply_viewport_height.
func _reapply_layout() -> void:
	if not is_node_ready() or _viewport_height <= 0.0:
		return
	apply_viewport_height(_viewport_height)


func set_value(current: float, max_val: float) -> void:
	_gauge.set_value(current, max_val)


func set_active(active: bool) -> void:
	visible = active


## Bật/tắt trạng thái khiên boss (parity legacy `set_boss_shield`): bật thì ghi nhớ màu fill
## authored của gauge rồi chuyển sang shield_fill_color; tắt thì khôi phục đúng màu đã nhớ —
## màu "thường" không phải hằng script, nguồn sự thật là export fill_color của gauge (ADR 0004).
## Idempotent: gọi lại với cùng trạng thái không đụng gì.
func set_shield(on: bool) -> void:
	if on == _shielded:
		return
	_shielded = on
	if on:
		_shield_restore = _gauge.fill_color
		_gauge.fill_color = shield_fill_color
	else:
		_gauge.fill_color = _shield_restore
