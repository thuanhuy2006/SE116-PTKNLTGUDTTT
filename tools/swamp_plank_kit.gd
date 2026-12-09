class_name SwampPlankKit
extends RefCounted

## Bộ ván gỗ mục cho map Đầm lầy – từ gói "Simple Wood Planks Debris Pack" (Luka Feric, Sketchfab Standard License –
## `assets/models/swamp/planks/source/wood_planks_debris.glb`). Texture gỗ đã làm mềm chi tiết ảnh chụp + đưa về tông
## đầm (`planks_albedo.png`, giữ normal map gốc).
## - `bake()` (chạy `tools/build_swamp_planks.gd`, File → Run, headless cũng được): tách 8 mesh trong glb (Godot nhập
##   glb này bỏ mất transform của node → mesh là khối đơn vị) – áp lại basis của node (bảng `NODE_BASIS`, đọc từ glb), dựng
##   lại pháp tuyến, chuẩn hóa chiều dài = 1 m theo trục z, tâm ở gốc → `plank_01..06.res`, `post_01..02.res` +
##   `planks_material.tres`.
## - Lúc chạy: `deck()` lát mặt ván (các tấm dài theo trục x hoặc z, ván gãy / thiếu tấm ngẫu nhiên khi `rotten`),
##   `post()` cọc gỗ đứng. Dùng cho `RottenPlank` (gờ mục / cầu mục ở hố lũ ③) và `StiltHouse` không chòi (gờ gỗ, cầu tàu).

const DIR := "res://assets/models/swamp/planks/"
const GLB := DIR + "source/wood_planks_debris.glb"
const PLANKS := ["plank_01", "plank_02", "plank_03", "plank_04", "plank_05"]
const BROKEN := "plank_06"
const POSTS := ["post_01", "post_02"]
## basis 3 × 3 của node trong glb (cột x, y, z – đơn vị gốc FBX), mesh glb là khối đơn vị
const NODE_BASIS := {
	"plank_01": [Vector3(0.697, 0, 0), Vector3(0, 0.142, 0), Vector3(0, 0, 3.537)],
	"plank_02": [Vector3(1.173, 0, 0), Vector3(0, 0.167, 0), Vector3(0, 0, 8.558)],
	"plank_03": [Vector3(1.701, 0, 0), Vector3(0, 0.287, 0), Vector3(0, 0, 5.935)],
	"plank_04": [Vector3(0.815, 0, 0), Vector3(0, 0.195, 0), Vector3(0, 0, 4.271)],
	"plank_05": [Vector3(0.689, 0, 0), Vector3(0, 0.09, 0), Vector3(0, 0, 6.533)],
	"plank_06": [Vector3(1.097, 0, 0), Vector3(0, 0.131, 0), Vector3(0, 0, 4.445)],
	"post_01": [Vector3(0.056, 0, 0), Vector3(0, 0, 1.662), Vector3(0, -0.056, 0)],
	"post_02": [Vector3(0.122, 0, 0), Vector3(0, 0.122, 0), Vector3(0, 0, 3.737)],
}

static var _meshes := {}
static var _wood := {}
static var _mat: Material


static func bake() -> Error:
	var sc := (load(GLB) as PackedScene).instantiate()
	var err := OK
	for mi in sc.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		var key := str(m.name).split("_Planks")[0].replace("_Broken", "")
		if not NODE_BASIS.has(key):
			continue
		var bv: Array = NODE_BASIS[key]
		var b := Basis(bv[0], bv[1], bv[2])
		var arr := m.mesh.surface_get_arrays(0)
		var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var ab := AABB()
		for i in vs.size():
			vs[i] = b * vs[i]
			ab = AABB(vs[i], Vector3.ZERO) if i == 0 else ab.expand(vs[i])
		# chuẩn hóa: dài 1 m theo z, tâm ở gốc
		var k := 1.0 / maxf(ab.size.z, 0.001)
		var c := ab.get_center()
		for i in vs.size():
			vs[i] = (vs[i] - c) * k
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var uvs: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		var order: PackedInt32Array = idx if idx.size() > 0 else PackedInt32Array(range(vs.size()))
		var flip := b.determinant() < 0.0
		for t in range(0, order.size(), 3):
			var tri := [order[t], order[t + 2], order[t + 1]] if flip else [order[t], order[t + 1], order[t + 2]]
			for vi in tri:
				st.set_uv(uvs[vi])
				st.add_vertex(vs[vi])
		st.generate_normals()
		st.generate_tangents()
		var out := st.commit()
		err = ResourceSaver.save(out, DIR + key + ".res", ResourceSaver.FLAG_COMPRESS)
		print("Ván: ", key, " ", (out.get_aabb().size))
		if err != OK:
			break
	sc.free()
	if err == OK:
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = load(DIR + "planks_albedo.png")
		mat.normal_enabled = true
		mat.normal_texture = load(DIR + "planks_normal.png")
		mat.normal_scale = 0.7
		mat.roughness = 0.95
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		err = ResourceSaver.save(mat, DIR + "planks_material.tres")
	return err


static func mesh(key: String) -> Mesh:
	if not _meshes.has(key):
		_meshes[key] = load(DIR + key + ".res") if ResourceLoader.exists(DIR + key + ".res") else null
	return _meshes[key]


