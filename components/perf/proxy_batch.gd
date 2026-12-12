extends MultiMeshInstance3D

## Vẽ nhiều MeshInstance3D DÙNG CHUNG 1 mesh bằng 1 MultiMesh (12/2026, màn Rồng: 72 cột đá chắn sân + 57 đá viền /
## bậc thang ~200 lần vẽ → vài lần). Node gốc giữ nguyên làm "chỗ đứng": va chạm, ẩn / hiện, dời chỗ vẫn làm trên node
## đó như cũ; mesh gốc chỉ thôi được vẽ (`layers` = 0 – AABB / mesh vẫn đọc được). Ẩn / dời node xong gọi `sync()`.
## Dùng: `const ProxyBatch := preload("res://components/perf/proxy_batch.gd")`,
## `ProxyBatch.build(parts, parent)` → Array các bộ (mỗi mesh + vật liệu một bộ).

var _parts: Array[MeshInstance3D] = []


## Chia `parts` theo mesh + material_override, mỗi nhóm ≥ 2 khối một bộ (con của `parent`). Khối có vật liệu đè
## từng bề mặt thì để nguyên.
static func build(parts: Array, parent: Node, prefix := "ProxyBatch") -> Array:
	var groups := {}
	var order: Array = []
	for p in parts:
		var mi := p as MeshInstance3D
		if mi == null or mi.mesh == null or mi.skin != null:
			continue
		var overridden := false
		for si in mi.get_surface_override_material_count():
			if mi.get_surface_override_material(si) != null:
				overridden = true
		if overridden:
			continue
		var key := "%d_%d" % [mi.mesh.get_instance_id(), mi.material_override.get_instance_id() if mi.material_override else 0]
		if not groups.has(key):
			groups[key] = []
			order.append(key)
		(groups[key] as Array).append(mi)
	var out: Array = []
	var script: Script = load("res://components/perf/proxy_batch.gd")
	for key in order:
		var g: Array = groups[key]
		if g.size() < 2:
			continue
		var b: MultiMeshInstance3D = script.new()
		b.name = "%s%d" % [prefix, out.size()]
		parent.add_child(b)
		b.call("_setup", g)
		out.append(b)
	return out


func _setup(parts: Array) -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	var first := parts[0] as MeshInstance3D
	material_override = first.material_override
	cast_shadow = first.cast_shadow
	layers = first.layers
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = first.mesh
	mm.instance_count = parts.size()
	multimesh = mm
	for p in parts:
		var mi := p as MeshInstance3D
		_parts.append(mi)
		mi.layers = 0   # thôi vẽ khối gốc (vẫn giữ mesh cho AABB / code dò che camera)
	sync()


## Chép vị trí + ẩn / hiện của các khối gốc vào MultiMesh (khối ẩn / đã bị xóa → thu về 0)
func sync() -> void:
	var mm := multimesh
	if mm == null:
		return
	for i in _parts.size():
		var mi := _parts[i]
		if is_instance_valid(mi) and mi.is_inside_tree() and mi.is_visible_in_tree():
			mm.set_instance_transform(i, mi.global_transform)
		else:
			mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
