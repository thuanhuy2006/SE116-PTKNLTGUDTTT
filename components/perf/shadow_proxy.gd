extends RefCounted

## Bóng mặt trời của phần ĐỨNG YÊN trong phòng vẽ bằng một khối vô hình thay cho từng mảnh (12/2026).
## Đo ở phòng Pharaoh: ~200 trong 334 lượt vẽ mỗi khung là vẽ bóng, ~5 ms trên máy tính dùng card tích hợp. Khối này gộp
## mọi mảnh lại (chỉ còn vị trí đỉnh, `SHADOWS_ONLY`), mảnh gốc thôi đổ bóng – hình bóng giữ nguyên.
## KHÔNG đưa vào: vật di chuyển (cửa, nắp quan tài), vật camera làm mờ đi khi che Foxy (bóng phải mất theo), vật liệu
## trong suốt / đung đưa. Dùng qua `Level.shadow_static` / `shadow_own`.

const NAME := "ShadowProxy"


## `roots`: gộp mọi mesh bên dưới; `own`: các nhánh vẫn tự đổ bóng. Trả về null nếu màn không có bóng mặt trời (mức Thấp).
static func build(level: Node3D, roots: Array[NodePath], own: Array[NodePath]) -> MeshInstance3D:
	if roots.is_empty() or not level.find_children("*", "DirectionalLight3D", true, false).any(func(l: DirectionalLight3D) -> bool: return l.shadow_enabled and l.visible):
		return null
	var keep: Array[Node] = []
	for p in own:
		if level.has_node(p):
			keep.append(level.get_node(p))
	var acc := {}      # cull_mode → [đỉnh, chỉ số]
	var read := {}     # "id mesh:bề mặt" → [mảng, transform mẫu] – đọc mesh là đọc ngược GPU trên web, mỗi mesh một lần
	var done: Array[MeshInstance3D] = []
	var to_level := level.global_transform.affine_inverse()
	for p in roots:
		var top := level.get_node_or_null(p)
		if top == null:
			continue
		for mi: MeshInstance3D in top.find_children("*", "MeshInstance3D", true, false):
			if _fits(mi) and not keep.any(func(k: Node) -> bool: return k == mi or k.is_ancestor_of(mi)):
				_add(mi, to_level * mi.global_transform, acc, read)
				done.append(mi)
	if done.is_empty():
		return null
	var mesh := ArrayMesh.new()
	for cull: int in acc:
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = acc[cull][0]
		arr[Mesh.ARRAY_INDEX] = acc[cull][1]
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var mat := StandardMaterial3D.new()
		mat.cull_mode = cull as BaseMaterial3D.CullMode
		mesh.surface_set_material(mesh.get_surface_count() - 1, mat)
	var out := MeshInstance3D.new()
	out.name = NAME
	out.mesh = mesh
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	out.add_to_group(&"xray_ignore")      # không phải vật che Foxy
	out.add_to_group(&"no_highlight")
	level.add_child(out)
	for mi in done:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return out


static func _fits(mi: MeshInstance3D) -> bool:
	if mi.mesh == null or mi.skin != null or not mi.is_visible_in_tree() or mi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_ON:
		return false
	for i in mi.mesh.get_surface_count():
		var m := mi.get_active_material(i) as BaseMaterial3D
		if m == null or m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or m.billboard_mode != BaseMaterial3D.BILLBOARD_DISABLED:
			return false
		if mi.mesh is ArrayMesh and (mi.mesh as ArrayMesh).surface_get_primitive_type(i) != Mesh.PRIMITIVE_TRIANGLES:
			return false
	return true


static func _add(mi: MeshInstance3D, xf: Transform3D, acc: Dictionary, read: Dictionary) -> void:
	for i in mi.mesh.get_surface_count():
		var key := "%d:%d" % [mi.mesh.get_instance_id(), i]
		if not read.has(key):
			read[key] = MeshMerge._prim_arrays(mi.mesh) if mi.mesh is PrimitiveMesh else [mi.mesh.surface_get_arrays(i), Transform3D.IDENTITY]
		var a: Array = read[key][0]
		var full := xf * (read[key][1] as Transform3D)
		var verts := full * (a[Mesh.ARRAY_VERTEX] as PackedVector3Array)
		var idx := PackedInt32Array()
		if a[Mesh.ARRAY_INDEX] != null:
			idx = (a[Mesh.ARRAY_INDEX] as PackedInt32Array).duplicate()
		if idx.is_empty():
			idx = PackedInt32Array(range(verts.size()))
		var cull := (mi.get_active_material(i) as BaseMaterial3D).cull_mode
		if not acc.has(cull):
			acc[cull] = [PackedVector3Array(), PackedInt32Array()]
		var base: int = (acc[cull][0] as PackedVector3Array).size()
		if full.basis.determinant() < 0.0:   # lật gương: đảo chiều tam giác để mặt trước vẫn là mặt trước
			idx.reverse()
		for k in idx.size():
			idx[k] += base
		var vv: PackedVector3Array = acc[cull][0]
		vv.append_array(verts)
		var ii: PackedInt32Array = acc[cull][1]
		ii.append_array(idx)
		acc[cull] = [vv, ii]
