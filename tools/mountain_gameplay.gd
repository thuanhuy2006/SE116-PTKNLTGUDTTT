class_name MountainGameplay
extends RefCounted

## Lắp ghép toàn bộ gameplay cho Map 4 v3 (Mặt cắt Nam -> Núi Giữa -> Thung Lũng Sông & Thác -> Dãy Núi Cao Bắc):
## - 4 mái hang CaveRoofFader tự mờ mượt khi vào lòng núi (Hang Lõi Chính, Hang Thung Lũng Sông, Hang Phụ SW, Hang Vách Đông)
## - Giải đố Búa: Đá nứt, Hầm Ngầm Ẩn, Cầu Bản Lề, Cột Đá Đổ, Hang Pha Lê, Cọc Cộng Hưởng (Hold AOE & Skill E 10m)
## - Sông Núi Xanh + Thác, Sông Dung Nham & Thiên Thạch, 6 Đấu trường, 5 Checkpoints, HintStones & Cổng Boss.

const L := preload("res://tools/mountain_layout.gd")
const BUILDER := preload("res://tools/mountain_builder.gd")

const S_HUD := preload("res://ui/jungle_hud.gd")
const S_PLAYER := preload("res://entities/player_3d/foxy_3d.tscn")
const S_ARENA := preload("res://components/arena_encounter.gd")
const S_KILL := preload("res://components/kill_zone.gd")
const S_LAVA_HAZARD := preload("res://components/hazards/lava_hazard_zone.gd")
const S_METEOR_ZONE := preload("res://components/hazards/volcanic_meteor_zone.gd")
const S_CAVE_ROOF_FADER := preload("res://components/puzzle/cave_roof_fader.gd")
const S_SEED := preload("res://components/collectible_seed.gd")
const S_AMBER := preload("res://components/pickups/amber_pickup.gd")
const S_GOAL := preload("res://components/level_goal.gd")

# Scenes Núi Đá
const CRACKED_BOULDER_SCENE := preload("res://entities/objects/mountain/mountain_cracked_boulder.tscn")
const HINGED_RAMP_SCENE := preload("res://entities/objects/mountain/mountain_hinged_ramp.tscn")
const TOPPLE_PILLAR_SCENE := preload("res://entities/objects/mountain/mountain_topple_pillar.tscn")
const CRYSTAL_REFLECTOR_SCENE := preload("res://entities/objects/mountain/crystal_reflector_pillar.tscn")
const CRYSTAL_RECEIVER_SCENE := preload("res://entities/objects/mountain/crystal_receiver_pedestal.tscn")
const RUNE_GATE_SCENE := preload("res://entities/objects/mountain/mountain_rune_gate.tscn")
const RESONANCE_STAKE_SCENE := preload("res://entities/objects/mountain/mountain_resonance_stake.tscn")
const CAVE_TIMBER_FRAME_SCENE := preload("res://entities/objects/mountain/cave_mine_timber_frame.tscn")
const CAVE_WALKWAY_SCENE := preload("res://entities/objects/mountain/cave_wooden_walkway.tscn")
const CAVE_MINECART_SCENE := preload("res://entities/objects/mountain/cave_minecart_set.tscn")
const CAVE_BRAZIER_SCENE := preload("res://entities/objects/mountain/cave_rune_brazier_pillar.tscn")
const CAVE_DAIS_SCENE := preload("res://entities/objects/mountain/cave_stone_dais.tscn")
const CAVE_CRYSTAL_CLUSTER_SCENE := preload("res://entities/objects/mountain/mountain_crystal_cluster.tscn")
const CAVE_BASALT_CLUSTER_SCENE := preload("res://entities/objects/mountain/basalt_column_cluster.tscn")

# Scenes dùng chung / tạm từ map khác
const CHECKPOINT_SCENE := preload("res://assets/models/checkpoint/checkpoint.tscn")
const HINT_STONE_SCENE := preload("res://entities/objects/desert/desert_hint_stone.tscn")
const PORTAL_GOAL_SCENE := preload("res://entities/objects/desert/desert_portal_goal.tscn")
const WEAPON_WINDMILL_SCENE := preload("res://entities/objects/desert/desert_weapon_windmill.tscn")
const WEAPON_TARGET_SCENE := preload("res://entities/objects/desert/desert_weapon_target.tscn")
const SWORD_SEAL_SCENE := preload("res://entities/objects/desert/desert_sword_seal.tscn")
const WOOD_CHEST_SCENE := preload("res://entities/objects/chests/wood_chest.tscn")
const SILVER_CHEST_SCENE := preload("res://entities/objects/chests/silver_chest.tscn")
const SILVER_CHEST_LOCKED_SCENE := preload("res://entities/objects/chests/silver_chest_locked.tscn")
const GOLD_CHEST_SCENE := preload("res://entities/objects/chests/gold_chest.tscn")
const GOLD_CHEST_LOCKED_SCENE := preload("res://entities/objects/chests/gold_chest_locked.tscn")

# Quái tạm tái sử dụng
const E_LIGHT_A := preload("res://entities/enemies/desert/desert_scarab.gd")
const E_LIGHT_B := preload("res://entities/enemies/desert/desert_vulture.gd")
const E_BRUISER := preload("res://entities/enemies/forest/boar.gd")
const E_ARMORED := preload("res://entities/enemies/forest/armored_beetle.gd")
const E_BURROW := preload("res://entities/enemies/desert/desert_scorpion.gd")
const E_RANGED_A := preload("res://entities/enemies/desert/desert_ash_adder.gd")
const E_RANGED_B := preload("res://entities/enemies/desert/desert_sand_lizard.gd")
const E_GOLEM := preload("res://entities/enemies/desert/desert_sandstone_golem.gd")
const E_ELITE_A := preload("res://entities/enemies/forest/rhino_beetle.gd")
const E_ELITE_B := preload("res://entities/enemies/desert/desert_dune_cobra.gd")

var _root: Node3D
var _builder: Object
var _gp: Node3D
var _puzzles: Node3D
var _arenas: Node3D
var _secrets: Node3D
var _hazards: Node3D

var _crystal_receiver: StaticBody3D
var _forge_stakes: Array = []


func build(builder: Object, root: Node3D) -> void:
	_builder = builder
	_root = root
	_gp = _group(_root, "Gameplay")
	_puzzles = _group(_gp, "MainPuzzles")
	_arenas = _group(_gp, "Arenas")
	_secrets = _group(_gp, "SecretAreas")
	_hazards = _group(_gp, "Hazards")

	_build_puzzles_and_gates()
	_build_hazards()
	_build_arenas_and_goal()
	_build_secret_areas()
	_build_checkpoints()
	_build_hint_stones()
	_build_kill_zone()
	_build_player_and_hud()
	_set_owner_recursive(_gp, _root)


# =====================================================================
# A. Hệ Thống Hang Lòng Núi, Đường Ẩn & Cơ Quan Búa
# =====================================================================

