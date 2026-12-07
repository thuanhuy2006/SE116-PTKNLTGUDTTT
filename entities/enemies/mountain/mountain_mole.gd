@tool
class_name MountainMole
extends ForestEnemy

## Chuột chũi (map Núi) – Vừa · Đào đất. Hai đòn:
## - ĐÀO ĐẤT (Foxy ở xa): chui xuống (không đánh trúng được), gò đất chạy theo Foxy tối đa `dig_time` giây, dừng lại –
##   vòng đỏ tại chỗ `lock_time` giây – rồi trồi lên cào trong `erupt_radius` m. Trồi xong đứng sõng `exposed_time` giây.
## - CÀO (Foxy áp sát): vồ 2 tay tầm gần, vòng đỏ trước mặt.
## Luôn trồi ở đúng chỗ gò đất (không dịch chuyển tới chân Foxy): chạy ra khỏi vòng đỏ là né.

enum Move { CLAW, DIG }

@export var claw_trigger := 2.6
@export var claw_reach := 1.3
@export var dig_speed := 7.5
@export var dig_time := 1.8
@export var lock_time := 0.55
@export var erupt_radius := 1.8
@export var exposed_time := 0.9

const SINK := -1.6
const DIRT := Color(0.42, 0.36, 0.32)

var _cur_move: Move = Move.DIG
var _phase := 0
var _phase_t := 0.0
var _hit := false
var _under := false
var _mound: MeshInstance3D


func _init() -> void:
	display_name = "Chuột chũi"
	model_path = "res://assets/models/enemies/mountain/mole/mole.glb"
	size_class = SizeClass.MEDIUM
	max_hp = 40.0
	damage = 10
	move_speed = 3.4
	turn_speed = 8.0
	attack_range = 7.5
	windup_time = 0.5
	recover_time = 0.8
	detect_radius = 9.0
	patrol_radius = 2.5
	knockback_strength = 5.0


func body_radius() -> float:
	return 0.45

func body_height() -> float:
	return 1.15


func attack_anim_time() -> float:
	return 0.5


func _build_visual() -> void:
	add_part(sphere(0.5), Color(0.28, 0.28, 0.34), Vector3(0, 0.55, 0), Vector3(0.9, 1.1, 0.85))
	for s in [-1, 1]:
		add_part(sphere(0.5), Color(0.8, 0.55, 0.6), Vector3(0.4 * s, 0.45, 0.35), Vector3.ONE * 0.3)


func _build_fx() -> void:
	_mound = MeshInstance3D.new()
	_mound.name = "DirtMound"
	var s := SphereMesh.new()
	s.radius = 0.75
	s.height = 0.7
	s.radial_segments = 9
	s.rings = 4
	_mound.mesh = s
	var m := StandardMaterial3D.new()
	m.albedo_color = DIRT
	m.roughness = 1.0
	_mound.material_override = m
	_mound.scale = Vector3(1.1, 0.6, 1.5)
	_mound.visible = false
	add_child(_mound)


## Đang ở dưới đất (không nhận đòn)
func is_underground() -> bool:
	return _under


func _windup_start() -> void:
	super()
	_cur_move = Move.CLAW if _to_player().length() < claw_trigger else Move.DIG


func _windup_update(delta: float) -> void:
	super(delta)
	var k := clampf(_state_time / maxf(windup_time, 0.01), 0.0, 1.0)
	if _cur_move == Move.CLAW:
		var r := claw_reach * (0.4 + 0.6 * k)
		_ring.position = forward() * _claw_offset() + Vector3.UP * 0.05
		_ring.scale = Vector3(r, 0.05, r)
	else:
		_ring.scale = Vector3(1, 0.05, 1) * (1.3 - 0.8 * k)


func _claw_offset() -> float:
	return 0.6 + scaled_radius()


func _attack_start() -> void:
	super()
	_ring.position = Vector3(0, 0.05, 0)
	_hit = false
	_next_phase(0)
	if _cur_move == Move.DIG:
		_play_fit(&"Dig", 0.45)
		_burst(DIRT, 8)


