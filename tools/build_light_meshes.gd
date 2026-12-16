extends SceneTree
## Dựng mesh nhẹ dùng lúc đánh (12/2026, PROCESS.md – tụt khung hình lúc đánh / tung chiêu):
## - Kiếm: assets/models/weapon/sword/legendsword_clean.res (3,6k tam giác – kiếm cầm tay) và legendsword_storm.res
##   (0,5k – 30 thanh của bão kiếm E), từ JSON của tools/blender/reduce_sword.py.
## - Phân thân chiêu R Súng: assets/models/foxy/foxy_clone_mesh.res – Foxy.glb ở mức LOD thấp, 9 bề mặt gộp thành 1, màu
##   (cả ảnh vải / mặt) nướng vào màu đỉnh, giữ xương + trọng số nên dùng thẳng với skin / animation của Foxy.glb.
## Chạy CÓ renderer (cần đọc LOD của mesh): godot --path . --script res://tools/build_light_meshes.gd -- <đầu JSON kiếm>
## Không đưa tham số thì chỉ dựng lại mesh phân thân.

const SWORD := "res://assets/models/weapon/sword/legendsword"
const FOXY := "res://assets/models/foxy/Foxy.glb"
const CLONE := "res://assets/models/foxy/foxy_clone_mesh.res"
## Phân thân cao ~1,3 m trên màn hình: lấy LOD đầu tiên có sai số ≥ mức này (đơn vị model)
const CLONE_EDGE := 0.02


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_sword(String(args[0]) + "_0.json", SWORD + "_clean.res")
		_sword(String(args[0]) + "_1.json", SWORD + "_storm.res")
	_clone()
	quit()


func _sword(src: String, out: String) -> void:
	var glb := (load(SWORD + ".glb") as PackedScene).instantiate()
	var mat := (glb.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh.surface_get_material(0)
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(src))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in (d["v"] as Array).size() / 3:
		st.set_normal(Vector3(d["n"][k * 3], d["n"][k * 3 + 1], d["n"][k * 3 + 2]))
		st.set_uv(Vector2(d["u"][k * 2], d["u"][k * 2 + 1]))
		st.add_vertex(Vector3(d["v"][k * 3], d["v"][k * 3 + 1], d["v"][k * 3 + 2]))
	st.index()
	var m := st.commit()
	m.surface_set_material(0, mat)
	print(out, " lưu ", ResourceSaver.save(m, out, ResourceSaver.FLAG_COMPRESS), " tam giác ", m.surface_get_array_index_len(0) / 3,
		" vật liệu ", mat.resource_path)
	glb.free()


func _clone() -> void:
	var glb := (load(FOXY) as PackedScene).instantiate()
	var mesh := (glb.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh as ArrayMesh
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var b := PackedInt32Array()
	var w := PackedFloat32Array()
	var idx := PackedInt32Array()
	for s in mesh.get_surface_count():
		var a := mesh.surface_get_arrays(s)
		var pos: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var nor: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV] if a[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
		var bo: PackedInt32Array = a[Mesh.ARRAY_BONES]
		var we: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
		var per := bo.size() / pos.size()
		var src := _pick_lod(mesh, s, a[Mesh.ARRAY_INDEX])
		var mat := mesh.surface_get_material(s) as BaseMaterial3D
		var img: Image = null
		if mat != null and mat.albedo_texture != null:
			img = mat.albedo_texture.get_image()
			if img.is_compressed():
				img.decompress()
		var remap := {}
		for i in src:
			if not remap.has(i):
				remap[i] = v.size()
				v.append(pos[i])
				n.append(nor[i])
				var col := mat.albedo_color if mat != null else Color.WHITE
				if img != null and i < uv.size():
					var px := Vector2i(int(fposmod(uv[i].x, 1.0) * img.get_width()), int(fposmod(uv[i].y, 1.0) * img.get_height()))
					col *= img.get_pixel(mini(px.x, img.get_width() - 1), mini(px.y, img.get_height() - 1))
				col.a = 1.0
				c.append(col)
				# 4 xương nặng nhất
				var order := range(per)
				order.sort_custom(func(x: int, y: int) -> bool: return we[i * per + x] > we[i * per + y])
				var sum := 0.0
				for k in 4:
					sum += we[i * per + int(order[k])]
				for k in 4:
					b.append(bo[i * per + int(order[k])])
					w.append(we[i * per + int(order[k])] / maxf(sum, 0.0001))
			idx.append(int(remap[i]))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_COLOR] = c
	arr[Mesh.ARRAY_BONES] = b
	arr[Mesh.ARRAY_WEIGHTS] = w
	arr[Mesh.ARRAY_INDEX] = idx
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	print(CLONE, " lưu ", ResourceSaver.save(out, CLONE, ResourceSaver.FLAG_COMPRESS), " đỉnh ", v.size(), " tam giác ", idx.size() / 3)
	glb.free()


func _pick_lod(mesh: ArrayMesh, s: int, full: PackedInt32Array) -> PackedInt32Array:
	var d := RenderingServer.mesh_get_surface(mesh.get_rid(), s)
	var wide := int(d["vertex_count"]) > 65535
	for l: Dictionary in d.get("lods", []):
		if float(l["edge_length"]) >= CLONE_EDGE:
			var raw: PackedByteArray = l["index_data"]
			var out := PackedInt32Array()
			for i in raw.size() / (4 if wide else 2):
				out.append(raw.decode_u32(i * 4) if wide else raw.decode_u16(i * 2))
			return out
	return full
