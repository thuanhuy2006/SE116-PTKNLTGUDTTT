extends SceneTree

## Automated Verification Test toàn diện cho Desert Region V3 (Stage 1)
## Kiểm tra địa hình, bố cục, 2 hố quiz ray, Đại Cổng Kim Tự Tháp,
## 11 đấu trường (Stage 1: tạm bỏ Arena02/10/11), 3 Main Puzzles + GDD Puzzle Clusters,
## AncientZipline (Khu 17), 4 khu ẩn vũ khí (Stage 1: tạm bỏ NWLockedZone),
## 17 Reward Vaults, 3 SealWalls và kiểm chứng chống vượt rào 3D Physics Raycast 360°.

const SCENE_PATH := "res://levels/desert/desert.tscn"
const GATE_CTRL_SCRIPT := preload("res://levels/desert/desert_v3_pyramid_gate_controller.gd")

var _builder_cls: GDScript = null
var _tests_passed: int = 0
var _tests_failed: int = 0


func _initialize() -> void:
	call_deferred("_run_tests")


func _assert(condition: bool, message: String) -> void:
	if condition:
		_tests_passed += 1
		print("  ✓ %s" % message)
	else:
		_tests_failed += 1
		push_error("THẤT BẠI: %s" % message)
		print("  ✗ [FAIL] %s" % message)


func _check_box_col(node: Node, min_h: float, label: String) -> void:
	var cs := node.get_node_or_null("CollisionShape3D") as CollisionShape3D if node != null else null
	var ok := node != null and node is StaticBody3D and cs != null and cs.shape is BoxShape3D and (cs.shape as BoxShape3D).size.y >= min_h
	_assert(ok, "%s có StaticBody3D + BoxShape3D (h >= %.1fm)" % [label, min_h])


func _collect_non_barrier_rids(root_node: Node) -> Array[RID]:
	var rids: Array[RID] = []
	var stack: Array[Node] = [root_node]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is CollisionObject3D:
			var nm := n.name
			if (
				nm.begins_with("Chest")
				or nm.begins_with("Seed")
				or nm.begins_with("Amber")
				or nm.ends_with("Chest")
				or nm.ends_with("Seed")
				or n.is_in_group("enemies")
				or n.is_in_group("player")
			):
				rids.append((n as CollisionObject3D).get_rid())
		for c in n.get_children():
			stack.append(c)
	return rids


func _check_chest_clearance(
	space: PhysicsDirectSpaceState3D,
	chest_node: Node3D,
	exclude: Array[RID],
	label: String,
	min_clear: float = 0.35,
	max_dist: float = 1.0
) -> void:
	var origin := chest_node.global_position + Vector3(0.0, 0.65, 0.0)
	var min_hit := INF
	for step in range(36):
		var rad := deg_to_rad(step * 10.0)
		var dir := Vector3(cos(rad), 0.0, sin(rad))
		var q := PhysicsRayQueryParameters3D.create(origin, origin + dir * max_dist)
		q.exclude = exclude
		q.hit_from_inside = true
		q.hit_back_faces = true
		var res := space.intersect_ray(q)
		if not res.is_empty():
			min_hit = minf(min_hit, origin.distance_to(res["position"]))
	var hit_desc := ">= %.2fm" % max_dist if min_hit == INF else "%.2fm" % min_hit
	_assert(
		min_hit >= min_clear,
		"Chest Clearance [%s]: không bị chôn/chồng collider (min_hit=%s >= %.2fm)" % [label, hit_desc, min_clear]
	)


func _probe_perimeter_360(
	space: PhysicsDirectSpaceState3D,
	target_pos: Vector3,
	max_dist: float,
	heights: Array[float],
	exclude: Array[RID],
	label: String,
	min_clear_dist: float = 0.8,
	check_inward: bool = true
) -> void:
	var escaped_outward: Array[String] = []
	var breached_inward: Array[String] = []
	var min_hit := INF
	var max_hit := 0.0

	for dy in heights:
		var origin := target_pos + Vector3(0.0, dy, 0.0)
		for step in range(72):
			var deg := step * 5.0
			var rad := deg_to_rad(deg)
			var dir := Vector3(cos(rad), 0.0, sin(rad))

			var q_out := PhysicsRayQueryParameters3D.create(origin, origin + dir * max_dist)
			q_out.exclude = exclude
			q_out.hit_from_inside = true
			q_out.hit_back_faces = true
			var res_out := space.intersect_ray(q_out)
			if res_out.is_empty():
				escaped_outward.append("dy=%.1f deg=%.0f" % [dy, deg])
			else:
				var d_out: float = origin.distance_to(res_out["position"])
				min_hit = minf(min_hit, d_out)
				max_hit = maxf(max_hit, d_out)

			if check_inward:
				var outside_origin := origin + dir * max_dist
				var q_in := PhysicsRayQueryParameters3D.create(outside_origin, origin)
				q_in.exclude = exclude
				q_in.hit_from_inside = true
				q_in.hit_back_faces = true
				var res_in := space.intersect_ray(q_in)
				if res_in.is_empty() or origin.distance_to(res_in["position"]) < min_clear_dist:
					breached_inward.append("dy=%.1f deg=%.0f" % [dy, deg])

	_assert(
		escaped_outward.is_empty(),
		"Physics 360° Outward [%s]: 0/%d tia thoát (max_hit=%.2fm < %.1fm)%s" % [
			label, 72 * heights.size(), max_hit, max_dist,
			("" if escaped_outward.is_empty() else " | LEAK: %s" % str(escaped_outward.slice(0, 5)))
		]
	)
	_assert(
		min_hit >= min_clear_dist,
		"Physics Clearance [%s]: không bị chôn/chồng collider (min_hit=%.2fm >= %.2fm)" % [label, min_hit, min_clear_dist]
	)
	if check_inward:
		_assert(
			breached_inward.is_empty(),
			"Physics 360° Inward [%s]: 0/%d tia xâm nhập từ ngoài%s" % [
				label, 72 * heights.size(),
				("" if breached_inward.is_empty() else " | BREACH: %s" % str(breached_inward.slice(0, 5)))
			]
		)


func _run_tests() -> void:
	print("==================================================================")
	print("  BẮT ĐẦU KIỂM THỬ TOÀN DIỆN DESERT REGION V3 GAMEPLAY & PHYSICS")
	print("==================================================================")

	var sm := root.get_node_or_null("SaveManager")
	var saved_cleared: Variant = sm.call("get_value", "progress_world", "cleared_nodes", null) if sm != null else null
	var saved_states: Variant = sm.call("get_value", "progress_world", "node_states", null) if sm != null else null
	var saved_chests: Variant = sm.call("get_value", "progress_chests", "opened", null) if sm != null else null
	var saved_amber: Variant = sm.call("get_value", "progress", "amber", null) if sm != null else null
	if sm != null:
		sm.call("set_value", "progress_world", "cleared_nodes", null)
		sm.call("set_value", "progress_world", "node_states", null)
		sm.call("set_value", "progress_chests", "opened", null)
		sm.call("set_value", "progress", "amber", null)

	_builder_cls = ResourceLoader.load("res://tools/desert_v3_builder.gd") as GDScript
	_assert(_builder_cls != null, "Load được DesertV3Builder sau khi Autoload khởi tạo")

	var pck := load(SCENE_PATH) as PackedScene
	_assert(pck != null, "Load được file scene %s" % SCENE_PATH)
	if pck == null:
		if sm != null:
			sm.call("set_value", "progress_world", "cleared_nodes", saved_cleared)
			sm.call("set_value", "progress_world", "node_states", saved_states)
			sm.call("set_value", "progress_chests", "opened", saved_chests)
			sm.call("set_value", "progress", "amber", saved_amber)
		quit(1)
		return

	var scene := pck.instantiate() as Node3D
	_assert(scene != null, "Instantiate thành công scene DesertRegionV3")
	root.add_child(scene)
	for _i in range(6):
		await physics_frame

	# 1. Zero GridMap descendants
	print("\n--- [1/10] Kiểm tra kiến trúc không GridMap ---")
	var gridmaps := scene.find_children("*", "GridMap", true, false)
	_assert(gridmaps.is_empty(), "Scene hoàn toàn không chứa bất kỳ GridMap nào (size = %d)" % gridmaps.size())

	# 2. ForestTerrain & Materials
	print("\n--- [2/10] Kiểm tra ForestTerrain, Chunks & Shaders ---")
	var terrain: Node3D = scene.get_node_or_null("Terrain")
	_assert(terrain != null, "Scene có node Terrain (ForestTerrain)")
	if terrain != null:
		var chunks := terrain.find_children("TerrainChunk_*", "MeshInstance3D", true, false)
		_assert(chunks.size() > 0, "Terrain có %d Chunk MeshInstance3D" % chunks.size())
		var static_bodies := terrain.find_children("*", "StaticBody3D", true, false)
		_assert(static_bodies.size() > 0, "Terrain có %d StaticBody3D collision" % static_bodies.size())
		var mat: Material = terrain.get("material")
		_assert(mat != null and mat is ShaderMaterial, "Terrain sử dụng ShaderMaterial (DesertV3TerrainMaterial)")
		if mat is ShaderMaterial:
			for tex_name in ["sand_tex", "dirt_tex", "paving_tex", "rock_tex"]:
				var tex = (mat as ShaderMaterial).get_shader_parameter(tex_name)
				_assert(tex != null, "ShaderMaterial có texture param: %s" % tex_name)

	# 3. Terrain Heights & Pyramid Summit
	print("\n--- [3/10] Kiểm tra cao độ địa hình & đỉnh Kim Tự Tháp ---")
	var tdata: ForestTerrainData = _builder_cls.call("get_terrain_data") if _builder_cls != null else null
	_assert(tdata != null, "Load được ForestTerrainData nhị phân")
	if tdata != null:
		var q1_h := tdata.height_at(74.0, -28.0)
		_assert(absf(q1_h - 5.8) < 0.05, "Quiz1Pit floor đạt %.2fm (kỳ vọng ~5.8m)" % q1_h)
		var q2_h := tdata.height_at(74.0, 20.0)
		_assert(absf(q2_h - 5.8) < 0.05, "Quiz2Pit floor đạt %.2fm (kỳ vọng ~5.8m)" % q2_h)
		var them_h := tdata.height_at(98.0, -4.0)
		_assert(absf(them_h - 7.0) < 0.1, "ThemKimTuThap đạt %.2fm (kỳ vọng ~7.0m)" % them_h)
		var den_h := tdata.height_at(14.0, -64.0)
		_assert(absf(den_h - 13.0) < 0.1, "DenCoSaThach đạt %.2fm (kỳ vọng ~13.0m)" % den_h)

	var pyramid := scene.get_node_or_null("Buildings/pyramid_stepped_shell") as Node3D
	_assert(pyramid != null, "Scene có pyramid_stepped_shell trong Buildings")
	if pyramid != null:
		_assert(pyramid.global_position.distance_to(Vector3(156.0, 7.0, -4.0)) < 0.2,
			"Kim Tự Tháp 3x đặt tại PYRAMID_POS = (156, 7, -4), hiện tại %s" % str(pyramid.global_position))
		for col_name in ["ColCoreEast", "ColWingNorth", "ColWingSouth", "ColDoorLintel", "ColPylonNorth", "ColPylonSouth", "ColObeliskNorth", "ColObeliskSouth"]:
			_assert(pyramid.get_node_or_null(col_name) != null, "Kim Tự Tháp 3x có collider %s" % col_name)
		_assert(pyramid.get_node_or_null("ColTier3") == null, "Đã thay thế mẫu tháp bậc thang cũ (không còn ColTier3)")
		var p_vis := pyramid.get_node_or_null("Visual") as MeshInstance3D
		if p_vis != null and p_vis.mesh != null:
			var aabb := p_vis.mesh.get_aabb()
			_assert(aabb.size.x >= 76.0 and aabb.size.z >= 74.0 and aabb.size.y >= 44.0,
				"Kim Tự Tháp 3x có kích thước AABB hoành tráng >= (76, 44, 74), thực tế %s" % str(aabb.size))

	# 4. Quiz 1, Quiz 2 Embedded Mode & Initial Locked Barrier
	print("\n--- [4/10] Kiểm tra Quiz 1, Quiz 2 & Đại Cổng khởi đầu khóa ---")
	var quiz1: Node3D = scene.get_node_or_null("Gameplay/Quizzes/Quiz1")
	var quiz2: Node3D = scene.get_node_or_null("Gameplay/Quizzes/Quiz2")
	_assert(quiz1 != null, "Có Gameplay/Quizzes/Quiz1")
	_assert(quiz2 != null, "Có Gameplay/Quizzes/Quiz2")
	_assert(quiz1 != null and bool(quiz1.get("embedded_mode")) == true, "Quiz1 có embedded_mode = true")
	_assert(quiz2 != null and bool(quiz2.get("embedded_mode")) == true, "Quiz2 có embedded_mode = true")

	if quiz1 != null and quiz2 != null:
		for forbidden in ["SunLight", "WorldEnvironment", "SandFloor", "GridLines", "Foxy3D", "PuzzleHUD", "DayNightZone", "SunMoonTotem"]:
			_assert(quiz1.get_node_or_null(forbidden) == null, "Quiz1 embedded đã loại bỏ %s" % forbidden)
			_assert(quiz2.get_node_or_null(forbidden) == null, "Quiz2 embedded đã loại bỏ %s" % forbidden)

	# Chống lỗi chói sáng Editor: toàn bộ DesertRegionV3 chỉ có đúng 1 DirectionalLight3D & 1 WorldEnvironment,
	# và file .tscn thô của Quiz 1/2 không được bake các node standalone này (vì Editor không chạy _ready()).
	var dir_lights := scene.find_children("*", "DirectionalLight3D", true, false)
	var world_envs := scene.find_children("*", "WorldEnvironment", true, false)
	_assert(dir_lights.size() == 1 and dir_lights[0].name == &"Sun",
		"Toàn bộ scene chỉ có đúng 1 DirectionalLight3D (Sun), thực tế = %d" % dir_lights.size())
	_assert(world_envs.size() == 1 and world_envs[0].name == &"WorldEnvironment",
		"Toàn bộ scene chỉ có đúng 1 WorldEnvironment, thực tế = %d" % world_envs.size())
	for qpath in ["res://levels/desert/rail_puzzle/quiz_1.tscn", "res://levels/desert/rail_puzzle/quiz_2.tscn"]:
		var qtxt := FileAccess.get_file_as_string(qpath)
		_assert(
			not qtxt.contains("DirectionalLight3D") and not qtxt.contains("WorldEnvironment") and not qtxt.contains("SandFloor"),
			"%s không bake sẵn DirectionalLight3D/WorldEnvironment/SandFloor gây chói sáng trong Editor" % qpath
		)

	# Đã gỡ bỏ hoàn toàn DayNightZone cho 2 hố Quiz & dùng công tắc xoay đường ray cục bộ RailSwitch
	_assert(scene.get_node_or_null("Gameplay/Quizzes/Quiz1Zone") == null and scene.get_node_or_null("Gameplay/Quizzes/Quiz2Zone") == null,
		"Đã gỡ bỏ Quiz1Zone và Quiz2Zone (không còn cơ chế Ngày/Đêm cho rail_puzzle)")
	if quiz1 != null and quiz2 != null:
		var sw1 := quiz1.get_node_or_null("RailSwitch") as StaticBody3D
		var sw2 := quiz2.get_node_or_null("RailSwitch") as StaticBody3D
		_assert(sw1 != null and sw1.has_method("on_tail_hit"), "Quiz1 có công tắc xoay ray cục bộ RailSwitch")
		_assert(sw2 != null and sw2.has_method("on_tail_hit"), "Quiz2 có công tắc xoay ray cục bộ RailSwitch")

		var q1_ball := quiz1.get_node_or_null("PuzzleBall")
		var q2_ball := quiz2.get_node_or_null("PuzzleBall")
		_assert(q1_ball != null and q1_ball.get("current_grid") == Vector2i(8, 1),
			"Quiz1/PuzzleBall nhận đúng ô lưới cục bộ (8, 1) tại tọa độ thế giới mới (%s)" % str(q1_ball.get("current_grid") if q1_ball else null))
		_assert(q2_ball != null and q2_ball.get("current_grid") == Vector2i(9, 1),
			"Quiz2/PuzzleBall nhận đúng ô lưới cục bộ (9, 1) tại tọa độ thế giới mới (%s)" % str(q2_ball.get("current_grid") if q2_ball else null))

		var q1_mgr := quiz1.get_node_or_null("RailManager")
		var q2_mgr := quiz2.get_node_or_null("RailManager")
		var dn := scene.get_tree().root.get_node_or_null("DayNight")
		var dn_before := bool(dn.get("is_night")) if dn != null else false
		if sw1 != null and q1_mgr != null and q2_mgr != null:
			var q1_mode_before := bool(q1_mgr.get("is_orange_mode"))
			var q2_mode_before := bool(q2_mgr.get("is_orange_mode"))
			sw1.call("on_tail_hit", sw1.global_position + Vector3(0.0, 0.0, 1.0), false)
			_assert(bool(q1_mgr.get("is_orange_mode")) == (not q1_mode_before),
				"Đánh Quiz1/RailSwitch đảo trạng thái đường ray cục bộ Quiz 1")
			_assert(bool(q2_mgr.get("is_orange_mode")) == q2_mode_before,
				"Đánh Quiz1/RailSwitch KHÔNG làm đảo trạng thái đường ray của Quiz 2")
			if dn != null:
				_assert(bool(dn.get("is_night")) == dn_before,
					"Đánh Quiz1/RailSwitch KHÔNG làm đổi Ngày/Đêm toàn map")

		# Đẩy thử Quiz1/PuzzleBall & bấm Reset: bóng phải ở nguyên trong hố (không bị văng khỏi map)
		if q1_ball != null and q1_mgr != null:
			q1_mgr.call("set_rail_mode", true, false)
			var orig_spd := float(q1_ball.get("roll_speed"))
			q1_ball.set("roll_speed", 80.0)
			var pushed_q1 := bool(q1_ball.call("try_push_from_player", (q1_ball as Node3D).global_position + Vector3(1.5, 0.0, 0.0)))
			_assert(pushed_q1, "Đẩy được Quiz1/PuzzleBall theo Ray Cam sang Trạm (7, 3)")
			if pushed_q1:
				await (q1_ball as PuzzleBall).reached_station
				await process_frame
			var station_world: Vector3 = (q1_ball as Node3D).global_position
			_assert(q1_ball.get("current_grid") == Vector2i(7, 3) and station_world.distance_to(Vector3(79.0, 6.46, -32.0)) < 0.15,
				"Quiz1/PuzzleBall sau khi lăn dừng đúng trạm (7, 3) trong hố tại (79.0, 6.46, -32.0), thực tế %s" % str(station_world))
			var q1_reset := quiz1.get_node_or_null("ResetPedestal")
			if q1_reset != null:
				q1_reset.call("on_tail_hit", (q1_reset as Node3D).global_position + Vector3(0.0, 0.0, 1.0), false)
			_assert(q1_ball.get("current_grid") == Vector2i(8, 1) and (q1_ball as Node3D).global_position.distance_to(Vector3(81.0, 6.46, -36.0)) < 0.15,
				"ResetPedestal đưa Quiz1/PuzzleBall về đúng ô (8, 1) trong hố (81.0, 6.46, -36.0)")
			q1_ball.set("roll_speed", orig_spd)
			q1_mgr.call("set_rail_mode", false, false)

	# Các node cũ của Đại Cổng, bão cát, đuốc brazier, tượng cũ và 2 đuốc Tây phải được gỡ bỏ hoàn toàn
	_assert(scene.get_node_or_null("Gameplay/Quizzes/PyramidApproachGrandGate") == null,
		"Đã gỡ bỏ PyramidApproachGrandGate (VisualArch, PyramidApproachBarrier, PyramidSandstormBarrier)")
	_assert(scene.get_node_or_null("Gameplay/Quizzes/Quiz1SolvedBrazier") == null and scene.get_node_or_null("Gameplay/Quizzes/Quiz2SolvedBrazier") == null,
		"Đã gỡ bỏ Quiz1SolvedBrazier và Quiz2SolvedBrazier")
	for old_st in ["ForecourtStatue_NW", "ForecourtStatue_SW", "ForecourtStatue_NE", "ForecourtStatue_SE", "ForecourtTorch_WN", "ForecourtTorch_WS"]:
		_assert(scene.get_node_or_null("Gameplay/Quizzes/PyramidForecourtDecor/" + old_st) == null,
			"Đã gỡ bỏ prop tiền sảnh cũ %s" % old_st)

	# 2 ngọn đuốc sát Kim Tự Tháp vẫn được giữ lại
	_assert(scene.get_node_or_null("Gameplay/Quizzes/PyramidForecourtDecor/ForecourtTorch_EN") != null
		and scene.get_node_or_null("Gameplay/Quizzes/PyramidForecourtDecor/ForecourtTorch_ES") != null,
		"Giữ lại 2 ngọn đuốc sát lối vào Kim Tự Tháp (ForecourtTorch_EN & ForecourtTorch_ES)")

	# 2 Tượng Đại Nhân Sư Giza hai bên tiền sảnh
	var sphinx_n: Node3D = scene.get_node_or_null("Gameplay/Quizzes/PyramidForecourtDecor/PyramidSphinx_North")
	var sphinx_s: Node3D = scene.get_node_or_null("Gameplay/Quizzes/PyramidForecourtDecor/PyramidSphinx_South")
	_assert(sphinx_n != null and sphinx_s != null, "Có đủ PyramidSphinx_North và PyramidSphinx_South hai bên tiền sảnh")
	for sp_pair in [["PyramidSphinx_North", sphinx_n], ["PyramidSphinx_South", sphinx_s]]:
		var sp_name: String = sp_pair[0]
		var sp_node: Node3D = sp_pair[1]
		if sp_node != null:
			_assert(absf(sp_node.rotation.y - PI * 0.5) < 0.05, "%s quay mặt hướng Tây (-X) chào người chơi" % sp_name)
			_assert(sp_node.scale.is_equal_approx(Vector3.ONE * 1.5), "%s phóng to 1.5x (%s)" % [sp_name, str(sp_node.scale)])
			for col_n in ["ColBase", "ColBody", "ColPaws", "ColHead"]:
				_assert(sp_node.get_node_or_null(col_n) != null, "%s có collider %s" % [sp_name, col_n])

	# Cửa Đá Đôi Phong Ấn ngay lối vào Kim Tự Tháp
	var sealed_door: Node3D = scene.get_node_or_null("Gameplay/Quizzes/PyramidSealedDoor")
	_assert(sealed_door != null, "Có PyramidSealedDoor ngay lối vào Kim Tự Tháp")
	_assert(sealed_door != null and bool(sealed_door.get("is_open")) == false, "PyramidSealedDoor ban đầu ở trạng thái ĐÓNG KHÓA")
	_assert(sealed_door != null and bool(sealed_door.get("lock1_lit")) == false and bool(sealed_door.get("lock2_lit")) == false,
		"PyramidSealedDoor ban đầu cả 2 ổ khóa đều TẮT")
	var door_body_col := sealed_door.get_node_or_null("Body/CollisionShape3D") as CollisionShape3D if sealed_door != null else null
	_assert(door_body_col != null and not door_body_col.disabled, "PyramidSealedDoor Body/CollisionShape3D đang BẬT chặn lối vào")
	if sealed_door != null and sealed_door.has_method("get_lock_world_pos"):
		var lp1: Vector3 = sealed_door.call("get_lock_world_pos", 1)
		var lp2: Vector3 = sealed_door.call("get_lock_world_pos", 2)
		_assert(lp1.z < -4.0 and lp2.z > -4.0,
			"Vị trí 2 ổ khóa đúng cánh Bắc (Quiz 1 z=%.2f < -4) và cánh Nam (Quiz 2 z=%.2f > -4)" % [lp1.z, lp2.z])

	# 5. 3D Physics Anti-Bypass Raycast Verification (PHẢI chạy TRƯỚC khi mở bất kỳ cổng nào!)
	print("\n--- [5/10] Kiểm tra 3D Physics Anti-Bypass Raycast 360° (Trước khi mở cổng) ---")
	_verify_physics_anti_bypass(scene)

	# 6. Runtime Behavioral Test: Giải Quiz 1 -> Thắp sáng ổ khóa 1; Giải Quiz 2 -> Thắp sáng ổ khóa 2 & Trượt mở cửa đôi!
	print("\n--- [6/10] Runtime Test: Kích hoạt Quiz 1 & Quiz 2 -> Thắp sáng 2 ổ khóa & Mở Cửa Đá Đôi ---")
	var ctrl: Node3D = scene.get_node_or_null("Gameplay/Quizzes/PyramidGateController")
	_assert(ctrl != null, "Có DesertV3PyramidGateController")
	_assert(GATE_CTRL_SCRIPT.HOLD_UNLOCK_SEQUENCE >= 3.5 and GATE_CTRL_SCRIPT.HOLD_SINGLE_LOCK >= 1.2 and GATE_CTRL_SCRIPT.FIREBALL_FLIGHT_TIME > 0.5,
		"Controller giữ camera trọn cảnh mở cửa 2/2 (hold=%.2fs, fireball=%.2fs)" % [GATE_CTRL_SCRIPT.HOLD_UNLOCK_SEQUENCE, GATE_CTRL_SCRIPT.FIREBALL_FLIGHT_TIME])

	if ctrl != null and quiz1 != null and quiz2 != null and sealed_door != null:
		var light_l := sealed_door.get_node_or_null("DoorLeftPivot/LockLight_Left") as OmniLight3D
		var light_r := sealed_door.get_node_or_null("DoorRightPivot/LockLight_Right") as OmniLight3D
		var center_seal := sealed_door.get_node_or_null("CenterSeal") as Node3D
		var seal_chains := sealed_door.get_node_or_null("SealChains") as Node3D
		var left_pivot := sealed_door.get_node_or_null("DoorLeftPivot") as Node3D
		var right_pivot := sealed_door.get_node_or_null("DoorRightPivot") as Node3D
		_assert(light_l != null and not light_l.visible and light_r != null and not light_r.visible,
			"Đèn 2 ổ khóa ban đầu TẮT")

		# Kích hoạt giải Quiz 1
		quiz1.set("is_on", true)
		quiz1.emit_signal("puzzle_solved")
		for _f in range(3):
			await process_frame

		_assert(bool(ctrl.get("quiz1_solved")) == true, "Controller ghi nhận quiz1_solved = true")
		_assert(bool(ctrl.get("quiz2_solved")) == false, "Controller ghi nhận quiz2_solved vẫn là false")
		_assert(bool(ctrl.get("gate_unlocked")) == false, "Cửa Kim Tự Tháp vẫn KHÓA khi mới giải 1/2 Quiz")
		_assert(bool(sealed_door.get("lock1_lit")) == true and bool(sealed_door.get("lock2_lit")) == false,
			"Ổ khóa 1 (Trái/Bắc) đã THẮP SÁNG, ổ khóa 2 vẫn TẮT")
		_assert(light_l != null and light_l.visible and light_r != null and not light_r.visible,
			"Đèn LockLight_Left đã BẬT, LockLight_Right vẫn TẮT")
		_assert(bool(sealed_door.get("is_open")) == false, "PyramidSealedDoor vẫn ĐÓNG khi mới 1/2 Quiz")

		# Kích hoạt giải Quiz 2
		quiz2.set("is_on", true)
		quiz2.emit_signal("puzzle_solved")
		for _f in range(5):
			await process_frame

		_assert(bool(ctrl.get("quiz2_solved")) == true, "Controller ghi nhận quiz2_solved = true")
		_assert(bool(ctrl.get("gate_unlocked")) == true, "Controller ghi nhận gate_unlocked = true (2/2)")
		_assert(bool(ctrl.get("is_on")) == true, "Controller is_on = true")
		_assert(bool(sealed_door.get("lock2_lit")) == true and light_r != null and light_r.visible,
			"Ổ khóa 2 (Phải/Nam) và LockLight_Right đã THẮP SÁNG")
		_assert(bool(sealed_door.get("is_open")) == true, "PyramidSealedDoor ĐÃ MỞ!")
		_assert(center_seal != null and not center_seal.visible and seal_chains != null and not seal_chains.visible,
			"Huy hiệu CenterSeal & xích đồng SealChains đã tan biến sau khi mở khóa")
		_assert(left_pivot != null and left_pivot.position.x >= 3.5 and right_pivot != null and right_pivot.position.x <= -3.5,
			"Hai cánh cửa trượt mở dạt sang Trái (x=%.2f) & Phải (x=%.2f)" % [left_pivot.position.x if left_pivot else 0.0, right_pivot.position.x if right_pivot else 0.0])
		_assert(door_body_col != null and door_body_col.disabled, "Collision cửa đá đã TẮT cho phép đi vào hầm Kim Tự Tháp")

	# 7. All 16 SealedChest Vaults & 3 Enclosed SealWalls (đã bỏ SummitBossVault & WatchtowerCache)
	print("\n--- [7/10] Kiểm tra 16 SealedChest Vaults & 3 Enclosed SealWalls ---")
	_verify_vaults_and_seals(scene)

	# 8. All 5 GDD Puzzle Clusters (AncientZipline đã gỡ bỏ cùng tháp cũ)
	print("\n--- [8/10] Kiểm tra 5 GDD Puzzle Clusters & Quảng Trường Sa Mạc ---")
	await _verify_five_gdd_clusters(scene)

	# 9. All 11 Arenas (Stage 3) + NextMapPortalGoal trong cửa hầm Kim Tự Tháp + reward_gates unlock
	print("\n--- [9/10] Kiểm tra tất cả 11 Arenas (Stage 3), Wave1/2, NextMapPortalGoal & reward_gates ---")
	await _verify_all_11_arenas(scene)

	# 10. Main Puzzles (Puzzle01..03), Secret Areas, Packed Colliders, Player, HUD, Checkpoints, HintStones, KillZone
	print("\n--- [10/10] Kiểm tra MainPuzzles 1..3, SecretAreas, Colliders, Player & HUD ---")
	await _verify_legacy_main_puzzles_and_core_nodes(scene)

	# 12. Secret02 Arena Wall Ring, South Gate, NW Target, Relocated Chest_Crossroads & Gun-Through-Breach E2E
	await _verify_secret02_arena_puzzle(scene)

	# 13. Rào vô hình DesertBorder & WaterKillZone Instant Respawn
	await _verify_border_walls_and_water_kill_zone(scene, tdata)

	# 15. Wayfinding, DrawBridge Sông Bắc, Concept C SanctuaryTerrace & BasinExitTorchTrail
	await _verify_wayfinding_and_shortcuts(scene, tdata)

	root.remove_child(scene)
	scene.queue_free()
	for _i in range(4):
		await process_frame

	# 14. Regression Test ArenaEncounter: hạ Elite (SandstormWraith / DuneCobra) trước quái triệu hồi
	await _verify_arena_summon_regression(pck)

	if sm != null:
		sm.call("set_value", "progress_world", "cleared_nodes", saved_cleared)
		sm.call("set_value", "progress_world", "node_states", saved_states)
		sm.call("set_value", "progress_chests", "opened", saved_chests)
		sm.call("set_value", "progress", "amber", saved_amber)

	# Tổng kết
	print("==================================================================")
	print("  KẾT QUẢ KIỂM THỬ: %d Passed, %d Failed" % [_tests_passed, _tests_failed])
	print("==================================================================")

	if _tests_failed > 0:
		print(">>> CÓ TEST THẤT BẠI! <<<")
		quit(1)
	else:
		print(">>> TẤT CẢ KIỂM THỬ DESERT V3 ĐỀU THÀNH CÔNG (PASSED)! <<<")
		quit(0)


