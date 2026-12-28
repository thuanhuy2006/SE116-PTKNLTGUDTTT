@tool
class_name WeaponBar
extends Control

## Thanh vũ khí (trái-giữa): bốn ô vuông xếp dọc trong VBox; kích thước theo tỷ lệ chiều cao
## viewport (ADR 0009). Bar chỉ lo hình học (cỡ ô, khoảng cách, tổng size), index sáng và
## chuyển tiếp export của bốn WeaponSlot con theo ADR 0008. offset_x_ratio / offset_y_ratio dịch bar
## khỏi vị trí cơ sở (lề trái, căn giữa dọc) — GameHud đọc khi refresh_layout.
## Đặc tả nguồn: ADR 0009 (component cạnh) + ADR 0004 (component sở hữu bố cục) + ADR 0008 (chuyển tiếp export).

## Báo chủ sở hữu giải lại bố cục khi một tham số do nó đọc đổi; không mang dữ liệu
## (ADR 0004 Rule 1).
signal layout_changed

## Khóa ProjectSettings cho chiều cao viewport cơ sở (1152x648).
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

@export_group("Slots")
## Chỉ số ô đang sáng (0..3); ngoài khoảng thì tắt sáng toàn bộ ô.
@export var active_weapon_index: int = 0:
	set(v):
		active_weapon_index = v
		_apply_active_weapon()
## StyleBox bình thường dùng chung cho cả bốn ô vũ khí.
@export var slot_normal_style: StyleBoxFlat = null:
	set(v):
		slot_normal_style = v
		_apply_slot_styles()
## StyleBox khi sáng dùng chung cho cả bốn ô vũ khí.
@export var slot_active_style: StyleBoxFlat = null:
	set(v):
		slot_active_style = v
		_apply_slot_styles()
## Độ rõ của biểu tượng ô vũ khí không được chọn dùng chung cho cả bốn ô.
@export_range(0.1, 1.0, 0.05) var inactive_alpha: float = 0.68:
	set(v):
		inactive_alpha = v
		_apply_slot_styles()

@export_group("Slot Sword")
## Tên dự phòng của ô kiếm khi không có icon.
@export var sword_weapon_name: String = "Sword":
	set(v):
		sword_weapon_name = v
		_apply_slot(0, sword_weapon_name, sword_icon, sword_key_label, sword_locked)
## Icon SVG hoặc texture của ô kiếm.
@export var sword_icon: Texture2D = null:
	set(v):
		sword_icon = v
		_apply_slot(0, sword_weapon_name, sword_icon, sword_key_label, sword_locked)
## Nhãn phím tắt xem trước của ô kiếm.
@export var sword_key_label: String = "1":
	set(v):
		sword_key_label = v
		_apply_slot(0, sword_weapon_name, sword_icon, sword_key_label, sword_locked)
## Trạng thái khóa xem trước của ô kiếm.
@export var sword_locked: bool = false:
	set(v):
		sword_locked = v
		_apply_slot_locked(0, sword_locked)

@export_group("Slot Fan")
## Tên dự phòng của ô quạt khi không có icon.
@export var fan_weapon_name: String = "Fan":
	set(v):
		fan_weapon_name = v
		_apply_slot(1, fan_weapon_name, fan_icon, fan_key_label, fan_locked)
## Icon SVG hoặc texture của ô quạt.
@export var fan_icon: Texture2D = null:
	set(v):
		fan_icon = v
		_apply_slot(1, fan_weapon_name, fan_icon, fan_key_label, fan_locked)
## Nhãn phím tắt xem trước của ô quạt.
@export var fan_key_label: String = "2":
	set(v):
		fan_key_label = v
		_apply_slot(1, fan_weapon_name, fan_icon, fan_key_label, fan_locked)
## Trạng thái khóa xem trước của ô quạt.
@export var fan_locked: bool = false:
	set(v):
		fan_locked = v
		_apply_slot_locked(1, fan_locked)

@export_group("Slot Gun")
## Tên dự phòng của ô súng khi không có icon.
@export var gun_weapon_name: String = "Gun":
	set(v):
		gun_weapon_name = v
		_apply_slot(2, gun_weapon_name, gun_icon, gun_key_label, gun_locked)
## Icon SVG hoặc texture của ô súng.
@export var gun_icon: Texture2D = null:
	set(v):
		gun_icon = v
		_apply_slot(2, gun_weapon_name, gun_icon, gun_key_label, gun_locked)
## Nhãn phím tắt xem trước của ô súng.
@export var gun_key_label: String = "3":
	set(v):
		gun_key_label = v
		_apply_slot(2, gun_weapon_name, gun_icon, gun_key_label, gun_locked)
