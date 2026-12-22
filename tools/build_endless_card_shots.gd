extends SceneTree
## Chụp model thật trong game (Foxy + vũ khí, 4 Boss) thành PNG nền trong cho tools/blender/endless_icons/card_art.py.
## godot --path . -s res://tools/build_endless_card_shots.gd -- <thư mục ra>   (cần renderer)
## Mỗi ảnh: tên|nguồn|clip|tỉ lệ clip|vũ khí|yaw|pitch|fov|tâm y (theo chiều cao)|khung (theo chiều cao)|dời x|dời z|xương làm tâm

const SHOTS := [
	"Sword|foxy|Skill_e_sword1|.4|Sword|5|4|28|.52|1.35|-.25|0", "Fan|foxy|Attack_fan1|.45|Fan|10|4|28|.55|1.3|-.12|0",
	"Gun|foxy|Idle_Gun_Atk|.5|Gun|-55|4|28|.52|1.3", "Hammer|foxy|Hold_hammer|.5|Hammer|-50|4|28|.5|1.5|-.25|-.25",
	"fallen|foxy|Dead|1||-60|22|28|.25|1.5|.1|-.15", "win|foxy|Jump|.3|Sword|12|0|28|.52|1.45|-.2|0",
	"Elder|elder|Idle|.2||10|-4|28|.78|.62", "Pharaoh|pharaoh|Attack_Cast|.5||15|0|28|.82|.55",
	"Mire|mire|Idle|.2||20|0|28|.8|.75|0|2.2", "Dragon|dragon|ground_idle_loop|.3||220|0|28|.5|.8|0|0|head",
]
var vp: SubViewport
var cam: Camera3D
func _initialize() -> void: _go.call_deferred()
func light(dir: Vector3, c: Color, e: float) -> void:
	var l := DirectionalLight3D.new(); l.light_color = c; l.light_energy = e; vp.add_child(l); l.look_at_from_position(-dir * 5.0 if dir.abs() != Vector3.UP else Vector3(0,5,0.1), Vector3.ZERO)
func aabb_of(n: Node3D) -> AABB:
	var o := AABB(); var first := true
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		if not mi.is_visible_in_tree() or mi.mesh == null: continue
		var m: Mesh = mi.bake_mesh_from_current_skeleton_pose() if mi.skin != null else mi.mesh
		var b := mi.global_transform * m.get_aabb()
		o = b if first else o.merge(b); first = false
	return o
func _go() -> void:
	var px := 640
	var out := OS.get_cmdline_user_args()[0]
	var jobs: Array = OS.get_environment("JOBS").split(";", false) if OS.get_environment("JOBS") != "" else SHOTS      # thử góc khác
	vp = SubViewport.new(); vp.size = Vector2i(px, px); vp.transparent_bg = true; vp.own_world_3d = true; vp.msaa_3d = Viewport.MSAA_4X; vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var env := WorldEnvironment.new(); var e := Environment.new(); e.background_mode = Environment.BG_CLEAR_COLOR; e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.62, 0.68, 0.85); e.ambient_light_energy = 0.55; e.tonemap_mode = Environment.TONE_MAPPER_FILMIC; env.environment = e; vp.add_child(env)
	light(Vector3(0.6, -0.8, -0.9), Color(1, 0.93, 0.8), 1.5); light(Vector3(-0.9, -0.1, 0.8), Color(0.55, 0.75, 1.0), 1.1); light(Vector3(0.9, 0.1, 0.7), Color(1.0, 0.6, 0.35), 0.8)
	cam = Camera3D.new(); vp.add_child(cam); cam.current = true
	var cache := {}
	for job: String in jobs:
		var a := job.split("|"); var src := a[1]
		for k in cache: (cache[k] as Node3D).visible = false
		if not cache.has(src):
			var n: Node3D
			match src:
				"foxy": n = load("res://entities/player_3d/foxy_3d.tscn").instantiate()
				"elder": n = load("res://entities/bosses/forest/elderroot_boss.gd").new()
				"mire": n = load("res://entities/bosses/swamp/Swamp_Gator_Boss.glb").instantiate()
				"pharaoh": n = load("res://assets/models/enemies/desert/pharaoh_khafra/pharaoh_khafra.glb").instantiate()
				"dragon": n = load("res://assets/models/enemies/mountain/red_dragon/red_dragon.glb").instantiate()
			vp.add_child(n); cache[src] = n
			for i in 4: await process_frame
			n.process_mode = Node.PROCESS_MODE_DISABLED
			for c in n.find_children("*", "CanvasLayer", true, false): c.visible = false
			for c in n.find_children("*", "Camera3D", true, false): c.current = false
			if src == "elder": n.get("_model").visible = true
			cam.current = true
		var n: Node3D = cache[src]; n.visible = true
		var ap: AnimationPlayer
		for p in n.find_children("*", "AnimationPlayer", true, false):
			if p.get_animation_list().size() > 5: ap = p
		if src == "pharaoh":
			for m in n.find_children("*", "MeshInstance3D", true, false): m.visible = not ("2" in String(m.name))
		if src == "foxy":
			for w in ["Sword", "Fan", "Hammer", "Gun"]: (n.get_node("VisualRoot/RightHandAttachment/WeaponHolder/" + w) as Node3D).visible = w == a[4]
			var g: Node3D = n.get_node("VisualRoot/RightHandAttachment/WeaponHolder/Gun")
			if not g.has_meta("s0"): g.set_meta("s0", g.scale)
			g.scale = (g.get_meta("s0") as Vector3) * 1.9
		if ap != null and ap.has_animation(a[2]):
			ap.process_mode = Node.PROCESS_MODE_ALWAYS; ap.play(a[2]); ap.seek(ap.get_animation(a[2]).length * float(a[3]), true); ap.pause()
		for i in 3: await process_frame
		var hide := []
		for m in n.find_children("*", "GeometryInstance3D", true, false):
			if m.is_visible_in_tree() and (m is CPUParticles3D or m is GPUParticles3D or m is Label3D or m is Sprite3D): m.visible = false; hide.append(m)
		var body: Node3D = n.get_node("VisualRoot") if src == "foxy" else n
		var b := aabb_of(body); var H := b.size.y if src != "foxy" else 2.3
		var c := b.get_center(); c.y = b.position.y + H * float(a[8])
		if src == "foxy": c.x = n.global_position.x; c.z = n.global_position.z
		if a.size() > 12 and a[12] != "":
			for sk: Skeleton3D in n.find_children("*", "Skeleton3D", true, false):
				var bi := sk.find_bone(a[12])
				if bi >= 0: c = (sk.global_transform * sk.get_bone_global_pose(bi)).origin
		if a.size() > 10: c += Vector3(float(a[10]), 0, float(a[11]))
		var y := deg_to_rad(float(a[5])); var p := deg_to_rad(float(a[6])); cam.fov = float(a[7])
		var d := H * float(a[9]) * 0.5 / tan(deg_to_rad(cam.fov * 0.5))
		cam.near = 0.05; cam.far = 500
		cam.look_at_from_position(c + Vector3(sin(y) * cos(p), sin(p), cos(y) * cos(p)) * d, c)
		for i in 3: await process_frame
		await RenderingServer.frame_post_draw
		vp.get_texture().get_image().save_png(out + "/" + a[0] + ".png")
		print("SHOT ", a[0], " ", b)
	quit()
