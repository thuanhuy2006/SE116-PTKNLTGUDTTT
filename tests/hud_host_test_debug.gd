extends Node3D

## Script debug CHỈ CHO scene tests/hud_host_test.tscn (giao T5 — chạy F6 để nhìn mắt wiring
## của HudHost). Scene này là phía host nên được phép chạm gameplay (DayNight, Health của
## Foxy); HUD (game_hud.tscn) vẫn THỤ ĐỘNG hoàn toàn — không input, không autoload, không
## tự đọc bất kỳ nguồn nào (plan Rule 1).
##
## DANH SÁCH VERIFY THỦ CÔNG (plan §"Host integration" + acceptance check 14):
##   1. Phím H: Foxy trúng đòn → gauge máu nhấp nháy indicator đỏ tối (ghost) trượt về giá
##      trị mới trong ~0.5 s + readout cập nhật (3 / 3 → 2 / 3 → 1 / 3...).
##   2. Phím 1 / 2 / 4: Foxy3D đổi vũ khí (kiếm / quạt / búa) → ô tương ứng sáng trên weapon
##      bar + màu fill gauge vũ khí đổi theo weapon_colors
##      (#4FC3F7 / #81C784 / #BA68C8 — Gun chưa có nguồn gameplay).
##   3. Phím N: DayNight.set_night(!is_night) → sau ~0.5 s cảnh báo của cycle, indicator đổi
##      màu: ngày #F5A623 (vàng) ↔ đêm #1A2B4C (xanh đậm). Host đảo cực is_night → is_day.
##   4. Phím B: boss bar hiện/ẩn kèm giá trị 80/100 (scratch call set_boss_active +
##      set_boss_health — chưa có nguồn boss thật).
##   5. Phím U: ultimate đầy → fill VÀNG (highlight_full; set_ultimate_charge(100, 100)) ↔ rỗng.
## Mở scene: scratch call mặc định đã đẩy ultimate đầy (vàng) + boss bar hiện 80/100 để nhìn
## ngay; wiring máu/ngày-đêm/vũ khí chạy thật qua HudHost.bind() (tự gọi lúc _ready).

@onready var _hud: GameHud = $HUD/GameHud
@onready var _foxy: Foxy3D = $Foxy3D

var _ult_full := false


func _ready() -> void:
	_scratch_demo.call_deferred()


## Scratch call khởi động: đẩy sẵn trạng thái boss + ultimate để kiểm tra bằng mắt ngay
## (nguồn gameplay của hai thứ này chưa tồn tại — host có chủ ý KHÔNG nối chúng).
func _scratch_demo() -> void:
	_toggle_ultimate()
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
			_toggle_ultimate()


func _toggle_boss() -> void:
	var boss: Control = _hud.get_node("BossBar")
	var showing := not boss.visible
	_hud.set_boss_active(showing)
	if showing:
		_hud.set_boss_health(80.0, 100.0)


func _toggle_ultimate() -> void:
	_ult_full = not _ult_full
	if _ult_full:
		_hud.set_ultimate_charge(100.0, 100.0)
	else:
		_hud.set_ultimate_charge(0.0, 100.0)
