extends Node3D

## Gom mảnh hiệu ứng đòn đánh (tia lửa, vệt sáng, giọt máu, vòng sáng, vệt máu trên đất…) của MỌI đòn vào vài MultiMesh
## dùng chung – mỗi loại hình 1 lần vẽ (12/2026). Trước đây mỗi mảnh là 1 MeshInstance3D + 1 vật liệu riêng: một trận
## 4 quái có lúc 200–400 lần vẽ và ~100 node tạo mới mỗi giây – nguồn tụt FPS chính lúc đánh trên điện thoại.
##
## Dùng: `const FxBatch := preload(".../fx_batch.gd")`, `var fx := FxBatch.of(self)`; `var s := fx.take(FxBatch.BOX_ADD)` xin một ô (−1 = hết chỗ, các hàm khác tự bỏ qua);
## mỗi khung `fx.put(kind, s, transform_toàn_cục, màu)`; xong thì `fx.drop(kind, s)`. Mảnh văng đơn giản: `fx.burst(...)`.
## `fx.flash(...)`: một hình to dần rồi tắt. Hình đơn vị: hộp cạnh 1 · cầu bán kính 1 · vòng bán kính 0,40–0,47 · đĩa / gai nằm trên mặt XZ, rộng 1, dài 1
## · nón đáy bán kính 1 ở gốc, cao 1 theo +Y.

enum { BOX_ADD, BOX_MIX, SPHERE_ADD, SPHERE_MIX, RING_ADD, DISC, SPIKE, CONE_ADD, COUNT }

const GROUP := &"fx_batch"
const CAPACITY := [320, 256, 96, 256, 96, 160, 320, 64]
const ZERO := Transform3D(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO)

var _mm: Array[MultiMesh] = []
var _mi: Array[MultiMeshInstance3D] = []
var _used: Array[PackedByteArray] = []
var _bits: Array = []       # mảnh văng đơn giản: [ô, điểm gốc, hướng × quãng, tuổi]
var _bits_col := {}         # ô → màu
var _flashes: Array = []    # hình lóe rồi tắt: [loại, ô, transform đầu, transform cuối, màu, thời gian, tuổi]


## Bộ gộp của màn đang chạy (CombatFeelVfx của Foxy tạo sẵn lúc vào màn; màn không có Foxy thì tạo khi cần)
static func of(n: Node) -> Node3D:
	var tree := n.get_tree()
	var b := tree.get_first_node_in_group(GROUP) as Node3D
	if b != null:
		return b
	b = new()
	b.name = "FxBatch"
	var host: Node = tree.current_scene if tree.current_scene != null else tree.root
	host.add_child(b)
	return b


## Đèn điểm đang tắt (điện thoại mức Thấp + Vừa – SettingsManager.point_lights_off) → khỏi tạo đèn chớp. Tìm autoload qua cây
## vì test chạy bằng `--script` biên dịch trước khi có autoload.
static func lights_off(n: Node) -> bool:
	var sm := n.get_tree().root.get_node_or_null(^"SettingsManager")
	return sm != null and bool(sm.call(&"point_lights_off"))


func _init() -> void:
	add_to_group(GROUP)
	top_level = true
	for k in COUNT:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = _unit_mesh(k)
		mm.instance_count = CAPACITY[k]
		mm.visible_instance_count = 0
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = _material(k)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.custom_aabb = AABB(Vector3(-40, -20, -40), Vector3(80, 40, 80))
		mi.visible = false
		mi.add_to_group("no_highlight")
		mi.add_to_group("xray_ignore")
		add_child(mi)
		var u := PackedByteArray()
		u.resize(CAPACITY[k])
		_mm.append(mm)
		_mi.append(mi)
		_used.append(u)


static func _material(k: int) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	if k in [BOX_ADD, SPHERE_ADD, RING_ADD, CONE_ADD]:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	if k in [BOX_ADD, RING_ADD, DISC, SPIKE, CONE_ADD]:
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if k in [DISC, SPIKE]:
		m.render_priority = 1
	return m


static func _unit_mesh(k: int) -> Mesh:
	match k:
		SPHERE_ADD, SPHERE_MIX:
			var s := SphereMesh.new()
			s.radius = 1.0
			s.height = 2.0
			s.radial_segments = 8
			s.rings = 4
			return s
		RING_ADD:
			var t := TorusMesh.new()
			t.inner_radius = 0.40
			t.outer_radius = 0.47
			t.rings = 32
			t.ring_segments = 4
			return t
		DISC:
			return _flat_mesh(false)
		SPIKE:
			return _flat_mesh(true)
		CONE_ADD:
			return _cone_mesh()
	var b := BoxMesh.new()
	b.size = Vector3.ONE
	return b


static func _cone_mesh() -> ArrayMesh:
	var v := PackedVector3Array()
	for i in 8:
		var a0 := TAU * i / 8.0
		var a1 := TAU * (i + 1) / 8.0
		v.append_array([Vector3(cos(a0), 0, sin(a0)), Vector3.UP, Vector3(cos(a1), 0, sin(a1))])
	return _mesh_of(v)


