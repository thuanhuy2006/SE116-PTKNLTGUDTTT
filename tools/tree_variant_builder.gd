class_name TreeVariantBuilder
extends RefCounted

## Sinh các kiểu cây mới từ "khuôn" cây của nhóm (assets/models/jungle/tree/tree.tscn):
## tán lá = các tấm lá (quad 4 đỉnh, UV (0,1) (1,0) (1,1) (0,0), billboard trong tree.gdshader, cắt bằng leaf_alpha.png)
## rải trên các khối hình (bầu dục / chóp nón); thân = ống trụ thon dọc đường gấp khúc, có thể có rễ bạnh và cành.
## Đơn vị model giống Tree.glb (cao ~24, thân ~10) để ForestTree thu nhỏ như cây gốc.
## Cổ thụ dùng model riêng (gnarled.tscn – tools/gnarled_tree_builder.gd).
## Mỗi kiểu ghi ra assets/models/jungle/tree_variants/<tên>.tscn (gốc "Tree" + "Cylinder" thân + "Icosphere" tán – cùng
## cấu trúc tree.tscn) và 2 mesh .res nhị phân. Chạy tools/build_tree_variants.gd (File → Run).

const OUT_DIR := "res://assets/models/jungle/tree_variants/"
const BASE_TREE := "res://assets/models/jungle/tree/tree.tscn"
## Mặt nạ hình lá (trắng = lá, mỗi tấm 1 lá to) – tách từ bộ lá trong Low poly foliege.blend; thiếu "mask" thì dùng lá tròn của cây gốc
const MASK_DIR := "res://assets/textures/leaf_masks/"
const BARK_TEX := "res://assets/textures/tree_bark_painted.png"

