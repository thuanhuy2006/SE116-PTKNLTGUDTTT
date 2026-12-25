class_name TombHealingPillar
extends StaticBody3D

## Trụ Hồi Máu Cát được Pharaoh Khafra triệu hồi ở 50% máu Giai đoạn 1.
## Gồm 1 khối đá sa thạch tự nhiên bị cắt ngầm thành 5 mảng (Tier_0..Tier_4) + Pha lê đỉnh;
## mỗi hit Quạt đánh rã cát tan từng mảng từ dưới lên trên và mảng trên rơi sập xuống mặt đất.

signal dispersed(pillar: TombHealingPillar)

const BODY_RADIUS := 0.85
const ENDLESS_HOOKS := preload("res://data/endless/endless_hooks.gd")
const BOSS_VFX := preload("res://entities/enemies/desert/pharaoh_boss_vfx.gd")
const WIND_VFX := preload("res://entities/player_3d/wind_vfx_helpers.gd")
const PILLAR_MODEL_SCENE := preload("res://assets/models/desert/tomb_healing_pillar/tomb_healing_pillar.glb")
const FlashLight := preload("res://components/perf/flash_light.gd")
const WARM_LIT := [DISSOLVE_SHADER]   # ShaderWarmup vẽ trước cả bản có đèn điểm (trụ mọc giữa phòng đầy đuốc)
const DISSOLVE_SHADER := preload("res://assets/shaders/sand_pillar_dissolve.gdshader")

@export var wind_hits_required: int = 5

var boss_ref: Node3D = null
var is_dispersed: bool = false
var can_be_attacked: bool = true

var _wind_hits_left: int = 5
var _initial_hits_override: int = -1
var _hit_cd: float = 0.0
var _age: float = 0.0
var _last_wind_dir: Vector3 = Vector3(0.0, 0.0, 1.0)
var _beam_origin_y: float = 3.55

var _col_shape: CollisionShape3D = null
var _hp_bar: Node3D = null
var _hp_bar_fill: MeshInstance3D = null
var _hp_bar_fill_mat: StandardMaterial3D = null

var _visual_root: Node3D = null
var _stack_root: Node3D = null
var _detached_fx_root: Node3D = null
var _crystal_holder: Node3D = null
var _crystal: Node3D = null
var _crystal_base_y: float = -3.55
var _crystal_mats: Array[ShaderMaterial] = []

var _tier_nodes: Array[Node3D] = []
var _tier_mats: Array = []          # Array[Array[ShaderMaterial]]
var _tier_bounds: Array[Vector2] = []
var _tier_broken: Array[bool] = []
var _drop_tween: Tween = null

var _shroud_funnel: MeshInstance3D = null
var _shroud_mat: ShaderMaterial = null
var _ground_rune: MeshInstance3D = null
var _ground_mat: ShaderMaterial = null
var _light: OmniLight3D = null

# Luồng hồi máu 3 lớp (Bezier cong + 2 dải xoắn ốc + 5 hạt năng lượng chạy về Boss)
var _heal_stream_root: Node3D = null
var _stream_ribbon_mesh: ImmediateMesh = null
var _stream_ribbon_mi: MeshInstance3D = null
var _stream_ribbon_mat: ShaderMaterial = null
var _stream_helix_mesh: ImmediateMesh = null
var _stream_helix_mi: MeshInstance3D = null
var _stream_helix_mat: ShaderMaterial = null
var _stream_motes: Array[MeshInstance3D] = []
var _stream_mote_mats: Array[StandardMaterial3D] = []
var _stream_src_glow: MeshInstance3D = null
var _stream_dst_glow: MeshInstance3D = null


func _ready() -> void:
	add_to_group(&"wind_pushable")
	add_to_group(&"tail_hittable")
	# "no_gun_auto_aim" = đạn và đòn không phải gió bỏ qua. Vô Tận: vũ khí nào cũng đánh trúng, Súng tự nhắm
	add_to_group(&"gun_target" if ENDLESS_HOOKS.any_weapon() else &"no_gun_auto_aim")
	add_to_group(&"tomb_healing_pillar")

	collision_layer = 1 | 16
	collision_mask = 0
	var req := maxi(wind_hits_required, 1)
	_wind_hits_left = clampi(_initial_hits_override, 1, req) if _initial_hits_override > 0 else req

	_col_shape = get_node_or_null("CollisionShape3D") as CollisionShape3D
	if _col_shape == null:
		_col_shape = CollisionShape3D.new()
		_col_shape.name = "CollisionShape3D"
		var cyl := CylinderShape3D.new()
		cyl.radius = 0.85
		cyl.height = 3.25
		_col_shape.shape = cyl
		_col_shape.position = Vector3(0.0, 1.625, 0.0)
		add_child(_col_shape)
	elif _col_shape.shape != null:
		_col_shape.shape = _col_shape.shape.duplicate()

	_build_visual()
	FlashLight.mark_under(self)   # phòng Pharaoh: đèn chỉ chiếu vật đã đánh dấu
	var broken := _compute_broken_tier_count()
	if broken > 0:
		_apply_collapsed_height_state(broken, false)


