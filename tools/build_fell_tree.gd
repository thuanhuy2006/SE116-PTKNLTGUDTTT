extends SceneTree
## Dựng cây khô chặt được (FellTree – cầu P2 map Rừng đêm): godot --headless --path . --script res://tools/build_fell_tree.gd
## Ra assets/models/jungle/fell_tree/: stump.res (gốc + rễ + mặt cắt sáng), trunk_0..2.res (thân – vết đẽo sâu dần theo số
## nhát chém), mound.res (ụ đất đầu cầu), bark_material.tres, wood_material.tres. Mỗi mesh: bề mặt 0 = vỏ, 1 = gỗ tươi.
## Thân: gốc tọa độ = tâm mặt cắt, dựng theo +Y, đổ về +Z; vết đẽo mở ra phía −Z (phía camera khi cây đổ về bắc).

const T = preload("res://components/firefly/fell_tree.gd")
const OUT := "res://assets/models/jungle/fell_tree/"
const DARK := Color(0.42, 0.35, 0.3)
const BARK := Color(0.9, 0.85, 0.8)
const MOSS := Color(0.5, 0.7, 0.32)
const WOOD := Color(1.0, 0.72, 0.36)
const WOOD_DARK := Color(0.85, 0.5, 0.2)
const NA := 28
const NH := 40

var bark: SurfaceTool
var wood: SurfaceTool


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var bm := StandardMaterial3D.new()
	bm.vertex_color_use_as_albedo = true
	bm.albedo_color = Color(2.7, 2.35, 2.05)     # vỏ khô bạc ấm – sáng hơn cây thường để nổi trên nền xanh đêm
	bm.albedo_texture = load("res://assets/textures/tree_bark_painted.png")
	bm.uv1_triplanar = true
	bm.uv1_scale = Vector3(0.6, 0.4, 0.6)
	bm.roughness = 1.0
	bm.cull_mode = BaseMaterial3D.CULL_DISABLED
	ResourceSaver.save(bm, OUT + "bark_material.tres")
	var wm := StandardMaterial3D.new()
	wm.vertex_color_use_as_albedo = true
	wm.roughness = 0.9
	wm.cull_mode = BaseMaterial3D.CULL_DISABLED
	wm.emission_enabled = true
	wm.emission = Color(1.0, 0.6, 0.22)
	wm.emission_energy_multiplier = 0.45
	ResourceSaver.save(wm, OUT + "wood_material.tres")
	_begin()
	_stump()
	_save("stump")
	for k in T.HINGES.size():
		_begin()
		_trunk(T.HINGES[k])
		_save("trunk_%d" % k)
	_begin()
	_mound()
	_save("mound")
	quit()


func _begin() -> void:
	bark = SurfaceTool.new()
	bark.begin(Mesh.PRIMITIVE_TRIANGLES)
	wood = SurfaceTool.new()
	wood.begin(Mesh.PRIMITIVE_TRIANGLES)


