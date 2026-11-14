extends SceneTree

const V3_KIT_DIR := "res://assets/models/desert/v3_kit"
const OBJECTS_DIR := "res://entities/objects/desert"

const EXPECTED_MODELS: Array[String] = [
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
]

const EXPECTED_SCENES: Array[String] = [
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

	if success:
		print("ALL DESERT V3 FLORA AND ROCK MODELS PASSED")
		quit(0)
	else:
		printerr("DESERT V3 MODELS TEST FAILED")
		quit(1)


func _test_glb_models() -> bool:
	print("\n[1/3] Testing 12 Blender low-poly .glb models...")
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

		print("  [OK] %-20s meshes=%d aabb_size=%s" % [model_name, meshes.size(), combined_aabb.size])
		inst.free()

	return true


func _test_entity_scenes() -> bool:
	print("\n[2/3] Testing 17 Desert entity .tscn scenes...")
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

		print("  [OK] %-30s type=%s meshes=%d" % [scene_name, inst.get_class(), meshes.size()])
		inst.free()

	return true


func _test_asset_builder_preservation() -> bool:
	print("\n[3/3] Testing DesertAssetBuilder.GLB_PRESERVED_SCENES protection...")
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


func _gather_nodes_of_type(root: Node, type_name: String, out_list: Array) -> void:
	if root.is_class(type_name):
		out_list.append(root)
	for child in root.get_children():
		_gather_nodes_of_type(child, type_name, out_list)
