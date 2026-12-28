class_name GnarledTreeBuilder
extends RefCounted

## Sinh model CỔ THỤ XƯƠNG (cây già trụi lá, thân xoắn có hốc, rễ bạnh bò trên đất, cành ngoằn ngoèo, rêu rủ)
## hoàn toàn bằng code. Đơn vị: MÉT (cao ~16 m, thân Ø ~4,5 m, rễ lan ~8 m) – đặt thẳng vào map, không cần scale.
## Ra assets/models/jungle/tree_variants/gnarled.tscn (+ gnarled_bark.res, gnarled_moss.res) – chỉ hình –
## và entities/objects/trees/ancient_tree.tscn (StaticBody3D: hình + va chạm khớp thân, hốc, rễ) để đặt vào map.
## Chạy tools/build_tree_variants.gd (File → Run) – dựng cùng các kiểu cây khác.
## Đổi dáng: đổi SEED hoặc các hằng số dưới đây.

const OUT_DIR := "res://assets/models/jungle/tree_variants/"
const SEED := 1794
const TRUNK_H := 9.0
const TRUNK_R := 2.3
const ROOTS := 8
const LIMBS := 5
const SIDES := 12
const MOSS_STRANDS := 110

## Màu đỉnh nhân vào texture vỏ gỗ (tree_bark_painted.png): rãnh tối, gờ sáng, rêu xanh
const BARK_DARK := Color(0.45, 0.38, 0.32)
const BARK := Color(0.88, 0.84, 0.8)
const BARK_LIGHT := Color(1.0, 0.97, 0.92)
const MOSS := Color(0.55, 0.78, 0.32)
const HOLLOW := Color(0.06, 0.04, 0.03)
## Hốc gốc cây (miệng vòm phía +Z): tâm x, nửa bề rộng, chiều cao, độ sâu (m)
const ARCH_X := 0.25
const ARCH_W := 1.6
const ARCH_H := 4.0
const ARCH_D := 2.3

var _rng := RandomNumberGenerator.new()
var _st := SurfaceTool.new()
var _moss := SurfaceTool.new()
## Điểm trên cành (vị trí, bán kính, cấp) để treo rêu
var _hang: Array = []
## Đường rễ [[điểm, bán kính], ...] (cho va chạm)
var _roots: Array = []

const ANCIENT_SCENE := "res://entities/objects/trees/ancient_tree.tscn"
## Va chạm thân: bán kính vòng thân dưới hốc (m, hơi trong hình để không vướng vô hình) và trụ thân trên
const COLL_TRUNK_R := 2.6
const COLL_HOLLOW_TOP := 3.4
const COLL_HOLLOW_DEPTH := 0.6


static func build() -> Error:
	return GnarledTreeBuilder.new()._build()


## Cùng thân, rễ, cành (cùng hạt giống) nhưng thân LIỀN, không có hốc – Cây Trăng map Rừng đêm (hốc cây = lối đi chỉ dành cho Cổ thụ Mẹ)
static func build_solid(out: String) -> Error:
	var g := GnarledTreeBuilder.new()
	g._solid = true
	g._grow()
	g._st.generate_normals()
	g._st.index()
	var m := g._st.commit()
	print("Cổ thụ thân liền: %d tam giác → %s" % [m.surface_get_array_index_len(0) / 3, out])
	return ResourceSaver.save(m, out, ResourceSaver.FLAG_COMPRESS)


var _solid := false