func _verify_physics_anti_bypass(scene: Node3D) -> void:
	var space_state := scene.get_world_3d().direct_space_state
	_assert(space_state != null, "Lấy được PhysicsDirectSpaceState3D từ scene")
	if space_state == null:
		return

	var exclude := _collect_non_barrier_rids(scene)
	var sa := scene.get_node_or_null("Gameplay/SecretAreas")
	var mp := scene.get_node_or_null("Gameplay/MainPuzzles")
	var ar := scene.get_node_or_null("Gameplay/Arenas")
	var probe_heights: Array[float] = [0.8, 2.2]

	# Stage 1: Tạm bỏ NWLockedZone physics raycasts trong lúc vẽ lại Vùng Trũng Tây-Bắc, sẽ bật lại ở Stage 3

	# Secret01 & Secret03 trước khi phá khóa (kín 360° ở độ cao đi bộ 0.8m; vách Nam hạ thấp <= 2.2m theo quy tắc camera)
	var walk_heights: Array[float] = [0.8]
	var secret_probes := [
		["Secret01_Chest", sa.get_node_or_null("Secret01_HammerCliffGrotto/Chest_S01") as Node3D, 14.0],
		["Secret03_Chest", sa.get_node_or_null("Secret03_GunLakeTargetIsland/Chest_S03") as Node3D, 14.0],
	]
	for sp in secret_probes:
		var node: Node3D = sp[1]
		_assert(node != null, "Tồn tại %s cho physics probe" % sp[0])
		if node != null:
			_probe_perimeter_360(space_state, node.global_position, float(sp[2]), walk_heights, exclude, sp[0], 0.8, true)

	# AqueductNorthCave trước khi mở cổng: kín 360° ở cả [0.8m, 2.2m] (0/72 tia thoát)
	var aq_cave_chest := mp.get_node_or_null("Cluster4_NorthDamAndFalls/AqueductGunPuzzle/Chest_AqueductGunPuzzle") as Node3D if mp else null
	_assert(aq_cave_chest != null, "Tồn tại AqueductNorthCave_Chest cho physics probe")
	if aq_cave_chest != null:
		_probe_perimeter_360(space_state, aq_cave_chest.global_position, 14.0, probe_heights, exclude, "AqueductNorthCave_Chest", 0.8, true)

	# Secret02 trước khi mở cổng: bậu dưới [0..0.78m] và dầm trên [2.18..4.20m] kín 360° (chừa khe bắn đạn SE ở y~1.0m)
	var s02_chest_probe := sa.get_node_or_null("Secret02_FanBuriedOasisVault/Chest_S02") as Node3D if sa else null
	_assert(s02_chest_probe != null, "Tồn tại Secret02_Chest cho physics probe")
	if s02_chest_probe != null:
		var s02_heights: Array[float] = [0.45, 2.45]
		_probe_perimeter_360(space_state, s02_chest_probe.global_position, 14.0, s02_heights, exclude, "Secret02_Chest_ArenaRing", 0.8, true)

	# Secret04: đáy hầm khóa kín 360° ở [0.8, 2.2], rương đặt trên bệ CryptPlinth cao >= 11.8m
	_probe_perimeter_360(space_state, Vector3(40.0, 7.0, -30.5), 14.0, probe_heights, exclude, "Secret04_FloorCenter", 0.8, true)
	var s04_chest := sa.get_node_or_null("Secret04_HammerAndFanRuinsCrypt/Chest_S04") as Node3D if sa else null
	_assert(
		s04_chest != null and s04_chest.global_position.y >= 11.8,
		"Secret04_Chest nằm trên bệ CryptPlinth cao >= 11.8m (y=%.2fm)" % (s04_chest.global_position.y if s04_chest != null else -999.0)
	)

	# PyramidSealedDoor + vỏ Kim Tự Tháp 3x: chặn kín lối vào & bịt 360° quanh NextMapPortalGoal (115, 7, -4) trước khi mở khóa
	var q_entry := PhysicsRayQueryParameters3D.create(Vector3(108.0, 8.5, -4.0), Vector3(115.0, 8.5, -4.0))
	q_entry.exclude = exclude
	var res_entry := space_state.intersect_ray(q_entry)
	var hit_x: float = (res_entry["position"] as Vector3).x if not res_entry.is_empty() else -999.0
	_assert(not res_entry.is_empty() and hit_x >= 112.4 and hit_x <= 114.0,
		"Physics Doorway [PyramidSealedDoor]: tia đi bộ vào cửa hầm bị chặn tại cửa (x=%.2fm)" % hit_x)
	_probe_perimeter_360(space_state, Vector3(115.0, 7.0, -4.0), 18.0, probe_heights, exclude, "PyramidTombPortal_Locked", 0.8, true)

	var c3_p := mp.get_node_or_null("Cluster3_SongNam") if mp else null
	var falls_p := mp.get_node_or_null("Cluster4_NorthDamAndFalls/ThacNuocDenPuzzle") if mp else null
	var aq_p := mp.get_node_or_null("Cluster4_NorthDamAndFalls/AqueductGunPuzzle") if mp else null
	var fan_p := mp.get_node_or_null("Cluster4_NorthDamAndFalls/BasinFanBrazierPuzzle") if mp else null

	# Tất cả 16 Reward Vaults (đã bỏ SummitBossVault, Arena07Vault, WatchtowerCache & Arena13Vault): rương tồn tại & thông thoáng vật lý
	var vault_chests := [
		["AoLangArenaVault_Vault", ar.get_node_or_null("Chest_AoLangArena") if ar else null],
		["TempleSanctum_Vault", mp.get_node_or_null("Puzzle03_TempleTorchHieroglyph/Chest_TempleSanctum") if mp else null],
		["BasinArenaVault_Vault", ar.get_node_or_null("Chest_BasinArena") if ar else null],
		["BanditVault_Vault", ar.get_node_or_null("Chest_BanditVault") if ar else null],
		["TempleCourtyard_Vault", ar.get_node_or_null("Chest_Arena04") if ar else null],
		["RuinsArena_Vault", ar.get_node_or_null("Chest_Arena05") if ar else null],
		["ConCatPuzzle_Vault", mp.get_node_or_null("Cluster2_ConCat/ConCatTerracePuzzle/ConCatPuzzleChest") if mp else null],
		["SongNam_Vault", c3_p.get_node_or_null("Chest_SongNamWheel") if c3_p else null],
		["Falls_Vault", falls_p.get_node_or_null("Chest_FallsPuzzle") if falls_p else null],
		["AqueductVault_Vault", aq_p.get_node_or_null("Chest_AqueductGunPuzzle") if aq_p else null],
		["AqueductSideVault_Vault", aq_p.get_node_or_null("Chest_AqueductSide") if aq_p else null],
		["BasinFanVault_Vault", fan_p.get_node_or_null("Chest_BasinFanPuzzle") if fan_p else null],
		["Arena08Vault_Vault", ar.get_node_or_null("Chest_Arena08") if ar else null],
		["Arena09Vault_Vault", ar.get_node_or_null("Chest_Arena09") if ar else null],
		["Arena12Vault_Vault", ar.get_node_or_null("Chest_Arena12") if ar else null],
		["ZiplineSquareVault_Vault", ar.get_node_or_null("ZiplineSquareChest") if ar else null],
	]
	_assert(vault_chests.size() == 16, "Kiểm tra đủ 16 Reward Vault chests (đã bỏ WatchtowerCache & Arena13Vault)")
	for vc in vault_chests:
		var chest_node := vc[1] as Node3D
		_assert(chest_node != null, "Tồn tại rương trong %s" % vc[0])
		if chest_node != null:
			_check_chest_clearance(space_state, chest_node, exclude, vc[0], 0.35, 1.0)


func _verify_vaults_and_seals(scene: Node3D) -> void:
	var mp := scene.get_node_or_null("Gameplay/MainPuzzles")
	var ar := scene.get_node_or_null("Gameplay/Arenas")
	var sa := scene.get_node_or_null("Gameplay/SecretAreas")
	var c3 := mp.get_node_or_null("Cluster3_SongNam") if mp else null
	var falls := mp.get_node_or_null("Cluster4_NorthDamAndFalls/ThacNuocDenPuzzle") if mp else null
	var aq := mp.get_node_or_null("Cluster4_NorthDamAndFalls/AqueductGunPuzzle") if mp else null
	var fan := mp.get_node_or_null("Cluster4_NorthDamAndFalls/BasinFanBrazierPuzzle") if mp else null
	var c5 := mp.get_node_or_null("Cluster5_RuinsAndZipline") if mp else null

	var sealed_vaults := [
		[ar.get_node_or_null("AoLangArenaVault_Vault") if ar else null, ar.get_node_or_null("Chest_AoLangArena") if ar else null],
		[mp.get_node_or_null("Puzzle03_TempleTorchHieroglyph/TempleSanctum_Vault") if mp else null, mp.get_node_or_null("Puzzle03_TempleTorchHieroglyph/Chest_TempleSanctum") if mp else null],
		[ar.get_node_or_null("BasinArenaVault_Vault") if ar else null, ar.get_node_or_null("Chest_BasinArena") if ar else null],
		[ar.get_node_or_null("BanditVault_Vault") if ar else null, ar.get_node_or_null("Chest_BanditVault") if ar else null],
		[ar.get_node_or_null("TempleCourtyardVault_Vault") if ar else null, ar.get_node_or_null("Chest_Arena04") if ar else null],
		[ar.get_node_or_null("RuinsArenaVault_Vault") if ar else null, ar.get_node_or_null("Chest_Arena05") if ar else null],
		[mp.get_node_or_null("Cluster2_ConCat/ConCatTerracePuzzle/ConCatPuzzle_Vault") if mp else null, mp.get_node_or_null("Cluster2_ConCat/ConCatTerracePuzzle/ConCatPuzzleChest") if mp else null],
		[c3.get_node_or_null("SongNamVault_Vault") if c3 else null, c3.get_node_or_null("Chest_SongNamWheel") if c3 else null],
		[falls.get_node_or_null("FallsVault_Vault") if falls else null, falls.get_node_or_null("Chest_FallsPuzzle") if falls else null],
		[aq.get_node_or_null("AqueductSideVault_Vault") if aq else null, aq.get_node_or_null("Chest_AqueductSide") if aq else null],
		[fan.get_node_or_null("BasinFanVault_Vault") if fan else null, fan.get_node_or_null("Chest_BasinFanPuzzle") if fan else null],
		[ar.get_node_or_null("Arena08Vault_Vault") if ar else null, ar.get_node_or_null("Chest_Arena08") if ar else null],
		[ar.get_node_or_null("Arena09Vault_Vault") if ar else null, ar.get_node_or_null("Chest_Arena09") if ar else null],
		[ar.get_node_or_null("Arena12Vault_Vault") if ar else null, ar.get_node_or_null("Chest_Arena12") if ar else null],
		[ar.get_node_or_null("ZiplineSquareVault_Vault") if ar else null, ar.get_node_or_null("ZiplineSquareChest") if ar else null],
	]
	_assert(sealed_vaults.size() == 15, "Kiểm tra đủ 15 SealedChest Reward Vaults (đã bỏ WatchtowerCache, SummitBossVault, RuinsSanctumChest, Puzzle01 & Arena13Vault)")
	for pair in sealed_vaults:
		var v: Node = pair[0]
		var ch: Node = pair[1]
		_assert(v != null, "Vault Plinth tồn tại: %s" % (v.name if v != null else "null"))
		if v != null:
			_assert(v.get_node_or_null("Plinth") != null, "%s có Plinth" % v.name)
			for old_obs in ["RockFlankL", "RockFlankR", "BackWall", "LeftWall", "RightWall"]:
				_assert(v.get_node_or_null(old_obs) == null, "%s đã bỏ rào cổng rời %s" % [v.name, old_obs])
		_assert(
			ch != null and bool(ch.get("is_locked")) == true and ch.get_node_or_null("SealVisual") != null,
			"SealedChest %s khởi đầu BỊ PHONG ẤN (is_locked=true) và có SealVisual" % (ch.name if ch != null else "null")
		)

	# Các cổng đứng giữa đồng trống dễ đi vòng đều đã được gỡ bỏ
	var removed_open_gates := [
		scene.get_node_or_null("Gameplay/Quizzes/PyramidApproachGrandGate/GrandGate_SealWalls"),
		ar.get_node_or_null("TempleApproachGate") if ar else null,
		ar.get_node_or_null("EastAvenueGate") if ar else null,
		c3.get_node_or_null("SouthRiverEastGate") if c3 else null,
		falls.get_node_or_null("TempleFallsSealGate") if falls else null,
		falls.get_node_or_null("TempleFallsPurpleGate") if falls else null,
		c5.get_node_or_null("ZiplineExitSealGate") if c5 else null,
		c5.get_node_or_null("ZiplineExitPurpleGate") if c5 else null,
	]
	for rg in removed_open_gates:
		_assert(rg == null, "Đã gỡ bỏ cổng đứng lẻ dễ đi vòng: %s" % (rg.name if rg != null else "removed"))

	# Giữ lại 3 cụm SealWalls tại miệng các khu ẩn hẻm núi kín: Secret01, 03, 04 (Stage 1: tạm bỏ NWLockedZone); Secret02 dùng ArenaWalls
	var seals := [
		[sa.get_node_or_null("Secret01_HammerCliffGrotto/Secret01Mouth_SealWalls") if sa else null, 1.8],
		[sa.get_node_or_null("Secret03_GunLakeTargetIsland/Secret03Mouth_SealWalls") if sa else null, 1.8],
		[sa.get_node_or_null("Secret04_HammerAndFanRuinsCrypt/Secret04Mouth_SealWalls") if sa else null, 1.8],
	]
	_assert(seals.size() == 3, "Stage 1: Kiểm tra đủ 3 cụm SealWalls hẻm núi/hầm kín")
	for sinfo in seals:
		var sw: Node = sinfo[0]
		var mh: float = sinfo[1]
		_assert(sw != null, "SealWalls tồn tại: %s" % (sw.name if sw != null else "null"))
		if sw != null:
			_check_box_col(sw.get_node_or_null("FlankWallL"), mh, "%s/FlankWallL" % sw.name)
			_check_box_col(sw.get_node_or_null("FlankWallR"), mh, "%s/FlankWallR" % sw.name)
			_assert(sw.get_node_or_null("MouthHeader") == null, "%s không có MouthHeader che camera" % sw.name)

	var s02_arena := sa.get_node_or_null("Secret02_FanBuriedOasisVault/ArenaWalls") if sa else null
	_assert(s02_arena != null, "Secret02 có ArenaWalls thay thế tường núi")
	if s02_arena != null:
		for req_node in [
			"Wall_SE_Shoulder", "Wall_SE_BrokenCorner", "Wall_SE_EastShoulder",
			"Wall_NE_EastShoulder", "Wall_NE_Corner", "Wall_NE_NorthShoulder",
			"Wall_NW_NorthShoulder", "Wall_NW_Corner", "Wall_NW_WestShoulder",
			"Wall_SW_WestShoulder", "Wall_SW_Corner", "Wall_SW_Shoulder",
			"Wall_North_Straight", "Wall_East_Straight", "Wall_West_Straight",
			"GatePillar_W", "GatePillar_E",
			"Prop_WeaponRack", "Prop_CrossedSpears", "Prop_HornedSkull", "Prop_DryBones_SW", "Prop_DryBones_NE",
		]:
			_assert(s02_arena.get_node_or_null(req_node) != null, "Secret02/ArenaWalls có %s" % req_node)

	# Stage 1: Tạm bỏ NWLockedZone (LockGate_Gun, LockGate_Final) trong lúc vẽ lại Vùng Trũng Tây-Bắc, sẽ bật lại ở Stage 3


