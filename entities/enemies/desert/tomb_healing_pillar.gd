class_name TombHealingPillar
extends StaticBody3D

## Trụ Hồi Máu Cát được Pharaoh Khafra triệu hồi ở 50% máu Giai đoạn 1.
## Quấn xoáy bão cát cổ ngữ xanh ngọc & bắn luồng năng lượng kameha vàng nối tới Boss;
## chỉ có thể bị thổi tan bằng chiêu QUẠT (gió) của Foxy.

signal dispersed(pillar: TombHealingPillar)

const BOSS_VFX := preload("res://entities/enemies/desert/pharaoh_boss_vfx.gd")
const WIND_VFX := preload("res://entities/player_3d/wind_vfx_helpers.gd")

@export var wind_hits_required: int = 5

var boss_ref: Node3D = null
var is_dispersed: bool = false
var can_be_attacked: bool = true

var _wind_hits_left: int = 5
var _hp_bar: Node3D = null
var _hp_bar_fill: MeshInstance3D = null
var _hp_bar_fill_mat: StandardMaterial3D = null
var _hit_cd: float = 0.0
var _age: float = 0.0

var _visual_root: Node3D
var _crystal: MeshInstance3D
var _shroud_funnel: MeshInstance3D
var _shroud_mat: ShaderMaterial
var _ground_rune: MeshInstance3D
var _ground_mat: ShaderMaterial
var _beam_pivot: Node3D
var _beam_outer: MeshInstance3D
var _beam_core: MeshInstance3D
var _beam_outer_mat: ShaderMaterial
var _beam_core_mat: ShaderMaterial
var _light: OmniLight3D


func _ready() -> void:
	add_to_group(&"wind_pushable")
	add_to_group(&"tail_hittable")
	add_to_group(&"no_gun_auto_aim")
	add_to_group(&"tomb_healing_pillar")

	collision_layer = 1 | 16
	collision_mask = 0
	_wind_hits_left = maxi(wind_hits_required, 1)

	var cs := CollisionShape3D.new()
	cs.name = "CollisionShape3D"
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.95
	cyl.height = 3.2
	cs.shape = cyl
	cs.position = Vector3(0.0, 1.6, 0.0)
	add_child(cs)

	_build_visual()


