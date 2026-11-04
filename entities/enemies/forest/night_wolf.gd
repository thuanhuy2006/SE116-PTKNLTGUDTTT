@tool
class_name NightWolf
extends ForestEnemy

## Sói đêm (GDD 5.1.3) – Tinh anh, chỉ có ban đêm trong khu ngày đêm (bật / tắt bằng NightSpawner).
## Đi theo cặp, vồ liên tục (`combo` lần), dưới 50% máu thì tru gọi `howl_rabbits` Thỏ nhiễm tới.
## Không bị đẩy lùi, không bị ngắt đòn.

@export var pounce_speed := 11.0
@export var pounce_time := 0.42
## Số cú vồ liên tiếp mỗi lượt
@export var combo := 2
@export var howl_rabbits := 2

var _hit := false
var _pounces := 0
var _howled := false
var _howling := 0.0
var _tail: MeshInstance3D
var _head: MeshInstance3D


func _init() -> void:
	display_name = "Sói đêm"
	model_path = "res://assets/models/enemies/forest/wolf/wolf.glb"
	model_scale = 1.3
	size_class = SizeClass.ELITE
	max_hp = 20.0
	damage = 4
	move_speed = 5.2
	turn_speed = 8.0
	attack_range = 4.0
	windup_time = 0.5
	recover_time = 0.9
	interruptible = false
	knockback_immune = true
	detect_radius = 10.0
	leash_radius = 16.0
	patrol_radius = 2.0
	heal_drop_chance = 1.0


func body_radius() -> float:
	return 0.5

func body_height() -> float:
	return 1.45


func attack_anim_time() -> float:
	return 0.45


func _build_visual() -> void:
	var fur := Color(0.3, 0.32, 0.42)
	add_part(sphere(0.5), fur, Vector3(0, 0.85, 0), Vector3(0.75, 0.7, 1.55))
	_head = add_part(sphere(0.5), fur.lightened(0.1), Vector3(0, 1.15, 0.85), Vector3(0.6, 0.55, 0.7))
	add_part(box(Vector3(0.28, 0.22, 0.45)), fur.lightened(0.2), Vector3(0, 1.05, 1.2))
	for s in [-1, 1]:
		add_part(cone(0.12, 0.3, 4), fur.darkened(0.2), Vector3(0.18 * s, 1.5, 0.78))
		add_part(sphere(0.06, 6), Color(1.0, 0.7, 0.1), Vector3(0.15 * s, 1.25, 1.12), Vector3.ONE, Vector3.ZERO, null, 2.5)
		for f in [-1, 1]:
			add_part(box(Vector3(0.16, 0.6, 0.18)), fur.darkened(0.3), Vector3(0.28 * s, 0.3, 0.5 * f))
	_tail = add_part(cone(0.16, 0.8, 5), fur.darkened(0.1), Vector3(0, 1.0, -0.9), Vector3.ONE, Vector3(-2.2, 0, 0))
	for i in 3:
		add_crystal(Vector3(0, 1.25, 0.35 - i * 0.35), 0.4, Vector3(-0.4, 0, 0))


func _attack_start() -> void:
	super()
	_pounces = 0
	_pounce()


func _pounce() -> void:
	_hit = false
	_state_time = 0.0
	if _player:
		face(_to_player())
		_facing = _target_facing
	var f := forward()
	velocity = Vector3(f.x * pounce_speed, 5.0, f.z * pounce_speed)
	_pounces += 1
	if anim and anim.has_animation(&"Attack"):
		anim.play(&"Attack")
		anim.seek(0.0, true)


func _attack_update(_delta: float) -> Vector3:
	if not _hit and try_hit_player(1.4):
		_hit = true
	if _state_time >= pounce_time and is_on_floor():
		velocity.x *= 0.2
		velocity.z *= 0.2
		if _pounces < combo and _player and _to_player().length() < attack_range * 1.6:
			_pounce()
		else:
			end_attack()
	return Vector3.ZERO


func _on_hit_reaction(_heavy: bool) -> void:
	if not _howled and hp <= max_hp * 0.5:
		_howled = true
		_howl.call_deferred()


## Tru gọi thỏ tới (GDD: tru gọi thỏ)
func _howl() -> void:
	get_tree().call_group("hud", "flash_message", "Sói đêm tru gọi bầy thỏ!", 1.6)
	play_once(&"Howl", 1.2)
	_burst(Color(1.0, 0.7, 0.2), 8)
	var script: Script = load("res://entities/enemies/forest/rabbit.gd")
	for i in howl_rabbits:
		var r: ForestEnemy = script.new()
		r.name = "HowlRabbit%d" % i
		get_parent().add_child(r)
		var a := randf() * TAU
		var p := global_position + Vector3(cos(a), 0.2, sin(a)) * 3.0
		r.global_position = p if _ground_at(p) else global_position + Vector3.UP * 0.2
		r.home = r.global_position
		r.detect_radius = 20.0
		r.spawn_in()


func _ground_at(p: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP, p + Vector3.DOWN * 2.0, 1)
	return not get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _animate(delta: float, speed: float) -> void:
	super(delta, speed)
	var t := Time.get_ticks_msec() / 1000.0
	_tail.rotation.y = sin(t * 5.0) * 0.4
	if state == State.WINDUP:
		body_pivot.position.y = -0.15
		body_pivot.rotation.x = 0.15
	elif state == State.ATTACK:
		body_pivot.rotation.x = -0.25 if velocity.y > 0.0 else 0.2
	else:
		body_pivot.rotation.x = lerpf(body_pivot.rotation.x, 0.0, minf(delta * 8.0, 1.0))
