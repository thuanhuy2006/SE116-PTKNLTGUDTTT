extends SceneTree

## Script bake 2 scene mới khu vực Đền Cổ Phía Bắc từ Blender GLB:
## 1) res://entities/objects/desert/sandstone_temple.tscn (Đền Cổ Pylon Ai Cập + Hành Lang Cột Hoa Sen + Bệ Thờ Nội Điện)
## 2) res://entities/objects/desert/desert_sword_seal.tscn (Trụ Dây Bùa Kiếm Cổ Đại - chỉ chém đứt bằng Kiếm)

const TEMPLE_GLB := "res://assets/models/desert/sandstone_temple/sandstone_temple.glb"
const TEMPLE_OUT := "res://entities/objects/desert/sandstone_temple.tscn"
const TEMPLE_TEX_STONE := "res://assets/models/desert/sandstone_temple/tex_temple_sandstone.png"
const TEMPLE_TEX_DARK := "res://assets/models/desert/sandstone_temple/tex_temple_sandstone_dark.png"
const TEMPLE_TEX_RELIEF := "res://assets/models/desert/sandstone_temple/tex_temple_relief.png"
const TEMPLE_TEX_GOLD := "res://assets/models/desert/sandstone_temple/tex_temple_gold.png"

const SEAL_GLB := "res://assets/models/desert/desert_sword_seal/desert_sword_seal.glb"
const SEAL_OUT := "res://entities/objects/desert/desert_sword_seal.tscn"
const SEAL_SCRIPT := preload("res://entities/objects/desert/desert_sword_seal.gd")
const SEAL_TEX_STONE := "res://assets/models/desert/desert_sword_seal/tex_sword_seal_stone.png"
const SEAL_TEX_CLOTH := "res://assets/models/desert/desert_sword_seal/tex_sword_seal_cloth.png"
const SEAL_TEX_METAL := "res://assets/models/desert/desert_sword_seal/tex_sword_seal_metal.png"


func _initialize() -> void:
	call_deferred("_run")


func _load_tex(path: String) -> Texture2D:
	var tex := ResourceLoader.load(path) as Texture2D
	if tex == null:
		var img := Image.load_from_file(ProjectSettings.globalize_path(path))
		if img != null:
			tex = ImageTexture.create_from_image(img)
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
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var abs_path := ProjectSettings.globalize_path(glb_path)
	if doc.append_from_file(abs_path, state) == OK:
		return doc.generate_scene(state)
	var packed := ResourceLoader.load(glb_path) as PackedScene
	if packed != null:
		return packed.instantiate()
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


## Khối nêm (mặt dốc trơn) thay cho bậc hộp: chân dốc ở `z_low` / `y_low`, đỉnh ở `z_high` / `y_high`. Va chạm bậc hộp
## vuông góc ≥ ~0,2 m chặn Foxy lại (phải nhảy từng bậc) – mọi cầu thang khác trong map (`DesertStair`) cũng là dốc trơn.
func _add_ramp_col(parent: Node, col_name: String, half_w: float, z_low: float, z_high: float, y_low: float, y_high: float, owner_root: Node) -> void:
	var cs := CollisionShape3D.new()
	cs.name = col_name
	var pts := PackedVector3Array()
	for x: float in [-half_w, half_w]:
		pts.append_array([Vector3(x, y_low, z_low), Vector3(x, y_low, z_high), Vector3(x, y_high, z_high)])
	var shape := ConvexPolygonShape3D.new()
	shape.points = pts
	cs.shape = shape
	parent.add_child(cs)
	cs.owner = owner_root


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


