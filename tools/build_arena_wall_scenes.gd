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


func _extract_first_mesh(glb_path: String) -> Mesh:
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
	return found_mesh


func _extract_and_rebind_mesh(glb_path: String) -> Mesh:
	var found_mesh := _extract_first_mesh(glb_path)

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


const WALL_H := 5.60


func _build_curved_segment(glb_path: String, root_name: String, out_path: String, box_angles_deg: Array[float], box_width: float) -> void:
	var root := Node3D.new()
	root.name = root_name

	var vis := MeshInstance3D.new()
	vis.name = "Visual"
	vis.mesh = _extract_and_rebind_mesh(glb_path)
	root.add_child(vis)
	vis.owner = root

	var idx := 0
	for deg in box_angles_deg:
		var th := deg_to_rad(deg)
		var pos := Vector3(R_MID * sin(th), WALL_H * 0.5, R_MID * cos(th) - R_MID)
		_add_box_body(root, "WallCol_%d" % idx, pos, th, Vector3(box_width, WALL_H, 0.50), false)
		idx += 1

	_save_scene(root, out_path)


func _build_straight_segment(glb_path: String, root_name: String, out_path: String, length: float) -> void:
	var root := Node3D.new()
	root.name = root_name

	var vis := MeshInstance3D.new()
	vis.name = "Visual"
	vis.mesh = _extract_and_rebind_mesh(glb_path)
	root.add_child(vis)
	vis.owner = root

	_add_box_body(root, "WallCol_0", Vector3(0.0, WALL_H * 0.5, 0.0), 0.0, Vector3(length + 0.08, WALL_H, 0.50), false)

	_save_scene(root, out_path)


func _build_curved() -> void:
	_build_curved_segment(
		"res://assets/models/desert/v3_kit/arena_wall_curved.glb",
		"ArenaWallCurved",
		"res://entities/objects/desert/arena_wall_curved.tscn",
		[-15.0, 0.0, 15.0],
		1.82
	)
	_build_curved_segment(
		"res://assets/models/desert/v3_kit/arena_wall_curved_half.glb",
		"ArenaWallCurvedHalf",
		"res://entities/objects/desert/arena_wall_curved_half.tscn",
		[-5.6, 5.6],
		1.35
	)
	_build_curved_segment(
		"res://assets/models/desert/v3_kit/arena_wall_curved_shoulder.glb",
		"ArenaWallCurvedShoulder",
		"res://entities/objects/desert/arena_wall_curved_shoulder.tscn",
		[0.0],
		1.48
	)
	_build_straight_segment(
		"res://assets/models/desert/v3_kit/arena_wall_straight_ew.glb",
		"ArenaWallStraightEW",
		"res://entities/objects/desert/arena_wall_straight_ew.tscn",
		2.50
	)
	_build_straight_segment(
		"res://assets/models/desert/v3_kit/arena_wall_straight_ns.glb",
		"ArenaWallStraightNS",
		"res://entities/objects/desert/arena_wall_straight_ns.tscn",
		2.00
	)


func _build_broken_corner() -> void:
	var root := Node3D.new()
	root.name = "ArenaWallBrokenCorner"

	var vis := MeshInstance3D.new()
	vis.name = "Visual"
	vis.mesh = _extract_and_rebind_mesh("res://assets/models/desert/v3_kit/arena_wall_broken_corner.glb")
	root.add_child(vis)
	vis.owner = root

	# Left & Right intact pillars (theta in [-22.5..-10.0] and [10.0..22.5])
	for pair in [["LeftWingBody", -16.6], ["RightWingBody", 16.6]]:
		var th := deg_to_rad(float(pair[1]))
		var pos := Vector3(R_MID * sin(th), WALL_H * 0.5, R_MID * cos(th) - R_MID)
		_add_box_body(root, String(pair[0]), pos, th, Vector3(1.36, WALL_H, 0.50), false)

	# Broken center sill (0..0.75m) & tall upper lintel (2.20..5.60m -> height 3.40m, center 3.90m)
	_add_box_body(root, "BreachSillBody", Vector3(0.0, 0.375, 0.0), 0.0, Vector3(2.36, 0.75, 0.50), true)
	_add_box_body(root, "BreachLintelBody", Vector3(0.0, 3.90, 0.0), 0.0, Vector3(2.36, 3.40, 0.50), true)

	_save_scene(root, "res://entities/objects/desert/arena_wall_broken_corner.tscn")


