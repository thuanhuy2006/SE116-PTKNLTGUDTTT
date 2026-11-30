@tool
class_name BossStatusBar
extends Control

## Thanh máu boss (căn giữa-dưới, ẩn mặc định): chứa một GaugeWidget nằm gọn trong khẩu độ
## của khung rồng Frame (frame-boss-hp.svg) vẽ đè phía trên (ADR 0007). set_value chuyển
## tiếp thẳng; set_active bật/tắt visible. Gauge vẫn cập nhật khi thanh đang ẩn, nên giá trị
## xếp hàng hiện ngay lập tức khi trận gặp boss bắt đầu.
## Đặc tả nguồn: ADR 0009 (sizing theo trục chính có giới hạn biên, giữ nguyên tỷ lệ SVG),
## ADR 0004 (component sở hữu bố cục, không sở hữu nội dung hay luồng), ADR 0007 (khung rồng
## mở rộng, rãnh trên chứa tên boss và dấu giai đoạn tùy chọn), ADR 0008 (chuyển tiếp
## export xem trước theo nhóm).
## Trạng thái khiên boss: set_shield(on) chuyển fill gauge sang shield_fill_color khi boss
## không nhận sát thương, tắt thì khôi phục màu authored của gauge — parity legacy
## `set_boss_shield`. Màu shield là export authored trong scene (ADR 0004); màu khôi phục
## là export fill_color của gauge.
##
## Tool script: trong editor _ready CHỈ seed kích thước canvas cơ sở để giải layout khung
## và gauge; runtime không giải layout trong _ready, GameHud đẩy apply_viewport_size.
## Root giữ visible = false đã authored — KHÔNG bật visible trong editor.

## Báo chủ sở hữu giải lại bố cục khi một tham số do nó đọc đổi; không mang dữ liệu
## (ADR 0004 Rule 1).
signal layout_changed

## Khóa ProjectSettings cho kích thước viewport cơ sở (1152x648).
const VIEWPORT_WIDTH_SETTING := "display/window/size/viewport_width"
const VIEWPORT_HEIGHT_SETTING := "display/window/size/viewport_height"

## Tỷ lệ khung mặc định của frame-boss-hp.svg (1760x136).
const DEFAULT_FRAME_ASPECT := 1760.0 / 136.0

## Vùng rãnh trên hai bên đầu lâu trung tâm (trong không gian 1760x136).
const TITLE_LEFT_RATIO := 152.0 / 1760.0
const TITLE_RIGHT_RATIO := 772.0 / 1760.0
const PIPS_LEFT_RATIO := 988.0 / 1760.0
const PIPS_RIGHT_RATIO := 1608.0 / 1760.0
const RAIL_TOP_RATIO := 30.0 / 136.0
const RAIL_BOTTOM_RATIO := 62.0 / 136.0

## Tỷ lệ khẩu độ lục giác trong không gian 1760x136 của frame-boss-hp.svg (ADR 0007):
## x = 92..1668 (rộng 1576 -> 788 px @ 648p), y = 64..124 (cao 60 -> 30 px @ 648p).
@export var aperture_left_ratio: float = 92.0 / 1760.0:
	set(v):
		if v == aperture_left_ratio:
			return
		aperture_left_ratio = v
		_reapply_layout()
@export var aperture_top_ratio: float = 64.0 / 136.0:
	set(v):
		if v == aperture_top_ratio:
			return
		aperture_top_ratio = v
		_reapply_layout()
@export var aperture_width_ratio: float = 1576.0 / 1760.0:
	set(v):
		if v == aperture_width_ratio:
			return
		aperture_width_ratio = v
		_reapply_layout()
@export var aperture_height_ratio: float = 60.0 / 136.0:
	set(v):
		if v == aperture_height_ratio:
			return
		aperture_height_ratio = v
		_reapply_layout()

## Tỷ lệ chiều rộng khung theo chiều rộng viewport (880 / 1152 @ 648p) và giới hạn chiều cao
## theo chiều cao viewport (68 / 648 @ 648p) theo ADR 0009.
@export var bar_width_viewport_ratio: float = 0.763889:
	set(v):
		if v == bar_width_viewport_ratio:
			return
		bar_width_viewport_ratio = v
		_reapply_layout()
		layout_changed.emit()
