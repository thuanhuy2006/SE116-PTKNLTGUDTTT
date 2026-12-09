extends SceneTree

## Bake 20 scene .tscn trong res://entities/objects/mountain/ từ các file .glb đã duyệt ở assets/models/mountain/.
## Chạy: godot --headless --path . --script tools/build_mountain_object_scenes.gd

const OUT_DIR := "res://entities/objects/mountain"
const MODELS_DIR := "res://assets/models/mountain"
const TEX_DIR := "res://assets/textures/mountain"

const S_CRACKED_BOULDER := preload("res://entities/objects/mountain/mountain_cracked_boulder.gd")
const S_HINGED_RAMP := preload("res://entities/objects/mountain/mountain_hinged_ramp.gd")
const S_TOPPLE_PILLAR := preload("res://entities/objects/mountain/mountain_topple_pillar.gd")
const S_HIT_PART := preload("res://entities/objects/mountain/mountain_hit_part.gd")
const S_CRYSTAL_REFLECTOR := preload("res://entities/objects/mountain/crystal_reflector_pillar.gd")
const S_CRYSTAL_RECEIVER := preload("res://entities/objects/mountain/crystal_receiver_pedestal.gd")
const S_RUNE_GATE := preload("res://entities/objects/mountain/mountain_rune_gate.gd")
const S_RESONANCE_STAKE := preload("res://entities/objects/mountain/mountain_resonance_stake.gd")
const S_HOLLOW_VINES := preload("res://entities/objects/mountain/mountain_hollow_vines.gd")
const S_ASH_HEAP := preload("res://entities/objects/mountain/mountain_ash_heap.gd")
const S_CHAIN_BELL := preload("res://entities/objects/mountain/mountain_chain_bell.gd")
const S_MINECART_PUZZLE := preload("res://entities/objects/mountain/mountain_minecart_puzzle.gd")
const S_FORGE_LIFT := preload("res://entities/objects/mountain/mountain_forge_lift.gd")
const S_FORGE_GATE := preload("res://entities/objects/mountain/mountain_forge_gate.gd")

var _mats: Dictionary = {}
var _failed := false


func _initialize() -> void:
	call_deferred("_run")


func _load_tex(fname: String) -> Texture2D:
	var path := "%s/%s" % [TEX_DIR, fname]
	return ResourceLoader.load(path) as Texture2D


