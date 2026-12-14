class_name CrystalReflectorPillar
extends StaticBody3D

## Trụ Pha Lê Phản Xạ Tia Sáng (Crystal Reflection Cave Puzzle):
## - Dùng QUẠT (đòn quạt / sóng gió) để xoay trụ pha lê thêm `step_angle_deg` (mặc định 90° – Bắc → Tây → Nam → Đông),
##   giống thử thách xoay gương mặt trời ở Sa mạc (12/2026: trước dùng Búa). Mỗi lần xoay cách nhau ≥ `turn_cooldown` giây
##   – một đòn đánh gọi trúng nhiều lần (đòn chém + sóng gió) trước đây xoay 2 nấc = 180° nên trụ chỉ đổi Bắc ↔ Nam.
## - Nếu `is_emitter = true`: Tự hứng tia sáng chiếu qua khe trần hang (kèm ống tia sáng vàng) và phóng tia sáng lam tím về phía trước.
## - Nếu `is_emitter = false`: Chỉ phóng tia phản xạ khi nhận được tia chiếu tới từ trụ pha lê khác.
## - Không phụ thuộc DayNight.

@export var is_emitter: bool = false
@export var beam_angle_deg: float = 0.0
@export var step_angle_deg: float = 90.0
@export var max_length: float = 40.0
@export var beam_height: float = 1.95
## Vũ khí xoay được trụ (&"" = vũ khí nào cũng được)
@export var turn_weapon: StringName = &"Fan"
@export var turn_cooldown: float = 0.4
@export var hint_text: String = "Trụ pha lê đứng trên bệ xoay – dùng Quạt thổi để xoay hướng tia sáng!"

var _powered_by_other: float = 0.0
var _hint_cd: float = 0.0
var _turn_cd: float = 0.0
var _anim_t: float = 0.0
var _visual_yaw_deg: float = 0.0
var _pivot_node: Node3D
var _beam_root: Node3D
var _beam_mesh: MeshInstance3D
var _beam_mat: StandardMaterial3D
var _beam_halo: MeshInstance3D
var _beam_halo_mat: ShaderMaterial
var _origin_flare: MeshInstance3D
var _impact_flare: MeshInstance3D
var _skylight_core: MeshInstance3D
var _skylight_mesh: MeshInstance3D
var _skylight_spot: SpotLight3D
var _pillar_light: OmniLight3D


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	add_to_group("tail_hittable")
	add_to_group("crystal_reflector")
	if turn_weapon == &"Fan":
		add_to_group(&"wind_pushable")
		add_to_group(&"no_gun_auto_aim")
	_pivot_node = get_node_or_null("TurntablePivot") as Node3D

	_setup_beam_visuals()
	_setup_pillar_light()
	if is_emitter:
		_setup_skylight_shaft()

	_visual_yaw_deg = beam_angle_deg
	_apply_rotation(true)


func _setup_beam_visuals() -> void:
	_beam_root = get_node_or_null("BeamRoot") as Node3D
	if _beam_root == null:
		_beam_root = Node3D.new()
		_beam_root.name = "BeamRoot"
		add_child(_beam_root)

	_beam_mesh = _beam_root.get_node_or_null("BeamMesh") as MeshInstance3D
	if _beam_mesh == null:
		_beam_mesh = MeshInstance3D.new()
		_beam_mesh.name = "BeamMesh"
		var bm := CylinderMesh.new()
		bm.top_radius = 0.055
		bm.bottom_radius = 0.055
		bm.height = 1.0
		bm.radial_segments = 12
		bm.cap_top = false
		bm.cap_bottom = false
		_beam_mesh.mesh = bm
		_beam_mesh.rotation_degrees.x = 90.0
		_beam_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_beam_root.add_child(_beam_mesh)

	_beam_mat = StandardMaterial3D.new()
	_beam_mat.render_priority = 4
	_beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_beam_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_beam_mat.disable_fog = true
	_beam_mat.albedo_color = Color(1.0, 0.96, 0.78, 0.96)
	_beam_mat.emission_enabled = true
	_beam_mat.emission = Color(1.0, 0.88, 0.48)
	_beam_mat.emission_energy_multiplier = 2.4
	_beam_mesh.material_override = _beam_mat

	_beam_halo = _beam_root.get_node_or_null("BeamHalo") as MeshInstance3D
	if _beam_halo == null:
		_beam_halo = MeshInstance3D.new()
		_beam_halo.name = "BeamHalo"
		var hm := CylinderMesh.new()
		hm.top_radius = 0.22
		hm.bottom_radius = 0.22
		hm.height = 1.0
		hm.radial_segments = 16
		hm.cap_top = false
		hm.cap_bottom = false
		_beam_halo.mesh = hm
		_beam_halo.rotation_degrees.x = 90.0
		_beam_halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_beam_root.add_child(_beam_halo)

	var halo_sh := Shader.new()
	halo_sh.code = """shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
void fragment() {
	float ndv = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	float glow = pow(ndv, 2.2);
	float end_fade = smoothstep(0.0, 0.03, UV.y) * (1.0 - smoothstep(0.97, 1.0, UV.y));
	float flow = 0.86 + 0.14 * sin(UV.y * 18.0 - TIME * 7.0);
	ALBEDO = vec3(1.0, 0.68, 0.16) * glow * end_fade * flow * 0.85;
	ALPHA = 1.0;
}
"""
	_beam_halo_mat = ShaderMaterial.new()
	_beam_halo_mat.shader = halo_sh
	_beam_halo_mat.render_priority = 5
	_beam_halo.material_override = _beam_halo_mat

	_origin_flare = _ensure_flare_sphere("BeamOriginFlare", 0.19, Vector3(1.0, 0.88, 0.45), 0.95)
	_impact_flare = _ensure_flare_sphere("BeamImpactFlare", 0.24, Vector3(1.0, 0.72, 0.22), 1.1)


