extends SceneTree

## Dựng levels/forest/forest_main_decor.tscn – đồ trang trí cho forest_main (cỏ, hoa, nấm, đá, gốc cây, khúc gỗ, tổ ong)
## theo luật rải trong tools/forest_decor_scatter.gd. forest_main.tscn chỉ chứa 1 instance "Decor" trỏ tới scene này,
## nên dựng lại bao nhiêu lần cũng không đụng tới phần đã chỉnh tay trong forest_main.
##   - Đồ không va chạm (cỏ, hoa, nấm, sỏi, tổ ong) gộp thành MultiMesh theo từng ô 32 m (nhẹ, vẫn cắt khung nhìn được).
##   - Đồ có va chạm (đá vừa, cột đá, gốc cây, khúc gỗ) giữ nguyên scene (có StaticBody).
## Chạy (cần renderer để MultiMesh được lưu – không dùng --headless):
##   godot --path . --script res://tools/build_forest_decor.gd
## Chạy lại sau khi đổi bố cục cây / địa hình (nhớ chạy tools/build_forest_ground_splat.gd trước).

const LEVEL := "res://levels/forest/forest_main.tscn"
const OUT := "res://levels/forest/forest_main_decor.tscn"
const CHUNK := 32.0
## Đồ nhỏ không đổ bóng cho nhẹ
const NO_SHADOW := ["grass/", "pebble", "mushroom/", "clover", "wildflower"]

var _done := false


func _process(_d: float) -> bool:
	if _done:
		return true
	_done = true
	_build()
	quit()
	return false


func _build() -> void:
	var level: Node = (load(LEVEL) as PackedScene).instantiate()
	var sc = load("res://tools/forest_decor_scatter.gd").new()
	var items: Array = sc.scatter(level)
	level.free()
	var root := Node3D.new()
	root.name = "Decor"
	var solid_root := Node3D.new()
	solid_root.name = "Solid"
	root.add_child(solid_root)
	solid_root.owner = root
	var mm_root := Node3D.new()
	mm_root.name = "Batched"
	root.add_child(mm_root)
	mm_root.owner = root
	# Gom đồ không va chạm theo (model, mesh con, ô 32 m)
	var groups := {}
	var parts_cache := {}
	var n_solid := 0
	for it in items:
		var path: String = it[0]
		var xf: Transform3D = it[1]
		if it[2]:
			var inst: Node3D = (load(path) as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
			inst.name = "%s_%d" % [path.get_file().get_basename(), n_solid]
			inst.transform = xf
			solid_root.add_child(inst)
			inst.owner = root
			n_solid += 1
			continue
		if not parts_cache.has(path):
			parts_cache[path] = _mesh_parts(path)
		var chunk := Vector2i(floori(xf.origin.x / CHUNK), floori(xf.origin.z / CHUNK))
		var parts: Array = parts_cache[path]
		for i in parts.size():
			var key := "%s|%d|%d_%d" % [path, i, chunk.x, chunk.y]
			if not groups.has(key):
				groups[key] = []
			groups[key].append(xf * (parts[i][1] as Transform3D))
	for key: String in groups:
		var bits := key.split("|")
		var path := bits[0]
		var part: Array = parts_cache[path][int(bits[1])]
		var xfs: Array = groups[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = part[0]
		mm.instance_count = xfs.size()
		for i in xfs.size():
			mm.set_instance_transform(i, xfs[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "%s_%s_%s" % [path.get_file().get_basename(), bits[1], bits[2]]
		mmi.multimesh = mm
		if part[2]:
			mmi.material_override = part[2]
		var shadow := true
		for k in NO_SHADOW:
			if path.contains(k):
				shadow = false
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mm_root.add_child(mmi)
		mmi.owner = root
	var ps := PackedScene.new()
	ps.pack(root)
	var err := ResourceSaver.save(ps, OUT)
	print("Đã dựng %s: %d món (%d có va chạm), %d MultiMesh (err=%d)" % [OUT, items.size(), n_solid, groups.size(), err])
	root.free()


## Các mesh trong model: [[Mesh, Transform3D cục bộ, material_override hoặc null], ...]
func _mesh_parts(path: String) -> Array:
	var inst: Node3D = (load(path) as PackedScene).instantiate()
	var out: Array = []
	for mi: MeshInstance3D in inst.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null or not mi.visible:
			continue
		var xf := mi.transform
		var p := mi.get_parent()
		while p and p != inst:
			if p is Node3D:
				xf = (p as Node3D).transform * xf
			p = p.get_parent()
		var mat: Material = mi.material_override
		if mat == null and mi.get_surface_override_material_count() > 0:
			mat = mi.get_surface_override_material(0)
		out.append([mi.mesh, xf, mat])
	inst.free()
	return out
