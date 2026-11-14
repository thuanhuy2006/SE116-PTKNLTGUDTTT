class_name RailAssetBuilder
extends RefCounted

## Tạo thư mục asset đường ray chuẩn cho 3 màn Mini Game Đẩy Bóng Qua Ray:
## - res://levels/desert/rail_puzzle/assets/
##   + Đường ray Cố Định (Fixed): straight, curve, dead_end
##   + Đường ray Đêm (Night / TẮT): purple (Màn 1) & pink (Màn 2, 3) straight + curve
##   + Đường ray Ngày (Day / BẬT): orange straight + curve
##   + Trạm xám (gray_station.tscn) & Bệ Đích Đỏ (goal_platform.tscn)

const ASSETS_DIR := "res://levels/desert/rail_puzzle/assets"
const CELL_SIZE := 4.0
const GAUGE_HALF := 0.65
const RAIL_HALF_W := 0.11
const RAIL_H := 0.16

static func build_all() -> Error:
	var abs_dir := ProjectSettings.globalize_path(ASSETS_DIR)
	var mk_err := DirAccess.make_dir_recursive_absolute(abs_dir)
	if mk_err != OK and mk_err != ERR_ALREADY_EXISTS:
		return mk_err

	# 1. Shared Materials
	var mat_fixed := StandardMaterial3D.new()
	mat_fixed.albedo_color = Color(0.30, 0.36, 0.10) # Xanh rêu kim loại như thiết kế web
	mat_fixed.metallic = 0.55
	mat_fixed.roughness = 0.38
	ResourceSaver.save(mat_fixed, ASSETS_DIR + "/mat_rail_fixed.tres")

	var mat_night_purple := StandardMaterial3D.new()
	mat_night_purple.albedo_color = Color(0.55, 0.16, 0.85)
	mat_night_purple.emission_enabled = true
	mat_night_purple.emission = Color(0.50, 0.13, 0.81)
	mat_night_purple.emission_energy_multiplier = 0.85
	ResourceSaver.save(mat_night_purple, ASSETS_DIR + "/mat_rail_night_purple.tres")

	var mat_night_pink := StandardMaterial3D.new()
	mat_night_pink.albedo_color = Color(0.93, 0.28, 0.60)
	mat_night_pink.emission_enabled = true
	mat_night_pink.emission = Color(0.93, 0.28, 0.60)
	mat_night_pink.emission_energy_multiplier = 0.85
	ResourceSaver.save(mat_night_pink, ASSETS_DIR + "/mat_rail_night_pink.tres")

	var mat_day_orange := StandardMaterial3D.new()
	mat_day_orange.albedo_color = Color(0.98, 0.45, 0.09)
	mat_day_orange.emission_enabled = true
	mat_day_orange.emission = Color(0.98, 0.45, 0.09)
	mat_day_orange.emission_energy_multiplier = 0.85
	ResourceSaver.save(mat_day_orange, ASSETS_DIR + "/mat_rail_day_orange.tres")

	var mat_sleeper := StandardMaterial3D.new()
	mat_sleeper.albedo_color = Color(0.38, 0.26, 0.18)
	mat_sleeper.roughness = 0.85
	ResourceSaver.save(mat_sleeper, ASSETS_DIR + "/mat_sleeper.tres")

	var mat_bumper := StandardMaterial3D.new()
	mat_bumper.albedo_color = Color(0.28, 0.16, 0.12)
	mat_bumper.roughness = 0.75
	ResourceSaver.save(mat_bumper, ASSETS_DIR + "/mat_bumper.tres")

	# 2. Shared Meshes (Straight, Smooth Quarter-Circle Curve, Dead-End)
	var mesh_straight := _build_straight_dual_rail_mesh(-CELL_SIZE * 0.5, CELL_SIZE * 0.5)
	ResourceSaver.save(mesh_straight, ASSETS_DIR + "/mesh_rail_straight.res")

	var mesh_curve := _build_nw_curve_dual_rail_mesh()
	ResourceSaver.save(mesh_curve, ASSETS_DIR + "/mesh_rail_curve_nw.res")

	var mesh_dead := _build_straight_dual_rail_mesh(-CELL_SIZE * 0.5, 0.65)
	ResourceSaver.save(mesh_dead, ASSETS_DIR + "/mesh_rail_dead_end.res")

	# Load back saved .tres / .res so PackedScenes reference external assets cleanly (siêu nhẹ!)
	var saved_mat_fixed: Material = load(ASSETS_DIR + "/mat_rail_fixed.tres")
	var saved_mat_purple: Material = load(ASSETS_DIR + "/mat_rail_night_purple.tres")
	var saved_mat_pink: Material = load(ASSETS_DIR + "/mat_rail_night_pink.tres")
	var saved_mat_orange: Material = load(ASSETS_DIR + "/mat_rail_day_orange.tres")
	var saved_mat_sleeper: Material = load(ASSETS_DIR + "/mat_sleeper.tres")
	var saved_mat_bumper: Material = load(ASSETS_DIR + "/mat_bumper.tres")
	var saved_straight: Mesh = load(ASSETS_DIR + "/mesh_rail_straight.res")
	var saved_curve: Mesh = load(ASSETS_DIR + "/mesh_rail_curve_nw.res")
	var saved_dead: Mesh = load(ASSETS_DIR + "/mesh_rail_dead_end.res")

	# 3. Save Prefab Scenes:
	# - Loại 1: Cố định (Fixed)
	_save_straight_scene(ASSETS_DIR + "/rail_fixed_straight.tscn", "RailFixedStraight", saved_straight, saved_mat_fixed, saved_mat_sleeper)
	_save_curve_scene(ASSETS_DIR + "/rail_fixed_curve.tscn", "RailFixedCurve", saved_curve, saved_mat_fixed, saved_mat_sleeper)
	_save_dead_end_scene(ASSETS_DIR + "/rail_fixed_dead_end.tscn", "RailFixedDeadEnd", saved_dead, saved_mat_fixed, saved_mat_sleeper, saved_mat_bumper)

	# - Loại 2: Đêm (Night / TẮT) — Tím (Màn 1) & Hồng (Màn 2, 3)
	_save_straight_scene(ASSETS_DIR + "/rail_night_purple_straight.tscn", "RailNightPurpleStraight", saved_straight, saved_mat_purple, saved_mat_sleeper)
	_save_curve_scene(ASSETS_DIR + "/rail_night_purple_curve.tscn", "RailNightPurpleCurve", saved_curve, saved_mat_purple, saved_mat_sleeper)
	_save_straight_scene(ASSETS_DIR + "/rail_night_pink_straight.tscn", "RailNightPinkStraight", saved_straight, saved_mat_pink, saved_mat_sleeper)
	_save_curve_scene(ASSETS_DIR + "/rail_night_pink_curve.tscn", "RailNightPinkCurve", saved_curve, saved_mat_pink, saved_mat_sleeper)

	# - Loại 3: Ngày (Day / BẬT) — Cam
	_save_straight_scene(ASSETS_DIR + "/rail_day_straight.tscn", "RailDayStraight", saved_straight, saved_mat_orange, saved_mat_sleeper)
	_save_curve_scene(ASSETS_DIR + "/rail_day_curve.tscn", "RailDayCurve", saved_curve, saved_mat_orange, saved_mat_sleeper)

	# - Trạm Xám & Bệ Đích Đỏ
	_save_station_scene(ASSETS_DIR + "/gray_station.tscn")
	_save_goal_scene(ASSETS_DIR + "/goal_platform.tscn")

	print("RailAssetBuilder: Đã tạo xong bộ asset đường ray (Fixed / Night / Day) tại ", ASSETS_DIR)
	return OK


