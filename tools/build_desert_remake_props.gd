extends SceneTree

## Đóng gói asset mới của map Sa mạc làm lại thành scene có va chạm (chạy lại khi xuất lại .glb):
##   godot --headless --path . --script res://tools/build_desert_remake_props.gd
const KIT := "res://assets/models/desert/remake_kit/"
const OUT := "res://entities/objects/desert/"


func _initialize() -> void:
	# `-- <tên>…`: chỉ đóng gói lại mesh của vài món, giữ nguyên vật liệu đang có
	var only := OS.get_cmdline_user_args()
	if not only.is_empty():
		for n in only:
			_kit_mesh(n, (load(KIT + n + "_mesh.res") as ArrayMesh).surface_get_material(0))
			print("OK ", n)
		quit()
		return
	var stone := StandardMaterial3D.new()
	stone.vertex_color_use_as_albedo = true
	stone.albedo_texture = load("res://assets/textures/desert/sand_v3.png")      # vân đá mịn, màu nằm ở màu đỉnh
	stone.albedo_color = Color(1.21, 1.47, 2.36)
	stone.uv1_triplanar = true
	stone.uv1_world_triplanar = true
	stone.uv1_scale = Vector3.ONE * 0.45
	stone.roughness = 0.92
	ResourceSaver.save(stone, KIT + "well_stone_material.tres")
	var bone := StandardMaterial3D.new()
	bone.vertex_color_use_as_albedo = true
	bone.albedo_texture = load("res://assets/textures/desert/sandstone_paving_v3.png")
	bone.albedo_color = Color(1.25, 1.36, 1.62)
	bone.uv1_triplanar = true
	bone.uv1_scale = Vector3.ONE * 0.16
	bone.roughness = 0.85
	ResourceSaver.save(bone, KIT + "giant_bone_material.tres")
	for n in ["giant_ribcage", "giant_skull", "giant_bones_loose"]:
		_pack(n, load(KIT + "giant_bone_material.tres"), true)
	_pack("ancient_well_rim", load(KIT + "well_stone_material.tres"), false)
	# cơ quan lốc cát: chỉ cần mesh, SandVortex tự lắp
	_kit_mesh("vortex_floor", load(KIT + "well_stone_material.tres"))
	# xương rồng gai khu 1: SandCactus tự lắp mesh + va chạm
	_kit_mesh("barrel_cactus", load(KIT + "well_stone_material.tres"))
	# cầu thang đá xuống hầm: StoneStairs tự lắp mesh + va chạm
	_kit_mesh("stair_down", load(KIT + "well_stone_material.tres"))
	_kit_mesh("stair_up", load(KIT + "ruin_material.tres"))        # đầu dưới hầm cùng chất đá với nhà, mái đền
	# đồ rải ngoài rìa map (builder tự rải bằng MultiMesh, không va chạm)
	for n in ["edge_rock_a", "edge_rock_b", "edge_saguaro_a", "edge_saguaro_b", "step_pillar_a", "step_pillar_b", "step_pillar_c", "step_pillar_s"]:
		_kit_mesh(n, load(KIT + "well_stone_material.tres"))
	# vải rách, dây thừng khu 5
	for n in ["step_deco_a", "step_deco_b", "step_deco_c", "tatter_snag", "rope_mess"]:
		_kit_mesh(n, load(KIT + "tatter_material.tres"))
	# mái nhà khu hầm cuối: Rooftop tự lắp mesh + va chạm
	for n in ["roof_l", "roof_l2", "roof_m", "roof_s", "roof_crack", "roof_crack_high", "roof_high", "roof_temple"]:
		_kit_mesh(n, load(KIT + "ruin_material.tres"))
	# vách có cát tràn: SandFalls tự lắp mesh + vật liệu
	for n in ["fall_cliff_2", "fall_cliff_3"]:
		_kit_mesh(n, null)
	var leaf := stone.duplicate() as StandardMaterial3D        # lá, cỏ là tấm mỏng: thấy cả hai mặt
	leaf.cull_mode = BaseMaterial3D.CULL_DISABLED
	ResourceSaver.save(leaf, KIT + "edge_plant_material.tres")
	for n in ["edge_bush", "edge_bush_dry", "edge_rubble", "edge_agave", "edge_tumble", "edge_tumble_roll"]:
		_kit_mesh(n, load(KIT + "edge_plant_material.tres"))
	quit()


