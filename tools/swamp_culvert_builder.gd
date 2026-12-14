class_name SwampCulvertBuilder
extends RefCounted

## Miệng cống đá cổ cho cửa xả đảo ② (thay khung gỗ của `DrainDebris`) – dựng bằng code, cùng style đá map Rừng
## (`jungle/rock/rock_moss_material.tres`: màu đá = màu đỉnh, rêu phủ mặt hướng lên). Chạy `tools/build_swamp_culvert.gd`
## (File → Run, headless được) → `assets/models/swamp/props/culvert.tscn`:
## - `Stones`: tường đầu cống xếp đá hộc từng viên (mặt hơi phồng, góc vát lệch) + vòm cuốn đá nêm + 2 tường cánh kè
##   lạch dẫn nước phía trước, thấp dần + hàng đá mũ. `Backing`: lớp vữa sẫm lấp kẽ đá (khoét lỗ vòm).
## - `Tunnel`: lòng cống tối sâu dần (`TUNNEL_LEN`), `Grate`: song chắn gỗ (texture gỗ map Rừng – `wood.gdshader`) cắm
##   trong lòng vòm, 2 thanh ngang buộc dây.
## Gốc = chân vòm (giữa miệng cống, ngang mặt nước Vừa); trục +z = vào trong bờ (nước trong chảo chảy vào cống); mặt
## tường quay về −z.

const OUT := "res://assets/models/swamp/props/culvert.tscn"
const R := SwampShapes.CULVERT_R            ## bán kính lòng vòm
const SPRING := 0.35       ## độ cao chân vòm so với gốc (mặt nước)
const FOOT := -0.9         ## đáy tường (chìm dưới nước)
const WALL_W := 5.4
const WALL_TOP := SwampShapes.CULVERT_WALL_TOP
const RING := SwampShapes.CULVERT_RING         ## bề dày đá nêm vòm cuốn
const WING_DEG := 65.0       ## góc quay tường cánh: chĩa ra PHÍA TRƯỚC (về ao), xòe ra ngoài 25° – kè 2 bờ lạch dẫn nước vào cống
const WING_LEN := 2.6
const DEPTH := 0.55        ## bề dày tường (đá thò ra trước mặt vữa)
const TUNNEL_LEN := 1.6       ## lòng cống ngắn, cuối bịt đen (đất đắp ngay sau – xem SwampBuilder._apply_drain_berms)
const PAVE_W := SwampShapes.CULVERT_PAVE_W          ## nửa bề rộng sàn đá lát trên nóc cống (che chỗ đất trũng dưới nóc)
const PAVE_LEN := SwampShapes.CULVERT_PAVE_LEN         ## sàn đá lát kéo từ sau tường đầu tới đây (z)

static var _rng := RandomNumberGenerator.new()


static func build() -> Error:
	_rng.seed = 1902
	var root := Node3D.new()
	root.name = "Culvert"
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_headwall(st)
	_arch(st)
	for side: float in [-1.0, 1.0]:
		_wing(st, side)
	_paving(st)
	st.generate_normals()
	_add_mesh(root, "Stones", st.commit(), load("res://assets/models/jungle/rock/rock_moss_material.tres"))
	_add_mesh(root, "Backing", _backing(), _flat(Color(0.16, 0.16, 0.13)))
	var tm := _flat(Color(1, 1, 1))
	tm.vertex_color_use_as_albedo = true
	tm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_add_mesh(root, "Tunnel", _tunnel(), tm)
	var grate := Node3D.new()
	grate.name = "Grate"
	root.add_child(grate)
	_add_mesh(grate, "Bars", _grate(), _wood())
	_add_mesh(grate, "Rope", _rope(), _flat(Color(0.55, 0.45, 0.3)))
	_own(root, root)
	var ps := PackedScene.new()
	ps.pack(root)
	var err := ResourceSaver.save(ps, OUT)
	root.free()
	print("Cống đá: ", OUT, " ", err)
	return err


# ------------------------------------------------------------------ đá

