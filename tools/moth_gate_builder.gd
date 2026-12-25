class_name MothGateBuilder
extends RefCounted

## Dựng mesh cho cổng sân Bướm đêm (MothGate): trụ rễ cổ thụ xoắn (vỏ cây sơn tay như mọi cây trong map) + 3 kiểu dây gai có nụ mắt.
## Chạy `tools/build_moth_gate.gd` (headless được) → assets/models/forest_night/moth_gate/*.res. Sửa hình ở đây rồi chạy lại.
##   pillar.res  bề mặt 0 vỏ cây · 1 đá / rêu (màu đỉnh). Đứng ở gốc, ngọn uốn về +X (trụ bên kia thì xoay 180°)
##   vine_a/b/c  bề mặt 0 dây gai (màu đỉnh) · 1 nụ mắt phát sáng. Vòm dọc trục X, chân chạm đất

const OUT := "res://assets/models/forest_night/moth_gate/"
## Màu đỉnh > 1 không lưu được → ảnh vỏ cây vốn tối nên MothGate.bark_material() nhân sáng thêm
const BARK_LOW := Color(0.55, 0.6, 0.5)
const BARK_HIGH := Color(1.0, 0.92, 0.88)
const THORN_LOW := Color(0.12, 0.07, 0.17)
const THORN_HIGH := Color(0.42, 0.24, 0.6)
const THORN_TIP := Color(0.78, 0.6, 0.95)

var rng := RandomNumberGenerator.new()


func build() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	_save(_pillar(), "pillar")
	for v: Array in [["vine_a", 11, 3.4, 2.7], ["vine_b", 12, 2.8, 3.3], ["vine_c", 17, 3.8, 2.1]]:
		_save(_vine(v[1], v[2], v[3]), v[0])
	_save(_knot(), "knot")
	_save(_lintel(), "lintel")
	_save(_root_spike(), "root_spike")


func _save(m: ArrayMesh, n: String) -> void:
	var err := ResourceSaver.save(m, OUT + n + ".res", ResourceSaver.FLAG_COMPRESS)
	var tris := 0
	for i in m.get_surface_count():
		var ix := m.surface_get_array_index_len(i)
		tris += (ix if ix > 0 else m.surface_get_array_len(i)) / 3
	print("%s: %d tam giác (%s)" % [n, tris, error_string(err)])


## Nội suy Catmull-Rom qua các điểm
static func _curve(p: Array, n: int) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in n + 1:
		var t := float(i) / n * (p.size() - 1)
		var k := mini(int(t), p.size() - 2)
		var a: Vector3 = p[maxi(k - 1, 0)]
		var d: Vector3 = p[mini(k + 2, p.size() - 1)]
		out.append((p[k] as Vector3).cubic_interpolate(p[k + 1], a, d, t - k))
	return out


## Ống theo đường `c`, bán kính `rad(u)`, `lobes` múi vặn xoắn `twist` vòng, màu `col(u, gờ 0..1)`
func _tube(st: SurfaceTool, c: PackedVector3Array, rad: Callable, sides: int, lobes: int, depth: float, twist: float, col: Callable) -> void:
	var up := Vector3(0.13, 0.2, 0.97).normalized()
	var rings: Array = []
	var cols: Array = []
	for i in c.size():
		var u := float(i) / (c.size() - 1)
		var t := (c[mini(i + 1, c.size() - 1)] - c[maxi(i - 1, 0)]).normalized()
		var x := up.cross(t).normalized()
		var y := t.cross(x)
		up = (up - t * up.dot(t)).normalized()
		var r: float = rad.call(u)
		var ring := PackedVector3Array()
		var cc := PackedColorArray()
		for s in sides + 1:
			var a := TAU * s / sides
			var w := cos((a + twist * TAU * u) * lobes) * 0.5 + 0.5 if lobes > 0 else 1.0
			var q := r * (1.0 - depth + depth * 2.0 * w)
			ring.append(c[i] + (x * cos(a) + y * sin(a)) * q)
			cc.append(col.call(u, w))
		rings.append(ring)
		cols.append(cc)
	for i in c.size() - 1:
		for s in sides:
			for k: Array in [[i, s], [i + 1, s], [i + 1, s + 1], [i, s], [i + 1, s + 1], [i, s + 1]]:
				st.set_smooth_group(0)
				st.set_color(cols[k[0]][k[1]])
				st.add_vertex(rings[k[0]][k[1]])


