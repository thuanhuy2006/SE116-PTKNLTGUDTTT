extends SceneTree

## Công cụ tự động cập nhật Khu vực 3 (R03_ConCat) trong res://levels/desert/desert_region.tscn
## Chạy bằng:
##   godot --headless --path . -s tools/patch_desert_area3.gd

const SCENE_PATH := "res://levels/desert/desert_region.tscn"

const _KIT := preload("res://entities/objects/desert/low_poly_kit.gd")

var _root: Node


func _initialize() -> void:
	print("=== Đang mở và vá Khu vực 3: %s ===" % SCENE_PATH)

	# Các script giải đố nạp qua load() khi SceneTree đã khởi tạo
	var ROOT_GATE_SCRIPT = load("res://components/puzzle/root_gate.gd")
	var STEP_BLOCK_SCRIPT = load("res://components/puzzle/desert_step_block.gd")
	var SOCKET_PLATE_SCRIPT = load("res://components/puzzle/desert_socket_plate.gd")
	var RESET_PEDESTAL_SCRIPT = load("res://components/puzzle/desert_reset_pedestal.gd")
	var BLOWABLE_SAND_SCRIPT = load("res://components/puzzle/blowable_sand_pile.gd")
	var REFLECTOR_BLOCK_SCRIPT = load("res://components/puzzle/desert_reflector_block.gd")
	var PLATE_TARGET_SCRIPT = load("res://components/puzzle/plate_popup_target.gd")

	# Các scene phế tích trang trí Cánh Đông
	var SCENE_RUIN_PILLAR: PackedScene = load("res://entities/objects/desert/ruin_pillar.tscn")
	var SCENE_SANDSTONE_PILLAR: PackedScene = load("res://entities/objects/desert/sandstone_pillar.tscn")
	var SCENE_DESERT_SKULL: PackedScene = load("res://entities/objects/desert/desert_skull.tscn")
	var SCENE_TORN_TENT: PackedScene = load("res://entities/objects/desert/torn_tent_small.tscn")
	var SCENE_CAGUARO: PackedScene = load("res://entities/objects/desert/cactus_saguaro.tscn")
	var SCENE_DEAD_TREE: PackedScene = load("res://entities/objects/desert/dead_tree.tscn")
	var SCENE_BOULDER: PackedScene = load("res://entities/objects/desert/sandstone_boulder.tscn")
	var SCENE_FENCE: PackedScene = load("res://entities/objects/desert/desert_broken_fence.tscn")
	var packed: PackedScene = load(SCENE_PATH)
	if packed == null:
		push_error("FAIL: Không load được PackedScene %s" % SCENE_PATH)
		quit(1)
		return

	_root = packed.instantiate()
	get_root().add_child(_root)

	var r3 := _root.get_node_or_null("Regions/R03_ConCat")
	if r3 == null:
		push_error("FAIL: Không tìm thấy node Regions/R03_ConCat")
		_root.free()
		quit(1)
		return

	# =========================================================================
	# 1. Dọn dẹp các node cũ trong R03_ConCat và RouteWaypoints/NavigationIndicators
	# =========================================================================
	print("[1/5] Dọn dẹp node cũ...")
	var old_to_delete: Array[Node] = []
	for c in r3.get_children():
		var n := c.name
		if n in ["DuneQuicksand_1", "DuneQuicksand_2", "DuneQuicksand_3"]:
			old_to_delete.append(c)
		elif n.begins_with("WestAscentStartTorch") or n.begins_with("EastDescentStartTorch"):
			old_to_delete.append(c)
		elif n.begins_with("EastOneWayStepFence"):
			old_to_delete.append(c)
		elif n in ["Terrace1_BlockPuzzle", "Terrace3_RicochetPuzzle", "EastWingRuins"]:
			old_to_delete.append(c)
		elif n.begins_with("MobSpawn_DuneTerrace1") or n.begins_with("MobSpawn_DuneTerrace3"):
			old_to_delete.append(c)

	for old_node in old_to_delete:
		r3.remove_child(old_node)
		old_node.free()

	# Xóa BlueRoute_RiverToDunes nếu tồn tại
	var blue_wp := _root.get_node_or_null("RouteWaypoints/BlueRoute_RiverToDunes")
	if blue_wp != null:
		blue_wp.get_parent().remove_child(blue_wp)
		blue_wp.free()
		print("  - Đã xóa RouteWaypoints/BlueRoute_RiverToDunes")

	var blue_nav := _root.get_node_or_null("NavigationIndicators/BlueRoute_RiverToDunes")
	if blue_nav != null:
		blue_nav.get_parent().remove_child(blue_nav)
		blue_nav.free()
		print("  - Đã xóa NavigationIndicators/BlueRoute_RiverToDunes")

	# =========================================================================
	# 2. Xây dựng Cánh Đông: EastWingRuins (Thung lũng phế tích & Chặn 2 đầu)
	# =========================================================================
	print("[2/5] Dựng EastWingRuins...")
	var east_ruins := Node3D.new()
	east_ruins.name = "EastWingRuins"
	r3.add_child(east_ruins)

	# a) Chặn đầu Nam-Đông (cầu thang bờ sông x = 49..50, z = 44..49, y = 7..9m)
	var south_blocker := StaticBody3D.new()
	south_blocker.name = "EastSouthBlocker"
	south_blocker.position = Vector3(99.0, 7.0, 93.0)
	south_blocker.collision_layer = 1
	var sb_col := CollisionShape3D.new()
	sb_col.name = "CollisionShape3D"
	var sb_box := BoxShape3D.new()
	sb_box.size = Vector3(8.0, 6.0, 12.0)
	sb_col.shape = sb_box
	sb_col.position = Vector3(0.0, 3.0, 0.0)
	south_blocker.add_child(sb_col)
	east_ruins.add_child(south_blocker)

	# Trang trí rào chắn và đá tảng đầu Nam
	_place_inst(east_ruins, SCENE_BOULDER, "SouthBoulder_1", Vector3(97.5, 7.0, 91.0), 0.3, 1.25)
	_place_inst(east_ruins, SCENE_BOULDER, "SouthBoulder_2", Vector3(100.5, 7.0, 95.0), -0.4, 1.15)
	_place_inst(east_ruins, SCENE_RUIN_PILLAR, "SouthRuinPillar", Vector3(98.0, 7.0, 93.5), 0.1, 1.0)
	_place_inst(east_ruins, SCENE_FENCE, "SouthFence_1", Vector3(97.0, 7.0, 92.0), 1.57, 1.1)
	_place_inst(east_ruins, SCENE_FENCE, "SouthFence_2", Vector3(100.0, 7.0, 94.0), 1.57, 1.1)

	# b) Chặn đầu Bắc-Đông (cầu thang lên Tháp Canh x = 41..42, z = 19, y = 21..23m)
	var north_blocker := StaticBody3D.new()
	north_blocker.name = "EastNorthBlocker"
	north_blocker.position = Vector3(84.0, 21.0, 38.5)
	north_blocker.collision_layer = 1
	var nb_col := CollisionShape3D.new()
	nb_col.name = "CollisionShape3D"
	var nb_box := BoxShape3D.new()
	nb_box.size = Vector3(8.0, 6.0, 8.0)
	nb_col.shape = nb_box
	nb_col.position = Vector3(0.0, 3.0, 0.0)
	north_blocker.add_child(nb_col)
	east_ruins.add_child(north_blocker)

	_place_inst(east_ruins, SCENE_BOULDER, "NorthBoulder_1", Vector3(82.5, 21.0, 38.0), 0.2, 1.2)
	_place_inst(east_ruins, SCENE_BOULDER, "NorthBoulder_2", Vector3(85.5, 21.0, 39.0), -0.5, 1.1)
	_place_inst(east_ruins, SCENE_RUIN_PILLAR, "NorthRuinPillar", Vector3(84.0, 21.0, 38.5), 0.0, 1.05)
	_place_inst(east_ruins, SCENE_FENCE, "NorthFence", Vector3(84.0, 21.0, 38.0), 0.0, 1.1)

	# c) Quần thể phế tích trang trí dọc thung lũng Cánh Đông (x = 72..94, z = 42..96)
	var ruin_items: Array[Array] = [
		[SCENE_RUIN_PILLAR, "ValleyRuinPillar_1", Vector3(78.0, 9.0, 84.0), 0.2, 1.1],
		[SCENE_SANDSTONE_PILLAR, "ValleySandPillar_1", Vector3(86.0, 11.0, 78.0), -0.3, 1.0],
		[SCENE_BOULDER, "ValleyBoulder_1", Vector3(90.0, 11.0, 82.0), 0.5, 1.2],
		[SCENE_TORN_TENT, "ValleyTent_1", Vector3(88.0, 11.0, 86.0), 0.1, 1.0],
		[SCENE_DESERT_SKULL, "ValleySkull_1", Vector3(80.0, 11.0, 76.0), 0.8, 1.0],
		[SCENE_CAGUARO, "ValleySaguaro_1", Vector3(74.0, 11.0, 80.0), 0.0, 1.15],
		[SCENE_DEAD_TREE, "ValleyDeadTree_1", Vector3(84.0, 13.0, 72.0), -0.4, 1.05],
		[SCENE_RUIN_PILLAR, "ValleyRuinPillar_2", Vector3(88.0, 15.0, 64.0), 0.4, 1.0],
		[SCENE_SANDSTONE_PILLAR, "ValleySandPillar_2", Vector3(76.0, 15.0, 66.0), -0.2, 1.05],
		[SCENE_BOULDER, "ValleyBoulder_2", Vector3(82.0, 15.0, 60.0), 0.1, 1.3],
		[SCENE_DESERT_SKULL, "ValleySkull_2", Vector3(84.0, 17.0, 56.0), -0.6, 1.0],
		[SCENE_TORN_TENT, "ValleyTent_2", Vector3(76.0, 17.0, 54.0), 0.3, 1.0],
		[SCENE_CAGUARO, "ValleySaguaro_2", Vector3(90.0, 17.0, 52.0), 0.5, 1.2],
		[SCENE_DEAD_TREE, "ValleyDeadTree_2", Vector3(78.0, 19.0, 48.0), 0.0, 1.0],
		[SCENE_BOULDER, "ValleyBoulder_3", Vector3(86.0, 19.0, 46.0), 0.7, 1.15],
	]
	for item in ruin_items:
		_place_inst(east_ruins, item[0], item[1], item[2], item[3], item[4])

	# =========================================================================
	# 3. Xây dựng Tầng 1 Cánh Tây: Terrace1_BlockPuzzle (y = 9.0 m)
	# =========================================================================
	print("[3/5] Dựng Terrace1_BlockPuzzle...")
	var t1 := Node3D.new()
	t1.name = "Terrace1_BlockPuzzle"
	r3.add_child(t1)

	# a) Cổng đá DuneGate_T1 tại (40.0, 9.0, 89.2) chặn cầu thang x = 19..20, z = 43..44
	var gate_t1 = ROOT_GATE_SCRIPT.new()
	gate_t1.name = "DuneGate_T1"
	gate_t1.position = Vector3(40.0, 9.0, 89.2)
	gate_t1.stay_open = true
	gate_t1.open_depth = 4.2
	gate_t1.require_all = true
	var g1_srcs: Array[NodePath] = [NodePath("../Socket_1Cell"), NodePath("../Socket_2Cell")]
	gate_t1.sources = g1_srcs

	var g1_bars := Node3D.new()
	g1_bars.name = "Bars"
	_build_gate_bars(g1_bars)
	gate_t1.add_child(g1_bars)

	var g1_body := StaticBody3D.new()
	g1_body.name = "Body"
	g1_body.collision_layer = 1
	var g1_col := CollisionShape3D.new()
	g1_col.name = "CollisionShape3D"
	var g1_box := BoxShape3D.new()
	g1_box.size = Vector3(4.1, 3.8, 0.72)
	g1_col.shape = g1_box
	g1_col.position = Vector3(0.0, 1.9, 0.0)
	g1_body.add_child(g1_col)
	gate_t1.add_child(g1_body)
	t1.add_child(gate_t1)

	# 2 trụ đá chắn 2 bên cổng DuneGate_T1 để không lách qua mép cầu thang
	_make_gate_pillar(t1, "GatePillar_T1_L", Vector3(37.45, 9.0, 89.2), 0.0)
	_make_gate_pillar(t1, "GatePillar_T1_R", Vector3(42.55, 9.0, 89.2), PI)

	# b) 2 ổ đá đích Socket_2Cell và Socket_1Cell sát tường Nam-Tây
	var sock2 = SOCKET_PLATE_SCRIPT.new()
	sock2.name = "Socket_2Cell"
	sock2.position = Vector3(41.0, 9.0, 101.0)
	sock2.required_height_cells = 2
	var s2_sibs: Array[NodePath] = [NodePath("../Socket_1Cell")]
	sock2.sibling_sockets = s2_sibs
	sock2.linked_gate = NodePath("../DuneGate_T1")
	t1.add_child(sock2)
	sock2._ready()

	var sock1 = SOCKET_PLATE_SCRIPT.new()
	sock1.name = "Socket_1Cell"
	sock1.position = Vector3(43.0, 9.0, 101.0)
	sock1.required_height_cells = 1
	var s1_sibs: Array[NodePath] = [NodePath("../Socket_2Cell")]
	sock1.sibling_sockets = s1_sibs
	sock1.linked_gate = NodePath("../DuneGate_T1")
	t1.add_child(sock1)
	sock1._ready()

	# c) Gờ đá bậc nhảy RoofStepLedge tại (41.0, 11.0, 103.2), nhô cao tới y = 13.8m
	var roof_ledge := StaticBody3D.new()
	roof_ledge.name = "RoofStepLedge"
	roof_ledge.position = Vector3(41.0, 11.0, 103.2)
	roof_ledge.collision_layer = 1
	var rl_col := CollisionShape3D.new()
	rl_col.name = "CollisionShape3D"
	var rl_box := BoxShape3D.new()
	rl_box.size = Vector3(2.0, 2.8, 1.6)
	rl_col.shape = rl_box
	rl_col.position = Vector3(0.0, 1.4, 0.0)
	roof_ledge.add_child(rl_col)

	var rl_mesh := MeshInstance3D.new()
	rl_mesh.name = "LedgeMesh"
	rl_mesh.mesh = _KIT.box(Vector3(2.0, 2.8, 1.6), Color(0.72, 0.54, 0.32), 0.04, 750)
	rl_mesh.position = Vector3(0.0, 1.4, 0.0)
	roof_ledge.add_child(rl_mesh)
	t1.add_child(roof_ledge)

	# d) 2 khối đá đẩy: Block_1Cell và Block_2Cell
	var block1 = STEP_BLOCK_SCRIPT.new()
	block1.name = "Block_1Cell"
	block1.position = Vector3(49.0, 9.0, 97.0)
	block1.height_cells = 1
	block1.spawn_global_position = Vector3(49.0, 9.0, 97.0)
	t1.add_child(block1)
	block1._ready()

	var block2 = STEP_BLOCK_SCRIPT.new()
	block2.name = "Block_2Cell"
	block2.position = Vector3(41.0, 9.0, 93.0)
	block2.height_cells = 2
	block2.spawn_global_position = Vector3(41.0, 9.0, 93.0)
	t1.add_child(block2)
	block2._ready()

	# e) Vật cản cố định DuneGridBlocker tại (45.0, 9.0, 99.0) và (39.0, 9.0, 97.0)
	_make_grid_blocker(t1, "DuneGridBlocker_1", Vector3(45.0, 9.0, 99.0), Vector3(1.9, 2.0, 1.9), 0.0)
	_make_grid_blocker(t1, "DuneGridBlocker_2", Vector3(39.0, 9.0, 97.0), Vector3(1.9, 2.0, 1.9), 1.92)

	# f) Đụn cát BlowableSandPile tại (41.0, 9.0, 97.0)
	var sand_t1 = BLOWABLE_SAND_SCRIPT.new()
	sand_t1.name = "SandPile_T1"
	sand_t1.position = Vector3(41.0, 9.0, 97.0)
	t1.add_child(sand_t1)
	sand_t1._ready()

	# g) Trụ Reset DesertResetPedestal tại (49.0, 9.0, 101.5)
	var reset_t1 = RESET_PEDESTAL_SCRIPT.new()
	reset_t1.name = "ResetPedestal_T1"
	reset_t1.position = Vector3(49.0, 9.0, 101.5)
	var r1_targets: Array[NodePath] = [NodePath("../Block_1Cell"), NodePath("../Block_2Cell"), NodePath("../SandPile_T1")]
	reset_t1.target_nodes = r1_targets
	t1.add_child(reset_t1)
	reset_t1._ready()

	# =========================================================================
	# 4. Tạo Spawns cho Thềm 2 (Combat Arena 1, y = 13.0 m)
	# =========================================================================
	_make_spawn(r3, "MobSpawn_DuneTerrace1_1", Vector3(42.0, 13.0, 79.0))
	_make_spawn(r3, "MobSpawn_DuneTerrace1_2", Vector3(50.0, 13.0, 77.0))
	_make_spawn(r3, "MobSpawn_DuneTerrace1_3", Vector3(56.0, 13.0, 81.0))

	# =========================================================================
	# 5. Xây dựng Tầng 3 Cánh Tây: Terrace3_RicochetPuzzle (y = 17.0 m)
	# =========================================================================
	print("[4/5] Dựng Terrace3_RicochetPuzzle...")
	var t3 := Node3D.new()
	t3.name = "Terrace3_RicochetPuzzle"
	r3.add_child(t3)

	# a) Cổng đá DuneGate_T3 tại (40.0, 17.0, 57.2) chặn cầu thang x = 19..20, z = 27..28
	var gate_t3 = ROOT_GATE_SCRIPT.new()
	gate_t3.name = "DuneGate_T3"
	gate_t3.position = Vector3(40.0, 17.0, 57.2)
	gate_t3.stay_open = true
	gate_t3.open_depth = 4.2
	gate_t3.require_all = true
	var g3_srcs: Array[NodePath] = [NodePath("../DuneGunPuzzle_T3")]
	gate_t3.sources = g3_srcs

	var g3_bars := Node3D.new()
	g3_bars.name = "Bars"
	_build_gate_bars(g3_bars)
	gate_t3.add_child(g3_bars)

	var g3_body := StaticBody3D.new()
	g3_body.name = "Body"
	g3_body.collision_layer = 1
	var g3_col := CollisionShape3D.new()
	g3_col.name = "CollisionShape3D"
	var g3_box := BoxShape3D.new()
	g3_box.size = Vector3(4.1, 3.8, 0.72)
	g3_col.shape = g3_box
	g3_col.position = Vector3(0.0, 1.9, 0.0)
	g3_body.add_child(g3_col)
	gate_t3.add_child(g3_body)
	t3.add_child(gate_t3)

	_make_gate_pillar(t3, "GatePillar_T3_L", Vector3(37.45, 17.0, 57.2), 0.0)
	_make_gate_pillar(t3, "GatePillar_T3_R", Vector3(42.55, 17.0, 57.2), PI)

	# b) Cụm DuneGunPuzzle_T3 tại (57.0, 17.0, 65.0)
	var gun_puzzle = PLATE_TARGET_SCRIPT.new()
	gun_puzzle.name = "DuneGunPuzzle_T3"
	gun_puzzle.position = Vector3(57.0, 17.0, 65.0)
	gun_puzzle.hidden_y = -2.4
	gun_puzzle.popped_y = 0.0

	var plate_area := Area3D.new()
	plate_area.name = "PlateArea"
	var p_col := CollisionShape3D.new()
	p_col.name = "CollisionShape3D"
	var p_cyl := CylinderShape3D.new()
	p_cyl.radius = 1.2
	p_cyl.height = 0.3
	p_col.shape = p_cyl
	p_col.position = Vector3(0.0, 0.15, 0.0)
	plate_area.add_child(p_col)
	gun_puzzle.add_child(plate_area)

	var target_pillar := StaticBody3D.new()
	target_pillar.name = "TargetPillar"
	target_pillar.position = Vector3(-12.0, 0.0, 0.0) # World: (45.0, 17.0, 65.0)
	var tp_col := CollisionShape3D.new()
	tp_col.name = "CollisionShape3D"
	var tp_cyl := CylinderShape3D.new()
	tp_cyl.radius = 0.5
	tp_cyl.height = 3.0
	tp_col.shape = tp_cyl
	tp_col.position = Vector3(0.0, 1.5, 0.0)
	target_pillar.add_child(tp_col)

	var target_body := AnimatableBody3D.new()
	target_body.name = "TargetBody"
	target_body.collision_layer = 1
	target_body.position.y = -2.4
	var tb_col := CollisionShape3D.new()
	tb_col.name = "CollisionShape3D"
	var tb_sph := SphereShape3D.new()
	tb_sph.radius = 0.65
	tb_col.shape = tb_sph
	tb_col.position = Vector3(0.0, 1.25, 0.0)
	target_body.add_child(tb_col)
	target_pillar.add_child(target_body)
	gun_puzzle.add_child(target_pillar)

	t3.add_child(gun_puzzle)
	gun_puzzle._ready()
	gun_puzzle.call("ensure_desert_visuals")

	# c) Các trụ đá DuneShotBlocker và DuneGridBlocker
	# Chặn đường bắn thẳng từ bục sang bia ngắm
	_make_shot_blocker(t3, "DuneShotBlocker_1", Vector3(51.0, 17.0, 65.0), 0.0)
	_make_shot_blocker(t3, "DuneShotBlocker_2", Vector3(51.0, 17.0, 63.0), 2.1)

	# Trụ cản định hướng lộ trình đẩy gương
	_make_grid_blocker(t3, "DuneGridBlocker_T3_1", Vector3(53.0, 17.0, 59.0), Vector3(1.9, 2.0, 1.9), 0.78)
	_make_grid_blocker(t3, "DuneGridBlocker_T3_2", Vector3(43.0, 17.0, 61.0), Vector3(1.9, 2.0, 1.9), 2.35)

	# d) 2 đụn cát BlowableSandPile
	var sand_t3_1 = BLOWABLE_SAND_SCRIPT.new()
	sand_t3_1.name = "SandPile_T3_1"
	sand_t3_1.position = Vector3(57.0, 17.0, 59.0)
	t3.add_child(sand_t3_1)
	sand_t3_1._ready()

	var sand_t3_2 = BLOWABLE_SAND_SCRIPT.new()
	sand_t3_2.name = "SandPile_T3_2"
	sand_t3_2.position = Vector3(49.0, 17.0, 59.0)
	t3.add_child(sand_t3_2)
	sand_t3_2._ready()

	# e) 2 trụ gương phản xạ 90°
	var ref_sw = REFLECTOR_BLOCK_SCRIPT.new()
	ref_sw.name = "Reflector_SW"
	ref_sw.mirror_variant = "SW"
	ref_sw.position = Vector3(57.0, 17.0, 61.0)
	ref_sw.spawn_global_position = Vector3(57.0, 17.0, 61.0)
	t3.add_child(ref_sw)
	ref_sw._ready()

	var ref_es = REFLECTOR_BLOCK_SCRIPT.new()
	ref_es.name = "Reflector_ES"
	ref_es.mirror_variant = "ES"
	ref_es.position = Vector3(45.0, 17.0, 61.0)
	ref_es.spawn_global_position = Vector3(45.0, 17.0, 61.0)
	t3.add_child(ref_es)
	ref_es._ready()

	# f) Trụ Reset DesertResetPedestal tại (61.0, 17.0, 67.0)
	var reset_t3 = RESET_PEDESTAL_SCRIPT.new()
	reset_t3.name = "ResetPedestal_T3"
	reset_t3.position = Vector3(61.0, 17.0, 67.0)
	var r3_targets: Array[NodePath] = [
		NodePath("../Reflector_SW"),
		NodePath("../Reflector_ES"),
		NodePath("../SandPile_T3_1"),
		NodePath("../SandPile_T3_2")
	]
	reset_t3.target_nodes = r3_targets
	t3.add_child(reset_t3)
	reset_t3._ready()

	# =========================================================================
	# 6. Tạo Spawns cho Thềm 4 (Combat Arena 2, y = 21.0 m)
	# =========================================================================
	_make_spawn(r3, "MobSpawn_DuneTerrace3_1", Vector3(42.0, 21.0, 47.0))
	_make_spawn(r3, "MobSpawn_DuneTerrace3_2", Vector3(50.0, 21.0, 45.0))
	_make_spawn(r3, "MobSpawn_DuneTerrace3_3", Vector3(56.0, 21.0, 49.0))

	# =========================================================================
	# 7. Gán owner và lưu scene
	# =========================================================================
	print("[5/5] Cập nhật owner và lưu PackedScene...")
	_own(r3)

	var new_packed := PackedScene.new()
	var pack_err := new_packed.pack(_root)
	if pack_err != OK:
		push_error("FAIL: Không pack được scene: %s" % error_string(pack_err))
		_root.free()
		quit(1)
		return

	var save_err := ResourceSaver.save(new_packed, SCENE_PATH)
	if save_err != OK:
		push_error("FAIL: Không lưu được scene: %s" % error_string(save_err))
		_root.free()
		quit(1)
		return

	print("=== THÀNH CÔNG: Đã vá và lưu %s! ===" % SCENE_PATH)
	_root.free()
	quit(0)


