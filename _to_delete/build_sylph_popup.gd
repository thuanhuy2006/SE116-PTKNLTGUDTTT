extends SceneTree
## Chụp model Sylph nền trong suốt cho popup hướng dẫn (ui/tutorial/tutorial_overlay.gd) → assets/ui/portraits/sylph_popup.png
## CẦN renderer: godot --path . --script res://tools/build_sylph_popup.gd  (đổi model Sylph thì chạy lại rồi --import)

const OUT := "res://assets/ui/portraits/sylph_popup.png"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(1200, 1000)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0, 0, 0, 0)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.85, 1.0, 0.9)
	env.environment.ambient_light_energy = 0.75
	vp.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, 25, 0)
	sun.light_energy = 0.9
	vp.add_child(sun)
	var s: Node3D = load("res://entities/npc/spirits/sylph_model.gd").new()
	s.set("strength", 1.0)
	s.rotation.y = deg_to_rad(18)
	vp.add_child(s)
	var cam := Camera3D.new()
	cam.fov = 33
	vp.add_child(cam)
	cam.look_at_from_position(Vector3(0, 1.35, 4.6), Vector3(0, 1.2, 0))
	cam.current = true
	for i in 40:
		await process_frame
	for n in ["_motes", "_halo"]:
		if s.get(n):
			(s.get(n) as Node3D).visible = false
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	var r := img.get_used_rect()
	img = img.get_region(r)
	var k := 420.0 / img.get_height()
	img.resize(int(img.get_width() * k), 420, Image.INTERPOLATE_LANCZOS)
	print("lưu ", img.save_png(OUT), " ", img.get_size())
	quit()