func _bake_temple() -> bool:
	var inst := _load_glb_scene(TEMPLE_GLB)
	if inst == null:
		push_error("Không load được GLB Đền Cổ: %s" % TEMPLE_GLB)
		return false

	var meshes := _collect_meshes(inst)
	inst.free()
	if meshes.is_empty():
		push_error("Không tìm thấy MeshInstance3D trong %s" % TEMPLE_GLB)
		return false

	var raw_mesh: Mesh = meshes["SandstoneTemple"]["mesh"] if meshes.has("SandstoneTemple") else meshes.values()[0]["mesh"]

	var mat_stone := _make_tex_mat("mat_temple_sandstone", _load_tex(TEMPLE_TEX_STONE), Color(0.95, 0.90, 0.82), 0.88, 0.0)
	var mat_dark := _make_tex_mat("mat_temple_sandstone_dark", _load_tex(TEMPLE_TEX_DARK), Color(0.92, 0.86, 0.78), 0.90, 0.0)
	var mat_relief := _make_tex_mat("mat_temple_relief", _load_tex(TEMPLE_TEX_RELIEF), Color(0.95, 0.90, 0.82), 0.85, 0.0)
	var mat_gold := _make_tex_mat("mat_temple_gold", _load_tex(TEMPLE_TEX_GOLD), Color(0.96, 0.86, 0.56), 0.36, 0.72)

	var table := {
		"mat_temple_sandstone": mat_stone,
		"mat_temple_sandstone_dark": mat_dark,
		"mat_temple_relief": mat_relief,
		"mat_temple_gold": mat_gold,
	}
	var final_mesh := _rebind_materials_by_table(raw_mesh, table, mat_stone)

	var root_body := StaticBody3D.new()
	root_body.name = "SandstoneTemple"

	var vis := MeshInstance3D.new()
	vis.name = "Visual"
	vis.mesh = final_mesh
	root_body.add_child(vis)
	vis.owner = root_body

	# Colliders rỗng bên trong cho phép Foxy bước lên bậc thang (+Z), đi qua cổng giữa vào sảnh và bước lên bệ thờ (-Z)
	_add_box_col(root_body, "BaseCol", Vector3(0.0, 0.225, -0.875), Vector3(18.40, 0.45, 11.45), root_body)
	# mép trước của đế chừa khoảng giữa cho mặt dốc cầu thang (không thì mép đế nhô lên khỏi dốc, chặn chân)
	_add_box_col(root_body, "BaseFrontCol_W", Vector3(-6.1, 0.225, 5.675), Vector3(6.20, 0.45, 1.65), root_body)
	_add_box_col(root_body, "BaseFrontCol_E", Vector3(6.1, 0.225, 5.675), Vector3(6.20, 0.45, 1.65), root_body)
	_add_box_col(root_body, "UpperFloorCol", Vector3(0.0, 0.675, -0.65), Vector3(17.20, 0.45, 11.00), root_body)
	# 4 bậc thang chính phía Nam (+Z) – mặt dốc trơn
	_add_ramp_col(root_body, "StairRampCol", 3.0, 7.4, 4.84, 0.0, 0.9, root_body)
	# Bệ thờ nội điện (+1.40m) ở phía Bắc (-Z)
	_add_ramp_col(root_body, "AltarRampCol", 1.5, -1.9, -2.71, 0.9, 1.4, root_body)
	_add_box_col(root_body, "AltarCol", Vector3(0.0, 1.15, -3.90), Vector3(3.80, 0.50, 2.40), root_body)
	# 2 Tháp Pylon & Xà cổng (chừa cửa thông thủy rộng 4.7m, cao 6.3m)
	_add_box_col(root_body, "PylonCol_W", Vector3(-5.55, 5.80, 3.10), Vector3(5.60, 10.20, 3.10), root_body)
	_add_box_col(root_body, "PylonCol_E", Vector3(5.55, 5.80, 3.10), Vector3(5.60, 10.20, 3.10), root_body)
	_add_box_col(root_body, "LintelCol", Vector3(0.0, 8.15, 3.10), Vector3(5.40, 1.85, 3.00), root_body)
	# Tường bao 3 mặt Tây, Đông, Bắc
	_add_box_col(root_body, "WallCol_W", Vector3(-7.80, 3.80, -1.75), Vector3(1.10, 5.80, 8.80), root_body)
	_add_box_col(root_body, "WallCol_E", Vector3(7.80, 3.80, -1.75), Vector3(1.10, 5.80, 8.80), root_body)
	_add_box_col(root_body, "WallCol_N", Vector3(0.0, 3.80, -5.65), Vector3(16.70, 5.90, 1.20), root_body)
	# 4 cột Hoa Sen & 2 Obelisk tiền sảnh
	_add_box_col(root_body, "PillarCol_1", Vector3(-4.55, 3.55, -0.45), Vector3(1.30, 5.30, 1.30), root_body)
	_add_box_col(root_body, "PillarCol_2", Vector3(4.55, 3.55, -0.45), Vector3(1.30, 5.30, 1.30), root_body)
	_add_box_col(root_body, "PillarCol_3", Vector3(-4.55, 3.55, -3.25), Vector3(1.30, 5.30, 1.30), root_body)
	_add_box_col(root_body, "PillarCol_4", Vector3(4.55, 3.55, -3.25), Vector3(1.30, 5.30, 1.30), root_body)
	_add_box_col(root_body, "ObeliskCol_W", Vector3(-5.65, 2.50, 5.55), Vector3(1.35, 4.20, 1.35), root_body)
	_add_box_col(root_body, "ObeliskCol_E", Vector3(5.65, 2.50, 5.55), Vector3(1.35, 4.20, 1.35), root_body)

	var ps := PackedScene.new()
	if ps.pack(root_body) != OK:
		root_body.free()
		return false
	if ResourceSaver.save(ps, TEMPLE_OUT) != OK:
		root_body.free()
		return false

	print("✓ Đã bake %s" % TEMPLE_OUT)
	root_body.free()
	return true


