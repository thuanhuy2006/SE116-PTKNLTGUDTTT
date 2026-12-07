@tool
class_name MountainCrystalGolem
extends DesertSandstoneGolem

## Golem pha lê (map Núi) – Lớn · Có giáp (giáp đá như Golem sa thạch: còn giáp nhận ít sát thương, Búa mài giáp nhanh).
## Đấm đất: GAI PHA LÊ trồi lần lượt thành hàng thẳng từ chân golem về phía Foxy (vệt đỏ báo trước, khóa hướng cuối
## lúc gồng) → bước / lướt NGANG khỏi vệt là né; chạy lùi thì hàng gai đuổi kịp. Vách đá chắn được hàng gai.

@export var spike_count := 6
@export var spike_step := 1.3
@export var spike_radius := 1.0
## Giây giữa hai cụm gai liền nhau
@export var spike_gap := 0.08
## Foxy nhảy cao hơn mặt đất bấy nhiêu mét thì gai không trúng
@export var spike_jump_clear := 1.0

var _lanes: Array[MeshInstance3D] = []
var _spiked := 0
var _blocked: Array[bool] = []


func _init() -> void:
	super()
	display_name = "Golem pha lê"
	model_path = "res://assets/models/enemies/mountain/crystal_golem/crystal_golem.glb"
	model_scale = 1.0
	debris_color = Color(0.6, 0.85, 0.95)
	max_hp = 130.0
	damage = 20
	move_speed = 1.8
	turn_speed = 2.4
	attack_range = 6.0
	windup_time = 0.95
	recover_time = 1.4
	detect_radius = 9.0
	armor_max = 60.0


func body_radius() -> float:
	return 0.95

func body_height() -> float:
	return 2.8


## Góc lệch các hàng gai so với hướng nhìn
func spike_yaws() -> Array[float]:
	return [0.0]


func _first_spike() -> float:
	return scaled_radius() + 0.7


## Hàng gai dài tới đâu (m, tính từ tâm golem)
func spike_reach() -> float:
	return _first_spike() + spike_step * (spike_count - 1) + spike_radius


func _windup_update(delta: float) -> void:
	super(delta)
	_ring.visible = false
	var k := clampf(_state_time / maxf(windup_time, 0.01), 0.0, 1.0)
	var start := _first_spike() - spike_radius
	MountainFx.show_lanes(self, _lanes, spike_yaws(), spike_reach() - start, spike_radius * 2.0, 0.3 + 0.7 * k,
		windup_locked(), start)


func _attack_start() -> void:
	super()
	_spiked = 0
	_blocked.clear()
	for a in spike_yaws():
		_blocked.append(false)


func _attack_update(_delta: float) -> Vector3:
	velocity.x = 0.0
	velocity.z = 0.0
	if not _slammed and _state_time >= SLAM_TIME:
		_slammed = true
		_slam_fx()
	while _slammed and _spiked < spike_count and _state_time >= SLAM_TIME + spike_gap * _spiked:
		_spike_row(_spiked)
		_spiked += 1
	if _state_time >= SLAM_TIME + spike_gap * spike_count + 0.25:
		end_attack()
	return Vector3.ZERO


func _slam_fx() -> void:
	super()
	Sfx.play_3d(&"armor_break", global_position, -4.0, 0.1)


func _spike_row(i: int) -> void:
	var yaws := spike_yaws()
	for j in yaws.size():
		if _blocked[j]:
			continue
		var at := global_position + forward().rotated(Vector3.UP, yaws[j]) * (_first_spike() + spike_step * i)
		var g := MountainFx.ground_at(self, at)
		# Hụt đất, lệch tầng hoặc có vách chắn → hàng gai dừng ở đó
		if g == Vector3.INF or absf(g.y - global_position.y) > 1.5 \
				or not MountainFx.ray(self, global_position + Vector3.UP, at + Vector3.UP).is_empty():
			_blocked[j] = true
			continue
		erupt_spike(g, spike_radius)


## Một cụm gai đâm lên ở `g`; mỗi đòn trúng Foxy tối đa 1 lần
func erupt_spike(g: Vector3, radius: float) -> void:
	MountainFx.crystal_spike(self, g, radius, 1.7)
	if _wave_hit or _player == null:
		return
	var d := _player.global_position - g
	if Vector2(d.x, d.z).length() <= radius and d.y < spike_jump_clear and d.y > -1.5:
		_wave_hit = true
		hurt_player(damage)


func _set_state(s: State) -> void:
	if s != State.WINDUP:
		MountainFx.hide_all(_lanes)
	super(s)


func set_active(on: bool) -> void:
	MountainFx.hide_all(_lanes)
	super(on)
