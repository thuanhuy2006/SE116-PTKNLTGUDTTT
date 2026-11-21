class_name SeedFlowerModel
extends RefCounted

## Dựng hình "hoa hạt" của boss Elderroot bằng code (theo mẫu: thân xoắn, rễ tỏa, nụ nhỏ trên thân, đầu hoa
## nhiều tầng cánh nhọn quanh miệng có răng, vòng xúc tu đốt xương cong như móng vuốt). Bảng màu tím hồng
## ngoài hành tinh; thân / rễ phủ texture vỏ cây sơn tay như cây trong rừng (tô tím sẫm).
## `build(height)` trả về Dictionary: root (Node3D), head (Node3D – đầu hoa), petals (Array[Node3D] bản lề cánh,
## meta "open"/"closed" = góc), tendrils (Array[Node3D] bản lề xúc tu), mouth_mat (StandardMaterial3D phát sáng),
## mouth (Node3D – chỗ hạt bắn ra).

const BARK := "res://assets/textures/tree_bark_painted.png"


static func build(height := 3.0) -> Dictionary:
	var k := height / 3.0
	var root := Node3D.new()
	root.name = "SeedFlowerModel"
	var bark := StandardMaterial3D.new()
	bark.albedo_color = Color(0.55, 0.36, 0.55)
	bark.albedo_texture = load(BARK)
	bark.uv1_triplanar = true
	bark.uv1_world_triplanar = true
	bark.uv1_scale = Vector3.ONE * 0.6
	bark.vertex_color_use_as_albedo = true
	bark.roughness = 0.9
	var flesh := StandardMaterial3D.new()
	flesh.vertex_color_use_as_albedo = true
	flesh.roughness = 0.7
	flesh.cull_mode = BaseMaterial3D.CULL_DISABLED
	flesh.rim_enabled = true
	flesh.rim = 0.25
	flesh.rim_tint = 0.5
	var bone := StandardMaterial3D.new()
	bone.vertex_color_use_as_albedo = true
	bone.roughness = 0.55
	# --- thân xoắn chữ S
	var stem_pts := _bezier(Vector3.ZERO, Vector3(0.38, 0.9, 0.12), Vector3(-0.5, 1.7, -0.08), Vector3(0.05, 2.55, 0.05), 24)
	for i in stem_pts.size():
		stem_pts[i] *= k
	var stem_r := PackedFloat32Array()
	for i in stem_pts.size():
		var t := float(i) / (stem_pts.size() - 1)
		stem_r.append(lerpf(0.26, 0.11, pow(t, 0.8)) * k)
	root.add_child(_tube_mi(stem_pts, stem_r, 9, bark, Color(0.75, 0.6, 0.75), Color(0.85, 0.7, 0.85), 0.03 * k, 3.0))
	# --- rễ tỏa ra quanh gốc (rễ chính + nhánh)
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for i in 9:
		var a := TAU * i / 9.0 + rng.randf_range(-0.2, 0.2)
		var dir := Vector3(cos(a), 0, sin(a))
		var L := rng.randf_range(1.1, 1.6) * k
		var p0 := Vector3(0, 0.3 * k, 0) + dir * 0.12 * k
		var pts := _bezier(p0, p0 + dir * L * 0.35 + Vector3(0, 0.05, 0) * k, p0 + dir * L * 0.7 + Vector3(0, -0.25, 0) * k + dir.cross(Vector3.UP) * rng.randf_range(-0.3, 0.3) * k, p0 + dir * L + Vector3(0, -0.32, 0) * k, 10)
		var rr := PackedFloat32Array()
		for j in pts.size():
			rr.append(lerpf(0.11, 0.015, float(j) / (pts.size() - 1)) * k)
		root.add_child(_tube_mi(pts, rr, 6, bark, Color(0.7, 0.55, 0.7), Color(0.6, 0.45, 0.6), 0.0, 0.0))
		# nhánh phụ
		var m := pts[5]
		var d2 := dir.rotated(Vector3.UP, rng.randf_range(0.5, 0.9) * (1 if i % 2 == 0 else -1))
		var p2 := _bezier(m, m + d2 * 0.25 * k, m + d2 * 0.45 * k + Vector3(0, -0.15, 0) * k, m + d2 * 0.6 * k + Vector3(0, -0.2, 0) * k, 6)
		var r2 := PackedFloat32Array()
		for j in p2.size():
			r2.append(lerpf(0.05, 0.01, float(j) / (p2.size() - 1)) * k)
		root.add_child(_tube_mi(p2, r2, 5, bark, Color(0.7, 0.55, 0.7), Color(0.6, 0.45, 0.6), 0.0, 0.0))
	# --- nụ nhỏ trên thân
	var bud := Node3D.new()
	bud.position = stem_pts[13] + Vector3(0.22, 0.05, 0.12) * k
	root.add_child(bud)
	var bud_stalk := PackedVector3Array([stem_pts[13] - bud.position, Vector3(0, -0.04, 0) * k])
	bud.add_child(_tube_mi(bud_stalk, PackedFloat32Array([0.04 * k, 0.03 * k]), 5, bark, Color(0.7, 0.55, 0.7), Color(0.7, 0.55, 0.7), 0.0, 0.0))
	for j in 4:
		var h := Node3D.new()
		h.rotation = Vector3(-1.2, TAU * j / 4.0, 0)
		bud.add_child(h)
		var pm := MeshInstance3D.new()
		pm.mesh = _petal_mesh(0.22 * k, 0.11 * k, 0.4, Color(0.26, 0.12, 0.3), Color(0.58, 0.46, 0.64))
		pm.material_override = flesh
		h.add_child(pm)
	# --- đầu hoa (nghiêng nhẹ về phía camera – phía nam +Z)
	var head := Node3D.new()
	head.name = "Head"
	head.position = stem_pts[stem_pts.size() - 1]
	head.rotation.x = 0.35
	root.add_child(head)
	var petals: Array[Node3D] = []
	# 3 tầng cánh: ngoài to, mở rộng – trong nhỏ, dựng hơn
	# tím than → tím xám nhạt ở chóp (dịu, không chói)
	var layers := [[12, 1.25, 0.42, 1.62, -0.25, Color(0.24, 0.12, 0.28), Color(0.6, 0.5, 0.68)],
		[10, 0.95, 0.36, 1.15, 0.35, Color(0.28, 0.13, 0.32), Color(0.66, 0.54, 0.72)],
		[8, 0.62, 0.28, 0.6, 0.85, Color(0.32, 0.14, 0.34), Color(0.72, 0.58, 0.76)]]
	for li in layers.size():
		var L: Array = layers[li]
		for i in int(L[0]):
			var yaw := TAU * i / float(L[0]) + li * 0.31
			var pivot := Node3D.new()
			pivot.rotation.y = yaw
			pivot.position.y = 0.04 * li * k
			head.add_child(pivot)
			var hinge := Node3D.new()
			pivot.add_child(hinge)
			var open := -(PI * 0.5 - float(L[3]))      # góc ngẩng khi xòe
			var closed := -1.45 + 0.1 * li
			hinge.set_meta("open", open)
			hinge.set_meta("closed", closed)
			hinge.rotation.x = open
			hinge.position = Vector3(0, 0, 0.18 * k)
			var pm := MeshInstance3D.new()
			pm.mesh = _petal_mesh(float(L[1]) * k, float(L[2]) * k, float(L[4]), L[5], L[6])
			pm.material_override = flesh
			hinge.add_child(pm)
			petals.append(hinge)
	# --- miệng + răng
	var mouth := Node3D.new()
	mouth.name = "Mouth"
	mouth.position.y = 0.08 * k
	head.add_child(mouth)
	var mouth_mat := StandardMaterial3D.new()
	mouth_mat.albedo_color = Color(0.2, 0.02, 0.16)
	mouth_mat.emission_enabled = true
	mouth_mat.emission = Color(0.55, 0.15, 0.6)
	mouth_mat.emission_energy_multiplier = 0.7
	var throat := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.2 * k
	sm.height = 0.24 * k
	sm.radial_segments = 12
	sm.rings = 6
	throat.mesh = sm
	throat.material_override = mouth_mat
	mouth.add_child(throat)
	var tooth_mat := StandardMaterial3D.new()
	tooth_mat.albedo_color = Color(0.95, 0.9, 0.82)
	tooth_mat.roughness = 0.4
	for i in 12:
		var a := TAU * i / 12.0
		var t := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.0
		cm.bottom_radius = 0.035 * k
		cm.height = 0.16 * k * (1.0 if i % 2 == 0 else 0.7)
		cm.radial_segments = 5
		t.mesh = cm
		t.material_override = tooth_mat
		t.position = Vector3(cos(a), 0, sin(a)) * 0.24 * k + Vector3(0, 0.06 * k, 0)
		# nghiêng mũi răng vào trong
		t.rotation = Vector3(-sin(a) * 0.7, 0, cos(a) * 0.7)
		mouth.add_child(t)
	# --- xúc tu đốt xương móc câu quanh đầu hoa
	var tendrils: Array[Node3D] = []
	for i in 10:
		var a := TAU * i / 10.0 + 0.16
		var pivot := Node3D.new()
		pivot.rotation.y = a
		head.add_child(pivot)
		var hinge := Node3D.new()
		hinge.position = Vector3(0, -0.05 * k, 0.3 * k)
		pivot.add_child(hinge)
		var sc := rng.randf_range(0.85, 1.15)
		var up := rng.randf_range(0.7, 1.25)
		# vươn ra ngoài rồi cong lên, móc chóp quặp vào trong như móng vuốt
		var tp := _bezier(Vector3.ZERO, Vector3(0, 0.05, 1.0) * k * sc, Vector3(0, 1.1 * up, 1.75) * k * sc, Vector3(0, 1.3 * up, 1.15) * k * sc, 24)
		var tr := PackedFloat32Array()
		for j in tp.size():
			var t := float(j) / (tp.size() - 1)
			var base := lerpf(0.065, 0.012, pow(t, 0.9)) * k
			# đốt xương: phình nhẹ ở khớp
			var joint := 1.0 + 0.45 * pow(maxf(0.0, cos(t * PI * 9.0)), 6.0)
			tr.append(base * joint)
		hinge.add_child(_tube_mi(tp, tr, 6, bone, Color(0.55, 0.5, 0.6), Color(0.78, 0.74, 0.8), 0.0, 0.0))
		hinge.set_meta("open", 0.0)
		hinge.set_meta("closed", -0.9)
		tendrils.append(hinge)
	return {"root": root, "head": head, "petals": petals, "tendrils": tendrils, "mouth_mat": mouth_mat, "mouth": mouth}


