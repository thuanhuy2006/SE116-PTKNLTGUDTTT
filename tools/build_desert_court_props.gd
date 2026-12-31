extends SceneTree

## Đóng gói bộ đồ sân đền Nhân Sư (khu 6 map Sa mạc) thành scene có va chạm – chạy lại khi xuất lại court_*.glb / statue_plinth.glb:
##   godot --headless --path . --import   rồi   godot --headless --path . --script res://tools/build_desert_court_props.gd
## Va chạm là vài khối hộp / trụ đơn giản: [cỡ, tâm, góc quay quanh trục đứng (độ)], trụ: [bán kính, cao, tâm]. +Z = phía nam.
const KIT := "res://assets/models/desert/remake_kit/"
const OUT := "res://entities/objects/desert/"
const PARTS := {
	"court_floor": [],
	"court_column_a": [[Vector3(1.75, 0.8, 1.75), Vector3(0, -0.07, 0), 0], [0.62, 5.2, Vector3(0, 2.6, 0)]],
	"court_column_b": [[Vector3(1.75, 0.8, 1.75), Vector3(0, -0.07, 0), 0], [0.62, 3.2, Vector3(0, 1.6, 0)]],
	"court_column_fallen": [[Vector3(1.75, 0.8, 1.75), Vector3(0, -0.13, 0), 0], [Vector3(5.6, 1.4, 1.2), Vector3(3.8, 0.2, -0.1), 0]],
	"court_gate": [[Vector3(3.2, 6.0, 2.1), Vector3(-3.45, 3.0, 0), 0], [Vector3(3.2, 4.0, 2.1), Vector3(3.45, 2.0, 0), 0], [Vector3(3.8, 3.4, 1.9), Vector3(0, 1.7, -0.1), 0],
		[Vector3(2.7, 2.0, 1.15), Vector3(-6.3, 1.0, -0.15), 0], [Vector3(2.3, 1.3, 1.15), Vector3(6.1, 0.65, -0.15), 0]],
	"statue_plinth": [[Vector3(2.7, 1.9, 4.7), Vector3(0, 0.0, 0), 0]],
}


func _initialize() -> void:
	for n: String in PARTS:
		var src: Node = (load(KIT + n + ".glb") as PackedScene).instantiate()
		var mesh := (src.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh.duplicate() as ArrayMesh
		src.free()
		mesh.surface_set_material(0, load(KIT + "well_stone_material.tres"))
		ResourceSaver.save(mesh, KIT + n + "_mesh.res", ResourceSaver.FLAG_COMPRESS)
		var boxes: Array = PARTS[n]
		var root: Node3D = Node3D.new() if boxes.is_empty() else StaticBody3D.new()
		root.name = n.to_pascal_case()
		var mi := MeshInstance3D.new()
		mi.name = "Mesh"
		mi.mesh = load(KIT + n + "_mesh.res")
		if boxes.is_empty():
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF      # nền sát đất
		else:
			(root as StaticBody3D).collision_mask = 0
		root.add_child(mi)
		mi.owner = root
		for i in boxes.size():
			var b: Array = boxes[i]
			var cs := CollisionShape3D.new()
			cs.name = "Shape_%d" % (i + 1)
			if b[0] is Vector3:
				var bx := BoxShape3D.new()
				bx.size = b[0]
				cs.shape = bx
				cs.position = b[1]
				cs.rotation_degrees.y = b[2]
			else:
				var cy := CylinderShape3D.new()
				cy.radius = b[0]
				cy.height = b[1]
				cs.shape = cy
				cs.position = b[2]
			root.add_child(cs)
			cs.owner = root
		var ps := PackedScene.new()
		ps.pack(root)
		ResourceSaver.save(ps, OUT + n + ".tscn")
		root.free()
		print("OK ", n)
	for n in ["court_banner_l", "court_banner_s"]:            # chỉ cần mesh, builder tự đặt
		var src: Node = (load(KIT + n + ".glb") as PackedScene).instantiate()
		var m := (src.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh.duplicate() as ArrayMesh
		src.free()
		m.surface_set_material(0, load(KIT + "tatter_material.tres"))
		ResourceSaver.save(m, KIT + n + "_mesh.res", ResourceSaver.FLAG_COMPRESS)
	quit()
