@tool
class_name GameHud
extends Control

## HUD gốc: bố cục bốn cụm (cluster trái-trên, weapon bar trái-giữa, ngày-đêm phải-trên,
## boss giữa-dưới theo ADR 0009; các cụm cạnh vẫn giữ tỷ lệ chiều cao viewport). THỤ ĐỘNG:
## setter công khai + helper đăng ký nguồn (bind_event_source -> HudContract.bind, ADR 0002);
## không group, không autoload, không nhận phím. Bản thân GameHud không phát signal — nó nghe
## `layout_changed` của ba composite để giải lại bố cục (ADR 0004 Rule 1).
##
## Tool script: trong editor nguồn bố cục là rect của chính root, runtime vẫn dùng
## get_viewport_rect(); setter export giải lại ngay để sửa inspector thấy liền.
## Ba bề mặt chữ giữa/đỉnh (Counter / MessageBanner / Hint) và vùng đọc ngày-đêm / hổ phách
## thuộc nhóm setter: máy chủ (hud_host.gd) đẩy chuỗi compose sẵn, HUD chỉ hiển thị.
## Đặc tả nguồn: ADR 0004 (component sở hữu bố cục; setter công khai là kênh dữ liệu duy nhất)
## và ADR 0009 (sizing theo trục chính có giới hạn biên).

const WEAPON_ORDER: Array[StringName] = [&"Sword", &"Fan", &"Gun", &"Hammer"]

## Lề chung cho Counter (đỉnh) và khoảng cách dọc Amber bên dưới PlayerCluster
## (0.0185 ≈ 11.988 px @ 648p); các cụm dùng export margin_ratio riêng.
const TEXT_MARGIN_RATIO := 0.0185

@export var day_night_diameter_ratio: float = 0.148148:
	set(v):
		day_night_diameter_ratio = v
		refresh_layout()
@export var day_night_margin_ratio: float = 0.038580:
	set(v):
		day_night_margin_ratio = v
		refresh_layout()
## Cỡ chữ bề mặt chữ theo tỷ lệ chiều cao viewport (legacy @1080p: counter 20, thông báo 24,
## hint 20, footer 13 → JR1).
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
## Cỡ chữ counter hổ phách theo tỷ lệ chiều cao viewport
## (legacy @1080p: 17 → parity counter hổ phách legacy).
@export var amber_font_ratio: float = 0.0157:
	set(v):
		amber_font_ratio = v
		refresh_layout()
## Cỡ chữ vùng đọc khu ngày-đêm theo tỷ lệ chiều cao viewport (legacy @1080p: 22).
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

## Tham chiếu node do scene gán (plan Rule 1: "node references assigned by the scene"):
## .tscn gán đường dẫn indicator ngày-đêm. Script tránh literal tên node vì quét passivity
## (check 12) cấm token trùng với tên node do chính plan ấn định — tên node giữ nguyên
## phía scene cùng unique name (check 14 vẫn resolve). Setter giải lại node + diện mạo hiện tại
## để sửa đường dẫn trong inspector thấy ngay.
@export var indicator_path: NodePath:
	set(v):
		indicator_path = v
		_indicator = _resolve_indicator()
		_apply_day_phase()

@onready var _cluster: PlayerStatusCluster = %PlayerCluster
@onready var _weapon_bar: WeaponBar = %WeaponBar
@onready var _boss_bar: BossStatusBar = %BossBar
@onready var _counter: Label = %Counter
@onready var _banner: MessageBanner = %MessageBanner
@onready var _hint: Label = %Hint
## Counter hổ phách: bề mặt chữ thứ năm, authored trong scene dưới cụm trái-trên.
@onready var _amber: Label = %Amber
## Vùng đọc khu ngày-đêm: label thuần scene-authored dưới vòng ngày-đêm.
@onready var _zone_readout: Label = %ZoneReadout

## Indicator do `indicator_path` trỏ tới; giải lại được khi đường dẫn đổi (setter ở trên).
var _indicator: CircularFrameWidget
## Phase ngày-đêm đang hiển thị (true = ngày) — cần nhớ để setter màu/texture và
## indicator_path áp lại đúng diện mạo gần nhất.
var _is_day := true
## Chỉ số vũ khí đang hoạt động (-1 = không có) — setter weapon_colors phát lại màu fill.
var _active_weapon_index := -1

## Chủ sở hữu Hint hiện tại (owner-match legacy: hide_hint chỉ xóa khi text khớp lần show
## gần nhất).
var _hint_owner := ""