## Mỗi kiểu: màu lá (ngọn / đáy tán), màu thân, số lá, cỡ lá, mặt nạ hình lá, khối tán, thân + cành
const VARIANTS := {
	# Keo xòe: thân cao trơn chia 3 cành, tán dẹt rộng như cái ô – xanh vàng ấm
	"acacia": {
		"color": Color(0.7, 0.82, 0.24), "shade": Color(0.2, 0.42, 0.1), "bark": Color(0.47, 0.33, 0.2),
		"leaves": 4400, "leaf": 0.6, "seed": 11, "mask": "leaf_round", "leaf_scale": 0.28,
		"lumps": [
			["ell", Vector3(0, 18.5, 0), Vector3(10.5, 2.6, 10.0)],
			["ell", Vector3(-6.5, 17.2, 2.5), Vector3(6.0, 2.2, 5.5)],
			["ell", Vector3(6.0, 17.8, -2.0), Vector3(6.0, 2.3, 6.0)],
			["ell", Vector3(1.0, 20.2, -1.0), Vector3(6.0, 1.8, 6.0)],
		],
		"trunk": [[Vector3(0, 0, 0), 1.2], [Vector3(0.6, 6, 0.2), 1.0], [Vector3(0.2, 12, -0.3), 0.85], [Vector3(0, 16.5, 0), 0.7]],
		"branches": [
			[[Vector3(0.2, 12, -0.3), 0.6], [Vector3(-3.5, 15.5, 1.5), 0.45], [Vector3(-6.5, 17.5, 2.5), 0.3]],
			[[Vector3(0.2, 12.5, -0.3), 0.6], [Vector3(3.5, 15.8, -1.0), 0.45], [Vector3(6.0, 18, -2.0), 0.3]],
		],
		"flare": 0.3,
	},
	# Thông tầng: thân thẳng, 5 tầng chóp nón xếp chồng – xanh lục đậm ngả lam
	"conifer": {
		"color": Color(0.34, 0.7, 0.5), "shade": Color(0.06, 0.32, 0.27), "bark": Color(0.38, 0.26, 0.18),
		"leaves": 3600, "leaf": 0.7, "seed": 23, "mask": "leaf_pine", "leaf_scale": 0.4,
		"lumps": [
			["cone", Vector3(0, 3.5, 0), Vector3(7.5, 7.0, 7.5)],
			["cone", Vector3(0, 8.0, 0), Vector3(6.4, 6.0, 6.4)],
			["cone", Vector3(0, 12.0, 0), Vector3(5.2, 5.2, 5.2)],
			["cone", Vector3(0, 15.6, 0), Vector3(4.0, 4.6, 4.0)],
			["cone", Vector3(0, 18.8, 0), Vector3(2.6, 4.6, 2.6)],
		],
		"trunk": [[Vector3(0, 0, 0), 1.1], [Vector3(0, 10, 0), 0.8], [Vector3(0, 22, 0), 0.25]],
		"branches": [],
		"flare": 0.25,
	},
	# Cây hoa: tán tròn nhiều cụm, nở hoa hồng tím – hợp Rừng trăng
	"blossom": {
		"color": Color(1.0, 0.74, 0.92), "shade": Color(0.78, 0.36, 0.72), "bark": Color(0.36, 0.26, 0.24),
		"leaves": 4800, "leaf": 0.6, "seed": 37, "mask": "leaf_heart", "leaf_scale": 0.28,
		"lumps": [
			["ell", Vector3(0, 15.0, 0), Vector3(7.0, 5.5, 7.0)],
			["ell", Vector3(-5.5, 12.5, 2.0), Vector3(5.0, 4.2, 5.0)],
			["ell", Vector3(5.5, 13.5, -2.0), Vector3(5.0, 4.5, 5.0)],
			["ell", Vector3(1.0, 19.0, 1.0), Vector3(4.5, 3.6, 4.5)],
			["ell", Vector3(-1.5, 12.0, -5.0), Vector3(4.0, 3.5, 4.0)],
		],
		"trunk": [[Vector3(0, 0, 0), 1.2], [Vector3(-0.8, 5, 0.3), 1.0], [Vector3(0, 10, 0), 0.8]],
		"branches": [
			[[Vector3(0, 9, 0), 0.6], [Vector3(-4.5, 12, 1.8), 0.35]],
			[[Vector3(0, 9.5, 0), 0.6], [Vector3(4.5, 12.5, -1.8), 0.35]],
		],
		"flare": 0.35,
	},
	# Cây thu: tán thon cao hình giọt nước – cam đỏ
	"autumn": {
		"color": Color(1.0, 0.72, 0.22), "shade": Color(0.82, 0.3, 0.1), "bark": Color(0.33, 0.24, 0.18),
		"leaves": 4200, "leaf": 0.6, "seed": 51, "mask": "leaf_maple", "leaf_scale": 0.3,
		"lumps": [
			["ell", Vector3(0, 15.5, 0), Vector3(5.2, 9.0, 5.2)],
			["ell", Vector3(0.5, 9.5, 0.3), Vector3(4.6, 3.6, 4.6)],
			["ell", Vector3(-0.5, 22.0, -0.3), Vector3(3.0, 3.2, 3.0)],
		],
		"trunk": [[Vector3(0, 0, 0), 1.0], [Vector3(0.3, 8, 0), 0.75], [Vector3(0, 16, 0), 0.5]],
		"branches": [],
		"flare": 0.3,
	},
}


## Bản tán nhẹ "<tên>_lite" cho cây xa lối đi: số lá × LITE_LEAVES, lá (và cỡ billboard) × LITE_GROW
const LITE_LEAVES := 0.4
const LITE_GROW := 1.45


static func build_all() -> Error:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	for name: String in VARIANTS:
		var err := build_variant(name)
		if err == OK:
			err = build_variant(name, true)
		if err != OK:
			return err
	return OK


