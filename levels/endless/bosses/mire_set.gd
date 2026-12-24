extends EndlessBossSet

## Vua Đầm Lầy trong Đấu trường: đước, đá rêu quanh rìa. Nửa máu: nước dâng quanh rìa sân, Foxy ở lại đảo tròn giữa sân
## (`ISLAND` m) có 4 khiên gỗ, Boss bơi vòng ngoài rồi trèo lên. Thay `SwampBossStage` của màn cốt truyện (hang sập + bè).

## Con sông phía Nam trong trận này (GuardianArena.set_river)
const RIVER := {"deep": Color(0.05, 0.075, 0.045), "shallow": Color(0.17, 0.20, 0.09), "foam": Color(0.52, 0.58, 0.36), "flow": 0.4}
const SHIELDS := [Vector3(-5.8, 0, -6.0), Vector3(0, 0, -7.2), Vector3(5.8, 0, -6.0), Vector3(0, 0, 2.6)]
const ISLAND := 10.8
const FLOOD_TIME := 1.3
const WATER_Y := 0.3
const MARSH := {"name": "Đầm lầy", "sun_color": Color(1.0, 0.95, 0.80), "sun_energy": 0.74, "sun_rot": Vector3(-52, 35, 0),
	"ambient": Color(0.52, 0.60, 0.60), "ambient_energy": 0.43, "sky_top": Color(0.15, 0.24, 0.23),
	"sky_horizon": Color(0.35, 0.47, 0.42), "fog": Color(0.27, 0.38, 0.34), "floor": Color(0.44, 0.45, 0.42), "river": RIVER, "dust": Color(0.34, 0.31, 0.20)}
## Pha 2: nước dâng, trời sẫm hơn
const FLOOD := {"name": "Nước dâng", "sun_color": Color(0.90, 0.94, 0.90), "sun_energy": 0.66, "sun_rot": Vector3(-52, 35, 0),
	"ambient": Color(0.52, 0.59, 0.61), "ambient_energy": 0.42, "sky_top": Color(0.09, 0.17, 0.19),
	"sky_horizon": Color(0.28, 0.40, 0.34), "fog": Color(0.22, 0.33, 0.29), "floor": Color(0.50, 0.47, 0.40), "river": RIVER, "dust": Color(0.34, 0.31, 0.20)}

@onready var _boss: CharacterBody3D = $MireSovereign
@onready var _fight: Area3D = $BossArena
@onready var _water: MeshInstance3D = $Water
@onready var _rim: Node3D = $Rim

var _shields: Array[StaticBody3D] = []
var _bounds: Node


func look() -> Dictionary:
	return MARSH


func _ready() -> void:
	_water.hide()
	_rim.hide()
	for at: Vector3 in SHIELDS:
		SwampBossStage.make_shield(self, at)
		var b := get_child(-1) as StaticBody3D
		(b.get_child(0) as CollisionShape3D).disabled = true
		b.hide()
		_shields.append(b)
	set_physics_process(false)


func rise() -> void:
	super()
	_bounds = arena.get_node("Bounds")
	_fight.call("_on_enter", player)


## Vua Đầm Lầy hỏi chỗ đứng pha 2 (`stage_path`): mặt đảo = +0,5 → ngang sàn sân.
func raft_center() -> Vector3:
	return Vector3(0, -0.5, 0)


## Nước dâng quanh rìa, kè đá đảo + khiên mọc lên; Foxy đang ở ngoài được dồn dần vào đảo.
func flood() -> void:
	arena.apply_boss_look(FLOOD)
	_water.show()
	_rim.show()
	var tw := create_tween().set_parallel(true)
	_water.position.y = -0.4
	tw.tween_property(_water, "position:y", WATER_Y, FLOOD_TIME).set_trans(Tween.TRANS_SINE)
	_rim.position.y = -1.2
	tw.tween_property(_rim, "position:y", 0.0, FLOOD_TIME * 0.7).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	for b in _shields:
		b.show()
		b.position.y = -1.7
		tw.tween_property(b, "position:y", 0.0, 0.5).set_delay(0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_bounds, "player_radius", ISLAND, FLOOD_TIME * 0.8).from(18.0)
	for i in 8:
		_dust(Vector3(sin(TAU * i / 8.0), 0, cos(TAU * i / 8.0)) * (ISLAND + 0.6), 0.7)
	Sfx.play(&"water_splash", 0.0, 0.05, 0.6)
	set_physics_process(true)


## Khiên chỉ thành vật cản khi Foxy không đứng đúng chỗ nó mọc.
func _physics_process(_delta: float) -> void:
	var left := false
	for b in _shields:
		var cs := b.get_child(0) as CollisionShape3D
		if cs.disabled:
			var d := (player.global_position - b.global_position) * Vector3(1, 0, 1)
			if absf(d.x) > 1.9 or absf(d.z) > 0.9:
				cs.disabled = false
			else:
				left = true
	if not left:
		set_physics_process(false)


func sink() -> void:
	super()
	set_physics_process(false)
	for b in _shields:
		(b.get_child(0) as CollisionShape3D).disabled = true
	_free_player()
	if _water.visible:
		var tw := create_tween().set_parallel(true)
		tw.tween_property(_water, "position:y", -0.5, 1.2).set_delay(0.8)
		tw.tween_property(_rim, "position:y", -1.3, 1.2).set_delay(0.8)
		for b in _shields:
			tw.tween_property(b, "position:y", -1.8, 0.6)


func _free_player() -> void:
	if _bounds != null:
		_bounds.set("player_radius", INF)


func close() -> void:
	_free_player()
	if player != null:
		player.set("gun_range_mult", 1.0)
	super()
