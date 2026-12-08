@tool
class_name DesertScorpion
extends ForestEnemy

## Bọ cạp (GDD 5.1.4) – Vừa · Ẩn nấp. Nằm vùi dưới cát (chỉ thấy gò cát nhỏ, không đánh trúng được),
## Foxy tới gần `emerge_radius` thì chui lên (clip Emerge), rồi đuổi và chích đuôi tầm gần.
## Càng + mai phía trước chỉ nhận `front_armor` sát thương (như Bọ giáp) → vòng ra sau mà chém; búa luôn đủ ST.
## Ban đêm hung dữ hơn: báo đòn nhanh hơn, chích đau hơn, đuổi nhanh hơn.
## Mất dấu Foxy thì về chỗ cũ và vùi xuống cát lại.

@export var emerge_radius := 5.0
@export var emerge_time := 0.7
@export_range(0.0, 1.0) var front_armor := 0.3
@export var armor_half_angle := 60.0
@export var sting_reach := 2.1
@export var night_damage_bonus := 5
@export var night_speed_mult := 1.35
@export var night_windup_mult := 0.7

var _burrowed := true
var _emerging := -1.0
var _hit := false
var _clang_cd := 0.0
var _mound: MeshInstance3D
var _base_speed := 0.0
var _base_windup := 0.0
var _base_damage := 0


func _init() -> void:
	display_name = "Bọ cạp"
	model_path = "res://assets/models/enemies/desert/scorpion/scorpion.glb"
	model_scale = 1.15
	size_class = SizeClass.MEDIUM
	max_hp = 70.0
	damage = 10
	move_speed = 3.2
	turn_speed = 4.0
	attack_range = 2.0
	windup_time = 0.6
	recover_time = 1.0
	detect_radius = 8.0
	patrol_radius = 0.0
	interruptible = false
	knockback_strength = 3.5


func body_radius() -> float:
	return 0.55

func body_height() -> float:
	return 0.9


func attack_anim_time() -> float:
	return 0.45


func _build_visual() -> void:
	var shell := Color(0.32, 0.26, 0.4)
	add_part(sphere(0.5), shell, Vector3(0, 0.35, 0), Vector3(0.8, 0.45, 1.0))
	for s in [-1, 1]:
		add_part(sphere(0.5), shell.lightened(0.15), Vector3(0.35 * s, 0.35, 0.65), Vector3(0.3, 0.2, 0.4))
	add_part(cone(0.12, 0.8, 5), shell.darkened(0.2), Vector3(0, 0.8, -0.45), Vector3.ONE, Vector3(-0.6, 0, 0))


func _build_fx() -> void:
	# Gò cát đánh dấu chỗ bọ cạp vùi
	_mound = MeshInstance3D.new()
	_mound.name = "SandMound"
	var s := SphereMesh.new()
	s.radius = 0.7
	s.height = 0.5
	s.radial_segments = 10
	s.rings = 4
	_mound.mesh = s
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.86, 0.7, 0.45)
	m.roughness = 1.0
	_mound.material_override = m
	_mound.position.y = 0.0
	_mound.scale = Vector3(1.2, 0.5, 1.2)
	add_child(_mound)


func _ready() -> void:
	super()
	if Engine.is_editor_hint():
		return
	_base_speed = move_speed
	_base_windup = windup_time
	_base_damage = damage
	_set_burrowed(true, true)


func _physics_process(delta: float) -> void:
	_clang_cd = maxf(_clang_cd - delta, 0.0)
	_apply_night()
	if _emerging >= 0.0 and active and state != State.DEAD and _freeze <= 0.0:
		_emerging += delta
		var k := clampf(_emerging / emerge_time, 0.0, 1.0)
		body_pivot.position.y = lerpf(-1.0, 0.0, k)
		_mound.scale = Vector3(1.2, 0.5, 1.2) * (1.0 - k)
		if k >= 1.0:
			_emerging = -1.0
			_mound.visible = false
			_set_state(State.CHASE)
		_player = _find_player()
		if _player:
			face(_to_player())
		_update_facing(delta)
		return
	super(delta)