static func build_variant(name: String, lite := false) -> Error:
	var d: Dictionary = VARIANTS[name].duplicate()
	if lite:
		d["leaves"] = int(d["leaves"] * LITE_LEAVES)
		d["leaf"] = float(d["leaf"]) * LITE_GROW
		d["leaf_scale"] = float(d.get("leaf_scale", 1.0)) * LITE_GROW
		name += "_lite"
	var rng := RandomNumberGenerator.new()
	rng.seed = d["seed"]
	var canopy := _canopy(d, rng)
	var trunk := _trunk(d, rng)
	var err := ResourceSaver.save(canopy, OUT_DIR + name + "_canopy.res")
	if err == OK:
		err = ResourceSaver.save(trunk, OUT_DIR + name + "_trunk.res")
	if err != OK:
		return err
	canopy = load(OUT_DIR + name + "_canopy.res")
	trunk = load(OUT_DIR + name + "_trunk.res")
	# Vật liệu lá: lấy từ cây gốc, đổi màu
	var base: Node3D = load(BASE_TREE).instantiate()
	var leaf_mat: ShaderMaterial = (base.get_node("Icosphere") as MeshInstance3D).get_surface_override_material(0).duplicate()
	base.free()
	leaf_mat.set_shader_parameter("color", d["color"])
	leaf_mat.set_shader_parameter("shade_color", d["shade"])
	var aabb := canopy.get_aabb()
	leaf_mat.set_shader_parameter("shade_bottom", aabb.position.y)
	leaf_mat.set_shader_parameter("shade_top", aabb.end.y)
	leaf_mat.set_shader_parameter("rim_strength", d.get("rim", 0.35))
	if d.has("mask"):
		leaf_mat.set_shader_parameter("alpha", load(MASK_DIR + String(d["mask"]) + ".png"))
	# Cỡ tấm lá billboard (ForestTree nhân thêm theo cỡ cây): mặt nạ 1 lá to cần thu nhỏ để tán không thành mảng
	leaf_mat.set_shader_parameter("leaves_scale", d.get("leaf_scale", 1.0))
	var bark := StandardMaterial3D.new()
	# Vỏ gỗ vẽ tay (cùng texture với thân tree.tscn), phủ theo tọa độ thế giới; nhuộm nhẹ theo màu thân của từng kiểu
	bark.albedo_texture = load(BARK_TEX)
	bark.uv1_triplanar = true
	bark.uv1_world_triplanar = true
	bark.uv1_scale = Vector3(1.4, 0.9, 1.4)
	var tint: Color = d["bark"]
	bark.albedo_color = Color(0.85, 0.85, 0.85).lerp(Color(tint.r * 2.0, tint.g * 2.0, tint.b * 2.0), 0.35)
	bark.roughness = 1.0
	bark.cull_mode = BaseMaterial3D.CULL_DISABLED
	var root := Node3D.new()
	root.name = "Tree"
	var tm := MeshInstance3D.new()
	tm.name = "Cylinder"
	tm.mesh = trunk
	tm.set_surface_override_material(0, bark)
	root.add_child(tm)
	tm.owner = root
	var cm := MeshInstance3D.new()
	cm.name = "Icosphere"
	cm.mesh = canopy
	cm.set_surface_override_material(0, leaf_mat)
	cm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	root.add_child(cm)
	cm.owner = root
	var ps := PackedScene.new()
	err = ps.pack(root)
	root.free()
	if err == OK:
		err = ResourceSaver.save(ps, OUT_DIR + name + ".tscn")
	print("Cây %s: %d lá" % [name, int(d["leaves"])])
	return err


## Tấm lá rải trên mặt các khối (bầu dục / chóp nón), số lá chia theo diện tích gần đúng
static func _canopy(d: Dictionary, rng: RandomNumberGenerator) -> ArrayMesh:
	var lumps: Array = d["lumps"]
	var areas: Array[float] = []
	var total := 0.0
	for l in lumps:
		var r: Vector3 = l[2]
		var a := (r.x * r.z + r.x * r.y + r.y * r.z) if l[0] == "ell" else r.x * (r.x + sqrt(r.x * r.x + r.y * r.y))
		areas.append(a)
		total += a
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	var s: float = d["leaf"]
	var count: int = d["leaves"]
	for li in lumps.size():
		var l: Array = lumps[li]
		var c: Vector3 = l[1]
		var r: Vector3 = l[2]
		var k := int(round(count * areas[li] / total))
		for q in k:
			var p: Vector3
			var nrm: Vector3
			if l[0] == "ell":
				var dir := Vector3(rng.randfn(), rng.randfn() * 0.8 + 0.25, rng.randfn()).normalized()
				var depth := rng.randf_range(0.72, 1.0)
				p = c + dir * r * depth
				nrm = (dir / r * r.length()).normalized()
			else:
				# chóp nón: đáy ở c, đỉnh ở c + (0, r.y, 0); lá dày ở vành đáy
				var t := 1.0 - sqrt(rng.randf())
				var ang := rng.randf() * TAU
				var rad := r.x * (1.0 - t) * rng.randf_range(0.8, 1.05)
				p = c + Vector3(cos(ang) * rad, t * r.y + rng.randf_range(-0.4, 0.2), sin(ang) * rad)
				nrm = Vector3(cos(ang), 0.55, sin(ang)).normalized()
			# Hai trục tấm lá vuông góc pháp tuyến, xoay ngẫu nhiên
			var t1 := nrm.cross(Vector3(rng.randf() - 0.5, rng.randf() - 0.5, rng.randf() - 0.5)).normalized()
			if t1.length() < 0.01:
				t1 = Vector3.RIGHT
			# chiều quấn tam giác ngược pháp tuyến – giống tán lá gốc (Tree.glb), nếu không lá bị tối
			var t2 := t1.cross(nrm).normalized()
			var hs := s * rng.randf_range(0.85, 1.15)
			var b := v.size()
			for corner in [Vector2(0, 1), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0)]:
				v.append(p + t1 * (corner.x * 2.0 - 1.0) * hs + t2 * (corner.y * 2.0 - 1.0) * hs)
				n.append(nrm)
				uv.append(corner)
			idx.append_array([b, b + 1, b + 2, b, b + 3, b + 1])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


