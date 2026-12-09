extends SceneTree

## Dựng các model trang trí rừng bằng code (low-poly, màu theo vertex color, không cần texture):
##   assets/models/jungle/beehive/  – tổ ong treo trên cành (beehive_a, beehive_b)
##   assets/models/jungle/rock/     – đá: sỏi, đá vừa, đá dẹt, cột đá, đá kê qua suối (pebble_*, rock_*, slab_*, pillar_*, stepstone_*)
##   assets/models/jungle/flower/   – bụi lá có hoa (flower_bush_<màu>_<cỡ>, màu: green/red/pink/blue/white/yellow; cỡ large/small/bloom)
##   assets/models/jungle/grass/    – cỏ ngắn, cỏ cao, lau sậy, cỏ ba lá, hoa dại (lay theo gió)
##   assets/models/jungle/vine/     – dây leo rủ có lá hình tim + hoa 5 cánh (vine_strand_*, vine_curtain_<cỡ>_<màu>)
## Chạy: godot --headless --path . --script res://tools/build_forest_props.gd
## Mỗi model = 1 mesh .tres + 1 scene .tscn (Node3D + MeshInstance3D "Mesh"), chỉ có hình, chưa có va chạm.
## Gốc tọa độ: đặt trên mặt đất (y = 0), riêng tổ ong gốc ở cành (treo vào cây).

const ROOT := "res://assets/models/jungle/"
const GRASS_SHADER := "res://assets/shaders/grass_wind.gdshader"
const ROCK_SHADER := "res://assets/shaders/rock_moss.gdshader"
const MOSS_TEX := "res://assets/textures/moss_texture.jpg"
const BARK_MAT := "res://assets/models/jungle/stump/stump_bark_material.tres"

var _rng := RandomNumberGenerator.new()
var _mat_solid: Material
var _mat_leaf: Material
var _mat_grass: Material
var _mat_bush: Material
var _mat_bark: Material
var _mat_rock: Material
var _mat_vine: Material
var _done := false


func _process(_d: float) -> bool:
	if _done:
		return true
	_done = true
	_make_materials()
	# Tham số dòng lệnh (sau --): chỉ dựng nhóm được nêu, ví dụ `-- rocks`; không có thì dựng tất cả
	var only := OS.get_cmdline_user_args()
	if only.is_empty() or "rocks" in only:
		_build_rocks()
	if only.is_empty() or "beehives" in only:
		_build_beehives()
	if only.is_empty() or "flowers" in only:
		_build_flower_bushes()
	if only.is_empty() or "grass" in only:
		_build_grass()
	if only.is_empty() or "vines" in only:
		_build_vines()
	quit()
	return false


# =====================================================================
# Vật liệu dùng chung
# =====================================================================

func _make_materials() -> void:
	DirAccess.make_dir_recursive_absolute(ROOT + "props")
	DirAccess.make_dir_recursive_absolute(ROOT + "rock")
	var m := StandardMaterial3D.new()
	m.resource_name = "PropSolid"
	m.vertex_color_use_as_albedo = true
	m.roughness = 1.0
	m.metallic_specular = 0.2
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
	_mat_solid = _save(m, ROOT + "props/prop_solid_material.tres")
	var l := m.duplicate() as StandardMaterial3D
	l.resource_name = "PropLeaf"
	l.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat_leaf = _save(l, ROOT + "props/prop_leaf_material.tres")
	var g := ShaderMaterial.new()
	g.resource_name = "Grass"
	g.shader = load(GRASS_SHADER)
	_mat_grass = _save(g, ROOT + "props/grass_material.tres")
	var b := ShaderMaterial.new()
	b.resource_name = "BushLeaf"
	b.shader = load(GRASS_SHADER)
	b.set_shader_parameter("sway", 0.35)
	b.set_shader_parameter("normal_up", 0.45)
	_mat_bush = _save(b, ROOT + "props/bush_leaf_material.tres")
	_mat_bark = load(BARK_MAT)
	var vm := ShaderMaterial.new()
	vm.resource_name = "VineLeaf"
	vm.shader = load(GRASS_SHADER)
	vm.set_shader_parameter("sway", 0.45)
	vm.set_shader_parameter("normal_up", 0.12)
	DirAccess.make_dir_recursive_absolute(ROOT + "vine")
	_mat_vine = _save(vm, ROOT + "vine/vine_leaf_material.tres")
	var rk := ShaderMaterial.new()
	rk.resource_name = "RockMoss"
	rk.shader = load(ROCK_SHADER)
	rk.set_shader_parameter("moss_texture", load(MOSS_TEX))
	_mat_rock = _save(rk, ROOT + "rock/rock_moss_material.tres")


func _save(res: Resource, path: String) -> Resource:
	ResourceSaver.save(res, path)
	return load(path)


## Ghi mesh + scene. `meshes`: mảng [ArrayMesh] (gộp thành các surface của 1 mesh).
func _export(dir: String, name: String, mesh: ArrayMesh, y_offset := 0.0, collide := false) -> void:
	DirAccess.make_dir_recursive_absolute(ROOT + dir)
	mesh.resource_name = name
	var mpath := ROOT + "%s/%s_mesh.tres" % [dir, name]
	ResourceSaver.save(mesh, mpath)
	var root := Node3D.new()
	root.name = name.to_pascal_case()
	var mi := MeshInstance3D.new()
	mi.name = "Mesh"
	mi.mesh = load(mpath)
	mi.position.y = y_offset
	root.add_child(mi)
	mi.owner = root
	if collide:
		# Va chạm lồi bám theo hình (StaticBody3D layer 1)
		var body := StaticBody3D.new()
		body.name = "Body"
		root.add_child(body)
		body.owner = root
		var cs := CollisionShape3D.new()
		cs.name = "Shape"
		cs.shape = mesh.create_convex_shape(true, true)
		cs.position.y = y_offset
		body.add_child(cs)
		cs.owner = root
	var ps := PackedScene.new()
	ps.pack(root)
	ResourceSaver.save(ps, ROOT + "%s/%s.tscn" % [dir, name])
	root.free()
	print("  %s/%s  (%d tam giác)" % [dir, name, _tri_count(mesh)])


