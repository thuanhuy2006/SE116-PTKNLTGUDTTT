@tool
class_name DesertSandLizard
extends ForestEnemy

## Thằn lằn phun cát (GDD 5.1.4) – Vừa · Tầm xa. Đứng trên gờ / bãi rộng, giữ khoảng cách và phun cầu cát
## (`sand_orb.glb`) bay thẳng tới chỗ Foxy đứng lúc phun (nhìn thấy được, né được bằng lướt ngang).
## Foxy áp sát hơn `retreat_range` thì nhảy lùi (clip Backstep) rồi mới phun tiếp.
## Quạt (khi có): phẩy gió thổi bật cầu cát – `SandOrb.deflect()` đã sẵn để nối vào.

@export var orb_speed := 9.0
@export var orb_range := 12.0
@export var retreat_range := 3.5
@export var backstep_speed := 7.0
@export var backstep_time := 0.35
## Khoảng cách thằn lằn muốn giữ với Foxy
@export var keep_distance := 7.0

const ORB_MODEL := "res://assets/models/enemies/desert/sand_lizard/sand_orb.glb"

var _shot := false
var _aim := Vector3.ZERO
var _backstep := -1.0
var _back_dir := Vector3.ZERO
var _backstep_cd := 0.0


func _init() -> void:
	display_name = "Thằn lằn phun cát"
	model_path = "res://assets/models/enemies/desert/sand_lizard/sand_lizard.glb"
	model_scale = 1.2
	size_class = SizeClass.MEDIUM
	max_hp = 50.0
	damage = 10
	move_speed = 3.4
	turn_speed = 8.0
	attack_range = 9.0
	windup_time = 0.7
	recover_time = 1.3
	detect_radius = 11.0
	leash_radius = 14.0
	patrol_radius = 2.0
	knockback_strength = 4.5


func body_radius() -> float:
	return 0.45

func body_height() -> float:
	return 0.85


func attack_anim_time() -> float:
	return 0.5


func _build_visual() -> void:
	var skin := Color(0.62, 0.52, 0.36)
	add_part(sphere(0.5), skin, Vector3(0, 0.38, -0.1), Vector3(0.6, 0.45, 1.0))
	add_part(sphere(0.5), skin.lightened(0.1), Vector3(0, 0.55, 0.45), Vector3(0.5, 0.4, 0.5))
	add_part(cone(0.15, 0.9, 5), skin.darkened(0.2), Vector3(0, 0.3, -0.85), Vector3.ONE, Vector3(-PI / 2, 0, 0))


func _physics_process(delta: float) -> void:
	_backstep_cd = maxf(_backstep_cd - delta, 0.0)
	if _backstep >= 0.0 and active and state != State.DEAD and _freeze <= 0.0:
		_backstep += delta
		var k := 1.0 - clampf(_backstep / backstep_time, 0.0, 1.0)
		var v := _back_dir * backstep_speed * k
		if not _ground_ahead(_back_dir):
			v = Vector3.ZERO
		velocity.x = v.x
		velocity.z = v.z
		if not is_on_floor():
			velocity.y -= gravity * delta
		move_and_slide()
		_player = _find_player()
		if _player:
			face(_to_player())
		_update_facing(delta)
		if _backstep >= backstep_time:
			_backstep = -1.0
		return
	super(delta)


func _do_chase(delta: float) -> Vector3:
	var to := _to_player()
	var dist := to.length()
	# Foxy áp sát: nhảy lùi
	if _player and dist < retreat_range and _backstep_cd <= 0.0 and is_on_floor():
		_backstep = 0.0
		_backstep_cd = 2.0
		_back_dir = -to.normalized() if dist > 0.01 else -forward()
		play_once(&"Backstep", backstep_time)
		return Vector3.ZERO
	var v := super(delta)
	if state != State.CHASE:
		return v
	# Giữ khoảng cách: không lao vào sát như quái cận chiến
	if dist < keep_distance - 1.0:
		return -to.normalized() * move_speed * 0.6 + _separation() * move_speed * 0.4
	if dist < keep_distance + 1.0:
		return to.normalized().cross(Vector3.UP) * move_speed * 0.3 * (1.0 if (get_instance_id() % 2) == 0 else -1.0)
	return v


## Chỉ phun khi Foxy không quá sát (sát thì nhảy lùi trước)
func _can_start_attack() -> bool:
	return _to_player().length() >= retreat_range * 0.8


func _windup_start() -> void:
	super()
	if _player:
		_aim = _player.global_position


func _windup_update(delta: float) -> void:
	super(delta)
	var k := clampf(_state_time / maxf(windup_time, 0.01), 0.0, 1.0)
	_ring.scale = Vector3(1.0, 0.05, 1.0) * (0.3 + 0.6 * k)
	# Ngừng nhắm `windup_aim_lock` giây cuối → lướt ngang lúc này là né
	if _player and not windup_locked():
		_aim = _player.global_position
	# Vệt mảnh chỉ đường cầu cát sẽ bay
	var d := _aim - global_position
	d.y = 0.0
	show_lane(minf(d.length(), orb_range), 0.45, 0.3 + 0.7 * k, windup_locked(), 0.5)


