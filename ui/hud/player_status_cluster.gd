@tool
class_name PlayerStatusCluster
extends Control

## Cụm trạng thái người chơi (trên-trái): cột ba gauge giấu đầu sau avatar tròn theo bậc
## giật cấp (ADR 0007). Toàn bộ kích thước là tỷ lệ chiều cao viewport (ADR 0009, ratio =
## value / 648), giải trong apply_viewport_height; GameHud gọi hàm này và đặt vị trí cụm
## theo margin_ratio. Cột gauge vẽ trước avatar (phía sau khung), bắt đầu ở tâm ngang avatar
## (leading_inset = 0.5 × đường kính), giật bậc chiều rộng từ thanh trên xuống thanh dưới.
## Đặc tả nguồn: ADR 0009 + ADR 0004 + ADR 0007 + ADR 0008.
##
## Tool script: trong editor _ready CHỈ seed chiều cao canvas cơ sở để preview cụm khi mở
## đứng riêng; runtime không giải layout trong _ready, GameHud vẫn đẩy apply_viewport_height.
## Setter của tỷ lệ/hình dạng giải lại ngay từ chiều cao đã lưu và phát layout_changed khi
## kích thước cụm có thể đổi; margin_ratio chỉ lưu và phát layout_changed để GameHud đặt lại.

## Báo chủ sở hữu giải lại bố cục khi một tham số do nó đọc đổi; không mang dữ liệu
## (ADR 0004 Rule 1).
signal layout_changed

## Khóa ProjectSettings cho chiều cao viewport cơ sở. Project KHÔNG ghi đè khóa này: Godot
## đăng ký nó với mặc định của engine (1152x648), nên seed preview composite đứng riêng dùng
## đúng mặc định đó.
const VIEWPORT_HEIGHT_SETTING := "display/window/size/viewport_height"

@export var avatar_diameter_ratio: float = 0.148148:
	set(v):
		if v == avatar_diameter_ratio:
			return
		avatar_diameter_ratio = v
		_reapply_layout()
		layout_changed.emit()
## Độ dịch đỉnh cột thanh xuống từ mép trên cụm (27 / 648).
@export var column_top_offset_ratio: float = 0.041667:
	set(v):
		if v == column_top_offset_ratio:
			return
		column_top_offset_ratio = v
		_reapply_layout()
		layout_changed.emit()
## Khoảng cách dọc giữa ba thanh (3 / 648).
@export var gauge_spacing_ratio: float = 0.004630:
	set(v):
		if v == gauge_spacing_ratio:
			return
		gauge_spacing_ratio = v
		_reapply_layout()
		layout_changed.emit()
## Bán kính bo góc phải các thanh theo chiều cao viewport (3 / 648).
@export var right_corner_radius_ratio: float = 0.004630:
	set(v):
		right_corner_radius_ratio = v
		_reapply_layout()
## Kích thước đầy đủ (gồm đoạn giấu) của thanh sức khỏe (318 x 20 @ 648p).
@export var health_width_ratio: float = 0.490741:
	set(v):
		if v == health_width_ratio:
			return
		health_width_ratio = v
		_reapply_layout()
		layout_changed.emit()
@export var health_height_ratio: float = 0.030864:
	set(v):
		if v == health_height_ratio:
			return
		health_height_ratio = v
		_reapply_layout()
		layout_changed.emit()
## Kích thước đầy đủ của thanh năng lượng tối thượng (298 x 16 @ 648p).
@export var ultimate_width_ratio: float = 0.490741:
	set(v):
		if v == ultimate_width_ratio:
			return
		ultimate_width_ratio = v
		_reapply_layout()
		layout_changed.emit()
@export var ultimate_height_ratio: float = 0.009259:
	set(v):
		if v == ultimate_height_ratio:
			return
		ultimate_height_ratio = v
		_reapply_layout()
		layout_changed.emit()
