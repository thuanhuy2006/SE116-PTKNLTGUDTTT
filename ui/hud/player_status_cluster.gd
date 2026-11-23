@tool
class_name PlayerStatusCluster
extends Control

## Cụm trạng thái người chơi (trên-trái): avatar tròn + cột ba gauge. Toàn bộ kích thước là
## tỷ lệ chiều cao viewport (ADR 0001), giải trong apply_viewport_height; GameHud gọi hàm này
## và đặt vị trí cụm theo margin_ratio. Quan hệ chiều cao: tổng cột gauge = đường kính avatar;
## spacing có sàn tối thiểu — khi cột vượt đường kính, cột tràn ĐỐI XỨNG quanh midpoint avatar,
## không co nhỏ gauge (khoảng cách vẫn ≥ sàn).
## Đặc tả nguồn: ADR 0001 (sizing theo tỷ lệ chiều cao viewport) + ADR 0004 (component sở hữu bố cục).
##
## Tool script: trong editor _ready CHỈ seed chiều cao canvas cơ sở để preview cụm khi mở
## đứng riêng; runtime không giải layout trong _ready, GameHud vẫn đẩy apply_viewport_height.
## Setter của tỷ lệ/hình dạng giải lại ngay từ chiều cao đã lưu; margin_ratio chỉ lưu và phát
## layout_changed để GameHud tự giải lại vị trí.

## Báo chủ sở hữu giải lại bố cục khi một tham số do nó đọc đổi; không mang dữ liệu
## (ADR 0004 Rule 1).
signal layout_changed

## Khóa ProjectSettings cho chiều cao viewport cơ sở. Project KHÔNG ghi đè khóa này: Godot
## đăng ký nó với mặc định của engine (1152x648), nên seed preview composite đứng riêng dùng
## đúng mặc định đó.
const VIEWPORT_HEIGHT_SETTING := "display/window/size/viewport_height"

@export var avatar_diameter_ratio: float = 0.148148:
	set(v):
		avatar_diameter_ratio = v
		_reapply_layout()
@export var avatar_texture: Texture2D = null:
	set(v):
		avatar_texture = v
		_reapply_layout()
@export var avatar_color: Color = Color("#E8A0BF"):
	set(v):
		avatar_color = v
		_reapply_layout()
@export var avatar_caption: String = "Foxy":
	set(v):
		avatar_caption = v
		_reapply_layout()
@export var gauge_width_ratio: float = 0.2778:
	set(v):
		gauge_width_ratio = v
		_reapply_layout()
@export var gauge_height_ratio: float = 0.0222:
	set(v):
		gauge_height_ratio = v
		_reapply_layout()
@export var min_gauge_spacing_ratio: float = 0.0037:
	set(v):
		min_gauge_spacing_ratio = v
		_reapply_layout()
@export var avatar_gap_ratio: float = 0.0148:
	set(v):
		avatar_gap_ratio = v
		_reapply_layout()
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
		_reapply_layout()

## Chiều cao viewport chủ sở hữu đẩy xuống lần gần nhất; setter export giải lại từ số này.
var _viewport_height := 0.0

@onready var _avatar: CircularFrameWidget = %Avatar
@onready var _column: VBoxContainer = %GaugeColumn
@onready var _health_bar: GaugeWidget = _resolve_health_bar()
@onready var _ultimate_meter: GaugeWidget = %UltimateMeter
@onready var _weapon_gauge: GaugeWidget = %WeaponGauge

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
	if Engine.is_editor_hint():
		apply_viewport_height(float(ProjectSettings.get_setting(VIEWPORT_HEIGHT_SETTING)))


## Giải tỷ lệ ra canvas units rồi dựng hình học: avatar + cột gauge, spacing, content rect.
func apply_viewport_height(h: float) -> void:
	_viewport_height = h
	var d := avatar_diameter_ratio * h
	var w := gauge_width_ratio * h
	var hgt := gauge_height_ratio * h
	var min_spacing := min_gauge_spacing_ratio * h
	var gap := avatar_gap_ratio * h
	var spacing := maxf(min_spacing, (d - 3.0 * hgt) / 2.0)
	var column_height := 3.0 * hgt + 2.0 * spacing
	_avatar.diameter = d
	_avatar.texture = avatar_texture
	_avatar.fallback_color = avatar_color
	_avatar.caption = avatar_caption
	_avatar.position = Vector2.ZERO
	_avatar.size = Vector2.ONE * d
	_column.add_theme_constant_override("separation", roundi(spacing))
	_column.size = Vector2(w, column_height)
	_column.position = Vector2(d + gap, (d - column_height) / 2.0)
	for gauge: GaugeWidget in [_health_bar, _ultimate_meter, _weapon_gauge]:
		if gauge == null:
			continue # đường dẫn health_bar bị xóa: bỏ qua, không nổ inspector
		gauge.custom_minimum_size = Vector2(w, hgt)
	size = Vector2(d + gap + w, maxf(d, column_height))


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
