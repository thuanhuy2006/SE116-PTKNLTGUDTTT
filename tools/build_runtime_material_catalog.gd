extends SceneTree

## Dựng `data/perf/runtime_materials.tres` – danh mục vật liệu tạo bằng code (xem components/perf/runtime_material_catalog.gd).
## Chạy: godot --headless --path . --script res://tools/build_runtime_material_catalog.gd
##
## Cách đọc: mỗi chỗ `<biến> := StandardMaterial3D.new()` (hoặc ORMMaterial3D) → các dòng `<biến>.<thuộc tính> = …`,
## `<biến>.set_flag(…)`, `<biến>.set_feature(…)`, `<biến>.set_texture(…)` ngay sau đó (cùng khối thụt lề, ≤ 60 dòng).
## Chỉ lấy thuộc tính làm đổi shader (bỏ màu / số – xem UNIFORM_PROPS). Giá trị: hằng số BaseMaterial3D.X, true /
## false; biểu thức khác với thuộc tính bool coi như true, với enum thì bỏ qua; texture khác null = có texture.

const OUT := "res://data/perf/runtime_materials.tres"
const CATALOG_SCRIPT := "res://components/perf/runtime_material_catalog.gd"
const SKIP_DIRS := ["res://.godot", "res://tests", "res://tools", "res://levels/test", "res://addons"]
## Thuộc tính chỉ là tham số (uniform) – không đổi shader
const UNIFORM_PROPS := ["albedo_color", "metallic", "metallic_specular", "roughness", "emission",
	"emission_energy_multiplier", "emission_intensity", "rim", "rim_tint", "clearcoat", "clearcoat_roughness",
	"anisotropy", "ao_light_affect", "heightmap_scale", "subsurf_scatter_strength", "backlight", "refraction_scale",
	"uv1_scale", "uv1_offset", "uv2_scale", "uv2_offset", "uv1_triplanar_sharpness", "uv2_triplanar_sharpness",
	"point_size", "grow_amount", "alpha_scissor_threshold", "alpha_hash_scale", "alpha_antialiasing_edge",
	"proximity_fade_distance", "distance_fade_min_distance", "distance_fade_max_distance", "render_priority",
	"next_pass", "particles_anim_h_frames", "particles_anim_v_frames", "particles_anim_loop", "normal_scale",
	"msdf_pixel_range", "msdf_outline_size", "resource_name", "resource_local_to_scene", "specular"]

var _re_new := RegEx.create_from_string("^([\\t ]*)(?:var\\s+)?([A-Za-z_]\\w*)\\s*(?::\\s*\\w+\\s*)?:?=\\s*(StandardMaterial3D|ORMMaterial3D)\\.new\\(\\)")
var _re_const := RegEx.create_from_string("(?:BaseMaterial3D|StandardMaterial3D|ORMMaterial3D|Material)\\.([A-Z][A-Z0-9_]+)")
var _re_ref := RegEx.create_from_string("\\b([A-Z][A-Za-z0-9_]*)\\.")
var _white := PlaceholderTexture2D.new()


func _init() -> void:
	_white.size = Vector2(1, 1)
	var files: Array[String] = []
	_walk("res://", files)
	var protos: Array[Material] = []
	var inst := PackedByteArray()
	var key_of := {}
	var own := {}      # đường dẫn → {chỉ số: true}
	var sites := 0
	for path in files:
		var src := FileAccess.get_file_as_string(path)
		if src.find(".new()") < 0:
			continue
		var lines := src.split("\n")
		for i in lines.size():
			var m := _re_new.search(lines[i])
			if m == null:
				continue
			sites += 1
			# 2 bản: mọi dòng gán, và chỉ dòng cùng cấp (dòng trong khối `if` có thể không chạy – vd Vis.mat)
			for only_top in [false, true]:
				var mat: BaseMaterial3D = StandardMaterial3D.new() if m.get_string(3) == "StandardMaterial3D" \
						else ORMMaterial3D.new()
				_apply_block(mat, lines, i, m.get_string(1).length(), m.get_string(2), only_top)
				var particles := mat.billboard_mode == BaseMaterial3D.BILLBOARD_PARTICLES
				var key := _key(mat) + ("|inst" if particles else "")
				if not key_of.has(key):
					key_of[key] = protos.size()
					protos.append(mat)
					inst.append(1 if particles else 0)
				if not own.has(path):
					own[path] = {}
				own[path][key_of[key]] = true
	# thư viện hàm tĩnh (script không phải Node, có class_name) – script gọi `Ten.ham(` thì nhận cả mẫu của nó
	var helper := {}   # class_name → đường dẫn
	var base_of := {}
	for c: Dictionary in ProjectSettings.get_global_class_list():
		base_of[str(c["class"])] = str(c["base"])
	for c: Dictionary in ProjectSettings.get_global_class_list():
		var p := str(c["path"])
		if own.has(p) and not _is_node_class(str(c["class"]), base_of):
			helper[str(c["class"])] = p
	var by_script := {}
	for path in files:
		var idx: Dictionary = (own.get(path, {}) as Dictionary).duplicate()
		var src := FileAccess.get_file_as_string(path)
		for r in _re_ref.search_all(src):
			var cn := r.get_string(1)
			if helper.has(cn) and helper[cn] != path:
				idx.merge(own[helper[cn]])
		if not idx.is_empty():
			var arr := PackedInt32Array(idx.keys())
			arr.sort()
			by_script[path] = arr
	var cat: Resource = load(CATALOG_SCRIPT).new()
	cat.set("materials", protos)
	cat.set("instanced", inst)
	cat.set("by_script", by_script)
	var hid := {}
	for i in protos.size():
		var h := _hidden(protos[i])
		if not h.is_empty():
			hid[i] = h
	cat.set("hidden_props", hid)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT.get_base_dir()))
	var err := ResourceSaver.save(cat, OUT)
	print("RMC %d chỗ tạo · %d tổ hợp (%d có thuộc tính ẩn) · %d script · thư viện: %s · lưu %s (%d)" % [sites, protos.size(),
		hid.size(), by_script.size(), ", ".join(helper.keys()), OUT, err])
	quit(0 if err == OK else 1)