func _verify_five_gdd_clusters(scene: Node3D) -> void:
	var mp := scene.get_node_or_null("Gameplay/MainPuzzles")
	var arenas_node := scene.get_node_or_null("Gameplay/Arenas")

	# Cluster 1: Ao Làng (bỏ Ngày/Đêm & đảo; chỉ giữ bến gỗ + cảnh quan không tương tác) & Hồ Ốc Đảo
	var c1 := mp.get_node_or_null("Cluster1_AoLangHoOcDao") if mp else null
	_assert(c1 != null, "Có Cluster1_AoLangHoOcDao")
	var ao := c1.get_node_or_null("AoLangPuzzle") if c1 else null
	_assert(ao != null and ao.get_node_or_null("AoLangPier") != null,
		"Cluster 1: AoLangPier tồn tại")
	for removed_ao in [
		"AoLangZone", "AoLangSunMoonTotem", "AoLangIslandChest", "AoLangIslandSeed",
		"AoLangLotus_1", "AoLangLotus_2", "AoLangLotus_3", "AoLangLotus_Night",
	]:
		_assert(ao == null or ao.get_node_or_null(removed_ao) == null,
			"Cluster 1: Đã gỡ bỏ %s khỏi AoLangPuzzle" % removed_ao)
	var terrain_c1 := scene.get_node_or_null("Terrain")
	var tdata_c1: Resource = terrain_c1.get("data") as Resource if terrain_c1 != null else null
	var ao_center_y: float = float(tdata_c1.call("height_at", -94.5, 38.5)) if tdata_c1 != null else 999.0
	_assert(ao_center_y < 2.5,
		"Cluster 1: Tâm Ao Làng (-94.5, 38.5) là mặt nước mở (không còn đảo giữa hồ, h=%.2fm)" % ao_center_y)
	var batched_decor := scene.get_node_or_null("Decor/Batched")
	var lotus_mm_ok := false
	var lily_mm_ok := false
	if batched_decor != null:
		for bm in batched_decor.get_children():
			if bm is MultiMeshInstance3D:
				var mmi := bm as MultiMeshInstance3D
				var mm := mmi.multimesh
				if mm != null and mm.instance_count > 0 and mm.buffer.size() > 0:
					if String(mmi.name).begins_with("desert_lotus_"):
						lotus_mm_ok = true
					elif String(mmi.name).begins_with("oasis_water_lily_patch_"):
						lily_mm_ok = true
	_assert(lotus_mm_ok and lily_mm_ok,
		"Cluster 1: Decor/Batched chứa MultiMeshInstance3D đầy buffer cho desert_lotus (%s) & oasis_water_lily_patch (%s)" % [str(lotus_mm_ok), str(lily_mm_ok)])
	var ho := c1.get_node_or_null("HoOcDaoPuzzle") if c1 else null
	_assert(ho != null and ho.get_node_or_null("OasisIslandChest") != null and ho.get_node_or_null("OasisIslandSeed") != null,
		"Cluster 1: OasisIslandChest & OasisIslandSeed tồn tại")
	if ho != null:
		var isl_chest := ho.get_node_or_null("OasisIslandChest") as Node3D
		_assert(isl_chest.global_position.distance_to(Vector3(27.0, 3.0, 48.0)) < 0.5,
			"Cluster 1: OasisIslandChest đặt trên đảo trung tâm mới ~(27, 3, 48)")
		for removed_n in ["OasisSunMoonTotem", "OasisStone_W1", "OasisStone_N1", "OasisCrumble_E1", "OasisParkour_Crates2", "OasisParkour_Plank3", "OasisParkour_Crates3", "OasisParkour_Plank4"]:
			_assert(ho.get_node_or_null(removed_n) == null, "Cluster 1: Đã gỡ bỏ node không còn dùng %s" % removed_n)
		for pk_name in ["OasisParkour_Plank1", "OasisParkour_Crates1", "OasisParkour_Plank2"]:
			var pk_n := ho.get_node_or_null(pk_name)
			var pk_cs := pk_n.get_node_or_null("CollisionShape3D") as CollisionShape3D if pk_n != null else null
			_assert(pk_n is StaticBody3D and pk_cs != null and pk_cs.shape != null,
				"Cluster 1: Bệ parkour %s là StaticBody3D có CollisionShape3D" % pk_name)

	# Cluster 2: Cồn Cát (Quicksand, Sokoban 7x5 giới hạn viền + 8 chướng ngại đá + Quạt thổi cát)
	var c2 := mp.get_node_or_null("Cluster2_ConCat") if mp else null
	_assert(c2 != null and c2.get_node_or_null("ConCatGeyser_RidgeLift") == null and c2.get_node_or_null("ConCatGeyser_SpineBoost") == null and c2.get_node_or_null("ConCatQuicksand_1") != null,
		"Cluster 2: đã xóa 2 cột cát gần Làng và giữ ConCatQuicksand_1")
	var ct := c2.get_node_or_null("ConCatTerracePuzzle") if c2 else null
	_assert(ct != null and ct.get_node_or_null("ConCatReflector_SW") == null and ct.get_node_or_null("ConCatGunPopup") == null
		and ct.get_node_or_null("ConCatShotBlocker_1") == null and ct.get_node_or_null("ConCatShotBlocker_2") == null,
		"Cluster 2: đã bỏ toàn bộ cơ quan Súng (Reflector_SW, ConCatGunPopup, ShotBlocker_1/2)")

	var border_frame := ct.get_node_or_null("ConCatBorderFrame") if ct else null
	var obstacles := ct.get_node_or_null("ConCatObstacles") if ct else null
	_assert(border_frame != null, "Cluster 2: có viền đá hình chữ nhật ConCatBorderFrame")
	if border_frame != null:
		for b_part in ["BorderNorth", "BorderSouth", "BorderWest", "BorderEast", "CornerNW", "CornerNE", "CornerSW", "CornerSE"]:
			var bn := border_frame.get_node_or_null(b_part)
			_assert(bn is StaticBody3D and bn.get_node_or_null("CollisionShape3D") != null,
				"Cluster 2: ConCatBorderFrame/%s là StaticBody3D có CollisionShape3D" % b_part)
	_assert(obstacles != null and obstacles.get_child_count() == 8,
		"Cluster 2: ConCatObstacles có đủ 8 chướng ngại vật đá/trụ sa thạch (thực tế: %d)" % (obstacles.get_child_count() if obstacles else 0))

	var sand_piles: Array[Node3D] = []
	for sp_name in ["ConCatSandPile_1", "ConCatSandPile_2", "ConCatSandPile_3", "ConCatSandPile_4"]:
		var sp := ct.get_node_or_null(sp_name) as Node3D if ct else null
		_assert(sp != null and bool(sp.get("is_blown")) == false,
			"Cluster 2: tồn tại %s (Quạt) và chưa bị thổi ban đầu" % sp_name)
		if sp != null:
			sand_piles.append(sp)

	var blk1 := ct.get_node_or_null("ConCatBlock_1Cell") as Node3D if ct else null
	var blk2 := ct.get_node_or_null("ConCatBlock_2Cell") as Node3D if ct else null
	var sock1 := ct.get_node_or_null("ConCatSocket_1Cell") as Area3D if ct else null
	var sock2 := ct.get_node_or_null("ConCatSocket_2Cell") as Area3D if ct else null
	var ped := ct.get_node_or_null("ConCatResetPedestal") as Node3D if ct else null
	var ct_chest := ct.get_node_or_null("ConCatPuzzleChest") as Node3D if ct else null
	_assert(blk1 != null and blk2 != null and sock1 != null and sock2 != null and ped != null and ct_chest != null,
		"Cluster 2: đầy đủ Block1/2, Socket1/2, ConCatResetPedestal, ConCatPuzzleChest")
	if blk1 != null and blk2 != null:
		_assert(blk1.get_node_or_null("CollisionShape3D") != null and blk1.get_node_or_null("Visuals") != null,
			"Cluster 2: ConCatBlock_1Cell có CollisionShape3D & Visuals")
		_assert(blk2.get_node_or_null("CollisionShape3D") != null and blk2.get_node_or_null("Visuals") != null,
			"Cluster 2: ConCatBlock_2Cell có CollisionShape3D & Visuals")

	if ct_chest != null and blk1 != null and blk2 != null and sock1 != null and sock2 != null and ped != null and sand_piles.size() == 4:
		_assert(bool(ct_chest.get("is_locked")) == true, "Cluster 2: ConCatPuzzleChest ban đầu BỊ PHONG ẤN")
		var push_step := func(blk: Node3D, dir: Vector3) -> void:
			blk.call("on_tail_hit", blk.global_position - dir * 1.5, false)
			blk.call("complete_slide_instantly")

		# 1. Viền BorderEast phải chặn Block1 không cho văng khỏi hình chữ nhật
		push_step.call(blk1, Vector3.RIGHT)
		for _f in range(2):
			await physics_frame
		_assert(blk1.global_position.distance_to(Vector3(-36.0, 5.0, 23.0)) < 0.15,
			"Cluster 2: Đẩy Block1 sang Đông tới mép (-36, 5, 23)")
		blk1.call("on_tail_hit", blk1.global_position + Vector3(-1.5, 0.0, 0.0), false)
		for _f in range(10):
			await physics_frame
		_assert(blk1.global_position.distance_to(Vector3(-36.0, 5.0, 23.0)) < 0.15,
			"Cluster 2: Viền ConCatBorderFrame/BorderEast chặn Block1 không ra khỏi khung")

		ped.call("on_tail_hit", Vector3.ZERO, false)
		for _f in range(3):
			await physics_frame
		_assert(blk1.global_position.distance_to(Vector3(-38.0, 5.0, 23.0)) < 0.15,
			"Cluster 2: ConCatResetPedestal đưa Block1 về spawn (-38, 5, 23)")

		# 2. Chưa thổi cát -> Block2 không thể đẩy qua ConCatSandPile_4 (-38, 5, 29)
		blk2.call("on_tail_hit", blk2.global_position + Vector3(0.0, 0.0, -1.5), false)
		for _f in range(10):
			await physics_frame
		_assert(blk2.global_position.distance_to(Vector3(-38.0, 5.0, 27.0)) < 0.15,
			"Cluster 2: Đụn cát ConCatSandPile_4 chặn Block2 khi chưa dùng Quạt")

		# 3. Dùng Quạt thổi bay cả 4 đụn cát
		for sp in sand_piles:
			sp.call("apply_wind_impulse", Vector3.LEFT * 10.0)
		for _f in range(3):
			await physics_frame
		var all_blown := true
		for sp in sand_piles:
			if not bool(sp.get("is_blown")):
				all_blown = false
		_assert(all_blown, "Cluster 2: Quạt thổi bay cả 4 đụn cát ConCatSandPile_1..4")

		# 4. Đẩy vật lý Block1 (6 nhịp qua mê cung đá) vào ConCatSocket_1Cell (-46, 5, 23)
		for step_dir: Vector3 in [Vector3.LEFT, Vector3.BACK, Vector3.LEFT, Vector3.LEFT, Vector3.LEFT, Vector3.FORWARD]:
			push_step.call(blk1, step_dir)
			await physics_frame
		for _f in range(4):
			await physics_frame
		_assert(blk1.global_position.distance_to(sock1.global_position) < 0.15 and bool(sock1.get("is_on")),
			"Cluster 2: Đẩy vật lý Block1 qua 6 nhịp vào ConCatSocket_1Cell")
		_assert(bool(ct_chest.get("is_locked")) == true,
			"Cluster 2: ConCatPuzzleChest vẫn phong ấn khi mới đủ Socket1 (cần thêm Socket2)")

		# 5. Đẩy vật lý Block2 (5 nhịp dọc hành lang Nam) vào ConCatSocket_2Cell (-46, 5, 29)
		for step_dir: Vector3 in [Vector3.BACK, Vector3.LEFT, Vector3.LEFT, Vector3.LEFT, Vector3.LEFT]:
			push_step.call(blk2, step_dir)
			await physics_frame
		for _f in range(4):
			await physics_frame
		_assert(blk2.global_position.distance_to(sock2.global_position) < 0.15 and bool(sock2.get("is_on")),
			"Cluster 2: Đẩy vật lý Block2 qua 5 nhịp vào ConCatSocket_2Cell")
		_assert(bool(ct_chest.get("is_locked")) == false,
			"Cluster 2: ConCatPuzzleChest mở khóa chỉ bằng Quạt + Sokoban 2 khối đá (không cần Súng)")

		# 6. Bấm trụ Reset trả 2 khối & 4 đụn cát về ban đầu
		ped.call("on_tail_hit", Vector3.ZERO, false)
		for _f in range(3):
			await physics_frame
		var all_restored := true
		for sp in sand_piles:
			if bool(sp.get("is_blown")):
				all_restored = false
		_assert(blk1.global_position.distance_to(Vector3(-38.0, 5.0, 23.0)) < 0.25
			and blk2.global_position.distance_to(Vector3(-38.0, 5.0, 27.0)) < 0.25
			and all_restored,
			"Cluster 2: ConCatResetPedestal khôi phục cả Block1, Block2 và 4 đụn cát")

	# Cluster 3: Sông Nam WaterWheel -> Bridge_SongNam (SourceDrivenBridge) & Chest_SongNamWheel
	var c3 := mp.get_node_or_null("Cluster3_SongNam") if mp else null
	var ww := c3.get_node_or_null("SongNamWaterWheel") if c3 else null
	var bridge_sn := scene.get_node_or_null("Bridges/Bridge_SongNam") as Node3D
	var sn_chest := c3.get_node_or_null("Chest_SongNamWheel") as Node3D if c3 else null
	_assert(ww != null and ww.get_node_or_null("Visual/Wheel") != null and ww.get_node_or_null("CollisionShape3D") != null,
		"Cluster 3: SongNamWaterWheel có Visual/Wheel & CollisionShape3D")
	_assert(
		ww != null and (ww as Node3D).global_position.z >= 47.5 and (ww as Node3D).global_position.z <= 52.0,
		"Cluster 3: SongNamWaterWheel đặt giữa lòng Sông Nam (z=%.2fm in [47.5..52.0])" % ((ww as Node3D).global_position.z if ww != null else -999.0)
	)
	_assert(bridge_sn != null and bool(bridge_sn.get("is_raised")) == false and bool(bridge_sn.get("stay_raised")) == false,
		"Cluster 3: Bridge_SongNam ban đầu CHÌM dưới nước và stay_raised == false")
	_assert(sn_chest != null and bool(sn_chest.get("is_locked")) == true,
		"Cluster 3: Chest_SongNamWheel ban đầu BỊ PHONG ẤN")
	if ww != null and bridge_sn != null and sn_chest != null and ww.has_method("on_tail_hit"):
		ww.call("on_tail_hit", Vector3.ZERO, false)
		for _f in range(4):
			await physics_frame
		_assert(bool(ww.get("is_on")) and bool(bridge_sn.get("is_raised")) and not bool(sn_chest.get("is_locked")),
			"Cluster 3: SongNamWaterWheel on_tail_hit làm Bridge_SongNam nổi lên và mở khóa Chest_SongNamWheel")

	# Cluster 4: Máng Nước Cổ Súng (AqueductGunPuzzle -> Bridge_SongBac_Upper), 4 Đài Lửa Quạt (BasinFanBrazierPuzzle), Thác Nước Đền (FallsShortcutGeyser)
	var bld := scene.get_node_or_null("Buildings")
	var wtr := scene.get_node_or_null("Water")
	_assert(bld != null and bld.get_node_or_null("sandstone_arch") == null,
		"Stage 3: Đã xóa cổng đá Buildings/sandstone_arch ở cửa Đông Nam Vũng Trũng Tây Bắc")
	_assert(
		wtr != null and wtr.get_node_or_null("HoThuyLoi") == null
		and wtr.get_node_or_null("Fall_AqueductSource") == null
		and wtr.get_node_or_null("SongBac_AqueductFeed") != null
		and wtr.get_node_or_null("Fall_AqueductOutlet") == null
		and wtr.get_node_or_null("Fall_AqueductSideOutlet") == null
		and wtr.get_node_or_null("SpillFall_DeadN") == null
		and wtr.get_node_or_null("SpillFall_DeadE") == null
		and wtr.get_node_or_null("SpillFall_DeadMid") == null,
		"Stage 3: Đã xóa Water/HoThuyLoi & gỡ Fall_AqueductSource + 5 thác cứng cũ (nước chảy ngang từ SongBac_AqueductFeed)"
	)

	var c4 := mp.get_node_or_null("Cluster4_NorthDamAndFalls") if mp else null

	# 4a. AqueductGunPuzzle -> kit @tool 2 tầng đan chéo, bẫy Rot3 180°, Rương Bạc nhánh phụ, Hang Phía Bắc hướng Nam
	var aq_puz := c4.get_node_or_null("AqueductGunPuzzle") if c4 else null
	var sluice := aq_puz.get_node_or_null("AqueductSluiceGate") if aq_puz else null
	var rot1 := aq_puz.get_node_or_null("AqueductRotTrough_1") if aq_puz else null
	var rot2 := aq_puz.get_node_or_null("AqueductRotTrough_2") if aq_puz else null
	var rot3 := aq_puz.get_node_or_null("AqueductRotTrough_3") if aq_puz else null
	var rot4 := aq_puz.get_node_or_null("AqueductRotTrough_4") if aq_puz else null
	var rot2_jam := aq_puz.get_node_or_null("Rot2JamSeal") as Node3D if aq_puz else null
	var rot4_jam := aq_puz.get_node_or_null("Rot4JamSand") as Node3D if aq_puz else null
	var corner_2tier := aq_puz.get_node_or_null("Corner_2TierW") if aq_puz else null
	var corner_cave := aq_puz.get_node_or_null("Corner_CaveTurn") if aq_puz else null
	var drop_basin := aq_puz.get_node_or_null("DropBasin") if aq_puz else null
	var side_pool := aq_puz.get_node_or_null("SideWheelPool") if aq_puz else null
	var cave_pool := aq_puz.get_node_or_null("CaveWheelPool") if aq_puz else null
	var cave_wheel := aq_puz.get_node_or_null("AqueductCaveWaterWheel") if aq_puz else null
	var side_wheel := aq_puz.get_node_or_null("AqueductSideWheel") if aq_puz else null
	var cave_gate := aq_puz.get_node_or_null("AqueductCaveGate") if aq_puz else null
	var exit_plate := aq_puz.get_node_or_null("CaveExitSafetyPlate") as Node3D if aq_puz else null
	var cave_arch := aq_puz.get_node_or_null("AqueductCaveArchway") if aq_puz else null
	var wing_wall := aq_puz.get_node_or_null("CaveAntiSoftlockWingWall") if aq_puz else null
	var winch_link := aq_puz.get_node_or_null("AqueductWheelWinchLink") if aq_puz else null
	var cave_roof := aq_puz.get_node_or_null("AqueductCaveRoof") if aq_puz else null
	var side_chest := aq_puz.get_node_or_null("Chest_AqueductSide") if aq_puz else null
	var aq_chest := aq_puz.get_node_or_null("Chest_AqueductGunPuzzle") if aq_puz else null
	var bridge_sb := scene.get_node_or_null("Bridges/Bridge_SongBac_Upper")
	_assert(aq_puz != null and aq_puz.get_node_or_null("Rot2JamRocks") == null,
		"Cluster 4a: Đã thay Rot2JamRocks cũ bằng trụ bùa Kiếm Rot2JamSeal")
	_assert(
		aq_puz != null and sluice != null and rot1 != null and rot2 != null and rot3 != null and rot4 != null
		and rot2_jam != null and rot4_jam != null and corner_2tier != null and corner_cave != null
		and drop_basin != null and side_pool != null and cave_pool != null
		and cave_wheel != null and side_wheel != null and cave_gate != null and exit_plate != null
		and cave_arch != null and wing_wall != null and winch_link != null and cave_roof != null
		and side_chest != null and aq_chest != null and bridge_sb != null,
		"Cluster 4a: Đủ SluiceGate, 4 trụ xoay Rot1..4, 2 vật cản Kiếm/Quạt, 2 góc cố định, 3 CatchBasin, 2 Bánh xe, Cổng+Vòm+Mái Hang+Cánh+Tời, Nút thoát & 2 rương"
	)

	# Kiểm tra trạng thái ban đầu của BasinExitTorchTrail (tắt trước khi giải Aqueduct) & ForecourtTorch_EN (sáng mặc định)
	var forecourt_en := scene.get_node_or_null("Gameplay/Quizzes/PyramidForecourtDecor/ForecourtTorch_EN")
	_assert(forecourt_en != null and bool(forecourt_en.get("is_lit")) == true,
		"Wayfinding (Pre-Aqueduct): ForecourtTorch_EN mặc định sáng (is_lit == true)")
	var exit_trail := scene.get_node_or_null("Gameplay/Wayfinding/BasinExitTorchTrail")
	var pre_exit_torches_unlit := exit_trail != null
	if exit_trail != null:
		for ti in range(6):
			var et := exit_trail.get_node_or_null("ExitTorch_%d" % ti)
			var fl := et.get_node_or_null("Flame") as Node3D if et != null else null
			if et == null or bool(et.get("is_lit")) != false or (fl != null and fl.visible):
				pre_exit_torches_unlit = false
				break
	_assert(pre_exit_torches_unlit,
		"Wayfinding (Pre-Aqueduct): Cả 6 đuốc BasinExitTorchTrail/ExitTorch_0..5 đều TẮT trước khi giải Aqueduct")

	# Kiểm tra hình dạng TEE_T trên AqueductRotatableTrough @tool tạo đủ 3 cổng & 3 mặt nước
	var trough_script := ResourceLoader.load("res://components/puzzle/aqueduct_rotatable_trough.gd") as GDScript
	var tee_probe: Node3D = trough_script.new()
	var tee_spec := AqueductTierSpec.new()
	tee_spec.height = 5.72
	tee_spec.shape = AqueductTierSpec.Shape.TEE_T
	var tee_tiers: Array[AqueductTierSpec] = [tee_spec]
	tee_probe.tier_count = 1
	tee_probe.set("tiers", tee_tiers)
	tee_probe.call("rebuild")
	var tee_segs: Array = tee_probe.call("get_flow_segments")
	var tee_w0 := tee_probe.get_node_or_null("Visual/Pivot/Tier_0/Water_0") as MeshInstance3D
	var tee_w1 := tee_probe.get_node_or_null("Visual/Pivot/Tier_0/Water_1") as MeshInstance3D
	var tee_w2 := tee_probe.get_node_or_null("Visual/Pivot/Tier_0/Water_2") as MeshInstance3D
	_assert(
		tee_segs.size() == 1 and (tee_segs[0]["ports"] as Array).size() == 3
		and tee_w0 != null and tee_w1 != null and tee_w2 != null,
		"Cluster 4a (@tool TEE_T): Tạo đủ 3 cổng kết nối & 3 dải nước nhánh T không chồng lấp"
	)
	tee_probe.free()

	if sluice != null and rot1 != null and rot2 != null and rot3 != null and rot4 != null and corner_2tier != null and drop_basin != null and side_pool != null and cave_pool != null and cave_wheel != null and side_wheel != null and cave_gate != null and aq_chest != null and side_chest != null and bridge_sb != null:
		var up_w := sluice.get_node_or_null("Visual/UpstreamWater") as MeshInstance3D
		var dn_w := sluice.get_node_or_null("Visual/DownstreamWater") as MeshInstance3D
		var pillar_water_paths := {
			"e1": "AqueductPillar_E1/Visual/WaterUpper",
			"dead_n": "AqueductPillar_DeadN/Visual/WaterUpper",
			"mid_e": "AqueductPillar_MidE/Visual/WaterUpper",
			"dead_e": "AqueductPillar_DeadE/Visual/WaterUpper",
			"high_cross_e": "AqueductPillar_HighCrossE/Visual/WaterUpper",
			"bridge_u": "AqueductPillar_2TierBridge/Visual/WaterUpper",
			"bridge_l": "AqueductPillar_2TierBridge/Visual/WaterLower",
			"high_drop": "AqueductPillar_HighDrop/Visual/WaterUpper",
			"low_feed": "AqueductPillar_LowFeed/Visual/WaterUpper",
			"side_spout": "AqueductPillar_SideSpout/Visual/WaterUpper",
			"low_return": "AqueductPillar_LowReturn/Visual/WaterUpper",
			"low_west": "AqueductPillar_LowWest/Visual/WaterUpper",
			"cave_n1": "AqueductPillar_CaveN1/Visual/WaterUpper",
			"cave_spout2": "AqueductPillar_CaveSpout2/Visual/WaterUpper",
		}
		var seg_w: Dictionary = {}
		var pillars_ok := true
		for p_key in pillar_water_paths:
			var p_rel := String(pillar_water_paths[p_key])
			var p_node := aq_puz.get_node_or_null(p_rel.get_slice("/", 0))
			var tw := aq_puz.get_node_or_null(p_rel) as MeshInstance3D
			if p_node == null or not p_node.is_in_group("bullet_pass_through") or tw == null or not (tw.material_override is ShaderMaterial):
				pillars_ok = false
				break
			seg_w[p_key] = tw

		var rot1_piv := rot1.get_node_or_null("Visual/Pivot") as Node3D
		var rot2_piv := rot2.get_node_or_null("Visual/Pivot") as Node3D
		var rot3_piv := rot3.get_node_or_null("Visual/Pivot") as Node3D
		var rot4_piv := rot4.get_node_or_null("Visual/Pivot") as Node3D
		var rot1_w := rot1.get_node_or_null("Visual/Pivot/Tier_0/Water") as MeshInstance3D
		var rot2_w := rot2.get_node_or_null("Visual/Pivot/Tier_0/Water") as MeshInstance3D
		var rot3_w0 := rot3.get_node_or_null("Visual/Pivot/Tier_0/Water") as MeshInstance3D
		var rot3_w1 := rot3.get_node_or_null("Visual/Pivot/Tier_1/Water") as MeshInstance3D
		var rot4_w := rot4.get_node_or_null("Visual/Pivot/Tier_0/Water") as MeshInstance3D
		var c2_w0 := corner_2tier.get_node_or_null("Visual/Pivot/Tier_0/Water") as MeshInstance3D
		var c2_w1 := corner_2tier.get_node_or_null("Visual/Pivot/Tier_1/Water") as MeshInstance3D
		var cc_w := corner_cave.get_node_or_null("Visual/Pivot/Tier_0/Water") as MeshInstance3D
		var db_pool_w := drop_basin.get_node_or_null("Visual/PoolWater") as MeshInstance3D
		var db_exit_w := drop_basin.get_node_or_null("Visual/ExitWater") as MeshInstance3D
		var sp_pool_w := side_pool.get_node_or_null("Visual/PoolWater") as MeshInstance3D
		var cp_pool_w := cave_pool.get_node_or_null("Visual/PoolWater") as MeshInstance3D

		var wf_high_drop := aq_puz.get_node_or_null("AqueductPillar_HighDrop/Visual/DropWaterfall") as Node3D
		var wf_side_spout := aq_puz.get_node_or_null("AqueductPillar_SideSpout/Visual/DropWaterfall") as Node3D
		var wf_cave_spout := aq_puz.get_node_or_null("AqueductPillar_CaveSpout2/Visual/DropWaterfall") as Node3D
		var wf_dead_n := aq_puz.get_node_or_null("AqueductPillar_DeadN/Visual/BlockedSpill") as Node3D
		var wf_dead_e := aq_puz.get_node_or_null("AqueductPillar_DeadE/Visual/BlockedSpill") as Node3D

		var funnel_w := sluice.get_node_or_null("Visual/FunnelWater") as MeshInstance3D
		var funnel_wall_l := sluice.get_node_or_null("Visual/FunnelWall_L") as MeshInstance3D
		var funnel_wall_r := sluice.get_node_or_null("Visual/FunnelWall_R") as MeshInstance3D
		var sb_feed := wtr.get_node_or_null("SongBac_AqueductFeed") if wtr else null
		var sb_feed_pts: PackedVector3Array = sb_feed.get("points") if sb_feed != null else PackedVector3Array()
		var sluice_port: Dictionary = sluice.call("get_exit_port")
		_assert(
			is_equal_approx(float(sluice.get("trough_height")), 5.72)
			and is_equal_approx(float(sluice.get("trough_width")), 1.50)
			and is_equal_approx(float(sluice_port.get("height", 0.0)), 6.72)
			and funnel_w != null and funnel_w.visible and funnel_wall_l != null and funnel_wall_r != null
			and sb_feed_pts.size() > 0
			and absf(sb_feed_pts[sb_feed_pts.size() - 1].y - float(sluice_port.get("height", 0.0))) < 0.05
			and absf(sb_feed_pts[sb_feed_pts.size() - 1].x - (-42.2)) < 0.25,
			"Cluster 4a: AqueductSluiceGate rộng 1.50m, cao 5.72m (6.72m world) có phễu đá+nước thu gọn khít đầu sông SongBac_AqueductFeed"
		)

		var bridge_p := aq_puz.get_node_or_null("AqueductPillar_2TierBridge")
		var rot3_tiers: Array = rot3.get("tiers")
		_assert(
			int(rot3.get("tier_count")) == 2 and rot3_tiers.size() == 2
			and is_equal_approx(float(rot3_tiers[0].get("height")), 3.10)
			and int(rot3_tiers[0].get("shape")) == 1
			and is_equal_approx(float(rot3_tiers[0].get("trough_width")), 1.50)
			and is_equal_approx(float(rot3_tiers[0].get("arm_length")), 2.10)
			and is_equal_approx(float(rot3_tiers[1].get("height")), 5.72)
			and int(rot3_tiers[1].get("shape")) == 0
			and is_equal_approx(float(rot3_tiers[1].get("trough_width")), 1.50)
			and bridge_p != null and bool(bridge_p.get("lower_tier_enabled")) == true
			and is_equal_approx(float(bridge_p.get("trough_height")), 5.72)
			and is_equal_approx(float(bridge_p.get("lower_tier_height")), 3.10)
			and is_equal_approx(float(bridge_p.get("trough_width")), 1.50)
			and bool(corner_2tier.get("is_fixed")) == true and int(corner_2tier.get("tier_count")) == 2
			and corner_2tier.is_in_group("bullet_pass_through") and drop_basin.is_in_group("bullet_pass_through"),
			"Cluster 4a: Rot3, Corner_2TierW & Cầu 2 tầng rộng 1.50m (Low 3.10m / High 5.72m, arm=2.10m) chuẩn và thuộc bullet_pass_through"
		)
		var rot3_shaft := rot3.get_node_or_null("Visual/ColumnShaft") as MeshInstance3D
		var c2_shaft := corner_2tier.get_node_or_null("Visual/ColumnShaft") as MeshInstance3D
		var cc_shaft := corner_cave.get_node_or_null("Visual/ColumnShaft") as MeshInstance3D
		_assert(
			rot3_shaft != null and rot3_shaft.mesh is CylinderMesh and (rot3_shaft.mesh as CylinderMesh).height <= 2.75
			and c2_shaft != null and c2_shaft.mesh is BoxMesh and (c2_shaft.mesh as BoxMesh).size.y <= 2.75
			and cc_shaft != null and cc_shaft.mesh is BoxMesh
			and corner_2tier.get_node_or_null("Visual/FixedTrimRing") == null
			and corner_cave.get_node_or_null("Visual/FixedTrimRing") == null
			and absf(angle_difference((side_wheel as Node3D).rotation.y, PI * 0.5)) < 0.05
			and absf(angle_difference((cave_wheel as Node3D).rotation.y, PI * 0.5)) < 0.05
			and (drop_basin as Node3D).global_position.z < -58.0
			and (rot4 as Node3D).global_position.z < -58.0
			and (side_chest as Node3D).global_position.z < -63.0,
			"Cluster 4a: Cột Rot3 (<=2.75m), Corner cố định vuông, SideLoop/Rương Phụ dời lên sân Bắc (-59..-65) & 2 bánh xe đúng chiều Bắc"
		)

		var all_hubs_ok := true
		for hub_n in [rot1, rot2, rot3, rot4, corner_2tier, corner_cave]:
			var h_tiers: Array = hub_n.get("tiers")
			if h_tiers.is_empty():
				all_hubs_ok = false
				break
			for hs in h_tiers:
				if hs == null or not (hs as Resource).resource_local_to_scene or not is_equal_approx(float(hs.get("trough_width")), 1.50) or not is_equal_approx(float(hs.get("arm_length")), 2.10):
					all_hubs_ok = false
					break
		var cc_tiers: Array = corner_cave.get("tiers")
		_assert(
			all_hubs_ok and cc_tiers.size() == 1 and int(cc_tiers[0].get("base_rot_steps")) == 0,
			"Cluster 4a: Toàn bộ 6 khớp Rot1..4 & Corner đều bật resource_local_to_scene, rộng 1.50m, arm=2.10m; Corner_CaveTurn N<->E"
		)

		var winch_plaza_blocked := false
		for wc in winch_link.get_children():
			if wc is MeshInstance3D:
				var gp := (wc as MeshInstance3D).global_position
				if gp.x > -88.5 and gp.x < -83.4 and gp.z > -69.0 and gp.y > 1.2:
					winch_plaza_blocked = true
		_assert(
			winch_link.get_node_or_null("WheelWallSleeve") != null
			and winch_link.get_node_or_null("LintelWinchRecess") != null
			and winch_link.get_node_or_null("GearboxHousing") == null
			and winch_link.get_node_or_null("DriveRiser_Vert") == null
			and winch_link.get_node_or_null("DriveRod_North") == null
			and not winch_plaza_blocked,
			"Cluster 4a: Ròng rọc AqueductWheelWinchLink thiết kế âm tường/lanh-tô (0 vật cản giữa sân trước cổng)"
		)

		var yaw_matches := func(rot_n: Node, piv_n: Node3D) -> bool:
			if rot_n == null or piv_n == null:
				return false
			return absf(angle_difference(piv_n.rotation.y, -float(rot_n.get("current_face")) * PI * 0.5)) < 0.02

		var elbow_ends_match := func(w_mi: MeshInstance3D, exp_arm0_xz: Vector2, exp_arm1_xz: Vector2) -> bool:
			if w_mi == null or w_mi.mesh == null:
				return false
			var sa: Array = w_mi.mesh.surface_get_arrays(0)
			var vs: PackedVector3Array = sa[Mesh.ARRAY_VERTEX]
			var uvs: PackedVector2Array = sa[Mesh.ARRAY_TEX_UV]
			if vs.size() < 4 or uvs.size() != vs.size():
				return false
			var min_v := INF
			var max_v := -INF
			for uv in uvs:
				min_v = minf(min_v, uv.y)
				max_v = maxf(max_v, uv.y)
			var sum0 := Vector3.ZERO
			var cnt0 := 0
			var sum1 := Vector3.ZERO
			var cnt1 := 0
			for i in range(vs.size()):
				if absf(uvs[i].y - min_v) < 0.01:
					sum0 += w_mi.global_transform * vs[i]
					cnt0 += 1
				if absf(uvs[i].y - max_v) < 0.01:
					sum1 += w_mi.global_transform * vs[i]
					cnt1 += 1
			if cnt0 == 0 or cnt1 == 0:
				return false
			var w0 := sum0 / float(cnt0)
			var w1 := sum1 / float(cnt1)
			return Vector2(w0.x, w0.z).distance_to(exp_arm0_xz) < 0.10 and Vector2(w1.x, w1.z).distance_to(exp_arm1_xz) < 0.10

		_assert(
			all_hubs_ok and elbow_ends_match.call(cc_w, Vector2(-80.20, -53.90), Vector2(-78.10, -51.80)),
			"Cluster 4a: Đầu nối Corner_CaveTurn khớp chính xác CaveN1 (-80.2, -53.9) & LowWest (-78.1, -51.8)"
		)
		_assert(
			pillars_ok and seg_w.size() == pillar_water_paths.size()
			and rot1_w != null and rot2_w != null and rot3_w0 != null and rot3_w1 != null and rot4_w != null
			and c2_w0 != null and c2_w1 != null and cc_w != null
			and db_pool_w != null and db_exit_w != null and sp_pool_w != null and cp_pool_w != null
			and wf_high_drop != null and wf_side_spout != null and wf_cave_spout != null and wf_dead_n != null and wf_dead_e != null,
			"Cluster 4a: Đủ toàn bộ 13 trụ thẳng + góc cố định + trụ xoay + 3 CatchBasin + 5 thác nhúng"
		)

		var e1_mat := (seg_w["e1"] as MeshInstance3D).material_override as ShaderMaterial
		_assert(
			e1_mat != null
			and is_zero_approx(float(e1_mat.get_shader_parameter(&"clarity")))
			and is_zero_approx(float(e1_mat.get_shader_parameter(&"start_foam")))
			and is_zero_approx(float(e1_mat.get_shader_parameter(&"end_foam")))
			and absf(float(e1_mat.get_shader_parameter(&"flow_speed")) - 1.2) < 0.01
			and String(e1_mat.shader.resource_path).ends_with("flow_water.gdshader"),
			"Cluster 4a: Nước trong máng đồng bộ flow_water.gdshader (clarity=0, start_foam=0, end_foam=0, flow_speed=1.2)"
		)
		var winding_up_ok := true
		for chk_mi in [up_w, funnel_w, seg_w["e1"], rot1_w, c2_w1, db_pool_w]:
			var c_mi := chk_mi as MeshInstance3D
			if c_mi == null or c_mi.mesh == null:
				winding_up_ok = false
				break
			var surf_arr: Array = c_mi.mesh.surface_get_arrays(0)
			var vs: PackedVector3Array = surf_arr[Mesh.ARRAY_VERTEX]
			var idxs: PackedInt32Array = surf_arr[Mesh.ARRAY_INDEX]
			if idxs.size() < 3 or (vs[idxs[2]] - vs[idxs[0]]).cross(vs[idxs[1]] - vs[idxs[0]]).y <= 0.0:
				winding_up_ok = false
				break
		_assert(winding_up_ok, "Cluster 4a: Mặt lưới nước máng, góc 2 tầng & bể hứng hướng lên +Y (CW, không bị tối đen)")

		var init_dry_ok := up_w.visible and not dn_w.visible and not rot1_w.visible and not rot2_w.visible and not rot3_w0.visible and not rot3_w1.visible and not rot4_w.visible and not c2_w0.visible and not c2_w1.visible and not cc_w.visible and not db_pool_w.visible and not db_exit_w.visible and not sp_pool_w.visible and not cp_pool_w.visible
		for sw_mi in seg_w.values():
			if (sw_mi as MeshInstance3D).visible:
				init_dry_ok = false
		_assert(
			init_dry_ok
			and not wf_high_drop.visible and not wf_side_spout.visible and not wf_cave_spout.visible
			and not wf_dead_n.visible and not wf_dead_e.visible,
			"Cluster 4a: Khởi đầu chỉ UpstreamWater có nước; toàn bộ máng, 3 bể hứng & 5 thác nhúng đều khô"
		)
		_assert(
			not bool(cave_gate.get("is_open")) and not bool(cave_wheel.get("is_on")) and not bool(side_wheel.get("is_on"))
			and bool(side_chest.get("is_locked")) and not bool(aq_chest.get("is_locked")) and not bool(bridge_sb.get("is_raised")),
			"Cluster 4a: Ban đầu Cổng Hang đóng, 2 bánh xe đứng yên, Rương Phụ phong ấn, Rương Hang mở, Cầu chìm"
		)

		# Kiểm tra mái hang liền khối không boulder thừa & hiệu ứng làm mờ camera khi vào/ra Hang Bắc
		var seal_hb0 := aq_puz.get_node_or_null("AqueductCaveMouth_SealWalls/HeaderBoulder_0")
		var roof_mesh := cave_roof.get_node_or_null("RoofMesh") as MeshInstance3D
		var arch_lintel_mi := cave_arch.get_node_or_null("ArchLintel/Mesh") as MeshInstance3D
		_assert(
			seal_hb0 == null and roof_mesh != null and arch_lintel_mi != null,
			"Cluster 4a: Gỡ bỏ HeaderBoulder_0..2 & dựng AqueductCaveRoof/RoofMesh liền địa hình trên cổng+hang"
		)
		var aq_player := scene.get_node_or_null("Player")
		if aq_player != null:
			var saved_fade_pos: Vector3 = (aq_player as Node3D).global_position
			var occ := aq_player.get_node_or_null("CameraOcclusionController")
			var _collect_meshes := func(root_n: Node) -> Array[MeshInstance3D]:
				var out: Array[MeshInstance3D] = []
				if root_n == null:
					return out
				var stk: Array[Node] = [root_n]
				while not stk.is_empty():
					var n: Node = stk.pop_back()
					if n is MeshInstance3D:
						out.append(n as MeshInstance3D)
					for ch in n.get_children():
						stk.append(ch)
				return out

			_assert(occ != null and int(occ.call("get_active_occluder_count")) == 0,
				"Cluster 4a (XRay): Player/CameraOcclusionController sẵn sàng & ở vùng trống không làm mờ vật thể nào")
			_assert(float(cave_roof.get("current_fade")) >= 0.99,
				"Cluster 4a (CaveRoofFader): Đứng ngoài hang -> mái hang đục hoàn toàn (current_fade >= 0.99)")

			# 1. Nhìn xuyên đồng đều máng nước cố định, máng xoay & bể hứng trên cao
			(aq_player as Node3D).global_position = Vector3(-69.10, 1.0, -54.80)
			await create_timer(0.45).timeout
			var bridge_pillar := aq_puz.get_node_or_null("AqueductPillar_2TierBridge")
			var bridge_best_mi: MeshInstance3D = null
			var bridge_best_fade := 0.0
			for mi in _collect_meshes.call(bridge_pillar):
				var f := float(occ.call("get_mesh_fade", mi))
				if f > bridge_best_fade:
					bridge_best_fade = f
					bridge_best_mi = mi
			var bridge_std_ok := false
			if bridge_best_mi != null:
				var check_mat := bridge_best_mi.material_override if bridge_best_mi.material_override != null else bridge_best_mi.get_surface_override_material(0)
				if check_mat is StandardMaterial3D:
					var cstd := check_mat as StandardMaterial3D
					bridge_std_ok = (cstd.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA and cstd.albedo_color.a < 0.25)
			_assert(bridge_best_fade > 0.75 and bridge_std_ok,
				"Cluster 4a (XRay): Đứng sau AqueductPillar_2TierBridge -> toàn khối máng đá mờ đồng đều (alpha < 0.25)")

			(aq_player as Node3D).global_position = Vector3(-64.80, 1.0, -54.00)
			await create_timer(0.45).timeout
			var rot3_pivot := rot3.get_node_or_null("Visual/Pivot")
			var rot3_best_fade := 0.0
			for mi in _collect_meshes.call(rot3_pivot):
				rot3_best_fade = maxf(rot3_best_fade, float(occ.call("get_mesh_fade", mi)))
			_assert(rot3_best_fade > 0.75,
				"Cluster 4a (XRay): Đứng sau tay máng xoay AqueductRotTrough_3 -> toàn bộ nhánh xoay mờ đồng đều (fade=%.2f)" % rot3_best_fade)

			(aq_player as Node3D).global_position = Vector3(-73.40, 1.0, -61.80)
			await create_timer(0.45).timeout
			var basin_best_fade := 0.0
			for mi in _collect_meshes.call(drop_basin):
				basin_best_fade = maxf(basin_best_fade, float(occ.call("get_mesh_fade", mi)))
			_assert(basin_best_fade > 0.75,
				"Cluster 4a (XRay): Đứng sau DropBasin -> toàn bộ bể hứng mờ đồng đều (fade=%.2f)" % basin_best_fade)

			# 2. Nhìn xuyên cổng hang (cả khi đóng lẫn khi mở nâng lên) & lanh-tô cổng
			(aq_player as Node3D).global_position = Vector3(-86.0, 1.0, -72.0)
			await create_timer(0.45).timeout
			var gate_bars := cave_gate.get_node_or_null("Bars")
			var closed_gate_alpha := 1.0
			for mi in _collect_meshes.call(gate_bars):
				var gmat := (mi.material_override if mi.material_override != null else mi.get_surface_override_material(0)) as StandardMaterial3D
				if gmat != null:
					closed_gate_alpha = minf(closed_gate_alpha, gmat.albedo_color.a)
			var lintel_mat := (arch_lintel_mi.material_override if arch_lintel_mi.material_override != null else arch_lintel_mi.get_surface_override_material(0)) as StandardMaterial3D
			_assert(closed_gate_alpha < 0.25 and lintel_mat != null and lintel_mat.albedo_color.a < 0.25,
				"Cluster 4a (XRay): Đứng sau Cổng Hang đóng -> lá cổng & ArchLintel mờ đồng đều (< 0.25)")

			cave_gate.call("open", false)
			await create_timer(0.55).timeout
			var open_gate_alpha := 1.0
			for mi in _collect_meshes.call(gate_bars):
				var gmat := (mi.material_override if mi.material_override != null else mi.get_surface_override_material(0)) as StandardMaterial3D
				if gmat != null:
					open_gate_alpha = minf(open_gate_alpha, gmat.albedo_color.a)
			lintel_mat = (arch_lintel_mi.material_override if arch_lintel_mi.material_override != null else arch_lintel_mi.get_surface_override_material(0)) as StandardMaterial3D
			_assert(open_gate_alpha < 0.25 and lintel_mat != null and lintel_mat.albedo_color.a < 0.25,
				"Cluster 4a (XRay): Mở Cổng Hang nâng cao -> lá cổng & ArchLintel vẫn mờ đồng đều (< 0.25)")
			cave_gate.call("close", false)
			await create_timer(0.55).timeout

			# 3. Nhìn xuyên Mái Hang Bắc đồng đều & tuyệt đối không làm mờ Rương kho báu
			(aq_player as Node3D).global_position = Vector3(-86.0, 1.0, -75.0)
			await create_timer(0.65).timeout
			var roof_mat := roof_mesh.material_override as ShaderMaterial if roof_mesh != null else null
			var roof_uses_uniform_fade := (
				roof_mat != null and roof_mat.shader != null
				and roof_mat.shader.resource_path.ends_with("desert_terrain_fade.gdshader")
				and float(roof_mat.get_shader_parameter(&"fade_alpha")) < 0.25
				and not bool(roof_mat.get_shader_parameter(&"clip_above_player"))
			)
			var chest_max_fade := 0.0
			for mi in _collect_meshes.call(aq_chest):
				chest_max_fade = maxf(chest_max_fade, float(occ.call("get_mesh_fade", mi)))
			_assert(
				float(cave_roof.get("current_fade")) < 0.20
				and float(occ.call("get_mesh_fade", roof_mesh)) > 0.75
				and roof_uses_uniform_fade
				and chest_max_fade == 0.0,
				"Cluster 4a (CaveRoofFader + XRay): Vào Hang Bắc -> RoofMesh dùng fade_alpha đồng đều (< 0.25) & Rương giữ đục 100%"
			)

			# 4. Nhìn xuyên Tượng Đại Nhân Sư đa bề mặt (PyramidSphinx_North/Visual 3 surfaces)
			(aq_player as Node3D).global_position = Vector3(100.5, 7.0, -27.5)
			await create_timer(0.45).timeout
			var sphinx_n_mi := scene.get_node_or_null("Gameplay/Quizzes/PyramidForecourtDecor/PyramidSphinx_North/Visual") as MeshInstance3D
			var sphinx_surf_ok := sphinx_n_mi != null and sphinx_n_mi.mesh != null and sphinx_n_mi.mesh.get_surface_count() > 1
			if sphinx_surf_ok:
				for si in range(sphinx_n_mi.mesh.get_surface_count()):
					var smat := sphinx_n_mi.get_surface_override_material(si) as StandardMaterial3D
					if smat == null or smat.transparency != BaseMaterial3D.TRANSPARENCY_ALPHA or smat.albedo_color.a >= 0.25:
						sphinx_surf_ok = false
						break
			_assert(
				sphinx_n_mi != null and float(occ.call("get_mesh_fade", sphinx_n_mi)) > 0.75 and sphinx_surf_ok,
				"Cluster 4a (XRay): Đứng sau PyramidSphinx_North/Visual -> toàn bộ %d bề mặt mờ đồng đều (alpha < 0.25)" % (sphinx_n_mi.mesh.get_surface_count() if sphinx_n_mi and sphinx_n_mi.mesh else 0)
			)

			# 5. Đứng sát cạnh / phía trước vật thể không che camera -> KHÔNG bị ẩn oan
			(aq_player as Node3D).global_position = Vector3(-87.6, 1.0, -69.6)
			await create_timer(0.45).timeout
			var jamb_w_mi := cave_arch.get_node_or_null("ArchJamb_W/Mesh") as MeshInstance3D
			_assert(jamb_w_mi != null and float(occ.call("get_mesh_fade", jamb_w_mi)) == 0.0,
				"Cluster 4a (XRay No False Positive): Đứng sát cạnh ArchJamb_W không bị che -> giữ đục 100%% (fade=0.0)")

			(aq_player as Node3D).global_position = Vector3(111.0, 7.0, -4.0)
			await create_timer(0.45).timeout
			var pyr_root := scene.get_node_or_null("Buildings/pyramid_stepped_shell")
			var pyr_max_fade := 0.0
			for mi in _collect_meshes.call(pyr_root):
				pyr_max_fade = maxf(pyr_max_fade, float(occ.call("get_mesh_fade", mi)))
			_assert(pyr_root != null and pyr_max_fade == 0.0,
				"Cluster 4a (XRay No False Positive): Đứng ở sân tiền sảnh trước Kim Tự Tháp -> không ẩn Kim Tự Tháp (fade=0.0)")

			# 6. Khôi phục hoàn toàn vật liệu gốc khi ra khoảng trống
			(aq_player as Node3D).global_position = saved_fade_pos
			await create_timer(0.75).timeout
			var sphinx_restored := true
			if sphinx_n_mi != null and sphinx_n_mi.mesh != null:
				for si in range(sphinx_n_mi.mesh.get_surface_count()):
					if sphinx_n_mi.get_surface_override_material(si) != null:
						sphinx_restored = false
						break
			var roof_restored := roof_mesh != null and (
				roof_mesh.material_override == null
				or (roof_mesh.material_override is ShaderMaterial and (roof_mesh.material_override as ShaderMaterial).shader != null and (roof_mesh.material_override as ShaderMaterial).shader.resource_path.ends_with("desert_terrain_mesh.gdshader"))
			)
			_assert(
				float(cave_roof.get("current_fade")) > 0.95
				and int(occ.call("get_active_occluder_count")) == 0
				and roof_restored
				and sphinx_restored,
				"Cluster 4a (XRay): Ra vùng trống -> khôi phục 100% vật liệu gốc & active_occluders == 0"
			)

		# Kiểm tra kẹt khớp xoay (Rot2 kẹt Dải Bùa Kiếm, Rot4 kẹt Cát Quạt) & dọn vật cản + thời gian trễ _unjam_cd
		_assert(bool(rot2.call("is_jammed")) == true and bool(rot4.call("is_jammed")) == true and bool(rot2_jam.get("is_on")) == false,
			"Cluster 4a: Rot2 (bùa Kiếm Rot2JamSeal) & Rot4 (đụn cát) khởi đầu đang bị kẹt")
		rot2.call("on_shot", null)
		rot4.call("on_shot", null)
		_assert(int(rot2.get("current_face")) == 0 and int(rot4.get("current_face")) == 1,
			"Cluster 4a: Chưa dọn vật cản -> bắn Súng vào Rot2/Rot4 không xoay được")
		var prev_wpn = aq_player.get("current_weapon") if aq_player != null else &"None"
		if aq_player != null:
			aq_player.set("current_weapon", &"Hammer")
		rot2_jam.call("on_tail_hit", rot2_jam.global_position, false)
		_assert(bool(rot2_jam.get("is_on")) == false and bool(rot2.call("is_jammed")) == true,
			"Cluster 4a: Đập Rot2JamSeal bằng Búa (&\"Hammer\") KHÔNG cắt được bùa -> Rot2 vẫn kẹt")
		if aq_player != null:
			aq_player.set("current_weapon", &"Sword")
		rot2_jam.call("on_tail_hit", rot2_jam.global_position, false)
		if aq_player != null:
			aq_player.set("current_weapon", prev_wpn)
		rot4_jam.call("apply_wind_impulse", Vector3.ZERO)
		await physics_frame
		_assert(bool(rot2_jam.get("is_on")) == true and bool(rot2.call("is_jammed")) == false and bool(rot4.call("is_jammed")) == false,
			"Cluster 4a: Chém Rot2JamSeal bằng Kiếm (&\"Sword\") & thổi cát bằng Quạt (Rot4) giải kẹt thành công")
		# Đánh tiếp ngay lập tức trong frame vừa giải kẹt -> KHÔNG tự xoay do _unjam_cd bảo vệ
		rot2.call("on_shot", rot2.global_position)
		_assert(int(rot2.get("current_face")) == 0,
			"Cluster 4a (_unjam_cd): Đòn vừa phá vật cản không làm Rot2 xoay nhầm cùng nhịp")
		await create_timer(0.40).timeout

		# Kiểm tra tầm gần (Far-Range Rejection) & đủ 4 vũ khí (Kiếm, Quạt, Búa, Súng) + debounce chống xoay đúp 180°
		if aq_player != null:
			var saved_w_pos: Vector3 = (aq_player as Node3D).global_position
			var saved_w_wpn = aq_player.get("current_weapon")
			aq_player.call("switch_weapon", &"gun")

			(aq_player as Node3D).global_position = Vector3(-54.0, 1.0, -60.0) # cách SluiceGate 7.0m > interact_range 4.5m
			var far_aim := aq_player.call("aim_at_nearest_enemy") as Node3D
			_assert(far_aim != sluice,
				"Cluster 4a (Far-Range): aim_at_nearest_enemy() bỏ qua SluiceGate khi đứng ngoài tầm 7.0m")
			aq_player.call("face_direction", Vector3.RIGHT, true)
			aq_player.call("spawn_gun_bullet", Vector3.RIGHT)
			for _f in range(18):
				await physics_frame
			_assert(bool(sluice.get("is_on")) == false,
				"Cluster 4a (Far-Range Gun): Bắn Súng từ xa (7.0m > 4.5m) KHÔNG mở được AqueductSluiceGate")

			rot1.call("on_shot", Vector3(-62.0, 1.0, -60.0)) # cách Rot1 6.2m > interact_range 4.2m
			_assert(int(rot1.get("current_face")) == 3,
				"Cluster 4a (Far-Range Rot1): Kích hoạt từ xa (6.2m > 4.2m) KHÔNG xoay được Rot1")

			# Lại gần Rot1 tại bãi cát trống phía Tây (-58.2, -60.0 -> 2.4m <= 4.2m) thử đủ Kiếm -> Quạt -> Búa -> Súng
			(aq_player as Node3D).global_position = Vector3(-58.2, 1.0, -60.0)
			aq_player.call("face_direction", Vector3.RIGHT, true)

			aq_player.call("switch_weapon", &"sword")
			aq_player.call("strike_objects")
			rot1.call("on_tail_hit", (aq_player as Node3D).global_position, false) # test debounce chống xoay đúp cùng frame
			_assert(int(rot1.get("current_face")) == 0,
				"Cluster 4a (Cận chiến Kiếm + Debounce): Kiếm chém ở cự ly gần xoay Rot1 đúng 1 nấc 90° (3 -> 0)")

			await create_timer(0.32).timeout
			aq_player.call("switch_weapon", &"fan")
			aq_player.call("strike_objects")
			aq_player.call("sweep_fan_hitbox")
			_assert(int(rot1.get("current_face")) == 1,
				"Cluster 4a (Cận chiến Quạt): Quạt đánh ở cự ly gần xoay Rot1 đúng 1 nấc (0 -> 1)")

			await create_timer(0.32).timeout
			aq_player.call("switch_weapon", &"hammer")
			aq_player.call("hammer_circle_strike", 0.8, 2.5, 7.0, false)
			aq_player.call("strike_objects")
			_assert(int(rot1.get("current_face")) == 2,
				"Cluster 4a (Cận chiến Búa): Búa đập ở cự ly gần xoay Rot1 đúng 1 nấc (1 -> 2)")

			aq_player.call("switch_weapon", &"gun")
			aq_player.call("face_direction", Vector3.RIGHT, true)
			aq_player.call("spawn_gun_bullet", Vector3.RIGHT)
			for _f in range(18):
				await physics_frame
				if int(rot1.get("current_face")) == 3:
					break
			_assert(int(rot1.get("current_face")) == 3,
				"Cluster 4a (Cận chiến Súng): Súng bắn ở cự ly gần xoay Rot1 đúng 1 nấc (2 -> 3)")

			(aq_player as Node3D).global_position = saved_w_pos
			if not bool(aq_player.call("switch_weapon", saved_w_wpn)):
				aq_player.set("current_weapon", saved_w_wpn)
			await create_timer(0.35).timeout

		# Bước 1: Dùng Foxy3D ở cự ly gần mở cửa đập + xoay Rot1 -> face 0 (N<->E) -> ngõ cụt Bắc (DeadN + BlockedSpill)
		var rot1_y_before := rot1_piv.rotation.y if rot1_piv != null else 0.0
		if aq_player != null:
			var saved_p_pos: Vector3 = (aq_player as Node3D).global_position
			var saved_p_wpn = aq_player.get("current_weapon")
			aq_player.call("switch_weapon", &"gun")

			(aq_player as Node3D).global_position = Vector3(-49.4, 1.0, -57.8) # 3.26m <= interact_range 4.5m (né chân trụ E1)
			var dir_sluice := Vector3(-47.0 - (-49.4), 0.0, -60.0 - (-57.8)).normalized()
			aq_player.call("face_direction", dir_sluice, true)
			aq_player.call("spawn_gun_bullet", dir_sluice)
			for _f in range(18):
				await physics_frame
				if bool(sluice.get("is_on")):
					break
			_assert(bool(sluice.get("is_on")) == true,
				"Cluster 4a (GunBullet gần thật): Foxy3D.spawn_gun_bullet() ở 3.26m bắn mở AqueductSluiceGate")

			(aq_player as Node3D).global_position = Vector3(-58.2, 1.0, -60.0) # 2.4m <= interact_range 4.2m
			aq_player.call("face_direction", Vector3.RIGHT, true)
			aq_player.call("spawn_gun_bullet", Vector3.RIGHT)
			for _f in range(18):
				await physics_frame
				if int(rot1.get("current_face")) == 0:
					break
			_assert(int(rot1.get("current_face")) == 0,
				"Cluster 4a (GunBullet gần thật): Foxy3D.spawn_gun_bullet() ở 2.4m bắn xoay AqueductRotTrough_1 (3 -> 0)")

			(aq_player as Node3D).global_position = saved_p_pos
			if not bool(aq_player.call("switch_weapon", saved_p_wpn)):
				aq_player.set("current_weapon", saved_p_wpn)
		await create_timer(0.85).timeout
		_assert(sluice.is_in_group("no_gun_auto_aim"),
			"Cluster 4a: AqueductSluiceGate sau khi mở tự thêm vào no_gun_auto_aim")
		_assert(rot1_piv != null and absf(rot1_piv.rotation.y - rot1_y_before) > 0.5 and yaw_matches.call(rot1, rot1_piv),
			"Cluster 4a: Xoay Pivot của Rot1 khớp chính xác current_face=0")
		var rot1_mat := rot1_w.material_override as ShaderMaterial
		_assert(
			dn_w.visible and (seg_w["e1"] as MeshInstance3D).visible and rot1_w.visible
			and bool(rot1_mat.get_shader_parameter(&"reverse_flow")) == true
			and (seg_w["dead_n"] as MeshInstance3D).visible and wf_dead_n.visible
			and not (seg_w["mid_e"] as MeshInstance3D).visible,
			"Cluster 4a (Bước 1 - Ngõ cụt Bắc): Rot1 face 0 chảy ra DeadN & bật thác BlockedSpill, MidE vẫn khô"
		)

		# Bước 2: Rot1 -> face 1 (E<->S), Rot2 đang ở face 0 (N<->E) -> ngõ cụt Đông (DeadE + BlockedSpill)
		rot1.call("on_shot", null)
		await create_timer(0.80).timeout
		var rot2_mat := rot2_w.material_override as ShaderMaterial
		_assert(
			yaw_matches.call(rot1, rot1_piv)
			and elbow_ends_match.call(rot1_w, Vector2(-53.70, -60.00), Vector2(-55.80, -57.90))
			and not wf_dead_n.visible and (seg_w["mid_e"] as MeshInstance3D).visible and rot2_w.visible
			and bool(rot2_mat.get_shader_parameter(&"reverse_flow")) == false
			and (seg_w["dead_e"] as MeshInstance3D).visible and wf_dead_e.visible
			and not (seg_w["high_cross_e"] as MeshInstance3D).visible,
			"Cluster 4a (Bước 2 - Ngõ cụt Đông): Rot1 face 1 khớp khít cổng E1/MidE; nước qua MidE tới Rot2 -> DeadE & bật BlockedSpill"
		)

		# Bước 3: Rot2 -> face 3 (W<->N, 3 phát). Tầng cao vượt qua Rot3 ĐANG Ở GÓC BẪY (face 2 = E<->S)! -> đổ xuống phía Bắc vào DropBasin -> LowFeed; Rot4 quay sang nhánh Bắc -> mở Rương Bạc
		rot2.call("on_shot", null)
		rot2.call("on_shot", null)
		rot2.call("on_shot", null)
		await create_timer(1.55).timeout
		_assert(
			yaw_matches.call(rot2, rot2_piv)
			and elbow_ends_match.call(rot2_w, Vector2(-57.90, -51.80), Vector2(-55.80, -53.90))
			and elbow_ends_match.call(c2_w1, Vector2(-73.40, -53.90), Vector2(-71.30, -51.80))
			and not wf_dead_e.visible and (seg_w["high_cross_e"] as MeshInstance3D).visible
			and rot3_w1.visible and (seg_w["bridge_u"] as MeshInstance3D).visible
			and c2_w1.visible and (seg_w["high_drop"] as MeshInstance3D).visible
			and wf_high_drop.visible and db_pool_w.visible and db_exit_w.visible
			and (seg_w["low_feed"] as MeshInstance3D).visible and not rot4_w.visible,
			"Cluster 4a (Bước 3a - Cầu vượt 2 tầng & Thác đổ Bể Hứng Phía Bắc): Rot2/Corner_2TierW khớp khít; Tầng cao qua HighDrop Bắc -> DropBasin (-73.4, -59.5) -> LowFeed"
		)
		if aq_player != null:
			var occ_w := aq_player.get_node_or_null("CameraOcclusionController")
			var bridge_water_u := seg_w["bridge_u"] as MeshInstance3D
			var saved_bw_pos: Vector3 = (aq_player as Node3D).global_position
			(aq_player as Node3D).global_position = Vector3(-69.10, 1.0, -54.80)
			await create_timer(0.45).timeout
			var bw_mat := bridge_water_u.material_override as ShaderMaterial if bridge_water_u != null else null
			var bw_fade := float(occ_w.call("get_mesh_fade", bridge_water_u)) if occ_w != null else 0.0
			_assert(
				bw_fade > 0.75 and bw_mat != null and float(bw_mat.get_shader_parameter(&"fade_alpha")) < 0.25,
				"Cluster 4a (XRay Nước trên máng): Đứng dưới cầu máng đang chảy -> WaterUpper mờ đồng bộ cùng đá (fade_alpha=%.2f)" % (float(bw_mat.get_shader_parameter(&"fade_alpha")) if bw_mat else 1.0)
			)
			(aq_player as Node3D).global_position = saved_bw_pos
			await create_timer(0.45).timeout
			_assert(
				bw_mat != null and float(bw_mat.get_shader_parameter(&"fade_alpha")) > 0.95,
				"Cluster 4a (XRay Nước trên máng): Rời cầu máng -> WaterUpper khôi phục fade_alpha > 0.95"
			)
		if aq_player != null:
			var saved_p_pos4: Vector3 = (aq_player as Node3D).global_position
			var saved_p_wpn4 = aq_player.get("current_weapon")
			aq_player.call("switch_weapon", &"gun")
			(aq_player as Node3D).global_position = Vector3(-66.8, 1.0, -57.5) # 2.83m <= interact_range 4.2m
			var aimed_rot4 := aq_player.call("aim_at_nearest_enemy") as Node3D
			_assert(aimed_rot4 == rot4,
				"Cluster 4a (Auto-Aim Rot4): Foxy3D aim_at_nearest_enemy() ở tầm gần khóa đúng Rot4 (got=%s)" % [aimed_rot4.name if aimed_rot4 != null else "null"])
			var dir_rot4 := Vector3(rot4.global_position.x - (aq_player as Node3D).global_position.x, 0.0, rot4.global_position.z - (aq_player as Node3D).global_position.z).normalized()
			aq_player.call("face_direction", dir_rot4)
			aq_player.call("spawn_gun_bullet", dir_rot4)
			for _f in range(18):
				await physics_frame
				if int(rot4.get("current_face")) == 2:
					break
			aq_player.call("spawn_gun_bullet", dir_rot4)
			for _f in range(18):
				await physics_frame
				if int(rot4.get("current_face")) == 3:
					break
			_assert(int(rot4.get("current_face")) == 3,
				"Cluster 4a (GunBullet thật Rot4): Foxy3D.spawn_gun_bullet() ở tầm gần bắn xoay Rot4 (1 -> 2 -> 3 = W<->N)")
			(aq_player as Node3D).global_position = saved_p_pos4
			if not bool(aq_player.call("switch_weapon", saved_p_wpn4)):
				aq_player.set("current_weapon", saved_p_wpn4)
		else:
			rot4.call("on_shot", null)
			rot4.call("on_shot", null) # face 1 -> 3 (W<->N -> SideSpout Bắc)
		await create_timer(1.00).timeout
		_assert(
			yaw_matches.call(rot4, rot4_piv)
			and (seg_w["side_spout"] as MeshInstance3D).visible and wf_side_spout.visible
			and sp_pool_w.visible and bool(side_pool.get("is_filled")) == true
			and bool(side_wheel.get("is_on")) == true and bool(side_chest.get("is_locked")) == false,
			"Cluster 4a (Bước 3b - Nhánh phụ Bắc): Nước đổ SideSpout vào SideWheelPool quay SideWheel & mở khóa Rương Bạc"
		)

		# Bước 4: Rot4 -> face 2 (3 -> 0 -> 1 -> 2, W<->S) -> chảy về Nam vào LowReturn NHƯNG BỊ CHẶN TẠI TẦNG THẤP ROT3 (đang ở góc bẫy face 2 = E<->S)!
		rot4.call("on_shot", null)
		rot4.call("on_shot", null)
		rot4.call("on_shot", null)
		await create_timer(0.95).timeout
		_assert(
			yaw_matches.call(rot4, rot4_piv)
			and int(rot4.get("current_face")) == 2
			and not wf_side_spout.visible and bool(side_chest.get("is_locked")) == false
			and (seg_w["low_return"] as MeshInstance3D).visible and not rot3_w0.visible
			and not (seg_w["bridge_l"] as MeshInstance3D).visible,
			"Cluster 4a (Bước 4 - Góc bẫy 180° Rot3): Rương Bạc giữ mở vĩnh viễn; Tầng thấp dừng tại LowReturn vì Rot3 (face 2) chặn W<->N"
		)

		# Bước 5: Foxy3D đứng gần Rot3 + dùng auto-aim + GunBullet thật xuyên qua trụ bridge (bullet_pass_through) bắn xoay Rot3 đúng 180° (face 2 -> 3 -> 0) -> Mở thông Hang Bắc!
		if aq_player != null:
			var saved_p_pos5: Vector3 = (aq_player as Node3D).global_position
			var saved_p_wpn5 = aq_player.get("current_weapon")
			aq_player.call("switch_weapon", &"gun")

			(aq_player as Node3D).global_position = Vector3(-68.0, 1.0, -50.2) # 3.58m <= 4.2m, xuyên qua cột bridge
			_assert(bool(aq_player.call("_has_gun_line_of_sight", rot3)) == true,
				"Cluster 4a (Auto-Aim LOS): Foxy3D nhìn thấy tia bắn tới Rot3 xuyên qua trụ cầu 2 tầng (bullet_pass_through)")

			(aq_player as Node3D).global_position = Vector3(-67.2, 1.0, -50.2) # 2.88m <= interact_range 4.2m
			var aimed_rot3 := aq_player.call("aim_at_nearest_enemy") as Node3D
			_assert(aimed_rot3 == rot3,
				"Cluster 4a (Auto-Aim): Foxy3D aim_at_nearest_enemy() ở tầm gần khóa đúng Rot3 (got=%s)" % [aimed_rot3.name if aimed_rot3 != null else "null"])
			var dir_rot3 := Vector3(rot3.global_position.x - (aq_player as Node3D).global_position.x, 0.0, rot3.global_position.z - (aq_player as Node3D).global_position.z).normalized()
			aq_player.call("face_direction", dir_rot3)
			aq_player.call("spawn_gun_bullet", dir_rot3)
			for _f in range(18):
				await physics_frame
				if int(rot3.get("current_face")) == 3:
					break
			aq_player.call("spawn_gun_bullet", dir_rot3)
			for _f in range(18):
				await physics_frame
				if int(rot3.get("current_face")) == 0:
					break
			_assert(int(rot3.get("current_face")) == 0,
				"Cluster 4a (GunBullet thật): Foxy3D.spawn_gun_bullet() bắn xoay AqueductRotTrough_3 180° (2 -> 3 -> 0)")

			(aq_player as Node3D).global_position = saved_p_pos5
			if not bool(aq_player.call("switch_weapon", saved_p_wpn5)):
				aq_player.set("current_weapon", saved_p_wpn5)
		await create_timer(2.40).timeout
		var main_wet := true
		for mk in ["bridge_u", "bridge_l", "low_west", "cave_n1", "cave_spout2"]:
			var m_mi := seg_w[mk] as MeshInstance3D
			if not m_mi.visible or float((m_mi.material_override as ShaderMaterial).get_shader_parameter(&"flow_end")) < 0.99:
				main_wet = false
		var bars_node := cave_gate.get_node_or_null("Bars") as Node3D
		_assert(
			yaw_matches.call(rot3, rot3_piv)
			and rot3_w1.visible and rot3_w0.visible and c2_w0.visible and cc_w.visible and main_wet
			and wf_cave_spout.visible and cp_pool_w.visible and bool(cave_pool.get("is_filled")) == true
			and bool(cave_wheel.get("is_on")) == true
			and bool(cave_gate.get("is_open")) == true and bars_node != null and bars_node.position.y > 2.5
			and bool(bridge_sb.get("is_raised")) == true,
			"Cluster 4a (Bước 5 - AHA! Xoay Rot3 180°): Rot3 khớp góc face=0; cả Tầng Cao & Thấp cùng chảy -> CaveWheelPool nâng AqueductCaveGate (>2.5m) & Bridge_SongBac_Upper"
		)

		# Kiểm tra chống kẹt mềm (Anti-Softlock Raycast): từ bên trong Hang Phía Bắc hướng Nam không thể bắn lọt tia tới bất kỳ cơ quan máng nước nào bên ngoài
		var cave_space := scene.get_world_3d().direct_space_state
		var cave_ray_origins := [
			Vector3(-86.0, 2.4, -77.2),
			Vector3(-88.0, 2.4, -71.5),
			Vector3(-83.5, 2.4, -71.5),
		]
		var aq_targets: Array[Node3D] = [sluice, rot1, rot2, rot3, rot4]
		var los_leaks := 0
		for orig in cave_ray_origins:
			for tgt in aq_targets:
				var q_los := PhysicsRayQueryParameters3D.create(orig, tgt.global_position + Vector3(0.0, 2.05, 0.0))
				var res_los := cave_space.intersect_ray(q_los)
				if res_los.is_empty() or res_los.collider == tgt:
					los_leaks += 1
		_assert(los_leaks == 0,
			"Cluster 4a (Anti-Softlock): Từ bên trong Hang Phía Bắc hướng Nam có 0 tia bắn lọt tới Sluice/Rot1..4 (leaks=%d)" % los_leaks)

		# Bước 6: Xoay Rot4 lệch đi (face 2 -> face 0) -> LowReturn rút nối đuôi liên tục trong khi LowWest..CaveSpout2 vẫn đầy, rồi dừng Wheel & hạ đóng Cổng Hang
		rot4.call("on_shot", null)
		rot4.call("on_shot", null)
		await create_timer(0.08).timeout
		var lr_m := (seg_w["low_return"] as MeshInstance3D).material_override as ShaderMaterial
		var lw_m := (seg_w["low_west"] as MeshInstance3D).material_override as ShaderMaterial
		var cs2_m := (seg_w["cave_spout2"] as MeshInstance3D).material_override as ShaderMaterial
		_assert(
			(seg_w["low_return"] as MeshInstance3D).visible and float(lr_m.get_shader_parameter(&"flow_start")) > 0.05
			and (seg_w["low_west"] as MeshInstance3D).visible and is_zero_approx(float(lw_m.get_shader_parameter(&"flow_start")))
			and (seg_w["cave_spout2"] as MeshInstance3D).visible and is_zero_approx(float(cs2_m.get_shader_parameter(&"flow_start")))
			and wf_cave_spout.visible,
			"Cluster 4a (Bước 6a): Xoay Rot4 lệch -> LowReturn rút trước trong khi LowWest..CaveSpout2 vẫn đầy liền mạch & DropWaterfall vẫn chảy"
		)
		await create_timer(3.0).timeout
		var all_low_main_drained := (not wf_cave_spout.visible and not cp_pool_w.visible and not rot3_w0.visible and not c2_w0.visible and not cc_w.visible)
		for mk in ["low_return", "bridge_l", "low_west", "cave_n1", "cave_spout2"]:
			if (seg_w[mk] as MeshInstance3D).visible:
				all_low_main_drained = false
		_assert(
			all_low_main_drained and not bool(cave_wheel.get("is_on"))
			and not bool(cave_gate.get("is_open")) and bars_node != null and bars_node.position.y < 0.2
			and bool(bridge_sb.get("is_raised")) == true,
			"Cluster 4a (Bước 6b): Khi cạn hết dòng, CaveWheel dừng & AqueductCaveGate hạ đóng trở lại (Bridge_SongBac_Upper vẫn giữ nổi)"
		)

		# Kiểm tra nút thoát hiểm bên trong Hang Phía Bắc hướng Nam (z < gate.z)
		_assert(exit_plate.global_position.z < cave_gate.global_position.z and int(exit_plate.get("mode")) == 1,
			"Cluster 4a: CaveExitSafetyPlate đặt bên trong Hang Phía Bắc hướng Nam ở chế độ PULSE")
		exit_plate.set("_pulse_left", 3.5)
		await create_timer(0.55).timeout
		_assert(bool(cave_gate.get("is_open")) == true,
			"Cluster 4a: Kích hoạt CaveExitSafetyPlate mở lại AqueductCaveGate để không bao giờ bị kẹt trong hang")

	# 4b. BasinFanBrazierPuzzle (4 Đài Lửa Quạt -> Chest_BasinFanPuzzle)
	var fan_puz := c4.get_node_or_null("BasinFanBrazierPuzzle") if c4 else null
	var bz0 := fan_puz.get_node_or_null("WindBrazier_Source") if fan_puz else null
	var bz1 := fan_puz.get_node_or_null("WindBrazier_1") if fan_puz else null
	var bz2 := fan_puz.get_node_or_null("WindBrazier_2") if fan_puz else null
	var bz3 := fan_puz.get_node_or_null("WindBrazier_3") if fan_puz else null
	var fan_chest := fan_puz.get_node_or_null("Chest_BasinFanPuzzle") if fan_puz else null
	_assert(fan_puz != null and bz0 != null and bz1 != null and bz2 != null and bz3 != null and fan_chest != null,
		"Cluster 4b: Đủ WindBrazier_Source, WindBrazier_1..3 & Chest_BasinFanPuzzle")
	if bz0 != null and bz1 != null and bz2 != null and bz3 != null and fan_chest != null:
		_assert(bool(bz0.get("is_on")) == true and bool(bz1.get("is_on")) == false and bool(bz2.get("is_on")) == false and bool(bz3.get("is_on")) == false and bool(fan_chest.get("is_locked")) == true,
			"Cluster 4b: Chỉ WindBrazier_Source cháy ban đầu & Chest_BasinFanPuzzle đang bị phong ấn")
		bz2.call("apply_wind_impulse", Vector3.ZERO)
		for _f in range(2):
			await physics_frame
		_assert(bool(bz2.get("is_on")) == false,
			"Cluster 4b: Thổi nhảy cóc WindBrazier_2 khi WindBrazier_1 chưa cháy -> KHÔNG được sáng")
		bz0.call("apply_wind_impulse", Vector3.ZERO)
		await create_timer(0.30).timeout
		bz1.call("apply_wind_impulse", Vector3.ZERO)
		await create_timer(0.30).timeout
		bz2.call("apply_wind_impulse", Vector3.ZERO)
		for _f in range(5):
			await physics_frame
		_assert(bool(bz1.get("is_on")) and bool(bz2.get("is_on")) and bool(bz3.get("is_on")),
			"Cluster 4b: Quạt nối lửa tuần tự từ Source -> 1 -> 2 -> 3 thành công")
		_assert(bool(fan_chest.get("is_locked")) == false,
			"Cluster 4b: BasinFanBrazierPuzzle mở khóa Chest_BasinFanPuzzle khi cả 4 đài cháy")

	# 4c. Quần Thể Khai Quật & Mỏ Cổ Đại (NorthwestBasinExcavation) ở Vùng Trũng Tây Bắc
	var nw_exc := c4.get_node_or_null("NorthwestBasinExcavation") if c4 else null
	_assert(nw_exc != null and nw_exc.get_child_count() >= 35,
		"Cluster 4c: Có NorthwestBasinExcavation với >= 35 công trình/đạo cụ khai quật (thực tế=%d)" % (nw_exc.get_child_count() if nw_exc != null else 0))
	if nw_exc != null:
		for cr_name in ["QuarryCrane_West", "QuarryCrane_NorthWest", "QuarryCrane_South"]:
			var cr_node := nw_exc.get_node_or_null(cr_name) as Node3D
			var cr_vis := cr_node.get_node_or_null("Visual") as MeshInstance3D if cr_node != null else null
			_assert(
				cr_node != null and cr_vis != null and cr_vis.mesh != null
				and cr_node.get_node_or_null("TowerCol") != null
				and cr_node.get_node_or_null("QuarriedBlocksCol") != null,
				"Cluster 4c: %s tồn tại với Visual mesh + TowerCol + QuarriedBlocksCol" % cr_name
			)
		_assert(nw_exc.get_node_or_null("ExcavationArch_SE") == null,
			"Cluster 4c: Đã bỏ cổng vòm ExcavationArch_SE sát chân cầu thang dưới Vùng Trũng Tây Bắc")
		for exc_prop in [
			"ExcavationTent_Command", "ExcavationTent_Miner1", "ExcavationTent_Miner2",
			"ExcavationCampfire", "ExcavatedRuinHouse_SW", "ExcavatedRuinHouse_S", "ExcavatedSarcophagus_W",
			"FossilHornedSkull_W", "FossilHornedSkull_S", "ArenaRimPillar_NW", "ArenaRimPillar_SE",
		]:
			_assert(nw_exc.get_node_or_null(exc_prop) != null, "Cluster 4c: Có công trình/đạo cụ %s" % exc_prop)

	var falls := c4.get_node_or_null("ThacNuocDenPuzzle") if c4 else null
	_assert(falls != null and falls.get_node_or_null("FallsChimeW") == null and falls.get_node_or_null("FallsChimeE") == null and falls.get_node_or_null("FallsShortcutGeyser") == null,
		"Cluster 4: ThacNuocDenPuzzle đã gỡ bỏ 2 Chuông Gió & Cột Phun Cát cũ")
	var f_stake1 := falls.get_node_or_null("FallsHammerStake_1") if falls else null
	var f_stake2 := falls.get_node_or_null("FallsHammerStake_2") if falls else null
	var f_rock1 := falls.get_node_or_null("FallsCrackedRock_1") if falls else null
	var f_rock2 := falls.get_node_or_null("FallsCrackedRock_2") if falls else null
	var f_chest := falls.get_node_or_null("Chest_FallsPuzzle") as Node3D if falls else null
	_assert(f_stake1 != null and f_stake2 != null and f_rock1 != null and f_rock2 != null and f_chest != null,
		"Cluster 4: ThacNuocDenPuzzle có 2 Đống Đá Nứt (Búa), 2 Cọc Đồng (Búa) và Chest_FallsPuzzle")
	if f_stake1 != null and f_stake2 != null and f_rock1 != null and f_rock2 != null and f_chest != null:
		_assert(bool(f_chest.get("is_locked")) == true,
			"Cluster 4: Chest_FallsPuzzle ban đầu BỊ PHONG ẤN")
		if f_rock1.has_method("break_pile"):
			f_rock1.call("break_pile", Vector3.ZERO)
		if f_rock2.has_method("break_pile"):
			f_rock2.call("break_pile", Vector3.ZERO)
		f_stake1.call("activate")
		for _f in range(3):
			await physics_frame
		_assert(bool(f_stake1.get("is_on")) == true and bool(f_chest.get("is_locked")) == true,
			"Cluster 4: Chest_FallsPuzzle vẫn khóa khi mới đóng 1/2 Cọc Đồng")
		f_stake2.call("activate")
		for _f in range(4):
			await physics_frame
		_assert(bool(f_stake2.get("is_on")) == true and bool(f_chest.get("is_locked")) == false,
			"Cluster 4: Chest_FallsPuzzle giải phong ấn khi đóng đủ 2/2 Cọc Đồng bằng Búa")

	# Cluster 5: Cao Nguyên Tàn Tích (đã gỡ 3 RuinsDial & RuinsSanctumChest) & AncientZipline (Khu 17)
	var c5 := mp.get_node_or_null("Cluster5_RuinsAndZipline") if mp else null
	_assert(
		c5 != null
		and c5.get_node_or_null("RuinsDial_1") == null
		and c5.get_node_or_null("RuinsDial_2") == null
		and c5.get_node_or_null("RuinsDial_3") == null
		and c5.get_node_or_null("RuinsSanctumChest") == null
		and c5.get_node_or_null("RuinsSanctum_Vault") == null,
		"Cluster 5: Đã gỡ bỏ hoàn toàn 3 RuinsDial và RuinsSanctumChest ở Cao Nguyên Tàn Tích"
	)

	var zip := c5.get_node_or_null("AncientZipline") as Node3D if c5 else null
	_assert(zip == null, "Cluster 5: Đã gỡ bỏ AncientZipline cùng Kim Tự Tháp bậc thang cũ")

	var z_chest := arenas_node.get_node_or_null("ZiplineSquareChest") if arenas_node else null
	_assert(c5.get_node_or_null("ZiplineExitSealGate") == null and z_chest != null and bool(z_chest.get("is_locked")) == true,
		"Cluster 5 (Khu 17): Đã gỡ ZiplineExitSealGate & ZiplineSquareChest ban đầu BỊ PHONG ẤN")


