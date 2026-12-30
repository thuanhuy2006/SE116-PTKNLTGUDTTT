extends RefCounted

## Gộp thân quái (.glb nhiều bề mặt màu phẳng) thành 1 bề mặt, vẽ bằng `enemy_body.gdshader` (12/2026).
## Model quái sinh bằng script đều chung một kiểu vật liệu: màu phẳng × màu đỉnh, nhám 0,78, không ảnh, mắt / lõi phát
## sáng – nên nướng hết vào màu đỉnh được. Mỗi quái trước đây 5–10 bề mặt × 3 lớp (thân, nhuộm tối, gân tím) = 15–30
## lần vẽ, lúc trúng đòn thêm 1 lớp trắng; giờ 1. Model khác kiểu (Pharaoh, Rồng – có ảnh) → `merged`
## trả về null, dùng đường cũ. Độ nhám / kim loại từng bề mặt nén vào UV.y (`pbr_code`).
## Mesh gộp dùng chung giữa các con cùng loại; MeshInstance3D giữ mesh gốc ở meta `SRC_META` (quầng mắt đọc vật liệu gốc).

const FlashLight := preload("res://components/perf/flash_light.gd")
const SHADER := preload("res://assets/shaders/enemy_body.gdshader")
const SRC_META := &"body_src_mesh"

static var enabled := true
static var _cache := {}   # mesh gốc → ArrayMesh gộp (null = không gộp được)
## Vật liệu mắt có quầng sáng (ForestEnemy.eye_glare)
const EYE_MATS := ["EyeGlow", "WolfEye", "LavaEye"]
const EYE_META := &"eye_boxes"
static var _eye_cache := {}   # "id mesh gốc:bề mặt" → [[lo, hi], …]

## Mesh gộp + khung bao mắt dựng sẵn cạnh model (tools/build_enemy_bodies.gd): `<model>_body<k>.res`, k = thứ tự
## MeshInstance3D trong model. Tính lúc chạy thì đọc ngược mesh từ GPU + duyệt đỉnh bằng GDScript – web điện thoại
## ~130–230 ms (thân) + 100–200 ms (mắt) cho mỗi loại quái lần đầu xuất hiện.
static func baked_path(model_path: String, k: int) -> String:
	return "%s_body%d.res" % [model_path.get_basename(), k] if model_path != "" else ""


static func _use_baked(src: Mesh, model_path: String, k: int) -> void:
	if src == null or _cache.has(src):
		return
	var bp := baked_path(model_path, k)
	if bp == "" or not ResourceLoader.exists(bp):
		return
	var baked := load(bp) as ArrayMesh
	if baked == null:
		return
	_cache[src] = baked
	var boxes: Variant = baked.get_meta(EYE_META, {})
	if boxes is Dictionary:
		for si: Variant in (boxes as Dictionary):
			_eye_cache["%d:%d" % [src.get_instance_id(), int(si)]] = (boxes as Dictionary)[si]


## Khung bao 2 mắt (trái / phải) của bề mặt `surface` – nhớ theo mesh (đọc ngược GPU một lần cho mỗi loại)
static func eye_boxes(src: Mesh, surface: int) -> Array:
	var key := "%d:%d" % [src.get_instance_id(), surface]
	if _eye_cache.has(key):
		return _eye_cache[key]
	var out := compute_eye_boxes(src, surface)
	_eye_cache[key] = out
	return out


static func compute_eye_boxes(src: Mesh, surface: int) -> Array:
	var verts: PackedVector3Array = src.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
	var out := []
	for side in [-1.0, 1.0]:
		var lo := Vector3.INF
		var hi := -Vector3.INF
		for v in verts:
			if (v.x >= 0.0) == (side > 0.0):
				lo = lo.min(v)
				hi = hi.max(v)
		if lo.x != INF:
			out.append([lo, hi])
	return out


static func merged(src: Mesh) -> ArrayMesh:
	if src == null:
		return null
	if _cache.has(src):
		return _cache[src]
	var out := _merge(src)
	_cache[src] = out
	return out


## Độ nhám + kim loại của bề mặt gốc nén vào UV.y (12/2026 – golem có đá nhám 0,88 và giáp kim loại 0,85):
## phần nguyên = kim loại × 20, phần lẻ = độ nhám. 0 = mặc định cũ (nhám 0,78, không kim loại) – thân gộp dựng
## trước đó (UV.y = 0) vẫn vẽ như cũ.
static func pbr_code(roughness: float, metallic: float) -> float:
	if is_zero_approx(metallic) and absf(roughness - 0.78) < 0.005:
		return 0.0
	return float(roundi(clampf(metallic, 0.0, 1.0) * 20.0)) + clampf(roughness, 0.02, 0.999)


static func _plain(mat: Material) -> bool:
	var m := mat as StandardMaterial3D
	return m != null and m.albedo_texture == null and m.normal_texture == null and m.emission_texture == null \
			and m.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED and m.next_pass == null \
			and m.shading_mode == BaseMaterial3D.SHADING_MODE_PER_PIXEL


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
		var facet := m.resource_name.begins_with("Facet")   # tinh thể phát sáng có mặt cắt vẽ sẵn bằng màu đỉnh
		if src_col == null or glow > 0.0 and not facet:   # phần phát sáng không nhân bóng khe (vật liệu gốc cũng vậy)
			c.fill(flat)
		else:
			var sc: PackedColorArray = src_col
			for k in v.size():
				var s := sc[k]
				c[k] = Color(flat.r * s.r, flat.g * s.g, flat.b * s.b)
		cols.append_array(c)
		var u := PackedVector2Array()
		u.resize(v.size())
		u.fill(Vector2(glow, pbr_code(m.roughness, m.metallic)))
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
static func apply(model: Node, mat: ShaderMaterial, model_path := "") -> bool:
	if not enabled:
		return false
	var list := model.find_children("*", "MeshInstance3D", true, false)
	if list.is_empty():
		return false
	for k in list.size():
		_use_baked((list[k] as MeshInstance3D).mesh, model_path, k)
	for m: MeshInstance3D in list:
		if merged(m.mesh) == null:
			return false
	for m: MeshInstance3D in list:
		m.set_meta(SRC_META, m.mesh)
		m.mesh = merged(m.mesh)
		m.material_override = mat
		FlashLight.mark(m)   # sân Vô Tận: đèn chớp của chiêu vẫn chiếu lên quái
	return true


## Mesh gốc (còn vật liệu theo bề mặt) của một MeshInstance3D đã / chưa gộp
static func source_mesh(mi: MeshInstance3D) -> Mesh:
	return mi.get_meta(SRC_META) if mi.has_meta(SRC_META) else mi.mesh
