class_name SwampPropsBuilder
extends RefCounted

## Đồ trang trí map Đầm lầy, dựng bằng code (low-poly, màu đỉnh – không texture ảnh chụp), đơn vị mét, không va chạm:
##  - Xương: `bone_pile_a` (sọ + lồng ngực + xương đùi + cánh tay + mảnh vụn), `bone_pile_b` (2 sọ + 2 xương đùi + lồng
##    ngực nghiêng), `bones_small` (sọ + xương đùi), `fish_bones` (xương cá). Mặt vát phẳng (flat shading), ngà xám,
##    hốc mắt / mũi sẫm.
##  - Dừa nước: `nipa_palm_l` / `nipa_palm_s` – không thân, tàu lá kép lông chim dài vồng ra từ gốc (lá chét hẹp gập
##    sống giữa, sẫm gốc → sáng ngọn), gốc bẹ lá + rễ chùm tỏa trên bùn.
##  - Nhà sàn tre đổ nát `stilt_hut_6x5` / `stilt_hut_5x4` – hình thay cho `StiltHouse` (NhaSan_BenCo, Mieu_Sen; gốc =
##    mặt sàn): cột tre có đốt, sàn nan tre, chòi vách tre dựng (cửa nam) ở phần bắc sàn + hiên trống phía nam, mái lá
##    dừa xếp lớp hình chóp + chạc cành ở đỉnh, thang tre, cây sào nghiêng buộc dây vào đỉnh mái.
## Ghi ra `out_dir` (mặc định assets/models/swamp/props/). Chạy tools/build_swamp_props.gd (File → Run) hoặc headless.

const OUT_DIR := "res://assets/models/swamp/props/"
static var out_dir := OUT_DIR

const BONE := Color(0.6, 0.57, 0.46)
const MUD := Color(0.24, 0.22, 0.14)
const MOSS := Color(0.3, 0.34, 0.18)
## Xương phóng to (so với Foxy chibi ~1,3 m: sọ ~0,6 m) – co giãn node mesh, giữ bố cục đống xương
const BONE_SCALE := 1.75
const BONE_DIRT := Color(0.42, 0.4, 0.3)
const HOLE := Color(0.12, 0.1, 0.08)
const BAMBOO := Color(0.45, 0.43, 0.31)
const BAMBOO_DARK := Color(0.26, 0.26, 0.17)
const ROPE := Color(0.27, 0.23, 0.15)
## Cột nhà sàn cắm sâu xuống dưới gốc (đặt trên đất thì vùi trong đất, đặt ở mép nước thì cắm tới đáy)
const POST_DEPTH := 6.0
const THATCH := Color(0.3, 0.25, 0.16)


static func build_all() -> Error:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	var errs := [
		_build_bones("bone_pile_a", 1), _build_bones("bone_pile_b", 2), _build_bones("bones_small", 3),
		_build_fish(), _build_nipa("nipa_palm_l", 13, 3.8, 11), _build_nipa("nipa_palm_s", 9, 2.3, 5),
		_build_hut("stilt_hut_6x5", 3.0, 2.5, 3.3), _build_hut("stilt_hut_5x4", 2.5, 2.0, 2.5),
	]
	for e in errs:
		if e != OK:
			return e
	return OK


# ------------------------------------------------------------------ chung

static func _mat(cull := true) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 0.95
	if not cull:
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
	st.set_color(col)
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)


## Ống dọc `pts`, bán kính `rad`, màu `col` (hoặc mảng màu theo điểm); nắp hai đầu
static func _tube(st: SurfaceTool, pts: PackedVector3Array, rad: PackedFloat32Array, sides: int, col, caps := true) -> void:
	var n := pts.size()
	var rings: Array = []
	var prev := Vector3.ZERO
	for i in n:
		var fwd := (pts[mini(i + 1, n - 1)] - pts[maxi(i - 1, 0)]).normalized()
		var side := fwd.cross(Vector3.UP if absf(fwd.y) < 0.9 else Vector3.RIGHT).normalized()
		if prev != Vector3.ZERO:
			side = (prev - fwd * prev.dot(fwd)).normalized()
		prev = side
		var up := side.cross(fwd).normalized()
		var ring := PackedVector3Array()
		for k in sides:
			var a := TAU * k / sides
			ring.append(pts[i] + (side * cos(a) + up * sin(a)) * rad[i])
		rings.append(ring)
	var cols: Array = []
	for i in n:
		cols.append(col[i] if col is Array else col)
	for i in n - 1:
		var ra: PackedVector3Array = rings[i]
		var rb: PackedVector3Array = rings[i + 1]
		for k in sides:
			var k2 := (k + 1) % sides
			st.set_color(cols[i]); st.add_vertex(ra[k])
			st.set_color(cols[i + 1]); st.add_vertex(rb[k])
			st.set_color(cols[i]); st.add_vertex(ra[k2])
			st.set_color(cols[i]); st.add_vertex(ra[k2])
			st.set_color(cols[i + 1]); st.add_vertex(rb[k])
			st.set_color(cols[i + 1]); st.add_vertex(rb[k2])
	if caps:
		for k in sides:
			_tri(st, rings[0][(k + 1) % sides], pts[0], rings[0][k], cols[0])
			_tri(st, rings[n - 1][k], pts[n - 1], rings[n - 1][(k + 1) % sides], cols[n - 1])