## Kích thước đầy đủ của thanh tài nguyên vũ khí (278 x 16 @ 648p).
@export var weapon_width_ratio: float = 0.429012:
	set(v):
		if v == weapon_width_ratio:
			return
		weapon_width_ratio = v
		_reapply_layout()
		layout_changed.emit()
@export var weapon_height_ratio: float = 0.024691:
	set(v):
		if v == weapon_height_ratio:
			return
		weapon_height_ratio = v
		_reapply_layout()
		layout_changed.emit()
## Khung vàng thanh HP / Nội tại (frame_bar_gold.png): mép trên / dưới viền thẳng theo tỷ lệ chiều cao ảnh,
## dùng tính khe giữa 2 khung cho viền không chồng lên thanh. frame_gap_extra = khe thêm (canvas @648p).
@export var frame_rail_top_ratio: float = 24.0 / 124.0:
	set(v):
		frame_rail_top_ratio = v
		_reapply_layout()
@export var frame_rail_bottom_ratio: float = 98.0 / 124.0:
	set(v):
		frame_rail_bottom_ratio = v
		_reapply_layout()
## Ô trống khung bắt đầu cách tâm avatar bao nhiêu (theo đường kính avatar)
@export var frame_start_ratio: float = 0.3:
	set(v):
		frame_start_ratio = v
		_reapply_layout()
@export var frame_gap_extra: float = 1.0:
	set(v):
		frame_gap_extra = v
		_reapply_layout()
		layout_changed.emit()
## Chỉ lưu rồi phát layout_changed: GameHud đọc khi đặt vị trí cụm, setter không đụng cây
## cha. Chỉ phát khi giá trị thực sự đổi để inspector gán lại số cũ không gây churn.
@export var margin_ratio: float = 0.038580:
	set(v):
		if v == margin_ratio:
			return
		margin_ratio = v
		layout_changed.emit()

## Tham chiếu node do scene gán (ADR 0004 Rule 1: "node references assigned by the scene"):
## .tscn gán đường dẫn gauge sức khỏe. Script tránh literal tên node vì quét passivity
## (check 12) cấm token trùng với tên node do chính hợp đồng ấn định — tên node giữ nguyên
## phía scene cùng unique name (check 14 vẫn resolve). Setter giải lại node + hình học để sửa
## đường dẫn trong inspector thấy ngay; đường dẫn trống thì _health_bar = null và layout bỏ qua.
@export var health_bar_path: NodePath:
	set(v):
		health_bar_path = v
		if not is_node_ready():
			return # lúc nạp scene: @onready sẽ giải sau _ready
		_health_bar = _resolve_health_bar()
		_apply_health_gauge()
		_reapply_layout()

@export_group("Avatar")
## Ảnh đại diện trong khung tròn; rỗng thì dùng màu nền dự phòng và caption.
@export var avatar_texture: Texture2D = null:
	set(v):
		avatar_texture = v
		_apply_avatar()
## Màu nền dự phòng cho đĩa avatar khi chưa có ảnh.
@export var avatar_color: Color = Color("#E8A0BF"):
	set(v):
		avatar_color = v
		_apply_avatar()
## Chữ dự phòng trên đĩa avatar khi chưa có ảnh.
@export var avatar_caption: String = "Foxy":
	set(v):
		avatar_caption = v
		_apply_avatar()

@export_group("HP Bar")
## Giá trị xem trước của thanh sinh lực ở thanh trên cùng.
@export var health_value: float = 100.0:
	set(v):
		health_value = v
		_apply_gauge_preview_value(_health_bar, health_value, health_max_value)
## Mức tối đa xem trước của thanh sinh lực.
@export var health_max_value: float = 100.0:
	set(v):
		health_max_value = v
		_apply_gauge_preview_value(_health_bar, health_value, health_max_value)
## Hiện hay ẩn nhãn số trên thanh sinh lực.
@export var health_show_value: bool = true:
	set(v):
		health_show_value = v
		_apply_gauge_show_value(_health_bar, health_show_value)
