extends SceneTree
## Gộp ảnh trùng do model .glb tự trích ra (mỗi .glb trích riêng 1 bản `<tên glb>_tex_….png` của cùng một ảnh – vd
## `tex_sandstone_dark` có 23 bản trong gói xuất). Với mỗi .glb có vật liệu dùng bản sao: tạo vật liệu ngoài (.tres) giống
## hệt vật liệu đã nhập nhưng trỏ về ẢNH GỐC, rồi bật `use_external` cho vật liệu đó trong file .import của .glb.
## Sau đó chạy `godot --headless --path . --import` để nhập lại; bản sao không còn ai dùng → loại khỏi bản xuất
## (export_presets.cfg, kiểm bằng tools/perf/check_export.py).
##
## Chạy: godot --headless --path . --script res://tools/dedupe_glb_textures.gd -- <map.json> [apply]
##   map.json: {"copies": {"res://bản_sao.png": "res://ảnh_gốc.png", …}, "glbs": ["res://….glb", …]}
##   Không có "apply" = chỉ in việc sẽ làm. Vật liệu chung lưu ở OUT_DIR (vật liệu giống hệt nhau dùng chung 1 file).

const OUT_DIR := "res://assets/materials/glb_shared"


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		push_error("thiếu map.json")
		quit(1)
		return
	var apply := args.size() > 1 and args[1] == "apply"
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(args[0]))
	var copies: Dictionary = data["copies"]
	var by_sig := {}            # chữ ký vật liệu → đường dẫn .tres đã lưu
	var used_names := {}
	var n_glb := 0
	var n_mat := 0
	if apply:
		DirAccess.make_dir_recursive_absolute(OUT_DIR)
	for glb: String in data["glbs"]:
		var ps := load(glb) as PackedScene
		if ps == null:
			print("BỎ QUA (không nạp được) ", glb)
			continue
		var root := ps.instantiate()
		var mats := {}          # tên vật liệu → vật liệu
		_collect(root, mats)
		root.free()
		var redirect := {}      # tên vật liệu → đường dẫn .tres
		for mname: String in mats:
			var m: Material = mats[mname]
			var nm := m.duplicate() as Material
			var changed := false
			for prop in nm.get_property_list():
				if prop["type"] != TYPE_OBJECT:
					continue
				var v = nm.get(prop["name"])
				if v is Texture2D and copies.has((v as Texture2D).resource_path):
					nm.set(prop["name"], load(copies[(v as Texture2D).resource_path]))
					changed = true
			if not changed:
				continue
			nm.resource_name = mname
			var sig := _signature(nm)
			if not by_sig.has(sig):
				var base := mname.to_snake_case().validate_filename()
				var fname := base
				var k := 2
				while used_names.has(fname):
					fname = "%s_%d" % [base, k]
					k += 1
				used_names[fname] = true
				var path := OUT_DIR.path_join(fname + ".tres")
				by_sig[sig] = path
				if apply:
					var err := ResourceSaver.save(nm, path)
					if err != OK:
						push_error("không lưu được " + path)
				n_mat += 1
			redirect[mname] = by_sig[sig]
		if redirect.is_empty():
			continue
		n_glb += 1
		print("%s: %s" % [glb, ", ".join(redirect.keys())])
		if apply:
			_write_import(glb + ".import", redirect)
	print("dedupe_glb_textures: %d glb, %d vật liệu chung%s" % [n_glb, n_mat, "" if apply else " (chạy thử – thêm 'apply' để ghi)"])
	quit()


func _collect(n: Node, mats: Dictionary) -> void:
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		var mesh := (n as MeshInstance3D).mesh
		for i in mesh.get_surface_count():
			var m := mesh.surface_get_material(i)
			if m != null and m.resource_name != "":
				mats[m.resource_name] = m
	for c in n.get_children():
		_collect(c, mats)


## Chữ ký = mọi thuộc tính lưu được (ảnh tính theo đường dẫn) – 2 vật liệu cùng chữ ký thì dùng chung 1 file.
func _signature(m: Material) -> String:
	var parts := PackedStringArray()
	for prop in m.get_property_list():
		if not (prop["usage"] & PROPERTY_USAGE_STORAGE) or prop["name"] in ["resource_name", "resource_path", "resource_local_to_scene"]:
			continue
		var v = m.get(prop["name"])
		if v is Resource:
			v = (v as Resource).resource_path
		parts.append("%s=%s" % [prop["name"], var_to_str(v)])
	return "\n".join(parts).md5_text()


func _write_import(path: String, redirect: Dictionary) -> void:
	var cf := ConfigFile.new()
	if cf.load(path) != OK:
		push_error("không đọc được " + path)
		return
	var sub: Dictionary = cf.get_value("params", "_subresources", {})
	var mats: Dictionary = sub.get("materials", {})
	for mname: String in redirect:
		var e: Dictionary = mats.get(mname, {})
		e["use_external/enabled"] = true
		e["use_external/path"] = redirect[mname]
		mats[mname] = e
	sub["materials"] = mats
	cf.set_value("params", "_subresources", sub)
	cf.save(path)