## Dựng thân + rễ + cành + rêu vào `_st` / `_moss`, trả về đường tim thân
func _grow() -> Array:
	_rng.seed = SEED
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_moss.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Thân: xoắn, nhiều múi, phình ở gốc, có hốc phía nam (+Z – hướng camera)
	var trunk: Array = []
	var p := Vector3.ZERO
	for i in 10:
		var t := i / 9.0
		p = Vector3(sin(t * 2.3) * 0.6, t * TRUNK_H, cos(t * 1.7) * 0.4 - 0.2)
		trunk.append([p, TRUNK_R * lerpf(1.25, 0.3, pow(t, 0.9))])
	_tube(trunk, {"lobes": 0.22, "twist": 1.6, "hollow": not _solid, "base": -0.5, "level": 0})
	# thân liền: vẫn chạy _cavity vào chỗ bỏ đi để số ngẫu nhiên không lệch (cành giữ nguyên dáng)
	var keep := _st
	if _solid:
		_st = SurfaceTool.new()
		_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_cavity(trunk)
	_st = keep
	# Rễ bạnh bò trên đất
	for i in ROOTS:
		var a := TAU * i / ROOTS + _rng.randf_range(-0.25, 0.25)
		var d := Vector3(cos(a), 0, sin(a))
		# chừa cửa hốc phía +Z: rễ ở đó dạt sang hai bên
		if d.z > 0.55:
			a += (acos(clampf(d.z, -1.0, 1.0)) - 1.25) * (1.0 if d.x >= 0.0 else -1.0)
			d = Vector3(cos(a), 0, sin(a))
		var side := Vector3(-d.z, 0, d.x) * _rng.randf_range(-0.8, 0.8)
		var len := _rng.randf_range(5.5, 8.5)
		var r0 := _rng.randf_range(0.75, 1.0)
		var path: Array = []
		for k in 7:
			var t := k / 6.0
			var q := d * (TRUNK_R * 0.55 + t * len) + side * t * t * 2.0
			q.y = lerpf(2.6, -0.35, pow(t, 0.55)) + sin(t * 9.0 + a) * 0.12
			path.append([q, r0 * lerpf(1.0, 0.18, t)])
		_tube(path, {"lobes": 0.15, "twist": 0.6, "flat": 0.55, "level": 0})
		_roots.append(path)
	# Cành lớn tỏa từ ngọn thân, chẻ nhánh 3 cấp
	var top: Vector3 = trunk[-1][0]
	for i in LIMBS:
		var a := TAU * i / LIMBS + _rng.randf_range(-0.3, 0.3)
		var dir := Vector3(cos(a), _rng.randf_range(0.3, 0.65), sin(a)).normalized()
		var start := top + Vector3(0, -_rng.randf_range(0.8, 3.0), 0) + Vector3(cos(a), 0, sin(a)) * 0.3
		_branch(start, dir, _rng.randf_range(7.0, 9.0), _rng.randf_range(0.8, 1.0), 3)
	# Rêu rủ trên cành
	_hang.shuffle()
	for i in mini(MOSS_STRANDS, _hang.size()):
		_strand(_hang[i])
	return trunk


func _build() -> Error:
	var trunk := _grow()
	_st.generate_normals()
	var bark_mesh := _st.commit()
	_moss.generate_normals()
	var moss_mesh := _moss.commit()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var err := ResourceSaver.save(bark_mesh, OUT_DIR + "gnarled_bark.res")
	if err == OK:
		err = ResourceSaver.save(moss_mesh, OUT_DIR + "gnarled_moss.res")
	if err != OK:
		return err
	var root := Node3D.new()
	root.name = "GnarledTree"
	var bm := MeshInstance3D.new()
	bm.name = "Bark"
	bm.mesh = load(OUT_DIR + "gnarled_bark.res")
	bm.material_override = _bark_mat()
	root.add_child(bm)
	bm.owner = root
	var mm := MeshInstance3D.new()
	mm.name = "Moss"
	mm.mesh = load(OUT_DIR + "gnarled_moss.res")
	mm.material_override = _moss_mat()
	mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mm)
	mm.owner = root
	var ps := PackedScene.new()
	err = ps.pack(root)
	root.free()
	if err == OK:
		err = ResourceSaver.save(ps, OUT_DIR + "gnarled.tscn")
	if err == OK:
		err = _build_body(trunk)
	print("Cổ thụ xương: %d tam giác vỏ, %d tam giác rêu" % [bark_mesh.surface_get_array_len(0) / 3, moss_mesh.surface_get_array_len(0) / 3])
	return err


