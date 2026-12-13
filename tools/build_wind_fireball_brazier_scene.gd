extends SceneTree

## Script bake scene Trụ Pháo Lửa (res://entities/objects/desert/wind_fireball_brazier.tscn)
## từ assets/models/desert/wind_fireball_brazier/wind_fireball_brazier.glb, tái sử dụng texture & script WindFlameBrazier.

const GLB_PATH := "res://assets/models/desert/wind_fireball_brazier/wind_fireball_brazier.glb"
const OUT_PATH := "res://entities/objects/desert/wind_fireball_brazier.tscn"
const SCRIPT_BRAZIER_PATH := "res://components/puzzle/wind_flame_brazier.gd"
const SCRIPT_FIRE := preload("res://components/fx/stylized_fire.gd")
const TEX_SANDSTONE := preload("res://assets/models/desert/wind_flame_brazier/wind_flame_brazier_tex_brazier_sandstone.png")
const TEX_BRONZE := preload("res://assets/models/desert/wind_flame_brazier/wind_flame_brazier_tex_brazier_bronze.png")
const TEX_EMBER := preload("res://assets/models/desert/wind_flame_brazier/wind_flame_brazier_tex_brazier_ember_flame.png")


func _initialize() -> void:
	call_deferred("_run")


func _make_materials() -> Dictionary:
	var m_sand := StandardMaterial3D.new()
	m_sand.resource_name = "mat_brazier_sandstone"
	m_sand.cull_mode = BaseMaterial3D.CULL_DISABLED
	m_sand.albedo_texture = TEX_SANDSTONE
	m_sand.roughness = 0.88

	var m_rune := StandardMaterial3D.new()
	m_rune.resource_name = "mat_brazier_sandstone_rune"
	m_rune.cull_mode = BaseMaterial3D.CULL_DISABLED
	m_rune.albedo_texture = TEX_SANDSTONE
	m_rune.roughness = 0.55
	m_rune.emission_enabled = true
	m_rune.emission = Color.WHITE
	m_rune.emission_energy_multiplier = 1.15
	m_rune.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	m_rune.emission_texture = TEX_SANDSTONE

	var m_bronze := StandardMaterial3D.new()
	m_bronze.resource_name = "mat_brazier_bronze"
	m_bronze.cull_mode = BaseMaterial3D.CULL_DISABLED
	m_bronze.albedo_texture = TEX_BRONZE
	m_bronze.metallic = 0.72
	m_bronze.roughness = 0.42

	var m_ember := StandardMaterial3D.new()
	m_ember.resource_name = "mat_brazier_ember"
	m_ember.cull_mode = BaseMaterial3D.CULL_DISABLED
	m_ember.albedo_texture = TEX_EMBER
	m_ember.roughness = 0.72
	m_ember.emission_enabled = true
	m_ember.emission = Color.WHITE
	m_ember.emission_energy_multiplier = 1.25
	m_ember.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	m_ember.emission_texture = TEX_EMBER

	return {
		"mat_brazier_sandstone": m_sand,
		"mat_brazier_sandstone_rune": m_rune,
		"mat_brazier_bronze": m_bronze,
		"mat_brazier_ember": m_ember,
	}


func _rebind_materials(mesh: Mesh, mats: Dictionary) -> Mesh:
	var copy := mesh.duplicate(true) as Mesh
	for si in copy.get_surface_count():
		var old_m := copy.surface_get_material(si)
		var mname := old_m.resource_name if old_m != null else ""
		for key in mats.keys():
			if mname.begins_with(String(key)):
				copy.surface_set_material(si, mats[key])
				break
	return copy


func _run() -> void:
	var inst: Node = null
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var abs_glb := ProjectSettings.globalize_path(GLB_PATH)
	if doc.append_from_file(abs_glb, state) == OK:
		inst = doc.generate_scene(state)
	if inst == null:
		var packed := ResourceLoader.load(GLB_PATH) as PackedScene
		if packed != null:
			inst = packed.instantiate()
	if inst == null:
		push_error("Không load được GLB: %s" % GLB_PATH)
		quit(1)
		return

	var base_mesh: Mesh = null
	var turret_mesh: Mesh = null
	var turret_pos := Vector3(0.0, 1.08, 0.0)
	var mats := _make_materials()

	for child in inst.find_children("*", "MeshInstance3D", true, false):
		var mi := child as MeshInstance3D
		if mi.mesh == null:
			continue
		if mi.name.contains("PedestalBase"):
			base_mesh = _rebind_materials(mi.mesh, mats)
		elif mi.name.contains("TurretHead"):
			turret_mesh = _rebind_materials(mi.mesh, mats)
			turret_pos = mi.position

	inst.free()
	if base_mesh == null or turret_mesh == null:
		push_error("Thiếu mesh PedestalBase (%s) hoặc TurretHead (%s)" % [base_mesh != null, turret_mesh != null])
		quit(1)
		return

	var root := StaticBody3D.new()
	root.name = "WindFireballBrazier"
	var brazier_script := load(SCRIPT_BRAZIER_PATH) as Script
	if brazier_script == null:
		push_error("Không load được %s" % SCRIPT_BRAZIER_PATH)
		quit(1)
		return
	root.set_script(brazier_script)
	root.set("jet_mode", true)
	root.set("fireball_mode", true)

	var vis := Node3D.new()
	vis.name = "Visual"
	root.add_child(vis)
	vis.owner = root

	var base_mi := MeshInstance3D.new()
	base_mi.name = "PedestalBase"
	base_mi.mesh = base_mesh
	vis.add_child(base_mi)
	base_mi.owner = root

	var turret_head := Node3D.new()
	turret_head.name = "TurretHead"
	turret_head.position = turret_pos
	vis.add_child(turret_head)
	turret_head.owner = root

	var turret_mi := MeshInstance3D.new()
	turret_mi.name = "TurretMesh"
	turret_mi.mesh = turret_mesh
	turret_head.add_child(turret_mi)
	turret_mi.owner = root

	var flame := Node3D.new()
	flame.name = "FlameCore"
	flame.position = Vector3(0.0, 0.56, 0.18)
	flame.visible = false
	flame.set_script(SCRIPT_FIRE)
	flame.set("radius", 0.34)
	flame.set("height", 0.85)
	flame.set("glow_radius", 4.8)
	turret_head.add_child(flame)
	flame.owner = root

	var cs := CollisionShape3D.new()
	cs.name = "CollisionShape3D"
	var cyl := CylinderShape3D.new()
	cyl.height = 2.1
	cyl.radius = 0.82
	cs.shape = cyl
	cs.position = Vector3(0.0, 1.05, 0.0)
	root.add_child(cs)
	cs.owner = root

	var packed_out := PackedScene.new()
	var err := packed_out.pack(root)
	if err != OK:
		push_error("Pack failed: %d" % err)
		quit(1)
		return
	err = ResourceSaver.save(packed_out, OUT_PATH)
	root.free()
	if err != OK:
		push_error("Save failed: %d" % err)
		quit(1)
		return
	print("Saved %s (turret_pos=%s, base_aabb=%s, turret_aabb=%s)" % [OUT_PATH, turret_pos, base_mesh.get_aabb(), turret_mesh.get_aabb()])
	quit(0)
