@tool
class_name LoadingScreen
extends Control

## Thành phần màn tải thụ động tác giả hoàn toàn trong `loading_screen.tscn`.
## Dùng chung tranh nền hoàng hôn `loading_bg.webp` (2000x1115, không logo) với `TitleScreen`
## (hỗ trợ ghi đè theo vùng qua `set_backdrop_texture`),
## hiển thị chữ vàng chuyển sắc và `LoadingBar` có dấu chân cáo. Toàn bộ việc nạp scene chạy nền,
## giữ/thả tham chiếu, chuyển cảnh và chặn đầu vào thuộc host `GameManager` (ADR 0004 / ADR 0006).

const DEFAULT_STATUS_TEXT := "ĐANG TẢI..."
const FONT_SIZE := 26

@export var default_backdrop_texture: Texture2D = null:
	set(v):
		default_backdrop_texture = v
		if _custom_backdrop == null:
			_apply_backdrop()

@export var status_text: String = DEFAULT_STATUS_TEXT:
	set(v):
		status_text = v
		_update_text()

@export_range(0.0, 1.0) var progress_value: float = 0.62:
	set(v):
		progress_value = clampf(v, 0.0, 1.0)
		_apply_progress()

var _custom_backdrop: Texture2D = null
var _zoom_t := 0.0
var _viewport_size := Vector2(1152.0, 648.0)

@onready var _bg: TextureRect = %Background
@onready var _leaves: CPUParticles2D = %Leaves
@onready var _motes: CPUParticles2D = %Motes
@onready var _label: Label = %Percent
@onready var _bar: LoadingBar = %Bar


func _ready() -> void:
	_apply_backdrop()
	_apply_progress()
	_update_text()
	apply_viewport_size(_viewport_size)


## Đặt tiến độ hiển thị 0..1 lên nhãn phần trăm và thanh tải.
func set_progress(v: float) -> void:
	progress_value = v


## Đặt dòng chữ trạng thái phía trên thanh tải (ví dụ "ĐANG TẢI...").
func set_status_text(text: String) -> void:
	status_text = text


## Đổi tranh nền theo vùng; truyền null để quay về tranh mặc định `default_backdrop_texture`.
func set_backdrop_texture(tex: Texture2D) -> void:
	_custom_backdrop = tex
	_apply_backdrop()


## Host đẩy kích thước viewport để căn vùng lá rơi, bụi sáng, tâm thu phóng và dải màu chữ.
func apply_viewport_size(vs: Vector2) -> void:
	if vs.x <= 0.0 or vs.y <= 0.0:
		return
	_viewport_size = vs
	if _leaves != null:
		_leaves.position = Vector2(vs.x * 0.14, vs.y * 0.2)
		_leaves.emission_rect_extents = Vector2(vs.x * 0.16, vs.y * 0.18)
	if _motes != null:
		_motes.position = Vector2(vs.x * 0.55, vs.y * 0.68)
		_motes.emission_rect_extents = Vector2(vs.x * 0.45, vs.y * 0.28)
	if _bg != null:
		_bg.pivot_offset = vs * 0.5
	_fit_text_gradient(vs)


## Tiến hoạt ảnh nền thu phóng nhẹ và kim tuyến trên thanh tải theo bước thời gian `dt`.
func advance_visuals(dt: float) -> void:
	_zoom_t += dt
	if _bg != null:
		var z := 1.0 + 0.035 * (0.5 - 0.5 * cos(_zoom_t * TAU / 40.0))
		_bg.scale = Vector2(z, z)
	if _bar != null:
		_bar.advance(dt)


## Host điều khiển độ mờ hiện / tắt của toàn bộ màn tải.
func set_fade_alpha(alpha: float) -> void:
	modulate.a = clampf(alpha, 0.0, 1.0)


func get_fade_alpha() -> float:
	return modulate.a


func _apply_backdrop() -> void:
	if _bg == null:
		return
	_bg.texture = _custom_backdrop if _custom_backdrop != null else default_backdrop_texture


func _apply_progress() -> void:
	if _bar != null:
		_bar.value = progress_value
	_update_text()


func _update_text() -> void:
	if _label != null:
		_label.text = "%s %d%%" % [status_text, int(round(progress_value * 100.0))]


func _fit_text_gradient(vs: Vector2) -> void:
	if _label == null or _label.label_settings == null:
		return
	var f := _label.label_settings.font
	var sm := _label.material as ShaderMaterial
	if f == null or sm == null:
		return
	var lbl_h := maxf(_label.size.y, vs.y * (_label.anchor_bottom - _label.anchor_top))
	var top := (lbl_h - f.get_height(FONT_SIZE)) * 0.5
	var base := top + f.get_ascent(FONT_SIZE)
	sm.set_shader_parameter("y_top", base - FONT_SIZE * 0.74)
	sm.set_shader_parameter("y_bottom", base)
