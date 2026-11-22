@tool
class_name WeaponSlot
extends Panel

## Ô vũ khí vuông trong WeaponBar: icon tùy chọn đè lên tên dự phòng; viền normal / active đổi
## qua set_active(bool). THỤ ĐỘNG: không input, không nhóm, không gameplay, không phát signal.
## Hai stylebox normal (viền mờ trên nền tối mờ trong suốt) và active (viền trắng đậm) do scene
## authored qua export; set_active và setter của export chỉ hoán đổi override "panel" giữa hai
## tham chiếu đó, không đột biến nội dung stylebox. Export là nguồn duy nhất — gán null thì override
## bị bỏ, Panel quay về theme mặc định, nên xoá được viền ngay trong editor. Font tên tự suy ra từ
## cỡ ô (s×11/64 — 11px theo số 1080p), tính lại khi resize.
## Đặc tả nguồn: brain/tracks/hud/plan.md §"WeaponBar and WeaponSlot" (đoạn WeaponSlot).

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
## object với override "panel" của scene bare). Export là nguồn duy nhất: setter chỉ hoán đổi
## override "panel", không đột biến stylebox — giống TexturedActionButton.
@export var normal_style: StyleBoxFlat = null:
	set(v):
		normal_style = v
		_refresh_styles()

## StyleBoxFlat "active" do scene authored và gán qua export (sub_resource của scene).
## Export là nguồn duy nhất: setter chỉ hoán đổi override "panel", không đột biến stylebox.
@export var active_style: StyleBoxFlat = null:
	set(v):
		active_style = v
		_refresh_styles()

## Trạng thái sáng authored trong scene (weapon_bar.tscn gán SlotSword active = true — trạng thái
## mặc định "Sword highlighted" của check 1); setter đi chung đường với set_active(bool) nên bật
## trong inspector thấy viền active ngay.
@export var active: bool = false:
	set(v):
		active = v
		set_active(v)

## Trạng thái sáng hiện tại, đổi qua set_active(bool) hoặc export `active`.
var _is_active := false

@onready var _icon: TextureRect = $Icon
@onready var _name_label: Label = $Name


func _ready() -> void:
	resized.connect(_refresh)
	_refresh_styles()
	_refresh()


func set_active(active: bool) -> void:
	_is_active = active
	if not is_node_ready():
		return
	_refresh_styles()


## Hoán đổi override "panel" giữa hai export. Export là nguồn duy nhất: gán null thì override bị
## gỡ hẳn (add_theme_stylebox_override không nhận resource null), Panel trở về theme mặc định —
## nhờ vậy xoá style trong inspector là xoá được viền.
func _refresh_styles() -> void:
	if not is_node_ready():
		return
	var style: StyleBox = active_style if _is_active else normal_style
	if style == null:
		remove_theme_stylebox_override("panel")
		return
	add_theme_stylebox_override("panel", style)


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