func _build_gate_pillar() -> void:
	var root := Node3D.new()
	root.name = "ArenaWallGatePillar"

	var vis := MeshInstance3D.new()
	vis.name = "Visual"
	vis.mesh = _extract_and_rebind_mesh("res://assets/models/desert/v3_kit/arena_wall_gate_pillar.glb")
	root.add_child(vis)
	vis.owner = root

	_add_box_body(root, "PillarBody", Vector3(0.0, WALL_H * 0.5, 0.0), 0.0, Vector3(1.14, WALL_H, 0.70), false)

	_save_scene(root, "res://entities/objects/desert/arena_wall_gate_pillar.tscn")


func _update_weapon_target() -> void:
	var target_path := "res://entities/objects/desert/desert_weapon_target.tscn"
	var glb_path := "res://assets/models/desert/desert_weapon_target/desert_weapon_target.glb"
	var target_packed := load(target_path) as PackedScene
	var target_inst := target_packed.instantiate() as StaticBody3D

	var new_mesh := _extract_first_mesh(glb_path)

	if new_mesh != null:
		for si in new_mesh.get_surface_count():
			var m := new_mesh.surface_get_material(si) as StandardMaterial3D
			if m != null:
				m.cull_mode = BaseMaterial3D.CULL_DISABLED
				if m.resource_name == "mat_target_eye":
					m.emission_energy_multiplier = 0.22
		var tm := target_inst.get_node_or_null("Visual/TargetMesh") as MeshInstance3D
		if tm != null:
			tm.mesh = new_mesh

	_save_scene(target_inst, target_path)


func _build_prop_scene(glb_path: String, root_name: String, out_path: String, col_size: Vector3, make_solid: bool = true) -> void:
	var prop_mesh := _extract_first_mesh(glb_path)

	var root_n: Node3D = StaticBody3D.new() if make_solid else Node3D.new()
	root_n.name = root_name

	if prop_mesh != null:
		for si in prop_mesh.get_surface_count():
			var m := prop_mesh.surface_get_material(si) as StandardMaterial3D
			if m != null:
				m.cull_mode = BaseMaterial3D.CULL_DISABLED
		var vis := MeshInstance3D.new()
		vis.name = "Visual"
		vis.mesh = prop_mesh
		root_n.add_child(vis)
		vis.owner = root_n

	if make_solid:
		var cs := CollisionShape3D.new()
		cs.name = "CollisionShape3D"
		var box := BoxShape3D.new()
		box.size = col_size
		cs.shape = box
		cs.position.y = col_size.y * 0.5
		root_n.add_child(cs)
		cs.owner = root_n

	_save_scene(root_n, out_path)


func _run() -> void:
	_build_curved()
	_build_broken_corner()
	_build_gate_pillar()
	_update_weapon_target()
	_build_prop_scene("res://assets/models/desert/v3_kit/arena_weapon_rack.glb", "ArenaWeaponRack", "res://entities/objects/desert/arena_weapon_rack.tscn", Vector3(1.70, 1.80, 0.75), true)
	_build_prop_scene("res://assets/models/desert/v3_kit/arena_dry_bones.glb", "ArenaDryBones", "res://entities/objects/desert/arena_dry_bones.tscn", Vector3(1.20, 0.30, 0.80), false)
	_build_prop_scene("res://assets/models/desert/v3_kit/arena_horned_skull.glb", "ArenaHornedSkull", "res://entities/objects/desert/arena_horned_skull.tscn", Vector3(1.25, 0.70, 1.05), true)
	_build_prop_scene("res://assets/models/desert/v3_kit/arena_crossed_spears.glb", "ArenaCrossedSpears", "res://entities/objects/desert/arena_crossed_spears.tscn", Vector3(1.10, 1.90, 0.55), true)
	quit(0)
