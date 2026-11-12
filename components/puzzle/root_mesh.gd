class_name RootMesh
extends RefCounted

## Dựng hình rễ cây kiểu "bện thừng" (theo mẫu rễ vòm rêu phủ): nhiều sợi rễ xoắn quanh một đường giữa,
## chân rễ xòe ra thành ngón cắm xuống đất, rêu xanh trên mặt trên. Dùng cho RootKnot (rễ vòm) và RootNetwork (gân rễ).
## Màu đỉnh (COLOR) cho shader root_bark: r = sắc độ từng sợi (0..1), g = mức rêu (0..1).

const SHADER := "res://assets/shaders/root_bark.gdshader"


## Vật liệu rễ (mỗi lần gọi tạo mới – mỗi đoạn rễ khô riêng được)
static func material() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(SHADER)
	return m


## Bện `strands` sợi quanh đường `path` (điểm thế giới / cục bộ). `spread` = bán kính bó (m) theo tỉ lệ 0..1 dọc đường
## (Curve-like: mảng [đầu, giữa, cuối]), `r` = bán kính sợi. `s0` = quãng đường đã đi trước đoạn này (nối đoạn liền mạch).
static func braid(st: SurfaceTool, path: Array[Vector3], strands: int, spread: Vector3, r: Vector3, twist: float,
		s0: float, moss: float, sd: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var dense := _resample(path, 0.18)
	if dense.size() < 2:
		return
	var total := 0.0
	var dist: Array[float] = [0.0]
	for i in range(1, dense.size()):
		total += dense[i].distance_to(dense[i - 1])
		dist.append(total)
	for k in strands:
		var a0 := TAU * k / strands + rng.randf_range(-0.3, 0.3)
		var wob := rng.randf_range(0.0, TAU)
		var tint := rng.randf()
		var rk := rng.randf_range(0.8, 1.15)
		var pts: Array[Vector3] = []
		var radii: Array[float] = []
		for i in dense.size():
			var f := dist[i] / maxf(total, 0.001)
			var t := _tangent(dense, i)
			var side := t.cross(Vector3.UP)
			side = side.normalized() if side.length() > 0.01 else Vector3.RIGHT
			var up := side.cross(t).normalized()
			var s := s0 + dist[i]
			var a := a0 + s * twist + sin(s * 1.7 + wob) * 0.25
			var sp := _lerp3(spread, f) * (1.0 + sin(s * 2.3 + wob) * 0.12)
			pts.append(dense[i] + (side * cos(a) + up * sin(a)) * sp)
			radii.append(_lerp3(r, f) * rk)
		tube(st, pts, radii, 6, tint, moss)


## Ngón rễ: ống thon cong từ `from` theo hướng `dir`, uốn xuống đất (y_ground)
static func finger(st: SurfaceTool, from: Vector3, dir: Vector3, length: float, r0: float, y_ground: float, tint: float, moss: float) -> void:
	var d := dir
	d.y = 0.0
	d = d.normalized()
	var pts: Array[Vector3] = [
		from,
		from + d * length * 0.35 + Vector3(0, 0.05, 0),
		from + d * length * 0.7 + Vector3(0, -0.02, 0),
		Vector3(from.x, y_ground - 0.12, from.z) + d * length,
	]
	pts[2].y = maxf(pts[2].y, y_ground + 0.06)
	var radii: Array[float] = [r0, r0 * 0.75, r0 * 0.45, r0 * 0.15]
	tube(st, _smooth(pts, 4), _lerp_list(radii, 13), 5, tint, moss)


## Rễ treo: thả xuống từ `from`, đung đưa nhẹ, thon dần
static func tendril(st: SurfaceTool, from: Vector3, drop: float, out: Vector3, r0: float, tint: float) -> void:
	var pts: Array[Vector3] = [from, from + out * 0.25 + Vector3(0, -drop * 0.35, 0), from + out * 0.45 + Vector3(0, -drop * 0.75, 0),
		from + out * 0.4 + Vector3(0, -drop, 0)]
	var radii: Array[float] = [r0, r0 * 0.6, r0 * 0.35, r0 * 0.1]
	tube(st, _smooth(pts, 4), _lerp_list(radii, 13), 4, tint, 0.1)


## Ống qua các điểm với bán kính từng điểm; màu đỉnh r = tint, g = rêu (nhiều hơn ở mặt trên)
static func tube(st: SurfaceTool, pts: Array[Vector3], radii: Array[float], sides: int, tint: float, moss: float) -> void:
	var prev: Array = []
	var dist := 0.0
	for i in pts.size():
		var t := _tangent(pts, i)
		var ref := Vector3.UP if absf(t.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
		var x := t.cross(ref).normalized()
		var y := x.cross(t).normalized()
		if i > 0:
			dist += pts[i].distance_to(pts[i - 1])
		var r: float = radii[mini(i, radii.size() - 1)]
		var ring: Array = []
		for s in sides + 1:
			var a := TAU * s / sides
			var n := x * cos(a) + y * sin(a)
			var g := clampf(moss * (0.35 + n.y * 0.9), 0.0, 1.0)
			ring.append([pts[i] + n * r, Vector2(float(s) / sides, dist), Color(tint, g, 0.0)])
		if i > 0:
			for s in sides:
				_tri(st, prev[s], prev[s + 1], ring[s])
				_tri(st, prev[s + 1], ring[s + 1], ring[s])
		prev = ring


static func _tri(st: SurfaceTool, a: Array, b: Array, c: Array) -> void:
	for v: Array in [a, b, c]:
		st.set_color(v[2])
		st.set_uv(v[1])
		st.add_vertex(v[0])


static func _tangent(p: Array[Vector3], i: int) -> Vector3:
	var t := p[mini(i + 1, p.size() - 1)] - p[maxi(i - 1, 0)]
	return t.normalized() if t.length() > 0.0001 else Vector3.FORWARD


static func _lerp3(v: Vector3, f: float) -> float:
	return lerpf(v.x, v.y, f * 2.0) if f < 0.5 else lerpf(v.y, v.z, f * 2.0 - 1.0)


## Nội suy Catmull-Rom qua các điểm, `steps` điểm mỗi đoạn
static func _smooth(pts: Array[Vector3], steps: int) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for i in pts.size() - 1:
		var p0 := pts[maxi(i - 1, 0)]
		var p3 := pts[mini(i + 2, pts.size() - 1)]
		for k in steps:
			out.append(pts[i].cubic_interpolate(pts[i + 1], p0, p3, float(k) / steps))
	out.append(pts[-1])
	return out


static func _lerp_list(v: Array[float], n: int) -> Array[float]:
	var out: Array[float] = []
	for i in n:
		var f := float(i) / (n - 1) * (v.size() - 1)
		var a := floori(f)
		out.append(lerpf(v[a], v[mini(a + 1, v.size() - 1)], f - a))
	return out


## Làm mượt (Catmull-Rom) rồi lấy mẫu đều mỗi `step` mét
static func _resample(path: Array[Vector3], step: float) -> Array[Vector3]:
	var sm := _smooth(path, 6)
	var out: Array[Vector3] = [sm[0]]
	var acc := 0.0
	for i in range(1, sm.size()):
		var d := sm[i].distance_to(sm[i - 1])
		acc += d
		if acc >= step or i == sm.size() - 1:
			out.append(sm[i])
			acc = 0.0
	return out


# ---------------------------------------------------------------------
# Rễ vòm (củ rễ): 2 chân xòe ngón, thân bện cong thành vòm, vài rễ treo
# ---------------------------------------------------------------------

static func arch_mesh(sd: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd * 7919 + 11
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lean := rng.randf_range(-0.25, 0.25)
	var path: Array[Vector3] = [
		Vector3(-1.45, -0.1, 0.15), Vector3(-1.25, 0.9, 0.05), Vector3(-0.75, 1.85, -0.05 + lean),
		Vector3(0.1, 2.25, lean), Vector3(0.95, 1.8, 0.05 + lean * 0.5), Vector3(1.35, 0.85, 0.1), Vector3(1.5, -0.1, 0.0),
	]
	# Thân bện: to ở 2 chân, thon ở đỉnh vòm
	braid(st, path, 7, Vector3(0.42, 0.2, 0.38), Vector3(0.15, 0.1, 0.14), 1.6, 0.0, 0.85, sd)
	# Chân rễ xòe ngón
	for foot in [path[0], path[-1]]:
		var n := 6 + rng.randi_range(0, 2)
		for i in n:
			var a := TAU * i / n + rng.randf_range(-0.35, 0.35)
			var dir := Vector3(cos(a), 0, sin(a))
			var from: Vector3 = foot + dir * rng.randf_range(0.2, 0.35) + Vector3(0, rng.randf_range(0.25, 0.6), 0)
			finger(st, from, dir, rng.randf_range(0.7, 1.4), rng.randf_range(0.09, 0.14), 0.0, rng.randf(), 0.6)
	# Rễ treo dưới vòm
	for i in 4:
		var f := rng.randf_range(0.3, 0.7)
		var idx := int(f * (path.size() - 1))
		var p := path[idx].lerp(path[mini(idx + 1, path.size() - 1)], fmod(f * (path.size() - 1), 1.0))
		var out := Vector3(rng.randf_range(-0.6, 0.6), 0, rng.randf_range(-0.6, 0.6))
		tendril(st, p + Vector3(0, -0.15, 0), rng.randf_range(0.7, 1.3), out, 0.05, rng.randf())
	# Vài nhánh con nhỏ vươn lên từ lưng vòm
	for i in 3:
		var p := path[2 + i % 3]
		var out := Vector3(rng.randf_range(-0.5, 0.5), 0, rng.randf_range(-0.7, 0.7))
		var pts: Array[Vector3] = [p, p + out * 0.4 + Vector3(0, 0.35, 0), p + out + Vector3(0, 0.45, 0)]
		var radii: Array[float] = [0.07, 0.04, 0.012]
		tube(st, _smooth(pts, 4), _lerp_list(radii, 9), 4, rng.randf(), 0.4)
	st.generate_normals()
	return st.commit()
