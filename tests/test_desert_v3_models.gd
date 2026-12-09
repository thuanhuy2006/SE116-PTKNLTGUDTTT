extends SceneTree

const V3_KIT_DIR := "res://assets/models/desert/v3_kit"
const OBJECTS_DIR := "res://entities/objects/desert"

const EXPECTED_MODELS: Array[String] = [
	# Flora & Geology Kit (Task 2)
	"palm_curved.glb",
	"palm_twin.glb",
	"cactus_saguaro.glb",
	"cactus_cluster.glb",
	"cactus_prickly.glb",
	"agave.glb",
	"dead_tree.glb",
	"desert_shrub.glb",
	"sandstone_boulder.glb",
	"sandstone_pillar.glb",
	"sandstone_arch.glb",
	"ruin_pillar.glb",
	# Architecture Kit (Task 3)
	"adobe_house_1f.glb",
	"adobe_house_2f.glb",
	"adobe_bazaar_shop.glb",
	"adobe_gate_tower.glb",
	"desert_dry_well.glb",
	"ancient_watchtower.glb",
	"sandstone_temple.glb",
	"purple_ancient_gate.glb",
	"pyramid_stepped_shell.glb",
	# Arena Wall Kit
	"arena_wall_curved.glb",
	"arena_wall_curved_half.glb",
	"arena_wall_curved_shoulder.glb",
	"arena_wall_straight_ew.glb",
	"arena_wall_straight_ns.glb",
	"arena_wall_broken_corner.glb",
	"arena_wall_gate_pillar.glb",
	"arena_weapon_rack.glb",
	"arena_dry_bones.glb",
	"arena_horned_skull.glb",
	"arena_crossed_spears.glb",
	# Wayfinding Kit
	"desert_signpost.glb",
	"desert_waymarker_banner.glb",
	# Concept C Sanctuary Kit ("Thánh Đài Cổ Vật")
	"desert_anubis_statue.glb",
	"desert_hieroglyph_stele.glb",
	"desert_ruin_relief.glb",
	# Submerged Monolith Bridge Kit (SongBac_Crossroads)
	"monolith_bridge_abutment.glb",
	"monolith_bridge_slab.glb",
	"monolith_rune_conduit.glb",
]

const EXPECTED_SCENES: Array[String] = [
	# Flora & Geology Scenes (Task 2)
	"palm_tree_3d.tscn",
	"palm_twin_3d.tscn",
	"cactus_saguaro.tscn",
	"cactus_cluster.tscn",
	"cactus_prickly.tscn",
	"agave_plant.tscn",
	"dead_tree.tscn",
	"desert_grass.tscn",
	"desert_shrub.tscn",
	"sandstone_boulder.tscn",
	"sandstone_pillar.tscn",
	"ruin_pillar.tscn",
	"sandstone_arch.tscn",
	"desert_tree.tscn",
	"torn_tent_large.tscn",
	"torn_tent_small.tscn",
	"desert_extinguished_campfire.tscn",
	# Architecture Scenes (Task 3)
	"desert_house_1f.tscn",
	"desert_house_2f.tscn",
	"desert_bazaar_shop.tscn",
	"desert_gate_tower.tscn",
	"desert_dry_well.tscn",
	"ancient_watchtower.tscn",
	"sandstone_temple.tscn",
	"purple_ancient_gate.tscn",
	"pyramid_stepped_shell.tscn",
	"desert_modular_house.tscn",
	"ruined_house_a.tscn",
	"ruined_house_b.tscn",
	# Arena Wall Kit
	"arena_wall_curved.tscn",
	"arena_wall_curved_half.tscn",
	"arena_wall_curved_shoulder.tscn",
	"arena_wall_straight_ew.tscn",
	"arena_wall_straight_ns.tscn",
	"arena_wall_broken_corner.tscn",
	"arena_wall_gate_pillar.tscn",
	"arena_weapon_rack.tscn",
	"arena_dry_bones.tscn",
	"arena_horned_skull.tscn",
	"arena_crossed_spears.tscn",
	# Oasis Lake Kit
	"oasis_reed_clump.tscn",
	"oasis_water_lily_patch.tscn",
	"oasis_date_palm_cluster.tscn",
	"oasis_shore_rocks.tscn",
	"oasis_floating_crates.tscn",
	"oasis_floating_plank.tscn",
	# Wayfinding Kit
	"desert_signpost.tscn",
	"desert_waymarker_banner.tscn",
	# Concept C Sanctuary Kit ("Thánh Đài Cổ Vật")
	"desert_anubis_statue.tscn",
	"desert_hieroglyph_stele.tscn",
	"desert_ruin_relief.tscn",
	# Submerged Monolith Bridge Kit (SongBac_Crossroads)
	"monolith_bridge_abutment.tscn",
	"monolith_bridge_slab.tscn",
	"monolith_rune_conduit.tscn",
]


