extends SceneTree

## Kiểm tra tự động Map 4 v6 (ngoài trời, 260x368m) — Dãy Núi Leo Tầng, 3 Ấn Ký ngoài trời (Ấn 1 Bãi Khai Đá Đông
## mở cổng Mỏ 1, Ấn 2 bờ sông dung nham, Ấn 3 Tiền Sảnh Đỉnh + xưởng rèn đổ nát), vách phong ấn Cổng Đại Lò Rèn,
## Parkour Dung Nham & 10 Cổng Hang:
## Chạy: godot --headless --fixed-fps 60 --path . --script res://tests/mountain_region_autotest.gd

const SCENE_PATH := "res://levels/mountain/mountain_region.tscn"
const TERRAIN_DATA_PATH := "res://levels/mountain/mountain_region_terrain.res"
const CAVES_SCENE_PATH := "res://levels/mountain/mountain_caves.tscn"
const PUZ := "Gameplay/MainPuzzles/"
const SEAL1 := "Gameplay/MainPuzzles/Seal1_Site/"
## Bố cục map (nạp theo đường dẫn – không tham chiếu tĩnh class_name)
const L := preload("res://tools/mountain_layout.gd")
const RUIN_KINDS := ["anvil", "bellows", "weapon_rack", "chain_post", "banner", "slag_trough", "cold_hearth"]
const TALL_RUINS := ["banner", "chain_post", "weapon_rack", "cold_hearth"]

var scene: Node3D
var foxy: Foxy3D
var tdata: ForestTerrainData
var passes := 0
var failures: Array[String] = []
var _saved_cleared_nodes: Array = []
var _saved_resume_cp: Variant = null


func _initialize() -> void:
	CameraFocus.ON_SCREEN_DIST
	var sm := root.get_node_or_null("SaveManager")
	if sm != null and sm.has_method("get_value") and sm.has_method("set_value"):
		var prev: Array = sm.call("get_value", "progress_world", "cleared_nodes", [])
		_saved_cleared_nodes = prev.duplicate()
		sm.call("set_value", "progress_world", "cleared_nodes", [])
		_saved_resume_cp = sm.call("get_value", "resume", "checkpoint", null)
		sm.call("set_value", "resume", "checkpoint", null)
	var packed := ResourceLoader.load(SCENE_PATH) as PackedScene
	if packed == null:
		push_error("Cannot load " + SCENE_PATH)
		quit(1)
		return
	scene = packed.instantiate()
	root.add_child(scene)
	current_scene = scene
	foxy = scene.get_node_or_null("Player") as Foxy3D
	_run.call_deferred()


## Cú nhảy xa nhất của người chơi có qua được khe không: chạy thật tới mép bờ `edge` (điểm trên mặt bờ), nhảy giữ nút, lướt
## trên không ở mấy nhịp tốt nhất, với Quạt (bay xa nhất) và Kiếm. `dir`: hướng qua khe, `gap`: bề rộng khe.
func _best_jump_crosses(edge: Vector3, action: String, dir: Vector3, gap: float, run_up := 4.5) -> bool:
	var best := -INF
	for wp: StringName in [Foxy3D.WEAPON_FAN, Foxy3D.WEAPON_SWORD]:
		for launch: float in [-0.15, 0.3]:
			for dash_at: int in [40, 46, 50]:
				for a: String in ["jump", "dash", action]:
					Input.action_release(a)
				foxy.knockback_timer = 0.0
				foxy.velocity = Vector3.ZERO
				foxy.fsm.change_state(foxy.fsm.states.idle)
				foxy.switch_weapon(wp)
				foxy.global_position = edge - dir * run_up + Vector3(0.0, 0.1, 0.0)
				await frames(45)
				Input.action_press(action)
				for _i in 90:
					await physics_frame
					if (foxy.global_position - edge).dot(dir) >= launch:
						break
				Input.action_press("jump")
				for i in 110:
					if i == 30:
						Input.action_release("jump")
					if i == dash_at:
						Input.action_press("dash")
					elif i == dash_at + 3:
						Input.action_release("dash")
					await physics_frame
					if foxy.global_position.y < edge.y - 0.6:
						break
					var d := (foxy.global_position - edge).dot(dir)
					best = maxf(best, d)
					if i > 5 and foxy.is_on_floor():
						break
				for a: String in ["jump", "dash", action]:
					Input.action_release(a)
	print("  nhảy xa nhất từ ", edge, " → ", snappedf(best, 0.01), " m / khe ", gap, " m")
	foxy.velocity = Vector3.ZERO
	return best >= gap - 0.3


## Không còn tường / màn chắn nào trên các khe (đã bỏ `ChasmCurtain`)
func _no_gap_walls() -> bool:
	for pat: String in ["ChasmBlocker*", "*ChasmBarrier*"]:
		for n in scene.find_children(pat, "", true, false):
			print("  còn tường chắn khe: ", scene.get_path_to(n))
			return false
	return true


