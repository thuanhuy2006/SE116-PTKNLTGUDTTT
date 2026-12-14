class_name MeshMerge
extends RefCounted

## Gộp các MeshInstance3D TĨNH dưới một node thành 1 MeshInstance3D – mỗi vật liệu 1 bề mặt (12/2026, bản điện thoại).
## Vật dựng từ nhiều khối nhỏ (bụi gai ThornHedge: ~70 khối trụ thân + gai) tốn mỗi khối 1 lần vẽ – cộng thêm 1 lần nếu
## đang có viền sáng `material_overlay` (InteractHighlight). Đo trên điện thoại thật: GPU / trình duyệt tốn theo SỐ LẦN
## VẼ, một bụi gai trong khung hình ăn ~144 lần vẽ.
## Chỉ gộp mesh lá (không có node con), không skin, đang hiện; vật liệu giữ nguyên đối tượng (đặt làm surface override)
## nên code đổi màu / mờ theo vật liệu (DayNightObject) vẫn chạy. Mesh gộp không di chuyển riêng từng khối được nữa –
## chỉ dùng cho phần hình đứng yên tương đối với `root` (cả khối vẫn co giãn / xoay / ẩn theo `root` được).


## Gộp; trả về MeshInstance3D mới (con của `root`) hoặc null nếu ít hơn `min_parts` khối. Khối đã gộp bị gỡ khỏi cây.
## `cache`: nhớ kết quả theo đường dẫn model + vật liệu từng khối – các bản sao CÙNG model dùng lại mesh đã gộp, khỏi đọc
## ngược mesh từ GPU lần nữa (web điện thoại: Sa mạc ~40 lều / khối đá gộp lúc vào màn tốn ~6 s).
static var _cache := {}


static func merge(root: Node3D, min_parts := 2, merged_name := "Merged", cache := false) -> MeshInstance3D:
	if root == null:
		return null
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null and tree.has_meta(&"no_mesh_merge"):   # công cụ đo: `nomerge=1` để so với khi chưa gộp
		return null
	var parts: Array[MeshInstance3D] = []
	for m in root.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh == null or mi.skin != null or mi.get_child_count() > 0 or not _shown_within(mi, root):
			continue
		parts.append(mi)
	if parts.size() < min_parts:
		return null
	var ckey := ""
	if cache and root.scene_file_path != "":
		var ids := PackedStringArray([root.scene_file_path])
		for mi in parts:
			ids.append("%d:%d" % [mi.mesh.get_instance_id(), mi.material_override.get_instance_id() if mi.material_override else 0])
			for si in mi.mesh.get_surface_count():
				var sm := mi.get_surface_override_material(si)
				ids.append(str(sm.get_instance_id() if sm else 0))
			ids.append(str(_relative(mi, root)))
		ckey = "|".join(ids)
		if _cache.has(ckey):
			var c: Array = _cache[ckey]
			return _attach(root, parts, merged_name, c[0], c[1])
		var baked := _load_baked(root.scene_file_path, parts, root)
		if not baked.is_empty():
			_cache[ckey] = baked
			return _attach(root, parts, merged_name, baked[0], baked[1])
	var tools := {}   # id vật liệu -> SurfaceTool
	var mats := {}    # id vật liệu -> Material
	var order := []
	var prims := {}   # id vật liệu -> [v, n, tangent, uv, idx] – khối PrimitiveMesh gộp trên CPU
	var prim_order := []
	for mi in parts:
		var xf := _relative(mi, root)
		if mi.mesh is PrimitiveMesh:
			# PrimitiveMesh: đọc mảng của MẪU đơn vị cùng dạng rồi co giãn (`_prim_arrays`) – đọc mảng là đọc ngược GPU,
			# mỗi dạng chỉ một lần (web điện thoại: bụi gai ~72 khối trụ từng tốn 0,3–0,75 s mỗi bụi lúc vào màn)
			var pmat: Material = mi.material_override
			if pmat == null:
				pmat = mi.get_surface_override_material(0)
			if pmat == null:
				pmat = (mi.mesh as PrimitiveMesh).material
			var pkey := pmat.get_instance_id() if pmat != null else 0
			if not prims.has(pkey):
				prims[pkey] = [PackedVector3Array(), PackedVector3Array(), PackedFloat32Array(), PackedVector2Array(), PackedInt32Array()]
				mats[pkey] = pmat
				prim_order.append(pkey)
			var pa: Array = _prim_arrays(mi.mesh as PrimitiveMesh)
			_append_arrays(prims[pkey], pa[0], xf * (pa[1] as Transform3D))
			continue
		for si in mi.mesh.get_surface_count():
			if mi.mesh is ArrayMesh and (mi.mesh as ArrayMesh).surface_get_primitive_type(si) != Mesh.PRIMITIVE_TRIANGLES:
				continue   # PrimitiveMesh (hộp, trụ…) luôn là tam giác
			var mat: Material = mi.material_override
			if mat == null:
				mat = mi.get_surface_override_material(si)
			if mat == null:
				mat = mi.mesh.surface_get_material(si)
			var key := mat.get_instance_id() if mat != null else 0
			if not tools.has(key):
				var st := SurfaceTool.new()
				st.begin(Mesh.PRIMITIVE_TRIANGLES)
				tools[key] = st
				mats[key] = mat
				order.append(key)
			(tools[key] as SurfaceTool).append_from(mi.mesh, si, xf)
	var am := ArrayMesh.new()
	for key in order:
		(tools[key] as SurfaceTool).commit(am)
	var mat_list := []
	for key in order:
		mat_list.append(mats[key])
	for key in prim_order:
		var acc: Array = prims[key]
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = acc[0]
		arr[Mesh.ARRAY_NORMAL] = acc[1]
		if (acc[2] as PackedFloat32Array).size() == (acc[0] as PackedVector3Array).size() * 4:
			arr[Mesh.ARRAY_TANGENT] = acc[2]
		if (acc[3] as PackedVector2Array).size() == (acc[0] as PackedVector3Array).size():
			arr[Mesh.ARRAY_TEX_UV] = acc[3]
		arr[Mesh.ARRAY_INDEX] = acc[4]
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		mat_list.append(mats[key])
	if ckey != "":
		_cache[ckey] = [am, mat_list]
	return _attach(root, parts, merged_name, am, mat_list)