func _build_puzzles_and_gates() -> void:
	# 1. Đá nứt thực hành ngay ở Hub Tây Nam
	var hub_boulder := _cracked_boulder(_puzzles, "HubPracticeBoulder", BUILDER.p_at(-78.0, 62.0), deg_to_rad(30.0))
	var hub_chest := _chest(_puzzles, "Chest_HubPractice", BUILDER.p_at(-75.0, 65.0), 25, true, "Rương Thợ Rèn", true, [hub_boulder], "Đập vỡ tảng đá nứt bằng Búa!", "silver")
	hub_chest.rotation.y = deg_to_rad(-135.0)

	# 2. Cột Đá Đổ làm cầu qua khe vực Tây Bắc (z in [-23.2, -13.0])
	var nw_pillar := _topple_pillar(_puzzles, "MountainTopplePillar_NW", BUILDER.p_at(-88.0, -12.4), 0.0, Vector3(1.2, 1.75, 1.2))
	nw_pillar.set("announce_camera", false)

	# 3. Hệ Thống Hang Xuyên Lòng Núi Chính (Dãy Núi Cao Phía Bắc) + CaveRoofFader
	var cave_grp := _group(_puzzles, "MountainCoreCaves")
	_build_mountain_core_roof(cave_grp)

	# 3a. Phòng Hang Pha Lê (-82, 13.0, -68)
	var p1 := CRYSTAL_REFLECTOR_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as StaticBody3D
	p1.name = "CrystalReflectorPillar_1"
	p1.position = BUILDER.p_at(-88.0, -71.0)
	p1.set("is_emitter", true)
	p1.set("beam_angle_deg", 180.0) # Đập Búa 2 lần (+90° -> 270° = +X) chiếu sang Trụ 2
	p1.set("step_angle_deg", 45.0)
	_add(cave_grp, p1)

	var p2 := CRYSTAL_REFLECTOR_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as StaticBody3D
	p2.name = "CrystalReflectorPillar_2"
	p2.position = BUILDER.p_at(-76.0, -71.0)
	p2.set("is_emitter", false)
	p2.set("beam_angle_deg", 90.0) # Đập Búa 2 lần (+90° -> 180° = +Z) chiếu tới Bệ Thu
	p2.set("step_angle_deg", 45.0)
	_add(cave_grp, p2)

	_crystal_receiver = CRYSTAL_RECEIVER_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as StaticBody3D
	_crystal_receiver.name = "CrystalReceiverPedestal"
	_crystal_receiver.position = BUILDER.p_at(-76.0, -62.0)
	_add(cave_grp, _crystal_receiver)

	var cave_gate := _rune_gate(cave_grp, "CrystalCaveVaultGate", BUILDER.p_at(-82.0, -75.5), 0.0, [_crystal_receiver], false)
	cave_gate.scale = Vector3(0.75, 0.85, 0.85)
	_place_cave_prop(cave_grp, "HangPhaLe_VaultDais", CAVE_DAIS_SCENE, BUILDER.p_at(-82.0, -84.5), 0.0)
	_place_cave_prop(cave_grp, "HangPhaLe_VaultBrazier_L", CAVE_BRAZIER_SCENE, BUILDER.p_at(-86.5, -83.5), 0.0)
	_place_cave_prop(cave_grp, "HangPhaLe_VaultBrazier_R", CAVE_BRAZIER_SCENE, BUILDER.p_at(-77.5, -83.5), 0.0)
	_place_cave_prop(cave_grp, "HangPhaLe_Crystal_1", CAVE_CRYSTAL_CLUSTER_SCENE, BUILDER.p_at(-89.0, -73.0), 25.0)
	_place_cave_prop(cave_grp, "HangPhaLe_Crystal_2", CAVE_CRYSTAL_CLUSTER_SCENE, BUILDER.p_at(-74.0, -73.0), -35.0)
	_place_cave_prop(cave_grp, "HangPhaLe_VaultCrystal_1", CAVE_CRYSTAL_CLUSTER_SCENE, BUILDER.p_at(-87.0, -87.0), 40.0)
	_place_cave_prop(cave_grp, "HangPhaLe_VaultCrystal_2", CAVE_CRYSTAL_CLUSTER_SCENE, BUILDER.p_at(-77.0, -87.0), -40.0)
	_place_cave_prop(cave_grp, "HangPhaLe_Walkway_W", CAVE_WALKWAY_SCENE, Vector3(-82.0, 21.0, -66.3), 0.0, Vector3(1.0, 1.0, 0.72))
	_place_cave_prop(cave_grp, "HangPhaLe_Walkway_E", CAVE_WALKWAY_SCENE, Vector3(-76.0, 21.0, -66.3), 0.0, Vector3(1.0, 1.0, 0.72))
	_place_cave_prop(cave_grp, "HangPhaLe_Minecart", CAVE_MINECART_SCENE, BUILDER.p_at(-72.5, -62.0), -30.0)
	_place_cave_prop(cave_grp, "HiddenTunnel_Timber_1", CAVE_TIMBER_FRAME_SCENE, Vector3(-68.5, 21.0, -67.0), 90.0)
	_place_cave_prop(cave_grp, "HiddenTunnel_Timber_2", CAVE_TIMBER_FRAME_SCENE, Vector3(-61.5, 23.0, -67.0), 90.0)
	_chest(cave_grp, "Chest_CrystalCaveGold", BUILDER.p_at(-82.0, -85.5, 0.10), 40, true, "Kho Báu Hang Pha Lê", false, [], "", "gold")
	_amber(cave_grp, "Amber_CrystalCave_1", BUILDER.p_at(-84.5, -85.0, 0.10), 10)
	_amber(cave_grp, "Amber_CrystalCave_2", BUILDER.p_at(-79.5, -85.0, 0.10), 10)

	# 3b. Bức tường đá nứt bí mật chặn Hầm Ngầm Ẩn nối Hang Pha Lê -> Lõi Cộng Hưởng
	var tunnel_wall := _cracked_boulder(cave_grp, "HiddenTunnel_CrackedWall", BUILDER.p_at(-70.5, -67.0), PI * 0.5)
	tunnel_wall.scale = Vector3(1.15, 1.35, 1.35)
	tunnel_wall.set("hint_text", "Vách đá nứt âm thanh rỗng bên kia – dùng Búa phá mở đường hầm bí mật!")

	# 3c. Phòng Lõi Cộng Hưởng (-44, 15.0, -67): Bệ đá thánh điện + 4 Cột Lư Lửa + Hàng 3 Cọc Cộng Hưởng Skill E 10m!
	_place_cave_prop(cave_grp, "ResonanceCore_Dais", CAVE_DAIS_SCENE, Vector3(-47.5, 23.0, -67.0), 0.0, Vector3(1.45, 1.0, 1.45))
	_place_cave_prop(cave_grp, "ResonanceCore_Brazier_NW", CAVE_BRAZIER_SCENE, BUILDER.p_at(-54.5, -73.5), 0.0)
	_place_cave_prop(cave_grp, "ResonanceCore_Brazier_NE", CAVE_BRAZIER_SCENE, BUILDER.p_at(-39.5, -73.5), 0.0)
	_place_cave_prop(cave_grp, "ResonanceCore_Brazier_SW", CAVE_BRAZIER_SCENE, BUILDER.p_at(-54.5, -60.5), 0.0)
	_place_cave_prop(cave_grp, "ResonanceCore_Brazier_SE", CAVE_BRAZIER_SCENE, BUILDER.p_at(-39.5, -60.5), 0.0)
	_place_cave_prop(cave_grp, "ResonanceCore_Crystal_N", CAVE_CRYSTAL_CLUSTER_SCENE, BUILDER.p_at(-50.5, -75.5), 15.0)
	_place_cave_prop(cave_grp, "ResonanceCore_Crystal_S", CAVE_CRYSTAL_CLUSTER_SCENE, BUILDER.p_at(-35.5, -60.0), -155.0)
	var core_s1 := _resonance_stake(cave_grp, "CoreResStake_1", BUILDER.p_at(-52.0, -67.0, 0.10), 6.0)
	var core_s2 := _resonance_stake(cave_grp, "CoreResStake_2", BUILDER.p_at(-47.5, -67.0, 0.10), 6.0)
	var core_s3 := _resonance_stake(cave_grp, "CoreResStake_3", BUILDER.p_at(-43.0, -67.0, 0.10), 6.0)
	_link_stake_partners([core_s1, core_s2, core_s3])

	var core_exit_gate := _rune_gate(cave_grp, "CoreExitRuneGate", BUILDER.p_at(-30.0, -64.5), PI * 0.5, [core_s1, core_s2, core_s3], true)
	core_exit_gate.scale = Vector3(0.85, 0.90, 0.85)
	_chest(cave_grp, "Chest_ResonanceCore", BUILDER.p_at(-35.0, -73.0), 40, true, "Kho Báu Lõi Núi", true, [core_s1, core_s2, core_s3], "Kích hoạt đồng loạt 3 Cọc Cộng Hưởng bằng Skill [E] Búa!", "gold")

	# 4. Cầu Bản Lề (Hinged Platform / Pivot Ramp) Nhánh Đông Nam
	var ramp_se := _hinged_ramp(_puzzles, "MountainHingedRamp_SE1", BUILDER.p_at(-17.4, 56.0), PI * 0.5, Vector3(1.1, 1.0, 1.55), 28.0, 0.0)
	ramp_se.set("announce_camera", false)

	# 5. Cụm 3 Cọc Cộng Hưởng Tụ Lực (Hold AOE) ở Xưởng Đá Đông Nam (24, 7.0, 52) — Khóa #2 Đại Cổng Lò Rèn
	var f1 := _resonance_stake(_puzzles, "ForgeResStake_1", BUILDER.p_at(24.0, 49.8), 6.0)
	var f2 := _resonance_stake(_puzzles, "ForgeResStake_2", BUILDER.p_at(22.1, 53.1), 6.0)
	var f3 := _resonance_stake(_puzzles, "ForgeResStake_3", BUILDER.p_at(25.9, 53.1), 6.0)
	_link_stake_partners([f1, f2, f3])
	_forge_stakes = [f1, f2, f3]

	# 6. Đại Cổng Cổ Ngữ Đại Lò Rèn (y=25m)
	var gate_sources: Array = [_crystal_receiver]
	gate_sources.append_array(_forge_stakes)
	_rune_gate(_puzzles, "GrandCalderaGate", BUILDER.p_at(L.GRAND_GATE_POS.x, L.GRAND_GATE_POS.z), PI * 0.5, gate_sources, true)