func _verify_all_11_arenas(scene: Node3D) -> void:
	var arenas_root := scene.get_node_or_null("Gameplay/Arenas")
	_assert(arenas_root != null, "Có Gameplay/Arenas")
	if arenas_root == null:
		return

	_assert(arenas_root.get_node_or_null("Arena06_PyramidSummitBoss") == null,
		"Đã gỡ bỏ hoàn toàn Arena06_PyramidSummitBoss & quái trên Kim Tự Tháp cũ")
	_assert(arenas_root.get_node_or_null("SummitBossChest") == null and arenas_root.get_node_or_null("SummitBossVault_Vault") == null,
		"Đã gỡ bỏ SummitBossChest và SummitBossVault_Vault cũ")
	_assert(
		arenas_root.get_node_or_null("Arena07_ThungLungLang") == null
		and arenas_root.get_node_or_null("Chest_Arena07") == null
		and arenas_root.get_node_or_null("Arena07Vault_Vault") == null,
		"Đã gỡ bỏ hoàn toàn Arena07_ThungLungLang, Chest_Arena07 & Arena07Vault_Vault ở làng Bắc"
	)

	var expected_arenas := [
		"Arena01_SouthValleyPatrol",
		"Arena02_VungTrungTayBac",
		"Arena03_OasisBanditCamp",
		"Arena04_TempleCourtyard",
		"Arena05_RuinsPlateau",
		"Arena07_AoLangNorth",
		"Arena08_BoSongNam",
		"Arena09_HoOcDaoMeadow",
		"Arena12_ThacNuocDen",
		"Arena14_QuangTruongCapTruot",
	]
	_assert(expected_arenas.size() == 10, "Danh sách kiểm tra đủ 10 Arenas (đã bỏ Arena13_DinhVongCanh)")
	_assert(
		arenas_root.get_node_or_null("Arena13_DinhVongCanh") == null
		and arenas_root.get_node_or_null("Chest_Arena13") == null
		and arenas_root.get_node_or_null("Seed_Arena13") == null,
		"Đã gỡ bỏ hoàn toàn Arena13_DinhVongCanh, Chest_Arena13 & Seed_Arena13 phía sau Đền Bắc"
	)
	var expected_desert_scripts := [
		"res://entities/enemies/desert/desert_scarab.gd",
		"res://entities/enemies/desert/desert_vulture.gd",
		"res://entities/enemies/desert/desert_scorpion.gd",
		"res://entities/enemies/desert/desert_sand_lizard.gd",
		"res://entities/enemies/desert/desert_sand_viper.gd",
		"res://entities/enemies/desert/desert_ash_adder.gd",
		"res://entities/enemies/desert/desert_sandstone_golem.gd",
		"res://entities/enemies/desert/desert_dune_cobra.gd",
		"res://entities/enemies/desert/desert_sandstorm_wraith.gd",
	]
	var found_desert_scripts: Dictionary = {}
	var forest_enemy_paths: Array[String] = []
	for en in scene.find_children("*", "CharacterBody3D", true, false):
		if not (en is ForestEnemy):
			continue
		var scr := (en as ForestEnemy).get_script() as Script
		var spath := scr.resource_path if scr != null else ""
		if spath.begins_with("res://entities/enemies/forest/"):
			forest_enemy_paths.append("%s (%s)" % [en.name, spath])
	_assert(forest_enemy_paths.is_empty(),
		"0 quái rừng cũ còn sót lại trong toàn scene (tìm thấy: %s)" % str(forest_enemy_paths.slice(0, 5)))

	for a_name in expected_arenas:
		var ar := arenas_root.get_node_or_null(a_name)
		_assert(ar != null, "Đấu trường %s tồn tại" % a_name)
		if ar != null:
			for en in ar.find_children("*", "CharacterBody3D", true, false):
				if en is ForestEnemy:
					var scr := (en as ForestEnemy).get_script() as Script
					if scr != null:
						found_desert_scripts[scr.resource_path] = int(found_desert_scripts.get(scr.resource_path, 0)) + 1
		if ar != null and a_name == "Arena01_SouthValleyPatrol":
			var a01_active := 0
			for en in ar.get_children():
				if en is ForestEnemy and (en as ForestEnemy).active:
					a01_active += 1
			_assert(a01_active == 5, "Arena01_SouthValleyPatrol có đủ 5 quái sa mạc tuần tra kích hoạt sẵn (%d/5)" % a01_active)
		if ar != null and a_name != "Arena01_SouthValleyPatrol":
			var ts := ar.get_node_or_null("TriggerShape") as CollisionShape3D
			var w1 := ar.get_node_or_null("Wave1")
			var w2 := ar.get_node_or_null("Wave2")
			_assert(
				ts != null and ts.shape != null and w1 != null and w1.get_child_count() > 0 and w2 != null and w2.get_child_count() > 0,
				"%s có TriggerShape, Wave1 (%d quái) & Wave2 (%d quái)" % [
					a_name, w1.get_child_count() if w1 else 0, w2.get_child_count() if w2 else 0
				]
			)
			var w_inactive := true
			for wave_n in [w1, w2]:
				if wave_n != null:
					for en in wave_n.get_children():
						if en is ForestEnemy and (en as ForestEnemy).active:
							w_inactive = false
			_assert(w_inactive, "%s các quái Wave1/Wave2 khởi đầu ở trạng thái chờ (active = false)" % a_name)
			if a_name in ["Arena04_TempleCourtyard", "Arena05_RuinsPlateau"] and w2 != null:
				var has_wraith := false
				for en in w2.get_children():
					if en is ForestEnemy and (en as ForestEnemy).get_script().resource_path.ends_with("desert_sandstorm_wraith.gd"):
						has_wraith = true
				_assert(has_wraith, "%s/Wave2 có Elite DesertSandstormWraith" % a_name)
			if a_name == "Arena14_QuangTruongCapTruot" and w2 != null:
				var has_cobra := false
				for en in w2.get_children():
					if en is ForestEnemy and (en as ForestEnemy).get_script().resource_path.ends_with("desert_dune_cobra.gd"):
						has_cobra = true
				_assert(has_cobra, "%s/Wave2 có Elite DesertDuneCobra" % a_name)

	var missing_desert: Array[String] = []
	for ds_path in expected_desert_scripts:
		if not found_desert_scripts.has(ds_path):
			missing_desert.append(ds_path.get_file())
	_assert(missing_desert.is_empty(),
		"Tất cả 9 loài quái sa mạc đều xuất hiện trong 10 Arenas (thiếu: %s)" % str(missing_desert))

	var goal := arenas_root.get_node_or_null("NextMapPortalGoal") as Area3D
	_assert(goal != null, "NextMapPortalGoal tồn tại trong Gameplay/Arenas")
	if goal != null:
		_assert(goal.find_children("*", "MeshInstance3D", true, false).is_empty(),
			"NextMapPortalGoal là tường vô hình (0 MeshInstance3D)")
		_assert(bool(goal.get("start_active")) == true and goal.monitoring,
			"NextMapPortalGoal luôn sẵn sàng kích hoạt trong cửa hầm Kim Tự Tháp (start_active = true)")
		_assert(goal.global_position.distance_to(Vector3(115.0, 7.0, -4.0)) < 0.25,
			"NextMapPortalGoal đặt ngay sau cửa hầm phía Tây tại (115, 7, -4), hiện tại %s" % str(goal.global_position))
		_assert(not goal.is_in_group("level_goal"),
			"NextMapPortalGoal không thuộc group level_goal (tránh bật menu chọn màn khi dịch chuyển)")
		_assert(String(goal.get("target_scene_path")) == "res://levels/desert/pyramid_boss_room.tscn",
			"NextMapPortalGoal trỏ tới res://levels/desert/pyramid_boss_room.tscn")

		# Kiểm tra tia vật lý đi bộ thẳng từ tiền sảnh (100, 8.2, -4) vào cổng (115, 8.2, -4) hoàn toàn thông thoáng (cổng đã mở sau bước 6)
		var space_state := scene.get_world_3d().direct_space_state
		if space_state != null:
			var exclude := _collect_non_barrier_rids(scene)
			var q_door := PhysicsRayQueryParameters3D.create(Vector3(100.0, 8.2, -4.0), Vector3(115.0, 8.2, -4.0))
			q_door.exclude = exclude
			var res_door := space_state.intersect_ray(q_door)
			_assert(res_door.is_empty(), "Lối đi thẳng vào cửa hầm Kim Tự Tháp Tây tới NextMapPortalGoal thông thoáng 100%")

	# Kiểm tra reward_gates (khởi đầu khóa -> _finish() mở toàn bộ) cho 9 Arena có rương
	var gated_arenas := [
		"Arena02_VungTrungTayBac",
		"Arena03_OasisBanditCamp",
		"Arena04_TempleCourtyard",
		"Arena05_RuinsPlateau",
		"Arena07_AoLangNorth",
		"Arena08_BoSongNam",
		"Arena09_HoOcDaoMeadow",
		"Arena12_ThacNuocDen",
		"Arena14_QuangTruongCapTruot",
	]
	for aname in gated_arenas:
		var ar := arenas_root.get_node_or_null(aname)
		var rgs: Array = ar.get("reward_gates") if ar != null else []
		_assert(ar != null and rgs.size() > 0, "%s có reward_gates khác rỗng (%d)" % [aname, rgs.size()])
		if ar != null and rgs.size() > 0:
			var resolved: Array = []
			for gp in rgs:
				var g := ar.get_node_or_null(gp)
				if g != null:
					resolved.append(g)
			_assert(resolved.size() == rgs.size(), "%s resolve đủ toàn bộ reward_gates" % aname)
			var all_sealed := true
			var blocked_hit := true
			for g in resolved:
				if not bool(g.get("is_locked")) or bool(g.get("is_open")):
					all_sealed = false
				if g.has_method("on_tail_hit"):
					g.call("on_tail_hit", Vector3.ZERO, false)
					if bool(g.get("is_open")):
						blocked_hit = false
			_assert(all_sealed and blocked_hit, "%s SealedChest khởi đầu BỊ PHONG ẤN & chặn mở trước khi dọn Arena" % aname)
			ar.call("_finish")
			for _f in range(4):
				await physics_frame
			var all_unlocked := true
			var can_open_now := true
			for g in resolved:
				if bool(g.get("is_locked")) or bool(g.get("is_open")):
					all_unlocked = false
				if g.has_method("on_tail_hit"):
					g.call("on_tail_hit", Vector3.ZERO, false)
					if not bool(g.get("is_open")):
						can_open_now = false
			_assert(all_unlocked and can_open_now, "%s _finish() gỡ phong ấn để người chơi đánh mở rương" % aname)


