extends SceneTree
## Xuất Foxy (đúng model + vũ khí trong game) đứng yên ở vài tư thế thành .glb cho tools/blender/endless_icons/echoes.py.
## godot --path . -s res://tools/build_endless_echo_poses.gd -- <thư mục ra>   (cần renderer)

const POSES := {
	"echo_sword": ["Attack_sword3", 0.5, "Sword"], "echo_hammer": ["Attack_hammer1", 0.3, "Hammer"],
	"echo_fan": ["Attack_fan1", 0.3, "Fan"], "echo_gun": ["Idle_Gun_Atk", 0.5, "Gun"],
	"echo_guardian": ["Block", 0.8, ""], "echo_striker": ["Jump", 0.5, ""],
}

func _initialize() -> void: _go.call_deferred()
func _go() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	var f: Node3D = load("res://entities/player_3d/foxy_3d.tscn").instantiate()
	root.add_child(f)
	for i in 5: await process_frame
	f.process_mode = Node.PROCESS_MODE_DISABLED
	var ap: AnimationPlayer
	for n in f.find_children("*", "AnimationPlayer", true, false):
		if n.has_animation("Idle") or n.get_animation_list().size() > 10: ap = n
	print("anims ", ap.get_path(), " ", ap.get_animation_list().size())
	var holder: Node3D = f.get_node("VisualRoot/RightHandAttachment/WeaponHolder")
	var poses: Dictionary = POSES
	if OS.get_environment("POSES") != "":      # thử tư thế khác: "tên,clip,tỉ lệ,vũ khí;…"
		poses = {}
		for q in OS.get_environment("POSES").split(";"):
			var p := q.split(",")
			poses[p[0]] = [p[1], float(p[2]), p[3]]
	for id: String in poses:
		var a: Array = [id] + poses[id]
		ap.process_mode = Node.PROCESS_MODE_ALWAYS
		ap.play(a[1]); ap.seek(ap.get_animation(a[1]).length * a[2], true); ap.pause()
		for w in ["Sword","Fan","Hammer","Gun"]:
			(holder.get_node(w) as Node3D).visible = w == a[3]
		for i in 3: await process_frame
		var scene := Node3D.new(); scene.name = "Pose"
		for mi: MeshInstance3D in f.get_node("VisualRoot").find_children("*", "MeshInstance3D", true, false):
			if not mi.is_visible_in_tree() or mi.mesh == null: continue
			var weap := holder.is_ancestor_of(mi)
			if not weap and mi.name != "Head": continue
			var nm := MeshInstance3D.new()
			nm.name = ("W_" if weap else "B_") + mi.name
			nm.mesh = mi.bake_mesh_from_current_skeleton_pose() if mi.skin != null else mi.mesh
			for s in nm.mesh.get_surface_count():
				nm.set_surface_override_material(s, mi.get_active_material(s))
			scene.add_child(nm); nm.owner = scene
			nm.transform = mi.global_transform
		var d := GLTFDocument.new(); var st := GLTFState.new()
		print("", a[0], " ", d.append_from_scene(scene, st), " ", d.write_to_filesystem(st, out + "/" + a[0] + ".glb"), " ", scene.get_children().map(func(c): return c.name))
		scene.free()
	quit()
