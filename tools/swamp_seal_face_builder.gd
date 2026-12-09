class_name SwampSealFaceBuilder
extends RefCounted

## Mặt tượng đá cổ dưới gốc Cây Tổ (④) – thay cổng giữ 3 Ấn. Khuôn mặt khắc nổi trên tấm đá dựa vào vách sau hốc gốc
## cây, nhìn về +z (về phía bãi đấu): mày nặng chau xuống, 2 hốc mắt + 1 hốc trán hình thoi (đúng hình Ấn), sống mũi,
## gò má, miệng vòm lớn sát đất = cửa hầm boss. Miệng bị hàm đá có răng (`Jaw`) ngậm kín + rễ Cây Tổ quấn ngang miệng
## (`MouthRoots`); rễ khác quấn qua đầu tượng (`Roots`). 3 viên Ấn đặt vào hốc (`Gem_1..3`, ẩn sẵn – trán, mắt trái,
## mắt phải). Lòng miệng tối dần (`MouthDark`). Gốc = chân giữa miệng ở mặt đất, mặt tượng trước gốc ~0,3 m.
## Đơn vị mét. Chạy tools/build_swamp_seal_face.gd (headless được) → `OUT`.

const OUT := "res://assets/models/swamp/props/seal_face.tscn"
const W := SwampShapes.SEAL_W               ## nửa bề ngang tấm đá
const H := SwampShapes.SEAL_H               ## cao tấm đá
const STEP := 0.14           ## lưới chạm khắc
const MOUTH_W := SwampShapes.SEAL_MOUTH_W        ## nửa bề ngang miệng
const MOUTH_Y0 := SwampShapes.SEAL_MOUTH_Y0       ## chân vòm miệng
const MOUTH_RISE := SwampShapes.SEAL_MOUTH_RISE     ## vòm miệng cao thêm
const MOUTH_DEPTH := 1.2     ## sâu lòng miệng (vào trong tấm đá)
const PLATE_BACK := -1.5     ## mặt sau tấm đá (cắm vào vách)
const EYE_Y := 2.95
const EYE_X := 1.05
const BROW_Y := 3.4
const SOCKETS := [Vector2(0, 3.95), Vector2(-EYE_X, EYE_Y), Vector2(EYE_X, EYE_Y)]
const SOCK_W := 0.36
const SOCK_H := 0.5
const FRAME := 1.3
const SEAL_COLOR := Color(0.55, 0.4, 0.9)
const SEAL_GLOW := SwampShapes.SEAL_GLOW

static var _rng := RandomNumberGenerator.new()


static func build() -> Error:
	_rng.seed = 7311
	var root := Node3D.new()
	root.name = "SealFace"
	var rock := load("res://assets/models/jungle/rock/rock_moss_material.tres") as Material
	_add(root, "Face", _face(), rock)
	var dm := StandardMaterial3D.new()
	dm.vertex_color_use_as_albedo = true
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.cull_mode = BaseMaterial3D.CULL_DISABLED
	_add(root, "MouthDark", _mouth_dark(), dm)
	_add(root, "Sockets", _sockets(), rock)
	var jaw := Node3D.new()
	jaw.name = "Jaw"
	root.add_child(jaw)
	_add(jaw, "JawStone", _jaw(), rock)
	var bark := (load("res://assets/models/swamp/mangrove/mangrove_bark.tres") as Material)
	_add(root, "Roots", _roots(false), bark)
	var mr := Node3D.new()
	mr.name = "MouthRoots"
	root.add_child(mr)
	_add(mr, "MouthRootsMesh", _roots(true), bark)
	var gm := StandardMaterial3D.new()
	gm.albedo_color = SEAL_COLOR
	gm.metallic = 0.6
	gm.roughness = 0.35
	gm.emission_enabled = true
	gm.emission = SEAL_GLOW
	gm.emission_energy_multiplier = 1.3
	var gem := _gem()
	for i in SOCKETS.size():
		var s: Vector2 = SOCKETS[i]
		var mk := Marker3D.new()
		mk.name = "Socket_%d" % (i + 1)
		mk.position = Vector3(s.x, s.y, _socket_z(s) - 0.08)
		root.add_child(mk)
		var gi := MeshInstance3D.new()
		gi.name = "Gem_%d" % (i + 1)
		gi.mesh = gem
		gi.material_override = gm
		gi.position = mk.position
		gi.visible = false
		root.add_child(gi)
	_own(root, root)
	var ps := PackedScene.new()
	ps.pack(root)
	var err := ResourceSaver.save(ps, OUT)
	root.free()
	print("Mặt tượng đá: ", OUT, " ", err)
	return err


