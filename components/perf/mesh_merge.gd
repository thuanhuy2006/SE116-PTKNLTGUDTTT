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
static func merge(root: Node3D, min_parts := 2, merged_name := "Merged") -> MeshInstance3D:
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
	var tools := {}   # id vật liệu -> SurfaceTool
	var mats := {}    # id vật liệu -> Material
	var order := []
	for mi in parts:
		var xf := _relative(mi, root)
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
	var out := MeshInstance3D.new()
	out.name = merged_name
	out.mesh = am
	out.cast_shadow = parts[0].cast_shadow
	out.layers = parts[0].layers
	for i in order.size():
		out.set_surface_override_material(i, mats[order[i]])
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
		var a := mi.mesh.surface_get_arrays(0)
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
