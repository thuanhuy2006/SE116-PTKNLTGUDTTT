extends EndlessBossSet

## Elderroot trong Đấu trường: rễ và cây rừng quanh rìa, Elderroot trồi lên giữa sân. Trận đấu vẫn do `BossArena` + `ElderrootBoss` của màn cốt truyện điều khiển.

## Con sông phía Nam trong trận này (GuardianArena.set_river)
const RIVER := {"deep": Color(0.035, 0.11, 0.07), "shallow": Color(0.14, 0.24, 0.10), "foam": Color(0.40, 0.48, 0.30)}
const FOREST := {"name": "Rễ rừng", "sun_color": Color(1.0, 0.98, 0.86), "sun_energy": 0.8, "sun_rot": Vector3(-52, 35, 0),
	"ambient": Color(0.59, 0.61, 0.57), "ambient_energy": 0.44, "sky_top": Color(0.20, 0.27, 0.24),
	"sky_horizon": Color(0.53, 0.56, 0.42), "fog": Color(0.40, 0.43, 0.33), "floor": Color(0.52, 0.485, 0.40), "river": RIVER, "dust": Color(0.42, 0.34, 0.24)}

@onready var _boss: CharacterBody3D = $Elderroot
@onready var _fight: Area3D = $BossArena


func look() -> Dictionary:
	return FOREST


func rise() -> void:
	super()
	_fight.call("_on_enter", player)      # Elderroot trồi lên cùng lúc với rễ


func close() -> void:
	if _boss.get("_env") != null:
		_boss.call("_dark_env", false, 0.0)
	super()
