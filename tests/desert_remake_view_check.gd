extends SceneTree

## Địa hình map Sa mạc đã bỏ phần không lên hình (`DesertRemakeBuilder._find_seen`): đứng khắp chỗ đi được, tô nền tím, đếm điểm tím lọt vào khung.
## Cần cửa sổ: godot --path . --resolution 1120x480 --script res://tests/desert_remake_view_check.gd

const MARK := Color(1, 0, 1)
var fails := 0


func _initialize() -> void:
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	_run.call_deferred()


func _run() -> void:
	set_meta("no_dialogue", true)
	change_scene_to_file("res://levels/desert/desert_remake.tscn")
	await create_timer(1.5).timeout
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var lv := current_scene
	lv.get_node("HUD").visible = false
	lv.process_mode = Node.PROCESS_MODE_DISABLED
	for n in ["Environment/SandWind", "Environment/DesertAmbience", "Decor", "Props", "Player"]:
		var x := lv.get_node(n)
		if x is Node3D:
			(x as Node3D).visible = false
	for s in get_nodes_in_group("sand_storm") + lv.find_children("DaiBao*", "", true, false):
		if s is Node3D:
			(s as Node3D).visible = false
	# mặt bão khu 5 là lớp kín che đáy vực, nhưng tự ẩn khi Foxy ở xa – ở đây chỉ dời camera nên phải bật lên
	(lv.get_node("Gameplay/Khu5/VucBao") as Node3D).visible = true
	for c in lv.find_children("*", "CanvasLayer", true, false):
		(c as CanvasLayer).visible = false
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = MARK
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0, 1, 0)
	(lv.get_node("Environment/WorldEnvironment") as WorldEnvironment).environment = env
	(lv.get_node("Environment/Sun") as Light3D).visible = false
	var b = load("res://tools/desert_remake_builder.gd").new()
	b._noise.seed = 21
	b._noise.frequency = 0.06
	b._noise.fractal_octaves = 2
	b._fine.seed = 4
	b._fine.frequency = 0.016
	var cam := Camera3D.new()
	lv.add_child(cam)
	cam.fov = 40.0
	cam.near = 0.5
	cam.far = 400.0
	cam.rotation_degrees = Vector3(-50, 0, 0)
	cam.make_current()
	var far := lv.get_node("Terrain_NenXa") as Node3D
	for mode in [["camera thường", 1.0, 0.0, 4, false], ["đang nhảy", 1.0, 1.6, 7, false], ["chiêu R của Quạt (camera xa gấp đôi)", 2.0, 0.0, 7, true]]:
		far.visible = mode[4]
		var bad := 0
		var worst := 0
		var where := Vector2.ZERO
		var n := 0
		for z in range(int(b.Z0), int(b.Z1), int(mode[3])):
			for x in range(int(b.X0), int(b.X1), int(mode[3])):
				var p := Vector2(x, z)
				if b.edge(p) > 0.4 or not b._reachable(p):
					continue
				# trên vực khu 5: chiêu R chỉ tung được khi còn ở quanh các cột đá, rơi xa hơn là bị bão cuốn
				if mode[4] and p.y < 124.0 and p.x < 150.0 and b.gorge(p) > 0.5 and not b.STEPS_5.any(func(q: Array) -> bool: return Vector2(q[0], q[1]).distance_to(p) < 7.0):
					continue
				var y := maxf(ForestTerrain.height_any(x, z), b.tier(p) - 1.0)
				cam.global_position = Vector3(x, y + mode[2], z) + Vector3(0, 16.2, 12.9) * float(mode[1])
				await RenderingServer.frame_post_draw
				await RenderingServer.frame_post_draw
				var im := root.get_texture().get_image()
				im.resize(im.get_width() / 4, im.get_height() / 4, Image.INTERPOLATE_NEAREST)
				var got := 0
				for q in im.get_height():
					for i in im.get_width():
						var c := im.get_pixel(i, q)
						if c.r > 0.9 and c.g < 0.1 and c.b > 0.9:
							got += 1
				n += 1
				if got > 0:
					bad += 1
					if got > worst:
						worst = got
						where = p
						im.save_png(OS.get_environment("SHOTDIR").path_join("lo.png") if OS.has_environment("SHOTDIR") else "user://lo.png")
		fails += int(bad > 0)
		print("%s %s: %d chỗ đứng, %d chỗ lộ nền%s" % ["ĐẠT" if bad == 0 else "HỎNG", mode[0], n, bad, "" if bad == 0 else " (nặng nhất %s, %d điểm)" % [where, worst]])
	print("KẾT QUẢ: %d hỏng" % fails)
	quit(fails)