# ------------------------------------------------------------------ hình khối

## dáng đầu tượng: đáy phẳng sát đất, đỉnh tròn
static func _in_head(x: float, y: float) -> bool:
	var t := absf(x) / W
	if t >= 1.0:
		return false
	return y < 2.3 + (H - 2.3) * sqrt(1.0 - t * t)


static func _in_mouth(x: float, y: float, pad := 0.0) -> bool:
	var t := absf(x) / (MOUTH_W + pad)
	if t >= 1.0:
		return false
	return y < MOUTH_Y0 + (MOUTH_RISE + pad) * sqrt(1.0 - t * t)


static func _diamond(x: float, y: float, c: Vector2) -> float:
	return absf(x - c.x) / SOCK_W + absf(y - c.y) / SOCK_H


static func _g(d: float, r: float) -> float:
	return exp(-(d * d) / (r * r))


static func _seg_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
	return p.distance_to(a + ab * t)


## Mặt khắc nổi (không tính hốc Ấn): đầu vòm + mày + mũi + gò má + môi quanh miệng
static func _relief_base(x: float, y: float, noise := true) -> float:
	var q := Vector2(x / 2.85, (y - 2.4) / 2.4).length()
	var d := 0.1
	if q < 1.0:
		d += 0.5 * sqrt(1.0 - q * q)
	var p := Vector2(x, y)
	# mày nặng chau xuống giữa
	for sx: float in [-1.0, 1.0]:
		d += 0.6 * _g(_seg_dist(p, Vector2(sx * 1.95, BROW_Y + 0.3), Vector2(sx * 0.22, BROW_Y - 0.14)), 0.24)
	# sống mũi hình nêm, cánh mũi
	if y > 2.2 and y < 3.35:
		var t := (y - 2.2) / 1.15
		var w := lerpf(0.5, 0.14, t)
		if absf(x) < w:
			d += 0.75 * (1.0 - absf(x) / w) * lerpf(1.0, 0.45, t)
	for sx: float in [-1.0, 1.0]:
		d += 0.28 * _g(Vector2(x - sx * 0.34, y - 2.3).length(), 0.2)
	# gò má
	for sx: float in [-1.0, 1.0]:
		d += 0.35 * _g(Vector2(x - sx * 1.5, y - 2.35).length(), 0.55)
	# môi dày quanh miệng
	if _in_mouth(x, y, 0.45) and not _in_mouth(x, y, 0.0):
		d += 0.45
	# vết nứt / sứt mẻ
	if noise:
		d += _rng.randf_range(-0.02, 0.02)
	return d


static func _relief(x: float, y: float) -> float:
	var d := _relief_base(x, y)
	for s: Vector2 in SOCKETS:
		var k := _diamond(x, y, s)
		# quanh hốc: mặt đá phẳng ra (khắc phẳng nền cho khung hốc) – khung hốc dựng riêng (`_sockets`)
		if k < 1.05:
			d = _socket_z(s) - 0.36   # lòng hốc (mép răng cưa của lưới bị khung che)
		elif k < 2.0:
			d = lerpf(d, _socket_z(s), smoothstep(2.0, FRAME + 0.15, k))
	return d


static func _col(x: float, y: float, d: float, up: float) -> Color:
	var g := _rng.randf_range(0.34, 0.44) * lerpf(0.55, 1.25, clampf(d / 1.0, 0.0, 1.0))
	var c := Color(g * 1.04, g * 1.01, g * 0.9)
	if _in_mouth(x, y, 0.42):
		c = c.darkened(0.15)
	# rêu: mặt hướng lên + dưới chân
	var moss := clampf(up * 1.2, 0.0, 1.0) * 0.45 + clampf((0.9 - y) * 0.6, 0.0, 0.5)
	return Color(c.r, c.g, c.b, clampf(moss + _rng.randf_range(0.0, 0.2), 0.0, 1.0))


