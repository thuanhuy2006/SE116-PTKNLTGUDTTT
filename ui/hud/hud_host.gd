class_name HudHost
extends Node

## Máy chủ HUD — phía GAME (plan §"Host integration", giao T5): nối signal gameplay vào các
## setter của GameHud. Đây là file duy nhất trong bộ HUD được miễn quét passivity (plan check
## 12) vì nó PHẢI tham chiếu gameplay (Health / DayNight / WeaponHolder); KHÔNG phải UI
## component — không add nó vào scene UI component nào. levels/forest/jungle.tscn hiện mang
## trực tiếp GameHud + HudHost (không còn HUD legacy); cầu group "hud" sang các call site
## gameplay cũ là phương tiện vận chuyển ghi trong ADR 0003.
##
## KHÔNG nối ultimate charge / boss health: chưa có nguồn gameplay nào tồn tại (không có biến
## tích lũy charge, không có node Health của boss — plan §"Current project facts"). Các setter
## `set_ultimate_charge` / `set_boss_health` / `set_boss_active` vẫn sẵn sàng; nguồn tới thì
## nối thêm tại đây (duy nhất một chỗ nhìn thấy mọi đường game → HUD).

@export var hud: GameHud
@export var player: Node3D

## Cờ chống nối đôi: bind() idempotent, _ready chỉ tự nối khi scene đã gán đủ hai tham chiếu.
var _bound := false


func _ready() -> void:
	# Cầu nối legacy (ADR 0003): tham gia group "hud" VÔ ĐIỀU KIỆN — 16 call site gameplay
	# call_group("hud", ...) phải tới được host kể cả khi chưa đủ hai tham chiếu để bind.
	add_to_group("hud")
	# Scene gán sẵn hai tham chiếu export → tự nối một lần khi vào cây (scene F6 không cần glue).
	if hud != null and player != null:
		bind()


## Nối nguồn gameplay → setter HUD (idempotent qua `_bound`):
## - `Health.changed(current, max_hp)` → `set_player_health`: phát ĐẦU TIÊN bị trễ một khung
##   (`_emit_changed.call_deferred` trong player_health.gd) nên nối cùng khung vẫn nhận giá
##   trị khởi tạo — không cần đẩy tay (int→float tự coerce, kiểm chứng trên 4.7.2).
## - `DayNight.time_changed(is_night)` → ĐẢO CỰC → `set_day_phase(is_day)` (autoload phát
##   is_night, setter nhận is_day — plan §"Day/night indicator"); đẩy trạng thái hiện tại một
##   lần lúc bind vì HUD mặc định vẽ "ngày" lúc _ready.
## - `WeaponHolder.weapon_changed(weapon)` → `set_active_weapon(GameHud.weapon_index(...))`;
##   weapon null → -1 (chỉ tắt sáng ô, giữ nguyên màu gauge). Player không có Health /
##   WeaponHolder (không phải Foxy3D) thì bỏ qua nguồn tương ứng, không lỗi.
func bind() -> void:
	if _bound or hud == null or player == null:
		return
	_bound = true

	var health := player.get_node_or_null("Health")
	if health != null and health.has_signal("changed"):
		health.connect("changed", hud.set_player_health)

	DayNight.time_changed.connect(func(is_night: bool) -> void: hud.set_day_phase(not is_night))
	hud.set_day_phase(not DayNight.is_night)

	var holder := player.get_node_or_null("VisualRoot/RightHandAttachment/WeaponHolder")
	if holder != null and holder.has_signal("weapon_changed"):
		holder.connect("weapon_changed", _on_weapon_changed)


func _on_weapon_changed(weapon: Node3D) -> void:
	hud.set_active_weapon(GameHud.weapon_index(weapon.name) if weapon != null else -1)


## Cầu nối legacy (ADR 0003): bề mặt `call_group("hud", ...)` cũ, forward thẳng sang setter
## của HUD (passive). Mặc định `seconds := 2.5` giữ nguyên — nhiều call site chỉ truyền text.
## Guard `hud == null`: host nằm trong group có thể chưa gán HUD (test, level chưa đổi) —
## lời gọi tới host thiếu HUD phải im lặng thay vì nổ lỗi.

## Notification (GLOSSARY): một đối số → duration mặc định 2.5 s (parity legacy).
func flash_message(text: String, seconds := 2.5) -> void:
	if hud == null:
		return
	hud.set_message(text, seconds)


func show_hint(text: String) -> void:
	if hud == null:
		return
	hud.show_hint(text)


## Owner-match legacy xử lý phía GameHud: chỉ xóa khi `text` khớp lần show gần nhất.
func hide_hint(text: String) -> void:
	if hud == null:
		return
	hud.hide_hint(text)


## Counter (GLOSSARY — spec §Step 2): poll group "arena" mỗi khung, cùng nhịp legacy
## (_process): đấu trường nào `running` thì đẩy chuỗi compose sẵn (nhiều arena đang
## chạy thì bản khớp CUỐI cùng thắng — parity vòng lặp legacy); không có → đẩy rỗng (GameHud
## tự ẩn). Duck-type get()/call() vì poll phải hoạt động với mọi node trong group, không phụ
## thuộc class ArenaEncounter.
func _process(_delta: float) -> void:
	if hud == null:
		return
	var text := ""
	for a in get_tree().get_nodes_in_group("arena"):
		if a.get("running") == true:
			text = "%s – còn %d quái" % [a.get("title"), a.call("remaining")]
	hud.set_counter(text)