func _own(node: Node) -> void:
	if node != _root:
		node.owner = _root
	if node.scene_file_path != "" and node != _root:
		return
	for c in node.get_children():
		_own(c)


func _place_inst(parent: Node, scene: PackedScene, n: String, pos: Vector3, yaw: float, scl: float) -> Node:
	var inst: Node3D = scene.instantiate() as Node3D
	inst.name = n
	inst.position = pos
	inst.rotation.y = yaw
	inst.scale = Vector3.ONE * scl
	parent.add_child(inst)
	return inst


func _make_spawn(parent: Node, n: String, pos: Vector3) -> Marker3D:
	var m := Marker3D.new()
	m.name = n
	m.position = pos
	parent.add_child(m)
	return m


func _build_gate_bars(bars_node: Node3D) -> void:
	const GLB_RUIN_GATE := "res://assets/models/puzzles/desert/desert_ruin_gate.glb"
	if ResourceLoader.exists(GLB_RUIN_GATE):
		var gate_scene := load(GLB_RUIN_GATE) as PackedScene
		if gate_scene:
			var inst := gate_scene.instantiate()
			bars_node.add_child(inst)
			return
	var slab := MeshInstance3D.new()
	slab.name = "GateSlab"
	slab.mesh = _KIT.box(Vector3(4.1, 3.8, 0.72), Color(0.72, 0.52, 0.26), 0.03, 801)
	slab.position = Vector3(0.0, 1.9, 0.0)
	bars_node.add_child(slab)


