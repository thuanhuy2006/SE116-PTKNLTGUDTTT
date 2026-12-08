@tool
class_name DesertSandstormWraith
extends ForestEnemy

## Linh thể bão cát (GDD 5.1.4) – Tinh anh, chỉ hiện ban đêm (đặt trong `NightSpawner`).
## - Bão cát quanh mình: lúc bão đang cuộn (`storm_on_time`) chỉ nhận `storm_armor` sát thương và đứng gần
##   (< `storm_radius`) mất máu mỗi `storm_tick` giây. Bão tan `storm_off_time` giây → lúc dồn đòn.
##   (Quạt sau này: phẩy gió xua bão – gọi `disperse_storm()`.)
## - Đòn chính: lướt chém xuyên qua theo vệt đỏ trên đất (khóa hướng `aim_lock_time` giây cuối).
## - Dưới 70% và 35% máu: triệu hồi `summon_count` hồn bão nhỏ (clip Summon).
## Không bị đẩy lùi, không bị ngắt đòn.

@export var storm_radius := 2.6
@export var storm_on_time := 5.0
@export var storm_off_time := 4.0
@export var storm_tick := 1.0
@export_range(0.0, 1.0) var storm_armor := 0.35
@export var dash_speed := 13.0
@export var dash_time := 0.4
@export var aim_lock_time := 0.25
@export var summon_count := 3

const WISP_SCRIPT := "res://entities/enemies/desert/desert_storm_wisp.gd"

var storm_active := true
var _storm_time := 0.0
var _tick := 0.0
var _storm: Node3D
var _storm_mats: Array[StandardMaterial3D] = []
var _lane: MeshInstance3D
var _lane_mat: StandardMaterial3D
var _hit := false
var _summons_done := 0
var _summoning := 0.0


func _init() -> void:
	display_name = "Linh thể bão cát"
	model_path = "res://assets/models/enemies/desert/sandstorm_wraith/sandstorm_wraith.glb"
	model_scale = 1.35
	size_class = SizeClass.ELITE
	max_hp = 250.0
	damage = 15
	move_speed = 3.6
	turn_speed = 6.0
	attack_range = 5.0
	windup_time = 0.8
	recover_time = 1.3
	interruptible = false
	knockback_immune = true
	detect_radius = 11.0
	leash_radius = 18.0
	patrol_radius = 2.5
	heal_drop_chance = 1.0


func body_radius() -> float:
	return 0.6

func body_height() -> float:
	return 2.0


func attack_anim_time() -> float:
	return dash_time


func _build_visual() -> void:
	var sand := Color(0.8, 0.66, 0.46)
	add_part(sphere(0.5), sand, Vector3(0, 1.4, 0), Vector3(0.9, 0.8, 0.9))
	add_part(cone(0.5, 1.2, 8), sand.darkened(0.15), Vector3(0, 0.7, 0), Vector3.ONE, Vector3(PI, 0, 0))


func _build_fx() -> void:
	# Bão cát: 3 vòng xoáy trong suốt quay quanh thân
	_storm = Node3D.new()
	_storm.name = "Sandstorm"
	add_child(_storm)
	for i in 3:
		var mi := MeshInstance3D.new()
		var t := TorusMesh.new()
		t.inner_radius = storm_radius * (0.75 + i * 0.08)
		t.outer_radius = storm_radius * (0.85 + i * 0.08)
		t.rings = 20
		t.ring_segments = 4
		mi.mesh = t
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(0.92, 0.8, 0.55, 0.35)
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position.y = 0.4 + i * 0.6
		mi.scale = Vector3(1, 2.5, 1)
		mi.rotation.z = 0.12 * (i - 1)
		_storm.add_child(mi)
		_storm_mats.append(m)
	# Vệt đỏ báo hướng lướt chém
	_lane = MeshInstance3D.new()
	_lane.name = "DashLane"
	var q := BoxMesh.new()
	q.size = Vector3(1.4, 0.02, 1.0)
	_lane.mesh = q
	_lane_mat = StandardMaterial3D.new()
	_lane_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_lane_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_lane_mat.albedo_color = Color(1, 0.15, 0.1, 0.5)
	_lane.material_override = _lane_mat
	_lane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lane.visible = false
	visual.add_child(_lane)