## File mesh gộp dựng sẵn cho model (tools/build_merged_models.gd) – `<model>_merged.res` cạnh file model
static func baked_path(scene_path: String) -> String:
	return scene_path.get_basename() + "_merged.res" if scene_path != "" else ""


## Dấu nhận dạng bố cục các khối (mesh, số bề mặt, vị trí tương đối) – mesh dựng sẵn chỉ dùng khi bản trong màn khớp
static func layout_signature(parts: Array[MeshInstance3D], root: Node3D) -> String:
	var ids := PackedStringArray()
	for mi in parts:
		ids.append("%s#%d@%s" % [mi.name, mi.mesh.get_surface_count(), str(_relative(mi, root))])
	return "|".join(ids)


## Vật liệu theo thứ tự bề mặt mesh gộp (cùng thứ tự `merge` dùng) – chỉ cho mesh không phải PrimitiveMesh
static func _mat_order(parts: Array[MeshInstance3D]) -> Array:
	var seen := {}
	var out := []
	for mi in parts:
		for si in mi.mesh.get_surface_count():
			if mi.mesh is ArrayMesh and (mi.mesh as ArrayMesh).surface_get_primitive_type(si) != Mesh.PRIMITIVE_TRIANGLES:
				continue
			var mat: Material = mi.material_override
			if mat == null:
				mat = mi.get_surface_override_material(si)
			if mat == null:
				mat = mi.mesh.surface_get_material(si)
			var key := mat.get_instance_id() if mat != null else 0
			if not seen.has(key):
				seen[key] = true
				out.append(mat)
	return out


## [mesh, vật liệu] từ file dựng sẵn, hoặc [] nếu không có / không khớp. Gộp lúc chạy phải đọc ngược mesh từ GPU
## (web điện thoại: Sa mạc 8 loại lều / khối đá ~2,2 s lúc vào màn).
static func _load_baked(scene_path: String, parts: Array[MeshInstance3D], root: Node3D) -> Array:
	var bp := baked_path(scene_path)
	if bp == "" or not ResourceLoader.exists(bp):
		return []
	for mi in parts:
		if mi.mesh is PrimitiveMesh:
			return []
	var am := load(bp) as ArrayMesh
	if am == null or str(am.get_meta(&"layout", "")) != layout_signature(parts, root):
		return []
	var mats := _mat_order(parts)
	if mats.size() != am.get_surface_count():
		return []
	baked_hits += 1
	return [am, mats]


