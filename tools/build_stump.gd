extends SceneTree

## Dựng model gốc cây (dùng cùng vân gỗ với khúc gỗ `assets/models/jungle/wood/wood.tscn`).
## Chạy: godot --headless --path . --script res://tools/build_stump.gd
## Ghi ra assets/models/jungle/stump/: vật liệu vỏ / mặt cắt, mesh 3 cỡ (small, medium, large) và scene tương ứng.
## Thân: hình trụ hơi thuôn, chân loe ra thành các rễ bám đất, mặt cắt trên hơi nghiêng + răng cưa nhẹ.
## Mặt cắt dùng shader vòng tuổi `assets/shaders/stump_top.gdshader`.

const DIR := "res://assets/models/jungle/stump/"
const WOOD_SHADER := "res://assets/shaders/wood.gdshader"
const WOOD_TEX := "res://assets/textures/wood_texture.png"
const TOP_SHADER := "res://assets/shaders/stump_top.gdshader"
const SEG := 28
## Mật độ vân vỏ giống khúc gỗ (khúc gỗ dài 2 m, chu vi ~2,5 m)
const UV_U := 2.0
const UV_V := 2.5

## tên, bán kính đỉnh, cao, số rễ, độ dài rễ, độ nghiêng mặt cắt, seed
const VARIANTS := [
	["small", 0.32, 0.42, 3, 0.45, 0.10, 11],
	["medium", 0.45, 0.6, 4, 0.5, 0.08, 23],
	["large", 0.62, 0.78, 5, 0.55, 0.12, 37],
]
## Các tầng thân theo tỉ lệ chiều cao (chân cắm xuống đất 0,15 H)
const LEVELS := [-0.15, 0.0, 0.12, 0.26, 0.4, 0.55, 0.78, 1.0]

var _done := false


func _process(_d: float) -> bool:
	if _done:
		return true
	_done = true
	DirAccess.make_dir_recursive_absolute(DIR)
	var bark := ShaderMaterial.new()
	bark.shader = load(WOOD_SHADER)
	bark.set_shader_parameter("wood_texture", load(WOOD_TEX))
	bark.set_shader_parameter("uv_scale", Vector2(1, 1))
	bark.set_shader_parameter("rotate_uv_90", true)
	bark.set_shader_parameter("simplify_blur", 1.5)
	bark.set_shader_parameter("saturation", 0.9)
	bark.set_shader_parameter("brightness", 0.95)
	ResourceSaver.save(bark, DIR + "stump_bark_material.tres")
	bark = load(DIR + "stump_bark_material.tres")
	var top := ShaderMaterial.new()
	top.shader = load(TOP_SHADER)
	ResourceSaver.save(top, DIR + "stump_top_material.tres")
	top = load(DIR + "stump_top_material.tres")
	for v in VARIANTS:
		var mesh := _build_mesh(v, bark, top)
		var mpath: String = DIR + "stump_%s_mesh.tres" % v[0]
		ResourceSaver.save(mesh, mpath)
		var root := Node3D.new()
		root.name = "Stump" + String(v[0]).capitalize()
		var mi := MeshInstance3D.new()
		mi.name = "Mesh"
		mi.mesh = load(mpath)
		root.add_child(mi)
		mi.owner = root
		# Va chạm: trụ bao thân (rễ thấp sát đất, không cần va chạm) – Lợn rừng đâm vào thì choáng
		var body := StaticBody3D.new()
		body.name = "Body"
		root.add_child(body)
		body.owner = root
		var cs := CollisionShape3D.new()
		cs.name = "Shape"
		var cyl := CylinderShape3D.new()
		cyl.radius = float(v[1]) * 1.08
		cyl.height = float(v[2]) * 1.05
		cs.shape = cyl
		cs.position.y = cyl.height / 2.0
		body.add_child(cs)
		cs.owner = root
		var ps := PackedScene.new()
		ps.pack(root)
		ResourceSaver.save(ps, DIR + "stump_%s.tscn" % v[0])
		root.free()
		print("Đã dựng stump_%s" % v[0])
	quit()
	return false


const ROOT_SIDES := 6
const ROOT_STEPS := 5


## Thêm 1 rễ vào `st` (đỉnh bắt đầu từ chỉ số `base`), trả về số đỉnh đã thêm.
func _add_root(st: SurfaceTool, base: int, ang: float, R: float, H: float, length: float, rng: RandomNumberGenerator) -> int:
	var dir := Vector3(cos(ang), 0, sin(ang))
	var side := Vector3(-dir.z, 0, dir.x)
	var p0 := dir * R * 0.55 + Vector3(0, H * 0.28, 0)
	var p1 := dir * R * 1.15 + Vector3(0, H * 0.04, 0) + side * rng.randf_range(-0.08, 0.08)
	var p2 := dir * (R + length * R * 1.6) + Vector3(0, -0.06, 0) + side * rng.randf_range(-0.2, 0.2) * R
	var r0 := R * rng.randf_range(0.32, 0.4)
	var r1 := R * 0.1
	var n := 0
	for k in ROOT_STEPS + 1:
		var t := float(k) / ROOT_STEPS
		var c := p0.lerp(p1, t).lerp(p1.lerp(p2, t), t)
		var tan := (2.0 * (1.0 - t) * (p1 - p0) + 2.0 * t * (p2 - p1)).normalized()
		var nx := side
		var ny := tan.cross(nx).normalized()
		var rad := lerpf(r0, r1, pow(t, 0.8))
		# Giữ thân rễ nổi trên mặt đất (chỉ chìm khoảng 1/3), riêng mũi rễ cắm xuống đất
		if k < ROOT_STEPS:
			c.y = maxf(c.y, rad * 0.45)
		for i in ROOT_SIDES + 1:
			var a := TAU * i / ROOT_SIDES
			# Rễ dẹt: rộng ngang, thấp theo chiều đứng
			var off := nx * cos(a) * rad + ny * sin(a) * rad * 0.85
			st.set_uv(Vector2(float(i) / ROOT_SIDES * 0.6, t * length * R / UV_V * 2.0))
			st.add_vertex(c + off)
			n += 1
	for k in ROOT_STEPS:
		for i in ROOT_SIDES:
			var a := base + k * (ROOT_SIDES + 1) + i
			var b := a + ROOT_SIDES + 1
			st.add_index(a)
			st.add_index(b)
			st.add_index(a + 1)
			st.add_index(a + 1)
			st.add_index(b)
			st.add_index(b + 1)
	return n