static func _save_straight_scene(path: String, root_name: String, rail_mesh: Mesh, mat: Material, sleeper_mat: Material) -> void:
	var root := Node3D.new()
	root.name = root_name

	var mi := MeshInstance3D.new()
	mi.name = "Rails"
	mi.mesh = rail_mesh
	mi.material_override = mat
	root.add_child(mi)
	mi.owner = root

	var sleeper_box := BoxMesh.new()
	sleeper_box.size = Vector3(1.85, 0.08, 0.36)
	for i in range(4):
		var z_off := -1.5 + float(i) * 1.0
		var sl := MeshInstance3D.new()
		sl.name = "Sleeper_%d" % (i + 1)
		sl.mesh = sleeper_box
		sl.material_override = sleeper_mat
		sl.position = Vector3(0.0, -0.05, z_off)
		root.add_child(sl)
		sl.owner = root

	_pack_and_save(root, path)


static func _save_curve_scene(path: String, root_name: String, rail_mesh: Mesh, mat: Material, sleeper_mat: Material) -> void:
	var root := Node3D.new()
	root.name = root_name

	var mi := MeshInstance3D.new()
	mi.name = "Rails"
	mi.mesh = rail_mesh
	mi.material_override = mat
	root.add_child(mi)
	mi.owner = root

	# 3 tà vẹt xoay theo cung tròn tâm (-2, -2) nối North (0,-2) -> West (-2,0)
	var sleeper_box := BoxMesh.new()
	sleeper_box.size = Vector3(1.85, 0.08, 0.36)
	var center := Vector3(-CELL_SIZE * 0.5, 0.0, -CELL_SIZE * 0.5)
	var radius := CELL_SIZE * 0.5
	for i in range(3):
		var ang := (float(i) + 0.5) / 3.0 * (PI * 0.5)
		var sl := MeshInstance3D.new()
		sl.name = "Sleeper_%d" % (i + 1)
		sl.mesh = sleeper_box
		sl.material_override = sleeper_mat
		sl.position = center + Vector3(cos(ang) * radius, -0.05, sin(ang) * radius)
		sl.rotation.y = -ang
		root.add_child(sl)
		sl.owner = root

	_pack_and_save(root, path)


