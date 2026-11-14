class_name GroundFloraBuilder
extends RefCounted

## Bộ cây cỏ mặt đất từ "Low poly foliege.blend" (hình khối xuất ra glb ở assets/models/jungle/flora/source/
## bằng Blender, đã bỏ vật liệu; cây khô = thân + cành của cây sồi / cây nhỏ, đã xóa lá):
##   fern (bụi dương xỉ), fern_tall (dương xỉ cao), ivy (mảng thường xuân – dán lên vách / thân cây),
##   lily (lá súng – thả trên mặt nước), dead_oak, dead_small (cây khô).
## Mỗi món ghi ra assets/models/jungle/flora/<tên>.tscn (gốc Node3D + MeshInstance3D "Mesh", mesh .res nhị phân).
## Lá: shader flora_card.gdshader (hình lá từ alpha của texture, màu theo bảng màu game); thân cây khô:
## vỏ gỗ vẽ tay tree_bark_painted.png phủ theo tọa độ thế giới. Chạy tools/build_ground_flora.gd (File → Run).

const SRC := "res://assets/models/jungle/flora/source/"
const OUT := "res://assets/models/jungle/flora/"
const TEX := "res://assets/textures/flora/"
const SHADER := "res://assets/shaders/flora_card.gdshader"
const BARK_TEX := "res://assets/textures/tree_bark_painted.png"

## [tên, file glb, tỉ lệ, kiểu vật liệu, màu ngọn, màu gốc, tham số thêm]
const ITEMS := [
	["fern", "fern", 1.0, "card:fern", Color(0.5, 0.86, 0.32), Color(0.08, 0.4, 0.2), {}],
	["fern_tall", "fern", 1.6, "card:fern", Color(0.38, 0.76, 0.3), Color(0.05, 0.32, 0.2), {"sway": 0.08}],
	["ivy", "ivy", 1.5, "card:ivy", Color(0.36, 0.7, 0.3), Color(0.12, 0.36, 0.18), {"flat_normal": true, "sway": 0.0}],
	["lily", "lily", 2.2, "card:lily", Color(0.42, 0.74, 0.36), Color(0.3, 0.6, 0.3), {"flat_normal": true, "sway": 0.0, "detail": 0.6}],
	["dead_oak", "dead_oak", 1.25, "bark", Color(0.6, 0.55, 0.5), Color(), {}],
	["dead_small", "dead_small", 1.1, "bark", Color(0.66, 0.6, 0.54), Color(), {}],
]


static func build_all() -> Error:
	for it in ITEMS:
		var err := _build(it)
		if err != OK:
			return err
	return OK


static func _build(it: Array) -> Error:
	var src: Node = load(SRC + String(it[1]) + ".glb").instantiate()
	var mis := src.find_children("*", "MeshInstance3D", true, false)
	if mis.is_empty():
		src.free()
		return ERR_FILE_CORRUPT
	var src_mi: MeshInstance3D = mis[0]
	# Gom mesh về gốc (0, 0, 0) ở chân, nhân tỉ lệ
	var k: float = it[2]
	# Transform của node trong glb (Blender giữ scale / xoay của object) → nướng vào đỉnh
	var xf := Transform3D.IDENTITY
	var n: Node = src_mi
	while n != null and n != src:
		if n is Node3D:
			xf = (n as Node3D).transform * xf
		n = n.get_parent()
	var st := SurfaceTool.new()
	st.create_from(src_mi.mesh, 0)
	var arr := st.commit_to_arrays()
	src.free()
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var nr: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var lo := Vector3(INF, INF, INF)
	var hi := -lo
	for i in v.size():
		v[i] = xf * v[i]
		lo = lo.min(v[i])
		hi = hi.max(v[i])
		if nr.size() > i:
			nr[i] = (xf.basis * nr[i]).normalized()
	var off := Vector3(-(lo.x + hi.x) * 0.5, -lo.y, -(lo.z + hi.z) * 0.5)
	for i in v.size():
		v[i] = (v[i] + off) * k
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = nr
	arr[Mesh.ARRAY_TANGENT] = null
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var name: String = it[0]
	var err := ResourceSaver.save(mesh, OUT + name + "_mesh.res")
	if err != OK:
		return err
	mesh = load(OUT + name + "_mesh.res")
	var mat: Material
	var kind: String = it[3]
	if kind.begins_with("card:"):
		var sm := ShaderMaterial.new()
		sm.shader = load(SHADER)
		sm.set_shader_parameter("tex", load(TEX + kind.substr(5) + ".png"))
		sm.set_shader_parameter("color", it[4])
		sm.set_shader_parameter("shade_color", it[5])
		sm.set_shader_parameter("shade_top", maxf(mesh.get_aabb().size.y, 0.2))
		var extra: Dictionary = it[6]
		for key: String in extra:
			sm.set_shader_parameter(key, extra[key])
		mat = sm
	else:
		var bm := StandardMaterial3D.new()
		bm.albedo_texture = load(BARK_TEX)
		bm.albedo_color = it[4]
		bm.uv1_triplanar = true
		bm.uv1_world_triplanar = true
		bm.uv1_scale = Vector3(1.6, 1.0, 1.6)
		bm.roughness = 1.0
		mat = bm
	var root := Node3D.new()
	root.name = name.to_pascal_case()
	var mi := MeshInstance3D.new()
	mi.name = "Mesh"
	mi.mesh = mesh
	mi.material_override = mat
	if kind.begins_with("card:"):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if name in ["lily", "ivy"] else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	root.add_child(mi)
	mi.owner = root
	var ps := PackedScene.new()
	err = ps.pack(root)
	root.free()
	if err == OK:
		err = ResourceSaver.save(ps, OUT + name + ".tscn")
	print("Cây cỏ %s: %d đỉnh, cao %.2f m" % [name, v.size(), mesh.get_aabb().size.y])
	return err
