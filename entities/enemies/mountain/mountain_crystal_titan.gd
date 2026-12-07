@tool
class_name MountainCrystalTitan
extends MountainCrystalGolem

## Chúa Pha Lê (map Núi) – Tinh anh, bản to của Golem pha lê. Luân phiên 2 đòn:
## - BA HÀNG GAI: đấm đất, 3 hàng gai tỏa quạt về phía Foxy – đứng vào khe giữa hai hàng.
## - VƯỜN GAI: 5 vòng đỏ (1 dưới chân Foxy, 4 quanh đó) rồi gai đâm lên cùng lúc – lướt ra giữa các vòng.
## Không phải chờ lượt tấn công của bầy.

enum Move { FAN, FIELD }

@export var fan_spread_deg := 28.0
@export var field_radius := 1.35
@export var field_offset := 3.0

var _cur_move: Move = Move.FIELD
var _field: Array[Vector3] = []
var _rings: Array[MeshInstance3D] = []


func _init() -> void:
	super()
	display_name = "Chúa Pha Lê"
	size_class = SizeClass.ELITE
	max_hp = 260.0
	damage = 20
	move_speed = 2.0
	turn_speed = 2.8
	attack_range = 8.5
	windup_time = 1.0
	recover_time = 1.3
	detect_radius = 11.0
	leash_radius = 16.0
	armor_max = 90.0
	heal_drop_chance = 1.0


func spike_yaws() -> Array[float]:
	var a := deg_to_rad(fan_spread_deg)
	return [-a, 0.0, a]


func _windup_start() -> void:
	super()
	_cur_move = Move.FAN if _cur_move == Move.FIELD else Move.FIELD
	_aim_field()


func _aim_field() -> void:
	if _player == null:
		return
	var c := _player.global_position
	_field = [c]
	for i in 4:
		var a := _facing + TAU * i / 4.0 + PI / 4.0
		_field.append(c + Vector3(sin(a), 0, cos(a)) * field_offset)


func _windup_update(delta: float) -> void:
	super(delta)
	if _cur_move == Move.FAN:
		return
	MountainFx.hide_all(_lanes)
	if not windup_locked():
		_aim_field()
	while _rings.size() < _field.size():
		_rings.append(make_ground_ring())
	var k := clampf(_state_time / maxf(windup_time, 0.01), 0.0, 1.0)
	for i in _field.size():
		var g := MountainFx.ground_at(self, _field[i])
		_rings[i].visible = g != Vector3.INF
		if _rings[i].visible:
			_rings[i].global_position = g + Vector3.UP * 0.07
			_rings[i].scale = Vector3(1.0, 0.05, 1.0) * field_radius * (0.4 + 0.6 * k)


func _attack_update(delta: float) -> Vector3:
	if _cur_move == Move.FAN:
		return super(delta)
	velocity.x = 0.0
	velocity.z = 0.0
	if not _slammed and _state_time >= SLAM_TIME:
		_slammed = true
		_slam_fx()
		for c in _field:
			var g := MountainFx.ground_at(self, c)
			if g != Vector3.INF:
				erupt_spike(g, field_radius)
		MountainFx.hide_all(_rings)
	if _state_time >= 0.7:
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