static func _line(a: Vector3, b: Vector3, n: int) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in n + 1:
		out.append(a.lerp(b, float(i) / n))
	return out


static func _bez(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, n: int) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in n + 1:
		var t := float(i) / n
		var u := 1.0 - t
		out.append(p0 * u * u * u + p1 * 3.0 * u * u * t + p2 * 3.0 * u * t * t + p3 * t * t * t)
	return out


static func _rad(n: int, r0: float, r1: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for i in n + 1:
		out.append(lerpf(r0, r1, float(i) / n))
	return out


## Khối cầu thấp đa giác, đỉnh lệch ngẫu nhiên (mặt vát), co giãn `sc`, quanh `c`, xoay `basis`
static func _lump(st: SurfaceTool, c: Vector3, sc: Vector3, col: Color, rng: RandomNumberGenerator, lat := 4, lon := 6,
		jit := 0.12, basis := Basis.IDENTITY) -> void:
	var v: Array = []
	for i in lat + 1:
		var row := PackedVector3Array()
		var th := PI * i / lat
		for j in lon:
			var ph := TAU * j / lon + (0.5 if i % 2 else 0.0) * TAU / lon
			var p := Vector3(sin(th) * cos(ph), cos(th), sin(th) * sin(ph))
			if i > 0 and i < lat:
				p *= 1.0 + rng.randf_range(-jit, jit)
			row.append(c + basis * (p * sc))
		v.append(row)
	for i in lat:
		for j in lon:
			var j2 := (j + 1) % lon
			var a: Vector3 = v[i][j]
			var b: Vector3 = v[i][j2]
			var cc: Vector3 = v[i + 1][j]
			var d: Vector3 = v[i + 1][j2]
			var shade := col.darkened(0.25 * float(i) / lat)
			if i > 0:
				_tri(st, a, b, cc, shade)
			if i < lat - 1:
				_tri(st, b, d, cc, shade)


## `stain_h` > 0: vết bùn / rêu – đỉnh thấp hơn `stain_h` (đơn vị cục bộ) ngả dần sang `stain` (đậm nhất ở y 0)
static func _commit(st: SurfaceTool, smooth := false, stain_h := 0.0, stain := MUD) -> ArrayMesh:
	if smooth:
		st.index()
	st.generate_normals()
	if stain_h <= 0.0:
		return st.commit()
	var arr := st.commit_to_arrays()
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var cs: PackedColorArray = arr[Mesh.ARRAY_COLOR]
	for i in vs.size():
		var t := clampf(1.0 - vs[i].y / stain_h, 0.0, 1.0)
		cs[i] = cs[i].lerp(stain, t * t * 0.85)
	arr[Mesh.ARRAY_COLOR] = cs
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


## Như `_commit` nhưng vết bùn đo từ mặt đất nằm `ground_off` m dưới gốc model
static func _commit_shift(st: SurfaceTool, ground_off: float, stain_h: float) -> ArrayMesh:
	st.index()
	st.generate_normals()
	var arr := st.commit_to_arrays()
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var cs: PackedColorArray = arr[Mesh.ARRAY_COLOR]
	for i in vs.size():
		var t := clampf(1.0 - (vs[i].y + ground_off) / stain_h, 0.0, 1.0)
		cs[i] = cs[i].lerp(MUD, t * t * 0.85)
	arr[Mesh.ARRAY_COLOR] = cs
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


static func _save_mesh(m: Mesh, nm: String) -> Mesh:
	ResourceSaver.save(m, out_dir + nm + ".res", ResourceSaver.FLAG_COMPRESS)
	return load(out_dir + nm + ".res")


static func _save_scene(root: Node3D, nm: String) -> Error:
	for c in root.get_children():
		c.owner = root
	var ps := PackedScene.new()
	var err := ps.pack(root)
	root.free()
	if err == OK:
		err = ResourceSaver.save(ps, out_dir + nm + ".tscn")
	print("Đồ trang trí: ", nm)
	return err


static func _mesh_node(root: Node3D, nm: String, mesh: Mesh, mat: Material, shadow := true) -> void:
	var mi := MeshInstance3D.new()
	mi.name = nm
	mi.mesh = mesh
	mi.material_override = mat
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)


