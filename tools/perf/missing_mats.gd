extends Node

## Công cụ đo (PerfBench `missmat=1`, 12/2026): trong lúc chơi / tự đánh, tìm vật liệu hiện ra mà ShaderWarmup CHƯA vẽ
## trước – trên bản web mỗi vật liệu như vậy làm game đứng 0,3–0,9 giây ở lần vẽ đầu tiên. So theo tổ hợp tính năng
## (hai StandardMaterial3D khác màu dùng chung shader), chỉ xét vật thêm vào cây sau khi đo. Chạy được cả headless.

const UNIFORM_PROPS: Array = preload("res://tools/build_runtime_material_catalog.gd").UNIFORM_PROPS

var found := {}        # khóa → mô tả nơi dùng
var _known := {}
var _live: Array[GeometryInstance3D] = []


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func start() -> void:
	# chỉ tin danh sách thật sự đã vẽ trước (kèm cờ instancing) – vật ngoài khung hình lúc vào màn chưa hề được vẽ
	for k: String in (load("res://components/perf/shader_warmup.gd") as Script).get("last_keys"):
		_known[k] = true
	for n in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		_live.append(n as GeometryInstance3D)
	get_tree().node_added.connect(func(n: Node) -> void:
		if n is GeometryInstance3D:
			_live.append(n as GeometryInstance3D))


func _process(_d: float) -> void:
	for i in range(_live.size() - 1, -1, -1):
		var g: Variant = _live[i]
		if not is_instance_valid(g) or not (g as Node).is_inside_tree():
			_live.remove_at(i)
			continue
		if not (g as Node3D).is_visible_in_tree():
			continue
		for m in _mats(g):
			var k := key_of(m) + (" |INST" if g is MultiMeshInstance3D or g is CPUParticles3D or g is GPUParticles3D else "")
			if not _known.has(k):
				_known[k] = true
				var path := str((g as Node).get_path()).right(110)
				var who := ""
				var a: Node = g
				while a != null and who == "":
					var s: Variant = a.get_script()
					who = (s as Script).resource_path.get_file() if s is Script else ""
					a = a.get_parent()
				found[k] = "%s (%s)" % [path, who]


static func _mats(g: GeometryInstance3D) -> Array[Material]:
	var out: Array[Material] = []
	if g.material_overlay:
		out.append(g.material_overlay)
	if g.material_override:
		out.append(g.material_override)
	else:
		var mesh: Mesh = null
		if g is MeshInstance3D:
			mesh = (g as MeshInstance3D).mesh
		elif g is CPUParticles3D:
			mesh = (g as CPUParticles3D).mesh
		elif g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh:
			mesh = (g as MultiMeshInstance3D).multimesh.mesh
		if mesh:
			for i in mesh.get_surface_count():
				var m: Material = (g as MeshInstance3D).get_active_material(i) if g is MeshInstance3D else mesh.surface_get_material(i)
				if m:
					out.append(m)
	for m in out.duplicate():
		var nx: Material = (m as Material).next_pass
		while nx:
			out.append(nx)
			nx = nx.next_pass
	return out


static func key_of(m: Material) -> String:
	if m is ShaderMaterial:
		var sh := (m as ShaderMaterial).shader
		return "shader %s" % (sh.resource_path if sh and sh.resource_path != "" else str(sh))
	var def: Material = ClassDB.instantiate(m.get_class())
	var parts: Array[String] = [m.get_class()]
	for p: Dictionary in def.get_property_list():
		var n := str(p["name"])
		if not (int(p["usage"]) & PROPERTY_USAGE_STORAGE) or n in UNIFORM_PROPS or n.begins_with("resource_"):
			continue
		var a: Variant = m.get(n)
		var b: Variant = def.get(n)
		if a is Texture2D or b is Texture2D or a == null or b == null:
			if (a != null) != (b != null):
				parts.append(n + "=tex")
		elif a != b:
			parts.append("%s=%s" % [n, a])
	return ";".join(parts)
