@tool
class_name WeaponSlot
extends Panel

## Ô vũ khí vuông trong WeaponBar: icon tùy chọn đè lên tên dự phòng; viền normal / active đổi
## qua set_active(bool). THỤ ĐỘNG: không input, không nhóm, không gameplay, không phát signal.
## Hai stylebox normal (nền tối #252628, viền 2px #5E646E) và active (nền tối #34373C, viền
## 2px #FFFFFF) do scene authored qua export; set_active và setter của export chỉ hoán đổi
## override "panel" giữa hai tham chiếu đó, không đột biến nội dung stylebox. Export là nguồn
## duy nhất — gán null thì override bị bỏ, Panel quay về theme mặc định, nên xoá được viền ngay
## trong editor. Font tên dự phòng (#E8EDF3) tự suy ra từ cỡ ô (s×11/64 — 11px ở cỡ ô 64px,
## 8px ở cỡ ô 48px trên canvas cơ sở 648p), tính lại khi resize.
## Đặc tả nguồn: ADR 0004 (component sở hữu bố cục, không sở hữu nội dung hay luồng), ADR 0007.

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
## mặc định "Sword highlighted" của check 1). Export là nguồn duy nhất của trạng thái: setter gán
## rồi vẽ lại viền, set_active(bool) chỉ gán lại export nên cả hai đường đi chung một chỗ.
## Độ trong của ô vũ khí KHÔNG được chọn (1 = rõ như ô đang chọn)
@export_range(0.1, 1.0, 0.05) var inactive_alpha: float = 0.45:
	set(v):
		inactive_alpha = v
		_refresh_styles()

## Số phím đổi vũ khí hiện ở góc trên-trái ô ("1".."4"); rỗng thì ẩn
@export var key_label: String = "":
	set(v):
		key_label = v
		_apply_appearance()

@export var active: bool = false:
	set(v):
		active = v
		_refresh_styles()

## Vũ khí chưa nhận (Cốt truyện): ô tối hẳn, icon thành bóng đen, vẽ ổ khóa vàng ở giữa
@export var locked: bool = false:
	set(v):
		if v == locked:
			return
		locked = v
		_refresh_styles()
		queue_redraw()

@onready var _icon: TextureRect = $Icon
@onready var _name_label: Label = $Name
@onready var _key: Label = get_node_or_null("Key") as Label


func _ready() -> void:
	resized.connect(_refresh)
	_refresh_styles()
	_refresh()


func set_active(value: bool) -> void:
	active = value


## Hoán đổi override "panel" giữa hai export. Export là nguồn duy nhất: gán null thì override bị
## gỡ hẳn (add_theme_stylebox_override không nhận resource null), Panel trở về theme mặc định —
## nhờ vậy xoá style trong inspector là xoá được viền.
func _refresh_styles() -> void:
	if not is_node_ready():
		return
	# Ô không được chọn mờ đi (chỉ runtime – trong editor giữ rõ để chỉnh)
	modulate = Color.WHITE if active or Engine.is_editor_hint() else Color(1, 1, 1, inactive_alpha)
	if locked and not Engine.is_editor_hint():
		modulate = Color(1, 1, 1, 0.75)
	if _icon:
		_icon.self_modulate = Color(0.12, 0.12, 0.14, 0.9) if locked else Color.WHITE
	if _key:
		_key.modulate.a = 0.4 if locked else 1.0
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



func _draw() -> void:
	if not locked:
		return
	# ổ khóa: thân bo góc + quai cung, màu vàng đồng
	var s := size.x
	var c := Vector2(size.x * 0.5, size.y * 0.56)
	var bw := s * 0.36
	var bh := s * 0.28
	var gold := Color(0.95, 0.78, 0.35)
	draw_arc(c + Vector2(0, -bh * 0.5), bw * 0.32, PI, TAU, 16, gold, maxf(2.0, s * 0.06))
	var body := StyleBoxFlat.new()
	body.bg_color = gold
	body.set_corner_radius_all(int(maxf(2.0, s * 0.05)))
	draw_style_box(body, Rect2(c - Vector2(bw * 0.5, bh * 0.5), Vector2(bw, bh)))
	draw_circle(c + Vector2(0, -bh * 0.05), s * 0.035, Color(0.25, 0.18, 0.08))
