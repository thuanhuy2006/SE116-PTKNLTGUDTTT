extends SceneTree

## Script bake 2 scene mới khu vực Tiền Sảnh Kim Tự Tháp từ Blender GLB:
## 1) res://entities/objects/desert/pyramid_sphinx.tscn (Tượng Đại Nhân Sư Giza phong hóa nứt vỡ)
## 2) res://entities/objects/desert/pyramid_sealed_door.tscn (Cửa Đá Đôi Phong Ấn + 2 Ổ Khóa + Huy Hiệu + Xích Đồng)

const SPHINX_GLB := "res://assets/models/desert/pyramid_sphinx/pyramid_sphinx.glb"
const SPHINX_OUT := "res://entities/objects/desert/pyramid_sphinx.tscn"
const SPHINX_TEX_LIME := "res://assets/models/desert/pyramid_sphinx/tex_sphinx_limestone.png"
const SPHINX_TEX_BASE := "res://assets/models/desert/pyramid_sphinx/tex_sphinx_base_stone.png"
const SPHINX_TEX_CRACK := "res://assets/models/desert/pyramid_sphinx/tex_sphinx_crack.png"

const DOOR_GLB := "res://assets/models/desert/pyramid_sealed_door/pyramid_sealed_door.glb"
const DOOR_OUT := "res://entities/objects/desert/pyramid_sealed_door.tscn"
const DOOR_SCRIPT := preload("res://entities/objects/desert/pyramid_sealed_door.gd")
const DOOR_TEX_STONE := "res://assets/models/desert/pyramid_sealed_door/tex_door_sandstone.png"
const DOOR_TEX_BRONZE := "res://assets/models/desert/pyramid_sealed_door/tex_door_bronze.png"
const DOOR_TEX_RUNE_OFF := "res://assets/models/desert/pyramid_sealed_door/tex_door_rune_off.png"


func _initialize() -> void:
	call_deferred("_run")


func _load_tex(path: String) -> Texture2D:
	var tex := ResourceLoader.load(path) as Texture2D
	if tex == null:
		push_warning("Không tải được texture %s" % path)
	return tex


func _make_tex_mat(
	mat_name: String,
	tex: Texture2D,
	tint: Color,
	roughness: float,
	metallic: float = 0.0
) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.resource_name = mat_name
	m.albedo_texture = tex
	m.albedo_color = tint
	m.roughness = roughness
	m.metallic = metallic
	m.metallic_specular = 0.35
	return m


func _load_glb_scene(glb_path: String) -> Node:
	var packed := ResourceLoader.load(glb_path) as PackedScene
	if packed != null:
		return packed.instantiate()
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var abs_path := ProjectSettings.globalize_path(glb_path)
	if doc.append_from_file(abs_path, state) == OK:
		return doc.generate_scene(state)
	return null


func _add_box_col(parent: Node, col_name: String, center: Vector3, size: Vector3, owner_root: Node) -> void:
	var cs := CollisionShape3D.new()
	cs.name = col_name
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	cs.position = center
	parent.add_child(cs)
	cs.owner = owner_root


func _set_owner_recursive(node: Node, owner_root: Node) -> void:
	for c in node.get_children():
		c.owner = owner_root
		_set_owner_recursive(c, owner_root)


func _collect_meshes(root_node: Node) -> Dictionary:
	var out: Dictionary = {}
	var queue: Array[Node] = [root_node]
	while not queue.is_empty():
		var cur: Node = queue.pop_front()
		if cur is MeshInstance3D and (cur as MeshInstance3D).mesh != null:
			var mi := cur as MeshInstance3D
			out[mi.name] = {
				"mesh": mi.mesh,
				"transform": mi.transform,
			}
		for c in cur.get_children():
			queue.append(c)
	return out


func _rebind_materials_by_table(mesh: Mesh, table: Dictionary, fallback: Material) -> Mesh:
	var copy := mesh.duplicate(true) as Mesh
	for si in range(copy.get_surface_count()):
		var old_m := copy.surface_get_material(si)
		var m_name := old_m.resource_name if old_m != null else ""
		if table.has(m_name):
			copy.surface_set_material(si, table[m_name])
		else:
			copy.surface_set_material(si, fallback)
	return copy


