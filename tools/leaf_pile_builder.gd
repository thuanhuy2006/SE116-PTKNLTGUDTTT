class_name LeafPileBuilder
extends RefCounted

## Dựng model ĐỐNG LÁ KHÔ (chướng ngại khu ẩn H1 – cần Quạt) theo ảnh mẫu: gò lá thu (cam, vàng nghệ, nâu đỏ,
## nâu xỉn, be khô) chất cao, lẫn cành khô, lá rơi vãi quanh chân. Chạy bằng tools/build_leaf_pile.gd (File → Run).
##
## Ghi ra assets/models/jungle/leaf_pile/:
## - leaf_pile.tscn – Node3D gốc ở tâm mặt đất: Core (lõi gò nâu sẫm che kẽ hở), Leaves (MultiMesh ~2.800 lá,
##   1 draw call, shader assets/shaders/leaf_pile.gdshader), Twigs (MultiMesh cành khô). Không có va chạm –
##   WeaponObstacle tự dựng hộp va chạm theo `size`.
## - leaf_pile_core.res / leaf_pile_leaves.res / leaf_pile_twigs.res – mesh và MultiMesh (nhị phân, scene .tscn nhỏ gọn).
## - leaf_atlas.png – atlas 2 × 2 hình lá (sồi, phong, tròn, tim; alpha = hình, RGB = vân sáng tối), tạo sẵn từ
##   assets/textures/leaf_masks/.
## Kích thước: dài WIDTH theo trục X, sâu DEPTH theo Z, cao HEIGHT (cao hơn tầm nhảy ~3 m của Foxy).

const OUT_DIR := "res://assets/models/jungle/leaf_pile/"
const WIDTH := 5.0
const DEPTH := 3.6
const HEIGHT := 3.1
const LEAF_COUNT := 3200
const SKIRT_COUNT := 220
const TWIG_COUNT := 30
const SEED := 4417

## Bảng màu lá thu theo ảnh mẫu: [màu, trọng số]
const PALETTE := [
	[Color(0.80, 0.55, 0.17), 5.0],   # vàng nghệ
	[Color(0.84, 0.40, 0.11), 4.0],   # cam
	[Color(0.58, 0.22, 0.08), 3.0],   # nâu đỏ
	[Color(0.45, 0.28, 0.12), 3.0],   # nâu
	[Color(0.70, 0.62, 0.45), 2.0],   # be khô
	[Color(0.31, 0.19, 0.09), 2.0],   # nâu sẫm
	[Color(0.88, 0.70, 0.25), 1.5],   # vàng
]

var _rng := RandomNumberGenerator.new()
var _palette_total := 0.0


## Độ cao gò tại (x, z) (m) – vòm elip + vài u lồi nhỏ, 0 ngoài viền
func height_at(x: float, z: float) -> float:
	var nx := x / (WIDTH * 0.5)
	var nz := z / (DEPTH * 0.5)
	var r2 := nx * nx + nz * nz
	if r2 >= 1.0:
		return 0.0
	var base := pow(1.0 - r2, 0.7)
	# hai đỉnh phụ lệch tâm cho giống đống lá cào vun (không phải vòm tròn đều)
	var lobe := 0.16 * exp(-((nx + 0.35) * (nx + 0.35) + nz * nz) * 6.0) + 0.1 * exp(-((nx - 0.45) * (nx - 0.45) + (nz + 0.2) * (nz + 0.2)) * 8.0)
	var bumps := 0.05 * sin(nx * 9.0 + 1.3) * sin(nz * 7.0 + 0.4) + 0.035 * sin(nx * 17.0 + nz * 11.0)
	return HEIGHT * maxf(0.0, base * (0.86 + bumps) + lobe * (1.0 - r2))


func normal_at(x: float, z: float) -> Vector3:
	var e := 0.05
	var dx := (height_at(x + e, z) - height_at(x - e, z)) / (2.0 * e)
	var dz := (height_at(x, z + e) - height_at(x, z - e)) / (2.0 * e)
	return Vector3(-dx, 1.0, -dz).normalized()