## Bố cục bản cảm ứng (`set_touch_layout`): thanh vũ khí trái và vòng ngày-đêm ẩn (nút trên màn hình thay thế),
## thanh máu boss thu nhỏ lên giữa-trên để không đè cụm nút chiến đấu góc dưới.
var _touch_layout := false
## Thanh boss ở bố cục cảm ứng: tỉ lệ bề ngang / chiều cao so với bố cục thường
const TOUCH_BOSS_SCALE := Vector2(0.5, 0.72)
## Vùng đọc khu ngày-đêm ở bố cục cảm ứng: đỉnh theo tỉ lệ chiều cao (dưới nút túi đồ / cài đặt góc phải-trên)
const TOUCH_ZONE_TOP_RATIO := 0.118


func _ready() -> void:
	_indicator = _resolve_indicator()
	resized.connect(refresh_layout)
	_connect_composite_layout_signals()
	refresh_layout()
	# Đẩy trạng thái tĩnh lúc khởi động (snap ngay, không xoay giữa chừng lúc mở màn).
	_apply_day_phase(false)
	if _touch_layout:
		set_touch_layout(true)


## Nối `layout_changed` của ba composite vào refresh_layout (ADR 0004 Rule 1): con báo lên
## bằng signal, cha gọi xuống bằng hàm — không có get_parent() phía con.
func _connect_composite_layout_signals() -> void:
	_cluster.layout_changed.connect(refresh_layout)
	_weapon_bar.layout_changed.connect(refresh_layout)
	_boss_bar.layout_changed.connect(refresh_layout)


## Đọc chiều cao viewport MỘT lần rồi đẩy xuống từng thành phần; đặt vị trí bốn cụm theo
## neo đã dựng sẵn trong scene: phải-trên/phải-dưới tính mép trái từ mép phải, bar trái-giữa
## tính từ tâm dọc — tăng vào trong theo cấu trúc.
func refresh_layout() -> void:
	if not is_node_ready():
		return # resized có thể bắn trước _ready khi vào tree
	var vp: Vector2
	if Engine.is_editor_hint():
		vp = size # trong editor get_viewport_rect() là SubViewport của editor
	else:
		vp = get_viewport_rect().size
	var h := vp.y
	_cluster.apply_viewport_height(h)
	_cluster.position = Vector2.ONE * (_cluster.margin_ratio * h)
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
		# màn hẹp: thanh boss chạm cụm máu trái-trên → xuống dưới cụm
		if bx < _cluster.position.x + _cluster.size.x + boss_margin:
			by = _cluster.position.y + _cluster.size.y + boss_margin
		_boss_bar.position = Vector2(bx, by)
	else:
		var boss_size: Vector2 = _boss_bar.apply_viewport_size(vp)
		_boss_bar.position = Vector2((vp.x - boss_size.x) * 0.5, h - boss_margin - boss_size.y)
	# Bề mặt chữ: cỡ chữ theo tỷ lệ chiều cao; Counter lề trên theo tỷ lệ margin.
	# Banner/Hint đặt dọc bằng anchor 0.72/0.82 trong scene — tự theo viewport, refresh_layout
	# chỉ nạp cỡ chữ.
	_counter.add_theme_font_size_override("font_size", maxi(1, roundi(counter_font_ratio * h)))
	_counter.offset_top = TEXT_MARGIN_RATIO * h
	_banner.add_theme_font_size_override("font_size", maxi(1, roundi(message_font_ratio * h)))
	_hint.add_theme_font_size_override("font_size", maxi(1, roundi(hint_font_ratio * h)))
	# Counter hổ phách: cỡ chữ theo tỷ lệ; thẳng hàng mép trái cụm PlayerCluster và giữ
	# khoảng cách dọc TEXT_MARGIN_RATIO dưới đáy cụm.
	_amber.add_theme_font_size_override("font_size", maxi(1, roundi(amber_font_ratio * h)))
	_amber.offset_left = _cluster.margin_ratio * h
	_amber.offset_top = _cluster.position.y + _cluster.size.y + TEXT_MARGIN_RATIO * h
	# Vùng đọc khu ngày-đêm: cỡ chữ theo tỷ lệ chiều cao; neo dưới vòng ngày-đêm —
	# đỉnh = lề + đường kính indicator, mép phải = lề indicator. Scene author cùng số ở canvas
	# cơ sở nên một lần lưu editor không sinh diff (ADR 0004).
	_zone_readout.add_theme_font_size_override("font_size", maxi(1, roundi(zone_readout_font_ratio * h)))
	_zone_readout.offset_top = roundf((day_night_margin_ratio + day_night_diameter_ratio) * h)
	if _touch_layout:
		_zone_readout.offset_top = roundf(TOUCH_ZONE_TOP_RATIO * h)
	_zone_readout.offset_right = -roundf(day_night_margin_ratio * h)


## Bố cục cho điều khiển cảm ứng (bản điện thoại): ẩn thanh vũ khí trái + vòng ngày-đêm, thanh máu boss lên trên.
func set_touch_layout(on: bool) -> void:
	_touch_layout = on
	if not is_node_ready():
		return   # _ready áp lại
	_weapon_bar.visible = not on
	if _indicator != null:
		_indicator.visible = not on
	_cluster.set_touch_layout(on)
	refresh_layout()