func _tri_count(m: ArrayMesh) -> int:
	var n := 0
	for s in m.get_surface_count():
		var a := m.surface_get_arrays(s)
		n += (a[Mesh.ARRAY_INDEX].size() if a[Mesh.ARRAY_INDEX] != null else a[Mesh.ARRAY_VERTEX].size()) / 3
	return n


## Tam giác có màu; pháp tuyến tự tính lúc generate_normals
func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, col: Color, uva := Vector2.ZERO, uvb := Vector2.ZERO, uvc := Vector2.ZERO) -> void:
	st.set_color(col)
	st.set_uv(uva)
	st.add_vertex(a)
	st.set_color(col)
	st.set_uv(uvb)
	st.add_vertex(b)
	st.set_color(col)
	st.set_uv(uvc)
	st.add_vertex(c)


func _begin(flat: bool) -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	if flat:
		st.set_smooth_group(0xFFFFFFFF)
	return st


func _jitter(c: Color, amount: float) -> Color:
	var k := 1.0 + _rng.randf_range(-amount, amount)
	return Color(c.r * k, c.g * k, c.b * k)


# =====================================================================
# Đá – khối đa diện (icosphere) méo ngẫu nhiên, mặt phẳng (flat shading), đỉnh hơi phủ rêu
# =====================================================================

const ROCK_GRAY := Color(0.46, 0.46, 0.48)

## tên, kích thước (x, y, z), độ méo, nghiêng (độ), rêu (0..1), seed
const ROCKS := [
	["pebble_a", Vector3(0.22, 0.14, 0.18), 0.22, 0.0, 0.0, 1],
	["pebble_b", Vector3(0.3, 0.16, 0.24), 0.25, 0.0, 0.0, 2],
	["pebble_c", Vector3(0.18, 0.15, 0.2), 0.2, 0.0, 0.0, 3],
	["rock_a", Vector3(0.7, 0.5, 0.6), 0.2, 0.0, 0.5, 4],
	["rock_b", Vector3(0.9, 0.55, 0.75), 0.24, 0.0, 0.6, 5],
	["rock_c", Vector3(0.6, 0.6, 0.55), 0.18, 0.0, 0.4, 6],
	["slab_a", Vector3(1.7, 0.45, 0.9), 0.22, 0.0, 0.8, 7],
	["slab_b", Vector3(1.4, 0.7, 1.6), 0.25, 8.0, 0.7, 8],
	["pillar_a", Vector3(0.75, 1.7, 0.6), 0.14, 4.0, 0.3, 9],
	["pillar_b", Vector3(0.9, 2.2, 0.7), 0.12, -3.0, 0.3, 10],
	["pillar_c", Vector3(0.55, 1.3, 0.5), 0.2, 12.0, 0.2, 11],
	# Đá kê lối qua suối: dẹt, mặt trên tương đối phẳng (có va chạm)
	["stepstone_a", Vector3(1.6, 0.55, 1.5), 0.08, 0.0, 0.45, 21],
	["stepstone_b", Vector3(1.5, 0.5, 1.7), 0.1, 0.0, 0.4, 22],
	["stepstone_c", Vector3(1.7, 0.6, 1.45), 0.08, 0.0, 0.5, 23],
]


func _build_rocks() -> void:
	print("Đá:")
	var ico := _icosphere()
	for r in ROCKS:
		_rng.seed = 1000 + int(r[5])
		var size: Vector3 = r[1]
		var amp: float = r[2]
		var tilt := deg_to_rad(float(r[3]))
		var moss: float = r[4]
		var verts: Array[Vector3] = []
		var axis := Vector3(_rng.randf_range(-1, 1), 0, _rng.randf_range(-1, 1)).normalized()
		for v: Vector3 in ico[0]:
			var p := v * (1.0 + _rng.randf_range(-amp, amp))
			# Cột đá: mặt trên phẳng, thân hơi vuông
			if size.y > size.x * 1.5:
				p.y = clampf(p.y * 1.25, -1.0, 0.85)
				p.x = signf(p.x) * pow(absf(p.x), 0.7)
				p.z = signf(p.z) * pow(absf(p.z), 0.7)
			p = Vector3(p.x * size.x * 0.5, (p.y * 0.5 + 0.5) * size.y, p.z * size.z * 0.5)
			p.y = maxf(p.y, 0.0) - 0.06 * size.y
			if tilt != 0.0:
				p = p.rotated(axis, tilt * p.y / size.y)
			verts.append(p)
		var st := _begin(true)
		var faces: Array = ico[1]
		for f: Array in faces:
			var a := verts[f[0]]
			var b := verts[f[2]]
			var c := verts[f[1]]
			var n := (b - a).cross(c - a).normalized()
			var col := _jitter(ROCK_GRAY, 0.12)
			# Độ phủ rêu của viên đá (alpha) – shader rock_moss phủ texture rêu lên mặt hướng lên
			col.a = moss
			_tri(st, a, b, c, col)
		st.generate_normals()
		st.set_material(_mat_rock)
		# Sỏi chỉ để trang trí; đá vừa / dẹt / cột đá có va chạm
		_export("rock", r[0], st.commit(), 0.0, not String(r[0]).begins_with("pebble"))


## Icosphere chia 1 lần: [đỉnh, mặt]
func _icosphere() -> Array:
	var t := (1.0 + sqrt(5.0)) / 2.0
	var v: Array[Vector3] = []
	for p in [[-1, t, 0], [1, t, 0], [-1, -t, 0], [1, -t, 0], [0, -1, t], [0, 1, t], [0, -1, -t], [0, 1, -t],
			[t, 0, -1], [t, 0, 1], [-t, 0, -1], [-t, 0, 1]]:
		v.append(Vector3(p[0], p[1], p[2]).normalized())
	var f := [[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11], [1, 5, 9], [5, 11, 4], [11, 10, 2],
		[10, 7, 6], [7, 1, 8], [3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9], [4, 9, 5], [2, 4, 11],
		[6, 2, 10], [8, 6, 7], [9, 8, 1]]
	var mid := {}
	var f2 := []
	for tri in f:
		var m: Array[int] = []
		for k in 3:
			var a: int = tri[k]
			var b: int = tri[(k + 1) % 3]
			var key := Vector2i(mini(a, b), maxi(a, b))
			if not mid.has(key):
				v.append(((v[a] + v[b]) * 0.5).normalized())
				mid[key] = v.size() - 1
			m.append(mid[key])
		f2.append([tri[0], m[0], m[2]])
		f2.append([tri[1], m[1], m[0]])
		f2.append([tri[2], m[2], m[1]])
		f2.append([m[0], m[1], m[2]])
	return [v, f2]