## Hạt (quả hạt hình giọt, vỏ tím sẫm có gân phát sáng hồng) – dùng cho hạt bắn lên và hạt rơi xuống.
## Mũi nhọn hướng −Y (rơi xuống); hạt bay lên thì xoay ngược lại.
static func seed_node(size := 1.0) -> Node3D:
	var n := Node3D.new()
	n.name = "Seed"
	var husk := StandardMaterial3D.new()
	husk.albedo_color = Color(0.35, 0.1, 0.38)
	husk.roughness = 0.5
	husk.rim_enabled = true
	husk.rim = 0.6
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color(0.8, 0.55, 0.9)
	glow.emission_enabled = true
	glow.emission = Color(0.7, 0.3, 0.85)
	glow.emission_energy_multiplier = 1.8
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var body := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.24 * size
	sm.height = 0.62 * size
	sm.radial_segments = 10
	sm.rings = 6
	body.mesh = sm
	body.material_override = husk
	n.add_child(body)
	var tip := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.16 * size
	cm.bottom_radius = 0.0
	cm.height = 0.3 * size
	cm.radial_segments = 8
	tip.mesh = cm
	tip.material_override = husk
	tip.position.y = -0.36 * size
	n.add_child(tip)
	for i in 5:
		var a := TAU * i / 5.0
		var vein := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.05, 0.5, 0.05) * size
		vein.mesh = bm
		vein.material_override = glow
		vein.position = Vector3(cos(a), 0, sin(a)) * 0.215 * size
		n.add_child(vein)
	var cap := MeshInstance3D.new()
	var cs := SphereMesh.new()
	cs.radius = 0.1 * size
	cs.height = 0.2 * size
	cap.mesh = cs
	cap.material_override = glow
	cap.position.y = 0.3 * size
	n.add_child(cap)
	return n


