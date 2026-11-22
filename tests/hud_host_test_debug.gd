extends Node3D

## Script debug CHỈ CHO scene tests/hud_host_test.tscn (giao T5 — chạy F6 để nhìn mắt wiring
## của HudHost). Scene này là phía host nên được phép chạm gameplay (DayNight, Health của
## Foxy); HUD (game_hud.tscn) vẫn THỤ ĐỘNG hoàn toàn — không input, không autoload, không
## tự đọc bất kỳ nguồn nào (plan Rule 1).
##
## DANH SÁCH VERIFY THỦ CÔNG (acceptance check 14):
##   1. Phím H: Foxy trúng đòn → gauge máu nhấp nháy indicator đỏ tối (ghost) trượt về giá
##      trị mới trong ~0.5 s + readout cập nhật (3 / 3 → 2 / 3 → 1 / 3...).
##   2. Phím 1 / 2 / 4: Foxy3D đổi vũ khí (kiếm / quạt / búa) → ô tương ứng sáng trên weapon
##      bar + màu fill gauge vũ khí đổi theo weapon_colors
##      (#4FC3F7 / #81C784 / #BA68C8 — Gun chưa có nguồn gameplay).
##   3. Phím N: DayNight.set_night(!is_night) → sau ~0.5 s cảnh báo của cycle, indicator đổi
##      màu: ngày #F5A623 (vàng) ↔ đêm #1A2B4C (xanh đậm). Host đảo cực is_night → is_day.
##   4. Phím B: boss bar hiện/ẩn kèm giá trị 80/100 (scratch call set_boss_active +
##      set_boss_health — chưa có nguồn boss thật).
##   5. Phím U: nội tại Foxy đầy 20/20 → gauge giữa VÀNG (highlight_full) qua nguồn thật
##      passive_changed → host → set_ultimate_charge ↔ rỗng 0/20.
## Mở scene: gauge giữa khởi đầu 0/20 do bind đẩy giá trị khởi tạo lúc _ready;
## scratch call mặc định chỉ đẩy boss bar 80/100 để nhìn ngay. Wiring máu/ngày-đêm/vũ khí/
## nội tại chạy thật qua HudHost.bind() (tự gọi lúc _ready).

@onready var _hud: GameHud = $HUD/GameHud
@onready var _foxy: Foxy3D = $Foxy3D

var _passive_full := false


func _ready() -> void:
	# Lưu ý: export node ref của HudHost (hud/player dưới dạng NodePath trong
	# .tscn) KHÔNG tự resolve trong 4.7 — host._ready chạy với ref null nên bind() tự gọi bị
	# bỏ qua. Root debug scene gán ref TAY rồi gọi bind() (idempotent qua _bound, gọi lại
	# khi ref đã resolve là no-op).
	var host: HudHost = $HudHost
	host.hud = $HUD/GameHud
	host.player = $Foxy3D
	host.bind()
	_scratch_demo.call_deferred()


## Scratch call khởi động: đẩy sẵn trạng thái boss để kiểm tra bằng mắt ngay (nguồn gameplay
## của boss chưa tồn tại — host có chủ ý KHÔNG nối). Gauge giữa để bind tự đẩy 0/20.
func _scratch_demo() -> void:
	_toggle_boss()


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.physical_keycode:
		KEY_H:
			var health: PlayerHealth = _foxy.get_node("Health")
			health.damage(1, _foxy.global_position + Vector3(1.0, 0.0, 0.0))
		KEY_N:
			DayNight.set_night(not DayNight.is_night)
		KEY_B:
			_toggle_boss()
		KEY_U:
			_toggle_passive()


func _toggle_boss() -> void:
	var boss: Control = _hud.get_node("BossBar")
	var showing := not boss.visible
	_hud.set_boss_active(showing)
	if showing:
		_hud.set_boss_health(80.0, 100.0)


## Đổ đầy/rỗng Nội Tại phía NGUỒN (Foxy3D) — gauge giữa đi qua đường thật: passive_changed →
## HudHost.bind → set_ultimate_charge; không đẩy tay setter HUD nữa.
func _toggle_passive() -> void:
	_passive_full = not _passive_full
	_foxy.set_passive(20 if _passive_full else 0)