## Ban đêm hung dữ hơn (GDD)
func _apply_night() -> void:
	var dn := get_node_or_null("/root/DayNight")
	var night: bool = dn != null and dn.get("is_night")
	move_speed = _base_speed * (night_speed_mult if night else 1.0)
	windup_time = maxf(_base_windup * (night_windup_mult if night else 1.0), min_windup)
	damage = _base_damage + (night_damage_bonus if night else 0)


func _set_burrowed(on: bool, instant := false) -> void:
	_burrowed = on
	_hurt_area.collision_layer = 0 if on else (16 if active else 0)
	_mound.visible = true
	if on:
		_emerging = -1.0
		if instant:
			body_pivot.position.y = -1.0
			_mound.scale = Vector3(1.2, 0.5, 1.2)
		else:
			if anim and anim.has_animation(&"Burrow"):
				play_once(&"Burrow", 0.6)
			var t := create_tween().set_parallel()
			t.tween_property(body_pivot, "position:y", -1.0, 0.6)
			t.tween_property(_mound, "scale", Vector3(1.2, 0.5, 1.2), 0.6)
		_bar.visible = false


func set_active(on: bool) -> void:
	super(on)
	if _hurt_area and _burrowed:
		_hurt_area.collision_layer = 0


func _do_patrol(_delta: float) -> Vector3:
	if not _burrowed:
		return super(_delta)
	if _player_in_range(emerge_radius) and _player_reachable():
		_emerge()
	return Vector3.ZERO


func _emerge() -> void:
	_burrowed = false
	_hurt_area.collision_layer = 16
	_emerging = 0.0
	Sfx.play_3d(&"hammer_shockwave", global_position, -2.0, 0.08, 1.15)
	_burst(Color(0.9, 0.75, 0.5), 10)
	shake_camera(0.08)
	if anim and anim.has_animation(&"Emerge"):
		play_once(&"Emerge", emerge_time, anim.get_animation(&"Emerge").length / emerge_time)


func _do_return(delta: float) -> Vector3:
	var v := super(delta)
	if state == State.IDLE and not _burrowed:
		_set_burrowed(true)
	return v


func _anim_update(delta: float, speed: float) -> void:
	# Đang vùi / đang trồi: giữ nguyên độ cao thân do code điều khiển
	if _burrowed or _emerging >= 0.0:
		if anim and _anim_lock > 0.0:
			_anim_lock -= delta
		elif anim and anim.current_animation != &"Idle":
			anim.play(&"Idle")
		return
	super(delta, speed)


func damage_multiplier(hit_dir: Vector3) -> float:
	if _player and _player.get("current_weapon") == &"Hammer":
		return 1.0
	var d := -hit_dir
	d.y = 0.0
	if d.length_squared() < 0.0001:
		return 1.0
	if rad_to_deg(forward().angle_to(d.normalized())) <= armor_half_angle:
		if _clang_cd <= 0.0:
			_clang_cd = 2.5
			get_tree().call_group("hud", "flash_message", "Càng bọ cạp chặn đòn – vòng ra sau lưng!", 1.4)
		return front_armor
	return 1.0


func _attack_start() -> void:
	super()
	_hit = false


func _attack_update(_delta: float) -> Vector3:
	velocity.x = 0.0
	velocity.z = 0.0
	# Đuôi chích xuống ở ~40% clip
	if not _hit and _state_time >= 0.18:
		_hit = true
		var tip := global_position + forward() * 1.2
		try_hit_player(sting_reach * 0.6, -1, tip)
	if _state_time >= 0.45:
		end_attack()
	return Vector3.ZERO


func _windup_update(delta: float) -> void:
	super(delta)
	# Vòng đỏ đúng chỗ + tầm đuôi chích (tâm 1,2 m trước mặt, bán kính sting_reach × 0,6)
	_ring.position = forward() * 1.2 + Vector3.UP * 0.05
	var k := clampf(_state_time / maxf(windup_time, 0.01), 0.0, 1.0)
	_ring.scale = Vector3(1.0, 0.05, 1.0) * (sting_reach * 0.6) * (0.3 + 0.7 * k)


func _attack_start_ring_reset() -> void:
	_ring.position = Vector3(0, 0.05, 0)


func end_attack() -> void:
	_attack_start_ring_reset()
	super()
