class_name DesertZoneFX
extends Node3D

## Hiệu ứng môi trường định vị theo từng khu vực sinh thái trên Desert Region V3:
## 1) CampfirePlumes: Lửa âm ỉ cháy + Cột khói cao định hướng từ xa + Tàn lửa bay lên ở 3 Lửa Trại
##    (Trại Cướp Ốc Đảo, Trạm Nghỉ Sông Bắc, Trại Khai Quật Vùng Trũng Tây Bắc).
## 2) TorchEmbers: Tàn lửa vàng bay lên tại Đuốc Tiền Sảnh Kim Tự Tháp, Đền Cổ Sa Thạch & Cổng Hang Bắc.
## 3) WaterfallMist: Bụi sương nước mát & giọt nước bắn ở chân 2 thác nước Sông Bắc (Fall_SongBac_1/2).
## 4) OasisFireflies: Đốm sáng sinh thái ngọc bích & vàng ấm lơ lửng trên mặt Hồ Ốc Đảo, Ao Làng & Hồ Núi.

const CAMPFIRE_SPOTS := [
	["CampfireFX_OasisBandit", Vector3(64.5, 3.0, 61.0)],
	["CampfireFX_NorthRiverStop", Vector3(8.5, 5.0, -12.5)],
	["CampfireFX_NWExcavation", Vector3(-70.2, 1.0, -39.5)],
]

const TORCH_EMBER_SPOTS := [
	["Embers_PyramidTorch_N", Vector3(110.5, 9.1, -8.5)],
	["Embers_PyramidTorch_S", Vector3(110.5, 9.1, 0.5)],
	["Embers_TemplePylon_W", Vector3(8.35, 15.5, -62.95)],
	["Embers_TemplePylon_E", Vector3(19.65, 15.5, -62.95)],
	["Embers_NorthCave_W", Vector3(-88.7, 3.1, -68.4)],
	["Embers_NorthCave_E", Vector3(-83.3, 3.1, -68.4)],
]

const WATERFALL_SPOTS := [
	["WaterfallMist_SongBac1", Vector3(-14.0, 4.95, -35.2), Vector2(10.8, 2.8)],
	["WaterfallMist_SongBac2", Vector3(6.0, 2.95, 12.2), Vector2(10.8, 2.8)],
]

const OASIS_LAKE_SPOTS := [
	["OasisMotes_HoOcDao", Vector3(26.0, 3.45, 47.0), Vector3(19.0, 1.1, 14.0), 42],
	["OasisMotes_AoLang", Vector3(-94.0, 3.45, 38.5), Vector3(7.5, 0.9, 5.5), 20],
	["OasisMotes_HoNui", Vector3(-26.0, 7.45, -64.0), Vector3(7.5, 0.9, 5.5), 20],
]

var _campfire_lights: Array[OmniLight3D] = []
var _time_accum: float = 0.0
var _tex_soft_circle: ImageTexture
var _lights_off := false
static var _cached_soft_circle: ImageTexture


func _ready() -> void:
	if _cached_soft_circle == null:
		_cached_soft_circle = _make_radial_tex(32)
	_tex_soft_circle = _cached_soft_circle
	var sm := get_tree().root.get_node_or_null(^"SettingsManager")
	_lights_off = sm != null and sm.has_method(&"point_lights_off") and bool(sm.call(&"point_lights_off"))
	if _lights_off:
		set_process(false)
	if get_child_count() == 0:
		_build_all_zone_fx()


func _process(delta: float) -> void:
	if _lights_off:
		return
	_time_accum += delta
	for i in range(_campfire_lights.size()):
		var lt := _campfire_lights[i]
		if is_instance_valid(lt):
			var phase := _time_accum * 5.2 + float(i) * 1.9
			lt.light_energy = 1.55 + 0.25 * sin(phase) + 0.12 * cos(phase * 2.3)


func _make_radial_tex(size_px: int) -> ImageTexture:
	var img := Image.create(size_px, size_px, false, Image.FORMAT_RGBA8)
	var half := float(size_px - 1) * 0.5
	for y in range(size_px):
		var ny := (float(y) - half) / maxf(half, 1.0)
		for x in range(size_px):
			var nx := (float(x) - half) / maxf(half, 1.0)
			var r := sqrt(nx * nx + ny * ny)
			var a := clampf(1.0 - smoothstep(0.0, 1.0, r), 0.0, 1.0)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a * a))
	return ImageTexture.create_from_image(img)


func _build_all_zone_fx() -> void:
	var cf_group := Node3D.new()
	cf_group.name = "CampfirePlumes"
	add_child(cf_group)
	for spec in CAMPFIRE_SPOTS:
		_add_campfire_fx(cf_group, String(spec[0]), spec[1])

	var te_group := Node3D.new()
	te_group.name = "TorchEmbers"
	add_child(te_group)
	for spec in TORCH_EMBER_SPOTS:
		_add_torch_embers(te_group, String(spec[0]), spec[1])

	var wf_group := Node3D.new()
	wf_group.name = "WaterfallMist"
	add_child(wf_group)
	for spec in WATERFALL_SPOTS:
		_add_waterfall_mist(wf_group, String(spec[0]), spec[1], spec[2])

	var oa_group := Node3D.new()
	oa_group.name = "OasisFireflies"
	add_child(oa_group)
	for spec in OASIS_LAKE_SPOTS:
		_add_oasis_motes(oa_group, String(spec[0]), spec[1], spec[2], int(spec[3]))


