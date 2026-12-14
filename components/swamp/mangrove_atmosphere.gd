class_name MangroveAtmosphere
extends Node3D

const MistLite := preload("res://components/fx/mist_lite.gd")

## Không khí đầm lầy cho MỘT đảo (mỗi đảo một node, hồ riêng `lake`) – chỉ hiệu ứng, không va chạm, không ảnh hưởng
## gameplay. Đảo ③ Rừng Đước bật thêm bào tử (`spores`) + sương nền dày (`world_env`); đảo khác chỉ sương + bọt khí:
##  - Sương là là: các tấm sương (shader `swamp_mist.gdshader`) nằm trên mặt nước / mặt đất ở `mist_spots`
##    ([x, mặt đất, z], `mist_size` cỡ ngẫu nhiên) – cao = max(mặt đất, mực nước hồ `lake`) + 0,35 / 1,1 m, bám mực nước
##    khi hồ dâng / rút; trong hố (`pit_spots`, hồ `pit_lake`) sương mỏng hơn. Quanh Foxy sương tan (không che nhân vật).
##  - Bọt khí sủi + vòng gợn ở `bubble_spots` ([x, mặt đất, z]) – chỉ chỗ đang có nước (mực nước > đất + 0,2), gần Foxy.
##  - Bào tử / phấn lơ lửng bám quanh Foxy khi ở trong `area`.
##  - Sương nền dày + xanh hơn khi Foxy ở trong `area` (chuyển dần `fog_time` s), ra ngoài trả lại như cũ.

@export var area := Rect2(172, 160, 92, 90)
@export var lake: NodePath
@export var pit_lake: NodePath
@export var world_env: NodePath
@export var mist_spots := PackedVector3Array()
@export var pit_spots := PackedVector3Array()
@export var bubble_spots := PackedVector3Array()
@export var mist_size := Vector2(9.0, 16.0)
## Độ đậm sương là là (đảo ③ dày nhất – đảo khác mỏng hơn)
@export var mist_density := 0.6
@export var bubble_range := 26.0
@export var bubble_rate := 2.2
@export var fog_color := Color(0.5, 0.58, 0.48)
@export var fog_begin := 9.0
@export var fog_end := 52.0
@export var fog_density := 0.92
@export var fog_time := 2.5
## Bào tử lơ lửng quanh Foxy khi ở trong `area`
@export var spores := true

var _mist: Array = []          # [MeshInstance3D, mặt đất, độ cao thêm, là hố]
var _mat: ShaderMaterial
var _pit_mat: ShaderMaterial
var _ripples: Array = []       # pool [MeshInstance3D, ShaderMaterial, t]
var _bubbles: Array = []       # pool [MeshInstance3D, t, y0, y1, dur, đang dùng]
var _spores: CPUParticles3D
var _player: Node3D
var _env: Environment
var _fog0 := []
var _inside := 0.0
var _last_inside := -1.0
var _bubble_acc := 0.0
var _rng := RandomNumberGenerator.new()
var _tick := 0.0


func _ready() -> void:
	_rng.seed = 4242
	_mat = ShaderMaterial.new()
	_mat.shader = MistLite.shader()   # điện thoại: bản nhẹ không đọc bộ đệm độ sâu
	MistLite.setup(_mat)
	_mat.set_shader_parameter("density", mist_density)
	_pit_mat = _mat.duplicate() as ShaderMaterial
	_pit_mat.set_shader_parameter("density", 0.32)
	for s in mist_spots:
		_add_sheet(s, 0.6, _mat, false)
		if _rng.randf() < 0.6:
			_add_sheet(s + Vector3(_rng.randf_range(-3, 3), 0, _rng.randf_range(-3, 3)), 1.5, _mat, false)
	for s in pit_spots:
		_add_sheet(s, 0.4, _pit_mat, true)
	var rip_shader := load("res://assets/shaders/swamp_ripple.gdshader") as Shader
	var bub_mat := StandardMaterial3D.new()
	bub_mat.albedo_color = Color(0.8, 0.86, 0.72, 0.55)
	bub_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bub_mat.roughness = 0.1
	bub_mat.metallic_specular = 1.0
	var bub_mesh := SphereMesh.new()
	bub_mesh.radius = 0.5
	bub_mesh.height = 1.0
	bub_mesh.radial_segments = 8
	bub_mesh.rings = 4
	for i in 14:
		var mi := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(1, 1)
		mi.mesh = pm
		var m := ShaderMaterial.new()
		m.shader = rip_shader
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		add_child(mi)
		_ripples.append([mi, m, -1.0])
	for i in 24:
		var b := MeshInstance3D.new()
		b.mesh = bub_mesh
		b.material_override = bub_mat
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		b.visible = false
		add_child(b)
		_bubbles.append([b, -1.0, 0.0, 0.0, 1.0, false])
	_spores = _make_spores()
	add_child(_spores)
	var we := get_node_or_null(world_env) as WorldEnvironment
	if we and we.environment:
		_env = we.environment
		_fog0 = [_env.fog_light_color, _env.fog_depth_begin, _env.fog_depth_end, _env.fog_density]
	LightShafts.set_mood(Color(0.86, 0.94, 0.72), 0.75)


