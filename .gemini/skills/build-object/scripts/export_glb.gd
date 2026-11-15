# Xuất 1 Mesh (.tres/.res) hoặc PackedScene (.tscn/.scn) ra .glb để render preview bằng Blender.
# Dùng cho object nhánh GDScript (.tres) – Blender không đọc được .tres.
#   godot --headless --path . --script res://.gemini/skills/build-object/scripts/export_glb.gd -- <res://mesh_or_scene> <out.glb>
extends SceneTree


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2:
		push_error("Usage: -- <res://mesh_or_scene> <out.glb>")
		quit(1)
		return
	var res := load(args[0])
	var node: Node3D
	if res is Mesh:
		var mi := MeshInstance3D.new()
		mi.name = args[0].get_file().get_basename()
		mi.mesh = res
		node = mi
	elif res is PackedScene:
		node = (res as PackedScene).instantiate() as Node3D
	if node == null:
		push_error("Không nạp được Mesh/PackedScene 3D: %s" % args[0])
		quit(2)
		return
	root.add_child(node)
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var err := doc.append_from_scene(node, state)
	if err == OK:
		err = doc.write_to_filesystem(state, args[1])
	print("EXPORT_GLB %s -> %s : %s" % [args[0], args[1], error_string(err)])
	quit(0 if err == OK else 3)