func _build_visual() -> void:
	_visual_root = Node3D.new()
	_visual_root.name = "VisualRoot"
	add_child(_visual_root)

	var mat_stone := StandardMaterial3D.new()
	mat_stone.albedo_color = Color(0.76, 0.60, 0.36)
	mat_stone.roughness = 0.86

	var mat_gold := StandardMaterial3D.new()
	mat_gold.albedo_color = Color(0.96, 0.76, 0.22)
	mat_gold.metallic = 0.78
	mat_gold.roughness = 0.30
	mat_gold.emission_enabled = true
	mat_gold.emission = Color(0.92, 0.68, 0.18)
	mat_gold.emission_energy_multiplier = 0.55

	var mat_crystal := StandardMaterial3D.new()
	mat_crystal.albedo_color = BOSS_VFX.S1_TURQUOISE
	mat_crystal.emission_enabled = true
	mat_crystal.emission = Color(0.28, 0.95, 0.86)
	mat_crystal.emission_energy_multiplier = 2.8

	# Đế trụ & thân obelisk cổ ngữ xanh ngọc
	var plinth := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 0.78
	pm.bottom_radius = 0.92
	pm.height = 0.42
	pm.radial_segments = 4
	plinth.mesh = pm
	plinth.material_override = mat_stone
	plinth.position = Vector3(0.0, 0.21, 0.0)
	plinth.rotation.y = PI * 0.25
	_visual_root.add_child(plinth)

	var shaft := MeshInstance3D.new()
	var sm := CylinderMesh.new()
	sm.top_radius = 0.38
	sm.bottom_radius = 0.66
	sm.height = 2.45
	sm.radial_segments = 4
	shaft.mesh = sm
	shaft.material_override = mat_stone
	shaft.position = Vector3(0.0, 1.62, 0.0)
	shaft.rotation.y = PI * 0.25
	_visual_root.add_child(shaft)

	var collar := MeshInstance3D.new()
	var cm := BoxMesh.new()
	cm.size = Vector3(0.96, 0.18, 0.96)
	collar.mesh = cm
	collar.material_override = mat_gold
	collar.position = Vector3(0.0, 2.86, 0.0)
	_visual_root.add_child(collar)

	_crystal = MeshInstance3D.new()
	var crym := SphereMesh.new()
	crym.radius = 0.44
	crym.height = 0.92
	crym.radial_segments = 4
	crym.rings = 2
	_crystal.mesh = crym
	_crystal.material_override = mat_crystal
	_crystal.position = Vector3(0.0, 3.45, 0.0)
	_visual_root.add_child(_crystal)

	# 1. Phễu bão cát xoáy cổ ngữ bao quanh trụ (wind_flow.gdshader)
	_shroud_mat = WIND_VFX.create_wind_flow_material({
		"color_core": BOSS_VFX.S1_TURQUOISE,
		"color_edge": BOSS_VFX.S1_SAND_GOLD,
		"alpha_strength": 0.90,
		"emission_boost": 1.65,
		"scroll_speed": Vector2(3.6, -1.8),
		"noise_scale": Vector2(3.2, 4.2),
		"threshold": 0.22,
		"feather": 0.46,
		"edge_fade_u": Vector2(0.04, 0.04),
		"edge_fade_v": Vector2(0.14, 0.22),
		"flutter_amp": 0.055,
	})
	_shroud_funnel = MeshInstance3D.new()
	_shroud_funnel.mesh = WIND_VFX.build_vortex_funnel_mesh(3.6, 0.85, 1.55, 1.15, 28, 12, 1.5, 0.06)
	_shroud_funnel.material_override = _shroud_mat
	_shroud_funnel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_visual_root.add_child(_shroud_funnel)

	# 2. Vòng ấn ký cổ ngữ dưới chân trụ (wind_ground_ring.gdshader)
	_ground_rune = BOSS_VFX.make_ground_ring_mesh(1.85, {
		"color_core": BOSS_VFX.S1_TURQUOISE,
		"color_edge": BOSS_VFX.S1_SAND_GOLD,
		"alpha_strength": 0.82,
		"emission_boost": 1.6,
		"rot_speed": 2.6,
		"ring_radius": 0.85,
		"ring_width": 0.075,
		"swirl_arms": 6.0,
		"swirl_twist": 4.2,
		"inward_scroll": 1.6,
		"inner_mist": 0.35,
	})
	_ground_rune.position.y = 0.04
	_ground_mat = _ground_rune.material_override as ShaderMaterial
	_visual_root.add_child(_ground_rune)

	_light = OmniLight3D.new()
	_light.position = Vector3(0.0, 3.2, 0.0)
	_light.light_color = Color(0.32, 0.94, 0.82)
	_light.light_energy = 2.2
	_light.omni_range = 6.8
	_visual_root.add_child(_light)

	# 3. Tia truyền năng lượng hồi máu 2 lớp dùng kameha_beam.gdshader
	_beam_pivot = Node3D.new()
	_beam_pivot.name = "HealBeamPivot"
	_beam_pivot.top_level = true
	_beam_pivot.visible = false
	add_child(_beam_pivot)

	_beam_outer_mat = BOSS_VFX.make_kameha_material(BOSS_VFX.S1_TURQUOISE, BOSS_VFX.S1_SAND_GOLD, 2.8, 7.5, 0.88)
	_beam_outer = MeshInstance3D.new()
	var bm_out := CylinderMesh.new()
	bm_out.top_radius = 0.22
	bm_out.bottom_radius = 0.28
	bm_out.height = 1.0
	bm_out.radial_segments = 12
	_beam_outer.mesh = bm_out
	_beam_outer.rotation.x = PI * 0.5
	_beam_outer.material_override = _beam_outer_mat
	_beam_outer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beam_pivot.add_child(_beam_outer)

	_beam_core_mat = BOSS_VFX.make_kameha_material(Color(0.95, 1.0, 0.96, 1.0), BOSS_VFX.S1_TURQUOISE, 4.2, 9.5, 0.95)
	_beam_core = MeshInstance3D.new()
	var bm_in := CylinderMesh.new()
	bm_in.top_radius = 0.08
	bm_in.bottom_radius = 0.11
	bm_in.height = 1.0
	bm_in.radial_segments = 10
	_beam_core.mesh = bm_in
	_beam_core.rotation.x = PI * 0.5
	_beam_core.material_override = _beam_core_mat
	_beam_core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beam_pivot.add_child(_beam_core)

	_build_durability_bar()
	_update_durability_bar()

	_visual_root.scale = Vector3(0.2, 0.05, 0.2)
	create_tween().tween_property(_visual_root, "scale", Vector3.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _build_durability_bar() -> void:
	_hp_bar = Node3D.new()
	_hp_bar.name = "DurabilityBar"
	_hp_bar.position = Vector3(0.0, 4.55, 0.0)
	add_child(_hp_bar)

	var bg := MeshInstance3D.new()
	var bgm := BoxMesh.new()
	bgm.size = Vector3(1.86, 0.28, 0.04)
	bg.mesh = bgm
	var bg_mat := StandardMaterial3D.new()
	bg_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bg_mat.albedo_color = Color(0.05, 0.06, 0.08, 0.95)
	bg.material_override = bg_mat
	bg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_hp_bar.add_child(bg)

	_hp_bar_fill = MeshInstance3D.new()
	var fm := BoxMesh.new()
	fm.size = Vector3(1.72, 0.18, 0.06)
	_hp_bar_fill.mesh = fm
	_hp_bar_fill_mat = StandardMaterial3D.new()
	_hp_bar_fill_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_hp_bar_fill_mat.albedo_color = Color(0.24, 0.98, 0.86)
	_hp_bar_fill_mat.emission_enabled = true
	_hp_bar_fill_mat.emission = Color(0.22, 0.94, 0.82)
	_hp_bar_fill_mat.emission_energy_multiplier = 2.0
	_hp_bar_fill.material_override = _hp_bar_fill_mat
	_hp_bar_fill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_hp_bar_fill.position = Vector3(0.0, 0.0, 0.015)
	_hp_bar.add_child(_hp_bar_fill)


func _update_durability_bar() -> void:
	if _hp_bar_fill == null:
		return
	var req := float(maxi(wind_hits_required, 1))
	var ratio := clampf(float(_wind_hits_left) / req, 0.0, 1.0)
	_hp_bar_fill.scale.x = maxf(ratio, 0.02)
	_hp_bar_fill.position.x = -0.86 * (1.0 - ratio)
	if _hp_bar_fill_mat != null:
		var damaged_col := Color(1.0, 0.72, 0.18)
		var bar_col := BOSS_VFX.S1_TURQUOISE.lerp(damaged_col, 1.0 - ratio)
		_hp_bar_fill_mat.albedo_color = bar_col
		_hp_bar_fill_mat.emission = bar_col


func get_wind_hits_left() -> int:
	return maxi(_wind_hits_left, 0)


func _process(delta: float) -> void:
	_age += delta
	if _hit_cd > 0.0:
		_hit_cd = maxf(0.0, _hit_cd - delta)
	if is_dispersed:
		return

	if _hp_bar != null and _hp_bar.visible and get_viewport() != null:
		var cam := get_viewport().get_camera_3d()
		if cam != null:
			_hp_bar.global_basis = cam.global_basis

	if _crystal != null:
		_crystal.rotation.y += delta * 2.6
		_crystal.position.y = 3.45 + sin(_age * 3.5) * 0.12
	if _shroud_funnel != null and _shroud_funnel.visible:
		_shroud_funnel.rotation.y += delta * 4.2

	_update_heal_beam()


func _update_heal_beam() -> void:
	if _beam_pivot == null or _beam_outer == null or _beam_core == null:
		return
	if not can_be_attacked or boss_ref == null or not is_instance_valid(boss_ref) or not is_inside_tree():
		_beam_pivot.visible = false
		return

	var a := global_position + Vector3(0.0, 3.40, 0.0)
	var b := boss_ref.global_position + Vector3(0.0, 2.25, 0.0)
	var diff := b - a
	var dist := diff.length()
	if dist < 0.2:
		_beam_pivot.visible = false
		return

	_beam_pivot.visible = true
	_beam_pivot.global_position = (a + b) * 0.5
	var up := Vector3.UP if absf(diff.normalized().y) < 0.98 else Vector3.FORWARD
	_beam_pivot.look_at(b, up)
	var pulse := 1.0 + sin(_age * 11.0) * 0.16
	_beam_outer.scale = Vector3(pulse, dist, pulse)
	_beam_core.scale = Vector3(pulse * 0.95, dist, pulse * 0.95)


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


func set_attackable(enabled: bool) -> void:
	if is_dispersed:
		return
	can_be_attacked = enabled
	collision_layer = (1 | 16) if enabled else 0
	if _beam_pivot != null and not enabled:
		_beam_pivot.visible = false
	if _hp_bar != null:
		_hp_bar.visible = enabled and (_wind_hits_left < maxi(wind_hits_required, 1))
	if _shroud_funnel != null:
		_shroud_funnel.visible = enabled
	if _ground_mat != null:
		_ground_mat.set_shader_parameter("alpha_strength", 0.82 if enabled else 0.18)
	if _crystal != null and _crystal.material_override is StandardMaterial3D:
		var cm := _crystal.material_override as StandardMaterial3D
		cm.emission_energy_multiplier = 2.8 if enabled else 0.35
		cm.albedo_color = BOSS_VFX.S1_TURQUOISE if enabled else Color(0.32, 0.36, 0.40)


func apply_wind_impulse(vel: Vector3 = Vector3.ZERO) -> void:
	if not can_be_attacked or is_dispersed or _hit_cd > 0.0:
		return
	var in_tornado := is_inside_tree() and get_tree() != null and not get_tree().get_nodes_in_group(&"fan_tornado").is_empty()
	var heavy := in_tornado or vel.length() >= 11.5
	_apply_wind_hit(2 if heavy else 1)


func on_tail_hit(_from_pos: Vector3, is_heavy: bool = false) -> void:
	if not can_be_attacked or is_dispersed or _hit_cd > 0.0:
		return
	if not _has_fan_wind_source():
		return
	_apply_wind_hit(2 if is_heavy else 1)


func _apply_wind_hit(hits: int) -> void:
	if not can_be_attacked or is_dispersed or _hit_cd > 0.0:
		return
	_hit_cd = 0.24
	_wind_hits_left -= maxi(hits, 1)

	var host: Node = get_parent() if get_parent() != null else self
	BOSS_VFX.spawn_spark_burst(
		host,
		global_position + Vector3(0.0, 2.0, 0.0),
		BOSS_VFX.REFLECT_CYAN if _wind_hits_left <= 0 else BOSS_VFX.S1_SAND_GOLD,
		BOSS_VFX.S1_TURQUOISE,
		10,
		2.2,
		3.0,
		0.38
	)

	if _wind_hits_left <= 0:
		is_dispersed = true
		collision_layer = 0
		Sfx.play_3d(&"armor_break", global_position, 1.0, 0.05, 0.88)
		if _hp_bar != null:
			_hp_bar.visible = false
		if _beam_pivot != null:
			_beam_pivot.visible = false
		if _shroud_funnel != null:
			_shroud_funnel.visible = false
		if _ground_rune != null:
			_ground_rune.visible = false
		dispersed.emit(self)
		var tw := create_tween()
		tw.tween_property(_visual_root, "scale", Vector3(0.05, 0.05, 0.05), 0.20).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
		tw.tween_callback(queue_free)
		return

	var ratio := clampf(float(_wind_hits_left) / float(maxi(wind_hits_required, 1)), 0.0, 1.0)
	Sfx.play_3d(&"hit_armor", global_position, 0.5, 0.08, 0.85)
	_update_durability_bar()
	if _shroud_mat != null:
		_shroud_mat.set_shader_parameter("color_edge", BOSS_VFX.REFLECT_CYAN.lerp(BOSS_VFX.S1_SAND_GOLD, ratio))
		_shroud_mat.set_shader_parameter("alpha_strength", lerpf(0.32, 0.88, ratio))
	if _shroud_funnel != null:
		_shroud_funnel.scale = Vector3(lerpf(0.66, 1.0, ratio), lerpf(0.76, 1.0, ratio), lerpf(0.66, 1.0, ratio))
	if _ground_mat != null:
		_ground_mat.set_shader_parameter("color_edge", BOSS_VFX.REFLECT_CYAN)
	var shake_tw := create_tween()
	shake_tw.tween_property(_visual_root, "position:x", 0.14, 0.04)
	shake_tw.tween_property(_visual_root, "position:x", -0.14, 0.05)
	shake_tw.tween_property(_visual_root, "position:x", 0.0, 0.05)