# =====================================================================
# Tổ ong – thân hình trứng xếp từng khoanh, lỗ cửa phía nam (hướng camera), treo dưới cành có lá
# =====================================================================

const HIVE_COLOR := Color(0.93, 0.76, 0.42)
const HIVE_DARK := Color(0.72, 0.53, 0.26)
const LEAF_GREEN := Color(0.55, 0.66, 0.24)


func _build_beehives() -> void:
	print("Tổ ong:")
	for v in [["beehive_a", 0.42, 0.95, 6, 21], ["beehive_b", 0.32, 0.7, 5, 22]]:
		_rng.seed = int(v[4])
		var R: float = v[1]
		var H: float = v[2]
		var bands: int = v[3]
		var mesh := ArrayMesh.new()
		# --- Thân tổ (lathe), gốc tọa độ ở cành: thân treo từ y = -0.12 xuống
		var st := _begin(false)
		var seg := 22
		var rows := bands * 4 + 1
		var top := -0.12
		var pts: Array = []
		for i in rows:
			var t := float(i) / (rows - 1)
			var prof := _hive_prof(t)
			var band := fmod(t * bands, 1.0)
			var bulge := 1.0 + 0.09 * sin(PI * band)
			var r := R * prof * bulge
			var y := top - t * H
			if i == 0:
				r = 0.0
				y = top - H / (rows - 1)
			elif i == rows - 1:
				r = 0.0
			var crease := band < 0.15 or band > 0.88
			var row: Array = []
			for k in seg + 1:
				var a := TAU * k / seg
				row.append([Vector3(cos(a) * r, y, sin(a) * r), HIVE_DARK if crease and i > 0 and i < rows - 1 else HIVE_COLOR])
			pts.append(row)
		for i in rows:
			for k in seg + 1:
				st.set_color(pts[i][k][1])
				st.set_uv(Vector2(float(k) / seg, float(i) / rows))
				st.add_vertex(pts[i][k][0])
		for i in rows - 1:
			for k in seg:
				var a := i * (seg + 1) + k
				var b := a + seg + 1
				st.add_index(a)
				st.add_index(a + 1)
				st.add_index(b)
				st.add_index(a + 1)
				st.add_index(b + 1)
				st.add_index(b)
		st.generate_normals()
		st.set_material(_mat_solid)
		st.commit(mesh)
		# --- Lỗ cửa: hình bầu dục tối có viền, nhìn về phía nam (+Z)
		var hole_t := 0.55
		var hole_y := top - hole_t * H
		var hole_r := R * _hive_prof(hole_t) * 1.07
		var st2 := _begin(false)
		var hc := Vector3(0, hole_y, hole_r + 0.005)
		var hw := R * 0.28
		var hh := R * 0.36
		var n := 14
		for k in n:
			var a0 := TAU * k / n
			var a1 := TAU * (k + 1) / n
			var p0 := hc + Vector3(cos(a0) * hw, sin(a0) * hh, -0.03)
			var p1 := hc + Vector3(cos(a1) * hw, sin(a1) * hh, -0.03)
			var q0 := hc + Vector3(cos(a0) * hw * 1.3, sin(a0) * hh * 1.25, -0.06)
			var q1 := hc + Vector3(cos(a1) * hw * 1.3, sin(a1) * hh * 1.25, -0.06)
			_tri(st2, hc + Vector3(0, 0, -0.06), p1, p0, Color(0.33, 0.2, 0.1))
			_tri(st2, p0, p1, q1, HIVE_COLOR * 1.05)
			_tri(st2, p0, q1, q0, HIVE_COLOR * 1.05)
		st2.generate_normals()
		st2.set_material(_mat_solid)
		st2.commit(mesh)
		# --- Cành (vỏ gỗ giống gốc cây) + cuống nối tổ
		var st3 := _begin(false)
		var L := R * 3.6
		var bend := _rng.randf_range(0.05, 0.12)
		var path: Array[Vector3] = []
		for k in 7:
			var t := float(k) / 6
			path.append(Vector3(lerpf(-L * 0.55, L * 0.45, t), 0.05 + sin(t * PI) * bend - t * 0.08, sin(t * 4.0) * 0.04))
		_tube(st3, path, 0.075 * R / 0.42, 0.045 * R / 0.42)
		_tube(st3, [path[2], path[2] + Vector3(-0.12, 0.22, -0.05) * R / 0.42], 0.04 * R / 0.42, 0.03 * R / 0.42)
		_tube(st3, [path[5], path[5] + Vector3(0.08, 0.18, 0.06) * R / 0.42], 0.035 * R / 0.42, 0.025 * R / 0.42)
		_tube(st3, [Vector3(0, 0.05, 0), Vector3(0, top - 0.02, 0)], 0.05 * R / 0.42, 0.06 * R / 0.42)
		st3.generate_normals()
		st3.set_material(_mat_bark)
		st3.commit(mesh)
		# --- Lá ở hai đầu cành
		var st4 := _begin(true)
		for end in [[path[0], -1.0], [path[6], 1.0]]:
			var base: Vector3 = end[0]
			var sgn: float = end[1]
			for j in 3:
				var dir := Vector3(sgn * _rng.randf_range(0.4, 1.0), _rng.randf_range(-0.6, 0.3), _rng.randf_range(-0.8, 0.8)).normalized()
				_leaf(st4, base, dir, R * _rng.randf_range(0.8, 1.05), _jitter(LEAF_GREEN, 0.12), 0.55)
		st4.generate_normals()
		st4.set_material(_mat_leaf)
		st4.commit(mesh)
		_export("beehive", v[0], mesh)


