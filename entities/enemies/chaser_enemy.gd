class_name ChaserEnemy
extends CharacterBody3D

## Sinh vật nhiễm đuổi theo mục tiêu gần nhất (Foxy hoặc Echo) trong tầm phát hiện.
## Chạm Foxy: Foxy mất 1 máu và bị đẩy lùi. Chạm Echo: Echo biến mất.
## Không bị đánh bại bằng quật đuôi (bị tinh thể bọc), chỉ bị đẩy lùi và choáng.
## Dùng cho Thỏ nhiễm (chạy trên đất) và Cú nhiễm (bay, chỉ hoạt động ban đêm).

@export var speed := 4.0
@export var detect_radius := 7.0
## Đã đuổi theo thì chỉ bỏ cuộc khi mục tiêu xa hơn khoảng này
@export var lose_radius := 12.0
## Rời xa điểm canh quá khoảng này thì bỏ cuộc quay về
@export var leash_radius := 16.0
@export var night_only := false
@export var flying := false
@export var gravity := 24.0
@export var body_mesh: Node3D
## Bắt được Echo thì đứng "đánh hơi" chỗ đó bao lâu (bỏ qua mọi mục tiêu) rồi mới quay về
@export var sniff_time := 0.0
## Quái chỉ hoạt động ban đêm: cần bao nhiêu giây sau khi trời tối mới tỉnh hẳn
@export var wake_delay := 0.0

var home := Vector3.ZERO
var _stun := 0.0
var _hit_cd := 0.0
var _target: Node3D
var _sniff := 0.0
var _wake_left := 0.0


func _ready() -> void:
	home = global_position
	add_to_group("tail_hittable")
	add_to_group("enemy")
	DayNight.time_changed.connect(func(n: bool):
		if n:
			_wake_left = wake_delay)


func is_awake() -> bool:
	return not night_only or (DayNight.is_night and _wake_left <= 0.0)


func _physics_process(delta: float) -> void:
	_hit_cd = maxf(_hit_cd - delta, 0.0)
	_wake_left = maxf(_wake_left - delta, 0.0)
	if body_mesh:
		body_mesh.scale = body_mesh.scale.lerp(Vector3.ONE if is_awake() else Vector3(1, 0.6, 1), 0.1)
	if _sniff > 0.0:
		_sniff -= delta
		velocity.x = 0.0
		velocity.z = 0.0
		_apply_gravity(delta)
		move_and_slide()
		return
	if _stun > 0.0:
		_stun -= delta
		velocity.x = move_toward(velocity.x, 0, 20 * delta)
		velocity.z = move_toward(velocity.z, 0, 20 * delta)
		_apply_gravity(delta)
		move_and_slide()
		return

	var goal := home
	_target = _pick_target() if is_awake() else null
	if _target:
		goal = _target.global_position
	var to := goal - global_position
	to.y = 0
	var dist := to.length()
	var v := Vector3.ZERO
	if dist > 0.15:
		v = to / dist * (speed if _target else speed * 0.6)
	velocity.x = v.x
	velocity.z = v.z
	_apply_gravity(delta)
	if flying:
		velocity.y = (home.y - global_position.y) * 4.0
	move_and_slide()

	if _target and _hit_cd <= 0.0:
		var d := _target.global_position - global_position
		if Vector2(d.x, d.z).length() < 1.0 and absf(d.y) < 1.6:
			_strike(_target)


func _pick_target() -> Node3D:
	# Giữ mục tiêu cũ nếu vẫn còn trong tầm bám đuổi
	if _target and is_instance_valid(_target) and _target.is_inside_tree() \
			and (_target.is_in_group("player") or _target.is_in_group("echo")) \
			and global_position.distance_to(_target.global_position) < lose_radius \
			and Vector2(_target.global_position.x - home.x, _target.global_position.z - home.z).length() <= leash_radius:
		return _target
	var best: Node3D = null
	var best_d := detect_radius
	var cands: Array = get_tree().get_nodes_in_group("player") + get_tree().get_nodes_in_group("echo")
	for c in cands:
		var n := c as Node3D
		if n == null:
			continue
		if Vector2(n.global_position.x - home.x, n.global_position.z - home.z).length() > leash_radius:
			continue
		var d := global_position.distance_to(n.global_position)
		if d < best_d:
			best_d = d
			best = n
	return best


func _strike(t: Node3D) -> void:
	_hit_cd = 1.0
	if t is Echo:
		t.hit()
		if sniff_time > 0.0:
			_sniff = sniff_time
			_target = null
			velocity = Vector3.ZERO
			return
	else:
		var h = t.get_node_or_null("Health")
		if h:
			h.damage(1, global_position)
	# lùi lại một chút sau cú lao
	var back := global_position - t.global_position
	back.y = 0
	velocity = back.normalized() * 4.0
	_stun = 0.4


func _apply_gravity(delta: float) -> void:
	if flying:
		return
	if not is_on_floor():
		velocity.y -= gravity * delta
	else:
		velocity.y = 0.0


func on_tail_hit(from: Vector3, _from_echo: bool) -> void:
	var away := global_position - from
	away.y = 0
	velocity = away.normalized() * 7.0
	_stun = 0.6