func _verify_legacy_main_puzzles_and_core_nodes(scene: Node3D) -> void:
	# Puzzles + Runtime Behavioral Checks (Đã gỡ Puzzle01_VillageWellSwitch & Puzzle02_WatchtowerLightBeam; kiểm tra Puzzle03)
	var p01 := scene.get_node_or_null("Gameplay/MainPuzzles/Puzzle01_VillageWellSwitch")
	var p02 := scene.get_node_or_null("Gameplay/MainPuzzles/Puzzle02_WatchtowerLightBeam")
	var p03 := scene.get_node_or_null("Gameplay/MainPuzzles/Puzzle03_TempleTorchHieroglyph")
	_assert(p01 == null, "Đã gỡ bỏ hoàn toàn Puzzle01_VillageWellSwitch khỏi quảng trường làng")
	_assert(
		p02 == null
		and scene.get_node_or_null("Buildings/ancient_watchtower") == null
		and scene.get_node_or_null("Gameplay/HintStones/Hint_Watchtower") == null
		and scene.find_child("WatchtowerZone", true, false) == null
		and scene.find_child("Chest_Watchtower", true, false) == null
		and scene.find_child("Seed_Watchtower", true, false) == null,
		"Đã gỡ bỏ hoàn toàn Puzzle02_WatchtowerLightBeam, ancient_watchtower, WatchtowerZone, Chest/Seed/Hint_Watchtower"
	)
	_assert(p03 != null, "Có Puzzle03_TempleTorchHieroglyph")

	for _f in range(4):
		await physics_frame

	if p03 != null:
		for old_t in ["TempleZone", "TempleTotem", "TempleHieroglyphDial", "TempleSolarMirror", "TempleObelisk"]:
			_assert(p03.get_node_or_null(old_t) == null, "Puzzle03 đã bỏ cơ quan cũ %s" % old_t)
		var temple_b := scene.get_node_or_null("Buildings/sandstone_temple") as Node3D
		var temple_vis := temple_b.get_node_or_null("Visual") as MeshInstance3D if temple_b != null else null
		_assert(temple_b != null and temple_vis != null and temple_vis.mesh != null,
			"Buildings/sandstone_temple tồn tại và có Visual mesh")
		if temple_vis != null and temple_vis.mesh != null:
			var t_aabb := temple_vis.mesh.get_aabb()
			_assert(t_aabb.size.x >= 18.0 and t_aabb.size.y >= 11.0 and t_aabb.size.z >= 13.5,
				"Đền Cổ Sa Thạch mới có kích thước Pylon lớn >= (18, 11, 13.5), thực tế %s" % str(t_aabb.size))
			for t_col in ["BaseCol", "UpperFloorCol", "AltarCol", "PylonCol_W", "PylonCol_E", "LintelCol"]:
				_assert(temple_b.get_node_or_null(t_col) != null, "sandstone_temple có collider %s" % t_col)

		var ar12 := scene.get_node_or_null("Gameplay/Arenas/Arena12_ThacNuocDen") as Node3D
		var ch12 := scene.get_node_or_null("Gameplay/Arenas/Chest_Arena12") as Node3D
		var amb12_1 := scene.get_node_or_null("Gameplay/Arenas/Amber_Arena12_1") as Node3D
		var amb12_2 := scene.get_node_or_null("Gameplay/Arenas/Amber_Arena12_2") as Node3D
		_assert(ar12 != null and ar12.global_position.distance_to(Vector3(-1.0, 9.0, -38.5)) < 0.35,
			"Arena12_ThacNuocDen nằm trên thềm dưới h=4 bên trái (-1, 9, -38.5), thực tế %s" % (str(ar12.global_position) if ar12 else "null"))
		_assert(
			ch12 != null and absf(ch12.global_position.y - 9.0) < 0.15
			and amb12_1 != null and absf(amb12_1.global_position.y - 9.0) < 0.15
			and amb12_2 != null and absf(amb12_2.global_position.y - 9.0) < 0.15,
			"Chest_Arena12 và 2 Amber_Arena12 nằm phẳng trên mặt thềm h=4 (y=9.0m, không bị tụt xuống vách h=3), thực tế chest=%s" % (str(ch12.global_position) if ch12 else "null")
		)

		var seal_w := p03.get_node_or_null("TempleSwordSeal_West") as Node3D
		var seal_e := p03.get_node_or_null("TempleSwordSeal_East") as Node3D
		var t_rock := p03.get_node_or_null("TempleCrackedRock") as Node3D
		var c03 := p03.get_node_or_null("Chest_TempleSanctum") as Node3D
		_assert(seal_w != null and seal_e != null and t_rock != null and c03 != null,
			"Puzzle03 có TempleSwordSeal_West, TempleSwordSeal_East, TempleCrackedRock (Búa) và Chest_TempleSanctum")
		_assert(c03 != null and absf(c03.global_position.y - 14.40) < 0.15 and bool(c03.get("is_locked")) == true,
			"Puzzle03: Chest_TempleSanctum đặt trên Bệ Thờ nội điện (y=14.40m) và ban đầu BỊ PHONG ẤN")

		var p_node := scene.get_node_or_null("Player")
		if seal_w != null and seal_e != null and t_rock != null and c03 != null:
			# Đánh bằng Búa vào Trụ Dây Bùa -> KHÔNG đứt (bắt buộc dùng Kiếm)
			if p_node != null and p_node.has_method("switch_weapon"):
				p_node.call("switch_weapon", &"Hammer")
			seal_w.call("on_tail_hit", Vector3.ZERO, false)
			_assert(bool(seal_w.get("is_on")) == false,
				"Puzzle03: Đánh Trụ Dây Bùa bằng Búa KHÔNG kích hoạt (chỉ nhận Kiếm)")

			# Đổi sang Kiếm chém đứt Trụ Tây + dùng Búa phá đá chắn rồi chém đứt Trụ Đông
			if p_node != null and p_node.has_method("switch_weapon"):
				p_node.call("switch_weapon", &"Sword")
			seal_w.call("on_tail_hit", Vector3.ZERO, false)
			for _f in range(3):
				await physics_frame
			_assert(bool(seal_w.get("is_on")) == true and bool(c03.get("is_locked")) == true,
				"Puzzle03: Chém đứt TempleSwordSeal_West bằng Kiếm (1/2), rương vẫn khóa")

			if t_rock.has_method("break_pile"):
				t_rock.call("break_pile", Vector3.ZERO)
			seal_e.call("on_tail_hit", Vector3.ZERO, false)
			for _f in range(4):
				await physics_frame
			_assert(bool(seal_e.get("is_on")) == true and bool(c03.get("is_locked")) == false,
				"Puzzle03: Phá đá Búa + chém đứt cả 2 Trụ Dây Bùa Kiếm giải phong ấn Chest_TempleSanctum")

	# Secret Areas — mỗi khu ẩn chỉ dùng ĐÚNG 1 loại khóa bởi 1 vũ khí duy nhất (Đá Búa hoặc Cổng Súng)
	# Stage 1: Tạm bỏ NWLockedZone trong lúc vẽ lại Vùng Trũng Tây-Bắc, sẽ bật lại ở Stage 3
	var s01 := scene.get_node_or_null("Gameplay/SecretAreas/Secret01_HammerCliffGrotto")
	_assert(s01 != null, "Có Secret01_HammerCliffGrotto")
	if s01 != null:
		var s01_rock := s01.get_node_or_null("HammerSeal_S01")
		_assert(s01_rock != null and s01_rock.has_method("break_pile") and s01_rock.scene_file_path == "res://entities/objects/desert/blast_rock_pile.tscn" and s01.get_node_or_null("Gate_S01") == null,
			"Secret01 chỉ dùng duy nhất scene tái chế blast_rock_pile.tscn (Búa)")
		_assert(s01.get_node_or_null("GrottoDecor/EntrancePillar_N") == null and s01.get_node_or_null("GrottoDecor/EntrancePillar_S") == null,
			"Secret01 đã bỏ 2 cột đá 2 bên cửa hang cạnh 2 cây đuốc")
	var s02 := scene.get_node_or_null("Gameplay/SecretAreas/Secret02_FanBuriedOasisVault")
	_assert(s02 != null, "Có Secret02_FanBuriedOasisVault")
	if s02 != null:
		var t02 := s02.get_node_or_null("GunTarget_S02")
		var g02 := s02.get_node_or_null("Gate_S02")
		_assert(t02 != null and g02 != null and s02.get_node_or_null("BlowableSand_S02") == null and s02.get_node_or_null("FanBoulder_S02") == null,
			"Secret02 chỉ dùng duy nhất Cổng khóa Súng (GunTarget_S02 + Gate_S02)")
	var s03 := scene.get_node_or_null("Gameplay/SecretAreas/Secret03_GunLakeTargetIsland")
	var t03 := s03.get_node_or_null("GunTarget_S03") as Node3D if s03 != null else null
	var g03 := s03.get_node_or_null("Gate_S03") as Node3D if s03 != null else null
	_assert(s03 != null and t03 != null and g03 != null,
		"Secret03 dùng Cổng khóa Súng (GunTarget_S03 + Gate_S03)")
	if s03 != null and t03 != null and g03 != null:
		_assert(absf(t03.global_position.y - 7.0) < 0.25,
			"GunTarget_S03 đứng trên bờ khô h=3 (y≈7.0m, thực tế %.2fm)" % t03.global_position.y)
		_assert(t03.is_in_group("weapon_switch") and t03.has_method("on_shot") and t03.has_method("is_aimable") and bool(t03.call("is_aimable")),
			"GunTarget_S03 thuộc group weapon_switch và is_aimable() == true")
		var pk_nodes := [
			s03.get_node_or_null("HoNuiParkour_Plank1") as Node3D,
			s03.get_node_or_null("HoNuiParkour_Crates1") as Node3D,
			s03.get_node_or_null("HoNuiParkour_Plank2") as Node3D,
		]
		var pk_ok := true
		for pn in pk_nodes:
			if pn == null:
				pk_ok = false
		var pk_hops_ok := false
		if pk_ok:
			var shore_e := Vector2(-16.0, -60.5)
			var p1 := Vector2(pk_nodes[0].global_position.x, pk_nodes[0].global_position.z)
			var p2 := Vector2(pk_nodes[1].global_position.x, pk_nodes[1].global_position.z)
			var p3 := Vector2(pk_nodes[2].global_position.x, pk_nodes[2].global_position.z)
			var shore_n := Vector2(-26.0, -70.6)
			pk_hops_ok = (shore_e.distance_to(p1) <= 4.5 and p1.distance_to(p2) <= 4.5 and p2.distance_to(p3) <= 4.5 and p3.distance_to(shore_n) <= 4.5)
		_assert(pk_ok and pk_hops_ok,
			"HoNui có đủ 3 bệ gỗ/thùng nổi HoNuiParkour_Plank1/Crates1/Plank2 nối bờ Đông -> bờ Bắc Secret03 (bước nhảy <= 4.5m)")
		t03.call("on_shot", Vector3.ZERO)
		for _f in range(6):
			await physics_frame
		var t03_cs := t03.get_node_or_null("CollisionShape3D") as CollisionShape3D
		_assert(
			bool(t03.get("is_on")) == true
			and t03.is_in_group("no_gun_auto_aim")
			and not t03.is_in_group("weapon_switch")
			and not bool(t03.call("is_aimable"))
			and t03_cs != null and t03_cs.disabled
			and bool(g03.get("is_open")) == true,
			"Bắn GunTarget_S03 -> bật is_on, tắt aim & collider, và bắt đầu mở Gate_S03"
		)
	var s04 := scene.get_node_or_null("Gameplay/SecretAreas/Secret04_HammerAndFanRuinsCrypt")
	_assert(s04 != null, "Có Secret04_HammerAndFanRuinsCrypt")
	if s04 != null:
		var s04_rock := s04.get_node_or_null("CrackedCryptSeal") as Node3D
		var s04_ps: Vector3 = s04_rock.get("pile_size") if s04_rock != null else Vector3.ZERO
		_assert(
			s04_rock != null and s04_rock.has_method("break_pile")
			and s04_rock.scene_file_path == "res://entities/objects/desert/blast_rock_pile.tscn"
			and s04.get_node_or_null("BlowableSand_S04") == null and s04.get_node_or_null("FanWindmill_S04") == null
			and s04_rock.global_position.z >= -21.5
			and s04_ps.x >= 7.0 and s04_ps.y >= 4.4 and s04_ps.z >= 3.4,
			"Secret04 dùng CrackedCryptSeal cỡ lớn (%s) đặt lùi ra ngoài miệng hẻm (z=%.2f)" % [str(s04_ps), s04_rock.global_position.z if s04_rock else -99.0]
		)

	# Kiểm tra Packed CollisionShape3D được giữ nguyên qua PackedScene.pack()
	var collider_paths := [
		"Gameplay/Arenas/NextMapPortalGoal/CollisionShape3D",
		"Gameplay/Quizzes/PyramidSealedDoor/Body/CollisionShape3D",
		"Gameplay/Quizzes/PyramidForecourtDecor/PyramidSphinx_North/ColBase",
		"Gameplay/Quizzes/PyramidForecourtDecor/PyramidSphinx_South/ColBase",
		"Gameplay/Arenas/Arena02_VungTrungTayBac/TriggerShape",
		"Gameplay/Arenas/Arena03_OasisBanditCamp/TriggerShape",
		"Gameplay/Arenas/Arena04_TempleCourtyard/TriggerShape",
		"Gameplay/Arenas/Arena05_RuinsPlateau/TriggerShape",
		"Gameplay/Quizzes/Quiz1/RailSwitch/CollisionShape3D",
		"Gameplay/Quizzes/Quiz2/RailSwitch/CollisionShape3D",
		"Gameplay/MainPuzzles/Puzzle03_TempleTorchHieroglyph/TempleSwordSeal_West/CollisionShape3D",
		"Gameplay/Arenas/Arena07_AoLangNorth/TriggerShape",
		"Gameplay/SecretAreas/Secret04_HammerAndFanRuinsCrypt/CryptLiftPlatform/CollisionShape3D",
		"Gameplay/SecretAreas/Secret04_HammerAndFanRuinsCrypt/CryptPlinth/CollisionShape3D",
		"Gameplay/KillZone/CollisionShape3D",
	]
	for cp in collider_paths:
		var col_node := scene.get_node_or_null(cp) as CollisionShape3D
		_assert(col_node != null and col_node.shape != null, "Packed collider tồn tại: %s" % cp)

	# Player, HUD, Sun, Checkpoints, HintStones, KillZone
	var player := scene.get_node_or_null("Player")
	_assert(player != null, "Scene có Player (Foxy3D)")
	var hud := scene.get_node_or_null("HUD")
	_assert(hud != null and hud is CanvasLayer, "Scene có HUD CanvasLayer")
	var sun := scene.get_node_or_null("Environment/Sun")
	_assert(sun != null and bool(sun.get("handle_input")) == false, "Environment/Sun có handle_input = false")
	var d_amb := scene.get_node_or_null("Environment/DesertAmbience") as Node3D
	var d_zfx := scene.get_node_or_null("Environment/DesertZoneFX") as Node3D
	_assert(
		d_amb != null
		and d_amb.get_node_or_null("LowWindSand") != null
		and d_amb.get_node_or_null("SunDustMotes") != null
		and d_amb.get_node_or_null("HeatShimmerWisps") != null
		and d_amb.get_node_or_null("RollingTumbleweeds") != null
		and d_amb.get_node_or_null("RollingTumbleweeds").get_child_count() == 4,
		"Environment/DesertAmbience có đủ LowWindSand, SunDustMotes, HeatShimmerWisps & 4 RollingTumbleweeds không va chạm"
	)
	_assert(
		d_zfx != null
		and d_zfx.get_node_or_null("CampfirePlumes") != null
		and d_zfx.get_node_or_null("CampfirePlumes").get_child_count() == 3
		and d_zfx.get_node_or_null("TorchEmbers") != null
		and d_zfx.get_node_or_null("WaterfallMist") != null
		and d_zfx.get_node_or_null("WaterfallMist").get_child_count() == 2
		and d_zfx.get_node_or_null("OasisFireflies") != null
		and d_zfx.get_node_or_null("OasisFireflies").get_child_count() == 3,
		"Environment/DesertZoneFX có đủ 3 CampfirePlumes (Lửa+Khói+Tàn lửa), TorchEmbers, 2 WaterfallMist & 3 OasisFireflies"
	)
	var checkpoints_group := scene.get_node_or_null("Gameplay/Checkpoints")
	_assert(
		checkpoints_group != null and checkpoints_group.get_child_count() == 5
		and checkpoints_group.get_node_or_null("Checkpoint_RuinsPlateau") != null
		and checkpoints_group.get_node_or_null("Checkpoint_PyramidApproach") == null,
		"Có đủ 5 Checkpoints trong Gameplay/Checkpoints (đã bỏ trụ bên phải Checkpoint_PyramidApproach)"
	)
	var hint_group := scene.get_node_or_null("Gameplay/HintStones")
	_assert(hint_group != null and hint_group.get_child_count() >= 5, "Có ít nhất 5 HintStones")
	if hint_group != null:
		for hs in hint_group.get_children():
			var hs_col := hs.get_node_or_null("CollisionShape3D") as CollisionShape3D
			_assert(hs_col != null and hs_col.shape != null, "HintStone %s có packed CollisionShape3D" % hs.name)
	var kill_zone := scene.get_node_or_null("Gameplay/KillZone")
	_assert(kill_zone != null, "Có Gameplay/KillZone tại y = -6m")

	# Kiểm tra Model Rương Mới, Biến Mất SealVisual sau mở khóa & Đủ 4 Vũ Khí + Chặn Bắn Xa
	await _verify_chest_visual_seal_and_all_weapons(scene, player as Node3D)