## Bán kính thân tổ (0..1) theo độ sâu t (0 = đỉnh, 1 = đáy): hình trứng, đỉnh cụt nối cuống
func _hive_prof(t: float) -> float:
	var e := sqrt(maxf(0.0, 1.0 - pow((t - 0.55) / (0.55 if t < 0.55 else 0.47), 2.0)))
	return maxf(e, 0.32) if t < 0.5 else e


## Ống thuôn theo đường gấp khúc (cành, cuống)
func _tube(st: SurfaceTool, path: Array, r0: float, r1: float, sides := 7) -> void:
	var rings: Array = []
	for k in path.size():
		var t := float(k) / (path.size() - 1)
		var p: Vector3 = path[k]
		var tan: Vector3 = (path[mini(k + 1, path.size() - 1)] - path[maxi(k - 1, 0)]).normalized()
		var up := Vector3.UP if absf(tan.y) < 0.9 else Vector3.RIGHT
		var nx := tan.cross(up).normalized()
		var ny := tan.cross(nx).normalized()
		var r := lerpf(r0, r1, t)
		var ring: Array[Vector3] = []
		for i in sides + 1:
			var a := TAU * i / sides
			ring.append(p + (nx * cos(a) + ny * sin(a)) * r)
		rings.append(ring)
	for k in rings.size() - 1:
		for i in sides:
			var a: Vector3 = rings[k][i]
			var b: Vector3 = rings[k][i + 1]
			var c: Vector3 = rings[k + 1][i]
			var d: Vector3 = rings[k + 1][i + 1]
			var u0 := float(i) / sides * 0.5
			var u1 := float(i + 1) / sides * 0.5
			var v0 := float(k) * 0.3
			var v1 := float(k + 1) * 0.3
			_tri(st, a, c, b, Color.WHITE, Vector2(u0, v0), Vector2(u0, v1), Vector2(u1, v0))
			_tri(st, b, c, d, Color.WHITE, Vector2(u1, v0), Vector2(u0, v1), Vector2(u1, v1))
	# Bịt đầu ngọn
	var last: Array = rings[rings.size() - 1]
	var tip: Vector3 = path[path.size() - 1]
	for i in sides:
		_tri(st, last[i], tip, last[i + 1], Color.WHITE)


## Lá hình thoi có gân giữa (gập nhẹ), gốc tại `base`, hướng `dir`, dài `len`
func _leaf(st: SurfaceTool, base: Vector3, dir: Vector3, length: float, col: Color, width := 0.42, fold := 0.18, uv_y := -1.0) -> void:
	var side := dir.cross(Vector3.UP)
	if side.length() < 0.1:
		side = dir.cross(Vector3.RIGHT)
	side = side.normalized()
	var up := side.cross(dir).normalized()
	if up.y < 0.0:
		up = -up
	var tip := base + dir * length
	var mid := base + dir * length * 0.42
	var l := mid + side * length * width * 0.5 - up * length * fold * 0.5
	var r := mid - side * length * width * 0.5 - up * length * fold * 0.5
	var spine := mid + up * length * 0.03
	var dark := col.darkened(0.15)
	var u0 := Vector2(0, 0.0 if uv_y < 0.0 else uv_y)
	var u1 := Vector2(0, 1.0 if uv_y < 0.0 else uv_y)
	_tri(st, base, spine, l, dark, u0, u1, u1)
	_tri(st, l, spine, tip, col, u1, u1, u1)
	_tri(st, base, r, spine, col, u0, u1, u1)
	_tri(st, r, tip, spine, dark, u1, u1, u1)


# =====================================================================
# Bụi hoa – chùm lá xếp quanh bán cầu, hoa 5 cánh rải trên mặt bụi
# =====================================================================

const BUSH_GREEN := Color(0.3, 0.52, 0.2)
const FLOWER_COLORS := {
	"green": [],
	"red": [Color(0.95, 0.45, 0.35), Color(1.0, 0.55, 0.42)],
	"pink": [Color(0.92, 0.42, 0.7), Color(0.98, 0.58, 0.8)],
	"blue": [Color(0.32, 0.45, 0.95), Color(0.45, 0.6, 1.0)],
	"white": [Color(0.97, 0.96, 0.92), Color(1.0, 0.92, 0.75)],
	"yellow": [Color(1.0, 0.82, 0.2), Color(1.0, 0.9, 0.35)],
}


func _build_flower_bushes() -> void:
	print("Bụi hoa:")
	var sd := 300
	for color in FLOWER_COLORS:
		for size in [["large", 0.55, 0.5, 70, 14], ["small", 0.36, 0.34, 40, 8]]:
			sd += 1
			_flower_bush(color, size, sd, 0.11, 0.15)
	# Bụi hoa nở rộ: nhiều hoa, hoa to – dùng làm điểm nhấn / gợi ý màu trong câu đố (khóm hoa chỉ thứ tự chuông)
	sd = 500
	for color in FLOWER_COLORS:
		if (FLOWER_COLORS[color] as Array).is_empty():
			continue
		sd += 1
		_flower_bush(color, ["bloom", 0.6, 0.55, 80, 40], sd, 0.15, 0.2)