func _cone(st: SurfaceTool, base: Vector3, tip: Vector3, r: float, c0: Color, c1: Color) -> void:
	var t := (tip - base).normalized()
	var x := t.cross(Vector3(0.31, 0.83, 0.46)).normalized()
	var y := t.cross(x)
	for s in 4:
		var a := TAU * s / 4.0
		var b := TAU * (s + 1) / 4.0
		st.set_smooth_group(-1)
		st.set_color(c0)
		st.add_vertex(base + (x * cos(b) + y * sin(b)) * r)
		st.set_color(c0)
		st.add_vertex(base + (x * cos(a) + y * sin(a)) * r)
		st.set_color(c1)
		st.add_vertex(tip)


## Khối méo tròn (đá, nụ): cầu ít cạnh, bóp theo `size`, gồ ghề `rough`
func _blob(st: SurfaceTool, at: Vector3, size: Vector3, rough: float, basis: Basis, col: Callable, smooth := true, seg := 8, rows := 5) -> void:
	var pts := {}
	for j in rows + 1:
		for i in seg:
			var v := PI * j / rows
			var a := TAU * i / seg
			var d := Vector3(sin(v) * cos(a), cos(v), sin(v) * sin(a))
			pts[j * 100 + i] = [at + basis * (d * size * (1.0 + (rng.randf_range(-rough, rough) if j > 0 and j < rows else 0.0))), d]
	for j in rows:
		for i in seg:
			var q := [j * 100 + i, j * 100 + (i + 1) % seg, (j + 1) * 100 + (i + 1) % seg, (j + 1) * 100 + i]
			for k: int in [0, 2, 1, 0, 3, 2]:
				st.set_smooth_group(0 if smooth else -1)
				st.set_color(col.call(pts[q[k]][1]))
				st.add_vertex(pts[q[k]][0])


func _st() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


func _commit(sts: Array) -> ArrayMesh:
	var m := ArrayMesh.new()
	for st: SurfaceTool in sts:
		st.generate_normals()
		st.index()
		m = st.commit(m)
	return m


func _pillar() -> ArrayMesh:
	rng.seed = 41
	var bark := _st()
	var rock := _st()
	var bc := func(u: float, w: float) -> Color:
		return BARK_LOW.lerp(BARK_HIGH, clampf(0.15 + u * 0.75, 0.0, 1.0)) * lerpf(0.5, 1.1, w)
	# thân chính + một sợi quấn quanh, ngọn uốn vào giữa lối
	var body := _curve([Vector3(-0.1, -0.4, 0), Vector3(-0.15, 0.9, 0.08), Vector3(-0.3, 2.1, -0.06), Vector3(-0.05, 3.3, 0.05), Vector3(0.75, 4.05, 0.0), Vector3(1.55, 3.95, 0.05), Vector3(1.85, 3.45, 0.05)], 26)
	_tube(bark, body, func(u: float) -> float: return lerpf(0.62, 0.1, pow(u, 0.85)) + 0.28 * exp(-u * 11.0), 14, 5, 0.13, 0.55, bc)
	var wrap: Array = []
	for i in 9:
		var u := i / 8.0
		var p := body[int(u * 19)]
		var a := u * TAU * 1.35 + 0.6
		var r := lerpf(0.78, 0.3, u)
		wrap.append(p + Vector3(cos(a) * r, 0, sin(a) * r))
	_tube(bark, _curve(wrap, 28), func(u: float) -> float: return lerpf(0.24, 0.06, u), 8, 3, 0.12, 1.2, bc)
	# cành ngắn phía ngoài
	_tube(bark, _curve([Vector3(-0.25, 2.3, 0), Vector3(-0.85, 2.95, 0.1), Vector3(-1.1, 3.7, -0.1), Vector3(-0.8, 4.2, -0.1)], 10), func(u: float) -> float: return lerpf(0.26, 0.05, u), 8, 3, 0.12, 0.5, bc)
	# rễ bạnh
	for i in 6:
		var a := TAU * i / 6.0 + rng.randf_range(-0.25, 0.25)
		var d := Vector3(cos(a), 0, sin(a))
		var n := Vector3(-d.z, 0, d.x) * rng.randf_range(-0.35, 0.35)
		var l := rng.randf_range(1.3, 1.9) * (0.75 if d.x > 0.4 else 1.0)
		_tube(bark, _curve([d * 0.2 + Vector3(0, 0.95, 0), d * 0.62 + Vector3(0, 0.42, 0), d * l * 0.7 + n + Vector3(0, 0.16, 0), d * l + n * 1.6 + Vector3(0, -0.12, 0)], 10),
			func(u: float) -> float: return lerpf(0.3, 0.07, u), 8, 3, 0.12, 0.4, func(u: float, w: float) -> Color: return bc.call((1.0 - u) * 0.25, w))
	# đá + rêu quanh chân
	for q: Array in [[Vector3(-1.05, 0.12, 0.75), 0.55], [Vector3(-0.95, 0.1, -0.8), 0.62], [Vector3(0.35, 0.05, 1.05), 0.36], [Vector3(-1.7, 0.05, 0.05), 0.42]]:
		_blob(rock, q[0], Vector3(q[1], q[1] * 0.72, q[1] * 0.85), 0.16, Basis(Vector3.UP, rng.randf() * TAU), func(d: Vector3) -> Color:
			return Color(0.34, 0.36, 0.42).lerp(Color(0.27, 0.4, 0.27), smoothstep(0.35, 0.9, d.y)) * lerpf(0.6, 1.05, d.y * 0.5 + 0.5), false, 7, 4)
	return _commit([bark, rock])


