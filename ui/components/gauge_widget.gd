@tool
class_name GaugeWidget
extends Control

## Widget thanh chỉ số tái sử dụng (HP / ultimate / tài nguyên vũ khí / boss) với hoạt ảnh
## hai giai đoạn khi mất máu: Fill nhảy tới giá trị mới ngay, DamageFill trải đoạn vừa mất,
## nhấp nháy trong thời gian ân hạn (delay_ms) rồi rút về trong damage_drain_duration giây.
## THỤ ĐỘNG: chỉ nhận giá trị qua `set_value(current, max_val)`, không nhóm, không gameplay,
## không phát signal. Kích thước do chủ sở hữu đặt; viền + cỡ chữ readout tự suy ra từ chiều
## cao của chính widget: border = h/12, font = h/2 — 2/24 theo số 1080p.
## Cây scene là đặc tả: Track(Panel) → DamageFill(ColorRect) → Fill(ColorRect → LightGradient(TextureRect))
## → Value(Label) → BorderOverlay(Panel), thứ tự con = thứ tự vẽ; thanh fill chèn trong bằng độ rộng
## viền để không che viền, lớp phủ gradient chỉ nằm trên Fill để DamageFill giữ màu phẳng phân biệt rõ,
## còn BorderOverlay vẽ lại đường viền bo mép phải đè lên khi đầy.
## Đặc tả nguồn: ADR 0009 (sizing theo trục chính và giới hạn biên) + ADR 0004 (component sở hữu bố cục) + ADR 0007 (thanh giấu đầu).
## Chạy: & 'C:\_UserData\software\tools\GodotSharp\godotw.exe' --headless --fixed-fps 60 \
##        --path . --script res://tests/gauge_widget_autotest.gd

## Sàn alpha của phase nhấp nháy trong thời gian ân hạn: DamageFill chớp 1.0 ↔ giá trị này
## (blink 1.0 ↔ 0.35).
const BLINK_ALPHA_LOW := 0.35
## Nửa chu kỳ nhấp nháy (giây): mỗi bước 1.0 → 0.35 hoặc 0.35 → 1.0 kéo dài đúng thời lượng này.
const BLINK_HALF_PERIOD := 0.08
## Màu viền tối của chữ readout để giữ độ tương phản trên mọi màu thanh và phần đáy tối.
const VALUE_OUTLINE_COLOR := Color(0.0, 0.0, 0.0, 0.9)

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

## Giá trị xem trước trong editor. Runtime luôn đi qua set_value() — con đường dữ liệu duy nhất.
## Setter chỉ nạp lại hình học + readout, không chạy hoạt ảnh, để sửa số trong inspector thấy
## ngay trạng thái tĩnh.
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

## Khi đầy: viền phát sáng (bóng màu `glow_color` quanh thanh) + nhịp sáng nhẹ – báo "sẵn sàng" (thanh Nộ chiêu R).
@export var glow_when_full: bool = false:
	set(v):
		glow_when_full = v
		_apply_fill_color()
@export var glow_color: Color = Color(1.0, 0.72, 0.22, 0.9):
	set(v):
		if v == glow_color:
			return
		glow_color = v
		if is_node_ready():
			_update_glow(true)
## Kiểu báo "đầy": 0 = quầng sáng ngoài + nhịp sáng (cũ) · 1 = vệt sáng quét dọc thanh · 2 = phần đầy nhịp sáng
## (không quầng) · 3 = tia lửa nhỏ nhấp nháy ở đầu thanh + phần đầy nhịp sáng nhẹ
@export_range(0, 3) var full_effect: int = 0:
	set(v):
		if v == full_effect:
			return
		full_effect = v
		if is_node_ready():
			_update_glow(true)

## Phần đầu thanh bị che phía sau avatar (canvas units); > 0 ánh xạ tiến độ và chữ vào phần lộ.
@export var leading_inset: float = 0.0:
	set(v):
		leading_inset = maxf(0.0, v)
		_refresh()

## Bán kính bo góc mép phải (canvas units); 0 giữ góc vuông.
@export var right_corner_radius: float = 0.0:
	set(v):
		right_corner_radius = maxf(0.0, v)
		_refresh()

## Đỉnh chỉ báo mất máu (giá trị trước cú mất gần nhất). Idle/ẩn khi == value.
var _damage_value := 100.0
var _blink_tween: Tween
var _phase_tween: Tween
var _drain_tween: Tween
var _glow_tween: Tween
var _glowing := false