## ancient_tree.tscn: StaticBody3D + hình gnarled.tscn + va chạm:
##   - thân dưới (tới COLL_HOLLOW_TOP): 3 lăng trụ lồi cắt từ vòng thân – trái, phải, sau hốc – chừa lòng hốc trống
##     (Foxy chui vào nấp được), thân trên: trụ tròn
##   - rễ: chuỗi hộp thành đứng dọc mỗi rễ (cao ≥ 1,1 m – không đi xuyên / trượt lên rễ, nhảy qua được)
func _build_body(trunk: Array) -> Error:
	var root := StaticBody3D.new()
	root.name = "AncientTree"
	var model: Node3D = (load(OUT_DIR + "gnarled.tscn") as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	model.name = "Model"
	root.add_child(model)
	model.owner = root
	var c0: Vector3 = trunk[0][0]
	var z_front: float = trunk[1][0].z + trunk[1][1] * 0.95
	# Foxy chỉ vào tới chỗ lòng hốc còn đủ cao / rộng (60% độ sâu) – không chui đầu xuyên trần hốc
	var z_back := z_front - ARCH_D * COLL_HOLLOW_DEPTH
	var x_l := ARCH_X - ARCH_W * 0.72
	var x_r := ARCH_X + ARCH_W * 0.72
	var circle := PackedVector2Array()
	for i in 28:
		var a := TAU * i / 28.0
		circle.append(Vector2(c0.x + cos(a) * COLL_TRUNK_R, c0.z + sin(a) * COLL_TRUNK_R))
	var big := 10.0
	var pieces := [
		PackedVector2Array([Vector2(-big, -big), Vector2(x_l, -big), Vector2(x_l, big), Vector2(-big, big)]),
		PackedVector2Array([Vector2(x_r, -big), Vector2(big, -big), Vector2(big, big), Vector2(x_r, big)]),
		PackedVector2Array([Vector2(x_l, -big), Vector2(x_r, -big), Vector2(x_r, z_back), Vector2(x_l, z_back)]),
	]
	var n := 0
	for rect in pieces:
		for poly in Geometry2D.intersect_polygons(circle, rect):
			var pts := PackedVector3Array()
			for v: Vector2 in poly:
				pts.append(Vector3(v.x, -0.6, v.y))
				pts.append(Vector3(v.x, COLL_HOLLOW_TOP, v.y))
			var sh := ConvexPolygonShape3D.new()
			sh.points = pts
			_shape(root, "TrunkLow%d" % n, sh, Transform3D.IDENTITY)
			n += 1
	# thân trên: trụ bám tim thân
	var mid: Vector3 = trunk[3][0]
	var cyl := CylinderShape3D.new()
	cyl.radius = trunk[2][1] * 0.95
	cyl.height = TRUNK_H - COLL_HOLLOW_TOP + 0.4
	_shape(root, "TrunkHigh", cyl, Transform3D(Basis(), Vector3(mid.x, COLL_HOLLOW_TOP + cyl.height * 0.5 - 0.2, mid.z)))
	# rễ: hộp thẳng đứng dọc từng đoạn rễ (thành đứng – Foxy không "trượt" lên như capsule tròn; nhảy thì qua được)
	var ri := 0
	for path in _roots:
		for k in path.size() - 1:
			var a: Vector3 = path[k][0]
			var b: Vector3 = path[k + 1][0]
			var r := clampf(lerpf(path[k][1], path[k + 1][1], 0.5) * 0.75, 0.3, 0.8)
			var top := maxf(maxf(a.y, b.y) + r * 0.5, 1.1)
			var flat := Vector3(b.x - a.x, 0, b.z - a.z)
			var box := BoxShape3D.new()
			box.size = Vector3(r * 2.0, top + 0.6, flat.length() + r * 0.6)
			var basis := Basis(Vector3.UP, atan2(flat.x, flat.z))
			var c := (a + b) * 0.5
			_shape(root, "Root%d_%d" % [ri, k], box, Transform3D(basis, Vector3(c.x, (top - 0.6) * 0.5, c.z)))
		ri += 1
	var ps := PackedScene.new()
	var err := ps.pack(root)
	root.free()
	if err == OK:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(ANCIENT_SCENE.get_base_dir()))
		err = ResourceSaver.save(ps, ANCIENT_SCENE)
	return err


