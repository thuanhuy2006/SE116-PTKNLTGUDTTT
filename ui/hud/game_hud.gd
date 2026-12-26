@tool
class_name GameHud
extends Control

## HUD gốc: bố cục bốn cụm (cluster trái-trên cáo ngang 8 tinh thể, weapon bar trái-giữa,
## ngày-đêm phải-trên, boss giữa-dưới theo ADR 0009; các cụm cạnh giữ tỷ lệ chiều cao viewport).
## THỤ ĐỘNG: setter công khai + helper đăng ký nguồn (bind_event_source -> HudContract.bind, ADR 0002);
## không group, không autoload, không nhận phím. Bản thân GameHud không phát signal — nó nghe
## `layout_changed` của ba composite để giải lại bố cục (ADR 0004 Rule 1).
## Dòng đếm hổ phách cố định trên HUD đã gỡ bỏ; số lượng nguyên liệu xem trong túi đồ và thẻ nhặt tạm thời.

const WEAPON_ORDER: Array[StringName] = [&"Sword", &"Fan", &"Gun", &"Hammer"]

## Lề trên cho Counter (0.0185 ≈ 11.988 px @ 648p).
const TEXT_MARGIN_RATIO := 0.0185

@export var day_night_diameter_ratio: float = 0.148148:
	set(v):
		day_night_diameter_ratio = v
		refresh_layout()
@export var day_night_margin_ratio: float = 0.038580:
	set(v):
		day_night_margin_ratio = v
		refresh_layout()
## Cỡ chữ bề mặt chữ theo tỷ lệ chiều cao viewport.
@export var counter_font_ratio: float = 0.0185:
	set(v):
		counter_font_ratio = v
		refresh_layout()
@export var message_font_ratio: float = 0.0293:
	set(v):
		message_font_ratio = v
		refresh_layout()
@export var hint_font_ratio: float = 0.0185:
	set(v):
		hint_font_ratio = v
		refresh_layout()
## Cỡ chữ vùng đọc khu ngày-đêm theo tỷ lệ chiều cao viewport.
@export var zone_readout_font_ratio: float = 0.0204:
	set(v):
		zone_readout_font_ratio = v
		refresh_layout()
@export var day_texture: Texture2D = null:
	set(v):
		day_texture = v
		_apply_day_phase()
@export var night_texture: Texture2D = null:
	set(v):
		night_texture = v
		_apply_day_phase()
@export var day_color: Color = Color("#F5A623"):
	set(v):
		day_color = v
		_apply_day_phase()
@export var night_color: Color = Color("#1A2B4C"):
	set(v):
		night_color = v
		_apply_day_phase()
@export var weapon_colors: Array[Color] = [
	Color("#58ACF0"), Color("#81C784"), Color("#FFB74D"), Color("#BA68C8"),
]:
	set(v):
		weapon_colors = v
		_apply_active_weapon_color()
@export var weapon_full_colors: Array[Color] = [
	Color("#73B8F0"), Color("#A5D6A7"), Color("#FFD180"), Color("#CE93D8"),
]:
	set(v):
		weapon_full_colors = v
		_apply_active_weapon_color()

## Tham chiếu node chỉ báo do scene gán.
@export var indicator_path: NodePath:
	set(v):
		indicator_path = v
		_indicator = _resolve_indicator()
		_apply_day_phase()

## Kích thước viewport mới nhất GameHud đọc (chỉ GameHud đọc viewport theo ADR 0009).
var layout_viewport_size: Vector2 = Vector2(1152.0, 648.0)

@onready var _cluster: PlayerStatusCluster = %PlayerCluster
@onready var _weapon_bar: WeaponBar = %WeaponBar
@onready var _boss_bar: BossStatusBar = %BossBar
@onready var _counter: Label = %Counter
@onready var _banner: MessageBanner = %MessageBanner
@onready var _hint: Label = %Hint
@onready var _zone_readout: Label = %ZoneReadout

var _indicator: CircularFrameWidget
var _is_day := true
var _active_weapon_index := -1
var _hint_owner := ""
var _touch_layout := false
const TOUCH_BOSS_SCALE := Vector2(0.5, 0.72)
const TOUCH_ZONE_TOP_RATIO := 0.118


func _ready() -> void:
	_indicator = _resolve_indicator()
	resized.connect(refresh_layout)
	_connect_composite_layout_signals()
	refresh_layout()
	_apply_day_phase(false)
	if _touch_layout:
		set_touch_layout(true)


func _connect_composite_layout_signals() -> void:
	_cluster.layout_changed.connect(refresh_layout)
	_weapon_bar.layout_changed.connect(refresh_layout)
	_boss_bar.layout_changed.connect(refresh_layout)