## Viên đá hộc: hộp `size` tâm `c`, 8 góc vát lệch ngẫu nhiên, mặt trước phồng (đỉnh giữa nhô ra), màu xám lệch tông.
## `basis` xoay viên đá (đá nêm vòm). Màu đỉnh .a = độ phủ rêu (shader rock_moss).
static func _stone(st: SurfaceTool, c: Vector3, size: Vector3, b := Basis.IDENTITY, moss := 0.6) -> void:
	var h := size * 0.5
	# xám đá ấm (ngả be / ô liu nhẹ), sáng tối lệch từng viên
	var g := _rng.randf_range(0.4, 0.62)
	var warm := _rng.randf_range(0.0, 1.0)
	var col := Color(g * lerpf(1.0, 1.08, warm), g * lerpf(1.0, 1.02, warm), g * lerpf(0.94, 0.82, warm), moss * _rng.randf_range(0.6, 1.0))
	var p: Array[Vector3] = []
	for i in 8:
		var s := Vector3(-1 if i & 1 == 0 else 1, -1 if i & 2 == 0 else 1, -1 if i & 4 == 0 else 1)
		var cut := Vector3(_rng.randf_range(0.0, 0.07), _rng.randf_range(0.0, 0.07), 0.0)
		p.append(c + b * Vector3(s.x * (h.x - cut.x), s.y * (h.y - cut.y), s.z * h.z))
	var front := c + b * Vector3(_rng.randf_range(-0.05, 0.05), _rng.randf_range(-0.05, 0.05), -h.z - _rng.randf_range(0.05, 0.11))
	st.set_color(col)
	# mặt trước (z−): 4 tam giác quanh đỉnh phồng
	var f := [p[0], p[1], p[3], p[2]]
	for k in 4:
		_tri(st, f[k], f[(k + 1) % 4], front)
	# 4 mặt bên + mặt sau
	_quad(st, p[1], p[5], p[7], p[3])
	_quad(st, p[4], p[0], p[2], p[6])
	_quad(st, p[2], p[3], p[7], p[6])
	_quad(st, p[4], p[5], p[1], p[0])
	_quad(st, p[5], p[4], p[6], p[7])


static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	_tri(st, a, b, c)
	_tri(st, a, c, d)


## khoảng cách tới lỗ vòm (lòng + vòng đá nêm) – < 0 là nằm trong
static func _in_arch(x: float, y: float, pad: float) -> bool:
	if y < SPRING:
		return absf(x) < R + pad
	return Vector2(x, y - SPRING).length() < R + pad


static func _headwall(st: SurfaceTool) -> void:
	var y := FOOT
	var row := 0
	while y < WALL_TOP - 0.05:
		var hgt := minf(_rng.randf_range(0.3, 0.42), WALL_TOP - y)
		var x := -WALL_W * 0.5 - (0.2 if row % 2 else 0.0)
		while x < WALL_W * 0.5:
			var w := _rng.randf_range(0.42, 0.78)
			var x1 := minf(x + w, WALL_W * 0.5)
			var cx := (x + x1) * 0.5
			var cy := y + hgt * 0.5
			if x1 - x > 0.18 and not _in_arch(cx, cy, RING + 0.02) and not _in_arch(clampf(0.0, x, x1), cy, RING - 0.12):
				# viên ở hàng trên cùng là đá mũ: dày hơn, nhô ra
				var top := y + hgt >= WALL_TOP - 0.06
				_stone(st, Vector3(cx, cy, -0.04 if top else 0.0), Vector3(x1 - x - 0.04, hgt - 0.04, DEPTH + (0.14 if top else 0.0)), Basis.IDENTITY, 1.0 if top else 0.55)
			x = x1
		y += hgt
		row += 1
	# lấp chỗ trống giữa hàng đá và vòng đá nêm bằng đá nhỏ
	for i in 70:
		var px := _rng.randf_range(-R - RING - 0.45, R + RING + 0.45)
		var py := _rng.randf_range(SPRING, SPRING + R + RING + 0.45)
		var d := Vector2(px, py - SPRING).length()
		if d > R + RING + 0.02 and d < R + RING + 0.32:
			_stone(st, Vector3(px, py, 0.02), Vector3(0.22, 0.2, DEPTH - 0.1), Basis(Vector3.BACK, _rng.randf_range(-0.4, 0.4)))


static func _arch(st: SurfaceTool) -> void:
	# đá nêm vòm cuốn (11 viên) + đá chân vòm 2 bên xuống tới mặt nước / dưới nước
	var n := 11
	for i in n:
		var a := PI * (i + 0.5) / n
		var r := R + RING * 0.5
		var c := Vector3(cos(a) * r, SPRING + sin(a) * r, -0.06)
		var w := PI * (R + RING * 0.5) / n - 0.035
		_stone(st, c, Vector3(RING, w, DEPTH + 0.12), Basis(Vector3.BACK, a), 0.9)
	for side: float in [-1.0, 1.0]:
		var y := SPRING
		while y > FOOT + 0.1:
			var hgt := _rng.randf_range(0.36, 0.48)
			_stone(st, Vector3(side * (R + RING * 0.5), y - hgt * 0.5, -0.06), Vector3(RING + 0.04, hgt - 0.04, DEPTH + 0.12), Basis.IDENTITY, 0.5)
			y -= hgt


