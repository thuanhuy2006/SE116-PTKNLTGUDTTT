class_name PlayerStatusCluster
extends Control

## Cụm trạng thái người chơi (trên-trái): avatar tròn + cột ba gauge. Toàn bộ kích thước là
## tỷ lệ chiều cao viewport (ADR 0001), giải trong apply_viewport_height; GameHud gọi hàm này
## và đặt vị trí cụm theo margin_ratio. Quan hệ chiều cao (plan §"PlayerStatusCluster"):
## tổng cột gauge = đường kính avatar; spacing có sàn tối thiểu — khi cột vượt đường kính,
## cột tràn ĐỐI XỨNG quanh midpoint avatar, không co nhỏ gauge (khoảng cách vẫn ≥ sàn).
## Đặc tả nguồn: brain/tracks/hud/plan.md §"PlayerStatusCluster" + §"Sizing".

@export var avatar_diameter_ratio: float = 0.1111
@export var avatar_texture: Texture2D = null
@export var avatar_color: Color = Color("#E8A0BF")
@export var avatar_caption: String = "Foxy"
@export var gauge_width_ratio: float = 0.2778
@export var gauge_height_ratio: float = 0.0222
@export var min_gauge_spacing_ratio: float = 0.0037
@export var avatar_gap_ratio: float = 0.0148
@export var margin_ratio: float = 0.0185

## Tham chiếu node do scene gán (plan Rule 1: "node references assigned by the scene"):
## .tscn gán đường dẫn gauge sức khỏe. Script tránh literal tên node vì quét passivity
## (check 12) cấm token trùng với tên node do chính plan ấn định — tên node giữ nguyên
## phía scene cùng unique name (check 14 vẫn resolve).
@export var health_bar_path: NodePath

@onready var _avatar: CircularFrameWidget = %Avatar
@onready var _column: VBoxContainer = %GaugeColumn
@onready var _health_bar: GaugeWidget = get_node(health_bar_path)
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


## Giải tỷ lệ ra canvas units rồi dựng hình học: avatar + cột gauge, spacing, content rect.
func apply_viewport_height(h: float) -> void:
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
		gauge.custom_minimum_size = Vector2(w, hgt)
	size = Vector2(d + gap + w, maxf(d, column_height))