## tam giác quay mặt ra phía `out` (Godot: mặt trước theo chiều kim đồng hồ khi nhìn từ phía trước)
static func _tri_out(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, out: Vector3) -> void:
	if (b - a).cross(c - a).dot(out) > 0.0:
		var t := b
		b = c
		c = t
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)


static func _face() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nx := int(round(2.0 * W / STEP))
	var ny := int(round(H / STEP))
	var pts := {}
	for j in ny + 1:
		for i in nx + 1:
			var x := -W + i * STEP
			var y := j * STEP
			# mép tấm đá lởm chởm (đá vỡ)
			var edge := minf(minf(x + W, W - x), H - y)
			var dz := _relief(x, y) if edge > 0.2 else _rng.randf_range(0.0, 0.08)
			pts[Vector2i(i, j)] = Vector3(x + _rng.randf_range(-0.03, 0.03), y + (_rng.randf_range(-0.03, 0.03) if j > 0 else 0.0), dz)
	var inside := func(i: int, j: int) -> bool:
		if i < 0 or j < 0 or i >= nx or j >= ny:
			return false
		var cx := -W + (i + 0.5) * STEP
		var cy := (j + 0.5) * STEP
		return _in_head(cx, cy) and not _in_mouth(cx, cy)
	for j in ny:
		for i in nx:
			if not inside.call(i, j):
				continue
			var a: Vector3 = pts[Vector2i(i, j)]
			var b: Vector3 = pts[Vector2i(i + 1, j)]
			var c: Vector3 = pts[Vector2i(i + 1, j + 1)]
			var d: Vector3 = pts[Vector2i(i, j + 1)]
			var cx := (a.x + c.x) * 0.5
			var cy := (a.y + c.y) * 0.5
			for tri in [[a, b, c], [a, c, d]]:
				var n: Vector3 = ((tri[1] as Vector3) - (tri[0] as Vector3)).cross((tri[2] as Vector3) - (tri[0] as Vector3)).normalized()
				if n.z < 0.0:
					n = -n
				st.set_color(_col(cx, cy, (a.z + c.z) * 0.5, n.y))
				_tri_out(st, tri[0], tri[1], tri[2], Vector3(0, 0, 1))
			# vách viền theo dáng đầu (ô kề nằm ngoài đầu – không tính miệng)
			for nb in [[Vector2i(-1, 0), a, d, Vector3.LEFT], [Vector2i(1, 0), b, c, Vector3.RIGHT], [Vector2i(0, 1), d, c, Vector3.UP]]:
				var o: Vector2i = nb[0]
				var ni := i + o.x
				var nj := j + o.y
				var ncx := -W + (ni + 0.5) * STEP
				var ncy := (nj + 0.5) * STEP
				if inside.call(ni, nj) or _in_mouth(ncx, ncy):
					continue
				var e0: Vector3 = nb[1]
				var e1: Vector3 = nb[2]
				st.set_color(Color(0.3, 0.3, 0.27, 0.5 if o.y > 0 else 0.25))
				_tri_out(st, e0, e1, Vector3(e1.x, e1.y, PLATE_BACK), nb[3])
				_tri_out(st, e0, Vector3(e1.x, e1.y, PLATE_BACK), Vector3(e0.x, e0.y, PLATE_BACK), nb[3])
	# mép miệng: vách đá từ mặt tượng thụt vào lòng miệng
	st.set_color(Color(0.3, 0.3, 0.27, 0.2))
	var prof := _mouth_profile()
	for k in prof.size() - 1:
		var p: Vector2 = prof[k]
		var q: Vector2 = prof[k + 1]
		var zp := _relief_base(p.x, p.y)
		var zq := _relief_base(q.x, q.y)
		var inward := Vector3(-(q - p).y, (q - p).x, 0).normalized()
		inward = inward if inward.dot(Vector3(-p.x, MOUTH_Y0 - p.y, 0)) > 0.0 else -inward
		_tri_out(st, Vector3(p.x, p.y, zp), Vector3(q.x, q.y, zq), Vector3(q.x, q.y, 0.0), inward)
		_tri_out(st, Vector3(p.x, p.y, zp), Vector3(q.x, q.y, 0.0), Vector3(p.x, p.y, 0.0), inward)
	st.generate_normals()
	return st.commit()


