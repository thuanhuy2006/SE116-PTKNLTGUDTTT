extends SceneTree
## Dựng sẵn mesh gộp (MeshMerge) cho các model trong Level.MERGE_MODELS → `<model>_merged.res` cạnh file model.
## Lúc vào màn MeshMerge nạp file này thay vì gộp lại (đọc ngược mesh từ GPU – web điện thoại ~2,2 s ở Sa mạc).
## Chạy lại khi sửa / xuất lại các model đó hoặc đổi danh sách (cần renderer):
##   godot --path . --script res://tools/build_merged_models.gd

func _initialize() -> void:
	var lv: Script = load("res://scripts/level.gd")
	var mm: Script = load("res://components/perf/mesh_merge.gd")
	var n := 0
	var paths: Array = []
	paths.append_array(lv.get_script_constant_map()["MERGE_MODELS"])
	paths.append("res://assets/models/weapon/gun/9_mm.glb")
	for path: String in paths:
		var inst := (load(path) as PackedScene).instantiate() as Node3D
		var parts: Array[MeshInstance3D] = []
		for m in inst.find_children("*", "MeshInstance3D", true, false):
			var mi := m as MeshInstance3D
			if mi.mesh != null and mi.skin == null and mi.get_child_count() == 0 and mm.call("_shown_within", mi, inst):
				parts.append(mi)
		var sig: String = mm.call("layout_signature", parts, inst)
		var merged: MeshInstance3D = mm.call("merge", inst, 2, "Merged", false)
		if merged == null:
			print("  bỏ qua ", path)
			inst.free()
			continue
		var am := merged.mesh as ArrayMesh
		for si in am.get_surface_count():
			am.surface_set_material(si, null)   # vật liệu lấy từ model lúc chạy (giữ đúng đối tượng)
		am.set_meta(&"layout", sig)
		var bp: String = mm.call("baked_path", path)
		var err := ResourceSaver.save(am, bp, ResourceSaver.FLAG_COMPRESS)
		print("  %s → %s (%d bề mặt) %s" % [path.get_file(), bp.get_file(), am.get_surface_count(), "OK" if err == OK else "LỖI %d" % err])
		n += 1
		inst.free()
	print("Đã dựng %d mesh gộp" % n)
	quit()