func _add_campfire_fx(parent: Node, fx_name: String, pos: Vector3) -> void:
	var root_n := Node3D.new()
	root_n.name = fx_name
	root_n.position = pos
	parent.add_child(root_n)

	# 1. Ngọn lửa ấm âm ỉ ở tâm đống củi
	var flame := CPUParticles3D.new()
	flame.name = "FlameParticles"
	flame.position = Vector3(0.0, 0.32, 0.0)
	flame.amount = 16
	flame.lifetime = 0.85
	flame.preprocess = 0.8
	flame.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	flame.emission_sphere_radius = 0.32
	flame.direction = Vector3(0.0, 1.0, 0.0)
	flame.spread = 18.0
	flame.gravity = Vector3(0.0, 1.4, 0.0)
	flame.initial_velocity_min = 0.55
	flame.initial_velocity_max = 1.05
	flame.scale_amount_min = 0.75
	flame.scale_amount_max = 1.25
	var fg := Gradient.new()
	fg.offsets = PackedFloat32Array([0.0, 0.25, 0.7, 1.0])
	fg.colors = PackedColorArray([
		Color(1.0, 0.92, 0.45, 0.0),
		Color(1.0, 0.72, 0.22, 0.90),
		Color(0.95, 0.34, 0.08, 0.65),
		Color(0.45, 0.12, 0.04, 0.0),
	])
	flame.color_ramp = fg
	var fq := QuadMesh.new()
	fq.size = Vector2(0.52, 0.62)
	var fm := StandardMaterial3D.new()
	fm.albedo_texture = _tex_soft_circle
	fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	fm.vertex_color_use_as_albedo = true
	fm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fq.material = fm
	flame.mesh = fq
	flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root_n.add_child(flame)

	# 2. Cột khói mỏng bốc cao (6..8.5m) làm mốc định hướng từ xa
	var smoke := CPUParticles3D.new()
	smoke.name = "SmokePlume"
	smoke.position = Vector3(0.0, 0.75, 0.0)
	smoke.amount = 22
	smoke.lifetime = 4.6
	smoke.preprocess = 3.5
	smoke.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	smoke.emission_sphere_radius = 0.35
	smoke.direction = Vector3(0.18, 1.0, 0.08).normalized()
	smoke.spread = 11.0
	smoke.gravity = Vector3(0.12, 0.28, 0.05)
	smoke.initial_velocity_min = 1.15
	smoke.initial_velocity_max = 1.65
	smoke.scale_amount_min = 0.9
	smoke.scale_amount_max = 2.1
	var sg := Gradient.new()
	sg.offsets = PackedFloat32Array([0.0, 0.2, 0.75, 1.0])
	sg.colors = PackedColorArray([
		Color(0.32, 0.28, 0.25, 0.0),
		Color(0.42, 0.38, 0.34, 0.34),
		Color(0.55, 0.50, 0.44, 0.22),
		Color(0.65, 0.60, 0.54, 0.0),
	])
	smoke.color_ramp = sg
	var sq := QuadMesh.new()
	sq.size = Vector2(1.15, 1.15)
	var sm := StandardMaterial3D.new()
	sm.albedo_texture = _tex_soft_circle
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.vertex_color_use_as_albedo = true
	sm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sq.material = sm
	smoke.mesh = sq
	smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root_n.add_child(smoke)

	# 3. Tàn lửa đỏ cam bay lên
	var embers := _make_ember_emitter("EmberSparks", Vector3(0.0, 0.45, 0.0), 16, 2.4)
	root_n.add_child(embers)

	# 4. Đèn OmniLight3D ấm áp quanh đống lửa trại
	var lt := OmniLight3D.new()
	lt.name = "WarmCampfireLight"
	lt.position = Vector3(0.0, 0.85, 0.0)
	lt.light_color = Color(1.0, 0.62, 0.24)
	lt.light_energy = 1.55
	lt.omni_range = 7.5
	root_n.add_child(lt)
	_campfire_lights.append(lt)


func _add_torch_embers(parent: Node, fx_name: String, pos: Vector3) -> void:
	var embers := _make_ember_emitter(fx_name, pos, 12, 1.9)
	parent.add_child(embers)


