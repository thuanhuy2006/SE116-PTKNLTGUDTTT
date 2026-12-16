@tool
class_name GlbSpiritModel
extends Node3D

## Model tinh linh dựng từ một file .glb (Gnome, Ignis) – cùng cách dùng với `SylphModel` / `DestinaModel`:
## `strength` 0..1 = mức hồi phục: thấp → bóng mờ phát sáng màu `glow`; 1 → hiện rõ màu. Thêm quầng sáng + hạt sáng bay.
## Lớp con đặt `model_path`, `glow`, `model_scale`… trong `_init`; khai báo "model" trong `data/dialogue/speakers.json`.

@export_range(0.0, 1.0) var strength := 1.0:
	set(v):
		strength = clampf(v, 0.0, 1.0)
		if is_inside_tree():
			_apply_strength()
@export var animate := true
## Model gốc cao 1 m, mặt nhìn +Z
@export var model_scale := 1.5

## đỉnh đầu so với gốc – bong bóng nhắc nổi trên điểm này (SpiritPresence đọc)
var head_height: float:
	get:
		return model_scale + 0.35

var model_path := ""
var glow := Color(1.0, 0.8, 0.4)
var mote_color := Color(1.0, 0.9, 0.6)
## hạt sáng bay lên (tàn lửa) hay rơi xuống (bụi, lá)
var mote_gravity := 0.25
## nhịp lơ lửng: biên độ (m), tốc độ
var bob := Vector2(0.06, 1.8)
## clip lặp trong .glb (trống = không có xương)
var loop_clip := ""

var _mats: Array[StandardMaterial3D] = []
var _body: Node3D
var _light: OmniLight3D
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
	add_child(_body)
	var ps := load(model_path) as PackedScene
	if ps == null:
		push_warning("GlbSpiritModel: thiếu %s" % model_path)
		return
	var inst := ps.instantiate() as Node3D
	inst.scale = Vector3.ONE * model_scale
	_body.add_child(inst)
	# nhân bản vật liệu để làm mờ theo mức hồi phục mà không đụng file gốc
	for mi: MeshInstance3D in inst.find_children("*", "MeshInstance3D", true, false):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in mi.mesh.get_surface_count():
			var src := mi.get_active_material(i) as StandardMaterial3D
			if src == null:
				continue
			var m := src.duplicate() as StandardMaterial3D
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			mi.set_surface_override_material(i, m)
			_mats.append(m)
	for ap: AnimationPlayer in inst.find_children("*", "AnimationPlayer", true, false):
		if loop_clip != "" and ap.has_animation(loop_clip):
			ap.get_animation(loop_clip).loop_mode = Animation.LOOP_LINEAR
			ap.play(loop_clip)
	var h := model_scale
	_light = OmniLight3D.new()
	_light.light_color = glow
	_light.omni_range = 3.5
	_light.position = Vector3(0, 0.7 * h, 0.3)
	add_child(_light)
	add_child(_make_motes(h))
	# quầng sáng tròn – sáng nhất lúc tinh linh còn yếu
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
	_halo_mat.albedo_color = Color(glow.r, glow.g, glow.b, 0.5)
	_halo_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_halo_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_halo_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_halo_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	var halo := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(1.6, 1.7) * h
	halo.mesh = qm
	halo.material_override = _halo_mat
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	halo.position = Vector3(0, 0.55 * h, 0)
	_body.add_child(halo)


func _make_motes(h: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = 24
	p.lifetime = 1.8
	p.position = Vector3(0, 0.55 * h, 0)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.45 * h
	p.direction = Vector3.UP
	p.spread = 40.0
	p.gravity = Vector3(0, mote_gravity, 0)
	p.initial_velocity_min = 0.05
	p.initial_velocity_max = 0.22
	var pm := SphereMesh.new()
	pm.radius = 0.016
	pm.height = 0.032
	pm.radial_segments = 4
	pm.rings = 2
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = mote_color
	pm.material = mat
	p.mesh = pm
	return p


func _apply_strength() -> void:
	var a := strength
	for m in _mats:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS if a < 0.99 else BaseMaterial3D.TRANSPARENCY_DISABLED
		m.albedo_color.a = lerpf(0.08, 1.0, smoothstep(0.0, 1.0, a))
		m.emission_enabled = true
		m.emission = glow
		m.emission_energy_multiplier = 0.06 + (1.0 - a) * 1.2
	if _light:
		_light.light_energy = lerpf(1.3, 0.9, a)
	if _halo_mat:
		_halo_mat.albedo_color.a = lerpf(0.6, 0.12, a)


func _process(delta: float) -> void:
	if not animate or _body == null:
		return
	_t += delta
	_body.position.y = 0.12 + sin(_t * bob.y) * bob.x
	_body.rotation.z = sin(_t * bob.y * 0.5) * 0.03