## tường cánh kè 2 bờ lạch trước miệng cống (chĩa về phía ao, xòe 25°), thấp dần về cuối (bám theo bờ dốc)
static func _wing(st: SurfaceTool, side: float) -> void:
	var b := Basis(Vector3.UP, side * deg_to_rad(WING_DEG))
	var o := Vector3(side * WALL_W * 0.5, 0, 0.05)
	var length := WING_LEN
	var y := FOOT
	var row := 0
	while true:
		var hgt := _rng.randf_range(0.3, 0.4)
		var u := 0.0 if row % 2 == 0 else 0.25
		var any := false
		while u < length:
			var w := _rng.randf_range(0.45, 0.75)
			var u1 := minf(u + w, length)
			var cu := (u + u1) * 0.5
			# đỉnh tường cánh hạ dần từ WALL_TOP − 0.25 xuống 0.6 ở cuối
			var top := lerpf(WALL_TOP - 0.2, 0.55, cu / length)
			if y + hgt * 0.5 < top and u1 - u > 0.2:
				any = true
				var cap := y + hgt > top - 0.05
				_stone(st, o + b * Vector3(side * cu, y + hgt * 0.5, 0), Vector3(u1 - u - 0.04, hgt - 0.04, DEPTH * 0.9), b, 1.0 if cap else 0.55)
			u = u1
		if not any:
			break
		y += hgt
		row += 1


## sàn đá lát phẳng trên nóc cống, mặt ngang đỉnh gò đắp (WALL_TOP − 0,16), từ sau đá mũ tới PAVE_LEN
static func _paving(st: SurfaceTool) -> void:
	var z := DEPTH * 0.5 + 0.05
	while z < PAVE_LEN:
		var dz := minf(_rng.randf_range(0.45, 0.7), PAVE_LEN - z)
		var x := -PAVE_W - _rng.randf_range(0.0, 0.25)
		while x < PAVE_W:
			var w := _rng.randf_range(0.45, 0.8)
			var x1 := minf(x + w, PAVE_W)
			_stone(st, Vector3((x + x1) * 0.5, WALL_TOP - 0.16 - 0.14 + _rng.randf_range(-0.03, 0.03), z + dz * 0.5), Vector3(x1 - x - 0.04, dz - 0.05, 0.28), Basis(Vector3.RIGHT, PI * 0.5), 1.0)
			x = x1
		z += dz


# ------------------------------------------------------------------ vữa, lòng cống, song chắn

static func _backing() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var s := 0.1
	var z := 0.2
	var nx := int(WALL_W / s)
	var y := FOOT
	while y < WALL_TOP - 0.05:
		for i in nx:
			var x := -WALL_W * 0.5 + i * s
			if _in_arch(x + s * 0.5, y + s * 0.5, -0.02):
				continue
			_quad(st, Vector3(x, y, z), Vector3(x + s, y, z), Vector3(x + s, y + s, z), Vector3(x, y + s, z))
		y += s
	# vữa sau tường cánh
	for side: float in [-1.0, 1.0]:
		var b := Basis(Vector3.UP, side * deg_to_rad(WING_DEG))
		var o := Vector3(side * WALL_W * 0.5, 0, 0.05)
		for k in 13:
			var u0 := k * 0.2
			var u1 := u0 + 0.2
			var t0 := lerpf(WALL_TOP - 0.25, 0.5, u0 / 2.6)
			var t1 := lerpf(WALL_TOP - 0.25, 0.5, u1 / 2.6)
			var a := o + b * Vector3(side * u0, FOOT, 0.2)
			var c := o + b * Vector3(side * u1, FOOT, 0.2)
			var q := [a, c, o + b * Vector3(side * u1, t1, 0.2), o + b * Vector3(side * u0, t0, 0.2)]
			if side > 0:
				_quad(st, q[0], q[1], q[2], q[3])
			else:
				_quad(st, q[1], q[0], q[3], q[2])
	st.generate_normals()
	return st.commit()


## lòng cống: vòm bán trụ + 2 vách đứng + đáy, tối dần theo độ sâu (màu đỉnh, unshaded) – nhìn như hang sâu
static func _tunnel() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 14
	var rings := 6
	var prof: Array[Vector2] = [Vector2(-R, FOOT)]
	for i in segs + 1:
		var a := PI - PI * i / segs
		prof.append(Vector2(cos(a) * R, SPRING + sin(a) * R))
	prof.append(Vector2(R, FOOT))
	for k in rings:
		var z0 := 0.05 + TUNNEL_LEN * k / rings
		var z1 := 0.05 + TUNNEL_LEN * (k + 1) / rings
		var c0 := _tcol(float(k) / rings)
		var c1 := _tcol(float(k + 1) / rings)
		for i in prof.size() - 1:
			var p := prof[i]
			var q := prof[i + 1]
			st.set_color(c0)
			st.add_vertex(Vector3(p.x, p.y, z0))
			st.set_color(c1)
			st.add_vertex(Vector3(p.x, p.y, z1))
			st.set_color(c1)
			st.add_vertex(Vector3(q.x, q.y, z1))
			st.set_color(c0)
			st.add_vertex(Vector3(p.x, p.y, z0))
			st.set_color(c1)
			st.add_vertex(Vector3(q.x, q.y, z1))
			st.set_color(c0)
			st.add_vertex(Vector3(q.x, q.y, z0))
	# vách bịt cuối hầm (đen)
	st.set_color(Color(0.01, 0.012, 0.01))
	var ze := 0.05 + TUNNEL_LEN
	for i in range(1, prof.size() - 1):
		st.add_vertex(Vector3(0, FOOT, ze))
		st.add_vertex(Vector3(prof[i].x, prof[i].y, ze))
		st.add_vertex(Vector3(prof[i + 1].x, prof[i + 1].y, ze))
	return st.commit()