## Đọc kích thước viewport MỘT lần rồi đẩy xuống từng thành phần con.
func refresh_layout() -> void:
	if not is_node_ready():
		return
	var vp: Vector2
	if Engine.is_editor_hint():
		vp = size
	else:
		vp = get_viewport_rect().size
	layout_viewport_size = vp
	var h := vp.y
	_cluster.apply_viewport_height(h)
	_cluster.position = Vector2.ONE * roundf(_cluster.margin_ratio * h)
	var bar_size: Vector2 = _weapon_bar.apply_viewport_height(h)
	_weapon_bar.position = Vector2(
		(_weapon_bar.margin_ratio + _weapon_bar.offset_x_ratio) * h,
		h / 2.0 + _weapon_bar.offset_y_ratio * h - bar_size.y / 2.0)
	if _indicator != null:
		var dn_diameter := roundf(day_night_diameter_ratio * h)
		_indicator.diameter = dn_diameter
		_indicator.size = Vector2.ONE * dn_diameter
		var dn_margin := roundf(day_night_margin_ratio * h)
		_indicator.position = Vector2(vp.x - dn_margin - dn_diameter, dn_margin)
	var boss_margin := _boss_bar.margin_ratio * h
	if _touch_layout:
		var bs: Vector2 = _boss_bar.apply_viewport_size(vp * TOUCH_BOSS_SCALE)
		var bx := (vp.x - bs.x) * 0.5
		var by := boss_margin
		if bx < _cluster.position.x + _cluster.size.x + boss_margin:
			by = _cluster.position.y + _cluster.size.y + boss_margin
		_boss_bar.position = Vector2(bx, by)
	else:
		var boss_size: Vector2 = _boss_bar.apply_viewport_size(vp)
		_boss_bar.position = Vector2((vp.x - boss_size.x) * 0.5, h - boss_margin - boss_size.y)
	_counter.add_theme_font_size_override("font_size", maxi(1, roundi(counter_font_ratio * h)))
	_counter.offset_top = TEXT_MARGIN_RATIO * h
	_banner.add_theme_font_size_override("font_size", maxi(1, roundi(message_font_ratio * h)))
	_hint.add_theme_font_size_override("font_size", maxi(1, roundi(hint_font_ratio * h)))
	_zone_readout.add_theme_font_size_override("font_size", maxi(1, roundi(zone_readout_font_ratio * h)))
	_zone_readout.offset_top = roundf((day_night_margin_ratio + day_night_diameter_ratio) * h)
	if _touch_layout:
		_zone_readout.offset_top = roundf(TOUCH_ZONE_TOP_RATIO * h)
	_zone_readout.offset_right = -roundf(day_night_margin_ratio * h)


func set_touch_layout(on: bool) -> void:
	_touch_layout = on
	if not is_node_ready():
		return
	_weapon_bar.visible = not on
	if _indicator != null:
		_indicator.visible = not on
	_cluster.set_touch_layout(on)
	refresh_layout()


func is_touch_layout() -> bool:
	return _touch_layout


static func weapon_index(weapon: StringName) -> int:
	return WEAPON_ORDER.find(weapon)


func set_player_health(current: float, max_val: float) -> void:
	_cluster.set_hp(current, max_val)


func set_ultimate_charge(current: float, max_val: float) -> void:
	_cluster.set_ultimate(current, max_val)


func set_weapon_resource(current: float, max_val: float) -> void:
	_cluster.set_weapon_resource(current, max_val)


func flash_player_heal() -> void:
	_cluster.flash_heal()


func get_hp_trough_global_rect() -> Rect2:
	return _cluster.get_hp_trough_global_rect()


func set_weapon_locks(locks: Array) -> void:
	_weapon_bar.set_locked_weapons(locks)


func set_active_weapon(weapon_index: int) -> void:
	_active_weapon_index = weapon_index
	_weapon_bar.set_active_weapon(weapon_index)
	_apply_active_weapon_color()


func _apply_active_weapon_color() -> void:
	if not is_node_ready():
		return
	if _active_weapon_index >= 0 and _active_weapon_index < weapon_colors.size():
		var base_color := weapon_colors[_active_weapon_index]
		var full_color := (
			weapon_full_colors[_active_weapon_index]
			if _active_weapon_index < weapon_full_colors.size()
			else base_color.lightened(0.2)
		)
		_cluster.set_weapon_color(base_color, full_color)


func set_day_phase(is_day: bool, animate: bool = true) -> void:
	var changed := is_day != _is_day
	_is_day = is_day
	_apply_day_phase(animate and changed)


func _apply_day_phase(animate: bool = false) -> void:
	if _indicator == null:
		return
	_indicator.fallback_color = day_color if _is_day else night_color
	_indicator.set_dial_textures(day_texture, night_texture)
	_indicator.set_dial_index(0 if _is_day else 1, animate)


func _resolve_indicator() -> CircularFrameWidget:
	if indicator_path.is_empty() or not is_node_ready():
		return null
	if Engine.is_editor_hint():
		return get_node_or_null(indicator_path) as CircularFrameWidget
	return get_node(indicator_path) as CircularFrameWidget


func set_boss_health(current: float, max_val: float) -> void:
	_boss_bar.set_value(current, max_val)


func set_boss_active(active: bool) -> void:
	_boss_bar.set_active(active)


func set_counter(text: String) -> void:
	_counter.text = text
	_counter.visible = text != ""


func set_zone_readout(text: String) -> void:
	_zone_readout.text = text
	_zone_readout.visible = text != ""


func set_message(text: String, duration := 2.5) -> void:
	_banner.set_message(text, duration)


func show_hint(text: String) -> void:
	_hint_owner = text
	_hint.text = text


func hide_hint(text: String) -> void:
	if _hint_owner == text:
		_hint_owner = ""
		_hint.text = ""


func bind_event_source(source: Object) -> void:
	HudContract.bind(self, source)


func set_boss_shield(on: bool) -> void:
	_boss_bar.set_shield(on)


func set_boss_title(title: String) -> void:
	_boss_bar.set_title(title)


func set_boss_stages(current_stage: int, stage_count: int) -> void:
	_boss_bar.set_stages(current_stage, stage_count)
