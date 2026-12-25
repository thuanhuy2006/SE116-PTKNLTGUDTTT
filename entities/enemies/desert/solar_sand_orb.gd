class_name SolarSandOrb
extends Area3D

## Cầu Cát Mặt Trời trong Giai đoạn 2 (50% máu).
## Dùng shader explosion_fireball rực nắng + vành năng lượng xoáy; khi bị gió Quạt thổi trúng
## sẽ chuyển sang cầu plasma lam ngọc rực & lao ngược phá Khiên Mặt Trời của Boss.

signal hit_boss(orb: SolarSandOrb)
signal exploded(orb: SolarSandOrb)

const ENDLESS_HOOKS := preload("res://data/endless/endless_hooks.gd")
const BOSS_VFX := preload("res://entities/enemies/desert/pharaoh_boss_vfx.gd")
const WIND_VFX := preload("res://entities/player_3d/wind_vfx_helpers.gd")

@export var homing_speed: float = 3.25
@export var reflected_speed: float = 24.0
@export var orb_damage: int = 10
@export var unreflected_explode_time: float = 6.0
@export var explosion_radius: float = 2.8
@export var max_lifetime: float = 12.0

var target_boss: Node3D = null
var reflected: bool = false

var _done: bool = false
var _age: float = 0.0
var _core: MeshInstance3D
var _shell: MeshInstance3D
var _ring_a: MeshInstance3D
var _ring_b: MeshInstance3D
var _core_mat: ShaderMaterial
var _shell_mat: ShaderMaterial
var _ring_mat: ShaderMaterial
var _light: OmniLight3D


func _ready() -> void:
	add_to_group(&"wind_pushable")
	add_to_group(&"tail_hittable")
	# "no_gun_auto_aim" = đạn và đòn không phải gió bỏ qua. Vô Tận: vũ khí nào cũng đánh trúng, Súng tự nhắm
	add_to_group(&"gun_target" if ENDLESS_HOOKS.any_weapon() else &"no_gun_auto_aim")
	add_to_group(&"solar_sand_orb")

	collision_layer = 1 | 16
	collision_mask = 1 | 2
	monitorable = true

	var cs := CollisionShape3D.new()
	cs.name = "CollisionShape3D"
	var sph := SphereShape3D.new()
	sph.radius = 0.90
	cs.shape = sph
	add_child(cs)

	_build_visual()
	body_entered.connect(_on_body_entered)


func _build_visual() -> void:
	# 1. Lõi cầu lửa rực cháy (explosion_fireball.gdshader)
	_core = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.48
	sm.height = 0.96
	sm.radial_segments = 18
	sm.rings = 10
	_core.mesh = sm
	_core_mat = BOSS_VFX.make_fireball_material(
		BOSS_VFX.S2_SOLAR_CORE,
		BOSS_VFX.S2_SOLAR_PLASMA,
		BOSS_VFX.S2_CRIMSON,
		0.10,
		fmod(float(get_instance_id() % 97), 17.0)
	)
	_core.material_override = _core_mat
	_core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_core)

	# 2. Lớp vỏ hào quang plasma bao quanh (kameha_beam.gdshader)
	_shell = MeshInstance3D.new()
	var shm := SphereMesh.new()
	shm.radius = 0.62
	shm.height = 1.24
	shm.radial_segments = 16
	shm.rings = 10
	_shell.mesh = shm
	_shell_mat = BOSS_VFX.make_kameha_material(BOSS_VFX.S2_SOLAR_CORE, BOSS_VFX.S2_SOLAR_PLASMA, 2.2, 5.5, 0.52)
	_shell.material_override = _shell_mat
	_shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_shell)

	# 3. Hai vòng gió xoáy quay quanh cầu năng lượng
	_ring_mat = WIND_VFX.create_wind_flow_material({
		"color_core": BOSS_VFX.S2_SOLAR_CORE,
		"color_edge": BOSS_VFX.S2_SOLAR_PLASMA,
		"alpha_strength": 0.92,
		"emission_boost": 2.2,
		"scroll_speed": Vector2(4.0, 0.3),
		"noise_scale": Vector2(2.5, 6.0),
		"threshold": 0.22,
		"edge_fade_u": Vector2(0.05, 0.05),
		"edge_fade_v": Vector2(0.25, 0.25),
	})
	var tm := TorusMesh.new()
	tm.inner_radius = 0.66
	tm.outer_radius = 0.80
	tm.rings = 22
	tm.ring_segments = 6

	_ring_a = MeshInstance3D.new()
	_ring_a.mesh = tm
	_ring_a.material_override = _ring_mat
	_ring_a.rotation = Vector3(0.65, 0.0, 0.35)
	add_child(_ring_a)

	_ring_b = MeshInstance3D.new()
	_ring_b.mesh = tm
	_ring_b.material_override = _ring_mat
	_ring_b.rotation = Vector3(-0.55, 0.9, -0.45)
	add_child(_ring_b)

	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.68, 0.18)
	_light.light_energy = 1.9
	_light.omni_range = 4.8
	add_child(_light)


func _physics_process(delta: float) -> void:
	if _done:
		return
	_age += delta
	if not reflected and _age >= unreflected_explode_time:
		_explode_in_place()
		return
	if _age >= max_lifetime:
		queue_free()
		return

	if _ring_a != null:
		_ring_a.rotate_y(delta * (8.5 if reflected else 3.6))
	if _ring_b != null:
		_ring_b.rotate_x(delta * (9.5 if reflected else -4.0))

	if not reflected:
		var p := _find_player()
		if p != null:
			var goal := p.global_position + Vector3(0.0, 1.35, 0.0)
			var to := goal - global_position
			if to.length_squared() > 0.001:
				global_position += to.normalized() * homing_speed * delta
	else:
		if target_boss == null or not is_instance_valid(target_boss):
			queue_free()
			return
		var goal := target_boss.global_position + Vector3(0.0, 2.0, 0.0)
		var to := goal - global_position
		var step := reflected_speed * delta
		if to.length() <= maxf(1.8, step + 0.3):
			_strike_boss()
			return
		global_position += to.normalized() * step


