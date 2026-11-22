@tool
class_name GaugeWidget
extends Control

## Widget thanh chỉ số tái sử dụng (HP / ultimate / tài nguyên vũ khí / boss) với hoạt ảnh
## hai giai đoạn khi mất máu: Fill nhảy tới giá trị mới ngay, DamageFill trải đoạn vừa mất,
## nhấp nháy trong thời gian ân hạn (delay_ms) rồi rút về trong damage_drain_duration giây.
## THỤ ĐỘNG: chỉ nhận giá trị qua `set_value(current, max_val)`, không nhóm, không gameplay,
## không phát signal. Kích thước do chủ sở hữu đặt; viền + cỡ chữ readout tự suy ra từ chiều
## cao của chính widget (plan §Sizing: border = h/12, font = h/2 — 2/24 theo số 1080p).
## Cây scene là đặc tả: Track(Panel) → DamageFill(ColorRect) → Fill(ColorRect) → Value(Label),
## thứ tự con = thứ tự vẽ; thanh fill chèn trong bằng độ rộng viền để không che viền.
## Đặc tả nguồn: ADR 0001 (sizing theo tỷ lệ chiều cao viewport) + ADR 0004 (component sở hữu bố cục).
## Chạy: & 'C:\_UserData\software\tools\GodotSharp\godotw.exe' --headless --fixed-fps 60 \
##        --path . --script res://tests/gauge_widget_autotest.gd

## Sàn alpha của phase nhấp nháy trong thời gian ân hạn: DamageFill chớp 1.0 ↔ giá trị này
## (plan §"Damage animation contract": blink 1.0 ↔ 0.35).
const BLINK_ALPHA_LOW := 0.35
## Nửa chu kỳ nhấp nháy (giây): mỗi bước 1.0 → 0.35 hoặc 0.35 → 1.0 kéo dài đúng thời lượng này.
const BLINK_HALF_PERIOD := 0.08

@export var fill_color: Color = Color("#E53935"):
	set(v):
		fill_color = v
		_apply_fill_color()

@export var text_color: Color = Color.WHITE:
	set(v):
		text_color = v
		_apply_value_style()

@export var border_color: Color = Color.WHITE:
	set(v):
		border_color = v
		_apply_track_style()

@export var background_color: Color = Color.BLACK:
	set(v):
		background_color = v
		_apply_track_style()

@export var damage_indicator_color: Color = Color("#8B0000"):
	set(v):
		damage_indicator_color = v
		_apply_colors()

## Bật hoạt ảnh mất máu; tắt thì Fill cắt ngay, chỉ báo không bao giờ xuất hiện, delay bị bỏ qua.
@export var enable_damage_animation: bool = true:
	set(v):
		enable_damage_animation = v
		if not v:
			_cut_indicator()

## Thời gian ân hạn trước khi rút chỉ báo (ms). Setter chỉ chặn số âm — export này không có
## hình dạng tĩnh nên không có gì để nạp lại vào preview.
@export var damage_animation_delay_ms: int = 500:
	set(v):
		damage_animation_delay_ms = maxi(0, v)
## Thời gian rút chỉ báo về giá trị thời gian hiện tại (giây): đỉnh chỉ báo thu hẹp mượt. Setter
## chặn số âm để tween không chạy ngược.
@export var damage_drain_duration: float = 0.5:
	set(v):
		damage_drain_duration = maxf(0.0, v)

## Giá trị xem trước trong editor. Runtime luôn đi qua set_value() — con đường dữ liệu duy nhất
## (plan §"Godot idiom conflicts and decisions" #12). Setter chỉ nạp lại hình học + readout, không
## chạy hoạt ảnh, để sửa số trong inspector thấy ngay trạng thái tĩnh.
@export var value: float = 100.0:
	set(v):
		value = v
		_apply_preview_value()
@export var max_value: float = 100.0:
	set(v):
		max_value = v
		_apply_preview_value()

@export var show_value: bool = true:
	set(v):
		show_value = v
		_apply_value_visibility()

@export var highlight_full: bool = false:
	set(v):
		highlight_full = v
		_apply_fill_color()

@export var full_fill_color: Color = Color("#FFD54F"):
	set(v):
		full_fill_color = v
		_apply_fill_color()

## Đỉnh chỉ báo mất máu (giá trị trước cú mất gần nhất). Idle/ẩn khi == value.
var _damage_value := 100.0
var _blink_tween: Tween
var _phase_tween: Tween
var _drain_tween: Tween

@onready var _track: Panel = $Track
@onready var _damage_fill: ColorRect = $DamageFill
@onready var _fill: ColorRect = $Fill
@onready var _value_label: Label = $Value


func _ready() -> void:
	resized.connect(_refresh)
	_damage_value = value
	_refresh()


func set_value(current: float, max_val: float) -> void:
	# max <= 0: render trống "0 / 0", không chia cho số 0.
	var new_current := clampf(current, 0.0, max_val) if max_val > 0.0 else 0.0
	var previous := value
	if new_current == value and max_val == max_value:
		return # bằng giá trị: không đổi gì, không restart grace
	value = new_current
	max_value = max_val
	_commit_display()
	if new_current > previous:
		# Hồi máu: hủy mọi tween, chỉ báo tan ngay (không có hoạt ảnh hồi máu trong giao này).
		_cut_indicator()
	elif new_current < previous:
		if not enable_damage_animation:
			_cut_indicator()
		else:
			# Đòn nhỏ hơn không thu nhỏ chỉ báo có sẵn; đòn lớn hơn mở rộng nó.
			_damage_value = maxf(_damage_value, previous)
			_restart_grace()
	_update_fill_geometry()


