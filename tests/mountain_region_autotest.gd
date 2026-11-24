extends SceneTree

## Kiểm tra tự động toàn bộ Map 4 v3 (levels/mountain/mountain_region.tscn):
## - Mặt cắt địa hình S -> Núi Giữa (y≈13m) -> Thung Lũng Sông Xanh (y<=5m) -> Dãy Núi Cao Bắc (sườn/hang 21..23m, đỉnh >=68m)
## - 4 cây cầu Desert (`desert_log_bridge`) bắc ngang sông & khe vực trong Bridges
## - Sông Núi Xanh (`SongNuiXanh`) & Thác (`ThacNuiBac`) trong FreshWater
## - 4 mái hang CaveRoofFader tồn tại & mờ mượt khi Foxy đi vào
## - Hang Thung Lũng Bắc (`RiverCave_CrackedBoulder` + `RiverCave_Stake`) hoạt động bằng Búa
## - Đá nứt, Hầm Ngầm Ẩn, Cầu Bản Lề, Cột Đá Đổ, Hang Pha Lê, Skill [E] 3 cọc (y≈15m), Hold AOE 3 cọc
## - Dung Nham & Thiên Thạch, 6 Đấu trường, 5 Checkpoint, 5 Đá nhảy bazan, Cổng Boss (y≈29m)
## Chạy: godot --headless --fixed-fps 60 --path . --script res://tests/mountain_region_autotest.gd