# ------------------------------------------------------------------ xương

## Sọ: hộp sọ đa giác + hàm dưới + hốc mắt / mũi sẫm + hàm răng; mặt quay +z cục bộ
static func _skull(st: SurfaceTool, dark: SurfaceTool, at: Vector3, yaw: float, tilt: float, s: float, rng: RandomNumberGenerator) -> void:
	var b := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, tilt)
	var o := at + Vector3(0, 0.15 * s, 0)
	_lump(st, o, Vector3(0.16, 0.15, 0.19) * s, BONE, rng, 5, 8, 0.08, b)
	# gò má + mõm
	_lump(st, o + b * Vector3(0, -0.06, 0.1) * s, Vector3(0.13, 0.08, 0.1) * s, BONE, rng, 3, 6, 0.1, b)
	# hàm dưới
	_lump(st, o + b * Vector3(0, -0.12, 0.08) * s, Vector3(0.1, 0.04, 0.09) * s, BONE.darkened(0.05), rng, 3, 6, 0.1, b)
	# hốc mắt, mũi
	for sx: float in [-1.0, 1.0]:
		_lump(dark, o + b * Vector3(sx * 0.065, -0.01, 0.15) * s, Vector3(0.048, 0.042, 0.04) * s, HOLE, rng, 3, 6, 0.05, b)
	_lump(dark, o + b * Vector3(0, -0.065, 0.185) * s, Vector3(0.022, 0.03, 0.02) * s, HOLE, rng, 2, 4, 0.0, b)
	# răng
	for k in 6:
		var x := (k - 2.5) * 0.026
		_lump(st, o + b * Vector3(x, -0.105, 0.17 - absf(x) * 0.3) * s, Vector3(0.011, 0.018, 0.01) * s, BONE.lightened(0.08), rng, 2, 4, 0.0, b)


## Xương dài (đùi / ống): thân 6 cạnh hơi cong + 2 đầu xương u kép
static func _long_bone(st: SurfaceTool, a: Vector3, b: Vector3, r: float, rng: RandomNumberGenerator) -> void:
	var mid := (a + b) * 0.5 + Vector3(0, r * 0.6, 0)
	var path := _bez(a, a.lerp(mid, 0.6), b.lerp(mid, 0.6), b, 6)
	_tube(st, path, _rad(6, r, r * 0.9), 6, BONE)
	var dir := (b - a).normalized()
	var side := dir.cross(Vector3.UP).normalized()
	if side.length() < 0.1:
		side = Vector3.RIGHT
	for e in [[a, -1.0], [b, 1.0]]:
		var p: Vector3 = e[0]
		for k: float in [-1.0, 1.0]:
			_lump(st, p + side * k * r * 1.1 + dir * float(e[1]) * r * 0.4, Vector3.ONE * r * 1.45, BONE, rng, 3, 5, 0.15)


## Lồng ngực úp: cột sống cong + 5 đôi xương sườn vòm xuống đất
static func _ribcage(st: SurfaceTool, at: Vector3, yaw: float, s: float, rng: RandomNumberGenerator, tilt := 0.0) -> void:
	var b := Basis(Vector3.UP, yaw) * Basis(Vector3.FORWARD, tilt)
	var spine := PackedVector3Array()
	for i in 9:
		var z := (i / 8.0 - 0.5) * 0.62 * s
		spine.append(at + b * Vector3(0, (0.33 + 0.03 * sin(i * 0.8)) * s, z))
	_tube(st, spine, _rad(8, 0.035 * s, 0.028 * s), 5, BONE)
	for i in 8:
		_lump(st, spine[i], Vector3(0.045, 0.035, 0.03) * s, BONE, rng, 2, 5, 0.1)
	for k in 5:
		var z := (k / 4.0 - 0.5) * 0.5 * s
		var r := (0.3 - absf(k - 1.5) * 0.025) * s
		for sx: float in [-1.0, 1.0]:
			var pts := PackedVector3Array()
			for j in 8:
				var ph := deg_to_rad(8.0 + j * 15.0)
				pts.append(at + b * Vector3(sx * r * sin(ph) * 0.95, 0.33 * s - r * (1.0 - cos(ph)) * 0.85, z + 0.05 * s * sin(ph)))
			_tube(st, pts, _rad(7, 0.026 * s, 0.018 * s), 5, BONE, true)