func _flower_bush(color: String, size: Array, sd: int, fmin: float, fmax: float) -> void:
	_rng.seed = sd
	var R: float = size[1]
	var H: float = size[2]
	var mesh := ArrayMesh.new()
	var st := _begin(true)
	var tops: Array = []
	for i in int(size[3]):
		# Phân bố đều trên bán cầu (xoắn ốc Fibonacci), lá chĩa ra ngoài và hơi lên
		var f := (i + 0.5) / float(size[3])
		var yy := 1.0 - f * 0.95
		var rr := sqrt(1.0 - yy * yy)
		var a := i * 2.39996 + _rng.randf() * 0.3
		var n := Vector3(cos(a) * rr, yy, sin(a) * rr)
		var base := Vector3(n.x * R * 0.45, n.y * H * 0.5, n.z * R * 0.45)
		var dir := (n + Vector3(0, 0.2, 0) + Vector3(_rng.randf_range(-0.3, 0.3), 0, _rng.randf_range(-0.3, 0.3))).normalized()
		var col := _jitter(BUSH_GREEN.lerp(Color(0.45, 0.66, 0.28), yy * 0.8), 0.12)
		_leaf(st, base, dir, R * _rng.randf_range(0.42, 0.55), col, 0.6, 0.25, clampf(yy, 0.2, 1.0))
		if yy > 0.35:
			tops.append(base + dir * R * 0.42)
	st.generate_normals()
	st.set_material(_mat_bush)
	st.commit(mesh)
	var cols: Array = FLOWER_COLORS[color]
	if not cols.is_empty():
		var st2 := _begin(true)
		tops.shuffle()
		for i in mini(int(size[4]), tops.size()):
			_flower(st2, tops[i] + Vector3(0, 0.02, 0), R * _rng.randf_range(fmin, fmax), cols[_rng.randi() % cols.size()], 5)
		st2.generate_normals()
		st2.set_material(_mat_bush)
		st2.commit(mesh)
	_export("flower", "flower_bush_%s_%s" % [color, size[0]], mesh)


## Hoa nhìn từ trên: `petals` cánh quanh nhụy vàng, mặt hướng lên (hơi nghiêng ngẫu nhiên)
func _flower(st: SurfaceTool, c: Vector3, r: float, col: Color, petals: int, uv_y := 1.0) -> void:
	var tilt := Basis(Vector3(_rng.randf_range(-1, 1), 0, _rng.randf_range(-1, 1)).normalized(), _rng.randf_range(0.0, 0.5))
	var rot := _rng.randf() * TAU
	var center := Color(1.0, 0.82, 0.25)
	var uv := Vector2(0, uv_y)
	for k in petals:
		var a := rot + TAU * k / petals
		var d := tilt * Vector3(cos(a), 0, sin(a))
		var s := tilt * Vector3(-sin(a), 0, cos(a))
		var p0 := c + d * r * 0.25
		var pl := c + d * r * 0.6 + s * r * 0.32 + tilt * Vector3(0, r * 0.08, 0)
		var pr := c + d * r * 0.6 - s * r * 0.32 + tilt * Vector3(0, r * 0.08, 0)
		var tip := c + d * r * 1.05 + tilt * Vector3(0, r * 0.15, 0)
		var pc := _jitter(col, 0.06)
		_tri(st, p0, pl, tip, pc, uv, uv, uv)
		_tri(st, p0, tip, pr, pc, uv, uv, uv)
		var a1 := rot + TAU * (k + 1) / petals
		_tri(st, c + tilt * Vector3(0, r * 0.06, 0), p0, c + tilt * Vector3(cos(a1), 0, sin(a1)) * r * 0.25, center, uv, uv, uv)


# =====================================================================
# Cỏ – lá cỏ thuôn nhọn uốn cong; lau sậy có bông nâu; cỏ ba lá; hoa dại thân mảnh
# =====================================================================

const GRASS_BASE := Color(0.18, 0.4, 0.2)
const GRASS_TIP := Color(0.5, 0.75, 0.32)


func _build_grass() -> void:
	print("Cỏ:")
	# tên, số lá, cao min/max, rộng lá, độ cong, bán kính gốc
	for g in [["grass_short_a", 14, 0.22, 0.38, 0.045, 0.35, 0.12, 401], ["grass_short_b", 18, 0.18, 0.32, 0.04, 0.4, 0.18, 402],
			["grass_tall_a", 12, 0.5, 0.85, 0.07, 0.45, 0.1, 403], ["grass_tall_b", 9, 0.6, 1.0, 0.09, 0.55, 0.08, 404]]:
		_rng.seed = int(g[7])
		var st := _begin(false)
		for i in int(g[1]):
			var a := _rng.randf() * TAU
			var base := Vector3(cos(a), 0, sin(a)) * _rng.randf() * float(g[6])
			_blade(st, base, _rng.randf_range(g[2], g[3]), g[4], g[5], a + _rng.randf_range(-0.6, 0.6))
		st.generate_normals()
		st.set_material(_mat_grass)
		var mesh := st.commit()
		_export("grass", g[0], mesh)
	_build_reeds()
	_build_clover()
	_build_wildflowers()


## 1 lá cỏ: dải 4 đoạn thuôn tới ngọn, cong theo hướng `ang`
func _blade(st: SurfaceTool, base: Vector3, h: float, w: float, curve: float, ang: float, tip_col := GRASS_TIP) -> void:
	var out := Vector3(cos(ang), 0, sin(ang))
	var side := Vector3(-out.z, 0, out.x)
	var steps := 4
	var prev_l := base - side * w * 0.5
	var prev_r := base + side * w * 0.5
	var base_col := _jitter(GRASS_BASE, 0.1)
	var tcol := _jitter(tip_col, 0.12)
	for k in range(1, steps + 1):
		var t := float(k) / steps
		var c := base + Vector3(0, h * t, 0) + out * h * curve * t * t
		c.y -= h * curve * 0.35 * t * t
		var ww := w * (1.0 - t) * 0.5
		var l := c - side * ww
		var r := c + side * ww
		var t0 := float(k - 1) / steps
		var c0 := base_col.lerp(tcol, t0)
		var c1 := base_col.lerp(tcol, t)
		st.set_color(c0); st.set_uv(Vector2(0, t0)); st.add_vertex(prev_l)
		st.set_color(c0); st.set_uv(Vector2(1, t0)); st.add_vertex(prev_r)
		st.set_color(c1); st.set_uv(Vector2(0, t)); st.add_vertex(l)
		if k < steps:
			st.set_color(c1); st.set_uv(Vector2(1, t)); st.add_vertex(r)
			st.set_color(c1); st.set_uv(Vector2(0, t)); st.add_vertex(l)
			st.set_color(c0); st.set_uv(Vector2(1, t0)); st.add_vertex(prev_r)
		prev_l = l
		prev_r = r