@onready var _track: Panel = $Track
@onready var _damage_fill: ColorRect = $DamageFill
@onready var _fill: ColorRect = $Fill
@onready var _full_sheen: TextureRect = $Fill/FullSheen
@onready var _value_label: Label = $Value
@onready var _border_overlay: Panel = $BorderOverlay
@onready var _full_spark: TextureRect = $FullSpark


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
	# chỉ đổi số: style khung / chữ không phụ thuộc giá trị (dựng lại chúng mỗi đòn trúng tốn hơn cả phần tính sát thương)
	_apply_fill_color()
	_update_readout()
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


## Cập nhật trực tiếp giá trị xem trước mà không kích hoạt hoạt ảnh mất máu (composite ADR 0008).
func set_preview_value(current: float, max_val: float) -> void:
	value = clampf(current, 0.0, max_val) if max_val > 0.0 else 0.0
	max_value = max_val
	if not is_node_ready():
		return
	_kill_tweens()
	_damage_value = value
	_commit_display()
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
	var border := float(_border_width())
	var height := maxf(0.0, size.y - 2.0 * border)
	var value_frac := _fraction(value)
	var damage_frac := _fraction(_damage_value)
	if leading_inset <= 0.0:
		var inner := maxf(0.0, size.x - 2.0 * border)
		_fill.position = Vector2(border, border)
		_fill.size = Vector2(inner * value_frac, height)
		var left := border + inner * value_frac
		var right := border + inner * maxf(value_frac, damage_frac)
		_damage_fill.position = Vector2(left, border)
		_damage_fill.size = Vector2(maxf(0.0, right - left), height)
		_layout_full_effects()
		return
	# Khi có phần đầu bị giấu: ánh xạ 0..100% lên bề rộng lộ [exposed_left..exposed_right].
	# Giá trị > 0 tô đặc cả đoạn giấu để mức thấp vẫn hiện ngoài mép avatar; 0 thì rỗng hẳn.
	var exposed_left := maxf(border, leading_inset)
	var exposed_right := maxf(exposed_left, size.x - border)
	var exposed_width := exposed_right - exposed_left
	var fill_right := border if value_frac <= 0.0 else exposed_left + exposed_width * value_frac
	_fill.position = Vector2(border, border)
	_fill.size = Vector2(maxf(0.0, fill_right - border), height)
	var eff := maxf(value_frac, damage_frac)
	if eff > value_frac:
		var dmg_left := border if value_frac <= 0.0 else fill_right
		var dmg_right := exposed_left + exposed_width * eff
		_damage_fill.position = Vector2(dmg_left, border)
		_damage_fill.size = Vector2(maxf(0.0, dmg_right - dmg_left), height)
	else:
		_damage_fill.position = Vector2(exposed_left + exposed_width * value_frac, border)
		_damage_fill.size = Vector2(0.0, height)
	_layout_full_effects()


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
	var bw := _border_width()
	var r := maxi(0, roundi(right_corner_radius))
	var style := StyleBoxFlat.new()
	style.bg_color = background_color
	style.border_color = border_color
	style.border_width_left = bw
	style.border_width_top = bw
	style.border_width_right = bw
	style.border_width_bottom = bw
	style.corner_radius_top_left = 0
	style.corner_radius_bottom_left = 0
	style.corner_radius_top_right = r
	style.corner_radius_bottom_right = r
	if _glowing and full_effect == 0:
		style.shadow_color = glow_color
		style.shadow_size = maxi(3, roundi(size.y * 0.8))
	_track.add_theme_stylebox_override("panel", style)
	_border_overlay.visible = r > 0
	if r > 0:
		var overlay_style := style.duplicate() as StyleBoxFlat
		overlay_style.draw_center = false
		_border_overlay.add_theme_stylebox_override("panel", overlay_style)


func _apply_value_style() -> void:
	if not is_node_ready():
		return
	_value_label.add_theme_font_size_override("font_size", _font_size())
	_value_label.add_theme_color_override("font_color", text_color)
	_value_label.add_theme_color_override("font_outline_color", VALUE_OUTLINE_COLOR)
	_value_label.add_theme_constant_override("outline_size", _outline_size())
	_value_label.offset_left = leading_inset if leading_inset > 0.0 else 0.0
	_value_label.offset_right = 0.0


func _apply_colors() -> void:
	if not is_node_ready():
		return
	_damage_fill.color = damage_indicator_color
	_apply_fill_color()


func _apply_fill_color() -> void:
	if not is_node_ready():
		return
	# Chỉ tô sáng khi thanh có giới hạn dương và giá trị đạt hoặc vượt mức tối đa (kể cả số thực).
	_fill.color = full_fill_color if highlight_full and max_value > 0.0 and value >= max_value else fill_color
	_update_glow()


func _is_full() -> bool:
	return max_value > 0.0 and value >= max_value


