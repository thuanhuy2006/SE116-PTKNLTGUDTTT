extends SceneTree

## Đóng gói 6 model Blender Hồ Ốc Đảo (.glb) thành scene .tscn trong res://entities/objects/desert/
## Chạy: godot --headless --path . -s tools/build_oasis_lake_scenes.gd


func _initialize() -> void:
	call_deferred("_run")


func _rel_transform(root: Node, target: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var cur: Node = target
	while cur != null and cur != root:
		if cur is Node3D:
			xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf


func _extract_all_meshes_to_visual(glb_path: String, root_n: Node3D) -> void:
	var packed := load(glb_path) as PackedScene
	if packed == null:
		push_error("Không load được glb: %s" % glb_path)
		return
	var inst := packed.instantiate()
	var visual := Node3D.new()
	visual.name = "Visual"
	root_n.add_child(visual)
	visual.owner = root_n

	var meshes := inst.find_children("*", "MeshInstance3D", true, false)
	for n in meshes:
		var src_mi := n as MeshInstance3D
		if src_mi == null or src_mi.mesh == null:
			continue
		var m_copy := src_mi.mesh.duplicate(true) as Mesh
		for si in m_copy.get_surface_count():
			var old_m := m_copy.surface_get_material(si)
			if old_m is StandardMaterial3D:
				var std_m := (old_m as StandardMaterial3D).duplicate() as StandardMaterial3D
				std_m.cull_mode = BaseMaterial3D.CULL_DISABLED
				m_copy.surface_set_material(si, std_m)
		var dst_mi := MeshInstance3D.new()
		dst_mi.name = src_mi.name
		dst_mi.mesh = m_copy
		dst_mi.transform = _rel_transform(inst, src_mi)
		visual.add_child(dst_mi)
		dst_mi.owner = root_n

	inst.free()


func _save_scene(root_n: Node3D, out_path: String) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_path.get_base_dir()))
	var pck := PackedScene.new()
	var err := pck.pack(root_n)
	if err == OK:
		err = ResourceSaver.save(pck, out_path)
	root_n.free()
	if err != OK:
		push_error("Lưu scene thất bại %s: %s" % [out_path, error_string(err)])
	else:
		print("✓ Đã đóng gói: %s" % out_path)


func _build_prop(glb_path: String, root_name: String, out_path: String, shape: Shape3D = null, col_pos: Vector3 = Vector3.ZERO) -> void:
	var root_n: Node3D = StaticBody3D.new() if shape != null else Node3D.new()
	root_n.name = root_name
	_extract_all_meshes_to_visual(glb_path, root_n)
	if shape != null:
		var cs := CollisionShape3D.new()
		cs.name = "CollisionShape3D"
		cs.shape = shape
		cs.position = col_pos
		root_n.add_child(cs)
		cs.owner = root_n
	_save_scene(root_n, out_path)


func _run() -> void:
	# 1. oasis_reed_clump (Node3D, không va chạm)
	_build_prop(
		"res://assets/models/desert/oasis_reed_clump/oasis_reed_clump.glb",
		"OasisReedClump",
		"res://entities/objects/desert/oasis_reed_clump.tscn"
	)

	# 2. oasis_water_lily_patch (Node3D, không va chạm)
	_build_prop(
		"res://assets/models/desert/oasis_water_lily_patch/oasis_water_lily_patch.glb",
		"OasisWaterLilyPatch",
		"res://entities/objects/desert/oasis_water_lily_patch.tscn"
	)

	# 3. oasis_date_palm_cluster (StaticBody3D + CylinderShape3D)
	var palm_cyl := CylinderShape3D.new()
	palm_cyl.radius = 0.85
	palm_cyl.height = 4.4
	_build_prop(
		"res://assets/models/desert/oasis_date_palm_cluster/oasis_date_palm_cluster.glb",
		"OasisDatePalmCluster",
		"res://entities/objects/desert/oasis_date_palm_cluster.tscn",
		palm_cyl,
		Vector3(0.0, 2.2, 0.0)
	)

	# 4. oasis_shore_rocks (StaticBody3D + BoxShape3D)
	var rock_box := BoxShape3D.new()
	rock_box.size = Vector3(2.35, 1.10, 1.85)
	_build_prop(
		"res://assets/models/desert/oasis_shore_rocks/oasis_shore_rocks.glb",
		"OasisShoreRocks",
		"res://entities/objects/desert/oasis_shore_rocks.tscn",
		rock_box,
		Vector3(0.0, 0.55, 0.0)
	)

	# 5. oasis_floating_crates (StaticBody3D + BoxShape3D bệ parkour y=0.78m)
	var crates_box := BoxShape3D.new()
	crates_box.size = Vector3(1.65, 0.78, 1.45)
	_build_prop(
		"res://assets/models/desert/oasis_floating_crates/oasis_floating_crates.glb",
		"OasisFloatingCrates",
		"res://entities/objects/desert/oasis_floating_crates.tscn",
		crates_box,
		Vector3(0.0, 0.39, 0.0)
	)

	# 6. oasis_floating_plank (StaticBody3D + BoxShape3D bệ parkour y=0.32m)
	var plank_box := BoxShape3D.new()
	plank_box.size = Vector3(1.46, 0.32, 2.30)
	_build_prop(
		"res://assets/models/desert/oasis_floating_plank/oasis_floating_plank.glb",
		"OasisFloatingPlank",
		"res://entities/objects/desert/oasis_floating_plank.tscn",
		plank_box,
		Vector3(0.0, 0.16, 0.0)
	)

	quit(0)
