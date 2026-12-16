@tool
class_name SylphModel
extends Node3D

## Model tinh linh gió Sylph (dựng bằng Blender – tools/blender/build_sylph.py → assets/models/npc/sylph/sylph.glb, theo tranh mẫu):
## thiếu nữ tí hon tóc vàng chanh dựng ngược, váy quây xanh lá xòe tầng, 4 cánh dài trong suốt óng ánh cầu vồng,
## quầng sáng xanh + bụi sáng. `strength` 0..1 = mức hồi phục: thấp → mờ như bóng ma, gần như chỉ còn ánh sáng;
## 1 → hiện rõ nguyên hình. Cao ~1,25 m (đứng / bay lơ lửng), gốc ở chân.

@export_range(0.0, 1.0) var strength := 1.0:
	set(v):
		strength = clampf(v, 0.0, 1.0)
		if is_inside_tree():
			_apply_strength()
@export var animate := true

@export var model_scale := 1.4

const GLOW := Color(0.45, 1.0, 0.55)

var _mats: Array[StandardMaterial3D] = []
var _wing_mat: ShaderMaterial
var _wings: Array[Node3D] = []
var _body: Node3D
var _light: OmniLight3D
var _motes: CPUParticles3D
var _halo: MeshInstance3D
var _halo_mat: StandardMaterial3D
var _t := 0.0


func _ready() -> void:
	for c in get_children():
		c.queue_free()
	_build()
	_apply_strength()


# ---------------------------------------------------------------- dựng hình (model Blender)

const MODEL := "res://assets/models/npc/sylph/sylph.glb"


func _build() -> void:
	_mats.clear()
	_wings.clear()
	_body = Node3D.new()
	_body.name = "Body"
	add_child(_body)
	if _scene_cache == null:
		_scene_cache = load(MODEL) as PackedScene
	var ps := _scene_cache
	if ps == null:
		push_warning("SylphModel: thiếu %s" % MODEL)
		return
	var inst := ps.instantiate() as Node3D
	_body.add_child(inst)
	inst.scale = Vector3.ONE * model_scale
	_wing_mat = ShaderMaterial.new()
	_wing_mat.shader = _wing_shader()
	for mi_v in inst.find_children("*", "MeshInstance3D", true, false):
		var mi := mi_v as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if String(mi.name).begins_with("Wing"):
			mi.material_override = _wing_mat
			mi.set_meta("side", -1.0 if String(mi.name).ends_with("L") else 1.0)
			mi.set_meta("base_rot", mi.rotation)
			_wings.append(mi)
			continue
		# nhân bản vật liệu từng mặt để làm mờ theo mức hồi phục mà không đụng file gốc
		for i in mi.mesh.get_surface_count():
			var src := mi.get_active_material(i) as StandardMaterial3D
			if src == null:
				continue
			var m := src.duplicate() as StandardMaterial3D
			m.set_meta("base_emit", m.emission_energy_multiplier if m.emission_enabled else 0.0)
			m.set_meta("base_alpha", m.albedo_color.a)
			# lúc trong suốt: váy / tóc / mắt vẽ sau da để không bị thân "xuyên" qua
			var rn := String(src.resource_name)
			m.render_priority = 0 if rn == "Skin" else (2 if rn in ["EyeWhite", "Iris", "Pupil", "EyeShine", "Lash", "Brow", "Blush", "Mouth"] else 1)
			mi.set_surface_override_material(i, m)
			_mats.append(m)
	# ánh sáng + bụi sáng
	_light = OmniLight3D.new()
	_light.light_color = GLOW
	_light.omni_range = 3.5
	_light.position = Vector3(0, 0.9 * model_scale, -0.35)
	add_child(_light)
	_motes = CPUParticles3D.new()
	_motes.amount = 40
	_motes.lifetime = 1.6
	_motes.position = Vector3(0, 0.75 * model_scale, 0)
	_motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_motes.emission_sphere_radius = 0.45 * model_scale
	_motes.direction = Vector3.DOWN
	_motes.spread = 40.0
	_motes.gravity = Vector3(0, -0.4, 0)
	_motes.initial_velocity_min = 0.05
	_motes.initial_velocity_max = 0.25
	var pm := SphereMesh.new()
	pm.radius = 0.012
	pm.height = 0.024
	pm.radial_segments = 4
	pm.rings = 2
	var pmat := StandardMaterial3D.new()
	pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pmat.albedo_color = Color(0.7, 1.0, 0.6)
	pm.material = pmat
	_motes.mesh = pm
	add_child(_motes)
	# quầng sáng tròn quanh thân – sáng nhất lúc Sylph còn yếu (chỉ là bóng mờ phát sáng)
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	g.add_point(0.3, Color(1, 1, 1, 0.55))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(0.5, 0.0)
	_halo_mat = StandardMaterial3D.new()
	_halo_mat.albedo_texture = gt
	_halo_mat.albedo_color = Color(GLOW.r, GLOW.g, GLOW.b, 0.5)
	_halo_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_halo_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_halo_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_halo_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_halo = MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(1.6, 2.1) * model_scale
	_halo.mesh = qm
	_halo.material_override = _halo_mat
	_halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_halo.position = Vector3(0, 0.72 * model_scale, 0)
	_body.add_child(_halo)