## Thân + cành: ống 10 cạnh dọc đường gấp khúc (đã làm mượt), rễ bạnh ở gốc thân chính
static func _trunk(d: Dictionary, rng: RandomNumberGenerator) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_tube(st, d["trunk"], d["flare"], rng, true)
	for br in d["branches"]:
		_tube(st, br, 0.0, rng, false)
	st.generate_normals()
	return st.commit()


static func _tube(st: SurfaceTool, path: Array, flare: float, rng: RandomNumberGenerator, roots: bool) -> void:
	# Làm mượt đường + bán kính (chia mỗi đoạn 4)
	var pts: Array[Vector3] = []
	var rad: Array[float] = []
	for i in path.size() - 1:
		var a: Vector3 = path[i][0]
		var b: Vector3 = path[i + 1][0]
		for k in 4:
			var t := k / 4.0
			pts.append(a.lerp(b, t))
			rad.append(lerpf(path[i][1], path[i + 1][1], t))
	pts.append(path[-1][0])
	rad.append(path[-1][1])
	var sides := 10
	var fins := 6
	var phase := rng.randf() * TAU
	var rings: Array = []
	var total_h := pts[-1].y - pts[0].y
	for i in pts.size():
		var fwd := (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
		var side := fwd.cross(Vector3.FORWARD if absf(fwd.z) < 0.9 else Vector3.RIGHT).normalized()
		var up := side.cross(fwd).normalized()
		var ring: Array[Vector3] = []
		for k in sides:
			var a := TAU * k / sides
			var r := rad[i] * (1.0 + 0.06 * sin(a * 3.0 + i))
			if roots and flare > 0.0:
				var h := (pts[i].y - pts[0].y) / maxf(total_h, 0.01)
				var fin := pow(maxf(0.0, cos(a * fins / 2.0 + phase)), 6.0)
				r *= 1.0 + flare * 2.2 * fin * pow(maxf(0.0, 1.0 - h * 3.0), 2.0) + flare * 0.4 * pow(maxf(0.0, 1.0 - h * 4.0), 2.0)
			ring.append(pts[i] + (side * cos(a) + up * sin(a)) * r)
		rings.append(ring)
	# gốc thân chính lún xuống đất
	if roots:
		for k in sides:
			rings[0][k].y -= 0.6
	for i in rings.size() - 1:
		for k in sides:
			var a: Vector3 = rings[i][k]
			var b: Vector3 = rings[i][(k + 1) % sides]
			var c: Vector3 = rings[i + 1][k]
			var e: Vector3 = rings[i + 1][(k + 1) % sides]
			for p in [a, c, b, b, c, e]:
				st.add_vertex(p)
	# nắp đầu
	var tip: Vector3 = pts[-1]
	for k in sides:
		st.add_vertex(rings[-1][k])
		st.add_vertex(tip + (pts[-1] - pts[-2]).normalized() * rad[-1] * 0.6)
		st.add_vertex(rings[-1][(k + 1) % sides])