## Khóa của Cổng gai cổ (AncientGate): búi dây gai cuộn quanh một lõi tím. Bề mặt 0 dây gai · 1 lõi phát sáng (không phải mắt)
func _knot() -> ArrayMesh:
	rng.seed = 97
	var st := _st()
	var core := _st()
	for k in 7:
		var b := Basis.from_euler(Vector3(rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU))
		var rr := rng.randf_range(0.82, 1.08)
		var p: Array = []
		for i in 11:
			var a := TAU * i / 10.0 * 0.92
			p.append(b * Vector3(cos(a) * rr, rng.randf_range(-0.16, 0.16), sin(a) * rr) * Vector3(1.12, 1.0, 0.85))
		var c := _curve(p, 26)
		var r := rng.randf_range(0.12, 0.2)
		_tube(st, c, func(u: float) -> float: return r * (0.55 + 0.6 * sin(u * PI)), 7, 3, 0.14, 1.4, func(u: float, w: float) -> Color:
			return THORN_LOW.lerp(THORN_HIGH, sin(u * PI) * 0.7 + 0.2) * lerpf(0.55, 1.2, w))
		for i in range(2, 25, 2):
			if rng.randf() < 0.2:
				continue
			var t := (c[i + 1] - c[i - 1]).normalized()
			var o := (c[i].normalized() + Vector3(rng.randf_range(-0.5, 0.5), rng.randf_range(-0.5, 0.5), rng.randf_range(-0.5, 0.5))).normalized()
			_cone(st, c[i] + o * r * 0.7, c[i] + o * (r + rng.randf_range(0.28, 0.55)) + t * 0.1, 0.09, THORN_HIGH * 0.8, THORN_TIP)
	_blob(core, Vector3.ZERO, Vector3(0.72, 0.66, 0.6), 0.12, Basis(), func(d: Vector3) -> Color:
		return Color(0.42, 0.12, 0.75).lerp(Color(0.8, 0.45, 1.0), smoothstep(-0.2, 0.9, d.y)), true, 12, 8)
	return _commit([st, core])


## Cụm rễ gai đâm lên (ThornLash): 4 sợi xoắn vót nhọn chĩa lên, cao ~2 m, chân dưới mặt đất
func _root_spike() -> ArrayMesh:
	rng.seed = 71
	var st := _st()
	for k in 4:
		var a := TAU * k / 4.0 + rng.randf_range(-0.3, 0.3)
		var d := Vector3(cos(a), 0, sin(a))
		var h: float = [2.1, 1.55, 1.75, 1.2][k]
		var lean := rng.randf_range(0.25, 0.6)
		var c := _curve([d * 0.1 - Vector3(0, 0.6, 0), d * 0.22 + Vector3(0, h * 0.35, 0), d * lean * 0.7 + Vector3(0, h * 0.72, 0), d * lean + Vector3(0, h, 0)], 12)
		_tube(st, c, func(u: float) -> float: return lerpf(0.2, 0.015, pow(u, 1.2)), 7, 3, 0.16, 1.3, func(u: float, w: float) -> Color:
			return THORN_LOW.lerp(THORN_TIP, u * u) * lerpf(0.6, 1.2, w))
		for i in [4, 6, 8]:
			var o := Vector3(rng.randf_range(-1, 1), 0.3, rng.randf_range(-1, 1)).normalized()
			_cone(st, c[i] + o * 0.05, c[i] + o * rng.randf_range(0.28, 0.42), 0.06, THORN_HIGH, THORN_TIP)
	return _commit([st])


