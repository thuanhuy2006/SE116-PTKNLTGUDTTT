extends SceneTree

const MAT_PATH := "res://assets/materials/desert_arena_wall_material.tres"
const ALBEDO_PATH := "res://assets/textures/desert/bricks_084_albedo.png"
const NORMAL_PATH := "res://assets/textures/desert/bricks_084_normal.png"
const ROUGH_PATH := "res://assets/textures/desert/bricks_084_roughness.png"
const GUN_BULLET_SCRIPT := preload("res://entities/player_3d/gun_bullet.gd")

const GLB_PATHS := [
	"res://assets/models/desert/v3_kit/arena_wall_curved.glb",
	"res://assets/models/desert/v3_kit/arena_wall_curved_half.glb",
	"res://assets/models/desert/v3_kit/arena_wall_curved_shoulder.glb",
	"res://assets/models/desert/v3_kit/arena_wall_straight_ew.glb",
	"res://assets/models/desert/v3_kit/arena_wall_straight_ns.glb",
	"res://assets/models/desert/v3_kit/arena_wall_broken_corner.glb",
	"res://assets/models/desert/v3_kit/arena_wall_gate_pillar.glb",
	"res://assets/models/desert/v3_kit/arena_weapon_rack.glb",
	"res://assets/models/desert/v3_kit/arena_dry_bones.glb",
	"res://assets/models/desert/v3_kit/arena_horned_skull.glb",
	"res://assets/models/desert/v3_kit/arena_crossed_spears.glb",
]

const TSCN_PATHS := [
	"res://entities/objects/desert/arena_wall_curved.tscn",
	"res://entities/objects/desert/arena_wall_curved_half.tscn",
	"res://entities/objects/desert/arena_wall_curved_shoulder.tscn",
	"res://entities/objects/desert/arena_wall_straight_ew.tscn",
	"res://entities/objects/desert/arena_wall_straight_ns.tscn",
	"res://entities/objects/desert/arena_wall_broken_corner.tscn",
	"res://entities/objects/desert/arena_wall_gate_pillar.tscn",
]

const PROP_TSCN_PATHS := [
	"res://entities/objects/desert/arena_weapon_rack.tscn",
	"res://entities/objects/desert/arena_dry_bones.tscn",
	"res://entities/objects/desert/arena_horned_skull.tscn",
	"res://entities/objects/desert/arena_crossed_spears.tscn",
]


func _init() -> void:
	call_deferred("_run_tests")


func _fail(msg: String) -> void:
	push_error("TEST FAILURE: %s" % msg)
	print("TEST FAILURE: %s" % msg)
	quit(1)


func _assert(cond: bool, msg: String) -> bool:
	if not cond:
		_fail(msg)
		return false
	return true


