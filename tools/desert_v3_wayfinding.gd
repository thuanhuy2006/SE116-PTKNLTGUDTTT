class_name DesertV3Wayfinding
extends RefCounted

## Module dẫn đường tự nhiên (Diegetic Wayfinding) và 2 lối tắt một chiều cho Sa Mạc Desert V3:
## - Lối tắt #1 (Ốc Đảo -> Cao Nguyên Tàn Tích): Công tắc phía Bắc mở cổng rễ cây có đá chắn hai bên
## - Lối tắt #2 (Bờ Đông Sông Bắc): Công tắc mở đồng thời Cầu Sông Bắc Ngã Tư & Cầu Sông Bắc
## - MainArches: 3 cổng vòm sa thạch định khung các cửa vào Tuyến Chính (+ 2 đuốc cổng Nam)
## - Signposts: 5 biển chỉ hướng (mũi tên trỏ +X khi rot_y = 0)
## - MainRouteBanners: 14 cờ dẫn đường dọc hai bên Tuyến Chính
## - OasisForkSoftening: Hàng rào vỡ + đá thấp làm dịu ngã rẽ phải vào Ốc Đảo mà vẫn giữ hành lang >= 5.0m
## - BasinExitTorchTrail: Hàng đuốc dẫn lối ra khỏi Lòng Chảo Tây Bắc bật sáng khi Bánh Xe Hang quay

const BUILDER := preload("res://tools/desert_v3_builder.gd")

const ARCH_SCENE := preload("res://entities/objects/desert/sandstone_arch.tscn")
const PYRAMID_TORCH_SCENE := preload("res://entities/objects/desert/pyramid_torch.tscn")
const BROKEN_FENCE_SCENE := preload("res://entities/objects/desert/desert_broken_fence.tscn")
const BOULDER_SCENE := preload("res://entities/objects/desert/sandstone_boulder.tscn")
const DESERT_ROOT_GATE_SCENE := preload("res://entities/objects/desert/desert_root_gate.tscn")
const DESERT_PRESSURE_SWITCH_SCENE := preload("res://entities/objects/desert/desert_pressure_switch.tscn")
const S_SOURCE_BRIDGE := preload("res://components/puzzle/source_driven_bridge.gd")

const SIGNPOST_SCENE_PATH := "res://entities/objects/desert/desert_signpost.tscn"
const WAYMARKER_BANNER_SCENE_PATH := "res://entities/objects/desert/desert_waymarker_banner.tscn"

const MAIN_ROUTE_BANNER_COORDS: Array[Vector2] = [
	Vector2(-27.6, 37.6),
	Vector2(-20.4, 37.6),
	Vector2(-16.2, 16.5),
	Vector2(-13.8, 5.0),
	Vector2(-14.8, -6.5),
	Vector2(-21.0, -19.2),
	Vector2(-21.0, -12.8),
	Vector2(-25.5, -43.0),
	Vector2(-16.2, -62.0),
	Vector2(10.5, -24.5),
	Vector2(11.5, -15.5),
	Vector2(18.2, -7.2),
	Vector2(18.2, 0.2),
	Vector2(53.5, -8.2),
]

const EXIT_TORCH_COORDS: Array[Vector2] = [
	Vector2(-74.0, -50.0),
	Vector2(-64.0, -48.0),
	Vector2(-54.0, -46.0),
	Vector2(-44.0, -45.0),
	Vector2(-38.0, -45.0),
	Vector2(-28.0, -45.0),
]

const EXIT_BANNER_TORCH_INDICES: Array[int] = [1, 2, 3, 5]

var _root: Node3D
var _boulder_mesh: Mesh
var _signpost_scene: PackedScene
var _banner_scene: PackedScene