## Hình phẳng trên mặt XZ. spike: "gai máu" dài 1 theo +Z, rộng 1 – đầu tròn ở gốc, thon nhọn dần tới mũi; không thì đĩa Ø 1
static func _flat_mesh(spike: bool) -> ArrayMesh:
	var v := PackedVector3Array()
	if not spike:
		for i in 12:
			var a0 := TAU * i / 12.0
			var a1 := TAU * (i + 1) / 12.0
			v.append_array([Vector3.ZERO, Vector3(cos(a0), 0, sin(a0)) * 0.5, Vector3(cos(a1), 0, sin(a1)) * 0.5])
	else:
		for i in 8:
			var a0 := PI + PI * i / 8.0
			var a1 := PI + PI * (i + 1) / 8.0
			v.append_array([Vector3.ZERO, Vector3(cos(a1) * 0.5, 0, sin(a1) * 0.25), Vector3(cos(a0) * 0.5, 0, sin(a0) * 0.25)])
		for i in 8:
			var s0 := i / 8.0
			var s1 := (i + 1) / 8.0
			var w0 := 0.5 * pow(1.0 - s0, 1.7)
			var w1 := 0.5 * pow(1.0 - s1, 1.7)
			v.append_array([Vector3(-w0, 0, s0), Vector3(w0, 0, s0), Vector3(w1, 0, s1),
				Vector3(-w0, 0, s0), Vector3(w1, 0, s1), Vector3(-w1, 0, s1)])
	return _mesh_of(v)


static func _mesh_of(v: PackedVector3Array) -> ArrayMesh:
	var n := PackedVector3Array()
	n.resize(v.size())
	n.fill(Vector3.UP)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


## Xin một ô (ẩn cho tới lần `put` đầu). Ô nhỏ nhất còn trống → các ô xin liền nhau giữ đúng thứ tự vẽ.
func take(kind: int) -> int:
	var i := _used[kind].find(0)
	if i < 0:
		return -1
	_used[kind][i] = 1
	_mm[kind].set_instance_transform(i, ZERO)
	_mm[kind].set_instance_color(i, Color(0, 0, 0, 0))
	_resize(kind)
	return i


func put(kind: int, slot: int, xf: Transform3D, col: Color) -> void:
	if slot < 0:
		return
	_mm[kind].set_instance_transform(slot, xf)
	_mm[kind].set_instance_color(slot, col)


## Chỉ đổi màu (mảnh đứng yên đang mờ dần)
func tint(kind: int, slot: int, col: Color) -> void:
	if slot >= 0:
		_mm[kind].set_instance_color(slot, col)


func hide_slot(kind: int, slot: int) -> void:
	if slot >= 0:
		_mm[kind].set_instance_transform(slot, ZERO)


func drop(kind: int, slot: int) -> void:
	if slot < 0 or _used[kind][slot] == 0:
		return
	_mm[kind].set_instance_transform(slot, ZERO)
	_used[kind][slot] = 0
	_resize(kind)


func live_count(kind: int) -> int:
	return _used[kind].count(1)


func _resize(kind: int) -> void:
	var n := _used[kind].rfind(1) + 1
	if _mm[kind].visible_instance_count == n:
		return
	_mm[kind].visible_instance_count = n
	var mi := _mi[kind]
	if not mi.visible and n > 0:   # bắt đầu có mảnh: đặt khung bao quanh chỗ người chơi nhìn (thứ tự vẽ trong suốt + cắt hình)
		var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
		if cam != null:
			var c := cam.global_position - cam.global_basis.z * 14.0
			mi.custom_aabb = AABB(c - Vector3(40, 20, 40), Vector3(80, 40, 80))
	mi.visible = n > 0


## Mảnh vụn vuông văng ra rồi co lại (thay `count` MeshInstance3D + tween của ForestEnemy._burst)
func burst(origin: Vector3, color: Color, count: int, size := 0.12) -> void:
	for i in count:
		var s := take(BOX_MIX)
		if s < 0:
			return
		var dir := Vector3(randf_range(-1, 1), randf_range(0.3, 1.2), randf_range(-1, 1)).normalized()
		_bits.append([s, origin, dir * randf_range(0.6, 1.2), 0.0, size])
		_bits_col[s] = color
		put(BOX_MIX, s, Transform3D(Basis.from_scale(Vector3.ONE * size), origin), color)
	set_process(true)


## Một hình đổi dần từ `from` sang `to` (transform toàn cục), mờ hẳn sau `secs` giây – chớp nòng súng, tia va chạm, cột sáng…
func flash(kind: int, from: Transform3D, to: Transform3D, color: Color, secs: float) -> void:
	var s := take(kind)
	if s < 0:
		return
	put(kind, s, from, color)
	_flashes.append([kind, s, from, to, color, maxf(secs, 0.01), 0.0])
	set_process(true)


func _process(delta: float) -> void:
	for i in range(_flashes.size() - 1, -1, -1):
		var f: Array = _flashes[i]
		f[6] += delta
		var t: float = f[6] / f[5]
		if t >= 1.0:
			drop(f[0], f[1])
			_flashes.remove_at(i)
			continue
		var a: Transform3D = f[2]
		var b: Transform3D = f[3]
		var xf := Transform3D(a.basis.x.lerp(b.basis.x, t), a.basis.y.lerp(b.basis.y, t), a.basis.z.lerp(b.basis.z, t), a.origin.lerp(b.origin, t))
		var c: Color = f[4]
		put(f[0], f[1], xf, Color(c, c.a * (1.0 - t)))
	for i in range(_bits.size() - 1, -1, -1):
		var b: Array = _bits[i]
		b[3] += delta
		var t: float = b[3]
		if t >= 0.35:
			drop(BOX_MIX, b[0])
			_bits_col.erase(b[0])
			_bits.remove_at(i)
			continue
		var sc := float(b[4]) * (1.0 - clampf((t - 0.05) / 0.3, 0.0, 1.0))
		put(BOX_MIX, b[0], Transform3D(Basis.from_scale(Vector3.ONE * sc), (b[1] as Vector3) + (b[2] as Vector3) * minf(t / 0.3, 1.0)),
			_bits_col[b[0]])
	if _bits.is_empty() and _flashes.is_empty():
		set_process(false)
