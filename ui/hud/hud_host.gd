class_name HudHost
extends Node

## Máy chủ HUD — phía GAME: nối signal gameplay vào các
## setter của GameHud. Đây là file duy nhất trong bộ HUD được miễn quét passivity (plan check
## 12) vì nó PHẢI tham chiếu gameplay (Health / DayNight / WeaponHolder); KHÔNG phải UI
## component — không add nó vào scene UI component nào. Mọi scene level chơi được đều nối
## HUD CanvasLayer → GameHud instance + node HudHost này (ADR 0005). Node HudHost trong .tscn
## PHẢI khai báo `node_paths=PackedStringArray("hud", "player")`; thiếu nó thì hai export kiểu
## Node bị null và bind() không chạy.
##
## Tài nguyên vũ khí: Nội Tại khai báo trên chính Foxy3D (passive_changed →
## set_weapon_resource); thanh UltimateMeter giữ nguyên 0/100 cho tới khi có nguồn sạc riêng.
## Boss health: Elderroot phát `boss_health_changed` /
## `boss_active_changed`, BossArena bind qua HudContract (`set_boss_health` / `set_boss_active`);
## khiên boss đi qua cầu nhóm `set_boss_shield` bên dưới.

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
##   is_night, setter nhận is_day); đẩy trạng thái hiện tại với animate = false
##   lúc bind để khớp pha tức thì không xoay giữa màn khi màn mở vào ban đêm.
## - `WeaponHolder.weapon_changed(weapon)` → `set_active_weapon(GameHud.weapon_index(...))`;
##   weapon null → -1 (chỉ tắt sáng ô, giữ nguyên màu gauge). Player không có Health /
##   WeaponHolder (không phải Foxy3D) thì bỏ qua nguồn tương ứng, không lỗi.
## - `passive_changed(current, max_value)` khai báo TRÊN CHÍNH player (Foxy3D) →
##   `set_weapon_resource`: thanh tài nguyên vũ khí hiển thị Nội Tại (cấp năng lượng cho Hold và
##   Skill E). Đẩy giá trị khởi tạo một lần lúc bind vì signal chỉ phát khi giá trị ĐỔI (không
##   thì gauge kẹt preview 0/100 đến lần tiêu/hồi đầu). Thanh ultimate giữ nguyên preview 0/100.
##   Player không khai báo signal thì bỏ qua nguồn này, không lỗi.
## - `AmberPickup.total` (static, giữ qua các màn) → `set_amber_total` một lần lúc bind:
##   parity legacy HUD lúc `_ready` (nhãn "Hổ phách rừng: N" hiện ngay từ đầu màn, kể cả 0;
##   trước đây chỉ hiện sau lần nhặt đầu tiên).
func bind() -> void:
	if _bound or hud == null or player == null:
		return
	_bound = true

	# Tổng hổ phách hiện hành (static, số nguyên) — đẩy trước các nguồn signal để màn hình
	# không trống ở khung đầu; `set_amber_total` tự hiện nhãn.
	hud.set_amber_total(AmberPickup.total)

	var health := player.get_node_or_null("Health")
	if health != null and health.has_signal("changed"):
		health.connect("changed", hud.set_player_health)

	DayNight.time_changed.connect(func(is_night: bool) -> void: hud.set_day_phase(not is_night))
	hud.set_day_phase(not DayNight.is_night, false)

	var holder := player.get_node_or_null("VisualRoot/RightHandAttachment/WeaponHolder")
	if holder != null and holder.has_signal("weapon_changed"):
		holder.connect("weapon_changed", _on_weapon_changed)

	# Nội Tại: nguồn nằm trên chính player, guard `has_signal` cùng mẫu với
	# Health/WeaponHolder — player thường (Node3D trống, test case 8) bỏ qua nguồn này.
	if player.has_signal("passive_changed"):
		player.connect("passive_changed", hud.set_weapon_resource)
		# Đẩy giá trị khởi tạo một lần lúc bind: Foxy3D.set_passive chỉ phát signal khi giá
		# trị ĐỔI, không thì gauge kẹt ở preview (0/100) đến lần tiêu/hồi đầu tiên.
		var stacks: Variant = player.get("passive_stacks")
		var max_stacks: Variant = player.get("max_passive")
		if stacks != null and max_stacks != null:
			hud.set_weapon_resource(stacks, max_stacks)

	# Nộ (chiêu R): tích khi hạ quái – vạch mảnh dưới thanh HP, đầy thì phát sáng
	if player.has_signal("ultimate_charge_changed"):
		player.connect("ultimate_charge_changed", hud.set_ultimate_charge)
		var uc: Variant = player.get("ultimate_charge")
		var um: Variant = player.get("ultimate_charge_max")
		if uc != null and um != null:
			hud.set_ultimate_charge(uc, um)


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