func build() -> Error:
	_rng.seed = SEED
	for p in PALETTE:
		_palette_total += p[1]
	var root := Node3D.new()
	root.name = "LeafPile"

	var core := MeshInstance3D.new()
	core.name = "Core"
	core.mesh = _saved(_core_mesh(), "leaf_pile_core.res")
	root.add_child(core)
	core.owner = root

	var leaves := MultiMeshInstance3D.new()
	leaves.name = "Leaves"
	leaves.multimesh = _saved(_leaves(), "leaf_pile_leaves.res")
	var mat := ShaderMaterial.new()
	mat.shader = load("res://assets/shaders/leaf_pile.gdshader")
	mat.set_shader_parameter("atlas", load(OUT_DIR + "leaf_atlas.png"))
	leaves.material_override = mat
	root.add_child(leaves)
	leaves.owner = root

	var twigs := MultiMeshInstance3D.new()
	twigs.name = "Twigs"
	twigs.multimesh = _saved(_twigs(), "leaf_pile_twigs.res")
	var bark := StandardMaterial3D.new()
	bark.albedo_color = Color(0.33, 0.24, 0.16)
	bark.roughness = 1.0
	twigs.material_override = bark
	root.add_child(twigs)
	twigs.owner = root

	var ps := PackedScene.new()
	var err := ps.pack(root)
	if err != OK:
		return err
	err = ResourceSaver.save(ps, OUT_DIR + "leaf_pile.tscn")
	root.free()
	return err


## Lưu tài nguyên ra file nhị phân riêng rồi nạp lại (scene chỉ tham chiếu, không nhúng dữ liệu)
func _saved(res: Resource, file: String) -> Resource:
	ResourceSaver.save(res, OUT_DIR + file, ResourceSaver.FLAG_COMPRESS)
	return load(OUT_DIR + file)


func _pick_color() -> Color:
	var t := _rng.randf() * _palette_total
	for p in PALETTE:
		t -= p[1]
		if t <= 0.0:
			var c: Color = p[0]
			var k := _rng.randf_range(0.88, 1.1)
			return Color(c.r * k, c.g * k * _rng.randf_range(0.95, 1.05), c.b * k)
	return PALETTE[0][0]


## Tấm lá 1 × 1 m nằm trong mặt XZ, gập hình chữ V dọc gân giữa (trục Z), mép lá cong lên
func _leaf_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lift := 0.13
	var cols := [-0.5, -0.25, 0.0, 0.25, 0.5]
	var rows := [-0.5, 0.0, 0.5]
	var pts := []
	for j in rows.size():
		var row := []
		for i in cols.size():
			var x: float = cols[i]
			var z: float = rows[j]
			# cong lên ở hai mép + uốn nhẹ dọc gân (đầu lá vểnh)
			var y := absf(x) * 2.0 * lift + (z + 0.5) * (z + 0.5) * 0.06
			row.append([Vector3(x, y, z), Vector2(x + 0.5, z + 0.5)])
		pts.append(row)
	for j in rows.size() - 1:
		for i in cols.size() - 1:
			var a = pts[j][i]
			var b = pts[j][i + 1]
			var c = pts[j + 1][i + 1]
			var d = pts[j + 1][i]
			for v in [a, c, b, a, d, c]:
				st.set_uv(v[1])
				st.add_vertex(v[0])
	st.generate_normals()
	return st.commit()


