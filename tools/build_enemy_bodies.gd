extends SceneTree
## Dựng sẵn thân quái gộp (EnemyBody) + khung bao mắt cho mọi model quái → `<model>_body<k>.res` cạnh file .glb.
## Lúc chạy EnemyBody nạp file này thay vì gộp lại (đọc ngược mesh từ GPU + duyệt đỉnh: web điện thoại ~0,2–0,4 s mỗi
## loại quái lần đầu xuất hiện). Chạy lại khi sửa / xuất lại model quái hoặc đổi EnemyBody._merge (cần renderer):
##   godot --path . --script res://tools/build_enemy_bodies.gd

const ROOT := "res://assets/models/enemies/"


func _initialize() -> void:
	var eb: Script = load("res://entities/enemies/enemy_body.gd")
	var eye_mats: Array = eb.get("EYE_MATS")
	var files: Array[String] = []
	_scan(ROOT, files)
	var made := 0
	for path in files:
		var ps := load(path) as PackedScene
		if ps == null:
			continue
		var inst := ps.instantiate()
		var list := inst.find_children("*", "MeshInstance3D", true, false)
		for k in list.size():
			var mi := list[k] as MeshInstance3D
			var out: ArrayMesh = eb.call("_merge", mi.mesh)
			var bp: String = eb.call("baked_path", path, k)
			if out == null:
				if ResourceLoader.exists(bp):
					DirAccess.remove_absolute(ProjectSettings.globalize_path(bp))
				continue
			var boxes := {}
			for i in mi.mesh.get_surface_count():
				var mat := mi.mesh.surface_get_material(i)
				if mat != null and eye_mats.has(mat.resource_name):
					boxes[i] = eb.call("compute_eye_boxes", mi.mesh, i)
			if not boxes.is_empty():
				out.set_meta(eb.get("EYE_META"), boxes)
			var err := ResourceSaver.save(out, bp, ResourceSaver.FLAG_COMPRESS)
			print("  %s → %s (%d đỉnh, %d bề mặt mắt) %s" % [path.get_file(), bp.get_file(), out.surface_get_array_len(0), boxes.size(), "OK" if err == OK else "LỖI %d" % err])
			made += 1
		inst.free()
	print("Đã dựng %d thân quái" % made)
	quit()


func _scan(dir: String, out: Array[String]) -> void:
	for f: String in ResourceLoader.list_directory(dir):
		if f.ends_with("/"):
			_scan(dir + f, out)
		elif f.get_extension() == "glb":
			out.append(dir + f)
