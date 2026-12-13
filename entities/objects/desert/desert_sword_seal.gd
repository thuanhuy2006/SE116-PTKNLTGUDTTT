class_name DesertSwordSeal
extends StaticBody3D

## Trụ Cơ Quan Cổ Đại Bị Dây Gai Khô Quấn (Desert Sword Seal Pillar):
## - Trạng thái ban đầu bị dây gai khô quấn kín và ngưng hoạt động (đá cổ ngữ tắt tối, tinh thể đứng yên).
## - Chỉ có thể dùng Kiếm (&"Sword") chém đứt đám dây gai khô:
##   dây gai văng nát cùng nhát chém, cổ ngữ trên thân trụ bừng sáng và lõi tinh thể nhấc lên xoay rực rỡ (is_on = true).
## - Đánh bằng Búa / Quạt / Súng chỉ làm đám dây gai rung nhẹ và báo HUD cần dùng Kiếm.

const CORE_DORMANT_COLOR := Color(0.24, 0.36, 0.38)
const CORE_AWAKE_COLOR := Color(0.26, 0.96, 0.84)
const RUNE_DORMANT_COLOR := Color(0.16, 0.24, 0.25)
const RUNE_AWAKE_COLOR := Color(0.22, 0.94, 0.84)

var is_on: bool = false
var _wraps: Node3D
var _core: MeshInstance3D
var _base: Node3D
var _core_mat: StandardMaterial3D
var _rune_mat: StandardMaterial3D
var _glow_light: OmniLight3D
var _aura_ring: MeshInstance3D
var _aura_mat: StandardMaterial3D
var _hint_cd: float = 0.0
var _time: float = 0.0
var _core_base_y: float = 0.0
var _core_lift: float = 0.0
var _awake_t: float = 0.0
var _slash_flash: float = 0.0


func _ready() -> void:
	if not is_in_group(&"tail_hittable"):
		add_to_group(&"tail_hittable")
	if not is_in_group(&"weapon_switch"):
		add_to_group(&"weapon_switch")
	if not is_in_group(&"no_gun_auto_aim"):
		add_to_group(&"no_gun_auto_aim")

	collision_layer = 1 | 4
	collision_mask = 1

	_base = get_node_or_null("SealPillarBase") as Node3D
	_wraps = get_node_or_null("SealWraps") as Node3D
	_core = get_node_or_null("SealCoreCrystal") as MeshInstance3D

	if _core != null:
		_core_base_y = _core.position.y

	_bind_instance_materials()
	_setup_live_vfx()
	_apply_visual_state(true)


func _bind_instance_materials() -> void:
	var targets: Array[MeshInstance3D] = []
	for node in [_core, _wraps, _base]:
		if node is MeshInstance3D:
			targets.append(node as MeshInstance3D)
	for mi in targets:
		if mi.mesh == null:
			continue
		for si in range(mi.mesh.get_surface_count()):
			var mat := mi.get_surface_override_material(si)
			if mat == null:
				mat = mi.mesh.surface_get_material(si)
			if not (mat is StandardMaterial3D):
				continue
			var sm := mat as StandardMaterial3D
			var rname := sm.resource_name
			if rname == "mat_seal_core" and _core_mat == null:
				_core_mat = sm.duplicate() as StandardMaterial3D
				_core_mat.emission_enabled = true
				mi.set_surface_override_material(si, _core_mat)
			elif rname == "mat_seal_rune" and _rune_mat == null:
				_rune_mat = sm.duplicate() as StandardMaterial3D
				_rune_mat.emission_enabled = true
				mi.set_surface_override_material(si, _rune_mat)


func _setup_live_vfx() -> void:
	_glow_light = get_node_or_null("SealGlowLight") as OmniLight3D
	if _glow_light == null:
		_glow_light = OmniLight3D.new()
		_glow_light.name = "SealGlowLight"
		_glow_light.position = Vector3(0.0, 3.08, 0.0)
		_glow_light.omni_range = 4.8
		_glow_light.omni_attenuation = 1.4
		add_child(_glow_light)

	_aura_ring = get_node_or_null("SealAuraRing") as MeshInstance3D
	if _aura_ring == null:
		_aura_ring = MeshInstance3D.new()
		_aura_ring.name = "SealAuraRing"
		var torus := TorusMesh.new()
		torus.inner_radius = 0.62
		torus.outer_radius = 0.68
		torus.rings = 24
		torus.ring_segments = 6
		_aura_ring.mesh = torus
		_aura_ring.position = Vector3(0.0, 3.08, 0.0)
		_aura_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

		_aura_mat = StandardMaterial3D.new()
		_aura_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_aura_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_aura_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_aura_mat.no_depth_test = false
		_aura_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_aura_ring.material_override = _aura_mat
		add_child(_aura_ring)