func check(cond: bool, label: String) -> void:
	if cond:
		passes += 1
		print("  PASS  ", label)
	else:
		failures.append(label)
		print("  FAIL  ", label)


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func _run() -> void:
	await frames(8)
	if foxy != null and "camera_focus_enabled" in foxy:
		foxy.set("camera_focus_enabled", false)

	print("=== 1. Kiểm tra Dãy Núi Ngoài Trời v6 (260x368m, y=3m -> 75m), 0 CaveRoofFader ===")
	check(scene != null, "MountainRegion scene instantiated")
	check(foxy != null, "Foxy3D Player exists")
	check(root.get_tree().get_nodes_in_group("day_night_zone").is_empty(), "No DayNightZone nodes in Map 4")
	check(root.get_tree().get_nodes_in_group("cave_roof_fader").is_empty(), "Zero CaveRoofFader roofs in exterior scene")
	var sun := scene.get_node_or_null("Environment/Sun")
	check(sun != null and sun.get_script() == null, "Sun DirectionalLight3D has no day_night_cycle script")
	check(foxy != null and absf(foxy.global_position.y - 3.3) < 0.8, "Player spawned grounded at South Base y≈3.0..3.3m (got %.2f)" % (foxy.global_position.y if foxy else -999.0))
	await frames(15)
	check(foxy != null and foxy.is_on_floor(), "Player stands solidly on Base Camp floor")

	var occ := foxy.get_node_or_null("CameraOcclusionController") if foxy else null
	var mt_mat := ResourceLoader.load("res://assets/materials/mountain_terrain_material.tres") as Material
	check(occ != null and mt_mat != null and bool(occ.call("_can_convert_material", mt_mat, false)),
		"CameraOcclusionController supports mountain_terrain_mesh fade shader")

	tdata = ResourceLoader.load(TERRAIN_DATA_PATH) as ForestTerrainData
	check(tdata != null and tdata.width == 521 and tdata.depth == 737, "Expanded mountain terrain dimensions (521x737)")

	var base_y := tdata.height_at(0.0, 152.0) if tdata != null else 0.0
	var lower_y := tdata.height_at(-16.0, 88.0) if tdata != null else 0.0
	var mid_y := tdata.height_at(-18.0, -2.0) if tdata != null else 0.0
	var cry_y := tdata.height_at(-14.0, -36.0) if tdata != null else 0.0
	var alpine_y := tdata.height_at(12.0, -112.0) if tdata != null else 0.0
	var summit_y := tdata.height_at(70.0, -154.0) if tdata != null else 0.0
	check(
		absf(base_y - 3.0) < 0.8
		and absf(lower_y - 13.0) < 0.8
		and absf(mid_y - 29.0) < 0.8
		and absf(cry_y - 35.0) < 0.8
		and absf(alpine_y - 55.0) < 0.8
		and absf(summit_y - 75.0) < 0.8,
		"Monotonic S->N vertical climb verified (Base=%.1f, Lower=%.1f, Mid=%.1f, Cry=%.1f, Alpine=%.1f, Summit=%.1f)" % [base_y, lower_y, mid_y, cry_y, alpine_y, summit_y]
	)

	# Địa hình ngoài tầm camera đã bỏ (NAN) mà không lộ lỗ: mọi tia trong khung hình 21:9 đều chạm đất
	var holes := 0
	for h in tdata.heights:
		holes += int(is_nan(h))
	check(holes > tdata.heights.size() * 0.4, "Terrain the camera never sees is removed (%d%%)" % (100 * holes / tdata.heights.size()))
	var spikes := _cut_edge_spikes(tdata)
	check(spikes <= 10, "Cut terrain edge is even, no spikes or hanging strips (%d jumps over 4 m)" % spikes)
	var leaks: Array[String] = []
	var stands: Array[Vector2] = []
	for zone: Array in L.ZONES:
		if String(zone[0]).begins_with("VucDungNham"):
			continue   # vực chỉ để ngắm
		for r: float in [0.0, 0.45, 0.9]:
			for a in (1 if r == 0.0 else 8):
				var at := Vector2(zone[2], zone[3]) + Vector2(zone[4], zone[5]) * r * Vector2.from_angle(a * TAU / 8.0)
				if _open_ground(tdata, at.x, at.y):
					stands.append(at)
	for st in stands:
		if not _frame_covered(tdata, Vector3(st.x, tdata.height_at(st.x, st.y), st.y)):
			leaks.append(str(st))
	check(stands.size() > 150 and leaks.is_empty(), "No hole shows in the camera frame from %d standing points %s" % [stands.size(), str(leaks)])

	var no_void_pits := true
	if tdata != null:
		for pt in [Vector2(-44.0, 70.0), Vector2(12.5, -5.0), Vector2(68.0, -5.0), Vector2(0.0, 152.0), Vector2(-18.0, -2.0)]:
			if tdata.height_at(pt.x, pt.y) <= -3.5:
				no_void_pits = false
	check(no_void_pits, "Zero rectangular K_VOID pits inside map interior")

	var decor_solid := scene.get_node_or_null("Decor/Solid")
	var pine_count := 0
	var ancient_count := 0
	var max_tree_y := 0.0
	if decor_solid != null:
		for ch in decor_solid.get_children():
			if ch.name.begins_with("forest_tree"):
				pine_count += 1
				if ch is Node3D:
					max_tree_y = maxf(max_tree_y, (ch as Node3D).position.y)
			elif ch.name.begins_with("ancient_tree"):
				ancient_count += 1
	check(pine_count >= 70 and max_tree_y <= 31.5 and ancient_count >= 2, "Mixed forest trees >= 70, ancient_trees >= 2, Tree Line <= 31.5m (trees=%d, ancient=%d, max_y=%.1fm)" % [pine_count, ancient_count, max_tree_y])
	var decor_batched := scene.get_node_or_null("Decor/Batched")
	var batched_instances := 0
	if decor_batched != null:
		for ch in decor_batched.get_children():
			if ch is MultiMeshInstance3D and (ch as MultiMeshInstance3D).multimesh != null:
				batched_instances += (ch as MultiMeshInstance3D).multimesh.instance_count
	check(batched_instances >= 300, "Forest flora MultiMesh batched instances >= 300 (count=%d)" % batched_instances)

	print("=== 2. Kiểm tra 4 Cầu (bỏ đường tắt ngắn Bridge_QuarryToCrystal), 4 SteppingStones, 10 Vòm Hang, Sông & Thác ===")
	var bridges := scene.get_node_or_null("Bridges")
	var br_names := ["Bridge_LowerCreek", "Bridge_LowerGorge", "Bridge_MidPlateau", "Bridge_ForgeChasm"]
	var br_ok := bridges != null and bridges.get_child_count() == 4 and bridges.get_node_or_null("Bridge_QuarryToCrystal") == null
	if br_ok:
		for bn in br_names:
			if bridges.get_node_or_null(bn) == null:
				br_ok = false
	check(br_ok, "All 4 desert_log_bridge bridges present (Bridge_QuarryToCrystal removed)")

	var stones_grp := scene.get_node_or_null("SteppingStones")
	var stones_ok := stones_grp != null and stones_grp.get_child_count() == 3 and stones_grp.get_node_or_null("BasaltSteppingStone_3") == null
	var stone_positions: Array[Vector3] = []
	if stones_ok:
		for si in 3:
			var st := stones_grp.get_node_or_null("BasaltSteppingStone_%d" % si) as Node3D
			if st == null or st.global_position.x < 28.0 or st.global_position.x > 38.0:
				stones_ok = false
				break
			stone_positions.append(st.global_position)
		if stones_ok:
			var d01 := stone_positions[0].distance_to(stone_positions[1])
			var d12 := stone_positions[1].distance_to(stone_positions[2])
			if d01 < 3.0 or d01 > 4.2 or d12 < 3.0 or d12 > 4.2:
				stones_ok = false
	check(stones_ok, "Upper lava river has 3 evenly spaced BasaltSteppingStones (BasaltSteppingStone_3 removed, count=%d)" % (stones_grp.get_child_count() if stones_grp else 0))

	var buildings := scene.get_node_or_null("Buildings")
	var arch_count := 0
	if buildings != null:
		for ch in buildings.get_children():
			if ch.name.begins_with("MountainCaveArch_"):
				arch_count += 1
	check(arch_count == 10, "All 10 MountainCaveArch entrances present in Buildings (got %d)" % arch_count)

	var fw := scene.get_node_or_null("FreshWater")
	check(fw != null and fw.get_node_or_null("SongNuiXanh") != null and fw.get_node_or_null("ThacNuiBac") != null, "SongNuiXanh river and ThacNuiBac waterfall present")
	var no_dup_water := true
	for grp_n: String in ["FreshWater", "LavaRivers"]:
		var grp := scene.get_node_or_null(grp_n)
		if grp != null:
			for ch in grp.get_children():
				if ch.get_node_or_null("Water2") != null:
					no_dup_water = false
					print("  Duplicate Water2 mesh found on ", ch.name)
	check(no_dup_water, "Zero duplicate Water2 meshes on FlowWater rivers/lava streams")

	print("=== 3. Kiểm tra 10 Cổng Hang Chuyển Scene Hai Chiều (`MountainCavePortal`) ===")
	var portals_grp := scene.get_node_or_null("Gameplay/CavePortals")
	check(portals_grp != null and portals_grp.get_child_count() == 10, "All 10 MountainCavePortal nodes present (got %d)" % (portals_grp.get_child_count() if portals_grp else 0))
	var portals_valid := portals_grp != null and portals_grp.get_child_count() == 10
	if portals_valid:
		for pnode in portals_grp.get_children():
			var portal := pnode as MountainCavePortal
			if portal == null or not portal.enabled or portal.target_scene != CAVES_SCENE_PATH or portal.target_portal == "":
				portals_valid = false
				break
			var at := portal.arrive_transform()
			var ty := tdata.height_at(at.origin.x, at.origin.z) if tdata else -999.0
			if absf(ty - (at.origin.y - 0.3)) > 1.2:
				portals_valid = false
				print("  Bad arrival pad for ", portal.name, " arrive=", at.origin, " terrain_y=", ty)
				break
	check(portals_valid, "All 10 exterior CavePortals enabled, point to mountain_caves.tscn, and arrive on solid ground")

	var p_magma_e := portals_grp.get_node_or_null("Portal_Magma3_East") as Node3D if portals_grp else null
	var forecourt_ok := p_magma_e != null and tdata != null
	if forecourt_ok:
		# Sân lát phẳng (y≈69m) ≥ 10 m phía Đông cửa ra Mỏ Dung Nham
		var fx := p_magma_e.global_position.x + 1.0
		while fx <= p_magma_e.global_position.x + 10.0:
			var fty := tdata.height_at(fx, p_magma_e.global_position.z)
			if absf(fty - 69.0) > 0.8:
				forecourt_ok = false
				print("  Bad TienSanhLoRen forecourt height at (%.1f, %.1f) = %.2f" % [fx, p_magma_e.global_position.z, fty])
				break
			fx += 1.0
	check(forecourt_ok, "Portal_Magma3_East has a flat paved forecourt (y≈69m) >= 10m to the East")

	print("=== 4. Kiểm tra Cơ Quan Ngoài Trời & Luồng 3 Ấn Ký ===")
	var boulder := scene.get_node_or_null("Gameplay/MainPuzzles/HubPracticeBoulder") as StaticBody3D
	var s1_boulder := scene.get_node_or_null("Gameplay/SecretAreas/Secret01_ExternalApproach/Secret01_CrackedBoulder") as StaticBody3D
	check(boulder != null and s1_boulder != null, "Hub & Secret01 CrackedBoulders exist")
	check(scene.get_node_or_null(PUZ + "Mine1ApproachBoulder") == null, "Mine1ApproachBoulder removed (replaced by Mine1Gate)")
	if boulder != null and s1_boulder != null:
		var s1_anti := s1_boulder.get_node_or_null("AntiJumpCol") as CollisionShape3D
		var s1_vis := s1_boulder.get_node_or_null("Visual") as Node3D
		check(s1_anti != null and not s1_anti.disabled, "Secret01 CrackedBoulder has an active AntiJumpCol choke")
		check(
			s1_boulder.scale.x >= 2.0 and s1_boulder.scale.y >= 2.4
			and s1_vis != null and absf(s1_vis.position.y + 0.52) < 0.05,
			"Secret01 CrackedBoulder enlarged (>=2.0x) and Visual grounded (-0.52m)"
		)
		foxy.switch_weapon(Foxy3D.WEAPON_SWORD)
		await frames(2)
		boulder.on_tail_hit(foxy.global_position, false)
		await frames(2)
		check(not bool(boulder.get("is_on")), "CrackedBoulder resists Sword hit")
		foxy.switch_weapon(Foxy3D.WEAPON_HAMMER)
		await frames(2)
		boulder.on_tail_hit(foxy.global_position, false)
		s1_boulder.on_tail_hit(foxy.global_position, false)
		await frames(15)
		check(bool(boulder.get("is_on")) and bool(s1_boulder.get("is_on")), "Hub & Secret01 CrackedBoulders shatter on Hammer hit")
		check(s1_anti == null or s1_anti.disabled, "Secret01 AntiJumpCol choke disables on shatter")
	if tdata != null:
		var m1_sealed := true
		for cx in range(2, 61):
			if cx >= 21 and cx <= 26:
				continue
			var cy_max := maxf(tdata.height_at(float(cx), 66.5), maxf(tdata.height_at(float(cx), 68.5), tdata.height_at(float(cx), 70.5)))
			if cy_max < 19.0:
				m1_sealed = false
				print("  Mine1 canyon bypass gap at x=%d (max_y=%.2f)" % [cx, cy_max])
				break
		check(m1_sealed, "Mine1 canyon seals wall-to-wall from river east edge to mountain (x=2..60) except the Mine1Gate slot")
		var s1_sealed := true
		for cz in range(142, 159):
			if cz >= 148 and cz <= 152:
				continue
			var sy_max := maxf(tdata.height_at(33.5, float(cz)), maxf(tdata.height_at(35.0, float(cz)), tdata.height_at(36.5, float(cz))))
			if sy_max < 9.5:
				s1_sealed = false
				print("  Secret01 grotto bypass gap at z=%d (max_y=%.2f)" % [cz, sy_max])
				break
		check(s1_sealed, "Secret01_CrackedBoulder grotto seals North and South with zero walk-around bypass")

	var pillar := scene.get_node_or_null("Gameplay/MainPuzzles/MountainTopplePillar_NW") as Node3D
	var lava_pillar := scene.get_node_or_null("Gameplay/MainPuzzles/MountainTopplePillar_LavaShortcut") as Node3D
	check(pillar != null and lava_pillar == null, "MountainTopplePillar_NW exists and pointless LavaShortcut pillar removed")
	if pillar != null:
		var spivot := pillar.get_node_or_null("ShaftPivot") as Node3D
		var cbase := pillar.get_node_or_null("CrackedBase") as StaticBody3D
		check(_no_gap_walls(), "No ChasmBlocker / ChasmBarrier wall remains over any outdoor gap")
		var nw_cross := await _best_jump_crosses(Vector3(-47.5, 13.0, 75.0), "up", Vector3.FORWARD, 15.0, 4.5)
		check(not nw_cross, "Lower gorge (15 m) at the topple pillar cannot be jumped even with the Fan")
		if cbase != null:
			foxy.switch_weapon(Foxy3D.WEAPON_HAMMER)
			cbase.on_tail_hit(foxy.global_position, false)
			await frames(45)
			check(bool(pillar.get("is_on")) and absf(spivot.rotation_degrees.x + 90.0) < 1.5,
				"NW TopplePillar falls to -90 deg as a horizontal bridge")
			# Nhảy lên thân cột rồi đi bộ hết 15 m sang bờ Bắc
			foxy.velocity = Vector3.ZERO
			foxy.global_position = pillar.global_position + Vector3(0.0, 2.9, -1.5)
			await frames(20)
			Input.action_press("up")
			for _w in 240:
				await physics_frame
				if foxy.global_position.z <= 58.5:
					break
			Input.action_release("up")
			check(foxy.global_position.z <= 58.5 and foxy.global_position.y >= 12.5, "Foxy walks along the fallen pillar to the North bank (pos=%s)" % str(foxy.global_position))

	var s2_base := "Gameplay/SecretAreas/Secret02_HammerAndGunChasmTarget/"
	var s2_chest := scene.get_node_or_null(s2_base + "Chest_Secret02") as StaticBody3D
	var s2_ramp := scene.get_node_or_null(s2_base + "Secret02_HingedRamp") as Node3D
	var s2_targets: Array[StaticBody3D] = []
	var s2_pillars_ok := true
	for i in range(1, 4):
		var t := scene.get_node_or_null(s2_base + ("Secret02_GunTarget_%d" % i)) as StaticBody3D
		var p := scene.get_node_or_null(s2_base + ("Secret02_TargetPillar_%d" % i)) as StaticBody3D
		if p == null or not p.is_in_group("bullet_pass_through"):
			s2_pillars_ok = false
		if t != null:
			s2_targets.append(t)
	check(s2_targets.size() == 3 and s2_pillars_ok and s2_chest != null and s2_ramp != null,
		"Secret02 has 3 lava-side GunTargets on basalt pillars, HingedRamp & Chest")
	if s2_ramp != null:
		var s2_deck_col := s2_ramp.get_node_or_null("RampPivot/RampDeck/DeckCol") as CollisionShape3D
		var s2_wedge := s2_ramp.get_node_or_null("CrackedWedge") as StaticBody3D
		var s2_wedge_mi := s2_ramp.get_node_or_null("CrackedWedge/Mesh") as MeshInstance3D
		var s2_wedge_h := (s2_wedge_mi.mesh.get_aabb().size.y * s2_wedge_mi.scale.y) if (s2_wedge_mi != null and s2_wedge_mi.mesh != null) else 0.0
		check(s2_wedge_h >= 2.0, "HingedRamp CrackedWedge mesh enlarged to support raised bridge underside (h=%.2fm)" % s2_wedge_h)
		check(absf(s2_ramp.global_position.y - 31.0) < 0.25 and float(s2_ramp.get("raised_angle_deg")) <= 25.0 and s2_deck_col != null and s2_deck_col.disabled,
			"Secret02_HingedRamp placed on plateau y=31.0m, raised_angle<=25 deg & disabled DeckCol")
		var s2_cross := await _best_jump_crosses(Vector3(60.8, 31.0, -1.5), "right", Vector3.RIGHT, 14.6, 4.5)
		check(not s2_cross, "Secret02 gorge (15 m) cannot be jumped even with the Fan")
		if s2_wedge != null:
			foxy.switch_weapon(Foxy3D.WEAPON_HAMMER)
			s2_wedge.on_tail_hit(foxy.global_position, false)
			await frames(40)
			check(bool(s2_ramp.get("is_on")) and s2_deck_col != null and not s2_deck_col.disabled,
				"Secret02_HingedRamp drops cleanly & enables DeckCol")
			foxy.velocity = Vector3.ZERO
			foxy.global_position = Vector3(56.5, 31.1, -5.0)
			await frames(10)
			Input.action_press("right")
			for _w in 260:
				await physics_frame
				if foxy.global_position.x >= 79.0:
					break
			Input.action_release("right")
			check(foxy.global_position.x >= 79.0 and foxy.global_position.y >= 30.5, "Foxy walks across the dropped Secret02 bridge (pos=%s)" % str(foxy.global_position))
	if s2_targets.size() == 3 and s2_chest != null:
		foxy.switch_weapon(Foxy3D.WEAPON_GUN)
		foxy.velocity = Vector3.ZERO
		foxy.global_position = Vector3(83.0, 31.1, -5.0)
		await frames(4)
		var los_all := true
		var locked_after_one := false
		var locked_after_two := false
		for i in s2_targets.size():
			var t := s2_targets[i]
			if not bool(foxy.call("_has_gun_line_of_sight", t)):
				los_all = false
			var dir := Vector3(t.global_position.x - foxy.global_position.x, 0.0, t.global_position.z - foxy.global_position.z).normalized()
			foxy.spawn_gun_bullet(dir)
			for _f in 35:
				await physics_frame
				if bool(t.get("is_on")):
					break
			if i == 0:
				locked_after_one = bool(s2_chest.get("is_locked"))
			elif i == 1:
				locked_after_two = bool(s2_chest.get("is_locked"))
		await frames(4)
		var hit_states := s2_targets.map(func(t: StaticBody3D) -> bool: return bool(t.get("is_on")))
		var all_hit := hit_states.all(func(v: bool) -> bool: return v)
		check(los_all and all_hit and locked_after_one and locked_after_two and not bool(s2_chest.get("is_locked")),
			"All 3 lava-side Secret02 GunTargets have Gun LoS from island, take real bullets & unlock Chest_Secret02 only after all 3 (los=%s, hits=%s, l1=%s, l2=%s, l3=%s)" % [str(los_all), str(hit_states), str(locked_after_one), str(locked_after_two), str(bool(s2_chest.get("is_locked")))])

	# Bãi Khai Đá Đông có đấu trường Arena01B: tạm khóa để quái không xen vào các đầu dò đi bộ / đập cọc Ấn 1.
	var a01b := scene.get_node_or_null("Gameplay/Arenas/Arena01B_MineApproach")
	if a01b != null:
		a01b.set("done", true)
	await t_region_nodes()
	await t_cluster_reach()
	await t_seal_sites()
	await t_mine1_gate_closed()
	await t_magma_mouth_open()
	await t_forge_ruins()
	await t_forge_gate_sealed()
	await t_seal_flow()
	await t_mine1_gate_open()
	if a01b != null:
		a01b.set("done", false)

	print("=== 5. Kiểm tra Dung Nham Đỉnh -> Sườn Đông & Thiên Thạch ===")
	var khe_hz := scene.get_node_or_null("Gameplay/Hazards/LavaHazardZone_KheLoRen") as Area3D
	var upper_hz := scene.get_node_or_null("Gameplay/Hazards/LavaHazardZone_Upper") as Area3D
	var flank_hz := scene.get_node_or_null("Gameplay/Hazards/LavaHazardZone_EastFlank") as Area3D
	var meteor_hz := scene.get_node_or_null("Gameplay/Hazards/VolcanicMeteorZone") as Area3D
	var river_hz := scene.get_node_or_null("Gameplay/Hazards/WaterHazardZone_SongNuiXanh") as Area3D
	check(khe_hz != null and upper_hz != null and flank_hz != null and meteor_hz != null and river_hz != null,
		"KheLoRen, Upper, EastFlank, VolcanicMeteorZone and WaterHazardZone_SongNuiXanh exist")
	var lava_grp := scene.get_node_or_null("LavaRivers")
	check(
		lava_grp != null
		and lava_grp.get_node_or_null("SongDungNham_KheLoRen") != null
		and lava_grp.get_node_or_null("SongDungNham_Thuong") != null
		and lava_grp.get_node_or_null("SongDungNham_Dong") != null
		and lava_grp.get_node_or_null("SongDungNham_HaLuu") != null
		and lava_grp.get_node_or_null("ThacDungNham_NuiLua1") != null
		and lava_grp.get_node_or_null("ThacDungNham_KheDrop") != null
		and lava_grp.get_node_or_null("ThacDungNham_DongNam") != null,
		"Summit lava rivers and 3 eastern flank lava falls present"
	)
	var khe_drop := lava_grp.get_node_or_null("ThacDungNham_KheDrop") if lava_grp else null
	check(
		khe_drop != null
		and khe_drop.get_node_or_null("Water") != null
		and khe_drop.get_node_or_null("Pool") != null
		and khe_drop.get_node_or_null("Splash") != null
		and khe_drop.get_node_or_null("Mist") != null
		and khe_drop.get("water_material_override") != null
		and khe_drop.get("pool_material_override") != null,
		"ThacDungNham_KheDrop uses FlowWaterfall with lava water_material_override & pool_material_override"
	)
	var lip_rock_y := tdata.height_at(34.5, -124.6) if tdata != null else 0.0
	var basin_y := tdata.height_at(34.5, -122.0) if tdata != null else 999.0
	check(lip_rock_y >= 63.2 and basin_y <= 52.0,
		"ThacDungNham_KheDrop sits on solid cliff rock lip (lip_y=%.2f >= 63.2) above plunge basin (basin_y=%.2f <= 52.0)" % [lip_rock_y, basin_y])
	# Thác phủ kín lòng sông bên dưới: ngưỡng đá + hai vai đá, không hở vách hai bên, không gờ đá chắn trước mặt thác
	var fall_w: float = khe_drop.get("width") if khe_drop != null else 0.0
	var bed_w := 0.0
	var lip_gaps := 0
	var fall_rocks := 0
	for ix in range(-40, 41):
		var fx := 34.5 + ix * 0.25
		if tdata.height_at(fx, -121.0) < 54.0:
			bed_w += 0.25
		if absf(ix * 0.25) <= 10.0 and tdata.height_at(fx, -124.6) < 63.2:
			lip_gaps += 1
		if absf(ix * 0.25) <= 6.75 and tdata.height_at(fx, -123.5) > 60.0:
			fall_rocks += 1
	check(absf(fall_w - bed_w) <= 1.6 and lip_gaps == 0 and fall_rocks == 0,
		"ThacDungNham_KheDrop is as wide as the lava river below (fall=%.1f, bed=%.1f, lip gaps=%d, rocks in front=%d)" % [fall_w, bed_w, lip_gaps, fall_rocks])
	var lr_upper := lava_grp.get_node_or_null("SongDungNham_Thuong") if lava_grp else null
	var lr_east := lava_grp.get_node_or_null("SongDungNham_Dong") if lava_grp else null
	var u_pts: PackedVector3Array = lr_upper.get("points") if lr_upper else PackedVector3Array()
	var e_pts: PackedVector3Array = lr_east.get("points") if lr_east else PackedVector3Array()
	check(u_pts.size() >= 2 and e_pts.size() >= 2 and absf(u_pts[0].y - e_pts[0].y) < 0.1,
		"SongDungNham_Thuong & SongDungNham_Dong share identical surface Y (u=%.2f, e=%.2f)" % [u_pts[0].y if u_pts.size() > 0 else -1.0, e_pts[0].y if e_pts.size() > 0 else -1.0])
	var health := foxy.get_node_or_null("Health")
	if health != null:
		var hp_alp_before: int = int(health.get("hp"))
		foxy.velocity = Vector3.ZERO
		foxy.global_position = Vector3(53.0, 51.2, -96.0)
		await frames(6)
		check(int(health.get("hp")) == hp_alp_before and foxy.global_position.distance_to(Vector3(53.0, 51.2, -96.0)) < 1.0,
			"AlpineExit_Terrace (Portal_Crystal2_East arrival) is safe from LavaHazardZone_Upper (hp=%d/%d, pos=%s)" % [int(health.get("hp")), hp_alp_before, str(foxy.global_position)])
	if khe_hz != null and health != null:
		var hp_before: int = int(health.get("hp"))
		khe_hz.call("trigger_burn", foxy)
		await frames(4)
		var hp_after: int = int(health.get("hp"))
		check(hp_after < hp_before, "LavaHazardZone_KheLoRen deals damage (%d -> %d)" % [hp_before, hp_after])
		check(foxy.global_position.distance_to(Vector3(35.0, 71.0, -146.0)) < 2.0, "LavaHazardZone_KheLoRen returns player to Summit Arena edge (y≈71m)")
	if meteor_hz != null:
		foxy.global_position = Vector3(12.0, 55.2, -112.0)
		meteor_hz.set("telegraph_time", 0.2)
		var m := meteor_hz.call("force_spawn_meteor", foxy.global_position) as Node3D
		check(m != null, "VolcanicMeteorZone spawns meteor + warning ring")
		await frames(35)
		check(int(meteor_hz.get("last_impact_count")) >= 1, "VolcanicMeteor impacted after telegraph")

	print("=== 6. Kiểm tra 7 Đấu Trường Ngoài Trời, 6 Checkpoint & Cổng Đại Lò Rèn Trên Đỉnh Núi (y=75m) ===")
	var arenas := scene.get_node_or_null("Gameplay/Arenas")
	var arena_count := 0
	if arenas != null:
		for ch in arenas.get_children():
			if ch.name.begins_with("Arena"):
				arena_count += 1
	check(arena_count == 7, "All 7 exterior/summit ArenaEncounters present (got %d)" % arena_count)
	var forge_gate := scene.get_node_or_null(PUZ + "GreatForge") as Node3D
	check(forge_gate != null and forge_gate.global_position.y >= 74.5, "ForgeGate placed at Mountain Summit y>=74.5m (pos=%s)" % [str(forge_gate.global_position) if forge_gate else "null"])
	var final_chest := arenas.get_node_or_null("Chest_CalderaGold") as Node3D if arenas else null
	var a06 := arenas.get_node_or_null("Arena06_SummitClimax") if arenas else null
	var a06_rewards: Array = a06.get("reward_gates") if a06 != null else []
	check(final_chest != null and final_chest.global_position.distance_to(Vector3(80.0, 75.0, -146.0)) < 0.6 and a06_rewards.size() == 1,
		"Chest_CalderaGold on the forecourt (80, -146) and is Arena06's only reward (rewards=%d)" % a06_rewards.size())
	var cps := scene.get_node_or_null("Gameplay/Checkpoints")
	check(cps != null and cps.get_child_count() == 6, "All 6 Checkpoints present (got %d)" % (cps.get_child_count() if cps else 0))
	var cp_lower := cps.get_node_or_null("Checkpoint_LowerQuarry") if cps else null
	if river_hz != null and cp_lower != null and health != null:
		await frames(90)
		health.set("hp", 100)
		foxy.velocity = Vector3.ZERO
		foxy.global_position = Vector3(1.0, 13.15, 86.0)
		await frames(6)
		check(foxy.global_position.distance_to(Vector3(1.0, 13.15, 86.0)) < 1.0 and int(health.get("hp")) == 100,
			"Bridge_LowerGorge above SongNuiXanh is safe from WaterHazardZone_SongNuiXanh")
		foxy.velocity = Vector3.ZERO
		foxy.global_position = Vector3(1.0, 12.1, 92.0)
		await frames(8)
		var cp_lower_rp: Vector3 = cp_lower.call("get_respawn_position")
		check(foxy.global_position.distance_to(cp_lower_rp) < 1.5,
			"Touching SongNuiXanh water teleports Foxy to nearest checkpoint Checkpoint_LowerQuarry (pos=%s, cp=%s)" % [str(foxy.global_position), str(cp_lower_rp)])
		await frames(30)
		var gorge_hz := scene.get_node_or_null("Gameplay/Hazards/GorgeReturnZone")
		check(int(river_hz.get("damage_amount")) == 0 and gorge_hz != null and int(gorge_hz.get("damage_amount")) == 0,
			"SongNuiXanh water and GorgeReturnZone deal no damage")
		# Chân Núi ngay phía nam sống đá ngăn hố cột đổ: đứng đó không bị dịch chuyển
		foxy.velocity = Vector3.ZERO
		foxy.global_position = Vector3(-35.0, 7.2, 104.0)
		await frames(30)
		check(foxy.global_position.distance_to(Vector3(-35.0, 7.0, 104.0)) < 1.5, "Base ground South of the pit ridge does not teleport Foxy (pos=%s)" % str(foxy.global_position))
		# Trong khung hai hố sương, mọi chỗ đi được quanh đó (tầng 29 / 31 m, cầu, thềm) nằm trên vùng rơi
		for stand: Vector3 in [Vector3(1.0, 29.1, -8.0), Vector3(12.5, 29.4, -5.0), Vector3(22.0, 29.6, -1.0), Vector3(28.0, 31.1, 5.0), Vector3(50.0, 31.1, -5.0), Vector3(59.0, 31.1, -6.0), Vector3(77.5, 31.1, -5.0)]:
			foxy.velocity = Vector3.ZERO
			foxy.global_position = stand
			await frames(30)
			check(Vector2(foxy.global_position.x - stand.x, foxy.global_position.z - stand.z).length() < 1.0 and absf(foxy.global_position.y - stand.y) < 1.5,
				"Standing near the mist pits at %s is safe (pos=%s)" % [str(stand), str(foxy.global_position)])
		# Rơi xuống đáy khe núi cạn: về checkpoint gần nhất, không mất máu (kể cả máu rơi cao)
		# (rơi khỏi miệng hố một đoạn ngắn là về, kể cả ở góc xa của hố – không rơi tới đáy y 17)
		var cp_mid: Node3D = cps.get_node("Checkpoint_MidMountain")
		# Các mục trước đã đi qua nhiều checkpoint → đặt lại: mới chạm mỗi trạm Lưng Núi
		for cp_n in root.get_tree().get_nodes_in_group("checkpoint"):
			cp_n.set("activated", cp_n == cp_mid)
		# Trạm này nằm cạnh bãi quái Arena02: cho quái đứng im, chỉ đo máu mất do rơi
		arenas.process_mode = Node.PROCESS_MODE_DISABLED
		health.set("hp", 100)
		for drop: Vector3 in [Vector3(68.0, 31.5, 4.0), Vector3(12.0, 29.5, -14.0), Vector3(20.0, 29.5, -40.0), Vector3(8.0, 29.5, 8.0), Vector3(60.0, 31.5, -30.0), Vector3(60.0, 31.5, 16.0),
				Vector3(-33.0, 13.5, 89.0), Vector3(-62.0, 13.5, 66.0), Vector3(-24.0, 13.5, 66.0), Vector3(-44.0, 13.5, 93.5)]:
			var low_y := drop.y
			foxy.velocity = Vector3.ZERO
			foxy.global_position = drop
			var near_cp := INF
			var min_hp := 100
			for _f in 120:
				await physics_frame
				min_hp = mini(min_hp, int(health.get("hp")))
				low_y = minf(low_y, foxy.global_position.y)
			near_cp = foxy.global_position.distance_to(cp_mid.call("get_respawn_position"))
			check(low_y > drop.y - 4.0, "Mist pit at %s catches Foxy after a short fall (fell %.1f m)" % [str(drop), drop.y - low_y])
			check(near_cp < 1.5 and foxy.is_on_floor() and min_hp == 100,
				"Falling into the dry gorge at %s returns Foxy to a checkpoint without HP loss (pos=%s, hp=%d)" % [str(drop), str(foxy.global_position), min_hp])
		# Vách nam đã cắt thấp (SOUTH_CUTS): camera ở trên mặt đất ≥ 2 m, không gì che Foxy, và gờ đá có tường chặn (không nhảy ra sườn núi)
		var terr: Node3D = scene.get_node("Terrain")
		for stand: Vector3 in [Vector3(-12.0, 29.1, 5.0), Vector3(-30.0, 29.4, 10.5), Vector3(-1.0, 29.1, 2.0), Vector3(31.0, 31.3, 8.0), Vector3(43.0, 31.9, 13.0), Vector3(50.0, 31.2, 8.0), Vector3(84.0, 31.2, 9.0),
				# Các tầng khác (y = 0: lấy theo mặt đất): Thiên Thạch, Chân Núi, sân Mỏ 1, sân Vách Giữa, dốc Mỏ Dung Nham, Tiền Sảnh
				Vector3(13.0, 0.0, -103.0), Vector3(-32.0, 0.0, 121.0), Vector3(29.0, 0.0, 62.0), Vector3(18.0, 0.0, 62.0),
				Vector3(44.0, 0.0, -106.0), Vector3(-10.0, 0.0, -112.0), Vector3(-6.0, 0.0, -140.0)]:
			if stand.y == 0.0:
				stand.y = float(terr.call("height_at", stand.x, stand.z)) + 0.15
			foxy.velocity = Vector3.ZERO
			foxy.global_position = stand
			await frames(20)
			var eye := foxy.global_position + Vector3(0.0, 16.2, 12.9)
			var head := foxy.global_position + Vector3(0.0, 1.0, 0.0)
			var clear := INF
			for t in 26:
				var pt := head.lerp(eye, (t + 1) / 26.0)
				clear = minf(clear, pt.y - float(terr.call("height_at", pt.x, pt.z)))
			var eye_gap := eye.y - float(terr.call("height_at", eye.x, eye.z))
			check(eye_gap >= 2.0 and clear > 0.0, "Camera stays out of the South cliff at %s (gap %.1f m, sightline %.1f m)" % [str(stand), eye_gap, clear])
			# Tầm nhảy tối đa: nhấc lên 3 m rồi đẩy thẳng về Nam 12 m – phải bị chặn trong khu đi được
			foxy.global_position += Vector3(0.0, 3.0, 0.0)
			var hit := foxy.move_and_collide(Vector3(0.0, 0.0, 12.0), true)
			check(hit != null and str((hit.get_collider() as Node).name) in ["PlayAreaBoundary", "TerrainBody"], "South rim blocks jumping onto the mountain side at %s (hit %s)" % [str(stand), str((hit.get_collider() as Node).name) if hit else "-"])
		# Cửa ra Mỏ 1: khối đá sau vòm nối liền vào sườn núi (SOUTH_SPURS), vẫn thấp hơn tia nhìn khi đứng trước cửa
		var spur_ok := true
		var spur_clear := INF
		for sz in range(10, 31):
			var sy := float(terr.call("height_at", -20.0, sz))
			if is_nan(sy):
				break   # ra khỏi tầm camera: địa hình đã bỏ
			spur_ok = spur_ok and sy > 34.5 and sy >= float(terr.call("height_at", -20.0, sz - 1.0)) - 1.0
			spur_clear = minf(spur_clear, 30.0 + (sz - 3.0) * 16.2 / 12.9 - sy)
		check(spur_ok and spur_clear > 0.0, "Mine 1 North exit mound runs into the mountain side and stays below the sightline (%.1f m)" % spur_clear)
		# Tường vô hình quanh vùng chơi: từ mép bãi nhấc lên 3 m (đỉnh cú nhảy) đẩy ra ngoài `far` m phải bị chặn
		var bound := scene.find_child("PlayAreaBoundary", true, false) as StaticBody3D
		check(bound != null and bound.is_in_group("bullet_pass_through"), "PlayAreaBoundary exists and lets bullets through")
		for c: Array in [
				[Vector3(88.0, 0.0, -5.0), Vector3.RIGHT, 14.0, "Secret02 bank across the lava"],
				[Vector3(86.0, 0.0, 10.0), Vector3(0.6, 0.0, 0.8), 14.0, "Secret02 bank South end"],
				[Vector3(86.0, 0.0, -20.0), Vector3.FORWARD, 14.0, "Secret02 bank North end"],
				[Vector3(-23.0, 0.0, 137.0), Vector3.LEFT, 14.0, "mountain base West"],
				[Vector3(28.0, 0.0, 162.0), Vector3.RIGHT, 20.0, "mountain base East"],
				[Vector3(23.5, 0.0, 66.5), Vector3.RIGHT, 8.0, "Mine 1 corridor East"],
				[Vector3(23.5, 0.0, 66.5), Vector3.LEFT, 8.0, "Mine 1 corridor West"],
				[Vector3(-45.0, 0.0, -117.0), Vector3.LEFT, 16.0, "meteor field West"],
				[Vector3(80.0, 0.0, -100.0), Vector3.RIGHT, 24.0, "magma mine yard across the lava"]]:
			var at: Vector3 = c[0]
			at.y = float(terr.call("height_at", at.x, at.z)) + 3.1
			foxy.velocity = Vector3.ZERO
			foxy.global_position = at
			var wall_hit := foxy.move_and_collide((c[1] as Vector3) * float(c[2]), true)
			check(wall_hit != null and str((wall_hit.get_collider() as Node).name) in ["PlayAreaBoundary", "TerrainBody"],
				"Invisible wall closes: %s (hit %s)" % [c[3], str((wall_hit.get_collider() as Node).name) if wall_hit else "-"])
		# Nhảy thật hết tầm từ bờ Secret02 qua dung nham: không sang được bờ ngoài bản đồ
		var lava_cross := await _best_jump_crosses(Vector3(88.2, 31.0, -5.0), "right", Vector3.RIGHT, 11.8, 4.5)
		check(not lava_cross, "Longest real jump cannot land on the bank outside the map at Secret02")
		# Khe có cầu / hố sương không có tường: từ mép bờ này sang bờ kia thông suốt
		for g: Array in [[Vector3(-47.5, 16.5, 75.0), Vector3(0.0, 0.0, -14.0)], [Vector3(60.8, 34.2, -1.5), Vector3(14.0, 0.0, 0.0)]]:
			foxy.global_position = g[0]
			var gap_hit := foxy.move_and_collide(g[1], true)
			check(gap_hit == null or gap_hit.get_collider() != bound, "No invisible wall over the bridged gap at %s" % str(g[0]))
		# Sông Dung Nham Thượng rộng 15 m: trụ bazan còn chìm (chưa xong Ấn 2) thì Quạt cũng không bay sang được
		for e: Vector3 in [Vector3(40.4, 55.0, -112.0), Vector3(41.7, 55.0, -121.0), Vector3(39.9, 55.1, -105.0)]:
			var river_cross := await _best_jump_crosses(e, "left", Vector3.LEFT, 14.4, 2.5)
			check(not river_cross, "Upper lava river cannot be jumped before Seal 2 at z=%.0f" % e.z)
		# Cả mặt sông đã nới đều nằm trong vùng bỏng
		for q: Vector2 in [Vector2(26.5, -112.0), Vector2(39.4, -112.0), Vector2(27.6, -122.0), Vector2(33.0, -92.0), Vector2(36.0, -86.0), Vector2(50.0, -74.0), Vector2(66.0, -85.0)]:
			health.set("hp", 100)
			health.set("_invuln", 0.0)
			foxy.velocity = Vector3.ZERO
			foxy.global_position = Vector3(q.x, 55.5, q.y)
			await frames(70)   # dài hơn `burn_cooldown` để điểm sau không rơi vào lúc hồi
			check(int(health.get("hp")) < 100 and foxy.global_position.distance_to(Vector3(q.x, foxy.global_position.y, q.y)) > 2.0,
				"Falling into the widened upper river at %s burns and returns Foxy (hp=%d, pos=%s)" % [str(q), int(health.get("hp")), str(foxy.global_position)])
		health.set("hp", 100)
		# Khe cột đổ đã thành hố kín: từ Chân Núi nhảy lên phía Bắc bị sống đá chặn, không vào hố được
		for wx: float in [-46.0, -42.0, -38.0, -34.0, -31.5]:
			foxy.velocity = Vector3.ZERO
			foxy.global_position = Vector3(wx, float(terr.call("height_at", wx, 104.0)) + 3.4, 104.0)
			var ridge_hit := foxy.move_and_collide(Vector3(0.0, 0.0, -8.0), true)
			check(ridge_hit != null, "Rock ridge separates the topple pit from the base at x=%.1f" % wx)
		# Rơi cao mất máu, kể cả khi lướt trên không giữa chừng (lướt từng xóa độ cao đã rơi)
		for with_dash: bool in [false, true]:
			foxy.velocity = Vector3.ZERO
			health.set("hp", 100)
			health.set("_invuln", 0.0)
			foxy.global_position = Vector3(-16.0, 23.2, 88.0)
			for f_i in 120:
				if with_dash and f_i == 20:
					Input.action_press("dash")
				elif f_i == 24:
					Input.action_release("dash")
				await physics_frame
			check(int(health.get("hp")) == 85, "Falling 10 m costs 15 HP (air dash=%s, hp=%d)" % [str(with_dash), int(health.get("hp"))])
		arenas.process_mode = Node.PROCESS_MODE_INHERIT

	print("\n=== TỔNG KẾT MOUNTAIN REGION: %d PASS / %d FAIL ===" % [passes, failures.size()])
	var had_failures := not failures.is_empty()
	if had_failures:
		print("FAILED: ", failures)
	if is_instance_valid(scene):
		scene.queue_free()
		await frames(2)
	var sm := root.get_node_or_null("SaveManager")
	if sm != null and sm.has_method("set_value"):
		sm.call("set_value", "progress_world", "cleared_nodes", _saved_cleared_nodes)
		sm.call("set_value", "resume", "checkpoint", _saved_resume_cp)
	quit(1 if had_failures else 0)




