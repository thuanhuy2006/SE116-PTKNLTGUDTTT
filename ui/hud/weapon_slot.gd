class_name WeaponSlot
extends Panel

## Ô vũ khí vuông trong WeaponBar: icon tùy chọn đè lên tên dự phòng; viền normal / active đổi
## qua set_active(bool). THỤ ĐỘNG: không input, không nhóm, không gameplay, không phát signal.
## Hai stylebox normal (viền mờ trên nền tối mờ trong suốt) và active (viền trắng đậm) là appearance
## tĩnh do scene authored: `_ready()` capture cả hai và KHÔNG BAO GIỜ đột biến chúng — set_active
## chỉ hoán đổi override "panel" giữa hai object đã capture. Font tên tự suy ra từ cỡ ô (s×11/64 —
## 11px theo số 1080p), tính lại khi resize.
## Đặc tả nguồn: brain/HUD_plan.md §"WeaponBar and WeaponSlot" (đoạn WeaponSlot).

@export var weapon_name: String = "Sword":
	set(v):
		weapon_name = v
		_apply_appearance()

## Ảnh vũ khí tùy chọn; != null → Icon hiện và che label; không có icon nào thì dựa vào text.
@export var icon: Texture2D = null:
	set(v):
		icon = v
		_apply_appearance()

## StyleBoxFlat "normal" do scene authored và gán qua export (sub_resource của scene — cùng
## object với override "panel" của scene bare). Capture bằng tham chiếu; không dựng lại,
## không đột biến — giống TexturedActionButton.
@export var normal_style: StyleBoxFlat = null

## StyleBoxFlat "active" do scene authored và gán qua export (sub_resource của scene).
## Capture bằng tham chiếu; không dựng lại, không đột biến — giống TexturedActionButton.
@export var active_style: StyleBoxFlat = null

## Trạng thái sáng authored trong scene (weapon_bar.tscn gán SlotSword active = true — trạng thái
## mặc định "Sword highlighted" của check 1); _ready() seed _is_active từ đây, runtime đi qua
## set_active(bool).
@export var active: bool = false

## Hai stylebox scene-authored captured lúc _ready (tham chiếu giữ nguyên object).
var _normal_style: StyleBox = null
var _active_style: StyleBox = null
var _is_active := false

@onready var _icon: TextureRect = $Icon
@onready var _name_label: Label = $Name


func _ready() -> void:
	resized.connect(_refresh)
	_normal_style = normal_style
	_active_style = active_style
	_is_active = active
	_refresh_styles()
	_refresh()


func set_active(active: bool) -> void:
	_is_active = active
	if not is_node_ready():
		return
	_refresh_styles()


func _refresh_styles() -> void:
	if not is_node_ready() or _normal_style == null:
		return
	add_theme_stylebox_override("panel", _active_style if _is_active else _normal_style)


func _refresh() -> void:
	if not is_node_ready():
		return
	_apply_font()
	_apply_appearance()


func _apply_font() -> void:
	if not is_node_ready():
		return
	_name_label.add_theme_font_size_override("font_size", maxi(1, roundi(size.x * 11.0 / 64.0)))


func _apply_appearance() -> void:
	if not is_node_ready():
		return
	var has_icon := icon != null
	_icon.texture = icon
	_icon.visible = has_icon
	_name_label.text = weapon_name
	_name_label.visible = not has_icon
