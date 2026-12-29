@tool
class_name DesertDuneMaw
extends ForestEnemy

## Miệng Cồn Cát (kẻ xâm lấn, 12/2026 – chưa có trong GDD) – Vừa · Vùi cát, tầm gần + tầm xa.
## Cái miệng tròn răng xoáy với 4 cuống mắt, nằm dưới một GÒ CÁT, bò rất chậm. Foxy ở xa: phun 3 cục cát hình quạt
## (vệt đỏ báo hướng). Foxy lại gần trong `bite_radius`: vòng đỏ quanh nó rồi đớp lên từ gò cát – rất đau.
## KHẮC KIẾM (map Sa mạc → cần Quạt): còn gò cát thì Kiếm (và mọi thứ trừ Búa) chỉ gây `covered_mult` – chém sát gò
## lại đúng tầm đớp. Gió Quạt (đòn quạt / sóng gió / lốc) THỔI BAY gò cát: lộ thân, choáng `exposed_stun` giây, nhận
## `exposed_mult` sát thương trong `exposed_time` giây rồi cát phủ lại. Búa đập cũng làm cát tung (map sau).

@export var bite_radius := 2.8
@export var spit_range := 9.0
@export var orb_speed := 9.0
@export var spread_deg := 14.0
@export_group("Khắc chế")
@export var covered_mult := 0.15
@export var exposed_time := 4.0
@export var exposed_stun := 1.4
@export var exposed_mult := 1.5

const SAND := Color(0.85, 0.7, 0.45)

var _covered := true
var _uncover_t := 0.0
var _bite := false
var _done := false
var _aim := Vector3.ZERO
var _mound: MeshInstance3D
var _mound_tw: Tween


func _init() -> void:
	display_name = "Miệng Cồn Cát"
	model_path = "res://assets/models/enemies/desert/dune_maw/dune_maw.glb"
	size_class = SizeClass.MEDIUM
	max_hp = 70.0
	damage = 15
	move_speed = 1.5
	turn_speed = 5.0
	attack_range = 9.0
	windup_time = 0.8
	recover_time = 1.3
	detect_radius = 10.0
	leash_radius = 14.0
	patrol_radius = 1.5
	knockback_immune = true


func body_radius() -> float:
	return 0.6

func body_height() -> float:
	return 0.9


func attack_anim_time() -> float:
	return 0.45


func _build_visual() -> void:
	add_part(sphere(0.5), SAND, Vector3(0, 0.15, 0), Vector3(1.3, 0.35, 1.3))
	add_part(sphere(0.5), Color(0.7, 0.23, 0.32), Vector3(0, 0.55, 0.1), Vector3(0.5, 0.6, 0.5))


func _build_fx() -> void:
	_mound = MeshInstance3D.new()
	_mound.name = "SandMound"
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 1.0
	sm.radial_segments = 16
	sm.rings = 6
	sm.is_hemisphere = true
	_mound.mesh = sm
	var m := StandardMaterial3D.new()
	m.albedo_color = SAND
	m.roughness = 1.0
	_mound.material_override = m
	_mound.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mound)


func _ready() -> void:
	super()
	_apply_cover(1.0)


func _apply_cover(k: float) -> void:
	if _mound:
		# gò cát thấp ôm quanh chân – miệng + cuống mắt vẫn ló lên khỏi cát
		var r := scaled_radius() * 1.3
		_mound.scale = Vector3(r, scaled_height() * 0.28 * k + 0.01, r)
		_mound.visible = k > 0.02
	if model:
		model.position.y = model_offset.y - 0.18 * k     # vùi một phần thân trong cát


func _physics_process(delta: float) -> void:
	if not Engine.is_editor_hint() and active and not _covered and state != State.DEAD and state != State.STUN:
		_uncover_t -= delta
		if _uncover_t <= 0.0:
			_recover()
	super(delta)


func _windup_start() -> void:
	super()
	_bite = _to_player().length() <= bite_radius + maxf(total_scale() - 1.0, 0.0) * body_radius()
	_ring.visible = _bite
	if _player:
		_aim = _player.global_position


func _windup_update(delta: float) -> void:
	super(delta)
	var k := clampf(_state_time / maxf(windup_time, 0.01), 0.0, 1.0)
	if _bite:
		var r := (bite_radius + maxf(total_scale() - 1.0, 0.0) * body_radius()) * (0.3 + 0.7 * k)
		_ring.scale = Vector3(r, 0.05, r)
	else:
		_ring.visible = false
		if not windup_locked() and _player:
			_aim = _player.global_position
			face(_to_player())
		show_lane(spit_range, 0.7, 0.3 + 0.7 * k, windup_locked())


func _attack_start() -> void:
	super()
	_done = false


func _attack_update(_delta: float) -> Vector3:
	velocity.x = 0.0
	velocity.z = 0.0
	if not _done and _state_time >= 0.1:
		_done = true
		if _bite:
			_burst(SAND, 14)
			shake_camera(0.18)
			Sfx.play_3d(&"armor_break", global_position, -2.0, 0.1)
			try_hit_player(bite_radius)
		else:
			_spit()
	if _state_time >= 0.45:
		end_attack()
	return Vector3.ZERO


func _spit() -> void:
	Sfx.play_3d(&"enemy_spit", global_position, -1.5, 0.08)
	var from := global_position + Vector3.UP * 0.8 + forward() * 0.7
	var to := _aim + Vector3.UP * 0.6
	var dir := (to - from)
	dir.y = 0.0
	dir = dir.normalized() if dir.length() > 0.01 else forward()
	var parent: Node = get_tree().current_scene if get_tree().current_scene else get_parent()
	for k in [-1, 0, 1]:
		var orb := DesertSandLizard.SandOrb.new()
		orb.name = "SandOrb"
		orb.owner_enemy = self
		orb.damage = 10
		orb.velocity = dir.rotated(Vector3.UP, deg_to_rad(spread_deg * k)) * orb_speed
		orb.max_dist = spit_range + 2.0
		parent.add_child(orb)
		orb.global_position = from


# ---------- Khắc chế: gò cát / gió thổi bay cát ----------

func is_covered() -> bool:
	return _covered


func damage_multiplier(_hit_dir: Vector3) -> float:
	if not _covered:
		return exposed_mult
	if player_weapon() == W_HAMMER:
		return 1.0
	_burst(SAND, 5)
	return covered_mult


func take_hit(amount: float, hit_dir: Vector3) -> void:
	var w := player_weapon()
	super(amount, hit_dir)
	if w == W_FAN or w == W_HAMMER:
		uncover()


func apply_wind_impulse(_vel: Vector3 = Vector3.ZERO) -> void:
	uncover()


## Gió thổi bay gò cát: lộ thân, choáng
func uncover() -> void:
	if state == State.DEAD or not active:
		return
	_uncover_t = exposed_time
	if not _covered:
		return
	_covered = false
	if is_steady():
		return
	_release_token()
	_set_state(State.STUN)
	_burst(SAND, 18)
	Sfx.play_3d(&"armor_break", global_position, -3.0, 0.1)
	_tween_cover(0.0)


func _recover() -> void:
	_covered = true
	_burst(SAND, 10)
	_tween_cover(1.0)


func _tween_cover(to: float) -> void:
	if _mound_tw:
		_mound_tw.kill()
	var from := 0.0 if to > 0.5 else 1.0
	_mound_tw = create_tween()
	_mound_tw.tween_method(_apply_cover, from, to, 0.3 if to < 0.5 else 0.6)


func stun_duration() -> float:
	return exposed_stun if not _covered else super()