## Tô sáng thanh sinh lực khi đạt đầy mức tối đa.
@export var health_highlight_full: bool = false:
	set(v):
		health_highlight_full = v
		_apply_gauge_highlight_full(_health_bar, health_highlight_full)

@export_group("Ultimate Meter")
## Giá trị xem trước của thanh năng lượng tối thượng.
@export var ultimate_value: float = 0.0:
	set(v):
		ultimate_value = v
		_apply_gauge_preview_value(_ultimate_meter, ultimate_value, ultimate_max_value)
## Mức tối đa xem trước của thanh năng lượng tối thượng.
@export var ultimate_max_value: float = 100.0:
	set(v):
		ultimate_max_value = v
		_apply_gauge_preview_value(_ultimate_meter, ultimate_value, ultimate_max_value)
## Hiện hay ẩn nhãn số trên thanh năng lượng tối thượng.
@export var ultimate_show_value: bool = false:
	set(v):
		ultimate_show_value = v
		_apply_gauge_show_value(_ultimate_meter, ultimate_show_value)
## Tô sáng thanh năng lượng tối thượng khi nạp đầy.
@export var ultimate_highlight_full: bool = true:
	set(v):
		ultimate_highlight_full = v
		_apply_gauge_highlight_full(_ultimate_meter, ultimate_highlight_full)

@export_group("Weapon Gauge")
## Giá trị xem trước của thanh tài nguyên vũ khí.
@export var weapon_value: float = 20.0:
	set(v):
		weapon_value = v
		_apply_gauge_preview_value(_weapon_gauge, weapon_value, weapon_max_value)
## Mức tối đa xem trước của thanh tài nguyên vũ khí.
@export var weapon_max_value: float = 20.0:
	set(v):
		weapon_max_value = v
		_apply_gauge_preview_value(_weapon_gauge, weapon_value, weapon_max_value)
## Hiện hay ẩn nhãn số trên thanh tài nguyên vũ khí.
@export var weapon_show_value: bool = true:
	set(v):
		weapon_show_value = v
		_apply_gauge_show_value(_weapon_gauge, weapon_show_value)
## Tô sáng thanh tài nguyên vũ khí khi đầy.
@export var weapon_highlight_full: bool = true:
	set(v):
		weapon_highlight_full = v
		_apply_gauge_highlight_full(_weapon_gauge, weapon_highlight_full)
@export_group("")

## Chiều cao viewport chủ sở hữu đẩy xuống lần gần nhất; setter export giải lại từ số này.
var _viewport_height := 0.0

@onready var _avatar: CircularFrameWidget = %Avatar
@onready var _column: VBoxContainer = %GaugeColumn
@onready var _health_bar: GaugeWidget = _resolve_health_bar()
@onready var _ultimate_meter: GaugeWidget = %UltimateMeter
@onready var _weapon_gauge: GaugeWidget = %WeaponGauge
## Khung vàng 3 lát quanh thanh HP (+ vạch Nộ dính dưới) và thanh Nội tại; thiếu node thì bỏ qua
@onready var _health_frame: ThreeSliceFrame = get_node_or_null("HealthFrame") as ThreeSliceFrame
@onready var _weapon_frame: ThreeSliceFrame = get_node_or_null("WeaponFrame") as ThreeSliceFrame

## Ba gauge lộ ra cho GameHud đẩy giá trị (set_value đi qua đây, không đụng node nội bộ).
var health_bar: GaugeWidget:
	get:
		return _health_bar

var ultimate_meter: GaugeWidget:
	get:
		return _ultimate_meter

var weapon_gauge: GaugeWidget:
	get:
		return _weapon_gauge


## Chỉ trong editor: seed chiều cao canvas cơ sở cho preview khi mở scene đứng riêng.
## Runtime KHÔNG giải layout trong _ready — GameHud đẩy apply_viewport_height.
func _ready() -> void:
	_apply_avatar()
	_apply_health_gauge()
	_apply_ultimate_gauge()
	_apply_weapon_gauge()
	if Engine.is_editor_hint():
		apply_viewport_height(float(ProjectSettings.get_setting(VIEWPORT_HEIGHT_SETTING)))