static func material() -> Material:
	if _mat == null and ResourceLoader.exists(DIR + "planks_material.tres"):
		_mat = load(DIR + "planks_material.tres")
	return _mat


## Mặt ván `size` (x, dày, z) – gốc ở MẶT ván, giữa ván. Tấm dài theo trục x nếu `along_x`, không thì theo z.
## `rotten`: tấm lệch / nghiêng / gãy, thiếu 1 tấm. `mat` khác null thì dùng material đó (để mờ / héo riêng từng ván).
## Trả về false nếu chưa bake (bên gọi tự dựng hình cũ).
static func deck(parent: Node3D, size: Vector3, along_x: bool, rng: RandomNumberGenerator, rotten := false, mat: Material = null) -> bool:
	if mesh(PLANKS[0]) == null:
		return false
	var m := mat if mat else material()
	var length := size.x if along_x else size.z
	var span := size.z if along_x else size.x
	var n := maxi(int(round(span / 0.32)), 2)
	var w := span / n
	var gap := rng.randi() % n if rotten and n > 3 else -1
	for i in n:
		if i == gap:
			continue
		var key: String = BROKEN if rotten and i == (gap + 2) % n else PLANKS[rng.randi() % PLANKS.size()]
		var pm := mesh(key)
		var ab := pm.get_aabb()
		var mi := MeshInstance3D.new()
		mi.mesh = pm
		mi.material_override = m
		var th := rng.randf_range(0.12, 0.17)
		var sc := Vector3((w - 0.03) / maxf(ab.size.x, 0.01), th / maxf(ab.size.y, 0.01), (length + rng.randf_range(-0.12, 0.08)) / maxf(ab.size.z, 0.01))
		if key == BROKEN:
			sc.y = th / 0.25
		var off := -span * 0.5 + (i + 0.5) * w
		var jitter := rng.randf_range(-0.04, 0.02) - (0.05 if rotten and i % 3 == 1 else 0.0)
		var rot := Vector3(rng.randf_range(-0.03, 0.03), rng.randf_range(-0.035, 0.035), rng.randf_range(-0.03, 0.03))
		if rotten:
			rot *= 2.0
		var b := Basis.from_euler(rot) * Basis.from_scale(sc)
		var pos := Vector3(off, -th * 0.5 + jitter, 0)
		if along_x:
			# trục dài z của mesh → trục x
			b = Basis(Vector3.UP, PI * 0.5) * b
			pos = Vector3(0, -th * 0.5 + jitter, off)
		mi.transform = Transform3D(b, pos)
		parent.add_child(mi)
	return true


## Cọc gỗ đứng cao `h` m, đầu cọc ở `top` (cục bộ của parent), bán kính ~`r`
static func post(parent: Node3D, top: Vector3, h: float, r: float, rng: RandomNumberGenerator, lean := Vector3.ZERO, mat: Material = null) -> void:
	var pm := mesh(POSTS[rng.randi() % POSTS.size()])
	if pm == null:
		return
	var ab := pm.get_aabb()
	var mi := MeshInstance3D.new()
	mi.mesh = pm
	mi.material_override = mat if mat else material()
	var sc := Vector3(r * 2.0 / maxf(ab.size.x, 0.01), r * 2.0 / maxf(ab.size.y, 0.01), h / maxf(ab.size.z, 0.01))
	# trục dài z → đứng theo y
	var b := Basis.from_euler(lean) * Basis(Vector3.RIGHT, -PI * 0.5) * Basis(Vector3.FORWARD, rng.randf() * TAU) * Basis.from_scale(sc)
	mi.transform = Transform3D(b, top + Basis.from_euler(lean) * Vector3(0, -h * 0.5, 0))
	parent.add_child(mi)


## Vật liệu gỗ mục chiếu 3 mặt (cọc, dầm, khúc gỗ, thùng… – mesh không có UV ván): `planks_wood_tile.png` (cắt từ
## texture ván). `tint` = màu cũ (dùng cho vỏ cây sơn tay) → giữ độ sáng tối tương đối, ngả nhẹ theo sắc màu đó.
## `world`: chiếu theo tọa độ thế giới (vân liền mạch giữa các khối đứng yên). Vật DI CHUYỂN (thuyền, phao, cửa đập
## nâng, rác cống) phải truyền false – chiếu theo tọa độ cục bộ, không thì vân gỗ trượt trên vật khi nó chạy.
static func wood_material(tint: Color, world := true) -> StandardMaterial3D:
	var key := tint.to_html() + ("w" if world else "l")
	if _wood.has(key):
		return _wood[key]
	var m := StandardMaterial3D.new()
	var tex := load(DIR + "planks_wood_tile.png") as Texture2D
	if tex:
		m.albedo_texture = tex
		m.uv1_triplanar = true
		m.uv1_world_triplanar = world
		m.uv1_scale = Vector3(0.9, 0.9, 0.9)
		var k := clampf(tint.get_luminance() / 0.42, 0.45, 1.5)
		m.albedo_color = Color.WHITE.lerp(Color(tint.r, tint.g, tint.b) / maxf(tint.get_luminance(), 0.01) * 0.5, 0.25) * k
	else:
		m.albedo_color = tint
	m.roughness = 0.95
	_wood[key] = m
	return m