# =====================================================================
# 3 Ấn Ký ngoài trời, cổng Mỏ 1, xưởng rèn đổ nát, vách phong ấn Cổng Đại Lò Rèn
# =====================================================================

const SEAL_STAKES := [
	"Gameplay/MainPuzzles/Seal1_Site/Seal1_Stake_",
	"Gameplay/MainPuzzles/Seal2_Stake_",
	"Gameplay/MainPuzzles/Seal3_Stake_",
]


func _stakes(cluster: int) -> Array[Node3D]:
	var out: Array[Node3D] = []
	for suffix in ["A", "B", "C"]:
		var n := scene.get_node_or_null(SEAL_STAKES[cluster] + suffix) as Node3D
		if n != null:
			out.append(n)
	return out


func _centroid(nodes: Array[Node3D]) -> Vector3:
	var sum := Vector3.ZERO
	for n in nodes:
		sum += n.global_position
	return sum / maxf(1.0, float(nodes.size()))


func _ground_y(x: float, z: float) -> float:
	return tdata.height_at(x, z) if tdata != null else 0.0


func _ray_hit(from: Vector3, to: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.collide_with_areas = false
	q.collide_with_bodies = true
	# Tia bắt đầu ngay trên mặt / trong khối tháp (dày đúng 4 m) vẫn tính là bị chặn.
	q.hit_from_inside = true
	return scene.get_world_3d().direct_space_state.intersect_ray(q)


## Đặt Foxy để tâm cú đập Búa tụ lực (trước mặt 1,1 m) rơi đúng `center`, quay về hướng `dir`, đập ngay.
func _slam_at(center: Vector3, dir: Vector3) -> void:
	foxy.switch_weapon(Foxy3D.WEAPON_HAMMER)
	await frames(2)
	dir.y = 0.0
	dir = dir.normalized()
	foxy.velocity = Vector3.ZERO
	foxy.visual_root.rotation.y = atan2(dir.x, dir.z)
	var p := center - foxy.forward() * 1.1
	foxy.global_position = Vector3(p.x, _ground_y(p.x, p.z) + 0.1, p.z)
	foxy.hammer_knockup_slam(4.2, 10.0, 0.0, false, Color(0.25, 0.95, 0.45), 1)
	await frames(25)


func _latched(nodes: Array[Node3D]) -> bool:
	if nodes.size() != 3:
		return false
	for n in nodes:
		if not bool(n.get("is_latched")):
			return false
	return true


## Đầu dò Foxy3D thật: đặt ở `start` (XZ, trên mặt đất), giữ phím di chuyển theo `dir` (XZ) tối đa `seconds` s
## (60 khung / s), nhảy mỗi `jump_every` khung (0 = không nhảy). `stop(pos)` true → dừng sớm. Trả vị trí cuối.
func _walk_probe(start: Vector2, dir: Vector2, seconds: float, stop: Callable = Callable(), jump_every: int = 0) -> Vector3:
	var health := foxy.get_node_or_null("Health")
	if health != null:
		health.set("hp", 100)
	foxy.knockback_timer = 0.0
	foxy.velocity = Vector3.ZERO
	if foxy.fsm != null and foxy.fsm.states.has("idle"):
		foxy.fsm.change_state(foxy.fsm.states.idle)
	foxy.global_position = Vector3(start.x, _ground_y(start.x, start.y) + 0.1, start.y)
	await frames(4)
	var d := dir.normalized()
	var acts: Array = []
	if d.x > 0.01:
		acts.append(["right", d.x])
	elif d.x < -0.01:
		acts.append(["left", -d.x])
	if d.y > 0.01:
		acts.append(["down", d.y])
	elif d.y < -0.01:
		acts.append(["up", -d.y])
	for a: Array in acts:
		Input.action_press(String(a[0]), float(a[1]))
	for f in int(seconds * 60.0):
		await physics_frame
		if jump_every > 0:
			if f % jump_every == 0:
				Input.action_press("jump")
			elif f % jump_every == 6:
				Input.action_release("jump")
		if stop.is_valid() and bool(stop.call(foxy.global_position)):
			break
	for a: Array in acts:
		Input.action_release(String(a[0]))
	Input.action_release("jump")
	await frames(2)
	return foxy.global_position


func t_region_nodes() -> void:
	print("--- t_region_nodes ---")
	var missing: Array[String] = []
	var paths: Array[String] = [
		SEAL1 + "AncientTree", SEAL1 + "HollowVines",
		PUZ + "AshHeap", PUZ + "ChainBell", PUZ + "GreatForge",
		PUZ + "Mine1Gate", PUZ + "SealDirector", PUZ + "ForgeRuins",
	]
	for c in 3:
		for suffix in ["A", "B", "C"]:
			paths.append(SEAL_STAKES[c] + suffix)
	for p in paths:
		if scene.get_node_or_null(p) == null:
			missing.append(p)
	check(missing.is_empty(), "Seal sites, 9 stakes, covers, ForgeGate(+walls), Mine1Gate, ForgeRuins & SealDirector exist (missing=%s)" % str(missing))
	var leftovers: Array[String] = []
	for nm in ["GrandCalderaGate", "ForgeResStake_1", "CrystalSealRelay", "MagmaSealRelay", "MountainBossPortal", "Hint_HoldResonanceSE",
			"Hint_GrandGate", "Mine1ApproachBoulder", "MagmaMineDoor", "SealAltar", "Hint_SealAltar", "MountainShadowBoss"]:
		if scene.find_child(nm, true, false) != null:
			leftovers.append(nm)
	check(leftovers.is_empty(), "Old seal system removed (GrandCalderaGate, relays, Mine1ApproachBoulder, MagmaMineDoor, SealAltar, Hint_SealAltar...) (left=%s)" % str(leftovers))
	var hub_hint := scene.get_node_or_null("Gameplay/HintStones/Hint_HubHammer")
	check(hub_hint != null and String(hub_hint.get("text")) == "Chân Núi Thông Đá: Nhấn [4] cầm Búa. Thắp 3 Ấn Ký trên núi để phá phong ấn và mở Cổng Đại Lò Rèn!"
		and scene.get_node_or_null("Gameplay/HintStones/Hint_LavaParkour") != null,
		"Hint_HubHammer text kept, Hint_LavaParkour kept")
	# Nối dây: cọc A có vật che, cụm khóa chung, bộ điều phối trỏ đúng chỗ
	var wiring_ok := true
	var covers := [SEAL1 + "HollowVines", PUZ + "AshHeap", PUZ + "ChainBell"]
	for c in 3:
		var ss := _stakes(c)
		if ss.size() != 3:
			wiring_ok = false
			continue
		var cov := ss[0].get_node_or_null(ss[0].get("cover_source") as NodePath)
		if cov == null or cov != scene.get_node_or_null(covers[c]):
			wiring_ok = false
			print("  Bad cover_source on ", ss[0].name)
		for s in ss:
			if (s.get("latch_partners") as Array).size() != 2 or absf(float(s.get("reset_time")) - 6.0) > 0.01:
				wiring_ok = false
				print("  Bad latch_partners / reset_time on ", s.name)
	var director := scene.get_node_or_null(PUZ + "SealDirector")
	var gate := scene.get_node_or_null(PUZ + "GreatForge")
	if director != null:
		var seals: Array = director.get("seals")
		var reveals: Array = director.get("reveals")
		var want_seals := [_stakes(0)[0] if _stakes(0).size() > 0 else null, _stakes(1)[0] if _stakes(1).size() > 0 else null, _stakes(2)[0] if _stakes(2).size() > 0 else null]
		var want_reveals := [scene.get_node_or_null(PUZ + "Mine1Gate"), scene.get_node_or_null("SteppingStones")]
		if seals.size() != 3 or reveals.size() != 2:
			wiring_ok = false
			print("  Bad SealDirector sizes seals=%d reveals=%d" % [seals.size(), reveals.size()])
		else:
			for i in 3:
				if director.get_node_or_null(seals[i]) != want_seals[i]:
					wiring_ok = false
					print("  Bad SealDirector seal at index ", i)
			for i in 2:
				if want_reveals[i] == null or director.get_node_or_null(reveals[i]) != want_reveals[i]:
					wiring_ok = false
					print("  Bad SealDirector reveal at index ", i)
		if director.get_node_or_null(director.get("forge_gate") as NodePath) != gate or "altar" in director:
			wiring_ok = false
			print("  Bad SealDirector forge_gate / leftover altar")
	else:
		wiring_ok = false
	var stones := scene.get_node_or_null("SteppingStones")
	check(wiring_ok and stones != null and stones.has_method("reveal"),
		"Stake A of each cluster uses its cover, clusters latch together (reset 6s), SealDirector reveals = [Mine1Gate, SteppingStones], forge_gate = ForgeGate")
	check(gate != null and gate.get_node_or_null("SealSlab") != null and gate.has_method("set_seal_lit"),
		"ForgeGate carries its SealSlab (3-disc seal)")
	var m1 := scene.get_node_or_null(PUZ + "Mine1Gate") as Node3D
	check(m1 != null and Vector2(m1.global_position.x - L.MINE1_GATE_POS.x, m1.global_position.z - L.MINE1_GATE_POS.y).length() <= 0.5
		and (m1.get("sources") as Array).is_empty() and not bool(m1.get("announce")) and m1.has_method("reveal"),
		"Mine1Gate (rune gate, no sources, announce off) at MINE1_GATE_POS (pos=%s)" % [str(m1.global_position) if m1 else "null"])
	var m1_hint := scene.find_child("Hint_Mine1Gate", true, false) as Node3D
	var hint_d := INF
	if m1_hint != null and m1 != null:
		hint_d = Vector2(m1_hint.global_position.x - m1.global_position.x, m1_hint.global_position.z - m1.global_position.z).length()
	check(m1_hint != null and hint_d <= 6.0 and m1_hint.global_position.z > m1.global_position.z + 2.0
		and String(m1_hint.get("text")).contains("Ấn Ký"),
		"Hint_Mine1Gate stone within 6 m South of Mine1Gate, mentions Ấn Ký (dist=%.2f)" % hint_d)


func t_cluster_reach() -> void:
	print("--- t_cluster_reach ---")
	var reach_ok := true
	for c in 3:
		var ss := _stakes(c)
		if ss.size() != 3:
			reach_ok = false
			continue
		var ctr := _centroid(ss)
		for s in ss:
			var d := Vector2(s.global_position.x - ctr.x, s.global_position.z - ctr.z).length()
			if d > 3.5:
				reach_ok = false
				print("  %s is %.2fm from cluster center" % [s.name, d])
	check(reach_ok, "Each cluster's 3 stakes lie within 3.5m of the cluster center (one 4.2m hold slam hits all)")
	var tree := scene.get_node_or_null(SEAL1 + "AncientTree") as CollisionObject3D
	var overlap: Array[String] = []
	var floating: Array[String] = []
	var space := scene.get_world_3d().direct_space_state
	for c in 3:
		for s in _stakes(c):
			var q := PhysicsShapeQueryParameters3D.new()
			var box := BoxShape3D.new()
			box.size = Vector3(1.2, 1.8, 1.2)
			q.shape = box
			q.transform = Transform3D(s.global_transform.basis.orthonormalized(), s.global_position + Vector3(0.0, 1.0, 0.0))
			var ex: Array[RID] = [(s as CollisionObject3D).get_rid()]
			ex.append_array(ForestTerrain.query_exclude())
			q.exclude = ex
			for hit in space.intersect_shape(q, 64):
				if tree != null and hit.get("collider") == tree:
					overlap.append(String(s.name))
					break
			var gy := _ground_y(s.global_position.x, s.global_position.z)
			if s.global_position.y - gy > 0.3 or s.global_position.y - gy < -0.5:
				floating.append("%s(dy=%.2f)" % [s.name, s.global_position.y - gy])
	check(tree != null and overlap.is_empty(), "No resonance stake overlaps the AncientTree trunk / roots (overlap=%s)" % str(overlap))
	check(floating.is_empty(), "All 9 stakes sit on the ground (bad=%s)" % str(floating))


## Ấn 1 ở Bãi Khai Đá Đông (ngoài lõi đấu trường, cây phía Bắc cụm), Ấn 2 ở chỗ Ấn 1 cũ (tro che cọc A).
func t_seal_sites() -> void:
	print("--- t_seal_sites ---")
	var c1 := _stakes(0)
	var tree := scene.get_node_or_null(SEAL1 + "AncientTree") as Node3D
	if c1.size() == 3 and tree != null:
		var ctr := _centroid(c1)
		var e := Vector2((ctr.x - 22.0) / 13.5, (ctr.z - 82.0) / 10.5).length()
		var d_arena := Vector2(ctr.x - 22.0, ctr.z - 82.0).length()
		check(e <= 1.0 and d_arena > 9.8,
			"Seal 1 cluster inside EastQuarry_Approach ellipse, outside Arena01B core (ellipse=%.2f, d_arena=%.2fm, ctr=%s)" % [e, d_arena, str(ctr)])
		check(tree.global_position.z < ctr.z - 2.0, "Seal 1 AncientTree stands North of the cluster (tree z=%.2f, cluster z=%.2f)" % [tree.global_position.z, ctr.z])
		var ys: Array[float] = []
		for s in c1:
			ys.append(s.global_position.y)
		check(ys.max() - ys.min() <= 0.6, "Seal 1 stakes at the same level (spread=%.2fm)" % (ys.max() - ys.min()))
	else:
		check(false, "t_seal_sites: Seal 1 cluster + tree present")
	var c2 := _stakes(1)
	var far: Array[String] = []
	for s in c2:
		var d := Vector2(s.global_position.x - L.SEAL2_CENTER.x, s.global_position.z - L.SEAL2_CENTER.y).length()
		if d > 3.5:
			far.append("%s(%.2f)" % [s.name, d])
	check(c2.size() == 3 and far.is_empty(), "Seal 2 stakes within 3.5m of SEAL2_CENTER %s (far=%s)" % [str(L.SEAL2_CENTER), str(far)])
	var ash := scene.get_node_or_null(PUZ + "AshHeap") as Node3D
	check(ash != null and c2.size() == 3 and Vector2(ash.global_position.x - c2[0].global_position.x, ash.global_position.z - c2[0].global_position.z).length() < 0.3
		and c2[0].get_node_or_null(c2[0].get("cover_source") as NodePath) == ash,
		"AshHeap covers Seal2_Stake_A")


## Cổng Mỏ 1 đóng: Foxy đi (và nhảy) thẳng Bắc từ (22, 76) vào họng dốc → bị chặn trước cổng.
func t_mine1_gate_closed() -> void:
	print("--- t_mine1_gate_closed ---")
	var m1 := scene.get_node_or_null(PUZ + "Mine1Gate") as Node3D
	if m1 == null or foxy == null:
		check(false, "t_mine1_gate_closed: Mine1Gate + Foxy present")
		return
	check(not bool(m1.get("is_open")), "Mine1Gate starts closed")
	var end := await _walk_probe(Vector2(22.0, 76.0), Vector2(0.0, -1.0), 6.0, Callable(), 40)
	check(end.z > 66.0, "Closed Mine1Gate stops a real Foxy walking + jumping North from (22, 76) (end=%s)" % str(end))


## Cổng Mỏ 1 mở (sau Ấn 1 / `reveal(true)`): Foxy đi thẳng Bắc tới Sân Cửa Mỏ 1 (z ≤ 61).
func t_mine1_gate_open() -> void:
	print("--- t_mine1_gate_open ---")
	var m1 := scene.get_node_or_null(PUZ + "Mine1Gate") as Node3D
	if m1 == null or foxy == null:
		check(false, "t_mine1_gate_open: Mine1Gate + Foxy present")
		return
	m1.call("reveal", true)
	await frames(3)
	var portal := scene.get_node_or_null("Gameplay/CavePortals/Portal_Mine1_South")
	var was_enabled := bool(portal.get("enabled")) if portal != null else false
	if portal != null:
		portal.set("enabled", false)
	var end := await _walk_probe(Vector2(22.0, 76.0), Vector2(0.0, -1.0), 6.0, func(p: Vector3) -> bool: return p.z <= 61.0)
	if portal != null:
		portal.set("enabled", was_enabled)
	check(bool(m1.get("is_open")) and end.z <= 61.0, "Open Mine1Gate lets a real Foxy walk North from (22, 76) to Sân Cửa Mỏ 1 (end=%s)" % str(end))


## Lối vào Mỏ Dung Nham luôn mở: Foxy đi từ trước sân qua chỗ cửa đá cũ (−30; −123) vào tới cổng hang.
func t_magma_mouth_open() -> void:
	print("--- t_magma_mouth_open ---")
	var portal := scene.get_node_or_null("Gameplay/CavePortals/Portal_Magma3_South") as Node3D
	if portal == null or foxy == null:
		check(false, "t_magma_mouth_open: Portal_Magma3_South + Foxy present")
		return
	var old_door := Vector2(-30.0, -123.0)
	var pxz := Vector2(portal.global_position.x, portal.global_position.z)
	# Bắt đầu cách cổng hang 6,5 m về phía ngoài, trên đường thẳng qua chỗ cửa cũ
	var dir := (pxz - old_door).normalized()
	var start := pxz - dir * 6.5
	var was_enabled := bool(portal.get("enabled"))
	portal.set("enabled", false)
	# Dừng khi đã đi QUA chỗ cửa cũ 0,6 m (cửa cũ cách cổng hang 2 m – tới trong 3 m chưa chắc đã qua cửa)
	var past := func(p: Vector3) -> bool: return (Vector2(p.x, p.z) - old_door).dot(dir) >= 0.6
	var end := await _walk_probe(start, dir, 4.0, past)
	portal.set("enabled", was_enabled)
	var d := Vector2(end.x - pxz.x, end.z - pxz.y).length()
	var crossed := (Vector2(end.x, end.z) - old_door).dot(dir)
	check(d <= 3.0 and crossed >= 0.6,
		"Magma mine mouth is open: real Foxy walks through old door spot (-30, -123) to within 3m of Portal_Magma3_South (d=%.2f, past_door=%.2f, end=%s)" % [d, crossed, str(end)])


## Đồ trang trí xưởng rèn đổ nát quanh sân Ấn 3.
func t_forge_ruins() -> void:
	print("--- t_forge_ruins ---")
	var grp := scene.get_node_or_null(PUZ + "ForgeRuins")
	if grp == null:
		check(false, "t_forge_ruins: ForgeRuins group present")
		return
	var c3 := Vector2(L.SEAL3_CENTER.x, L.SEAL3_CENTER.y)
	var entry := Vector2.ZERO
	for p: Array in L.PATHS:
		if String(p[0]) == "Path_Summit_Forecourt":
			var pts: Array = p[3]
			entry = Vector2(float(pts[0][0]), float(pts[0][1]))
	var kinds := {}
	var too_close: Array[String] = []
	var tall_south: Array[String] = []
	var on_line: Array[String] = []
	var bad_ground: Array[String] = []
	var count := 0
	for ch in grp.get_children():
		var n := ch as Node3D
		if n == null:
			continue
		count += 1
		var k := String(n.get("kind"))
		kinds[k] = true
		var xz := Vector2(n.global_position.x, n.global_position.z)
		if xz.distance_to(c3) < 4.2:
			too_close.append(String(n.name))
		if k in TALL_RUINS and xz.y > c3.y - 4.0:
			tall_south.append(String(n.name))
		var on_seg := Geometry2D.get_closest_point_to_segment(xz, entry, c3)
		if xz.distance_to(on_seg) < 1.5:
			on_line.append(String(n.name))
		if absf(n.global_position.y - _ground_y(xz.x, xz.y)) > 0.3:
			bad_ground.append(String(n.name))
		if not n.is_in_group("xray_ignore") or n.get_node_or_null("Visual") == null:
			bad_ground.append(String(n.name) + "(no visual / xray)")
	var all_kinds := true
	for k in RUIN_KINDS:
		if not kinds.has(k):
			all_kinds = false
	check(count >= 9 and all_kinds, "ForgeRuins has >= 9 props covering all 7 kinds (count=%d, kinds=%s)" % [count, str(kinds.keys())])
	check(too_close.is_empty(), "No forge ruin within 4.2m of SEAL3_CENTER (bad=%s)" % str(too_close))
	check(tall_south.is_empty(), "Tall ruins (banner / chain_post / weapon_rack / cold_hearth) stand North (z <= SEAL3.z - 4) (bad=%s)" % str(tall_south))
	check(on_line.is_empty(), "No forge ruin within 1.5m of the walk line courtyard entry %s -> cluster center (bad=%s)" % [str(entry), str(on_line)])
	check(bad_ground.is_empty(), "Forge ruins grounded, built and in xray_ignore (bad=%s)" % str(bad_ground))


## Cổng nằm trong mặt tiền Đại Lò Rèn: đứng trên chiếu nghỉ, không nhô ra sân, hai bên là thân lò (không có tường vô hình)
func t_forge_gate_sealed() -> void:
	print("--- t_forge_gate_sealed ---")
	var gate := scene.get_node_or_null(PUZ + "GreatForge") as Node3D
	check(gate != null and not bool(gate.get("is_open")), "ForgeGate starts locked")
	if gate == null:
		return
	var gt: Transform3D = gate.call("gate_transform")
	var g := gt.origin
	check(gt.basis.z.z > 0.99, "Great Forge faces South, towards the forecourt (front=%s)" % str(gt.basis.z))
	var forges := 0
	for n in scene.find_children("*", "Node3D", true, false):
		if n.scene_file_path.contains("forge_citadel") or n.scene_file_path.contains("forge_gate"):
			forges += 1
	check(forges == 1 and gate.scene_file_path.ends_with("caldera_forge_citadel.tscn"), "Great Forge and its gate are one object (got %d)" % forges)
	var body := gate.get_node_or_null("Model/CalderaForgeCitadel") as MeshInstance3D
	var ground := _ground_y(g.x, g.z + 12.0)
	check(body != null and absf(g.y - 2.4 - ground) < 0.1, "Great Forge stands on the forecourt (base %.2f, ground %.2f)" % [g.y - 2.4, ground])
	var low := INF
	for d: Node3D in [gate.get_node("Model/DoorLeft"), gate.get_node("Model/DoorRight")]:
		var mi := d.get_node("Mesh") as MeshInstance3D
		low = minf(low, (mi.global_transform * mi.get_aabb()).position.y)
	var floor_hit := _ray_hit(Vector3(g.x, g.y + 3.0, g.z + 1.8), Vector3(g.x, g.y - 3.0, g.z + 1.8))
	var floor_y: float = floor_hit["position"].y if not floor_hit.is_empty() else -INF
	check(absf(floor_y - low) < 0.1, "Gate doors reach the landing (doors %.2f, landing %.2f)" % [low, floor_y])
	var gaps: Array[String] = []
	for k in 65:
		var x := 54.0 + k * 0.5
		for dy in [0.5, 1.6]:
			if _ray_hit(Vector3(x, g.y + dy, g.z + 1.6), Vector3(x, g.y + dy, g.z - 1.5)).is_empty():
				gaps.append("x=%.1f/+%.1f" % [x, dy])
	check(gaps.is_empty(), "Locked gate + forge facade are closed from x=54 to 86 (gaps=%s)" % str(gaps))
	var p := await _walk_probe(Vector2(g.x, -146.0), Vector2(0, -1), 4.0)
	check(absf(p.y - g.y) < 0.3 and p.z > g.z and p.z < g.z + 2.5, "Foxy walks up the forge steps to the locked gate (stopped at %s)" % str(p))
	var out: Array[String] = []
	for c: Array in [[57.0, -156.0, -1.0, -1.0], [57.0, -154.0, -1.0, -0.3], [83.0, -156.0, 1.0, -1.0], [83.0, -152.0, 1.0, -0.2]]:
		p = await _walk_probe(Vector2(c[0], c[1]), Vector2(c[2], c[3]), 3.0, Callable(), 50)
		if p.z < g.z - 1.0 or p.y > 80.0 or p.x < 50.0 or p.x > 92.0:
			out.append("%s -> %s" % [str(c), str(p)])
	check(out.is_empty(), "Jumping along both sides of the forge leads nowhere (out=%s)" % str(out))


func _slab_lit(gate: Node) -> int:
	var slab: Node = gate.call("seal_slab") if gate != null and gate.has_method("seal_slab") else null
	return int(slab.call("lit_count")) if slab != null else -1


func t_seal_flow() -> void:
	print("--- t_seal_flow ---")
	if foxy == null:
		check(false, "t_seal_flow needs Foxy")
		return
	foxy.set("camera_focus_enabled", false)
	var vines := scene.get_node_or_null(SEAL1 + "HollowVines") as Node3D
	var ash := scene.get_node_or_null(PUZ + "AshHeap") as Node3D
	var bell := scene.get_node_or_null(PUZ + "ChainBell") as Node3D
	var m1 := scene.get_node_or_null(PUZ + "Mine1Gate") as Node3D
	var gate := scene.get_node_or_null(PUZ + "GreatForge") as Node3D
	var stones := scene.get_node_or_null("SteppingStones") as Node3D
	var site := scene.get_node_or_null(SEAL1.trim_suffix("/")) as Node3D
	var c1 := _stakes(0)
	var c2 := _stakes(1)
	var c3 := _stakes(2)
	if vines == null or ash == null or bell == null or m1 == null or gate == null or stones == null or site == null \
			or c1.size() != 3 or c2.size() != 3 or c3.size() != 3:
		check(false, "t_seal_flow: seal nodes present")
		return

	# --- Ấn 1: dây leo che cọc A → đập Búa chưa khóa được; chém Kiếm 2 nhát → đập Búa tụ lực → cổng Mỏ 1 mở
	var stone_cols: Array[CollisionShape3D] = []
	for cs in stones.find_children("*", "CollisionShape3D", true, false):
		stone_cols.append(cs as CollisionShape3D)
	check(not stone_cols.is_empty() and stone_cols.all(func(cs: CollisionShape3D) -> bool: return cs.disabled),
		"SteppingStones start sunk with collision off (%d shapes)" % stone_cols.size())
	check(not bool(m1.get("is_open")), "Mine1Gate closed before Seal 1")
	var site_fwd := site.global_transform.basis.z.normalized()
	await _slam_at(_centroid(c1), -site_fwd)
	check(not bool(c1[0].get("is_on")) and not _latched(c1), "Seal 1: vines cover stake A – hammer slam cannot latch the cluster")
	foxy.switch_weapon(Foxy3D.WEAPON_SWORD)
	await frames(2)
	var vp := vines.global_position + site_fwd * 1.4
	foxy.velocity = Vector3.ZERO
	foxy.global_position = Vector3(vp.x, _ground_y(vp.x, vp.z) + 0.1, vp.z)
	await frames(2)
	vines.on_tail_hit(foxy.global_position, false)
	vines.on_tail_hit(foxy.global_position, false)
	await frames(2)
	check(bool(vines.get("is_on")), "Seal 1: two Sword hits clear the HollowVines")
	await frames(400) # cọc B, C sáng từ cú đập trước tắt lại (reset 6 s) → kiểm lại từ đầu
	await _slam_at(_centroid(c1), -site_fwd)
	check(_latched(c1), "Seal 1: Hammer hold slam latches all 3 stakes of cluster 1")
	await frames(60)
	check(bool(m1.get("is_open")) and stone_cols.all(func(cs: CollisionShape3D) -> bool: return cs.disabled),
		"Seal 1: Mine1Gate opens, SteppingStones stay sunk")
	check(_slab_lit(gate) == 1 and not bool(gate.get("is_open")), "Seal 1: seal slab shows 1/3, ForgeGate still locked")

	# --- Ấn 2: tro vùi cọc A → Quạt thổi bay → Búa → trụ bazan trồi
	foxy.switch_weapon(Foxy3D.WEAPON_HAMMER)
	await frames(2)
	ash.on_tail_hit(foxy.global_position, false)
	await frames(2)
	check(not bool(ash.get("is_on")), "Seal 2: AshHeap resists Hammer")
	foxy.switch_weapon(Foxy3D.WEAPON_FAN)
	await frames(2)
	ash.on_tail_hit(foxy.global_position, false)
	await frames(4)
	check(bool(ash.get("is_on")), "Seal 2: Fan blows the AshHeap away")
	await _slam_at(_centroid(c2), Vector3(0, 0, -1))
	check(_latched(c2), "Seal 2: Hammer hold slam latches all 3 stakes of cluster 2")
	await frames(150)
	check(stone_cols.all(func(cs: CollisionShape3D) -> bool: return not cs.disabled), "Seal 2: SteppingStones rose and enabled collision")
	# Trụ trồi lên: nhảy thường từng trụ (không lướt) sang được bờ Tây
	foxy.velocity = Vector3.ZERO
	foxy.global_position = Vector3(41.6, 55.2, -111.5)
	await frames(20)
	var hops: Array[Vector3] = []
	for n in ["BasaltSteppingStone_0", "BasaltSteppingStone_1", "BasaltSteppingStone_2"]:
		hops.append((stones.get_node(n) as Node3D).global_position)
	hops.append(Vector3(24.2, 55.0, -111.6))
	var hops_ok := true
	for h: Vector3 in hops:
		var to := Vector3(h.x - foxy.global_position.x, 0.0, h.z - foxy.global_position.z)
		Input.action_press("left", absf(to.normalized().x))
		Input.action_press("down" if to.z > 0.0 else "up", absf(to.normalized().z))
		Input.action_press("jump")
		for f_i in 90:
			await physics_frame
			if f_i == 8:
				Input.action_release("jump")
			if foxy.global_position.x <= h.x + 0.35:
				Input.action_release("left")
				Input.action_release("up")
				Input.action_release("down")
			if f_i > 8 and foxy.is_on_floor():
				break
		for act: String in ["left", "up", "down", "jump"]:
			Input.action_release(act)
		await frames(15)
		hops_ok = hops_ok and foxy.is_on_floor() and foxy.global_position.y > 54.6 and absf(foxy.global_position.x - h.x) < 1.6
	check(hops_ok and foxy.global_position.x < 25.4, "Plain jumps over the 3 raised stones reach the West bank (pos=%s)" % str(foxy.global_position))
	check(_slab_lit(gate) == 2 and not bool(gate.get("is_open")), "Seal 2: seal slab shows 2/3, ForgeGate still locked")

	# --- Ấn 3: chuông xích chụp cọc A → Súng bắn bia → Búa → đủ 3 ấn, vách hạ, Cổng Đại Lò Rèn mở
	var target := bell.get_node_or_null("TargetBody") as Node3D
	foxy.switch_weapon(Foxy3D.WEAPON_GUN)
	await frames(2)
	if target != null:
		var tp := target.global_position
		foxy.velocity = Vector3.ZERO
		var fp := Vector3(tp.x - 2.2, 0.0, tp.z)
		foxy.global_position = Vector3(fp.x, _ground_y(fp.x, fp.z) + 0.1, fp.z)
		foxy.visual_root.rotation.y = atan2(1.0, 0.0)
		await frames(4)
		foxy.spawn_gun_bullet(Vector3(1.0, 0.0, 0.0))
		for _f in 40:
			await physics_frame
			if bool(bell.get("is_on")):
				break
	check(bool(bell.get("is_on")), "Seal 3: a real Gun bullet breaks the ChainBell lock")
	await _slam_at(_centroid(c3), Vector3(0, 0, -1))
	check(_latched(c3), "Seal 3: Hammer hold slam latches all 3 stakes of cluster 3")
	await frames(10)
	check(bool(gate.get("is_open")) and _slab_lit(gate) == 3, "Seal 3: all 3 discs lit → ForgeGate opens")
	gate.call("reveal", true)
	await frames(4)
	var gp: Vector3 = gate.call("gate_transform").origin
	var open_hits: Array[String] = []
	for dy in [0.6, 1.6]:
		var h := _ray_hit(gp + Vector3(0.0, dy, 3.0), gp + Vector3(0.0, dy, -4.0))
		if not h.is_empty():
			open_hits.append(str(h.get("collider")))
	check(open_hits.is_empty(), "Open ForgeGate (slab sunk) lets Foxy through at x=70 (hits=%s)" % str(open_hits))
	# Sau cửa là sảnh lò rèn có sàn, không phải khoảng trống
	var hall_gaps: Array[String] = []
	for dz in [-2.0, -5.0, -8.0, -11.0]:
		var h := _ray_hit(gp + Vector3(0.0, 2.0, dz), gp + Vector3(0.0, -2.0, dz))
		if h.is_empty() or absf(h["position"].y - gp.y) > 0.1:
			hall_gaps.append("z%+.0f" % dz)
	check(hall_gaps.is_empty(), "Forge hall behind the gate has a level floor 11 m deep (bad=%s)" % str(hall_gaps))


## Số chỗ mép địa hình (đỉnh kề lỗ NAN) chênh hơn 4 m giữa hai đỉnh kề nhau – vách bị cắt lởm chởm thành cọc / dải
func _cut_edge_spikes(td: ForestTerrainData) -> int:
	var w := td.width
	var h := td.heights
	var edge := {}
	for j in range(1, td.depth - 1):
		for i in range(1, w - 1):
			var k := j * w + i
			if not is_nan(h[k]) and is_nan(h[k - 1] + h[k + 1] + h[k - w] + h[k + w] + h[k - w - 1] + h[k - w + 1] + h[k + w - 1] + h[k + w + 1]):
				edge[k] = true
	var out := 0
	for k: int in edge:
		for nk: int in [k + 1, k + w]:
			if edge.has(nk) and absf(h[k] - h[nk]) > 4.0:
				out += 1
	return out


## Bãi phẳng quanh (x, z) – chỗ Foxy đứng được
func _open_ground(td: ForestTerrainData, x: float, z: float) -> bool:
	var y := td.height_at(x, z)
	for o: Vector2 in [Vector2(2, 0), Vector2(-2, 0), Vector2(0, 2), Vector2(0, -2)]:
		if not absf(td.height_at(x + o.x, z + o.y) - y) < 0.3:
			return false
	return y > 2.0


## Các tia phủ khung hình 21:9 của camera Foxy đứng ở `foot` đều chạm địa hình (ô NAN = lỗ, tia đi xuyên)
func _frame_covered(td: ForestTerrainData, foot: Vector3) -> bool:
	var eye := foot + Vector3(0.0, 16.2, 12.9)
	if not eye.y > td.height_at(eye.x, eye.z) and not is_nan(td.height_at(eye.x, eye.z)):
		return true   # camera nằm trong vách (sát vòm cửa hang) – không thuộc phần kiểm tra này
	var basis := Basis(Vector3.RIGHT, deg_to_rad(-50.0))
	var tv := tan(deg_to_rad(20.0))
	for a in range(-4, 5):
		for b in range(-2, 3):
			var dir := (basis * Vector3(a / 4.0 * tv * 2.33, b / 2.0 * tv, -1.0)).normalized()
			var pt := eye
			var hit := false
			for step in 300:
				pt += dir * 0.4
				if pt.y <= td.height_at(pt.x, pt.z):
					hit = true
					break
			if not hit:
				return false
	return true