func _apply_visual_state(immediate: bool) -> void:
	if is_on:
		_awake_t = 1.0
		_core_lift = 0.18
		if _wraps != null:
			_wraps.visible = false
		if _core != null:
			_core.position.y = _core_base_y + 0.18
		if _core_mat != null:
			_core_mat.albedo_color = CORE_AWAKE_COLOR
			_core_mat.emission = Color(0.18, 0.96, 0.82)
			_core_mat.emission_energy_multiplier = 4.6
		if _rune_mat != null:
			_rune_mat.albedo_color = RUNE_AWAKE_COLOR
			_rune_mat.emission = Color(0.16, 0.92, 0.82)
			_rune_mat.emission_energy_multiplier = 3.2
		if _glow_light != null:
			_glow_light.light_color = Color(0.24, 0.96, 0.84)
			_glow_light.light_energy = 2.2
		if _aura_ring != null and _aura_mat != null:
			_aura_ring.visible = true
			_aura_ring.position = Vector3(0.0, 3.08, 0.0)
			_aura_ring.scale = Vector3(0.80, 1.0, 0.80)
			_aura_mat.albedo_color = Color(0.24, 0.96, 0.86, 0.60)
	else:
		_awake_t = 0.0
		_core_lift = 0.0
		if _wraps != null:
			_wraps.visible = true
			if immediate:
				_wraps.scale = Vector3.ONE
		if _core != null:
			_core.position.y = _core_base_y
		if _core_mat != null:
			_core_mat.albedo_color = CORE_DORMANT_COLOR
			_core_mat.emission = Color(0.18, 0.96, 0.82)
			_core_mat.emission_energy_multiplier = 0.12
		if _rune_mat != null:
			_rune_mat.albedo_color = RUNE_DORMANT_COLOR
			_rune_mat.emission = Color(0.16, 0.92, 0.82)
			_rune_mat.emission_energy_multiplier = 0.0
		if _glow_light != null:
			_glow_light.light_color = Color(0.24, 0.96, 0.84)
			_glow_light.light_energy = 0.0
		if _aura_ring != null and _aura_mat != null:
			_aura_ring.visible = false
			_aura_ring.position = Vector3(0.0, 3.08, 0.0)
			_aura_ring.scale = Vector3(0.30, 1.0, 0.30)
			_aura_mat.albedo_color = Color(0.24, 0.96, 0.86, 0.0)


func _process(delta: float) -> void:
	_time += delta
	if _hint_cd > 0.0:
		_hint_cd = maxf(0.0, _hint_cd - delta)
	if _slash_flash > 0.0:
		_slash_flash = maxf(0.0, _slash_flash - delta * 2.2)

	if not is_on:
		return

	var pulse := 0.5 + 0.5 * sin(_time * 2.8)
	if _core != null:
		_core_lift = lerpf(_core_lift, 0.18, minf(1.0, delta * 5.0))
		_core.position.y = _core_base_y + _core_lift + sin(_time * 2.4) * 0.055 * _awake_t
		_core.rotation.y += delta * (2.4 * _awake_t)

	if _core_mat != null:
		_core_mat.albedo_color = CORE_DORMANT_COLOR.lerp(CORE_AWAKE_COLOR, _awake_t)
		_core_mat.emission_energy_multiplier = lerpf(0.12, 4.35, _awake_t) + pulse * 0.50 * _awake_t + _slash_flash * 1.8
	if _rune_mat != null:
		_rune_mat.albedo_color = RUNE_DORMANT_COLOR.lerp(RUNE_AWAKE_COLOR, _awake_t)
		_rune_mat.emission_energy_multiplier = lerpf(0.0, 3.0, _awake_t) + pulse * 0.40 * _awake_t + _slash_flash * 1.2
	if _aura_ring != null and _aura_ring.visible:
		_aura_ring.rotation.y -= delta * 1.8
		_aura_ring.rotation.x = sin(_time * 1.6) * 0.10


func can_highlight() -> bool:
	return not is_on


func on_shot(_impact_pos: Variant = null) -> void:
	if not is_on:
		_wrong_weapon()


func on_tail_hit(_from: Variant = null, _from_echo: bool = false) -> void:
	if is_on:
		return
	var p := _find_player()
	if p != null and String(p.get("current_weapon")).to_lower() == "sword":
		activate()
	else:
		_wrong_weapon()


