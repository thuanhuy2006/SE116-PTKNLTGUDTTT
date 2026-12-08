extends SceneTree

## Kiểm tra tích hợp:
## 1) Tường vô hình chuyển cảnh trong cửa hầm Tây Kim Tự Tháp 3x của desert_region_v3.tscn
## 2) Phòng Boss 50m x 40m (kéo dài +25% hướng Đông), cột quanh tường, chỉ giữ decor ngôi mộ, 2 cửa & tường vô hình Ngôi Mộ
## 3) CameraOcclusionController không ẩn oan vật thể khi đứng sát tường/ngôi mộ
## 4) Toàn bộ vòng đời Boss 2 Giai đoạn / 4 Pha (Pharaoh Khafra):
##    - Bình hồi máu 5 HP sinh định kỳ (khởi đầu 0 bình trên sân)
##    - Giai đoạn 1 (100 HP): 50% máu bật Khiên + 3 Trụ Hồi Máu -> dùng Quạt thổi tan phá khiên + stun + Pha 1B
##    - Giai đoạn 1 -> 2 (130 HP): Hồi sinh Thành Thần Mặt Trời Bất Tử, đổi mesh & ánh sáng & HUD 2 ngọc
##    - Giai đoạn 2 (130 HP): 50% máu bật Khiên + Cầu Cát Mặt Trời -> dùng Quạt phản 3 cầu phá khiên + Pha 2B -> Hạ gục mở kho báu & cửa ra

const DESERT_SCENE := "res://levels/desert/desert.tscn"
const BOSS_ROOM_SCENE := "res://levels/desert/pyramid_boss_room.tscn"

var _passed: int = 0
var _failed: int = 0


func _initialize() -> void:
	call_deferred("_run_tests")


