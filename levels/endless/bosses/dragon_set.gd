extends EndlessBossSet

## Hỏa Long trong Đấu trường: cột bazan + dung nham quanh rìa, rồng thu nhỏ (`tools/build_endless_boss_sets.gd`) bay vào từ
## phía Bắc rồi đáp xuống. Trận đấu vẫn do `MountainBossController` (`in_arena`) + `RedDragonBoss` của màn cốt truyện.

## Con sông phía Nam trong trận này (GuardianArena.set_river)
const RIVER := {"deep": Color(0.26, 0.045, 0.012), "shallow": Color(0.62, 0.17, 0.03), "foam": Color(1.0, 0.62, 0.20), "glow": 0.25, "flow": 0.35}
const EMBER := {"name": "Tro lửa", "sun_color": Color(1.0, 0.92, 0.84), "sun_energy": 0.76, "sun_rot": Vector3(-50, 38, 0),
	"ambient": Color(0.60, 0.58, 0.62), "ambient_energy": 0.42, "sky_top": Color(0.17, 0.12, 0.13),
	"sky_horizon": Color(0.52, 0.27, 0.16), "fog": Color(0.34, 0.24, 0.21), "floor": Color(0.40, 0.395, 0.41), "river": RIVER, "dust": Color(0.30, 0.25, 0.22)}
## Rồng gọi sét (gầm chuyển pha, tự nổ): tối lại cho tia sét nổi
const STORM := {"name": "Bão sét", "sun_color": Color(0.80, 0.76, 0.95), "sun_energy": 0.34, "sun_rot": Vector3(-50, 38, 0),
	"ambient": Color(0.52, 0.48, 0.62), "ambient_energy": 0.26, "sky_top": Color(0.07, 0.06, 0.10),
	"sky_horizon": Color(0.22, 0.13, 0.14), "fog": Color(0.16, 0.11, 0.13), "floor": Color(0.40, 0.39, 0.41), "river": RIVER, "dust": Color(0.30, 0.25, 0.22)}
const FLY_IN_FROM := Vector3(0, 0, -30)

@onready var _boss: RedDragonBoss = $RedDragon
@onready var _ctrl: MountainBossController = $BossController

var _aim_radius := 0.0


func look() -> Dictionary:
	return EMBER


func _ready() -> void:
	_boss.storm_changed.connect(func(on: bool) -> void: arena.apply_boss_look(STORM if on else EMBER))


func rise() -> void:
	_aim_radius = float(player.get("gun_auto_aim_radius"))
	super()
	_ctrl.begin_in_arena(player, arena.get_node("HUD/GameHud"), FLY_IN_FROM)


func close() -> void:
	_ctrl._lock_player(false)      # cả khi trận chốt giữa cảnh bay vào: Foxy không kẹt khóa / bất tử
	if _aim_radius > 0.0:
		player.set("gun_auto_aim_radius", _aim_radius)
	super()