## Trạng thái khóa xem trước của ô súng.
@export var gun_locked: bool = false:
	set(v):
		gun_locked = v
		_apply_slot_locked(2, gun_locked)

@export_group("Slot Hammer")
## Tên dự phòng của ô búa khi không có icon.
@export var hammer_weapon_name: String = "Hammer":
	set(v):
		hammer_weapon_name = v
		_apply_slot(3, hammer_weapon_name, hammer_icon, hammer_key_label, hammer_locked)
## Icon SVG hoặc texture của ô búa.
@export var hammer_icon: Texture2D = null:
	set(v):
		hammer_icon = v
		_apply_slot(3, hammer_weapon_name, hammer_icon, hammer_key_label, hammer_locked)
## Nhãn phím tắt xem trước của ô búa.
@export var hammer_key_label: String = "4":
	set(v):
		hammer_key_label = v
		_apply_slot(3, hammer_weapon_name, hammer_icon, hammer_key_label, hammer_locked)
## Trạng thái khóa xem trước của ô búa.
@export var hammer_locked: bool = false:
	set(v):
		hammer_locked = v
		_apply_slot_locked(3, hammer_locked)
@export_group("")

## Chiều cao viewport chủ sở hữu đẩy xuống lần gần nhất; setter export giải lại từ số này.
var _viewport_height := 0.0

@onready var _slots: VBoxContainer = %Slots


## Chỉ trong editor: seed chiều cao canvas cơ sở cho preview khi mở scene đứng riêng.
func _ready() -> void:
	_apply_slot_styles()
	_apply_slot(0, sword_weapon_name, sword_icon, sword_key_label, sword_locked)
	_apply_slot(1, fan_weapon_name, fan_icon, fan_key_label, fan_locked)
	_apply_slot(2, gun_weapon_name, gun_icon, gun_key_label, gun_locked)
	_apply_slot(3, hammer_weapon_name, hammer_icon, hammer_key_label, hammer_locked)
	_apply_active_weapon()
	if Engine.is_editor_hint():
		apply_viewport_height(float(ProjectSettings.get_setting(VIEWPORT_HEIGHT_SETTING)))


## Đặt cỡ ô và khoảng cách theo chiều cao viewport; trả về tổng size cho GameHud đặt vị trí.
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


## Sáng đúng một ô theo index (0..3, trùng thứ tự WEAPON_ORDER của GameHud); -1 tắt hết.
func set_active_weapon(index: int) -> void:
	active_weapon_index = index


## Khóa hoặc mở từng ô theo mảng bool tương ứng thứ tự WEAPON_ORDER của GameHud.
func set_locked_weapons(locks: Array) -> void:
	if not is_node_ready() or _slots == null:
		return
	for i in mini(locks.size(), _slots.get_child_count()):
		_apply_slot_locked(i, bool(locks[i]))


## Đẩy bộ style bình thường, sáng và inactive_alpha xuống từng WeaponSlot con.
func _apply_slot_styles() -> void:
	if not is_node_ready() or _slots == null:
		return
	for child in _slots.get_children():
		var slot := child as WeaponSlot
		if slot == null:
			continue
		slot.normal_style = slot_normal_style
		slot.active_style = slot_active_style
		slot.inactive_alpha = inactive_alpha


## Đồng bộ tên dự phòng, icon, phím tắt và khóa xuống một WeaponSlot theo chỉ số.
func _apply_slot(index: int, w_name: String, w_icon: Texture2D, key_lbl: String, is_locked: bool) -> void:
	if not is_node_ready() or _slots == null:
		return
	if index < 0 or index >= _slots.get_child_count():
		return
	var slot := _slots.get_child(index) as WeaponSlot
	if slot == null:
		return
	slot.weapon_name = w_name
	slot.icon = w_icon
	slot.key_label = key_lbl
	slot.locked = is_locked


## Chỉ đẩy trạng thái khóa xuống một ô (không đụng tên hay icon).
func _apply_slot_locked(index: int, is_locked: bool) -> void:
	if not is_node_ready() or _slots == null:
		return
	if index < 0 or index >= _slots.get_child_count():
		return
	var slot := _slots.get_child(index) as WeaponSlot
	if slot != null:
		slot.locked = is_locked


## Cập nhật trạng thái sáng của từng WeaponSlot theo active_weapon_index.
func _apply_active_weapon() -> void:
	if not is_node_ready() or _slots == null:
		return
	for i in _slots.get_child_count():
		var slot := _slots.get_child(i) as WeaponSlot
		if slot != null:
			slot.set_active(i == active_weapon_index)


## Nạp lại hình học từ chiều cao đã lưu khi setter export đổi.
func _reapply_layout() -> void:
	if not is_node_ready() or _viewport_height <= 0.0:
		return
	apply_viewport_height(_viewport_height)
