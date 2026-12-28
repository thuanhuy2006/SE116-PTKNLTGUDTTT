extends Node3D

## Hiệu ứng của Thú đội sọ (`DesertSkullBeast`), dựng sẵn một lần lúc vào màn rồi dùng lại: bụi cát (`SandFx.dust`), dòng cát bị hút vào miệng, quầng
## hổ phách lúc giáp bung. Mảnh vụn, vòng chớp đi qua `FxBatch` (gộp chung mọi quái). Không tạo vật liệu mới giữa trận.

const FxBatch := preload("res://components/perf/fx_batch.gd")
const SHOT := preload("res://entities/enemies/desert/skull_beast_shot.gd")
const SUPPORT := preload("res://entities/enemies/support_fx.gd")
const AMBER := Color(1.0, 0.62, 0.18)
const BONE := Color(0.95, 0.88, 0.72)
const STONE := Color(0.56, 0.47, 0.38)
const SAND_TINT := Color(1.0, 0.92, 0.82)       # sáng hơn nền hầm một chút cho đọc được
const PUFFS := 12

var size_k := 1.0          # hiệu ứng to nhỏ theo cỡ con quái (đặt trước khi vào cây)
var _puffs: Array[MultiMeshInstance3D] = []
var _next := 0
var _halo: MeshInstance3D
var _pool: MeshInstance3D
var _motes: CPUParticles3D
var _light: OmniLight3D
var core := Vector3.ZERO    # tâm lõi (toạ độ thế giới), con thú báo mỗi khung
var _beat := 0.0
var _hit := 0.0
var _hit_k := 1.0
var _glint: MeshInstance3D
static var _glint_tex: ImageTexture
var _glow := 0.0            # 0..1 độ lộ sáng của hàng tinh thể
var _glow_to := 0.0
var _glow_speed := 10.0
var _t := 0.0
var _suck: MultiMeshInstance3D
var _suck_k := 0.0
var _suck_to := 0.0
var _tw: Tween


func _ready() -> void:
	for i in PUFFS:
		var d := SandFx.dust(self, 11, {"loop": false, "clock": 1.0, "tint": SAND_TINT, "ground": Vector2(-0.05, 0.4)}, 2)
		d.top_level = true
		d.visible = false
		_puffs.append(d)
	_halo = _sprite(BaseMaterial3D.BILLBOARD_ENABLED)
	_halo.position = Vector3(0, 2.2, -0.2)
	_halo.top_level = true
	_glint = _sprite(BaseMaterial3D.BILLBOARD_ENABLED)
	_glint.top_level = true
	(_glint.material_override as StandardMaterial3D).albedo_texture = glint_texture()
	(_glint.material_override as StandardMaterial3D).no_depth_test = true
	_pool = _sprite(BaseMaterial3D.BILLBOARD_DISABLED)
	(_pool.mesh as QuadMesh).orientation = PlaneMesh.FACE_Y
	_pool.position = Vector3(0, 0.07, 0)
	_motes = CPUParticles3D.new()
	_motes.amount = 16
	_motes.lifetime = 1.1
	_motes.emitting = false
	_motes.local_coords = false
	_motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_motes.emission_box_extents = Vector3(0.5, 0.15, 0.9)
	_motes.position = Vector3(0, 2.1, -0.1)
	_motes.direction = Vector3.UP
	_motes.spread = 25.0
	_motes.gravity = Vector3(0, 0.5, 0)
	_motes.initial_velocity_min = 0.5
	_motes.initial_velocity_max = 1.3
	_motes.scale_amount_min = 0.5
	var c := Curve.new()
	c.add_point(Vector2(0.0, 0.3))
	c.add_point(Vector2(0.2, 1.0))
	c.add_point(Vector2(1.0, 0.0))
	_motes.scale_amount_curve = c
	var q := QuadMesh.new()
	q.size = Vector2.ONE * 0.2
	_motes.mesh = q
	_motes.material_override = SUPPORT._sprite_mat(SUPPORT.texture(&"dot"), Color(1.0, 0.72, 0.28))
	_own(_motes)
	if not FxBatch.lights_off(self):
		_light = OmniLight3D.new()
		_light.light_color = AMBER
		_light.omni_range = 6.0
		_light.light_energy = 0.0
		_light.position = Vector3(0, 2.6, 0)
		add_child(_light)
	_suck = SHOT.stream(self, 120, {"suck": true, "radius": 0.5, "reach": 6.5, "period": 0.6, "len": 0.34, "width": 0.045, "tint": SAND_TINT}, 4)
	_suck.top_level = true
	_suck.visible = false