@export var bar_height_ratio: float = 0.104938:
	set(v):
		if v == bar_height_ratio:
			return
		bar_height_ratio = v
		_reapply_layout()
		layout_changed.emit()
## Lề đáy khi căn giữa-dưới (16 / 648 @ 648p); GameHud đọc qua layout_changed.
@export var margin_ratio: float = 0.024691:
	set(v):
		if v == margin_ratio:
			return
		margin_ratio = v
		layout_changed.emit()
## Lề ngang tối thiểu hai bên khung để chặn tràn mép trên màn hình hẹp (25 / 648 @ 648p).
@export var horizontal_margin_ratio: float = 0.038580:
	set(v):
		if v == horizontal_margin_ratio:
			return
		horizontal_margin_ratio = v
		_reapply_layout()
		layout_changed.emit()

## Ảnh khung rồng phủ lên trên Gauge; gán null sẽ ẩn Frame.
@export var frame_texture: Texture2D = null:
	set(v):
		frame_texture = v
		_apply_frame_texture()
		_reapply_layout()

@export_group("Gauge")
## Giá trị xem trước hiện tại của thanh máu boss.
@export var value: float = 100.0:
	set(v):
		value = v
		_apply_gauge_value()
## Giá trị tối đa xem trước của thanh máu boss.
@export var max_value: float = 100.0:
	set(v):
		max_value = v
		_apply_gauge_value()
## Hiện hay ẩn nhãn số trên thanh máu boss.
@export var show_value: bool = true:
	set(v):
		show_value = v
		_apply_gauge_show_value()
## Tô sáng thanh máu boss khi đạt đầy mức tối đa.
@export var highlight_full: bool = false:
	set(v):
		highlight_full = v
		_apply_gauge_highlight_full()

@export_group("Boss State")
## Trạng thái khiên xem trước trong editor và lúc khởi tạo; đổi màu thanh sang shield_fill_color.
@export var shielded: bool = false:
	set(v):
		shielded = v
		_apply_shield()

## Màu fill khi boss đang khiên (không nhận sát thương): parity legacy `set_boss_shield`.
@export var shield_fill_color: Color = Color(0.55, 0.6, 0.65):
	set(v):
		shield_fill_color = v
		if _shield_applied and _gauge != null:
			_gauge.fill_color = v

## Tên boss hiển thị thụ động ở rãnh trên bên trái đầu lâu; rỗng thì ẩn.
@export var boss_title: String = "":
	set(v):
		if v == boss_title:
			return
		boss_title = v
		_apply_title()

## Tổng số giai đoạn và giai đoạn hiện tại hiển thị thụ động bằng dấu ở rãnh trên bên phải;
## <= 0 thì ẩn toàn bộ dải dấu.
@export var stage_count: int = 0:
	set(v):
		var clamped := maxi(0, v)
		if clamped == stage_count:
			return
		stage_count = clamped
		current_stage = clampi(current_stage, 0, stage_count)
		_apply_stage_pips()
@export var current_stage: int = 0:
	set(v):
		var clamped := clampi(v, 0, stage_count) if stage_count > 0 else 0
		if clamped == current_stage:
			return
		current_stage = clamped
		_apply_stage_pips()

@export var stage_active_color: Color = Color("#F5C542"):
	set(v):
		stage_active_color = v
		_apply_stage_pips()
@export var stage_active_border_color: Color = Color("#FFF2B2"):
	set(v):
		stage_active_border_color = v
		_apply_stage_pips()
@export var stage_inactive_color: Color = Color("#1A1D22"):
	set(v):
		stage_inactive_color = v
		_apply_stage_pips()
@export var stage_inactive_border_color: Color = Color("#785A32"):
	set(v):
		stage_inactive_border_color = v
		_apply_stage_pips()
@export_group("")

## Kích thước viewport chủ sở hữu đẩy xuống lần gần nhất; setter export giải lại từ số này.
var _viewport_size := Vector2.ZERO

## Trạng thái khiên đã áp dụng vào Gauge (true = fill gauge đang mang màu shield).
var _shield_applied := false
## Màu fill authored của gauge ghi nhớ lúc bật khiên để khôi phục đúng lúc tắt.
var _shield_restore := Color()