# =====================================================================
# B. Nguy hiểm Môi trường: Dung Nham Đông Bắc-Nam & Cánh Đồng Thiên Thạch
# =====================================================================

func _build_hazards() -> void:
	var ne_upper_hz := Area3D.new()
	ne_upper_hz.name = "LavaHazardZone_NE_Upper"
	ne_upper_hz.position = Vector3(184.0, 17.8, -14.0)
	ne_upper_hz.set_script(S_LAVA_HAZARD)
	ne_upper_hz.set("damage_amount", 15)
	ne_upper_hz.set("safe_return_pos", BUILDER.p_at(154.0, -24.0))
	ne_upper_hz.collision_layer = 0
	ne_upper_hz.collision_mask = 3
	_add(_hazards, ne_upper_hz)
	var ne_upper_cs := CollisionShape3D.new()
	ne_upper_cs.name = "CollisionShape3D"
	var ne_upper_box := BoxShape3D.new()
	ne_upper_box.size = Vector3(64.0, 2.6, 44.0)
	ne_upper_cs.shape = ne_upper_box
	_add(ne_upper_hz, ne_upper_cs)

	var se_lower_hz := Area3D.new()
	se_lower_hz.name = "LavaHazardZone_SE_Lower"
	se_lower_hz.position = Vector3(128.0, 7.8, 44.0)
	se_lower_hz.set_script(S_LAVA_HAZARD)
	se_lower_hz.set("damage_amount", 15)
	se_lower_hz.set("safe_return_pos", BUILDER.p_at(114.0, 38.0))
	se_lower_hz.collision_layer = 0
	se_lower_hz.collision_mask = 3
	_add(_hazards, se_lower_hz)
	var se_lower_cs := CollisionShape3D.new()
	se_lower_cs.name = "CollisionShape3D"
	var se_lower_box := BoxShape3D.new()
	se_lower_box.size = Vector3(34.0, 2.6, 48.0)
	se_lower_cs.shape = se_lower_box
	_add(se_lower_hz, se_lower_cs)

	var khe_hz := Area3D.new()
	khe_hz.name = "LavaHazardZone_KheLoRen"
	khe_hz.position = Vector3(166.0, 17.8, -41.0)
	khe_hz.set_script(S_LAVA_HAZARD)
	khe_hz.set("damage_amount", 15)
	khe_hz.set("safe_return_pos", BUILDER.p_at(154.0, -36.0))
	khe_hz.collision_layer = 0
	khe_hz.collision_mask = 3
	_add(_hazards, khe_hz)
	var khe_cs := CollisionShape3D.new()
	khe_cs.name = "CollisionShape3D"
	var khe_box := BoxShape3D.new()
	khe_box.size = Vector3(9.5, 2.6, 62.0)
	khe_cs.shape = khe_box
	_add(khe_hz, khe_cs)

	var meteor_hz := Area3D.new()
	meteor_hz.name = "VolcanicMeteorZone"
	meteor_hz.position = BUILDER.p_at(86.0, -16.0)
	meteor_hz.set_script(S_METEOR_ZONE)
	meteor_hz.set("spawn_interval", 2.5)
	meteor_hz.set("telegraph_time", 1.25)
	meteor_hz.set("blast_radius", 2.4)
	meteor_hz.set("damage_amount", 15)
	meteor_hz.set("terrain_data_path", BUILDER.TERRAIN_DATA_PATH)
	meteor_hz.collision_layer = 0
	meteor_hz.collision_mask = 3
	_add(_hazards, meteor_hz)
	var met_cs := CollisionShape3D.new()
	met_cs.name = "CollisionShape3D"
	var met_box := BoxShape3D.new()
	met_box.size = Vector3(30.0, 10.0, 34.0)
	met_cs.shape = met_box
	met_cs.position.y = 4.0
	_add(meteor_hz, met_cs)


# =====================================================================
# C. 6 Đấu Trường Chiến Đấu & Cổng Sang Màn Boss Riêng
# =====================================================================

