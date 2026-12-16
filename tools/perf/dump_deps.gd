extends SceneTree
## In phụ thuộc của mọi file .scn / .res / .meshlib… (nhị phân, thường nén zstd – Python không đọc được) ra một file văn bản,
## mỗi dòng "<file>\t<phụ thuộc>". `tools/perf/check_export.py --godot <exe>` tự gọi script này.
## Chạy tay: godot --headless --path . --script res://tools/perf/dump_deps.gd -- <file_ra>


## Đuôi file tài nguyên nhị phân + model nhập (.glb… – phụ thuộc của scene đã nhập, vd ảnh trích ra); .tscn / .tres thì check_export.py tự đọc
const BINARY_EXT := ["scn", "res", "meshlib", "mesh", "material", "anim", "lmbake", "occ", "phys", "glb", "gltf", "fbx", "blend", "obj"]


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var out_path := args[0] if args.size() > 0 else "user://deps.txt"
	var lines := PackedStringArray()
	var stack: Array[String] = ["res://"]
	while not stack.is_empty():
		var dir: String = stack.pop_back()
		if FileAccess.file_exists(dir.path_join(".gdignore")):
			continue
		for d in DirAccess.get_directories_at(dir):
			if not d.begins_with("."):
				stack.append(dir.path_join(d))
		for f in DirAccess.get_files_at(dir):
			if f.get_extension() in BINARY_EXT:
				var p := dir.path_join(f)
				for dep in ResourceLoader.get_dependencies(p):
					lines.append(p + "\t" + dep)
	var fa := FileAccess.open(out_path, FileAccess.WRITE)
	if fa == null:
		push_error("dump_deps: không ghi được " + out_path)
		quit(1)
		return
	fa.store_string("\n".join(lines) + "\n")
	fa.close()
	print("dump_deps: %d dòng → %s" % [lines.size(), out_path])
	quit()
