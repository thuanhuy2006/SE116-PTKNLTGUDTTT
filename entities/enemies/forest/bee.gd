@tool
class_name InfectedBee
extends ForestEnemy

## Ong rừng (GDD 5.1.3) – Nhỏ · Bay, Bầy. Bay lượn quanh tổ theo đàn 3 – 4 con, báo đòn (rung, bay vọt lên)
## rồi bổ nhào chích xuống chỗ Foxy đứng. Sau cú bổ nhào ở sát đất ~0,8 s → thời điểm chém dễ nhất.
## Bay ở độ cao `hover_height` → nhát chém thường vừa với tới; nhảy chém trúng chắc.

@export var hover_height := 1.5
## Bay theo độ cao của Foxy (không theo mặt đất bên dưới) và luôn coi là với tới – quái bay quấy rối trong hố chạy lũ
## (đáy hố sâu, nước dâng: bay ngang tầm Foxy đang leo, không sà xuống đáy / dưới nước).
@export var track_player_height := false
@export var dive_speed := 10.0
@export var low_time := 0.8

var _wings: Array[MeshInstance3D] = []
var _dive_target := Vector3.ZERO
var _phase := 0           # 0 = bổ nhào, 1 = ở thấp, 2 = bay lên
var _stung := false
var _orbit := 0.0
var _alt := 0.0           # độ cao hiện tại so với mặt đất ở nhà


func _init() -> void:
	role = Role.PACK
	# 12/2026 (góp ý playtest): to hơn + dấu hiệu bị nhiễm (gân / viền tím, tinh thể trên lưng)
	visual_scale = 1.35
	infection = 1.0
	display_name = "Ong rừng"
	model_path = "res://assets/models/enemies/forest/bee/bee.glb"
	model_offset = Vector3(0, -0.38, 0)
	size_class = SizeClass.SMALL
	max_hp = 20.0
	damage = 5
	move_speed = 4.0
	attack_range = 4.5
	windup_time = 0.6
	recover_time = 1.2
	patrol_radius = 2.5
	detect_radius = 8.0
	knockback_strength = 4.0


func body_radius() -> float:
	return 0.25

func body_height() -> float:
	return 0.5


func hurt_offset_y() -> float:
	return 0.0


func uses_gravity() -> bool:
	return false


func _ready() -> void:
	super()
	if Engine.is_editor_hint():
		return
	_orbit = randf() * TAU
	_alt = hover_height
	$CollisionShape3D.disabled = true   # quái bay không chạm vách


func _build_visual() -> void:
	add_part(sphere(0.5), Color(1.0, 0.8, 0.15), Vector3(0, 0.25, 0), Vector3(0.42, 0.4, 0.62))
	for i in 2:
		add_part(box(Vector3(0.43, 0.42, 0.08)), Color(0.15, 0.1, 0.2), Vector3(0, 0.25, -0.05 - i * 0.16))
	add_part(sphere(0.5), Color(0.2, 0.12, 0.25), Vector3(0, 0.3, 0.3), Vector3.ONE * 0.3)
	add_part(cone(0.05, 0.25, 5), Color(0.15, 0.1, 0.2), Vector3(0, 0.2, -0.38), Vector3.ONE, Vector3(-PI / 2, 0, 0))
	for s in [-1, 1]:
		var w := add_part(box(Vector3(0.38, 0.02, 0.22)), Color(0.85, 0.9, 1.0), Vector3(0.22 * s, 0.48, 0.02))
		(w.material_override as StandardMaterial3D).transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		(w.material_override as StandardMaterial3D).albedo_color.a = 0.6
		_wings.append(w)
		add_part(sphere(0.04, 6), Color(1, 0.15, 0.25), Vector3(0.08 * s, 0.36, 0.42), Vector3.ONE, Vector3.ZERO, null, 1.5)
	add_crystal(Vector3(0, 0.48, -0.12), 0.18)


func _move(want: Vector3, delta: float) -> void:
	# bị Quạt thổi rơi / Búa hất / lốc nhấc: rơi theo trọng lực như quái đi bộ (ForestEnemy.weapon_react)
	if _airborne or _lift_t > 0.0:
		super(want, delta)
		return
	# Bay: tự điều khiển độ cao, không trọng lực
	var target_alt := hover_height
	if state == State.ATTACK:
		target_alt = _alt
	elif state == State.WINDUP:
		target_alt = hover_height + 0.5
	var ground := _ground_y()
	if state != State.ATTACK:
		_alt = move_toward(_alt, target_alt, 2.5 * delta)
	if _knock.length_squared() > 0.01:
		want = _knock
		_knock = _knock.move_toward(Vector3.ZERO, 20.0 * delta)
	if state != State.ATTACK:
		var cur := Vector3(velocity.x, 0, velocity.z).move_toward(want, 18.0 * delta)
		velocity = Vector3(cur.x, 0, cur.z)
		if want.length_squared() > 0.01 and _knock.length_squared() < 0.01:
			face(want)
	global_position.y = move_toward(global_position.y, ground + _alt, 6.0 * delta)
	move_and_slide()


