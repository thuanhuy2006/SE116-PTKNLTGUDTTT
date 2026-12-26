@tool
class_name WeaponSlot
extends Panel

## Ô vũ khí vuông trong WeaponBar: icon tùy chọn đè lên tên dự phòng; viền normal / active đổi
## qua set_active(bool). THỤ ĐỘNG: không input, không nhóm, không gameplay, không phát signal.
## Nền tối đặc và viền đồng/vàng giữ nguyên độ rõ trên cả tán lá sáng và cát sa mạc; chỉ phần
## nội dung (icon / tên / phím) mờ đi theo inactive_alpha khi không chọn. Trạng thái khóa
## làm chìm bóng vũ khí và hiện node LockIcon (SVG) dựng sẵn trong scene.
## Đặc tả nguồn: ADR 0004 (component sở hữu bố cục, không sở hữu nội dung hay luồng).

@export var weapon_name: String = "Sword":
	set(v):
		weapon_name = v
		_apply_appearance()

## Ảnh vũ khí tùy chọn; != null -> Icon hiện và che label; không có icon thì dùng tên chữ.
@export var icon: Texture2D = null:
	set(v):
		icon = v
		_apply_appearance()

## Ảnh ổ khóa dùng chung dựng sẵn trên node LockIcon.
@export var lock_icon: Texture2D = null:
	set(v):
		lock_icon = v
		_apply_appearance()

## StyleBoxFlat "normal" do scene authored và gán qua export.
@export var normal_style: StyleBoxFlat = null:
	set(v):
		normal_style = v
		_refresh_styles()

## StyleBoxFlat "active" do scene authored và gán qua export.
@export var active_style: StyleBoxFlat = null:
	set(v):
		active_style = v
		_refresh_styles()

## Độ rõ của biểu tượng vũ khí KHÔNG được chọn (nền tối luôn rõ để dễ đọc trên tán lá sáng).
@export_range(0.1, 1.0, 0.05) var inactive_alpha: float = 0.68:
	set(v):
		inactive_alpha = v
		_refresh_styles()

## Số phím đổi vũ khí hiện ở góc trên-trái ô ("1".."4"); rỗng thì ẩn.
@export var key_label: String = "":
	set(v):
		key_label = v
		_apply_appearance()

@export var active: bool = false:
	set(v):
		active = v
		_refresh_styles()

## Vũ khí chưa nhận (Cốt truyện): icon chìm thành bóng mờ, hiện ổ khóa SVG ở giữa.
@export var locked: bool = false:
	set(v):
		if v == locked:
			return
		locked = v
		_refresh_styles()
		_apply_appearance()

@onready var _icon: TextureRect = $Icon
@onready var _name_label: Label = $Name
@onready var _key: Label = get_node_or_null("Key") as Label
@onready var _lock_icon: TextureRect = get_node_or_null("LockIcon") as TextureRect


func _ready() -> void:
	resized.connect(_refresh)
	_refresh_styles()
	_refresh()


func set_active(value: bool) -> void:
	active = value


## Hoán đổi override "panel" giữa hai export; giữ modulate gốc trắng để nền tối luôn sắc nét.
func _refresh_styles() -> void:
	if not is_node_ready():
		return
	modulate = Color.WHITE
	if locked:
		if _icon != null:
			_icon.self_modulate = Color(0.18, 0.16, 0.18, 0.28)
		if _name_label != null:
			_name_label.self_modulate = Color(0.60, 0.56, 0.52, 0.35)
		if _key != null:
			_key.self_modulate = Color(0.75, 0.70, 0.62, 0.42)
	elif active or Engine.is_editor_hint():
		if _icon != null:
			_icon.self_modulate = Color.WHITE
		if _name_label != null:
			_name_label.self_modulate = Color.WHITE
		if _key != null:
			_key.self_modulate = Color.WHITE
	else:
		var dim_col := Color(0.88, 0.86, 0.82, inactive_alpha)
		if _icon != null:
			_icon.self_modulate = dim_col
		if _name_label != null:
			_name_label.self_modulate = dim_col
		if _key != null:
			_key.self_modulate = Color(0.92, 0.88, 0.80, maxf(0.78, inactive_alpha))
	var style: StyleBox = active_style if active else normal_style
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
	if _key != null:
		_key.add_theme_font_size_override("font_size", maxi(1, roundi(size.x * 13.0 / 48.0)))
		_key.add_theme_constant_override("outline_size", maxi(1, roundi(size.x * 4.0 / 48.0)))
		_key.offset_left = roundf(size.x * 4.0 / 48.0)
		_key.offset_top = roundf(size.x * 1.0 / 48.0)


func _apply_appearance() -> void:
	if not is_node_ready():
		return
	var has_icon := icon != null
	_icon.texture = icon
	_icon.visible = has_icon
	_name_label.text = weapon_name
	_name_label.visible = not has_icon
	if _key != null:
		_key.text = key_label
		_key.visible = key_label != ""
	if _lock_icon != null:
		_lock_icon.texture = lock_icon
		_lock_icon.visible = locked and lock_icon != null