## Giải tỷ lệ ra canvas units rồi dựng hình học: avatar + cột ba thanh giấu đầu giật cấp.
## Làm tròn tới đơn vị canvas nguyên để VBoxContainer không làm tròn trần lệch 1 px và giữ
## khớp tuyệt đối với số preview authored ở 648p (không sinh diff khi mở/lưu trong editor).
func apply_viewport_height(h: float) -> void:
	_viewport_height = h
	var d := roundf(avatar_diameter_ratio * h)
	var tuck := d * 0.5
	var col_top := roundf(column_top_offset_ratio * h)
	var spacing := roundi(gauge_spacing_ratio * h)
	var corner_r := roundf(right_corner_radius_ratio * h)
	var hw := roundf(health_width_ratio * h)
	var hh := roundf(health_height_ratio * h)
	var uw := roundf(ultimate_width_ratio * h)
	var uh := roundf(ultimate_height_ratio * h)
	var ww := roundf(weapon_width_ratio * h)
	var wh := roundf(weapon_height_ratio * h)
	var col_w := maxf(hw, maxf(uw, ww))
	# Có khung vàng: khe giữa (HP + Nộ) và thanh Nội tại phải đủ chỗ cho viền dưới khung trên + viền trên khung dưới
	if _health_frame != null and _weapon_frame != null and _health_frame.texture != null and _weapon_frame.texture != null:
		var ts1 := _health_frame.tex_size()
		var s1 := (hh + uh) / maxf(_health_frame.aperture.size.y, 1.0)
		var s2 := wh / maxf(_weapon_frame.aperture.size.y, 1.0)
		var rail_below := (ts1.y * frame_rail_bottom_ratio - _health_frame.aperture.end.y) * s1
		var rail_above := (_weapon_frame.aperture.position.y - ts1.y * frame_rail_top_ratio) * s2
		spacing = maxi(spacing, ceili(rail_below + rail_above + frame_gap_extra * h / 648.0))
	# Vạch Nộ dính liền dưới thanh HP (không khoảng cách); khoảng cách thường chỉ còn giữa Nộ và thanh vũ khí
	var col_h := hh + uh + wh + float(spacing)
	_avatar.diameter = d
	_apply_avatar()
	_avatar.position = Vector2.ZERO
	_avatar.size = Vector2.ONE * d
	_column.add_theme_constant_override("separation", 0)
	var gap := _column.get_node_or_null("UltimateGap") as Control
	if gap != null:
		gap.custom_minimum_size = Vector2(1.0, float(spacing))
	_column.position = Vector2(tuck, col_top)
	_column.size = Vector2(col_w, col_h)
	_apply_gauge_layout(_health_bar, Vector2(hw, hh), tuck, corner_r)
	_apply_gauge_layout(_ultimate_meter, Vector2(uw, uh), tuck, corner_r)
	_apply_gauge_layout(_weapon_gauge, Vector2(ww, wh), tuck, corner_r)
	var bottom := col_top + col_h
	var right := tuck + col_w
	# khung ôm phần thanh lộ ra: bắt đầu ngay sát vòng avatar (mũi nhọn trái nằm dưới vòng)
	var fx := frame_start_ratio * d
	if _health_frame != null and _health_frame.texture != null:
		_health_frame.fit_aperture(Rect2(tuck + fx, col_top, hw - fx, hh + uh))
		right = maxf(right, _health_frame.position.x + _health_frame.size.x)
	if _weapon_frame != null and _weapon_frame.texture != null:
		var wy := col_top + hh + uh + float(spacing)
		var s2 := _weapon_frame.fit_aperture(Rect2(tuck + fx, wy, ww - fx, wh))
		bottom = maxf(bottom, wy + wh + _weapon_frame.overhang_bottom(s2))
		right = maxf(right, _weapon_frame.position.x + _weapon_frame.size.x)
	size = Vector2(right, maxf(d, bottom))


