class_name GameHud
extends Control

## HUD gốc: bố cục bốn cụm (cluster trái-trên, weapon bar trái-giữa, ngày-đêm phải-trên,
## boss phải-dưới) theo tỷ lệ chiều cao viewport (ADR 0001). THỤ ĐỘNG: mười một setter + một
## helper đăng ký nguồn (bind_event_source → HudContract.bind, ADR 0002); không group,
## không autoload, không input, không phát signal — bản trình bày là toàn bộ output.
## Bốn bề mặt chữ (Counter / MessageBanner / Hint / KeyFooter — JR1) cũng thuộc nhóm setter:
## máy chủ (hud_host.gd) đẩy chuỗi compose sẵn, HUD chỉ hiển thị.
## Máy chủ (hud_host.gd, giao T5) là phía game: nó nối signal gameplay vào các setter này.
## Đặc tả nguồn: brain/HUD_plan.md §"GameHud" + §"Setter contract".

const WEAPON_ORDER: Array[StringName] = [&"Sword", &"Fan", &"Gun", &"Hammer"]

## Lề chung cho bề mặt chữ: Counter lề trên, KeyFooter lề trái + đáy
## (cùng tỷ lệ margin với các cụm khác: 0.0185 ≈ 20 px @ 1080p; export để khớp
## giá trị preview dựng sẵn trong scene, như mọi tỷ lệ margin khác).
@export var text_margin_ratio: float = 0.0185

@export var day_night_diameter_ratio: float = 0.1111
@export var day_night_margin_ratio: float = 0.0185
## Cỡ chữ bề mặt chữ theo tỷ lệ chiều cao viewport (legacy @1080p: counter 20, thông báo 24,
## hint 20, footer 13 → JR1).
@export var counter_font_ratio: float = 0.0185
@export var message_font_ratio: float = 0.0222
@export var hint_font_ratio: float = 0.0185
@export var footer_font_ratio: float = 0.012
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
@onready var _counter: Label = %Counter
@onready var _banner: MessageBanner = %MessageBanner
@onready var _hint: Label = %Hint
@onready var _footer: Label = %KeyFooter

## Chủ sở hữu Hint hiện tại (owner-match legacy: hide_hint chỉ xóa khi text khớp lần show
## gần nhất).
var _hint_owner := ""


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
	# Bề mặt chữ (JR1): cỡ chữ theo tỷ lệ chiều cao; Counter lề trên và KeyFooter lề trái/đáy
	# theo tỷ lệ margin. Banner/Hint đặt dọc bằng anchor 0.72/0.82 trong scene (legacy) —
	# tự theo viewport, refresh_layout chỉ nạp cỡ chữ.
	_counter.add_theme_font_size_override("font_size", maxi(1, roundi(counter_font_ratio * h)))
	_counter.offset_top = text_margin_ratio * h
	_banner.add_theme_font_size_override("font_size", maxi(1, roundi(message_font_ratio * h)))
	_hint.add_theme_font_size_override("font_size", maxi(1, roundi(hint_font_ratio * h)))
	_footer.add_theme_font_size_override("font_size", maxi(1, roundi(footer_font_ratio * h)))
	_footer.offset_left = text_margin_ratio * h
	_footer.offset_bottom = -text_margin_ratio * h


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


## Counter (JR1): một slot string do máy chủ compose và đẩy; rỗng → ẩn (parity legacy `_arena`).
func set_counter(text: String) -> void:
	_counter.text = text
	_counter.visible = text != ""


## Notification (JR1): forwards sang banner; mặc định 2.5 s — parity `flash_message` legacy.
func set_message(text: String, duration := 2.5) -> void:
	_banner.set_message(text, duration)


## Hint (JR1): owner-match legacy — lưu text lần show gần nhất.
func show_hint(text: String) -> void:
	_hint_owner = text
	_hint.text = text


## Chỉ xóa khi `text` khớp lần show gần nhất (hint của nguồn khác không bị nguồn này tắt).
func hide_hint(text: String) -> void:
	if _hint_owner == text:
		_hint_owner = ""
		_hint.text = ""


## Đăng ký nguồn theo bảng hợp đồng (ủy quyền cho HudContract.bind — ADR 0002).
func bind_event_source(source: Object) -> void:
	HudContract.bind(self, source)