func _build_reeds() -> void:
	_rng.seed = 410
	var mesh := ArrayMesh.new()
	var st := _begin(false)
	for i in 10:
		var a := _rng.randf() * TAU
		_blade(st, Vector3(cos(a), 0, sin(a)) * _rng.randf() * 0.12, _rng.randf_range(0.8, 1.3), 0.05, 0.3, a)
	st.generate_normals()
	st.set_material(_mat_grass)
	st.commit(mesh)
	# Thân + bông lau (trụ nâu)
	var st2 := _begin(false)
	for i in 4:
		var a := _rng.randf() * TAU
		var b := Vector3(cos(a), 0, sin(a)) * _rng.randf() * 0.1
		var h := _rng.randf_range(1.1, 1.45)
		var lean := Vector3(cos(a), 0, sin(a)) * _rng.randf_range(0.04, 0.12)
		_stalk(st2, b, b + Vector3(0, h, 0) + lean, 0.012, Color(0.4, 0.55, 0.25))
		var top := b + Vector3(0, h, 0) + lean
		_stalk(st2, top - Vector3(0, 0.05, 0) - lean * 0.05, top + Vector3(0, 0.2, 0) + lean * 0.12, 0.035, Color(0.5, 0.3, 0.15), 1.0, 6)
	st2.generate_normals()
	st2.set_material(_mat_grass)
	st2.commit(mesh)
	_export("grass", "reeds", mesh)


## Thân mảnh hình trụ (UV.y theo chiều cao để lay theo gió)
func _stalk(st: SurfaceTool, a: Vector3, b: Vector3, r: float, col: Color, uv_scale := 1.0, sides := 4) -> void:
	var d := (b - a).normalized()
	var nx := d.cross(Vector3.RIGHT if absf(d.x) < 0.9 else Vector3.FORWARD).normalized()
	var ny := d.cross(nx).normalized()
	var ua := clampf(a.y * uv_scale, 0.0, 1.0)
	var ub := clampf(b.y * uv_scale, 0.0, 1.0)
	for i in sides:
		var a0 := TAU * i / sides
		var a1 := TAU * (i + 1) / sides
		var o0 := (nx * cos(a0) + ny * sin(a0)) * r
		var o1 := (nx * cos(a1) + ny * sin(a1)) * r
		_tri(st, a + o0, b + o0, a + o1, col, Vector2(0, ua), Vector2(0, ub), Vector2(0, ua))
		_tri(st, a + o1, b + o0, b + o1, col, Vector2(0, ua), Vector2(0, ub), Vector2(0, ub))
	for i in sides:
		var a0 := TAU * i / sides
		var a1 := TAU * (i + 1) / sides
		_tri(st, b + (nx * cos(a0) + ny * sin(a0)) * r, b + d * r * 0.5, b + (nx * cos(a1) + ny * sin(a1)) * r, col, Vector2(0, ub), Vector2(0, ub), Vector2(0, ub))


## Thảm cỏ ba lá: nhiều cụm 3 lá tròn trên cuống ngắn, sát đất
func _build_clover() -> void:
	for v in [["clover_a", 9, 0.35, 420, []], ["clover_flower", 8, 0.32, 421, [Color(0.98, 0.98, 0.95), Color(1.0, 0.7, 0.85)]]]:
		_rng.seed = int(v[3])
		var mesh := ArrayMesh.new()
		var st := _begin(true)
		var st_f := _begin(true)
		for i in int(v[1]):
			var p := Vector3(_rng.randf_range(-1, 1), 0, _rng.randf_range(-1, 1)) * float(v[2])
			var h := _rng.randf_range(0.06, 0.14)
			var top := p + Vector3(0, h, 0)
			_stalk(st, p, top, 0.006, Color(0.3, 0.5, 0.22), 1.0 / 0.3, 3)
			var rot := _rng.randf() * TAU
			var col := _jitter(Color(0.28, 0.58, 0.28), 0.12)
			for k in 3:
				var a := rot + TAU * k / 3
				_round_leaf(st, top, Vector3(cos(a), 0.15, sin(a)).normalized(), _rng.randf_range(0.045, 0.06), col, h / 0.3)
			var cols: Array = v[4]
			if not cols.is_empty() and _rng.randf() < 0.45:
				var fp := p + Vector3(_rng.randf_range(-0.05, 0.05), 0, _rng.randf_range(-0.05, 0.05))
				var fh := h + _rng.randf_range(0.05, 0.1)
				_stalk(st, fp, fp + Vector3(0, fh, 0), 0.006, Color(0.3, 0.5, 0.22), 1.0 / 0.3, 3)
				_flower(st_f, fp + Vector3(0, fh, 0), 0.035, cols[_rng.randi() % cols.size()], 7, fh / 0.3)
		st.generate_normals()
		st.set_material(_mat_grass)
		st.commit(mesh)
		if not (v[4] as Array).is_empty():
			st_f.generate_normals()
			st_f.set_material(_mat_grass)
			st_f.commit(mesh)
		_export("grass", v[0], mesh)


## Lá tròn (hình tim) nằm gần ngang: quạt 6 tam giác
func _round_leaf(st: SurfaceTool, c: Vector3, dir: Vector3, r: float, col: Color, uv_y: float) -> void:
	var side := Vector3(-dir.z, 0, dir.x).normalized()
	var center := c + dir * r
	var uv := Vector2(0, uv_y)
	var n := 6
	for k in n:
		var a0 := TAU * k / n
		var a1 := TAU * (k + 1) / n
		var p0 := center + (dir * cos(a0) + side * sin(a0)) * r
		var p1 := center + (dir * cos(a1) + side * sin(a1)) * r
		var shade := col if k % 2 == 0 else col.darkened(0.08)
		_tri(st, center + Vector3(0, r * 0.15, 0), p0, p1, shade, uv, uv, uv)