func _basis_for(n: Vector3, spin: float, tilt: float) -> Basis:
	# mặt lá (trục Y của tấm lá) theo pháp tuyến n, nghiêng ngẫu nhiên `tilt` rad, xoay quanh n góc `spin`
	var axis := n.cross(Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1))).normalized()
	if axis.length_squared() < 0.5:
		axis = Vector3.RIGHT
	var up := n.rotated(axis, tilt).normalized()
	var ref := Vector3.FORWARD if absf(up.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT
	var x := up.cross(ref).normalized()
	var z := x.cross(up).normalized()
	var b := Basis(x, up, z)
	return b.rotated(up, spin)


func _add_leaf(mm: MultiMesh, idx: int, pos: Vector3, n: Vector3, tilt: float, size: float, depth: float) -> void:
	var b := _basis_for(n, _rng.randf() * TAU, tilt)
	var sx := size * _rng.randf_range(0.85, 1.1)
	var sz := size * _rng.randf_range(0.95, 1.2)
	var bs := Basis(b.x * sx, b.y * size, b.z * sz)
	mm.set_instance_transform(idx, Transform3D(bs, pos))
	mm.set_instance_color(idx, _pick_color())
	# hướng ra ngoài gò, đổi sang không gian của chiếc lá (shader pha pháp tuyến theo hướng này)
	var out := (pos - Vector3(0, -0.8, 0)).normalized().lerp(n, 0.5).normalized()
	var ol := (bs.inverse() * out).normalized()
	var az := atan2(ol.z, ol.x) / TAU + 0.5
	var el := asin(clampf(ol.y, -1.0, 1.0)) / PI + 0.5
	mm.set_instance_custom_data(idx, Color(float(_rng.randi_range(0, 3)), depth, az, el))


func _leaves() -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = _leaf_mesh()
	mm.instance_count = LEAF_COUNT + SKIRT_COUNT
	var i := 0
	var max_w := 3.2
	while i < LEAF_COUNT:
		# lấy mẫu đều theo diện tích mặt gò (loại bỏ theo độ dốc)
		var x := _rng.randf_range(-WIDTH * 0.5, WIDTH * 0.5)
		var z := _rng.randf_range(-DEPTH * 0.5, DEPTH * 0.5)
		var nx := x / (WIDTH * 0.5)
		var nz := z / (DEPTH * 0.5)
		if nx * nx + nz * nz > 0.995:
			continue
		var n := normal_at(x, z)
		if _rng.randf() * max_w > 1.0 / maxf(n.y, 0.31):
			continue
		var h := height_at(x, z)
		var inner := _rng.randf() < 0.28
		var d := _rng.randf_range(0.08, 0.32) if inner else _rng.randf_range(0.0, 0.06)
		var pos := Vector3(x, h, z) - n * d
		pos.y = maxf(pos.y, 0.02)
		var depth := clampf(d / 0.32, 0.0, 1.0) * 0.85 + (1.0 - clampf(h / HEIGHT, 0.0, 1.0)) * 0.22
		_add_leaf(mm, i, pos, n, _rng.randf_range(0.0, 1.0), _rng.randf_range(0.2, 0.36), clampf(depth, 0.0, 1.0))
		i += 1
	# lá vãi quanh chân gò, nằm gần phẳng trên đất
	for k in SKIRT_COUNT:
		var a := _rng.randf() * TAU
		var r := 1.0 + pow(_rng.randf(), 1.8) * 0.45
		var x := cos(a) * r * WIDTH * 0.5
		var z := sin(a) * r * DEPTH * 0.5
		if _rng.randf() < 0.12:
			x *= 1.25
			z *= 1.6
		_add_leaf(mm, LEAF_COUNT + k, Vector3(x, 0.03 + _rng.randf() * 0.03, z), Vector3.UP, _rng.randf_range(0.0, 0.35), _rng.randf_range(0.18, 0.3), 0.05)
	return mm


func _twigs() -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.018
	cyl.bottom_radius = 0.03
	cyl.height = 1.0
	cyl.radial_segments = 5
	cyl.rings = 1
	mm.mesh = cyl
	mm.instance_count = TWIG_COUNT
	for i in TWIG_COUNT:
		var x := _rng.randf_range(-WIDTH * 0.45, WIDTH * 0.45)
		var z := _rng.randf_range(-DEPTH * 0.45, DEPTH * 0.45)
		var nx := x / (WIDTH * 0.5)
		var nz := z / (DEPTH * 0.5)
		if nx * nx + nz * nz > 0.9:
			x *= 0.7
			z *= 0.7
		var n := normal_at(x, z)
		var len := _rng.randf_range(0.5, 1.1)
		# cành nằm gần tiếp tuyến mặt gò, nửa chìm trong lá, chĩa ra ngoài một đầu
		var t := n.cross(Vector3(_rng.randf_range(-1, 1), 0.2, _rng.randf_range(-1, 1))).normalized()
		var dir := (t + n * _rng.randf_range(0.1, 0.5)).normalized()
		var up := dir
		var ref := Vector3.UP if absf(up.dot(Vector3.UP)) < 0.9 else Vector3.RIGHT
		var bx := up.cross(ref).normalized()
		var bz := bx.cross(up).normalized()
		var b := Basis(bx, up * len, bz)
		var pos := Vector3(x, height_at(x, z), z) - n * 0.08 + dir * len * 0.25
		mm.set_instance_transform(i, Transform3D(b, pos))
	return mm


## Lõi gò (nâu sẫm, nằm dưới lớp lá) – che kẽ hở giữa các chiếc lá
func _core_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := 14
	var segs := 36
	var grid := []
	for ri in rings + 1:
		var row := []
		var r := 1.0 - float(ri) / rings
		for si in segs:
			var a := TAU * si / segs
			var x := cos(a) * r * WIDTH * 0.5 * 0.97
			var z := sin(a) * r * DEPTH * 0.5 * 0.97
			var y := maxf(height_at(x, z) - 0.14, 0.0)
			row.append(Vector3(x, y, z))
		grid.append(row)
	var col := Color(0.2, 0.12, 0.06)
	for ri in rings:
		for si in segs:
			var a: Vector3 = grid[ri][si]
			var b: Vector3 = grid[ri][(si + 1) % segs]
			var c: Vector3 = grid[ri + 1][(si + 1) % segs]
			var d: Vector3 = grid[ri + 1][si]
			for v in [a, b, c, a, c, d]:
				st.set_color(col)
				st.add_vertex(v)
	st.generate_normals()
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 1.0
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	st.set_material(m)
	return st.commit()
