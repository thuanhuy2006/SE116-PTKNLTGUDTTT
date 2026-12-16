class_name HammerSlamImpactVFX
extends Node3D

## Hiệu ứng vùng đập búa xuống đất cho đòn `Attack_hammer2` và `Hammer_dash`:
## Gồm nền nứt chấn động ánh hổ phách-vàng, vòng sóng xung kích lan rộng trên mặt đất,
## vành khí chấn động 3D tỏa nghiêng lên không và các mảnh đất đá + tia lửa văng ra gọn đẹp.

const GROUND_CRATER_SHADER := preload("res://assets/shaders/ground_crater.gdshader")
const WIND_VFX := preload("res://entities/player_3d/wind_vfx_helpers.gd")

@export var impact_radius: float = 2.45
@export var accent_color: Color = Color(1.0, 0.44, 0.06)

## Vành khí theo bán kính – dựng 1 lần mỗi cỡ, dùng chung mọi nhát búa
static var _crowns := {}

var _elapsed: float = 0.0
var _life_duration: float = 0.62
var _crater_mat: ShaderMaterial = null
var _ring_mesh: MeshInstance3D = null
var _ring_mat: ShaderMaterial = null
var _crown_mesh: MeshInstance3D = null
var _crown_mat: ShaderMaterial = null
var _light: OmniLight3D = null
var _debris_mat: StandardMaterial3D = null
var _spark_mat: StandardMaterial3D = null
var _chips: Array[Dictionary] = []


func _ready() -> void:
	add_to_group("hammer_impact_vfx")
	top_level = true
	_build_visuals()


