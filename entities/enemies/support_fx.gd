extends RefCounted

## Hiệu ứng dùng chung cho quái hỗ trợ (12/2026) – ForestEnemy nạp bằng `const SUPPORT_FX := preload(...)`.
## Mọi thứ dựng bằng code (không cần ảnh / model ngoài): tia nối (shader support_beam), bong bóng khiên (shader
## support_shield), hạt "+" bay lên khi được hồi máu, vòng sáng lan trên mặt đất, mảnh vỡ khiên, quả cầu sáng có đuôi.

const BEAM_SHADER := preload("res://assets/shaders/support_beam.gdshader")
const SHIELD_SHADER := preload("res://assets/shaders/support_shield.gdshader")

const HEAL := Color(0.4, 1.0, 0.55)
const SHIELD := Color(1.0, 0.82, 0.3)

static var _tex := {}


static func beam_material(col: Color, intensity := 1.6) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = BEAM_SHADER
	m.set_shader_parameter("beam_color", col)
	m.set_shader_parameter("intensity", intensity)
	return m


static func shield_material(col: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHIELD_SHADER
	m.set_shader_parameter("shield_color", col)
	return m


## Chấm sáng mềm (dải tròn mờ dần) / dấu "+" có viền sáng – ảnh 64 × 64 vẽ bằng code, cache lại
static func texture(kind: StringName) -> Texture2D:
	if _tex.has(kind):
		return _tex[kind]
	var n := 64
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var p := Vector2(x + 0.5, y + 0.5) / float(n) * 2.0 - Vector2.ONE
			var a := 0.0
			match kind:
				&"dot":
					a = pow(clampf(1.0 - p.length(), 0.0, 1.0), 1.6)
				&"plus":
					var arm := minf(absf(p.x), absf(p.y))
					var ln := maxf(absf(p.x), absf(p.y))
					var core := 1.0 - smoothstep(0.16, 0.24, arm)
					core *= 1.0 - smoothstep(0.7, 0.8, ln)
					var glow := pow(clampf(1.0 - p.length(), 0.0, 1.0), 2.0) * 0.45
					a = maxf(core, glow)
				&"ring":
					var r := p.length()
					a = pow(clampf(1.0 - absf(r - 0.82) / 0.18, 0.0, 1.0), 1.5)
			img.set_pixel(x, y, Color(1, 1, 1, a))
	var t := ImageTexture.create_from_image(img)
	_tex[kind] = t
	return t


static func _sprite_mat(tex: Texture2D, col: Color, additive := true) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if additive:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_texture = tex
	m.albedo_color = col
	m.vertex_color_use_as_albedo = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.no_depth_test = false
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	return m


## Hạt "+" xanh bay lên quanh thân (đang được hồi máu). Gắn vào quái, bật / tắt `emitting`.
static func heal_particles(radius: float, height: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "HealSparks"
	p.amount = 14
	p.lifetime = 1.0
	p.emitting = false
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	p.emission_ring_axis = Vector3.UP
	p.emission_ring_radius = radius
	p.emission_ring_inner_radius = radius * 0.4
	p.emission_ring_height = height * 0.6
	p.position.y = height * 0.35
	p.direction = Vector3.UP
	p.spread = 12.0
	p.gravity = Vector3(0, 0.6, 0)
	p.initial_velocity_min = 0.7
	p.initial_velocity_max = 1.4
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.2
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 0.2))
	curve.add_point(Vector2(0.25, 1.0))
	curve.add_point(Vector2(1.0, 0.0))
	p.scale_amount_curve = curve
	var q := QuadMesh.new()
	q.size = Vector2(0.28, 0.28)
	p.mesh = q
	# trộn alpha (không cộng sáng) để dấu "+" vẫn rõ trên nền cỏ / cát sáng
	p.material_override = _sprite_mat(texture(&"plus"), Color(0.3, 1.0, 0.45), false)
	return p