func configure_initial_hits(hits_left: int) -> void:
	var req := maxi(wind_hits_required, 1)
	var clamped := clampi(hits_left, 1, req)
	_initial_hits_override = clamped
	_wind_hits_left = clamped
	if not is_node_ready():
		return
	var broken := _compute_broken_tier_count()
	_apply_collapsed_height_state(broken, false)
	_update_durability_bar()
	if _hp_bar != null:
		_hp_bar.visible = can_be_attacked and (_wind_hits_left < req)
	_update_shroud_visual_by_ratio()


func _compute_broken_tier_count() -> int:
	var total_tiers := maxi(_tier_nodes.size(), 5)
	var req := maxi(wind_hits_required, 1)
	return clampi(req - maxi(_wind_hits_left, 0), 0, total_tiers)


func get_wind_hits_left() -> int:
	return maxi(_wind_hits_left, 0)


func get_intact_tier_count() -> int:
	if is_dispersed:
		return 0
	var count := 0
	for i in range(_tier_broken.size()):
		if not _tier_broken[i]:
			count += 1
	return count


func _build_visual() -> void:
	_visual_root = Node3D.new()
	_visual_root.name = "VisualRoot"
	add_child(_visual_root)

	_stack_root = Node3D.new()
	_stack_root.name = "StackRoot"
	_visual_root.add_child(_stack_root)

	_detached_fx_root = Node3D.new()
	_detached_fx_root.name = "DetachedFxRoot"
	_visual_root.add_child(_detached_fx_root)

	var model_root := get_node_or_null("Model") as Node3D
	if model_root == null and PILLAR_MODEL_SCENE != null:
		model_root = PILLAR_MODEL_SCENE.instantiate() as Node3D

	_tier_nodes.clear()
	_tier_mats.clear()
	_tier_bounds.clear()
	_tier_broken.clear()
	_crystal_mats.clear()

	if model_root != null:
		for i in range(5):
			var tier_name := "Tier_%d" % i
			var t_node := model_root.find_child(tier_name, true, false) as Node3D
			if t_node != null:
				if t_node.get_parent() != null:
					t_node.get_parent().remove_child(t_node)
				_stack_root.add_child(t_node)
				var bounds := _measure_local_y_bounds(t_node)
				var mats := _apply_dissolve_shader_to_node(t_node, bounds.x, bounds.y)
				_tier_nodes.append(t_node)
				_tier_bounds.append(bounds)
				_tier_mats.append(mats)
				_tier_broken.append(false)

		var cry := model_root.find_child("CrystalCore", true, false) as Node3D
		if cry != null:
			if cry.get_parent() != null:
				cry.get_parent().remove_child(cry)
			var c_bounds := _measure_local_y_bounds(cry)
			var c_center_y := (c_bounds.x + c_bounds.y) * 0.5
			_crystal_holder = Node3D.new()
			_crystal_holder.name = "CrystalHolder"
			_crystal_holder.position = Vector3(0.0, c_center_y, 0.0)
			_stack_root.add_child(_crystal_holder)
			# Đặt CrystalCore xoay quanh tâm riêng của nó tại c_center_y
			cry.position.y -= c_center_y
			_crystal_base_y = cry.position.y
			_crystal_holder.add_child(cry)
			_crystal = cry
			_crystal_mats = _apply_dissolve_shader_to_node(cry, c_bounds.x, c_bounds.y)

		if model_root.get_parent() != null:
			model_root.get_parent().remove_child(model_root)
		model_root.queue_free()

	# 1. Phễu bão cát xoáy cổ ngữ bao quanh trụ
	_shroud_mat = WIND_VFX.create_wind_flow_material({
		"color_core": BOSS_VFX.S1_HEAL_EMERALD,
		"color_edge": BOSS_VFX.S1_SAND_GOLD,
		"alpha_strength": 1.35,
		"emission_boost": 2.2,
		"scroll_speed": Vector2(3.4, -1.8),
		"noise_scale": Vector2(3.2, 4.2),
		"threshold": 0.14,
		"feather": 0.26,
		"edge_fade_u": Vector2.ZERO,
		"edge_fade_v": Vector2(0.08, 0.20),
		"flutter_amp": 0.050,
	})
	_shroud_funnel = MeshInstance3D.new()
	_shroud_funnel.mesh = WIND_VFX.build_vortex_funnel_mesh(3.6, 0.90, 1.55, 1.15, 28, 12, 1.5, 0.05)
	_shroud_funnel.material_override = _shroud_mat
	_shroud_funnel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_visual_root.add_child(_shroud_funnel)

	# 2. Vòng ấn ký cổ ngữ dưới chân trụ
	_ground_rune = BOSS_VFX.make_ground_ring_mesh(1.85, {
		"color_core": BOSS_VFX.S1_HEAL_EMERALD,
		"color_edge": BOSS_VFX.S1_SAND_GOLD,
		"alpha_strength": 1.25,
		"emission_boost": 2.2,
		"rot_speed": 2.6,
		"ring_radius": 0.85,
		"ring_width": 0.09,
		"swirl_arms": 6.0,
		"swirl_twist": 4.2,
		"inward_scroll": 1.6,
		"inner_mist": 0.35,
	})
	_ground_rune.position.y = 0.04
	_ground_mat = _ground_rune.material_override as ShaderMaterial
	_visual_root.add_child(_ground_rune)

	_light = OmniLight3D.new()
	_light.position = Vector3(0.0, 3.4, 0.0)
	_light.light_color = Color(0.28, 0.96, 0.78)
	_light.light_energy = 2.2
	_light.omni_range = 6.8
	_visual_root.add_child(_light)

	_build_heal_stream_fx()
	_build_durability_bar()
	_update_durability_bar()

	_visual_root.scale = Vector3(0.2, 0.05, 0.2)
	create_tween().tween_property(_visual_root, "scale", Vector3.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _measure_local_y_bounds(node: Node3D) -> Vector2:
	var min_y := INF
	var max_y := -INF
	var stack: Array[Node] = [node]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			if mi.mesh != null:
				var ab := mi.mesh.get_aabb()
				min_y = minf(min_y, ab.position.y)
				max_y = maxf(max_y, ab.position.y + ab.size.y)
		for ch in cur.get_children():
			stack.append(ch)
	if min_y == INF:
		return Vector2(0.0, 1.0)
	return Vector2(min_y, maxf(max_y, min_y + 0.05))


func _apply_dissolve_shader_to_node(node: Node3D, y_min: float, y_max: float) -> Array[ShaderMaterial]:
	var mats: Array[ShaderMaterial] = []
	var stack: Array[Node] = [node]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			if mi.mesh == null:
				continue
			var surf_cnt := mi.mesh.get_surface_count()
			for si in range(surf_cnt):
				var src_mat := mi.get_active_material(si)
				var smat := ShaderMaterial.new()
				smat.shader = DISSOLVE_SHADER
				smat.set_shader_parameter("y_min", y_min)
				smat.set_shader_parameter("y_max", y_max)
				smat.set_shader_parameter("dissolve_progress", 0.0)
				smat.set_shader_parameter("edge_width", 0.16)
				smat.set_shader_parameter("sand_edge_color", BOSS_VFX.S1_SAND_GOLD)
				smat.set_shader_parameter("magic_edge_color", BOSS_VFX.S1_HEAL_EMERALD)
				if src_mat is BaseMaterial3D:
					var bm := src_mat as BaseMaterial3D
					smat.set_shader_parameter("albedo_color", bm.albedo_color)
					smat.set_shader_parameter("roughness_val", bm.roughness)
					smat.set_shader_parameter("metallic_val", bm.metallic)
					if bm.albedo_texture != null:
						smat.set_shader_parameter("has_albedo_tex", true)
						smat.set_shader_parameter("albedo_tex", bm.albedo_texture)
					if bm.emission_enabled:
						smat.set_shader_parameter("has_emission", true)
						smat.set_shader_parameter("emission_color", bm.emission)
						smat.set_shader_parameter("emission_energy", bm.emission_energy_multiplier)
						if bm.emission_texture != null:
							smat.set_shader_parameter("has_emission_tex", true)
							smat.set_shader_parameter("emission_tex", bm.emission_texture)
				mi.set_surface_override_material(si, smat)
				mats.append(smat)
		for ch in cur.get_children():
			stack.append(ch)
	return mats


func _build_heal_stream_fx() -> void:
	_heal_stream_root = Node3D.new()
	_heal_stream_root.name = "HealStreamRoot"
	_heal_stream_root.top_level = true
	_heal_stream_root.visible = false
	add_child(_heal_stream_root)

	# Lớp 1A: Luồng ánh sáng cong Bezier chữ thập
	_stream_ribbon_mesh = ImmediateMesh.new()
	_stream_ribbon_mat = WIND_VFX.create_wind_flow_material({
		"color_core": BOSS_VFX.S1_HEAL_EMERALD,
		"color_edge": BOSS_VFX.S1_SAND_GOLD,
		"alpha_strength": 1.35,
		"emission_boost": 2.6,
		"scroll_speed": Vector2(4.6, 0.25),
		"noise_scale": Vector2(2.6, 3.2),
		"threshold": 0.10,
		"feather": 0.24,
		"edge_fade_u": Vector2(0.06, 0.08),
		"edge_fade_v": Vector2(0.16, 0.16),
		"flutter_amp": 0.0,
	})
	_stream_ribbon_mi = MeshInstance3D.new()
	_stream_ribbon_mi.mesh = _stream_ribbon_mesh
	_stream_ribbon_mi.material_override = _stream_ribbon_mat
	_stream_ribbon_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_heal_stream_root.add_child(_stream_ribbon_mi)

	# Lớp 1B: 2 dải xoắn ốc quấn quanh đường cong Bezier cuộn về Boss
	_stream_helix_mesh = ImmediateMesh.new()
	_stream_helix_mat = WIND_VFX.create_wind_flow_material({
		"color_core": Color(0.86, 1.0, 0.94, 1.0),
		"color_edge": BOSS_VFX.S1_HEAL_EMERALD,
		"alpha_strength": 1.55,
		"emission_boost": 3.1,
		"scroll_speed": Vector2(6.0, -0.4),
		"noise_scale": Vector2(3.2, 2.5),
		"threshold": 0.08,
		"feather": 0.20,
		"edge_fade_u": Vector2(0.06, 0.08),
		"edge_fade_v": Vector2(0.18, 0.18),
		"flutter_amp": 0.0,
	})
	_stream_helix_mi = MeshInstance3D.new()
	_stream_helix_mi.mesh = _stream_helix_mesh
	_stream_helix_mi.material_override = _stream_helix_mat
	_stream_helix_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_heal_stream_root.add_child(_stream_helix_mi)

	# Lớp 2: 5 hạt/cầu năng lượng chạy dọc đường cong từ pha lê về Boss
	var mote_mesh := SphereMesh.new()
	mote_mesh.radius = 0.12
	mote_mesh.height = 0.26
	mote_mesh.radial_segments = 6
	mote_mesh.rings = 3
	_stream_motes.clear()
	_stream_mote_mats.clear()
	for i in range(5):
		var mm := StandardMaterial3D.new()
		mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mm.albedo_color = BOSS_VFX.S1_HEAL_EMERALD if (i % 2 == 0) else BOSS_VFX.S1_SAND_GOLD
		var mi := MeshInstance3D.new()
		mi.mesh = mote_mesh
		mi.material_override = mm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_heal_stream_root.add_child(mi)
		_stream_motes.append(mi)
		_stream_mote_mats.append(mm)

	# Điểm chớp đầu nguồn (pha lê) & điểm hấp thụ (khiên Boss)
	var glow_mesh := SphereMesh.new()
	glow_mesh.radius = 0.24
	glow_mesh.height = 0.48
	glow_mesh.radial_segments = 10
	glow_mesh.rings = 6
	var glow_mat := StandardMaterial3D.new()
	glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	glow_mat.albedo_color = Color(0.55, 1.0, 0.88, 0.72)

	_stream_src_glow = MeshInstance3D.new()
	_stream_src_glow.mesh = glow_mesh
	_stream_src_glow.material_override = glow_mat
	_stream_src_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_heal_stream_root.add_child(_stream_src_glow)

	_stream_dst_glow = MeshInstance3D.new()
	_stream_dst_glow.mesh = glow_mesh
	_stream_dst_glow.material_override = glow_mat
	_stream_dst_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_heal_stream_root.add_child(_stream_dst_glow)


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
		_crystal.rotation.y += delta * 2.2
		_crystal.position.y = _crystal_base_y + sin(_age * 3.2) * 0.08
	if _shroud_funnel != null and _shroud_funnel.visible:
		_shroud_funnel.rotation.y += delta * 3.8

	_update_heal_beam()


func _bezier2(p0: Vector3, p1: Vector3, p2: Vector3, t: float) -> Vector3:
	var omt := 1.0 - t
	return p0 * (omt * omt) + p1 * (2.0 * omt * t) + p2 * (t * t)


func _update_heal_beam() -> void:
	if _heal_stream_root == null or _stream_ribbon_mesh == null or _stream_helix_mesh == null:
		return
	if not can_be_attacked or boss_ref == null or not is_instance_valid(boss_ref) or not is_inside_tree():
		_heal_stream_root.visible = false
		return

	var a := global_position + Vector3(0.0, _beam_origin_y, 0.0)
	var b := boss_ref.global_position + Vector3(0.0, 2.30, 0.0)
	var diff := b - a
	var dist := diff.length()
	if dist < 0.25:
		_heal_stream_root.visible = false
		return

	_heal_stream_root.visible = true
	_heal_stream_root.global_position = Vector3.ZERO
	_heal_stream_root.global_basis = Basis.IDENTITY

	var dir := diff / dist
	var side_x := dir.cross(Vector3.UP)
	if side_x.length_squared() < 0.001:
		side_x = Vector3.RIGHT
	side_x = side_x.normalized()
	var side_y := side_x.cross(dir).normalized()

	var sway := sin(_age * 2.8) * 0.22
	var ctrl := (a + b) * 0.5 + Vector3(0.0, 1.35 + sway * 0.6, 0.0) + side_x * sway

	# Lớp 1A: Hai dải chữ thập vuông góc theo đường cong Bezier
	var segs := 18
	_stream_ribbon_mesh.clear_surfaces()
	for axis_vec in [side_x, side_y]:
		_stream_ribbon_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for i in range(segs + 1):
			var t := float(i) / float(segs)
			var p := _bezier2(a, ctrl, b, t)
			var hw := lerpf(0.20, 0.14, t) * (0.75 + 0.35 * sin(t * PI))
			var col := Color(1.0, 1.0, 1.0, clampf(0.45 + 0.55 * sin(t * PI), 0.25, 1.0))
			_stream_ribbon_mesh.surface_set_normal(side_y if axis_vec == side_x else side_x)
			_stream_ribbon_mesh.surface_set_color(col)
			_stream_ribbon_mesh.surface_set_uv(Vector2(t, 0.0))
			_stream_ribbon_mesh.surface_add_vertex(p - axis_vec * hw)
			_stream_ribbon_mesh.surface_set_normal(side_y if axis_vec == side_x else side_x)
			_stream_ribbon_mesh.surface_set_color(col)
			_stream_ribbon_mesh.surface_set_uv(Vector2(t, 1.0))
			_stream_ribbon_mesh.surface_add_vertex(p + axis_vec * hw)
		_stream_ribbon_mesh.surface_end()

	# Lớp 1B: 2 dải lụa xoắn ốc quấn quanh đường cong Bezier
	var h_segs := 22
	_stream_helix_mesh.clear_surfaces()
	for strand in range(2):
		var phase := float(strand) * PI - _age * 6.5
		_stream_helix_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for i in range(h_segs + 1):
			var t := float(i) / float(h_segs)
			var center_p := _bezier2(a, ctrl, b, t)
			var ang := phase + t * TAU * 2.4
			var r := 0.28 * (0.45 + 0.65 * sin(t * PI))
			var radial := side_x * cos(ang) + side_y * sin(ang)
			var tangent_off := (-side_x * sin(ang) + side_y * cos(ang)) * 0.065
			var p := center_p + radial * r
			var col := Color(1.0, 1.0, 1.0, sin(t * PI))
			_stream_helix_mesh.surface_set_normal(radial)
			_stream_helix_mesh.surface_set_color(col)
			_stream_helix_mesh.surface_set_uv(Vector2(t, 0.0))
			_stream_helix_mesh.surface_add_vertex(p - tangent_off)
			_stream_helix_mesh.surface_set_normal(radial)
			_stream_helix_mesh.surface_set_color(col)
			_stream_helix_mesh.surface_set_uv(Vector2(t, 1.0))
			_stream_helix_mesh.surface_add_vertex(p + tangent_off)
		_stream_helix_mesh.surface_end()

	# Lớp 2: 5 hạt năng lượng hồi máu chạy dọc đường cong về phía Boss
	for mi_idx in range(_stream_motes.size()):
		var t := fmod(_age * 0.92 + float(mi_idx) / float(_stream_motes.size()), 1.0)
		var p := _bezier2(a, ctrl, b, t)
		var ang := t * TAU * 2.0 + float(mi_idx) * 1.3 - _age * 5.0
		var swirl_r := 0.14 * sin(t * PI)
		var mote := _stream_motes[mi_idx]
		mote.global_position = p + (side_x * cos(ang) + side_y * sin(ang)) * swirl_r
		var scl := (0.65 + 0.75 * sin(t * PI)) * (1.0 + 0.25 * sin(_age * 10.0 + float(mi_idx)))
		mote.scale = Vector3.ONE * scl
		mote.rotation.y = -_age * 4.0 + float(mi_idx)
		if mi_idx < _stream_mote_mats.size():
			_stream_mote_mats[mi_idx].albedo_color.a = sin(t * PI) * 0.95

	var src_pulse := 0.85 + 0.25 * sin(_age * 9.0)
	var dst_pulse := 1.0 + 0.30 * sin(_age * 11.0 + 1.2)
	if _stream_src_glow != null:
		_stream_src_glow.global_position = a
		_stream_src_glow.scale = Vector3.ONE * src_pulse
	if _stream_dst_glow != null:
		_stream_dst_glow.global_position = b
		_stream_dst_glow.scale = Vector3.ONE * dst_pulse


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
	if _heal_stream_root != null and not enabled:
		_heal_stream_root.visible = false
	if _hp_bar != null:
		_hp_bar.visible = enabled and (_wind_hits_left < maxi(wind_hits_required, 1))
	if _shroud_funnel != null:
		_shroud_funnel.visible = enabled
	if _ground_mat != null:
		_ground_mat.set_shader_parameter("alpha_strength", 1.25 if enabled else 0.22)


func apply_wind_impulse(vel: Vector3 = Vector3.ZERO) -> void:
	if not can_be_attacked or is_dispersed or _hit_cd > 0.0:
		return
	if Vector2(vel.x, vel.z).length_squared() > 0.001:
		_last_wind_dir = Vector3(vel.x, 0.0, vel.z).normalized()
	else:
		_infer_wind_dir_from_player()
	var in_tornado := is_inside_tree() and get_tree() != null and not get_tree().get_nodes_in_group(&"fan_tornado").is_empty()
	var heavy := in_tornado or vel.length() >= 11.5
	_apply_wind_hit(2 if heavy else 1)


func on_tail_hit(from_pos: Vector3, is_heavy: bool = false) -> void:
	if not can_be_attacked or is_dispersed or _hit_cd > 0.0:
		return
	var by_fan := _has_fan_wind_source()
	if not by_fan and not ENDLESS_HOOKS.any_weapon():
		return
	var diff := Vector3(global_position.x - from_pos.x, 0.0, global_position.z - from_pos.z)
	if diff.length_squared() > 0.001:
		_last_wind_dir = diff.normalized()
	else:
		_infer_wind_dir_from_player()
	# Quạt: đòn nặng tính 2 như gốc. Vô Tận, vũ khí khác: 1 nấc mỗi nhát
	_apply_wind_hit(2 if by_fan and is_heavy else 1)


## Bán kính thân Trụ (Foxy hút lại gần / đạn, Búa đo tới mép này)
func body_radius() -> float:
	return BODY_RADIUS


func is_aimable() -> bool:
	return can_be_attacked and not is_dispersed


func _infer_wind_dir_from_player() -> void:
	if not is_inside_tree() or get_tree() == null:
		return
	for p in get_tree().get_nodes_in_group(&"player"):
		if p is Node3D:
			var diff := Vector3(global_position.x - (p as Node3D).global_position.x, 0.0, global_position.z - (p as Node3D).global_position.z)
			if diff.length_squared() > 0.001:
				_last_wind_dir = diff.normalized()
			return


func _apply_wind_hit(hits: int) -> void:
	if not can_be_attacked or is_dispersed or _hit_cd > 0.0:
		return
	_hit_cd = 0.24
	var prev_broken := _compute_broken_tier_count()
	_wind_hits_left -= maxi(hits, 1)
	var new_broken := _compute_broken_tier_count()

	_flash_intact_tiers()

	if _wind_hits_left <= 0:
		is_dispersed = true
		can_be_attacked = false
		collision_layer = 0
		remove_from_group(&"tomb_healing_pillar")
		Sfx.play_3d(&"stone_break", global_position, 1.0, 0.05, 0.88)
		if _hp_bar != null:
			_hp_bar.visible = false
		if _heal_stream_root != null:
			_heal_stream_root.visible = false
		if _shroud_funnel != null:
			_shroud_funnel.visible = false
		if _ground_rune != null:
			_ground_rune.visible = false
		if _light != null:
			_light.light_energy = 0.2

		for t_idx in range(prev_broken, _tier_nodes.size()):
			var delay := float(t_idx - prev_broken) * 0.06
			_detach_and_dissolve_tier(t_idx, delay, true)
		_dissolve_crystal_core(0.32)
		dispersed.emit(self)

		var cleanup_tw := create_tween()
		cleanup_tw.tween_interval(0.45)
		cleanup_tw.tween_callback(queue_free)
		return

	# Vỡ & thổi tan cát các mảng vừa mất từ dưới lên trên
	for t_idx in range(prev_broken, new_broken):
		var delay := float(t_idx - prev_broken) * 0.08
		_detach_and_dissolve_tier(t_idx, delay, false)

	if new_broken > prev_broken:
		_apply_collapsed_height_state(new_broken, true)
	_update_durability_bar()
	if _hp_bar != null:
		_hp_bar.visible = can_be_attacked and (_wind_hits_left < maxi(wind_hits_required, 1))
	_update_shroud_visual_by_ratio()
	if _ground_mat != null:
		_ground_mat.set_shader_parameter("color_edge", BOSS_VFX.REFLECT_CYAN)
	var shake_tw := create_tween()
	shake_tw.tween_property(_visual_root, "position:x", 0.12, 0.04)
	shake_tw.tween_property(_visual_root, "position:x", -0.12, 0.05)
	shake_tw.tween_property(_visual_root, "position:x", 0.0, 0.05)


func _flash_intact_tiers() -> void:
	var mats_to_flash: Array[ShaderMaterial] = []
	for i in range(_tier_mats.size()):
		if i < _tier_broken.size() and not _tier_broken[i]:
			for sm in _tier_mats[i]:
				mats_to_flash.append(sm)
	for cm in _crystal_mats:
		mats_to_flash.append(cm)
	if mats_to_flash.is_empty():
		return
	var tw := create_tween()
	tw.tween_method(func(v: float) -> void:
		for sm in mats_to_flash:
			if is_instance_valid(sm):
				sm.set_shader_parameter("flash_amount", v)
	, 0.9, 0.0, 0.16)


func _detach_and_dissolve_tier(tier_idx: int, delay: float, is_final: bool) -> void:
	if tier_idx < 0 or tier_idx >= _tier_nodes.size():
		return
	if _tier_broken[tier_idx]:
		return
	_tier_broken[tier_idx] = true

	var t_node := _tier_nodes[tier_idx]
	if not is_instance_valid(t_node):
		return

	var saved_xform := t_node.global_transform
	if t_node.get_parent() != null:
		t_node.get_parent().remove_child(t_node)
	_detached_fx_root.add_child(t_node)
	t_node.global_transform = saved_xform

	var local_wind := (t_node.global_transform.basis.inverse() * _last_wind_dir).normalized()
	var mats: Array = _tier_mats[tier_idx]
	for sm in mats:
		if sm is ShaderMaterial:
			(sm as ShaderMaterial).set_shader_parameter("wind_dir", local_wind)

	var b := _tier_bounds[tier_idx]
	var center_y := (b.x + b.y) * 0.5
	var world_center := t_node.global_transform * Vector3(0.0, center_y, 0.0)
	var start_pos := t_node.position
	var end_pos := start_pos + _last_wind_dir * 0.42 + Vector3(0.0, 0.14, 0.0)

	var tw := t_node.create_tween()
	if delay > 0.001:
		tw.tween_interval(delay)
	tw.tween_callback(func() -> void:
		if is_inside_tree():
			var host: Node = get_parent() if get_parent() != null else self
			BOSS_VFX.spawn_sand_blow_burst(host, world_center, _last_wind_dir, is_final)
	)
	tw.tween_method(func(u: float) -> void:
		if not is_instance_valid(t_node):
			return
		t_node.position = start_pos.lerp(end_pos, u)
		for sm in mats:
			if sm is ShaderMaterial:
				(sm as ShaderMaterial).set_shader_parameter("dissolve_progress", u)
	, 0.0, 1.0, 0.32).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		if is_instance_valid(t_node):
			t_node.visible = false
			t_node.queue_free()
	)