func _refresh() -> void:
	if not is_node_ready():
		return # export setter có thể chạy trước _ready (giống TexturedActionButton)
	_apply_track_style()
	_apply_value_style()
	_apply_colors()
	_apply_value_visibility()
	_update_readout()
	_update_fill_geometry()


## Nạp value/max_value vào hình học + readout mà không chạy hoạt ảnh mất máu. Chỉ chạy trong
## editor: đây là export xem trước, còn runtime luôn đi qua set_value(). set_value ghi trực
## tiếp value/max_value, nên setter tương ứng bỏ qua khi không ở editor để không nạp lại
## _damage_value và hủy tween giữa chừng.
func _apply_preview_value() -> void:
	if not is_node_ready() or not Engine.is_editor_hint():
		return
	_damage_value = value
	_kill_tweens()
	_commit_display()
	_update_fill_geometry()


func _update_fill_geometry() -> void:
	var border := _border_width()
	var inner := size.x - 2.0 * border
	var height := maxf(0.0, size.y - 2.0 * border)
	var value_frac := _fraction(value)
	var damage_frac := _fraction(_damage_value)
	_fill.position = Vector2(border, border)
	_fill.size = Vector2(inner * value_frac, height)
	var left := border + inner * value_frac
	var right := border + inner * maxf(value_frac, damage_frac)
	_damage_fill.position = Vector2(left, border)
	_damage_fill.size = Vector2(maxf(0.0, right - left), height)


## Tỉ lệ chuẩn hóa trong [0, 1]; max <= 0 cho 0 (không chia cho số 0).
func _fraction(v: float) -> float:
	return clampf(v / max_value, 0.0, 1.0) if max_value > 0.0 else 0.0


func _commit_display() -> void:
	_apply_track_style()
	_apply_value_style()
	_apply_colors()
	_apply_value_visibility()
	_apply_fill_color()
	_update_readout()


func _apply_track_style() -> void:
	if not is_node_ready():
		return
	# Track dựng lại từ export (style runtime-data). Scene authored sẵn StyleBoxFlat cùng giá trị
	# để đọc .tscn là thấy hình dạng; trong editor tool script thay override bằng bản dựng lại.
	var style := StyleBoxFlat.new()
	style.bg_color = background_color
	style.border_color = border_color
	style.border_width_left = _border_width()
	style.border_width_top = _border_width()
	style.border_width_right = _border_width()
	style.border_width_bottom = _border_width()
	_track.add_theme_stylebox_override("panel", style)


func _apply_value_style() -> void:
	if not is_node_ready():
		return
	_value_label.add_theme_font_size_override("font_size", _font_size())
	_value_label.add_theme_color_override("font_color", text_color)


func _apply_colors() -> void:
	if not is_node_ready():
		return
	_damage_fill.color = damage_indicator_color
	_apply_fill_color()


func _apply_fill_color() -> void:
	if not is_node_ready():
		return
	_fill.color = full_fill_color if highlight_full and value == max_value else fill_color


func _apply_value_visibility() -> void:
	if not is_node_ready():
		return
	_value_label.visible = show_value


func _update_readout() -> void:
	if not is_node_ready():
		return
	_value_label.text = "%d / %d" % [maxi(0, roundi(value)), maxi(0, roundi(max_value))]


func _border_width() -> int:
	return maxi(1, roundi(size.y / 12.0))


func _font_size() -> int:
	return maxi(1, roundi(size.y / 2.0))


## ── Máy trạng thái hoạt ảnh mất máu (plan §"Damage animation contract") ────────

## Tắt hoạt ảnh / hồi máu: hủy mọi tween, chỉ báo dồn về value (ẩn), alpha về 1.
func _cut_indicator() -> void:
	_kill_tweens()
	_damage_value = value
	_update_fill_geometry()


func _restart_grace() -> void:
	_kill_tweens()
	_damage_fill.modulate.a = 1.0
	# Blink lặp: 1.0 ↔ BLINK_ALPHA_LOW, nửa chu kỳ BLINK_HALF_PERIOD giây.
	_blink_tween = create_tween().set_loops()
	_blink_tween.tween_property(_damage_fill, "modulate:a", BLINK_ALPHA_LOW, BLINK_HALF_PERIOD)
	_blink_tween.tween_property(_damage_fill, "modulate:a", 1.0, BLINK_HALF_PERIOD)
	if damage_animation_delay_ms > 0:
		_phase_tween = create_tween()
		_phase_tween.tween_interval(float(damage_animation_delay_ms) / 1000.0)
		_phase_tween.tween_callback(_start_drain)
	else:
		_start_drain()


func _start_drain() -> void:
	if _blink_tween != null:
		_blink_tween.kill()
		_blink_tween = null
	_phase_tween = null # tween delay đã gọi xong callback này, không cần kill
	_damage_fill.modulate.a = 1.0
	_drain_tween = create_tween()
	_drain_tween.tween_method(_set_damage_value, _damage_value, value, damage_drain_duration)
	_drain_tween.tween_callback(_finish_drain)


func _set_damage_value(v: float) -> void:
	_damage_value = v
	_update_fill_geometry()


func _finish_drain() -> void:
	_drain_tween = null
	_damage_value = value
	_update_fill_geometry()


func _kill_tweens() -> void:
	for tween in [_blink_tween, _phase_tween, _drain_tween]:
		if tween != null:
			tween.kill()
	_blink_tween = null
	_phase_tween = null
	_drain_tween = null
	_damage_fill.modulate.a = 1.0
