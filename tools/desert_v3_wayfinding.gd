class_name DesertV3Wayfinding
extends RefCounted

## Module dẫn đường tự nhiên (Diegetic Wayfinding) và lối tắt Sa Mạc Desert V3:
## - Lối tắt Bờ Đông Sông Bắc: Đụn cát vùi công tắc trên Bờ Đông — thổi bay bằng Quạt rồi giẫm công tắc để cầu phiến đá ngầm trồi lên nối về Ngã Tư & nâng Cầu Sông Bắc
## - Signposts: 5 biển chỉ hướng (mũi tên trỏ +X khi rot_y = 0)
## - MainRouteBanners: 14 cờ dẫn đường dọc hai bên Tuyến Chính
## - OasisForkSoftening: Hàng rào vỡ + đá thấp làm dịu ngã rẽ phải vào Ốc Đảo mà vẫn giữ hành lang >= 5.0m
## - BasinExitTorchTrail: Hàng đuốc dẫn lối ra khỏi Lòng Chảo Tây Bắc bật sáng khi Bánh Xe Hang quay
## - SanctuaryTerrace: Trang trí vành đai Tháp Canh Cổ (Concept C), giữ trống giữa sân & mép Nam thấp <= 2.0m

const BUILDER := preload("res://tools/desert_v3_builder.gd")

const PYRAMID_TORCH_SCENE := preload("res://entities/objects/desert/pyramid_torch.tscn")
const BROKEN_FENCE_SCENE := preload("res://entities/objects/desert/desert_broken_fence.tscn")
const BOULDER_SCENE := preload("res://entities/objects/desert/sandstone_boulder.tscn")
const RUIN_PILLAR_SCENE := preload("res://entities/objects/desert/ruin_pillar.tscn")
const DESERT_PRESSURE_SWITCH_SCENE := preload("res://entities/objects/desert/desert_pressure_switch.tscn")
const DESERT_BLOWABLE_SAND_PILE_SCENE := preload("res://entities/objects/desert/desert_blowable_sand_pile.tscn")
const S_SOURCE_BRIDGE := preload("res://components/puzzle/source_driven_bridge.gd")
const S_MONOLITH_BRIDGE := preload("res://components/puzzle/submerged_monolith_bridge.gd")

const SIGNPOST_SCENE_PATH := "res://entities/objects/desert/desert_signpost.tscn"
const WAYMARKER_BANNER_SCENE_PATH := "res://entities/objects/desert/desert_waymarker_banner.tscn"
const ANUBIS_STATUE_SCENE_PATH := "res://entities/objects/desert/desert_anubis_statue.tscn"
const HIEROGLYPH_STELE_SCENE_PATH := "res://entities/objects/desert/desert_hieroglyph_stele.tscn"
const RUIN_RELIEF_SCENE_PATH := "res://entities/objects/desert/desert_ruin_relief.tscn"

const MAIN_ROUTE_BANNER_COORDS: Array[Vector2] = [
	Vector2(-27.6, 37.6),
	Vector2(-20.4, 37.6),
	Vector2(-16.2, 16.5),
	Vector2(-20.0, 7.0),
	Vector2(-17.5, -9.5),
	Vector2(-21.0, -19.2),
	Vector2(-21.0, -12.8),
	Vector2(-25.5, -43.0),
	Vector2(3.2, -48.2),
	Vector2(10.5, -24.5),
	Vector2(11.5, -15.5),
	Vector2(18.2, -7.2),
	Vector2(18.2, 0.2),
	Vector2(53.5, -8.2),
]

## Hàng đuốc dẫn từ cửa Hang Bắc ra cầu Sông Bắc (bừng sáng khi công tắc trong hang nâng cầu). 12/2026: không đặt
## trên lối cầu thang Đông Bắc (x -39.5..-27, z -48..-42) – 2 đuốc cuối đứng 2 bên chân / đầu thang.
const EXIT_TORCH_COORDS: Array[Vector2] = [
	Vector2(-74.0, -50.0),
	Vector2(-64.0, -48.0),
	Vector2(-54.0, -46.0),
	Vector2(-44.0, -49.6),
	Vector2(-29.0, -41.0),
]