func _collect_meshes(node: Node, out: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		out.append(node as MeshInstance3D)
	for c in node.get_children():
		_collect_meshes(c, out)


func _collect_bodies(node: Node, out: Array[StaticBody3D]) -> void:
	if node is StaticBody3D:
		out.append(node as StaticBody3D)
	for c in node.get_children():
		_collect_bodies(c, out)


func _world_aabb(mi: MeshInstance3D, root: Node3D) -> AABB:
	var local_aabb := mi.get_aabb()
	var xf := root.global_transform.affine_inverse() * mi.global_transform
	var first := true
	var res := AABB()
	for ix in 2:
		for iy in 2:
			for iz in 2:
				var pt := Vector3(
					local_aabb.position.x + local_aabb.size.x * ix,
					local_aabb.position.y + local_aabb.size.y * iy,
					local_aabb.position.z + local_aabb.size.z * iz
				)
				var wp := xf * pt
				if first:
					res = AABB(wp, Vector3.ZERO)
					first = false
				else:
					res = res.expand(wp)
	return res


func _run_tests() -> void:
	print("--- BEGIN ARENA WALL KIT TESTS ---")

	# 1. Material & Textures
	if not _assert(ResourceLoader.exists(ALBEDO_PATH), "Bricks 084 albedo texture exists"):
		return
	if not _assert(ResourceLoader.exists(NORMAL_PATH), "Bricks 084 normal texture exists"):
		return
	if not _assert(ResourceLoader.exists(ROUGH_PATH), "Bricks 084 roughness texture exists"):
		return
	if not _assert(ResourceLoader.exists(MAT_PATH), "desert_arena_wall_material.tres exists"):
		return

	var mat := load(MAT_PATH) as StandardMaterial3D
	if not _assert(mat != null, "desert_arena_wall_material.tres loads as StandardMaterial3D"):
		return
	if not _assert(mat.albedo_texture != null and mat.albedo_texture.resource_path == ALBEDO_PATH, "Material albedo_texture points to bricks_084_albedo.png"):
		return
	if not _assert(mat.uv1_triplanar, "Material uses uv1_triplanar for clean curved wall mapping"):
		return

	# 2. GunBullet pass-through check
	var bullet := GUN_BULLET_SCRIPT.new()
	var pass_body := StaticBody3D.new()
	pass_body.name = "BreachSillBody"
	pass_body.add_to_group("bullet_pass_through")
	var wall_body := StaticBody3D.new()
	wall_body.name = "WallBody"

	var blocked_pass: bool = bullet.call("_is_bullet_blocker", pass_body)
	var blocked_wall: bool = bullet.call("_is_bullet_blocker", wall_body)
	pass_body.free()
	wall_body.free()
	bullet.free()

	if not _assert(not blocked_pass, "GunBullet ignores StaticBody3D in group bullet_pass_through"):
		return
	if not _assert(blocked_wall, "GunBullet still blocks on plain WallBody StaticBody3D"):
		return

	# 3. GLB & TSCN Wall Kit checks
	for gp in GLB_PATHS:
		if not _assert(ResourceLoader.exists(gp), "GLB exists: %s" % gp):
			return
		var g_scene := load(gp) as PackedScene
		if not _assert(g_scene != null, "GLB loads as PackedScene: %s" % gp):
			return

	var test_root := Node3D.new()
	root.add_child(test_root)

	for tp in TSCN_PATHS:
		if not _assert(ResourceLoader.exists(tp), "TSCN exists: %s" % tp):
			return
		var packed := load(tp) as PackedScene
		if not _assert(packed != null, "TSCN loads as PackedScene: %s" % tp):
			return
		var inst := packed.instantiate() as Node3D
		if not _assert(inst != null, "TSCN instantiates as Node3D: %s" % tp):
			return
		test_root.add_child(inst)

		var meshes: Array[MeshInstance3D] = []
		_collect_meshes(inst, meshes)
		if not _assert(not meshes.is_empty(), "%s has MeshInstance3D visuals" % tp.get_file()):
			return

		var combined := AABB()
		var first_aabb := true
		var uses_wall_mat := false
		for mi in meshes:
			var ma := _world_aabb(mi, inst)
			if first_aabb:
				combined = ma
				first_aabb = false
			else:
				combined = combined.merge(ma)
			if mi.material_override == mat:
				uses_wall_mat = true
			elif mi.mesh != null:
				for si in mi.mesh.get_surface_count():
					if mi.mesh.surface_get_material(si) == mat:
						uses_wall_mat = true
		if not _assert(uses_wall_mat, "%s uses desert_arena_wall_material.tres" % tp.get_file()):
			return
		if not _assert(absf(combined.position.y) <= 0.08, "%s grounded at y=0 (min_y=%.2f)" % [tp.get_file(), combined.position.y]):
			return
		if not _assert(absf(combined.size.y - 5.60) <= 0.15, "%s height matches 5.60m (+1/3 taller wall; got %.2fm)" % [tp.get_file(), combined.size.y]):
			return

		var bodies: Array[StaticBody3D] = []
		_collect_bodies(inst, bodies)
		inst.queue_free()
		if not _assert(not bodies.is_empty(), "%s has StaticBody3D colliders" % tp.get_file()):
			return

	await create_timer(0.05).timeout

	# 4. Specific breach geometry & physics check on arena_wall_broken_corner.tscn
	var broken_scene := load("res://entities/objects/desert/arena_wall_broken_corner.tscn") as PackedScene
	var broken := broken_scene.instantiate() as Node3D
	test_root.add_child(broken)
	var b_bodies: Array[StaticBody3D] = []
	_collect_bodies(broken, b_bodies)
	var pass_count := 0
	var solid_count := 0
	for b in b_bodies:
		if b.is_in_group("bullet_pass_through"):
			pass_count += 1
		else:
			solid_count += 1
	if not _assert(pass_count >= 2, "arena_wall_broken_corner has sill & lintel in bullet_pass_through (%d)" % pass_count):
		return
	if not _assert(solid_count >= 2, "arena_wall_broken_corner has solid side pillars (%d)" % solid_count):
		return

	await create_timer(0.05).timeout
	var space := test_root.get_world_3d().direct_space_state
	# Foxy3D capsule (radius 0.45, height 1.90) must be blocked at breach center (y=0.95 and jumping y=1.55)
	for foxy_y in [0.95, 1.55]:
		var fq := PhysicsShapeQueryParameters3D.new()
		var cap := CapsuleShape3D.new()
		cap.radius = 0.45
		cap.height = 1.90
		fq.shape = cap
		fq.transform = Transform3D(Basis.IDENTITY, broken.global_position + Vector3(0.0, foxy_y, 0.0))
		fq.collision_mask = 1
		var f_hits := space.intersect_shape(fq, 8)
		if not _assert(not f_hits.is_empty(), "Foxy3D capsule blocked at broken corner breach (y=%.2f)" % foxy_y):
			return

	# GunBullet sphere (radius 0.58) at center and +/-0.20m offset must NOT hit any non-pass-through collider
	var test_bullet := GUN_BULLET_SCRIPT.new()
	for x_off in [0.0, -0.20, 0.20]:
		var bq := PhysicsShapeQueryParameters3D.new()
		var sph := SphereShape3D.new()
		sph.radius = 0.58
		bq.shape = sph
		bq.transform = Transform3D(Basis.IDENTITY, broken.global_position + Vector3(x_off, 1.00, 0.0))
		bq.collision_mask = 25
		var b_hits := space.intersect_shape(bq, 8)
		for h in b_hits:
			var col := h["collider"] as Node
			if not _assert(not test_bullet.call("_is_bullet_blocker", col), "GunBullet at x=%.2f clears side pillars (hit %s)" % [x_off, col.name]):
				test_bullet.free()
				return
	test_bullet.free()

	# 5. Slimmer 1/3 wall thickness & realistic desert_weapon_target assertions
	var curved_scene := load("res://entities/objects/desert/arena_wall_curved.tscn") as PackedScene
	var curved_inst := curved_scene.instantiate() as Node3D
	test_root.add_child(curved_inst)
	var mid_col := curved_inst.get_node_or_null("WallCol_1/CollisionShape3D") as CollisionShape3D
	if not _assert(mid_col != null and mid_col.shape is BoxShape3D, "arena_wall_curved has WallCol_1 BoxShape3D"):
		return
	var wall_depth := (mid_col.shape as BoxShape3D).size.z
	if not _assert(wall_depth <= 0.56 and wall_depth >= 0.44, "arena_wall_curved is another 1/3 slimmer (~0.50m collider depth, got %.2fm)" % wall_depth):
		return
	curved_inst.queue_free()

	var pillar_scene := load("res://entities/objects/desert/arena_wall_gate_pillar.tscn") as PackedScene
	var pillar_inst := pillar_scene.instantiate() as Node3D
	test_root.add_child(pillar_inst)
	var p_col := pillar_inst.get_node_or_null("PillarBody/CollisionShape3D") as CollisionShape3D
	if not _assert(p_col != null and p_col.shape is BoxShape3D and (p_col.shape as BoxShape3D).size.z <= 0.78, "arena_wall_gate_pillar depth slimmer <= 0.78m"):
		return
	pillar_inst.queue_free()

	var target_scene := load("res://entities/objects/desert/desert_weapon_target.tscn") as PackedScene
	var target_inst := target_scene.instantiate() as Node3D
	test_root.add_child(target_inst)
	var target_mi := target_inst.get_node_or_null("Visual/TargetMesh") as MeshInstance3D
	if not _assert(target_mi != null and target_mi.mesh != null, "desert_weapon_target has Visual/TargetMesh"):
		return
	if not _assert(target_mi.mesh.get_surface_count() >= 4, "desert_weapon_target uses >= 4 realistic materials (wood, stone, bronze, bullseye; got %d)" % target_mi.mesh.get_surface_count()):
		return
	target_inst.queue_free()

	# 6. Arena interior decor props (weapon rack, dry bones, horned skull, crossed spears)
	for pp in PROP_TSCN_PATHS:
		if not _assert(ResourceLoader.exists(pp), "Prop TSCN exists: %s" % pp):
			return
		var p_pck := load(pp) as PackedScene
		if not _assert(p_pck != null, "Prop TSCN loads: %s" % pp):
			return
		var p_inst := p_pck.instantiate() as Node3D
		if not _assert(p_inst != null, "Prop instantiates as Node3D: %s" % pp):
			return
		test_root.add_child(p_inst)
		var p_meshes: Array[MeshInstance3D] = []
		_collect_meshes(p_inst, p_meshes)
		if not _assert(not p_meshes.is_empty(), "%s has visual meshes" % pp.get_file()):
			return
		if pp.ends_with("arena_weapon_rack.tscn") or pp.ends_with("arena_crossed_spears.tscn"):
			for pm in p_meshes:
				if pm.mesh == null:
					continue
				for si in pm.mesh.get_surface_count():
					var sm := pm.mesh.surface_get_material(si) as StandardMaterial3D
					if sm != null:
						var lum := sm.albedo_color.get_luminance()
						if not _assert(lum <= 0.32, "%s mat '%s' darkened/aged luminance <= 0.32 (got %.2f)" % [pp.get_file(), sm.resource_name, lum]):
							return
						if not _assert(sm.roughness >= 0.65, "%s mat '%s' weathered matte roughness >= 0.65 (got %.2f)" % [pp.get_file(), sm.resource_name, sm.roughness]):
							return
		p_inst.queue_free()

	test_root.queue_free()
	print("ALL ARENA WALL KIT TESTS PASSED")
	quit(0)
