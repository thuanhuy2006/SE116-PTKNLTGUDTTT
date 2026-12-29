class_name SandFx
extends RefCounted

## Hiệu ứng cát dùng chung (map Sa mạc làm lại): cột cát phun từ hố, dòng cát rơi từ trần, bụi tỏa sát đất.
## Cột cát kiểu vẽ tay, cùng phong cách với lốc `SandVortex`: các ống mảng màu lồng nhau (`desert_sand_jet`), cục cát văng ra
## (`desert_sand_clods`), bụi mỏng ở chân (`desert_dust_burst`). KHÔNG dùng cụm bụi có khối như mây, không dùng đám vệt hạt mảnh.
## `spray` (vệt hạt) chỉ còn cho cát văng dưới chân Foxy trong bão. Không dùng hạt CPU.

const JET := preload("res://assets/shaders/desert_sand_jet.gdshader")
const CLODS := preload("res://assets/shaders/desert_sand_clods.gdshader")
const SPRAY := preload("res://assets/shaders/desert_sand_spray.gdshader")
const DUST := preload("res://assets/shaders/desert_dust_burst.gdshader")
const SMOKE := preload("res://assets/textures/desert/dust_smoke.png")
const NO_GROUPS := ["no_highlight", "xray_ignore"]

static var _quad: QuadMesh
static var _sheet: PlaneMesh
static var _clod: SphereMesh


## Gốc một cột cát: mỗi khung báo chỗ Foxy cho shader để cát thưa ra trước mặt Foxy (cưỡi cột vẫn thấy Foxy)
class Column extends Node3D:
	func _process(_d: float) -> void:
		var f := SandTravel.foxy_of(get_tree())
		if f:
			SandFx.push(self, "foxy", f.global_position + Vector3.UP * 0.9)


## Đặt một tham số cho mọi lớp của cụm
static func push(root: Node3D, key: String, v: Variant) -> void:
	for c in root.get_children():
		if c is GeometryInstance3D and (c as GeometryInstance3D).material_override is ShaderMaterial:
			((c as GeometryInstance3D).material_override as ShaderMaterial).set_shader_parameter(key, v)


static func _mark(n: Node) -> void:
	for g in NO_GROUPS:
		n.add_to_group(g)


static func warm_materials() -> Array[Material]:
	return [_mat(JET, {}, 1)]


static func warm_instanced_materials() -> Array[Material]:
	return [_mat(DUST, {}, 1), _mat(SPRAY, {}, 1), _mat(CLODS, {}, 0)]


static func _mat(shader: Shader, params: Dictionary, priority: int) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader
	m.render_priority = priority
	if shader != SPRAY and shader != CLODS:
		m.set_shader_parameter("flow_tex", SMOKE)
	for k in params:
		m.set_shader_parameter(k, params[k])
	return m


static func _multi(parent: Node, mesh: Mesh, count: int, mat: Material, box: float) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = count
	var off := randf()
	for i in count:
		mm.set_instance_transform(i, Transform3D.IDENTITY)
		mm.set_instance_custom_data(i, Color(fmod(off + i * 0.61803, 1.0), (i + randf() * 0.7) / count, randf(), randf()))
	var g := MultiMeshInstance3D.new()
	g.multimesh = mm
	g.material_override = mat
	g.custom_aabb = AABB(Vector3(-box, -3, -box), Vector3(box * 2.0, box * 2.0, box * 2.0))
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mark(g)
	parent.add_child(g)
	return g


static func _quad_mesh() -> QuadMesh:
	if _quad == null:
		_quad = QuadMesh.new()
	return _quad


## `count` mảng bụi mỏng quanh gốc `parent` (tham số: xem uniform của desert_dust_burst)
static func dust(parent: Node, count: int, params: Dictionary, priority := 2) -> MultiMeshInstance3D:
	return _multi(parent, _quad_mesh(), count, _mat(DUST, params, priority), 9.0)