func _shape(root: Node, n: String, shape: Shape3D, xf: Transform3D) -> void:
	var cs := CollisionShape3D.new()
	cs.name = n
	cs.shape = shape
	cs.transform = xf
	root.add_child(cs)
	cs.owner = root


func _bark_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = load("res://assets/textures/tree_bark_painted.png")
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(0.6, 0.4, 0.6)
	m.uv1_world_triplanar = true
	m.roughness = 1.0
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _moss_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 1.0
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


## Cành đệ quy: đoạn cong ngẫu nhiên, cuối cành cong quặp; chẻ 2–3 nhánh con
func _branch(start: Vector3, dir: Vector3, length: float, radius: float, level: int) -> void:
	var segs := 6
	var path: Array = [[start - dir * radius * 0.8, radius]]
	var p := start
	var d := dir
	var curl := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-0.6, 0.3), _rng.randf_range(-1, 1)).normalized()
	for k in segs:
		var t := (k + 1.0) / segs
		# bẻ ngẫu nhiên + cuối cành quặp xuống / vặn
		d = (d + Vector3(_rng.randf_range(-0.45, 0.45), _rng.randf_range(-0.25, 0.3), _rng.randf_range(-0.45, 0.45)) + curl * t * t * 0.9).normalized()
		p += d * length / segs
		var r := radius * lerpf(1.0, 0.28, t)
		path.append([p, r])
		if level <= 2 and _rng.randf() < 0.75:
			_hang.append([p, r, d])
	_tube(path, {"lobes": 0.12, "twist": 1.0, "level": 4 - level})
	if level <= 0:
		return
	var kids := _rng.randi_range(2, 3)
	for i in kids:
		var at := _rng.randi_range(3, segs)
		var bp: Vector3 = path[at][0]
		var br: float = path[at][1]
		var nd := (d + Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-0.2, 0.9), _rng.randf_range(-1, 1)) * 0.9).normalized()
		_branch(bp, nd, length * _rng.randf_range(0.5, 0.7), br * 0.85, level - 1)


