extends SceneTree

## Kiểm tra tự động Map 4 v6 (ngoài trời, 260x368m) — Dãy Núi Leo Tầng, 3 Ấn Ký Lò Rèn, Parkour Dung Nham & 10 Cổng Hang:
## Chạy: godot --headless --fixed-fps 60 --path . --script res://tests/mountain_region_autotest.gd

const SCENE_PATH := "res://levels/mountain/mountain_region.tscn"
const TERRAIN_DATA_PATH := "res://levels/mountain/mountain_region_terrain.res"
const CAVES_SCENE_PATH := "res://levels/mountain/mountain_caves.tscn"

var scene: Node3D
var foxy: Foxy3D
var passes := 0
var failures: Array[String] = []
var _saved_cleared_nodes: Array = []


func _initialize() -> void:
	CameraFocus.ON_SCREEN_DIST
	var sm := root.get_node_or_null("SaveManager")
	if sm != null and sm.has_method("get_value") and sm.has_method("set_value"):
		var prev: Array = sm.call("get_value", "progress_world", "cleared_nodes", [])
		_saved_cleared_nodes = prev.duplicate()
		sm.call("set_value", "progress_world", "cleared_nodes", [])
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

	var tdata := ResourceLoader.load(TERRAIN_DATA_PATH) as ForestTerrainData
	check(tdata != null and tdata.width == 521 and tdata.depth == 737, "Expanded mountain terrain dimensions (521x737)")

	var base_y := tdata.height_at(0.0, 152.0) if tdata != null else 0.0
	var lower_y := tdata.height_at(-16.0, 88.0) if tdata != null else 0.0
	var mid_y := tdata.height_at(-18.0, -2.0) if tdata != null else 0.0
	var cry_y := tdata.height_at(-14.0, -36.0) if tdata != null else 0.0
	var alpine_y := tdata.height_at(12.0, -112.0) if tdata != null else 0.0
	var summit_y := tdata.height_at(70.0, -154.0) if tdata != null else 0.0
	var peak_y := tdata.height_at(72.0, -170.0) if tdata != null else 0.0
	check(
		absf(base_y - 3.0) < 0.8
		and absf(lower_y - 13.0) < 0.8
		and absf(mid_y - 29.0) < 0.8
		and absf(cry_y - 35.0) < 0.8
		and absf(alpine_y - 55.0) < 0.8
		and absf(summit_y - 75.0) < 0.8
		and peak_y >= 88.0,
		"Monotonic S->N vertical climb verified (Base=%.1f, Lower=%.1f, Mid=%.1f, Cry=%.1f, Alpine=%.1f, Summit=%.1f, Peak=%.1f)" % [base_y, lower_y, mid_y, cry_y, alpine_y, summit_y, peak_y]
	)

	var ridge1_y := tdata.height_at(18.0, 36.0) if tdata != null else 0.0
	var ridge2_y := tdata.height_at(-26.0, -62.0) if tdata != null else 0.0
	check(ridge1_y >= 40.0 and ridge2_y >= 60.0, "Mountain barrier ridges solid between plateaus (R1=%.1fm, R2=%.1fm)" % [ridge1_y, ridge2_y])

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
	check(pine_count >= 80 and max_tree_y <= 31.5 and ancient_count >= 2, "Mixed forest trees >= 80, ancient_trees >= 2, Tree Line <= 31.5m (trees=%d, ancient=%d, max_y=%.1fm)" % [pine_count, ancient_count, max_tree_y])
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
	check(stones_grp != null and stones_grp.get_child_count() >= 4, "Upper lava river BasaltSteppingStones parkour chain present (count=%d)" % (stones_grp.get_child_count() if stones_grp else 0))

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
	var grand_gate_pos := Vector3(6.0, 69.0, -144.0)
	var forecourt_ok := p_magma_e != null and absf(p_magma_e.global_position.x - grand_gate_pos.x) >= 10.0
	if forecourt_ok and tdata != null:
		for fx in [-10.0, -5.0, 0.0]:
			var fty := tdata.height_at(fx, -144.0)
			if absf(fty - 69.0) > 0.8:
				forecourt_ok = false
				print("  Bad TienSanhLoRen forecourt height at (%.1f, -144.0) = %.2f" % [fx, fty])
				break
	check(forecourt_ok, "Portal_Magma3_East sits >=10m clear West of GrandCalderaGate with flat paved forecourt (y≈69m)")

	print("=== 4. Kiểm tra Cơ Quan Ngoài Trời & Luồng 3 Ấn Ký Lò Rèn ===")
	var boulder := scene.get_node_or_null("Gameplay/MainPuzzles/HubPracticeBoulder") as StaticBody3D
	var s1_boulder := scene.get_node_or_null("Gameplay/SecretAreas/Secret01_ExternalApproach/Secret01_CrackedBoulder") as StaticBody3D
	var m1_app_boulder := scene.get_node_or_null("Gameplay/MainPuzzles/Mine1ApproachBoulder") as StaticBody3D
	check(boulder != null and s1_boulder != null and m1_app_boulder != null, "Hub, Secret01 & Mine1Approach CrackedBoulders exist")
	if boulder != null and s1_boulder != null and m1_app_boulder != null:
		var s1_anti := s1_boulder.get_node_or_null("AntiJumpCol") as CollisionShape3D
		var m1_anti := m1_app_boulder.get_node_or_null("AntiJumpCol") as CollisionShape3D
		var s1_vis := s1_boulder.get_node_or_null("Visual") as Node3D
		var m1_vis := m1_app_boulder.get_node_or_null("Visual") as Node3D
		check(s1_anti != null and not s1_anti.disabled and m1_anti != null and not m1_anti.disabled,
			"Secret01 & Mine1Approach CrackedBoulders have active AntiJumpCol chokes")
		check(
			m1_app_boulder.scale.x >= 2.2 and m1_app_boulder.scale.y >= 2.5
			and s1_boulder.scale.x >= 2.0 and s1_boulder.scale.y >= 2.4
			and m1_vis != null and absf(m1_vis.position.y + 0.52) < 0.05
			and s1_vis != null and absf(s1_vis.position.y + 0.52) < 0.05,
			"Secret01 & Mine1Approach CrackedBoulders enlarged (>=2.0x) and Visual grounded (-0.52m)"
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
		foxy.velocity = Vector3.ZERO
		foxy.global_position = Vector3(23.5, (tdata.height_at(23.5, 71.3) + 0.1) if tdata != null else 13.7, 71.3)
		if foxy.visual_root != null:
			foxy.visual_root.rotation.y = PI
			if foxy.forward().z > -0.5:
				foxy.visual_root.rotation.y = 0.0
		await frames(2)
		foxy.strike_objects()
		await frames(15)
		check(bool(boulder.get("is_on")) and bool(s1_boulder.get("is_on")) and bool(m1_app_boulder.get("is_on")), "Hub, Secret01 & Mine1Approach CrackedBoulders shatter on Hammer hit (incl. real strike_objects on Mine1)")
		check((s1_anti == null or s1_anti.disabled) and (m1_anti == null or m1_anti.disabled),
			"Secret01 & Mine1Approach AntiJumpCol chokes disable on shatter")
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
		check(m1_sealed, "Mine1ApproachBoulder canyon seals wall-to-wall from river east edge to mountain (x=2..60)")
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
		var p_blocker_col := pillar.get_node_or_null("ChasmBlocker/Col") as CollisionShape3D
		check(p_blocker_col != null and not p_blocker_col.disabled, "MountainTopplePillar_NW ChasmBlocker starts active before toppling")
		if cbase != null:
			foxy.switch_weapon(Foxy3D.WEAPON_HAMMER)
			cbase.on_tail_hit(foxy.global_position, false)
			await frames(45)
			check(bool(pillar.get("is_on")) and absf(spivot.rotation_degrees.x + 90.0) < 1.5 and (p_blocker_col == null or p_blocker_col.disabled),
				"NW TopplePillar falls to -90 deg horizontal bridge & disables ChasmBlocker")

	var s2_target := scene.get_node_or_null("Gameplay/SecretAreas/Secret02_HammerAndGunChasmTarget/Secret02_GunTarget") as StaticBody3D
	var s2_chest := scene.get_node_or_null("Gameplay/SecretAreas/Secret02_HammerAndGunChasmTarget/Chest_Secret02") as StaticBody3D
	var s2_ramp := scene.get_node_or_null("Gameplay/SecretAreas/Secret02_HammerAndGunChasmTarget/Secret02_HingedRamp") as Node3D
	check(s2_target != null and s2_chest != null and s2_ramp != null, "Secret02 GunTarget, HingedRamp & Chest exist on East Island")
	if s2_ramp != null:
		var s2_blocker_col := s2_ramp.get_node_or_null("ChasmBlocker/Col") as CollisionShape3D
		var s2_deck_col := s2_ramp.get_node_or_null("RampPivot/RampDeck/DeckCol") as CollisionShape3D
		var s2_wedge := s2_ramp.get_node_or_null("CrackedWedge") as StaticBody3D
		check(absf(s2_ramp.global_position.y - 31.0) < 0.25 and float(s2_ramp.get("raised_angle_deg")) <= 25.0 and s2_blocker_col != null and not s2_blocker_col.disabled and s2_deck_col != null and s2_deck_col.disabled,
			"Secret02_HingedRamp placed on plateau y=31.0m, raised_angle<=25 deg, active ChasmBlocker & disabled DeckCol")
		if s2_wedge != null:
			foxy.switch_weapon(Foxy3D.WEAPON_HAMMER)
			s2_wedge.on_tail_hit(foxy.global_position, false)
			await frames(40)
			check(bool(s2_ramp.get("is_on")) and s2_blocker_col != null and s2_blocker_col.disabled and s2_deck_col != null and not s2_deck_col.disabled,
				"Secret02_HingedRamp drops cleanly, disables ChasmBlocker & enables DeckCol")
	if s2_target != null:
		foxy.switch_weapon(Foxy3D.WEAPON_GUN)
		s2_target.on_tail_hit(foxy.global_position, true)
		await frames(10)
		check(bool(s2_target.get("is_on")) and not bool(s2_chest.get("is_locked")), "Secret02 GunTarget activates and unlocks Chest_Secret02")

	var fs1 := scene.get_node_or_null("Gameplay/MainPuzzles/ForgeResStake_1") as StaticBody3D
	var fs2 := scene.get_node_or_null("Gameplay/MainPuzzles/ForgeResStake_2") as StaticBody3D
	var fs3 := scene.get_node_or_null("Gameplay/MainPuzzles/ForgeResStake_3") as StaticBody3D
	var t3_gate := scene.get_node_or_null("Gameplay/MainPuzzles/Tier3ShortcutGate") as Node3D
	var crystal_relay := scene.get_node_or_null("Gameplay/MainPuzzles/CrystalSealRelay")
	var magma_relay := scene.get_node_or_null("Gameplay/MainPuzzles/MagmaSealRelay")
	var grand_gate := scene.get_node_or_null("Gameplay/MainPuzzles/GrandCalderaGate") as Node3D
	check(fs1 != null and fs2 != null and fs3 != null and t3_gate == null and crystal_relay != null and magma_relay != null and grand_gate != null,
		"ForgeResStakes (Seal #1), CrystalSealRelay (Seal #2), MagmaSealRelay (Seal #3) & GrandCalderaGate exist (Tier3ShortcutGate removed)")
	if fs1 != null and fs2 != null and fs3 != null and crystal_relay != null and magma_relay != null and grand_gate != null:
		foxy.switch_weapon(Foxy3D.WEAPON_HAMMER)
		foxy.global_position = Vector3(46.0, 31.2, -5.0)
		foxy.hammer_knockup_slam(4.2, 10.0, 0.0, false, Color(0.25, 0.95, 0.45), 1)
		await frames(25)
		check(bool(fs1.get("is_latched")) and bool(fs2.get("is_latched")) and bool(fs3.get("is_latched")),
			"Seal #1 (Hammer Hold AOE) latches all 3 ForgeResStakes")
		check(not bool(grand_gate.get("is_open")), "GrandCalderaGate stays locked with only 1/3 Seals")
		var sm := root.get_node_or_null("SaveManager")
		if sm != null and sm.has_method("set_value"):
			sm.call("set_value", "progress_world", "cleared_nodes", ["res://levels/mountain/mountain_caves.tscn::/root/MountainCaves/Gameplay/Cave2_CrystalCore/CoreResStake_1"])
		await frames(10)
		check(bool(crystal_relay.get("is_on")) and not bool(grand_gate.get("is_open")), "GrandCalderaGate stays locked with 2/3 Seals (CrystalSealRelay ON)")
		if sm != null and sm.has_method("set_value"):
			sm.call("set_value", "progress_world", "cleared_nodes", [
				"res://levels/mountain/mountain_caves.tscn::/root/MountainCaves/Gameplay/Cave2_CrystalCore/CoreResStake_1",
				"res://levels/mountain/mountain_caves.tscn::/root/MountainCaves/Gameplay/Cave3_MagmaMine/MagmaCoreStake_1",
			])
		await frames(15)
		check(bool(magma_relay.get("is_on")) and bool(grand_gate.get("is_open")), "GrandCalderaGate opens when all 3 Forge Seals are solved")

	print("=== 5. Kiểm tra Dung Nham Đỉnh -> Sườn Đông & Thiên Thạch ===")
	var khe_hz := scene.get_node_or_null("Gameplay/Hazards/LavaHazardZone_KheLoRen") as Area3D
	var upper_hz := scene.get_node_or_null("Gameplay/Hazards/LavaHazardZone_Upper") as Area3D
	var flank_hz := scene.get_node_or_null("Gameplay/Hazards/LavaHazardZone_EastFlank") as Area3D
	var meteor_hz := scene.get_node_or_null("Gameplay/Hazards/VolcanicMeteorZone") as Area3D
	check(khe_hz != null and upper_hz != null and flank_hz != null and meteor_hz != null, "KheLoRen, Upper, EastFlank and VolcanicMeteorZone exist")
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
			"AlpineExit_Terrace (Portal_Crystal2_East arrival) is safe from LavaHazardZone_Upper")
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

	print("=== 6. Kiểm tra 7 Đấu Trường Ngoài Trời, 6 Checkpoint & Cổng Boss Trên Đỉnh Núi (y=75m) ===")
	var arenas := scene.get_node_or_null("Gameplay/Arenas")
	var arena_count := 0
	var portal := arenas.get_node_or_null("MountainBossPortal") as Node3D if arenas else null
	if arenas != null:
		for ch in arenas.get_children():
			if ch.name.begins_with("Arena"):
				arena_count += 1
	check(arena_count == 7, "All 7 exterior/summit ArenaEncounters present (got %d)" % arena_count)
	check(portal != null and portal.global_position.y >= 74.5, "MountainBossPortal placed at Mountain Summit y>=74.5m (pos=%s)" % [str(portal.global_position) if portal else "null"])
	var cps := scene.get_node_or_null("Gameplay/Checkpoints")
	check(cps != null and cps.get_child_count() == 6, "All 6 Checkpoints present (got %d)" % (cps.get_child_count() if cps else 0))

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
	quit(1 if had_failures else 0)