## Cánh tay + bàn tay xòe trên đất
static func _arm(st: SurfaceTool, at: Vector3, yaw: float, s: float, rng: RandomNumberGenerator) -> void:
	var b := Basis(Vector3.UP, yaw)
	var p0 := at + b * Vector3(-0.35, 0.04, 0) * s
	var p1 := at + b * Vector3(0.0, 0.05, 0.02) * s
	_tube(st, _line(p0, p1, 3), _rad(3, 0.028 * s, 0.024 * s), 5, BONE)
	_tube(st, _line(p0 + b * Vector3(0, 0, 0.04) * s, p1 + b * Vector3(0, 0, 0.05) * s, 3), _rad(3, 0.018 * s, 0.016 * s), 5, BONE)
	_lump(st, p1 + b * Vector3(0.03, 0, 0.03) * s, Vector3(0.05, 0.035, 0.05) * s, BONE, rng, 2, 5, 0.1)
	for f in 5:
		var ang := deg_to_rad(-40.0 + f * 20.0)
		var dirf := b * Vector3(cos(ang), 0, sin(ang))
		var base := p1 + b * Vector3(0.05, -0.01, 0.03) * s
		var tip := base + dirf * (0.13 + 0.03 * (2 - absf(f - 2))) * s + Vector3(0, -0.02 * s, 0)
		_tube(st, _bez(base, base + dirf * 0.05 * s + Vector3(0, 0.02 * s, 0), tip - dirf * 0.03 * s, tip, 3), _rad(3, 0.012 * s, 0.008 * s), 4, BONE)


static func _build_bones(nm: String, kind: int) -> Error:
	var rng := RandomNumberGenerator.new()
	rng.seed = 400 + kind
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var dk := SurfaceTool.new()
	dk.begin(Mesh.PRIMITIVE_TRIANGLES)
	var s := 1.1
	match kind:
		1:
			_skull(st, dk, Vector3(0.05, 0, 0.35), 0.4, -0.25, s, rng)
			_ribcage(st, Vector3(-0.35, 0, -0.35), 0.9, s, rng)
			_long_bone(st, Vector3(0.35, 0.05, -0.2), Vector3(0.95, 0.05, 0.25), 0.03 * s, rng)
			_arm(st, Vector3(-0.55, 0, 0.45), -0.5, s, rng)
			for i in 4:
				_lump(st, Vector3(rng.randf_range(-0.9, 0.9), 0.03, rng.randf_range(-0.7, 0.8)), Vector3(0.07, 0.04, 0.05) * rng.randf_range(0.7, 1.3), BONE, rng, 2, 5, 0.25)
		2:
			_skull(st, dk, Vector3(-0.2, 0, 0.3), -0.3, 0.1, s, rng)
			_skull(st, dk, Vector3(0.32, 0, 0.42), 0.6, -0.4, s * 0.92, rng)
			_ribcage(st, Vector3(0.1, -0.05, -0.4), -0.4, s, rng, 0.35)
			_long_bone(st, Vector3(-0.8, 0.05, -0.1), Vector3(-0.3, 0.05, -0.6), 0.03 * s, rng)
			_long_bone(st, Vector3(0.55, 0.05, -0.05), Vector3(0.95, 0.05, 0.5), 0.028 * s, rng)
			_arm(st, Vector3(-0.65, 0, 0.55), 2.4, s, rng)
		3:
			_skull(st, dk, Vector3(0, 0, 0.1), 0.2, -0.15, s, rng)
			_long_bone(st, Vector3(-0.45, 0.04, -0.25), Vector3(0.25, 0.04, -0.35), 0.03 * s, rng)
	var root := Node3D.new()
	root.name = nm
	_mesh_node(root, "Bones", _save_mesh(_commit(st, false, 0.1, BONE_DIRT.darkened(0.35)), nm + "_bones"), _mat(), false)
	_mesh_node(root, "Holes", _save_mesh(_commit(dk), nm + "_holes"), _mat(), false)
	for c in root.get_children():
		(c as Node3D).scale = Vector3.ONE * BONE_SCALE
	return _save_scene(root, nm)


