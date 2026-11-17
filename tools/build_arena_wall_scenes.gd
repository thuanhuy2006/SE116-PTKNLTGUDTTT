extends SceneTree

const MAT_WALL := preload("res://assets/materials/desert_arena_wall_material.tres")
const TEX_PAVING := preload("res://assets/textures/desert/sandstone_paving_v3.png")

const R_MID := 6.30


func _initialize() -> void:
	call_deferred("_run")


func _make_trim_mat(tint: Color, mat_name: String) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.resource_name = mat_name
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = tint
	m.albedo_texture = TEX_PAVING
	m.roughness = 0.88
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(0.32, 0.32, 0.32)
	return m


func _extract_and_rebind_mesh(glb_path: String) -> Mesh:
	var packed := load(glb_path) as PackedScene
	var inst := packed.instantiate()
	var found_mesh: Mesh = null
	var queue: Array[Node] = [inst]
	while not queue.is_empty():
		var cur: Node = queue.pop_front()
		if cur is MeshInstance3D and (cur as MeshInstance3D).mesh != null:
			found_mesh = (cur as MeshInstance3D).mesh.duplicate(true) as Mesh
			break
		for c in cur.get_children():
			queue.append(c)
	inst.free()

	if found_mesh != null:
		var mat_trim := _make_trim_mat(Color(0.84, 0.72, 0.54), "mat_sandstone_trim")
		var mat_cap := _make_trim_mat(Color(0.92, 0.81, 0.63), "mat_sandstone_cap")
		for si in found_mesh.get_surface_count():
			var old_m := found_mesh.surface_get_material(si)
			var m_name := old_m.resource_name if old_m != null else ""
			if m_name == "mat_desert_arena_wall":
				found_mesh.surface_set_material(si, MAT_WALL)
			elif m_name == "mat_sandstone_cap":
				found_mesh.surface_set_material(si, mat_cap)
			else:
				found_mesh.surface_set_material(si, mat_trim)
	return found_mesh


func _add_box_body(parent: Node3D, body_name: String, pos: Vector3, rot_y: float, size: Vector3, pass_through: bool = false) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = body_name
	body.position = pos
	body.rotation.y = rot_y
	if pass_through:
		body.add_to_group("bullet_pass_through", true)
	parent.add_child(body)
	body.owner = parent

	var cs := CollisionShape3D.new()
	cs.name = "CollisionShape3D"
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	body.add_child(cs)
	cs.owner = parent
	return body


func _save_scene(root_node: Node3D, out_path: String) -> void:
	var packed := PackedScene.new()
	var err := packed.pack(root_node)
	if err == OK:
		err = ResourceSaver.save(packed, out_path)
	root_node.free()
	if err != OK:
		push_error("Failed saving %s: %s" % [out_path, error_string(err)])
	else:
		print("✓ Saved %s" % out_path)


func _build_curved() -> void:
	var root := Node3D.new()
	root.name = "ArenaWallCurved"

	var vis := MeshInstance3D.new()
	vis.name = "Visual"
	vis.mesh = _extract_and_rebind_mesh("res://assets/models/desert/v3_kit/arena_wall_curved.glb")
	root.add_child(vis)
	vis.owner = root

	var idx := 0
	for deg in [-15.0, 0.0, 15.0]:
		var th := deg_to_rad(deg)
		var pos := Vector3(R_MID * sin(th), 2.10, R_MID * cos(th) - R_MID)
		_add_box_body(root, "WallCol_%d" % idx, pos, th, Vector3(1.82, 4.20, 1.08), false)
		idx += 1

	_save_scene(root, "res://entities/objects/desert/arena_wall_curved.tscn")


func _build_broken_corner() -> void:
	var root := Node3D.new()
	root.name = "ArenaWallBrokenCorner"

	var vis := MeshInstance3D.new()
	vis.name = "Visual"
	vis.mesh = _extract_and_rebind_mesh("res://assets/models/desert/v3_kit/arena_wall_broken_corner.glb")
	root.add_child(vis)
	vis.owner = root

	# Left & Right intact pillars (theta in [-22.5..-10.0] and [10.0..22.5])
	# Midpoint 16.5 deg -> center at |x| ~ 1.79m, width 1.32m -> inner edge at |x| ~ 1.13m (> 1.05m clearance)
	for pair in [["LeftWingBody", -16.6], ["RightWingBody", 16.6]]:
		var th := deg_to_rad(float(pair[1]))
		var pos := Vector3(R_MID * sin(th), 2.10, R_MID * cos(th) - R_MID)
		_add_box_body(root, String(pair[0]), pos, th, Vector3(1.36, 4.20, 1.08), false)

	# Broken center sill & lintel (block Foxy3D on layer 1, allow GunBullet via bullet_pass_through)
	_add_box_body(root, "BreachSillBody", Vector3(0.0, 0.375, 0.0), 0.0, Vector3(2.36, 0.75, 1.08), true)
	_add_box_body(root, "BreachLintelBody", Vector3(0.0, 3.20, 0.0), 0.0, Vector3(2.36, 2.00, 1.08), true)

	_save_scene(root, "res://entities/objects/desert/arena_wall_broken_corner.tscn")


func _build_gate_pillar() -> void:
	var root := Node3D.new()
	root.name = "ArenaWallGatePillar"

	var vis := MeshInstance3D.new()
	vis.name = "Visual"
	vis.mesh = _extract_and_rebind_mesh("res://assets/models/desert/v3_kit/arena_wall_gate_pillar.glb")
	root.add_child(vis)
	vis.owner = root

	_add_box_body(root, "PillarBody", Vector3(0.0, 2.10, 0.0), 0.0, Vector3(1.36, 4.20, 1.32), false)

	_save_scene(root, "res://entities/objects/desert/arena_wall_gate_pillar.tscn")


func _run() -> void:
	_build_curved()
	_build_broken_corner()
	_build_gate_pillar()
	quit(0)