func _add_sheet(s: Vector3, lift: float, mat: ShaderMaterial, pit: bool) -> void:
	var mi := MeshInstance3D.new()
	var sz := _rng.randf_range(mist_size.x, mist_size.y) * (0.7 if pit else 1.0)
	var size := Vector2(sz, sz * _rng.randf_range(0.6, 1.0))
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.rotation.y = _rng.randf() * TAU
	mi.position = Vector3(s.x, s.y + lift, s.z)
	add_child(mi)
	if MistLite.wanted():   # bản nhẹ: lưới đỉnh ghi độ cao mặt đất (mép chạm đất mờ mềm)
		mi.mesh = MistLite.sheet_mesh(size, mi.global_transform)
	else:
		var pm := PlaneMesh.new()
		pm.size = size
		mi.mesh = pm
	_mist.append([mi, s.y, lift, pit])


func _water(path: NodePath) -> float:
	var lk := get_node_or_null(path)
	return float(lk.call("water_y")) if lk and lk.has_method("water_y") else -1000.0


func _process(delta: float) -> void:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
		if _player == null:
			return
	var pp := _player.global_position
	var p2 := Vector2(pp.x, pp.z)
	var inside := area.has_point(p2)
	if inside or area.grow(65.0).has_point(p2):
		_mat.set_shader_parameter("player_pos", pp)
		_pit_mat.set_shader_parameter("player_pos", pp)
	# bào tử bám Foxy
	_spores.emitting = inside and spores
	if _spores.emitting:
		_spores.global_position = pp + Vector3(0, 1.4, -1.0)
	# sương nền – chỉ ghi WorldEnvironment khi giá trị hòa thực sự đổi (tránh 4 đảo ghi đè nhau mỗi khung)
	_inside = move_toward(_inside, 1.0 if inside else 0.0, delta / maxf(fog_time, 0.01))
	if _env and not _fog0.is_empty() and not is_equal_approx(_inside, _last_inside):
		_last_inside = _inside
		var t := smoothstep(0.0, 1.0, _inside)
		_env.fog_light_color = (_fog0[0] as Color).lerp(fog_color, t)
		_env.fog_depth_begin = lerpf(_fog0[1], fog_begin, t)
		_env.fog_depth_end = lerpf(_fog0[2], fog_end, t)
		_env.fog_density = lerpf(_fog0[3], fog_density, t)
	# tấm sương bám mực nước (4 lần / giây là đủ)
	_tick -= delta
	if _tick <= 0.0:
		_tick = 0.25
		var w := _water(lake)
		var wp := _water(pit_lake)
		for m in _mist:
			var mi := m[0] as MeshInstance3D
			mi.visible = inside or absf(mi.position.x - pp.x) < 60.0 and absf(mi.position.z - pp.z) < 60.0
			mi.position.y = maxf(float(m[1]), wp if m[3] else w) + float(m[2])
	# bọt khí
	if inside:
		_bubble_acc += delta * bubble_rate
		while _bubble_acc >= 1.0:
			_bubble_acc -= 1.0
			_spawn_bubbles(pp)
	_update_fx(delta)


