@tool
class_name DesertScarab
extends ForestEnemy

## Bọ hung (GDD 5.1.4) – Nhỏ · Bầy. Đi đàn 6 – 8 con quanh tổ, thấy Foxy thì kéo cả đàn tới vây quanh.
## Báo đòn ngắn (cúi đầu, vòng đỏ nhỏ) rồi lăn húc một đoạn ngắn theo hướng đã khóa.
## Máu 2 nhát, bị chém thì ngắt đòn → dạy chém xoáy / hút rồi phẩy (Quạt) cả bầy.

@export var roll_speed := 8.0
@export var roll_time := 0.35
## Bán kính gọi cả đàn khi một con phát hiện Foxy (m)
@export var swarm_call_radius := 7.0

var _hit := false


func _init() -> void:
	role = Role.PACK
	display_name = "Bọ hung"
	model_path = "res://assets/models/enemies/desert/scarab/scarab.glb"
	model_scale = 0.9
	size_class = SizeClass.SMALL
	max_hp = 20.0
	damage = 5
	move_speed = 4.4
	turn_speed = 9.0
	attack_range = 2.0
	windup_time = 0.45
	recover_time = 0.8
	detect_radius = 7.0
	patrol_radius = 2.5
	knockback_strength = 6.5


func body_radius() -> float:
	return 0.32

func body_height() -> float:
	return 0.7


func attack_anim_time() -> float:
	return roll_time


func _build_visual() -> void:
	var shell := Color(0.18, 0.32, 0.42)
	add_part(sphere(0.5), shell, Vector3(0, 0.32, -0.05), Vector3(0.6, 0.45, 0.7))
	add_part(sphere(0.5), shell.darkened(0.3), Vector3(0, 0.3, 0.32), Vector3(0.35, 0.3, 0.3))
	add_part(sphere(0.5), Color(0.75, 0.6, 0.38), Vector3(0, 0.3, 0.7), Vector3.ONE * 0.45)


## Một con thấy Foxy thì cả đàn gần đó cùng lao tới (bầy)
func _on_detect() -> void:
	super()
	for e in get_tree().get_nodes_in_group("forest_enemy"):
		var s := e as DesertScarab
		if s == null or s == self or not s.active or s.is_dead():
			continue
		if s.state in [State.IDLE, State.PATROL] and s.global_position.distance_to(global_position) <= swarm_call_radius:
			s._set_state(State.CHASE)


## Quãng lăn thực tế (tốc độ giảm dần còn 40%) + tầm húc – độ dài vệt đỏ
func roll_reach() -> float:
	return roll_speed * roll_time * 0.7 + 1.0


func _windup_start() -> void:
	super()
	_ring.visible = false   # lăn thẳng: dùng vệt đỏ thay vòng


func _windup_update(delta: float) -> void:
	super(delta)
	_ring.visible = false
	var k := clampf(_state_time / maxf(windup_time, 0.01), 0.0, 1.0)
	show_lane(roll_reach(), body_radius() * 2.0 + 0.5, 0.3 + 0.7 * k, windup_locked())


func _attack_start() -> void:
	super()
	_hit = false


func _attack_update(_delta: float) -> Vector3:
	var f := forward()
	var k := 1.0 - clampf(_state_time / roll_time, 0.0, 1.0) * 0.6
	velocity.x = f.x * roll_speed * k
	velocity.z = f.z * roll_speed * k
	if not _hit and try_hit_player(1.0):
		_hit = true
	if _state_time >= roll_time:
		velocity.x *= 0.3
		velocity.z *= 0.3
		end_attack()
	return Vector3.ZERO
