@tool
class_name DesertBeaconEye
extends ForestEnemy

## Mắt Hải Đăng (kẻ xâm lấn, 12/2026 – chưa có trong GDD) – Vừa · TIA QUÉT. Nhãn cầu khổng lồ trên 3 cà kheo đá, giữ
## khoảng cách `keep_dist`. Báo đòn: vệt đỏ ở góc bắt đầu + vệt mờ ở góc kết thúc (cung `sweep_deg` độ, chiều quét
## đổi luân phiên); rồi bắn TIA SÁT ĐẤT quét một vòng cung trong `sweep_time` giây – trúng mất `damage`.
## Né: NHẢY qua tia lúc nó quét tới, hoặc chui sát chân (tia bắt đầu từ `beam_min` m), hoặc nấp sau vách (tia bị chặn).
## Quét xong mắt nhắm lại nghỉ `recover_time` giây.

@export var beam_length := 11.0
@export var beam_min := 1.2
@export var sweep_deg := 150.0
@export var sweep_time := 1.2
@export var keep_dist := 6.0
@export var beam_height := 0.45

const BEAM_COLOR := Color(1.0, 0.82, 0.3)

var _dir := 1.0
var _a0 := 0.0
var _a1 := 0.0
var _prev := 0.0
var _hit := false
var _beam: MeshInstance3D
var _beam_mat: StandardMaterial3D
var _ghost: MeshInstance3D


func _init() -> void:
	display_name = "Mắt Hải Đăng"
	model_path = "res://assets/models/enemies/desert/beacon_eye/beacon_eye.glb"
	size_class = SizeClass.MEDIUM
	max_hp = 60.0
	damage = 15
	move_speed = 1.8
	turn_speed = 4.0
	attack_range = 10.0
	windup_time = 1.0
	recover_time = 1.4
	detect_radius = 12.0
	leash_radius = 18.0
	patrol_radius = 1.5
	knockback_immune = true


func body_radius() -> float:
	return 0.5

func body_height() -> float:
	return 1.4


func attack_anim_time() -> float:
	return sweep_time


func _build_visual() -> void:
	add_part(sphere(0.5), Color(0.95, 0.92, 0.85), Vector3(0, 1.0, 0), Vector3.ONE * 0.8)
	add_part(sphere(0.5), Color(1.0, 0.75, 0.2), Vector3(0, 1.0, 0.33), Vector3(0.35, 0.35, 0.12), Vector3.ZERO, null, 1.0)


func _build_fx() -> void:
	_beam = MeshInstance3D.new()
	_beam.name = "Beam"
	_beam.mesh = box(Vector3(1, 1, 1))
	_beam_mat = EnemyFx.unshaded(BEAM_COLOR, 0.85, true)
	_beam.material_override = _beam_mat
	_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beam.top_level = true
	_beam.visible = false
	add_child(_beam)
	_ghost = MeshInstance3D.new()
	_ghost.name = "BeamEnd"
	_ghost.mesh = box(Vector3(1, 1, 1))
	_ghost.material_override = EnemyFx.unshaded(EnemyFx.RED, 0.18)
	_ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ghost.top_level = true
	_ghost.visible = false
	add_child(_ghost)


## Giữ khoảng cách: xa thì tiến, gần thì lùi chậm
func _do_chase(delta: float) -> Vector3:
	var v := super(delta)
	if _player and state == State.CHASE:
		var to := _to_player()
		if to.length() < keep_dist - 1.5:
			v = -to.normalized() * move_speed
	return v


func _windup_start() -> void:
	super()
	ENEMY_SFX.act(self, ENEMY_SFX.POWER, 1.0, 0.0)
	_ring.visible = false
	_dir = -_dir
	_aim_angles()


func _aim_angles() -> void:
	var c := atan2(_to_player().x, _to_player().z) if _player else _facing
	var half := deg_to_rad(sweep_deg) * 0.5
	_a0 = c - half * _dir
	_a1 = c + half * _dir


func _windup_update(delta: float) -> void:
	super(delta)
	_ring.visible = false
	if not windup_locked():
		_aim_angles()
	var k := clampf(_state_time / maxf(windup_time, 0.01), 0.0, 1.0)
	_place(_beam, _a0, beam_length * (0.3 + 0.7 * k), 0.35)
	_beam_mat.albedo_color = Color(1, 0.2, 0.1, 0.35 + 0.3 * k)
	_beam.visible = shows_warn_lane()   # vệt báo góc quét – tắt 12/2026 (báo đòn bằng mắt tụ sáng + run)
	_place(_ghost, _a1, beam_length, 0.35)
	_ghost.visible = shows_warn_lane()
	_target_facing = _a0
	body_pivot.position.x = sin(_state_time * 50.0) * 0.03


func _attack_start() -> void:
	super()
	_hit = false
	_prev = _a0
	_ghost.visible = false
	_beam_mat.albedo_color = Color(BEAM_COLOR.r, BEAM_COLOR.g, BEAM_COLOR.b, 0.9)
	Sfx.play_3d(&"gun_kameha_charge", global_position, -4.0, 0.05)


func _attack_update(_delta: float) -> Vector3:
	velocity.x = 0.0
	velocity.z = 0.0
	var k := clampf(_state_time / maxf(sweep_time, 0.01), 0.0, 1.0)
	var a := lerp_angle(_a0, _a1, k)
	_target_facing = a
	_facing = a
	var reach := _beam_reach(a)
	_place(_beam, a, reach, 0.4 + 0.1 * sin(_state_time * 40.0))
	_beam.visible = true
	if not _hit and _player:
		_hit = _check_hit(_prev, a, reach)
	_prev = a
	if k >= 1.0:
		_beam.visible = false
		end_attack()
	return Vector3.ZERO


## Tia bị vách / vật cản (layer 1) chặn lại
func _beam_reach(a: float) -> float:
	var from := global_position + Vector3.UP * beam_height
	var dir := Vector3(sin(a), 0, cos(a))
	var q := PhysicsRayQueryParameters3D.create(from + dir * beam_min, from + dir * beam_length, 1)
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return from.distance_to(hit.position) if not hit.is_empty() else beam_length


## Foxy nằm giữa góc tia khung trước và khung này, trong tầm tia, không nhảy qua → trúng
func _check_hit(a_prev: float, a_now: float, reach: float) -> bool:
	var to := _player.global_position - global_position
	if absf(to.y) > 2.0:
		return false
	var flat := Vector2(to.x, to.z)
	var d := flat.length()
	if d < beam_min - 0.3 or d > reach + 0.4:
		return false
	var ap := atan2(to.x, to.z)
	var span := angle_difference(a_prev, a_now)
	var off := angle_difference(a_prev, ap)
	var slack := 0.45 / maxf(d, 0.5)           # bề ngang thân Foxy
	var inside := (off * signf(span) >= -slack) and (off * signf(span) <= absf(span) + slack)
	if not inside:
		return false
	if EnemyFx.player_airborne(self, _player, 0.55):
		return false
	hurt_player(damage)
	return true


func _place(mi: MeshInstance3D, a: float, length: float, width: float) -> void:
	var dir := Vector3(sin(a), 0, cos(a))
	var start := global_position + Vector3.UP * beam_height + dir * beam_min
	var l := maxf(length - beam_min, 0.1)
	mi.global_transform = Transform3D(Basis(Vector3.UP, a), start + dir * l * 0.5)
	mi.scale = Vector3(width, 0.25, l)


func _set_state(s: State) -> void:
	if s != State.WINDUP and s != State.ATTACK:
		if _beam:
			_beam.visible = false
		if _ghost:
			_ghost.visible = false
	super(s)
