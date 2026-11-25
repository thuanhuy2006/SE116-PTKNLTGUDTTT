extends SceneTree

## Script bake scene Kim Tự Tháp 3x (res://entities/objects/desert/pyramid_stepped_shell.tscn)
## từ pyramid_stepped_shell.glb, chuẩn hóa vật liệu triplanar và gắn 8 BoxShape3D (chừa lối cửa hầm phía Tây).

const GLB_PATH := "res://assets/models/desert/v3_kit/pyramid_stepped_shell.glb"
const OUT_PATH := "res://entities/objects/desert/pyramid_stepped_shell.tscn"
const TEX_PAVING := preload("res://assets/textures/desert/sandstone_paving_v3.png")


func _initialize() -> void:
	call_deferred("_run")


func _make_sandstone_mat(tint: Color, mat_name: String, roughness: float, tri_scale: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.resource_name = mat_name
	m.albedo_color = tint
	m.albedo_texture = TEX_PAVING
	m.roughness = roughness
	m.uv1_triplanar = true
	m.uv1_world_triplanar = false
	m.uv1_scale = Vector3.ONE * tri_scale
	return m


func _rebind_materials(mesh: Mesh) -> Mesh:
	var copy := mesh.duplicate(true) as Mesh
	var mat_body := _make_sandstone_mat(Color(0.92, 0.78, 0.56), "mat_sandstone_body", 0.88, 0.14)
	var mat_dark_floor := _make_sandstone_mat(Color(0.79, 0.62, 0.41), "mat_adobe_dark", 0.90, 0.22)
	var mat_trim := _make_sandstone_mat(Color(0.95, 0.82, 0.56), "mat_sandstone_trim", 0.82, 0.18)
	var mat_dark := _make_sandstone_mat(Color(0.72, 0.55, 0.33), "mat_sandstone_dark", 0.86, 0.16)
	var mat_pillar := _make_sandstone_mat(Color(0.58, 0.44, 0.27), "mat_stone_pillar", 0.85, 0.22)

	var mat_gold := StandardMaterial3D.new()
	mat_gold.resource_name = "mat_pyramidion_gold"
	mat_gold.albedo_color = Color(0.98, 0.78, 0.26)
	mat_gold.metallic = 0.85
	mat_gold.roughness = 0.24
	mat_gold.emission_enabled = true
	mat_gold.emission = Color(0.95, 0.72, 0.20)
	mat_gold.emission_energy_multiplier = 0.22

	var mat_rune := StandardMaterial3D.new()
	mat_rune.resource_name = "mat_rune_glow"
	mat_rune.albedo_color = Color(1.0, 0.76, 0.25)
	mat_rune.metallic = 0.20
	mat_rune.roughness = 0.25
	mat_rune.emission_enabled = true
	mat_rune.emission = Color(1.0, 0.72, 0.22)
	mat_rune.emission_energy_multiplier = 2.0

	var mat_void := StandardMaterial3D.new()
	mat_void.resource_name = "mat_tomb_void"
	mat_void.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat_void.albedo_color = Color(0.02, 0.015, 0.015)

	for si in copy.get_surface_count():
		var old_m := copy.surface_get_material(si)
		var m_name := old_m.resource_name if old_m != null else ""
		match m_name:
			"mat_sandstone_body", "mat_adobe":
				copy.surface_set_material(si, mat_body)
			"mat_adobe_dark":
				copy.surface_set_material(si, mat_dark_floor)
			"mat_sandstone_trim":
				copy.surface_set_material(si, mat_trim)
			"mat_sandstone_dark":
				copy.surface_set_material(si, mat_dark)
			"mat_stone_pillar":
				copy.surface_set_material(si, mat_pillar)
			"mat_pyramidion_gold":
				copy.surface_set_material(si, mat_gold)
			"mat_rune_glow":
				copy.surface_set_material(si, mat_rune)
			"mat_tomb_void":
				copy.surface_set_material(si, mat_void)
			_:
				copy.surface_set_material(si, mat_body)
	return copy


func _add_box_col(root: StaticBody3D, col_name: String, center: Vector3, size: Vector3) -> void:
	var cs := CollisionShape3D.new()
	cs.name = col_name
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	cs.position = center
	root.add_child(cs)
	cs.owner = root


func _run() -> void:
	var packed_glb := load(GLB_PATH) as PackedScene
	if packed_glb == null:
		push_error("Không load được GLB: %s" % GLB_PATH)
		quit(1)
		return

	var inst := packed_glb.instantiate()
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
	root.name = "PyramidSteppedShell"

	var vis := MeshInstance3D.new()
	vis.name = "Visual"
	vis.mesh = found_mesh
	root.add_child(vis)
	vis.owner = root

	# Ánh sáng hắt từ bên trong cửa hầm phía Tây tạo điểm nhấn hút mắt
	var tomb_light := OmniLight3D.new()
	tomb_light.name = "TombEntranceGlow"
	tomb_light.position = Vector3(-34.0, 4.2, 0.0)
	tomb_light.light_color = Color(1.0, 0.65, 0.22)
	tomb_light.light_energy = 2.4
	tomb_light.omni_range = 16.0
	root.add_child(tomb_light)
	tomb_light.owner = root

	# 8 BoxShape3D bao thân tháp, hai cánh cổng, lanh-tô, Pylon và 2 Obelisk
	# Khe cửa hầm x in [-46, -25], z in [-3.8, +3.8], y in [0, 7.2] để trống cho Foxy đi bộ vào
	_add_box_col(root, "ColCoreEast", Vector3(6.5, 23.0, 0.0), Vector3(63.0, 46.0, 76.0))
	_add_box_col(root, "ColWingNorth", Vector3(-31.5, 18.0, -20.9), Vector3(13.0, 36.0, 34.2))
	_add_box_col(root, "ColWingSouth", Vector3(-31.5, 18.0, 20.9), Vector3(13.0, 36.0, 34.2))
	_add_box_col(root, "ColDoorLintel", Vector3(-34.0, 11.6, 0.0), Vector3(18.0, 8.8, 8.0))
	_add_box_col(root, "ColPylonNorth", Vector3(-38.0, 6.6, -6.65), Vector3(11.0, 13.2, 5.7))
	_add_box_col(root, "ColPylonSouth", Vector3(-38.0, 6.6, 6.65), Vector3(11.0, 13.2, 5.7))
	_add_box_col(root, "ColObeliskNorth", Vector3(-46.5, 5.75, -8.5), Vector3(2.7, 11.5, 2.7))
	_add_box_col(root, "ColObeliskSouth", Vector3(-46.5, 5.75, 8.5), Vector3(2.7, 11.5, 2.7))

	var packed_out := PackedScene.new()
	var err := packed_out.pack(root)
	if err == OK:
		err = ResourceSaver.save(packed_out, OUT_PATH)
	root.free()

	if err != OK:
		push_error("Lưu %s thất bại: %s" % [OUT_PATH, error_string(err)])
		quit(1)
		return

	print("✓ Đã bake scene Kim Tự Tháp 3x: %s" % OUT_PATH)
	quit(0)