static func _build_fish() -> Error:
	var rng := RandomNumberGenerator.new()
	rng.seed = 411
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var L := 0.6
	var spine := _bez(Vector3(-L * 0.5, 0.04, 0), Vector3(-L * 0.15, 0.05, 0.03), Vector3(L * 0.15, 0.05, -0.02), Vector3(L * 0.4, 0.04, 0), 8)
	_tube(st, spine, _rad(8, 0.012, 0.008), 4, BONE)
	for i in range(1, 8):
		var p := spine[i]
		var h := 0.09 * sin(PI * float(i) / 8.0) + 0.02
		for sy in [-1.0, 1.0]:
			var tip := p + Vector3(-0.025, 0, sy * h)
			_tube(st, _bez(p, p + Vector3(0, 0.0, sy * h * 0.5), tip + Vector3(0.015, 0, 0), tip, 3), _rad(3, 0.007, 0.004), 3, BONE)
	# đầu cá: khối tam giác vát
	_lump(st, Vector3(L * 0.47, 0.05, 0), Vector3(0.09, 0.05, 0.06), BONE, rng, 3, 5, 0.12)
	# đuôi: 2 tam giác xòe
	var t0 := spine[0]
	_tri(st, t0, t0 + Vector3(-0.12, 0.01, 0.07), t0 + Vector3(-0.07, 0.0, 0.0), BONE)
	_tri(st, t0, t0 + Vector3(-0.07, 0.0, 0.0), t0 + Vector3(-0.12, 0.01, -0.07), BONE)
	var root := Node3D.new()
	root.name = "fish_bones"
	_mesh_node(root, "Bones", _save_mesh(_commit(st, false, 0.06, BONE_DIRT.darkened(0.35)), "fish_bones"), _mat(false), false)
	(root.get_child(0) as Node3D).scale = Vector3.ONE * BONE_SCALE
	return _save_scene(root, "fish_bones")


# ------------------------------------------------------------------ dừa nước

## Một tàu lá kép: cuống + lá chét hai bên (hẹp, gập sống giữa, rũ dần về ngọn)
static func _frond(st: SurfaceTool, base: Vector3, dir: Vector3, L: float, elev: float, rng: RandomNumberGenerator,
		dry := false, leaflets := 44) -> void:
	var up := Vector3.UP
	var p0 := base
	var p1 := base + up * L * 0.42 * elev + dir * L * 0.12
	var p2 := base + dir * L * 0.55 + up * L * 0.62 * elev
	var p3 := base + dir * L * 0.98 + up * L * (0.3 * elev - 0.05)
	var rach := _bez(p0, p1, p2, p3, 12)
	var c0 := Color(0.24, 0.26, 0.13) if not dry else Color(0.42, 0.35, 0.2)
	_tube(st, rach, _rad(12, 0.045 * L / 3.5, 0.012), 4, c0)
	var dark := Color(0.08, 0.15, 0.06) if not dry else Color(0.4, 0.31, 0.16)
	var light := Color(0.3, 0.38, 0.15) if not dry else Color(0.5, 0.42, 0.24)
	for i in leaflets:
		var t := 0.12 + 0.86 * float(i) / (leaflets - 1)
		var k := t * 12.0
		var a := rach[int(floor(k))].lerp(rach[mini(int(floor(k)) + 1, 12)], k - floor(k))
		var tan := (rach[mini(int(floor(k)) + 1, 12)] - rach[int(floor(k))]).normalized()
		var side := tan.cross(up).normalized()
		var ll := L * 0.26 * (1.0 - 0.55 * pow(absf(t - 0.4) / 0.6, 1.4)) * rng.randf_range(0.9, 1.1)
		var w := 0.03 * L / 3.5 + 0.014
		for sx: float in [-1.0, 1.0]:
			var d := (side * sx * 0.8 + tan * 0.6 + Vector3(0, -0.05 - 0.45 * t, 0)).normalized()
			var tip := a + d * ll + Vector3(0, -ll * 0.35, 0)
			var mid := a.lerp(tip, 0.45) + Vector3(0, 0.02, 0)
			var wv := d.cross(up).normalized() * w
			var colb := dark.lerp(light, t * 0.6)
			var colt := dark.lerp(light, 0.5 + t * 0.5)
			# 2 nửa lá gập theo sống giữa
			_tri(st, a, mid + wv + Vector3(0, -0.015, 0), mid, colb)
			_tri(st, mid, mid + wv + Vector3(0, -0.015, 0), tip, colt)
			_tri(st, a, mid, mid - wv + Vector3(0, -0.015, 0), colb)
			_tri(st, mid, tip, mid - wv + Vector3(0, -0.015, 0), colt)