## Đặt cỡ, độ giấu đầu và góc bo phải cho từng thanh; giữ SIZE_SHRINK_BEGIN để VBox không kéo bằng nhau.
func _apply_gauge_layout(gauge: GaugeWidget, gauge_size: Vector2, tuck: float, corner_r: float) -> void:
	if gauge == null:
		return # đường dẫn gauge bị xóa: bỏ qua, không nổ inspector
	gauge.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	gauge.custom_minimum_size = gauge_size
	gauge.size = gauge_size
	gauge.leading_inset = tuck
	gauge.right_corner_radius = corner_r


## Giải gauge sức khỏe từ health_bar_path do scene gán; null khi đường dẫn trống. Trong editor
## dùng get_node_or_null để đường dẫn sai không nổ inspector; runtime dùng get_node để cấu hình
## sai vẫn báo lỗi rõ thay vì âm thầm mất gauge.
func _resolve_health_bar() -> GaugeWidget:
	if health_bar_path.is_empty():
		return null
	if Engine.is_editor_hint():
		return get_node_or_null(health_bar_path) as GaugeWidget
	return get_node(health_bar_path) as GaugeWidget


## Nạp lại hình học từ chiều cao đã lưu (setter export gọi). Chưa có chiều cao hoặc chưa vào
## tree thì không làm gì: runtime chờ GameHud đẩy apply_viewport_height.
func _reapply_layout() -> void:
	if not is_node_ready() or _viewport_height <= 0.0:
		return
	apply_viewport_height(_viewport_height)


## Đẩy ảnh, màu nền và caption xuống CircularFrameWidget Avatar.
## Bố cục cảm ứng (điện thoại): avatar cắt tròn bằng shader thay cho clip_children (đắt trên GPU điện thoại)
func set_touch_layout(on: bool) -> void:
	if _avatar != null:
		_avatar.shader_mask = on


func _apply_avatar() -> void:
	if not is_node_ready() or _avatar == null:
		return
	_avatar.texture = avatar_texture
	_avatar.fallback_color = avatar_color
	_avatar.caption = avatar_caption


func _apply_health_gauge() -> void:
	_apply_gauge_show_value(_health_bar, health_show_value)
	_apply_gauge_highlight_full(_health_bar, health_highlight_full)
	_apply_gauge_preview_value(_health_bar, health_value, health_max_value)


func _apply_ultimate_gauge() -> void:
	_apply_gauge_show_value(_ultimate_meter, ultimate_show_value)
	_apply_gauge_highlight_full(_ultimate_meter, ultimate_highlight_full)
	_apply_gauge_preview_value(_ultimate_meter, ultimate_value, ultimate_max_value)


func _apply_weapon_gauge() -> void:
	_apply_gauge_show_value(_weapon_gauge, weapon_show_value)
	_apply_gauge_highlight_full(_weapon_gauge, weapon_highlight_full)
	_apply_gauge_preview_value(_weapon_gauge, weapon_value, weapon_max_value)


## Đẩy riêng giá trị xem trước xuống một GaugeWidget qua set_preview_value (ADR 0008).
func _apply_gauge_preview_value(gauge: GaugeWidget, val: float, max_val: float) -> void:
	if not is_node_ready() or gauge == null:
		return
	gauge.set_preview_value(val, max_val)


## Đẩy riêng cờ hiện số xuống một GaugeWidget mà không cắt tween mất máu đang chạy.
func _apply_gauge_show_value(gauge: GaugeWidget, show_val: bool) -> void:
	if not is_node_ready() or gauge == null:
		return
	gauge.show_value = show_val


## Đẩy riêng cờ tô sáng khi đầy xuống một GaugeWidget mà không ghi đè giá trị runtime.
func _apply_gauge_highlight_full(gauge: GaugeWidget, hl_full: bool) -> void:
	if not is_node_ready() or gauge == null:
		return
	gauge.highlight_full = hl_full