## Xà rễ vắt ngang hai trụ của Cổng gai cổ, dựng cho bề rộng 13 m (trụ phóng 1,45): hai sợi bện, võng nhẹ, rêu rủ
func _lintel() -> ArrayMesh:
	rng.seed = 53
	var bark := _st()
	var bc := func(u: float, w: float) -> Color:
		return BARK_LOW.lerp(BARK_HIGH, 0.35 + 0.3 * sin(u * PI)) * lerpf(0.5, 1.1, w)
	for k in 2:
		var p: Array = []
		for i in 13:
			var u := i / 12.0
			var a := u * TAU * 1.6 + PI * k
			p.append(Vector3(lerpf(-6.6, 6.6, u), 5.35 + 0.75 * sin(u * PI) + 0.3 * sin(a), 0.3 * cos(a)))
		var big := 0.42 if k == 0 else 0.28
		_tube(bark, _curve(p, 48), func(u: float) -> float: return big * (1.25 - 0.4 * sin(u * PI)), 9, 4, 0.13, 2.5, bc)
	for i in 7:
		var u := (i + 0.7) / 7.6
		var at := Vector3(lerpf(-6.0, 6.0, u), 5.3 + 0.7 * sin(u * PI), 0.25)
		var l := rng.randf_range(0.7, 1.5)
		_tube(bark, _curve([at, at + Vector3(0.12, -l * 0.5, 0.15), at + Vector3(-0.1, -l, 0.05)], 7), func(q: float) -> float: return lerpf(0.11, 0.02, q), 6, 0, 0.0, 0.0, bc)
	return _commit([bark])


func _vine(sd: int, span: float, high: float) -> ArrayMesh:
	rng.seed = sd
	var st := _st()
	var eye := _st()
	var vc := func(u: float, w: float) -> Color:
		return THORN_LOW.lerp(THORN_HIGH, sin(u * PI) * 0.8 + 0.1) * lerpf(0.55, 1.15, w)
	for k in 3:
		var h: float = high * [1.0, 0.72, 0.5][k]
		var s: float = span * [1.0, 0.8, 1.12][k] * 0.5
		var z: float = [0.0, 0.42, -0.4][k]
		var ox := rng.randf_range(-0.3, 0.3)
		var c := _curve([Vector3(-s + ox, -0.35, z * 1.6), Vector3(-s * 0.78 + ox, h * 0.62, z + rng.randf_range(-0.25, 0.25)), Vector3(ox + rng.randf_range(-0.3, 0.3), h, -z * 0.6),
			Vector3(s * 0.75 + ox, h * 0.6, z + rng.randf_range(-0.25, 0.25)), Vector3(s + ox, -0.35, -z)], 24)
		var r: float = [0.2, 0.15, 0.13][k]
		_tube(st, c, func(u: float) -> float: return r * (1.25 - 0.45 * sin(u * PI)), 8, 3, 0.14, 1.6, vc)
		for i in range(2, 23):
			if rng.randf() < 0.28:
				continue
			var t := (c[i + 1] - c[i - 1]).normalized()
			var out := Vector3(rng.randf_range(-0.4, 0.4), rng.randf_range(0.1, 1.0), rng.randf_range(-1.0, 1.0))
			out = (out - t * out.dot(t)).normalized()
			_cone(st, c[i] + out * r * 0.7, c[i] + out * (r + rng.randf_range(0.24, 0.5)) + t * 0.12, 0.085, THORN_HIGH * 0.8, THORN_TIP)
		# nụ mắt: vỏ kén tối ôm một mắt sáng, quay lên phía camera (nam + lên)
		if k < 2:
			var at := c[[13, 7][k]] + Vector3(0, 0.1, 0.12)
			var b := Basis(Vector3.RIGHT, 0.75)
			var e: float = [0.4, 0.27][k]
			_blob(st, at, Vector3(e * 1.05, e * 0.8, e * 0.95), 0.05, b, func(d: Vector3) -> Color: return THORN_LOW.lerp(THORN_HIGH, 0.4 + 0.5 * d.y))
			_blob(eye, at + b * Vector3(0, e * 0.42, 0), Vector3(e * 0.78, e * 0.5, e * 0.5), 0.0, b, func(d: Vector3) -> Color:
				var pup := smoothstep(0.86, 0.95, d.y)
				return Color(0.66, 0.3, 1.0).lerp(Color.WHITE, pup) if d.y > 0.2 else Color(0.35, 0.1, 0.6), true, 12, 7)
	return _commit([st, eye])