## `count` vệt hạt bay theo quỹ đạo ném (tham số: xem uniform của desert_sand_spray)
static func spray(parent: Node, count: int, params: Dictionary, priority := 3) -> MultiMeshInstance3D:
	if SettingsManager.is_mobile():
		count = int(count * 0.55)
	return _multi(parent, _quad_mesh(), count, _mat(SPRAY, params, priority), 10.0)


## Lưới phẳng được shader cuốn thành ống / tán / phễu
static func sheet() -> PlaneMesh:
	if _sheet == null:
		_sheet = PlaneMesh.new()
		_sheet.subdivide_width = 35
		_sheet.subdivide_depth = 23
	return _sheet


## Khối nhỏ ít mặt: đá vụn, cục cát
static func clod() -> SphereMesh:
	if _clod == null:
		_clod = SphereMesh.new()
		_clod.radius = 1.0
		_clod.height = 2.0
		_clod.radial_segments = 5
		_clod.rings = 2
	return _clod


static func _jet(parent: Node3D, params: Dictionary, priority: int) -> void:
	if not params.has("seed"):
		params["seed"] = randf()
	var mi := MeshInstance3D.new()
	mi.mesh = sheet()
	mi.material_override = _mat(JET, params, priority)
	mi.custom_aabb = AABB(Vector3(-4, -2, -4), Vector3(8, 18, 8))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mark(mi)
	parent.add_child(mi)


static func _clods(parent: Node3D, count: int, params: Dictionary) -> void:
	_multi(parent, clod(), count, _mat(CLODS, params, 0), 10.0)


## Bụi tung vòng tròn sát đất + ít hạt văng (đáp đất, hố nuốt quái…)
static func puff(host: Node, at: Vector3, radius: float, amount: int) -> void:
	if host == null or not host.is_inside_tree():
		return
	var g := dust(host, clampi(int(amount * 0.5), 6, 14), {"loop": false, "radius": Vector2(radius * 0.2, radius * 1.05), "alpha": 0.55,
			"rise": Vector2(0.1, 0.4 + radius * 0.1), "puff": Vector2(1.0, 2.0) * (0.6 + radius * 0.4), "tint": _tint(host)})
	g.global_position = at + Vector3.UP * 0.1
	var tw := g.create_tween()
	tw.tween_method(func(v: float) -> void: (g.material_override as ShaderMaterial).set_shader_parameter("clock", v), 0.0, 1.0, 0.6 + radius * 0.08)
	tw.tween_callback(g.queue_free)


static func _root(host: Node, n: String, at: Vector3) -> Node3D:
	var root := Column.new()
	root.name = n
	_mark(root)
	host.add_child(root)
	root.global_position = at
	return root


static func _grow(root: Node3D, secs: float) -> void:
	push(root, "grow", 0.0)
	push(root, "gate", 0.0)
	var tw := root.create_tween().set_parallel(true)
	tw.tween_method(func(v: float) -> void: push(root, "grow", v), 0.0, 1.0, secs).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_method(func(v: float) -> void: push(root, "gate", v), 0.0, 1.0, secs * 0.35)


## Phố ngầm tối: cát cũng phải tối theo (vật liệu tự sáng, không nhận đèn)
static func _tint(host: Node) -> Color:
	var u := host.get_tree().get_first_node_in_group("sand_underground")
	return Color(0.74, 0.70, 0.68) if u != null and bool(u.get("underground")) else Color.WHITE


## Sắc cát của cột / tán: dưới ngầm trầm hơn ngoài nắng
static func _paint(host: Node) -> Color:
	return Color(0.90, 0.86, 0.82) if _tint(host) != Color.WHITE else Color(1.06, 1.08, 0.94)