func _verify_chest_visual_seal_and_all_weapons(scene: Node3D, player: Node3D) -> void:
	print("\n--- [11/11] Kiểm tra 3 Hạng Rương (Gỗ/Bạc/Vàng), Khóa/Không Khóa, Vỡ Phong Ấn & Cả 4 Vũ Khí ---")
	# 0) Kiểm tra 5 scene tái chế đa map trong entities/objects/chests/
	var chest_prefab_specs := [
		["res://entities/objects/chests/wood_chest.tscn", "wood", false],
		["res://entities/objects/chests/silver_chest.tscn", "silver", false],
		["res://entities/objects/chests/silver_chest_locked.tscn", "silver", true],
		["res://entities/objects/chests/gold_chest.tscn", "gold", false],
		["res://entities/objects/chests/gold_chest_locked.tscn", "gold", true],
	]
	for spec_var in chest_prefab_specs:
		var spec: Array = spec_var as Array
		var p_path: String = String(spec[0])
		var exp_tier: String = String(spec[1])
		var exp_lock: bool = bool(spec[2])
		var pck := load(p_path) as PackedScene
		_assert(pck != null, "Load được scene rương tái chế: %s" % p_path)
		if pck != null:
			var inst := pck.instantiate() as StaticBody3D
			var tier_ok := String(inst.get("chest_tier")) == exp_tier
			var lock_ok := bool(inst.get("start_locked")) == exp_lock
			var has_vis := inst.get_node_or_null("Visual/ChestBase") != null and inst.get_node_or_null("Visual/LidPivot/ChestLid") != null
			var anim_p := inst.get_node_or_null("Visual/AnimationPlayer") as AnimationPlayer
			var has_anim := anim_p != null and anim_p.has_animation("open")
			var seal_n := inst.get_node_or_null("SealVisual")
			var seal_ok := (seal_n != null) if exp_lock else (seal_n == null)
			_assert(tier_ok and lock_ok and has_vis and has_anim and seal_ok,
				"Scene %s chuẩn tier=%s, locked=%s, visual+anim+seal hợp lệ" % [p_path.get_file(), exp_tier, str(exp_lock)])
			inst.free()

	# Kiểm tra phân bổ Rương Gỗ / Bạc / Vàng trên desert_region_v3 + clearance 6 rương gỗ mới
	var space_state := scene.get_world_3d().direct_space_state
	var exclude := _collect_non_barrier_rids(scene)
	var wood_paths := [
		"Gameplay/Arenas/Chest_SouthValleyPatrol",
		"Gameplay/MainPuzzles/Chest_VillageBazaar",
		"Gameplay/MainPuzzles/Chest_Crossroads",
		"Gameplay/MainPuzzles/Chest_BanditCampTent",
		"Gameplay/MainPuzzles/Chest_AvenueGuard",
		"Gameplay/MainPuzzles/Chest_TempleApproach",
	]
	for wp in wood_paths:
		var wc := scene.get_node_or_null(wp) as Node3D
		_assert(wc != null and String(wc.get("chest_tier")) == "wood" and bool(wc.get("start_locked")) == false,
			"Rương gỗ thường không khóa: %s" % wp.get_file())
		if wc != null:
			_check_chest_clearance(space_state, wc, exclude, wp.get_file(), 0.35, 1.0)

	var tier_map_checks := [
		["Gameplay/Arenas/Chest_BasinArena", "silver", true],
		["Gameplay/MainPuzzles/Cluster4_NorthDamAndFalls/AqueductGunPuzzle/Chest_AqueductGunPuzzle", "gold", false],
		["Gameplay/MainPuzzles/Cluster4_NorthDamAndFalls/AqueductGunPuzzle/Chest_AqueductSide", "silver", true],
		["Gameplay/MainPuzzles/Cluster4_NorthDamAndFalls/BasinFanBrazierPuzzle/Chest_BasinFanPuzzle", "gold", true],
		["Gameplay/Arenas/Chest_BanditVault", "silver", true],
		["Gameplay/SecretAreas/Secret01_HammerCliffGrotto/Chest_S01", "silver", false],
		["Gameplay/Arenas/Chest_Arena05", "gold", true],
		["Gameplay/SecretAreas/Secret04_HammerAndFanRuinsCrypt/Chest_S04", "gold", false],
	]
	for tchk_var in tier_map_checks:
		var tchk: Array = tchk_var as Array
		var ch_n := scene.get_node_or_null(String(tchk[0]))
		_assert(ch_n != null and String(ch_n.get("chest_tier")) == String(tchk[1]) and bool(ch_n.get("start_locked")) == bool(tchk[2]),
			"Map chest %s đúng tier=%s, start_locked=%s" % [String(tchk[0]).get_file(), String(tchk[1]), str(tchk[2])])

	var boss_chest := scene.get_node_or_null("Gameplay/Arenas/Chest_Arena05") as Node3D
	_assert(boss_chest != null, "Có Chest_Arena05 để kiểm tra visual 3D")
	if boss_chest != null:
		_assert(boss_chest.get_node_or_null("Visual/ChestBase") != null, "Rương mới có Visual/ChestBase")
		_assert(boss_chest.get_node_or_null("Visual/LidPivot/ChestLid") != null, "Rương mới có Visual/LidPivot/ChestLid")
		var anim := boss_chest.get_node_or_null("Visual/AnimationPlayer") as AnimationPlayer
		_assert(anim != null and anim.has_animation("open"), "Rương mới có AnimationPlayer chứa anim 'open'")

	# Chờ dissolve tween (0.25s) của các rương đã mở khóa trước đó hoàn tất -> SealVisual phải biến mất hoàn toàn
	await create_timer(0.35).timeout
	for _f in range(3):
		await physics_frame
	var c_ar04 := scene.get_node_or_null("Gameplay/Arenas/Chest_Arena04") as Node3D
	var sv04 := c_ar04.get_node_or_null("SealVisual") if c_ar04 != null else null
	_assert(sv04 == null or not sv04.visible, "SealVisual (viền ngoài phong ấn) biến mất hoàn toàn sau khi mở khóa Chest_Arena04")
	if c_ar04 != null and c_ar04.has_method("can_highlight"):
		_assert(bool(c_ar04.call("can_highlight")) == false, "Chest_Arena04 đã mở nên can_highlight() == false")

	# Kiểm tra đủ 4 vũ khí (Kiếm, Quạt, Búa, Súng) đều mở được rương ở cự ly gần,
	# còn Súng bắn từ xa (> open_range) KHÔNG được mở rương!
	if player == null:
		return
	var chest_script := load("res://components/pickups/treasure_chest.gd")
	var bullet_script := load("res://entities/player_3d/gun_bullet.gd")
	var beam_script := load("res://entities/player_3d/gun_kameha_beam.gd")
	var test_host := Node3D.new()
	test_host.name = "ChestWeaponVerifyHost"
	scene.add_child(test_host)

	var make_test_chest := func(cname: String, pos: Vector3) -> StaticBody3D:
		var ch := chest_script.new() as StaticBody3D
		ch.name = cname
		ch.position = pos
		ch.set("amber", 15)
		if ch.has_method("_build_visuals"):
			ch.call("_build_visuals")
		test_host.add_child(ch)
		return ch

	var p_pos := player.global_position
	var fwd := Vector3.RIGHT
	if player.has_method("face_direction"):
		player.call("face_direction", fwd, true)

	# 1) Súng bắn TỪ XA (10m > open_range 3.2m): KHÔNG mở được rương & aim_at_nearest_enemy bỏ qua rương xa!
	var ch_far: StaticBody3D = make_test_chest.call("Chest_GunFarTest", p_pos + fwd * 10.0) as StaticBody3D
	for _f in range(3):
		await physics_frame
	player.call("switch_weapon", &"gun")
	var auto_far = player.call("aim_at_nearest_enemy")
	_assert(auto_far != ch_far, "Súng aim_at_nearest_enemy bỏ qua rương ngoài tầm open_range (10m > 3.2m)")
	var far_bullet: Area3D = bullet_script.new()
	far_bullet.set("caster", player)
	far_bullet.set("direction", fwd)
	far_bullet.set("speed", 45.0)
	far_bullet.set("max_distance", 20.0)
	test_host.add_child(far_bullet)
	far_bullet.global_position = p_pos + Vector3(0.0, 0.85, 0.0) + fwd * 0.6
	for _f in range(24):
		await physics_frame
		if not is_instance_valid(far_bullet):
			break
	_assert(bool(ch_far.get("is_open")) == false, "Súng bắn đạn thường từ xa (10m) KHÔNG mở được rương")

	var far_beam: Node3D = beam_script.new()
	far_beam.set("caster", player)
	far_beam.set("direction", fwd)
	far_beam.set("beam_length", 16.0)
	test_host.add_child(far_beam)
	far_beam.global_position = p_pos + Vector3(0.0, 0.85, 0.0) + fwd * 0.6
	for _f in range(5):
		await physics_frame
	_assert(bool(ch_far.get("is_open")) == false, "Súng bắn Kameha từ xa (10m) KHÔNG mở được rương")
	ch_far.queue_free()

	# 2) Cự ly GẦN (~1.9m): Kiếm, Quạt, Búa, Súng ĐỀU MỞ ĐƯỢC RƯƠNG!
	var ch_sword: StaticBody3D = make_test_chest.call("Chest_SwordClose", p_pos + fwd * 1.9) as StaticBody3D
	for _f in range(3):
		await physics_frame
	player.call("switch_weapon", &"sword")
	player.call("strike_objects")
	for _f in range(3):
		await physics_frame
	_assert(bool(ch_sword.get("is_open")) == true, "Vũ khí Kiếm (strike_objects) ở cự ly gần mở được rương")
	ch_sword.queue_free()

	var ch_fan: StaticBody3D = make_test_chest.call("Chest_FanClose", p_pos + fwd * 1.9) as StaticBody3D
	for _f in range(3):
		await physics_frame
	player.call("switch_weapon", &"fan")
	player.call("strike_objects")
	for _f in range(3):
		await physics_frame
	_assert(bool(ch_fan.get("is_open")) == true, "Vũ khí Quạt (strike_objects) ở cự ly gần mở được rương")
	ch_fan.queue_free()

	var ch_hammer: StaticBody3D = make_test_chest.call("Chest_HammerClose", p_pos + fwd * 1.9) as StaticBody3D
	for _f in range(3):
		await physics_frame
	player.call("switch_weapon", &"hammer")
	player.call("hammer_circle_strike", 0.65, 2.25, 7.5, false)
	for _f in range(3):
		await physics_frame
	_assert(bool(ch_hammer.get("is_open")) == true, "Vũ khí Búa (hammer_circle_strike) ở cự ly gần mở được rương")
	ch_hammer.queue_free()

	var ch_gun: StaticBody3D = make_test_chest.call("Chest_GunClose", p_pos + fwd * 2.1) as StaticBody3D
	for _f in range(3):
		await physics_frame
	player.call("switch_weapon", &"gun")
	var close_bullet: Area3D = bullet_script.new()
	close_bullet.set("caster", player)
	close_bullet.set("direction", fwd)
	close_bullet.set("speed", 42.0)
	close_bullet.set("max_distance", 12.0)
	test_host.add_child(close_bullet)
	close_bullet.global_position = p_pos + Vector3(0.0, 0.85, 0.0) + fwd * 0.5
	for _f in range(10):
		await physics_frame
		if not is_instance_valid(close_bullet) or bool(ch_gun.get("is_open")):
			break
	_assert(bool(ch_gun.get("is_open")) == true, "Vũ khí Súng (GunBullet) ở cự ly gần (2.1m <= open_range) mở được rương")

	player.call("switch_weapon", &"sword")
	test_host.queue_free()

	# Kiểm tra cầu thang DesertStair (@tool tái chế, chỉnh chiều cao/số bậc/độ dài/bề rộng/thành vịn)
	var layout_cls := load("res://tools/desert_v3_layout.gd")
	var expected_stairs: int = (layout_cls.get("STAIRS") as Array).size()
	var stairs_grp := scene.get_node_or_null("Stairs")
	_assert(stairs_grp != null and stairs_grp.get_child_count() == expected_stairs,
		"Stairs chứa đủ %d cầu thang DesertStair (thực tế=%d)" % [expected_stairs, stairs_grp.get_child_count() if stairs_grp != null else -1])
	if stairs_grp != null:
		var st0 := stairs_grp.get_node_or_null("Stair_0") as Node3D
		_assert(st0 != null and st0.scene_file_path == "res://entities/objects/desert/desert_stair.tscn",
			"Stair_0 dùng scene tái chế res://entities/objects/desert/desert_stair.tscn")
		if st0 != null:
			_assert(st0.get_node_or_null("MeshRoot/Step_0") != null and st0.get_node_or_null("StairBody/RampCollision") != null,
				"DesertStair trên map dựng đủ MeshRoot và StairBody/RampCollision")
	var stair_pck := load("res://entities/objects/desert/desert_stair.tscn") as PackedScene
	_assert(stair_pck != null, "Load được scene cầu thang độc lập desert_stair.tscn")
	if stair_pck != null:
		var dyn_st := stair_pck.instantiate() as Node3D
		scene.add_child(dyn_st)
		dyn_st.set("stair_width", 8.0)
		dyn_st.set("stair_length", 10.0)
		dyn_st.set("stair_height", 3.5)
		dyn_st.set("step_count", 11)
		dyn_st.set("has_rails", false)
		var mroot := dyn_st.get_node_or_null("MeshRoot")
		var has_11 := mroot != null and mroot.get_node_or_null("Step_10") != null and mroot.get_node_or_null("Step_11") == null
		var no_rails := mroot != null and mroot.get_node_or_null("RailL") == null and mroot.get_node_or_null("RailR") == null
		var ramp_cs := dyn_st.get_node_or_null("StairBody/RampCollision") as CollisionShape3D
		var ramp_ok := ramp_cs != null and ramp_cs.shape is BoxShape3D and absf((ramp_cs.shape as BoxShape3D).size.x - 8.4) < 0.05
		_assert(has_11 and no_rails and ramp_ok,
			"DesertStair cập nhật động đúng 11 bậc, ẩn Rail khi has_rails=false và khớp collider chiều rộng 8m")
		dyn_st.queue_free()

	# Kiểm tra Cổng Đá Làng (phóng to >= 1.4x, kẹp giữa vách đồi 2 bên, không chặn trụ hồi sinh hay ngã rẽ đường đất)
	var gate_tower := scene.get_node_or_null("Buildings/desert_gate_tower") as Node3D
	_assert(gate_tower != null and gate_tower.scale.x >= 1.4,
		"Buildings/desert_gate_tower đã phóng to (scale=%.2f >= 1.4)" % (gate_tower.scale.x if gate_tower != null else 0.0))
	if gate_tower != null:
		var terrain_n := scene.get_node_or_null("Terrain")
		var gate_tdata: Resource = terrain_n.get("data") as Resource if terrain_n != null else null
		if gate_tdata != null and gate_tdata.has_method("height_at"):
			var north_wing_y: float = float(gate_tdata.call("height_at", -63.5, 24.0))
			var south_wing_y: float = float(gate_tdata.call("height_at", -63.5, 45.0))
			var portal_y: float = float(gate_tdata.call("height_at", -63.5, 36.0))
			var east_flat_y: float = float(gate_tdata.call("height_at", -55.0, 36.0))
			_assert(north_wing_y >= 10.0 and south_wing_y >= 10.0 and absf(portal_y - 3.0) < 0.2 and absf(east_flat_y - 3.0) < 0.2,
				"Cổng Làng có vách đồi chặn 2 bên (N=%.2fm, S=%.2fm), lòng cổng & đường thẳng phía Đông phẳng %.2fm/%.2fm" % [north_wing_y, south_wing_y, portal_y, east_flat_y])
	var cp_gate := scene.get_node_or_null("Gameplay/Checkpoints/Checkpoint_VillageGate") as Node3D
	_assert(cp_gate != null and gate_tower != null and cp_gate.global_position.distance_to(gate_tower.global_position) >= 5.0,
		"Checkpoint_VillageGate nằm thoáng ngoài phạm vi trụ cổng đá (>= 5m)")
	if cp_gate != null:
		var cp_exclude: Array[RID] = exclude.duplicate()
		var st_cp: Array[Node] = [cp_gate]
		while not st_cp.is_empty():
			var n_cp: Node = st_cp.pop_back()
			if n_cp is CollisionObject3D:
				cp_exclude.append((n_cp as CollisionObject3D).get_rid())
			for c in n_cp.get_children():
				st_cp.append(c)
		_check_chest_clearance(space_state, cp_gate, cp_exclude, "Checkpoint_VillageGate", 1.2, 1.5)


