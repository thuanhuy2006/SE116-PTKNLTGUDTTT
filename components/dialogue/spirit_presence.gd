class_name SpiritPresence
extends Node3D

## Tinh linh bay cạnh Foxy khi đang nói rồi tan đi. Độ rõ (`strength` 0..1) = mức hồi phục của tinh linh trong chương.
## - Có model (`model_script`, vd Sylph – `entities/npc/spirits/sylph_model.gd`, khai báo "model" trong speakers.json):
##   model hiện dần từ bóng mờ phát sáng (strength 0) tới đúng mức hồi phục, nói xong mờ dần rồi biến mất.
## - Chưa có model: quả cầu sáng màu nhân vật + quầng sáng + bụi sáng (tạm).
## DialogueManager tạo / gỡ – không lưu vào scene.

var color := Color(0.5, 1.0, 0.7)
var strength := 0.3
## Script model tinh linh (Node3D có thuộc tính `strength`) – để trống thì dùng quả cầu sáng
var model_script := ""
## Độ cao đỉnh đầu so với gốc node – bong bóng nhắc nổi trên điểm này
var head_height := 0.45

## 1 = đứng bên phải Foxy, -1 = bên trái (bên phải đang có thứ cần nhìn)
var side := 1.0

var _model: Node3D

var _core: MeshInstance3D
var _halo: MeshInstance3D
var _light: OmniLight3D
var _motes: CPUParticles3D
var _t := 0.0
var _target: Node3D
var _alpha := 0.0
var _leaving := false


func _ready() -> void:
	top_level = true
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group(&"no_distance_cull")
	if model_script != "" and ResourceLoader.exists(model_script):
		var sc := load(model_script) as Script
		_model = sc.new() as Node3D
		if _model:
			_model.set("strength", 0.0)
			add_child(_model)
			var ms = _model.get("model_scale")
			head_height = 1.32 * (float(ms) if ms != null else 1.0) + 0.15
			var hh = _model.get("head_height")
			if hh != null:
				head_height = float(hh)
			return
	var a := 0.35 + 0.65 * clampf(strength, 0.0, 1.0)
	var cm := StandardMaterial3D.new()
	cm.albedo_color = Color(color.r, color.g, color.b, 1.0)
	cm.emission_enabled = true
	cm.emission = color
	cm.emission_energy_multiplier = 1.5 + 2.5 * a
	cm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_core = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.24
	sm.height = 0.48
	_core.mesh = sm
	_core.material_override = cm
	_core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_core)
	var hm := StandardMaterial3D.new()
	hm.albedo_color = Color(color.r, color.g, color.b, 0.22)
	hm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	hm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	hm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	# quầng sáng tròn mờ dần ra mép (không có texture thì quad hiện thành ô vuông)
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	g.add_point(0.35, Color(1, 1, 1, 0.45))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(0.5, 0.0)
	gt.width = 64
	gt.height = 64
	hm.albedo_texture = gt
	_halo = MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(2.4, 2.4)
	_halo.mesh = qm
	_halo.material_override = hm
	_halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_halo)
	_light = OmniLight3D.new()
	_light.light_color = color
	_light.omni_range = 4.0
	_light.light_energy = 0.0
	add_child(_light)
	_motes = CPUParticles3D.new()
	_motes.amount = int(8 + 16 * a)
	_motes.lifetime = 1.4
	_motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_motes.emission_sphere_radius = 0.35
	_motes.direction = Vector3.DOWN
	_motes.spread = 60.0
	_motes.gravity = Vector3(0, -0.3, 0)
	_motes.initial_velocity_min = 0.1
	_motes.initial_velocity_max = 0.4
	_motes.scale_amount_min = 0.5
	_motes.scale_amount_max = 1.0
	var pm := SphereMesh.new()
	pm.radius = 0.035
	pm.height = 0.07
	pm.radial_segments = 4
	pm.rings = 2
	pm.material = cm
	_motes.mesh = pm
	add_child(_motes)
	scale = Vector3.ONE * 0.01


## Chỉ để vẽ trước shader (DialogueManager.prepare_begin): đặt model ở mức hồi phục `k`
func warm(k: float) -> void:
	if _model:
		_model.set("strength", k)


func _offset() -> Vector3:
	# model đứng bay ngang tầm Foxy, lệch sang phải; quả cầu thì lơ lửng trên vai
	if _model:
		var at = _model.get("stand")
		return (at if at != null else Vector3(1.6, 0.25, 0.5)) * Vector3(side, 1, 1)
	return Vector3(1.2, 1.9, 0.4)


func follow(target: Node3D) -> void:
	_target = target
	if target:
		global_position = target.global_position + _offset()


func leave() -> void:
	_leaving = true


func _process(delta: float) -> void:
	_t += delta
	var a := 0.35 + 0.65 * clampf(strength, 0.0, 1.0)
	_alpha = move_toward(_alpha, 0.0 if _leaving else 1.0, delta * (2.0 if _model else 3.0))
	if _leaving and _alpha <= 0.0:
		queue_free()
		return
	if is_instance_valid(_target):
		var want := _target.global_position + _offset() + Vector3(sin(_t * 1.3) * 0.25, sin(_t * 2.6) * 0.12, cos(_t * 1.1) * 0.2)
		global_position = global_position.lerp(want, minf(delta * 4.0, 1.0))
		if _model:
			# quay mặt về phía Foxy / camera
			var to := _target.global_position - global_position
			var tn = _model.get("turn")
			_model.rotation.y = lerp_angle(_model.rotation.y, atan2(to.x, to.z) * (float(tn) if tn != null else 0.5), minf(delta * 3.0, 1.0))
	if _model:
		# hiện dần từ bóng mờ phát sáng tới đúng mức hồi phục; rời đi thì mờ dần
		_model.set("strength", clampf(strength, 0.0, 1.0) * _alpha)
		_model.visible = _alpha > 0.02
		return
	scale = Vector3.ONE * maxf(_alpha, 0.01)
	(_halo.material_override as StandardMaterial3D).albedo_color.a = (0.45 + 0.15 * sin(_t * 5.0)) * (0.5 + 0.5 * a) * _alpha
	_light.light_energy = (0.6 + 1.4 * a) * _alpha
