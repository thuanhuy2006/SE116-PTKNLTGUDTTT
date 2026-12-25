extends SceneTree

## Dựng cảnh hình Đấu trường Hộ Vệ từ glb của Blender – GHI ĐÈ levels/endless/guardian_arena.tscn, mesh .res và vật liệu.
## Chạy: godot --headless --path . --script res://tools/build_guardian_arena.gd
## - Mọi khối đặc gộp theo 4 hướng (mỗi hướng 1 lần vẽ): màu từng vật liệu nướng vào màu đỉnh, chung 1 ảnh vân đá.
## - Song sắt cổng Bắc riêng 1 mesh (`GateNorth` – hạ xuống khi quầy Bác Thợ Rèn mở).
## - Rào giáo riêng 1 mesh, cỏ + cờ 1 mesh (2 mặt), than + ấn bệ phát sáng 1 mesh, đất ngoài 1 mesh, sàn 1, Ấn 1.

const GLB := "res://assets/models/endless/guardian_arena/source/guardian_arena.glb"
const DIR := "res://assets/models/endless/guardian_arena/"
const MAT_DIR := "res://assets/materials/endless/"
const OUT := "res://levels/endless/guardian_arena.tscn"
const TEX := "res://assets/textures/endless/"

## vật liệu Blender → [loại, màu tuyến tính]. Loại: solid (nhân vân đá) / soft (cỏ, cờ – 2 mặt) / glow (tự sáng)
const MATS := {
	"GuardianStone": ["solid", Color(0.74, 0.71, 0.66)],
	"GuardianStoneDark": ["solid", Color(0.36, 0.35, 0.36)],
	"GuardianStoneWorn": ["solid", Color(0.52, 0.505, 0.49)],
	"GuardianStonePale": ["solid", Color(1.0, 0.97, 0.90)],
	"GuardianBronze": ["solid", Color(0.70, 0.42, 0.14)],
	"GuardianWood": ["solid", Color(0.21, 0.12, 0.075)],
	"GuardianIron": ["solid", Color(0.085, 0.095, 0.115)],
	"GuardianCloth": ["soft", Color(0.035, 0.145, 0.20)],
	"GuardianGrass": ["soft", Color(0.16, 0.22, 0.07)],
	"GuardianCoal": ["glow", Color(1.0, 0.30, 0.05)],
	"GuardianRune": ["glow", Color(0.22, 0.85, 0.76)],
}
const SECTORS := ["North", "East", "South", "West"]
const RINGS := [6.66, 8.3, 9.95, 11.6, 13.25, 14.9, 16.55, 18.2]
const SEAL_R := 6.66
const SEAL_HALF := 5.6 * 1.2      # = SEAL_HALF × SEAL_SCALE trong build_guardian_arena_textures.py
const FLOOR_EDGE := 18.95
## Bệ chậu lửa (x, cao, z) – khớp BRAZIERS trong script Blender
const FIRES := [Vector3(4.9, 2.0, -20.6), Vector3(-4.9, 2.0, -20.6), Vector3(20.9, 1.8, -5.0), Vector3(-20.9, 1.8, -5.0),
	Vector3(20.9, 1.8, 5.0), Vector3(-20.9, 1.8, 5.0)]

var _scene: Node3D


func _initialize() -> void:
	_build.call_deferred()