static func _mouth_profile() -> Array[Vector2]:
	var out: Array[Vector2] = [Vector2(-MOUTH_W, 0.0)]
	var n := 16
	for i in n + 1:
		var a := PI - PI * i / n
		out.append(Vector2(cos(a) * MOUTH_W, MOUTH_Y0 + sin(a) * MOUTH_RISE))
	out.append(Vector2(MOUTH_W, 0.0))
	return out


## lòng miệng = hầm tối dần vào trong tấm đá
static func _mouth_dark() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var prof := _mouth_profile()
	var rings := 6
	for k in rings:
		var z0 := -MOUTH_DEPTH * k / rings
		var z1 := -MOUTH_DEPTH * (k + 1) / rings
		var c0 := SwampCulvertBuilder._tcol(float(k) / rings)
		var c1 := SwampCulvertBuilder._tcol(float(k + 1) / rings)
		for i in prof.size() - 1:
			var p := prof[i]
			var q := prof[i + 1]
			var inward := Vector3(-p.x - q.x, MOUTH_Y0 * 2.0 - p.y - q.y, 0).normalized()
			_vtri(st, Vector3(p.x, p.y, z0), c0, Vector3(q.x, q.y, z1), c1, Vector3(p.x, p.y, z1), c1, inward)
			_vtri(st, Vector3(p.x, p.y, z0), c0, Vector3(q.x, q.y, z0), c0, Vector3(q.x, q.y, z1), c1, inward)
	var cend := Color(0.01, 0.012, 0.01)
	var poly := PackedVector2Array(prof)
	var tri := Geometry2D.triangulate_polygon(poly)
	for i in range(0, tri.size(), 3):
		_vtri(st, Vector3(poly[tri[i]].x, poly[tri[i]].y, -MOUTH_DEPTH), cend, Vector3(poly[tri[i + 1]].x, poly[tri[i + 1]].y, -MOUTH_DEPTH), cend,
			Vector3(poly[tri[i + 2]].x, poly[tri[i + 2]].y, -MOUTH_DEPTH), cend, Vector3(0, 0, 1))
	# đáy lòng miệng
	_vtri(st, Vector3(-MOUTH_W, 0.01, 0.0), c_floor(), Vector3(MOUTH_W, 0.01, 0.0), c_floor(), Vector3(MOUTH_W, 0.01, -MOUTH_DEPTH), cend, Vector3.UP)
	_vtri(st, Vector3(-MOUTH_W, 0.01, 0.0), c_floor(), Vector3(MOUTH_W, 0.01, -MOUTH_DEPTH), cend, Vector3(-MOUTH_W, 0.01, -MOUTH_DEPTH), cend, Vector3.UP)
	return st.commit()


static func c_floor() -> Color:
	return Color(0.1, 0.1, 0.08)


static func _vtri(st: SurfaceTool, a: Vector3, ca: Color, b: Vector3, cb: Color, c: Vector3, cc: Color, out: Vector3) -> void:
	if (b - a).cross(c - a).dot(out) > 0.0:
		var t := b
		b = c
		c = t
		var tc := cb
		cb = cc
		cc = tc
	st.set_color(ca)
	st.add_vertex(a)
	st.set_color(cb)
	st.add_vertex(b)
	st.set_color(cc)
	st.add_vertex(c)