static var baked_hits := 0   # số lần dùng mesh gộp dựng sẵn (test)


static var _prim_cache := {}   # dạng khối → mảng của mẫu đơn vị


## [mảng, transform co giãn] của một PrimitiveMesh: trụ / hộp dùng mẫu đơn vị chung theo dạng (tỉ lệ bán kính, số cạnh…),
## khối khác đọc thẳng (mỗi mesh một lần)
static func _prim_arrays(m: PrimitiveMesh) -> Array:
	var key := ""
	var scale := Vector3.ONE
	var make: PrimitiveMesh = null
	if m is CylinderMesh:
		var c := m as CylinderMesh
		var base := maxf(c.bottom_radius, c.top_radius)
		if base > 0.0 and c.height > 0.0:
			var tr := c.top_radius / base
			var br := c.bottom_radius / base
			key = "cyl|%.4f|%.4f|%d|%d|%d|%d" % [tr, br, c.radial_segments, c.rings, int(c.cap_top), int(c.cap_bottom)]
			scale = Vector3(base, c.height, base)
			if not _prim_cache.has(key):
				var u := CylinderMesh.new()
				u.top_radius = tr
				u.bottom_radius = br
				u.height = 1.0
				u.radial_segments = c.radial_segments
				u.rings = c.rings
				u.cap_top = c.cap_top
				u.cap_bottom = c.cap_bottom
				make = u
	elif m is BoxMesh:
		var bx := m as BoxMesh
		if bx.size.x > 0.0 and bx.size.y > 0.0 and bx.size.z > 0.0:
			key = "box|%d|%d|%d" % [bx.subdivide_width, bx.subdivide_height, bx.subdivide_depth]
			scale = bx.size
			if not _prim_cache.has(key):
				var ub := BoxMesh.new()
				ub.subdivide_width = bx.subdivide_width
				ub.subdivide_height = bx.subdivide_height
				ub.subdivide_depth = bx.subdivide_depth
				make = ub
	if key == "":
		return [m.get_mesh_arrays(), Transform3D.IDENTITY]
	if make != null:
		_prim_cache[key] = make.get_mesh_arrays()
	return [_prim_cache[key], Transform3D(Basis.from_scale(scale), Vector3.ZERO)]


## Nối mảng của một khối (đã đặt theo `xf`) vào bộ gộp [v, n, tangent, uv, idx]
static func _append_arrays(acc: Array, a: Array, xf: Transform3D) -> void:
	var src: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var v: PackedVector3Array = acc[0]
	var base := v.size()
	v.append_array(xf * src)
	acc[0] = v
	var nb := Transform3D(xf.basis.inverse().transposed(), Vector3.ZERO)   # khối co giãn không đều; shader tự chuẩn hóa
	var n: PackedVector3Array = acc[1]
	if a[Mesh.ARRAY_NORMAL] != null:
		n.append_array(nb * (a[Mesh.ARRAY_NORMAL] as PackedVector3Array))
	acc[1] = n
	var t: PackedFloat32Array = acc[2]
	if a[Mesh.ARRAY_TANGENT] != null:
		var st: PackedFloat32Array = a[Mesh.ARRAY_TANGENT]
		var b := xf.basis
		for i in range(0, st.size(), 4):
			var tv := b * Vector3(st[i], st[i + 1], st[i + 2])
			t.append(tv.x)
			t.append(tv.y)
			t.append(tv.z)
			t.append(st[i + 3])
	acc[2] = t
	var uv: PackedVector2Array = acc[3]
	if a[Mesh.ARRAY_TEX_UV] != null:
		uv.append_array(a[Mesh.ARRAY_TEX_UV])
	acc[3] = uv
	var idx: PackedInt32Array = acc[4]
	if a[Mesh.ARRAY_INDEX] == null:
		idx.append_array(PackedInt32Array(range(base, base + src.size())))
	else:
		for i in (a[Mesh.ARRAY_INDEX] as PackedInt32Array):
			idx.append(base + i)
	acc[4] = idx


