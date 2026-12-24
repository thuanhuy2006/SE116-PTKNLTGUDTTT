extends EndlessBossSet

## Elderroot trong Đấu trường: rễ đước mọc kín rìa sân phía Bắc và hai bên (phía Nam để trống cho camera), Elderroot trồi lên
## giữa sân. Trận đấu vẫn do `BossArena` + `ElderrootBoss` của màn cốt truyện điều khiển.

const FOREST := {"name": "Rễ rừng", "sun_color": Color(1.0, 0.98, 0.86), "sun_energy": 0.95, "sun_rot": Vector3(-52, 35, 0),
	"ambient": Color(0.56, 0.62, 0.60), "ambient_energy": 0.5, "sky_top": Color(0.16, 0.30, 0.30),
	"sky_horizon": Color(0.46, 0.60, 0.48), "fog": Color(0.36, 0.48, 0.40), "floor": Color(0.56, 0.555, 0.47), "dust": Color(0.42, 0.34, 0.24)}

@onready var _boss: CharacterBody3D = $Elderroot
@onready var _fight: Area3D = $BossArena


func look() -> Dictionary:
	return FOREST


func _ready() -> void:
	for r: Node3D in $Roots.get_children():
		add_riser(r, 6.0)


func rise() -> void:
	super()
	_fight.call("_on_enter", player)      # Elderroot trồi lên cùng lúc với rễ


func close() -> void:
	if _boss.get("_env") != null:
		_boss.call("_dark_env", false, 0.0)
	super()
