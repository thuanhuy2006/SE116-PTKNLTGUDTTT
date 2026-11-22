class_name WeaponBar
extends Control

## Thanh vũ khí (trái-giữa): bốn ô vuông xếp dọc trong VBox; kích thước là tỷ lệ chiều cao
## viewport (ADR 0001). Bar chỉ lo hình học (cỡ ô, khoảng cách, tổng size) và index sáng;
## nhãn/biểu tượng/viền sáng là việc của WeaponSlot. offset_x_ratio/offset_y_ratio dịch bar
## khỏi vị trí cơ sở (margin trái, căn giữa dọc) — GameHud đọc khi refresh_layout.
## Đặc tả nguồn: brain/tracks/hud/plan.md §"WeaponBar and WeaponSlot" (đoạn WeaponBar).

@export var slot_size_ratio: float = 0.0593
@export var slot_spacing_ratio: float = 0.0111
@export var margin_ratio: float = 0.0185
@export var offset_x_ratio: float = 0.0
@export var offset_y_ratio: float = 0.0

@onready var _slots: VBoxContainer = %Slots


## Đặt cỡ ô + khoảng cách theo chiều cao viewport; trả về tổng size cho GameHud đặt vị trí.
func apply_viewport_height(h: float) -> Vector2:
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