## Căn chỉnh hình học cho hai node hiệu ứng đầy dựng sẵn trong scene (FullSheen / FullSpark).
func _layout_full_effects() -> void:
	if not is_node_ready():
		return
	if _full_sheen != null:
		var w := maxf(24.0, size.y * 5.0)
		_full_sheen.size = Vector2(w, _fill.size.y)
		if not _full_sheen.visible:
			_full_sheen.position = Vector2(-w, 0.0)
	if _full_spark != null:
		var sz := maxf(14.0, size.y * 1.9)
		_full_spark.size = Vector2(sz, sz)
		_full_spark.pivot_offset = _full_spark.size * 0.5
		_full_spark.position = Vector2(size.x - sz * 0.5, size.y * 0.5 - sz * 0.5)


## Bật / tắt phát sáng khi đầy (chỉ runtime): dùng node ẩn dựng sẵn trong scene, không tạo node động.
func _update_glow(force: bool = false) -> void:
	var want := glow_when_full and _is_full() and not Engine.is_editor_hint()
	if want == _glowing and not force:
		return
	_glowing = want
	_apply_track_style()
	if _glow_tween and _glow_tween.is_valid():
		_glow_tween.kill()
		_glow_tween = null
	modulate = Color.WHITE
	_fill.self_modulate = Color.WHITE
	_fill.color = full_fill_color if highlight_full and _is_full() else fill_color
	if _full_sheen != null:
		_full_sheen.visible = false
	if _full_spark != null:
		_full_spark.visible = false
		_full_spark.scale = Vector2.ONE
		_full_spark.modulate = Color.WHITE
	if not want or not is_inside_tree():
		return
	_layout_full_effects()
	match full_effect:
		0:
			_glow_tween = create_tween().set_loops()
			_glow_tween.tween_property(self, "modulate", Color(1.45, 1.3, 1.05), 0.45).set_trans(Tween.TRANS_SINE)
			_glow_tween.tween_property(self, "modulate", Color.WHITE, 0.45).set_trans(Tween.TRANS_SINE)
		1:
			# Vệt sáng trắng quét từ trái sang phải trên node Fill/FullSheen dựng sẵn trong scene
			_fill.clip_contents = true
			if _full_sheen != null:
				var w := _full_sheen.size.x
				_full_sheen.position = Vector2(-w, 0.0)
				_full_sheen.visible = true
				_glow_tween = create_tween().set_loops()
				_glow_tween.tween_property(_full_sheen, "position:x", _fill.size.x + w, 0.9).from(-w).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
				_glow_tween.tween_interval(0.7)
		2:
			# Nhịp rõ: phần đầy chuyển hẳn giữa vàng sẫm (dịu) và vàng trắng rực (sáng), giữ một chút ở mỗi đầu
			var dim := full_fill_color.darkened(0.35)
			var bright := full_fill_color.lerp(Color(1, 1, 0.92), 0.75)
			_fill.color = dim
			_glow_tween = create_tween().set_loops()
			_glow_tween.tween_property(_fill, "color", bright, 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
			_glow_tween.parallel().tween_property(_fill, "self_modulate", Color(1.35, 1.3, 1.15), 0.45).set_trans(Tween.TRANS_SINE)
			_glow_tween.tween_interval(0.15)
			_glow_tween.tween_property(_fill, "color", dim, 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
			_glow_tween.parallel().tween_property(_fill, "self_modulate", Color.WHITE, 0.55).set_trans(Tween.TRANS_SINE)
			_glow_tween.tween_interval(0.2)
		3:
			# Tia lửa SVG dịu ở mép phải (FullSpark dựng sẵn trong scene) + nhịp sáng nhẹ trên phần đầy
			if _full_spark != null:
				_full_spark.visible = true
				_full_spark.modulate = glow_color
				_glow_tween = create_tween().set_loops().set_parallel(true)
				_glow_tween.tween_property(_full_spark, "scale", Vector2.ONE * 1.25, 0.45).from(Vector2.ONE * 0.80).set_trans(Tween.TRANS_SINE)
				_glow_tween.tween_property(_full_spark, "modulate:a", 0.45, 0.45).from(glow_color.a)
				_glow_tween.tween_property(_fill, "self_modulate", Color(1.26, 1.18, 1.06), 0.45).from(Color.WHITE)
				_glow_tween.chain().tween_property(_full_spark, "scale", Vector2.ONE * 0.80, 0.45)
				_glow_tween.parallel().tween_property(_full_spark, "modulate:a", glow_color.a, 0.45)
				_glow_tween.parallel().tween_property(_fill, "self_modulate", Color.WHITE, 0.45)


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


func _outline_size() -> int:
	return maxi(1, roundi(size.y / 6.0))


## ── Máy trạng thái hoạt ảnh mất máu ────────────────────────────────────────────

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
