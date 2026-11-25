extends SceneTree

## Script bake scene Tượng Anubis Kim Tự Tháp (res://entities/objects/desert/pyramid_statue.tscn)
## từ pyramid_statue.glb được tạo qua Blender 5.2 và tái ánh xạ vật liệu + texture chuẩn Godot.

const GLB_PATH := "res://assets/models/desert/pyramid_statue/pyramid_statue.glb"
const OUT_PATH := "res://entities/objects/desert/pyramid_statue.tscn"
const TEX_SANDSTONE := preload("res://assets/models/desert/pyramid_statue/tex_statue_sandstone.png")
const TEX_OBSIDIAN := preload("res://assets/models/desert/pyramid_statue/tex_statue_obsidian.png")
const TEX_NEMES := preload("res://assets/models/desert/pyramid_statue/tex_statue_nemes.png")


func _initialize() -> void:
	call_deferred("_run")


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


func _make_gold_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.resource_name = "mat_statue_gold"
	m.albedo_color = Color(0.96, 0.76, 0.24)
	m.metallic = 0.82
	m.roughness = 0.26
	m.emission_enabled = true
	m.emission = Color(0.95, 0.72, 0.18)
	m.emission_energy_multiplier = 0.08
	return m


func _make_emissive_mat(
	mat_name: String,
	albedo: Color,
	roughness: float,
	metallic: float,
	emit_col: Color,
	emit_energy: float
) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.resource_name = mat_name
	m.albedo_color = albedo
	m.roughness = roughness
	m.metallic = metallic
	m.emission_enabled = true
	m.emission = emit_col
	m.emission_energy_multiplier = emit_energy
	return m


func _rebind_materials(mesh: Mesh) -> Mesh:
	var copy := mesh.duplicate(true) as Mesh
	var mat_sandstone := _make_tex_mat("mat_statue_sandstone", TEX_SANDSTONE, Color(0.95, 0.90, 0.82), 0.86, 0.0)
	var mat_stone_dark := _make_tex_mat("mat_statue_stone_dark", TEX_SANDSTONE, Color(0.46, 0.35, 0.25), 0.90, 0.0)
	var mat_obsidian := _make_tex_mat("mat_statue_obsidian", TEX_OBSIDIAN, Color(0.94, 0.96, 1.0), 0.36, 0.22)
	var mat_gold := _make_gold_mat()
	var mat_nemes := _make_tex_mat("mat_statue_nemes", TEX_NEMES, Color(0.98, 0.96, 0.92), 0.50, 0.20)
	var mat_gem := _make_emissive_mat("mat_statue_gem", Color(0.20, 0.90, 0.84), 0.18, 0.10, Color(0.22, 0.92, 0.86), 1.6)
	var mat_eye := _make_emissive_mat("mat_statue_eye", Color(1.0, 0.85, 0.22), 0.15, 0.05, Color(1.0, 0.84, 0.20), 2.2)

	for si in copy.get_surface_count():
		var old_m := copy.surface_get_material(si)
		var m_name := old_m.resource_name if old_m != null else ""
		match m_name:
			"mat_statue_sandstone":
				copy.surface_set_material(si, mat_sandstone)
			"mat_statue_stone_dark":
				copy.surface_set_material(si, mat_stone_dark)
			"mat_statue_obsidian":
				copy.surface_set_material(si, mat_obsidian)
			"mat_statue_gold":
				copy.surface_set_material(si, mat_gold)
			"mat_statue_nemes":
				copy.surface_set_material(si, mat_nemes)
			"mat_statue_gem":
				copy.surface_set_material(si, mat_gem)
			"mat_statue_eye":
				copy.surface_set_material(si, mat_eye)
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
	root.name = "PyramidStatue"

	var vis := MeshInstance3D.new()
	vis.name = "Visual"
	vis.mesh = found_mesh
	root.add_child(vis)
	vis.owner = root

	var cs := CollisionShape3D.new()
	cs.name = "CollisionShape3D"
	var box := BoxShape3D.new()
	box.size = Vector3(1.3, 3.6, 1.5)
	cs.shape = box
	cs.position = Vector3(0.0, 1.8, 0.0)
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

	print("✓ Đã bake scene Tượng Anubis: %s (AABB=%s)" % [OUT_PATH, str(found_mesh.get_aabb())])
	quit(0)