func is_touch_layout() -> bool:
	return _touch_layout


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
## tắt sáng ô, KHÔNG đổi màu fill. Nhớ chỉ số đang hoạt động để
## setter weapon_colors phát lại màu khi sửa bảng màu trong inspector.
## Ô vũ khí chưa nhận hiện khóa (mảng bool theo WEAPON_ORDER)
func set_weapon_locks(locks: Array) -> void:
	_weapon_bar.set_locked_weapons(locks)


func set_active_weapon(weapon_index: int) -> void:
	_active_weapon_index = weapon_index
	_weapon_bar.set_active_weapon(weapon_index)
	_apply_active_weapon_color()


## Phát lại màu fill và màu đầy của vũ khí đang hoạt động sau khi bảng màu đổi;
## -1/out-of-range giữ nguyên màu hiện tại (cùng quy tắc với set_active_weapon).
func _apply_active_weapon_color() -> void:
	if not is_node_ready():
		return
	if _active_weapon_index >= 0 and _active_weapon_index < weapon_colors.size():
		var base_color := weapon_colors[_active_weapon_index]
		_cluster.weapon_gauge.fill_color = base_color
		_cluster.weapon_gauge.full_fill_color = (
			weapon_full_colors[_active_weapon_index]
			if _active_weapon_index < weapon_full_colors.size()
			else base_color.lightened(0.2)
		)


## Đẩy diện mạo phase vào indicator; cực tín hiệu: nguồn game phát is_night, setter nhận
## is_day — máy chủ đảo trước khi gọi. Chỉ bật hoạt ảnh xoay khi animate = true và phase đổi;
## truyền animate = false để khớp pha tức thì lúc khởi tạo / bind máy chủ.
func set_day_phase(is_day: bool, animate: bool = true) -> void:
	var changed := is_day != _is_day
	_is_day = is_day
	_apply_day_phase(animate and changed)


## Áp diện mạo của phase đang nhớ; guard null để setter màu/texture và indicator_path chạy
## được trước khi đường dẫn resolve (hoặc khi đường dẫn trống).
func _apply_day_phase(animate: bool = false) -> void:
	if _indicator == null:
		return
	_indicator.fallback_color = day_color if _is_day else night_color
	_indicator.set_dial_textures(day_texture, night_texture)
	_indicator.set_dial_index(0 if _is_day else 1, animate)


## Giải node indicator từ indicator_path do scene gán; null khi chưa vào tree hoặc đường dẫn
## trống. Trong editor dùng get_node_or_null để đường dẫn sai không nổ inspector; runtime dùng
## get_node để cấu hình sai vẫn báo lỗi rõ.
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


## Counter (JR1): một slot string do máy chủ compose và đẩy; rỗng → ẩn (parity legacy `_arena`).
func set_counter(text: String) -> void:
	_counter.text = text
	_counter.visible = text != ""


## Vùng đọc khu ngày-đêm: một slot string do máy chủ compose MỖI KHUNG rồi đẩy;
## rỗng → ẩn (parity legacy `_time` của HUD cũ — bề mặt thứ năm, JR1).
func set_zone_readout(text: String) -> void:
	_zone_readout.text = text
	_zone_readout.visible = text != ""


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


## ── counter hổ phách ────────────────────────────────────────────────────────────────

## Counter hổ phách (parity legacy `_amber`): nhận CHỈ TỔNG rồi hiển thị — component
## THỤ ĐỘNG, không biết lượng tăng và không tự flash; máy chủ (hud_host.gd) quyết định lúc nào
## đẩy tổng (pickup / resync qua cầu nhóm) và lúc nào flash băng tin. Mọi tổng đều hiện, kể cả 0
## (parity legacy: nhãn luôn hiện tổng hiện hành sau lần đẩy đầu).
func set_amber_total(total: int) -> void:
	_amber.text = "Hổ phách rừng: %d" % total
	_amber.visible = false # 12/2026: bỏ dòng "Hổ phách rừng" khỏi HUD (số nguyên liệu xem trong túi đồ)


## Boss shield: forward thẳng sang BossStatusBar.set_shield — bề mặt setter cho
## bridge legacy `call_group("hud", "set_boss_shield", ...)` của Elderroot (hud_host.gd).
func set_boss_shield(on: bool) -> void:
	_boss_bar.set_shield(on)


## Tên boss thụ động ở rãnh trên BossBar; chuỗi rỗng sẽ ẩn nhãn.
func set_boss_title(title: String) -> void:
	_boss_bar.set_title(title)


## Dấu giai đoạn boss thụ động ở rãnh trên BossBar; stage_count <= 0 sẽ ẩn dải dấu.
func set_boss_stages(current_stage: int, stage_count: int) -> void:
	_boss_bar.set_stages(current_stage, stage_count)