func _own(g: GeometryInstance3D) -> void:
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.add_to_group("no_highlight")
	g.add_to_group("xray_ignore")
	g.add_to_group("no_hit_flash")
	add_child(g)


func _sprite(mode: BaseMaterial3D.BillboardMode) -> MeshInstance3D:
	var g := MeshInstance3D.new()
	g.mesh = QuadMesh.new()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = mode
	m.billboard_keep_scale = true
	m.albedo_texture = SUPPORT.texture(&"dot")
	m.albedo_color = Color(AMBER, 0.0)
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.disable_fog = true
	g.material_override = m
	g.visible = false
	_own(g)
	return g


# ------------------------------------------------------------------ bụi, mảnh vụn

## Một đám bụi cát bốc lên rồi tan (`size` ~1 = cỡ bàn chân, 3 = cả thân đổ xuống); `drift` = hướng bị hất (m/s)
func puff(at: Vector3, size := 1.0, drift := Vector3.ZERO, secs := 0.7, alpha := 0.55) -> void:
	size *= size_k
	var d := _puffs[_next]
	_next = (_next + 1) % PUFFS
	d.global_position = at
	d.visible = true
	var m := d.material_override as ShaderMaterial
	m.set_shader_parameter("radius", Vector2(0.12, 0.62) * size)
	m.set_shader_parameter("puff", Vector2(0.32, 0.85) * size)
	m.set_shader_parameter("rise", Vector2(0.05, 0.42) * size)
	m.set_shader_parameter("drift", drift)
	m.set_shader_parameter("period", secs)
	m.set_shader_parameter("alpha", minf(alpha * 1.45, 0.95))
	m.set_shader_parameter("clock", 0.0)
	var old: Tween = d.get_meta(&"tw") if d.has_meta(&"tw") else null
	if old:
		old.kill()
	var tw := d.create_tween()
	tw.tween_method(func(v: float) -> void: m.set_shader_parameter("clock", v), 0.0, 1.0, secs)
	tw.tween_callback(func() -> void: d.visible = false)
	d.set_meta(&"tw", tw)


func chips(at: Vector3, col: Color, n: int, size := 0.12) -> void:
	FxBatch.of(self).burst(at, col, n, size)


## Vòng chớp mỏng nở ra, mặt vòng quay theo `normal`
func ring(at: Vector3, normal: Vector3, r: float, col: Color, secs := 0.22) -> void:
	r *= size_k
	var y := normal.normalized()
	var x := y.cross(Vector3.UP if absf(y.y) < 0.9 else Vector3.RIGHT).normalized()
	var b := Basis(x, y, x.cross(y))
	FxBatch.of(self).flash(FxBatch.RING_ADD, Transform3D(b.scaled_local(Vector3.ONE * r * 0.5), at), Transform3D(b.scaled_local(Vector3.ONE * r * 2.0), at), col, secs)


# ------------------------------------------------------------------ hàng tinh thể

## Độ sáng lộ ra từ lưng (0 = giáp khép)
func set_glow(v: float, speed := 10.0) -> void:
	_glow_to = v
	_glow_speed = speed


func kill_glow() -> void:
	_glow_to = 0.0
	_glow_speed = 3.0


## Một nhịp tim: lõi hửng lên, vòng sáng mỏng lan ra trên lưng
func beat() -> void:
	_beat = 1.0
	ring(core, Vector3.UP, 1.25, Color(1.0, 0.72, 0.28, 0.6), 0.34)


