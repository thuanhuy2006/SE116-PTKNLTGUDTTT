extends SceneTree

const OUT_DIR := ".superpowers/sdd/2026-11-17-secret02-arena-wall/renders"
const R_MID := 6.30


func _initialize() -> void:
	call_deferred("_run_render")


func _add_light_and_env(root_n: Node3D) -> void:
	var env := WorldEnvironment.new()
	var we := Environment.new()
	we.background_mode = Environment.BG_COLOR
	we.background_color = Color(0.86, 0.89, 0.94)
	we.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.ambient_light_color = Color(0.95, 0.90, 0.82)
	we.ambient_light_energy = 0.65
	env.environment = we
	root_n.add_child(env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48.0, 35.0, 0.0)
	sun.light_energy = 1.35
	sun.shadow_enabled = true
	root_n.add_child(sun)

	var floor_mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(50.0, 50.0)
	floor_mi.mesh = pm
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color(0.84, 0.72, 0.50)
	fmat.roughness = 0.95
	floor_mi.material_override = fmat
	root_n.add_child(floor_mi)


func _capture_view(vp: SubViewport, cam: Camera3D, pos: Vector3, look_at_pt: Vector3, out_file: String) -> void:
	cam.global_position = pos
	cam.look_at(look_at_pt, Vector3.UP)
	await create_timer(0.15).timeout
	var img := vp.get_texture().get_image()
	img.save_png(OUT_DIR + "/" + out_file)
	print("Saved render: %s/%s" % [OUT_DIR, out_file])