static func _save_dead_end_scene(path: String, root_name: String, rail_mesh: Mesh, mat: Material, sleeper_mat: Material, bumper_mat: Material) -> void:
	var root := Node3D.new()
	root.name = root_name

	var mi := MeshInstance3D.new()
	mi.name = "Rails"
	mi.mesh = rail_mesh
	mi.material_override = mat
	root.add_child(mi)
	mi.owner = root

	var sleeper_box := BoxMesh.new()
	sleeper_box.size = Vector3(1.85, 0.08, 0.36)
	for i in range(2):
		var z_off := -1.5 + float(i) * 1.1
		var sl := MeshInstance3D.new()
		sl.name = "Sleeper_%d" % (i + 1)
		sl.mesh = sleeper_box
		sl.material_override = sleeper_mat
		sl.position = Vector3(0.0, -0.05, z_off)
		root.add_child(sl)
		sl.owner = root

	var bumper_mesh := BoxMesh.new()
	bumper_mesh.size = Vector3(1.85, 0.45, 0.34)
	var bumper := MeshInstance3D.new()
	bumper.name = "BumperStop"
	bumper.mesh = bumper_mesh
	bumper.material_override = bumper_mat
	bumper.position = Vector3(0.0, 0.16, 0.65)
	root.add_child(bumper)
	bumper.owner = root

	_pack_and_save(root, path)


static func _save_station_scene(path: String) -> void:
	var root := Node3D.new()
	root.name = "GrayStation"

	var base := MeshInstance3D.new()
	base.name = "Base"
	var bm := BoxMesh.new()
	bm.size = Vector3(3.75, 0.16, 3.75)
	base.mesh = bm
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(0.45, 0.45, 0.48)
	bmat.metallic = 0.35
	bmat.roughness = 0.60
	base.material_override = bmat
	root.add_child(base)
	base.owner = root

	var rim := MeshInstance3D.new()
	rim.name = "Socket"
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.0
	cyl.bottom_radius = 1.12
	cyl.height = 0.19
	rim.mesh = cyl
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(0.28, 0.28, 0.32)
	rim.material_override = rmat
	rim.position.y = 0.02
	root.add_child(rim)
	rim.owner = root

	_pack_and_save(root, path)


