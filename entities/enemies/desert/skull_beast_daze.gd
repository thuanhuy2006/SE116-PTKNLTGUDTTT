extends Node3D

## Dấu choáng của Thú đội sọ: năm ngôi sao thật (có viền sẫm) chạy vòng trên một quỹ đạo mờ quanh đầu, vòng nghiêng qua lại theo nhịp lắc.
## Bám xương đầu. Sắp tỉnh (`fade`) thì sao nhỏ dần rồi tắt. Một MultiMesh + một vòng, dựng sẵn lúc vào màn.

const COUNT := 5
const RADIUS := 0.95

static var _star_tex: ImageTexture
static var _ring_tex: ImageTexture

var _mm: MultiMeshInstance3D
var _ring: MeshInstance3D
var _t := 0.0
var _k := 0.0
var _to := 0.0


func _ready() -> void:
	top_level = true
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	mm.mesh = q
	mm.instance_count = COUNT
	_mm = MultiMeshInstance3D.new()
	_mm.multimesh = mm
	_mm.material_override = _mat(star_texture(), Color.WHITE, 8)
	_mm.custom_aabb = AABB(Vector3.ONE * -2.0, Vector3.ONE * 4.0)
	_ring = MeshInstance3D.new()
	var p := PlaneMesh.new()
	p.size = Vector2.ONE * RADIUS * 2.3
	_ring.mesh = p
	_ring.material_override = _mat(ring_texture(), Color(1.0, 0.95, 0.8, 0.5), 7)
	for g: GeometryInstance3D in [_mm, _ring]:
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		SandFx._mark(g)
		g.add_to_group("no_hit_flash")
		add_child(g)
	hide()


static func _mat(tex: Texture2D, col: Color, priority: int) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_texture = tex
	m.albedo_color = col
	m.disable_fog = true
	m.render_priority = priority
	return m


## Ngôi sao năm cánh vẽ bằng code: lòng vàng nhạt, nửa cánh tối hơn cho ra khối, viền nâu sẫm
static func star_texture() -> ImageTexture:
	if _star_tex:
		return _star_tex
	const N := 96
	var im := Image.create(N, N, false, Image.FORMAT_RGBA8)
	for y in N:
		for x in N:
			var p := (Vector2(x, y) + Vector2(0.5, 0.5)) / N * 2.0 - Vector2.ONE
			var a := fposmod(atan2(p.x, -p.y), TAU / 5.0) - TAU / 10.0        # đỉnh cánh ở ±36°
			var u := absf(a) / (TAU / 10.0)
			# mép sao: đường thẳng nối đỉnh (bán kính 0,92) với khe (0,44)
			var tip := Vector2(0.92, 0.0)
			var notch := Vector2(cos(TAU / 10.0), sin(TAU / 10.0)) * 0.44
			var ang := (1.0 - u) * TAU / 10.0
			var nrm := Vector2(notch.y - tip.y, tip.x - notch.x).normalized()
			var q := Vector2(cos(ang), sin(ang)) * p.length()
			var d := (q - tip).dot(nrm)                                        # < 0 = trong
			var c := Color(1.0, 0.88, 0.36) if a > 0.0 else Color(1.0, 0.97, 0.72)
			c = c.lerp(Color(0.26, 0.12, 0.05), smoothstep(-0.13, -0.09, d))
			c.a = 1.0 - smoothstep(-0.02, 0.02, d)
			im.set_pixel(x, y, c)
	im.generate_mipmaps()
	_star_tex = ImageTexture.create_from_image(im)
	return _star_tex


## Quỹ đạo: vòng mảnh đứt quãng, đuôi mờ dần
static func ring_texture() -> ImageTexture:
	if _ring_tex:
		return _ring_tex
	const N := 128
	var im := Image.create(N, N, false, Image.FORMAT_RGBA8)
	for y in N:
		for x in N:
			var p := (Vector2(x, y) + Vector2(0.5, 0.5)) / N * 2.0 - Vector2.ONE
			var r := p.length()
			var arc := fposmod(atan2(p.y, p.x) * COUNT / TAU, 1.0)
			im.set_pixel(x, y, Color(1, 1, 1, (1.0 - smoothstep(0.02, 0.05, absf(r - 0.87))) * arc * arc))
	im.generate_mipmaps()
	_ring_tex = ImageTexture.create_from_image(im)
	return _ring_tex


func start() -> void:
	_to = 1.0
	_k = 0.0
	show()


func stop() -> void:
	_to = 0.0


## `at` = đỉnh đầu (toạ độ thế giới)
func follow(at: Vector3) -> void:
	global_position = at


func _process(delta: float) -> void:
	if not visible:
		return
	_t += delta
	_k = move_toward(_k, _to, delta * (6.0 if _to > 0.5 else 3.0))
	if _k <= 0.0:
		hide()
		return
	var pop := _k * (1.0 + 0.35 * sin(_k * PI))
	var tilt := Basis(Vector3.RIGHT, 0.16 * sin(_t * 3.4)) * Basis(Vector3.BACK, 0.16 * cos(_t * 3.4))
	var cam := get_viewport().get_camera_3d()
	var face := cam.global_basis if cam else Basis.IDENTITY
	for i in COUNT:
		var a := -_t * 4.6 + i * TAU / COUNT
		var p := tilt * Vector3(cos(a) * RADIUS, 0.09 * sin(_t * 7.0 + i * 2.0), sin(a) * RADIUS) * pop
		var s := 0.60 * pop * (1.0 + 0.12 * sin(_t * 9.0 + i * 1.7))
		_mm.multimesh.set_instance_transform(i, Transform3D((face * Basis(Vector3.BACK, 0.35 * sin(_t * 5.0 + i))).scaled_local(Vector3.ONE * s), p))
	_ring.basis = (tilt * Basis(Vector3.UP, _t * 4.6)).scaled_local(Vector3.ONE * maxf(pop, 0.01))
	(_ring.material_override as StandardMaterial3D).albedo_color.a = 0.5 * _k