func _dissolve_crystal_core(duration: float) -> void:
	if _crystal == null or not is_instance_valid(_crystal):
		return
	var local_wind := (_crystal.global_transform.basis.inverse() * _last_wind_dir).normalized()
	for cm in _crystal_mats:
		if is_instance_valid(cm):
			cm.set_shader_parameter("wind_dir", local_wind)
	var host: Node = get_parent() if get_parent() != null else self
	if is_inside_tree() and _crystal_holder != null:
		BOSS_VFX.spawn_sand_blow_burst(host, _crystal_holder.global_position, _last_wind_dir, true)
	var tw := create_tween()
	tw.tween_method(func(u: float) -> void:
		for cm in _crystal_mats:
			if is_instance_valid(cm):
				cm.set_shader_parameter("dissolve_progress", u)
		if is_instance_valid(_crystal):
			_crystal.scale = Vector3.ONE * lerpf(1.0, 0.35, u)
	, 0.0, 1.0, duration)


func _apply_collapsed_height_state(broken_idx: int, animate_drop: bool) -> void:
	var clamped_idx := clampi(broken_idx, 0, maxi(_tier_bounds.size() - 1, 0))
	var drop_offset := 0.0
	if broken_idx > 0 and clamped_idx < _tier_bounds.size():
		drop_offset = maxf(0.0, _tier_bounds[clamped_idx].x - 0.02)

	var top_y := maxf(1.25, 3.88 - drop_offset)
	_beam_origin_y = maxf(0.95, 3.55 - drop_offset)

	if _col_shape != null and _col_shape.shape is CylinderShape3D:
		var cyl := _col_shape.shape as CylinderShape3D
		cyl.height = maxf(1.15, 3.25 - drop_offset)
		_col_shape.position.y = cyl.height * 0.5
	if _hp_bar != null:
		_hp_bar.position.y = top_y + 0.65
	if _light != null:
		_light.position.y = _beam_origin_y
	if _shroud_funnel != null:
		_shroud_funnel.scale.y = clampf((3.6 - drop_offset) / 3.6, 0.36, 1.0)

	if not animate_drop:
		for i in range(mini(broken_idx, _tier_nodes.size())):
			_tier_broken[i] = true
			if is_instance_valid(_tier_nodes[i]):
				_tier_nodes[i].visible = false
		if _stack_root != null:
			_stack_root.position.y = -drop_offset
		return

	if _stack_root == null:
		return
	if _drop_tween != null and _drop_tween.is_valid():
		_drop_tween.kill()
	_drop_tween = create_tween()
	_drop_tween.tween_interval(0.06)
	_drop_tween.tween_property(_stack_root, "position:y", -drop_offset, 0.15).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_drop_tween.tween_callback(func() -> void:
		if is_inside_tree():
			var host: Node = get_parent() if get_parent() != null else self
			BOSS_VFX.spawn_stone_drop_dust(host, global_position)
	)
	_drop_tween.tween_property(_stack_root, "scale", Vector3(1.04, 0.94, 1.04), 0.05)
	_drop_tween.tween_property(_stack_root, "scale", Vector3.ONE, 0.08).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _update_shroud_visual_by_ratio() -> void:
	var ratio := clampf(float(_wind_hits_left) / float(maxi(wind_hits_required, 1)), 0.0, 1.0)
	if _shroud_mat != null:
		_shroud_mat.set_shader_parameter("color_edge", BOSS_VFX.REFLECT_CYAN.lerp(BOSS_VFX.S1_SAND_GOLD, ratio))
		_shroud_mat.set_shader_parameter("alpha_strength", lerpf(0.55, 1.35, ratio))
	if _shroud_funnel != null:
		var xz := lerpf(0.72, 1.0, ratio)
		_shroud_funnel.scale.x = xz
		_shroud_funnel.scale.z = xz


