extends RefCounted

## Gộp thân quái (.glb nhiều bề mặt màu phẳng) thành 1 bề mặt, vẽ bằng `enemy_body.gdshader` (12/2026).
## Model quái sinh bằng script đều chung một kiểu vật liệu: màu phẳng × màu đỉnh, nhám 0,78, không ảnh, mắt / lõi phát
## sáng – nên nướng hết vào màu đỉnh được. Mỗi quái trước đây 5–10 bề mặt × 3 lớp (thân, nhuộm tối, gân tím) = 15–30
## lần vẽ, lúc trúng đòn thêm 1 lớp trắng; giờ 1. Model khác kiểu (Pharaoh, Rồng – có ảnh / kim loại) → `merged`
## trả về null, dùng đường cũ.
## Mesh gộp dùng chung giữa các con cùng loại; MeshInstance3D giữ mesh gốc ở meta `SRC_META` (quầng mắt đọc vật liệu gốc).

const SHADER := preload("res://assets/shaders/enemy_body.gdshader")
const SRC_META := &"body_src_mesh"

static var enabled := true
static var _cache := {}   # mesh gốc → ArrayMesh gộp (null = không gộp được)


static func merged(src: Mesh) -> ArrayMesh:
	if src == null:
		return null
	if _cache.has(src):
		return _cache[src]
	var out := _merge(src)
	_cache[src] = out
	return out


static func _plain(mat: Material) -> bool:
	var m := mat as StandardMaterial3D
	return m != null and m.albedo_texture == null and m.normal_texture == null and m.emission_texture == null \
			and m.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED and m.next_pass == null \
			and m.shading_mode == BaseMaterial3D.SHADING_MODE_PER_PIXEL \
			and is_zero_approx(m.metallic) and absf(m.roughness - 0.78) < 0.03


static func _merge(src: Mesh) -> ArrayMesh:
	var am := src as ArrayMesh
	if am == null or am.get_blend_shape_count() > 0 or am.get_surface_count() == 0:
		return null
	for i in am.get_surface_count():
		if not _plain(am.surface_get_material(i)) or am.surface_get_primitive_type(i) != Mesh.PRIMITIVE_TRIANGLES:
			return null
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var uvs := PackedVector2Array()
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	var index := PackedInt32Array()
	var per := -1   # số xương mỗi đỉnh
	for i in am.get_surface_count():
		var a := am.surface_get_arrays(i)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		if a[Mesh.ARRAY_NORMAL] == null:
			return null
		var b: PackedInt32Array = a[Mesh.ARRAY_BONES] if a[Mesh.ARRAY_BONES] != null else PackedInt32Array()
		var n_bone := b.size() / maxi(v.size(), 1)
		if per >= 0 and per != n_bone:
			return null
		per = n_bone
		var base := verts.size()
		verts.append_array(v)
		norms.append_array(a[Mesh.ARRAY_NORMAL])
		if per > 0:
			bones.append_array(b)
			weights.append_array(a[Mesh.ARRAY_WEIGHTS])
		var m := am.surface_get_material(i) as StandardMaterial3D
		var glow := m.emission_energy_multiplier if m.emission_enabled else 0.0
		var flat := m.emission if m.emission_enabled else m.albedo_color
		var src_col: Variant = a[Mesh.ARRAY_COLOR]
		var c := PackedColorArray()
		c.resize(v.size())
		if src_col == null or glow > 0.0:   # phần phát sáng không nhân bóng khe (vật liệu gốc cũng vậy)
			c.fill(flat)
		else:
			var sc: PackedColorArray = src_col
			for k in v.size():
				var s := sc[k]
				c[k] = Color(flat.r * s.r, flat.g * s.g, flat.b * s.b)
		cols.append_array(c)
		var u := PackedVector2Array()
		u.resize(v.size())
		u.fill(Vector2(glow, 0.0))
		uvs.append_array(u)
		var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v.size()))
		for k in ix.size():
			ix[k] += base
		index.append_array(ix)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_INDEX] = index
	if per > 0:
		arr[Mesh.ARRAY_BONES] = bones
		arr[Mesh.ARRAY_WEIGHTS] = weights
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if per == 8 else 0)
	out.custom_aabb = am.custom_aabb
	return out


## Đổi mọi mesh của `model` sang mesh gộp + vật liệu `mat`. Có mesh không gộp được → không đổi gì, trả về false.
static func apply(model: Node, mat: ShaderMaterial) -> bool:
	if not enabled:
		return false
	var list := model.find_children("*", "MeshInstance3D", true, false)
	if list.is_empty():
		return false
	for m: MeshInstance3D in list:
		if merged(m.mesh) == null:
			return false
	for m: MeshInstance3D in list:
		m.set_meta(SRC_META, m.mesh)
		m.mesh = merged(m.mesh)
		m.material_override = mat
	return true


## Mesh gốc (còn vật liệu theo bề mặt) của một MeshInstance3D đã / chưa gộp
static func source_mesh(mi: MeshInstance3D) -> Mesh:
	return mi.get_meta(SRC_META) if mi.has_meta(SRC_META) else mi.mesh