static func _build_nipa(nm: String, fronds: int, L: float, seed: int) -> Error:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in fronds:
		var a := TAU * (i + rng.randf_range(-0.3, 0.3)) / fronds
		var dir := Vector3(cos(a), 0, sin(a))
		var inner := i % 3 == 0
		var ll := L * (0.75 if inner else 1.0) * rng.randf_range(0.9, 1.1)
		_frond(st, dir * 0.12 + Vector3(0, 0.15, 0), dir, ll, 1.7 if inner else rng.randf_range(1.1, 1.4), rng, i % 7 == 4)
	var leaves := _save_mesh(_commit(st, false, 0.5, MUD.lerp(MOSS, 0.5)), nm + "_leaves")
	# gốc: bẹ lá + rễ chùm tỏa trên bùn
	var bs := SurfaceTool.new()
	bs.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 9:
		var a := TAU * i / 9.0
		var dir := Vector3(cos(a), 0, sin(a))
		_tube(bs, _bez(Vector3(0, -0.05, 0) + dir * 0.05, dir * 0.15 + Vector3(0, 0.2, 0), dir * 0.12 + Vector3(0, 0.45, 0), dir * 0.08 + Vector3(0, 0.6, 0), 4),
			_rad(4, 0.09 * L / 3.5 + 0.03, 0.03), 5, Color(0.36, 0.28, 0.17))
	for i in 18:
		var a := rng.randf() * TAU
		var dir := Vector3(cos(a), 0, sin(a))
		var R := rng.randf_range(0.35, 0.8) * L / 3.5 + 0.15
		var p0 := dir * 0.12 + Vector3(0, 0.12, 0)
		var g := dir * R + Vector3(0, -0.05, 0)
		_tube(bs, _bez(p0, p0 + dir * R * 0.3 + Vector3(0, 0.05, 0), g + Vector3(0, 0.08, 0), g, 4), _rad(4, 0.025, 0.008), 4, Color(0.46, 0.36, 0.22))
	var base := _save_mesh(_commit(bs, true, 0.35, MUD), nm + "_base")
	var root := Node3D.new()
	root.name = nm
	_mesh_node(root, "Fronds", leaves, _mat(false))
	_mesh_node(root, "Base", base, _mat(), false)
	return _save_scene(root, nm)


# ------------------------------------------------------------------ nhà sàn tre

## Cây tre: ống + đốt (khoanh sẫm) mỗi `seg` m
static func _bamboo(st: SurfaceTool, a: Vector3, b: Vector3, r: float, seg := 0.5, col := BAMBOO) -> void:
	var L := a.distance_to(b)
	var n := maxi(int(L / seg), 1)
	_tube(st, _line(a, b, n), _rad(n, r, r * 0.92), 6, col)
	var dir := (b - a).normalized()
	for i in range(1, n):
		var p := a.lerp(b, float(i) / n)
		_tube(st, PackedVector3Array([p - dir * 0.02, p + dir * 0.02]), PackedFloat32Array([r * 1.12, r * 1.12]), 6, BAMBOO_DARK)


static func _rope(st: SurfaceTool, p: Vector3, dir: Vector3, r: float) -> void:
	_tube(st, PackedVector3Array([p - dir * 0.05, p + dir * 0.05]), PackedFloat32Array([r * 1.35, r * 1.35]), 6, ROPE)