func _assert(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
		print("  ✓ %s" % msg)
	else:
		_failed += 1
		printerr("  ✗ FAIL: %s" % msg)


func _run_tests() -> void:
	print("==================================================================")
	print("  TEST PHARAOH KHAFRA 2-STAGE BOSS & PHARAOH TOMB BOSS ROOM")
	print("==================================================================")

	await _test_desert_doorway_transition_wall()
	await _test_boss_room_layout_occlusion_and_combat()

	print("==================================================================")
	print("  KẾT QUẢ: %d Passed, %d Failed" % [_passed, _failed])
	print("==================================================================")
	quit(1 if _failed > 0 else 0)


func _test_desert_doorway_transition_wall() -> void:
	print("\n[1/4] Kiểm tra cửa hầm Kim Tự Tháp 3x & tường vô hình NextMapPortalGoal...")
	var packed := ResourceLoader.load(DESERT_SCENE) as PackedScene
	_assert(packed != null, "Load được %s" % DESERT_SCENE)
	if packed == null:
		return

	var scene := packed.instantiate() as Node3D
	root.add_child(scene)
	for _i in range(4):
		await physics_frame

	_assert(scene.get_node_or_null("Gameplay/Arenas/Arena06_PyramidSummitBoss") == null,
		"Đã bỏ sạch Arena06_PyramidSummitBoss trên Kim Tự Tháp")
	_assert(scene.get_node_or_null("Gameplay/MainPuzzles/Cluster5_RuinsAndZipline/AncientZipline") == null,
		"Đã bỏ sạch AncientZipline")

	var portal := scene.get_node_or_null("Gameplay/Arenas/NextMapPortalGoal") as Area3D
	var player := scene.get_node_or_null("Player") as Node3D
	_assert(portal != null and player != null, "Tìm thấy NextMapPortalGoal & Player trong desert_region_v3")
	if portal != null and player != null:
		_assert(portal.find_children("*", "MeshInstance3D", true, false).is_empty(),
			"NextMapPortalGoal là tường vô hình (không còn khối portal MeshInstance3D)")
		_assert(portal.global_position.distance_to(Vector3(115.0, 7.0, -4.0)) < 0.25,
			"NextMapPortalGoal đặt ngay sau cửa hầm (115, 7, -4 — rút ~80%% quãng đường), thực tế %s" % str(portal.global_position))
		_assert(not portal.is_in_group("level_goal"),
			"NextMapPortalGoal không thuộc group level_goal (không kích hoạt level_completed / menu chọn màn)")
		_assert(String(portal.get("target_scene_path")) == BOSS_ROOM_SCENE,
			"Tường vô hình trỏ đúng sang %s" % BOSS_ROOM_SCENE)
		portal.set("auto_change_scene", false)
		var state := {"reached": false, "level_completed": false}
		portal.connect("reached", func() -> void: state["reached"] = true)
		if scene.has_signal("level_completed"):
			scene.connect("level_completed", func() -> void: state["level_completed"] = true)

		player.global_position = portal.global_position + Vector3(0.0, 0.2, 0.0)
		for _f in range(6):
			await physics_frame
		_assert(state["reached"] == true and state["level_completed"] == false,
			"Khi Player bước qua cửa hầm chạm tường vô hình -> phát signal reached và KHÔNG kích hoạt level_completed!")

	root.remove_child(scene)
	scene.queue_free()
	for _i in range(3):
		await process_frame


func _ray_hits_doorway(room: Node3D) -> Object:
	var space := room.get_world_3d().direct_space_state
	if space == null:
		return null
	var q := PhysicsRayQueryParameters3D.create(Vector3(-17.0, 1.5, 0.0), Vector3(-21.6, 1.5, 0.0))
	var excl: Array[RID] = []
	var player := room.get_node_or_null("Player") as CollisionObject3D
	if player != null:
		excl.append(player.get_rid())
	q.exclude = excl
	var hit := space.intersect_ray(q)
	return hit.get("collider", null) if not hit.is_empty() else null


func _ray_hits_tomb_seal(room: Node3D) -> Object:
	var space := room.get_world_3d().direct_space_state
	if space == null:
		return null
	var q := PhysicsRayQueryParameters3D.create(Vector3(16.0, 1.5, 0.0), Vector3(21.5, 1.5, 0.0))
	var excl: Array[RID] = []
	for np in ["Player", "Gameplay/PharaohKhafraBoss"]:
		var col := room.get_node_or_null(np) as CollisionObject3D
		if col != null:
			excl.append(col.get_rid())
	q.exclude = excl
	var hit := space.intersect_ray(q)
	return hit.get("collider", null) if not hit.is_empty() else null


func _ray_hits_north_doorway(room: Node3D) -> Object:
	var space := room.get_world_3d().direct_space_state
	if space == null:
		return null
	var q := PhysicsRayQueryParameters3D.create(Vector3(5.0, 1.5, -18.0), Vector3(5.0, 1.5, -23.0))
	var excl: Array[RID] = []
	var player := room.get_node_or_null("Player") as CollisionObject3D
	if player != null:
		excl.append(player.get_rid())
	q.exclude = excl
	var hit := space.intersect_ray(q)
	return hit.get("collider", null) if not hit.is_empty() else null


func _test_boss_room_layout_occlusion_and_combat() -> void:
	print("\n[2/4] Kiểm tra Phòng Boss 50m x 40m (+25%), cột quanh tường, decor ngôi mộ & khởi đầu 0 bình máu...")
	_assert(ResourceLoader.exists(BOSS_ROOM_SCENE), "Tồn tại %s" % BOSS_ROOM_SCENE)
	var packed := ResourceLoader.load(BOSS_ROOM_SCENE) as PackedScene
	_assert(packed != null, "Load được PackedScene phòng Boss")
	if packed == null:
		return

	var room := packed.instantiate() as Node3D
	root.add_child(room)
	for _i in range(6):
		await physics_frame

	var floor_col := room.get_node_or_null("Architecture/ArenaFloor/CollisionShape3D") as CollisionShape3D
	var wall_north_upper := room.get_node_or_null("Architecture/WallNorthUpper/CollisionShape3D") as CollisionShape3D
	var wall_east_upper := room.get_node_or_null("Architecture/WallEastUpper/CollisionShape3D") as CollisionShape3D
	var wall_west_upper := room.get_node_or_null("Architecture/WallWestNorthUpper/CollisionShape3D") as CollisionShape3D
	var entrance_arch := room.get_node_or_null("Architecture/EntranceArch") as Node3D
	var door_left := room.get_node_or_null("Architecture/EntranceDoubleDoors/EntranceDoorLeft") as StaticBody3D
	var door_right := room.get_node_or_null("Architecture/EntranceDoubleDoors/EntranceDoorRight") as StaticBody3D
	var tomb_seal := room.get_node_or_null("Architecture/TombSealWall") as StaticBody3D
	var tomb := room.get_node_or_null("BossSarcophagus") as Node3D
	var lid := room.get_node_or_null("BossSarcophagus/SarcophagusLid") as Node3D
	var trigger := room.get_node_or_null("TombTriggerZone") as Area3D
	var boss := room.get_node_or_null("Gameplay/PharaohKhafraBoss") as ForestEnemy
	var chest := room.get_node_or_null("Gameplay/BossVictoryChest") as Node3D
	var ret_portal := room.get_node_or_null("Gameplay/ReturnPortal") as Area3D
	var player := room.get_node_or_null("Player") as Node3D
	var ctrl := room.get_node_or_null("PyramidBossRoomController") as Node3D
	var game_hud := room.get_node_or_null("HUD/GameHud") as Control
	var boss_bar := game_hud.get_node_or_null("BossBar") as Control if game_hud != null else null
	var boss_gauge := boss_bar.get_node_or_null("%Gauge") as Control if boss_bar != null else null
	var boss_fill := boss_gauge.get_node_or_null("Fill") as ColorRect if boss_gauge != null else null
	var boss_title := boss_bar.get_node_or_null("%Title") as Label if boss_bar != null else null
	var stage_pips := boss_bar.get_node_or_null("%StagePips") as HBoxContainer if boss_bar != null else null
	var hud_hint := game_hud.get_node_or_null("%Hint") as Label if game_hud != null else null
	var hud_counter := game_hud.get_node_or_null("%Counter") as Label if game_hud != null else null

	var floor_size := (floor_col.shape as BoxShape3D).size if floor_col != null and floor_col.shape is BoxShape3D else Vector3.ZERO
	_assert(absf(floor_size.x - 50.0) < 0.1 and absf(floor_size.z - 40.0) < 0.1,
		"Sân đấu 50m × 40m (thực tế %s)" % str(floor_size))

	var south_walls_ok := true
	for si in range(5):
		var ws_col := room.get_node_or_null("Architecture/WallSouth_%d/CollisionShape3D" % si) as CollisionShape3D
		var ws_box := ws_col.shape as BoxShape3D if ws_col != null and ws_col.shape is BoxShape3D else null
		if ws_box == null or ws_box.size.y < 2.2 or ws_box.size.y > 2.5 or ws_box.size.z > 1.5 or absf(ws_box.size.x - 10.0) > 0.1:
			south_walls_ok = false
			break
	_assert(south_walls_ok, "Phía Nam là tường thật WallSouth_0..4")

	var wall_cols := room.get_node_or_null("Architecture/WallColumns") as Node3D
	var expected_cols := [
		"WallCol_North_0", "WallCol_North_1", "WallCol_North_2", "WallCol_North_3", "WallCol_North_4", "WallCol_North_5",
		"WallCol_West_N", "WallCol_West_S",
		"WallCol_East_N", "WallCol_East_S", "WallCol_EastTomb_N", "WallCol_EastTomb_S",
		"WallPier_South_0", "WallPier_South_1", "WallPier_South_2", "WallPier_South_3", "WallPier_South_4", "WallPier_South_5",
	]
	var wall_cols_ok := wall_cols != null
	if wall_cols_ok:
		for col_name in expected_cols:
			if wall_cols.get_node_or_null(col_name) == null:
				wall_cols_ok = false
				break
	_assert(wall_cols_ok, "Có đủ hệ cột kiến trúc quanh 4 cạnh tường (%d cột/trụ)" % expected_cols.size())

	var cov_nw := room.get_node_or_null("Architecture/CoverPillars/CoverPillar_NW") as StaticBody3D
	var cov_sw := room.get_node_or_null("Architecture/CoverPillars/CoverPillar_SW") as StaticBody3D
	var cov_ne := room.get_node_or_null("Architecture/CoverPillars/CoverPillar_NE") as StaticBody3D
	var cov_se := room.get_node_or_null("Architecture/CoverPillars/CoverPillar_SE") as StaticBody3D
	var pillars_list := [cov_nw, cov_sw, cov_ne, cov_se]
	var pillars_valid := true
	for cp_node in pillars_list:
		if cp_node == null or not cp_node.is_in_group(&"solar_cover_pillar") or not is_equal_approx(cp_node.rotation.y, 0.0):
			pillars_valid = false
			break
		var cp_vis := cp_node.get_node_or_null("Visual") as MeshInstance3D
		var cp_neon := cp_node.find_child("TurquoiseGlyphX", true, false) != null or cp_node.find_child("TurquoiseGlyphZ", true, false) != null
		if cp_vis == null or cp_vis.mesh == null or cp_neon:
			pillars_valid = false
			break
	_assert(
		pillars_valid
		and cov_nw.global_position.x < -8.0 and cov_nw.global_position.z < -8.0
		and cov_sw.global_position.x < -8.0 and cov_sw.global_position.z > 8.0
		and cov_ne.global_position.distance_to(Vector3(13.5, 0.0, -10.5)) < 0.25
		and cov_se.global_position.distance_to(Vector3(13.5, 0.0, 10.5)) < 0.25,
		"Có đủ 4 Cột Đền Cổ Đại tự nhiên Blender ở 4 góc NW / SW / NE / SE được xếp vuông góc (rot.y=0)"
	)

	var chasm_floor := room.get_node_or_null("Architecture/SunkenChasm/ChasmFloor") as MeshInstance3D
	var chasm_floor_top := chasm_floor.global_position.y + (chasm_floor.mesh as BoxMesh).size.y * 0.5 if chasm_floor != null and chasm_floor.mesh is BoxMesh else 0.0
	_assert(chasm_floor != null and chasm_floor_top <= -7.5,
		"Ngoài tường Nam có SunkenChasm chìm sâu (%.2fm <= -7.5m)" % chasm_floor_top)

	var north_top := wall_north_upper.global_position.y + (wall_north_upper.shape as BoxShape3D).size.y * 0.5 if wall_north_upper else 0.0
	var east_top := wall_east_upper.global_position.y + (wall_east_upper.shape as BoxShape3D).size.y * 0.5 if wall_east_upper else 0.0
	var west_top := wall_west_upper.global_position.y + (wall_west_upper.shape as BoxShape3D).size.y * 0.5 if wall_west_upper else 0.0
	_assert(north_top >= 22.0 and east_top >= 22.0 and west_top >= 22.0,
		"Tường Bắc/Đông/Tây nâng cao >= 22m")

	var tomb_decor_ok := true
	for k_name in [
		"Decor/Statue_TombN", "Decor/Statue_TombS",
		"Decor/Torch_TombN", "Decor/Torch_TombS",
		"Decor/Brazier_TombN", "Decor/Brazier_TombS",
	]:
		if room.get_node_or_null(k_name) == null:
			tomb_decor_ok = false
			break
	_assert(tomb_decor_ok, "Vẫn giữ tượng, đuốc & chậu lửa quanh khu vực Ngôi Mộ")

	_assert(player != null and player.global_position.x <= -13.0, "Player xuất hiện gần cửa Tây")
	_assert(entrance_arch != null and entrance_arch.global_position.x <= -18.0, "EntranceArch đặt ở vách Tây")
	_assert(tomb != null and tomb.global_position.x >= 24.0 and lid != null, "BossSarcophagus đặt ở phía Đông")

	var initial_heals := get_nodes_in_group("pickup")
	_assert(initial_heals.is_empty(), "Khởi đầu không đặt sẵn bình hồi máu trên sân (số bình=%d)" % initial_heals.size())

	_assert(boss != null and boss.visible == false and boss.active == false,
		"Khởi đầu PharaohKhafraBoss đang ngủ/ẩn trong quan tài")
	var s1_mesh := boss.find_child("Stage1_Bandages", true, false) as MeshInstance3D if boss != null else null
	var s2_mesh := boss.find_child("Stage2_SunAscended", true, false) as MeshInstance3D if boss != null else null
	_assert(s1_mesh != null and s2_mesh != null and s1_mesh.visible == true and s2_mesh.visible == false,
		"Model pharaoh_khafra.glb có đủ mesh Stage 1 & Stage 2 (mặc định Stage 1 hiện, Stage 2 ẩn)")

	_assert(door_left != null and door_right != null and bool(ctrl.get("doors_closed")) == false,
		"Khởi đầu 2 cánh cửa EntranceDoorLeft & EntranceDoorRight đang MỞ")
	_assert(_ray_hits_doorway(room) == null, "Lối đi qua cửa hầm Tây thông thoáng trước trận Boss")

	var north_floor := room.get_node_or_null("Architecture/NorthVaultFloor") as Node3D
	var north_door_left := room.get_node_or_null("Architecture/NorthVaultDoubleDoors/NorthDoorLeft") as StaticBody3D
	var north_door_right := room.get_node_or_null("Architecture/NorthVaultDoubleDoors/NorthDoorRight") as StaticBody3D
	var north_chest := room.get_node_or_null("Gameplay/NorthVaultChest") as StaticBody3D
	var north_hit := _ray_hits_north_doorway(room)
	_assert(
		north_floor != null and north_door_left != null and north_door_right != null and north_chest != null
		and bool(ctrl.get("north_vault_open")) == false
		and (north_hit == north_door_left or north_hit == north_door_right)
		and bool(north_chest.get("is_unlocked")) == false,
		"Phòng Kho Báu Phía Bắc & Rương Lớn tồn tại, bị khóa kín trước khi hạ Boss"
	)
	_assert(
		tomb_seal != null
		and tomb_seal.find_children("*", "MeshInstance3D", true, false).is_empty()
		and tomb_seal.visible == false
		and bool(ctrl.get("tomb_seal_active")) == false
		and _ray_hits_tomb_seal(room) == null,
		"Khởi đầu TombSealWall vô hình hoàn toàn & tắt va chạm"
	)
	_assert(chest != null and chest.visible == false, "Khởi đầu BossVictoryChest đang ẩn")
	_assert(ret_portal != null and ret_portal.find_children("*", "MeshInstance3D", true, false).is_empty() and ret_portal.monitoring == true,
		"ReturnPortal vô hình & mở sẵn trước khi đánh Boss")
	_assert(game_hud != null and boss_bar != null and not boss_bar.visible and ctrl.get_node_or_null("BossHealthHUD") == null,
		"Khởi đầu dùng duy nhất GameHud (BossBar ẩn, không có BossHealthHUD)")
	_assert(player != null and bool(player.get("show_passive_hud")) == false and player.find_child("PassiveStackHUD", true, false) == null,
		"Player tắt show_passive_hud (không sinh PassiveStackHUD trùng lặp)")

	if ctrl == null or player == null or boss == null or lid == null or ret_portal == null:
		root.remove_child(room)
		room.queue_free()
		return

	# Chạm ReturnPortal trước trận boss
	ret_portal.set("auto_change_scene", false)
	var ret_state := {"reached": false}
	ret_portal.connect("reached", func() -> void: ret_state["reached"] = true)
	player.global_position = ret_portal.global_position + Vector3(0.0, 0.2, 0.0)
	for _f in range(6):
		await physics_frame
	_assert(ret_state["reached"] == true, "Chạm ReturnPortal trước trận Boss -> phát signal reached!")
	ret_portal.set("_done", false)
	ret_portal.set("_fade_started", false)
	player.global_position = Vector3(-14.5, 0.25, 0.0)
	for _f in range(4):
		await physics_frame

	print("\n[3/4] Kiểm tra CameraOcclusionController & Kích hoạt Pharaoh Khafra...")
	var occ := player.get_node_or_null("CameraOcclusionController")
	_assert(occ != null, "Tìm thấy Player/CameraOcclusionController")
	if occ != null and trigger != null:
		trigger.monitoring = false
		for test_pt in [
			["sát tường Đông", Vector3(29.3, 0.0, 15.0)],
			["sát tường Bắc", Vector3(5.0, 0.0, -19.3)],
			["sát cạnh Ngôi Mộ", Vector3(24.8, 0.55, -2.1)],
			["phần sân Nam chưa bị tường che", Vector3(5.0, 0.0, 14.0)],
		]:
			player.global_position = test_pt[1]
			await create_timer(0.30).timeout
			_assert(int(occ.call("get_active_occluder_count")) == 0,
				"Đứng %s -> không ẩn oan vật thể" % test_pt[0])

		player.global_position = Vector3(29.3, 0.0, 2.0)
		await create_timer(0.40).timeout
		var east_wall_m := room.get_node_or_null("Architecture/WallEast/Mesh") as MeshInstance3D
		var east_tomb_col_m := room.get_node_or_null("Architecture/WallColumns/WallCol_EastTomb_S/Shaft") as MeshInstance3D
		_assert(
			east_wall_m != null and float(occ.call("get_mesh_fade", east_wall_m)) == 0.0
			and east_tomb_col_m != null and float(occ.call("get_mesh_fade", east_tomb_col_m)) > 0.5,
			"Đứng sau WallCol_EastTomb_S -> chỉ làm mờ cột che, WallEast giữ đục 100%%"
		)

		player.global_position = Vector3(5.0, 0.0, 19.3)
		await create_timer(0.40).timeout
		var ws0_m := room.get_node_or_null("Architecture/WallSouth_0/Mesh") as MeshInstance3D
		var ws2_m := room.get_node_or_null("Architecture/WallSouth_2/Mesh") as MeshInstance3D
		var ws4_m := room.get_node_or_null("Architecture/WallSouth_4/Mesh") as MeshInstance3D
		_assert(
			ws2_m != null and float(occ.call("get_mesh_fade", ws2_m)) > 0.5
			and ws0_m != null and float(occ.call("get_mesh_fade", ws0_m)) == 0.0
			and ws4_m != null and float(occ.call("get_mesh_fade", ws4_m)) == 0.0,
			"Đứng sát sau WallSouth_2 -> chỉ làm mờ WallSouth_2"
		)

		player.global_position = Vector3(-14.5, 0.25, 0.0)
		await create_timer(0.35).timeout
		trigger.monitoring = true
		for _f in range(3):
			await physics_frame

	var lid_start_pos := lid.position
	ctrl.set("cinematic_time_scale", 0.05)
	if "camera_focus_enabled" in player:
		player.set("camera_focus_enabled", false)

	var sig_state := {"awakening": false, "started": false, "defeated": false, "boss_spawn_pos": Vector3.INF}
	ctrl.connect("awakening_started", func() -> void: sig_state["awakening"] = true)
	ctrl.connect("boss_fight_started", func() -> void:
		sig_state["started"] = true
		sig_state["boss_spawn_pos"] = boss.global_position
	)
	ctrl.connect("boss_defeated", func() -> void: sig_state["defeated"] = true)

	player.global_position = Vector3(4.0, 0.25, 0.0)
	for _i in range(45):
		await physics_frame
		if sig_state["started"]:
			break
	await create_timer(0.30).timeout

	_assert(sig_state["awakening"] == true and sig_state["started"] == true and bool(ctrl.get("fight_active")) == true,
		"Khi Player đi tới trung tâm vòng tròn (4.0, 0, 0) -> mở mộ thành công (awakening_started & boss_fight_started)")
	_assert(lid.position.distance_to(lid_start_pos) > 1.5, "Nắp quan tài SarcophagusLid đã bật mở")
	_assert(bool(ctrl.get("doors_closed")) == true and (_ray_hits_doorway(room) == door_left or _ray_hits_doorway(room) == door_right),
		"2 cánh cửa đóng sập & khóa ReturnPortal")
	_assert(ret_portal.monitoring == false, "ReturnPortal tắt monitoring trong trận")
	var spawn_pos_v: Vector3 = sig_state["boss_spawn_pos"]
	_assert(
		boss.visible == true and boss.active == true
		and spawn_pos_v.distance_to(Vector3(17.8, 0.0, 0.0)) < 0.8
		and absf(boss.hp - 1000.0) < 0.1 and int(boss.get("boss_stage")) == 1 and int(boss.get("boss_phase")) == 1
		and is_equal_approx(float(boss.get("model_scale")), 1.3)
		and is_equal_approx(float(boss.get("combat_tempo_scale")), 0.6),
		"Pharaoh Khafra xuất hiện tại (17.8, 0, 0) ở Giai đoạn 1 (HP=%.0f, scale=%.1f, tempo=%.1f)" % [boss.hp, float(boss.get("model_scale")), float(boss.get("combat_tempo_scale"))]
	)
	_assert(bool(ctrl.get("tomb_seal_active")) == true and _ray_hits_tomb_seal(room) == tomb_seal,
		"TombSealWall chặn kín lối Ngôi Mộ (vô hình hoàn toàn)")
	_assert(player.global_position.x <= 15.5, "Player được đẩy an toàn khỏi khu vực Ngôi Mộ")

	# Kiểm tra TombSealWall thu gọn chỉ bọc khu mộ (SealFlankNorth/South kín, góc NE/SE vẫn thông thoáng)
	var seal_space := room.get_world_3d().direct_space_state
	var seal_excl: Array[RID] = []
	for np_s in ["Player", "Gameplay/PharaohKhafraBoss"]:
		var col_s := room.get_node_or_null(np_s) as CollisionObject3D
		if col_s != null:
			seal_excl.append(col_s.get_rid())
	var q_flank_n := PhysicsRayQueryParameters3D.create(Vector3(24.0, 1.5, -11.5), Vector3(24.0, 1.5, -6.5))
	q_flank_n.exclude = seal_excl
	var hit_flank_n := seal_space.intersect_ray(q_flank_n)
	var q_flank_s := PhysicsRayQueryParameters3D.create(Vector3(24.0, 1.5, 11.5), Vector3(24.0, 1.5, 6.5))
	q_flank_s.exclude = seal_excl
	var hit_flank_s := seal_space.intersect_ray(q_flank_s)
	var q_ne_open := PhysicsRayQueryParameters3D.create(Vector3(16.0, 1.5, -13.5), Vector3(27.0, 1.5, -13.5))
	q_ne_open.exclude = seal_excl
	var hit_ne_open := seal_space.intersect_ray(q_ne_open)
	var q_se_open := PhysicsRayQueryParameters3D.create(Vector3(16.0, 1.5, 13.5), Vector3(27.0, 1.5, 13.5))
	q_se_open.exclude = seal_excl
	var hit_se_open := seal_space.intersect_ray(q_se_open)
	_assert(
		tomb_seal.get_node_or_null("SealFlankNorth") != null and tomb_seal.get_node_or_null("SealFlankSouth") != null
		and hit_flank_n.get("collider", null) == tomb_seal and hit_flank_s.get("collider", null) == tomb_seal
		and hit_ne_open.is_empty() and hit_se_open.is_empty(),
		"TombSealWall bọc kín 3 mặt Ngôi Mộ (mặt Tây + Flank Bắc/Nam) và để thông thoáng hoàn toàn 2 góc NE / SE"
	)

	_assert(ctrl.get_node_or_null("BossHealthHUD") == null,
		"Đã gỡ bỏ hoàn toàn BossHealthHUD trùng lặp trên Controller")
	_assert(boss_bar != null and boss_bar.visible == true,
		"GameHud BossBar hiển thị khi bắt đầu trận Boss")
	_assert(
		boss_gauge != null
		and absf(float(boss_gauge.get("value")) - 1000.0) < 0.5
		and absf(float(boss_gauge.get("max_value")) - 1000.0) < 0.5,
		"GameHud BossGauge khởi tạo đúng 1000 / 1000 HP (thực tế %s/%s)" % [
			str(boss_gauge.get("value")) if boss_gauge != null else "null",
			str(boss_gauge.get("max_value")) if boss_gauge != null else "null"
		]
	)
	_assert(boss_title != null and boss_title.visible and boss_title.text.contains("PHARAOH KHAFRA"),
		"BossBar hiện tên Pharaoh Khafra ở rãnh trên (title=\"%s\")" % (boss_title.text if boss_title != null else ""))
	var pip_1 := stage_pips.get_child(0) as Panel if stage_pips != null and stage_pips.get_child_count() >= 3 else null
	var pip_2 := stage_pips.get_child(1) as Panel if stage_pips != null and stage_pips.get_child_count() >= 3 else null
	var pip_3 := stage_pips.get_child(2) as Panel if stage_pips != null and stage_pips.get_child_count() >= 3 else null
	var sb_p1 := pip_1.get_theme_stylebox("panel") as StyleBoxFlat if pip_1 != null else null
	var sb_p2 := pip_2.get_theme_stylebox("panel") as StyleBoxFlat if pip_2 != null else null
	var active_pip_col: Color = boss_bar.get("stage_active_color") if boss_bar != null else Color("#F5C542")
	var inactive_pip_col: Color = boss_bar.get("stage_inactive_color") if boss_bar != null else Color("#1A1D22")
	_assert(
		stage_pips != null and stage_pips.visible
		and int(boss_bar.get("stage_count")) == 2 and int(boss_bar.get("current_stage")) == 1
		and pip_1 != null and pip_1.visible and pip_2 != null and pip_2.visible and pip_3 != null and not pip_3.visible
		and sb_p1 != null and sb_p1.bg_color.is_equal_approx(active_pip_col)
		and sb_p2 != null and sb_p2.bg_color.is_equal_approx(inactive_pip_col),
		"StagePips hiển thị đúng 2 dấu giai đoạn (Stage 1 sáng, Stage 2 tắt)"
	)

	print("\n[4/4] Kiểm tra Bình hồi máu 5 HP, Giai đoạn 1 (Quạt 3 Trụ), Giai đoạn 2 (Quạt phản 3 Cầu) & Chiến thắng...")
	# 1) Bình hồi máu 5 HP sinh định kỳ
	ctrl.set("heal_spawn_interval", 0.12)
	await create_timer(0.32).timeout
	var spawned_heals := get_nodes_in_group("pickup")
	_assert(spawned_heals.size() >= 1, "Spawner sinh bình hồi máu định kỳ trong đấu trường (count=%d)" % spawned_heals.size())
	if spawned_heals.size() >= 1:
		var h_orb := spawned_heals[0] as Node3D
		var in_inner_arena := absf(h_orb.global_position.x) <= 13.5 and absf(h_orb.global_position.z) <= 13.5
		_assert(in_inner_arena, "Bình hồi máu sinh ở vùng an toàn trong sân (pos=%s)" % str(h_orb.global_position))
		var p_health := player.get_node_or_null("Health")
		if p_health != null:
			p_health.set("hp", 12)
			player.global_position = Vector3(h_orb.global_position.x, 0.05, h_orb.global_position.z)
			for _f in range(8):
				await physics_frame
			var healed_hp := int(p_health.get("hp"))
			_assert(healed_hp == 17, "Nhặt bình hồi máu -> hồi CHÍNH XÁC +5 HP (12 -> %d)" % healed_hp)
			p_health.set("hp", 20)
	ctrl.set("heal_spawn_interval", 15.0)
	player.global_position = Vector3(-8.0, 0.05, 0.0)

	# 1b) Kiểm tra Sóng Cát (S1_SAND_WAVE): có vòng/cung báo hitbox 1.75m dưới sàn, nhảy qua (y=1.2m) an toàn, đứng mặt đất (y=0.05m) trúng đòn
	var wave_health := player.get_node_or_null("Health")
	var saved_boss_pos := boss.global_position
	boss.set_physics_process(false)
	boss.global_position = Vector3(12.0, 0.0, 0.0)
	boss.set("_lunge_dir", Vector3.LEFT)
	if wave_health != null:
		wave_health.set("hp", 20)
		wave_health.set("_invuln", 0.0)
	if "ignore_gravity" in player:
		player.set("ignore_gravity", true)
	player.velocity = Vector3.ZERO
	player.global_position = Vector3(7.5, 1.2, 0.0)
	boss.call("_spawn_sand_wave_fan", 1, 0.0, 14.0, 9.0, 2, false)
	await physics_frame
	var wave_node: Node3D = null
	for ch in boss.get_parent().get_children():
		if ch.name.begins_with("PharaohCrescentWave_"):
			wave_node = ch as Node3D
			break
	var has_wave_vfx := (
		wave_node != null
		and wave_node.get_node_or_null("WaveBody") != null
		and wave_node.get_node_or_null("WaveEnergyCrest") != null
		and wave_node.get_node_or_null("GroundHitboxRing") == null
		and wave_node.get_node_or_null("GroundCrescentArc") != null
		and wave_node.global_position.y < boss.global_position.y + 0.5
	)
	_assert(has_wave_vfx, "CrescentBossWave đặt sát sàn (<+0.5m), đã bỏ vòng tròn GroundHitboxRing và có đủ WaveBody, WaveEnergyCrest, GroundCrescentArc")
	await create_timer(0.65).timeout
	_assert(wave_health != null and int(wave_health.get("hp")) == 20,
		"Nhảy qua Sóng Cát ở y=1.2m -> tránh đòn hoàn toàn (HP=%d/20)" % (int(wave_health.get("hp")) if wave_health else -1))

	if "ignore_gravity" in player:
		player.set("ignore_gravity", false)
	if wave_health != null:
		wave_health.set("hp", 20)
		wave_health.set("_invuln", 0.0)
	player.velocity = Vector3.ZERO
	player.global_position = Vector3(7.5, 0.05, 0.0)
	for _wf in range(2):
		await physics_frame
	boss.call("_spawn_sand_wave_fan", 1, 0.0, 14.0, 9.0, 2, false)
	await create_timer(0.65).timeout
	_assert(wave_health != null and int(wave_health.get("hp")) == 18,
		"Đứng trên mặt đất (y=0.05m) chắn đường Sóng Cát -> trúng đòn mất 2 HP (HP=%d/20)" % (int(wave_health.get("hp")) if wave_health else -1))

	# Kiểm tra Statue_TombN & Statue_TombS chặn Sóng Mặt Trời (không thể xuyên qua)
	var st_n := room.get_node_or_null("Decor/Statue_TombN") as Node3D
	var st_s := room.get_node_or_null("Decor/Statue_TombS") as Node3D
	_assert(
		st_n != null and st_n.is_in_group("solar_cover_blocker")
		and st_s != null and st_s.is_in_group("solar_cover_blocker"),
		"Statue_TombN & Statue_TombS thuộc group solar_cover_blocker"
	)
	if wave_health != null:
		wave_health.set("hp", 20)
		wave_health.set("_invuln", 0.0)
	boss.global_position = Vector3(14.0, 0.0, -7.8)
	boss.set("_lunge_dir", Vector3.RIGHT)
	player.velocity = Vector3.ZERO
	player.global_position = Vector3(25.0, 0.05, -7.8) # đứng sau Statue_TombN
	await physics_frame
	boss.call("_spawn_sand_wave_fan", 1, 0.0, 14.5, 18.0, 3, true)
	await create_timer(0.85).timeout
	_assert(
		wave_health != null and int(wave_health.get("hp")) == 20,
		"Sóng Mặt Trời bị chặn bởi Statue_TombN, KHÔNG xuyên qua đánh trúng Player phía sau (HP=%d/20)" % (int(wave_health.get("hp")) if wave_health else -1)
	)

	# Kiểm tra Sóng Tròn 360° (Đợt 3): nhảy y=1.2m né hoàn toàn; đứng đất trúng đòn; xuyên qua Statue_TombN không bị chặn
	boss.global_position = Vector3(12.0, 0.0, 0.0)
	if wave_health != null:
		wave_health.set("hp", 20)
		wave_health.set("_invuln", 0.0)
	if "ignore_gravity" in player:
		player.set("ignore_gravity", true)
	player.velocity = Vector3.ZERO
	player.global_position = Vector3(7.5, 1.2, 0.0)
	boss.call("_spawn_circular_ground_wave", 6.0, 10.0, 3, true)
	await physics_frame
	var circ_node: Node3D = null
	for ch in boss.get_parent().get_children():
		if ch.name.begins_with("PharaohCircularWave_"):
			circ_node = ch as Node3D
			break
	var has_circ_vfx := (
		circ_node != null
		and circ_node.get_node_or_null("WaveWall") != null
		and circ_node.get_node_or_null("WaveEnergyCrest") != null
		and circ_node.get_node_or_null("WaveTrailWall") != null
		and circ_node.get_node_or_null("GroundRing") != null
	)
	_assert(has_circ_vfx, "PharaohCircularWave có đủ WaveWall, WaveEnergyCrest, WaveTrailWall và GroundRing")
	await create_timer(0.85).timeout
	_assert(wave_health != null and int(wave_health.get("hp")) == 20,
		"Nhảy qua Sóng Tròn 360° ở y=1.2m -> tránh đòn hoàn toàn (HP=%d/20)" % (int(wave_health.get("hp")) if wave_health else -1))

	if "ignore_gravity" in player:
		player.set("ignore_gravity", false)
	if wave_health != null:
		wave_health.set("hp", 20)
		wave_health.set("_invuln", 0.0)
	player.velocity = Vector3.ZERO
	player.global_position = Vector3(7.5, 0.05, 0.0)
	for _cwf in range(2):
		await physics_frame
	boss.call("_spawn_circular_ground_wave", 6.0, 10.0, 3, false)
	await create_timer(0.85).timeout
	_assert(wave_health != null and int(wave_health.get("hp")) == 17,
		"Đứng trên mặt đất chắn Sóng Tròn 360° -> trúng đòn đúng 1 lần mất 3 HP (HP=%d/20)" % (int(wave_health.get("hp")) if wave_health else -1))

	if wave_health != null:
		wave_health.set("hp", 20)
		wave_health.set("_invuln", 0.0)
	boss.global_position = Vector3(17.5, 0.0, -7.8)
	player.velocity = Vector3.ZERO
	player.global_position = Vector3(23.5, 0.05, -7.8) # Statue_TombN nằm ở x=21.4 ngay giữa
	for _cwf2 in range(2):
		await physics_frame
	boss.call("_spawn_circular_ground_wave", 6.0, 9.0, 3, true)
	await create_timer(0.95).timeout
	_assert(wave_health != null and int(wave_health.get("hp")) == 17,
		"Sóng Tròn 360° quét xuyên qua Statue_TombN, buộc người chơi phải nhảy (HP=%d/20)" % (int(wave_health.get("hp")) if wave_health else -1))

	boss.call("_cleanup_all_summons")
	if wave_health != null:
		wave_health.set("hp", 20)
		wave_health.set("_invuln", 0.0)
	boss.global_position = saved_boss_pos
	boss.set_physics_process(true)
	player.velocity = Vector3.ZERO
	player.global_position = Vector3(-8.0, 0.05, 0.0)

	# 1c) Kiểm tra Pharaoh Boss miễn nhiễm đẩy lùi / hất tung (knockback_immune = true) nhưng vẫn nhận sát thương bình thường
	var kb_test_pos := Vector3(12.0, 0.0, 0.0)
	boss.set_physics_process(false)
	boss.global_position = kb_test_pos
	boss.velocity = Vector3.ZERO
	boss.set("_knock", Vector3.ZERO)
	var hp_before_kb := float(boss.hp)

	var p_vis := player.get_node_or_null("VisualRoot") as Node3D
	var saved_vis_rot := p_vis.rotation.y if p_vis != null else 0.0
	if p_vis != null:
		p_vis.rotation.y = PI * 0.5
	player.global_position = Vector3(10.0, 0.05, 0.0)
	await physics_frame

	player.call("apply_enemy_displacement", boss, Vector3(24.0, 6.0, 0.0), 0.65)
	player.call("knockup_enemies_in_front", 9.0)
	_assert(
		boss.velocity.length() < 0.01 and Vector3(boss.get("_knock")).length() < 0.01,
		"Pharaoh Boss không bị apply_enemy_displacement hoặc knockup_enemies_in_front đẩy lùi/hất tung (vel=%s, _knock=%s)" % [str(boss.velocity), str(boss.get("_knock"))]
	)

	player.call("pushback_enemies_in_front", 24.0, 6.0)
	var hp_after_fan_push := float(boss.hp)
	_assert(
		hp_after_fan_push < hp_before_kb and boss.velocity.length() < 0.01 and Vector3(boss.get("_knock")).length() < 0.01,
		"Đòn Quạt pushback_enemies_in_front vẫn trừ máu Pharaoh Boss bình thường (%.1f -> %.1f) nhưng KHÔNG đẩy lùi" % [hp_before_kb, hp_after_fan_push]
	)

	player.call("hammer_knockup_slam", 6.0, 18.0, 0.5, true)
	var hp_after_hammer_slam := float(boss.hp)
	_assert(
		hp_after_hammer_slam < hp_after_fan_push and boss.velocity.length() < 0.01 and Vector3(boss.get("_knock")).length() < 0.01 and boss.global_position.distance_to(kb_test_pos) < 0.05,
		"Đòn Búa hammer_knockup_slam vẫn trừ máu Pharaoh Boss bình thường (%.1f -> %.1f) nhưng KHÔNG đẩy lùi/hất tung" % [hp_after_fan_push, hp_after_hammer_slam]
	)

	# Kiểm tra người chơi di chuyển / lao thẳng vào người Boss: bị chặn trước mặt Boss (KHÔNG đi xuyên qua) và KHÔNG đẩy lùi Boss
	var saved_p_phys_kb := player.is_physics_processing()
	player.set_physics_process(false)
	boss.global_position = kb_test_pos
	boss.velocity = Vector3.ZERO
	boss.call("_ensure_player_collision_exception")
	player.global_position = Vector3(9.4, 0.05, 0.0)
	await physics_frame
	for _push_step in range(24):
		player.velocity = Vector3(18.0, 0.0, 0.0)
		player.move_and_slide()
		boss.velocity = Vector3.ZERO
		boss.move_and_slide()
	var p_to_boss_x := kb_test_pos.x - player.global_position.x
	_assert(
		boss.global_position.distance_to(kb_test_pos) < 0.02 and player.global_position.x < kb_test_pos.x - 1.35 and p_to_boss_x <= 1.85,
		"Người chơi lao vào Pharaoh Boss: đụng thân Boss không xuyên qua (player.x=%.2f trước boss.x=%.2f) và KHÔNG đẩy dịch Boss (boss_shift=%.4fm)" % [player.global_position.x, kb_test_pos.x, boss.global_position.distance_to(kb_test_pos)]
	)
	player.set_physics_process(saved_p_phys_kb)

	# Kiểm tra chuỗi 3 đợt sóng: 2 đợt sóng quạt chậm (6.5 m/s) + đợt 3 sóng tròn 360° (6.0 m/s) & Stage 2 có báo đòn hướng
	var line_tele := boss.get_node_or_null("BossLineTelegraph") as MeshInstance3D
	boss.set("_current_skill", 1) # BossSkill.S1_SAND_WAVE
	boss.call("_windup_start")
	var s1_line_visible := line_tele != null and line_tele.visible
	boss.call("_attack_start")
	var s1_wave_spd := float(boss.get("_seq_wave_speed"))
	var s1_ring_spd := float(boss.get("_seq_ring_speed"))
	var s1_wave_dist := float(boss.get("_seq_wave_dist"))
	var s1_wave_done := float(boss.get("_skill_done_time"))
	var s1_wave_windup := float(boss.call("_skill_windup_time", 1))
	_assert(
		int(boss.get("_seq_waves_left")) == 3 and s1_line_visible
		and is_equal_approx(s1_wave_spd, 6.5) and is_equal_approx(s1_ring_spd, 6.0),
		"S1_SAND_WAVE: có báo hướng, 3 đợt (_seq_waves_left=%d), sóng quạt=%.1f m/s, sóng tròn=%.1f m/s" % [int(boss.get("_seq_waves_left")), s1_wave_spd, s1_ring_spd]
	)
	boss.set("_current_skill", 7) # BossSkill.S2_GOLDEN_BARRAGE
	boss.call("_windup_start")
	var s2_line_visible := line_tele != null and line_tele.visible
	boss.call("_attack_start")
	var s2_wave_spd := float(boss.get("_seq_wave_speed"))
	var s2_ring_spd := float(boss.get("_seq_ring_speed"))
	var s2_wave_dist := float(boss.get("_seq_wave_dist"))
	var s2_wave_done := float(boss.get("_skill_done_time"))
	var s2_wave_windup := float(boss.call("_skill_windup_time", 7))
	_assert(
		int(boss.get("_seq_waves_left")) == 3 and s2_line_visible
		and is_equal_approx(s1_wave_spd, s2_wave_spd)
		and is_equal_approx(s1_ring_spd, s2_ring_spd)
		and is_equal_approx(s1_wave_dist, s2_wave_dist)
		and is_equal_approx(s1_wave_done, s2_wave_done)
		and is_equal_approx(s1_wave_windup, s2_wave_windup),
		"S2_GOLDEN_BARRAGE: bật báo hướng Stage 2, tốc độ & nhịp đồng bộ Stage 1 (fan=%.1f, ring=%.1f, dist=%.1f, windup=%.2f)" % [s2_wave_spd, s2_ring_spd, s2_wave_dist, s2_wave_windup]
	)
	# Xác nhận trình tự 3 đợt: Đợt 1 & 2 sóng quạt -> hiện vòng tụ lực báo Đợt 3 -> Đợt 3 sóng tròn 360°
	boss.call("_attack_update", 0.016)
	boss.call("_attack_update", 1.26)
	boss.call("_attack_update", 0.90)
	var ring_tele := boss.get("_windup_shader_ring") as MeshInstance3D
	var ring_tele_shown := ring_tele != null and ring_tele.visible
	boss.call("_attack_update", 0.60)
	var ring_tele_hidden_after := ring_tele == null or not ring_tele.visible
	var spawned_fan_cnt := 0
	var spawned_circ_cnt := 0
	for fx_ch in boss.get_parent().get_children():
		if fx_ch.name.begins_with("PharaohCrescentWave_"):
			spawned_fan_cnt += 1
		elif fx_ch.name.begins_with("PharaohCircularWave_"):
			spawned_circ_cnt += 1
	_assert(
		ring_tele_shown and ring_tele_hidden_after and int(boss.get("_seq_waves_left")) == 0
		and spawned_fan_cnt >= 2 and spawned_circ_cnt == 1,
		"Chuỗi 3 đợt: Đợt 1-2 phóng sóng quạt (crescent=%d), hiện vòng tụ lực trước Đợt 3 (%s) rồi phóng 1 sóng tròn 360° (circular=%d)" % [spawned_fan_cnt, str(ring_tele_shown), spawned_circ_cnt]
	)
	boss.call("_cleanup_all_summons")

	if p_vis != null:
		p_vis.rotation.y = saved_vis_rot
	boss.hp = hp_before_kb
	boss.global_position = saved_boss_pos
	boss.velocity = Vector3.ZERO
	boss.set("_knock", Vector3.ZERO)
	boss.set_physics_process(true)
	player.velocity = Vector3.ZERO
	player.global_position = Vector3(-8.0, 0.05, 0.0)

	# 2) Giai đoạn 1 - Mốc 50% HP (500/1000) -> Khiên + 3 Trụ Hồi Máu ra xa & trâu hơn + quái hộ vệ spawn + hồi đầy máu khóa trụ
	boss.take_hit(550.0, Vector3.RIGHT)
	await physics_frame
	_assert(bool(boss.call("is_shield_active")) == true and int(boss.call("get_active_pillar_count")) == 3,
		"50%% máu Stage 1 -> Boss bật Khiên Cát & triệu hồi 3 TombHealingPillar")
	var shield_col: Color = boss_bar.get("shield_fill_color") if boss_bar != null else Color(0.55, 0.6, 0.65)
	_assert(
		boss_gauge != null and absf(float(boss_gauge.get("value")) - boss.hp) < 1.0
		and boss_fill != null and boss_fill.color.is_equal_approx(shield_col),
		"BossBar cập nhật HP (%.1f) & chuyển sang màu khiên" % boss.hp
	)
	var hint_bottom := hud_hint.global_position.y + float(maxi(1, hud_hint.get_visible_line_count())) * float(hud_hint.get_line_height()) if hud_hint != null else 0.0
	_assert(
		hud_hint != null and hud_hint.text.contains("Trụ Hồi Máu")
		and boss_bar != null and hint_bottom <= boss_bar.get_global_rect().position.y + 0.5,
		"GameHud Hint hiện chỉ dẫn dùng Quạt thổi tan 3 Trụ Hồi Máu và không chồng lên BossBar"
	)

	var spawned_pillars := get_nodes_in_group("tomb_healing_pillar")
	var min_pillar_dist := 999.0
	for p in spawned_pillars:
		var pn := p as Node3D
		var flat := Vector2(pn.global_position.x - 3.0, pn.global_position.z)
		min_pillar_dist = minf(min_pillar_dist, flat.length())
	_assert(spawned_pillars.size() == 3 and min_pillar_dist >= 11.5,
		"3 Trụ Hồi Máu được đẩy ra xa tâm đấu trường hơn (min dist from ARENA_CENTER = %.2fm >= 11.5m)" % min_pillar_dist)

	var active_minions := int(boss.call("get_active_minion_count"))
	var minion_group := get_nodes_in_group("tomb_shield_minion")
	_assert(active_minions == 3 and minion_group.size() >= 3,
		"Stage 1 50%% HP spawn đủ 3 quái hộ vệ Lăng Mộ quanh các Trụ (active=%d, group=%d)" % [active_minions, minion_group.size()])

	var hp_during_shield := boss.hp
	boss.take_hit(20.0, Vector3.RIGHT)
	await physics_frame
	_assert(boss.hp >= hp_during_shield - 0.01 and boss.hp < 520.0,
		"Khi đang bật Khiên -> đòn đánh thường bị chặn, không mất máu (%.1f -> %.1f)" % [hp_during_shield, boss.hp])

	# Kiểm chứng 5 tầng đá ban đầu + đánh sập 1 trụ + bào trụ 2 xuống 3/5 độ bền (3 tầng đá)
	var initial_tiers_ok := spawned_pillars.size() == 3
	for p in spawned_pillars:
		if int(p.call("get_wind_hits_left")) != 5 or int(p.call("get_intact_tier_count")) != 5:
			initial_tiers_ok = false
	_assert(initial_tiers_ok, "3 Trụ Hồi Máu ban đầu đều có 5 tầng đá & 5/5 độ bền gió")

	if player.has_method("switch_weapon"):
		player.call("switch_weapon", &"Fan")
	var pillar0 := spawned_pillars[0] as Node3D
	var pillar1 := spawned_pillars[1] as Node3D
	var pillar2 := spawned_pillars[2] as Node3D
	var saved_pos1 := pillar1.global_position
	var saved_pos2 := pillar2.global_position

	# Thổi sập trụ 0 (3 đợt Quạt nặng) & thổi 1 đợt Quạt nặng vào trụ 1 (còn 3 hits, 3 tầng)
	for _w in range(3):
		if is_instance_valid(pillar0) and pillar0.has_method("apply_wind_impulse"):
			pillar0.call("apply_wind_impulse", Vector3(16.0, 0.0, 0.0))
		if _w == 0 and is_instance_valid(pillar1) and pillar1.has_method("apply_wind_impulse"):
			pillar1.call("apply_wind_impulse", Vector3(16.0, 0.0, 0.0))
		await create_timer(0.28).timeout

	var hits_p1 := int(pillar1.call("get_wind_hits_left")) if is_instance_valid(pillar1) else -1
	var tiers_p1 := int(pillar1.call("get_intact_tier_count")) if is_instance_valid(pillar1) else -1
	_assert(
		int(boss.call("get_active_pillar_count")) == 2 and hits_p1 == 3 and tiers_p1 == 3,
		"Quạt thổi tan từng tầng từ dưới lên: Trụ 0 sập còn 2 trụ, Trụ 1 còn %d hits & %d tầng đá" % [hits_p1, tiers_p1]
	)

	# Kiểm chứng cơ chế trụ hồi đầy máu Boss -> các trụ còn lại biến mất hoàn toàn khỏi đấu trường
	boss.hp = 999.8
	for _hf in range(4):
		await physics_frame
	var vanished_group := get_nodes_in_group("tomb_healing_pillar")
	_assert(
		absf(boss.hp - 1000.0) < 0.05
		and not bool(boss.call("is_shield_active"))
		and int(boss.call("get_active_pillar_count")) == 0
		and vanished_group.is_empty(),
		"Trụ hồi đầy 1000 HP -> Boss thoát pha hồi & 2 Trụ Cát còn lại biến mất (active=%d, group=%d)" % [int(boss.call("get_active_pillar_count")), vanished_group.size()]
	)
	_assert(
		boss_fill != null and boss_fill.color.is_equal_approx(Color("#EB3434"))
		and boss_gauge != null and absf(float(boss_gauge.get("value")) - 1000.0) < 0.5
		and hud_hint != null and hud_hint.text == "",
		"Hồi đầy máu -> BossBar khôi phục màu đỏ #EB3434 (1000 HP) & xóa Hint khiên"
	)

	# Đưa Boss về <= 50% HP lần nữa -> chỉ 2 trụ sống sót mọc lại đúng vị trí & giữ nguyên độ bền [3, 5]
	boss.take_hit(550.0, Vector3.RIGHT)
	for _rf in range(3):
		await physics_frame
	var unlocked_pillars := get_nodes_in_group("tomb_healing_pillar")
	var respawn_pos_ok := unlocked_pillars.size() == 2
	var respawn_hits: Array[int] = []
	var respawn_tiers: Array[int] = []
	for p in unlocked_pillars:
		var pn := p as Node3D
		if pn.global_position.distance_to(saved_pos1) > 0.05 and pn.global_position.distance_to(saved_pos2) > 0.05:
			respawn_pos_ok = false
		respawn_hits.append(int(p.call("get_wind_hits_left")))
		respawn_tiers.append(int(p.call("get_intact_tier_count")))
	respawn_hits.sort()
	respawn_tiers.sort()
	_assert(
		bool(boss.call("is_shield_active")) == true
		and unlocked_pillars.size() == 2
		and respawn_pos_ok
		and respawn_hits == [3, 5]
		and respawn_tiers == [3, 5]
		and bool(unlocked_pillars[0].get("can_be_attacked")) == true,
		"Boss vào lại <= 50%% HP -> chỉ hồi sinh đúng 2 Trụ chưa hạ tại vị trí cũ với độ bền [3, 5] (hits=%s, tiers=%s)" % [str(respawn_hits), str(respawn_tiers)]
	)

	# Kiểm chứng vũ khí không phải Quạt (Sword) gọi on_tail_hit không thể phá trụ
	var pillars := get_nodes_in_group("tomb_healing_pillar")
	if player.has_method("switch_weapon"):
		player.call("switch_weapon", &"Sword")
	if pillars.size() >= 1 and pillars[0].has_method("on_tail_hit"):
		pillars[0].call("on_tail_hit", player.global_position, false)
	await physics_frame
	_assert(int(boss.call("get_active_pillar_count")) == 2,
		"Đòn Kiếm thường không thể phá Trụ Hồi Máu (vẫn còn 2 trụ)")

	# Dùng Quạt thổi tan nốt 2 Trụ còn lại (cách nhau > _hit_cd = 0.24s)
	if player.has_method("switch_weapon"):
		player.call("switch_weapon", &"Fan")
	for _w2 in range(2):
		for p in get_nodes_in_group("tomb_healing_pillar"):
			if is_instance_valid(p) and p.has_method("apply_wind_impulse"):
				p.call("apply_wind_impulse", Vector3(16.0, 0.0, 0.0))
		await create_timer(0.28).timeout
	var hp_just_before_wind := boss.hp
	for p in get_nodes_in_group("tomb_healing_pillar"):
		if is_instance_valid(p) and p.has_method("apply_wind_impulse"):
			p.call("apply_wind_impulse", Vector3(16.0, 0.0, 0.0))
	await create_timer(0.32).timeout

	_assert(
		bool(boss.call("is_shield_active")) == false
		and int(boss.get("boss_phase")) == 2
		and boss.state == ForestEnemy.State.STUN
		and boss.hp <= hp_just_before_wind - 9.5,
		"Thổi tan 3 Trụ -> Vỡ khiên, Boss choáng, tụt 10 HP phản chấn (HP=%.1f -> %.1f) & sang Pha 1B" % [hp_just_before_wind, boss.hp]
	)
	_assert(int(boss.call("get_active_minion_count")) == 0,
		"Vỡ khiên -> toàn bộ quái hộ vệ còn lại bị tan biến sạch (active_minions=%d)" % int(boss.call("get_active_minion_count")))
	_assert(
		hud_hint != null and hud_hint.text == ""
		and boss_fill != null and boss_fill.color.is_equal_approx(Color("#EB3434"))
		and boss_title != null and boss_title.text.contains("LỜI NGUYỀN LĂNG MỘ")
		and boss_gauge != null and absf(float(boss_gauge.get("value")) - boss.hp) < 1.0,
		"Vỡ khiên Stage 1 -> xóa Hint, BossBar khôi phục #EB3434, cập nhật HP & đổi tên Pha 1B"
	)

	# 3) Kết thúc Giai đoạn 1 -> Hóa Thần Mặt Trời Giai đoạn 2 (1500 HP)
	boss.take_hit(700.0, Vector3.RIGHT)
	await create_timer(0.35).timeout
	_assert(
		bool(ctrl.get("defeated")) == false
		and boss.state != ForestEnemy.State.DEAD
		and int(boss.get("boss_stage")) == 2
		and int(boss.get("boss_phase")) == 1
		and absf(boss.hp - 1500.0) < 0.5,
		"Hết thanh máu Stage 1 -> Boss KHÔNG chết mà hồi sinh Stage 2 (stage=%d, HP=%.1f)" % [int(boss.get("boss_stage")), boss.hp]
	)
	_assert(s1_mesh.visible == false and s2_mesh.visible == true,
		"Stage 2 đã ẩn băng xác ướp Stage1_Bandages & bật bộ giáp Thần Mặt Trời Stage2_SunAscended")
	var sb_p1_s2 := pip_1.get_theme_stylebox("panel") as StyleBoxFlat if pip_1 != null else null
	var sb_p2_s2 := pip_2.get_theme_stylebox("panel") as StyleBoxFlat if pip_2 != null else null
	_assert(
		boss_bar != null and int(boss_bar.get("stage_count")) == 2 and int(boss_bar.get("current_stage")) == 2
		and sb_p1_s2 != null and sb_p1_s2.bg_color.is_equal_approx(active_pip_col)
		and sb_p2_s2 != null and sb_p2_s2.bg_color.is_equal_approx(active_pip_col)
		and boss_title != null and boss_title.text.contains("THẦN MẶT TRỜI")
		and boss_gauge != null and absf(float(boss_gauge.get("value")) - 1500.0) < 1.0
		and absf(float(boss_gauge.get("max_value")) - 1500.0) < 1.0,
		"Stage 2 trên GameHud: 2 dấu giai đoạn sáng, tên Thần Mặt Trời & BossGauge = 1500/1500"
	)
	var sun_light := room.get_node_or_null("Environment/TombSunLight") as DirectionalLight3D
	_assert(sun_light != null and sun_light.light_energy >= 0.72,
		"Ánh sáng phòng Boss chuyển sang vàng rực Thần Mặt Trời ở Stage 2 (energy=%.2f)" % (sun_light.light_energy if sun_light else 0.0))

	var ki_aura_mi := boss.get_node_or_null("SolarKiAura") as MeshInstance3D
	_assert(ki_aura_mi != null and ki_aura_mi.visible == true and ki_aura_mi.material_override is ShaderMaterial,
		"Stage 2 bật hào quang lửa Mặt Trời ki_aura.gdshader quanh Pharaoh Khafra")

	# 3b) Quang Pháo Mặt Trời 360°: Nấp sau Trụ Tây Bắc -> An toàn 100%; Đứng ngoài -> Chết ngay lập tức!
	boss.set("s2_supernova_charge_time", 0.25)
	boss.set("s2_supernova_blast_duration", 0.35)
	var p_health := player.get_node_or_null("Health")
	if p_health != null:
		p_health.set("hp", 20)

	# Đặt Player nấp thẳng sau bóng Cột Tây Bắc (-10.5, 0, -10.5) tính từ tâm (3, 0, 0)
	player.global_position = Vector3(-14.3, 0.05, -13.45)
	boss.call("trigger_solar_supernova")
	await physics_frame
	var shadow_zones := get_nodes_in_group(&"safe_shadow_zone")
	var red_fields := get_nodes_in_group(&"supernova_warning_field")
	var red_mat := (red_fields[0] as MeshInstance3D).material_override as ShaderMaterial if not red_fields.is_empty() else null
	_assert(
		bool(boss.call("is_supernova_active")) == true
		and hud_counter != null and hud_counter.visible == true
		and hud_counter.text.contains("4 Trụ")
		and boss_bar != null and not hud_counter.get_global_rect().intersects(boss_bar.get_global_rect())
		and shadow_zones.is_empty()
		and red_fields.size() == 1 and red_mat != null,
		"Quang Pháo 360° vận chiêu -> Bỏ sạch dấu xanh, hiện cảnh báo trên Counter không chồng BossBar & Vùng Cảnh Báo Đỏ (fields=%d)" % red_fields.size()
	)
	await create_timer(0.14).timeout
	var mid_expand := float(red_mat.get_shader_parameter("expand_radius")) if is_instance_valid(red_mat) else 0.0
	_assert(mid_expand > 0.15, "Vùng cảnh báo đỏ đang lan rộng dần từ tâm (expand=%.2f)" % mid_expand)
	await create_timer(0.22).timeout
	var light_vols := get_nodes_in_group(&"supernova_light_volume")
	_assert(light_vols.size() == 1 and (light_vols[0] as MeshInstance3D).material_override is ShaderMaterial,
		"Khi bùng nổ -> xuất hiện đúng 1 Khối/Khung Ánh Sáng 360° đặc liền mạch (vols=%d)" % light_vols.size())
	await create_timer(0.42).timeout
	await process_frame
	_assert(
		bool(boss.call("is_supernova_active")) == false
		and p_health != null and int(p_health.get("hp")) == 20
		and hud_counter != null and not hud_counter.visible and hud_counter.text == "",
		"Nấp sau Cột Tây Bắc khi Quang Pháo 360° nổ -> an toàn tuyệt đối & đã ẩn Counter (HP=%d/20)" % (int(p_health.get("hp")) if p_health else -1)
	)

	# Kiểm chứng 2 cột mới phía Đông (NE / SE) cũng che bóng an toàn 100% khi Quang Pháo 360° bùng nổ
	for east_cover in [["Đông Bắc (NE)", Vector3(16.5, 0.05, -13.5)], ["Đông Nam (SE)", Vector3(16.5, 0.05, 13.5)]]:
		if p_health != null:
			p_health.set("hp", 20)
		player.global_position = east_cover[1]
		boss.call("trigger_solar_supernova")
		await create_timer(0.75).timeout
		_assert(
			bool(boss.call("is_supernova_active")) == false
			and p_health != null and int(p_health.get("hp")) == 20,
			"Nấp sau Cột %s khi Quang Pháo 360° nổ -> an toàn tuyệt đối (HP=%d/20)" % [east_cover[0], int(p_health.get("hp")) if p_health else -1]
		)

	# Đứng phơi mặt giữa sân khi Quang Pháo 360° nổ -> Chết ngay lập tức!
	room.set("respawn_delay", 0.05)
	var sn_dead := {"died": false}
	if p_health != null:
		p_health.connect("died", func() -> void: sn_dead["died"] = true, CONNECT_ONE_SHOT)
	player.global_position = Vector3(-5.0, 0.05, 0.0)
	boss.call("trigger_solar_supernova")
	await create_timer(0.45).timeout
	_assert(sn_dead["died"] == true,
		"Đứng ngoài vùng che khi Quang Pháo 360° bùng nổ -> chết ngay lập tức!")
	await create_timer(0.40).timeout
	if p_health != null:
		p_health.set("hp", 20)
	player.global_position = Vector3(-8.0, 0.05, 0.0)

	# 4) Giai đoạn 2 - Mốc 50% HP (750/1500) -> Khiên Mặt Trời + Phản 3 Cầu Cát bằng Quạt (tốc độ bay chậm lại)
	boss.take_hit(800.0, Vector3.RIGHT)
	await physics_frame
	_assert(
		bool(boss.call("is_shield_active")) == true
		and boss_fill != null and boss_fill.color.is_equal_approx(shield_col)
		and hud_hint != null and hud_hint.text.contains("Cầu Cát"),
		"50%% máu Stage 2 -> Boss bật Khiên Mặt Trời, đổi màu BossBar & hiện Hint phản Cầu Cát"
	)

	await create_timer(0.55).timeout
	var initial_s2_orbs := get_nodes_in_group("solar_sand_orb")
	_assert(
		initial_s2_orbs.size() == 1,
		"Mở Khiên Stage 2 ban đầu chỉ tung đúng 1 Cầu Mặt Trời sau 0.55s (thực tế=%d)" % initial_s2_orbs.size()
	)

	var s2_shield_hp := boss.hp
	var orb_speed_checked := false
	for _orb_i in range(3):
		var cur_orbs := get_nodes_in_group("solar_sand_orb")
		var orb_node: Node = null
		for o in cur_orbs:
			if is_instance_valid(o) and not bool(o.get("reflected")):
				orb_node = o
				break
		if orb_node == null:
			orb_node = boss.call("spawn_solar_orb") as Node
		if orb_node != null and not orb_speed_checked:
			orb_speed_checked = true
			_assert(
				is_equal_approx(float(orb_node.get("homing_speed")), 3.25)
				and is_equal_approx(float(orb_node.get("unreflected_explode_time")), 6.0)
				and float(orb_node.get("explosion_radius")) >= 2.0,
				"Cầu Mặt Trời bay nhanh hơn +30%% (homing_speed=%.2f) và hẹn nổ sau 6.0s (radius=%.2fm)" % [float(orb_node.get("homing_speed")), float(orb_node.get("explosion_radius"))]
			)
		if orb_node != null and orb_node.has_method("apply_wind_impulse"):
			orb_node.call("apply_wind_impulse", Vector3(16.0, 0.0, 0.0))
	await create_timer(0.45).timeout

	# Kiểm tra Cầu Mặt Trời bay đủ 6 giây nếu không phản lại sẽ tự phát nổ tại chỗ và gây sát thương vùng quanh điểm nổ
	var exp_orb := boss.call("spawn_solar_orb") as Area3D
	if exp_orb != null:
		var exp_state := {"exploded": false}
		exp_orb.connect("exploded", func(_o: Node) -> void: exp_state["exploded"] = true)
		var expected_orb_dmg := int(exp_orb.get("orb_damage"))
		var expected_hp := maxi(20 - expected_orb_dmg, 0)
		exp_orb.global_position = Vector3(-4.0, 1.45, 0.0)
		player.global_position = Vector3(-2.5, 0.05, 0.0) # cách 1.5m <= explosion_radius (2.8m)
		var p_hp_node := player.get_node_or_null("Health")
		var dmg_state := {"min_hp": 20, "hit_expected_hp": false}
		var dmg_cb := func(new_hp: int, _max_hp: int) -> void:
			dmg_state["min_hp"] = mini(int(dmg_state["min_hp"]), new_hp)
			if new_hp == expected_hp:
				dmg_state["hit_expected_hp"] = true
		if p_hp_node != null:
			p_hp_node.set("hp", 20)
			p_hp_node.set("_invuln", 0.0)
			p_hp_node.connect("changed", dmg_cb)
		exp_orb.set("_age", 5.95)
		await create_timer(0.12).timeout
		if p_hp_node != null and p_hp_node.is_connected("changed", dmg_cb):
			p_hp_node.disconnect("changed", dmg_cb)
		var observed_hp := int(dmg_state["min_hp"]) if bool(dmg_state["hit_expected_hp"]) else (int(p_hp_node.get("hp")) if p_hp_node else -1)
		_assert(
			exp_state["exploded"] == true and (p_hp_node == null or bool(dmg_state["hit_expected_hp"]) or int(p_hp_node.get("hp")) == expected_hp),
			"Cầu Mặt Trời không phản sau 6 giây -> tự phát nổ tại chỗ và gây %d sát thương vùng (HP=%d/20)" % [expected_orb_dmg, observed_hp]
		)
		if p_hp_node != null:
			p_hp_node.set("hp", 20)
			p_hp_node.set("_invuln", 0.0)

	_assert(
		bool(boss.call("is_shield_active")) == false
		and int(boss.get("boss_stage")) == 2
		and int(boss.get("boss_phase")) == 2
		and boss.state == ForestEnemy.State.STUN
		and boss.hp <= s2_shield_hp - 9.0
		and hud_hint != null and hud_hint.text == ""
		and boss_fill != null and boss_fill.color.is_equal_approx(Color("#EB3434"))
		and boss_title != null and boss_title.text.contains("CUỒNG NỘ"),
		"Phản 3 Cầu Cát Mặt Trời -> Vỡ khiên Stage 2, Boss choáng, tụt 10 HP phản chấn, xóa Hint & đổi tên Pha 2B"
	)

	# 5) Kết liễu Giai đoạn 2 -> Chiến thắng thật sự
	boss.take_hit(1600.0, Vector3.RIGHT)
	await create_timer(0.55).timeout
	for _f in range(4):
		await physics_frame

	_assert(sig_state["defeated"] == true and bool(ctrl.get("defeated")) == true,
		"Hết máu Stage 2 -> phát signal boss_defeated")
	_assert(
		boss_bar != null and not boss_bar.visible
		and stage_pips != null and not stage_pips.visible
		and boss_title != null and not boss_title.visible
		and hud_hint != null and hud_hint.text == ""
		and hud_counter != null and not hud_counter.visible
		and ctrl.get_node_or_null("BossHealthHUD") == null,
		"Hết máu Stage 2 -> ẩn hoàn toàn BossBar, StagePips, Title, Hint & Counter trên GameHud"
	)
	_assert(bool(ctrl.get("doors_closed")) == false and _ray_hits_doorway(room) == null,
		"2 cánh cửa mở & lối ra Sa Mạc thông thoáng")
	_assert(bool(ctrl.get("tomb_seal_active")) == false and _ray_hits_tomb_seal(room) == null,
		"TombSealWall đã mở lại lối Ngôi Mộ")
	_assert(bool(ctrl.get("north_vault_open")) == true and _ray_hits_north_doorway(room) == null,
		"Hạ Boss -> Cửa đôi Phòng Kho Báu Phía Bắc mở thông thoáng")
	var vault_floor_cs := room.get_node_or_null("Architecture/NorthVaultFloor/CollisionShape3D") as CollisionShape3D
	var vault_floor_box := vault_floor_cs.shape as BoxShape3D if vault_floor_cs != null else null
	var vault_decor := room.get_node_or_null("Decor/NorthVaultDecor")
	var chest_vis := north_chest.get_node_or_null("Visual") as Node3D
	_assert(
		vault_floor_box != null and vault_floor_box.size.x >= 24.0 and vault_floor_box.size.z >= 24.0,
		"Phòng Kho Báu Phía Bắc đã mở rộng gấp đôi (%.1fm x %.1fm)" % [
			vault_floor_box.size.x if vault_floor_box != null else 0.0,
			vault_floor_box.size.z if vault_floor_box != null else 0.0
		]
	)
	_assert(
		vault_decor != null and vault_decor.get_child_count() >= 10 and vault_decor.get_child_count() <= 18
		and room.get_node_or_null("Architecture/NorthVaultColumns/VaultPillar_SW") == null,
		"Phòng Kho Báu Phía Bắc đã lượt bớt trang trí (%d cụm) & bỏ 4 cột đứng" % (vault_decor.get_child_count() if vault_decor != null else 0)
	)
	_assert(
		chest_vis != null and chest_vis.scale.x >= 2.2,
		"Rương Lớn Phòng Bắc được phóng to +25%% (scale=%.2f)" % (chest_vis.scale.x if chest_vis != null else 0.0)
	)
	# Phần thưởng nằm trong Rương Lớn ở Phòng Kho Báu Phía Bắc
	_assert(chest.visible == false, "Rương Pharaoh cũ vẫn ẩn – phần thưởng chuyển sang Phòng Kho Báu Phía Bắc")
	var reward := ctrl.get("reward") as Node3D
	var arrow := ctrl.get("guide_arrow") as Node3D
	_assert(
		reward != null and reward == north_chest and reward.global_position.z < -25.0
		and bool(reward.get("is_unlocked")) == true and not bool(reward.get("is_open"))
		and arrow != null,
		"Rương Lớn ở Phòng Kho Báu Phía Bắc đã mở khóa + mũi tên dẫn đường tới rương"
	)
	reward.call("open")
	for _i in range(60):
		await physics_frame
	var pk := reward.get("pickup") as Node3D
	_assert(pk != null and String(pk.get("weapon")) == "Gun", "Mở Rương Lớn Phòng Bắc → Súng trồi lên")
	_assert(not is_instance_valid(arrow) or arrow.scale.x < 0.5, "Mở Rương Lớn xong mũi tên tắt")

	root.remove_child(room)
	room.queue_free()
	for _i in range(3):
		await process_frame
