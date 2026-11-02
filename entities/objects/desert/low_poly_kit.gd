class_name LowPolyKit
extends RefCounted

## Bộ hàm dựng mesh low-poly bằng SurfaceTool (vertex color + flat shading) dùng chung cho
## các vật thể sa mạc dựng bằng code lúc chạy / trong editor (cầu treo cũ, TNT, đống đá, mõm đá).
## Cùng phong cách với `tools/desert_asset_builder.gd` (shader `desert_foliage.gdshader`, bảng màu đá).

const FOLIAGE_SHADER := "res://assets/shaders/desert_foliage.gdshader"

# Bảng màu gỗ / dây thừng giống cầu treo sa mạc (`suspension_bridge.tscn`)
const C_WOOD := Color(0.52, 0.33, 0.17)
const C_WOOD_DARK := Color(0.38, 0.23, 0.11)
const C_WOOD_GREY := Color(0.55, 0.49, 0.40)   # gỗ phơi nắng lâu ngày, bạc màu
const C_ROPE := Color(0.78, 0.65, 0.40)

# Bảng màu đá sa thạch (giống DesertAssetBuilder)
const C_ROCK_HIGH := Color(0.85, 0.68, 0.42)
const C_ROCK_MAIN := Color(0.76, 0.56, 0.30)
const C_ROCK_MID := Color(0.62, 0.43, 0.20)
const C_ROCK_DARK := Color(0.45, 0.30, 0.13)
const C_ROCK_DEEP := Color(0.32, 0.21, 0.10)
const C_SAND := Color(0.87, 0.75, 0.56)

static var _shared_mat: ShaderMaterial


## Material dùng chung (cel-shading, không đung đưa theo gió).
static func material() -> ShaderMaterial:
	if _shared_mat == null:
		_shared_mat = make_material()
	return _shared_mat


## Tạo material riêng (khi cần tween `tint`, ví dụ TNT nhấp nháy).
static func make_material(tint_variation := 0.06) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(FOLIAGE_SHADER)
	m.set_shader_parameter("wind_sway", 0.0)
	m.set_shader_parameter("tint_variation", tint_variation)
	return m


static func begin() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


static func commit(st: SurfaceTool, mat: Material = null) -> ArrayMesh:
	st.generate_normals()
	var m := st.commit()
	if m.get_surface_count() > 0:
		m.surface_set_material(0, mat if mat != null else material())
	return m


static func tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
	st.set_color(col)
	st.add_vertex(a)
	st.set_color(col)
	st.add_vertex(b)
	st.set_color(col)
	st.add_vertex(c)


static func quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	tri(st, a, b, c, col)
	tri(st, a, c, d, col)


## Hộp xoay theo Transform3D (basis không cần trực chuẩn – dùng để vát / nghiêng).
static func box(st: SurfaceTool, xf: Transform3D, size: Vector3, col_side: Color, col_top: Color) -> void:
	var h := size * 0.5
	var p := func(x: float, y: float, z: float) -> Vector3: return xf * Vector3(x * h.x, y * h.y, z * h.z)
	var b0: Vector3 = p.call(-1, -1, -1)
	var b1: Vector3 = p.call(1, -1, -1)
	var b2: Vector3 = p.call(1, -1, 1)
	var b3: Vector3 = p.call(-1, -1, 1)
	var t0: Vector3 = p.call(-1, 1, -1)
	var t1: Vector3 = p.call(1, 1, -1)
	var t2: Vector3 = p.call(1, 1, 1)
	var t3: Vector3 = p.call(-1, 1, 1)
	quad(st, b0, t0, t1, b1, col_side.darkened(0.12))
	quad(st, b1, t1, t2, b2, col_side)
	quad(st, b2, t2, t3, b3, col_side.lightened(0.05))
	quad(st, b3, t3, t0, b0, col_side.darkened(0.08))
	quad(st, t0, t3, t2, t1, col_top)
	quad(st, b0, b1, b2, b3, col_side.darkened(0.22))


## Hộp nối 2 điểm (thanh gỗ, dầm): trục dài theo p0 -> p1, `up_hint` quyết định mặt trên.
static func beam(st: SurfaceTool, p0: Vector3, p1: Vector3, thick: Vector2, col_side: Color, col_top: Color,
		up_hint := Vector3.UP, twist := 0.0) -> void:
	var axis := p1 - p0
	var length := axis.length()
	if length < 0.001:
		return
	var x := axis / length
	var hint := up_hint if absf(x.dot(up_hint.normalized())) < 0.95 else Vector3.FORWARD
	var z := x.cross(hint).normalized()
	var y := z.cross(x).normalized()
	var b := Basis(x, y, z)
	if absf(twist) > 0.0001:
		b = b * Basis(Vector3.RIGHT, twist)
	box(st, Transform3D(b, (p0 + p1) * 0.5), Vector3(length, thick.x, thick.y), col_side, col_top)