func _ensure_flare_sphere(node_name: String, radius: float, glow_color: Vector3, intensity: float) -> MeshInstance3D:
	var mi := get_node_or_null(node_name) as MeshInstance3D
	if mi == null:
		mi = MeshInstance3D.new()
		mi.name = node_name
		var sm := SphereMesh.new()
		sm.radius = radius
		sm.height = radius * 2.0
		sm.radial_segments = 14
		sm.rings = 8
		mi.mesh = sm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode blend_add, unshaded, cull_back, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec3 glow_color = vec3(1.0, 0.88, 0.45);
uniform float intensity = 0.95;
void fragment() {
	float ndv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float core = pow(ndv, 2.4);
	ALBEDO = glow_color * core * intensity;
	ALPHA = 1.0;
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.render_priority = 6
	mat.set_shader_parameter(&"glow_color", glow_color)
	mat.set_shader_parameter(&"intensity", intensity)
	mi.material_override = mat
	mi.visible = false
	return mi


func _setup_pillar_light() -> void:
	_pillar_light = get_node_or_null("PillarLight") as OmniLight3D
	if _pillar_light != null:
		return
	_pillar_light = OmniLight3D.new()
	_pillar_light.name = "PillarLight"
	_pillar_light.position = Vector3(0.0, 2.25, 0.0)
	_pillar_light.omni_range = 7.5
	_pillar_light.shadow_enabled = false
	_pillar_light.light_color = Color(1.0, 0.84, 0.42) if is_emitter else Color(0.85, 0.65, 0.32)
	_pillar_light.light_energy = 1.9 if is_emitter else 0.55
	add_child(_pillar_light)


func _setup_skylight_shaft() -> void:
	if get_node_or_null("SkylightCore") == null:
		_skylight_core = MeshInstance3D.new()
		_skylight_core.name = "SkylightCore"
		var core_cyl := CylinderMesh.new()
		core_cyl.top_radius = 0.10
		core_cyl.bottom_radius = 0.055
		core_cyl.height = 10.0
		core_cyl.radial_segments = 14
		core_cyl.cap_top = false
		core_cyl.cap_bottom = false
		_skylight_core.mesh = core_cyl
		_skylight_core.position = Vector3(0.0, beam_height + 5.0, 0.0)
		_skylight_core.rotation_degrees = Vector3.ZERO
		_skylight_core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var core_sh := Shader.new()
		core_sh.code = """shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
void fragment() {
	float top_fade = smoothstep(0.0, 0.15, UV.y);
	float bot_fade = 1.0 - smoothstep(0.95, 1.0, UV.y);
	float ndv = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	float core = pow(ndv, 1.6);
	ALBEDO = vec3(1.0, 0.94, 0.68) * core * top_fade * bot_fade * 1.45;
	ALPHA = 1.0;
}
"""
		var core_mat := ShaderMaterial.new()
		core_mat.shader = core_sh
		core_mat.render_priority = 5
		_skylight_core.material_override = core_mat
		add_child(_skylight_core)

	if get_node_or_null("SkylightShaft") == null:
		_skylight_mesh = MeshInstance3D.new()
		_skylight_mesh.name = "SkylightShaft"
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.60
		cyl.bottom_radius = 0.28
		cyl.height = 10.0
		cyl.radial_segments = 16
		cyl.cap_top = false
		cyl.cap_bottom = false
		_skylight_mesh.mesh = cyl
		_skylight_mesh.position = Vector3(0.0, beam_height + 5.0, 0.0)
		_skylight_mesh.rotation_degrees = Vector3.ZERO
		_skylight_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var sh := Shader.new()
		sh.code = """shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
void fragment() {
	float top_fade = smoothstep(0.0, 0.22, UV.y);
	float bot_fade = 1.0 - smoothstep(0.88, 1.0, UV.y);
	float ndv = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	float edge = pow(ndv, 1.35);
	ALBEDO = vec3(1.0, 0.82, 0.34);
	ALPHA = 0.34 * top_fade * bot_fade * edge;
}
"""
		var smat := ShaderMaterial.new()
		smat.shader = sh
		smat.render_priority = 4
		_skylight_mesh.material_override = smat
		add_child(_skylight_mesh)

	if get_node_or_null("SkylightSpot") == null:
		_skylight_spot = SpotLight3D.new()
		_skylight_spot.name = "SkylightSpot"
		_skylight_spot.position = Vector3(0.0, 9.5, 0.0)
		_skylight_spot.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
		_skylight_spot.spot_range = 12.5
		_skylight_spot.spot_angle = 22.0
		_skylight_spot.light_color = Color(1.0, 0.86, 0.45)
		_skylight_spot.light_energy = 2.6
		_skylight_spot.shadow_enabled = false
		add_child(_skylight_spot)


func _process(delta: float) -> void:
	if _hint_cd > 0.0:
		_hint_cd -= delta
	_turn_cd = maxf(_turn_cd - delta, 0.0)
	_anim_t += delta
	if _beam_halo != null and _beam_halo.visible:
		var p := 1.0 + 0.09 * sin(_anim_t * 6.5)
		_beam_halo.scale = Vector3(p, 1.0, p)
	if _origin_flare != null and _origin_flare.visible:
		_origin_flare.scale = Vector3.ONE * (1.0 + 0.08 * sin(_anim_t * 5.2))
	if _impact_flare != null and _impact_flare.visible:
		_impact_flare.scale = Vector3.ONE * (1.0 + 0.11 * cos(_anim_t * 6.0))


func can_highlight() -> bool:
	return true


func on_tail_hit(_attacker_pos: Vector3, _from_echo: bool) -> void:
	if turn_weapon != &"":
		var p := get_tree().get_first_node_in_group("player")
		if p == null or StringName(p.get("current_weapon")) != turn_weapon:
			_shake_wrong()
			return
	_turn()


## Sóng gió của Quạt (fan_wind_wave / lốc) chạm trụ
func apply_wind_impulse(_vel: Vector3 = Vector3.ZERO) -> void:
	if turn_weapon == &"Fan":
		_turn()


func _turn() -> void:
	if _turn_cd > 0.0:
		return
	_turn_cd = turn_cooldown
	Sfx.play_3d(&"lever_gate", global_position, -2.0, 0.05)
	_visual_yaw_deg += step_angle_deg
	beam_angle_deg = fposmod(beam_angle_deg + step_angle_deg, 360.0)
	_apply_rotation(false)


func receive_relay_beam() -> void:
	_powered_by_other = 0.18


func _apply_rotation(instant: bool) -> void:
	var target_yaw := deg_to_rad(_visual_yaw_deg)
	if _pivot_node != null:
		if instant:
			_pivot_node.rotation.y = target_yaw
		else:
			var tw := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			tw.tween_property(_pivot_node, "rotation:y", target_yaw, 0.22)


func _shake_wrong() -> void:
	if _pivot_node != null:
		var tw := create_tween()
		tw.tween_property(_pivot_node, "position:x", 0.06, 0.04)
		tw.tween_property(_pivot_node, "position:x", -0.06, 0.04)
		tw.tween_property(_pivot_node, "position:x", 0.0, 0.04)
	if _hint_cd <= 0.0:
		_hint_cd = 2.2
		get_tree().call_group("hud", "flash_message", hint_text, 2.0)


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_powered_by_other = maxf(_powered_by_other - delta, 0.0)
	var active := is_emitter or (_powered_by_other > 0.0)

	var yaw := deg_to_rad(beam_angle_deg)
	# Mặt trước trong Godot hướng -Z: xoay +yaw quanh +Y cho hướng (-sin(yaw), 0, -cos(yaw))
	var local_dir := Vector3(-sin(yaw), 0.0, -cos(yaw)).normalized()
	var dir := (global_transform.basis * local_dir).normalized()
	var origin := global_position + Vector3(0.0, beam_height, 0.0)
	var actual_len := 1.35
	var hit_pos := origin + dir * actual_len
	var did_hit := false
	var hit_is_crystal := false

	if _pillar_light != null:
		if active:
			_pillar_light.light_color = Color(1.0, 0.84, 0.42)
			_pillar_light.light_energy = 1.9 if is_emitter else 1.5
		else:
			_pillar_light.light_color = Color(0.85, 0.65, 0.32)
			_pillar_light.light_energy = 0.55

	if active:
		if _beam_mat != null:
			_beam_mat.albedo_color = Color(1.0, 0.96, 0.78, 0.96)
			_beam_mat.emission = Color(1.0, 0.88, 0.48)
			_beam_mat.emission_energy_multiplier = 2.4
		if _beam_mesh != null:
			_beam_mesh.scale = Vector3.ONE
		if _beam_halo != null:
			_beam_halo.visible = true

		var from := origin + dir * 0.85
		var to := origin + dir * max_length

		var space := get_world_3d().direct_space_state
		var q := PhysicsRayQueryParameters3D.create(from, to, 1)
		q.exclude = [get_rid()]
		var hit := space.intersect_ray(q)
		actual_len = max_length
		if not hit.is_empty():
			did_hit = true
			hit_pos = hit.position
			actual_len = origin.distance_to(hit_pos)
			var collider: Object = hit.collider
			if collider is Node:
				var node := collider as Node
				var target_node: Node3D = null
				if node.has_method("receive_beam"):
					node.call("receive_beam", false)
					target_node = node as Node3D
					hit_is_crystal = true
				elif node.get_parent() and node.get_parent().has_method("receive_beam"):
					node.get_parent().call("receive_beam", false)
					target_node = node.get_parent() as Node3D
					hit_is_crystal = true
				elif node != self and node.has_method("receive_relay_beam"):
					node.call("receive_relay_beam")
					target_node = node as Node3D
					hit_is_crystal = true
				elif node.get_parent() and node.get_parent() != self and node.get_parent().has_method("receive_relay_beam"):
					node.get_parent().call("receive_relay_beam")
					target_node = node.get_parent() as Node3D
					hit_is_crystal = true
				if target_node != null:
					hit_pos = Vector3(target_node.global_position.x, origin.y, target_node.global_position.z)
					actual_len = origin.distance_to(hit_pos)
	else:
		if _beam_mat != null:
			_beam_mat.albedo_color = Color(1.0, 0.78, 0.32, 0.26)
			_beam_mat.emission = Color(1.0, 0.70, 0.22)
			_beam_mat.emission_energy_multiplier = 0.5
		if _beam_mesh != null:
			_beam_mesh.scale = Vector3(0.65, 1.0, 0.65)
		if _beam_halo != null:
			_beam_halo.visible = false

	if _beam_root != null:
		_beam_root.visible = actual_len > 0.25
		var mid := origin + dir * (actual_len * 0.5)
		_beam_root.global_position = mid
		_beam_root.global_rotation = Vector3(0.0, atan2(-dir.x, -dir.z), 0.0)
		_beam_root.scale = Vector3(1.0, 1.0, maxf(actual_len, 0.1))

	if _origin_flare != null:
		_origin_flare.visible = active
		_origin_flare.global_position = origin
	if _impact_flare != null:
		_impact_flare.visible = active and did_hit and not hit_is_crystal and actual_len < max_length - 0.05
		_impact_flare.global_position = hit_pos


## Huy hiệu InteractHighlight: icon vũ khí cần dùng (12/2026)
func interact_weapon() -> StringName:
	return turn_weapon


## InteractHighlight: chỉ tính khối trụ + bệ xoay (bỏ tia sáng / cột nắng dài – đốm sáng, huy hiệu lệch khỏi trụ)
func highlight_root() -> Node:
	return _pivot_node if _pivot_node != null else self