func _build_visuals() -> void:
	# 1. Đĩa nứt chấn động trên mặt đất (lõm nhẹ + vết nứt tỏa tia ánh vàng hổ phách)
	var plane := PlaneMesh.new()
	plane.size = Vector2(impact_radius * 2.05, impact_radius * 2.05)
	var crater_mi := MeshInstance3D.new()
	crater_mi.name = "ImpactCraterDecal"
	crater_mi.mesh = plane
	crater_mi.position = Vector3(0.0, 0.03, 0.0)
	crater_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	_crater_mat = ShaderMaterial.new()
	_crater_mat.shader = GROUND_CRATER_SHADER
	_crater_mat.set_shader_parameter("depth_strength", 0.56)
	_crater_mat.set_shader_parameter("crack_reach", 0.84)
	_crater_mat.set_shader_parameter("crack_arms", 8.0)
	_crater_mat.set_shader_parameter("crack_width", 0.032)
	_crater_mat.set_shader_parameter("glow_color", accent_color)
	_crater_mat.set_shader_parameter("glow_strength", 0.95)
	_crater_mat.set_shader_parameter("lava_amount", 0.16)
	_crater_mat.set_shader_parameter("fade_alpha", 1.0)
	_crater_mat.set_shader_parameter("seed", fmod(absf(global_position.x * 1.9 + global_position.z * 2.7), 17.0) + 2.5)
	crater_mi.material_override = _crater_mat
	add_child(crater_mi)

	# 2. Vòng sóng xung kích lan nhanh từ tâm búa ra ngoài rìa vùng sát thương
	var ring_plane := PlaneMesh.new()
	ring_plane.size = Vector2(impact_radius * 2.25, impact_radius * 2.25)
	_ring_mesh = MeshInstance3D.new()
	_ring_mesh.name = "ShockwaveRing"
	_ring_mesh.mesh = ring_plane
	_ring_mesh.position = Vector3(0.0, 0.045, 0.0)
	_ring_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring_mat = WIND_VFX.create_ground_ring_material({
		"color_core": Color(1.0, 0.96, 0.82, 1.0),
		"color_edge": accent_color,
		"alpha_strength": 0.92,
		"emission_boost": 2.0,
		"rot_speed": 4.2,
		"ring_radius": 0.84,
		"ring_width": 0.075,
		"swirl_arms": 8.0,
		"swirl_twist": 2.2,
		"inward_scroll": -3.2,
		"inner_mist": 0.24,
	})
	_ring_mesh.material_override = _ring_mat
	_ring_mesh.scale = Vector3(0.32, 1.0, 0.32)
	add_child(_ring_mesh)

	# 3. Vành khí chấn động 3D tỏa nghiêng lên không ngay lúc búa chạm đất
	_crown_mat = WIND_VFX.create_wind_flow_material({
		"color_core": Color(1.0, 0.94, 0.78, 1.0),
		"color_edge": accent_color,
		"alpha_strength": 0.85,
		"emission_boost": 1.85,
		"scroll_speed": Vector2(0.4, -2.4),
		"noise_scale": Vector2(5.5, 2.2),
		"threshold": 0.22,
		"fresnel_power": 1.15,
	})
	_crown_mesh = MeshInstance3D.new()
	_crown_mesh.name = "ImpactCrown"
	if not _crowns.has(impact_radius):
		_crowns[impact_radius] = _build_blast_crown_mesh(impact_radius * 0.42, impact_radius * 0.92, 0.68, 28)
	_crown_mesh.mesh = _crowns[impact_radius]
	_crown_mesh.material_override = _crown_mat
	_crown_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_crown_mesh.position = Vector3(0.0, 0.02, 0.0)
	_crown_mesh.scale = Vector3(0.55, 0.4, 0.55)
	add_child(_crown_mesh)

	# 4. Đá vụn + tia lửa vàng bắn tung lên gọn quanh điểm đập búa
	_debris_mat = StandardMaterial3D.new()
	_debris_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_debris_mat.albedo_color = Color(0.28, 0.23, 0.19, 0.95)
	_debris_mat.roughness = 0.92

	_spark_mat = StandardMaterial3D.new()
	_spark_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_spark_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_spark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_spark_mat.albedo_color = Color(1.0, 0.86, 0.45, 0.92)
	_spark_mat.emission_enabled = true
	_spark_mat.emission = accent_color
	_spark_mat.emission_energy_multiplier = 2.6

	var chip_mesh := BoxMesh.new()
	chip_mesh.size = Vector3(0.14, 0.09, 0.12)
	var spark_mesh := BoxMesh.new()
	spark_mesh.size = Vector3(0.04, 0.14, 0.04)

	for i in range(10):
		var ang := TAU * float(i) / 10.0 + float(i % 2) * 0.18
		var radial := Vector3(cos(ang), 0.0, sin(ang))
		var r0 := impact_radius * (0.20 + float(i % 3) * 0.14)
		var is_spark := (i % 2 == 1)

		var mi := MeshInstance3D.new()
		mi.mesh = spark_mesh if is_spark else chip_mesh
		mi.material_override = _spark_mat if is_spark else _debris_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = radial * r0 + Vector3(0.0, 0.06, 0.0)
		mi.rotation = Vector3(float(i) * 0.5, ang, float(i) * 0.7)
		var sc := 0.85 + float(i % 3) * 0.25
		mi.scale = Vector3.ONE * sc
		add_child(mi)
		_chips.append({
			"node": mi,
			"vel": radial * (3.2 + float(i % 4) * 1.1) + Vector3(0.0, 3.6 + float(i % 3) * 1.1, 0.0),
			"spin": Vector3(5.0, 3.5, -4.5),
			"base_scale": Vector3.ONE * sc,
		})

	# 5. Ánh sáng va chạm tức thời
	_light = OmniLight3D.new()
	_light.name = "ImpactLight"
	_light.light_color = accent_color
	_light.light_energy = 2.6
	_light.omni_range = impact_radius * 2.2
	_light.position = Vector3(0.0, 0.45, 0.0)
	add_child(_light)