func _walk(dir: String, out: Array[String]) -> void:
	for s: String in SKIP_DIRS:
		if dir.trim_suffix("/") == s:
			return
	var d := DirAccess.open(dir)
	if d == null:
		return
	for f in d.get_files():
		if f.ends_with(".gd"):
			out.append(dir.path_join(f))
	for sub in d.get_directories():
		if not sub.begins_with("."):
			_walk(dir.path_join(sub), out)


func _apply_block(mat: BaseMaterial3D, lines: PackedStringArray, start: int, indent: int, v: String,
		only_top := false) -> void:
	var re_set := RegEx.create_from_string("^\\s*" + v + "\\.([a-z_0-9]+)\\s*=(?!=)\\s*(.+)$")
	var re_call := RegEx.create_from_string("^\\s*" + v + "\\.(set_flag|set_feature|set_texture)\\(\\s*([^,]+),\\s*(.+)\\)\\s*$")
	for j in range(start + 1, mini(start + 60, lines.size())):
		var l := lines[j]
		if l.strip_edges() == "":
			continue
		var ind := l.length() - l.lstrip("\t").length()
		if ind < indent or (ind == indent and l.strip_edges().begins_with("func ")):
			break
		if only_top and ind > indent:
			continue
		var ms := re_set.search(l)
		if ms:
			_set_prop(mat, ms.get_string(1), ms.get_string(2).strip_edges())
			continue
		var mc := re_call.search(l)
		if mc:
			var c := _re_const.search(mc.get_string(2))
			if c == null or not ClassDB.class_has_integer_constant("BaseMaterial3D", c.get_string(1)):
				continue
			var k := ClassDB.class_get_integer_constant("BaseMaterial3D", c.get_string(1))
			var val := mc.get_string(3).strip_edges()
			match mc.get_string(1):
				"set_flag":
					mat.set_flag(k, not val.begins_with("false"))
				"set_feature":
					mat.set_feature(k, not val.begins_with("false"))
				"set_texture":
					if not val.begins_with("null"):
						mat.set_texture(k, _white)


func _set_prop(mat: BaseMaterial3D, prop: String, expr: String) -> void:
	if prop in UNIFORM_PROPS or not (prop in mat):
		return
	var cur: Variant = mat.get(prop)
	if prop.ends_with("_texture") or cur is Texture2D:
		if not expr.begins_with("null"):
			mat.set(prop, _white)
		return
	if cur is bool:
		mat.set(prop, not expr.begins_with("false"))
		return
	if cur is int:
		var c := _re_const.search(expr)
		if c and ClassDB.class_has_integer_constant("BaseMaterial3D", c.get_string(1)):
			mat.set(prop, ClassDB.class_get_integer_constant("BaseMaterial3D", c.get_string(1)))
		elif expr.is_valid_int():
			mat.set(prop, int(expr))
		return
	# số thực khác (grow…): chỉ cần khác mặc định
	if cur is float and expr.is_valid_float():
		mat.set(prop, float(expr))


## Khóa = tên lớp + mọi thuộc tính (trừ tham số) khác giá trị mặc định
func _key(mat: BaseMaterial3D) -> String:
	var def: BaseMaterial3D = ClassDB.instantiate(mat.get_class())
	var parts: Array[String] = [mat.get_class()]
	for p: Dictionary in ClassDB.class_get_property_list("BaseMaterial3D"):   # danh sách gốc – không ẩn theo chế độ
		var n := str(p["name"])
		if not (int(p["usage"]) & PROPERTY_USAGE_STORAGE) or n in UNIFORM_PROPS:
			continue
		var a: Variant = mat.get(n)
		var b: Variant = def.get(n)
		if a is Texture2D or b is Texture2D or a == null or b == null:
			if (a != null) != (b != null):
				parts.append(n + "=tex")
			continue
		if a != b:
			parts.append("%s=%s" % [n, a])
	return ";".join(parts)


## Thuộc tính khác mặc định mà ResourceSaver sẽ bỏ qua vì đang bị ẩn (xem RuntimeMaterialCatalog.hidden_props)
func _hidden(mat: BaseMaterial3D) -> Dictionary:
	var def: BaseMaterial3D = ClassDB.instantiate(mat.get_class())
	var stored := {}
	for p: Dictionary in mat.get_property_list():
		if int(p["usage"]) & PROPERTY_USAGE_STORAGE:
			stored[str(p["name"])] = true
	var out := {}
	for p: Dictionary in ClassDB.class_get_property_list("BaseMaterial3D"):
		var n := str(p["name"])
		if (int(p["usage"]) & PROPERTY_USAGE_STORAGE) and not stored.has(n) and not (n in UNIFORM_PROPS) and mat.get(n) != def.get(n):
			out[n] = mat.get(n)
	return out


## Lớp (class_name) có gốc là Node? (đọc theo danh sách class – không nạp script: script dùng autoload không biên dịch
## được khi chạy bằng --script)
func _is_node_class(cn: String, base_of: Dictionary) -> bool:
	var cur := cn
	for _i in 16:
		if not base_of.has(cur):
			return ClassDB.class_exists(cur) and ClassDB.is_parent_class(cur, "Node")
		cur = base_of[cur]
	return true