## Cột cát phun lên từ hố tại `at` (mặt đất): lõi vọt thẳng, vỏ loe toác thành từng lưỡi cát, viền cát bắn quanh miệng, cục cát văng ra.
## `secs` ≤ 0: giữ tới khi gọi `stop_column`.
static func spout(host: Node, at: Vector3, radius: float, height: float, secs: float) -> Node3D:
	var root := _root(host, "SandSpout", at + Vector3.DOWN * 0.25)
	var tint := _tint(host)
	const G := 15.0
	var v := sqrt(2.0 * G * height)
	var paint := _paint(host)
	var shell := {"radius": radius, "height": height * 1.02 + 0.9, "base": 0.9, "widths": Vector3(0.70, 0.52, 1.12), "droop": 0.10, "tongue": 0.42, "seed": randf(), "tint": paint}
	_jet(root, shell.merged({"inside": true}), 1)
	_jet(root, {"radius": radius, "height": height * 1.16 + 0.9, "base": 0.9, "widths": Vector3(0.50, 0.34, 0.52), "tongue": 0.62, "flow": 1.3, "tint": paint}, 2)
	_jet(root, shell, 3)
	_jet(root, {"radius": radius, "height": minf(height * 0.32, 1.9) + 0.5, "base": 0.5, "widths": Vector3(0.80, 0.86, 1.55), "droop": 0.22, "tongue": 0.30, "flow": 0.8, "tint": paint}, 4)
	_clods(root, 22, {"size": Vector2(0.04, 0.13), "up": Vector2(v * 0.45, v * 1.02), "out_speed": Vector2(radius * 0.6, radius * 1.7), "start_r": radius * 0.6, "g": G, "tint": paint})
	# hạt mịn + bụi bốc theo cột cho mép hòa vào không khí
	spray(root, 150, {"up": Vector2(v * 0.40, v * 1.02), "out_speed": Vector2(radius * 0.2, radius * 1.3), "start_r": radius * 0.55, "g": G, "width": 0.045, "len": 0.012, "tint": tint}, 5)
	dust(root, 12, {"period": 1.0, "radius": Vector2(radius * 0.3, radius * 1.1), "rise": Vector2(height * 0.2, height * 0.95), "puff": Vector2(radius * 0.8, radius * 1.7),
			"alpha": 0.28, "tint": tint}, 5)
	# bụi mỏng trườn ra quanh miệng hố
	dust(root, 12, {"period": 1.1, "radius": Vector2(radius * 0.6, radius * 1.6), "rise": Vector2(0.4, 0.8), "alpha": 0.55,
			"puff": Vector2(radius * 0.8, radius * 1.4), "ground": Vector2(0.2, 0.9), "tint": tint}, 1)
	_grow(root, 0.32)
	if secs > 0.0:
		root.get_tree().create_timer(secs).timeout.connect(func() -> void:
			if is_instance_valid(root):
				stop_column(root))
	return root


## Dòng cát đổ từ trần xuống `at` (lúc Foxy rơi vào phố ngầm)
static func falling_column(host: Node, at: Vector3, height: float, radius: float) -> Node3D:
	var root := _root(host, "SandFall", at)
	var tint := _tint(host)
	var paint := _paint(host)
	_jet(root, {"radius": radius, "height": height * 1.4, "widths": Vector3(0.66, 0.38, 0.46), "tongue": 1.0, "flow": -1.4, "tint": paint}, 1)
	# cát chạm đất tóe ra thành viền
	_jet(root, {"radius": radius, "height": 0.9, "base": 0.1, "widths": Vector3(0.66, 0.80, 1.25), "droop": 0.35, "tongue": 0.30, "flow": 0.8, "tint": paint}, 2)
	_clods(root, 14, {"up": Vector2(1.6, 3.6), "out_speed": Vector2(0.8, 2.4), "start_r": radius * 0.4, "tint": paint})
	dust(root, 10, {"period": 0.8, "radius": Vector2(radius * 0.3, radius * 1.7), "rise": Vector2(0.1, 0.5), "alpha": 0.6,
			"puff": Vector2(radius * 0.8, radius * 1.5), "tint": tint}, 1)
	return root


## Hết hơi: tia tụt dần xuống miệng hố, hạt thưa đi
static func stop_column(root: Node3D) -> void:
	if root.has_meta(&"stopping"):
		return
	root.set_meta(&"stopping", true)
	var tw := root.create_tween().set_parallel(true)
	tw.tween_method(func(v: float) -> void: push(root, "grow", v), 1.0, 0.0, 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_method(func(v: float) -> void: push(root, "gate", v), 1.0, 0.0, 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(root.queue_free)