static func _bezier(a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: int) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in n:
		var t := float(i) / (n - 1)
		var u := 1.0 - t
		out.append(a * u * u * u + b * 3.0 * u * u * t + c * 3.0 * u * t * t + d * t * t * t)
	return out


## Ống dọc theo `pts` (khung song song), bán kính `radii`; màu đỉnh chạy c0 → c1 theo chiều dài;
## `ridge` > 0: gân xoắn (biên độ ridge, `twist` vòng xoắn trên cả chiều dài)
static func _tube_mi(pts: PackedVector3Array, radii: PackedFloat32Array, sides: int, mat: Material, c0: Color, c1: Color, ridge: float, twist: float) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := pts.size()
	var t0 := (pts[1] - pts[0]).normalized()
	var nrm := t0.cross(Vector3.RIGHT if absf(t0.dot(Vector3.RIGHT)) < 0.9 else Vector3.FORWARD).normalized()
	var rings: Array = []
	var prev_t := t0
	for i in n:
		var tan := (pts[mini(i + 1, n - 1)] - pts[maxi(i - 1, 0)]).normalized()
		# vận chuyển song song khung
		var axis := prev_t.cross(tan)
		if axis.length() > 0.0001:
			nrm = nrm.rotated(axis.normalized(), prev_t.angle_to(tan))
		prev_t = tan
		var bin := tan.cross(nrm).normalized()
		var ring: Array = []
		var f := float(i) / (n - 1)
		for s in sides + 1:
			var a := TAU * s / sides
			var r := radii[i]
			if ridge > 0.0:
				r += ridge * sin(a * 3.0 + f * TAU * twist)
			var dirv := nrm * cos(a) + bin * sin(a)
			ring.append([pts[i] + dirv * r, dirv])
		rings.append(ring)
	for i in n - 1:
		var f0 := float(i) / (n - 1)
		var f1 := float(i + 1) / (n - 1)
		for s in sides:
			var a: Array = rings[i][s]
			var b: Array = rings[i][s + 1]
			var c: Array = rings[i + 1][s]
			var d: Array = rings[i + 1][s + 1]
			for v in [[a, f0], [c, f1], [b, f0], [b, f0], [c, f1], [d, f1]]:
				st.set_color(c0.lerp(c1, v[1]))
				st.set_normal(v[0][1])
				st.add_vertex(v[0][0])
	# chóp nhọn ở đầu cuối
	var tip := pts[n - 1] + (pts[n - 1] - pts[n - 2]).normalized() * radii[n - 1] * 3.0
	for s in sides:
		var a: Array = rings[n - 1][s]
		var b: Array = rings[n - 1][s + 1]
		for v in [a[0], tip, b[0]]:
			st.set_color(c1)
			st.set_normal((v - pts[n - 1]).normalized())
			st.add_vertex(v)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	return mi


