@tool
class_name MountainLavaTitan
extends MountainLavaGolem

## Chúa Dung Nham (map Núi) – Tinh anh, bản to của Golem dung nham. Hai đòn:
## - MƯA DUNG NHAM: ném `glob_count` cục dung nham vòng cung – vòng đỏ ở từng chỗ rơi – mỗi cục thành một vũng lửa,
##   Foxy phải đổi chỗ liên tục.
## - ĐẤM ĐẤT (Foxy trong `slam_trigger` m, xen kẽ với mưa): sóng lửa + vũng lửa như golem thường, rộng hơn.
## Không phải chờ lượt tấn công của bầy.

enum Move { SLAM, RAIN }

@export var glob_count := 5
@export var glob_spread := 3.0
@export var glob_flight := 0.95
@export var glob_damage := 15
@export var slam_trigger := 4.5

var _cur_move: Move = Move.RAIN
var _lands: Array[Vector3] = []
var _rings: Array[MeshInstance3D] = []


func _init() -> void:
	super()
	display_name = "Chúa Dung Nham"
	size_class = SizeClass.ELITE
	max_hp = 280.0
	damage = 20
	move_speed = 2.0
	turn_speed = 2.6
	attack_range = 9.0
	windup_time = 1.0
	recover_time = 1.3
	detect_radius = 11.0
	leash_radius = 16.0
	armor_max = 90.0
	wave_radius = 5.5
	regen_delay = 7.0
	heal_drop_chance = 1.0


func _windup_start() -> void:
	super()
	var near := _to_player().length() <= slam_trigger
	_cur_move = Move.SLAM if near and _cur_move == Move.RAIN else Move.RAIN
	_aim_rain()


func _aim_rain() -> void:
	if _player == null:
		return
	var c := _player.global_position
	_lands = [c]
	for i in glob_count - 1:
		var a := _facing + TAU * i / float(maxi(glob_count - 1, 1))
		_lands.append(c + Vector3(sin(a), 0, cos(a)) * glob_spread)


func _windup_update(delta: float) -> void:
	super(delta)
	if _cur_move == Move.SLAM:
		return
	_ring.visible = false
	if not windup_locked():
		_aim_rain()
	while _rings.size() < _lands.size():
		_rings.append(make_ground_ring())
	var k := clampf(_state_time / maxf(windup_time, 0.01), 0.0, 1.0)
	for i in _lands.size():
		var g := MountainFx.ground_at(self, _lands[i])
		_rings[i].visible = g != Vector3.INF
		if _rings[i].visible:
			_lands[i].y = g.y
			_rings[i].global_position = g + Vector3.UP * 0.07
			_rings[i].scale = Vector3(1.0, 0.05, 1.0) * LavaPuddle.RADIUS * (0.4 + 0.6 * k)


func _attack_update(delta: float) -> Vector3:
	if _cur_move == Move.SLAM:
		return super(delta)
	velocity.x = 0.0
	velocity.z = 0.0
	if not _slammed and _state_time >= SLAM_TIME:
		_slammed = true
		shake_camera(0.2)
		Sfx.play_3d(&"enemy_spit", global_position, 0.0, 0.08)
		for i in _lands.size():
			if i < _rings.size() and _rings[i].visible:
				LavaGlob.launch(self, global_position + Vector3.UP * scaled_height() * 0.8, _lands[i], glob_flight, glob_damage)
	# Vòng đỏ giữ tới lúc dung nham rơi
	if _state_time >= SLAM_TIME + glob_flight:
		end_attack()
	return Vector3.ZERO


func _set_state(s: State) -> void:
	if s != State.WINDUP and s != State.ATTACK:
		MountainFx.hide_all(_rings)
	super(s)


func set_active(on: bool) -> void:
	MountainFx.hide_all(_rings)
	super(on)


func _take_token() -> bool:
	_has_token = true
	return true


func _release_token() -> void:
	_has_token = false