func _ground_y() -> float:
	if track_player_height:
		var pl := _player if _player else _find_player()
		if pl:
			return pl.global_position.y
	var from := global_position + Vector3.UP * 0.5
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 8.0, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit.position.y if not hit.is_empty() else home.y


func _do_patrol(delta: float) -> Vector3:
	if _player_in_range(detect_radius) and _player_reachable():
		_set_state(State.CHASE)
		return Vector3.ZERO
	# Lượn vòng quanh tổ
	_orbit += delta * 0.9
	var p := home + Vector3(cos(_orbit), 0, sin(_orbit)) * patrol_radius
	var to := p - global_position
	to.y = 0.0
	return to.limit_length(1.0) * move_speed * 0.6


func _player_reachable() -> bool:
	if track_player_height:
		return _player != null
	return _player != null and absf(_player.global_position.y - _ground_y()) < 2.5


func _windup_start() -> void:
	super()
	if _player:
		_dive_target = _player.global_position


func _windup_update(delta: float) -> void:
	super(delta)
	# Giây cuối khóa chỗ bổ nhào (vòng đỏ đứng yên) → chạy ra khỏi vòng là né
	if _player and not windup_locked():
		_dive_target = _player.global_position
	_ring.global_position = Vector3(_dive_target.x, _dive_target.y + 0.05, _dive_target.z)
	_ring.scale = Vector3(0.9, 0.05, 0.9) * clampf(_state_time / windup_time, 0.2, 1.0)
	body_pivot.position.x = sin(_state_time * 60.0) * 0.04


func _attack_start() -> void:
	super()
	_phase = 0
	_stung = false
	_ring.position = Vector3(0, 0.05, 0)


func _attack_update(delta: float) -> Vector3:
	match _phase:
		0:
			var to := _dive_target + Vector3.UP * 0.5 - global_position
			if to.length() < 0.35 or _state_time > 0.9:
				_phase = 1
				_state_time = 0.0
				velocity = Vector3.ZERO
				_alt = 0.45
			else:
				velocity = to.normalized() * dive_speed
				face(to)
			if not _stung and try_hit_player(0.8, -1, global_position):
				_stung = true
			move_and_slide()
		1:
			velocity = Vector3.ZERO
			if _state_time > low_time:
				_phase = 2
				_state_time = 0.0
		2:
			_alt = move_toward(_alt, hover_height, 3.0 * delta)
			if _alt >= hover_height - 0.05:
				end_attack()
	return Vector3.ZERO


func _move_attack_override() -> bool:
	return true


func _physics_process(delta: float) -> void:
	if state == State.ATTACK and _freeze <= 0.0 and active:
		# Lúc bổ nhào tự đi theo đường thẳng, không qua _move
		_state_time += delta
		_player = _find_player()
		_flash_update(delta)
		_attack_update(delta)
		if _phase != 0:
			global_position.y = move_toward(global_position.y, _ground_y() + _alt, 6.0 * delta)
		_update_facing(delta)
		if model:
			_anim_update(delta, 0.0)
		else:
			_animate(delta, 0.0)
		return
	super(delta)


## Clip Stun của ong rơi xuống đất – ong tự giữ độ cao nên dùng Hurt; lúc ở sát đất / bay lên dùng Idle / Move
func anim_for_state(speed: float) -> StringName:
	if state == State.STUN:
		return &"Hurt"
	if state == State.ATTACK:
		return &"Attack" if _phase == 0 else (&"Idle" if _phase == 1 else &"Move")
	return &"Move" if speed > 0.6 else &"Idle"


func attack_anim_time() -> float:
	return 0.6


func _animate(delta: float, speed: float) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	for i in _wings.size():
		_wings[i].rotation.z = sin(t * 45.0) * 0.6 * (1 if i == 0 else -1)
	if state != State.DEAD:
		body_pivot.position.y = sin(t * 4.0 + _orbit) * 0.08
	body_pivot.rotation.x = 0.5 if (state == State.ATTACK and _phase == 0) else lerpf(body_pivot.rotation.x, 0.0, minf(delta * 6.0, 1.0))