## Hoa dại: vài thân mảnh có lá, đầu là hoa nhiều cánh (cúc vàng, cúc trắng, hồng, xanh)
func _build_wildflowers() -> void:
	for v in [["wildflower_yellow", Color(0.98, 0.72, 0.22), 9, 430], ["wildflower_white", Color(0.97, 0.97, 0.93), 10, 431],
			["wildflower_pink", Color(0.98, 0.5, 0.6), 8, 432], ["wildflower_blue", Color(0.5, 0.7, 1.0), 6, 433]]:
		_rng.seed = int(v[3])
		var mesh := ArrayMesh.new()
		var st := _begin(false)
		var st_f := _begin(true)
		for i in 3 + _rng.randi() % 2:
			var a := _rng.randf() * TAU
			var b := Vector3(cos(a), 0, sin(a)) * _rng.randf() * 0.12
			var h := _rng.randf_range(0.35, 0.6)
			var top := b + Vector3(cos(a), 0, sin(a)) * _rng.randf_range(0.03, 0.1) + Vector3(0, h, 0)
			_stalk(st, b, top, 0.01, Color(0.32, 0.52, 0.22), 1.0 / 0.6, 3)
			_flower(st_f, top, _rng.randf_range(0.06, 0.09), v[1], int(v[2]), h / 0.6)
		for i in 6:
			var a := _rng.randf() * TAU
			_blade(st, Vector3(cos(a), 0, sin(a)) * _rng.randf() * 0.1, _rng.randf_range(0.18, 0.3), 0.05, 0.5, a)
		st.generate_normals()
		st.set_material(_mat_grass)
		st.commit(mesh)
		st_f.generate_normals()
		st_f.set_material(_mat_grass)
		st_f.commit(mesh)
		_export("grass", v[0], mesh)


# =====================================================================
# Dây leo rủ – các sợi dây mảnh rủ xuống, lá hình tim mọc so le, hoa 5 cánh rải dọc dây.
# Gốc tọa độ ở điểm treo (đỉnh), dây rủ xuống theo -Y, mặt "trước" hướng +Z (về phía camera).
# UV.y = độ sâu tính từ đỉnh (0..1) để shader gió lay phần ngọn dưới nhiều hơn.
# =====================================================================

const VINE_STEM := Color(0.5, 0.48, 0.26)
const VINE_LEAF := Color(0.42, 0.66, 0.24)
const VINE_FLOWERS := {
	"pink": [Color(0.86, 0.36, 0.7), Color(0.95, 0.5, 0.8)],
	"yellow": [Color(1.0, 0.8, 0.2), Color(1.0, 0.9, 0.4)],
	"blue": [Color(0.4, 0.55, 1.0), Color(0.55, 0.7, 1.0)],
	"green": [],
}


func _build_vines() -> void:
	print("Dây leo:")
	# Sợi đơn
	for v in [["vine_strand_a", 1.6, 601], ["vine_strand_b", 2.6, 602]]:
		_rng.seed = int(v[2])
		var mesh := ArrayMesh.new()
		var st := _begin(false)
		_vine_strand(st, Vector3.ZERO, float(v[1]), float(v[1]), VINE_FLOWERS["pink"], 0.35)
		st.generate_normals()
		st.set_material(_mat_vine)
		st.commit(mesh)
		_export("vine", v[0], mesh)
	# Mành dây leo: [tên cỡ, bề rộng, chiều dài, số sợi]
	var sd := 620
	for size in [["small", 1.2, 2.0, 6], ["large", 2.6, 3.0, 11]]:
		for color in VINE_FLOWERS:
			sd += 1
			_rng.seed = sd
			var W: float = size[1]
			var L: float = size[2]
			var n: int = size[3]
			var mesh := ArrayMesh.new()
			var st := _begin(false)
			for i in n:
				var x := lerpf(-W / 2.0, W / 2.0, (i + 0.5) / n) + _rng.randf_range(-0.08, 0.08)
				var len := L * _rng.randf_range(0.6, 1.0)
				if i == 0 or i == n - 1:
					len *= 0.7
				_vine_strand(st, Vector3(x, 0, _rng.randf_range(-0.05, 0.05)), len, L, VINE_FLOWERS[color], 0.3)
			# Chùm lá dày ở đỉnh che điểm treo
			for i in int(n * 3):
				var p := Vector3(_rng.randf_range(-W / 2.0, W / 2.0), _rng.randf_range(-0.25, 0.05), _rng.randf_range(-0.08, 0.12))
				var d := Vector3(_rng.randf_range(-0.7, 0.7), _rng.randf_range(-1.0, -0.2), _rng.randf_range(0.2, 0.8)).normalized()
				_heart_leaf(st, p, d, _rng.randf_range(0.18, 0.24), _jitter(VINE_LEAF, 0.15), 0.0)
			var cols: Array = VINE_FLOWERS[color]
			if not cols.is_empty():
				for i in int(n * 1.2):
					var p := Vector3(_rng.randf_range(-W / 2.0, W / 2.0), _rng.randf_range(-0.3, 0.0), _rng.randf_range(0.05, 0.15))
					_vine_flower(st, p, 0.075, cols[_rng.randi() % cols.size()], Vector3(_rng.randf_range(-0.3, 0.3), 0.3, 1.0).normalized(), 0.0)
			st.generate_normals()
			st.set_material(_mat_vine)
			st.commit(mesh)
			_export("vine", "vine_curtain_%s_%s" % [size[0], color], mesh)