func _build_arenas_and_goal() -> void:
	# 1. Arena01_QuarrySkirmish (-86, 10, h=4)
	var a01 := _arena(_arenas, "Arena01_QuarrySkirmish", BUILDER.p_at(-86.0, 10.0), 11.0, "Bãi Khai Đá Tây")
	var w1_01 := a01.get_node("Wave1")
	_enemy(w1_01, E_LIGHT_A, Vector3(-2.4, 0.05, -2.0), 0.0, false)
	_enemy(w1_01, E_LIGHT_A, Vector3(2.4, 0.05, -1.5), 0.0, false)
	_enemy(w1_01, E_BRUISER, Vector3(0.0, 0.05, 2.5), PI, false)
	_enemy(w1_01, E_LIGHT_B, Vector3(2.0, 1.6, 1.0), -PI * 0.5, false)
	var a01_chest := _chest(_arenas, "Chest_Arena01", BUILDER.p_at(-78.0, 10.0), 20, false, "Rương Bãi Khai Đá", true, [], "", "wood")
	_set_nodepath_array(a01, "reward_gates", [a01_chest])

	# 2. Arena02_CrystalCaveMouth (-73, -45, h=10)
	var a02 := _arena(_arenas, "Arena02_CrystalCaveMouth", BUILDER.p_at(-73.0, -45.0), 10.5, "Cửa Hang Pha Lê")
	var w1_02 := a02.get_node("Wave1")
	_enemy(w1_02, E_ARMORED, Vector3(-2.5, 0.05, -2.0), 0.0, false)
	_enemy(w1_02, E_ARMORED, Vector3(2.5, 0.05, -2.0), 0.0, false)
	_enemy(w1_02, E_RANGED_A, Vector3(0.0, 0.05, 2.6), PI, false)
	var w2_02 := a02.get_node("Wave2")
	_enemy(w2_02, E_GOLEM, Vector3(0.0, 0.05, -1.8), 0.0, false)
	_enemy(w2_02, E_BURROW, Vector3(-3.0, 0.05, 2.0), PI, false)
	_enemy(w2_02, E_BURROW, Vector3(3.0, 0.05, 2.0), PI, false)
	var a02_chest := _chest(_arenas, "Chest_Arena02", BUILDER.p_at(-63.0, -42.0), 25, true, "Rương Cửa Hang", true, [], "", "silver")
	_set_nodepath_array(a02, "reward_gates", [a02_chest])

	# 3. Arena03_CanyonBridge (-42, 56, h=2)
	var a03 := _arena(_arenas, "Arena03_CanyonBridge", BUILDER.p_at(-42.0, 56.0), 11.5, "Hẻm Cầu Sập")
	var w1_03 := a03.get_node("Wave1")
	_enemy(w1_03, E_BRUISER, Vector3(-2.5, 0.05, 0.0), PI * 0.5, false)
	_enemy(w1_03, E_LIGHT_A, Vector3(2.0, 0.05, -2.4), 0.0, false)
	_enemy(w1_03, E_LIGHT_A, Vector3(2.0, 0.05, 2.4), PI, false)
	_enemy(w1_03, E_LIGHT_B, Vector3(0.0, 1.6, -1.5), 0.0, false)
	var w2_03 := a03.get_node("Wave2")
	_enemy(w2_03, E_ARMORED, Vector3(-2.2, 0.05, -1.8), 0.0, false)
	_enemy(w2_03, E_RANGED_B, Vector3(2.8, 0.05, 2.0), PI, false)

	# 4. Arena04_ForgeQuarry (14, 54, h=3)
	var a04 := _arena(_arenas, "Arena04_ForgeQuarry", BUILDER.p_at(14.0, 54.0), 11.5, "Xưởng Đá Bàn Lề")
	var w1_04 := a04.get_node("Wave1")
	_enemy(w1_04, E_ARMORED, Vector3(-2.6, 0.05, -2.0), 0.0, false)
	_enemy(w1_04, E_BURROW, Vector3(2.6, 0.05, -2.0), 0.0, false)
	_enemy(w1_04, E_RANGED_A, Vector3(0.0, 0.05, 2.8), PI, false)
	var w2_04 := a04.get_node("Wave2")
	_enemy(w2_04, E_GOLEM, Vector3(0.0, 0.05, -1.5), 0.0, false)
	_enemy(w2_04, E_RANGED_B, Vector3(-3.2, 0.05, 2.0), PI, false)
	_enemy(w2_04, E_LIGHT_B, Vector3(3.0, 1.6, 1.0), -PI * 0.5, false)
	var a04_chest := _chest(_arenas, "Chest_Arena04", BUILDER.p_at(29.0, 56.0), 30, true, "Rương Xưởng Đá", true, [], "", "silver")
	_set_nodepath_array(a04, "reward_gates", [a04_chest])

	# 5. Arena05_MeteorRidge (86, -16, h=9)
	var a05 := _arena(_arenas, "Arena05_MeteorRidge", BUILDER.p_at(86.0, -16.0), 12.0, "Cánh Đồng Thiên Thạch")
	var w1_05 := a05.get_node("Wave1")
	_enemy(w1_05, E_ELITE_A, Vector3(0.0, 0.05, -2.0), 0.0, false)
	_enemy(w1_05, E_LIGHT_A, Vector3(-3.0, 0.05, 2.0), PI, false)
	_enemy(w1_05, E_LIGHT_A, Vector3(3.0, 0.05, 2.0), PI, false)
	var w2_05 := a05.get_node("Wave2")
	_enemy(w2_05, E_GOLEM, Vector3(-2.5, 0.05, -1.5), 0.0, false)
	_enemy(w2_05, E_RANGED_A, Vector3(2.8, 0.05, 2.0), PI, false)
	_enemy(w2_05, E_ARMORED, Vector3(0.0, 0.05, 2.6), PI, false)

	# 6. Arena06_CalderaForgeClimax (143, -32, h=12)
	var a06 := _arena(_arenas, "Arena06_CalderaForgeClimax", BUILDER.p_at(143.0, -32.0), 14.0, "Đấu Trường Đại Lò Rèn")
	var w1_06 := a06.get_node("Wave1")
	_enemy(w1_06, E_GOLEM, Vector3(-3.2, 0.05, -2.5), 0.0, false)
	_enemy(w1_06, E_ARMORED, Vector3(3.2, 0.05, -2.5), 0.0, false)
	_enemy(w1_06, E_RANGED_B, Vector3(-3.5, 0.05, 3.0), PI, false)
	_enemy(w1_06, E_RANGED_B, Vector3(3.5, 0.05, 3.0), PI, false)
	var w2_06 := a06.get_node("Wave2")
	_enemy(w2_06, E_ELITE_B, Vector3(0.0, 0.05, -2.0), 0.0, false)
	_enemy(w2_06, E_ELITE_A, Vector3(-3.5, 0.05, 1.5), PI * 0.5, false)
	_enemy(w2_06, E_GOLEM, Vector3(3.5, 0.05, 1.5), -PI * 0.5, false)

	var final_chest := _chest(_arenas, "Chest_CalderaGold", BUILDER.p_at(185.0, -48.0), 50, true, "Kho Báu Đại Lò Rèn", true, [], "", "gold")
	var boss_portal := PORTAL_GOAL_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Area3D
	boss_portal.name = "MountainBossPortal"
	boss_portal.position = BUILDER.p_at(L.BOSS_PORTAL_POS.x, L.BOSS_PORTAL_POS.z)
	boss_portal.rotation.y = -PI * 0.5
	boss_portal.set_script(S_GOAL)
	boss_portal.set("next_scene", "res://levels/forest/forest_boss.tscn")
	boss_portal.set("require_unlocked", true)
	boss_portal.set("locked", true)
	boss_portal.set("locked_hint", "Thanh tẩy Đấu Trường Đại Lò Rèn để mở Cổng Boss!")
	_add(_arenas, boss_portal)
	_set_nodepath_array(a06, "reward_gates", [final_chest, boss_portal])


# =====================================================================
# D. 3 Khu Ẩn Metroidvania + Hang Thung Lũng Bắc + Hang Vách Đông
# =====================================================================

