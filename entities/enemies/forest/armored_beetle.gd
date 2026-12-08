@tool
class_name ArmoredBeetle
extends ForestEnemy

## Bọ giáp tím (GDD 5.1.3) – Vừa · Có giáp. Chậm, húc ngắn; mai tinh thể chắn đòn từ PHÍA TRƯỚC
## (nhận `front_armor` = 30% sát thương, tóe tia xanh, không bị đẩy). Quay người chậm → vòng ra sau lưng mà chém.
## Búa (khi quay lại map) phá giáp: đòn từ Foxy đang cầm búa luôn tính đủ sát thương.

@export_range(0.0, 1.0) var front_armor := 0.3
## Nửa góc (độ) phía trước được mai che
@export var armor_half_angle := 70.0
@export var ram_speed := 7.0
@export var ram_time := 0.4

var _hit := false
var _shell: MeshInstance3D
var _clang_cd := 0.0


func _init() -> void:
	role = Role.GUARD
	# 12/2026 (góp ý playtest): to hơn + dấu hiệu bị nhiễm (gân / viền tím, tinh thể trên lưng)
	visual_scale = 1.3
	infection = 1.0
	display_name = "Bọ giáp tím"
	model_path = "res://assets/models/enemies/forest/purple_beetle/purple_beetle.glb"
	model_scale = 1.15
	size_class = SizeClass.MEDIUM
	max_hp = 70.0
	damage = 10
	move_speed = 1.9
	turn_speed = 1.6
	attack_range = 2.2
	windup_time = 0.7
	recover_time = 1.1
	interruptible = false
	knockback_strength = 3.0
	patrol_radius = 1.5


func body_radius() -> float:
	return 0.6

func body_height() -> float:
	return 0.95


func attack_anim_time() -> float:
	return 0.5


func _build_visual() -> void:
	var body := Color(0.28, 0.2, 0.32)
	add_part(sphere(0.5), body, Vector3(0, 0.45, -0.1), Vector3(1.1, 0.7, 1.3))
	add_part(sphere(0.5), body.darkened(0.2), Vector3(0, 0.42, 0.62), Vector3(0.6, 0.45, 0.45))
	for s in [-1, 1]:
		add_part(sphere(0.06, 6), Color(1, 0.2, 0.3), Vector3(0.14 * s, 0.5, 0.82), Vector3.ONE, Vector3.ZERO, null, 1.5)
		add_part(cone(0.05, 0.35, 4), Color(0.7, 0.5, 0.95), Vector3(0.14 * s, 0.42, 0.95), Vector3.ONE, Vector3(1.4, 0, -0.35 * s))
		for i in 3:
			add_part(box(Vector3(0.5, 0.06, 0.06)), body.darkened(0.4), Vector3(0.45 * s, 0.18, 0.3 - i * 0.35), Vector3.ONE, Vector3(0, 0, -0.5 * s))
	# Mai tinh thể phía trước (giáp)
	_shell = add_part(sphere(0.5, 8), Color(0.62, 0.42, 0.95), Vector3(0, 0.62, 0.2), Vector3(1.05, 0.55, 0.9), Vector3(0.25, 0, 0), null, 0.5)
	_shell.add_to_group("infection")
	add_crystal(Vector3(-0.25, 0.92, 0.25), 0.3, Vector3(0.3, 0, 0.3))
	add_crystal(Vector3(0.25, 0.92, 0.25), 0.3, Vector3(0.3, 0, -0.3))
	add_crystal(Vector3(0, 0.98, 0.05), 0.38)


func _physics_process(delta: float) -> void:
	_clang_cd = maxf(_clang_cd - delta, 0.0)
	super(delta)


func damage_multiplier(hit_dir: Vector3) -> float:
	if _player and _player.get("current_weapon") == &"Hammer":
		return 1.0
	# hit_dir: hướng từ người đánh tới quái. Đánh từ trước mặt → hit_dir ngược với forward()
	var d := -hit_dir
	d.y = 0.0
	if d.length_squared() < 0.0001:
		return 1.0
	var ang := rad_to_deg(forward().angle_to(d.normalized()))
	if ang <= armor_half_angle:
		if _clang_cd <= 0.0:
			_clang_cd = 2.5
			get_tree().call_group("hud", "flash_message", "Mai giáp chặn đòn – vòng ra sau lưng!", 1.4)
		return front_armor
	return 1.0


## Quãng húc thực tế (tốc độ giảm tuyến tính về 0) + tầm húc – độ dài vệt đỏ
func ram_reach() -> float:
	return ram_speed * ram_time * 0.5 + 1.4


func _windup_start() -> void:
	super()
	_ring.visible = false   # húc thẳng: dùng vệt đỏ thay vòng


func _windup_update(delta: float) -> void:
	super(delta)
	_ring.visible = false
	var k := clampf(_state_time / maxf(windup_time, 0.01), 0.0, 1.0)
	show_lane(ram_reach(), body_radius() * 2.0 + 0.4, 0.3 + 0.7 * k, windup_locked())


func _attack_start() -> void:
	super()
	_hit = false


func _attack_update(_delta: float) -> Vector3:
	var f := forward()
	var k := 1.0 - clampf(_state_time / ram_time, 0.0, 1.0)
	velocity.x = f.x * ram_speed * k
	velocity.z = f.z * ram_speed * k
	if not _hit and try_hit_player(1.4):
		_hit = true
	if _state_time >= ram_time:
		end_attack()
	return Vector3.ZERO


func _animate(delta: float, speed: float) -> void:
	super(delta, speed)
	if state == State.WINDUP:
		body_pivot.rotation.x = -0.15
	elif state != State.ATTACK:
		body_pivot.rotation.x = lerpf(body_pivot.rotation.x, 0.0, minf(delta * 6.0, 1.0))
