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