func _kit_mesh(n: String, mat: Material) -> ArrayMesh:
	var src: Node = (load(KIT + n + ".glb") as PackedScene).instantiate()
	var m := (src.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh.duplicate() as ArrayMesh
	src.free()
	m.surface_set_material(0, mat)
	if n.begins_with("step_pillar"):
		m.set_meta(&"outline", _outline(m))
	ResourceSaver.save(m, KIT + n + "_mesh.res", ResourceSaver.FLAG_COMPRESS)
	return load(KIT + n + "_mesh.res")


## Đường viền mặt trên của bệ đá khu 5 (vòng đỉnh ngay dưới mép) – StepPillar dựng va chạm theo đường này
func _outline(m: ArrayMesh) -> PackedVector2Array:
	var seen := {}
	for v: Vector3 in m.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		if v.y < -0.05 and v.y > -0.175:
			var key := roundi(atan2(v.z, v.x) * 200.0)
			if not seen.has(key):
				seen[key] = Vector2(v.x, v.z)
	var ks := seen.keys()
	ks.sort()
	return PackedVector2Array(ks.map(func(q: int) -> Vector2: return seen[q]))


## Xương phơi nắng: kéo màu đỉnh về trắng ngà, vẫn giữ sắc nâu ở chân / khe
func _lighten(src: ArrayMesh, k: float) -> ArrayMesh:
	var a := src.surface_get_arrays(0)
	var c: PackedColorArray = a[Mesh.ARRAY_COLOR]
	for i in c.size():
		c[i] = c[i].lerp(Color(0.88, 0.81, 0.66), k)
	a[Mesh.ARRAY_COLOR] = c
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


func _pack(n: String, mat: Material, solid: bool) -> void:
	var src: Node = (load(KIT + n + ".glb") as PackedScene).instantiate()
	var smi := src.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var mesh := _lighten(smi.mesh as ArrayMesh, 0.62) if solid else (smi.mesh as ArrayMesh).duplicate() as ArrayMesh
	mesh.surface_set_material(0, mat)
	ResourceSaver.save(mesh, KIT + n + "_mesh.res", ResourceSaver.FLAG_COMPRESS)
	mesh = load(KIT + n + "_mesh.res")
	src.free()
	var root := StaticBody3D.new()
	root.name = n.to_pascal_case()
	root.collision_mask = 0
	var mi := MeshInstance3D.new()
	mi.name = "Mesh"
	mi.mesh = mesh
	root.add_child(mi)
	mi.owner = root
	if solid:
		var cs := CollisionShape3D.new()
		cs.name = "Shape"
		cs.shape = mesh.create_trimesh_shape()
		root.add_child(cs)
		cs.owner = root
	else:
		# vành trong cao 0,42 m: từng khối đá, chừa 2 chỗ khối đã đổ (góc 4 và 11 / 14 – trục z đảo chiều khi xuất glTF)
		for i in 14:
			if i in [4, 11]:
				continue
			var a := -TAU * i / 14.0
			var cs := CollisionShape3D.new()
			cs.name = "Stone%d" % i
			var b := BoxShape3D.new()
			b.size = Vector3(0.52, 0.9, 0.98)
			cs.shape = b
			cs.transform = Transform3D(Basis(Vector3.UP, -a), Vector3(cos(a) * 2.36, 0.0, sin(a) * 2.36))
			root.add_child(cs)
			cs.owner = root
		# cát vun quanh vành + tràn qua hai chỗ sụt: tô màu cát của địa hình (SandPit gán lại màu theo nền)
		var ds: Node = (load(KIT + "ancient_well_drift.glb") as PackedScene).instantiate()
		var dm := (ds.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh.duplicate() as ArrayMesh
		ds.free()
		ResourceSaver.save(dm, KIT + "ancient_well_drift_mesh.res", ResourceSaver.FLAG_COMPRESS)
		var di := MeshInstance3D.new()
		di.name = "Drift"
		di.mesh = load(KIT + "ancient_well_drift_mesh.res")
		di.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		di.add_to_group("no_highlight", true)
		root.add_child(di)
		di.owner = root
	var ps := PackedScene.new()
	ps.pack(root)
	print(n, " ", error_string(ResourceSaver.save(ps, OUT + n + ".tscn")))
	root.free()