## Khi Boss đã hồi đầy 100% máu: trụ cát còn lại rã xoáy cát biến mất sạch khỏi sân
func vanish_into_sand() -> void:
	if is_dispersed:
		return
	is_dispersed = true
	can_be_attacked = false
	collision_layer = 0
	remove_from_group(&"tomb_healing_pillar")

	if _hp_bar != null:
		_hp_bar.visible = false
	if _heal_stream_root != null:
		_heal_stream_root.visible = false
	if _shroud_funnel != null:
		_shroud_funnel.visible = false
	if _ground_rune != null:
		_ground_rune.visible = false
	if _light != null:
		_light.light_energy = 0.0

	_last_wind_dir = Vector3(0.0, 1.0, 0.0)
	var mats_remaining: Array[ShaderMaterial] = []
	for i in range(_tier_mats.size()):
		if i < _tier_broken.size() and not _tier_broken[i]:
			for sm in _tier_mats[i]:
				if sm is ShaderMaterial:
					(sm as ShaderMaterial).set_shader_parameter("wind_dir", Vector3(0.0, 1.0, 0.0))
					mats_remaining.append(sm as ShaderMaterial)
	for cm in _crystal_mats:
		if is_instance_valid(cm):
			cm.set_shader_parameter("wind_dir", Vector3(0.0, 1.0, 0.0))
			mats_remaining.append(cm)

	if is_inside_tree():
		var host: Node = get_parent() if get_parent() != null else self
		BOSS_VFX.spawn_sand_blow_burst(host, global_position + Vector3(0.0, 1.4, 0.0), Vector3(0.4, 0.0, 0.4), true)

	var tw := create_tween()
	tw.tween_method(func(u: float) -> void:
		for sm in mats_remaining:
			if is_instance_valid(sm):
				sm.set_shader_parameter("dissolve_progress", u)
		if is_instance_valid(_visual_root):
			_visual_root.scale = Vector3(lerpf(1.0, 0.55, u), 1.0, lerpf(1.0, 0.55, u))
	, 0.0, 1.0, 0.34)
	tw.tween_callback(queue_free)