func _build_mesh(v: Array, bark: Material, top: Material) -> ArrayMesh:
	var R: float = v[1]
	var H: float = v[2]
	var roots: int = v[3]
	var root_len: float = v[4]
	var tilt: float = v[5]
	var rng := RandomNumberGenerator.new()
	rng.seed = v[6]
	var root_ang: Array[float] = []
	var phase := rng.randf() * TAU
	for i in roots:
		root_ang.append(phase + TAU * i / roots + rng.randf_range(-0.35, 0.35))
	var root_k: Array[float] = []
	for i in roots:
		root_k.append(rng.randf_range(0.7, 1.15))
	var noise: Array[float] = []
	for i in SEG:
		noise.append(rng.randf_range(-1.0, 1.0))
	var tilt_dir := rng.randf() * TAU
	var jag: Array[float] = []
	for i in SEG:
		jag.append(rng.randf_range(-0.035, 0.035) * H)

	# Bán kính / độ cao từng đỉnh
	var rows: Array = []
	for li in LEVELS.size():
		var f: float = LEVELS[li]
		var row: Array[Vector3] = []
		for i in SEG + 1:
			var a := TAU * i / SEG
			var k := i % SEG
			var lobe := 0.0
			for j in roots:
				var d := wrapf(a - root_ang[j], -PI, PI)
				lobe = maxf(lobe, exp(-pow(d / 0.75, 2.0)) * root_k[j])
			var fl := 1.0 - pow(clampf(maxf(f, 0.0) / 0.5, 0.0, 1.0), 1.5)
			var r := R * (1.0 + 0.05 * noise[k]) * (1.0 - 0.07 * f)
			r *= 1.0 + fl * (0.1 + 0.25 * lobe)
			var y := f * H
			if li == LEVELS.size() - 1:
				y = H * (1.0 + tilt * cos(a - tilt_dir)) + jag[k]
			elif f < 0.0:
				r *= 1.02
			row.append(Vector3(cos(a) * r, y, sin(a) * r))
		rows.append(row)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var circ := TAU * R
	for li in rows.size():
		for i in SEG + 1:
			var p: Vector3 = rows[li][i]
			var u := float(i) / SEG * circ / UV_U
			st.set_uv(Vector2(u, p.y / UV_V))
			st.add_vertex(p)
	for li in rows.size() - 1:
		for i in SEG:
			var a := li * (SEG + 1) + i
			var b := a + SEG + 1
			st.add_index(a)
			st.add_index(a + 1)
			st.add_index(b)
			st.add_index(a + 1)
			st.add_index(b + 1)
			st.add_index(b)
	# Rễ: ống thuôn cong từ thân chìm dần xuống đất, mỗi rễ một góc
	var base := rows.size() * (SEG + 1)
	for j in roots:
		base += _add_root(st, base, root_ang[j], R, H, root_len * root_k[j], rng)
	st.generate_normals()
	st.set_material(bark)
	var mesh := st.commit()

	# Mặt cắt: quạt tam giác từ tâm tới mép trên
	var st2 := SurfaceTool.new()
	st2.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ring: Array = rows[rows.size() - 1]
	var c := Vector3.ZERO
	for i in SEG:
		c += ring[i]
	c /= SEG
	var uv_rot := rng.randf() * TAU
	st2.set_uv(Vector2(0.5, 0.5))
	st2.add_vertex(c)
	for i in SEG + 1:
		var a := TAU * i / SEG + uv_rot
		st2.set_uv(Vector2(0.5 + 0.5 * cos(a), 0.5 + 0.5 * sin(a)))
		st2.add_vertex(ring[i])
	for i in SEG:
		st2.add_index(0)
		st2.add_index(i + 1)
		st2.add_index(i + 2)
	# Đáy: bịt kín vòng dưới cùng (chân cắm dưới đất) để nhìn từ dưới / trong editor không thấy rỗng
	var bottom: Array = rows[0]
	var b0 := SEG + 2
	var cb := Vector3(0, bottom[0].y, 0)
	st2.set_uv(Vector2(0.5, 0.5))
	st2.add_vertex(cb)
	for i in SEG + 1:
		var a := TAU * i / SEG
		st2.set_uv(Vector2(0.5 + 0.5 * cos(a), 0.5 + 0.5 * sin(a)))
		st2.add_vertex(bottom[i])
	for i in SEG:
		st2.add_index(b0)
		st2.add_index(b0 + i + 2)
		st2.add_index(b0 + i + 1)
	st2.generate_normals()
	st2.set_material(top)
	st2.commit(mesh)
	mesh.resource_name = "Stump_%s" % v[0]
	return mesh
