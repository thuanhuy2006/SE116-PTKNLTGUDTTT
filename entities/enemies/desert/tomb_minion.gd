@tool
class_name TombMinion
extends ForestEnemy

## Quái hộ vệ Lăng Mộ được Pharaoh Khafra triệu hồi khi bật Khiên Cát ở 50% HP Giai đoạn 1.
## Hai biến thể sử dụng model sẵn có: Bọ Hung Cát (nhanh, cắn lao) & Bọ Cạp Cổ Mộ (trâu hơn, chích độc).

enum MinionKind { SCARAB, SCORPION }

const BOSS_VFX := preload("res://entities/enemies/desert/pharaoh_boss_vfx.gd")
const SCARAB_MODEL := "res://assets/models/enemies/desert/scarab/scarab.glb"
const SCORPION_MODEL := "res://assets/models/enemies/desert/scorpion/scorpion.glb"

const ARENA_MIN := Vector2(-16.5, -16.5)
const ARENA_MAX := Vector2(16.0, 16.5)

@export var minion_kind: MinionKind = MinionKind.SCARAB:
	set(v):
		minion_kind = v
		_apply_kind_stats()

@export var lunge_speed: float = 8.4

var _hit_dealt: bool = false
var _banished: bool = false
var _attack_dir: Vector3 = Vector3.FORWARD


func _init() -> void:
	lock_time = 0.36
	_apply_kind_stats()
	patrol_radius = 0.0
	detect_radius = 48.0
	turn_speed = 9.0
	knockback_strength = 4.5
	interruptible = true


func configure_kind(kind: MinionKind) -> void:
	minion_kind = kind


func _apply_kind_stats() -> void:
	if minion_kind == MinionKind.SCORPION:
		display_name = "Bọ Cạp Cổ Mộ"
		model_path = SCORPION_MODEL
		model_scale = 1.55
		size_class = SizeClass.MEDIUM
		max_hp = 80.0
		damage = 10
		move_speed = 3.9
		attack_range = 2.65
		windup_time = 0.58
		recover_time = 1.00
		lunge_speed = 7.2
	else:
		display_name = "Bọ Hung Cát"
		model_path = SCARAB_MODEL
		model_scale = 1.45
		size_class = SizeClass.SMALL
		max_hp = 50.0
		damage = 5
		move_speed = 5.1
		attack_range = 2.25
		windup_time = 0.42
		recover_time = 0.85
		lunge_speed = 8.8


func _ready() -> void:
	_apply_kind_stats()
	super()
	if Engine.is_editor_hint():
		return
	add_to_group(&"tomb_shield_minion")
	_configure_looping_animations()
	_player = _find_player()
	state = State.CHASE if _player != null else State.IDLE
	_state_time = 0.0
	if body_pivot != null:
		body_pivot.scale = Vector3(0.18, 0.08, 0.18)
		create_tween().tween_property(body_pivot, "scale", Vector3.ONE, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _configure_looping_animations() -> void:
	if anim == null:
		return
	for clip in [&"Idle", &"Move", &"Stun"]:
		if anim.has_animation(clip):
			anim.get_animation(clip).loop_mode = Animation.LOOP_LINEAR


func body_radius() -> float:
	return 0.65 if minion_kind == MinionKind.SCORPION else 0.52


func body_height() -> float:
	return 1.15 if minion_kind == MinionKind.SCORPION else 0.88


func attack_anim_time() -> float:
	return 0.48 if minion_kind == MinionKind.SCORPION else 0.40


func _build_visual() -> void:
	# Fallback procedural chỉ chạy nếu GLB không tải được
	var col := Color(0.55, 0.34, 0.16) if minion_kind == MinionKind.SCORPION else Color(0.18, 0.52, 0.48)
	add_part(sphere(0.45), col, Vector3(0, 0.45, 0), Vector3(1.1, 0.75, 1.3))


func _physics_process(delta: float) -> void:
	super(delta)
	if Engine.is_editor_hint() or _banished:
		return
	global_position.x = clampf(global_position.x, ARENA_MIN.x, ARENA_MAX.x)
	global_position.z = clampf(global_position.z, ARENA_MIN.y, ARENA_MAX.y)


func _do_return(_delta: float) -> Vector3:
	# Quái hộ vệ luôn bám sát người chơi trong phòng Boss, không quay về điểm spawn tự hồi máu
	_player = _find_player()
	if _player != null:
		state = State.CHASE
		_state_time = 0.0
	return Vector3.ZERO


func _windup_update(delta: float) -> void:
	super(delta)
	var pulse := 0.35 + 0.35 * sin(_state_time * 24.0)
	var col := BOSS_VFX.S1_SAND_GOLD if minion_kind == MinionKind.SCORPION else BOSS_VFX.S1_TURQUOISE
	warn_tint(col, pulse)


func _attack_start() -> void:
	super()
	_hit_dealt = false
	set_tint(Color.WHITE, 0.0)
	_attack_dir = forward()
	velocity.x = _attack_dir.x * lunge_speed
	velocity.z = _attack_dir.z * lunge_speed


func _attack_update(_delta: float) -> Vector3:
	var dur := attack_anim_time()
	var k := maxf(0.0, 1.0 - _state_time / maxf(dur, 0.01))
	velocity.x = _attack_dir.x * lunge_speed * k
	velocity.z = _attack_dir.z * lunge_speed * k
	var reach := 1.45 if minion_kind == MinionKind.SCORPION else 1.25
	if not _hit_dealt and _state_time >= dur * 0.25 and _state_time <= dur * 0.85:
		if try_hit_player(reach, damage):
			_hit_dealt = true
	if _state_time >= dur:
		end_attack()
	return Vector3.ZERO


func is_active_minion() -> bool:
	return not _banished and not is_dead() and state != State.DEAD


func banish_in_sand() -> void:
	if _banished:
		return
	_banished = true
	remove_from_group(&"tomb_shield_minion")
	state = State.DEAD
	collision_layer = 0
	collision_mask = 0
	_release_token()
	if is_inside_tree():
		var host: Node = get_parent() if get_parent() != null else self
		BOSS_VFX.spawn_spark_burst(
			host,
			global_position + Vector3(0.0, 0.7, 0.0),
			BOSS_VFX.S1_TURQUOISE,
			BOSS_VFX.S1_SAND_GOLD,
			8,
			1.8,
			2.6,
			0.35
		)
	var tw := create_tween()
	if body_pivot != null:
		tw.tween_property(body_pivot, "scale", Vector3(0.05, 0.05, 0.05), 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	else:
		tw.tween_interval(0.05)
	tw.tween_callback(queue_free)