func _make_gate_pillar(parent: Node, n: String, pos: Vector3, rot_y: float = 0.0) -> StaticBody3D:
	const GLB_RUIN_PILLAR := "res://assets/models/puzzles/desert/desert_ruin_pillar.glb"
	var p := StaticBody3D.new()
	p.name = n
	p.position = pos
	p.rotation.y = rot_y
	p.collision_layer = 1

	var col := CollisionShape3D.new()
	col.name = "CollisionShape3D"
	var box := BoxShape3D.new()
	box.size = Vector3(1.36, 4.25, 1.36)
	col.shape = box
	col.position = Vector3(0.0, 2.125, 0.0)
	p.add_child(col)

	if ResourceLoader.exists(GLB_RUIN_PILLAR):
		var p_scene := load(GLB_RUIN_PILLAR) as PackedScene
		if p_scene:
			var inst := p_scene.instantiate()
			p.add_child(inst)
			parent.add_child(p)
			return p

	var mesh := MeshInstance3D.new()
	mesh.name = "PillarMesh"
	mesh.mesh = _KIT.cyl(0.6, 0.7, 4.2, 8, Color(0.65, 0.48, 0.25), 0.03, 802)
	mesh.position = Vector3(0.0, 2.1, 0.0)
	p.add_child(mesh)

	parent.add_child(p)
	return p


