class_name LevelTile
extends Button

## Ô màn trên bản đồ thế giới: ảnh minh họa vùng đất, huy hiệu số thứ tự, tên màn,
## nhãn trạng thái khu vực và lớp phủ ổ khóa khi chưa mở.
## Scene tác giả toàn bộ cây (ThumbClip/Thumb, Crest/Code, Body/LevelName, Body/Status,
## LockOverlay/LockVBox/LockIcon và LockedLabel); script chỉ nhận giá trị qua set_level(),
## set_thumbnail() và set_state(), đồng thời dựng StyleBox 9-slice cho các trạng thái nút.
## THỤ ĐỘNG: không autoload, không input, không connect, không dựng control, không gán disabled;
## host quyết định disabled, focus, ảnh vùng đất, chuỗi trạng thái và hành động bấm.
## Đặc tả nguồn: ADR 0004 (component sở hữu bố cục, không sở hữu nội dung hay luồng)
## và ADR 0006 (host của bản đồ là ui/level_select/level_select.gd).

## Chỉ số màn trên bản đồ; host gán khi dựng ô.
@export var level_index: int = 0

@export_group("Card Frame")
## Khung 9-slice dùng chung cho mọi trạng thái ô màn.
@export var frame_texture: Texture2D

## Biên 9-slice bốn cạnh của khung ô màn (px).
@export_range(0.0, 64.0, 1.0) var frame_margin: float = 24.0

## Tint khung khi rê chuột.
@export var frame_hover_modulate: Color = Color(1.14, 1.10, 1.03, 1.0)

## Tint khung khi nhấn giữ.
@export var frame_pressed_modulate: Color = Color(0.84, 0.80, 0.78, 1.0)

## Tint khung khi vô hiệu (ô khóa).
@export var frame_disabled_modulate: Color = Color(0.55, 0.50, 0.52, 0.88)

## Màu viền focus vàng đồng quanh ô màn.
@export var frame_focus_border_color: Color = Color(1.0, 0.91, 0.58, 0.96)
@export_group("")

## Màu chữ tên màn của ô đã mở khóa.
@export var color_unlocked: Color = Color(0.97, 0.94, 0.88, 1.0)

## Màu chữ mã số màn trên huy hiệu khi đã mở khóa.
@export var color_code_unlocked: Color = Color(0.98, 0.85, 0.45, 1.0)

## Màu chữ của ô còn khóa.
@export var color_locked: Color = Color(0.73, 0.66, 0.59, 1.0)

## Màu chữ trạng thái chưa hoàn thành.
@export var color_occupied: Color = Color(1.0, 0.88, 0.86, 1.0)

## Màu chữ trạng thái đã hoàn thành.
@export var color_resurrected: Color = Color(0.85, 1.0, 0.94, 1.0)

## Khung nhãn trạng thái chưa hoàn thành.
@export var style_occupied: StyleBox

## Khung nhãn trạng thái đã hoàn thành.
@export var style_resurrected: StyleBox

var _code_text := ""
var _level_name := ""
var _thumbnail: Texture2D = null
var _unlocked := true
var _completed := false
var _status_text := ""
var _locked_text := ""

@onready var _thumb: TextureRect = %Thumb
@onready var _crest: PanelContainer = %Crest
@onready var _code: Label = %Code
@onready var _body: VBoxContainer = %Body
@onready var _level_name_label: Label = %LevelName
@onready var _status: Label = %Status
@onready var _lock_overlay: PanelContainer = %LockOverlay
@onready var _locked_label: Label = %LockedLabel


func _ready() -> void:
	_apply_frame_styles()
	_apply_level()
	_apply_thumbnail()
	_apply_state()


## Đặt mã và tên màn. Tooltip theo định dạng "mã – tên".
func set_level(code: String, level_name: String) -> void:
	_code_text = code
	_level_name = level_name
	tooltip_text = "%s – %s" % [code, level_name]
	_apply_level()


