extends EndlessBossSet

## Pharaoh Khafra trong Đấu trường: 4 cột che (nấp Quang Pháo 360°) + quan tài trồi lên, Pharaoh bước ra rồi quan tài chìm
## xuống. Trận đấu vẫn do `PyramidBossRoomController` và `PharaohMummyBoss` của màn cốt truyện điều khiển.

## Con sông phía Nam trong trận này (GuardianArena.set_river)
const RIVER := {"deep": Color(0.05, 0.16, 0.15), "shallow": Color(0.32, 0.30, 0.17), "foam": Color(0.60, 0.56, 0.40)}
const TOMB := {"name": "Lăng mộ", "sun_color": Color(1.0, 0.90, 0.74), "sun_energy": 0.82, "sun_rot": Vector3(-50, 40, 0),
	"ambient": Color(0.62, 0.58, 0.56), "ambient_energy": 0.44, "sky_top": Color(0.30, 0.26, 0.26),
	"sky_horizon": Color(0.74, 0.60, 0.44), "fog": Color(0.60, 0.50, 0.40), "floor": Color(0.57, 0.50, 0.40), "river": RIVER, "dust": Color(0.82, 0.70, 0.50)}
## Giai đoạn 2 – Thần Mặt Trời: nắng vàng hơn
const SOLAR := {"name": "Thần Mặt Trời", "sun_color": Color(1.0, 0.86, 0.58), "sun_energy": 0.92, "sun_rot": Vector3(-50, 40, 0),
	"ambient": Color(0.66, 0.58, 0.48), "ambient_energy": 0.46, "sky_top": Color(0.40, 0.28, 0.18),
	"sky_horizon": Color(0.96, 0.70, 0.36), "fog": Color(0.76, 0.56, 0.34), "floor": Color(0.59, 0.50, 0.37), "river": RIVER, "dust": Color(0.82, 0.70, 0.50)}

@onready var _tomb: Node3D = $BossSarcophagus
@onready var _ctrl: Node3D = $PyramidBossRoomController
@onready var _boss: Node3D = $PharaohKhafraBoss


func look() -> Dictionary:
	return TOMB


func _ready() -> void:
	add_riser(_tomb, 2.6)
	for p: Node3D in $CoverPillars.get_children():
		add_riser(p, 7.0)
	_ctrl.connect(&"boss_fight_started", _hide_tomb)
	_boss.connect(&"stage_changed", func(stage: int, _hp: float) -> void:
		if stage >= 2 and arena.has_method("apply_boss_look"):
			arena.apply_boss_look(SOLAR))


func rise() -> void:
	super()
	_boss.call("shake_camera", 0.3)


func _risen() -> void:
	_ctrl.call("trigger_awakening")


## Pharaoh đã ra: quan tài chìm lại, giữa sân trống để đánh.
func _hide_tomb() -> void:
	_boss.set("cinematic_time_scale", 0.7)      # đổi giai đoạn, gục: nhanh vừa đủ thấy
	for c: CollisionShape3D in _tomb.find_children("*", "CollisionShape3D", true, false):
		c.set_deferred("disabled", true)
	_dust(_tomb.global_position * Vector3(1, 0, 1), SINK_TIME)
	var tw := create_tween()
	tw.tween_property(_tomb, "position:y", _tomb.position.y - 2.6, SINK_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(_tomb.hide)