## 1 sợi dây rủ dài `len` từ `top`, lá tim so le dọc dây, hoa rải rác. `full_len` để chuẩn hóa UV.y theo cả mành.
func _vine_strand(st: SurfaceTool, top: Vector3, len: float, full_len: float, flower_cols: Array, flower_chance: float) -> void:
	var steps := maxi(int(len / 0.1), 4)
	var path: Array[Vector3] = []
	var ph := _rng.randf() * TAU
	var amp := _rng.randf_range(0.04, 0.09)
	for k in steps + 1:
		var t := float(k) / steps
		var y := -t * len
		path.append(top + Vector3(sin(t * 7.0 + ph) * amp * t, y, sin(t * 3.0 + ph) * 0.05 * t + t * 0.08))
	_vine_tube(st, path, 0.014, 0.006, full_len)
	var side := 1.0
	var k := 1
	while k < path.size():
		var p: Vector3 = path[k]
		var t := float(k) / steps
		side = -side
		var d := Vector3(side * _rng.randf_range(0.3, 0.8), _rng.randf_range(-1.0, -0.5), _rng.randf_range(0.2, 0.6)).normalized()
		var sz := lerpf(0.21, 0.13, t) * _rng.randf_range(0.85, 1.15)
		_heart_leaf(st, p, d, sz, _jitter(VINE_LEAF.lerp(Color(0.55, 0.75, 0.3), t * 0.6), 0.12), -p.y / full_len)
		if not flower_cols.is_empty() and _rng.randf() < flower_chance:
			var fd := Vector3(-side * 0.4, 0.2, 1.0).normalized()
			_vine_flower(st, p + Vector3(-side * 0.06, 0, 0.06), _rng.randf_range(0.055, 0.075), flower_cols[_rng.randi() % flower_cols.size()], fd, -p.y / full_len)
		k += 1 if _rng.randf() < 0.45 else 2


## Ống dây mảnh 4 cạnh dọc đường gấp khúc
func _vine_tube(st: SurfaceTool, path: Array[Vector3], r0: float, r1: float, full_len: float) -> void:
	var sides := 4
	var rings: Array = []
	for k in path.size():
		var t := float(k) / (path.size() - 1)
		var tan: Vector3 = (path[mini(k + 1, path.size() - 1)] - path[maxi(k - 1, 0)]).normalized()
		var nx := tan.cross(Vector3.FORWARD).normalized()
		var ny := tan.cross(nx).normalized()
		var r := lerpf(r0, r1, t)
		var ring: Array[Vector3] = []
		for i in sides + 1:
			var a := TAU * i / sides
			ring.append(path[k] + (nx * cos(a) + ny * sin(a)) * r)
		rings.append(ring)
	for k in rings.size() - 1:
		var u0 := Vector2(0, -path[k].y / full_len)
		var u1 := Vector2(0, -path[k + 1].y / full_len)
		for i in sides:
			var col := _jitter(VINE_STEM, 0.05)
			_tri(st, rings[k][i], rings[k + 1][i], rings[k][i + 1], col, u0, u1, u0)
			_tri(st, rings[k][i + 1], rings[k + 1][i], rings[k + 1][i + 1], col, u0, u1, u1)


## Lá hình tim: cuống ngắn từ `base` theo hướng `dir`, phiến lá dài `size`, khía tim ở gốc, gân giữa gập nhẹ
func _heart_leaf(st: SurfaceTool, base: Vector3, dir: Vector3, size: float, col: Color, uv_y: float) -> void:
	var fwd := dir
	var normal := (Vector3(0, 0.25, 1) - fwd * fwd.dot(Vector3(0, 0.25, 1))).normalized()
	if normal.length() < 0.1:
		normal = Vector3.BACK
	var side := fwd.cross(normal).normalized()
	var a := base + fwd * size * 0.12   # cuối cuống = khía tim
	var outline := [Vector2(0.0, 0.08), Vector2(0.18, -0.08), Vector2(0.38, -0.05), Vector2(0.5, 0.12), Vector2(0.48, 0.36),
		Vector2(0.36, 0.62), Vector2(0.18, 0.88), Vector2(0.0, 1.15), Vector2(-0.18, 0.88), Vector2(-0.36, 0.62),
		Vector2(-0.48, 0.36), Vector2(-0.5, 0.12), Vector2(-0.38, -0.05), Vector2(-0.18, -0.08)]
	var c := a + fwd * size * 0.38 + normal * size * 0.05
	var uv := Vector2(0, uv_y)
	var dark := col.darkened(0.12)
	var pts: Array[Vector3] = []
	for o: Vector2 in outline:
		var fold := -absf(o.x) * 0.15 + o.y * 0.1   # hai nửa lá gập về sau, chóp lá cong ra
		pts.append(a + side * o.x * size + fwd * o.y * size + normal * fold * size)
	for i in pts.size():
		var j := (i + 1) % pts.size()
		_tri(st, c, pts[i], pts[j], col if pts[i].distance_to(a) > 0.0 and i < 7 else dark, uv, uv, uv)
	# Cuống
	_tri(st, base - side * 0.006, a, base + side * 0.006, VINE_STEM, uv, uv, uv)


## Hoa 5 cánh mặt hướng `normal`
func _vine_flower(st: SurfaceTool, c: Vector3, r: float, col: Color, normal: Vector3, uv_y: float) -> void:
	var up := normal.normalized()
	var ax := up.cross(Vector3.UP)
	if ax.length() < 0.1:
		ax = Vector3.RIGHT
	ax = ax.normalized()
	var ay := up.cross(ax).normalized()
	var uv := Vector2(0, uv_y)
	var rot := _rng.randf() * TAU
	var center := Color(1.0, 0.92, 0.6)
	for k in 5:
		var a0 := rot + TAU * k / 5.0
		var a1 := rot + TAU * (k + 0.5) / 5.0
		var a2 := rot + TAU * (k + 1) / 5.0
		var p0 := c + (ax * cos(a0) + ay * sin(a0)) * r * 0.9 + up * r * 0.1
		var pm := c + (ax * cos(a1) + ay * sin(a1)) * r * 1.15 + up * r * 0.2
		var p2 := c + (ax * cos(a2) + ay * sin(a2)) * r * 0.9 + up * r * 0.1
		var pc := _jitter(col, 0.06)
		_tri(st, c, p0, pm, pc, uv, uv, uv)
		_tri(st, c, pm, p2, pc.darkened(0.08), uv, uv, uv)
	# nhụy
	for k in 3:
		var a := TAU * k / 3.0
		_tri(st, c + up * r * 0.25, c + (ax * cos(a) + ay * sin(a)) * r * 0.25, c + (ax * cos(a + 2.1) + ay * sin(a + 2.1)) * r * 0.25, center, uv, uv, uv)