func _has_fan_wind_source() -> bool:
	if not is_inside_tree() or get_tree() == null:
		return false
	if not get_tree().get_nodes_in_group(&"fan_wind_wave").is_empty():
		return true
	if not get_tree().get_nodes_in_group(&"fan_tornado").is_empty():
		return true
	for p in get_tree().get_nodes_in_group(&"player"):
		if "current_weapon" in p and StringName(p.get("current_weapon")) == &"Fan":
			return true
	return false


func apply_wind_impulse(_vel: Vector3 = Vector3.ZERO) -> void:
	reflect_toward_boss()


func on_tail_hit(_from_pos: Vector3, _is_heavy: bool = false) -> void:
	# Vô Tận: vũ khí nào đánh trúng cũng bật lại được
	if not ENDLESS_HOOKS.any_weapon() and not _has_fan_wind_source():
		return
	reflect_toward_boss()


## Vô Tận: đòn quét vòng của Búa đo tới mép này – quả cầu bay tới nhanh mà Búa vung chậm
func body_radius() -> float:
	return 0.6


func is_aimable() -> bool:
	return not reflected and not _done


func reflect_toward_boss() -> void:
	if reflected or _done:
		return
	reflected = true
	_age = 0.0
	Sfx.play_3d(&"fan_wind_wave", global_position, 0.5, 0.05, 1.25)
	if _core_mat != null:
		_core_mat.set_shader_parameter("inner_color", Color(0.95, 1.0, 1.0, 1.0))
		_core_mat.set_shader_parameter("mid_color", BOSS_VFX.REFLECT_CYAN)
		_core_mat.set_shader_parameter("rim_color", Color(0.10, 0.56, 0.95, 1.0))
	if _shell_mat != null:
		_shell_mat.set_shader_parameter("core_color", Color(0.94, 1.0, 1.0, 1.0))
		_shell_mat.set_shader_parameter("outer_color", BOSS_VFX.REFLECT_CYAN)
		_shell_mat.set_shader_parameter("intensity", 3.6)
		_shell_mat.set_shader_parameter("fade_alpha", 0.72)
	if _ring_mat != null:
		_ring_mat.set_shader_parameter("color_core", Color(0.95, 1.0, 1.0, 1.0))
		_ring_mat.set_shader_parameter("color_edge", BOSS_VFX.REFLECT_CYAN)
	if _light != null:
		_light.light_color = Color(0.30, 0.94, 1.0)
		_light.light_energy = 2.6
	scale = Vector3.ONE * 1.42
	create_tween().tween_property(self, "scale", Vector3.ONE, 0.16)


func _on_body_entered(body: Node3D) -> void:
	if _done or body == null:
		return
	if not reflected and body.is_in_group("player"):
		_done = true
		_hurt_player(body)
		queue_free()
		return
	if reflected and body == target_boss:
		_strike_boss()


func _hurt_player(player: Node3D) -> void:
	var ha := player.get_node_or_null("HurtArea3D")
	if ha == null:
		ha = player.get_node_or_null("Direction/HurtArea3D")
	var dir := player.global_position - global_position
	dir.y = 0.0
	if ha != null and ha.has_method("take_damage"):
		ha.take_damage(dir.normalized() if dir.length() > 0.01 else Vector3.LEFT, float(orb_damage))
	else:
		var h := player.get_node_or_null("Health")
		if h != null and h.has_method("damage"):
			h.damage(orb_damage, global_position)


func _explode_in_place() -> void:
	if _done:
		return
	_done = true
	Sfx.play_3d(&"sword_storm_explode", global_position, 0.5, 0.06, 1.05)
	if is_inside_tree() and get_parent() != null:
		var ground_pos := Vector3(global_position.x, 0.0, global_position.z)
		BOSS_VFX.spawn_slam_or_nova_impact(get_parent(), ground_pos, explosion_radius, true, false)
		BOSS_VFX.spawn_spark_burst(get_parent(), global_position, BOSS_VFX.S2_SOLAR_PLASMA, BOSS_VFX.S2_SOLAR_CORE, 14, explosion_radius, 3.0, 0.45)
	var p := _find_player()
	if p != null and is_instance_valid(p):
		var d_flat := Vector2(p.global_position.x - global_position.x, p.global_position.z - global_position.z).length()
		if d_flat <= explosion_radius:
			_hurt_player(p)
	exploded.emit(self)
	queue_free()


func _strike_boss() -> void:
	if _done:
		return
	_done = true
	Sfx.play_3d(&"hammer_slam", global_position, 1.0, 0.05, 1.10)
	if is_inside_tree() and get_parent() != null:
		BOSS_VFX.spawn_spark_burst(get_parent(), global_position, BOSS_VFX.REFLECT_CYAN, Color.WHITE, 14, 2.8, 3.4, 0.45)
	hit_boss.emit(self)
	if is_instance_valid(target_boss) and target_boss.has_method("on_reflected_orb_hit"):
		target_boss.call("on_reflected_orb_hit")
	queue_free()


func _find_player() -> Node3D:
	if not is_inside_tree() or get_tree() == null:
		return null
	var ps := get_tree().get_nodes_in_group("player")
	return ps[0] as Node3D if not ps.is_empty() else null