## Giữ lại giữa các lần hiện (mỗi câu thoại dựng một Sylph mới) – khỏi đọc lại model, khỏi dịch lại shader cánh
static var _scene_cache: PackedScene
static var _wing_cache: Shader


static func _wing_shader() -> Shader:
	if _wing_cache:
		return _wing_cache
	var s := Shader.new()
	_wing_cache = s
	s.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never;
uniform float strength = 1.0;
uniform float time_offset = 0.0;
vec3 rainbow(float h) {
	return clamp(abs(mod(h * 6.0 + vec3(0.0, 4.0, 2.0), 6.0) - 3.0) - 1.0, 0.0, 1.0);
}
void fragment() {
	vec2 uv = UV;
	float edge = 1.0 - abs(uv.y - 0.5) * 2.0;
	// vân cánh: gân dọc + ô mảng như cánh chuồn
	float vein = smoothstep(0.03, 0.0, abs(fract(uv.y * 3.0 + uv.x * 0.6) - 0.5) - 0.46);
	float cells = smoothstep(0.03, 0.0, abs(fract(uv.x * 5.0 - uv.y * 1.3) - 0.5) - 0.47);
	vec3 base = vec3(0.45, 0.95, 0.5);
	vec3 iri = rainbow(fract(uv.x * 0.9 + uv.y * 0.5 + TIME * 0.05 + time_offset));
	vec3 col = mix(base, iri, 0.5) * (0.8 + 0.3 * edge);
	float lines = max(vein, cells);
	col = mix(col, vec3(0.9, 1.0, 0.85), lines * 0.6);
	float rim = smoothstep(0.22, 0.0, edge);
	col = mix(col, vec3(0.85, 1.0, 0.75), rim * 0.7);
	ALBEDO = col;
	ALPHA = clamp(0.32 + lines * 0.35 + rim * 0.5, 0.0, 0.9) * (0.35 + 0.65 * strength);
}
"""
	return s


# ---------------------------------------------------------------- hồi phục + chuyển động

func _apply_strength() -> void:
	var a := strength
	for m in _mats:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS if a < 0.99 else BaseMaterial3D.TRANSPARENCY_DISABLED
		var c := m.albedo_color
		# yếu: chỉ là bóng mờ (alpha rất thấp, phát sáng xanh) → mạnh dần: hiện rõ màu sắc
		c.a = lerpf(0.07, float(m.get_meta("base_alpha", 1.0)), smoothstep(0.0, 1.0, a))
		m.albedo_color = c
		m.emission_enabled = true
		var base_e := float(m.get_meta("base_emit", 0.0))
		m.emission = Color(c.r, c.g, c.b).lerp(GLOW, (1.0 - a) * 0.8)
		m.emission_energy_multiplier = base_e + (1.0 - a) * 2.0
	if _wing_mat:
		_wing_mat.set_shader_parameter("strength", lerpf(0.35, 1.0, a))
	if _light:
		_light.light_energy = lerpf(1.3, 0.9, a)
	if _halo_mat:
		_halo_mat.albedo_color.a = lerpf(0.7, 0.12, a)
	if _motes:
		_motes.amount = int(lerpf(14.0, 40.0, a))


func _process(delta: float) -> void:
	if not animate:
		return
	_t += delta
	if _body:
		_body.position.y = sin(_t * 2.2) * 0.05
		_body.rotation.z = sin(_t * 1.1) * 0.04
	for w in _wings:
		var side: float = w.get_meta("side")
		var br: Vector3 = w.get_meta("base_rot")
		w.rotation = br + Vector3(0.0, side * sin(_t * 18.0) * 0.16, 0.0)