func _bake_sphinx() -> bool:
	var inst := _load_glb_scene(SPHINX_GLB)
	if inst == null:
		push_error("Không load được GLB Nhân Sư: %s" % SPHINX_GLB)
		return false

	var meshes := _collect_meshes(inst)
	inst.free()

	if meshes.is_empty():
		push_error("Không tìm thấy MeshInstance3D trong %s" % SPHINX_GLB)
		return false

	var raw_mesh: Mesh = null
	if meshes.has("PyramidSphinx"):
		raw_mesh = meshes["PyramidSphinx"]["mesh"]
	else:
		raw_mesh = meshes.values()[0]["mesh"]

	var mat_lime := _make_tex_mat("mat_sphinx_limestone", _load_tex(SPHINX_TEX_LIME), Color(0.95, 0.90, 0.80), 0.92, 0.0)
	var mat_base := _make_tex_mat("mat_sphinx_base_stone", _load_tex(SPHINX_TEX_BASE), Color(0.90, 0.84, 0.74), 0.94, 0.0)
	var mat_crack := _make_tex_mat("mat_sphinx_crack", _load_tex(SPHINX_TEX_CRACK), Color(0.68, 0.54, 0.38), 0.96, 0.0)
	var mat_table := {
		"mat_sphinx_limestone": mat_lime,
		"mat_sphinx_base_stone": mat_base,
		"mat_sphinx_crack": mat_crack,
	}
	var rebound := _rebind_materials_by_table(raw_mesh, mat_table, mat_lime)

	var root := StaticBody3D.new()
	root.name = "PyramidSphinx"
	root.collision_layer = 1
	root.collision_mask = 0

	var vis := MeshInstance3D.new()
	vis.name = "Visual"
	vis.mesh = rebound
	root.add_child(vis)
	vis.owner = root

	# Hộp va chạm 4 phần khớp dáng Nhân Sư (Blender +Y mặt trước -> Godot -Z)
	_add_box_col(root, "ColBase", Vector3(0.0, 0.375, 0.0), Vector3(5.9, 0.75, 15.9), root)
	_add_box_col(root, "ColPaws", Vector3(0.0, 1.50, -5.2), Vector3(4.8, 1.55, 5.4), root)
	_add_box_col(root, "ColBody", Vector3(0.0, 2.50, 2.1), Vector3(4.6, 3.60, 10.6), root)
	_add_box_col(root, "ColHead", Vector3(0.0, 5.40, -2.8), Vector3(4.1, 3.20, 3.4), root)

	var packed := PackedScene.new()
	var err := packed.pack(root)
	var aabb := rebound.get_aabb()
	var surf_cnt := rebound.get_surface_count()
	root.free()

	if err == OK:
		err = ResourceSaver.save(packed, SPHINX_OUT)
	if err != OK:
		push_error("Lưu %s thất bại: %s" % [SPHINX_OUT, error_string(err)])
		return false

	print("✓ Baked %s | surfaces=%d | AABB pos=%s size=%s" % [SPHINX_OUT, surf_cnt, str(aabb.position), str(aabb.size)])
	return true