func _physics_process(delta: float) -> void:
	if not Engine.is_editor_hint() and active and state != State.DEAD:
		_storm_update(delta)
	if _summoning > 0.0 and state != State.DEAD:
		_summoning -= delta
		velocity = Vector3.ZERO
		_update_facing(delta)
		if model:
			_anim_update(delta, 0.0)
		return
	super(delta)


func _storm_update(delta: float) -> void:
	_storm_time += delta
	if storm_active and _storm_time >= storm_on_time:
		disperse_storm()
	elif not storm_active and _storm_time >= storm_off_time:
		storm_active = true
		_storm_time = 0.0
		_set_storm_visible(true)
	_storm.rotate_y(delta * (5.0 if storm_active else 1.0))
	if storm_active and _player and not _asleep:
		_tick -= delta
		if _tick <= 0.0:
			_tick = storm_tick
			if _to_player().length() < storm_radius and absf(_player.global_position.y - global_position.y) < 2.0:
				hurt_player(5)


## Bão tan (hết giờ, hoặc Quạt phẩy gió sau này) – trong `storm_off_time` giây nhận đủ sát thương
func disperse_storm() -> void:
	storm_active = false
	_storm_time = 0.0
	_set_storm_visible(false)
	Sfx.play_3d(&"armor_break", global_position, 0.5, 0.05, 1.10)
	_burst(Color(0.95, 0.85, 0.6), 10)


func _set_storm_visible(on: bool) -> void:
	for m in _storm_mats:
		create_tween().tween_property(m, "albedo_color:a", 0.35 if on else 0.0, 0.4)


func damage_multiplier(_hit_dir: Vector3) -> float:
	return storm_armor if storm_active else 1.0


func _on_hit_reaction(_heavy: bool) -> void:
	var thresholds := [0.7, 0.35]
	if _summons_done < thresholds.size() and hp <= max_hp * thresholds[_summons_done]:
		_summons_done += 1
		_summon.call_deferred()


func _summon() -> void:
	if state == State.DEAD:
		return
	get_tree().call_group("hud", "flash_message", "Linh thể bão cát gọi hồn bão!", 1.6)
	_summoning = 1.0
	play_once(&"Summon", 1.0)
	Sfx.play_3d(&"fan_tornado", global_position, -1.5, 0.06, 1.15)
	_burst(Color(0.95, 0.8, 0.5), 12)
	var script: Script = load(WISP_SCRIPT)
	for i in summon_count:
		var w: ForestEnemy = script.new()
		w.name = "StormWisp%d" % i
		get_parent().add_child(w)
		var a := TAU * i / summon_count + randf() * 0.5
		w.global_position = global_position + Vector3(cos(a), 0.3, sin(a)) * 2.2
		w.home = w.global_position
		w.spawn_in()


func _windup_start() -> void:
	super()
	_ring.visible = false
	_lane.visible = true
	_lane_mat.albedo_color.a = 0.35


func _windup_update(delta: float) -> void:
	var locked := _state_time >= windup_time - aim_lock_time
	set_tint(Color(1, 0.15, 0.1), 0.45 + 0.4 * sin(_state_time * 30.0))
	if _player and not locked:
		face(_to_player())
	var lane_len := dash_speed * dash_time
	_lane.scale = Vector3(1, 1, lane_len)
	_lane.position = Vector3(0, 0.06, lane_len * 0.5)
	_lane_mat.albedo_color.a = 0.75 if locked else 0.35


func _attack_start() -> void:
	super()
	_lane.visible = false
	_hit = false
	_target_facing = _facing
	Sfx.play_3d(&"fan_wind_wave", global_position, -2.0, 0.08, 1.10)


func _attack_update(_delta: float) -> Vector3:
	var f := forward()
	velocity.x = f.x * dash_speed
	velocity.z = f.z * dash_speed
	if not _hit and try_hit_player(1.3):
		_hit = true
	if _state_time >= dash_time:
		velocity.x = 0.0
		velocity.z = 0.0
		end_attack()
	return Vector3.ZERO


func set_active(on: bool) -> void:
	super(on)
	if _lane:
		_lane.visible = false


func _purify_model(_hit_dir: Vector3) -> void:
	_storm.visible = false
	DesertSandstoneGolem.dissolve(self, 1.4)
