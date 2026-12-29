@tool
class_name DesertStormWisp
extends ForestEnemy

## Hồn bão nhỏ – do Linh thể bão cát triệu hồi (3 – 4 con). Bay là là, lượn vây quanh Foxy rồi lao ngắn húc.
## 1 nhát là tan. Quạt (khi có): hút hồn bão rồi phẩy vào Linh thể.

@export var dash_speed := 9.0
@export var dash_time := 0.3
@export var float_height := 0.6

var _hit := false


func _init() -> void:
	role = Role.PACK
	display_name = "Hồn bão"
	model_path = "res://assets/models/enemies/desert/sandstorm_wraith/storm_wisp.glb"
	model_scale = 1.2
	model_offset = Vector3(0, -0.1, 0)
	size_class = SizeClass.SMALL
	max_hp = 10.0
	damage = 5
	move_speed = 4.8
	turn_speed = 10.0
	attack_range = 2.4
	windup_time = 0.5
	recover_time = 0.9
	detect_radius = 14.0
	leash_radius = 18.0
	patrol_radius = 1.5
	knockback_strength = 7.0
	heal_drop_chance = 0.0
	sleep_distance = 0.0


func body_radius() -> float:
	return 0.25

func body_height() -> float:
	return 0.7


func attack_anim_time() -> float:
	return dash_time


func _build_visual() -> void:
	add_part(sphere(0.3), Color(0.85, 0.72, 0.5), Vector3(0, 0.45, 0))
	add_part(cone(0.22, 0.4, 6), Color(0.85, 0.72, 0.5), Vector3(0, 0.15, 0), Vector3.ONE, Vector3(PI, 0, 0))


func _ready() -> void:
	super()
	if not Engine.is_editor_hint() and model:
		model.position.y += float_height


## Quãng lao thực tế + tầm húc – độ dài vệt đỏ
func dash_reach() -> float:
	return dash_speed * dash_time + 0.9


func _windup_start() -> void:
	super()
	_ring.visible = false   # lao thẳng: dùng vệt đỏ thay vòng


func _windup_update(delta: float) -> void:
	super(delta)
	_ring.visible = false
	var k := clampf(_state_time / maxf(windup_time, 0.01), 0.0, 1.0)
	show_lane(dash_reach(), body_radius() * 2.0 + 0.5, 0.3 + 0.7 * k, windup_locked())


func _attack_start() -> void:
	super()
	_hit = false
	Sfx.play_3d(&"dash", global_position, -2.5, 0.08, 1.18)


func _attack_update(_delta: float) -> Vector3:
	var f := forward()
	velocity.x = f.x * dash_speed
	velocity.z = f.z * dash_speed
	if not _hit and try_hit_player(0.9):
		_hit = true
	if _state_time >= dash_time:
		velocity.x *= 0.2
		velocity.z *= 0.2
		end_attack()
	return Vector3.ZERO


## Không có Faint / Flee: tan thành cát
func _purify_model(_hit_dir: Vector3) -> void:
	ENEMY_SFX.act(self, ENEMY_SFX.MIST, 1.5, -6.0)
	DesertSandstoneGolem.dissolve(self, 0.5)