func _save(n: String) -> void:
	var m := ArrayMesh.new()
	var tris := 0
	for st: SurfaceTool in ([bark] if n == "mound" else [bark, wood]):
		st.index()
		st.generate_normals()
		var a := st.commit_to_arrays()
		tris += (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	print(n, " ", tris, " tam giác, lưu ", ResourceSaver.save(m, OUT + n + ".res"))


## Bán kính thân ở độ cao y (m, từ mặt cắt) theo góc a – 5 múi vặn xoắn
func _r(a: float, y: float) -> float:
	var lob := sin(a * 5.0 + y * 0.55) * 0.6 + sin(a * 8.0 - y * 0.8) * 0.4
	return lerpf(T.R_BASE, T.R_TOP, y / T.LENGTH) * (1.0 + 0.09 * lob)


func _bark_col(a: float, y: float) -> Color:
	var lob := sin(a * 5.0 + y * 0.55) * 0.6 + sin(a * 8.0 - y * 0.8) * 0.4
	return DARK.lerp(BARK, clampf(lob * 0.55 + 0.6, 0.0, 1.0))


func _trunk(hinge: float) -> void:
	var g := []
	for i in NA + 1:
		var a := TAU * i / NA
		var s := sin(a)
		var r0 := _r(a, 0.0)
		var y0 := maxf(0.0, hinge - s * r0) * T.NOTCH_SLOPE
		var y1: float = T.LENGTH + 0.35 * sin(a * 3.0 + 1.0) + 0.2 * sin(a * 7.0)     # ngọn gãy lởm chởm
		var col := []
		for j in NH + 1:
			var y := lerpf(y0, y1, float(j) / NH)
			var r := _r(a, minf(y, T.LENGTH))
			var c := _bark_col(a, y)
			if y < y0 + 0.12 and y0 > 0.02:
				c = c.lerp(WOOD_DARK, 0.6)
			var bend := 0.13 * sin(y * 0.75) * smoothstep(0.0, 1.5, y)
			col.append([Vector3(cos(a) * r + bend, y, s * r), c])
		g.append(col)
	for i in NA:
		for j in NH:
			_quad(bark, g[i][j], g[i][j + 1], g[i + 1][j + 1], g[i + 1][j])
	# mặt đáy: nêm vát từ bản lề lên phía −Z (gỗ tươi)
	for i in NA:
		for k in 7:
			var q := []
			for e: Array in [[i, k], [i, k + 1], [i + 1, k + 1], [i + 1, k]]:
				var a: float = TAU * e[0] / NA
				var rr: float = _r(a, 0.0) * e[1] / 7.0
				var z := sin(a) * rr
				q.append([Vector3(cos(a) * rr, maxf(0.0, hinge - z) * T.NOTCH_SLOPE, z), WOOD.lerp(WOOD_DARK, 0.5 + 0.5 * sin(rr * 26.0 + a * 2.0))])
			_quad(wood, q[0], q[1], q[2], q[3])
	# ngọn gãy
	for i in NA:
		_tri(wood, g[i][NH], [Vector3(0.0, T.LENGTH - 0.35, 0.0), WOOD_DARK], g[i + 1][NH])
	# cành khô: chỉ mọc hai bên + phía +Z (lúc nằm xuống mặt trên −Z phải trống để đi)
	for b: Array in [[2.9, 0.15, 1.9, 0.2], [4.3, PI - 0.1, 2.2, 0.22], [5.6, 0.5, 1.6, 0.17], [6.6, PI - 0.5, 1.8, 0.17], [7.7, 0.1, 2.0, 0.19], [9.3, PI - 0.3, 2.3, 0.2],
			[10.8, 0.35, 2.0, 0.18], [12.3, PI - 0.1, 2.0, 0.17], [13.7, 0.2, 1.7, 0.15], [14.9, PI - 0.4, 1.5, 0.14], [16.1, 0.3, 1.3, 0.13], [17.3, PI, 1.1, 0.12]]:
		var d := Vector3(cos(b[1]), 0.55, sin(b[1])).normalized()
		var p := Vector3(cos(b[1]) * 0.45, b[0], sin(b[1]) * 0.45)
		var path := [[p, b[3]]]
		for k in 5:
			var t := (k + 1.0) / 5.0
			p += d * b[2] / 5.0
			d = (d + Vector3(sin(b[0] * 9.0 + k * 2.1) * 0.45, 0.22 * cos(k * 1.9 + b[0]), cos(b[0] * 5.0 + k) * 0.12)).normalized()
			path.append([p, b[3] * lerpf(1.0, 0.2, t)])
		_tube(path)


func _stump() -> void:
	var g := []
	for i in NA + 1:
		var a := TAU * i / NA
		var root := pow(maxf(0.0, sin(a * 6.0 + 0.7)), 1.4)
		var col := []
		for j in 9:
			var u := j / 8.0
			var y := lerpf(-0.35, T.CUT_H, u)
			var fl := pow(1.0 - clampf(y / T.CUT_H, 0.0, 1.0), 1.7)
			var r := _r(a, 0.0) + fl * (0.35 + 1.05 * root)
			col.append([Vector3(cos(a + 0.12 * fl) * r, y, sin(a + 0.12 * fl) * r), _bark_col(a, y).lerp(MOSS, fl * 0.35)])
		g.append(col)
	for i in NA:
		for j in 8:
			_quad(bark, g[i][j], g[i][j + 1], g[i + 1][j + 1], g[i + 1][j])
		for k in 7:
			var q := []
			for e: Array in [[i, k], [i, k + 1], [i + 1, k + 1], [i + 1, k]]:
				var a: float = TAU * e[0] / NA
				var rr: float = _r(a, 0.0) * e[1] / 7.0
				q.append([Vector3(cos(a) * rr, T.CUT_H, sin(a) * rr), WOOD.lerp(WOOD_DARK, 0.5 + 0.5 * sin(rr * 30.0))])
			_quad(wood, q[0], q[1], q[2], q[3])
	# rễ bật khỏi đất phía −Z và hai bên (cây đang nghiêng)
	for b: Array in [[-0.35, 1.5], [-2.75, 1.6], [-1.05, 1.1], [-2.1, 1.0], [0.4, 1.3], [2.7, 1.2]]:
		var d := Vector3(cos(b[0]), 0, sin(b[0]))
		var sd := Vector3(-d.z, 0, d.x)
		var path := []
		for k in 7:
			var t := k / 6.0
			path.append([d * (0.75 + t * b[1]) + sd * sin(t * 3.0 + b[0]) * 0.22 + Vector3.UP * (0.3 + 0.34 * sin(t * PI) - 0.55 * t * t), lerpf(0.2, 0.06, t)])
		_tube(path)


## Ụ đất chỗ ngọn cây đập xuống bờ bên kia (dốc thoải ra +Z)
func _mound() -> void:
	var c0 := Color(0.75, 0.6, 0.45)
	var c1 := Color(1.0, 0.86, 0.68)
	var n := 20
	var g := []
	for i in n + 1:
		var a := TAU * i / n
		var col := []
		for k in 6:
			var t := k / 5.0
			var w := 1.0 + 0.12 * sin(a * 5.0) + 0.08 * sin(a * 9.0 + 1.0)
			var y := 0.6 * (1.0 - t * t) - 0.12 * t + 0.05 * sin(a * 7.0 + t * 9.0) * (1.0 - t)
			col.append([Vector3(cos(a) * 1.5 * t * w, y, sin(a) * 1.75 * t * w), c0.lerp(c1, 0.5 + 0.5 * sin(a * 4.0 + t * 7.0))])
		g.append(col)
	for i in n:
		for k in 5:
			_quad(bark, g[i][k], g[i][k + 1], g[i + 1][k + 1], g[i + 1][k])


func _tube(path: Array) -> void:
	var rings := []
	for i in path.size():
		var f: Vector3 = (path[mini(i + 1, path.size() - 1)][0] - path[maxi(i - 1, 0)][0]).normalized()
		var s := f.cross(Vector3.UP if absf(f.y) < 0.9 else Vector3.RIGHT).normalized()
		var u := s.cross(f)
		var ring := []
		for k in 8:
			var a := TAU * k / 7.0
			ring.append([path[i][0] + (s * cos(a) + u * sin(a)) * path[i][1], DARK.lerp(BARK, 0.6 + 0.4 * sin(a * 2.0 + i))])
		rings.append(ring)
	for i in rings.size() - 1:
		for k in 7:
			_quad(bark, rings[i][k], rings[i + 1][k], rings[i + 1][k + 1], rings[i][k + 1])


func _quad(st: SurfaceTool, a: Array, b: Array, c: Array, d: Array) -> void:
	_tri(st, a, b, c)
	_tri(st, a, c, d)


func _tri(st: SurfaceTool, a: Array, b: Array, c: Array) -> void:
	if (b[0] - a[0]).cross(c[0] - a[0]).length_squared() < 1e-9:
		return
	for v: Array in [a, b, c]:
		st.set_color(v[1])
		st.set_smooth_group(0)
		st.add_vertex(v[0])