func _make_ember_emitter(node_name: String, pos: Vector3, count: int, life: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = node_name
	p.position = pos
	p.amount = count
	p.lifetime = life
	p.preprocess = life * 0.8
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.28
	p.direction = Vector3(0.15, 1.0, 0.08).normalized()
	p.spread = 24.0
	p.gravity = Vector3(0.08, 0.45, 0.04)
	p.initial_velocity_min = 0.75
	p.initial_velocity_max = 1.55
	p.tangential_accel_min = -0.35
	p.tangential_accel_max = 0.35
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.25
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.2, 0.75, 1.0])
	g.colors = PackedColorArray([
		Color(1.0, 0.95, 0.55, 0.0),
		Color(1.0, 0.78, 0.25, 1.0),
		Color(1.0, 0.42, 0.12, 0.85),
		Color(0.8, 0.18, 0.05, 0.0),
	])
	p.color_ramp = g
	var q := QuadMesh.new()
	q.size = Vector2(0.12, 0.12)
	var m := StandardMaterial3D.new()
	m.albedo_texture = _tex_soft_circle
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.vertex_color_use_as_albedo = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	q.material = m
	p.mesh = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


func _add_waterfall_mist(parent: Node, fx_name: String, pos: Vector3, span_xz: Vector2) -> void:
	var root_n := Node3D.new()
	root_n.name = fx_name
	root_n.position = pos
	parent.add_child(root_n)

	# 1. Bụi sương trắng mát ở chân thác
	var mist := CPUParticles3D.new()
	mist.name = "MistCloud"
	mist.amount = 24
	mist.lifetime = 2.4
	mist.preprocess = 2.0
	mist.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	mist.emission_box_extents = Vector3(span_xz.x * 0.45, 0.25, span_xz.y * 0.45)
	mist.direction = Vector3(0.0, 1.0, 0.2).normalized()
	mist.spread = 35.0
	mist.gravity = Vector3(0.0, 0.18, 0.0)
	mist.initial_velocity_min = 0.45
	mist.initial_velocity_max = 1.05
	mist.scale_amount_min = 1.0
	mist.scale_amount_max = 1.85
	var mg := Gradient.new()
	mg.offsets = PackedFloat32Array([0.0, 0.25, 0.7, 1.0])
	mg.colors = PackedColorArray([
		Color(0.88, 0.97, 1.0, 0.0),
		Color(0.90, 0.98, 1.0, 0.36),
		Color(0.85, 0.96, 1.0, 0.24),
		Color(0.82, 0.95, 1.0, 0.0),
	])
	mist.color_ramp = mg
	var mq := QuadMesh.new()
	mq.size = Vector2(1.45, 1.15)
	var mm := StandardMaterial3D.new()
	mm.albedo_texture = _tex_soft_circle
	mm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mm.vertex_color_use_as_albedo = true
	mm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mq.material = mm
	mist.mesh = mq
	mist.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root_n.add_child(mist)

	# 2. Giọt nước bắn lấp lánh
	var drops := CPUParticles3D.new()
	drops.name = "SplashDroplets"
	drops.amount = 20
	drops.lifetime = 1.1
	drops.preprocess = 1.0
	drops.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	drops.emission_box_extents = Vector3(span_xz.x * 0.4, 0.15, span_xz.y * 0.35)
	drops.direction = Vector3(0.0, 1.0, 0.0)
	drops.spread = 42.0
	drops.gravity = Vector3(0.0, -3.8, 0.0)
	drops.initial_velocity_min = 1.8
	drops.initial_velocity_max = 2.9
	drops.scale_amount_min = 0.7
	drops.scale_amount_max = 1.2
	var dg := Gradient.new()
	dg.offsets = PackedFloat32Array([0.0, 0.2, 0.8, 1.0])
	dg.colors = PackedColorArray([
		Color(0.85, 0.98, 1.0, 0.0),
		Color(0.92, 0.99, 1.0, 0.85),
		Color(0.80, 0.96, 1.0, 0.65),
		Color(0.75, 0.94, 1.0, 0.0),
	])
	drops.color_ramp = dg
	var dq := QuadMesh.new()
	dq.size = Vector2(0.14, 0.14)
	var dm := StandardMaterial3D.new()
	dm.albedo_texture = _tex_soft_circle
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	dm.vertex_color_use_as_albedo = true
	dm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dq.material = dm
	drops.mesh = dq
	drops.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root_n.add_child(drops)


func _add_oasis_motes(parent: Node, fx_name: String, pos: Vector3, extents: Vector3, count: int) -> void:
	var p := CPUParticles3D.new()
	p.name = fx_name
	p.position = pos
	p.amount = count
	p.lifetime = 5.2
	p.preprocess = 4.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = extents
	p.direction = Vector3(0.0, 1.0, 0.0)
	p.spread = 160.0
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = 0.08
	p.initial_velocity_max = 0.28
	p.tangential_accel_min = -0.14
	p.tangential_accel_max = 0.14
	p.scale_amount_min = 0.65
	p.scale_amount_max = 1.35
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.25, 0.75, 1.0])
	g.colors = PackedColorArray([
		Color(0.35, 0.98, 0.85, 0.0),
		Color(0.42, 1.0, 0.88, 0.85),
		Color(0.95, 0.92, 0.52, 0.80),
		Color(0.35, 0.95, 0.82, 0.0),
	])
	p.color_ramp = g
	var q := QuadMesh.new()
	q.size = Vector2(0.18, 0.18)
	var m := StandardMaterial3D.new()
	m.albedo_texture = _tex_soft_circle
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.vertex_color_use_as_albedo = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	q.material = m
	p.mesh = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(p)