func _build_secret_areas() -> void:
	# 1. Secret01_HammerAndFanForgeVault (Hang phụ Tây Nam kéo dài kiểu Hầm Mỏ Thợ Rèn)
	var s1 := _group(_secrets, "Secret01_HammerAndFanForgeVault")
	_build_side_cave_roof_sw(s1)
	_cracked_boulder(s1, "Secret01_CrackedBoulder", BUILDER.p_at(-62.0, 74.0), 0.0)
	var s1_wind := _weapon_switch(s1, "Secret01_FanWindmill", BUILDER.p_at(-57.0, 79.5), 0, &"Fan", 0.0)
	var s1_gate := _rune_gate(s1, "Secret01_Gate", BUILDER.p_at(-62.0, 79.5), 0.0, [s1_wind], true)
	s1_gate.scale = Vector3(0.85, 0.9, 0.85)
	_place_cave_prop(s1, "Secret01_Timber_1", CAVE_TIMBER_FRAME_SCENE, BUILDER.p_at(-62.0, 77.2), 0.0)
	_place_cave_prop(s1, "Secret01_Timber_2", CAVE_TIMBER_FRAME_SCENE, BUILDER.p_at(-62.0, 82.8), 0.0)
	_place_cave_prop(s1, "Secret01_Minecart", CAVE_MINECART_SCENE, BUILDER.p_at(-66.5, 81.0), 10.0)
	_place_cave_prop(s1, "Secret01_Walkway", CAVE_WALKWAY_SCENE, Vector3(-62.0, 5.0, 85.8), 0.0, Vector3(1.0, 1.0, 0.78))
	_place_cave_prop(s1, "Secret01_Dais", CAVE_DAIS_SCENE, BUILDER.p_at(-62.0, 91.0), 0.0)
	_place_cave_prop(s1, "Secret01_Brazier_L", CAVE_BRAZIER_SCENE, BUILDER.p_at(-66.0, 91.5), 0.0)
	_place_cave_prop(s1, "Secret01_Brazier_R", CAVE_BRAZIER_SCENE, BUILDER.p_at(-58.0, 91.5), 0.0)
	_chest(s1, "Chest_Secret01", BUILDER.p_at(-62.0, 91.5, 0.10), 45, true, "Kho Báu Hầm Thợ Rèn", false, [], "", "gold")
	_seed(s1, "Seed_Secret01", BUILDER.p_at(-64.2, 91.5, 0.10))

	# 2. Secret02_HammerAndGunChasmTarget (Đông Nam)
	var s2 := _group(_secrets, "Secret02_HammerAndGunChasmTarget")
	var s2_target := _weapon_switch(s2, "Secret02_GunTarget", BUILDER.p_at(58.5, 50.5), 2, &"Gun", 0.0)
	s2_target.rotation.y = PI * 0.5
	_hinged_ramp(s2, "Secret02_HingedRamp", BUILDER.p_at(53.0, 54.0), PI * 0.5, Vector3(1.1, 1.0, 1.55), 28.0, 0.0)
	_chest(s2, "Chest_Secret02", BUILDER.p_at(63.0, 54.0), 45, true, "Kho Báu Đảo Đông Nam", true, [s2_target], "Bắn hạ bia đá bằng Súng để mở khóa!", "gold")
	_seed(s2, "Seed_Secret02", BUILDER.p_at(63.0, 56.5))

	# 3. Secret03_HammerAndSwordCrystalNiche (Hốc Bắc thông từ phòng Lõi Cộng Hưởng (-46, -85.5))
	var s3 := _group(_secrets, "Secret03_HammerAndSwordCrystalNiche")
	_cracked_boulder(s3, "Secret03_CrackedBoulder", BUILDER.p_at(-46.0, -77.5), 0.0)
	var s3_seal := SWORD_SEAL_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as StaticBody3D
	s3_seal.name = "Secret03_SwordSeal"
	s3_seal.position = BUILDER.p_at(-46.0, -82.5)
	_add(s3, s3_seal)
	_place_cave_prop(s3, "Secret03_Brazier_L", CAVE_BRAZIER_SCENE, BUILDER.p_at(-49.5, -86.5), 0.0)
	_place_cave_prop(s3, "Secret03_Brazier_R", CAVE_BRAZIER_SCENE, BUILDER.p_at(-42.5, -86.5), 0.0)
	_place_cave_prop(s3, "Secret03_Crystal_N", CAVE_CRYSTAL_CLUSTER_SCENE, BUILDER.p_at(-46.0, -89.8), 0.0)
	_chest(s3, "Chest_Secret03", BUILDER.p_at(-46.0, -87.5), 35, true, "Kho Báu Hốc Pha Lê", true, [s3_seal], "Dùng Kiếm chém đứt trụ bùa để mở khóa!", "silver")
	_seed(s3, "Seed_Secret03", BUILDER.p_at(-48.0, -87.5))

	# 4. Hang Dưới Đáy Thung Lũng Bắc (RiverGorgeCave 2 khoang: Hầm Mỏ Sông Ngầm -> Khoang Thánh Điện Sâu)
	var rg := _group(_secrets, "RiverGorgeLowerCave")
	_build_river_gorge_cave_roof(rg)
	_cracked_boulder(rg, "RiverCave_CrackedBoulder", BUILDER.p_at(-6.0, -36.5), 0.0)
	var rg_stake := _resonance_stake(rg, "RiverCave_Stake", BUILDER.p_at(-6.0, -43.0), 0.0)
	_place_cave_prop(rg, "RiverCave_Timber_1", CAVE_TIMBER_FRAME_SCENE, BUILDER.p_at(-6.0, -38.5), 0.0)
	_place_cave_prop(rg, "RiverCave_Timber_2", CAVE_TIMBER_FRAME_SCENE, BUILDER.p_at(-11.0, -44.0), 90.0)
	_place_cave_prop(rg, "RiverCave_Minecart", CAVE_MINECART_SCENE, BUILDER.p_at(-1.0, -42.5), 15.0)
	_place_cave_prop(rg, "RiverCave_Crystal_1", CAVE_CRYSTAL_CLUSTER_SCENE, BUILDER.p_at(-1.5, -48.5), -35.0)
	_chest(rg, "Chest_RiverGorgeCave", BUILDER.p_at(-6.0, -48.5), 45, true, "Kho Báu Hang Thác Nước", true, [rg_stake], "Đập Cọc Cộng Hưởng bằng Búa để mở kho báu!", "gold")
	_amber(rg, "Amber_RiverCave_1", BUILDER.p_at(-8.5, -47.5), 10)
	_amber(rg, "Amber_RiverCave_2", BUILDER.p_at(-3.5, -47.5), 10)

	# Cầu Bản Lề bắc qua SuoiNgam_RiverCave (x=-16.2..-12.8) sang Khoang Sâu (-24, -44)
	_hinged_ramp(rg, "RiverCave_HingedBridge", Vector3(-14.5, 5.0, -44.0), -PI * 0.5, Vector3(0.95, 1.0, 1.15), 28.0, 0.0)
	_place_cave_prop(rg, "RiverCave_Timber_3", CAVE_TIMBER_FRAME_SCENE, BUILDER.p_at(-18.0, -44.0), 90.0)
	_place_cave_prop(rg, "RiverCave_DeepDais", CAVE_DAIS_SCENE, BUILDER.p_at(-24.5, -44.0), 0.0)
	_place_cave_prop(rg, "RiverCave_DeepBrazier_N", CAVE_BRAZIER_SCENE, BUILDER.p_at(-27.5, -48.0), 0.0)
	_place_cave_prop(rg, "RiverCave_DeepBrazier_S", CAVE_BRAZIER_SCENE, BUILDER.p_at(-27.5, -40.0), 0.0)
	_place_cave_prop(rg, "RiverCave_DeepCrystal_1", CAVE_CRYSTAL_CLUSTER_SCENE, BUILDER.p_at(-21.5, -49.0), 25.0)
	_place_cave_prop(rg, "RiverCave_DeepCrystal_2", CAVE_CRYSTAL_CLUSTER_SCENE, BUILDER.p_at(-21.5, -39.0), 155.0)
	var rg_seal := SWORD_SEAL_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as StaticBody3D
	rg_seal.name = "RiverCave_SwordSeal"
	rg_seal.position = BUILDER.p_at(-23.0, -44.0, 0.10)
	_add(rg, rg_seal)
	_chest(rg, "Chest_RiverGorgeDeepGold", BUILDER.p_at(-27.5, -44.0, 0.10), 45, true, "Kho Báu Mạch Nước Ngầm", true, [rg_seal], "Dùng Kiếm chém đứt trụ bùa để mở rương!", "gold")
	_amber(rg, "Amber_RiverDeep_1", BUILDER.p_at(-27.0, -46.0, 0.10), 10)
	_amber(rg, "Amber_RiverDeep_2", BUILDER.p_at(-27.0, -42.0, 0.10), 10)

	# 5. Hang Phụ Vách Đông (EastCliffCave chữ L 2 khoang: Hầm Mỏ Nhiệt Lò -> Khe Dung Nham -> Khoang Thánh Địa Sâu)
	var ec := _group(_secrets, "EastCliffSideCave")
	_build_east_cliff_cave_roof(ec)
	_cracked_boulder(ec, "EastCave_CrackedBoulder", BUILDER.p_at(84.0, -40.5), 0.0)
	var ec_stake := _resonance_stake(ec, "EastCave_BonusStake", BUILDER.p_at(84.0, -47.0), 0.0)
	_place_cave_prop(ec, "EastCave_Timber_1", CAVE_TIMBER_FRAME_SCENE, BUILDER.p_at(84.0, -42.8), 0.0)
	_place_cave_prop(ec, "EastCave_Timber_2", CAVE_TIMBER_FRAME_SCENE, BUILDER.p_at(84.0, -51.5), 0.0)
	_place_cave_prop(ec, "EastCave_Minecart_1", CAVE_MINECART_SCENE, BUILDER.p_at(79.0, -46.5), -15.0)
	_place_cave_prop(ec, "EastCave_Basalt_W", CAVE_BASALT_CLUSTER_SCENE, BUILDER.p_at(77.5, -55.8), 20.0)
	_place_cave_prop(ec, "EastCave_Basalt_E", CAVE_BASALT_CLUSTER_SCENE, BUILDER.p_at(90.5, -55.8), -20.0)
	_chest(ec, "Chest_EastCliffCave", BUILDER.p_at(89.5, -49.5), 40, true, "Kho Báu Hang Vách Đông", true, [ec_stake], "Đập Cọc Cộng Hưởng bằng Búa để mở rương!", "silver")
	_amber(ec, "Amber_EastCave_1", BUILDER.p_at(89.5, -47.5), 10)
	_amber(ec, "Amber_EastCave_2", BUILDER.p_at(89.5, -51.5), 10)

	# Cầu gỗ bắc qua KheDungNham_HangDong & hành lang chữ L sang Khoang Sâu (66, -66)
	_place_cave_prop(ec, "EastCave_LavaWalkway", CAVE_WALKWAY_SCENE, Vector3(84.0, 19.0, -56.0), 0.0, Vector3(1.0, 1.0, 0.92))
	_place_cave_prop(ec, "EastCave_Timber_3", CAVE_TIMBER_FRAME_SCENE, BUILDER.p_at(84.0, -61.5), 0.0)
	_place_cave_prop(ec, "EastCave_Timber_4", CAVE_TIMBER_FRAME_SCENE, BUILDER.p_at(80.0, -66.0), 90.0)
	var ec_target := _weapon_switch(ec, "EastCave_GunTarget", BUILDER.p_at(88.5, -63.0), 2, &"Gun", 0.0)
	ec_target.rotation.y = PI * 0.5
	var ec_gate := _rune_gate(ec, "EastCave_InnerGate", BUILDER.p_at(76.5, -66.0), PI * 0.5, [ec_target], true)
	ec_gate.scale = Vector3(0.85, 0.90, 0.85)
	_place_cave_prop(ec, "EastCave_DeepDais", CAVE_DAIS_SCENE, BUILDER.p_at(66.0, -66.0), 0.0)
	_place_cave_prop(ec, "EastCave_DeepBrazier_N", CAVE_BRAZIER_SCENE, BUILDER.p_at(62.0, -70.5), 0.0)
	_place_cave_prop(ec, "EastCave_DeepBrazier_S", CAVE_BRAZIER_SCENE, BUILDER.p_at(62.0, -61.5), 0.0)
	_place_cave_prop(ec, "EastCave_DeepMinecart", CAVE_MINECART_SCENE, BUILDER.p_at(69.5, -71.5), 80.0)
	_place_cave_prop(ec, "EastCave_DeepCrystal_1", CAVE_CRYSTAL_CLUSTER_SCENE, BUILDER.p_at(68.5, -60.0), 140.0)
	_place_cave_prop(ec, "EastCave_DeepCrystal_2", CAVE_CRYSTAL_CLUSTER_SCENE, BUILDER.p_at(59.0, -63.0), 50.0)
	_chest(ec, "Chest_EastCliffDeepGold", BUILDER.p_at(62.5, -66.0, 0.10), 45, true, "Kho Báu Mỏ Dung Nham", false, [], "", "gold")
	_amber(ec, "Amber_EastDeep_1", BUILDER.p_at(64.5, -68.0, 0.10), 10)
	_amber(ec, "Amber_EastDeep_2", BUILDER.p_at(64.5, -64.0, 0.10), 10)