func _process(delta: float) -> void:
	_elapsed += delta
	var t := clampf(_elapsed / maxf(_life_duration, 0.01), 0.0, 1.0)

	# Sóng xung kích bung nhanh trong 0.28s đầu rồi mờ dần
	var wave_t := clampf(_elapsed / 0.28, 0.0, 1.0)
	var wave_ease := 1.0 - pow(1.0 - wave_t, 3.0)
	if _ring_mesh != null:
		var s := lerpf(0.32, 1.12, wave_ease)
		_ring_mesh.scale = Vector3(s, 1.0, s)
	if _ring_mat != null:
		_ring_mat.set_shader_parameter("alpha_strength", 0.92 * (1.0 - wave_t))

	# Vành khí 3D vọt lên nhanh rồi tan
	var crown_t := clampf(_elapsed / 0.30, 0.0, 1.0)
	var crown_ease := 1.0 - pow(1.0 - crown_t, 2.5)
	if _crown_mesh != null:
		var cs := lerpf(0.55, 1.18, crown_ease)
		var ch := lerpf(0.42, 1.05, sin(crown_t * PI * 0.72))
		_crown_mesh.scale = Vector3(cs, maxf(ch, 0.15), cs)
	if _crown_mat != null:
		_crown_mat.set_shader_parameter("alpha_strength", 0.85 * (1.0 - crown_t))

	# Nứt đất giữ rõ một nhịp rồi tan mượt
	var crater_alpha := 1.0 if t < 0.45 else clampf(1.0 - (t - 0.45) / 0.55, 0.0, 1.0)
	if _crater_mat != null:
		_crater_mat.set_shader_parameter("fade_alpha", crater_alpha)

	if _light != null:
		var lt := clampf(1.0 - _elapsed / 0.22, 0.0, 1.0)
		_light.light_energy = 2.6 * lt * lt

	if _debris_mat != null:
		_debris_mat.albedo_color.a = 0.95 * crater_alpha
	if _spark_mat != null:
		_spark_mat.albedo_color.a = 0.92 * clampf(1.0 - _elapsed / 0.40, 0.0, 1.0)

	for ch in _chips:
		var mi := ch["node"] as MeshInstance3D
		if mi == null:
			continue
		var vel: Vector3 = ch["vel"]
		vel.y -= 16.5 * delta
		ch["vel"] = vel
		mi.position += vel * delta
		if mi.position.y < 0.03:
			mi.position.y = 0.03
			vel.y = 0.0
			vel.x *= 0.75
			vel.z *= 0.75
			ch["vel"] = vel
		var sp: Vector3 = ch["spin"]
		mi.rotation += sp * delta

	if _elapsed >= _life_duration:
		queue_free()


func _build_blast_crown_mesh(r_bottom: float, r_top: float, height: float, radial_seg: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	for i in range(radial_seg):
		var u0 := float(i) / float(radial_seg)
		var u1 := float(i + 1) / float(radial_seg)
		var a0 := u0 * TAU
		var a1 := u1 * TAU

		var p00 := Vector3(cos(a0) * r_bottom, 0.0, sin(a0) * r_bottom)
		var p10 := Vector3(cos(a1) * r_bottom, 0.0, sin(a1) * r_bottom)
		var p01 := Vector3(cos(a0) * r_top, height, sin(a0) * r_top)
		var p11 := Vector3(cos(a1) * r_top, height, sin(a1) * r_top)

		st.set_uv(Vector2(u0, 0.0))
		st.add_vertex(p00)
		st.set_uv(Vector2(u1, 0.0))
		st.add_vertex(p10)
		st.set_uv(Vector2(u1, 1.0))
		st.add_vertex(p11)

		st.set_uv(Vector2(u0, 0.0))
		st.add_vertex(p00)
		st.set_uv(Vector2(u1, 1.0))
		st.add_vertex(p11)
		st.set_uv(Vector2(u0, 1.0))
		st.add_vertex(p01)

	st.generate_normals()
	return st.commit()
