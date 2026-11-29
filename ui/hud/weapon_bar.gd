@tool
class_name WeaponBar
extends Control

## Thanh vũ khí (trái-giữa): bốn ô vuông xếp dọc trong VBox; kích thước là tỷ lệ chiều cao
## viewport (ADR 0001). Bar chỉ lo hình học (cỡ ô, khoảng cách, tổng size) và index sáng;
## nhãn/biểu tượng/viền sáng là việc của WeaponSlot. offset_x_ratio/offset_y_ratio dịch bar
## khỏi vị trí cơ sở (margin trái, căn giữa dọc) — GameHud đọc khi refresh_layout.
## Đặc tả nguồn: ADR 0004 (component sở hữu bố cục, không sở hữu nội dung hay luồng).
##
## Tool script: trong editor _ready CHỈ seed chiều cao canvas cơ sở để preview bar khi mở
## đứng riêng; runtime không giải layout trong _ready, GameHud vẫn đẩy apply_viewport_height.
## Setter của cỡ ô/khoảng cách giải lại hình học từ chiều cao đã lưu rồi phát layout_changed
## để GameHud đặt lại vị trí; margin_ratio và hai offset chỉ lưu rồi phát layout_changed
## (ADR 0004 Rule 1: composite báo chủ sở hữu bằng output bố cục không payload).

## Báo chủ sở hữu giải lại bố cục khi một tham số do nó đọc đổi; không mang dữ liệu
## (ADR 0004 Rule 1).
signal layout_changed

## Khóa ProjectSettings cho chiều cao viewport cơ sở. Project KHÔNG ghi đè khóa này: Godot
## đăng ký nó với mặc định của engine (1152x648), nên seed preview composite đứng riêng dùng
## đúng mặc định đó.
const VIEWPORT_HEIGHT_SETTING := "display/window/size/viewport_height"

@export var slot_size_ratio: float = 0.074074:
	set(v):
		if v == slot_size_ratio:
			return
		slot_size_ratio = v
		_reapply_layout()
		layout_changed.emit()
@export var slot_spacing_ratio: float = 0.012346:
	set(v):
		if v == slot_spacing_ratio:
			return
		slot_spacing_ratio = v
		_reapply_layout()
		layout_changed.emit()
## Ba tham số dưới chỉ lưu rồi phát layout_changed: GameHud đọc khi đặt vị trí bar, setter
## không đụng cây cha. Chỉ phát khi giá trị thực sự đổi.
@export var margin_ratio: float = 0.038580:
	set(v):
		if v == margin_ratio:
			return
		margin_ratio = v
		layout_changed.emit()
@export var offset_x_ratio: float = 0.0:
	set(v):
		if v == offset_x_ratio:
			return
		offset_x_ratio = v
		layout_changed.emit()
@export var offset_y_ratio: float = -0.046296:
	set(v):
		if v == offset_y_ratio:
			return
		offset_y_ratio = v
		layout_changed.emit()

## Chiều cao viewport chủ sở hữu đẩy xuống lần gần nhất; setter export giải lại từ số này.
var _viewport_height := 0.0

@onready var _slots: VBoxContainer = %Slots


## Chỉ trong editor: seed chiều cao canvas cơ sở cho preview khi mở scene đứng riêng.
## Runtime KHÔNG giải layout trong _ready — GameHud đẩy apply_viewport_height.
func _ready() -> void:
	if Engine.is_editor_hint():
		apply_viewport_height(float(ProjectSettings.get_setting(VIEWPORT_HEIGHT_SETTING)))


## Đặt cỡ ô + khoảng cách theo chiều cao viewport; trả về tổng size cho GameHud đặt vị trí.
func apply_viewport_height(h: float) -> Vector2:
	_viewport_height = h
	var slot_size := slot_size_ratio * h
	var spacing := roundi(slot_spacing_ratio * h)
	_slots.add_theme_constant_override("separation", spacing)
	for child in _slots.get_children():
		var slot := child as Control
		slot.custom_minimum_size = Vector2.ONE * slot_size
	var total := 4.0 * slot_size + 3.0 * float(spacing)
	size = Vector2(slot_size, total)
	return size


## Sáng đúng một ô theo index (0..3, trùng thứ tự WEAPON_ORDER của GameHud);
## -1 hoặc ngoài bảng tắt hết.
func set_active_weapon(index: int) -> void:
	for i in _slots.get_child_count():
		var slot := _slots.get_child(i) as WeaponSlot
		slot.set_active(i == index)


## Nạp lại hình học từ chiều cao đã lưu (setter export gọi). Chưa có chiều cao hoặc chưa vào
## tree thì không làm gì: runtime chờ GameHud đẩy apply_viewport_height.
func _reapply_layout() -> void:
	if not is_node_ready() or _viewport_height <= 0.0:
		return
	apply_viewport_height(_viewport_height)