# =====================================================================
# E. Checkpoints, HintStones, KillZone, Player & HUD
# =====================================================================

func _build_checkpoints() -> void:
	var g := _group(_gp, "Checkpoints")
	var pts := [
		["Checkpoint_Hub", -92.0, 56.0],
		["Checkpoint_MidMountain", -20.0, 14.0],
		["Checkpoint_CrystalMouth", -78.0, -40.0],
		["Checkpoint_EastPlateau", 28.0, -14.0],
		["Checkpoint_CalderaGate", 118.0, -26.0],
	]
	for p in pts:
		var cp: Node3D = CHECKPOINT_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
		cp.name = String(p[0])
		cp.position = BUILDER.p_at(float(p[1]), float(p[2]))
		_add(g, cp)


func _build_hint_stones() -> void:
	var g := _group(_gp, "HintStones")
	_hint_stone(g, "Hint_HubHammer", BUILDER.p_at(-84.0, 60.0),
		"Núi Thông Đá: Nhấn [4] cầm Búa. Lên Núi Giữa để qua cầu bắc sang Dãy Núi Bắc, hoặc theo cầu thang xuống Thung Lũng Sông!")
	_hint_stone(g, "Hint_CrystalCave", BUILDER.p_at(-82.0, -52.0),
		"Hang Lòng Núi Bắc: Đập trụ xoay pha lê chiếu sáng Bệ Cổ Ngữ. Chú ý vách đá nứt phía Đông giấu đường hầm xuyên lõi núi!")
	_hint_stone(g, "Hint_CoreResonance", BUILDER.p_at(-57.0, -64.0),
		"Lõi Cộng Hưởng: Đứng thẳng hàng hướng Đông và dùng Skill [E] Búa để chuỗi nổ thắp sáng cả 3 Cọc Cộng Hưởng một lượt!")
	_hint_stone(g, "Hint_HoldResonanceSE", BUILDER.p_at(19.0, 52.0),
		"Bệ Cộng Hưởng Xưởng Đá: Đứng giữa 3 cọc và giữ chuột [Tụ Lực Búa] đập sóng xung kích kích hoạt cả 3 cùng lúc!")
	_hint_stone(g, "Hint_GrandGate", BUILDER.p_at(119.0, -21.0),
		"Đại Cổng Lò Rèn: Cần hoàn thành Hang Pha Lê (Núi Bắc) và Cụm Cọc Cộng Hưởng Xưởng Đá (Đông Nam).")


func _build_kill_zone() -> void:
	var kz: Area3D = S_KILL.new()
	kz.name = "KillZone"
	kz.position = Vector3(40.0, L.VOID_Y - 2.0, 0.0)
	_add(_gp, kz)

	var cs := CollisionShape3D.new()
	cs.name = "CollisionShape3D"
	var box := BoxShape3D.new()
	box.size = Vector3(460.0, 4.0, 300.0)
	cs.shape = box
	_add(kz, cs)


func _build_player_and_hud() -> void:
	var spawn := Marker3D.new()
	spawn.name = "SpawnPoint"
	spawn.position = BUILDER.p_at(L.SPAWN.x, L.SPAWN.z, 0.3)
	_add(_gp, spawn)

	var hud := CanvasLayer.new()
	hud.name = "HUD"
	hud.set_script(S_HUD)
	_add(_root, hud)

	var player: Node3D = S_PLAYER.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	player.name = "Player"
	player.position = spawn.position
	player.set("max_health", 100)
	_add(_root, player)

	_root.set("player", player)
	_root.set("spawn_point", spawn)


# =====================================================================
# F. 4 Mái Hang CaveRoofFader (tự mờ mượt khi Foxy bước vào)
# =====================================================================