func _attack_start() -> void:
	super()
	_shot = false
	Sfx.play_3d(&"enemy_spit", global_position, -1.5, 0.08)


func _attack_update(_delta: float) -> Vector3:
	velocity.x = 0.0
	velocity.z = 0.0
	if not _shot and _state_time >= 0.15:
		_shot = true
		_fire()
	if _state_time >= 0.5:
		end_attack()
	return Vector3.ZERO


func _fire() -> void:
	var from := global_position + Vector3.UP * 0.7 + forward() * 0.6
	var to := _aim + Vector3.UP * 0.6
	var orb := SandOrb.new()
	orb.name = "SandOrb"
	orb.owner_enemy = self
	orb.damage = damage
	orb.velocity = (to - from).normalized() * orb_speed
	orb.max_dist = orb_range
	var parent: Node = get_tree().current_scene if get_tree().current_scene else get_parent()
	parent.add_child(orb)
	orb.global_position = from


## Cầu cát: bay thẳng, chạm Foxy (≤ 0,6 m) thì trừ máu, chạm địa hình / quá tầm thì vỡ.
## `deflect(dir)` (cho Quạt sau này): đổi hướng bay, trúng quái thì quái mất máu.
class SandOrb:
	extends Node3D

	var owner_enemy: Node
	var damage := 10
	var velocity := Vector3.ZERO
	var max_dist := 12.0
	var deflected := false
	var _dist := 0.0
	var _spin: Node3D

	func _enter_tree() -> void:
		add_to_group("enemy_projectile")

	## Quạt phản (entities/enemies/projectile_deflect.gd): bay ngược về con đã bắn
	func fan_deflect(from: Vector3) -> void:
		if deflected:
			return
		var PD = load("res://entities/enemies/projectile_deflect.gd")
		var t: Vector3 = PD.target_for(get_tree(), owner_enemy, global_position)
		var dir := (t - global_position) if t != Vector3.INF else (global_position - from)
		dir.y = clampf(dir.y, -0.5, 0.5) if t == Vector3.INF else dir.y
		deflect(dir)
		PD.mark(self)

	func _ready() -> void:
		if ResourceLoader.exists(ORB_MODEL):
			var ps := load(ORB_MODEL) as PackedScene
			_spin = ps.instantiate() as Node3D
			_spin.scale = Vector3.ONE * 1.6
			add_child(_spin)
		else:
			var mi := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.2
			sm.height = 0.4
			mi.mesh = sm
			var m := StandardMaterial3D.new()
			m.albedo_color = Color(0.9, 0.75, 0.45)
			mi.material_override = m
			add_child(mi)
			_spin = mi

	func deflect(dir: Vector3) -> void:
		deflected = true
		velocity = dir.normalized() * velocity.length() * 1.3
		_dist = 0.0

	func _physics_process(delta: float) -> void:
		var step := velocity * delta
		var from := global_position
		var to := from + step
		_spin.rotate_x(delta * 12.0)
		var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1))
		if deflected:
			for e in get_tree().get_nodes_in_group("enemy"):
				var en := e as ForestEnemy
				if en and en.active and not en.is_dead() and Geometry3D.get_closest_point_to_segment(en.global_position + Vector3.UP * 0.5, from, to).distance_to(en.global_position + Vector3.UP * 0.5) < 0.9:
					en.take_hit(maxf(float(damage) * 3.0, 15.0), velocity.normalized())
					if not en.is_dead():
						en._react_stun(0.8)
					_pop()
					return
		else:
			for p in get_tree().get_nodes_in_group("player"):
				var pn := p as Node3D
				var c := pn.global_position + Vector3.UP * 0.6
				if pn and Geometry3D.get_closest_point_to_segment(c, from, to).distance_to(c) < 0.6:
					if is_instance_valid(owner_enemy) and not owner_enemy.call("is_dead"):
						owner_enemy.set("_player", pn)
						owner_enemy.call("hurt_player", damage)
					else:
						var h := pn.get_node_or_null("Health")
						if h:
							h.damage_light(damage, global_position)
					_pop()
					return
		if not hit.is_empty() or _dist >= max_dist:
			_pop()
			return
		global_position = to
		_dist += step.length()

	func _pop() -> void:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(0.92, 0.78, 0.5)
		var mesh := BoxMesh.new()
		mesh.size = Vector3.ONE * 0.12
		var parent := get_parent()
		for i in 6:
			var mi := MeshInstance3D.new()
			mi.mesh = mesh
			mi.material_override = m
			parent.add_child(mi)
			mi.global_position = global_position
			var dir := Vector3(randf_range(-1, 1), randf_range(0.2, 1.0), randf_range(-1, 1)).normalized()
			var t := mi.create_tween().set_parallel()
			t.tween_property(mi, "global_position", global_position + dir * 0.8, 0.25)
			t.tween_property(mi, "scale", Vector3.ZERO, 0.25)
			t.chain().tween_callback(mi.queue_free)
		queue_free()