## Nhà sàn tre đổ nát thay hình cho `StiltHouse` (sàn có mái chòi): gốc model = MẶT SÀN (y 0), sàn `2fx × 2fz` m (khớp
## `StiltHouse.size`), chòi tre + mái lá chiếm phần bắc sâu `room_d` m, dải phía nam là hiên trống (đi lại được, chòi luôn
## nằm phía bắc Foxy – không che). Cột tre cắm sâu `POST_DEPTH` m dưới mặt đất (≈ sàn − 1,7 m) – chạm đáy hồ nếu đứng
## trong nước. Không va chạm (StiltHouse tự thêm hộp va chạm sàn + chòi).
static func _build_hut(nm: String, fx: float, fz: float, room_d: float) -> Error:
	var rng := RandomNumberGenerator.new()
	rng.seed = 777 + int(fx * 10 + fz)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var fy := 0.0          # mặt sàn
	var ey := 1.75         # đỉnh vách / chân mái
	var rz0 := -fz         # vách bắc
	var rz1 := -fz + room_d  # vách nam của chòi (cửa)
	var rzc := (rz0 + rz1) * 0.5
	var rx := fx - 0.1
	var apex := Vector3(0, ey + 1.6 + 0.25 * maxf(rx, room_d * 0.5), rzc)
	var bottom := -1.7 - POST_DEPTH
	# cột: 4 góc chòi + giữa vách bắc / nam chòi cao tới chân mái; 2 góc hiên chỉ nhô khỏi sàn – nhà cũ hơi lệch
	var posts := [Vector2(-rx, rz0), Vector2(rx, rz0), Vector2(-rx, rz1), Vector2(rx, rz1), Vector2(0, rz0), Vector2(0, rz1)]
	for q in posts:
		var lean := Vector3(rng.randf_range(-0.05, 0.05), 0, rng.randf_range(-0.05, 0.05))
		_bamboo(st, Vector3(q.x, bottom, q.y), Vector3(q.x, ey, q.y) + lean, 0.085)
		_rope(st, Vector3(q.x, fy - 0.1, q.y), Vector3.UP, 0.085)
	for sx: float in [-fx + 0.1, fx - 0.1]:
		_bamboo(st, Vector3(sx, bottom, fz - 0.1), Vector3(sx, 0.35, fz - 0.1), 0.085)
	# dầm + sàn tre (nan chạy theo x)
	for z: float in [-fz + 0.05, rzc, fz - 0.05]:
		_bamboo(st, Vector3(-fx - 0.15, fy - 0.14, z), Vector3(fx + 0.15, fy - 0.14, z), 0.07)
	var slats := int(2.0 * fz / 0.2)
	for i in slats:
		var z := -fz + (i + 0.5) * (2.0 * fz) / slats
		var ox := rng.randf_range(-0.08, 0.08)
		_bamboo(st, Vector3(-fx - 0.1 + ox, fy - 0.05, z), Vector3(fx + 0.1 + ox, fy - 0.05, z), 0.055, 0.6, BAMBOO.darkened(rng.randf_range(0.0, 0.18)))
	# vách tre dựng sát nhau quanh chòi; vách nam chừa cửa 1 m giữa
	for side in 4:
		var L := 2.0 * rx if side % 3 == 0 else room_d
		var count := int(L / 0.115)
		for i in count:
			var t := (i + 0.5) / count
			var p: Vector3
			match side:
				0: p = Vector3(lerpf(-rx, rx, t), 0, rz0)
				1: p = Vector3(-rx, 0, lerpf(rz0, rz1, t))
				2: p = Vector3(rx, 0, lerpf(rz0, rz1, t))
				_: p = Vector3(lerpf(-rx, rx, t), 0, rz1)
			if side == 3 and absf(p.x) < 0.55:
				continue
			if rng.randf() < 0.06:
				continue   # thiếu vài cây – nhà đổ nát
			var top := ey - rng.randf_range(0.0, 0.15)
			_bamboo(st, Vector3(p.x, fy, p.z), Vector3(p.x, top, p.z), 0.05, 0.42, BAMBOO.darkened(rng.randf_range(0.0, 0.2)))
		# nẹp ngang + dây buộc
		for hy: float in [fy + 0.35, ey - 0.3]:
			var a: Vector3
			var b: Vector3
			match side:
				0: a = Vector3(-rx, hy, rz0 - 0.07); b = Vector3(rx, hy, rz0 - 0.07)
				1: a = Vector3(-rx - 0.07, hy, rz0); b = Vector3(-rx - 0.07, hy, rz1)
				2: a = Vector3(rx + 0.07, hy, rz0); b = Vector3(rx + 0.07, hy, rz1)
				_: a = Vector3(-rx, hy, rz1 + 0.07); b = Vector3(rx, hy, rz1 + 0.07)
			if side == 3:
				_bamboo(st, a, Vector3(-0.55, hy, rz1 + 0.07), 0.04)
				_bamboo(st, Vector3(0.55, hy, rz1 + 0.07), b, 0.04)
			else:
				_bamboo(st, a, b, 0.04)
	# khung cửa tối (lòng chòi) – tấm sẫm sau khe cửa
	_tri(st, Vector3(-0.55, 0.02, rz1 - 0.3), Vector3(0.55, 0.02, rz1 - 0.3), Vector3(0.55, ey - 0.1, rz1 - 0.3), HOLE)
	_tri(st, Vector3(-0.55, 0.02, rz1 - 0.3), Vector3(0.55, ey - 0.1, rz1 - 0.3), Vector3(-0.55, ey - 0.1, rz1 - 0.3), HOLE)
	# thang tre từ mép hiên phía tây nam xuống đất
	var lx := -fx + 0.8
	var top_l := Vector3(lx, fy, fz + 0.05)
	var lb := Vector3(lx, -1.9, fz + 1.0)
	for sx: float in [-0.3, 0.3]:
		_bamboo(st, lb + Vector3(sx, 0, 0), top_l + Vector3(sx, 0.25, 0), 0.045)
	for k in 5:
		var t := (k + 0.5) / 5.5
		var p := lb.lerp(top_l, t)
		_bamboo(st, p + Vector3(-0.34, 0, 0), p + Vector3(0.34, 0, 0), 0.032, 1.0)
		_rope(st, p + Vector3(-0.3, 0, 0), Vector3.RIGHT, 0.04)
		_rope(st, p + Vector3(0.3, 0, 0), Vector3.RIGHT, 0.04)
	# chạc cành đỉnh mái + sào nghiêng phía tây buộc dây vào đỉnh
	for k in 4:
		var a := TAU * k / 4.0 + 0.4
		_bamboo(st, apex + Vector3(0, -0.25, 0), apex + Vector3(cos(a) * 0.35, 0.55, sin(a) * 0.35), 0.035, 1.0)
	var pole_a := Vector3(-fx - 0.9, -2.2, rzc - 0.4)
	var pole_b := Vector3(-rx * 0.4, apex.y + 1.9, rz0 - 0.6)
	_tube(st, _line(pole_a, pole_b, 6), _rad(6, 0.09, 0.05), 6, Color(0.4, 0.37, 0.28))
	for k in 3:
		var from := pole_a.lerp(pole_b, 0.78 + k * 0.08)
		var to := apex + Vector3(0, 0.1, 0)
		var sag := (from + to) * 0.5 + Vector3(0, -0.45 - k * 0.15, 0)
		_tube(st, _bez(from, from.lerp(sag, 0.7), to.lerp(sag, 0.7), to, 8), _rad(8, 0.015, 0.015), 4, ROPE, false)
	var frame := _save_mesh(_commit_shift(st, 1.7, 1.0), nm + "_frame")
	# mái lá: các tấm lá dừa dài xếp lớp chồng từ chân mái lên đỉnh, 4 mặt chóp
	var rs := SurfaceTool.new()
	rs.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ex := rx + 0.5
	var ez := room_d * 0.5 + 0.5
	var ey2 := ey - 0.15
	var corners := [Vector3(-ex, ey2, rzc - ez), Vector3(ex, ey2, rzc - ez), Vector3(ex, ey2, rzc + ez), Vector3(-ex, ey2, rzc + ez)]
	for f in 4:
		var c0: Vector3 = corners[f]
		var c1: Vector3 = corners[(f + 1) % 4]
		var rows := 9
		for row in rows:
			var t0 := float(row) / rows          # 0 = chân mái
			var t1 := float(row + 2.2) / rows
			var n := int(lerpf(19.0, 4.0, t0) * c0.distance_to(c1) / 4.0) + 1
			for k in n:
				var u := (k + rng.randf_range(0.2, 0.8)) / n
				var bot := c0.lerp(c1, u).lerp(apex, t0) + Vector3(0, -0.12, 0)
				var topp := c0.lerp(c1, u).lerp(apex, minf(t1, 0.97))
				var outv := ((c0 + c1) * 0.5 - Vector3(0, ey2, rzc)).normalized()
				bot += outv * 0.12 + (c1 - c0).normalized() * rng.randf_range(-0.12, 0.12)
				var w := (c1 - c0).normalized() * rng.randf_range(0.11, 0.16) * (1.0 - t0 * 0.5)
				var nrm := outv * 0.08 * (1.0 - t0)
				var col := THATCH.darkened(rng.randf_range(-0.15, 0.3)).lerp(Color(0.4, 0.38, 0.27), rng.randf() * 0.3).lerp(MOSS, (1.0 - t0) * rng.randf_range(0.0, 0.45))
				var tipc := bot + (bot - topp).normalized() * 0.18
				# tấm lá: thân 2 tam giác + mũi nhọn rách
				_tri(rs, topp - w, topp + w, bot + w + nrm, col)
				_tri(rs, topp - w, bot + w + nrm, bot - w + nrm, col)
				_tri(rs, bot - w + nrm, bot + w + nrm, tipc + nrm, col.darkened(0.15))
	var roof := _save_mesh(_commit(rs), nm + "_roof")
	var root := Node3D.new()
	root.name = nm
	_mesh_node(root, "Frame", frame, _mat())
	_mesh_node(root, "Roof", roof, _mat(false))
	return _save_scene(root, nm)
