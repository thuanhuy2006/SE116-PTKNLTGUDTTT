extends SceneTree

## Script bake scene Cột Chắn Đền Cổ Đại (res://entities/objects/desert/pyramid_cover_pillar.tscn)
## từ cover_pillar.glb dựng qua Blender 5.2 và tái ánh xạ vật liệu sa thạch tự nhiên (không neon).

const GLB_PATH := "res://assets/models/desert/cover_pillar/cover_pillar.glb"
const OUT_PATH := "res://entities/objects/desert/pyramid_cover_pillar.tscn"
const TEX_SANDSTONE := preload("res://assets/models/desert/cover_pillar/tex_cover_pillar_sandstone.png")
const TEX_CARVED := preload("res://assets/models/desert/cover_pillar/tex_cover_pillar_carved.png")


func _initialize() -> void:
	call_deferred("_run")


func _make_tex_mat(mat_name: String, tex: Texture2D, tint: Color, roughness: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.resource_name = mat_name
	m.albedo_texture = tex
	m.albedo_color = tint
	m.roughness = roughness
	m.metallic = 0.0
	m.metallic_specular = 0.25
	return m


func _rebind_materials(mesh: Mesh) -> Mesh:
	var copy := mesh.duplicate(true) as Mesh
	var mat_sandstone := _make_tex_mat("mat_pillar_sandstone", TEX_SANDSTONE, Color(0.95, 0.90, 0.82), 0.89)
	var mat_carved := _make_tex_mat("mat_pillar_carved", TEX_CARVED, Color(0.96, 0.90, 0.80), 0.80)
	var mat_dark := _make_tex_mat("mat_pillar_dark_stone", TEX_SANDSTONE, Color(0.54, 0.42, 0.29), 0.93)

	for si in copy.get_surface_count():
		var old_m := copy.surface_get_material(si)
		var m_name := old_m.resource_name if old_m != null else ""
		match m_name:
			"mat_pillar_carved":
				copy.surface_set_material(si, mat_carved)
			"mat_pillar_dark_stone":
				copy.surface_set_material(si, mat_dark)
			_:
				copy.surface_set_material(si, mat_sandstone)
	return copy


func _run() -> void:
	var inst: Node = null
	var packed_glb := ResourceLoader.load(GLB_PATH) as PackedScene
	if packed_glb != null:
		inst = packed_glb.instantiate()
	else:
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		var abs_glb := ProjectSettings.globalize_path(GLB_PATH)
		if doc.append_from_file(abs_glb, state) == OK:
			inst = doc.generate_scene(state)

	if inst == null:
		push_error("Không load được GLB: %s" % GLB_PATH)
		quit(1)
		return

	var found_mesh: Mesh = null
	var queue: Array[Node] = [inst]
	while not queue.is_empty():
		var cur: Node = queue.pop_front()
		if cur is MeshInstance3D and (cur as MeshInstance3D).mesh != null:
			found_mesh = _rebind_materials((cur as MeshInstance3D).mesh)
			break
		for c in cur.get_children():
			queue.append(c)
	inst.free()

	if found_mesh == null:
		push_error("Không tìm thấy MeshInstance3D trong %s" % GLB_PATH)
		quit(1)
		return

	var root := StaticBody3D.new()
	root.name = "PyramidCoverPillar"

	var vis := MeshInstance3D.new()
	vis.name = "Visual"
	vis.mesh = found_mesh
	root.add_child(vis)
	vis.owner = root

	var cs := CollisionShape3D.new()
	cs.name = "CollisionShape3D"
	var cyl := CylinderShape3D.new()
	cyl.radius = 1.35
	cyl.height = 6.5
	cs.shape = cyl
	cs.position = Vector3(0.0, 3.25, 0.0)
	root.add_child(cs)
	cs.owner = root

	var packed_out := PackedScene.new()
	var err := packed_out.pack(root)
	if err == OK:
		err = ResourceSaver.save(packed_out, OUT_PATH)
	root.free()

	if err != OK:
		push_error("Lưu %s thất bại: %s" % [OUT_PATH, error_string(err)])
		quit(1)
		return

	print("✓ Đã bake scene Cột Chắn Đền Cổ Đại: %s (AABB=%s)" % [OUT_PATH, str(found_mesh.get_aabb())])
	quit(0)