## Ống dọc đường gấp khúc [[điểm, bán kính], ...] (làm mượt Catmull-Rom). opt: lobes (độ sâu múi), twist (vòng xoắn
## của múi trên cả ống), flat (dẹt theo chiều đứng – rễ), hollow (khoét hốc phía +Z ở gốc), base (hạ vòng đầu xuống)
func _tube(path: Array, opt: Dictionary) -> void:
	var pts: Array[Vector3] = []
	var rad: Array[float] = []
	var n := path.size()
	for i in n - 1:
		var p0: Vector3 = path[maxi(i - 1, 0)][0]
		var p1: Vector3 = path[i][0]
		var p2: Vector3 = path[i + 1][0]
		var p3: Vector3 = path[mini(i + 2, n - 1)][0]
		for k in 3:
			var t := k / 3.0
			pts.append(0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t * t
				+ (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t * t * t))
			rad.append(lerpf(path[i][1], path[i + 1][1], t))
	pts.append(path[-1][0])
	rad.append(path[-1][1])
	var lobes: float = opt.get("lobes", 0.15)
	var twist: float = opt.get("twist", 1.0)
	var flat: float = opt.get("flat", 0.0)
	var hollow: bool = opt.get("hollow", false)
	var phase := _rng.randf() * TAU
	var nlob := _rng.randi_range(3, 5)
	var sides := SIDES if rad[0] > 0.6 else (8 if rad[0] > 0.25 else 5)
	var rings: Array = []
	var cols: Array = []
	# khung truyền song song (không xoắn lật)
	var fwd := (pts[1] - pts[0]).normalized()
	var side := fwd.cross(Vector3.FORWARD if absf(fwd.z) < 0.9 else Vector3.RIGHT).normalized()
	for i in pts.size():
		var nf := (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
		side = (side - nf * side.dot(nf)).normalized()
		var up := side.cross(nf).normalized()
		var tt := float(i) / (pts.size() - 1)
		var ring: Array[Vector3] = []
		var col: Array[Color] = []
		for k in sides:
			var a := TAU * k / sides
			var lob := sin(a * nlob + phase + tt * twist * TAU)
			var r := rad[i] * (1.0 + lobes * lob + 0.05 * sin(a * 7.0 + i * 1.3))
			var off := side * cos(a) + up * sin(a)
			if flat > 0.0:
				off.y *= 1.0 - flat
			var v := pts[i] + off * r
			var c := BARK.lerp(BARK_DARK, clampf(-lob * 0.8, 0.0, 1.0)).lerp(BARK_LIGHT, clampf(lob - 0.4, 0.0, 1.0) * 0.6)
			if hollow:
				# Hốc hình vòm phía +Z (hướng camera): đỉnh trong nửa elip (rộng 2·ARCH_W, cao ARCH_H) bị đẩy lùi vào
				# trong thân (sau lòng hốc – _cavity vẽ lòng hốc tối + viền vỏ quanh miệng)
				var dz := off.normalized().z
				var ex := (v.x - ARCH_X) / ARCH_W
				var ey := v.y / ARCH_H
				var inside := ex * ex + ey * ey
				# chỉ khoét trong vòm (thân phía trên vòm giữ nguyên để che Foxy khi nấp)
				if dz > 0.2 and inside < 0.8:
					var w := clampf((0.8 - inside) / 0.15, 0.0, 1.0)
					v = pts[i] + off * r * lerpf(1.0, 0.0, w)
					c = c.lerp(HOLLOW, w)
			if i == 0:
				v.y += opt.get("base", 0.0)
			ring.append(v)
			# rêu mặt trên
			if off.y > 0.35 and _rng.randf() < 0.6:
				c = c.lerp(MOSS, clampf(off.y, 0.0, 1.0) * 0.7)
			col.append(c)
		rings.append(ring)
		cols.append(col)
	for i in rings.size() - 1:
		for k in sides:
			var k2 := (k + 1) % sides
			_tri(rings[i][k], cols[i][k], rings[i + 1][k], cols[i + 1][k], rings[i][k2], cols[i][k2])
			_tri(rings[i][k2], cols[i][k2], rings[i + 1][k], cols[i + 1][k], rings[i + 1][k2], cols[i + 1][k2])
	# bịt đầu cành
	var tip: Vector3 = pts[-1] + (pts[-1] - pts[-2]).normalized() * rad[-1]
	for k in sides:
		_tri(rings[-1][k], cols[-1][k], tip, BARK_DARK, rings[-1][(k + 1) % sides], cols[-1][(k + 1) % sides])


## Tỉ lệ mặt cắt lòng hốc theo độ sâu t (0 miệng → 1 đáy)
static func _hollow_scale(t: float) -> float:
	return sqrt(maxf(1.0 - pow(t, 4.0), 0.0))


## Lòng hốc: nửa elip lõm vào trong thân (tối dần theo độ sâu) + nền hốc + viền vỏ cây quanh miệng vòm
func _cavity(trunk: Array) -> void:
	# mặt trước thân ở độ cao ~1,2 m (trước khi khoét)
	var z0: float = trunk[1][0].z + trunk[1][1] * 0.95
	var rows := 8
	var cols := 14
	var grid: Array = []
	for j in rows + 1:
		# lòng hốc dạng đường hầm: giữ gần đủ cao / rộng tới ~60% độ sâu rồi khép tròn ở đáy
		var t := float(j) / rows   # 0 = miệng, 1 = đáy lòng hốc
		var sc := _hollow_scale(t)
		var row: Array[Vector3] = []
		for k in cols + 1:
			var th := PI * k / cols
			row.append(Vector3(ARCH_X + cos(th) * ARCH_W * sc * 0.95, sin(th) * ARCH_H * sc * 0.95 - 0.2, z0 - ARCH_D * t))
		grid.append(row)
	for j in rows:
		var c0 := HOLLOW.lerp(Color(0.16, 0.11, 0.08), 1.0 - float(j) / rows)
		var c1 := HOLLOW.lerp(Color(0.16, 0.11, 0.08), 1.0 - float(j + 1) / rows)
		for k in cols:
			_tri(grid[j][k], c0, grid[j + 1][k], c1, grid[j][k + 1], c0)
			_tri(grid[j][k + 1], c0, grid[j + 1][k], c1, grid[j + 1][k + 1], c1)
			# mặt ngoài (2 mặt): nhìn từ trên xuống qua khe giữa viền vòm và thân vẫn thấy trần hốc, không lộ Foxy bên trong
			_tri(grid[j][k], c0, grid[j][k + 1], c0, grid[j + 1][k], c1)
			_tri(grid[j][k + 1], c0, grid[j + 1][k + 1], c1, grid[j + 1][k], c1)
	# nền hốc (đất tối) – nửa elip phẳng
	var floor_c := Color(0.12, 0.09, 0.06)
	var fc := Vector3(ARCH_X, -0.15, z0 - ARCH_D * 0.5)
	for k in cols:
		var t0 := PI * k / cols
		var t1 := PI * (k + 1) / cols
		var a := Vector3(ARCH_X + cos(t0) * ARCH_W * 0.95, -0.15, z0 - sin(t0) * ARCH_D * 0.9)
		var b := Vector3(ARCH_X + cos(t1) * ARCH_W * 0.95, -0.15, z0 - sin(t1) * ARCH_D * 0.9)
		_tri(fc, floor_c, a, floor_c, b, floor_c)
	# viền vỏ cây quanh miệng hốc
	var lip: Array = []
	for k in 11:
		var th := PI * k / 10.0
		var p := Vector3(ARCH_X + cos(th) * ARCH_W * 1.02, sin(th) * ARCH_H * 1.02 - 0.3, z0 + 0.05)
		lip.append([p, 0.32 + 0.08 * sin(k * 2.1)])
	_tube(lip, {"lobes": 0.2, "twist": 0.5})


func _tri(a: Vector3, ca: Color, b: Vector3, cb: Color, c: Vector3, cc: Color) -> void:
	_st.set_color(ca)
	_st.add_vertex(a)
	_st.set_color(cb)
	_st.add_vertex(b)
	_st.set_color(cc)
	_st.add_vertex(c)


## Sợi rêu rủ: dải hẹp lởm chởm treo dưới cành, đung đưa nhẹ theo chiều dài
func _strand(h: Array) -> void:
	var p: Vector3 = h[0] - Vector3(0, h[1] * 0.8, 0)
	var length := _rng.randf_range(1.2, 3.2)
	var w := _rng.randf_range(0.08, 0.2)
	var face := Vector3(_rng.randf_range(-1, 1), 0, _rng.randf_range(-1, 1)).normalized()
	var across := Vector3(-face.z, 0, face.x)
	var segs := 6
	var prev_l := p - across * w
	var prev_r := p + across * w
	var base_c := Color(0.3, 0.4, 0.18).lerp(Color(0.46, 0.52, 0.34), _rng.randf())
	for k in segs:
		var t := (k + 1.0) / segs
		var c := p + Vector3(sin(t * 5.0 + p.x) * 0.15, -t * length, cos(t * 4.0 + p.z) * 0.15)
		var ww := w * (1.0 - t * 0.85) * (1.0 + 0.3 * sin(k * 2.7))
		var l := c - across * ww
		var r := c + across * ww
		var ct := base_c.darkened(0.15 * (1.0 - t))
		_moss.set_color(ct)
		_moss.add_vertex(prev_l)
		_moss.add_vertex(l)
		_moss.add_vertex(prev_r)
		_moss.add_vertex(prev_r)
		_moss.add_vertex(l)
		_moss.add_vertex(r)
		prev_l = l
		prev_r = r