func _build() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(MAT_DIR))
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_file(ProjectSettings.globalize_path(GLB), state) != OK:
		push_error("Không đọc được " + GLB)
		quit(1)
		return
	var src := doc.generate_scene(state)
	_scene = Node3D.new()
	_scene.name = "GuardianArena"
	_scene.set_script(load("res://levels/endless/guardian_arena.gd"))

	var solid := _std_material("guardian_solid")
	solid.albedo_texture = load(TEX + "guardian_stone.png")
	solid.albedo_color = Color(0.80, 0.79, 0.78)
	solid.roughness = 1.0
	solid.metallic_specular = 0.0
	_save_mat(solid, "guardian_solid")
	var soft := _std_material("guardian_soft")
	soft.cull_mode = BaseMaterial3D.CULL_DISABLED
	soft.roughness = 1.0
	soft.metallic_specular = 0.0
	_save_mat(soft, "guardian_soft")
	var glow := _std_material("guardian_glow")
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_save_mat(glow, "guardian_glow")

	_scene.add_child(_mesh_node("Floor", _floor_mesh(), _shader_mat("guardian_floor", "guardian_arena_floor",
		{"stone_tex": "endless/guardian_stone.png", "slab_tex": "endless/guardian_slab.png"}), false))
	_scene.add_child(_mesh_node("Seal", _seal_mesh(), _shader_mat("guardian_seal", "guardian_arena_seal",
		{"stone_tex": "endless/guardian_stone.png", "mask_tex": "endless/guardian_seal_mask.png"}), false))

	var buckets := {}      # tên → SurfaceTool
	for gm: GLTFMesh in state.get_meshes():
		var im := gm.mesh
		for s in im.get_surface_count():
			_collect(buckets, gm.original_name, im.get_surface_arrays(s), im.get_surface_material(s))
	if not buckets.has("Ground") or not buckets.has("Fence"):
		push_error("Thiếu mesh Ground / Fence trong glb: %s" % [buckets.keys()])
		quit(1)
		return
	for key: String in buckets:
		var st: SurfaceTool = buckets[key]
		st.index()
		var mat: Material = solid
		var shadow := true
		if key == "Ground":
			mat = _shader_mat("guardian_ground", "guardian_arena_ground", {"grass_tex": "ground_grass_rd.jpg",
				"dirt_tex": "ground_dirt_rd.jpg", "stone_tex": "endless/guardian_stone.png", "noise_tex": "wind_noise_16_6.png"})
			shadow = false
		elif key == "Soft":
			mat = soft
		elif key == "Glow":
			mat = glow
			shadow = false
		_scene.add_child(_mesh_node(key, st.commit(), mat, shadow))

	var river := _shader_mat("guardian_river", "arena_moat", {"foam_tex": "swamp/water_foam.png"})
	var ri := _mesh_node("River", _river_mesh(), river, false)
	ri.position.y = -0.42
	_scene.add_child(ri)

	var fires := Node3D.new()
	fires.name = "Fires"
	_scene.add_child(fires)
	for i in FIRES.size():
		var f := StylizedFire.new()
		f.name = "Fire%d" % (i + 1)
		f.position = FIRES[i]
		f.radius = 0.5
		f.height = 1.15
		f.tongues = 6
		f.embers = 6
		fires.add_child(f)
	_own(_scene)
	var packed := PackedScene.new()
	packed.pack(_scene)
	var err := ResourceSaver.save(packed, OUT)
	print("Đã lưu %s (lỗi %d)" % [OUT, err])
	for c in _scene.get_children():
		if c is MeshInstance3D:
			print("  %s: %d tam giác, %d bề mặt" % [c.name, c.mesh.get_faces().size() / 3, c.mesh.get_surface_count()])
	src.free()
	_scene.free()
	quit(0 if err == OK else 1)


## Mặt nước con sông phía Nam: dải uốn theo tim sông (cùng công thức river_mid / river_half trong script Blender; z Godot = -y).
const RIVER_Z := 24.7
const RIVER_HALF := 2.5


func _river_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	var n := 72
	for i in n + 1:
		var x := -54.0 + 108.0 * i / n
		var mid := RIVER_Z - 0.0045 * x * x - 0.3 * sin(x * 0.27 + 0.8)
		var half := RIVER_HALF + 0.3 * sin(x * 0.23 + 1.0) + 0.25
		for k in 3:
			st.set_uv(Vector2(x, k * 0.5))
			st.add_vertex(Vector3(x, 0, mid + half * (k - 1.0)))
	for i in n:
		for k in 2:
			var b := i * 3 + k
			for q: int in [b, b + 3, b + 1, b + 1, b + 3, b + 4]:
				st.add_index(q)
	return st.commit()


func _own(n: Node) -> void:
	for c in n.get_children():
		c.owner = _scene
		if not c is StylizedFire:
			_own(c)


func _std_material(res_name: String) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.resource_name = res_name
	m.vertex_color_use_as_albedo = true
	return m


func _save_mat(m: Material, file: String) -> void:
	ResourceSaver.save(m, MAT_DIR + file + ".tres")
	m.take_over_path(MAT_DIR + file + ".tres")