const EXIT_BANNER_TORCH_INDICES: Array[int] = [1, 2, 3]

var _root: Node3D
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

	_build_north_river_shortcut(builder, wf)
	_build_signposts(builder, wf)
	_build_main_route_banners(builder, wf)
	_build_oasis_fork_softening(builder, wf)
	_build_basin_exit_torch_trail(builder, wf, cave_wheel)
	_build_sanctuary_terrace(builder, wf)

	if _root != null:
		wf.owner = _root
		_set_owner_recursive(wf, _root)
	return wf


func _build_north_river_shortcut(builder: Object, wf: Node3D) -> void:
	var sw_pos := _p_at(builder, 6.8, -7.2)
	var north_sw := _pressure_switch(wf, "NorthRiverShortcutSwitch", sw_pos, false)

	var sand_pile := DESERT_BLOWABLE_SAND_PILE_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as StaticBody3D
	sand_pile.name = "NorthRiverShortcutSandPile"
	sand_pile.position = sw_pos
	sand_pile.set("restore_on_reset", false)
	sand_pile.set("block_size", Vector3(1.65, 1.45, 1.65))
	sand_pile.set("visual_scale", Vector3(0.84, 0.88, 0.84))
	if sand_pile.has_method("_ensure_collision_shape"):
		sand_pile.call("_ensure_collision_shape")
	var sand_vis := sand_pile.get_node_or_null("Visuals") as Node3D
	if sand_vis != null:
		sand_vis.scale = Vector3(0.84, 0.88, 0.84)
	_add(wf, sand_pile)
	north_sw.set("blocker_path", north_sw.get_path_to(sand_pile))

	if _root == null:
		return

	var bridges_group := _root.get_node_or_null("Bridges")
	if bridges_group != null:
		var old_cross := bridges_group.get_node_or_null("Bridge_SongBac_Crossroads")
		if old_cross != null:
			bridges_group.remove_child(old_cross)
			old_cross.free()

		var east := Vector3(5.2, 5.0, -5.4)
		var west := Vector3(-7.0, 5.0, 1.4)
		var dir := west - east
		dir.y = 0.0
		var yaw := atan2(-dir.x, -dir.z)
		var bridge_xf := Transform3D(Basis(Vector3.UP, yaw), east)
		var conduit_start_local := bridge_xf.affine_inverse() * sw_pos

		var bridge := S_MONOLITH_BRIDGE.new() as Node3D
		bridge.name = "Bridge_SongBac_Crossroads"
		bridge.position = east
		bridge.rotation.y = yaw
		bridge.set("length", dir.length())
		bridge.set("width", 3.8)
		bridge.set("slab_count", 5)
		bridge.set("conduit_start_local", conduit_start_local)
		bridge.set("use_camera_focus", true)
		bridge.set("rise_message", "Các phiến đá ngầm dưới Sông Bắc đã trồi lên nối về Ngã Tư!")
		_add(bridges_group, bridge)
		bridge.set("source", bridge.get_path_to(north_sw))
		bridge.set("sand_blocker", bridge.get_path_to(sand_pile))

	var north_bridge := _root.get_node_or_null("Bridges/Bridge_SongBac_North")
	if north_bridge != null:
		north_bridge.set_script(S_SOURCE_BRIDGE)
		north_bridge.set("stay_raised", true)
		north_bridge.set("submerged_offset", -1.35)
		north_bridge.set("raise_message", "")
		_set_nodepath_array(north_bridge, "unlock_sources", [north_sw])