static func _attach(root: Node3D, parts: Array[MeshInstance3D], merged_name: String, am: Mesh, mat_list: Array) -> MeshInstance3D:
	var out := MeshInstance3D.new()
	out.name = merged_name
	out.mesh = am
	out.cast_shadow = parts[0].cast_shadow
	out.layers = parts[0].layers
	for i in mat_list.size():
		out.set_surface_override_material(i, mat_list[i])
	for mi in parts:
		mi.get_parent().remove_child(mi)
		mi.queue_free()
	root.add_child(out)
	return out


static var _color_mat: StandardMaterial3D = null


## Gộp các khối MÀU TRƠN (StandardMaterial3D không ảnh, không trong suốt, không tự sáng) là con TRỰC TIẾP của `root` thành
## đúng 1 lần vẽ: màu vật liệu nướng vào màu đỉnh. Dùng cho nhân vật / đồ vật dựng bằng code từ nhiều khối mỗi khối một màu
## (Bác Thợ Rèn: 48 khối → 6 lần vẽ). Bộ phận cử động riêng thì để dưới Node3D riêng rồi gộp từng bộ phận.
static func merge_colors(root: Node3D, merged_name := "Merged") -> MeshInstance3D:
	var tree := Engine.get_main_loop() as SceneTree
	if root == null or (tree != null and tree.has_meta(&"no_mesh_merge")):
		return null
	var parts: Array[MeshInstance3D] = []
	for c in root.get_children():
		var mi := c as MeshInstance3D
		if mi == null or mi.mesh == null or not mi.visible or mi.get_child_count() > 0 or mi.mesh.get_surface_count() != 1:
			continue
		var m := mi.get_active_material(0) as StandardMaterial3D
		if m == null or m.albedo_texture != null or m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or m.emission_enabled:
			continue
		parts.append(mi)
	if parts.size() < 2:
		return null
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var col := PackedColorArray()
	var idx := PackedInt32Array()
	for mi in parts:
		var a := (mi.mesh as PrimitiveMesh).get_mesh_arrays() if mi.mesh is PrimitiveMesh else mi.mesh.surface_get_arrays(0)
		var src: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var base := v.size()
		v.append_array(mi.transform * src)
		var nb := mi.transform.basis.inverse().transposed()   # khối co giãn không đều
		for nn in (a[Mesh.ARRAY_NORMAL] as PackedVector3Array):
			n.append((nb * nn).normalized())
		var c := PackedColorArray()
		c.resize(src.size())
		c.fill((mi.get_active_material(0) as StandardMaterial3D).albedo_color)
		col.append_array(c)
		if a[Mesh.ARRAY_INDEX] == null:
			idx.append_array(PackedInt32Array(range(base, base + src.size())))
		else:
			for i in (a[Mesh.ARRAY_INDEX] as PackedInt32Array):
				idx.append(base + i)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_COLOR] = col
	arr[Mesh.ARRAY_INDEX] = idx
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	if _color_mat == null:
		_color_mat = StandardMaterial3D.new()
		_color_mat.vertex_color_use_as_albedo = true
		_color_mat.vertex_color_is_srgb = true
		_color_mat.roughness = (parts[0].get_active_material(0) as StandardMaterial3D).roughness
	var out := MeshInstance3D.new()
	out.name = merged_name
	out.mesh = am
	out.material_override = _color_mat
	out.cast_shadow = parts[0].cast_shadow
	out.layers = parts[0].layers
	for mi in parts:
		root.remove_child(mi)
		mi.queue_free()
	root.add_child(out)
	return out


## Transform của `n` tính trong hệ của `top` (không cần nằm trong cây scene)
static func _relative(n: Node3D, top: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var cur: Node = n
	while cur != null and cur != top:
		if cur is Node3D:
			xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf


static func _shown_within(n: Node, top: Node) -> bool:
	var cur := n
	while cur != null and cur != top:
		if cur is Node3D and not (cur as Node3D).visible:
			return false
		cur = cur.get_parent()
	return cur == top