## Ống trụ (cột gỗ, dây thừng). caps = có đậy 2 đầu.
static func cylinder(st: SurfaceTool, p0: Vector3, p1: Vector3, r0: float, r1: float, seg: int, col: Color,
		caps := false) -> void:
	var axis := (p1 - p0)
	if axis.length() < 0.0001:
		return
	axis = axis.normalized()
	var up := Vector3.UP if absf(axis.dot(Vector3.UP)) < 0.92 else Vector3.RIGHT
	var side := axis.cross(up).normalized()
	var fwd := side.cross(axis).normalized()
	for i in seg:
		var a0 := TAU * float(i) / float(seg)
		var a1 := TAU * float(i + 1) / float(seg)
		var d0 := side * cos(a0) + fwd * sin(a0)
		var d1 := side * cos(a1) + fwd * sin(a1)
		var c := col.darkened(0.10) if i % 2 == 1 else col
		quad(st, p0 + d0 * r0, p1 + d0 * r1, p1 + d1 * r1, p0 + d1 * r0, c)
		if caps:
			tri(st, p1, p1 + d1 * r1, p1 + d0 * r1, col.lightened(0.06))
			tri(st, p0, p0 + d0 * r0, p0 + d1 * r0, col.darkened(0.15))


## Chóp nhọn (dằm gỗ gãy, ngòi nổ).
static func spike(st: SurfaceTool, base: Vector3, tip: Vector3, r: float, seg: int, col: Color) -> void:
	var axis := (tip - base).normalized()
	var up := Vector3.UP if absf(axis.dot(Vector3.UP)) < 0.92 else Vector3.RIGHT
	var side := axis.cross(up).normalized()
	var fwd := side.cross(axis).normalized()
	for i in seg:
		var a0 := TAU * float(i) / float(seg)
		var a1 := TAU * float(i + 1) / float(seg)
		var b0 := base + (side * cos(a0) + fwd * sin(a0)) * r
		var b1 := base + (side * cos(a1) + fwd * sin(a1)) * r
		tri(st, b0, tip, b1, col.darkened(0.08) if i % 2 == 1 else col)


## Dây thừng đi qua chuỗi điểm.
static func rope(st: SurfaceTool, pts: PackedVector3Array, r: float, col: Color, seg := 5) -> void:
	for i in pts.size() - 1:
		cylinder(st, pts[i], pts[i + 1], r, r, seg, col)


## Đường dây võng giữa 2 điểm (dạng sin – gần giống dây xích), `sag` > 0 là võng xuống.
static func sag_points(a: Vector3, b: Vector3, sag: float, steps: int) -> PackedVector3Array:
	var pts := PackedVector3Array()
	for i in steps + 1:
		var t := float(i) / float(steps)
		pts.append(a.lerp(b, t) + Vector3.DOWN * sag * sin(PI * t))
	return pts


## Cầu đá xù xì: khối cầu low-poly có đỉnh lệch ngẫu nhiên (cùng seed -> cùng hình).
static func rock(st: SurfaceTool, center: Vector3, radii: Vector3, rng: RandomNumberGenerator, col: Color,
		jitter := 0.22, rings := 4, segs := 7, flat_bottom := true) -> void:
	var grid := []
	var yaw := rng.randf() * TAU
	for r in rings + 1:
		var row := []
		var v := PI * float(r) / float(rings)
		var ring_j := 1.0 + rng.randf_range(-jitter, jitter) * 0.5
		for s in segs:
			var u := TAU * float(s) / float(segs) + yaw
			var k := 1.0 + rng.randf_range(-jitter, jitter)
			if r == 0 or r == rings:
				k = 1.0
			var p := Vector3(sin(v) * cos(u) * radii.x * k * ring_j, cos(v) * radii.y, sin(v) * sin(u) * radii.z * k * ring_j)
			if flat_bottom and p.y < -radii.y * 0.55:
				p.y = -radii.y * 0.55
			row.append(center + p)
		grid.append(row)
	for r in rings:
		for s in segs:
			var s1 := (s + 1) % segs
			var shade := col.lightened(0.07) if r < rings / 2 else col.darkened(0.10)
			if (r + s) % 3 == 1:
				shade = shade.darkened(0.06)
			quad(st, grid[r][s], grid[r][s1], grid[r + 1][s1], grid[r + 1][s], shade)


## Lăng trụ đa giác không đều (một tầng đá): `top_pts` / `bot_pts` là vòng đỉnh (cùng số điểm).
static func prism(st: SurfaceTool, top_pts: PackedVector3Array, bot_pts: PackedVector3Array, col_side: Color,
		col_top: Color, cap_top := true) -> void:
	var n := top_pts.size()
	var c := Vector3.ZERO
	for p in top_pts:
		c += p
	c /= float(n)
	for i in n:
		var j := (i + 1) % n
		var shade := col_side if i % 2 == 0 else col_side.darkened(0.07)
		quad(st, bot_pts[i], top_pts[i], top_pts[j], bot_pts[j], shade)
		if cap_top:
			tri(st, c, top_pts[j], top_pts[i], col_top)