func _build_mountain_core_roof(parent: Node) -> void:
	var bounds_min := Vector3(-96.0, 19.0, -94.0)
	var bounds_max := Vector3(-26.0, 54.0, -55.0)
	_create_cave_roof(
		parent, "MountainCoreRoof", bounds_min, bounds_max,
		-98, -22, -96, -52,
		func(px: float, pz: float) -> float:
			var t_east := smoothstep(-74.0, -54.0, px)
			var y_canopy := lerpf(49.2, 53.2, t_east) + 0.35 * sin(px * 0.24) * cos(pz * 0.28)
			var d1 := Vector2((px - (-82.0)) / 12.0, (pz - (-68.0)) / 11.0).length() - 1.0
			var d2 := Vector2((px - (-44.0)) / 16.0, (pz - (-67.0)) / 11.0).length() - 1.0
			var d3 := Vector2((px - (-65.0)) / 10.0, (pz - (-67.0)) / 3.5).length() - 1.0
			var d4 := Vector2((px - (-46.0)) / 6.5, (pz - (-85.5)) / 6.0).length() - 1.0
			var d5 := Vector2((px - (-82.0)) / 8.5, (pz - (-84.0)) / 6.0).length() - 1.0
			var d_in := minf(minf(minf(d1, d2), minf(d3, d4)), d5)
			var ty := BUILDER.terrain_height_at(px, pz)
			var skirt := smoothstep(0.0, 0.42, maxf(0.0, d_in))
			return lerpf(y_canopy, ty - 0.1, skirt),
		Vector2(-88.0, -71.0), 1.9
	)


func _build_river_gorge_cave_roof(parent: Node) -> void:
	_create_cave_roof(
		parent, "RiverGorgeCaveRoof", Vector3(-34.0, 3.0, -54.0), Vector3(4.0, 36.0, -34.0),
		-36, 7, -55, -33,
		func(px: float, pz: float) -> float:
			var dx := px - (-6.0)
			var dz := pz - (-44.0)
			var r_basin := Vector2(dx / 7.8, dz / 6.8).length()
			var ang := atan2(dz, dx)
			var wobble := 0.05 * sin(ang * 3.0 + 0.6) + 0.03 * cos(ang * 5.0 - 0.7)
			var r_eff := r_basin + wobble
			var y_crater: float
			if r_eff < 0.78:
				y_crater = lerpf(32.6, 34.3, smoothstep(0.0, 0.78, r_eff))
			else:
				y_crater = lerpf(34.3, 36.2, smoothstep(0.78, 1.08, r_eff)) + 0.20 * sin(px * 0.35) * cos(pz * 0.35)
			var d_ang := absf(wrapf(ang - 0.322, -PI, PI))
			var notch := (1.0 - smoothstep(0.18, 0.42, d_ang)) * smoothstep(0.62, 0.85, r_eff)
			y_crater = lerpf(y_crater, 33.4, notch)
			var d1 := Vector2(dx / 9.2, dz / 8.2).length() - 1.0
			var d2 := Vector2((px - (-24.0)) / 8.5, (pz - (-44.0)) / 7.5).length() - 1.0
			var d3 := Vector2((px - (-15.0)) / 6.0, (pz - (-44.0)) / 3.2).length() - 1.0
			var w_deep := smoothstep(-10.0, -16.0, px)
			var y_deep := 35.4 + 0.30 * sin(px * 0.30) * cos(pz * 0.30)
			var y_canopy := lerpf(y_crater, y_deep, w_deep)
			var d_in := minf(d1, minf(d2, d3))
			var ty := BUILDER.terrain_height_at(px, pz)
			var skirt := smoothstep(0.08, 0.42, maxf(0.0, d_in))
			return lerpf(y_canopy, ty - 0.1, skirt),
		Vector2(9999.0, 9999.0), 0.0, 0.5
	)


func _build_side_cave_roof_sw(parent: Node) -> void:
	_create_cave_roof(
		parent, "SideCaveRoof_SW", Vector3(-72.0, 3.0, 74.5), Vector3(-52.0, 14.0, 98.0),
		-74, -50, 74, 100,
		func(px: float, pz: float) -> float:
			var y_canopy := 13.1 + 0.16 * sin(px * 0.35) * cos(pz * 0.35)
			var d_in := Vector2((px - (-62.0)) / 8.0, (pz - 86.0) / 9.5).length() - 1.0
			var ty := BUILDER.terrain_height_at(px, pz)
			var skirt := smoothstep(0.0, 0.38, maxf(0.0, d_in))
			return lerpf(y_canopy, ty - 0.1, skirt),
		Vector2(9999.0, 9999.0), 0.0
	)


func _build_east_cliff_cave_roof(parent: Node) -> void:
	_create_cave_roof(
		parent, "EastCliffCaveRoof", Vector3(54.0, 17.0, -76.0), Vector3(96.0, 56.0, -38.0),
		52, 98, -78, -37,
		func(px: float, pz: float) -> float:
			var y_canopy := 53.1 + 0.25 * sin(px * 0.30) * cos(pz * 0.30)
			var d1 := Vector2((px - 84.0) / 9.5, (pz - (-48.0)) / 8.5).length() - 1.0
			var d2 := Vector2((px - 66.0) / 9.5, (pz - (-66.0)) / 8.0).length() - 1.0
			var d3 := Vector2((px - 84.0) / 3.8, (pz - (-61.0)) / 7.5).length() - 1.0
			var d4 := Vector2((px - 78.0) / 7.5, (pz - (-66.0)) / 3.8).length() - 1.0
			var d_in := minf(minf(d1, d2), minf(d3, d4))
			var ty := BUILDER.terrain_height_at(px, pz)
			var skirt := smoothstep(0.0, 0.38, maxf(0.0, d_in))
			return lerpf(y_canopy, ty - 0.1, skirt),
		Vector2(9999.0, 9999.0), 0.0
	)


func _create_cave_roof(
	parent: Node, roof_name: String, b_min: Vector3, b_max: Vector3,
	x0: int, x1: int, z0: int, z1: int,
	height_fn: Callable, hole_center: Vector2, hole_rad: float, grid_step: float = 1.0
) -> void:
	var roof := Node3D.new()
	roof.name = roof_name
	roof.position = Vector3.ZERO
	roof.set_script(S_CAVE_ROOF_FADER)
	roof.set("roof_mesh_path", NodePath("RoofMesh"))
	roof.set("fade_shader_path", "res://assets/shaders/mountain_terrain_fade.gdshader")
	roof.set("terrain_mat_path", BUILDER.TERRAIN_MAT)
	roof.set("cave_bounds_min", b_min)
	roof.set("cave_bounds_max", b_max)
	roof.set("min_alpha", 0.08)
	roof.set("fade_speed", 4.2)
	_add(parent, roof)

	var step := grid_step
	var nx := int(round(float(x1 - x0) / step)) + 1
	var nz := int(round(float(z1 - z0) / step)) + 1
	var pts := PackedVector3Array()
	pts.resize(nx * nz)
	for iz in range(nz):
		var pz := float(z0) + float(iz) * step
		for ix in range(nx):
			var px := float(x0) + float(ix) * step
			pts[iz * nx + ix] = Vector3(px, float(height_fn.call(px, pz)), pz)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for iz in range(nz - 1):
		for ix in range(nx - 1):
			var cx := float(x0) + (float(ix) + 0.5) * step
			var cz := float(z0) + (float(iz) + 0.5) * step
			if hole_rad > 0.0 and Vector2(cx - hole_center.x, cz - hole_center.y).length() < hole_rad:
				continue
			var p00 := pts[iz * nx + ix]
			var p10 := pts[iz * nx + ix + 1]
			var p11 := pts[(iz + 1) * nx + ix + 1]
			var p01 := pts[(iz + 1) * nx + ix]
			for t in [[p00, p10, p11], [p00, p11, p01]]:
				for v: Vector3 in t:
					var sp: Vector3 = _builder.get_splat_weights(v.x, v.z) if _builder != null else Vector3.ZERO
					st.set_color(Color(sp.x, sp.y, sp.z, 1.0))
					st.set_uv(Vector2(v.x, v.z))
					st.set_uv2(Vector2(1.0, 0.0))
					st.add_vertex(v)

	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "RoofMesh"
	mi.mesh = st.commit()
	var mat := ResourceLoader.load(BUILDER.TERRAIN_MAT) as ShaderMaterial
	if mat != null:
		mi.material_override = mat
	_add(roof, mi)


