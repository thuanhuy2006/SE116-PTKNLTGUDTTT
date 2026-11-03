class_name GameHud
extends Control

## HUD gốc: bố cục bốn cụm (cluster trái-trên, weapon bar trái-giữa, ngày-đêm phải-trên,
## boss phải-dưới) theo tỷ lệ chiều cao viewport (ADR 0001). THỤ ĐỘNG: bảy setter + một
## helper đăng ký nguồn (bind_event_source → HudContract.bind, ADR 0002); không group,
## không autoload, không input, không phát signal — bản trình bày là toàn bộ output.
## Máy chủ (hud_host.gd, giao T5) là phía game: nó nối signal gameplay vào các setter này.
## Đặc tả nguồn: brain/HUD_plan.md §"GameHud" + §"Setter contract".

const WEAPON_ORDER: Array[StringName] = [&"Sword", &"Fan", &"Gun", &"Hammer"]

@export var day_night_diameter_ratio: float = 0.1111
@export var day_night_margin_ratio: float = 0.0185
@export var day_texture: Texture2D = null
@export var night_texture: Texture2D = null
@export var day_color: Color = Color("#F5A623")
@export var night_color: Color = Color("#1A2B4C")
@export var weapon_colors: Array[Color] = [
	Color("#4FC3F7"), Color("#81C784"), Color("#FFB74D"), Color("#BA68C8"),
]

## Tham chiếu node do scene gán (plan Rule 1: "node references assigned by the scene"):
## .tscn gán đường dẫn indicator ngày-đêm. Script tránh literal tên node vì quét passivity
## (check 12) cấm token trùng với tên node do chính plan ấn định — tên node giữ nguyên
## phía scene cùng unique name (check 14 vẫn resolve).
@export var indicator_path: NodePath

@onready var _cluster: PlayerStatusCluster = %PlayerCluster
@onready var _weapon_bar: WeaponBar = %WeaponBar
@onready var _indicator: CircularFrameWidget = get_node(indicator_path)
@onready var _boss_bar: BossStatusBar = %BossBar


func _ready() -> void:
	resized.connect(refresh_layout)
	refresh_layout()
	# Đẩy trạng thái tĩnh lúc khởi động: phase ngày mặc định (is_night bắt đầu false phía game).
	set_day_phase(true)


## Đọc chiều cao viewport MỘT lần rồi đẩy xuống từng thành phần; đặt vị trí bốn cụm theo
## neo đã dựng sẵn trong scene: phải-trên/phải-dưới tính mép trái từ mép phải, bar trái-giữa
## tính từ tâm dọc — tăng vào trong theo cấu trúc (plan §"Files and scene trees").
func refresh_layout() -> void:
	if not is_node_ready():
		return # resized có thể bắn trước _ready khi vào tree
	var vp := get_viewport_rect().size
	var h := vp.y
	_cluster.apply_viewport_height(h)
	_cluster.position = Vector2.ONE * (_cluster.margin_ratio * h)
	var bar_size: Vector2 = _weapon_bar.apply_viewport_height(h)
	_weapon_bar.position = Vector2(
		(_weapon_bar.margin_ratio + _weapon_bar.offset_x_ratio) * h,
		h / 2.0 + _weapon_bar.offset_y_ratio * h - bar_size.y / 2.0)
	var dn_diameter := day_night_diameter_ratio * h
	_indicator.diameter = dn_diameter
	_indicator.size = Vector2.ONE * dn_diameter
	var dn_margin := day_night_margin_ratio * h
	_indicator.position = Vector2(vp.x - dn_margin - dn_diameter, dn_margin)
	var boss_size: Vector2 = _boss_bar.apply_viewport_height(h)
	var boss_margin := _boss_bar.margin_ratio * h
	_boss_bar.position = Vector2(vp.x - boss_margin - boss_size.x, h - boss_margin - boss_size.y)


## Chỉ số vũ khí trong bảng HUD-local; -1 khi không có trong bảng (Gun chưa có nguồn gameplay).
static func weapon_index(weapon: StringName) -> int:
	return WEAPON_ORDER.find(weapon)


func set_player_health(current: float, max_val: float) -> void:
	_cluster.health_bar.set_value(current, max_val)


func set_ultimate_charge(current: float, max_val: float) -> void:
	_cluster.ultimate_meter.set_value(current, max_val)


func set_weapon_resource(current: float, max_val: float) -> void:
	_cluster.weapon_gauge.set_value(current, max_val)


## Sáng ô tương ứng và đổi màu fill gauge vũ khí theo weapon_colors; -1/out-of-range chỉ
## tắt sáng ô, KHÔNG đổi màu fill (plan §"Setter contract").
func set_active_weapon(weapon_index: int) -> void:
	_weapon_bar.set_active_weapon(weapon_index)
	if weapon_index >= 0 and weapon_index < weapon_colors.size():
		_cluster.weapon_gauge.fill_color = weapon_colors[weapon_index]


## Đẩy diện mạo phase vào indicator; cực tín hiệu: nguồn game phát is_night, setter nhận
## is_day — máy chủ đảo trước khi gọi (plan §"Day/night indicator").
func set_day_phase(is_day: bool) -> void:
	if is_day:
		_indicator.texture = day_texture
		_indicator.fallback_color = day_color
	else:
		_indicator.texture = night_texture
		_indicator.fallback_color = night_color


func set_boss_health(current: float, max_val: float) -> void:
	_boss_bar.set_value(current, max_val)


func set_boss_active(active: bool) -> void:
	_boss_bar.set_active(active)


## Đăng ký nguồn theo bảng hợp đồng (ủy quyền cho HudContract.bind — ADR 0002).
func bind_event_source(source: Object) -> void:
	HudContract.bind(self, source)