func _bake_sword_seal() -> bool:
	var inst := _load_glb_scene(SEAL_GLB)
	if inst == null:
		push_error("Không load được GLB Trụ Dây Bùa Kiếm: %s" % SEAL_GLB)
		return false

	var meshes := _collect_meshes(inst)
	inst.free()
	for req in ["SealPillarBase", "SealWraps", "SealCoreCrystal"]:
		if not meshes.has(req):
			push_error("GLB %s thiếu mesh %s (có: %s)" % [SEAL_GLB, req, str(meshes.keys())])
			return false

	var mat_stone := _make_tex_mat("mat_seal_stone", _load_tex(SEAL_TEX_STONE), Color(0.96, 0.91, 0.83), 0.86, 0.0)
	var mat_dark := _make_tex_mat("mat_seal_stone_dark", _load_tex(SEAL_TEX_STONE), Color(0.70, 0.60, 0.48), 0.90, 0.0)
	var mat_bronze := _make_tex_mat("mat_seal_bronze", _load_tex(SEAL_TEX_METAL), Color(0.98, 0.86, 0.50), 0.34, 0.78)
	var mat_cloth := _make_tex_mat("mat_seal_cloth", _load_tex(SEAL_TEX_CLOTH), Color(0.76, 0.62, 0.48), 0.92, 0.0)
	var mat_core := StandardMaterial3D.new()
	mat_core.resource_name = "mat_seal_core"
	mat_core.albedo_color = Color(0.24, 0.94, 0.80)
	mat_core.roughness = 0.16
	mat_core.metallic = 0.10
	mat_core.emission_enabled = true
	mat_core.emission = Color(0.18, 0.96, 0.82)
	mat_core.emission_energy_multiplier = 2.0

	var mat_thorn := StandardMaterial3D.new()
	mat_thorn.resource_name = "mat_seal_thorn"
	mat_thorn.albedo_color = Color(0.78, 0.66, 0.46)
	mat_thorn.roughness = 0.84
	mat_thorn.metallic = 0.0
	mat_thorn.metallic_specular = 0.20

	var mat_rune := StandardMaterial3D.new()
	mat_rune.resource_name = "mat_seal_rune"
	mat_rune.albedo_color = Color(0.20, 0.88, 0.80)
	mat_rune.roughness = 0.25
	mat_rune.metallic = 0.05
	mat_rune.emission_enabled = true
	mat_rune.emission = Color(0.16, 0.92, 0.82)
	mat_rune.emission_energy_multiplier = 1.2

	var table := {
		"mat_seal_stone": mat_stone,
		"mat_seal_stone_dark": mat_dark,
		"mat_seal_bronze": mat_bronze,
		"mat_seal_cloth": mat_cloth,
		"mat_seal_core": mat_core,
		"mat_seal_thorn": mat_thorn,
		"mat_seal_rune": mat_rune,
	}

	var root_body := StaticBody3D.new()
	root_body.name = "DesertSwordSeal"
	root_body.set_script(SEAL_SCRIPT)
	root_body.collision_layer = 1 | 4
	root_body.collision_mask = 1

	for m_name in ["SealPillarBase", "SealWraps", "SealCoreCrystal"]:
		var mi := MeshInstance3D.new()
		mi.name = m_name
		mi.mesh = _rebind_materials_by_table(meshes[m_name]["mesh"], table, mat_stone)
		mi.transform = meshes[m_name]["transform"]
		root_body.add_child(mi)
		mi.owner = root_body

	var cs := CollisionShape3D.new()
	cs.name = "CollisionShape3D"
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.72
	cyl.height = 3.30
	cs.shape = cyl
	cs.position = Vector3(0.0, 1.65, 0.0)
	root_body.add_child(cs)
	cs.owner = root_body

	var ps := PackedScene.new()
	if ps.pack(root_body) != OK:
		root_body.free()
		return false
	if ResourceSaver.save(ps, SEAL_OUT) != OK:
		root_body.free()
		return false

	print("✓ Đã bake %s" % SEAL_OUT)
	root_body.free()
	return true


func _run() -> void:
	print("=== BẮT ĐẦU BAKE SCENE ĐỀN CỔ & TRỤ DÂY BÙA KIẾM ===")
	var ok1 := _bake_temple()
	var ok2 := _bake_sword_seal()
	if ok1 and ok2:
		print("=== BAKE THÀNH CÔNG CẢ 2 SCENE ===")
		quit(0)
	else:
		push_error("Bake thất bại!")
		quit(1)