## Vòng xanh nhấp nháy dưới chân quái đang được hồi máu theo thời gian (gắn làm con của quái)
static func regen_ring(radius: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = "RegenRing"
	var q := QuadMesh.new()
	q.size = Vector2(2, 2)
	q.orientation = PlaneMesh.FACE_Y
	mi.mesh = q
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = texture(&"ring")
	m.albedo_color = Color(0.3, 1.0, 0.45, 0.85)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position.y = 0.06
	mi.scale = Vector3.ONE * radius
	return mi


## Vòng sáng lan rộng rồi tắt trên mặt đất
static func ground_pulse(host: Node, at: Vector3, radius: float, col: Color, secs := 0.5) -> void:
	if host == null or not host.is_inside_tree():
		return
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(2, 2)
	q.orientation = PlaneMesh.FACE_Y
	mi.mesh = q
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_texture = texture(&"ring")
	m.albedo_color = col
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# vòng sáng là con của quái: chém trúng lúc nó đang lan thì lớp nháy trắng (combat_feel_vfx) phủ kín cả tấm phẳng → hiện
	# thành hình chữ nhật trắng trên đất (26/12/2026, lúc Bướm đêm rơi)
	for g: StringName in [&"no_hit_flash", &"no_highlight", &"xray_ignore"]:
		mi.add_to_group(g)
	host.add_child(mi)
	mi.global_position = at + Vector3.UP * 0.07
	mi.scale = Vector3.ONE * radius * 0.25
	var tw := mi.create_tween().set_parallel()
	tw.tween_property(mi, "scale", Vector3.ONE * radius, secs).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(m, "albedo_color:a", 0.0, secs).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(mi.queue_free)


## Một chùm hạt bắn ra một lần rồi tự xóa (mảnh vỡ khiên, bùng sáng khi hạt hồi máu chạm đích…)
static func burst(host: Node, at: Vector3, col: Color, count := 24, speed := 4.0, size := 0.22, kind: StringName = &"dot") -> void:
	if host == null or not host.is_inside_tree():
		return
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.95
	p.amount = count
	p.lifetime = 0.7
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.3
	p.direction = Vector3.UP
	p.spread = 180.0
	p.gravity = Vector3(0, -6, 0)
	p.initial_velocity_min = speed * 0.5
	p.initial_velocity_max = speed
	p.damping_min = 2.0
	p.damping_max = 4.0
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 1.0))
	curve.add_point(Vector2(1.0, 0.0))
	p.scale_amount_curve = curve
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	p.mesh = q
	p.material_override = _sprite_mat(texture(kind), col, kind != &"plus")
	host.add_child(p)
	p.global_position = at
	p.emitting = true
	host.get_tree().create_timer(1.2).timeout.connect(p.queue_free)


## Thân quái tan thành đốm sáng bay lên. `r`: cỡ thân. Đốm có lõi trắng viền vàng, không cộng sáng – trên nền cát sáng vẫn thấy rõ
static func light_motes(host: Node, at: Vector3, r: float, count: int, size: float, rise: float) -> void:
	if host == null or not host.is_inside_tree():
		return
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.8
	p.amount = count
	p.lifetime = 1.3
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = r
	p.direction = Vector3.UP
	p.spread = 38.0
	p.gravity = Vector3(0, 0.8, 0)
	p.initial_velocity_min = rise * 0.45
	p.initial_velocity_max = rise
	p.damping_min = 0.8
	p.damping_max = 1.6
	p.scale_amount_min = 0.4
	p.scale_amount_max = 1.0
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 0.35))
	curve.add_point(Vector2(0.18, 1.0))
	curve.add_point(Vector2(0.6, 0.8))
	curve.add_point(Vector2(1.0, 0.0))
	p.scale_amount_curve = curve
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	p.mesh = q
	p.material_override = _mote_mat()
	host.add_child(p)
	p.global_position = at
	p.emitting = true


static func _mote_mat() -> StandardMaterial3D:
	if not _tex.has(&"mote"):
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.4, 0.6, 0.8, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 0.96), Color(1, 0.98, 0.84), Color(1, 0.88, 0.46, 0.95), Color(1, 0.74, 0.26, 0.4), Color(1, 0.66, 0.2, 0)])
		var t := GradientTexture2D.new()
		t.gradient = g
		t.width = 64
		t.height = 64
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		_tex[&"mote"] = t
	return _sprite_mat(_tex[&"mote"], Color.WHITE, false)


static func warm_instanced_materials() -> Array[Material]:
	return [_mote_mat()]


static func _halo_mat(col: Color) -> StandardMaterial3D:
	var m := _sprite_mat(texture(&"dot"), col)
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.vertex_color_use_as_albedo = false
	return m


## Vẽ trước shader lúc vào màn (ShaderWarmup)
static func warm_materials() -> Array[Material]:
	return [_halo_mat(Color.WHITE)]


## Quả cầu sáng có quầng + đuôi hạt (hạt hồi máu của Nấm Hồi, đốm sáng chạy dọc dây Đèn Hồn)
static func glow_orb(col: Color, r := 0.16, trail := true) -> Node3D:
	var root := Node3D.new()
	var core := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = 10
	sm.rings = 6
	core.mesh = sm
	var cm := StandardMaterial3D.new()
	cm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cm.albedo_color = col.lightened(0.6)
	core.material_override = cm
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(core)
	var halo := MeshInstance3D.new()
	var hq := QuadMesh.new()
	hq.size = Vector2(r * 6.0, r * 6.0)
	halo.mesh = hq
	halo.material_override = _halo_mat(Color(col.r, col.g, col.b, 0.9))
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(halo)
	if trail:
		var p := CPUParticles3D.new()
		p.amount = 16
		p.lifetime = 0.45
		p.local_coords = false
		p.direction = Vector3.ZERO
		p.spread = 180.0
		p.initial_velocity_min = 0.1
		p.initial_velocity_max = 0.3
		p.gravity = Vector3.ZERO
		var curve := Curve.new()
		curve.add_point(Vector2(0.0, 1.0))
		curve.add_point(Vector2(1.0, 0.0))
		p.scale_amount_curve = curve
		var q := QuadMesh.new()
		q.size = Vector2(r * 2.2, r * 2.2)
		p.mesh = q
		p.material_override = _sprite_mat(texture(&"dot"), col)
		root.add_child(p)
	return root