func activate() -> void:
	if is_on:
		return
	is_on = true
	_slash_flash = 1.0

	var ignite_tw := create_tween().set_parallel(true)
	ignite_tw.tween_property(self, "_awake_t", 1.0, 0.40).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if _glow_light != null:
		_glow_light.light_color = Color(0.24, 0.96, 0.84)
		ignite_tw.tween_property(_glow_light, "light_energy", 2.2, 0.40)

	if _aura_ring != null and _aura_mat != null:
		_aura_ring.visible = true
		_aura_ring.position = Vector3(0.0, 3.08, 0.0)
		_aura_ring.scale = Vector3(0.30, 1.0, 0.30)
		_aura_mat.albedo_color = Color(0.24, 0.96, 0.86, 0.0)
		ignite_tw.tween_property(_aura_ring, "scale", Vector3(0.80, 1.0, 0.80), 0.40).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		ignite_tw.tween_property(_aura_mat, "albedo_color", Color(0.24, 0.96, 0.86, 0.60), 0.32)

	if _wraps != null and _wraps.visible:
		var tw := create_tween().set_parallel(true)
		tw.tween_property(_wraps, "scale", Vector3(1.50, 0.14, 1.50), 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.chain().tween_callback(func() -> void:
			if _wraps != null:
				_wraps.visible = false
		)

	if is_inside_tree():
		_spawn_slash_burst()


func _spawn_slash_burst() -> void:
	var burst := Node3D.new()
	burst.name = "SlashBurstVFX"
	burst.position = Vector3(0.0, 1.55, 0.0)
	add_child(burst)

	# 2 vệt chém sáng chéo (vàng-ngọc) quét ngang đám dây gai
	for idx in 2:
		var slash := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(2.25, 0.22)
		slash.mesh = qm
		slash.rotation = Vector3(0.20 if idx == 0 else -0.20, idx * PI * 0.5 + 0.35, 0.44 if idx == 0 else -0.44)
		slash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var sm := StandardMaterial3D.new()
		sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		sm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		sm.cull_mode = BaseMaterial3D.CULL_DISABLED
		sm.albedo_color = Color(1.0, 0.90, 0.42, 0.96) if idx == 0 else Color(0.28, 0.98, 0.88, 0.96)
		slash.material_override = sm
		burst.add_child(slash)

		var stw := create_tween().set_parallel(true)
		stw.tween_property(slash, "scale", Vector3(1.60, 0.14, 1.0), 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		stw.tween_property(sm, "albedo_color:a", 0.0, 0.28)

	# 16 mảnh văng: khúc dây gỗ khô, gai nhọn gãy và tia sáng thức tỉnh xanh ngọc/vàng
	for i in 16:
		var shard := MeshInstance3D.new()
		var kind := i % 3
		var bm := BoxMesh.new()
		if kind == 0:
			bm.size = Vector3(0.11, 0.08, 0.28) # khúc dây gỗ khô
		elif kind == 1:
			bm.size = Vector3(0.06, 0.06, 0.18) # mảnh gai bạc nắng
		else:
			bm.size = Vector3(0.10, 0.10, 0.10) # tia sáng thức tỉnh
		shard.mesh = bm
		shard.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var s_mat := StandardMaterial3D.new()
		s_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		s_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		if kind == 0:
			s_mat.albedo_color = Color(0.36, 0.24, 0.14, 1.0)
		elif kind == 1:
			s_mat.albedo_color = Color(0.78, 0.66, 0.46, 1.0)
		else:
			s_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			s_mat.albedo_color = Color(0.30, 0.98, 0.86, 1.0) if (i % 2 == 0) else Color(1.0, 0.82, 0.34, 1.0)
		shard.material_override = s_mat

		var ang := TAU * float(i) / 16.0 + 0.14
		var radial := Vector3(cos(ang), 0.0, sin(ang))
		shard.position = radial * 0.58 + Vector3(0.0, (float(i % 5) - 2.0) * 0.24, 0.0)
		burst.add_child(shard)

		var dist := 1.45 if kind == 0 else (1.65 if kind == 1 else 1.85)
		var end_y := -0.45 if kind != 2 else 0.42
		var end_pos := radial * dist + Vector3(0.0, end_y + (float(i % 3) - 1.0) * 0.20, 0.0)
		var end_rot := Vector3(ang * 2.4, ang * 3.6, 3.1 if kind != 2 else -3.5)
		var btw := create_tween().set_parallel(true)
		btw.tween_property(shard, "position", end_pos, 0.46).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		btw.tween_property(shard, "rotation", end_rot, 0.46)
		btw.tween_property(shard, "scale", Vector3.ONE * 0.05, 0.48).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		btw.tween_property(s_mat, "albedo_color:a", 0.0, 0.48)

	var clean_tw := create_tween()
	clean_tw.tween_interval(0.50)
	clean_tw.tween_callback(func() -> void:
		if is_instance_valid(burst):
			burst.queue_free()
	)


func _wrong_weapon() -> void:
	if _wraps != null and _wraps.visible:
		var tw := create_tween()
		tw.tween_property(_wraps, "rotation:y", 0.09, 0.04)
		tw.tween_property(_wraps, "rotation:y", -0.09, 0.04)
		tw.tween_property(_wraps, "rotation:y", 0.0, 0.04)
	if _hint_cd <= 0.0:
		_hint_cd = 2.2
		if is_inside_tree():
			get_tree().call_group("hud", "flash_message", "Dây gai khô quấn quá chặt — cần Kiếm sắc để chém đứt!", 2.0)


func _find_player() -> Node3D:
	if not is_inside_tree():
		return null
	var ps := get_tree().get_nodes_in_group("player")
	return ps[0] as Node3D if ps.size() > 0 else null


## Huy hiệu InteractHighlight: icon vũ khí cần dùng (12/2026)
func interact_weapon() -> StringName:
	return &"Sword"