func _verify_secret02_arena_puzzle(scene: Node3D) -> void:
	print("\n--- [12/12] Kiểm tra Secret02 Đấu Trường Tường Cong, Cổng Nam, Rương Ngoài & Bắn Qua Lỗ Vỡ SE ---")
	var s02 := scene.get_node_or_null("Gameplay/SecretAreas/Secret02_FanBuriedOasisVault") as Node3D
	_assert(s02 != null, "Tồn tại Secret02_FanBuriedOasisVault")
	if s02 == null:
		return

	var gate := s02.get_node_or_null("Gate_S02") as Node3D
	var target := s02.get_node_or_null("GunTarget_S02") as StaticBody3D
	var chest_s02 := s02.get_node_or_null("Chest_S02") as Node3D
	var chest_cross := scene.get_node_or_null("Gameplay/MainPuzzles/Chest_Crossroads") as Node3D
	var hint_oasis := scene.get_node_or_null("Gameplay/HintStones/Hint_AoLangOasis") as Node3D
	var player := scene.get_node_or_null("Player") as CharacterBody3D

	_assert(gate != null and gate.global_position.z > 33.5 and absf(gate.global_position.x + 5.75) < 0.25 and gate.get("is_open") == false,
		"Gate_S02 đặt tại hướng Nam đấu trường mở rộng và đang đóng ban đầu (z=%.2f)" % (gate.global_position.z if gate != null else -1.0))
	_assert(target != null and target.global_position.x < -8.0 and target.global_position.z < 24.5 and target.get("is_on") == false,
		"GunTarget_S02 đặt ở Tây Bắc bên trong đấu trường (%s)" % (str(target.global_position) if target != null else "null"))
	_assert(chest_s02 != null and chest_s02.global_position.z < 23.0 and absf(chest_s02.global_position.x + 5.75) < 0.25,
		"Chest_S02 đặt tại phía Bắc bên trong đấu trường (%s)" % (str(chest_s02.global_position) if chest_s02 != null else "null"))
	_assert(chest_cross != null and chest_cross.global_position.x < -9.5 and chest_cross.global_position.z > 33.0 and absf(chest_cross.global_position.x + 5.75) > 2.8,
		"Chest_Crossroads dời ra ngoài, bên trái cổng Nam sát tường ngoài (%s)" % (str(chest_cross.global_position) if chest_cross != null else "null"))
	_assert(hint_oasis != null and gate != null and hint_oasis.global_position.distance_to(gate.global_position) >= 3.5,
		"Hint_AoLangOasis né khỏi lối đi cổng Nam")
	var cp_cross := scene.get_node_or_null("Gameplay/Checkpoints/Checkpoint_Crossroads") as Node3D
	var hint_cross := scene.get_node_or_null("Gameplay/HintStones/Hint_Crossroads") as Node3D
	_assert(cp_cross != null and cp_cross.global_position.x < -25.5 and absf(cp_cross.global_position.y - 5.0) < 0.25,
		"Checkpoint_Crossroads dời sang bên trái cầu thang trên thềm 5.0m")
	_assert(hint_cross != null and hint_cross.global_position.x < -25.5 and absf(hint_cross.global_position.y - 5.0) < 0.25,
		"Hint_Crossroads dời sang bên trái cầu thang trên thềm 5.0m")

	# Foxy3D capsule (r=0.45, h=1.90) bị chặn tại lỗ vỡ tường Đông Nam (không chui lọt)
	var space_state := scene.get_world_3d().direct_space_state
	var breach_pos := Vector3(-4.5 + 6.30 * sin(PI * 0.25), 3.0, 28.0 + 6.30 * cos(PI * 0.25))
	for foxy_y in [0.95, 1.55]:
		var fq := PhysicsShapeQueryParameters3D.new()
		var cap := CapsuleShape3D.new()
		cap.radius = 0.45
		cap.height = 1.90
		fq.shape = cap
		fq.transform = Transform3D(Basis.IDENTITY, breach_pos + Vector3(0.0, foxy_y, 0.0))
		fq.collision_mask = 1
		var hits := space_state.intersect_shape(fq, 8)
		_assert(not hits.is_empty(), "Foxy3D capsule (1.90m) bị chặn tại lỗ vỡ SE ở y=%.2fm" % foxy_y)

	# Đứng ngoài góc Đông Nam: có line-of-sight và bắn đạn xuyên lỗ vỡ kích hoạt GunTarget_S02 -> mở Gate_S02
	_assert(player != null, "Tồn tại Player để kiểm thử bắn xuyên lỗ vỡ SE")
	if player != null and target != null and gate != null:
		var saved_p_pos := player.global_position
		var shoot_stand := Vector3(1.2, 3.0, 33.7)
		player.global_position = shoot_stand
		for _f in range(3):
			await physics_frame
		var has_los := bool(player.call("_has_gun_line_of_sight", target))
		_assert(has_los, "Foxy3D từ góc ngoài Đông Nam (1.2, 3.0, 33.7) có _has_gun_line_of_sight tới GunTarget_S02")

		player.call("switch_weapon", &"gun")
		var aimed := player.call("aim_at_nearest_enemy") as Node3D
		_assert(aimed == target,
			"Foxy3D aim_at_nearest_enemy() từ lỗ vỡ SE khóa đúng GunTarget_S02 (không bị OasisSunMoonTotem cướp ngắm; got=%s)" % (aimed.name if aimed != null else "null"))

		var bullet := player.call("spawn_gun_bullet") as Node3D
		_assert(bullet != null, "Foxy3D spawn_gun_bullet() bắn được viên đạn thật")
		for _f in range(35):
			await physics_frame
			if gate.get("is_open") == true and target.get("is_on") == true:
				break
		_assert(target.get("is_on") == true and gate.get("is_open") == true,
			"Đạn súng của Foxy3D bắn xuyên qua lỗ vỡ Đông Nam trúng GunTarget_S02 và mở Gate_S02")
		if bullet != null and is_instance_valid(bullet):
			bullet.queue_free()
		player.call("switch_weapon", &"sword")
		player.global_position = saved_p_pos

	# Kiểm tra mọi quái ForestEnemy trong scene chỉ có đúng 1 nhánh Visual/Model (không bị dính 2 mô hình chồng lên nhau)
	var dup_enemy_visuals := 0
	var checked_enemies := 0
	for n in scene.find_children("*", "CharacterBody3D", true, false):
		if not (n is ForestEnemy):
			continue
		checked_enemies += 1
		var model_roots := 0
		for c in n.get_children():
			if c.name == &"Visual" or c.get_node_or_null("Armature") != null or c.get_node_or_null("Body/Model") != null or not c.find_children("Armature", "", true, false).is_empty():
				model_roots += 1
		if model_roots != 1:
			dup_enemy_visuals += 1
	# Stage 1: Tạm bỏ 25 quái ở NWLockedZone & Arena02/10/11 (còn ~85/110 con), sẽ bật lại ở Stage 3
	_assert(checked_enemies >= 80 and dup_enemy_visuals == 0,
		"Mọi quái ForestEnemy (%d con) chỉ có đúng 1 mô hình hiển thị (không trùng Visual/Model; lỗi=%d)" % [checked_enemies, dup_enemy_visuals])


func _verify_border_walls_and_water_kill_zone(scene: Node3D, tdata: ForestTerrainData) -> void:
	print("\n--- [13/14] Kiểm tra InvisibleBoundaryWalls (DesertBorder) & WaterKillZone (Instant Respawn) ---")
	var layout_cls := load("res://tools/desert_v3_layout.gd")
	var space := scene.get_world_3d().direct_space_state
	var border_body := scene.get_node_or_null("DesertBorder/InvisibleBoundaryWalls") as StaticBody3D
	_assert(border_body != null and border_body.get_child_count() > 100,
		"DesertBorder/InvisibleBoundaryWalls tồn tại với %d CollisionShape3D" % (border_body.get_child_count() if border_body else 0))

	if border_body != null:
		var wall_boxes: Array[Array] = []
		for ch in border_body.get_children():
			if ch is CollisionShape3D and (ch as CollisionShape3D).shape is BoxShape3D:
				var cs := ch as CollisionShape3D
				var b := cs.shape as BoxShape3D
				wall_boxes.append([cs.global_position, b.size * 0.5])

		var box_hits_xz := func(pt: Vector2, margin: float) -> bool:
			for wb in wall_boxes:
				var c: Vector3 = wb[0]
				var h: Vector3 = wb[1]
				if absf(pt.x - c.x) < h.x + margin and absf(pt.y - c.z) < h.z + margin:
					return true
			return false

		var blocked_points: Array[String] = []
		var check_pts: Array[Array] = [
			["Spawn", Vector2(layout_cls.SPAWN.x, layout_cls.SPAWN.z)],
			["Quiz1Pit", (layout_cls.QUIZ1_PIT as Rect2).get_center()],
			["Quiz2Pit", (layout_cls.QUIZ2_PIT as Rect2).get_center()],
			["PyramidDoorway", Vector2(105.0, -4.0)],
			["NextMapPortalGoal", Vector2(115.0, -4.0)],
			["AqueductNorthCave", Vector2(-86.0, -76.5)],
			["AqueductNorthCaveMouth", Vector2(-86.0, -70.5)],
		]
		for ar in layout_cls.ARENAS:
			check_pts.append(["Arena:%s" % ar[0], Vector2(float(ar[1]), float(ar[2]))])
		for isl in layout_cls.ISLANDS:
			check_pts.append(["Island:%s" % isl[0], Vector2(float(isl[2]), float(isl[3]))])
		for st in layout_cls.STAIRS:
			var x0 := float(st[0])
			var z0 := float(st[1])
			var x1 := float(st[2])
			var z1 := float(st[3])
			check_pts.append(["StairMid", Vector2((x0 + x1) * 0.5, (z0 + z1) * 0.5)])
		for br in layout_cls.BRIDGES:
			var bx0 := float(br[1])
			var bz0 := float(br[2])
			var bx1 := float(br[3])
			var bz1 := float(br[4])
			check_pts.append(["BridgeMid:%s" % br[0], Vector2((bx0 + bx1) * 0.5, (bz0 + bz1) * 0.5)])
		for sk_key in layout_cls.SECRETS.keys():
			var sp3: Vector3 = layout_cls.SECRETS[sk_key]
			check_pts.append(["Secret:%s" % sk_key, Vector2(sp3.x, sp3.z)])
		for s03_node_name in ["Chest_S03", "Seed_S03", "Gate_S03", "GunTarget_S03"]:
			var s03_node := scene.find_child(s03_node_name, true, false) as Node3D
			if s03_node != null:
				check_pts.append(["Secret03Node:%s" % s03_node_name, Vector2(s03_node.global_position.x, s03_node.global_position.z)])
		for path_def in layout_cls.PATHS:
			var pts_arr: Array = path_def[3]
			for pi in range(pts_arr.size()):
				var p2 := Vector2(float(pts_arr[pi][0]), float(pts_arr[pi][1]))
				check_pts.append(["Path:%s[%d]" % [path_def[0], pi], p2])

		for cp_entry in check_pts:
			if box_hits_xz.call(cp_entry[1], 0.45):
				blocked_points.append(cp_entry[0])
		_assert(blocked_points.is_empty(),
			"InvisibleBoundaryWalls không chặn bất kỳ lối đi/cầu/thang/secret/quiz/portal nào (blocked=%s)" % str(blocked_points.slice(0, 5)))

		# Không dựng rào quanh K_TREE nội địa (tách rời rìa ngoài), dù rìa bắc Secret03 nối vào dải K_TREE biên bắc
		var b_grid = ResourceLoader.load("res://tools/desert_v3_builder.gd").new()
		b_grid._parse_layout()
		b_grid._build_fine(false)
		var outer_mask: PackedByteArray = b_grid._compute_outer_perimeter_mask()
		var interior_tree_cells := 0
		var interior_tree_walled := 0
		for gj in range(b_grid._fd):
			for gi in range(b_grid._fw):
				var gk: int = gj * b_grid._fw + gi
				if b_grid._fk[gk] == b_grid.K_TREE and outer_mask[gk] == 0:
					interior_tree_cells += 1
					var gpt := Vector2(b_grid._fx(gi), b_grid._fz(gj))
					if box_hits_xz.call(gpt, -0.05):
						interior_tree_walled += 1
		_assert(interior_tree_cells > 1000 and interior_tree_walled == 0,
			"InvisibleBoundaryWalls KHÔNG dựng rào quanh %d ô K_TREE nội địa (walled=%d)" % [interior_tree_cells, interior_tree_walled])

		# Chặn rìa ngoài tại cả 4 hướng trước khi tới mép vực ngoài cùng
		var excl_all := _collect_non_barrier_rids(scene)
		var rim_probes := [
			["WestRim", Vector3(-108.0, 25.0, 36.0), Vector3(-142.0, 25.0, 36.0), -138.0, "x>"],
			["NorthRim", Vector3(14.0, 25.0, -72.0), Vector3(14.0, 25.0, -110.0), -106.0, "z>"],
			["SouthRim", Vector3(-60.0, 25.0, 70.0), Vector3(-60.0, 25.0, 110.0), 104.0, "z<"],
			["EastRim", Vector3(180.0, 25.0, -4.0), Vector3(222.0, 25.0, -4.0), 216.0, "x<"],
		]
		var rim_ok := true
		var west_shifted_ok := false
		var rim_info: Array[String] = []
		for rp in rim_probes:
			var q_rim := PhysicsRayQueryParameters3D.create(rp[1], rp[2])
			q_rim.exclude = excl_all
			var res_rim := space.intersect_ray(q_rim)
			var hit_col = res_rim.get("collider", null) if not res_rim.is_empty() else null
			var hp: Vector3 = res_rim.get("position", Vector3.ZERO) if not res_rim.is_empty() else Vector3.ZERO
			var before_void := false
			match String(rp[4]):
				"x>": before_void = hp.x > float(rp[3])
				"x<": before_void = hp.x < float(rp[3])
				"z>": before_void = hp.z > float(rp[3])
				"z<": before_void = hp.z < float(rp[3])
			if String(rp[0]) == "WestRim" and hit_col == border_body and hp.x < -112.0 and hp.x > -138.0:
				west_shifted_ok = true
			if hit_col != border_body or not before_void:
				rim_ok = false
			rim_info.append("%s=%s@(%.1f,%.1f)" % [rp[0], hit_col.name if hit_col else "miss", hp.x, hp.z])
		_assert(rim_ok and west_shifted_ok, "InvisibleBoundaryWalls chặn cả 4 hướng rìa cồn cát trước mép vực ngoài & tường Tây đã dời ra xa (<-112m) (%s)" % ", ".join(rim_info))

		# Kiểm tra mở rộng Làng Tây Nam (13 công trình ở Bắc, Tây, Nam bờ làng + 3 nhà mới + bỏ 5 nhà cũ + góc 2 nhà tím)
		var buildings_root := scene.get_node_or_null("Buildings")
		var v_total := 0
		var v_north := 0
		var v_west := 0
		var v_south := 0
		var has_n_nw := false
		var has_n_mid := false
		var has_e_bazaar := false
		var rot_se_ok := false
		var rot_sw_ok := false
		var removed_x_found := 0
		var removed_targets := [
			Vector2(-97.5, 26.0),
			Vector2(-84.0, 24.5),
			Vector2(-74.5, 22.8),
			Vector2(-82.5, 46.8),
			Vector2(-74.5, 53.2),
		]
		if buildings_root != null:
			for bn in buildings_root.get_children():
				if bn is Node3D:
					var bn3 := bn as Node3D
					var bp := bn3.global_position
					var bp2 := Vector2(bp.x, bp.z)
					if bp.x < -60.0 and bp.z >= 8.0 and bp.z <= 60.0:
						v_total += 1
						if bp.z < 20.0:
							v_north += 1
						if bp.x < -105.0:
							v_west += 1
						if bp.z > 44.0:
							v_south += 1
						if bp2.distance_to(Vector2(-97.0, 14.0)) < 0.5:
							has_n_nw = true
						if bp2.distance_to(Vector2(-85.0, 14.2)) < 0.5:
							has_n_mid = true
						if bp2.distance_to(Vector2(-71.0, 23.2)) < 0.5:
							has_e_bazaar = true
						if bp2.distance_to(Vector2(-73.0, 46.0)) < 0.5 and absf(angle_difference(bn3.rotation.y, deg_to_rad(-140.0))) < 0.05:
							rot_se_ok = true
						if bp2.distance_to(Vector2(-95.0, 54.0)) < 0.5 and absf(angle_difference(bn3.rotation.y, deg_to_rad(150.0))) < 0.05:
							rot_sw_ok = true
						for rt in removed_targets:
							if bp2.distance_to(rt) < 0.5:
								removed_x_found += 1
		_assert(v_total >= 12 and v_north >= 4 and v_west >= 4 and v_south >= 3,
			"Làng Tây Nam mở rộng có %d công trình (Bắc=%d, Tây=%d, Nam=%d)" % [v_total, v_north, v_west, v_south])
		_assert(has_n_nw and has_n_mid and has_e_bazaar and removed_x_found == 0,
			"Làng Tây Nam đã thêm đủ 3 nhà mới (NW=%s, Mid=%s, Bazaar=%s) và xóa sạch 5 nhà/lều cũ (found=%d)" % [str(has_n_nw), str(has_n_mid), str(has_e_bazaar), removed_x_found])
		_assert(rot_se_ok and rot_sw_ok,
			"2 căn nhà góc Nam đã xoay đúng hướng quay vào quảng trường làng (SE=%s, SW=%s)" % [str(rot_se_ok), str(rot_sw_ok)])

		# Kiểm tra toàn bộ nhà ở desert_region_v3 đều có collider cao >= 12m chặn leo lên nóc
		var house_nodes: Array[Node3D] = []
		if buildings_root != null:
			for bn in buildings_root.get_children():
				if bn is Node3D:
					var spath := bn.scene_file_path
					if spath.ends_with("desert_house_1f.tscn") or spath.ends_with("desert_house_2f.tscn") or spath.ends_with("desert_bazaar_shop.tscn"):
						house_nodes.append(bn as Node3D)
		var nw_exc_houses := scene.get_node_or_null("Gameplay/MainPuzzles/Cluster4_NorthDamAndFalls/NorthwestBasinExcavation")
		if nw_exc_houses != null:
			for rname in ["ExcavatedRuinHouse_SW", "ExcavatedRuinHouse_S"]:
				var rn := nw_exc_houses.get_node_or_null(rname) as Node3D
				if rn != null:
					house_nodes.append(rn)
		var solid_decor_houses := scene.get_node_or_null("Decor/Solid")
		if solid_decor_houses != null:
			for sn in solid_decor_houses.get_children():
				if sn is Node3D and String(sn.name).begins_with("ruined_house_"):
					house_nodes.append(sn as Node3D)

		var low_roof_houses: Array[String] = []
		var house_types_blocked: Dictionary = {}
		for hn in house_nodes:
			var max_top_rel := -INF
			for cs_node in hn.find_children("*", "CollisionShape3D", true, false):
				var cs := cs_node as CollisionShape3D
				if cs == null or cs.disabled or not (cs.shape is BoxShape3D):
					continue
				var bshape := cs.shape as BoxShape3D
				var top_rel := cs.global_position.y + cs.global_transform.basis.y.length() * bshape.size.y * 0.5 - hn.global_position.y
				max_top_rel = maxf(max_top_rel, top_rel)
			if max_top_rel < 12.0:
				low_roof_houses.append("%s(top=%.2f)" % [hn.name, max_top_rel])

			var type_key := hn.scene_file_path.get_file()
			if type_key.is_empty():
				type_key = "ruined_house"
			if not bool(house_types_blocked.get(type_key, false)):
				var probe_y := hn.global_position.y + 3.2
				var target_pt := Vector3(hn.global_position.x, probe_y, hn.global_position.z)
				for dir_v in [Vector3(6.5, 0.0, 0.0), Vector3(-6.5, 0.0, 0.0), Vector3(0.0, 0.0, 6.5), Vector3(0.0, 0.0, -6.5)]:
					var qh := PhysicsRayQueryParameters3D.create(target_pt + dir_v, target_pt)
					qh.exclude = excl_all
					var rh := space.intersect_ray(qh)
					if not rh.is_empty() and rh.get("collider") == hn:
						house_types_blocked[type_key] = true
						break

		_assert(house_nodes.size() >= 15 and low_roof_houses.is_empty(),
			"Tất cả %d ngôi nhà đều có collider chống leo nóc >= 12m (thấp=%s)" % [house_nodes.size(), str(low_roof_houses)])
		_assert(
			bool(house_types_blocked.get("desert_house_1f.tscn", false))
			and bool(house_types_blocked.get("desert_house_2f.tscn", false))
			and bool(house_types_blocked.get("desert_bazaar_shop.tscn", false))
			and (bool(house_types_blocked.get("ruined_house_a.tscn", false)) or bool(house_types_blocked.get("ruined_house_b.tscn", false))),
			"Raycast ngang ở độ cao nhảy (base+3.2m) bị chặn bởi từng loại nhà (%s)" % str(house_types_blocked)
		)

		# Kiểm tra vật chặn hiển thị dọc theo tường vô hình & dữ liệu MultiMesh Decor/Batched
		var solid_decor := scene.get_node_or_null("Decor/Solid")
		var border_blocker_count := 0
		var village_fence_count := 0
		var quad_counts := {"NW": 0, "NE": 0, "SW": 0, "SE": 0}
		if solid_decor != null:
			for sn in solid_decor.get_children():
				if not (sn is Node3D):
					continue
				var sp := (sn as Node3D).global_position
				var near_wall := false
				for wb in wall_boxes:
					var c: Vector3 = wb[0]
					var h: Vector3 = wb[1]
					var dx := maxf(0.0, absf(sp.x - c.x) - h.x)
					var dz := maxf(0.0, absf(sp.z - c.z) - h.z)
					if dx * dx + dz * dz <= 16.0:
						near_wall = true
						break
				if not near_wall:
					continue
				border_blocker_count += 1
				var sn_name := String(sn.name)
				if sn_name.begins_with("desert_broken_fence_") and sp.x <= -55.0 and sp.z >= 5.0 and sp.z <= 68.0:
					village_fence_count += 1
				if sn_name.begins_with("sandstone_boulder_") or sn_name.begins_with("sandstone_pillar_") or sn_name.begins_with("ruin_pillar_") or sn_name.begins_with("cactus_") or sn_name.begins_with("dead_tree_"):
					var qkey := ("N" if sp.z < 0.0 else "S") + ("W" if sp.x < 0.0 else "E")
					quad_counts[qkey] = int(quad_counts[qkey]) + 1
		_assert(
			border_blocker_count >= 120
			and village_fence_count >= 4
			and int(quad_counts["NW"]) > 0 and int(quad_counts["NE"]) > 0
			and int(quad_counts["SW"]) > 0 and int(quad_counts["SE"]) > 0,
			"Vật chặn hiển thị dọc tường vô hình đủ dày (%d props, village_fences=%d, quads=%s)" % [border_blocker_count, village_fence_count, str(quad_counts)]
		)

		var batched_n := scene.get_node_or_null("Decor/Batched")
		var batched_total := 0
		var batched_empty := 0
		if batched_n != null:
			for bm in batched_n.get_children():
				if bm is MultiMeshInstance3D:
					batched_total += 1
					var mm := (bm as MultiMeshInstance3D).multimesh
					if mm == null or mm.instance_count <= 0 or mm.buffer.is_empty():
						batched_empty += 1
		_assert(batched_total >= 40 and batched_empty == 0,
			"Decor/Batched có %d MultiMeshInstance3D đều có buffer hợp lệ (rỗng=%d)" % [batched_total, batched_empty])

	# Kiểm tra Water/WaterKillZone & Instant Respawn
	var wkz := scene.get_node_or_null("Water/WaterKillZone") as Area3D
	_assert(
		wkz != null
		and bool(wkz.get("instant_respawn")) == true
		and wkz.collision_mask == 3
		and wkz.monitoring == true
		and wkz.monitorable == false
		and wkz.get_child_count() > 50,
		"Water/WaterKillZone tồn tại với instant_respawn=true, mask=3, %d shapes" % (wkz.get_child_count() if wkz else 0)
	)
	if wkz != null:
		var wk_boxes: Array[Array] = []
		for ch in wkz.get_children():
			if ch is CollisionShape3D and (ch as CollisionShape3D).shape is BoxShape3D:
				var cs := ch as CollisionShape3D
				wk_boxes.append([cs.global_position, (cs.shape as BoxShape3D).size * 0.5])

		var wkz_hits_capsule := func(stand_pos: Vector3) -> bool:
			var r := 0.45
			var y_min := stand_pos.y + 0.02
			var y_max := stand_pos.y + 1.90
			for wb in wk_boxes:
				var c: Vector3 = wb[0]
				var h: Vector3 = wb[1]
				if absf(stand_pos.x - c.x) < h.x + r and absf(stand_pos.z - c.z) < h.z + r and y_min < c.y + h.y and y_max > c.y - h.y:
					return true
			return false

		var safe_water_stands: Array[Array] = [
			["Spawn", Vector3(-92.0, 3.0, 48.0)],
			["OasisCenterIsland", Vector3(27.0, 3.0, 48.0)],
			["AoLangShore", Vector3(-85.5, 3.0, 38.5)],
			["SongNamShore", Vector3(-24.0, 3.0, 42.5)],
			["AoLangPier", Vector3(-87.0, 3.025, 40.5)],
			["BrokenWoodenPier_Decor", Vector3(8.5, 3.695, 56.5)],
			["OasisParkour_Plank1", Vector3(12.4, 2.94, 38.8)],
			["OasisParkour_Crates1", Vector3(16.2, 3.05, 39.2)],
			["OasisParkour_Plank2", Vector3(18.8, 2.94, 42.3)],
			["HoNuiParkour_Plank1", Vector3(-19.4, 6.94, -62.0)],
			["HoNuiParkour_Crates1", Vector3(-22.5, 7.06, -64.4)],
			["HoNuiParkour_Plank2", Vector3(-25.2, 6.94, -67.2)],
		]
		for br in layout_cls.BRIDGES:
			var mx := (float(br[1]) + float(br[3])) * 0.5
			var mz := (float(br[2]) + float(br[4])) * 0.5
			var by := float(layout_cls.call("y_from_h", int(br[6])))
			safe_water_stands.append(["Bridge:%s" % br[0], Vector3(mx, by, mz)])
		var wk_false_hits: Array[String] = []
		for sws in safe_water_stands:
			if wkz_hits_capsule.call(sws[1]):
				wk_false_hits.append(sws[0])
		_assert(wk_false_hits.is_empty(),
			"WaterKillZone không kích hoạt nhầm trên bờ/đảo/cầu/bến/thùng nổi (overlaps=%s)" % str(wk_false_hits))

		# Runtime test instant respawn khi rơi xuống Ao Làng (cả tâm hồ cũ) và Hồ Ốc Đảo
		var player := scene.get_node_or_null("Player") as CharacterBody3D
		var p_health := player.get_node_or_null("Health") if player != null else null
		if player != null and p_health != null:
			var saved_respawn := Vector3(scene.get("respawn_position"))
			var saved_ppos := player.global_position
			var safe_cp := Vector3(-92.0, 3.0, 48.0)
			scene.set("respawn_position", safe_cp)

			for w_spot in [
				["AoLang", Vector3(-99.5, 1.2, 38.5)],
				["AoLangCenter", Vector3(-94.5, 1.2, 38.5)],
				["HoOcDao", Vector3(16.0, 1.2, 54.0)],
			]:
				p_health.set("hp", 13)
				player.set("_air_top_y", 25.0)
				player.velocity = Vector3(4.0, -9.0, 0.0)
				player.global_position = w_spot[1]
				for _wf in range(3):
					await physics_frame
				_assert(
					player.global_position.distance_to(safe_cp) < 0.35
					and bool(scene.get("is_respawning")) == false
					and player.velocity.length() < 0.05
					and int(p_health.get("hp")) == 13
					and float(player.get("_air_top_y")) <= 4.0,
					"Rơi xuống nước %s -> hồi sinh TỨC THÌ về checkpoint (không delay, HP giữ nguyên 13, reset velocity & _air_top_y)" % w_spot[0]
				)

			p_health.set("hp", 20)
			scene.set("respawn_position", saved_respawn)
			player.velocity = Vector3.ZERO
			player.global_position = saved_ppos

			# Kiểm tra tất cả các cầu trong L.BRIDGES có đủ 2 dốc dẫn (ApproachRampNegZ/PosZ) và người chơi đi bộ thẳng qua 2 đầu cầu mượt mà KHÔNG cần nhảy
			var saved_p_phys := player.is_physics_processing()
			player.set_physics_process(false)
			var bridge_walk_failures: Array[String] = []
			var bridge_ramp_ok := true
			for br in layout_cls.BRIDGES:
				var b_name := String(br[0])
				var bx0 := float(br[1])
				var bz0 := float(br[2])
				var bx1 := float(br[3])
				var bz1 := float(br[4])
				var bh_bank := int(br[6])
				var by_bank := float(layout_cls.call("y_from_h", bh_bank))

				var b_node := scene.get_node_or_null("Bridges/" + b_name) as Node3D
				if b_node == null or b_node.get_node_or_null("ApproachRampNegZ") == null or b_node.get_node_or_null("ApproachRampPosZ") == null:
					bridge_ramp_ok = false
					bridge_walk_failures.append(b_name + "(missing_ramps)")
					continue

				var was_submerged := false
				var saved_by := b_node.position.y
				var saved_b_phys := b_node.is_physics_processing()
				if "is_raised" in b_node and not bool(b_node.get("is_raised")):
					was_submerged = true
					b_node.set_physics_process(false)
					b_node.set("is_raised", true)
					b_node.position.y = float(b_node.get("_base_y"))
					for c in b_node.get_children():
						if c is CollisionShape3D:
							(c as CollisionShape3D).disabled = false
					await physics_frame

				var p_a := Vector3(bx0, by_bank, bz0)
				var p_b := Vector3(bx1, by_bank, bz1)
				var b_mid := (p_a + p_b) * 0.5
				var b_dir := (p_b - p_a).normalized()
				var walk_dist := p_a.distance_to(p_b) * 0.5 + 2.0
				var walk_steps := maxi(42, int(ceil(walk_dist / (6.5 * 0.016))) + 4)

				for side_idx in range(2):
					var walk_dir: Vector3 = b_dir if side_idx == 0 else -b_dir
					var start_end: Vector3 = p_a if side_idx == 0 else p_b
					var start_pos: Vector3 = start_end - walk_dir * 2.0 + Vector3(0.0, 0.08, 0.0)
					player.global_position = start_pos
					player.velocity = Vector3.ZERO
					for _step in range(walk_steps):
						player.velocity.x = walk_dir.x * 6.5
						player.velocity.z = walk_dir.z * 6.5
						player.velocity.y -= 24.0 * 0.016
						player.move_and_slide()
						if player.is_on_floor() and player.velocity.y < 0.0:
							player.velocity.y = 0.0
					var final_flat := Vector2(player.global_position.x - b_mid.x, player.global_position.z - b_mid.z).length()
					if final_flat > 2.2 or player.global_position.y < by_bank - 0.05:
						bridge_walk_failures.append("%s(side=%d,dist=%.2f,y=%.2f)" % [b_name, side_idx, final_flat, player.global_position.y])

				if was_submerged:
					b_node.set("is_raised", false)
					b_node.position.y = saved_by
					for c in b_node.get_children():
						if c is CollisionShape3D:
							(c as CollisionShape3D).disabled = true
					b_node.set_physics_process(saved_b_phys)
					await physics_frame

			player.velocity = Vector3.ZERO
			player.global_position = saved_ppos
			player.set_physics_process(saved_p_phys)
			_assert(bridge_ramp_ok and bridge_walk_failures.is_empty(),
				"Cả %d cây cầu trong L.BRIDGES có đủ ApproachRampNegZ/PosZ và người chơi đi bộ thẳng qua 2 đầu cầu mượt mà không cần nhảy (failures=%s)" % [layout_cls.BRIDGES.size(), str(bridge_walk_failures)])