## Phát một clip vừa khít `secs` giây
func _play_fit(clip: StringName, secs: float) -> void:
	if anim and anim.has_animation(clip):
		play_once(clip, secs, anim.get_animation(clip).length / secs)


func _attack_update(delta: float) -> Vector3:
	velocity.x = 0.0
	velocity.z = 0.0
	if _cur_move == Move.CLAW:
		if not _hit and _state_time >= 0.18:
			_hit = true
			try_hit_player(claw_reach, -1, global_position + forward() * _claw_offset())
		if _state_time >= 0.5:
			end_attack()
		return Vector3.ZERO
	_phase_t += delta
	match _phase:
		0:  # chui xuống
			body_pivot.position.y = lerpf(0.0, SINK, clampf(_phase_t / 0.45, 0.0, 1.0))
			if _phase_t >= 0.45:
				_set_under(true)
				_next_phase(1)
		1:  # gò đất chạy theo Foxy
			body_pivot.position.y = SINK
			var to := _to_player()
			if to.length() < 0.5 or _phase_t >= dig_time:
				_next_phase(2)
				_ring.visible = true
				_ring_mat.albedo_color.a = 0.85
			elif _ground_ahead(to.normalized()):
				var v := to.normalized() * dig_speed
				velocity.x = v.x
				velocity.z = v.z
				_mound.rotation.y = atan2(v.x, v.z)
				_mound.scale.y = 0.6 + 0.12 * sin(_phase_t * 26.0)
		2:  # vòng đỏ khóa tại chỗ
			var k := clampf(_phase_t / lock_time, 0.0, 1.0)
			_ring.scale = Vector3(erupt_radius, 0.05, erupt_radius) * (0.35 + 0.65 * k)
			_mound.scale = Vector3(1.1 + 0.3 * k, 0.6 + 0.4 * k, 1.5)
			if _phase_t >= lock_time:
				_erupt()
		3:  # trồi lên, đứng sõng
			body_pivot.position.y = lerpf(SINK, 0.0, clampf(_phase_t / 0.18, 0.0, 1.0))
			if _phase_t >= 0.3 + exposed_time:
				end_attack()
	return Vector3.ZERO


func _next_phase(p: int) -> void:
	_phase = p
	_phase_t = 0.0


func _erupt() -> void:
	_ring.visible = false
	_set_under(false)
	_next_phase(3)
	_play_fit(&"Emerge", 0.5)
	_burst(DIRT, 14)
	shake_camera(0.12)
	Sfx.play_3d(&"armor_break", global_position, -5.0, 0.1)
	try_hit_player(erupt_radius, -1, global_position)


func _set_under(on: bool) -> void:
	_under = on
	_hurt_area.collision_layer = 0 if on or not active else 16
	_mound.visible = on
	if on:
		_mound.scale = Vector3(1.1, 0.6, 1.5)
		_bar.visible = false
	else:
		_update_bar()


## Rời đòn bằng đường nào (choáng, chết, trận tạm dừng) cũng phải trồi lên mặt đất
func _set_state(s: State) -> void:
	if s != State.ATTACK:
		if _under:
			_set_under(false)
		if state == State.ATTACK:
			body_pivot.position.y = 0.0
			_ring.visible = false
		if s != State.WINDUP:
			_ring.position = Vector3(0, 0.05, 0)
	super(s)


func set_active(on: bool) -> void:
	if _under:
		_set_under(false)
		body_pivot.position.y = 0.0
	super(on)


func _anim_update(delta: float, speed: float) -> void:
	# Lúc đào đất, độ cao thân do code điều khiển
	if state == State.ATTACK and _cur_move == Move.DIG:
		if anim and _anim_lock > 0.0:
			_anim_lock -= delta
		elif anim and anim.current_animation != &"Idle":
			anim.speed_scale = 1.0
			anim.play(&"Idle")
		return
	super(delta, speed)