## Counter (GLOSSARY — spec §Step 2): poll group "arena" mỗi khung, cùng nhịp HUD legacy:
## đấu trường nào `running` thì đẩy chuỗi compose sẵn (nhiều arena đang
## chạy thì bản khớp CUỐI cùng thắng — parity vòng lặp legacy); không có → đẩy rỗng (GameHud
## tự ẩn). Duck-type get()/call() vì poll phải hoạt động với mọi node trong group, không phụ
## thuộc class ArenaEncounter.
## quét TIẾP group "challenge" NGAY SAU group "arena" — thử thách nào `running` thì
## đẩy chuỗi `status_text()` compose sẵn phía node (parity BeeRainChallenge / BeehiveTrap; vòng
## lặp challenge của HUD legacy chạy SAU vòng arena nên khi cả hai cùng chạy, bản
## challenge thắng last-wins). Không có arena/challenge nào chạy → text rỗng, GameHud tự ẩn.
func _process(_delta: float) -> void:
	if hud == null:
		return
	_poll_counter()
	_poll_zone_readout()


## Poll group "arena" rồi "challenge" (last-wins) → một slot counter; tách khỏi `_process`
## để mỗi vòng poll giữ một trách nhiệm (chuỗi compose sẵn, host không tự đặt chữ).
func _poll_counter() -> void:
	var text := ""
	for a in get_tree().get_nodes_in_group("arena"):
		if a.get("running") == true:
			text = "%s – còn %d quái" % [a.get("title"), a.call("remaining")]
	for c in get_tree().get_nodes_in_group("challenge"):
		if c.get("running") == true:
			text = c.call("status_text")
	hud.set_counter(text)


## ── cầu nối legacy add_amber ────────────────────────────────────────

## Parity legacy `add_amber`: đẩy tổng mới sang counter hổ phách; flash băng tin
## "+N Hổ phách rừng" 1.2 s CHỈ khi amount > 0 — call site resync region-travel
## (components/region_travel.gd) truyền amount 0 để đồng bộ lại tổng khi về khu và KHÔNG được
## flash. Guard `hud == null` cùng quy tắc ba phương thức cầu nối phía trên.
func add_amber(amount: int, total: int) -> void:
	if hud == null:
		return
	hud.set_amber_total(total)
	if amount > 0:
		hud.set_message("+%d Hổ phách rừng" % amount, 1.2)


## Boss shield: bridge legacy `call_group("hud", "set_boss_shield", ...)` của
## Elderroot (bật khi khoác vỏ, tắt khi vỡ vỏ) — forward thẳng sang setter của HUD.
## Guard `hud == null` cùng quy tắc với ba phương thức cầu nối phía trên.
func set_boss_shield(on: bool) -> void:
	if hud == null:
		return
	hud.set_boss_shield(on)


## ── Vùng đọc khu ngày-đêm ──────────────────────────────────────────
## Poll group "day_night_zone" mỗi khung, cùng nhịp HUD legacy: zone nào
## `player_inside` (bản KHỚP CUỐI cùng thắng — parity vòng lặp legacy) thì compose chuỗi đọc
## từ trạng thái zone + DayNight; không có zone → đẩy rỗng (GameHud tự ẩn). Duck-type get()/call()
## vì poll phải hoạt động với mọi node trong group, không phụ thuộc class DayNightZone
## (stub test: tests/day_night_zone_stub.gd). Chuỗi q parity legacy: "  …" đang đổi |
## "  [Q]" thường | "  [Q] ◆"/"  [Q] ◇ cần nạp ở đền" theo charges (zone dùng charge, KHÔNG
## đang đổi) | "  [Q khóa trong sương]" khi is_locked(pos player) đè lên hết.
func _poll_zone_readout() -> void:
	var zone: Node = null
	for z in get_tree().get_nodes_in_group("day_night_zone"):
		if z.get("player_inside"):
			zone = z
	if zone == null:
		hud.set_zone_readout("")
		return
	var switching: bool = DayNight.is_switching
	var q := "  …" if switching else "  [Q]"
	if bool(zone.get("use_charges")) and not switching:
		var c: int = int(zone.get("charges"))
		q = "  [Q] %s" % ("◆" if c > 0 else "◇ cần nạp ở đền")
		if zone.call("is_locked", _player_pos()):
			q = "  [Q khóa trong sương]"
	hud.set_zone_readout("%s  %s%s" % [zone.get("zone_name"),
		"☾ Đêm" if DayNight.is_night else "☀ Ngày", q])


## Vị trí player cho is_locked phía zone (parity legacy `_player_pos`); INF khi chưa có player
## hoặc player chưa vào cây (global_position cần node trong tree) — so rect phía zone với INF
## luôn cho kết quả "không khóa" an toàn, khớp hành vi legacy khi group player rỗng.
func _player_pos() -> Vector3:
	return player.global_position \
		if player != null and is_instance_valid(player) and player.is_inside_tree() \
		else Vector3.INF
