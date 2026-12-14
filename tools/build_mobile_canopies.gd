extends SceneTree
## Dựng sẵn tán lá + lõi tán bản điện thoại cho mọi kiểu cây (ForestTree.low_canopy / core_mesh) → lưu cạnh mesh tán gốc
## (`<tán>_mobile_leaves.res`, `<tán>_mobile_core.res`). Lúc chạy trên điện thoại ForestTree nạp file này thay vì tính
## lại (đọc ngược mesh từ GPU + duyệt từng lá: web điện thoại ~150–320 ms mỗi kiểu cây lúc vào màn).
## Chạy lại khi đổi tán cây hoặc MOBILE_KEEP / MOBILE_GROW / CORE_* trong forest_tree.gd:
##   godot --headless --path . --script res://tools/build_mobile_canopies.gd

const VARIANT_DIR := "res://assets/models/jungle/tree_variants/"


func _initialize() -> void:
	var ft: Script = load("res://entities/objects/trees/forest_tree.gd")
	ft.set("force_mobile", true)
	var canopies: Array[Mesh] = [ft.get("LITE_CANOPY")]
	for f: String in ResourceLoader.list_directory(VARIANT_DIR):
		if f.get_extension() != "tscn":
			continue
		var inst: Node = (load(VARIANT_DIR + f) as PackedScene).instantiate()
		for m in inst.find_children("Icosphere", "MeshInstance3D", true, false):
			var mesh := (m as MeshInstance3D).mesh
			if mesh != null and not canopies.has(mesh):
				canopies.append(mesh)
		inst.free()
	var n := 0
	for mesh in canopies:
		for what: String in ["leaves", "core"]:
			var out: Mesh = ft.call("low_canopy", mesh) if what == "leaves" else ft.call("core_mesh", mesh)
			var path: String = ft.call("baked_path", mesh, what)
			if out == null or path == "" or out == mesh:
				print("  bỏ qua %s %s" % [mesh.resource_path, what])
				continue
			out.resource_name = ""
			var err := ResourceSaver.save(out, path, ResourceSaver.FLAG_COMPRESS)
			print("  %s → %s (%d đỉnh) %s" % [mesh.resource_path.get_file(), path.get_file(), out.surface_get_array_len(0), "OK" if err == OK else "LỖI %d" % err])
			n += 1
	print("Đã dựng %d mesh tán điện thoại" % n)
	quit()
