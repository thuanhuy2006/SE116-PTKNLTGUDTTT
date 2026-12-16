@tool
class_name MountainEmberSalamander
extends ForestEnemy

## Kỳ Nhông Than (kẻ xâm lấn, 12/2026 – chưa có trong GDD) – Vừa · VỆT LỬA. Cào đất báo đòn (vòng đỏ đứt quãng đúng
## đường sẽ chạy, chừa khe `gap_deg` độ) rồi PHI VÒNG quanh chỗ Foxy đứng (bán kính `circle_radius`) để lại VỆT LỬA
## cháy `trail_life` giây – đứng trong lửa mất `trail_damage` mỗi `trail_tick` giây; chạm thân nó lúc đang phi cũng
## mất máu. Vòng lửa gần khép kín: thoát qua khe hở, hoặc NHẢY qua vệt lửa (lửa thấp). Phi xong nó nằm thở
## `recover_time` giây, nhận `tired_mult` sát thương. Đâm vào vách / tới mép vực thì dừng sớm.

@export var circle_radius := 4.2
@export var arc_deg := 300.0
@export var run_speed := 10.0
@export var trail_life := 3.5
@export var trail_damage := 5
@export var trail_tick := 0.5
@export var trail_step := 0.7
@export var tired_mult := 1.5

const FIRE := Color(1.0, 0.45, 0.12)

var _center := Vector3.ZERO
var _a0 := 0.0
var _dir := 1.0
var _travel := 0.0
var _last_drop := Vector3.INF
var _hit_body := false
var _marks: Array[MeshInstance3D] = []


func _init() -> void:
	display_name = "Kỳ Nhông Than"
	model_path = "res://assets/models/enemies/mountain/ember_salamander/ember_salamander.glb"
	size_class = SizeClass.MEDIUM
	max_hp = 70.0
	damage = 10
	move_speed = 3.6
	turn_speed = 9.0
	attack_range = 7.0
	windup_time = 0.9
	recover_time = 1.5
	detect_radius = 11.0
	leash_radius = 18.0
	patrol_radius = 2.5
	knockback_immune = true
	interruptible = false


func body_radius() -> float:
	return 0.45

func body_height() -> float:
	return 0.6


func attack_anim_time() -> float:
	return 0.45


func _build_visual() -> void:
	add_part(sphere(0.5), Color(0.17, 0.14, 0.12), Vector3(0, 0.3, 0), Vector3(0.6, 0.4, 1.3))
	for i in 4:
		add_part(cone(0.06, 0.3, 4), FIRE, Vector3(0, 0.55, 0.3 - 0.2 * i), Vector3.ONE, Vector3.ZERO, null, 1.5)


func _windup_start() -> void:
	super()
	_ring.visible = false
	_clear_marks()
	_dir = 1.0 if randf() < 0.5 else -1.0
	for i in 14:
		var m := EnemyFx.ground_disc(0.3, EnemyFx.RED, 0.5)
		add_child(m)
		_marks.append(m)
	_lock_circle()


## Tâm vòng = chỗ Foxy; điểm bắt đầu = chỗ kỳ nhông chiếu lên vòng tròn
func _lock_circle() -> void:
	if _player:
		_center = _player.global_position
	var rel := global_position - _center
	rel.y = 0.0
	_a0 = atan2(rel.z, rel.x) if rel.length() > 0.1 else randf() * TAU


func circle_point(a: float) -> Vector3:
	return _center + Vector3(cos(a), 0, sin(a)) * circle_radius


func _windup_update(delta: float) -> void:
	super(delta)
	_ring.visible = false
	if not windup_locked():
		_lock_circle()
	var arc := deg_to_rad(arc_deg)
	var k := clampf(_state_time / maxf(windup_time, 0.01), 0.0, 1.0)
	for i in _marks.size():
		var t := float(i) / float(_marks.size() - 1)
		var p := circle_point(_a0 + _dir * arc * t)
		_marks[i].visible = t <= 0.15 + 0.85 * k
		_marks[i].global_position = Vector3(p.x, EnemyFx.ground_y(self, p) + 0.05, p.z)
	face(circle_point(_a0 + _dir * 0.3) - global_position)


