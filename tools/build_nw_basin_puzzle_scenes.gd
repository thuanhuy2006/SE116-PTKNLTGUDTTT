@tool
extends SceneTree

## Rebuilds & packs the bold @tool NW Basin modular aqueduct scenes (1.50m width, 5.72m High / 3.10m Low)
## under cache-safe aqueduct_mod_*.tscn filenames and keeps legacy filenames synced.

const OUT_DIR := "res://entities/objects/desert/"


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	_build_sluice_scene("aqueduct_mod_sluice.tscn")
	_build_sluice_scene("aqueduct_sluice_gate.tscn")
	_build_pillar_scene("aqueduct_mod_pillar.tscn")
	_build_pillar_scene("aqueduct_pillar_straight.tscn")
	_build_hub_scene("aqueduct_mod_hub.tscn", false)
	_build_hub_scene("aqueduct_rotatable_trough.tscn", false)
	_build_hub_scene("aqueduct_corner_fixed.tscn", true)
	_build_basin_scene("aqueduct_mod_basin.tscn")
	_build_basin_scene("aqueduct_catch_basin.tscn")
	print("[BuildNWBasinPuzzleScenes] All modular aqueduct scenes packed successfully.")
	quit(0)


func _pack_scene(root: Node, file_name: String) -> void:
	_set_owner_recursive(root, root)
	var ps := PackedScene.new()
	var err := ps.pack(root)
	if err != OK:
		push_error("Failed to pack %s (err=%d)" % [file_name, err])
		root.free()
		return
	var save_path := OUT_DIR + file_name
	var save_err := ResourceSaver.save(ps, save_path)
	if save_err != OK:
		push_error("Failed to save %s (err=%d)" % [save_path, save_err])
	else:
		print("[BuildNWBasinPuzzleScenes] Saved: %s" % save_path)
	root.free()


func _set_owner_recursive(node: Node, owner_root: Node) -> void:
	for ch in node.get_children():
		ch.owner = owner_root
		_set_owner_recursive(ch, owner_root)


func _build_sluice_scene(file_name: String) -> void:
	var root := AqueductSluiceGate.new()
	root.name = "AqueductSluiceGate"
	root.trough_height = 5.72
	root.trough_width = 1.50
	root.sluice_half_length = 1.50
	root.target_height = 1.65
	root.intake_funnel_enabled = true
	root.funnel_length = 3.50
	root.funnel_wide_width = 3.20
	_pack_scene(root, file_name)


func _build_pillar_scene(file_name: String) -> void:
	var root := AqueductStraightPillar.new()
	root.name = "AqueductPillarStraight"
	root.trough_height = 5.72
	root.trough_length = 4.20
	root.trough_width = 1.50
	root.end_mode = AqueductStraightPillar.EndMode.OPEN
	root.drop_to_height = 3.10
	root.open_arch_underneath = false
	root.lower_tier_enabled = false
	root.lower_tier_height = 3.10
	_pack_scene(root, file_name)


func _build_hub_scene(file_name: String, fixed: bool) -> void:
	var root := AqueductRotatableTrough.new()
	root.name = "AqueductCornerFixed" if fixed else "AqueductRotatableTrough"
	var spec := AqueductTierSpec.new()
	spec.resource_local_to_scene = true
	spec.resource_name = "AqTierV3_ModHubDefault"
	spec.set_scene_unique_id("aqv4_mod_hub_" + ("fixed" if fixed else "rot"))
	spec.height = 5.72
	spec.shape = AqueductTierSpec.Shape.ELBOW_L if fixed else AqueductTierSpec.Shape.STRAIGHT
	spec.base_rot_steps = 0
	spec.trough_width = 1.50
	spec.arm_length = 2.10
	root.tier_count = 1
	root.tiers = [spec]
	root.is_fixed = fixed
	root.column_radius = 0.72
	root.gear_height = 1.35
	root.current_face = 0
	root.target_face = 0
	_pack_scene(root, file_name)


func _build_basin_scene(file_name: String) -> void:
	var root := AqueductCatchBasin.new()
	root.name = "AqueductCatchBasin"
	root.basin_mode = AqueductCatchBasin.BasinMode.DROP_RECEIVER
	root.basin_height = 3.10
	root.pool_size = Vector2(3.00, 3.00)
	root.trough_width = 1.50
	root.exit_arm_length = 2.10
	_pack_scene(root, file_name)