func _bake_sealed_door() -> bool:
	var inst := _load_glb_scene(DOOR_GLB)
	if inst == null:
		push_error("Không load được GLB Cửa Phong Ấn: %s" % DOOR_GLB)
		return false

	var meshes := _collect_meshes(inst)
	inst.free()

	var required := ["DoorLeaf_Left", "DoorLeaf_Right", "LockGem_Left", "LockGem_Right", "CenterSeal", "SealChains"]
	for req in required:
		if not meshes.has(req):
			push_error("GLB %s thiếu mesh bắt buộc: %s (hiện có: %s)" % [DOOR_GLB, req, str(meshes.keys())])
			return false

	var tex_stone := _load_tex(DOOR_TEX_STONE)
	var tex_bronze := _load_tex(DOOR_TEX_BRONZE)
	var tex_rune_off := _load_tex(DOOR_TEX_RUNE_OFF)

	var mat_stone := _make_tex_mat("mat_door_sandstone", tex_stone, Color(0.95, 0.88, 0.76), 0.88, 0.0)
	var mat_dark := _make_tex_mat("mat_door_sandstone_dark", tex_stone, Color(0.68, 0.56, 0.42), 0.90, 0.0)
	var mat_bronze := _make_tex_mat("mat_door_bronze", tex_bronze, Color(0.92, 0.80, 0.56), 0.42, 0.68)
	var mat_lock_l := _make_tex_mat("mat_lock_rune_left", tex_rune_off, Color(0.55, 0.42, 0.30), 0.45, 0.15)
	var mat_lock_r := _make_tex_mat("mat_lock_rune_right", tex_rune_off, Color(0.55, 0.42, 0.30), 0.45, 0.15)
	var mat_core := _make_tex_mat("mat_center_seal_core", tex_rune_off, Color(0.65, 0.48, 0.32), 0.38, 0.25)

	var mat_table := {
		"mat_door_sandstone": mat_stone,
		"mat_door_sandstone_dark": mat_dark,
		"mat_door_bronze": mat_bronze,
		"mat_lock_rune_left": mat_lock_l,
		"mat_lock_rune_right": mat_lock_r,
		"mat_center_seal_core": mat_core,
	}

	var root := Node3D.new()
	root.name = "PyramidSealedDoor"
	root.set_script(DOOR_SCRIPT)

	var left_pivot := Node3D.new()
	left_pivot.name = "DoorLeftPivot"
	root.add_child(left_pivot)

	var right_pivot := Node3D.new()
	right_pivot.name = "DoorRightPivot"
	root.add_child(right_pivot)

	var _add_part := func(parent: Node, part_name: String, fallback_mat: Material) -> MeshInstance3D:
		var info: Dictionary = meshes[part_name]
		var mi := MeshInstance3D.new()
		mi.name = part_name
		mi.transform = info["transform"]
		mi.mesh = _rebind_materials_by_table(info["mesh"] as Mesh, mat_table, fallback_mat)
		parent.add_child(mi)
		print("  - Door part %s | AABB pos=%s size=%s" % [part_name, str(mi.mesh.get_aabb().position), str(mi.mesh.get_aabb().size)])
		return mi

	_add_part.call(left_pivot, "DoorLeaf_Left", mat_stone)
	_add_part.call(left_pivot, "LockGem_Left", mat_lock_l)
	var light_l := OmniLight3D.new()
	light_l.name = "LockLight_Left"
	light_l.position = Vector3(1.95, 3.65, -1.05)
	light_l.light_color = Color(1.0, 0.66, 0.22)
	light_l.light_energy = 0.0
	light_l.omni_range = 6.5
	light_l.visible = false
	left_pivot.add_child(light_l)

	_add_part.call(right_pivot, "DoorLeaf_Right", mat_stone)
	_add_part.call(right_pivot, "LockGem_Right", mat_lock_r)
	var light_r := OmniLight3D.new()
	light_r.name = "LockLight_Right"
	light_r.position = Vector3(-1.95, 3.65, -1.05)
	light_r.light_color = Color(1.0, 0.66, 0.22)
	light_r.light_energy = 0.0
	light_r.omni_range = 6.5
	light_r.visible = false
	right_pivot.add_child(light_r)

	_add_part.call(root, "CenterSeal", mat_bronze)
	_add_part.call(root, "SealChains", mat_bronze)

	var center_light := OmniLight3D.new()
	center_light.name = "CenterLight"
	center_light.position = Vector3(0.0, 3.65, -1.25)
	center_light.light_color = Color(1.0, 0.78, 0.28)
	center_light.light_energy = 0.0
	center_light.omni_range = 9.0
	center_light.visible = false
	root.add_child(center_light)

	var body := StaticBody3D.new()
	body.name = "Body"
	body.collision_layer = 1
	body.collision_mask = 0
	root.add_child(body)
	_add_box_col(body, "CollisionShape3D", Vector3(0.0, 3.65, 0.0), Vector3(7.8, 7.3, 1.3), root)

	var warn_area := Area3D.new()
	warn_area.name = "WarnArea"
	warn_area.collision_layer = 0
	warn_area.collision_mask = 3
	warn_area.monitorable = false
	root.add_child(warn_area)
	_add_box_col(warn_area, "CollisionShape3D", Vector3(0.0, 2.5, -1.1), Vector3(7.6, 5.0, 2.8), root)

	_set_owner_recursive(root, root)

	var packed := PackedScene.new()
	var err := packed.pack(root)
	root.free()

	if err == OK:
		err = ResourceSaver.save(packed, DOOR_OUT)
	if err != OK:
		push_error("Lưu %s thất bại: %s" % [DOOR_OUT, error_string(err)])
		return false

	print("✓ Baked %s" % DOOR_OUT)
	return true


func _run() -> void:
	var ok1 := _bake_sphinx()
	var ok2 := _bake_sealed_door()
	if not ok1 or not ok2:
		quit(1)
		return
	print("✓ Bake hoàn tất cả 2 scene tiền sảnh Kim Tự Tháp!")
	quit(0)
