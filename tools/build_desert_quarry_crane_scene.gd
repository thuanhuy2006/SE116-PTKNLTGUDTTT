extends SceneTree

## Bake res://entities/objects/desert/desert_quarry_crane.tscn từ Blender GLB:
## Tháp Trục Cẩu Đá & Giàn Giáo Gỗ Khổng Lồ (5.82 × 9.83 × 6.78 m) cho Quần Thể Khai Quật Vùng Trũng Tây Bắc.

const CRANE_GLB := "res://assets/models/desert/desert_quarry_crane/desert_quarry_crane.glb"
const CRANE_OUT := "res://entities/objects/desert/desert_quarry_crane.tscn"
const TEX_WOOD := "res://assets/models/desert/desert_quarry_crane/tex_crane_wood.png"
const TEX_ROPE := "res://assets/models/desert/desert_quarry_crane/tex_crane_rope.png"
const TEX_STONE := "res://assets/models/desert/desert_quarry_crane/tex_crane_sandstone.png"
const TEX_METAL := "res://assets/models/desert/desert_quarry_crane/tex_crane_metal.png"


func _initialize() -> void:
	call_deferred("_run")


func _load_tex(path: String) -> Texture2D:
	var tex := ResourceLoader.load(path) as Texture2D
	if tex == null:
		var img := Image.load_from_file(ProjectSettings.globalize_path(path))
		if img != null:
			tex = ImageTexture.create_from_image(img)
	return tex


func _make_tex_mat(
	mat_name: String,
	tex: Texture2D,
	tint: Color,
	roughness: float,
	metallic: float = 0.0
) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.resource_name = mat_name
	m.albedo_texture = tex
	m.albedo_color = tint
	m.roughness = roughness
	m.metallic = metallic
	m.metallic_specular = 0.35
	return m


func _load_glb_scene(glb_path: String) -> Node:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var abs_path := ProjectSettings.globalize_path(glb_path)
	if doc.append_from_file(abs_path, state) == OK:
		return doc.generate_scene(state)
	var packed := ResourceLoader.load(glb_path) as PackedScene
	if packed != null:
		return packed.instantiate()
	return null


func _add_box_col(parent: Node, col_name: String, center: Vector3, size: Vector3, owner_root: Node) -> void:
	var cs := CollisionShape3D.new()
	cs.name = col_name
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	cs.position = center
	parent.add_child(cs)
	cs.owner = owner_root


func _run() -> void:
	var inst := _load_glb_scene(CRANE_GLB)
	if inst == null:
		push_error("Không load được GLB Tháp Trục Cẩu: %s" % CRANE_GLB)
		quit(1)
		return

	var found_mi: MeshInstance3D = null
	var q: Array[Node] = [inst]
	while not q.is_empty():
		var cur: Node = q.pop_front()
		if cur is MeshInstance3D and (cur as MeshInstance3D).mesh != null:
			found_mi = cur as MeshInstance3D
			break
		for c in cur.get_children():
			q.append(c)

	if found_mi == null:
		inst.free()
		push_error("Không tìm thấy MeshInstance3D trong %s" % CRANE_GLB)
		quit(1)
		return

	var raw_mesh := found_mi.mesh.duplicate(true) as Mesh
	inst.free()

	var mat_wood := _make_tex_mat("MatCraneWood", _load_tex(TEX_WOOD), Color(0.95, 0.90, 0.84), 0.86, 0.0)
	var mat_rope := _make_tex_mat("MatCraneRope", _load_tex(TEX_ROPE), Color(0.96, 0.92, 0.84), 0.90, 0.0)
	var mat_stone := _make_tex_mat("MatCraneSandstone", _load_tex(TEX_STONE), Color(0.96, 0.91, 0.82), 0.84, 0.0)
	var mat_metal := _make_tex_mat("MatCraneMetal", _load_tex(TEX_METAL), Color(0.92, 0.82, 0.62), 0.42, 0.65)

	var table := {
		"MatCraneWood": mat_wood,
		"MatCraneRope": mat_rope,
		"MatCraneSandstone": mat_stone,
		"MatCraneMetal": mat_metal,
	}
	for si in range(raw_mesh.get_surface_count()):
		var old_m := raw_mesh.surface_get_material(si)
		var m_name := old_m.resource_name if old_m != null else ""
		if table.has(m_name):
			raw_mesh.surface_set_material(si, table[m_name])
		else:
			raw_mesh.surface_set_material(si, mat_wood)

	var root_body := StaticBody3D.new()
	root_body.name = "DesertQuarryCrane"

	var vis := MeshInstance3D.new()
	vis.name = "Visual"
	vis.mesh = raw_mesh
	root_body.add_child(vis)
	vis.owner = root_body

	# Colliders:
	# 1. Khung giàn giáo gỗ 2 tầng & đối trọng đá phía sau (Blender Y in [-1.5..+2.6] -> Godot Z in [-2.6..+1.5])
	_add_box_col(root_body, "TowerCol", Vector3(0.0, 3.15, -0.55), Vector3(5.60, 6.30, 4.10), root_body)
	# 2. Cụm đá khai quật dưới đất & khối đá phù văn treo phía trước cần cẩu (Blender Y = -3.0..-3.35 -> Godot Z = +3.0..+3.35)
	_add_box_col(root_body, "QuarriedBlocksCol", Vector3(0.0, 2.10, 3.10), Vector3(3.50, 4.20, 1.75), root_body)

	var ps := PackedScene.new()
	if ps.pack(root_body) != OK:
		root_body.free()
		quit(1)
		return
	if ResourceSaver.save(ps, CRANE_OUT) != OK:
		root_body.free()
		quit(1)
		return

	print("✓ Đã bake %s" % CRANE_OUT)
	root_body.free()
	quit(0)