static func _tcol(t: float) -> Color:
	var v := lerpf(0.13, 0.01, pow(t, 0.55))
	return Color(v * 0.95, v, v * 0.82)


## song gỗ đứng cắm trong lòng vòm (cách mặt tường 0,25 m vào trong), đầu trên chạm vòm; 2 thanh ngang
static func _grate() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var z := 0.28
	var n := 8
	for i in n:
		var x := -R + (i + 0.5) * 2.0 * R / n + _rng.randf_range(-0.03, 0.03)
		var top := SPRING + sqrt(maxf(R * R - x * x, 0.0)) - 0.02
		var lean := _rng.randf_range(-0.04, 0.04)
		_beam(st, Vector3(x + lean, FOOT + 0.1, z), Vector3(x - lean, top, z + _rng.randf_range(-0.03, 0.03)), _rng.randf_range(0.055, 0.075))
	for yy: float in [SPRING - 0.25, SPRING + 0.55]:
		var hw := sqrt(maxf(R * R - maxf(yy - SPRING, 0.0) ** 2, 0.0)) - 0.02
		_beam(st, Vector3(-hw, yy, z - 0.1), Vector3(hw, yy + _rng.randf_range(-0.05, 0.05), z - 0.1), 0.065)
	st.generate_normals()
	return st.commit()


## dây buộc ở chỗ thanh ngang bắt chéo song đứng
static func _rope() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 8
	for yy: float in [SPRING - 0.25, SPRING + 0.55]:
		for i in n:
			if i % 2 == 1:
				continue
			var x := -R + (i + 0.5) * 2.0 * R / n
			if Vector2(x, maxf(yy - SPRING, 0.0)).length() > R - 0.1:
				continue
			for k in 3:
				var dy := (k - 1) * 0.035
				_beam(st, Vector3(x - 0.09, yy + dy - 0.05, 0.16), Vector3(x + 0.09, yy + dy + 0.05, 0.16), 0.018, 5)
	st.generate_normals()
	return st.commit()


## thanh gỗ tròn 6 cạnh từ a tới b, bán kính r; UV: u quanh thân, v theo chiều dài (mét)
static func _beam(st: SurfaceTool, a: Vector3, b: Vector3, r: float, sides := 6) -> void:
	var d := (b - a).normalized()
	var x := d.cross(Vector3.FORWARD if absf(d.z) < 0.9 else Vector3.UP).normalized()
	var y := d.cross(x)
	var length := a.distance_to(b)
	for i in sides:
		var a0 := TAU * i / sides
		var a1 := TAU * (i + 1) / sides
		var n0 := x * cos(a0) + y * sin(a0)
		var n1 := x * cos(a1) + y * sin(a1)
		var u0 := float(i) / sides
		var u1 := float(i + 1) / sides
		var v := [[a + n0 * r, Vector2(u0, 0)], [b + n0 * r, Vector2(u0, length)], [b + n1 * r, Vector2(u1, length)], [a + n1 * r, Vector2(u1, 0)]]
		for t in [0, 2, 1, 0, 3, 2]:
			st.set_uv(v[t][1])
			st.add_vertex(v[t][0])


# ------------------------------------------------------------------ vật liệu, lưu

static func _wood() -> Material:
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/wood.gdshader")
	m.set_shader_parameter(&"wood_texture", load("res://assets/textures/wood_texture.png"))
	m.set_shader_parameter(&"uv_scale", Vector2(0.35, 1.0))
	m.set_shader_parameter(&"rotate_uv_90", true)
	m.set_shader_parameter(&"simplify_blur", 1.5)
	m.set_shader_parameter(&"saturation", 0.6)
	m.set_shader_parameter(&"brightness", 0.72)
	return m


static func _flat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 1.0
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


static func _add_mesh(parent: Node3D, nm: String, mesh: Mesh, mat: Material) -> void:
	# mesh lưu riêng (.res nhị phân nén) – scene nhẹ
	var path := OUT.get_base_dir() + "/culvert_" + nm.to_lower() + ".res"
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
