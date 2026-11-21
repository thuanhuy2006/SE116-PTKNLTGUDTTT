@tool
class_name DesertSandViper
extends ForestEnemy

## Rắn cát (bổ sung 11/2026, chưa có trong GDD) – Nhỏ · Lao mổ. Nằm cuộn, màu cát lẫn vào nền.
## Thấy Foxy thì trườn tới; trong tầm `strike_reach` thì cuộn mình gồng (vệt đỏ trên đất đúng hướng + độ dài
## cú mổ, `aim_lock_time` giây cuối khóa hướng) rồi phóng mổ thẳng một đoạn dài. Mổ xong nằm sõng
## `exposed_time` giây (nhận x1,5 sát thương) → né ngang rồi phản đòn.
## Dùng chung model với Rắn tro (`ash_adder.glb`), chỉ khác bảng màu.

@export var strike_reach := 4.5
@export var strike_time := 0.28
@export var aim_lock_time := 0.18
@export var exposed_time := 0.8
@export var exposed_mult := 1.5

var _hit := false
var _lane: MeshInstance3D
var _lane_mat: StandardMaterial3D


func _init() -> void:
	display_name = "Rắn cát"
	model_path = "res://assets/models/enemies/desert/sand_snake/sand_viper.glb"
	model_scale = 1.1
	size_class = SizeClass.SMALL
	max_hp = 30.0
	damage = 10
	move_speed = 3.8
	turn_speed = 7.0
	attack_range = 4.2
	windup_time = 0.6
	recover_time = 0.4
	detect_radius = 7.5
	patrol_radius = 2.0
	knockback_strength = 5.0


func body_radius() -> float:
	return 0.36

func body_height() -> float:
	return 0.8


func attack_anim_time() -> float:
	return strike_time + 0.15


func _build_visual() -> void:
	var skin := Color(0.6, 0.51, 0.41)
	add_part(sphere(0.5), skin, Vector3(0, 0.15, 0.1), Vector3(0.8, 0.3, 0.8))
	add_part(sphere(0.5), skin, Vector3(0, 0.45, -0.1), Vector3(0.22, 0.6, 0.22))
	add_part(sphere(0.5), skin.lightened(0.1), Vector3(0, 0.75, -0.25), Vector3(0.4, 0.25, 0.5))


func _build_fx() -> void:
	_lane = MeshInstance3D.new()
	_lane.name = "StrikeLane"
	var q := BoxMesh.new()
	q.size = Vector3(0.9, 0.02, 1.0)
	_lane.mesh = q
	_lane_mat = StandardMaterial3D.new()
	_lane_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_lane_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_lane_mat.albedo_color = Color(1, 0.15, 0.1, 0.4)
	_lane.material_override = _lane_mat
	_lane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lane.visible = false
	visual.add_child(_lane)


func _strike_speed() -> float:
	return strike_reach / strike_time


func _windup_start() -> void:
	super()
	_ring.visible = false
	_lane.visible = true
	_lane.scale = Vector3(1, 1, strike_reach)
	_lane.position = Vector3(0, 0.06, strike_reach * 0.5)


func _windup_update(_delta: float) -> void:
	var locked := _state_time >= windup_time - aim_lock_time
	set_tint(Color(1, 0.15, 0.1), 0.4 + 0.35 * sin(_state_time * 30.0))
	if _player and not locked:
		face(_to_player())
	_lane_mat.albedo_color.a = 0.75 if locked else 0.35
	body_pivot.position.x = sin(_state_time * 55.0) * 0.02


func _attack_start() -> void:
	super()
	_lane.visible = false
	_hit = false
	_target_facing = _facing


func _attack_update(_delta: float) -> Vector3:
	if _state_time < strike_time:
		var f := forward()
		velocity.x = f.x * _strike_speed()
		velocity.z = f.z * _strike_speed()
		if not _hit and try_hit_player(1.0):
			_hit = true
	else:
		# Nằm sõng sau cú mổ: thời điểm phản đòn
		velocity.x = 0.0
		velocity.z = 0.0
		if _state_time >= strike_time + exposed_time:
			end_attack()
	return Vector3.ZERO


func damage_multiplier(_hit_dir: Vector3) -> float:
	if state == State.ATTACK and _state_time >= strike_time:
		return exposed_mult
	return 1.0


## Sau cú mổ dùng Idle cho đỡ cứng (clip Attack chỉ dài bằng cú mổ)
func anim_for_state(speed: float) -> StringName:
	if state == State.ATTACK and _state_time >= strike_time + 0.15:
		return &"Idle"
	return super(speed)


func set_active(on: bool) -> void:
	super(on)
	if _lane:
		_lane.visible = false


func _set_state(s: State) -> void:
	if _lane and s != State.WINDUP:
		_lane.visible = false
	super(s)
