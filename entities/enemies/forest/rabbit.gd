@tool
class_name InfectedRabbit
extends ForestEnemy

## Thỏ rừng (GDD 5.1.3) – Nhỏ · Cận chiến cơ bản. Đi qua lại, thấy Foxy thì nhảy vồ cắn.
## Dạy combo kiếm cơ bản: máu 2 nhát, bị chém thì ngắt đòn và văng ra.

@export var lunge_speed := 7.5
@export var lunge_time := 0.32

var _ears: Array[MeshInstance3D] = []
var _bit := false


func _init() -> void:
	role = Role.SKIRMISH
	# 12/2026 (góp ý playtest): to hơn + dấu hiệu bị nhiễm (gân / viền tím, tinh thể trên lưng)
	visual_scale = 1.4
	infection = 1.0
	display_name = "Thỏ rừng"
	model_path = "res://assets/models/enemies/forest/rabbit/rabbit.glb"
	size_class = SizeClass.SMALL
	max_hp = 20.0
	damage = 5
	move_speed = 4.2
	attack_range = 1.9
	windup_time = 0.45
	recover_time = 0.7
	patrol_radius = 3.0


func body_radius() -> float:
	return 0.32

func body_height() -> float:
	return 0.8


func attack_anim_time() -> float:
	return 0.42


func _build_visual() -> void:
	var fur := Color(0.86, 0.84, 0.88)
	add_part(sphere(0.5), fur, Vector3(0, 0.36, 0), Vector3(0.62, 0.55, 0.8))
	add_part(sphere(0.5), fur, Vector3(0, 0.62, 0.3), Vector3.ONE * 0.42)
	for s in [-1, 1]:
		var ear := add_part(box(Vector3(0.09, 0.42, 0.05)), Color(0.92, 0.88, 0.92), Vector3(0.09 * s, 0.95, 0.25), Vector3.ONE, Vector3(-0.25, 0, 0.15 * s))
		_ears.append(ear)
		add_part(sphere(0.05, 6), Color(1, 0.15, 0.25), Vector3(0.11 * s, 0.68, 0.48), Vector3.ONE, Vector3.ZERO, null, 1.5)
	add_part(sphere(0.12, 6), Color(1, 1, 1), Vector3(0, 0.42, -0.4))
	add_crystal(Vector3(0, 0.62, -0.08), 0.28, Vector3(-0.3, 0, 0))
	add_crystal(Vector3(0.12, 0.55, -0.2), 0.2, Vector3(-0.5, 0, 0.4))


## Quãng vồ thực tế + tầm cắn (độ dài vệt đỏ báo hướng vồ)
func lunge_reach() -> float:
	return lunge_speed * lunge_time + 0.95


func _windup_start() -> void:
	super()
	_ring.visible = false   # đòn vồ thẳng: dùng vệt đỏ thay vòng


func _windup_update(delta: float) -> void:
	super(delta)
	_ring.visible = false
	var k := clampf(_state_time / maxf(windup_time, 0.01), 0.0, 1.0)
	show_lane(lunge_reach(), body_radius() * 2.0 + 0.5, 0.3 + 0.7 * k, windup_locked())


func _attack_start() -> void:
	super()
	_bit = false
	var dir := forward()
	velocity.x = dir.x * lunge_speed
	velocity.z = dir.z * lunge_speed
	velocity.y = 4.0


func _attack_update(_delta: float) -> Vector3:
	if not _bit and try_hit_player(0.95):
		_bit = true
	if _state_time >= lunge_time and is_on_floor():
		velocity.x *= 0.3
		velocity.z *= 0.3
		end_attack()
	return Vector3.ZERO


func _animate(delta: float, speed: float) -> void:
	super(delta, speed)
	var t := Time.get_ticks_msec() / 1000.0
	# Chạy kiểu thỏ: nảy cao hơn
	if speed > 0.5 and state != State.ATTACK:
		body_pivot.position.y = absf(sin(t * 12.0)) * 0.22
	for i in _ears.size():
		_ears[i].rotation.x = -0.25 + sin(t * 6.0 + i) * 0.12
	if state == State.WINDUP:
		body_pivot.scale = Vector3(1.1, 0.8, 1.1)
	else:
		body_pivot.scale = body_pivot.scale.lerp(Vector3.ONE, minf(delta * 10.0, 1.0))