func _attack_start() -> void:
	super()
	_clear_marks()
	_travel = 0.0
	_last_drop = Vector3.INF
	_hit_body = false
	Sfx.play_3d(&"fan_tornado", global_position, -8.0, 0.1)


func attack_controls_velocity() -> bool:
	return true


func _attack_update(delta: float) -> Vector3:
	var arc_len := deg_to_rad(arc_deg) * circle_radius
	# đi theo tiếp tuyến + kéo về vòng tròn
	var a := _a0 + _dir * (_travel / circle_radius)
	var target := circle_point(a + _dir * 0.25)
	var to := target - global_position
	to.y = 0.0
	var v := to.normalized() * run_speed if to.length() > 0.05 else Vector3.ZERO
	velocity.x = v.x
	velocity.z = v.z
	face(v)
	_travel += run_speed * delta
	if _last_drop == Vector3.INF or global_position.distance_to(_last_drop) >= trail_step:
		_last_drop = global_position
		_drop_fire(global_position)
	if not _hit_body and try_hit_player(0.9):
		_hit_body = true
	if _travel >= arc_len or (_state_time > 0.15 and (is_on_wall() or not _ground_ahead(v.normalized() if v.length() > 0.1 else forward()))) \
			or _state_time > arc_len / run_speed + 0.6:
		velocity.x = 0.0
		velocity.z = 0.0
		end_attack()
	return Vector3.ZERO


func _drop_fire(at: Vector3) -> void:
	var f := FirePatch.new()
	f.owner_enemy = self
	f.life = trail_life
	f.damage = trail_damage
	f.tick = trail_tick
	EnemyFx.scene_parent(self).add_child(f)
	f.global_position = Vector3(at.x, EnemyFx.ground_y(self, at) + 0.02, at.z)


func damage_multiplier(_hit_dir: Vector3) -> float:
	return tired_mult if state == State.RECOVER else 1.0


func anim_for_state(speed: float) -> StringName:
	if state == State.RECOVER:
		return &"Stun"
	return super(speed)


func _clear_marks() -> void:
	for m in _marks:
		if is_instance_valid(m):
			m.queue_free()
	_marks.clear()


func _set_state(s: State) -> void:
	if state == State.WINDUP and s != State.WINDUP:
		_clear_marks()
	super(s)


## Một mảng lửa thấp trên đất: Foxy đứng trong (không nhảy) mất máu theo nhịp; tự tắt
class FirePatch:
	extends Node3D

	const RADIUS := 0.65

	var owner_enemy: Node
	var life := 3.5
	var damage := 5
	var tick := 0.5
	var _t := 0.0
	var _cd := 0.0
	var _flame: MeshInstance3D

	func _ready() -> void:
		var base := EnemyFx.ground_disc(RADIUS, Color(1.0, 0.3, 0.05), 0.55)
		base.top_level = false
		add_child(base)
		_flame = MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.05
		cm.bottom_radius = RADIUS * 0.7
		cm.height = 0.7
		cm.radial_segments = 6
		_flame.mesh = cm
		_flame.material_override = EnemyFx.unshaded(MountainEmberSalamander.FIRE, 0.8, true)
		_flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_flame.position.y = 0.35
		add_child(_flame)

	func _physics_process(delta: float) -> void:
		_t += delta
		if _cd > 0.0:
			_cd -= delta
		var fade := clampf((life - _t) / 0.6, 0.0, 1.0)
		_flame.scale = Vector3(1, 0.7 + 0.35 * sin(_t * 17.0 + position.x), 1) * maxf(fade, 0.05)
		if _t >= life:
			queue_free()
			return
		if _cd > 0.0:
			return
		var pl := EnemyFx.first_player(self)
		if pl == null:
			return
		var d := pl.global_position - global_position
		if Vector2(d.x, d.z).length() < RADIUS + 0.25 and d.y > -0.6 and not EnemyFx.player_airborne(self, pl, 0.5):
			_cd = tick
			EnemyFx.hurt(owner_enemy, pl, damage, global_position)