func _build_signposts(builder: Object, wf: Node3D) -> void:
	var signposts := _group(wf, "Signposts")
	if _signpost_scene == null:
		return

	# Mũi tên mặc định hướng +X tại rot_y = 0, nên góc xoay là atan2(-dir.z, dir.x)
	for spec in [
		["Sign_SouthRiver", -27.8, 41.2, PI * 0.5],
		["Sign_Crossroads", -19.2, 23.2, atan2(0.76, 0.65)],
		["Sign_NWBasinEntry", -18.8, -12.6, PI],
		["Sign_MountainLake", -10.5, -54.5, 0.0],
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


func _build_sanctuary_terrace(builder: Object, wf: Node3D) -> void:
	# Concept C ("Thánh Đài Cổ Vật") trên ThapCanhCo (h=4, nền phẳng 20m x 15m):
	# Giữ trống giữa sân x in [-28.5..-16.5], z in [-2.0..+7.5] & giữ mép Nam <= 2.0m để camera 40° không bị khuất.
	var terrace := _group(wf, "SanctuaryTerrace")
	var anubis_scene := _load_optional_scene(ANUBIS_STATUE_SCENE_PATH)
	var stele_scene := _load_optional_scene(HIEROGLYPH_STELE_SCENE_PATH)
	var relief_scene := _load_optional_scene(RUIN_RELIEF_SCENE_PATH)

	# 4 đuốc góc sân (cao ~1.8m <= 2.0m, đặt gọn trên mặt phẳng h=4 y=9.0m)
	for torch_spec in [
		["TerraceTorch_NW", -31.2, -3.2],
		["TerraceTorch_NE", -17.0, 1.2],
		["TerraceTorch_SW", -31.2, 8.4],
		["TerraceTorch_SE", -14.8, 8.4],
	]:
		_spawn_torch(terrace, String(torch_spec[0]), _p_at(builder, float(torch_spec[1]), float(torch_spec[2])), true)

	# Tượng Anubis & Bia Chữ Tượng Hình dọc vành Bắc/Tây/Đông (tránh tâm sân [-28.5..-16.5], không đặt mép Nam)
	if anubis_scene != null:
		for spec in [
			["AnubisStatue_NW", -26.8, -3.4, 0.0],
			["AnubisStatue_NE", -18.6, -3.4, 0.0],
		]:
			_spawn_prop(terrace, anubis_scene, String(spec[0]), _p_at(builder, float(spec[1]), float(spec[2])), float(spec[3]))

	if stele_scene != null:
		for spec in [
			["HieroglyphStele_W", -31.0, 0.5, PI * 0.5],
			["HieroglyphStele_E", -15.6, 0.5, -PI * 0.5],
		]:
			_spawn_prop(terrace, stele_scene, String(spec[0]), _p_at(builder, float(spec[1]), float(spec[2])), float(spec[3]))

	# Trụ tàn tích góc Bắc & hai bên sườn (cao 3.55m -> tuyệt đối không đặt ở mép Nam)
	for spec in [
		["RuinPillar_NW", -29.6, -3.4, 0.0],
		["RuinPillar_NE", -17.0, -3.2, 0.0],
		["RuinPillar_W", -31.0, 4.8, 0.3],
		["RuinPillar_E", -15.4, 4.8, -0.3],
	]:
		_spawn_prop(terrace, RUIN_PILLAR_SCENE, String(spec[0]), _p_at(builder, float(spec[1]), float(spec[2])), float(spec[3]))

	# Phù điêu thấp (~1.3m <= 2.0m) viền mép Nam hai bên lối cầu thang & sườn Tây/Đông
	if relief_scene != null:
		for spec in [
			["RuinRelief_SW", -28.4, 8.4, 0.0],
			["RuinRelief_SE", -16.6, 8.4, 0.0],
			["RuinRelief_W", -31.0, -2.0, PI * 0.5],
		]:
			_spawn_prop(terrace, relief_scene, String(spec[0]), _p_at(builder, float(spec[1]), float(spec[2])), float(spec[3]))


func _spawn_prop(parent: Node, scene: PackedScene, prop_name: String, pos: Vector3, yaw: float) -> Node3D:
	var node := scene.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
	node.name = prop_name
	node.position = pos
	node.rotation.y = yaw
	_add(parent, node)
	return node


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


func _pressure_switch(parent: Node, switch_name: String, pos: Vector3, heavy: bool = false) -> Area3D:
	var sw := DESERT_PRESSURE_SWITCH_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Area3D
	sw.name = switch_name
	sw.position = pos
	sw.set("mode", 0)
	sw.set("heavy_only", heavy)
	_add(parent, sw)
	return sw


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