func _make_shot_blocker(parent: Node, n: String, pos: Vector3, rot_y: float = 0.0) -> StaticBody3D:
	const GLB_SHOT_BLOCKER := "res://assets/models/puzzles/desert/desert_shot_blocker.glb"
	var sb := StaticBody3D.new()
	sb.name = n
	sb.position = pos
	sb.rotation.y = rot_y
	sb.collision_layer = 1
	sb.add_to_group(&"bullet_blocker", true)

	var col := CollisionShape3D.new()
	col.name = "CollisionShape3D"
	var box := BoxShape3D.new()
	box.size = Vector3(2.0, 3.5, 2.0)
	col.shape = box
	col.position = Vector3(0.0, 1.75, 0.0)
	sb.add_child(col)

	if ResourceLoader.exists(GLB_SHOT_BLOCKER):
		var sb_scene := load(GLB_SHOT_BLOCKER) as PackedScene
		if sb_scene:
			var inst := sb_scene.instantiate()
			sb.add_child(inst)
			parent.add_child(sb)
			return sb

	var mesh := MeshInstance3D.new()
	mesh.name = "BlockerMesh"
	mesh.mesh = _KIT.box(Vector3(2.0, 3.5, 2.0), Color(0.68, 0.50, 0.28), 0.04, 821)
	mesh.position = Vector3(0.0, 1.75, 0.0)
	sb.add_child(mesh)

	parent.add_child(sb)
	return sb