@onready var _gauge: GaugeWidget = %Gauge
@onready var _frame: TextureRect = $Frame
@onready var _title_label: Label = %Title
@onready var _stage_pips: HBoxContainer = %StagePips


## Chỉ trong editor: seed kích thước canvas cơ sở để giải layout khung và gauge. Không đụng
## visible — root phải giữ trạng thái ẩn đã authored.
func _ready() -> void:
	_apply_frame_texture()
	_apply_gauge_show_value()
	_apply_gauge_highlight_full()
	_apply_gauge_value()
	_apply_shield()
	_apply_title()
	_apply_stage_pips()
	if Engine.is_editor_hint():
		apply_viewport_size(Vector2(
			float(ProjectSettings.get_setting(VIEWPORT_WIDTH_SETTING)),
			float(ProjectSettings.get_setting(VIEWPORT_HEIGHT_SETTING)),
		))


## Đặt cỡ khung ngoài theo ADR 0009 (trục rộng từ vp.x bị chặn bởi lề ngang và trần chiều cao
## từ vp.y, giữ đúng tỷ lệ gốc của Frame SVG), rồi căn Gauge, Title và StagePips khớp rãnh.
func apply_viewport_size(vp: Vector2) -> Vector2:
	_viewport_size = vp
	var aspect := DEFAULT_FRAME_ASPECT
	if frame_texture != null:
		var tex_size := frame_texture.get_size()
		if tex_size.y > 0.0:
			aspect = tex_size.x / tex_size.y
	var side_margin := horizontal_margin_ratio * vp.y
	var max_w := minf(bar_width_viewport_ratio * vp.x, maxf(1.0, vp.x - 2.0 * side_margin))
	var max_h := maxf(1.0, bar_height_ratio * vp.y)
	var outer_w := max_w
	var outer_h := outer_w / aspect
	if outer_h > max_h:
		outer_h = max_h
		outer_w = outer_h * aspect
	var outer_size := Vector2(outer_w, outer_h)
	size = outer_size
	var gauge_size := Vector2(
		outer_size.x * aperture_width_ratio,
		outer_size.y * aperture_height_ratio,
	)
	_gauge.custom_minimum_size = gauge_size
	_gauge.position = Vector2(
		outer_size.x * aperture_left_ratio,
		outer_size.y * aperture_top_ratio,
	)
	_gauge.size = gauge_size
	_frame.position = Vector2.ZERO
	_frame.size = outer_size
	var rail_top := outer_size.y * RAIL_TOP_RATIO
	var rail_h := outer_size.y * (RAIL_BOTTOM_RATIO - RAIL_TOP_RATIO)
	if _title_label != null:
		var title_left := outer_size.x * TITLE_LEFT_RATIO
		var title_w := outer_size.x * (TITLE_RIGHT_RATIO - TITLE_LEFT_RATIO)
		_title_label.position = Vector2(title_left, rail_top)
		_title_label.size = Vector2(title_w, rail_h)
		_title_label.add_theme_font_size_override("font_size", maxi(1, roundi(outer_size.y * (11.0 / 68.0))))
		_title_label.add_theme_constant_override("outline_size", maxi(1, roundi(outer_size.y * (3.0 / 68.0))))
	if _stage_pips != null:
		var pips_left := outer_size.x * PIPS_LEFT_RATIO
		var pips_w := outer_size.x * (PIPS_RIGHT_RATIO - PIPS_LEFT_RATIO)
		_stage_pips.position = Vector2(pips_left, rail_top)
		_stage_pips.size = Vector2(pips_w, rail_h)
		_apply_stage_pips()
	return outer_size


## Tương thích ngược cho caller chỉ truyền chiều cao viewport (suy chiều rộng 16:9).
func apply_viewport_height(h: float) -> Vector2:
	return apply_viewport_size(Vector2(h * (16.0 / 9.0), h))


## Đẩy texture khung vào TextureRect Frame; null thì ẩn khung.
func _apply_frame_texture() -> void:
	if not is_node_ready():
		return
	_frame.texture = frame_texture
	_frame.visible = frame_texture != null


## Cập nhật nhãn tên boss theo boss_title; rỗng thì ẩn để boss một giai đoạn giữ nguyên khung.
func _apply_title() -> void:
	if not is_node_ready() or _title_label == null:
		return
	_title_label.text = boss_title
	_title_label.visible = boss_title != ""