func _tex_mat(mat_name: String, fname: String, tint: Color, rough: float = 0.86, metallic: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.resource_name = mat_name
	m.albedo_texture = _load_tex(fname)
	m.albedo_color = tint
	m.roughness = rough
	m.metallic = metallic
	m.metallic_specular = 0.28
	return m


func _solid_mat(mat_name: String, col: Color, rough: float = 0.7, metallic: float = 0.0, emit: Color = Color.BLACK, emit_e: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.resource_name = mat_name
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metallic
	m.metallic_specular = 0.35
	if emit_e > 0.0:
		m.emission_enabled = true
		m.emission = emit
		m.emission_energy_multiplier = emit_e
	return m


func _init_materials() -> void:
	var mat_base_rock := _tex_mat("BaseRock", "base_rock_albedo.png", Color(0.96, 0.95, 0.92), 0.88)
	# Ảnh đá lát ngả xanh dương: nhân màu ấm → đá xám ấm, khớp đá lát địa hình Núi (natural_ground)
	var mat_floor := _tex_mat("StoneFloor", "stone_floor_albedo.png", Color(1.22, 1.12, 0.92), 0.84)
	var mat_wall := _tex_mat("StoneWall", "stone_wall_albedo.png", Color(0.98, 0.96, 0.92), 0.86)
	var mat_basalt := _tex_mat("CooledBasalt", "cooled_basalt_albedo.png", Color(0.92, 0.94, 1.0), 0.86)
	var mat_cliff := _tex_mat("CliffRock", "cliff_rock_albedo.png", Color(0.95, 0.93, 0.89), 0.88)
	var mat_cliff_dark := _tex_mat("CliffRockDark", "cliff_rock_albedo.png", Color(0.56, 0.58, 0.64), 0.88)

	var mat_timber := _solid_mat("MiningTimber", Color(0.38, 0.25, 0.15), 0.85)
	var mat_plank := _solid_mat("ScaffoldPlank", Color(0.50, 0.35, 0.21), 0.84)
	var mat_bronze := _solid_mat("ForgedBronze", Color(0.58, 0.41, 0.22), 0.45, 0.74)
	var mat_iron := _solid_mat("AnvilIron", Color(0.24, 0.26, 0.30), 0.46, 0.78)
	var mat_seam := _solid_mat("CrackSeam", Color(0.14, 0.12, 0.13), 0.95)

	var mat_ember := _solid_mat("EmberGlow", Color(1.0, 0.50, 0.12), 0.40, 0.0, Color(1.0, 0.45, 0.08), 1.8)
	var mat_coal_glow := _solid_mat("BrazierCoalGlow", Color(0.85, 0.22, 0.04), 0.80, 0.0, Color(1.0, 0.24, 0.03), 0.9)
	var mat_magma := _solid_mat("MagmaCore", Color(1.0, 0.62, 0.12), 0.25, 0.0, Color(1.0, 0.42, 0.06), 2.8)
	var mat_heat_rim := _solid_mat("BasaltHeatRim", Color(0.90, 0.34, 0.08), 0.55, 0.0, Color(1.0, 0.32, 0.05), 1.1)
	var mat_rune := _solid_mat("RuneCyan", Color(0.32, 0.86, 0.98), 0.35, 0.0, Color(0.24, 0.84, 1.0), 1.6)
	var mat_crys_cyan := _solid_mat("CrystalCyan", Color(0.36, 0.88, 1.0), 0.18, 0.1, Color(0.28, 0.84, 1.0), 1.9)
	var mat_crys_purp := _solid_mat("CrystalAmethyst", Color(0.70, 0.34, 0.98), 0.20, 0.1, Color(0.68, 0.28, 0.98), 1.7)
	var mat_ore := _solid_mat("OreChunk", Color(0.35, 0.74, 0.94), 0.35, 0.0, Color(0.20, 0.68, 0.95), 0.9)

	# Vật liệu GLB tên khác bảng (trước đây lọt qua → ảnh 1024² RGB nhúng thẳng vào .tscn, mỗi ảnh ~3–4 MB, trùng
	# texture dùng chung trong assets/textures/mountain) – map về texture dùng chung, giữ màu / độ nhám cũ
	var mat_citadel_iron := _tex_mat("CitadelIron", "cooled_basalt_albedo.png", Color(0.786, 0.809, 0.843), 0.72, 0.35)
	var mat_citadel_stone := _tex_mat("CitadelStone", "stone_wall_albedo.png", Color(0.809, 0.798, 0.786), 0.86)
	var mat_stone_wall := _tex_mat("StoneWall", "stone_wall_albedo.png", Color(0.936, 0.945, 0.973), 0.86)

	_mats = {
		"CitadelIron": mat_citadel_iron,
		"CitadelStone": mat_citadel_stone,
		"StoneWall": mat_stone_wall,
		"RockSlab": mat_base_rock,
		"SlateRock": mat_base_rock,
		"WedgeRock": mat_base_rock,
		"SlateAccent": mat_cliff,
		"DwarvenStone": mat_floor,
		"PedestalStone": mat_floor,
		"AltarStone": mat_floor,
		"GateTrim": mat_floor,
		"PillarTrim": mat_floor,
		"HutBase": mat_floor,
		"CitadelFloor": mat_floor,
		"GateWall": mat_wall,
		"AltarTrim": mat_wall,
		"PillarStone": mat_wall,
		"HutWall": mat_wall,
		"CitadelWall": mat_wall,
		"CooledBasalt": mat_basalt,
		"BasaltPillar": mat_basalt,
		"SlateRoof": mat_basalt,
		"CitadelBasalt": mat_basalt,
		"CrystalBaseRock": mat_basalt,
		"BasaltCap": mat_cliff_dark,
		"MiningTimber": mat_timber,
		"ForgeTimber": mat_timber,
		"ScaffoldWood": mat_timber,
		"ScaffoldPlank": mat_plank,
		"ForgedBronze": mat_bronze,
		"TurntableMetal": mat_bronze,
		"GateBronze": mat_bronze,
		"CitadelBronze": mat_bronze,
		"AnvilIron": mat_iron,
		"IronBracket": mat_iron,
		"CrackSeam": mat_seam,
		"CrackEmber": mat_ember,
		"WedgeCrack": mat_ember,
		"FractureGlow": mat_ember,
		"HearthEmber": mat_ember,
		"MagmaCore": mat_magma,
		"BasaltHeatRim": mat_heat_rim,
		"RuneCarving": mat_rune,
		"RuneGlow": mat_rune,
		"GateRune": mat_rune,
		"GlowingCrystal": mat_crys_cyan,
		"ReceiverCore": mat_crys_cyan,
		"CrystalCyan": mat_crys_cyan,
		"CrystalCore": mat_crys_purp,
		"CrystalAmethyst": mat_crys_purp,
		"OreChunk": mat_ore,
		"StakeStone": mat_floor,
		"StakeBasalt": mat_basalt,
		"StakeIron": mat_iron,
		"StakeBronze": mat_bronze,
		"StakeRune": mat_ember,
		"ArchWallStone": mat_wall,
		"ArchTrimStone": mat_floor,
		"ArchCliffShoulder": mat_cliff,
		"ArchIron": mat_iron,
		"ArchBronze": mat_bronze,
		"ArchTorchEmber": mat_ember,
		"AshBasalt": mat_basalt,
		"BellBasalt": mat_basalt,
		"BellStone": mat_wall,
		"BellIron": mat_iron,
		"ForgeGateIron": mat_iron,
		"BellBronze": mat_bronze,
		"AshEmber": mat_ember,
		"BrazierCoalGlow": mat_coal_glow,
	}


## Nạp glb → { tên object: { "mesh": Mesh, "xform": Transform3D } } (transform node trong scene glb, đã theo trục Godot).
func _load_glb_parts(obj_name: String) -> Dictionary:
	var path := "%s/%s/%s.glb" % [MODELS_DIR, obj_name, obj_name]
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var abs_path := ProjectSettings.globalize_path(path)
	var err := doc.append_from_file(abs_path, state)
	if err != OK:
		push_error("Lỗi nạp GLB %s: %s" % [path, error_string(err)])
		_failed = true
		return {}
	var scene := doc.generate_scene(state)
	if scene == null:
		_failed = true
		return {}
	var result := {}
	var q: Array[Node] = [scene]
	while not q.is_empty():
		var cur: Node = q.pop_front()
		if cur is MeshInstance3D and (cur as MeshInstance3D).mesh != null:
			var mi := cur as MeshInstance3D
			var dup_mesh := mi.mesh.duplicate(true) as Mesh
			_apply_material_table(dup_mesh)
			_check_embedded(dup_mesh, obj_name)
			# Transform tích lũy từ gốc scene glb tới node (bỏ gốc)
			var xf := Transform3D.IDENTITY
			var n: Node = mi
			while n != null and n != scene:
				if n is Node3D:
					xf = (n as Node3D).transform * xf
				n = n.get_parent()
			result[String(mi.name)] = {"mesh": dup_mesh, "xform": xf}
		for c in cur.get_children():
			q.append(c)
	scene.free()
	return result


func _load_glb_meshes(obj_name: String) -> Dictionary:
	var parts := _load_glb_parts(obj_name)
	var result := {}
	for k in parts.keys():
		result[k] = parts[k]["mesh"]
	return result


## Vật liệu còn ảnh nhúng (resource_path rỗng) → báo lỗi, bake thất bại.
func _check_embedded(mesh: Mesh, scene_name: String) -> void:
	for s_idx in mesh.get_surface_count():
		var sm := mesh.surface_get_material(s_idx) as BaseMaterial3D
		if sm != null and sm.albedo_texture != null and sm.albedo_texture.resource_path == "":
			push_error("Ảnh nhúng: %s/%s" % [scene_name, sm.resource_name])
			_failed = true


## Thêm node Model (quay PI quanh Y để mặt trước hướng +Z) làm con của root.
func _add_model_root(root: Node3D) -> Node3D:
	var model := Node3D.new()
	model.name = "Model"
	model.rotation.y = PI
	root.add_child(model)
	model.owner = root
	return model


func _add_part(model: Node3D, parts: Dictionary, part_name: String, owner_root: Node) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = part_name
	mi.mesh = parts[part_name]["mesh"]
	mi.transform = parts[part_name]["xform"]
	model.add_child(mi)
	mi.owner = owner_root
	return mi

func _apply_material_table(mesh: Mesh) -> void:
	for s_idx in mesh.get_surface_count():
		var orig := mesh.surface_get_material(s_idx)
		if orig == null:
			continue
		var rname := String(orig.resource_name)
		if _mats.has(rname):
			mesh.surface_set_material(s_idx, _mats[rname])
			continue
		# Fallback prefix match
		for k in _mats.keys():
			if rname.begins_with(String(k)):
				mesh.surface_set_material(s_idx, _mats[k])
				break


func _add_mesh(parent: Node, node_name: String, mesh: Mesh, owner_root: Node, pos: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.position = pos
	parent.add_child(mi)
	mi.owner = owner_root
	return mi


func _add_box_col(parent: Node, col_name: String, center: Vector3, size: Vector3, owner_root: Node) -> CollisionShape3D:
	var cs := CollisionShape3D.new()
	cs.name = col_name
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	cs.position = center
	parent.add_child(cs)
	cs.owner = owner_root
	return cs


func _add_cyl_col(parent: Node, col_name: String, center: Vector3, radius: float, height: float, owner_root: Node) -> CollisionShape3D:
	var cs := CollisionShape3D.new()
	cs.name = col_name
	var cyl := CylinderShape3D.new()
	cyl.radius = radius
	cyl.height = height
	cs.shape = cyl
	cs.position = center
	parent.add_child(cs)
	cs.owner = owner_root
	return cs


func _save_scene(root: Node, obj_name: String) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var out_path := "%s/%s.tscn" % [OUT_DIR, obj_name]
	var packed := PackedScene.new()
	var err := packed.pack(root)
	if err == OK:
		err = ResourceSaver.save(packed, out_path)
	root.free()
	if err != OK:
		push_error("Lưu %s thất bại: %s" % [out_path, error_string(err)])
	else:
		print("✓ Baked ", out_path)


func _run() -> void:
	_init_materials()
	var only_target := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			only_target = arg.trim_prefix("--only=").strip_edges()
	var table := {
		"mountain_cracked_boulder": _bake_cracked_boulder,
		"mountain_hinged_ramp": _bake_hinged_ramp,
		"mountain_topple_pillar": _bake_topple_pillar,
		"crystal_reflector_pillar": _bake_crystal_reflector_pillar,
		"crystal_receiver_pedestal": _bake_crystal_receiver_pedestal,
		"mountain_rune_gate": _bake_mountain_rune_gate,
		"basalt_stepping_stone": _bake_basalt_stepping_stone,
		"basalt_column_cluster": _bake_basalt_column_cluster,
		"mountain_forge_hut": _bake_mountain_forge_hut,
		"caldera_forge_citadel": _bake_caldera_forge_citadel,
		"mountain_crystal_cluster": _bake_mountain_crystal_cluster,
		"mountain_mining_scaffold": _bake_mountain_mining_scaffold,
		"mountain_slate_boulder": _bake_mountain_slate_boulder,
		"mountain_resonance_stake": _bake_mountain_resonance_stake,
		"mountain_hollow_vines": _bake_mountain_hollow_vines,
		"mountain_ash_heap": _bake_mountain_ash_heap,
		"mountain_chain_bell": _bake_mountain_chain_bell,
		"mountain_cave_arch": _bake_mountain_cave_arch,
		"cave_mine_timber_frame": _bake_cave_mine_timber_frame,
		"cave_wooden_walkway": _bake_cave_wooden_walkway,
		"cave_minecart_set": _bake_cave_minecart_set,
		"cave_rune_brazier_pillar": _bake_cave_rune_brazier_pillar,
		"mountain_fire_brazier": _bake_mountain_fire_brazier,
		"mountain_torches": _bake_mountain_torches,
		"cave_stone_dais": _bake_cave_stone_dais,
		"mountain_minecart_puzzle": _bake_mountain_minecart_puzzle,
		"mountain_forge_lift": _bake_mountain_forge_lift,
	}
	if only_target != "":
		if not table.has(only_target):
			push_error("--only không có hàm bake: %s" % only_target)
			quit(1)
			return
		(table[only_target] as Callable).call()
		print("=== BAKED %s ===" % only_target)
		quit(1 if _failed else 0)
		return
	for bake in table.values():
		(bake as Callable).call()
	print("=== BAKED ALL %d MOUNTAIN OBJECT SCENES ===" % table.size())
	quit(1 if _failed else 0)

func _bake_cracked_boulder() -> void:
	var m := _load_glb_meshes("mountain_cracked_boulder")
	var root := StaticBody3D.new()
	root.name = "MountainCrackedBoulder"
	root.set_script(S_CRACKED_BOULDER)
	var vis := Node3D.new()
	vis.name = "Visual"
	root.add_child(vis)
	vis.owner = root
	_add_mesh(vis, "Mesh", m.values()[0], root)
	_add_box_col(root, "CollisionShape3D", Vector3(0.0, 1.05, 0.0), Vector3(2.65, 2.1, 2.35), root)
	_save_scene(root, "mountain_cracked_boulder")


func _bake_hinged_ramp() -> void:
	var m := _load_glb_meshes("mountain_hinged_ramp")
	var root := Node3D.new()
	root.name = "MountainHingedRamp"
	root.set_script(S_HINGED_RAMP)

	var base := StaticBody3D.new()
	base.name = "HingeBase"
	root.add_child(base)
	base.owner = root
	_add_mesh(base, "Mesh", m["HingeBase"], root)
	_add_box_col(base, "PierLCol", Vector3(-1.75, 0.52, 2.9), Vector3(0.65, 1.04, 1.1), root)
	_add_box_col(base, "PierRCol", Vector3(1.75, 0.52, 2.9), Vector3(0.65, 1.04, 1.1), root)
	_add_box_col(base, "BaseSillCol", Vector3(0.0, 0.26, 2.9), Vector3(2.9, 0.52, 1.1), root)
	var entry_slope := _add_box_col(base, "EntrySlopeCol", Vector3(0.0, 0.465, 3.725), Vector3(2.9, 0.22, 2.2), root)
	entry_slope.rotation_degrees.x = 32.0

	var pivot := Node3D.new()
	pivot.name = "RampPivot"
	pivot.position = Vector3(0.0, 0.82, 2.9)
	root.add_child(pivot)
	pivot.owner = root

	var deck := StaticBody3D.new()
	deck.name = "RampDeck"
	pivot.add_child(deck)
	deck.owner = root
	_add_mesh(deck, "Mesh", m["RampDeck"], root, Vector3(0.0, -0.82, -2.9))
	_add_box_col(deck, "DeckCol", Vector3(0.0, 0.14, -3.15), Vector3(3.45, 0.36, 6.2), root)
	_add_box_col(deck, "CurbL", Vector3(-1.58, 0.34, -3.15), Vector3(0.32, 0.36, 6.1), root)
	_add_box_col(deck, "CurbR", Vector3(1.58, 0.34, -3.15), Vector3(0.32, 0.36, 6.1), root)
	var exit_slope := _add_box_col(deck, "ExitSlopeCol", Vector3(0.0, -0.355, -7.125), Vector3(2.9, 0.22, 2.2), root)
	exit_slope.rotation_degrees.x = -32.0

	var wedge := StaticBody3D.new()
	wedge.name = "CrackedWedge"
	wedge.set_script(S_HIT_PART)
	wedge.set("part_id", &"wedge")
	root.add_child(wedge)
	wedge.owner = root
	var wedge_mesh := _add_mesh(wedge, "Mesh", m["CrackedWedge"], root)
	wedge_mesh.scale = Vector3(1.08, 1.26, 1.05)
	_add_box_col(wedge, "WedgeCol", Vector3(0.0, 1.15, -2.50), Vector3(3.2, 2.3, 1.55), root)

	_save_scene(root, "mountain_hinged_ramp")


func _bake_topple_pillar() -> void:
	var m := _load_glb_meshes("mountain_topple_pillar")
	var root := Node3D.new()
	root.name = "MountainTopplePillar"
	root.set_script(S_TOPPLE_PILLAR)

	var base := StaticBody3D.new()
	base.name = "CrackedBase"
	base.set_script(S_HIT_PART)
	base.set("part_id", &"base")
	root.add_child(base)
	base.owner = root
	_add_mesh(base, "Mesh", m["CrackedBase"], root)
	_add_box_col(base, "BaseCol", Vector3(0.0, 0.55, 0.0), Vector3(1.85, 1.10, 1.85), root)

	var pivot := Node3D.new()
	pivot.name = "ShaftPivot"
	pivot.position = Vector3(0.0, 1.02, 0.0)
	root.add_child(pivot)
	pivot.owner = root

	var shaft := StaticBody3D.new()
	shaft.name = "PillarShaft"
	pivot.add_child(shaft)
	shaft.owner = root
	_add_mesh(shaft, "Mesh", m["PillarShaft"], root, Vector3(0.0, -1.02, 0.0))
	_add_box_col(shaft, "ShaftCol", Vector3(0.0, 3.10, 0.0), Vector3(1.50, 6.18, 1.50), root)

	_save_scene(root, "mountain_topple_pillar")


func _bake_crystal_reflector_pillar() -> void:
	var m := _load_glb_meshes("crystal_reflector_pillar")
	var root := StaticBody3D.new()
	root.name = "CrystalReflectorPillar"
	root.set_script(S_CRYSTAL_REFLECTOR)
	_add_mesh(root, "PedestalBase", m["PedestalBase"], root)
	var pivot := Node3D.new()
	pivot.name = "TurntablePivot"
	root.add_child(pivot)
	pivot.owner = root
	_add_mesh(pivot, "TurntableMesh", m["TurntablePivot"], root)
	_add_cyl_col(root, "BaseCol", Vector3(0.0, 0.4, 0.0), 1.05, 0.8, root)
	_add_cyl_col(root, "CrystalCol", Vector3(0.0, 1.85, 0.0), 0.65, 2.2, root)
	_save_scene(root, "crystal_reflector_pillar")


func _bake_crystal_receiver_pedestal() -> void:
	var m := _load_glb_meshes("crystal_receiver_pedestal")
	var root := StaticBody3D.new()
	root.name = "CrystalReceiverPedestal"
	root.set_script(S_CRYSTAL_RECEIVER)
	_add_mesh(root, "AltarBody", m["AltarBody"], root)
	_add_mesh(root, "CoreCrystal", m["CoreCrystal"], root)
	_add_box_col(root, "Col", Vector3(0.0, 1.05, 0.0), Vector3(1.65, 2.1, 1.65), root)
	var light := OmniLight3D.new()
	light.name = "OmniLight3D"
	light.position = Vector3(0.0, 2.1, 0.0)
	light.omni_range = 6.5
	light.light_color = Color(0.32, 0.92, 1.0)
	light.light_energy = 0.25
	root.add_child(light)
	light.owner = root
	_save_scene(root, "crystal_receiver_pedestal")


func _bake_mountain_rune_gate() -> void:
	var m := _load_glb_meshes("mountain_rune_gate")
	var root := Node3D.new()
	root.name = "MountainRuneGate"
	root.set_script(S_RUNE_GATE)

	var frame := StaticBody3D.new()
	frame.name = "GateFrame"
	root.add_child(frame)
	frame.owner = root
	_add_mesh(frame, "Mesh", m["GateFrame"], root)
	_add_box_col(frame, "PillarL", Vector3(-3.05, 2.9, 0.0), Vector3(1.30, 5.8, 1.56), root)
	_add_box_col(frame, "PillarR", Vector3(3.05, 2.9, 0.0), Vector3(1.30, 5.8, 1.56), root)
	_add_box_col(frame, "Lintel", Vector3(0.0, 5.08, 0.0), Vector3(7.40, 1.35, 1.60), root)

	for side_name in ["DoorLeft", "DoorRight"]:
		var door := StaticBody3D.new()
		door.name = side_name
		root.add_child(door)
		door.owner = root
		_add_mesh(door, "Mesh", m[side_name], root)
		# Hộp cánh lấn qua tim cổng 1 cm (2 cánh chồng 2 cm): không còn khe giữa 2 cánh khi đóng.
		var cx := -1.225 if side_name == "DoorLeft" else 1.225
		_add_box_col(door, "Col", Vector3(cx, 2.30, 0.0), Vector3(2.47, 4.32, 0.86), root)

	_save_scene(root, "mountain_rune_gate")


func _bake_basalt_stepping_stone() -> void:
	var m := _load_glb_meshes("basalt_stepping_stone")
	var root := StaticBody3D.new()
	root.name = "BasaltSteppingStone"
	_add_mesh(root, "Mesh", m.values()[0], root)
	_add_cyl_col(root, "TopCol", Vector3(0.0, 0.40, 0.0), 1.28, 0.80, root)
	_save_scene(root, "basalt_stepping_stone")


func _bake_basalt_column_cluster() -> void:
	var m := _load_glb_meshes("basalt_column_cluster")
	var root := StaticBody3D.new()
	root.name = "BasaltColumnCluster"
	_add_mesh(root, "Mesh", m.values()[0], root)
	_add_cyl_col(root, "Col", Vector3(0.0, 2.4, 0.0), 1.45, 4.8, root)
	_save_scene(root, "basalt_column_cluster")


func _bake_mountain_forge_hut() -> void:
	var m := _load_glb_meshes("mountain_forge_hut")
	var root := StaticBody3D.new()
	root.name = "MountainForgeHut"
	_add_mesh(root, "Mesh", m.values()[0], root)
	_add_box_col(root, "BodyCol", Vector3(0.0, 1.85, 0.55), Vector3(6.8, 3.7, 4.8), root)
	_add_box_col(root, "PorchCol", Vector3(1.35, 0.5, -2.55), Vector3(1.1, 1.0, 0.8), root)
	_save_scene(root, "mountain_forge_hut")


## Đại Lò Rèn: MỘT model gồm cả toà lò, bậc thang, cổng (khung, 2 cánh, 3 hốc ấn, lửa cổng) và sảnh lò sau cửa.
## Gốc scene = giữa nền toà lò, mặt trước -Z (như mọi công trình Map Núi – đặt với góc quay 180° thì quay mặt về Nam).
## Trong hàm này `c` = (sang Đông, cao, ra trước) khi đứng ngoài sân nhìn vào lò; `at` đổi sang toạ độ scene.
func _bake_caldera_forge_citadel() -> void:
	var parts := _load_glb_parts("caldera_forge_citadel")
	var root := StaticBody3D.new()
	root.name = "CalderaForgeCitadel"
	root.set_script(S_FORGE_GATE)
	# Foxy chỉ khuất sau mặt tiền khi đã bước vào cổng (đang chuyển màn) → không làm mờ cả toà lò
	root.add_to_group("xray_ignore", true)
	var at := func(c: Vector3) -> Vector3: return Vector3(-c.x, c.y, -c.z)
	var model := Node3D.new()
	model.name = "Model"
	root.add_child(model)
	model.owner = root
	for part_name in ["CalderaForgeCitadel", "GateSocket_1", "GateSocket_2", "GateSocket_3", "LavaGlow"]:
		_add_part(model, parts, part_name, root)
	# Cánh cửa: gốc glb nằm ở bản lề → StaticBody3D bản lề đặt theo xform glb (xoay quanh Y), mesh + hộp va chạm bên trong.
	# Cánh trái kéo từ bản lề vào giữa theo +x glb, cánh phải theo -x.
	for door in ["DoorLeft", "DoorRight"]:
		var hinge := StaticBody3D.new()
		hinge.name = door
		hinge.transform = parts[door]["xform"]
		hinge.add_to_group("xray_ignore", true)
		model.add_child(hinge)
		hinge.owner = root
		_add_mesh(hinge, "Mesh", parts[door]["mesh"], root)
		var dx := 1.0 if door == "DoorLeft" else -1.0
		# Hộp cánh lấn qua tim cổng 2 cm (2 cánh chồng 4 cm): không còn khe giữa 2 cánh khi đóng.
		_add_box_col(hinge, "CollisionShape3D", Vector3(dx * 1.74, 2.95, 0.0), Vector3(3.52, 5.9, 0.4), root)

	var box := func(n: String, c: Vector3, size: Vector3) -> void: _add_box_col(root, n, at.call(c), size, root)
	# Thân lò chừa lòng cổng (x ±3,8, sâu 5 m) và sảnh lò (x ±6,6, z -8,8..1,9)
	box.call("HullBackCol", Vector3(0.0, 22.0, -9.5), Vector3(33.0, 44.0, 1.4))
	box.call("HullOverHallCol", Vector3(0.0, 28.5, -3.45), Vector3(13.2, 31.0, 10.7))
	box.call("HullOverDoorCol", Vector3(0.0, 27.3, 5.2), Vector3(7.6, 33.4, 6.6))
	box.call("PlinthLowCol", Vector3(0.0, 0.6, -0.8), Vector3(34.0, 1.2, 20.0))
	box.call("PlinthHighCol", Vector3(0.0, 1.8, -1.4), Vector3(31.6, 1.2, 17.6))
	box.call("LandingCol", Vector3(0.0, 1.2, 8.9), Vector3(10.4, 2.4, 4.2))
	box.call("HallDaisCol", Vector3(0.0, 2.8, -7.0), Vector3(8.6, 0.8, 3.6))
	box.call("HallAnvilCol", Vector3(0.0, 4.0, -6.7), Vector3(2.5, 1.7, 1.3))
	# Bậc thang: dốc phẳng 31° qua mũi bậc, đi lên mượt
	var ramp := CollisionShape3D.new()
	ramp.name = "StairRampCol"
	var wedge := ConvexPolygonShape3D.new()
	var pts := PackedVector3Array()
	for x in [-5.2, 5.2]:
		for q: Vector2 in [Vector2(0.0, 15.5), Vector2(0.0, 11.0), Vector2(2.4, 11.5), Vector2(2.4, 11.0)]:
			pts.append(at.call(Vector3(x, q.x, q.y)))
	wedge.points = pts
	ramp.shape = wedge
	root.add_child(ramp)
	ramp.owner = root
	for sx in [-1.0, 1.0]:
		var tag := "W" if sx < 0.0 else "E"
		box.call("HullSideCol" + tag, Vector3(sx * 11.55, 22.0, -3.45), Vector3(9.9, 44.0, 10.7))
		box.call("HullFrontCol" + tag, Vector3(sx * 10.15, 22.0, 5.2), Vector3(12.7, 44.0, 6.6))
		box.call("HallPillarsCol" + tag, Vector3(sx * 5.4, 6.4, -3.6), Vector3(2.4, 8.0, 9.0))
		box.call("ParapetHighCol" + tag, Vector3(sx * 5.8, 1.78, 9.9), Vector3(1.3, 3.55, 4.6))
		box.call("ParapetLowCol" + tag, Vector3(sx * 5.8, 1.06, 13.7), Vector3(1.3, 2.12, 3.3))
		_add_cyl_col(root, "BrazierCol" + tag, at.call(Vector3(sx * 5.8, 3.2, 14.5)), 0.6, 2.2, root)
		_add_cyl_col(root, "CauldronCol" + tag, at.call(Vector3(sx * 10.4, 1.35, 11.9)), 2.3, 2.7, root)
		box.call("GateJambCol" + tag, Vector3(sx * 4.15, 5.7, 7.1), Vector3(1.3, 6.6, 1.8))
	box.call("GateArchCol", Vector3(0.0, 10.4, 6.8), Vector3(9.4, 3.6, 1.2))
	box.call("WestWingOuterPierCol", Vector3(-30.2, 8.0, 0.0), Vector3(4.8, 36.0, 15.0))
	box.call("WestWingBridgeCol", Vector3(-23.0, 20.0, 0.0), Vector3(15.0, 12.0, 14.0))
	box.call("EastWingCol", Vector3(23.0, 10.0, 3.5), Vector3(15.0, 38.0, 23.0))

	# [tên, vị trí, tầm, độ sáng]: lửa trước mặt tiền, lửa đỉnh lò, lửa trong sảnh sau cửa
	for l: Array in [["ForgeGlowLight", Vector3(0.0, 9.5, 11.5), 34.0, 3.0], ["ForgeCrownLight", Vector3(0.0, 38.0, 8.5), 36.0, 2.6],
			["HallLight", Vector3(0.0, 6.4, -4.0), 11.0, 2.4]]:
		var light := OmniLight3D.new()
		light.name = l[0]
		light.position = at.call(l[1])
		light.omni_range = l[2]
		light.light_color = Color(1.0, 0.50, 0.14)
		light.light_energy = l[3]
		root.add_child(light)
		light.owner = root

	# Lối sang màn boss: vùng vô hình trong sảnh, cách mặt cửa ~4 m (cùng cơ chế cổng boss Sa mạc, một chiều)
	var goal := Area3D.new()
	goal.name = "Goal"
	goal.set_script(load("res://components/pyramid_boss_portal.gd"))   # nạp lúc chạy: script này cần autoload
	goal.set("start_active", false)
	goal.set("target_scene_path", "res://levels/mountain/mountain_boss.tscn")
	goal.set("target_portal", "SpawnPoint")
	goal.set("transition_message", "Tiến vào Đại Lò Rèn...")
	goal.set("one_way", true)
	goal.collision_layer = 0
	goal.collision_mask = 3
	goal.transform = S_FORGE_GATE.GATE * Transform3D(Basis.IDENTITY, Vector3(0.0, 3.0, -5.0))
	root.add_child(goal)
	goal.owner = root
	_add_box_col(goal, "CollisionShape3D", Vector3.ZERO, Vector3(6.0, 6.0, 2.0), root)
	var area := Area3D.new()
	area.name = "LockedArea"
	area.collision_layer = 0
	area.collision_mask = 3
	area.transform = S_FORGE_GATE.GATE * Transform3D(Basis.IDENTITY, Vector3(0.0, 2.0, 3.0))
	root.add_child(area)
	area.owner = root
	_add_box_col(area, "CollisionShape3D", Vector3.ZERO, Vector3(9.0, 4.0, 4.0), root)
	_save_scene(root, "caldera_forge_citadel")


func _bake_mountain_crystal_cluster() -> void:
	var m := _load_glb_meshes("mountain_crystal_cluster")
	var root := StaticBody3D.new()
	root.name = "MountainCrystalCluster"
	_add_mesh(root, "Mesh", m.values()[0], root)
	_add_cyl_col(root, "Col", Vector3(0.0, 0.95, 0.0), 0.85, 1.9, root)
	var light := OmniLight3D.new()
	light.name = "CrystalGlowLight"
	light.position = Vector3(0.0, 1.4, 0.0)
	light.omni_range = 5.5
	light.light_color = Color(0.56, 0.68, 1.0)
	light.light_energy = 0.85
	root.add_child(light)
	light.owner = root
	_save_scene(root, "mountain_crystal_cluster")


func _bake_mountain_mining_scaffold() -> void:
	var m := _load_glb_meshes("mountain_mining_scaffold")
	var root := StaticBody3D.new()
	root.name = "MountainMiningScaffold"
	_add_mesh(root, "Mesh", m.values()[0], root)
	_add_box_col(root, "Col", Vector3(0.0, 1.4, 0.0), Vector3(4.8, 2.8, 2.8), root)
	_save_scene(root, "mountain_mining_scaffold")


func _bake_mountain_slate_boulder() -> void:
	var m := _load_glb_meshes("mountain_slate_boulder")
	var root := StaticBody3D.new()
	root.name = "MountainSlateBoulder"
	_add_mesh(root, "Mesh", m.values()[0], root)
	_add_cyl_col(root, "Col", Vector3(0.0, 0.9, 0.0), 1.15, 1.8, root)
	_save_scene(root, "mountain_slate_boulder")


func _bake_mountain_resonance_stake() -> void:
	var parts := _load_glb_parts("mountain_resonance_stake")
	var root := StaticBody3D.new()
	root.name = "MountainResonanceStake"
	root.set_script(S_RESONANCE_STAKE)
	# Script tìm StakeShaft / RuneRing / OmniLight3D trực tiếp dưới root → không bọc Model;
	# xoay PI quanh Y ngay trong transform từng phần để mặt rune hướng +Z (Nam)
	var flip := Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
	for part_name in ["BasePlinth", "StakeShaft", "RuneRing"]:
		var mi := _add_part(root, parts, part_name, root)
		mi.transform = flip * mi.transform
	_add_cyl_col(root, "Col", Vector3(0.0, 0.98, 0.0), 0.6, 1.95, root)
	var light := OmniLight3D.new()
	light.name = "OmniLight3D"
	light.position = Vector3(0.0, 1.4, 0.0)
	light.omni_range = 5.5
	light.light_color = Color(1.0, 0.62, 0.16)
	light.light_energy = 0.45
	root.add_child(light)
	light.owner = root
	_save_scene(root, "mountain_resonance_stake")

func _bake_mountain_hollow_vines() -> void:
	var parts := _load_glb_parts("mountain_hollow_vines")
	var root := StaticBody3D.new()
	root.name = "MountainHollowVines"
	root.set_script(S_HOLLOW_VINES)
	var model := _add_model_root(root)
	for part_name in ["Crown", "Curtain", "Blooms"]:
		_add_part(model, parts, part_name, root)
	_add_box_col(root, "Col", Vector3(0.0, 1.9, 0.15), Vector3(3.2, 3.8, 0.5), root)
	_save_scene(root, "mountain_hollow_vines")


func _bake_mountain_ash_heap() -> void:
	var parts := _load_glb_parts("mountain_ash_heap")
	var root := StaticBody3D.new()
	root.name = "MountainAshHeap"
	root.set_script(S_ASH_HEAP)
	var model := _add_model_root(root)
	for part_name in ["Mound", "Charcoal", "Embers", "Rocks"]:
		_add_part(model, parts, part_name, root)
	# Rocks là đá thấp, đi qua được → không có va chạm riêng
	_add_cyl_col(root, "Col", Vector3(0.0, 1.3, 0.0), 1.9, 2.6, root)
	_save_scene(root, "mountain_ash_heap")


func _bake_mountain_chain_bell() -> void:
	var parts := _load_glb_parts("mountain_chain_bell")
	var root := StaticBody3D.new()
	root.name = "MountainChainBell"
	root.set_script(S_CHAIN_BELL)
	var model := _add_model_root(root)
	# Pulley / Pulley2 có gốc ngay tâm trục (quay quanh Z cục bộ) → thêm thẳng.
	# Target có gốc ở (0,0,0) → bọc trong TargetPivot đặt ở chân bia để ngả quanh mép dưới.
	for part_name in ["Gantry", "Pulley", "Pulley2", "Bell", "BellChain", "WeightChain", "Counterweight", "ChainLock"]:
		_add_part(model, parts, part_name, root)
	var pivot := Node3D.new()
	pivot.name = "TargetPivot"
	pivot.position = Vector3(2.0, 2.85, 0.0)
	model.add_child(pivot)
	pivot.owner = root
	var target := MeshInstance3D.new()
	target.name = "Target"
	target.mesh = parts["Target"]["mesh"]
	target.transform = Transform3D(parts["Target"]["xform"].basis, parts["Target"]["xform"].origin - pivot.position)
	pivot.add_child(target)
	target.owner = root
	_add_box_col(root, "PostColL", Vector3(2.0, 2.5, 0.0), Vector3(0.95, 5.0, 0.95), root)
	_add_box_col(root, "PostColR", Vector3(-2.0, 2.5, 0.0), Vector3(0.95, 5.0, 0.95), root)
	_add_cyl_col(root, "BellCol", Vector3(0.0, 1.22, 0.0), 1.05, 2.45, root)
	# Hộp trúng đạn đặt dưới bia theo phương đứng, ở mặt trước trụ mang bia (sau PI: x = -2.0)
	var tb := StaticBody3D.new()
	tb.name = "TargetBody"
	tb.set_script(S_HIT_PART)
	tb.set("part_id", &"target")
	tb.position = Vector3(-2.0, 1.0, 0.55)
	root.add_child(tb)
	tb.owner = root
	_add_box_col(tb, "Col", Vector3(0.0, 1.0, 0.0), Vector3(0.9, 4.2, 0.9), root)
	_save_scene(root, "mountain_chain_bell")


func _bake_mountain_cave_arch() -> void:
	var m := _load_glb_meshes("mountain_cave_arch")
	var root := StaticBody3D.new()
	root.name = "MountainCaveArch"
	_add_mesh(root, "ArchMasonry", m["ArchMasonry"], root)
	_add_mesh(root, "RockShoulder", m["RockShoulder"], root)
	_add_mesh(root, "TorchSconces", m["TorchSconces"], root)
	# Va chạm chỉ bọc 2 trụ & xà ngang đỉnh, chừa lòng cửa đi bộ rộng 4.7m x 4.7m hoàn toàn thông thoáng
	_add_box_col(root, "PillarLCol", Vector3(-3.30, 3.0, 0.0), Vector3(1.9, 6.0, 3.2), root)
	_add_box_col(root, "PillarRCol", Vector3(3.30, 3.0, 0.0), Vector3(1.9, 6.0, 3.2), root)
	_add_box_col(root, "LintelCol", Vector3(0.0, 5.45, 0.0), Vector3(8.2, 1.5, 2.8), root)
	for side_idx in [-1, 1]:
		var tl := OmniLight3D.new()
		tl.name = "TorchLight_%s" % ("L" if side_idx < 0 else "R")
		tl.position = Vector3(float(side_idx) * 2.55, 2.95, -1.55)
		tl.omni_range = 7.5
		tl.light_color = Color(1.0, 0.62, 0.22)
		tl.light_energy = 1.25
		root.add_child(tl)
		tl.owner = root
	_save_scene(root, "mountain_cave_arch")


func _bake_cave_mine_timber_frame() -> void:
	var m := _load_glb_meshes("cave_mine_timber_frame")
	var root := StaticBody3D.new()
	root.name = "CaveMineTimberFrame"
	_add_mesh(root, "TimberArch", m["TimberArch"], root)
	_add_mesh(root, "Lanterns", m["Lanterns"], root)
	_add_box_col(root, "PostLCol", Vector3(-2.45, 2.1, 0.0), Vector3(0.85, 4.2, 1.0), root)
	_add_box_col(root, "PostRCol", Vector3(2.45, 2.1, 0.0), Vector3(0.85, 4.2, 1.0), root)
	_add_box_col(root, "LintelCol", Vector3(0.0, 4.35, 0.0), Vector3(5.6, 0.75, 1.1), root)
	for side_idx in [-1, 1]:
		var tl := OmniLight3D.new()
		tl.name = "LanternLight_%s" % ("L" if side_idx < 0 else "R")
		tl.position = Vector3(float(side_idx) * 1.85, 3.05, 0.0)
		tl.omni_range = 9.0
		tl.light_color = Color(1.0, 0.66, 0.26)
		tl.light_energy = 1.35
		root.add_child(tl)
		tl.owner = root
	_save_scene(root, "cave_mine_timber_frame")


func _bake_cave_wooden_walkway() -> void:
	var m := _load_glb_meshes("cave_wooden_walkway")
	var root := StaticBody3D.new()
	root.name = "CaveWoodenWalkway"
	_add_mesh(root, "WalkwayMesh", m["WalkwayMesh"], root)
	_add_box_col(root, "DeckCol", Vector3(0.0, 0.05, 0.0), Vector3(3.1, 0.14, 6.0), root)
	_add_box_col(root, "RailLCol", Vector3(-1.58, 0.55, 0.0), Vector3(0.16, 0.7, 6.0), root)
	_add_box_col(root, "RailRCol", Vector3(1.58, 0.55, 0.0), Vector3(0.16, 0.7, 6.0), root)
	_save_scene(root, "cave_wooden_walkway")


func _bake_cave_minecart_set() -> void:
	var m := _load_glb_meshes("cave_minecart_set")
	var root := StaticBody3D.new()
	root.name = "CaveMinecartSet"
	_add_mesh(root, "RailTrack", m["RailTrack"], root)
	_add_mesh(root, "MinecartBody", m["MinecartBody"], root)
	_add_box_col(root, "CartCol", Vector3(0.0, 0.65, 0.0), Vector3(1.6, 1.25, 2.0), root)
	var light := OmniLight3D.new()
	light.name = "OreGlowLight"
	light.position = Vector3(0.0, 1.35, 0.0)
	light.omni_range = 6.5
	light.light_color = Color(0.45, 0.88, 1.0)
	light.light_energy = 0.85
	root.add_child(light)
	light.owner = root
	_save_scene(root, "cave_minecart_set")


func _bake_cave_rune_brazier_pillar() -> void:
	var m := _load_glb_meshes("cave_rune_brazier_pillar")
	var root := StaticBody3D.new()
	root.name = "CaveRuneBrazierPillar"
	_add_mesh(root, "BrazierPillar", m["BrazierPillar"], root)
	_add_cyl_col(root, "Col", Vector3(0.0, 1.9, 0.0), 0.62, 3.8, root)
	var light := OmniLight3D.new()
	light.name = "BrazierLight"
	light.position = Vector3(0.0, 3.95, 0.0)
	light.omni_range = 11.0
	light.light_color = Color(1.0, 0.62, 0.22)
	light.light_energy = 1.6
	root.add_child(light)
	light.owner = root
	_save_scene(root, "cave_rune_brazier_pillar")


## Ngọn lửa StylizedFire (gốc = mặt than). `glow`: bán kính ánh lửa hắt – thay đèn thật (giới hạn 8 đèn / mesh).
func _add_fire(root: Node3D, node_name: String, pos: Vector3, radius: float, height: float, glow: float, tongues := 7, embers := 10) -> void:
	var f := StylizedFire.new()
	f.name = node_name
	f.position = pos
	f.radius = radius
	f.height = height
	f.glow_radius = glow
	f.tongues = tongues
	f.embers = embers
	root.add_child(f)
	f.owner = root


## Chậu lửa trang trí của map Núi (thay desert_brazier – chậu đó đậy nắp, lửa tắt sẵn để bật theo câu đố).
func _bake_mountain_fire_brazier() -> void:
	var m := _load_glb_meshes("mountain_fire_brazier")
	var root := StaticBody3D.new()
	root.name = "MountainFireBrazier"
	_add_mesh(root, "FireBrazier", m["FireBrazier"], root)
	_add_fire(root, "Fire", Vector3(0.0, 1.5, 0.0), 0.5, 1.35, 4.6)
	_add_cyl_col(root, "Col", Vector3(0.0, 0.8, 0.0), 0.78, 1.6, root)
	_save_scene(root, "mountain_fire_brazier")


## 4 mẫu đuốc map Núi (một .glb, mỗi mẫu một scene). Bảng: mesh, va chạm [bán kính, cao], các ngọn lửa [vị trí, bán kính, cao], ánh lửa.
func _bake_mountain_torches() -> void:
	var m := _load_glb_meshes("mountain_torches")
	var specs := {
		"post": ["TorchPost", [0.32, 2.3], [[Vector3(0.0, 2.24, 0.0), 0.22, 0.85]], 5.4],
		"tripod": ["TorchTripod", [0.42, 1.7], [[Vector3(0.0, 1.68, 0.0), 0.30, 0.9]], 5.4],
		"pillar": ["TorchPillar", [0.55, 2.7], [[Vector3(0.86, 2.26, 0.0), 0.17, 0.7], [Vector3(-0.86, 2.26, 0.0), 0.17, 0.7]], 6.0],
		"stake": ["TorchStake", [0.18, 1.25], [[Vector3(0.12, 1.22, 0.0), 0.14, 0.6]], 4.4],
	}
	for key: String in specs:
		var sp: Array = specs[key]
		var root := StaticBody3D.new()
		root.name = "Mountain" + String(sp[0])
		_add_mesh(root, String(sp[0]), m[sp[0]], root)
		var fires: Array = sp[2]
		for i in fires.size():
			# Nhiều ngọn lửa → chỉ ngọn đầu có ánh lửa, tâm dời về giữa
			_add_fire(root, "Fire%d" % i, fires[i][0], fires[i][1], fires[i][2], float(sp[3]) if i == 0 else 0.0, 5, 5)
			if i == 0 and fires.size() > 1:
				(root.get_node("Fire0") as StylizedFire).glow_offset = Vector3(-(fires[0][0] as Vector3).x, 0.0, 0.5)
		_add_cyl_col(root, "Col", Vector3(0.0, sp[1][1] * 0.5, 0.0), sp[1][0], sp[1][1], root)
		_save_scene(root, "mountain_torch_" + key)


func _bake_cave_stone_dais() -> void:
	var m := _load_glb_meshes("cave_stone_dais")
	var root := StaticBody3D.new()
	root.name = "CaveStoneDais"
	_add_mesh(root, "StoneDais", m["StoneDais"], root)
	_add_cyl_col(root, "DaisCol", Vector3(0.0, 0.05, 0.0), 3.55, 0.10, root)
	_save_scene(root, "cave_stone_dais")


func _bake_mountain_minecart_puzzle() -> void:
	var m := _load_glb_meshes("mountain_minecart_puzzle")
	var root := Node3D.new()
	root.name = "MountainMinecartPuzzle"
	root.set_script(S_MINECART_PUZZLE)

	_add_mesh(root, "RailTrack", m["RailTrack"], root)

	var cart_pivot := Node3D.new()
	cart_pivot.name = "CartPivot"
	root.add_child(cart_pivot)
	cart_pivot.owner = root

	var cart_body := StaticBody3D.new()
	cart_body.name = "CartHitBody"
	cart_body.set_script(S_HIT_PART)
	cart_body.set("part_id", &"cart")
	cart_pivot.add_child(cart_body)
	cart_body.owner = root
	_add_mesh(cart_body, "CartMesh", m["CartBody"], root, Vector3(0.0, 0.0, -3.5))
	_add_box_col(cart_body, "CartCol", Vector3(0.0, 0.68, 0.0), Vector3(1.65, 1.32, 2.35), root)

	var end_dock := StaticBody3D.new()
	end_dock.name = "EndDock"
	end_dock.position = Vector3(0.0, 0.0, -8.85)
	root.add_child(end_dock)
	end_dock.owner = root
	_add_mesh(end_dock, "DockMesh", m["EndDock"], root, Vector3(0.0, 0.0, 4.2))
	_add_box_col(end_dock, "DockCol", Vector3(0.0, 0.68, 0.0), Vector3(2.20, 1.36, 1.36), root)
	var dlight := OmniLight3D.new()
	dlight.name = "DockLight"
	dlight.position = Vector3(0.0, 1.65, 0.0)
	dlight.omni_range = 7.0
	dlight.light_color = Color(1.0, 0.56, 0.16)
	dlight.light_energy = 0.75
	end_dock.add_child(dlight)
	dlight.owner = root

	_save_scene(root, "mountain_minecart_puzzle")


func _bake_mountain_forge_lift() -> void:
	var m := _load_glb_meshes("mountain_forge_lift")
	var root := Node3D.new()
	root.name = "MountainForgeLift"
	root.set_script(S_FORGE_LIFT)

	var base := StaticBody3D.new()
	base.name = "BaseFrame"
	root.add_child(base)
	base.owner = root
	_add_mesh(base, "Mesh", m["BaseFrame"], root)
	_add_box_col(base, "ColPillarL", Vector3(-1.65, 1.62, -1.94), Vector3(0.66, 3.24, 0.36), root)
	_add_box_col(base, "ColPillarR", Vector3(1.65, 1.62, -1.94), Vector3(0.66, 3.24, 0.36), root)

	var plat := AnimatableBody3D.new()
	plat.name = "PlatformBody"
	plat.sync_to_physics = true
	root.add_child(plat)
	plat.owner = root
	_add_mesh(plat, "Mesh", m["PlatformDeck"], root)
	_add_box_col(plat, "DeckCol", Vector3(0.0, 0.21, -0.08), Vector3(3.34, 0.42, 3.50), root)

	var gear_l := Node3D.new()
	gear_l.name = "GearPivotL"
	gear_l.position = Vector3(-1.65, 1.45, -1.42)
	root.add_child(gear_l)
	gear_l.owner = root
	_add_mesh(gear_l, "Mesh", m["GearLeft"], root, Vector3(1.65, -1.45, 1.42))

	var gear_r := Node3D.new()
	gear_r.name = "GearPivotR"
	gear_r.position = Vector3(1.65, 1.45, -1.42)
	root.add_child(gear_r)
	gear_r.owner = root
	_add_mesh(gear_r, "Mesh", m["GearRight"], root, Vector3(-1.65, -1.45, 1.42))

	var light := OmniLight3D.new()
	light.name = "StatusLight"
	light.position = Vector3(0.0, 2.65, -1.65)
	light.omni_range = 8.5
	light.light_color = Color(1.0, 0.45, 0.14)
	light.light_energy = 0.85
	root.add_child(light)
	light.owner = root

	_save_scene(root, "mountain_forge_lift")