func _shader_mat(file: String, shader: String, textures: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/%s.gdshader" % shader)
	for k: String in textures:
		m.set_shader_parameter(k, load("res://assets/textures/" + textures[k]))
	_save_mat(m, file)
	return m


func _mesh_node(n: String, mesh: ArrayMesh, mat: Material, shadow: bool) -> MeshInstance3D:
	mesh.surface_set_material(0, mat)
	var path := DIR + "%s.res" % n.to_snake_case()
	ResourceSaver.save(mesh, path, ResourceSaver.FLAG_COMPRESS)
	mesh.take_over_path(path)
	var mi := MeshInstance3D.new()
	mi.name = n
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## Dồn từng tam giác của một bề mặt glb vào nhóm: theo hướng (khối đặc) hoặc theo loại.
func _collect(buckets: Dictionary, node: String, arr: Array, mat: Material) -> void:
	var pos: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var nor: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV] if arr[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var info: Array = MATS.get(mat.resource_name if mat != null else "", ["solid", Color.WHITE])
	for t in range(0, idx.size(), 3):
		var c := (pos[idx[t]] + pos[idx[t + 1]] + pos[idx[t + 2]]) / 3.0
		var key := ""
		if node == "Ground":
			key = "Ground"
		elif info[0] == "soft":
			key = "Soft"
		elif info[0] == "glow":
			key = "Glow"
		elif node == "Fence":
			key = "Fence"
		elif node == "Gates" and absf(c.x) < 2.25 and c.z < 0.0 and c.y > 0.29 and mat.resource_name in ["GuardianIron", "GuardianBronze"]:
			key = "GateNorth"      # song sắt cổng Bắc rời ra để hạ xuống khi quầy thợ rèn mở
		else:
			key = "Props" + SECTORS[posmod(roundi(atan2(c.x, -c.z) / (PI / 2.0)), 4)]
		if not buckets.has(key):
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			buckets[key] = st
		var tool: SurfaceTool = buckets[key]
		for k in 3:
			var i := idx[t + k]
			var col: Color = info[1]
			if info[0] == "solid":      # tối nhẹ sát đất cho vật có khối
				var ao := lerpf(0.70, 1.0, smoothstep(0.0, 0.9, pos[i].y)) if pos[i].y > -0.5 else 0.70
				col = Color(col.r * ao, col.g * ao, col.b * ao)
			tool.set_color(col)
			tool.set_normal(nor[i] if key != "Soft" or absf(nor[i].y) > 0.5 else Vector3(nor[i].x * 0.4, 0.8, nor[i].z * 0.4).normalized())
			tool.set_uv(uv[i] if i < uv.size() else Vector2.ZERO)
			tool.add_vertex(pos[i])


## Sàn: mỗi viên 1 mảnh riêng (UV 0..1 trong viên, COLOR = sắc của viên) + dải viền sát bờ.
func _floor_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 116
	for i in RINGS.size() - 1:
		var cnt := 24 + 8 * i
		for k in cnt:
			var v := 1.0 + rng.randf_range(-0.13, 0.11)
			var w := rng.randf_range(-0.02, 0.02)
			var off := 0.5 * (i % 2)
			_arc(st, TAU * (k + off) / cnt, TAU * (k + 1 + off) / cnt, RINGS[i], RINGS[i + 1], 3, Color(v + w, v, v - w))
	for k in 72:      # viền tối sát bờ đá
		_arc(st, TAU * k / 72, TAU * (k + 1) / 72, RINGS[-1], FLOOR_EDGE, 1, Color(0.55, 0.55, 0.56))
	# lớp lót tối ngay dưới sàn: các vòng có số viên khác nhau nên mép không chung đỉnh, hở li ti lộ trời
	for k in 72:
		_arc(st, TAU * k / 72, TAU * (k + 1) / 72, SEAL_R - 0.1, FLOOR_EDGE, 1, Color(0.35, 0.35, 0.35), -0.015)
	return st.commit()


func _arc(st: SurfaceTool, a0: float, a1: float, r0: float, r1: float, parts: int, col: Color, y: float = 0.0) -> void:
	for p in parts:
		var u0 := float(p) / parts
		var u1 := float(p + 1) / parts
		var d0 := Vector3(cos(lerpf(a0, a1, u0)), 0, sin(lerpf(a0, a1, u0)))
		var d1 := Vector3(cos(lerpf(a0, a1, u1)), 0, sin(lerpf(a0, a1, u1)))
		var q := [[d0 * r0, Vector2(u0, 0)], [d0 * r1, Vector2(u0, 1)], [d1 * r1, Vector2(u1, 1)], [d1 * r0, Vector2(u1, 0)]]
		for k: int in [0, 1, 2, 0, 2, 3]:
			st.set_color(col)
			st.set_normal(Vector3.UP)
			st.set_uv(q[k][1])
			st.add_vertex(q[k][0] + Vector3.UP * y)


func _seal_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 72
	for k in n:
		var p := [Vector3.ZERO, Vector3(cos(TAU * k / n), 0, sin(TAU * k / n)) * SEAL_R,
			Vector3(cos(TAU * (k + 1) / n), 0, sin(TAU * (k + 1) / n)) * SEAL_R]
		for i: int in [0, 1, 2]:
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(p[i].x, p[i].z) / (2.0 * SEAL_HALF) + Vector2(0.5, 0.5))
			st.add_vertex(p[i])
	st.index()
	return st.commit()