func _verify_arena_summon_regression(pck: PackedScene) -> void:
	print("\n--- [14/14] Regression Test ArenaEncounter: Hạ Elite trước quái triệu hồi (Wraith & Cobra) ---")
	var sm := root.get_node_or_null("SaveManager")
	if sm != null:
		sm.call("set_value", "progress_world", "cleared_nodes", null)
		sm.call("set_value", "progress_world", "node_states", null)
		sm.call("set_value", "progress_chests", "opened", null)
		sm.call("set_value", "progress", "amber", null)

	var sc2 := pck.instantiate() as Node3D
	root.add_child(sc2)
	for _i in range(6):
		await physics_frame

	var player2 := sc2.get_node_or_null("Player") as Node3D
	var cases := [
		["Gameplay/Arenas/Arena04_TempleCourtyard", "Gameplay/Arenas/Chest_Arena04", "desert_sandstorm_wraith.gd", "StormWisp"],
		["Gameplay/Arenas/Arena14_QuangTruongCapTruot", "Gameplay/Arenas/ZiplineSquareChest", "desert_dune_cobra.gd", "SummonViper"],
	]
	for cinfo in cases:
		var ar := sc2.get_node_or_null(cinfo[0]) as Area3D
		var chest := sc2.get_node_or_null(cinfo[1]) as Node3D
		_assert(ar != null and chest != null and player2 != null,
			"Regression setup: tồn tại %s & %s" % [cinfo[0].get_file(), cinfo[1].get_file()])
		if ar == null or chest == null or player2 == null:
			continue
		ar.set("close_delay", 0.05)
		ar.set("wave_delay", 0.05)
		player2.global_position = ar.global_position + Vector3(0.0, 0.2, 0.0)
		ar.call("start")
		await create_timer(0.15).timeout
		var w1 := ar.get_node_or_null("Wave1")
		if w1 != null:
			for en in w1.get_children():
				if en is ForestEnemy and not (en as ForestEnemy).is_dead():
					(en as ForestEnemy).take_hit(9999.0, Vector3.FORWARD)
		await create_timer(0.20).timeout
		_assert(int(ar.get("wave")) == 1, "%s đã chuyển sang Wave2 sau khi dọn Wave1" % ar.name)

		var w2 := ar.get_node_or_null("Wave2")
		var elite: ForestEnemy = null
		if w2 != null:
			for en in w2.get_children():
				if en is ForestEnemy and (en as ForestEnemy).get_script().resource_path.ends_with(cinfo[2]):
					elite = en as ForestEnemy
					break
		_assert(elite != null, "%s/Wave2 tìm thấy Elite (%s)" % [ar.name, cinfo[2]])
		if elite != null:
			elite.call("_summon")
			for _f in range(3):
				await physics_frame
			var summons: Array[ForestEnemy] = []
			for en in w2.get_children():
				if en is ForestEnemy and String(en.name).begins_with(cinfo[3]):
					summons.append(en as ForestEnemy)
			var radii_ok := not summons.is_empty()
			for sm_e in summons:
				if not is_equal_approx(sm_e.detect_radius, 40.0) or not is_equal_approx(sm_e.leash_radius, 60.0):
					radii_ok = false
			_assert(radii_ok,
				"%s: Elite triệu hồi %d %s (detect=40, leash=60)" % [ar.name, summons.size(), cinfo[3]])

			# Hạ Elite TRƯỚC khi hạ quái triệu hồi -> Arena KHÔNG được kết thúc sớm
			elite.take_hit(9999.0, Vector3.FORWARD)
			for _f in range(4):
				await physics_frame
			_assert(not bool(ar.get("done")) and bool(chest.get("is_locked")),
				"%s: Hạ Elite trước khi hạ %s -> Arena giữ nguyên chưa mở rương (không softlock/không bỏ sót)" % [ar.name, cinfo[3]])

			# Hạ toàn bộ quái còn lại (bao gồm quái triệu hồi) -> Arena phải kết thúc & mở rương
			for en in w2.get_children():
				if en is ForestEnemy and not (en as ForestEnemy).is_dead():
					(en as ForestEnemy).take_hit(9999.0, Vector3.FORWARD)
			await create_timer(0.20).timeout
			_assert(bool(ar.get("done")) and not bool(chest.get("is_locked")),
				"%s: Hạ nốt %s & quái Wave2 -> Arena hoàn tất (done=true) và mở khóa %s!" % [ar.name, cinfo[3], chest.name])

	root.remove_child(sc2)
	sc2.queue_free()
	for _i in range(4):
		await process_frame


func _verify_wayfinding_and_shortcuts(scene: Node3D, tdata: ForestTerrainData) -> void:
	print("\n--- [15/15] Kiểm tra Wayfinding, Sông rộng >= 10m, DrawBridge Sông Bắc, Concept C SanctuaryTerrace ---")
	var wf := scene.get_node_or_null("Gameplay/Wayfinding") as Node3D
	_assert(wf != null, "Wayfinding: Tồn tại node Gameplay/Wayfinding")
	if wf == null:
		return

	var layout_cls := load("res://tools/desert_v3_layout.gd")
	var player := scene.get_node_or_null("Player") as CharacterBody3D
	_assert(player != null, "Wayfinding: Tồn tại Player để kiểm thử công tắc lối tắt")
	var saved_ppos := player.global_position if player != null else Vector3.ZERO
	var space := scene.get_world_3d().direct_space_state

	# a) Đã gỡ bỏ Bridge_SongBac_North, Bridge_NorthOasis, OasisRuinsShortcutGate & OasisRuinsShortcutSwitch
	_assert(
		scene.get_node_or_null("Bridges/Bridge_SongBac_North") == null
		and scene.get_node_or_null("Bridges/Bridge_NorthOasis") == null,
		"Wayfinding [15a]: Đã gỡ bỏ Bridges/Bridge_SongBac_North & Bridges/Bridge_NorthOasis"
	)
	_assert(
		wf.get_node_or_null("OasisRuinsShortcutGate") == null
		and wf.get_node_or_null("OasisRuinsShortcutSwitch") == null,
		"Wayfinding [15a]: Đã gỡ bỏ OasisRuinsShortcutGate & OasisRuinsShortcutSwitch"
	)

	# b) Sông Nam & Sông Bắc mở rộng >= 10.0m (chặn nhảy+dash ~9.7m) & 2 cầu dài bắc gọn
	var water_widths: Dictionary = {}
	for w_def in layout_cls.WATERS:
		water_widths[String(w_def[0])] = float(w_def[3])
	_assert(
		float(water_widths.get("SongNam", 0.0)) >= 10.0
		and float(water_widths.get("SongBac_T1", 0.0)) >= 10.0
		and float(water_widths.get("SongBac_T2", 0.0)) >= 10.0
		and float(water_widths.get("SongBac_T3", 0.0)) >= 10.0,
		"Wayfinding [15b]: Layout WATERS mở rộng >= 10.0m (SongNam=%.1fm, T1=%.1fm, T2=%.1fm, T3=%.1fm)" % [
			float(water_widths.get("SongNam", 0.0)),
			float(water_widths.get("SongBac_T1", 0.0)),
			float(water_widths.get("SongBac_T2", 0.0)),
			float(water_widths.get("SongBac_T3", 0.0)),
		]
	)
	if tdata != null:
		var measure_gap := func(center: Vector2, perp_dir: Vector2, threshold_y: float) -> float:
			var best_run := 0
			var cur_run := 0
			var step := 0.5
			for si in range(-24, 25):
				var p := center + perp_dir * (float(si) * step)
				if tdata.height_at(p.x, p.y) < threshold_y:
					cur_run += 1
					best_run = maxi(best_run, cur_run)
				else:
					cur_run = 0
			return float(best_run) * step
		var sn_gap: float = measure_gap.call(Vector2(-24.0, 52.0), Vector2(0.0, 1.0), 2.4)
		var sb2_gap: float = measure_gap.call(Vector2(-4.0, -8.0), Vector2(14.0, -5.0).normalized(), 4.4)
		var sb1_gap: float = measure_gap.call(Vector2(10.0, 22.0), Vector2(22.0, -8.5).normalized(), 2.4)
		_assert(
			sn_gap >= 10.0 and sb2_gap >= 10.0 and sb1_gap >= 10.0,
			"Wayfinding [15b]: Khe nước thực tế trên terrain >= 10.0m chặn nhảy+dash (SongNam=%.1fm, SongBac_T2=%.1fm, SongBac_T1=%.1fm)" % [sn_gap, sb2_gap, sb1_gap]
		)

	var br_sn := scene.get_node_or_null("Bridges/Bridge_SongNam") as Node3D
	var br_sbu := scene.get_node_or_null("Bridges/Bridge_SongBac_Upper") as Node3D
	var sn_len := 0.0
	var sbu_len := 0.0
	for br in layout_cls.BRIDGES:
		var blen := Vector2(float(br[1]), float(br[2])).distance_to(Vector2(float(br[3]), float(br[4])))
		if String(br[0]) == "Bridge_SongNam":
			sn_len = blen
		elif String(br[0]) == "Bridge_SongBac_Upper":
			sbu_len = blen
	_assert(
		br_sn != null and sn_len >= 13.0 and br_sbu != null and sbu_len >= 13.5,
		"Wayfinding [15b]: Bridge_SongNam (%.2fm >= 13.0m) & Bridge_SongBac_Upper (%.2fm >= 13.5m) kéo dài bắc gọn 2 bờ sông rộng" % [sn_len, sbu_len]
	)

	# c) Bridges/Bridge_SongBac_Crossroads (DrawBridge bản lề Bờ Đông -> Bờ Tây, không CameraFocus) + NorthRiverShortcutSwitch
	var br_cross := scene.get_node_or_null("Bridges/Bridge_SongBac_Crossroads") as Node3D
	var north_sw := wf.get_node_or_null("NorthRiverShortcutSwitch") as Area3D
	var exp_east := Vector3(5.2, 5.0, -5.4)
	var exp_west := Vector3(-7.0, 5.0, 1.4)
	var tip_world := br_cross.global_transform * Vector3(0.0, 0.0, -float(br_cross.get("length"))) if br_cross != null else Vector3.ZERO
	_assert(
		br_cross != null and br_cross is DrawBridge
		and bool(br_cross.get("use_camera_focus")) == false
		and br_cross.global_position.distance_to(exp_east) < 0.15
		and tip_world.distance_to(exp_west) < 0.20,
		"Wayfinding [15c]: Bridge_SongBac_Crossroads là DrawBridge (use_camera_focus=false), bản lề Bờ Đông %s hướng -Z tới Bờ Tây %s" % [
			str(br_cross.global_position) if br_cross else "null", str(tip_world)
		]
	)
	_assert(
		br_cross != null and bool(br_cross.get("is_raised")) == true and bool(br_cross.get("is_down")) == false
		and north_sw != null and absf(north_sw.global_position.x - 6.8) < 0.2 and absf(north_sw.global_position.z + 7.2) < 0.2,
		"Wayfinding [15c]: DrawBridge khởi đầu dựng đứng (is_raised=true, is_down=false) & NorthRiverShortcutSwitch tại (6.8, -7.2)"
	)
	if player != null and north_sw != null and br_cross != null:
		var saved_lt := float(br_cross.get("lower_time"))
		br_cross.set("lower_time", 0.25)
		player.global_position = north_sw.global_position + Vector3(0.0, 0.2, 0.0)
		for _f in range(6):
			await physics_frame
		var cam_focus_active := false
		var cf_node := scene.get_tree().root.get_node_or_null("CameraFocus")
		if cf_node != null and "active" in cf_node:
			cam_focus_active = bool(cf_node.get("active"))
		_assert(
			bool(north_sw.get("is_on")) == true and not cam_focus_active,
			"Wayfinding [15c]: Giẫm NorthRiverShortcutSwitch bật công tắc mà KHÔNG kích hoạt CameraFocus"
		)
		await create_timer(0.45).timeout
		for _f in range(4):
			await physics_frame
		_assert(
			bool(br_cross.get("is_down")) == true and bool(br_cross.get("is_raised")) == false,
			"Wayfinding [15c]: DrawBridge Bridge_SongBac_Crossroads hạ phẳng hoàn toàn (is_down=true, is_raised=false)"
		)
		player.global_position = saved_ppos
		for _f in range(6):
			await physics_frame
		_assert(
			bool(north_sw.get("is_on")) == false
			and bool(br_cross.get("is_down")) == true and bool(br_cross.get("is_raised")) == false,
			"Wayfinding [15c]: Rời NorthRiverShortcutSwitch -> DrawBridge giữ hạ vĩnh viễn (is_down=true, is_raised=false)"
		)
		br_cross.set("lower_time", saved_lt)

	# d) MainArches (3), Signposts (5), MainRouteBanners (>=14), OasisForkSoftening (>=4.5m tại (-17, 42)), Buildings/sandstone_arch == null
	var arches_grp := wf.get_node_or_null("MainArches")
	var arch_count := 0
	if arches_grp != null:
		for ch in arches_grp.get_children():
			if String(ch.name).begins_with("Arch_"):
				arch_count += 1
	var signs_grp := wf.get_node_or_null("Signposts")
	var banners_grp := wf.get_node_or_null("MainRouteBanners")
	var fork_grp := wf.get_node_or_null("OasisForkSoftening")
	_assert(arch_count == 3, "Wayfinding [15d]: MainArches có đủ 3 cổng vòm (thực tế=%d)" % arch_count)
	_assert(signs_grp != null and signs_grp.get_child_count() == 5,
		"Wayfinding [15d]: Signposts có đủ 5 biển chỉ hướng (thực tế=%d)" % (signs_grp.get_child_count() if signs_grp != null else -1))
	_assert(banners_grp != null and banners_grp.get_child_count() >= 14,
		"Wayfinding [15d]: MainRouteBanners có >= 14 cờ dẫn đường (thực tế=%d)" % (banners_grp.get_child_count() if banners_grp != null else -1))
	_assert(scene.get_node_or_null("Buildings/sandstone_arch") == null,
		"Wayfinding [15d]: Buildings/sandstone_arch == null")

	var fork_origin := Vector3(-17.0, 3.6, 42.0)
	var excl_fork := _collect_non_barrier_rids(scene)
	var q_fn := PhysicsRayQueryParameters3D.create(fork_origin, fork_origin + Vector3(0.0, 0.0, -5.0))
	q_fn.exclude = excl_fork
	var q_fs := PhysicsRayQueryParameters3D.create(fork_origin, fork_origin + Vector3(0.0, 0.0, 5.0))
	q_fs.exclude = excl_fork
	var res_fn := space.intersect_ray(q_fn)
	var res_fs := space.intersect_ray(q_fs)
	var north_clear := 5.0 if res_fn.is_empty() else fork_origin.distance_to(res_fn["position"])
	var south_clear := 5.0 if res_fs.is_empty() else fork_origin.distance_to(res_fs["position"])
	var total_fork_width := north_clear + south_clear
	_assert(fork_grp != null and total_fork_width >= 4.5,
		"Wayfinding [15d]: OasisForkSoftening giữ hành lang thông thoáng >= 4.5m tại (-17, 42) (N=%.2fm + S=%.2fm = %.2fm)" % [north_clear, south_clear, total_fork_width])

	# e) Concept C SanctuaryTerrace trên ThapCanhCo (dưới Gameplay/Wayfinding, trống tâm sân, mép Nam <= 2.0m)
	var terrace := wf.get_node_or_null("SanctuaryTerrace") as Node3D
	_assert(
		terrace != null
		and scene.get_node_or_null("Buildings/SanctuaryTerrace") == null
		and scene.get_node_or_null("Buildings/sandstone_arch") == null,
		"Wayfinding [15e]: Tồn tại Gameplay/Wayfinding/SanctuaryTerrace (KHÔNG nằm dưới Buildings/)"
	)
	if terrace != null:
		var req_terrace_props := [
			"TerraceTorch_NW", "TerraceTorch_NE", "TerraceTorch_SW", "TerraceTorch_SE",
			"AnubisStatue_NW", "AnubisStatue_NE",
			"HieroglyphStele_N", "HieroglyphStele_W", "HieroglyphStele_E",
			"RuinPillar_NW", "RuinPillar_NE", "RuinPillar_W", "RuinPillar_E",
			"RuinRelief_SW", "RuinRelief_SE", "RuinRelief_W", "RuinRelief_E",
		]
		var missing_tprops: Array[String] = []
		for tp in req_terrace_props:
			if terrace.get_node_or_null(tp) == null:
				missing_tprops.append(tp)
		_assert(missing_tprops.is_empty(),
			"Wayfinding [15e]: SanctuaryTerrace có đủ 17 đạo cụ Concept C (thiếu=%s)" % str(missing_tprops))

		var center_props: Array[String] = []
		var tall_south_props: Array[String] = []
		var dropped_props: Array[String] = []
		for ch in terrace.get_children():
			if not (ch is Node3D):
				continue
			var c3 := ch as Node3D
			var gp := c3.global_position
			if absf(gp.y - 9.0) > 0.25:
				dropped_props.append("%s(y=%.2f)" % [c3.name, gp.y])
			if gp.x >= -28.5 and gp.x <= -16.5 and gp.z >= -2.0 and gp.z <= 7.5:
				center_props.append("%s@(%.1f,%.1f)" % [c3.name, gp.x, gp.z])
			if gp.z >= 7.5:
				var max_h := 0.0
				for mi_n in c3.find_children("*", "MeshInstance3D", true, false):
					var mi := mi_n as MeshInstance3D
					if mi == null or mi.mesh == null or String(mi.name) == "Flame":
						continue
					var aabb := mi.mesh.get_aabb()
					var top_y := (mi.global_transform * Vector3(0.0, aabb.position.y + aabb.size.y, 0.0)).y
					max_h = maxf(max_h, top_y - gp.y)
				if max_h > 2.02:
					tall_south_props.append("%s(h=%.2fm)" % [c3.name, max_h])

		_assert(
			dropped_props.is_empty(),
			"Wayfinding [15e]: Toàn bộ 17 đạo cụ SanctuaryTerrace nằm gọn trên mặt thềm h=4 y=9.0m (rơi vách=%s)" % str(dropped_props)
		)

		var cq := PhysicsShapeQueryParameters3D.new()
		var cbox := BoxShape3D.new()
		cbox.size = Vector3(12.0, 2.0, 9.5) # x in [-28.5..-16.5], z in [-2.0..+7.5]
		cq.shape = cbox
		cq.transform = Transform3D(Basis.IDENTITY, Vector3(-22.5, 10.35, 2.75))
		cq.exclude = _collect_non_barrier_rids(scene)
		var c_hits := space.intersect_shape(cq, 8)
		var blocker_names: Array[String] = []
		for hit in c_hits:
			var col_obj = hit.get("collider")
			blocker_names.append(col_obj.name if col_obj != null else "unknown")

		_assert(
			center_props.is_empty() and blocker_names.is_empty(),
			"Wayfinding [15e]: Tâm sân SanctuaryTerrace x in [-28.5..-16.5], z in [-2.0..+7.5] trống 100%% (props=%s, colliders=%s)" % [str(center_props), str(blocker_names)]
		)
		_assert(
			tall_south_props.is_empty(),
			"Wayfinding [15e]: Toàn bộ đạo cụ mép Nam SanctuaryTerrace (z >= 7.5) cao <= 2.0m (vi phạm=%s)" % str(tall_south_props)
		)

	# f) ForecourtTorch_EN & BasinExitTorchTrail/ExitTorch_0..5 đã bật sáng sau khi giải Aqueduct (không dùng CameraFocus)
	var forecourt_en := scene.get_node_or_null("Gameplay/Quizzes/PyramidForecourtDecor/ForecourtTorch_EN")
	_assert(forecourt_en != null and bool(forecourt_en.get("is_lit")) == true,
		"Wayfinding [15f]: ForecourtTorch_EN vẫn giữ is_lit == true")
	var exit_trail := wf.get_node_or_null("BasinExitTorchTrail")
	var post_exit_lit := exit_trail != null
	if exit_trail != null:
		for ti in range(6):
			var et := exit_trail.get_node_or_null("ExitTorch_%d" % ti)
			var fl := et.get_node_or_null("Flame") as Node3D if et != null else null
			if et == null or bool(et.get("is_lit")) != true or fl == null or not fl.visible:
				post_exit_lit = false
				break
	_assert(post_exit_lit,
		"Wayfinding [15f]: Sau khi AqueductCaveWaterWheel quay, cả 6 ExitTorch_0..5 đều sáng (is_lit=true, Flame.visible=true, không CameraFocus)")

	# g) Cầu thang Đông mới từ Bridge_SongBac_Upper lên ThacNuocDen_Terrace, bỏ lối/cầu thang Đỉnh Vọng Cảnh, và dời ThacNuocDenPuzzle lên y=11.0m
	var has_new_east_stair := false
	for st in layout_cls.STAIRS:
		if absf(float(st[0]) - (-11.5)) < 0.05 and absf(float(st[1]) - (-52.5)) < 0.05 and String(st[4]) == "E" and int(st[5]) == 3 and int(st[6]) == 5:
			has_new_east_stair = true
			break
	var removed_north_paths := true
	for pdef in layout_cls.PATHS:
		if String(pdef[0]) in ["P_OverlookAscent", "P_OverlookNorth_L1", "P_OverlookNorth_L2", "P_OverlookNorth_L3", "P_OverlookNorth_L4", "P_OverlookNorth_Top"]:
			removed_north_paths = false
	var falls_grp := scene.get_node_or_null("Gameplay/MainPuzzles/Cluster4_NorthDamAndFalls/ThacNuocDenPuzzle")
	var falls_vault := falls_grp.get_node_or_null("FallsVault_Vault") as Node3D if falls_grp != null else null
	var f_stake_n := falls_grp.get_node_or_null("FallsHammerStake_1") as Node3D if falls_grp != null else null
	var f_rock_n := falls_grp.get_node_or_null("FallsCrackedRock_1") as Node3D if falls_grp != null else null
	_assert(
		has_new_east_stair and removed_north_paths,
		"Wayfinding [15g]: Đã thêm cầu thang Đông h=3->5 tại (-11.5..-1.5, -52.5..-47.5) & xóa lối/cầu thang Đỉnh Vọng Cảnh"
	)
	_assert(
		falls_vault != null and absf(falls_vault.global_position.y - 11.0) < 0.15 and falls_vault.global_position.z <= -54.0
		and f_stake_n != null and f_stake_n.global_position.z <= -56.0
		and f_rock_n != null and f_rock_n.global_position.z <= -54.0,
		"Wayfinding [15g]: ThacNuocDenPuzzle dời gọn về phía Bắc trên thềm y=11.0m, không chắn cầu thang mới"
	)