## Nhát đánh trúng lõi: lóe trắng hình sao, vòng chớp, mảnh hổ phách văng. `k` = 0,3..1,2 theo sát thương
func core_hit(k: float) -> void:
	_hit = 1.0
	_hit_k = k
	_glint.rotation.z = randf() * TAU
	chips(core, AMBER, int(6 + 10 * k), 0.11 + 0.07 * k)
	chips(core, Color(1.0, 0.95, 0.75), int(3 + 5 * k), 0.09)
	ring(core, Vector3.UP, 1.3 + 1.2 * k, Color(1.0, 0.86, 0.5, 0.95), 0.2)


## Tia lóe tám cánh vẽ bằng code
static func glint_texture() -> ImageTexture:
	if _glint_tex:
		return _glint_tex
	const N := 96
	var im := Image.create(N, N, false, Image.FORMAT_RGBA8)
	for y in N:
		for x in N:
			var p := (Vector2(x, y) + Vector2(0.5, 0.5)) / N * 2.0 - Vector2.ONE
			var r := p.length()
			var q := p.rotated(PI / 4.0) * 1.6
			var a := maxf(_ray(p.x, p.y), maxf(_ray(p.y, p.x), 0.75 * maxf(_ray(q.x, q.y), _ray(q.y, q.x))))
			a = maxf(a, 1.0 - smoothstep(0.05, 0.42, r))
			im.set_pixel(x, y, Color(1, 1, 1, clampf(a, 0.0, 1.0) * (1.0 - smoothstep(0.8, 1.0, r))))
	im.generate_mipmaps()
	_glint_tex = ImageTexture.create_from_image(im)
	return _glint_tex


static func _ray(along: float, across: float) -> float:
	return (1.0 - smoothstep(0.0, 0.085 * maxf(1.0 - absf(along), 0.0) + 0.001, absf(across))) * maxf(1.0 - absf(along), 0.0)


func _process(delta: float) -> void:
	_t += delta
	_glow = move_toward(_glow, _glow_to, _glow_speed * delta)
	_beat = maxf(_beat - delta * 2.6, 0.0)
	_hit = maxf(_hit - delta * 7.5, 0.0)
	var on := _glow > 0.01
	_halo.visible = on
	_pool.visible = on
	_motes.emitting = _glow > 0.4
	if on:
		_halo.global_position = core
		_halo.scale = Vector3.ONE * (1.9 + 0.7 * _beat) * size_k / 0.74
		(_halo.material_override as StandardMaterial3D).albedo_color.a = _glow * (0.10 + 0.30 * _beat * _beat)
		_pool.scale = Vector3.ONE * (4.6 + 1.0 * _beat)
		(_pool.material_override as StandardMaterial3D).albedo_color.a = _glow * (0.20 + 0.16 * _beat)
	_glint.visible = _hit > 0.0
	if _glint.visible:
		_glint.global_position = core
		_glint.scale = Vector3.ONE * (1.3 + 1.1 * _hit_k) * (1.25 - 0.35 * _hit)
		(_glint.material_override as StandardMaterial3D).albedo_color = Color(1.0, 0.95, 0.80, _hit)
	if _light:
		_light.light_energy = _glow * (0.6 + 0.8 * _beat + 0.9 * _hit)
	_suck_update(delta)


# ------------------------------------------------------------------ hút cát vào miệng

## Gọi mỗi khung lúc hít: cát trên nền phía trước chạy dồn vào miệng. `on` = false: tắt dần
func suck(on: bool, mouth := Vector3.ZERO, dir := Vector3.FORWARD, floor_y := 0.0) -> void:
	_suck_to = 1.0 if on else 0.0
	if on:
		_suck.global_transform = Transform3D(Basis.looking_at(-dir), mouth)
		(_suck.material_override as ShaderMaterial).set_shader_parameter("floor_y", floor_y - mouth.y)


func _suck_update(delta: float) -> void:
	_suck_k = move_toward(_suck_k, _suck_to, delta * 6.0)
	_suck.visible = _suck_k > 0.01
	(_suck.material_override as ShaderMaterial).set_shader_parameter("gate", _suck_k)