## Cập nhật dải dấu giai đoạn theo stage_count và current_stage; <= 0 thì ẩn hoàn toàn.
func _apply_stage_pips() -> void:
	if not is_node_ready() or _stage_pips == null:
		return
	_stage_pips.visible = stage_count > 0
	if stage_count <= 0:
		for child in _stage_pips.get_children():
			if child is Control:
				(child as Control).visible = false
		return
	var max_pips := _stage_pips.get_child_count()
	var shown_stages := mini(stage_count, max_pips)
	var lit_stages := clampi(current_stage, 0, shown_stages)
	var ref_h := size.y if size.y > 0.0 else 68.0
	var pip_size := Vector2(roundf(ref_h * (14.0 / 68.0)), roundf(ref_h * (9.0 / 68.0)))
	var pip_sep := maxi(1, roundi(ref_h * (5.0 / 68.0)))
	var corner_r := maxi(1, roundi(ref_h * (2.0 / 68.0)))
	var border_w := maxi(1, roundi(ref_h * (1.5 / 68.0)))
	_stage_pips.add_theme_constant_override("separation", pip_sep)
	var active_sb := _make_pip_style(stage_active_color, stage_active_border_color, corner_r, border_w)
	var inactive_sb := _make_pip_style(stage_inactive_color, stage_inactive_border_color, corner_r, border_w)
	for i in max_pips:
		var pip := _stage_pips.get_child(i) as Panel
		if pip == null:
			continue
		pip.visible = i < shown_stages
		if not pip.visible:
			continue
		pip.custom_minimum_size = pip_size
		pip.add_theme_stylebox_override("panel", active_sb if i < lit_stages else inactive_sb)


func _make_pip_style(fill_col: Color, border_col: Color, radius: int, border_w: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill_col
	sb.border_color = border_col
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	return sb


## Nạp lại hình học từ kích thước đã lưu (setter export gọi). Chưa có kích thước hoặc chưa
## vào tree thì không làm gì: runtime chờ GameHud đẩy apply_viewport_size.
func _reapply_layout() -> void:
	if not is_node_ready() or _viewport_size.x <= 0.0 or _viewport_size.y <= 0.0:
		return
	apply_viewport_size(_viewport_size)


func set_value(current: float, max_val: float) -> void:
	_gauge.set_value(current, max_val)


func set_active(active: bool) -> void:
	visible = active


func set_title(title: String) -> void:
	boss_title = title


func set_stages(current: int, total: int) -> void:
	stage_count = maxi(0, total)
	current_stage = clampi(current, 0, stage_count)
	_apply_stage_pips()


## Bật/tắt trạng thái khiên boss (parity legacy `set_boss_shield`): bật thì ghi nhớ màu fill
## authored của gauge rồi chuyển sang shield_fill_color; tắt thì khôi phục đúng màu đã nhớ —
## màu "thường" không phải hằng script, nguồn sự thật là export fill_color của gauge (ADR 0004).
## Idempotent: gọi lại với cùng trạng thái không đụng gì.
func set_shield(on: bool) -> void:
	shielded = on


## Đẩy riêng giá trị xem trước xuống Gauge con qua set_preview_value (ADR 0008).
func _apply_gauge_value() -> void:
	if not is_node_ready() or _gauge == null:
		return
	_gauge.set_preview_value(value, max_value)


## Đẩy riêng cờ hiện số xuống Gauge con mà không cắt tween mất máu đang chạy.
func _apply_gauge_show_value() -> void:
	if not is_node_ready() or _gauge == null:
		return
	_gauge.show_value = show_value


## Đẩy riêng cờ tô sáng khi đầy xuống Gauge con mà không ghi đè giá trị runtime.
func _apply_gauge_highlight_full() -> void:
	if not is_node_ready() or _gauge == null:
		return
	_gauge.highlight_full = highlight_full


## Áp dụng hoặc khôi phục màu fill theo trạng thái khiên đang lưu trong shielded.
func _apply_shield() -> void:
	if not is_node_ready() or _gauge == null:
		return
	if shielded == _shield_applied:
		return
	_shield_applied = shielded
	if shielded:
		_shield_restore = _gauge.fill_color
		_gauge.fill_color = shield_fill_color
	else:
		_gauge.fill_color = _shield_restore