func _init() -> void:
	print("--- Starting Desert V3 Kit & Entities Test ---")
	var success := true

	if not _test_glb_models():
		success = false

	if not _test_entity_scenes():
		success = false

	if not _test_asset_builder_preservation():
		success = false

	if not _test_legacy_mesh_independence():
		success = false

	if success:
		print("ALL DESERT V3 FLORA, ROCKS AND ARCHITECTURE MODELS PASSED")
		quit(0)
	else:
		printerr("DESERT V3 MODELS TEST FAILED")
		quit(1)


func _test_glb_models() -> bool:
	print("\n[1/4] Testing 21 Blender low-poly .glb models...")
	for model_name in EXPECTED_MODELS:
		var path := V3_KIT_DIR + "/" + model_name
		if not ResourceLoader.exists(path):
			printerr("ERROR: File does not exist: ", path)
			return false

		var scene: PackedScene = load(path)
		if scene == null:
			printerr("ERROR: Failed to load scene: ", path)
			return false

		var inst: Node = scene.instantiate()
		if inst == null:
			printerr("ERROR: Failed to instantiate model: ", path)
			return false

		var meshes: Array[MeshInstance3D] = []
		_gather_nodes_of_type(inst, "MeshInstance3D", meshes)
		if meshes.is_empty():
			printerr("ERROR: Model has no MeshInstance3D: ", path)
			inst.free()
			return false

		var combined_aabb := AABB()
		var first := true
		for mi in meshes:
			if mi.mesh == null:
				printerr("ERROR: MeshInstance3D has null mesh in: ", path)
				inst.free()
				return false
			var aabb: AABB = mi.get_aabb()
			if first:
				combined_aabb = aabb
				first = false
			else:
				combined_aabb = combined_aabb.merge(aabb)

		if combined_aabb.size.x <= 0.2 or combined_aabb.size.y <= 0.2 or combined_aabb.size.z <= 0.2:
			printerr("ERROR: Degenerate AABB size %s for model: %s" % [combined_aabb.size, path])
			inst.free()
			return false

		if model_name == "sandstone_arch.glb":
			if combined_aabb.size.x < 6.5:
				printerr("ERROR: sandstone_arch span X %.2f < 6.5m" % combined_aabb.size.x)
				inst.free()
				return false
			if combined_aabb.size.y < 4.0:
				printerr("ERROR: sandstone_arch height Y %.2f < 4.0m" % combined_aabb.size.y)
				inst.free()
				return false
			print("  -> sandstone_arch confirmed: span X = %.2fm, height Y = %.2fm" % [combined_aabb.size.x, combined_aabb.size.y])

		if model_name == "pyramid_stepped_shell.glb":
			if combined_aabb.size.x < 22.0 or combined_aabb.size.z < 22.0:
				printerr("ERROR: pyramid_stepped_shell footprint XZ (%.2f, %.2f) < 22m" % [combined_aabb.size.x, combined_aabb.size.z])
				inst.free()
				return false
			if combined_aabb.size.y < 7.5:
				printerr("ERROR: pyramid_stepped_shell height Y %.2f < 7.5m" % combined_aabb.size.y)
				inst.free()
				return false
			print("  -> pyramid_stepped_shell confirmed: footprint XZ = (%.2fm, %.2fm), height Y = %.2fm" % [
				combined_aabb.size.x, combined_aabb.size.z, combined_aabb.size.y
			])

		if model_name == "adobe_gate_tower.glb":
			if combined_aabb.size.x < 6.5 or combined_aabb.size.y < 5.0:
				printerr("ERROR: adobe_gate_tower dimensions (%.2f, %.2f) below monumental threshold" % [combined_aabb.size.x, combined_aabb.size.y])
				inst.free()
				return false
			print("  -> adobe_gate_tower confirmed: outer X = %.2fm, height Y = %.2fm" % [combined_aabb.size.x, combined_aabb.size.y])

		if model_name == "purple_ancient_gate.glb":
			if combined_aabb.size.x < 6.0 or combined_aabb.size.y < 5.0:
				printerr("ERROR: purple_ancient_gate dimensions (%.2f, %.2f) below monumental threshold" % [combined_aabb.size.x, combined_aabb.size.y])
				inst.free()
				return false
			print("  -> purple_ancient_gate confirmed: outer X = %.2fm, height Y = %.2fm" % [combined_aabb.size.x, combined_aabb.size.y])

		if model_name == "desert_signpost.glb":
			if combined_aabb.size.y < 2.2 or combined_aabb.size.x < 1.1:
				printerr("ERROR: desert_signpost dimensions (X=%.2f, Y=%.2f) below threshold (X>=1.1, Y>=2.2)" % [combined_aabb.size.x, combined_aabb.size.y])
				inst.free()
				return false
			print("  -> desert_signpost confirmed: span X = %.2fm, height Y = %.2fm" % [combined_aabb.size.x, combined_aabb.size.y])

		if model_name == "desert_waymarker_banner.glb":
			if combined_aabb.size.y < 2.8:
				printerr("ERROR: desert_waymarker_banner height Y %.2f < 2.8m" % combined_aabb.size.y)
				inst.free()
				return false
			print("  -> desert_waymarker_banner confirmed: height Y = %.2fm" % combined_aabb.size.y)

		if model_name == "desert_anubis_statue.glb":
			if absf(combined_aabb.position.y) > 0.02:
				printerr("ERROR: desert_anubis_statue min_y %.3f != 0" % combined_aabb.position.y)
				inst.free()
				return false
			if combined_aabb.size.y < 2.8 or combined_aabb.size.y > 3.5:
				printerr("ERROR: desert_anubis_statue height Y %.2f outside [2.8, 3.5]m" % combined_aabb.size.y)
				inst.free()
				return false
			print("  -> desert_anubis_statue confirmed: size=%s min_y=%.3f" % [combined_aabb.size, combined_aabb.position.y])

		if model_name == "desert_hieroglyph_stele.glb":
			if absf(combined_aabb.position.y) > 0.02:
				printerr("ERROR: desert_hieroglyph_stele min_y %.3f != 0" % combined_aabb.position.y)
				inst.free()
				return false
			if combined_aabb.size.y < 2.6 or combined_aabb.size.y > 3.3:
				printerr("ERROR: desert_hieroglyph_stele height Y %.2f outside [2.6, 3.3]m" % combined_aabb.size.y)
				inst.free()
				return false
			print("  -> desert_hieroglyph_stele confirmed: size=%s min_y=%.3f" % [combined_aabb.size, combined_aabb.position.y])

		if model_name == "desert_ruin_relief.glb":
			if absf(combined_aabb.position.y) > 0.02:
				printerr("ERROR: desert_ruin_relief min_y %.3f != 0" % combined_aabb.position.y)
				inst.free()
				return false
			if combined_aabb.size.y < 1.1 or combined_aabb.size.y > 2.0 or combined_aabb.size.x < 1.9:
				printerr("ERROR: desert_ruin_relief size %s outside expected (X>=1.9, 1.1<=Y<=2.0)" % combined_aabb.size)
				inst.free()
				return false
			print("  -> desert_ruin_relief confirmed: size=%s min_y=%.3f" % [combined_aabb.size, combined_aabb.position.y])

		print("  [OK] %-25s meshes=%d aabb_size=%s" % [model_name, meshes.size(), combined_aabb.size])
		inst.free()

	return true