## Dựng toàn bộ node dẫn đường và lối tắt dưới Gameplay/Wayfinding.
func build(builder: Object, root: Node3D, gp: Node3D, cave_wheel: Node) -> Node3D:
	_root = root
	_signpost_scene = _load_optional_scene(SIGNPOST_SCENE_PATH)
	_banner_scene = _load_optional_scene(WAYMARKER_BANNER_SCENE_PATH)

	var parent_gp: Node3D = gp
	if parent_gp == null and _root != null:
		parent_gp = _root.get_node_or_null("Gameplay") as Node3D
		if parent_gp == null:
			parent_gp = _group(_root, "Gameplay")

	var wf := Node3D.new()
	wf.name = "Wayfinding"
	if parent_gp != null:
		_add(parent_gp, wf)
	elif _root != null:
		_add(_root, wf)

	_build_oasis_ruins_shortcut(builder, wf)
	_build_north_river_shortcut(builder, wf)
	_build_main_arches(builder, wf)
	_build_signposts(builder, wf)
	_build_main_route_banners(builder, wf)
	_build_oasis_fork_softening(builder, wf)
	_build_basin_exit_torch_trail(builder, wf, cave_wheel)

	if _root != null:
		wf.owner = _root
		_set_owner_recursive(wf, _root)
	return wf


func _build_oasis_ruins_shortcut(builder: Object, wf: Node3D) -> void:
	# Công tắc đặt ở bờ Bắc (Cao Nguyên Tàn Tích), không thể chạm tới từ phía Nam khi cổng còn đóng
	var sw := _pressure_switch(wf, "OasisRuinsShortcutSwitch", _p_at(builder, 42.5, 6.2), false)
	var gate := _root_gate(
		wf,
		"OasisRuinsShortcutGate",
		_p_at(builder, 42.5, 9.6),
		0.0,
		6.0,
		4.4,
		[sw],
		true,
		true,
		4.2
	)
	gate.set("announce", false)

	# Hai khối đá chặn sườn để bịt kín khe hai bên cổng (x in [36.3..39.5] và [45.5..48.7])
	for spec in [
		["OasisRuinsShortcutGate_FlankL", 37.9, 0.0],
		["OasisRuinsShortcutGate_FlankR", 47.1, PI],
	]:
		_add_shortcut_flank_blocker(wf, String(spec[0]), Vector3(float(spec[1]), 7.0, 9.6), float(spec[2]))


func _build_north_river_shortcut(builder: Object, wf: Node3D) -> void:
	var north_sw := _pressure_switch(wf, "NorthRiverShortcutSwitch", _p_at(builder, 5.5, -6.5), false)
	if _root == null:
		return

	for bridge_path in ["Bridges/Bridge_SongBac_Crossroads", "Bridges/Bridge_SongBac_North"]:
		var bridge := _root.get_node_or_null(bridge_path)
		if bridge == null:
			continue
		bridge.set_script(S_SOURCE_BRIDGE)
		bridge.set("stay_raised", true)
		bridge.set("submerged_offset", -1.35)
		bridge.set("raise_message", "Lối tắt qua Sông Bắc về Ngã Tư đã mở!")
		_set_nodepath_array(bridge, "unlock_sources", [north_sw])


func _build_main_arches(builder: Object, wf: Node3D) -> void:
	var arches := _group(wf, "MainArches")
	for spec in [
		["Arch_SouthRiverNorth", -24.0, 38.2, 0.0],
		["Arch_NWBasinEntry", -20.2, -16.0, PI * 0.5],
		["Arch_RuinsApproach", 17.5, -3.5, PI * 0.5],
	]:
		var arch := ARCH_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
		arch.name = String(spec[0])
		arch.position = _p_at(builder, float(spec[1]), float(spec[2]))
		arch.rotation.y = float(spec[3])
		_add(arches, arch)

	for torch_spec in [
		["Torch_SouthRiverNorth_W", -27.2, 38.8],
		["Torch_SouthRiverNorth_E", -20.8, 38.8],
	]:
		_spawn_torch(arches, String(torch_spec[0]), _p_at(builder, float(torch_spec[1]), float(torch_spec[2])), true)