static func _save_goal_scene(path: String) -> void:
	var root := Node3D.new()
	root.name = "GoalPlatform"

	var base := MeshInstance3D.new()
	base.name = "RedBase"
	var bm := BoxMesh.new()
	bm.size = Vector3(3.75, 0.20, 3.75)
	base.mesh = bm
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(0.92, 0.22, 0.20)
	bmat.emission_enabled = true
	bmat.emission = Color(0.85, 0.18, 0.14)
	bmat.emission_energy_multiplier = 1.15
	base.material_override = bmat
	root.add_child(base)
	base.owner = root

	var cup := MeshInstance3D.new()
	cup.name = "GoalCup"
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.1
	cyl.bottom_radius = 1.22
	cyl.height = 0.24
	cup.mesh = cyl
	var cmat := StandardMaterial3D.new()
	cmat.albedo_color = Color(0.68, 0.12, 0.10)
	cup.material_override = cmat
	cup.position.y = 0.03
	root.add_child(cup)
	cup.owner = root

	_pack_and_save(root, path)


static func _build_straight_dual_rail_mesh(z0: float, z1: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side_x: float in [-GAUGE_HALF, GAUGE_HALF]:
		var p0 := Vector3(side_x, 0.0, z0)
		var p1 := Vector3(side_x, 0.0, z1)
		_add_box_prism(st, p0, p1, Vector3(1, 0, 0), RAIL_HALF_W, RAIL_H * 0.5)
	st.generate_normals()
	return st.commit()


static func _build_nw_curve_dual_rail_mesh() -> ArrayMesh:
	# Cung tròn 90 độ C1-continuous từ Bắc (0, -2) tới Tây (-2, 0), tâm tại (-2, -2)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var center := Vector3(-CELL_SIZE * 0.5, 0.0, -CELL_SIZE * 0.5)
	var mid_r := CELL_SIZE * 0.5
	var segs := 10
	for r_offset: float in [-GAUGE_HALF, GAUGE_HALF]:
		var r := mid_r + r_offset
		for i in range(segs):
			var a0 := float(i) / float(segs) * (PI * 0.5)
			var a1 := float(i + 1) / float(segs) * (PI * 0.5)
			var p0 := center + Vector3(cos(a0) * r, 0.0, sin(a0) * r)
			var p1 := center + Vector3(cos(a1) * r, 0.0, sin(a1) * r)
			var n0 := Vector3(cos(a0), 0.0, sin(a0))
			var n1 := Vector3(cos(a1), 0.0, sin(a1))
			_add_curved_prism_segment(st, p0, p1, n0, n1, RAIL_HALF_W, RAIL_H * 0.5)
	st.generate_normals()
	return st.commit()


static func _add_box_prism(st: SurfaceTool, p0: Vector3, p1: Vector3, right: Vector3, hw: float, hh: float) -> void:
	_add_curved_prism_segment(st, p0, p1, right, right, hw, hh)


static func _add_curved_prism_segment(st: SurfaceTool, p0: Vector3, p1: Vector3, n0: Vector3, n1: Vector3, hw: float, hh: float) -> void:
	var up := Vector3(0.0, hh, 0.0)
	var dn := Vector3(0.0, -hh, 0.0)

	var a_lt := p0 - n0 * hw + up
	var a_rt := p0 + n0 * hw + up
	var a_rb := p0 + n0 * hw + dn
	var a_lb := p0 - n0 * hw + dn

	var b_lt := p1 - n1 * hw + up
	var b_rt := p1 + n1 * hw + up
	var b_rb := p1 + n1 * hw + dn
	var b_lb := p1 - n1 * hw + dn

	# Top
	_tri(st, a_lt, a_rt, b_rt)
	_tri(st, a_lt, b_rt, b_lt)
	# Bottom
	_tri(st, a_lb, b_rb, a_rb)
	_tri(st, a_lb, b_lb, b_rb)
	# Outer / Right side
	_tri(st, a_rt, a_rb, b_rb)
	_tri(st, a_rt, b_rb, b_rt)
	# Inner / Left side
	_tri(st, a_lb, a_lt, b_lt)
	_tri(st, a_lb, b_lt, b_lb)
	# Caps
	_tri(st, a_lt, a_lb, a_rb)
	_tri(st, a_lt, a_rb, a_rt)
	_tri(st, b_rt, b_rb, b_lb)
	_tri(st, b_rt, b_lb, b_lt)


static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)


static func _pack_and_save(node: Node, path: String) -> void:
	var ps := PackedScene.new()
	ps.pack(node)
	ResourceSaver.save(ps, path)
	node.free()