func _run_render() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://" + OUT_DIR))

	var vp := SubViewport.new()
	vp.size = Vector2i(1280, 720)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)

	var scene := Node3D.new()
	vp.add_child(scene)
	_add_light_and_env(scene)

	var cam := Camera3D.new()
	cam.fov = 48.0
	vp.add_child(cam)
	cam.current = true

	var curved_pck := load("res://entities/objects/desert/arena_wall_curved.tscn") as PackedScene
	var broken_pck := load("res://entities/objects/desert/arena_wall_broken_corner.tscn") as PackedScene
	var pillar_pck := load("res://entities/objects/desert/arena_wall_gate_pillar.tscn") as PackedScene
	var gate_pck := load("res://entities/objects/desert/desert_root_gate.tscn") as PackedScene
	var target_pck := load("res://entities/objects/desert/desert_weapon_target.tscn") as PackedScene
	var chest_pck := load("res://entities/objects/chests/silver_chest.tscn") as PackedScene

	# 1. Lineup preview of the 3 pieces at z = -12
	var lineup := Node3D.new()
	lineup.position = Vector3(0.0, 0.0, -14.0)
	scene.add_child(lineup)

	var p_c := curved_pck.instantiate() as Node3D
	p_c.position = Vector3(-5.8, 0.0, 0.0)
	lineup.add_child(p_c)

	var p_b := broken_pck.instantiate() as Node3D
	p_b.position = Vector3(0.5, 0.0, 0.0)
	lineup.add_child(p_b)

	var p_p := pillar_pck.instantiate() as Node3D
	p_p.position = Vector3(5.2, 0.0, 0.0)
	lineup.add_child(p_p)

	await _capture_view(vp, cam, Vector3(0.0, 3.8, -5.2), Vector3(0.0, 1.8, -14.0), "01_wall_pieces_lineup.png")
	lineup.queue_free()
	await create_timer(0.05).timeout

	# 2. Full assembled ring preview with South Gate_S02 + SE broken corner + NW GunTarget_S02 + N Chest_S02
	var ring := Node3D.new()
	scene.add_child(ring)

	for k in range(1, 8):
		var ang := float(k) * PI * 0.25
		var seg := (broken_pck.instantiate() if k == 1 else curved_pck.instantiate()) as Node3D
		seg.position = Vector3(R_MID * sin(ang), 0.0, R_MID * cos(ang))
		seg.rotation.y = ang
		ring.add_child(seg)

	for sgn in [-1.0, 1.0]:
		var pil := pillar_pck.instantiate() as Node3D
		var pang: float = float(sgn) * deg_to_rad(23.5)
		pil.position = Vector3(R_MID * sin(pang), 0.0, R_MID * cos(pang))
		pil.rotation.y = pang
		ring.add_child(pil)

	var gate := gate_pck.instantiate() as Node3D
	gate.position = Vector3(0.0, 0.0, R_MID * cos(deg_to_rad(22.5)))
	gate.scale = Vector3(4.8 / 3.8, 4.2 / 4.06, 1.0)
	ring.add_child(gate)

	var target := target_pck.instantiate() as Node3D
	target.position = Vector3(-3.0, 0.0, -3.0)
	target.rotation.y = PI * 0.25
	ring.add_child(target)

	var chest := chest_pck.instantiate() as Node3D
	chest.position = Vector3(0.0, 0.0, -4.3)
	ring.add_child(chest)

	# Arena interior props arranged along inner perimeter (clear of SE->NW gun line-of-sight)
	var rack_pck := load("res://entities/objects/desert/arena_weapon_rack.tscn") as PackedScene
	var bones_pck := load("res://entities/objects/desert/arena_dry_bones.tscn") as PackedScene
	var skull_pck := load("res://entities/objects/desert/arena_horned_skull.tscn") as PackedScene
	var spears_pck := load("res://entities/objects/desert/arena_crossed_spears.tscn") as PackedScene

	var rack := rack_pck.instantiate() as Node3D
	rack.position = Vector3(-4.5, 0.0, 1.4)
	rack.rotation.y = deg_to_rad(72.0)
	ring.add_child(rack)

	var spears_e := spears_pck.instantiate() as Node3D
	spears_e.position = Vector3(4.3, 0.0, -1.8)
	spears_e.rotation.y = deg_to_rad(-115.0)
	ring.add_child(spears_e)

	var skull := skull_pck.instantiate() as Node3D
	skull.position = Vector3(3.1, 0.0, -3.5)
	skull.rotation.y = deg_to_rad(-145.0)
	ring.add_child(skull)

	var bones_1 := bones_pck.instantiate() as Node3D
	bones_1.position = Vector3(-2.6, 0.0, 3.2)
	bones_1.rotation.y = deg_to_rad(25.0)
	ring.add_child(bones_1)

	var bones_2 := bones_pck.instantiate() as Node3D
	bones_2.position = Vector3(2.8, 0.0, -1.5)
	bones_2.rotation.y = deg_to_rad(-50.0)
	ring.add_child(bones_2)

	await _capture_view(vp, cam, Vector3(9.5, 9.8, 12.5), Vector3(0.0, 1.5, 0.0), "02_assembled_arena_se.png")
	await _capture_view(vp, cam, Vector3(-1.2, 11.8, 7.8), Vector3(0.2, 0.8, -0.6), "07_arena_interior_overview.png")
	await _capture_view(vp, cam, Vector3(6.8, 1.6, 6.8), Vector3(-3.0, 1.5, -3.0), "03_se_breach_gun_sightline.png")
	await _capture_view(vp, cam, Vector3(-4.5, 3.6, 12.5), Vector3(0.0, 1.8, 4.0), "04_south_gate_junction.png")
	await _capture_view(vp, cam, Vector3(-0.6, 1.9, -0.4), Vector3(-3.0, 1.25, -3.0), "05_target_closeup.png")

	ring.queue_free()
	await create_timer(0.05).timeout

	# 3. Lineup of the 4 interior arena props
	var props_lineup := Node3D.new()
	scene.add_child(props_lineup)
	var pr1 := rack_pck.instantiate() as Node3D
	pr1.position = Vector3(-3.0, 0.0, 0.0)
	props_lineup.add_child(pr1)
	var pr2 := bones_pck.instantiate() as Node3D
	pr2.position = Vector3(-0.8, 0.0, 0.3)
	props_lineup.add_child(pr2)
	var pr3 := skull_pck.instantiate() as Node3D
	pr3.position = Vector3(1.1, 0.0, 0.2)
	props_lineup.add_child(pr3)
	var pr4 := spears_pck.instantiate() as Node3D
	pr4.position = Vector3(3.0, 0.0, 0.0)
	props_lineup.add_child(pr4)

	await _capture_view(vp, cam, Vector3(0.0, 2.2, 5.8), Vector3(0.0, 0.85, 0.0), "06_arena_props_lineup.png")

	quit(0)