## hàm đá ngậm miệng: tấm đá vừa lòng miệng (thụt sau mặt môi), hàng răng trên + dưới cắn khít ở giữa
static func _jaw() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var prof := _mouth_profile()
	var z := -0.05
	var c := Vector3(0, MOUTH_Y0 * 0.7, z)
	st.set_color(Color(0.12, 0.12, 0.1, 0.05))
	for i in prof.size() - 1:
		_tri_out(st, c, Vector3(prof[i].x, prof[i].y, z), Vector3(prof[i + 1].x, prof[i + 1].y, z), Vector3(0, 0, 1))
	# răng: chóp nêm nhô ra trước tấm hàm
	var mid := MOUTH_Y0 * 0.95
	var n := 7
	for row: float in [1.0, -1.0]:
		for i in n:
			var x0 := -MOUTH_W * 0.82 + i * (MOUTH_W * 1.64 / n)
			var x1 := x0 + MOUTH_W * 1.64 / n * 0.86
			var base_y := mid + row * 0.62
			var tip := Vector3((x0 + x1) * 0.5, mid + row * 0.04, z + 0.32)
			var a := Vector3(x0, base_y, z + 0.02)
			var b := Vector3(x1, base_y, z + 0.02)
			var bb := Vector3((x0 + x1) * 0.5, base_y, z + 0.45)
			var g := _rng.randf_range(0.55, 0.68)
			st.set_color(Color(g * 1.02, g, g * 0.86, 0.1))
			_tri_out(st, a, bb, tip, Vector3(-1, 0, 1))
			_tri_out(st, bb, b, tip, Vector3(1, 0, 1))
			_tri_out(st, a, b, tip, Vector3(0, -row, 0))
	st.generate_normals()
	return st.commit()


## rễ Cây Tổ: buông từ đỉnh tấm đá quấn qua đầu tượng (né hốc Ấn); `mouth` = 3 rễ bắt chéo ngang miệng
static func _roots(mouth: bool) -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	MangroveBuilder._lobes = 0.22
	MangroveBuilder._twist = 2.0
	var paths: Array = []
	if mouth:
		var zf := 0.7
		paths = [
			[Vector3(-2.7, 2.5, 0.5), Vector3(-1.0, 2.1, zf + 0.15), Vector3(0.7, 0.7, zf + 0.1), Vector3(1.7, -0.1, 0.6), 0.24],
			[Vector3(2.7, 2.4, 0.5), Vector3(0.9, 1.9, zf + 0.25), Vector3(-0.6, 0.8, zf + 0.12), Vector3(-1.8, -0.1, 0.6), 0.25],
			[Vector3(-1.9, 1.5, 0.6), Vector3(-0.6, 1.2, zf + 0.3), Vector3(0.6, 1.35, zf + 0.3), Vector3(1.9, 1.55, 0.6), 0.17],
		]
	else:
		# rễ to từ gốc cây phía trên ôm 2 bên đầu tượng, cắm xuống bùn; 2 rễ nhỏ quấn qua đỉnh đầu
		paths = [
			[Vector3(-1.2, H + 0.6, -1.0), Vector3(-2.4, 4.8, 0.2), Vector3(-3.3, 2.6, 0.35), Vector3(-2.9, -0.1, 0.9), 0.34],
			[Vector3(1.3, H + 0.6, -1.0), Vector3(2.5, 4.7, 0.25), Vector3(3.3, 2.4, 0.35), Vector3(3.0, -0.1, 1.0), 0.36],
			[Vector3(-0.3, H + 0.5, -0.8), Vector3(-0.9, 4.75, 0.55), Vector3(-2.2, 4.1, 0.5), Vector3(-2.75, 2.6, 0.5), 0.2],
			[Vector3(0.4, H + 0.5, -0.8), Vector3(1.0, 4.7, 0.6), Vector3(2.25, 4.0, 0.5), Vector3(2.8, 2.2, 0.5), 0.2],
		]
	for pth in paths:
		var path := MangroveBuilder._bez(pth[0], pth[1], pth[2], pth[3], 14)
		MangroveBuilder._tube(st, path, MangroveBuilder._taper(14, float(pth[4]), float(pth[4]) * 0.55, 0.25), 7, 0.0, 1.2)
	return MangroveBuilder._commit(st)


## mặt phẳng nền quanh hốc = độ nổi trung bình quanh tâm hốc (không nhiễu)
static func _socket_z(s: Vector2) -> float:
	var z := 0.0
	for k in 8:
		var a := TAU * k / 8.0
		z += _relief_base(s.x + cos(a) * SOCK_W, s.y + sin(a) * SOCK_H, false)
	return z / 8.0