const SCENE_PATH := "res://levels/mountain/mountain_region.tscn"
const TERRAIN_DATA_PATH := "res://levels/mountain/mountain_region_terrain.res"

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
		_saved_cleared_nodes = prev.filter(func(k): return not String(k).contains("MountainRegion"))
		sm.call("set_value", "progress_world", "cleared_nodes", [])
	var packed := ResourceLoader.load(SCENE_PATH) as PackedScene
	if packed == null:
		push_error("Cannot load " + SCENE_PATH)
		quit(1)
		return
	scene = packed.instantiate()
	root.add_child(scene)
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

	print("=== 1. Kiểm tra Mặt Cắt S -> Núi Giữa -> Thung Lũng -> Núi Bắc & Rừng Thông ===")
	check(scene != null, "MountainRegion scene instantiated")
	check(foxy != null, "Foxy3D Player exists")
	var dn_zones := root.get_tree().get_nodes_in_group("day_night_zone")
	check(dn_zones.is_empty(), "No DayNightZone nodes in Map 4")
	var sun := scene.get_node_or_null("Environment/Sun")
	check(sun != null and sun.get_script() == null, "Sun DirectionalLight3D has no day_night_cycle script")
	check(foxy != null and absf(foxy.global_position.y - 3.3) < 0.8, "Player spawned grounded at Hub y≈3.0..3.3m (got %.2f)" % (foxy.global_position.y if foxy else -999.0))
	await frames(15)
	check(foxy != null and foxy.is_on_floor(), "Player stands solidly on Hub floor")

	var tdata := ResourceLoader.load(TERRAIN_DATA_PATH) as ForestTerrainData
	var mid_nui_y := tdata.height_at(-20.0, 14.0) if tdata != null else 0.0
	var valley_y := tdata.height_at(-14.0, -14.0) if tdata != null else 999.0
	var san_hang_y := tdata.height_at(-74.0, -45.0) if tdata != null else 0.0
	var north_peak_y := tdata.height_at(168.0, -86.0) if tdata != null else 0.0
	check(absf(mid_nui_y - 13.0) < 0.8 and valley_y <= 5.5 and absf(san_hang_y - 21.0) < 0.8 and north_peak_y >= 68.0, "S->Mid->Valley->North profile verified (Mid=%.1fm, Valley=%.1fm, SanHang=%.1fm, Peak=%.1fm)" % [mid_nui_y, valley_y, san_hang_y, north_peak_y])

	var decor_solid := scene.get_node_or_null("Decor/Solid")
	var pine_count := 0
	if decor_solid != null:
		for ch in decor_solid.get_children():
			if ch.name.begins_with("forest_tree"):
				pine_count += 1
	check(pine_count >= 50, "Conifer/alpine forest trees scattered (>=50, got %d)" % pine_count)

	print("=== 2. Kiểm tra 5 Cầu Desert, Sông Núi Xanh & Thác Nước ===")
	var bridges := scene.get_node_or_null("Bridges")
	var br_names := ["Bridge_WestToMid", "Bridge_MidToNorth", "Bridge_MidToEast", "Bridge_RiverFloor", "Bridge_ForgeChasm"]
	var br_ok := bridges != null and bridges.get_child_count() == 5
	if br_ok:
		for bn in br_names:
			if bridges.get_node_or_null(bn) == null:
				br_ok = false
	check(br_ok, "All 5 desert_log_bridge bridges present in Bridges")

	var fw := scene.get_node_or_null("FreshWater")
	check(fw != null and fw.get_node_or_null("SongNuiXanh") != null and fw.get_node_or_null("ThacNuiBac") != null, "SongNuiXanh river and ThacNuiBac waterfall present in FreshWater")

	print("=== 3. Kiểm tra Đá Nứt, Hầm Ngầm Ẩn & Hang Thung Lũng Bắc ===")
	var boulder := scene.get_node_or_null("Gameplay/MainPuzzles/HubPracticeBoulder") as StaticBody3D
	var tunnel_wall := scene.get_node_or_null("Gameplay/MainPuzzles/MountainCoreCaves/HiddenTunnel_CrackedWall") as StaticBody3D
	var rg_boulder := scene.get_node_or_null("Gameplay/SecretAreas/RiverGorgeLowerCave/RiverCave_CrackedBoulder") as StaticBody3D
	var rg_stake := scene.get_node_or_null("Gameplay/SecretAreas/RiverGorgeLowerCave/RiverCave_Stake") as StaticBody3D
	check(boulder != null and tunnel_wall != null and rg_boulder != null and rg_stake != null, "Hub, Tunnel & RiverGorgeCave puzzles exist")
	if boulder != null:
		foxy.switch_weapon(Foxy3D.WEAPON_SWORD)
		await frames(2)
		boulder.on_tail_hit(foxy.global_position, false)
		await frames(2)
		check(not bool(boulder.get("is_on")), "CrackedBoulder resists Sword hit")
		foxy.switch_weapon(Foxy3D.WEAPON_HAMMER)
		await frames(2)
		boulder.on_tail_hit(foxy.global_position, false)
		await frames(15)
		check(bool(boulder.get("is_on")), "CrackedBoulder shatters on Hammer hit")
	if tunnel_wall != null and rg_boulder != null and rg_stake != null:
		foxy.switch_weapon(Foxy3D.WEAPON_HAMMER)
		tunnel_wall.on_tail_hit(foxy.global_position, false)
		rg_boulder.on_tail_hit(foxy.global_position, false)
		rg_stake.on_tail_hit(foxy.global_position, false)
		await frames(15)
		check(bool(tunnel_wall.get("is_on")) and bool(rg_boulder.get("is_on")) and bool(rg_stake.get("is_latched")), "HiddenTunnel & RiverGorgeCave Hammer mechanisms activate")

	print("=== 4. Kiểm tra Cầu Bản Lề & Cột Đá Đổ ===")
	var ramp := scene.get_node_or_null("Gameplay/MainPuzzles/MountainHingedRamp_SE1") as Node3D
	check(ramp != null, "MountainHingedRamp_SE1 exists")
	if ramp != null:
		var pivot := ramp.get_node_or_null("RampPivot") as Node3D
		var wedge := ramp.get_node_or_null("CrackedWedge") as StaticBody3D
		check(pivot != null and absf(pivot.rotation_degrees.x - 28.0) < 0.5, "HingedRamp starts raised at ~28 deg")
		if wedge != null:
			foxy.switch_weapon(Foxy3D.WEAPON_SWORD)
			wedge.on_tail_hit(foxy.global_position, false)
			await frames(2)
			check(not bool(ramp.get("is_on")), "HingedRamp wedge resists Sword hit")
			foxy.switch_weapon(Foxy3D.WEAPON_HAMMER)
			wedge.on_tail_hit(foxy.global_position, false)
			await frames(40)
			check(bool(ramp.get("is_on")) and absf(pivot.rotation_degrees.x) < 1.0, "HingedRamp drops flat on Hammer hit")

	var pillar := scene.get_node_or_null("Gameplay/MainPuzzles/MountainTopplePillar_NW") as Node3D
	check(pillar != null, "MountainTopplePillar_NW exists")
	if pillar != null:
		var spivot := pillar.get_node_or_null("ShaftPivot") as Node3D
		var cbase := pillar.get_node_or_null("CrackedBase") as StaticBody3D
		if cbase != null:
			foxy.switch_weapon(Foxy3D.WEAPON_HAMMER)
			cbase.on_tail_hit(foxy.global_position, false)
			await frames(45)
			check(bool(pillar.get("is_on")) and absf(spivot.rotation_degrees.x + 90.0) < 1.5, "TopplePillar falls to -90 deg horizontal bridge")

	print("=== 5. Kiểm tra 4 Mái Hang CaveRoofFader & Hang Pha Lê ===")
	var cave_grp := scene.get_node_or_null("Gameplay/MainPuzzles/MountainCoreCaves")
	var core_roof := cave_grp.get_node_or_null("MountainCoreRoof") as Node3D if cave_grp else null
	var rg_roof := scene.get_node_or_null("Gameplay/SecretAreas/RiverGorgeLowerCave/RiverGorgeCaveRoof") as Node3D
	var sw_roof := scene.get_node_or_null("Gameplay/SecretAreas/Secret01_HammerAndFanForgeVault/SideCaveRoof_SW") as Node3D
	var ec_roof := scene.get_node_or_null("Gameplay/SecretAreas/EastCliffSideCave/EastCliffCaveRoof") as Node3D
	check(core_roof != null and rg_roof != null and sw_roof != null and ec_roof != null, "All 4 CaveRoofFader mountain roofs exist")
	if core_roof != null:
		foxy.global_position = Vector3(-82.0, 21.2, -64.0)
		await frames(45)
		check(float(core_roof.get("current_fade")) < 0.5, "MountainCoreRoof fades transparently when Foxy enters cave (fade=%.2f)" % float(core_roof.get("current_fade")))

	var p1 := cave_grp.get_node_or_null("CrystalReflectorPillar_1") as StaticBody3D if cave_grp else null
	var p2 := cave_grp.get_node_or_null("CrystalReflectorPillar_2") as StaticBody3D if cave_grp else null
	var rec := cave_grp.get_node_or_null("CrystalReceiverPedestal") as StaticBody3D if cave_grp else null
	var vgate := cave_grp.get_node_or_null("CrystalCaveVaultGate") as Node3D if cave_grp else null
	check(p1 != null and p2 != null and rec != null and vgate != null, "Crystal Cave puzzle nodes exist")
	if p1 != null and p2 != null and rec != null and vgate != null:
		foxy.switch_weapon(Foxy3D.WEAPON_HAMMER)
		p1.on_tail_hit(foxy.global_position, false)
		p1.on_tail_hit(foxy.global_position, false)
		p2.on_tail_hit(foxy.global_position, false)
		p2.on_tail_hit(foxy.global_position, false)
		await frames(35)
		check(bool(rec.get("is_on")) and bool(vgate.get("is_open")), "CrystalReceiverPedestal lit and CrystalCaveVaultGate opened")

	print("=== 6. Kiểm tra Skill [E] & Hold AOE Cọc Cộng Hưởng Búa ===")
	var cs1 := cave_grp.get_node_or_null("CoreResStake_1") as StaticBody3D if cave_grp else null
	var cs2 := cave_grp.get_node_or_null("CoreResStake_2") as StaticBody3D if cave_grp else null
	var cs3 := cave_grp.get_node_or_null("CoreResStake_3") as StaticBody3D if cave_grp else null
	var exit_gate := cave_grp.get_node_or_null("CoreExitRuneGate") as Node3D if cave_grp else null
	check(cs1 != null and cs2 != null and cs3 != null and exit_gate != null, "ResonanceCore Skill E stakes and exit gate exist")
	if cs1 != null and cs2 != null and cs3 != null and exit_gate != null:
		foxy.switch_weapon(Foxy3D.WEAPON_HAMMER)
		foxy.global_position = Vector3(-54.8, 23.2, -67.0)
		foxy.spawn_hammer_shockwave_chain(7, 1.6, 1.45, 0.08, 1.6, 1.5, 13.5, Vector3(1.0, 0.0, 0.0))
		await frames(55)
		check(bool(cs1.get("is_latched")) and bool(cs2.get("is_latched")) and bool(cs3.get("is_latched")), "Hammer Skill E Shockwave lit and latched all 3 CoreResStakes")
		check(bool(exit_gate.get("is_open")), "CoreExitRuneGate opened after Skill E Resonance puzzle")

	var fs1 := scene.get_node_or_null("Gameplay/MainPuzzles/ForgeResStake_1") as StaticBody3D
	var fs2 := scene.get_node_or_null("Gameplay/MainPuzzles/ForgeResStake_2") as StaticBody3D
	var fs3 := scene.get_node_or_null("Gameplay/MainPuzzles/ForgeResStake_3") as StaticBody3D
	var grand_gate := scene.get_node_or_null("Gameplay/MainPuzzles/GrandCalderaGate") as Node3D
	check(fs1 != null and fs2 != null and fs3 != null and grand_gate != null, "Southeast Hold AOE ResonanceStakes and GrandCalderaGate exist")
	if fs1 != null and fs2 != null and fs3 != null and grand_gate != null:
		foxy.switch_weapon(Foxy3D.WEAPON_HAMMER)
		foxy.global_position = Vector3(24.0, 7.2, 52.0)
		foxy.hammer_knockup_slam(4.2, 10.0, 0.0, false, Color(0.25, 0.95, 0.45), 1)
		await frames(30)
		check(bool(fs1.get("is_latched")) and bool(fs2.get("is_latched")) and bool(fs3.get("is_latched")), "Hammer Hold AOE lit and latched all 3 ForgeResStakes")
		check(bool(grand_gate.get("is_open")), "GrandCalderaGate opened after Crystal Cave + SE Hold AOE Stakes")

	print("=== 7. Kiểm tra Dung Nham, Thiên Thạch & Núi Lửa Đông Bắc -> Hẻm Nam ===")
	var old_lava_hz := scene.get_node_or_null("Gameplay/Hazards/LavaHazardZone")
	var khe_hz := scene.get_node_or_null("Gameplay/Hazards/LavaHazardZone_KheLoRen") as Area3D
	var ne_upper_hz := scene.get_node_or_null("Gameplay/Hazards/LavaHazardZone_NE_Upper") as Area3D
	var se_lower_hz := scene.get_node_or_null("Gameplay/Hazards/LavaHazardZone_SE_Lower") as Area3D
	var meteor_hz := scene.get_node_or_null("Gameplay/Hazards/VolcanicMeteorZone") as Area3D
	check(old_lava_hz == null and khe_hz != null and ne_upper_hz != null and se_lower_hz != null and meteor_hz != null, "Old middle LavaHazardZone removed; KheLoRen, NE_Upper, SE_Lower and VolcanicMeteorZone exist")
	var lava_grp := scene.get_node_or_null("LavaRivers")
	var old_mid_lava := lava_grp.get_node_or_null("SongDungNham") if lava_grp else null
	var upper_river_node := lava_grp.get_node_or_null("SongDungNham_Thuong") if lava_grp else null
	var lava_fall1_node := lava_grp.get_node_or_null("ThacDungNham_NuiLua1") as MeshInstance3D if lava_grp else null
	check(
		lava_grp != null
		and old_mid_lava == null
		and lava_grp.get_node_or_null("SongDungNham_KheLoRen") != null
		and upper_river_node != null
		and lava_grp.get_node_or_null("SongDungNham_DongNam") != null
		and lava_fall1_node != null
		and lava_grp.get_node_or_null("ThacDungNham_NuiLua2") != null
		and lava_grp.get_node_or_null("ThacDungNham_DongNam") != null,
		"Old middle SongDungNham removed; NE volcano curved falls, Forge Chasm & South lava canyon present"
	)
	var river_spd := float(upper_river_node.get("flow_speed")) if upper_river_node else 99.0
	var fall_mat := lava_fall1_node.material_override as ShaderMaterial if lava_fall1_node else null
	var fall_spd := float(fall_mat.get_shader_parameter(&"flow_speed")) if fall_mat != null else 99.0
	check(river_spd <= 0.55 and fall_spd <= 0.80, "Moderate molten lava flow speed verified (river=%.2f, fall=%.2f)" % [river_spd, fall_spd])
	if tdata != null and not tdata.splat.is_empty():
		var sb_fn := func(wx: float, wz: float) -> float:
			var ii := clampi(roundi((wx - tdata.origin.x) / tdata.spacing), 0, tdata.width - 1)
			var jj := clampi(roundi((wz - tdata.origin.y) / tdata.spacing), 0, tdata.depth - 1)
			return float(tdata.splat[tdata.index(ii, jj) * 3 + 2]) / 255.0
		var tight_rim_b: float = sb_fn.call(169.5, -0.7)
		var peak_charred_b: float = sb_fn.call(136.0, -76.0)
		var mid_restored_b: float = sb_fn.call(47.0, -10.0)
		var hub_b: float = sb_fn.call(-96.0, 56.0)
		check(tight_rim_b >= 0.80 and peak_charred_b >= 0.45 and peak_charred_b <= 0.65 and mid_restored_b < 0.15 and hub_b < 0.15, "Tight lava-rock rim & charred volcano peaks & clean middle pass verified (rim=%.2f, peak=%.2f, mid=%.2f, hub=%.2f)" % [tight_rim_b, peak_charred_b, mid_restored_b, hub_b])
	var health := foxy.get_node_or_null("Health")
	if khe_hz != null and health != null:
		var hp_before: int = int(health.get("hp"))
		khe_hz.call("trigger_burn", foxy)
		await frames(4)
		var hp_after: int = int(health.get("hp"))
		check(hp_after < hp_before, "LavaHazardZone_KheLoRen deals damage (%d -> %d)" % [hp_before, hp_after])
		check(foxy.global_position.distance_to(Vector3(154.0, 25.0, -36.0)) < 2.0, "LavaHazardZone_KheLoRen returns player to Arena/Bridge edge (y≈25m)")
	if meteor_hz != null:
		foxy.global_position = Vector3(86.0, 19.2, -16.0)
		meteor_hz.set("telegraph_time", 0.2)
		var m := meteor_hz.call("force_spawn_meteor", foxy.global_position) as Node3D
		check(m != null, "VolcanicMeteorZone spawns meteor + warning ring")
		await frames(35)
		check(int(meteor_hz.get("last_impact_count")) >= 1, "VolcanicMeteor impacted after telegraph")

	print("=== 8. Kiểm tra Arena, Checkpoint, Đá Nhảy & Cổng Boss (y≈29m) ===")
	var arenas := scene.get_node_or_null("Gameplay/Arenas")
	var arena_count := 0
	var portal := arenas.get_node_or_null("MountainBossPortal") as Node3D if arenas else null
	if arenas != null:
		for ch in arenas.get_children():
			if ch.name.begins_with("Arena"):
				arena_count += 1
	check(arena_count == 6, "All 6 ArenaEncounters present (got %d)" % arena_count)
	check(portal != null and portal.global_position.y > 28.5, "MountainBossPortal elevated at Caldera summit (y=%.2f)" % (portal.global_position.y if portal else 0.0))

	var cps := scene.get_node_or_null("Gameplay/Checkpoints")
	check(cps != null and cps.get_child_count() == 5, "All 5 Checkpoints present")
	var stones := scene.get_node_or_null("SteppingStones")
	check(stones == null or stones.get_child_count() == 0, "Middle BasaltSteppingStones removed along with SongDungNham")

	print("\n=== TỔNG KẾT: %d PASS / %d FAIL ===" % [passes, failures.size()])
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