func _spawn_bubbles(pp: Vector3) -> void:
	if bubble_spots.is_empty():
		return
	var w := _water(lake)
	for tries in 6:
		var s := bubble_spots[_rng.randi() % bubble_spots.size()]
		if Vector2(s.x - pp.x, s.z - pp.z).length() > bubble_range or w < s.y + 0.2:
			continue
		var c := Vector3(s.x + _rng.randf_range(-1.5, 1.5), w, s.z + _rng.randf_range(-1.5, 1.5))
		var n := _rng.randi_range(2, 4)
		for k in n:
			var b: Array = []
			for q in _bubbles:
				if not q[5]:
					b = q
					break
			if b.is_empty():
				break
			b[5] = true
			var r := _rng.randf_range(0.05, 0.11)
			var o := Vector3(_rng.randf_range(-0.35, 0.35), 0, _rng.randf_range(-0.35, 0.35))
			var mi := b[0] as MeshInstance3D
			mi.position = c + o
			mi.scale = Vector3.ONE * r * 2.0
			b[1] = -k * _rng.randf_range(0.15, 0.3)   # trễ lần lượt
			b[2] = w - 0.25
			b[3] = w + r * 0.5
			b[4] = _rng.randf_range(0.5, 0.8)
		return


func _free_ripple() -> Array:
	for p in _ripples:
		if float(p[2]) < 0.0:
			return p
	return []


func _update_fx(delta: float) -> void:
	for b in _bubbles:
		var mi := b[0] as MeshInstance3D
		if not b[5]:
			continue
		b[1] = float(b[1]) + delta
		var t := float(b[1]) / float(b[4])
		if t < 0.0:
			continue
		if t <= 1.0:
			mi.visible = true
			mi.position.y = lerpf(float(b[2]), float(b[3]), smoothstep(0.0, 1.0, t))
		elif t <= 1.25:
			# vỡ: phồng lên rồi tan
			mi.scale = mi.scale * (1.0 + delta * 3.0)
		else:
			mi.visible = false
			b[5] = false
			var r := _free_ripple()
			if not r.is_empty():
				var rm := r[0] as MeshInstance3D
				rm.position = Vector3(mi.position.x, float(b[3]) - 0.02, mi.position.z)
				rm.scale = Vector3.ONE * _rng.randf_range(0.8, 1.4)
				rm.visible = true
				r[2] = 0.0
	for r in _ripples:
		if float(r[2]) < 0.0:
			continue
		r[2] = float(r[2]) + delta / 1.1
		(r[1] as ShaderMaterial).set_shader_parameter("progress", minf(float(r[2]), 1.0))
		(r[0] as Node3D).scale = Vector3.ONE * (0.6 + float(r[2]) * 1.4)
		if float(r[2]) >= 1.0:
			(r[0] as Node3D).visible = false
			r[2] = -1.0


func _make_spores() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "Spores"
	p.amount = 60
	p.lifetime = 8.0
	p.preprocess = 8.0
	p.local_coords = false
	p.emitting = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(13.0, 3.0, 10.0)
	p.direction = Vector3(0.2, 1, 0.1)
	p.spread = 80.0
	p.gravity = Vector3(0, 0.02, 0)
	p.initial_velocity_min = 0.05
	p.initial_velocity_max = 0.25
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.0
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0))
	curve.add_point(Vector2(0.2, 1))
	curve.add_point(Vector2(0.8, 1))
	curve.add_point(Vector2(1, 0))
	p.scale_amount_curve = curve
	var q := QuadMesh.new()
	q.size = Vector2(0.07, 0.07)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.9, 0.95, 0.75, 0.75)
	m.emission_enabled = true
	m.emission = Color(0.85, 0.95, 0.6)
	m.emission_energy_multiplier = 1.6
	m.albedo_texture = _dot_tex()
	q.material = m
	p.mesh = q
	return p


static func _dot_tex() -> Texture2D:
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			var d := Vector2(x - 15.5, y - 15.5).length() / 15.5
			img.set_pixel(x, y, Color(1, 1, 1, clampf(1.0 - d, 0.0, 1.0) ** 2))
	return ImageTexture.create_from_image(img)