## Đặt ảnh minh họa vùng đất cho phần đầu thẻ.
func set_thumbnail(texture: Texture2D) -> void:
	_thumbnail = texture
	_apply_thumbnail()


## Đặt trạng thái mở khóa / hoàn thành và chuỗi hiển thị do host truyền xuống.
func set_state(unlocked: bool, completed: bool, status_text: String = "", locked_text: String = "") -> void:
	_unlocked = unlocked
	_completed = completed
	_status_text = status_text
	_locked_text = locked_text
	_apply_state()


func _apply_frame_styles() -> void:
	if frame_texture != null:
		add_theme_stylebox_override(&"normal", _make_frame_style(Color.WHITE, false))
		add_theme_stylebox_override(&"hover", _make_frame_style(frame_hover_modulate, false))
		add_theme_stylebox_override(&"pressed", _make_frame_style(frame_pressed_modulate, true))
		add_theme_stylebox_override(&"disabled", _make_frame_style(frame_disabled_modulate, false))
	var focus_style := StyleBoxFlat.new()
	focus_style.bg_color = Color(1.0, 1.0, 1.0, 0.0)
	focus_style.border_width_left = 2
	focus_style.border_width_top = 2
	focus_style.border_width_right = 2
	focus_style.border_width_bottom = 2
	focus_style.border_color = frame_focus_border_color
	focus_style.corner_radius_top_left = 10
	focus_style.corner_radius_top_right = 10
	focus_style.corner_radius_bottom_right = 10
	focus_style.corner_radius_bottom_left = 10
	focus_style.expand_margin_left = 2.0
	focus_style.expand_margin_top = 2.0
	focus_style.expand_margin_right = 2.0
	focus_style.expand_margin_bottom = 2.0
	add_theme_stylebox_override(&"focus", focus_style)


func _make_frame_style(tint: Color, pressed_shift: bool) -> StyleBoxTexture:
	var style := StyleBoxTexture.new()
	style.texture = frame_texture
	style.texture_margin_left = frame_margin
	style.texture_margin_top = frame_margin
	style.texture_margin_right = frame_margin
	style.texture_margin_bottom = frame_margin
	style.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	style.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	style.modulate_color = tint
	if pressed_shift:
		style.expand_margin_top = -2.0
		style.expand_margin_bottom = 2.0
	return style


func _apply_level() -> void:
	if not is_node_ready():
		return
	if not _code_text.is_empty():
		_code.text = _code_text
	if not _level_name.is_empty():
		_level_name_label.text = _level_name


func _apply_thumbnail() -> void:
	if not is_node_ready() or _thumbnail == null:
		return
	_thumb.texture = _thumbnail


func _apply_state() -> void:
	if not is_node_ready():
		return
	var status_color := color_resurrected if _completed else color_occupied
	_crest.visible = _unlocked
	_body.visible = _unlocked
	_lock_overlay.visible = not _unlocked
	_code.add_theme_color_override(&"font_color", color_code_unlocked if _unlocked else color_locked)
	_level_name_label.add_theme_color_override(&"font_color", color_unlocked if _unlocked else color_locked)
	if not _status_text.is_empty():
		_status.text = _status_text
	_status.add_theme_color_override(&"font_color", status_color)
	var badge_style := style_resurrected if _completed else style_occupied
	if badge_style != null:
		_status.add_theme_stylebox_override(&"normal", badge_style)
	if not _locked_text.is_empty():
		_locked_label.text = _locked_text
	_locked_label.add_theme_color_override(&"font_color", color_locked)
	var thumb_mat := _thumb.material as ShaderMaterial
	if thumb_mat != null:
		thumb_mat.set_shader_parameter(&"desaturate", 0.0 if _unlocked else 0.85)
		thumb_mat.set_shader_parameter(&"brightness", 1.0 if _unlocked else 0.34)
