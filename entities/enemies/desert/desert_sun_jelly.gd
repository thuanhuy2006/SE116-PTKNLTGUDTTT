@tool
class_name DesertSunJelly
extends ForestEnemy

## SỨA KHIÊN (đổi từ Sứa Nắng, 12/2026) – Nhỏ · HỖ TRỢ (Role.SUPPORT). Trôi lơ lửng sau đồng đội; cứ `shield_cd` s
## nối TIA SÁNG VÀNG (báo đòn: tia chập chờn) tới 1 quái chưa có khiên trong `shield_range` m (ưu tiên tinh anh / lớn,
## rồi máu tối đa cao) → quái đó nhận KHIÊN BONG BÓNG `shield_amount` (lớn / tinh anh `shield_amount_big`): hấp thụ
## sát thương, còn khiên thì KHÔNG bị đẩy, không bị choáng (ForestEnemy.add_shield). Tia nối giữ nguyên tới khi khiên
## vỡ → luôn thấy con nào đang được sứa nào nuôi khiên. Tối đa `max_shields` khiên cùng lúc. Sứa chết → mọi khiên nó
## tạo VỠ NGAY – cách duy nhất dừng sứa là hạ nó (không bị ngắt). Hiệu ứng: tia nối shader `support_beam`, bong bóng
## `support_shield` (ForestEnemy).
## Hết đồng đội: dùng lại CỘT NẮNG cũ – giữ khoảng cách `keep_distance`, vòng đỏ ở chỗ Foxy SẮP TỚI (đón đầu, khóa
## `windup_aim_lock` giây cuối), hết báo đòn thì cột sáng giáng xuống. Máu ít, trôi chậm: áp sát là hạ nhanh.

@export var keep_distance := 5.5
@export var beam_radius := 1.7
## Đón đầu: phần quãng Foxy sẽ chạy trong lúc báo đòn được cộng vào điểm nhắm (0 = nhắm thẳng chỗ đang đứng)
@export_range(0.0, 1.0) var lead_factor := 0.7
@export var lead_max := 3.0

@export_group("Khiên")
@export var shield_amount := 40.0
@export var shield_amount_big := 80.0
@export var shield_cd := 6.0
@export var shield_range := 9.0
@export var max_shields := 2

const SHIELD_COLOR := Color(1.0, 0.85, 0.35)

var _shield_t := 1.5
var _shield_target: ForestEnemy = null
var _shielded: Array = []
var _tethers := {}          # ForestEnemy → MeshInstance3D
var _forming: MeshInstance3D

var _target := Vector3.ZERO
var _struck := false
var _mark: MeshInstance3D
var _beam: MeshInstance3D
var _beam_mat: StandardMaterial3D


func _init() -> void:
	display_name = "Sứa Khiên"
	role = Role.SUPPORT
	support_back = 3.5
	support_flee = 4.0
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
	if _forming and s != State.WINDUP:
		_forming.visible = false


func _physics_process(delta: float) -> void:
	if not Engine.is_editor_hint() and active and state != State.DEAD:
		_shield_t -= delta
		_update_tethers()
	super(delta)


## Quái nhận khiên tiếp theo: chưa có khiên, trong tầm; ưu tiên tinh anh / lớn rồi máu tối đa cao
func _pick_shield_target() -> ForestEnemy:
	var best: ForestEnemy = null
	var best_score := -1.0
	for e in allies_near(shield_range):
		var fe := e as ForestEnemy
		if fe.shield_hp > 0.0:
			continue
		var score := fe.max_hp + (1000.0 if fe.size_class >= SizeClass.LARGE else 0.0)
		if score > best_score:
			best_score = score
			best = fe
	return best


func _active_shields() -> int:
	_shielded = _shielded.filter(func(e) -> bool: return is_instance_valid(e) and (e as ForestEnemy).has_shield_from(self))
	return _shielded.size()


func _can_start_attack() -> bool:
	if allies_near(12.0).is_empty():
		return true   # một mình: cột nắng
	return _shield_t <= 0.0 and _active_shields() < max_shields and _pick_shield_target() != null


## Tia nối sứa → từng quái đang giữ khiên của sứa
func _update_tethers() -> void:
	_active_shields()
	for k in _tethers.keys():
		if not is_instance_valid(k) or not _shielded.has(k):
			var mi: MeshInstance3D = _tethers[k]
			if is_instance_valid(mi):
				mi.queue_free()
			_tethers.erase(k)
	var from := global_position + Vector3.UP * (scaled_height() * 0.6)
	for e in _shielded:
		var fe := e as ForestEnemy
		if not _tethers.has(fe):
			_tethers[fe] = make_tether(Color(SHIELD_COLOR.r, SHIELD_COLOR.g, SHIELD_COLOR.b, 0.7), 0.045)
		update_tether(_tethers[fe], from, fe.global_position + Vector3.UP * fe.scaled_height() * 0.6,
				0.8 + 0.2 * sin(Time.get_ticks_msec() * 0.006))


## Sứa chết → mọi khiên nó tạo vỡ ngay
func _die(hit_dir: Vector3) -> void:
	for e in _shielded:
		if is_instance_valid(e) and (e as ForestEnemy).has_shield_from(self):
			(e as ForestEnemy).break_shield()
	_shielded.clear()
	for k in _tethers.keys():
		if is_instance_valid(_tethers[k]):
			(_tethers[k] as Node).queue_free()
	_tethers.clear()
	super(hit_dir)


## Một mình: giữ khoảng cách, lượn ngang, gọi cột nắng (kiểu Sứa Nắng cũ)
func _support_alone_chase(to: Vector3, dist: float) -> Vector3:
	if _try_attack(dist):
		return Vector3.ZERO
	var v := to.normalized() * move_speed if dist > attack_range * 0.9 else Vector3.ZERO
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
	_shield_target = _pick_shield_target() if not allies_near(12.0).is_empty() else null
	if _shield_target:
		if _forming == null:
			_forming = make_tether(Color(SHIELD_COLOR.r, SHIELD_COLOR.g, SHIELD_COLOR.b, 0.5), 0.03)
		return
	if _mark == null:
		_mark = make_ground_ring(beam_radius)
	_target = _aim_point()
	_mark.visible = true


func _windup_update(delta: float) -> void:
	super(delta)
	_ring.visible = false
	if _shield_target:
		if not is_instance_valid(_shield_target) or _shield_target.is_dead():
			_shield_target = null
			_set_state(State.RECOVER)
			return
		set_tint(SHIELD_COLOR, 0.35 + 0.3 * sin(_state_time * 22.0))
		var k := clampf(_state_time / maxf(windup_time, 0.01), 0.0, 1.0)
		update_tether(_forming, global_position + Vector3.UP * (scaled_height() * 0.6),
				_shield_target.global_position + Vector3.UP * _shield_target.scaled_height() * 0.6, 0.3 + 0.7 * k, 1.0 - k)
		hide_alert()
		return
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
	if _shield_target:
		if not _struck and _state_time >= 0.08:
			_struck = true
			if is_instance_valid(_shield_target) and not _shield_target.is_dead():
				var big := _shield_target.size_class >= SizeClass.LARGE
				_shield_target.add_shield(shield_amount_big if big else shield_amount, self)
				_shielded.append(_shield_target)
				Sfx.play_3d(&"enemy_purify", global_position, -4.0, 0.08, 1.3)
			_shield_t = shield_cd
		if _state_time >= 0.4:
			_shield_target = null
			end_attack()
		return Vector3.ZERO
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