# =====================================================================
# G. Helpers
# =====================================================================

func _cracked_boulder(parent: Node, node_name: String, pos: Vector3, yaw: float = 0.0) -> StaticBody3D:
	var inst := CRACKED_BOULDER_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as StaticBody3D
	inst.name = node_name
	inst.position = pos
	inst.rotation.y = yaw
	_add(parent, inst)
	return inst


func _resonance_stake(parent: Node, node_name: String, pos: Vector3, reset_sec: float) -> StaticBody3D:
	var inst := RESONANCE_STAKE_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as StaticBody3D
	inst.name = node_name
	inst.position = pos
	inst.set("reset_time", reset_sec)
	_add(parent, inst)
	return inst


func _link_stake_partners(stakes: Array) -> void:
	for s in stakes:
		var others := []
		for o in stakes:
			if o != s:
				others.append(o)
		_set_nodepath_array(s, "latch_partners", others)


func _hinged_ramp(parent: Node, node_name: String, pos: Vector3, yaw: float, sc: Vector3, raised_deg: float, dropped_deg: float) -> Node3D:
	var inst := HINGED_RAMP_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
	inst.name = node_name
	inst.position = pos
	inst.rotation.y = yaw
	inst.scale = sc
	inst.set("raised_angle_deg", raised_deg)
	inst.set("dropped_angle_deg", dropped_deg)
	_add(parent, inst)
	return inst


func _topple_pillar(parent: Node, node_name: String, pos: Vector3, yaw: float, sc: Vector3 = Vector3.ONE) -> Node3D:
	var inst := TOPPLE_PILLAR_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
	inst.name = node_name
	inst.position = pos
	inst.rotation.y = yaw
	inst.scale = sc
	_add(parent, inst)
	return inst


func _rune_gate(parent: Node, node_name: String, pos: Vector3, yaw: float, sources: Array, req_all: bool = true) -> Node3D:
	var g := RUNE_GATE_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
	g.name = node_name
	g.position = pos
	g.rotation.y = yaw
	g.set("require_all", req_all)
	_add(parent, g)
	if not sources.is_empty():
		_set_nodepath_array(g, "sources", sources)
	return g


func _arena(parent: Node, arena_name: String, pos: Vector3, radius: float, title: String) -> Area3D:
	var a: Area3D = S_ARENA.new()
	a.name = arena_name
	a.position = pos
	a.set("title", title)
	_add(parent, a)
	var cs := CollisionShape3D.new()
	cs.name = "TriggerShape"
	var cyl := CylinderShape3D.new()
	cyl.radius = radius
	cyl.height = 8.0
	cs.shape = cyl
	cs.position.y = 4.0
	_add(a, cs)
	var w1 := Node3D.new()
	w1.name = "Wave1"
	_add(a, w1)
	var w2 := Node3D.new()
	w2.name = "Wave2"
	_add(a, w2)
	return a


func _chest(parent: Node, chest_name: String, pos: Vector3, amber: int, heal: bool, label: String, start_locked: bool, unlock_sources: Array, locked_hint: String, chest_tier: String) -> StaticBody3D:
	var sealed := false if chest_tier == "wood" else (start_locked or (not unlock_sources.is_empty()))
	var pck: PackedScene = WOOD_CHEST_SCENE
	if chest_tier == "gold":
		pck = GOLD_CHEST_LOCKED_SCENE if sealed else GOLD_CHEST_SCENE
	elif chest_tier == "silver":
		pck = SILVER_CHEST_LOCKED_SCENE if sealed else SILVER_CHEST_SCENE
	var c := pck.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as StaticBody3D
	c.name = chest_name
	c.position = pos
	c.set("chest_tier", chest_tier)
	c.set("amber", amber)
	c.set("heal", heal)
	c.set("label_text", label)
	c.set("start_locked", sealed)
	c.set("is_locked", sealed)
	if locked_hint != "":
		c.set("locked_hint", locked_hint)
	if c.has_method("_build_visuals"):
		c.call("_build_visuals")
	if c.has_method("_sync_seal_visual"):
		c.call("_sync_seal_visual")
	_add(parent, c)
	if not unlock_sources.is_empty():
		_set_nodepath_array(c, "unlock_sources", unlock_sources)
	return c


func _weapon_switch(parent: Node, switch_name: String, pos: Vector3, style: int, weapon: StringName, on_time: float) -> StaticBody3D:
	var scene: PackedScene = WEAPON_WINDMILL_SCENE if style == 0 else WEAPON_TARGET_SCENE
	var ws := scene.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as StaticBody3D
	ws.name = switch_name
	ws.position = pos
	ws.set("style", style)
	ws.set("weapon", weapon)
	ws.set("on_time", on_time)
	_add(parent, ws)
	return ws


func _seed(parent: Node, seed_name: String, pos: Vector3) -> Area3D:
	var s: Area3D = S_SEED.make(seed_name, pos)
	_add(parent, s)
	return s


func _amber(parent: Node, amber_name: String, pos: Vector3, amount: int) -> Area3D:
	var a: Area3D = S_AMBER.new()
	a.name = amber_name
	a.position = pos
	a.set("amount", amount)
	if a.has_method("_build_visuals"):
		a.call("_build_visuals")
	_add(parent, a)
	return a


func _hint_stone(parent: Node, stone_name: String, pos: Vector3, text: String) -> Area3D:
	var h := HINT_STONE_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Area3D
	h.name = stone_name
	h.position = pos
	h.set("text", text)
	_add(parent, h)
	return h


func _enemy(parent: Node, script_res: Script, pos: Vector3, yaw: float, active: bool) -> Node3D:
	var e: Node3D = script_res.new()
	e.name = "%s_%d" % [script_res.resource_path.get_file().get_basename().to_pascal_case(), parent.get_child_count()]
	e.position = pos
	e.rotation.y = yaw
	e.set("start_active", active)
	_add(parent, e)
	return e


func _place_cave_prop(parent: Node, prop_name: String, scene: PackedScene, pos: Vector3, rot_y_deg: float = 0.0, sc: Vector3 = Vector3.ONE) -> Node3D:
	var inst := scene.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
	inst.name = prop_name
	inst.position = pos
	inst.rotation.y = deg_to_rad(rot_y_deg)
	if sc != Vector3.ONE:
		inst.scale = sc
	_add(parent, inst)
	return inst


func _group(parent: Node, group_name: String) -> Node3D:
	var g := Node3D.new()
	g.name = group_name
	_add(parent, g)
	return g


func _add(parent: Node, child: Node) -> void:
	parent.add_child(child)
	if _root != null:
		child.owner = _root


func _set_nodepath_array(target: Node, prop: String, nodes: Array) -> void:
	var paths: Array[NodePath] = []
	for n in nodes:
		if n is Node and is_instance_valid(n):
			paths.append(target.get_path_to(n))
	target.set(prop, paths)


func _set_owner_recursive(node: Node, owner_node: Node) -> void:
	for c in node.get_children():
		if c.owner == null:
			c.owner = owner_node
		_set_owner_recursive(c, owner_node)