func _make_grid_blocker(parent: Node, n: String, pos: Vector3, sz: Vector3, rot_y: float = 0.0) -> StaticBody3D:
	const GLB_OBSTACLE := "res://assets/models/puzzles/desert/desert_obstacle_block.glb"
	var gb := StaticBody3D.new()
	gb.name = n
	gb.position = pos
	gb.rotation.y = rot_y
	gb.collision_layer = 1

	var col := CollisionShape3D.new()
	col.name = "CollisionShape3D"
	var box := BoxShape3D.new()
	box.size = sz
	col.shape = box
	col.position = Vector3(0.0, sz.y * 0.5, 0.0)
	gb.add_child(col)

	if ResourceLoader.exists(GLB_OBSTACLE):
		var obs_scene := load(GLB_OBSTACLE) as PackedScene
		if obs_scene:
			var inst := obs_scene.instantiate()
			gb.add_child(inst)
			parent.add_child(gb)
			return gb

	var mesh := MeshInstance3D.new()
	mesh.name = "BlockerMesh"
	mesh.mesh = _KIT.box(sz, Color(0.70, 0.52, 0.30), 0.03, 823)
	mesh.position = Vector3(0.0, sz.y * 0.5, 0.0)
	gb.add_child(mesh)

	parent.add_child(gb)
	return gb