## Cánh hoa nhọn: gốc ở (0,0,0), dài theo +Z, cong ngửa lên (+Y) về phía chóp, lòng cánh lõm; `curl` = độ cong
static func _petal_mesh(length: float, width: float, curl: float, base_col: Color, tip_col: Color) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nu := 10
	var nv := 6
	var grid: Array = []
	for i in nu + 1:
		var u := float(i) / nu
		var w := width * pow(sin(PI * clampf(u * 0.95 + 0.05, 0.0, 1.0)), 0.8) * (1.0 - 0.85 * pow(u, 3.0))
		var row: Array = []
		for j in nv + 1:
			var v := float(j) / nv * 2.0 - 1.0
			var z := u * length
			var y := curl * length * 0.35 * u * u + absf(v) * absf(v) * w * 0.35
			# chóp hất ra ngoài một chút
			y -= 0.12 * length * pow(u, 4.0) * curl
			row.append(Vector3(v * w, y, z))
		grid.append(row)
	for i in nu:
		for j in nv:
			var a: Vector3 = grid[i][j]
			var b: Vector3 = grid[i][j + 1]
			var c: Vector3 = grid[i + 1][j]
			var d: Vector3 = grid[i + 1][j + 1]
			var n1 := (c - a).cross(b - a).normalized()
			if n1.y < 0.0:
				n1 = -n1
			var cu0 := base_col.lerp(tip_col, pow(float(i) / nu, 0.7))
			var cu1 := base_col.lerp(tip_col, pow(float(i + 1) / nu, 0.7))
			# gân giữa sẫm hơn
			for vv in [[a, cu0, j], [c, cu1, j], [b, cu0, j + 1], [b, cu0, j + 1], [c, cu1, j], [d, cu1, j + 1]]:
				var vein := 1.0 - 0.25 * maxf(0.0, 1.0 - absf(float(vv[2]) / nv * 2.0 - 1.0) * 4.0)
				var col: Color = vv[1]
				st.set_color(Color(col.r * vein, col.g * vein, col.b * vein))
				st.set_normal(n1)
				st.add_vertex(vv[0])
	return st.commit()