func _test_entity_scenes() -> bool:
	print("\n[2/4] Testing 29 Desert entity .tscn scenes...")
	for scene_name in EXPECTED_SCENES:
		var path := OBJECTS_DIR + "/" + scene_name
		if not ResourceLoader.exists(path):
			printerr("ERROR: Scene file does not exist: ", path)
			return false

		var scene: PackedScene = load(path)
		if scene == null:
			printerr("ERROR: Failed to load scene: ", path)
			return false

		var inst: Node = scene.instantiate()
		if inst == null:
			printerr("ERROR: Failed to instantiate scene: ", path)
			return false

		# Check visual meshes
		var meshes: Array[MeshInstance3D] = []
		_gather_nodes_of_type(inst, "MeshInstance3D", meshes)
		if meshes.is_empty():
			printerr("ERROR: Scene has no visual meshes: ", path)
			inst.free()
			return false

		# If StaticBody3D, verify enabled collision shape
		if inst is StaticBody3D:
			var col_shapes: Array[CollisionShape3D] = []
			_gather_nodes_of_type(inst, "CollisionShape3D", col_shapes)
			if col_shapes.is_empty():
				printerr("ERROR: StaticBody3D has no CollisionShape3D: ", path)
				inst.free()
				return false
			var has_enabled_shape := false
			for cs in col_shapes:
				if cs.shape != null and not cs.disabled:
					has_enabled_shape = true
					break
			if not has_enabled_shape:
				printerr("ERROR: StaticBody3D has no active CollisionShape: ", path)
				inst.free()
				return false

		# Special check for desert_tree.tscn
		if scene_name == "desert_tree.tscn":
			var palm := inst.get_node_or_null("Palm")
			var saguaro := inst.get_node_or_null("Saguaro")
			var dead := inst.get_node_or_null("DeadTree")
			var bush := inst.get_node_or_null("Bush")
			if palm == null or saguaro == null or dead == null or bush == null:
				printerr("ERROR: desert_tree.tscn missing variant nodes (Palm, Saguaro, DeadTree, Bush)")
				inst.free()
				return false

		# Special check for sandstone_arch.tscn
		if scene_name == "sandstone_arch.tscn":
			var col_shapes: Array[CollisionShape3D] = []
			_gather_nodes_of_type(inst, "CollisionShape3D", col_shapes)
			if col_shapes.size() < 3:
				printerr("ERROR: sandstone_arch.tscn requires at least 3 collision shapes for walk-through arch")
				inst.free()
				return false

		# Special check for desert_gate_tower.tscn
		if scene_name == "desert_gate_tower.tscn":
			var col_shapes: Array[CollisionShape3D] = []
			_gather_nodes_of_type(inst, "CollisionShape3D", col_shapes)
			if col_shapes.size() < 3:
				printerr("ERROR: desert_gate_tower.tscn requires 3 collision shapes (2 bastions + 1 lintel)")
				inst.free()
				return false

		# Special check for pyramid_stepped_shell.tscn
		if scene_name == "pyramid_stepped_shell.tscn":
			var col_shapes: Array[CollisionShape3D] = []
			_gather_nodes_of_type(inst, "CollisionShape3D", col_shapes)
			if col_shapes.size() < 3:
				printerr("ERROR: pyramid_stepped_shell.tscn requires at least 3 collision shapes for stepped tiers")
				inst.free()
				return false

		print("  [OK] %-30s type=%s meshes=%d" % [scene_name, inst.get_class(), meshes.size()])
		inst.free()

	return true


