@tool
class_name DesertSunJelly
extends ForestEnemy

## Sứa Nắng (kẻ xâm lấn, 12/2026 – chưa có trong GDD) – Nhỏ · Tầm xa, đòn vùng trễ. Con sứa trôi lơ lửng trên cát,
## giữ khoảng cách `keep_distance` và gọi CỘT NẮNG: vòng đỏ hiện ở chỗ Foxy SẮP TỚI (đón đầu theo hướng chạy,
## khóa `windup_aim_lock` giây cuối), hết báo đòn thì cột sáng giáng xuống vòng đó. Đứng yên / chạy thẳng là dính –
## đổi hướng hoặc lướt ra khỏi vòng. Máu ít, trôi chậm: áp sát là hạ nhanh.

@export var keep_distance := 5.5
@export var beam_radius := 1.7
## Đón đầu: phần quãng Foxy sẽ chạy trong lúc báo đòn được cộng vào điểm nhắm (0 = nhắm thẳng chỗ đang đứng)
@export_range(0.0, 1.0) var lead_factor := 0.7
@export var lead_max := 3.0

var _target := Vector3.ZERO
var _struck := false
var _mark: MeshInstance3D
var _beam: MeshInstance3D
var _beam_mat: StandardMaterial3D


func _init() -> void:
	display_name = "Sứa Nắng"
	model_path = "res://assets/models/enemies/desert/sun_jelly/sun_jelly.glb"
	size_class = SizeClass.SMALL
	max_hp = 30.0
	damage = 10
	move_speed = 2.4
	turn_speed = 6.0
	attack_range = 9.0
	windup_time = 1.0
	recover_time = 1.4
	detect_radius = 11.0
	leash_radius = 14.0
	patrol_radius = 2.5
	knockback_strength = 6.5


func body_radius() -> float:
	return 0.4

func body_height() -> float:
	return 1.2


func attack_anim_time() -> float:
	return 0.5


func _build_visual() -> void:
	add_part(sphere(0.5), Color(0.92, 0.55, 0.25), Vector3(0, 0.8, 0), Vector3(0.75, 0.55, 0.75))
	add_part(sphere(0.5), Color(1.0, 0.8, 0.3), Vector3(0, 0.66, 0), Vector3.ONE * 0.3, Vector3.ZERO, null, 1.5)


func _set_state(s: State) -> void:
	super(s)
	if _mark and s != State.WINDUP and s != State.ATTACK:
		_mark.visible = false


func _do_chase(delta: float) -> Vector3:
	var v := super(delta)
	if state != State.CHASE:
		return v
	var to := _to_player()
	var dist := to.length()
	# Giữ khoảng cách: lùi khi Foxy áp sát, lượn ngang khi vừa tầm
	if dist < keep_distance - 1.0:
		return -to.normalized() * move_speed * 0.8 + _separation() * move_speed * 0.4
	if dist < keep_distance + 1.0:
		return to.normalized().cross(Vector3.UP) * move_speed * 0.45 * (1.0 if (get_instance_id() % 2) == 0 else -1.0)
	return v


func _aim_point() -> Vector3:
	if _player == null:
		return _target
	var p := _player.global_position
	var body := _player as CharacterBody3D
	if body and lead_factor > 0.0:
		var vel := Vector3(body.velocity.x, 0, body.velocity.z)
		var lead := vel * maxf(windup_time - _state_time, 0.0) * lead_factor
		if lead.length() > lead_max:
			lead = lead.normalized() * lead_max
		p += lead
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 1.5, p + Vector3.DOWN * 4.0, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit.position if not hit.is_empty() else Vector3(p.x, _player.global_position.y, p.z)


func _windup_start() -> void:
	super()
	_ring.visible = false
	if _mark == null:
		_mark = make_ground_ring(beam_radius)
	_target = _aim_point()
	_mark.visible = true


func _windup_update(delta: float) -> void:
	super(delta)
	_ring.visible = false
	if not windup_locked():
		_target = _aim_point()
	var k := clampf(_state_time / maxf(windup_time, 0.01), 0.0, 1.0)
	var r := beam_radius * (0.4 + 0.6 * k)
	_mark.global_position = _target + Vector3.UP * 0.06
	_mark.scale = Vector3(r, 0.05, r)


func _attack_start() -> void:
	super()
	_struck = false


func _attack_update(_delta: float) -> Vector3:
	velocity.x = 0.0
	velocity.z = 0.0
	if not _struck and _state_time >= 0.08:
		_struck = true
		_strike()
	if _state_time >= 0.5:
		end_attack()
	return Vector3.ZERO


func _strike() -> void:
	if _mark:
		_mark.visible = false
	_show_beam()
	shake_camera(0.1)
	Sfx.play_3d(&"enemy_spit", _target, -2.0, 0.1)
	if _player == null:
		return
	var d := _player.global_position - _target
	if absf(d.y) < 2.0 and Vector2(d.x, d.z).length() <= beam_radius:
		hurt_player(damage)


## Cột nắng: trụ sáng vàng giáng xuống vòng báo rồi thu lại
func _show_beam() -> void:
	if _beam == null:
		_beam = MeshInstance3D.new()
		_beam.name = "SunBeam"
		var cm := CylinderMesh.new()
		cm.top_radius = 1.0
		cm.bottom_radius = 1.0
		cm.height = 1.0
		cm.radial_segments = 16
		cm.cap_top = false
		_beam.mesh = cm
		_beam_mat = StandardMaterial3D.new()
		_beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_beam_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_beam_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_beam.material_override = _beam_mat
		_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_beam.top_level = true
		add_child(_beam)
	_beam.visible = true
	_beam.global_position = _target + Vector3.UP * 4.0
	_beam.scale = Vector3(beam_radius, 8.0, beam_radius)
	_beam_mat.albedo_color = Color(1.0, 0.85, 0.35, 0.75)
	var tw := create_tween().set_parallel()
	tw.tween_property(_beam, "scale", Vector3(0.05, 8.0, 0.05), 0.32).set_ease(Tween.EASE_IN)
	tw.tween_property(_beam_mat, "albedo_color:a", 0.0, 0.32)
	tw.chain().tween_callback(func() -> void: _beam.visible = false)