## khung hốc Ấn: viền đá hình thoi gờ nổi + lòng hốc sẫm (thụt vào) – sạch, đọc rõ hình Ấn
static func _sockets() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s: Vector2 in SOCKETS:
		var z0 := _socket_z(s)
		var inner := [Vector2(0, SOCK_H), Vector2(SOCK_W, 0), Vector2(0, -SOCK_H), Vector2(-SOCK_W, 0)]
		var outer: Array[Vector2] = []
		for v: Vector2 in inner:
			outer.append(v * FRAME)
		var zf := z0 + 0.1
		var zb := z0 - 0.28
		# mặt khung (vành)
		for k in 4:
			var a := s + (inner[k] as Vector2)
			var b := s + (inner[(k + 1) % 4] as Vector2)
			var c := s + outer[(k + 1) % 4]
			var d := s + outer[k]
			var g := _rng.randf_range(0.5, 0.6)
			st.set_color(Color(g * 1.04, g * 1.0, g * 0.88, 0.15))
			_tri_out(st, Vector3(a.x, a.y, zf), Vector3(b.x, b.y, zf), Vector3(c.x, c.y, zf), Vector3(0, 0, 1))
			_tri_out(st, Vector3(a.x, a.y, zf), Vector3(c.x, c.y, zf), Vector3(d.x, d.y, zf), Vector3(0, 0, 1))
			# cạnh ngoài khung xuống mặt tượng
			var on := Vector3((c + d - s * 2.0).x, (c + d - s * 2.0).y, 0).normalized()
			st.set_color(Color(g * 0.8, g * 0.78, g * 0.7, 0.1))
			_tri_out(st, Vector3(d.x, d.y, zf), Vector3(c.x, c.y, zf), Vector3(c.x, c.y, z0 - 0.1), on)
			_tri_out(st, Vector3(d.x, d.y, zf), Vector3(c.x, c.y, z0 - 0.1), Vector3(d.x, d.y, z0 - 0.1), on)
			# vách lòng hốc (sẫm)
			var inn := Vector3((s * 2.0 - a - b).x, (s * 2.0 - a - b).y, 0).normalized()
			st.set_color(Color(0.12, 0.11, 0.1, 0.0))
			_tri_out(st, Vector3(a.x, a.y, zf), Vector3(b.x, b.y, zf), Vector3(b.x, b.y, zb), inn)
			_tri_out(st, Vector3(a.x, a.y, zf), Vector3(b.x, b.y, zb), Vector3(a.x, a.y, zb), inn)
		# đáy hốc
		st.set_color(Color(0.06, 0.055, 0.05, 0.0))
		var q0 := s + (inner[0] as Vector2)
		var q1 := s + (inner[1] as Vector2)
		var q2 := s + (inner[2] as Vector2)
		var q3 := s + (inner[3] as Vector2)
		_tri_out(st, Vector3(q0.x, q0.y, zb), Vector3(q1.x, q1.y, zb), Vector3(q2.x, q2.y, zb), Vector3(0, 0, 1))
		_tri_out(st, Vector3(q0.x, q0.y, zb), Vector3(q2.x, q2.y, zb), Vector3(q3.x, q3.y, zb), Vector3(0, 0, 1))
	st.generate_normals()
	return st.commit()


## viên Ấn đặt trong hốc: thoi 2 chóp (như đồ nhặt Ấn – `GaugeGear` "seal"), dẹt
static func _gem() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w := SOCK_W * 0.8
	var h := SOCK_H * 0.82
	var t := 0.2
	var ring := [Vector3(0, h, 0), Vector3(w, 0, 0), Vector3(0, -h, 0), Vector3(-w, 0, 0)]
	for side: float in [1.0, -1.0]:
		var apex := Vector3(0, 0, t * side)
		for k in 4:
			_tri_out(st, ring[k], ring[(k + 1) % 4], apex, Vector3(0, 0, side) + (ring[k] + ring[(k + 1) % 4]) * 0.3)
	st.generate_normals()
	return st.commit()


static func _add(parent: Node3D, nm: String, mesh: Mesh, mat: Material) -> void:
	var path := OUT.get_base_dir() + "/seal_face_" + nm.to_lower() + ".res"
	ResourceSaver.save(mesh, path, ResourceSaver.FLAG_COMPRESS)
	mesh.take_over_path(path)
	var mi := MeshInstance3D.new()
	mi.name = nm
	mi.mesh = mesh
	mi.material_override = mat
	parent.add_child(mi)


static func _own(n: Node, root: Node) -> void:
	for c in n.get_children():
		c.owner = root
		_own(c, root)
