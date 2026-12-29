@tool
class_name DestinaModel
extends Node3D

## Model tinh linh mặt trời Destina (map Sa mạc) – cùng cách dùng với `SylphModel`:
## nạp `assets/models/npc/destina/Destina_2Sided.glb` (1 mesh, cao 1 m, mặt nhìn +Z, không xương / animation),
## `strength` 0..1 = mức hồi phục: thấp → bóng mờ phát sáng vàng; 1 → hiện rõ màu.
## Thêm vòng mặt trời xoay sau lưng, quầng sáng, tàn nắng lấp lánh; chuyển động bay lơ lửng bằng code.
## Khai báo trong `data/dialogue/speakers.json` ("model") → `SpiritPresence` dùng model này khi Destina nói.

@export_range(0.0, 1.0) var strength := 1.0:
	set(v):
		strength = clampf(v, 0.0, 1.0)
		if is_inside_tree():
			_apply_strength()
@export var animate := true

## Model gốc cao 1 m → ~2,5 m (nhỏ hơn thì giữa cát không nhận ra dáng người)
@export var model_scale := 2.5
## Ngả người ra sau, mặt nhìn lên: camera chúc từ trên xuống, đứng thẳng thì chỉ thấy đỉnh đầu
@export var tilt_deg := 42.0
## Đỉnh vòng mặt trời – bong bóng thoại nổi trên điểm này (`SpiritPresence`)
var head_height := 3.6
## Chỗ bay so với Foxy, và quay mặt về Foxy bao nhiêu (0 = luôn nhìn thẳng camera) – `SpiritPresence` đọc
var stand := Vector3(2.1, 0.25, 0.3)
var turn := 0.12

const MODEL := "res://assets/models/npc/destina/Destina_2Sided.glb"
const GLOW := Color(1.0, 0.82, 0.38)
## Kéo màu gốc (gần trắng) xuống: dưới nắng sa mạc để nguyên thì cháy trắng cả người
const TINT := 0.82

var _mats: Array[StandardMaterial3D] = []
var _body: Node3D
var _ring: MeshInstance3D
var _ring_mat: StandardMaterial3D
var _light: OmniLight3D
var _motes: CPUParticles3D
var _halo_mat: StandardMaterial3D
var _t := 0.0


func _ready() -> void:
	for c in get_children():
		c.queue_free()
	_build()
	_apply_strength()


func _build() -> void:
	_mats.clear()
	_body = Node3D.new()
	_body.name = "Body"
	_body.rotation.x = -deg_to_rad(tilt_deg)
	head_height = model_scale * 1.42
	add_child(_body)
	var ps := load(MODEL) as PackedScene
	if ps == null:
		push_warning("DestinaModel: thiếu %s" % MODEL)
		return
	var inst := ps.instantiate() as Node3D
	_body.add_child(inst)
	inst.scale = Vector3.ONE * model_scale
	# nhân bản vật liệu để làm mờ theo mức hồi phục mà không đụng file gốc
	for mi_v in inst.find_children("*", "MeshInstance3D", true, false):
		var mi := mi_v as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in mi.mesh.get_surface_count():
			var src := mi.get_active_material(i) as StandardMaterial3D
			if src == null:
				continue
			var m := src.duplicate() as StandardMaterial3D
			m.set_meta("base_alpha", m.albedo_color.a)
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			m.albedo_color = Color(TINT, TINT, TINT, m.albedo_color.a)
			m.metallic_specular = 0.1
			mi.set_surface_override_material(i, m)
			_mats.append(m)
	var h := model_scale
	# vòng mặt trời sau lưng, ngang đầu
	_ring_mat = StandardMaterial3D.new()
	_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_ring_mat.albedo_color = Color(GLOW.r, GLOW.g, GLOW.b, 0.8)
	var tm := TorusMesh.new()
	tm.inner_radius = 0.30 * h
	tm.outer_radius = 0.34 * h
	tm.rings = 32
	tm.ring_segments = 6
	_ring = MeshInstance3D.new()
	_ring.name = "SunRing"
	_ring.mesh = tm
	_ring.material_override = _ring_mat
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# giá đỡ dựng đứng vòng (mặt phẳng XY), vòng tự xoay quanh trục của nó (rotation.y cục bộ)
	var ring_pivot := Node3D.new()
	ring_pivot.position = Vector3(0, 0.82 * h, -0.12 * h)
	ring_pivot.rotation.x = PI * 0.5
	_body.add_child(ring_pivot)
	ring_pivot.add_child(_ring)
	# 8 tia nắng nhỏ quanh vòng
	for k in 8:
		var ray := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.025, 0.09, 0.01) * h
		ray.mesh = bm
		ray.material_override = _ring_mat
		ray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var ang := TAU * k / 8.0
		ray.position = Vector3(cos(ang), 0.0, sin(ang)) * 0.39 * h
		ray.rotation = Vector3(PI * 0.5, -ang + PI * 0.5, 0.0)
		_ring.add_child(ray)
	# ánh sáng + tàn nắng
	_light = OmniLight3D.new()
	_light.light_color = GLOW
	_light.omni_range = 3.5
	_light.position = Vector3(0, 0.7 * h, 0.3)
	add_child(_light)
	_motes = CPUParticles3D.new()
	_motes.amount = 36
	_motes.lifetime = 1.8
	_motes.position = Vector3(0, 0.55 * h, 0)
	_motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_motes.emission_sphere_radius = 0.4 * h
	_motes.direction = Vector3.UP
	_motes.spread = 30.0
	_motes.gravity = Vector3(0, 0.25, 0)
	_motes.initial_velocity_min = 0.05
	_motes.initial_velocity_max = 0.2
	var pm := SphereMesh.new()
	pm.radius = 0.014
	pm.height = 0.028
	pm.radial_segments = 4
	pm.rings = 2
	var pmat := StandardMaterial3D.new()
	pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pmat.albedo_color = Color(1.0, 0.9, 0.55)
	pm.material = pmat
	_motes.mesh = pm
	add_child(_motes)
	# quầng sáng tròn – sáng nhất lúc Destina còn yếu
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
	var halo := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(1.3, 1.6) * h
	halo.mesh = qm
	halo.material_override = _halo_mat
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	halo.position = Vector3(0, 0.55 * h, 0)
	_body.add_child(halo)


func _apply_strength() -> void:
	var a := strength
	for m in _mats:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS if a < 0.99 else BaseMaterial3D.TRANSPARENCY_DISABLED
		var c := m.albedo_color
		c.a = lerpf(0.08, float(m.get_meta("base_alpha", 1.0)), smoothstep(0.0, 1.0, a))
		m.albedo_color = c
		m.emission_enabled = true
		m.emission = GLOW
		m.emission_energy_multiplier = (1.0 - a) * 0.8
	if _ring_mat:
		_ring_mat.albedo_color.a = lerpf(0.35, 0.85, a)
	if _light:
		_light.light_energy = lerpf(0.8, 0.25, a)
	if _halo_mat:
		_halo_mat.albedo_color.a = lerpf(0.5, 0.06, a)
	if _motes:
		_motes.amount = int(lerpf(12.0, 36.0, a))


func _process(delta: float) -> void:
	if not animate:
		return
	_t += delta
	if _body:
		_body.position.y = 0.12 + sin(_t * 1.8) * 0.06
		_body.rotation.z = sin(_t * 0.9) * 0.03
	if _ring:
		_ring.rotation.y += delta * 0.6