func _build_signposts(builder: Object, wf: Node3D) -> void:
	var signposts := _group(wf, "Signposts")
	if _signpost_scene == null:
		return

	# Mũi tên mặc định hướng +X tại rot_y = 0, nên góc xoay là atan2(-dir.z, dir.x)
	for spec in [
		["Sign_SouthRiver", -27.8, 41.2, PI * 0.5],
		["Sign_Crossroads", -19.2, 23.2, atan2(0.76, 0.65)],
		["Sign_NWBasinEntry", -18.8, -12.6, PI],
		["Sign_MountainLake", -16.5, -55.5, PI * 0.5],
		["Sign_NorthRiverStop", 11.8, -6.5, 0.0],
	]:
		var sign_node := _signpost_scene.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
		sign_node.name = String(spec[0])
		sign_node.position = _p_at(builder, float(spec[1]), float(spec[2]))
		sign_node.rotation.y = float(spec[3])
		_add(signposts, sign_node)


func _build_main_route_banners(builder: Object, wf: Node3D) -> void:
	var banners := _group(wf, "MainRouteBanners")
	if _banner_scene == null:
		return

	for i in range(MAIN_ROUTE_BANNER_COORDS.size()):
		var pt := MAIN_ROUTE_BANNER_COORDS[i]
		_spawn_banner(banners, "MainBanner_%d" % i, _p_at(builder, pt.x, pt.y))


func _build_oasis_fork_softening(builder: Object, wf: Node3D) -> void:
	var fork := _group(wf, "OasisForkSoftening")

	# Giữ thông thủy hành lang trung tâm z = 42.0 >= 5.0m (mép Bắc z <= 39.3, mép Nam z >= 44.5)
	for fence_spec in [
		["NorthEdgeFence", -16.8, 38.4, 0.12],
		["SouthEdgeFence", -16.6, 45.4, -0.10],
	]:
		var fence := BROKEN_FENCE_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
		fence.name = String(fence_spec[0])
		fence.position = _p_at(builder, float(fence_spec[1]), float(fence_spec[2]))
		fence.rotation.y = float(fence_spec[3])
		fence.scale = Vector3(0.75, 0.72, 0.85)
		_add(fork, fence)

	for boulder_spec in [
		["NorthEdgeBoulder", -15.2, 38.7, 0.45],
		["SouthEdgeBoulder", -15.0, 45.1, -0.60],
	]:
		var boulder := BOULDER_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
		boulder.name = String(boulder_spec[0])
		boulder.position = _p_at(builder, float(boulder_spec[1]), float(boulder_spec[2]))
		boulder.rotation.y = float(boulder_spec[3])
		boulder.scale = Vector3.ONE * 0.58
		_add(fork, boulder)


func _build_basin_exit_torch_trail(builder: Object, wf: Node3D, cave_wheel: Node) -> void:
	var trail := _group(wf, "BasinExitTorchTrail")

	for i in range(EXIT_TORCH_COORDS.size()):
		var pt := EXIT_TORCH_COORDS[i]
		var torch := _spawn_torch(trail, "ExitTorch_%d" % i, _p_at(builder, pt.x, pt.y), false)
		if cave_wheel != null and _shares_ancestor(torch, cave_wheel):
			_set_nodepath_array(torch, "unlock_sources", [cave_wheel])

	if _banner_scene == null:
		return

	for b_idx in range(EXIT_BANNER_TORCH_INDICES.size()):
		var torch_idx := EXIT_BANNER_TORCH_INDICES[b_idx]
		var pt := EXIT_TORCH_COORDS[torch_idx]
		_spawn_banner(trail, "ExitBanner_%d" % b_idx, _p_at(builder, pt.x, pt.y - 1.6))


func _spawn_torch(parent: Node, torch_name: String, pos: Vector3, start_lit: bool) -> StaticBody3D:
	var torch := PYRAMID_TORCH_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as StaticBody3D
	torch.name = torch_name
	torch.position = pos
	torch.set("start_lit", start_lit)
	_add(parent, torch)
	return torch