func _test_asset_builder_preservation() -> bool:
	print("\n[3/4] Testing DesertAssetBuilder.GLB_PRESERVED_SCENES protection...")
	var preserved_list = DesertAssetBuilder.GLB_PRESERVED_SCENES
	if preserved_list == null or preserved_list.is_empty():
		printerr("ERROR: DesertAssetBuilder.GLB_PRESERVED_SCENES is empty or null")
		return false

	for scene_name in EXPECTED_SCENES:
		var full_path := OBJECTS_DIR + "/" + scene_name
		var protected := preserved_list.has(scene_name) or preserved_list.has(full_path)
		if not protected:
			printerr("ERROR: Scene %s is NOT protected in DesertAssetBuilder.GLB_PRESERVED_SCENES" % scene_name)
			return false
		print("  [OK] Protected: %s" % scene_name)

	return true


func _test_legacy_mesh_independence() -> bool:
	print("\n[4/4] Testing modular house legacy mesh independence...")
	var scenes_to_check: Array[String] = [
		"desert_modular_house.tscn",
		"ruined_house_a.tscn",
		"ruined_house_b.tscn",
	]
	for scn: String in scenes_to_check:
		var path: String = OBJECTS_DIR + "/" + scn
		var file := FileAccess.open(path, FileAccess.READ)
		if file == null:
			printerr("ERROR: Cannot open scene file for inspection: ", path)
			return false
		var text := file.get_as_text()
		file.close()

		if text.contains("house_wall_base_mesh.tres"):
			printerr("ERROR: Scene %s still references legacy house_wall_base_mesh.tres" % scn)
			return false
		print("  [OK] %-25s free of legacy block mesh references" % scn)

	return true


func _gather_nodes_of_type(root: Node, type_name: String, out_list: Array) -> void:
	if root.is_class(type_name):
		out_list.append(root)
	for child in root.get_children():
		_gather_nodes_of_type(child, type_name, out_list)