func _spawn_banner(parent: Node, banner_name: String, pos: Vector3) -> Node3D:
	var banner := _banner_scene.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
	banner.name = banner_name
	banner.position = pos
	_add(parent, banner)
	return banner


func _add_shortcut_flank_blocker(parent: Node, blocker_name: String, pos: Vector3, yaw: float) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = blocker_name
	body.position = pos
	_add(parent, body)

	var cs := CollisionShape3D.new()
	cs.name = "CollisionShape3D"
	var box := BoxShape3D.new()
	box.size = Vector3(3.2, 3.2, 1.8)
	cs.shape = box
	cs.position.y = 1.6
	_add(body, cs)

	var boulder_mesh := _get_boulder_mesh()
	if boulder_mesh != null:
		var vis := MeshInstance3D.new()
		vis.name = "BoulderVisual"
		vis.mesh = boulder_mesh
		vis.rotation.y = yaw
		vis.scale = Vector3(1.15, 1.35, 1.0)
		_add(body, vis)

	return body


func _pressure_switch(parent: Node, switch_name: String, pos: Vector3, heavy: bool = false) -> Area3D:
	var sw := DESERT_PRESSURE_SWITCH_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Area3D
	sw.name = switch_name
	sw.position = pos
	sw.set("mode", 0)
	sw.set("heavy_only", heavy)
	_add(parent, sw)
	return sw


func _root_gate(
	parent: Node,
	gate_name: String,
	pos: Vector3,
	yaw: float,
	width: float,
	height: float,
	sources: Array,
	require_all: bool,
	stay_open: bool,
	open_depth: float = 4.2
) -> Node3D:
	var gate := DESERT_ROOT_GATE_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
	gate.name = gate_name
	gate.position = pos
	gate.rotation.y = yaw
	gate.scale = Vector3(maxf(width, 2.8) / 3.8, maxf(height, 3.6) / 4.06, 1.0)
	gate.set("open_depth", open_depth)
	gate.set("require_all", require_all)
	gate.set("stay_open", stay_open)
	_add(parent, gate)
	_set_nodepath_array(gate, "sources", sources)
	return gate


func _get_boulder_mesh() -> Mesh:
	if _boulder_mesh != null:
		return _boulder_mesh
	var inst := BOULDER_SCENE.instantiate()
	var vis := inst.get_node_or_null("Visual") as MeshInstance3D
	if vis != null:
		_boulder_mesh = vis.mesh
	inst.free()
	return _boulder_mesh


func _load_optional_scene(path: String) -> PackedScene:
	if not ResourceLoader.exists(path):
		return null
	return load(path) as PackedScene


func _p_at(builder: Object, x: float, z: float) -> Vector3:
	if builder != null and builder.has_method("p_at"):
		return builder.call("p_at", x, z)
	return BUILDER.p_at(x, z)


func _group(parent: Node, group_name: String) -> Node3D:
	var g := Node3D.new()
	g.name = group_name
	_add(parent, g)
	return g


func _add(parent: Node, child: Node) -> void:
	parent.add_child(child)
	if _root != null:
		child.owner = _root
		_set_owner_recursive(child, _root)


func _set_owner_recursive(node: Node, owner_node: Node) -> void:
	for c in node.get_children():
		if c.owner == null:
			c.owner = owner_node
		_set_owner_recursive(c, owner_node)


func _set_nodepath_array(target: Node, prop: String, nodes: Array) -> void:
	var paths: Array[NodePath] = []
	for item in nodes:
		if item is NodePath:
			paths.append(item)
		elif item is Node:
			paths.append(target.get_path_to(item))
	target.set(prop, paths)


func _shares_ancestor(a: Node, b: Node) -> bool:
	var ancestors := {}
	var cur := a
	while cur != null:
		ancestors[cur] = true
		cur = cur.get_parent()
	cur = b
	while cur != null:
		if ancestors.has(cur):
			return true
		cur = cur.get_parent()
	return false
