class_name DesertV3Gameplay
extends RefCounted

## Module lắp ghép toàn bộ gameplay cho Sa Mạc Desert V3 (Task 5):
## - Quizzes: Quiz 1, Quiz 2 (embedded_mode), DayNightZone hố, Đại Cổng Kim Tự Tháp, Đuốc, Controller
## - Arenas: 6 Đấu trường chiến đấu (Arena01..Arena06), Arena06 đỉnh Kim Tự Tháp kích hoạt NextMapPortalGoal
## - MainPuzzles: 3 Câu đố cốt truyện chính (Giếng làng, Tháp canh cổ, Đền cổ sa thạch)
## - SecretAreas: Khu vực khóa Tây Bắc & 4 Khu ẩn vũ khí (Búa, Quạt, Súng, Búa + Quạt)
## - Checkpoints (6 điểm), HintStones (5 cột gợi ý), KillZone (-6m), Player (Foxy3D), HUD (GameHud + HudHost)

const L := preload("res://tools/desert_v3_layout.gd")
const BUILDER := preload("res://tools/desert_v3_builder.gd")

const S_LEVEL := preload("res://scripts/level.gd")
const HUD_SCENE := preload("res://ui/hud/game_hud.tscn")
const S_HUD_HOST := preload("res://ui/hud/hud_host.gd")
const S_PLAYER := preload("res://entities/player_3d/foxy_3d.tscn")
const S_GATE_CONTROLLER := preload("res://levels/desert/desert_v3_pyramid_gate_controller.gd")
const S_AQUEDUCT_FLOW_CTRL := preload("res://components/puzzle/aqueduct_flow_controller.gd")
const S_AQUEDUCT_WATER_WHEEL := preload("res://components/puzzle/aqueduct_water_wheel.gd")
const S_CAVE_ROOF_FADER := preload("res://components/puzzle/cave_roof_fader.gd")

const QUIZ1_SCENE := preload("res://levels/desert/rail_puzzle/quiz_1.tscn")
const QUIZ2_SCENE := preload("res://levels/desert/rail_puzzle/quiz_2.tscn")
const BOULDER_SCENE := preload("res://entities/objects/desert/sandstone_boulder.tscn")
const PILLAR_SCENE := preload("res://entities/objects/desert/sandstone_pillar.tscn")
const RUIN_PILLAR_SCENE := preload("res://entities/objects/desert/ruin_pillar.tscn")
const CHECKPOINT_SCENE := preload("res://assets/models/checkpoint/checkpoint.tscn")
const SUN_MOON_TOTEM_SCENE := preload("res://entities/objects/desert/sun_moon_totem.tscn")
const PYRAMID_TORCH_SCENE := preload("res://entities/objects/desert/pyramid_torch.tscn")
const PYRAMID_SPHINX_SCENE := preload("res://entities/objects/desert/pyramid_sphinx.tscn")
const PYRAMID_SEALED_DOOR_SCENE := preload("res://entities/objects/desert/pyramid_sealed_door.tscn")
const BROKEN_PIER_SCENE := preload("res://entities/objects/desert/broken_wooden_pier.tscn")
const STEPPING_STONE_CYAN_PATH := "res://entities/objects/desert/stepping_stone_cyan.tscn"
const QUICKSAND_PIT_SCENE := preload("res://entities/objects/desert/quicksand_pit.tscn")
const SAND_GEYSER_SCENE := preload("res://entities/objects/desert/sand_geyser.tscn")
const WIND_CHIME_SCENE := preload("res://entities/objects/desert/wind_chime_totem.tscn")
const ANCIENT_ZIPLINE_SCENE := preload("res://entities/objects/desert/ancient_zipline.tscn")
const DESERT_ROOT_GATE_SCENE := preload("res://entities/objects/desert/desert_root_gate.tscn")
const DESERT_BRAZIER_SCENE := preload("res://entities/objects/desert/desert_brazier.tscn")
const DESERT_HINT_STONE_SCENE := preload("res://entities/objects/desert/desert_hint_stone.tscn")
const SONG_NAM_WATER_WHEEL_SCENE := preload("res://entities/objects/desert/song_nam_water_wheel.tscn")
const DESERT_LIFT_PLATFORM_SCENE := preload("res://entities/objects/desert/desert_lift_platform.tscn")
const DESERT_CRYPT_PLINTH_SCENE := preload("res://entities/objects/desert/desert_crypt_plinth.tscn")
const DESERT_PRESSURE_SWITCH_SCENE := preload("res://entities/objects/desert/desert_pressure_switch.tscn")
const DESERT_SHOT_BLOCKER_SCENE := preload("res://entities/objects/desert/desert_shot_blocker.tscn")
const DESERT_CRUMBLE_BRIDGE_SCENE := preload("res://entities/objects/desert/desert_crumble_bridge.tscn")
const DESERT_BLOWABLE_SAND_PILE_SCENE := preload("res://entities/objects/desert/desert_blowable_sand_pile.tscn")
const BLAST_ROCK_PILE_SCENE := preload("res://entities/objects/desert/blast_rock_pile.tscn")
const DESERT_PUSH_BOULDER_SCENE := preload("res://entities/objects/desert/desert_push_boulder.tscn")
const DESERT_WEAPON_PUSH_BOULDER_SCENE := preload("res://entities/objects/desert/desert_weapon_push_boulder.tscn")
const DESERT_VAULT_PLINTH_SCENE := preload("res://entities/objects/desert/desert_vault_plinth.tscn")
const DESERT_WEAPON_WINDMILL_SCENE := preload("res://entities/objects/desert/desert_weapon_windmill.tscn")
const DESERT_WEAPON_STAKE_SCENE := preload("res://entities/objects/desert/desert_weapon_stake.tscn")
const DESERT_WEAPON_TARGET_SCENE := preload("res://entities/objects/desert/desert_weapon_target.tscn")
const DESERT_SWORD_SEAL_SCENE := preload("res://entities/objects/desert/desert_sword_seal.tscn")
const DESERT_QUARRY_CRANE_SCENE := preload("res://entities/objects/desert/desert_quarry_crane.tscn")
const TORN_TENT_LARGE_SCENE := preload("res://entities/objects/desert/torn_tent_large.tscn")
const TORN_TENT_SMALL_SCENE := preload("res://entities/objects/desert/torn_tent_small.tscn")
const CAMPFIRE_SCENE := preload("res://entities/objects/desert/desert_extinguished_campfire.tscn")
const RUINED_HOUSE_A_SCENE := preload("res://entities/objects/desert/ruined_house_a.tscn")
const RUINED_HOUSE_B_SCENE := preload("res://entities/objects/desert/ruined_house_b.tscn")
const CART_EMPTY_SCENE := preload("res://entities/objects/desert/desert_cart_empty.tscn")
const CART_BARREL_SCENE := preload("res://entities/objects/desert/desert_cart_barrel.tscn")
const CART_SUPPLIES_SCENE := preload("res://entities/objects/desert/desert_cart_supplies.tscn")
const BARREL_STACK_SCENE := preload("res://entities/objects/desert/desert_barrel_stack.tscn")
const RUINED_CRATES_SCENE := preload("res://entities/objects/desert/desert_ruined_crates.tscn")
const SUPPLY_PILE_SCENE := preload("res://entities/objects/desert/desert_supply_pile.tscn")
const POTTERY_GROUP_SCENE := preload("res://entities/objects/desert/desert_pottery_group.tscn")
const BROKEN_FENCE_SCENE := preload("res://entities/objects/desert/desert_broken_fence.tscn")
const PYRAMID_SARCOPHAGUS_SCENE := preload("res://entities/objects/desert/pyramid_sarcophagus.tscn")
const PYRAMID_CANOPIC_SCENE := preload("res://entities/objects/desert/pyramid_canopic_jars.tscn")
const DESERT_SKULL_SCENE := preload("res://entities/objects/desert/desert_skull.tscn")
const ARENA_WALL_CURVED_SCENE := preload("res://entities/objects/desert/arena_wall_curved.tscn")
const ARENA_WALL_CURVED_HALF_SCENE := preload("res://entities/objects/desert/arena_wall_curved_half.tscn")
const ARENA_WALL_CURVED_SHOULDER_SCENE := preload("res://entities/objects/desert/arena_wall_curved_shoulder.tscn")
const ARENA_WALL_STRAIGHT_EW_SCENE := preload("res://entities/objects/desert/arena_wall_straight_ew.tscn")
const ARENA_WALL_STRAIGHT_NS_SCENE := preload("res://entities/objects/desert/arena_wall_straight_ns.tscn")
const ARENA_WALL_BROKEN_SCENE := preload("res://entities/objects/desert/arena_wall_broken_corner.tscn")
const ARENA_WALL_PILLAR_SCENE := preload("res://entities/objects/desert/arena_wall_gate_pillar.tscn")
const ARENA_WEAPON_RACK_SCENE := preload("res://entities/objects/desert/arena_weapon_rack.tscn")
const ARENA_DRY_BONES_SCENE := preload("res://entities/objects/desert/arena_dry_bones.tscn")
const ARENA_HORNED_SKULL_SCENE := preload("res://entities/objects/desert/arena_horned_skull.tscn")
const ARENA_CROSSED_SPEARS_SCENE := preload("res://entities/objects/desert/arena_crossed_spears.tscn")
const OASIS_FLOATING_CRATES_SCENE := preload("res://entities/objects/desert/oasis_floating_crates.tscn")
const OASIS_FLOATING_PLANK_SCENE := preload("res://entities/objects/desert/oasis_floating_plank.tscn")
const WIND_FLAME_BRAZIER_SCENE := preload("res://entities/objects/desert/wind_flame_brazier.tscn")
const AQUEDUCT_MOD_SLUICE_SCENE := preload("res://entities/objects/desert/aqueduct_mod_sluice.tscn")
const AQUEDUCT_MOD_PILLAR_SCENE := preload("res://entities/objects/desert/aqueduct_mod_pillar.tscn")
const AQUEDUCT_MOD_HUB_SCENE := preload("res://entities/objects/desert/aqueduct_mod_hub.tscn")
const AQUEDUCT_MOD_BASIN_SCENE := preload("res://entities/objects/desert/aqueduct_mod_basin.tscn")
const AQUEDUCT_SLUICE_GATE_SCENE := AQUEDUCT_MOD_SLUICE_SCENE
const AQUEDUCT_PILLAR_STRAIGHT_SCENE := AQUEDUCT_MOD_PILLAR_SCENE
const AQUEDUCT_ROTATABLE_TROUGH_SCENE := AQUEDUCT_MOD_HUB_SCENE
const AQUEDUCT_CORNER_FIXED_SCENE := AQUEDUCT_MOD_HUB_SCENE
const AQUEDUCT_CATCH_BASIN_SCENE := AQUEDUCT_MOD_BASIN_SCENE
const S_AQUEDUCT_TIER_SPEC := preload("res://components/puzzle/aqueduct_tier_spec.gd")

const WOOD_CHEST_SCENE := preload("res://entities/objects/chests/wood_chest.tscn")
const SILVER_CHEST_SCENE := preload("res://entities/objects/chests/silver_chest.tscn")
const SILVER_CHEST_LOCKED_SCENE := preload("res://entities/objects/chests/silver_chest_locked.tscn")
const GOLD_CHEST_SCENE := preload("res://entities/objects/chests/gold_chest.tscn")
const GOLD_CHEST_LOCKED_SCENE := preload("res://entities/objects/chests/gold_chest_locked.tscn")

const S_SAND_GEYSER_SOURCE := true
const S_SOURCE_BRIDGE := preload("res://components/puzzle/source_driven_bridge.gd")
const S_ROOT_GATE := preload("res://components/puzzle/root_gate.gd")
const S_ARENA := preload("res://components/arena_encounter.gd")
const S_DAY_NIGHT_ZONE := preload("res://components/day_night_zone.gd")
const S_PRESSURE_SWITCH := preload("res://components/puzzle/pressure_switch.gd")
const S_PUSH_BOULDER := preload("res://components/hazards/push_boulder.gd")
const SOLAR_MIRROR_SCENE := preload("res://entities/objects/desert/solar_mirror.tscn")
const LIGHT_OBELISK_SCENE := preload("res://entities/objects/desert/light_obelisk.tscn")
const HIEROGLYPH_DIAL_SCENE := preload("res://entities/objects/desert/hieroglyph_dial.tscn")
const S_WEAPON_SWITCH := preload("res://components/puzzle/weapon_switch.gd")
const S_WEAPON_PUSH_BOULDER := preload("res://components/puzzle/weapon_push_boulder.gd")
const S_BLOWABLE_SAND := preload("res://components/puzzle/blowable_sand_pile.gd")
const S_LIFT := preload("res://components/puzzle/lift_platform.gd")
const S_WATER_WHEEL_PATH := "res://components/puzzle/water_wheel.gd"
const S_CRUMBLE := preload("res://components/hazards/crumble_bridge.gd")
const S_STEP_BLOCK := preload("res://components/puzzle/desert_step_block.gd")
const S_SOCKET_PLATE := preload("res://components/puzzle/desert_socket_plate.gd")
const S_RESET_PEDESTAL := preload("res://components/puzzle/desert_reset_pedestal.gd")
const S_REFLECTOR_BLOCK := preload("res://components/puzzle/desert_reflector_block.gd")
const S_PLATE_TARGET := preload("res://components/puzzle/plate_popup_target.gd")
const S_CHEST := preload("res://components/pickups/treasure_chest.gd")
const S_SEED := preload("res://components/collectible_seed.gd")
const S_AMBER := preload("res://components/pickups/amber_pickup.gd")
const S_HINT := preload("res://components/puzzle/hint_stone.gd")
const S_GOAL := preload("res://components/level_goal.gd")
const S_PYRAMID_BOSS_PORTAL := preload("res://components/pyramid_boss_portal.gd")
const S_KILL := preload("res://components/kill_zone.gd")

# Quái sa mạc
const S_SCARAB := preload("res://entities/enemies/desert/desert_scarab.gd")
const S_VULTURE := preload("res://entities/enemies/desert/desert_vulture.gd")
## Kẻ xâm lấn (12/2026): Bọ Nhảy Thủy Tinh (nhảy đè theo vòng đỏ) + Sứa Nắng (gọi cột nắng đón đầu)
const S_GLASS_HOPPER := preload("res://entities/enemies/desert/desert_glass_hopper.gd")
const S_SUN_JELLY := preload("res://entities/enemies/desert/desert_sun_jelly.gd")
## Khắc chế Kiếm (12/2026 – cần Quạt): Bọ Khiên Gương (gương phía trước) + Miệng Cồn Cát (vùi dưới gò cát)
const S_MIRROR_MITE := preload("res://entities/enemies/desert/desert_mirror_mite.gd")
const S_DUNE_MAW := preload("res://entities/enemies/desert/desert_dune_maw.gd")
## Moveset mới (12/2026): Mắt Hải Đăng (tia quét sát đất – nhảy qua) + Bọ Song Sinh (đi theo cặp, dây điện nối đôi)
const S_BEACON_EYE := preload("res://entities/enemies/desert/desert_beacon_eye.gd")
const S_TWIN_LINKER := preload("res://entities/enemies/desert/desert_twin_linker.gd")
const S_SCORPION := preload("res://entities/enemies/desert/desert_scorpion.gd")
const S_SAND_LIZARD := preload("res://entities/enemies/desert/desert_sand_lizard.gd")
const S_SAND_VIPER := preload("res://entities/enemies/desert/desert_sand_viper.gd")
const S_ASH_ADDER := preload("res://entities/enemies/desert/desert_ash_adder.gd")
const S_SANDSTONE_GOLEM := preload("res://entities/enemies/desert/desert_sandstone_golem.gd")
const S_DUNE_COBRA := preload("res://entities/enemies/desert/desert_dune_cobra.gd")
const S_SANDSTORM_WRAITH := preload("res://entities/enemies/desert/desert_sandstorm_wraith.gd")

var _root: Node3D
var _gp: Node3D
var _quizzes: Node3D
var _arenas: Node3D
var _main_puzzles: Node3D
var _secret_areas: Node3D
var _arena14: Area3D
var _boulder_mesh: Mesh
var _aqueduct_cave_wheel: Node
var _cave_bridge_switch: Node


func build(builder: Object, root: Node3D) -> void:
	_root = root
	_gp = _group(_root, "Gameplay")
	_quizzes = _group(_gp, "Quizzes")
	_arenas = _group(_gp, "Arenas")
	_main_puzzles = _group(_gp, "MainPuzzles")
	_secret_areas = _group(_gp, "SecretAreas")

	_build_quizzes_and_grand_gate()
	_build_arenas()
	_build_main_puzzles()
	_build_secret_areas()
	# Nạp động hệ thống chỉ đường diegetic sau khi toàn bộ câu đố & bánh xe nước đã dựng xong
	if ResourceLoader.exists("res://tools/desert_v3_wayfinding.gd"):
		var wf_script := ResourceLoader.load("res://tools/desert_v3_wayfinding.gd") as GDScript
		if wf_script != null:
			wf_script.new().build(builder, _root, _gp, _cave_bridge_switch if _cave_bridge_switch != null else _aqueduct_cave_wheel)
	_build_progression()
	_build_checkpoints()
	_build_hint_stones()
	_build_kill_zone()
	_build_player_and_hud()
	_set_owner_recursive(_gp, _root)


# =====================================================================
# A. Quizzes & Đại Cổng Kim Tự Tháp
# =====================================================================

func _build_quizzes_and_grand_gate() -> void:
	# 1. Quiz 1 Pit (center (74, -28), floor y = 5.8m)
	var quiz1: Node3D = QUIZ1_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	quiz1.name = "Quiz1"
	quiz1.position = Vector3(65.0, 5.81, -38.0)
	quiz1.set("embedded_mode", true)
	_add(_quizzes, quiz1)

	# 2. Quiz 2 Pit (center (74, 20), floor y = 5.8m)
	var quiz2: Node3D = QUIZ2_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	quiz2.name = "Quiz2"
	quiz2.position = Vector3(64.0, 5.81, 9.0)
	quiz2.set("embedded_mode", true)
	_add(_quizzes, quiz2)

	# 3. Cửa Đá Đôi Phong Ấn ngay lối vào Kim Tự Tháp (X=113.2, Z=-4.0, mặt chính quay Tây -X)
	var sealed_door: Node3D = PYRAMID_SEALED_DOOR_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	sealed_door.name = "PyramidSealedDoor"
	sealed_door.position = Vector3(113.2, 7.0, -4.0)
	sealed_door.rotation.y = PI * 0.5
	_add(_quizzes, sealed_door)

	# Tiền sảnh Kim Tự Tháp: 2 Đuốc sát cửa hầm & 2 Tượng Đại Nhân Sư đối xứng hai cánh Bắc/Nam
	var forecourt := _group(_quizzes, "PyramidForecourtDecor")
	for ft_spec in [
		["ForecourtTorch_EN", Vector3(110.5, 7.0, -8.5)],
		["ForecourtTorch_ES", Vector3(110.5, 7.0, 0.5)],
	]:
		var ftorch := PYRAMID_TORCH_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as StaticBody3D
		ftorch.name = String(ft_spec[0])
		ftorch.position = ft_spec[1]
		_add(forecourt, ftorch)

	for sx_spec in [
		["PyramidSphinx_North", Vector3(104.0, 7.0, -22.0), PI * 0.5],
		["PyramidSphinx_South", Vector3(104.0, 7.0, 14.0), PI * 0.5],
	]:
		var sphinx := PYRAMID_SPHINX_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as StaticBody3D
		sphinx.name = String(sx_spec[0])
		sphinx.position = sx_spec[1]
		sphinx.rotation.y = float(sx_spec[2])
		sphinx.scale = Vector3.ONE * 1.5
		_add(forecourt, sphinx)

	# Controller điều khiển cầu lửa & mở cửa Kim Tự Tháp khi giải Quiz 1 + Quiz 2
	var ctrl: Node3D = S_GATE_CONTROLLER.new()
	ctrl.name = "PyramidGateController"
	_add(_quizzes, ctrl)
	ctrl.set("quiz1_path", ctrl.get_path_to(quiz1))
	ctrl.set("quiz2_path", ctrl.get_path_to(quiz2))
	ctrl.set("gate_path", ctrl.get_path_to(sealed_door))


# =====================================================================
# B. 11 Đấu Trường Chiến Đấu (Arena01..Arena05, Arena07..Arena09, Arena12..Arena14)
# =====================================================================

func _build_arenas() -> void:
	# 1. Arena01_SouthValleyPatrol (Valley approach (-48, 43)): Onboarding skirmish (Scarabs + Vultures)
	var a01 := _group(_arenas, "Arena01_SouthValleyPatrol")
	a01.position = BUILDER.p_at(-48.0, 43.0)
	_enemy(a01, S_SCARAB, Vector3(-2.2, 0.05, -2.0), 0.0, true)
	_enemy(a01, S_SCARAB, Vector3(2.2, 0.05, -1.2), PI * 0.5, true)
	_enemy(a01, S_SCARAB, Vector3(0.4, 0.05, 2.2), PI, true)
	_enemy(a01, S_SUN_JELLY, Vector3(-1.6, 0.05, 1.0), 0.0, true)
	_enemy(a01, S_VULTURE, Vector3(1.6, 1.6, -1.6), -PI * 0.5, true)
	_amber(a01, "AmberReward1", Vector3(-1.0, 0.4, 0.0), 1)
	_amber(a01, "AmberReward2", Vector3(1.0, 0.4, 0.0), 1)
	_amber(a01, "AmberReward3", Vector3(0.0, 0.4, 1.2), 1)
	var a01_wood := _chest(_arenas, "Chest_SouthValleyPatrol", BUILDER.p_at(-52.5, 46.5), 2, false, "Rương Gỗ Thung Lũng", false, [], "", "wood")
	a01_wood.rotation.y = deg_to_rad(30.0)

	# 2. Nghi thức Đài Lửa Gió (thử thách phụ Lòng chảo Tây Bắc, 12/2026 – gộp Đấu trường 02 + đài lửa gió cũ):
	#    4 đài lửa quanh bãi ngay chân thang Đông Nam (thấy ngay khi xuống thung lũng); đài nguồn cháy sẵn, mỗi lần
	#    thổi lửa sang đài mới → 1 đợt quái; hạ hết mới thổi tiếp; thắp đủ 4 đài → mở Rương Đài Lửa Gió.
	_build_fire_ritual()

	# 3. Arena03_OasisBanditCamp ((64, 55), TraiCuopOcDao)
	var a03 := _arena(_arenas, "Arena03_OasisBanditCamp", BUILDER.p_at(64.0, 55.0), 15.0, "Trại Cướp Ốc Đảo")
	var w1_03 := a03.get_node("Wave1")
	_enemy(w1_03, S_SCORPION, Vector3(-2.5, 0.05, -2.2), 0.0, false)
	_enemy(w1_03, S_SCORPION, Vector3(2.5, 0.05, -2.2), 0.0, false)
	_enemy(w1_03, S_TWIN_LINKER, Vector3(-3.8, 0.05, 2.0), PI * 0.5, false)
	_enemy(w1_03, S_TWIN_LINKER, Vector3(3.8, 0.05, 2.0), -PI * 0.5, false)
	_enemy(w1_03, S_GLASS_HOPPER, Vector3(0.0, 0.05, 3.0), PI, false)
	var w2_03 := a03.get_node("Wave2")
	_enemy(w2_03, S_SANDSTONE_GOLEM, Vector3(0.0, 0.05, -1.5), 0.0, false)
	_enemy(w2_03, S_ASH_ADDER, Vector3(-3.8, 0.05, 2.2), PI, false)
	_enemy(w2_03, S_BEACON_EYE, Vector3(3.8, 0.05, 2.2), PI, false)
	_enemy(w2_03, S_VULTURE, Vector3(0.0, 1.6, 1.5), 0.0, false)
	var a03_chest_pos := BUILDER.p_at(64.0, 42.5)
	_vault_plinth(_arenas, "BanditVault", a03_chest_pos)
	var a03_chest := _chest(_arenas, "Chest_BanditVault", a03_chest_pos, 3, true, "Rương Trại Cướp", true, [], "", "silver")
	_set_nodepath_array(a03, "reward_gates", [a03_chest])
	_seed(_arenas, "Seed_BanditCamp", BUILDER.p_at(65.8, 42.5))

	# 4. Arena04_TempleCourtyard ((14, -49.5), NuiDen approach — Elite: Sandstorm Wraith)
	var a04 := _arena(_arenas, "Arena04_TempleCourtyard", BUILDER.p_at(14.0, -49.5), 12.0, "Tiền Sảnh Đền Cổ")
	var w1_04 := a04.get_node("Wave1")
	_enemy(w1_04, S_ASH_ADDER, Vector3(-3.2, 0.05, -2.0), 0.0, false)
	_enemy(w1_04, S_ASH_ADDER, Vector3(3.2, 0.05, -2.0), 0.0, false)
	_enemy(w1_04, S_VULTURE, Vector3(-2.2, 1.6, 2.0), PI, false)
	_enemy(w1_04, S_VULTURE, Vector3(2.2, 1.6, 2.0), PI, false)
	_enemy(w1_04, S_MIRROR_MITE, Vector3(0.0, 0.05, 0.0), 0.0, false)
	var w2_04 := a04.get_node("Wave2")
	_enemy(w2_04, S_SANDSTORM_WRAITH, Vector3(0.0, 0.05, -1.2), 0.0, false)
	_enemy(w2_04, S_SAND_VIPER, Vector3(-3.2, 0.05, 2.2), PI, false)
	_enemy(w2_04, S_SAND_VIPER, Vector3(3.2, 0.05, 2.2), PI, false)
	_enemy(w2_04, S_SAND_LIZARD, Vector3(-3.8, 0.05, -1.5), 0.0, false)
	var a04_chest_pos := BUILDER.p_at(22.5, -49.5)
	_vault_plinth(_arenas, "TempleCourtyardVault", a04_chest_pos)
	var a04_chest := _chest(_arenas, "Chest_Arena04", a04_chest_pos, 3, true, "Rương Tiền Sảnh Đền", true, [], "", "gold")
	_set_nodepath_array(a04, "reward_gates", [a04_chest])

	# 5. Arena05_RuinsPlateau ((42, -4), CaoNguyenTanTich — Elite: Sandstorm Wraith)
	var a05 := _arena(_arenas, "Arena05_RuinsPlateau", BUILDER.p_at(42.0, -4.0), 14.0, "Cao Nguyên Tàn Tích")
	var w1_05 := a05.get_node("Wave1")
	_enemy(w1_05, S_SANDSTONE_GOLEM, Vector3(0.0, 0.05, -2.5), 0.0, false)
	_enemy(w1_05, S_SAND_LIZARD, Vector3(-4.0, 0.05, -2.0), 0.0, false)
	_enemy(w1_05, S_SAND_LIZARD, Vector3(4.0, 0.05, -2.0), 0.0, false)
	_enemy(w1_05, S_SCORPION, Vector3(-2.8, 0.05, 2.5), PI, false)
	_enemy(w1_05, S_DUNE_MAW, Vector3(2.8, 0.05, 2.5), PI, false)
	var w2_05 := a05.get_node("Wave2")
	_enemy(w2_05, S_SANDSTORM_WRAITH, Vector3(0.0, 0.05, -1.5), 0.0, false)
	_enemy(w2_05, S_ASH_ADDER, Vector3(-3.2, 0.05, 2.8), PI, false)
	_enemy(w2_05, S_ASH_ADDER, Vector3(3.2, 0.05, 2.8), PI, false)
	_enemy(w2_05, S_SUN_JELLY, Vector3(3.5, 0.05, -2.5), -PI * 0.5, false)
	var a05_chest_pos := BUILDER.p_at(33.5, -7.5)
	_vault_plinth(_arenas, "RuinsArenaVault", a05_chest_pos)
	var a05_chest := _chest(_arenas, "Chest_Arena05", a05_chest_pos, 3, true, "Rương Cao Nguyên Tàn Tích", true, [], "", "gold")
	_set_nodepath_array(a05, "reward_gates", [a05_chest])

	# Tường vô hình chuyển cảnh vào phòng Boss riêng ngay sau cửa hầm phía Tây của Kim Tự Tháp (115.0, 7.0, -4.0 — rút ~80% quãng đường từ cửa 113.2)
	var goal := Area3D.new()
	goal.name = "NextMapPortalGoal"
	goal.position = Vector3(115.0, 7.0, -4.0)
	goal.collision_layer = 0
	goal.collision_mask = 3
	goal.set_script(S_PYRAMID_BOSS_PORTAL)
	goal.set("start_active", true)
	goal.set("invisible_trigger", true)
	goal.set("target_scene_path", "res://levels/desert/pyramid_boss_room.tscn")
	goal.set("transition_message", "Bước vào Lăng Mộ Pharaoh...")
	_add(_arenas, goal)

	var goal_cs := CollisionShape3D.new()
	goal_cs.name = "CollisionShape3D"
	var goal_box := BoxShape3D.new()
	goal_box.size = Vector3(1.2, 6.4, 7.4)
	goal_cs.shape = goal_box
	goal_cs.position = Vector3(0.0, 3.2, 0.0)
	_add(goal, goal_cs)

	# 7. Arena07_AoLangNorth: đã bỏ (12/2026) – khởi đầu ở Làng không có đợt quái / rương, cổng Làng mở sẵn.
	_seed(_arenas, "Seed_AoLangArena", BUILDER.p_at(-101.5, 29.2))

	# 8. Arena08_BoSongNam ((-24, 66), BoSongNam)
	var a08 := _arena(_arenas, "Arena08_BoSongNam", BUILDER.p_at(-24.0, 66.0), 9.5, "Bờ Sông Nam")
	var w1_08 := a08.get_node("Wave1")
	_enemy(w1_08, S_SAND_VIPER, Vector3(-2.5, 0.05, -2.0), 0.0, false)
	_enemy(w1_08, S_SAND_VIPER, Vector3(2.8, 0.05, -2.0), 0.0, false)
	_enemy(w1_08, S_GLASS_HOPPER, Vector3(-2.2, 0.05, 2.0), PI, false)
	_enemy(w1_08, S_SCARAB, Vector3(2.2, 0.05, 2.0), PI, false)
	var w2_08 := a08.get_node("Wave2")
	_enemy(w2_08, S_MIRROR_MITE, Vector3(0.0, 0.05, -1.5), 0.0, false)
	_enemy(w2_08, S_SAND_LIZARD, Vector3(-3.2, 0.05, 2.2), PI, false)
	_enemy(w2_08, S_SAND_LIZARD, Vector3(3.2, 0.05, 2.2), PI, false)
	_enemy(w2_08, S_VULTURE, Vector3(-1.5, 1.6, 0.5), 0.0, false)
	var a08_chest_pos := BUILDER.p_at(-24.0, 72.5)
	_vault_plinth(_arenas, "Arena08Vault", a08_chest_pos)
	var a08_chest := _chest(_arenas, "Chest_Arena08", a08_chest_pos, 3, true, "Rương Bờ Sông Nam", true, [], "", "silver")
	_set_nodepath_array(a08, "reward_gates", [a08_chest])
	_amber(_arenas, "Amber_Arena08", BUILDER.p_at(-22.2, 72.5), 1)

	# 9. Arena09_HoOcDaoMeadow ((28, 21), HoOcDao NE)
	var a09 := _arena(_arenas, "Arena09_HoOcDaoMeadow", BUILDER.p_at(28.0, 21.0), 8.5, "Đồng Cỏ Hồ Ốc Đảo")
	var w1_09 := a09.get_node("Wave1")
	_enemy(w1_09, S_VULTURE, Vector3(-2.5, 1.6, 1.0), 0.0, false)
	_enemy(w1_09, S_SUN_JELLY, Vector3(2.5, 0.05, 1.0), PI, false)
	_enemy(w1_09, S_SAND_VIPER, Vector3(-2.2, 0.05, 3.2), PI, false)
	_enemy(w1_09, S_SAND_VIPER, Vector3(2.2, 0.05, 3.2), PI, false)
	var w2_09 := a09.get_node("Wave2")
	_enemy(w2_09, S_ASH_ADDER, Vector3(-3.0, 0.05, 1.2), 0.0, false)
	_enemy(w2_09, S_ASH_ADDER, Vector3(3.0, 0.05, 1.2), 0.0, false)
	_enemy(w2_09, S_DUNE_MAW, Vector3(0.0, 0.05, 2.5), PI, false)
	_enemy(w2_09, S_SAND_LIZARD, Vector3(0.0, 0.05, 4.0), PI, false)
	var a09_chest_pos := BUILDER.p_at(28.0, 14.8)
	_vault_plinth(_arenas, "Arena09Vault", a09_chest_pos)
	var a09_chest := _chest(_arenas, "Chest_Arena09", a09_chest_pos, 3, false, "Rương Thảo Nguyên Ốc Đảo", true, [], "", "silver")
	_set_nodepath_array(a09, "reward_gates", [a09_chest])
	_seed(_arenas, "Seed_Arena09", BUILDER.p_at(29.8, 14.8))

	# Stage 1: Tạm gỡ Arena10_DapNuiBac và Arena11_HoThuongNguon (cùng rương, hạt giống, hổ phách) trước khi thiết kế lại quái và phần thưởng vùng Tây Bắc ở Stage 3.

	# 12. Arena12_ThacNuocDen: đã bỏ (12/2026) – thềm phía trên bậc Tiền đền giờ là tường chắn, không còn rương / quái.

	# 14. Arena14_QuangTruongCapTruot ((110, 44), Khu 17 Quảng Trường Cáp Trượt — Elite: Dune Cobra)
	_arena14 = _arena(_arenas, "Arena14_QuangTruongCapTruot", BUILDER.p_at(110.0, 44.0), 10.5, "Quảng Trường Cáp Trượt")
	var w1_14 := _arena14.get_node("Wave1")
	_enemy(w1_14, S_SANDSTONE_GOLEM, Vector3(0.0, 0.05, -2.5), 0.0, false)
	_enemy(w1_14, S_SAND_LIZARD, Vector3(-3.5, 0.05, 2.8), PI, false)
	_enemy(w1_14, S_BEACON_EYE, Vector3(3.5, 0.05, 2.8), PI, false)
	_enemy(w1_14, S_SCARAB, Vector3(-3.5, 0.05, -2.0), 0.0, false)
	_enemy(w1_14, S_GLASS_HOPPER, Vector3(3.5, 0.05, -2.0), 0.0, false)
	var w2_14 := _arena14.get_node("Wave2")
	_enemy(w2_14, S_DUNE_COBRA, Vector3(0.0, 0.05, 0.0), 0.0, false)
	_enemy(w2_14, S_SAND_VIPER, Vector3(-3.5, 0.05, -2.8), 0.0, false)
	_enemy(w2_14, S_SAND_VIPER, Vector3(3.5, 0.05, -2.8), 0.0, false)
	_enemy(w2_14, S_VULTURE, Vector3(1.5, 1.6, 3.2), PI, false)
	var a14_chest_pos := BUILDER.p_at(118.3, 44.0)
	_vault_plinth(_arenas, "ZiplineSquareVault", a14_chest_pos)
	var a14_chest := _chest(_arenas, "ZiplineSquareChest", a14_chest_pos, 3, true, "Kho Báu Cáp Trượt", true, [], "", "gold")
	_set_nodepath_array(_arena14, "reward_gates", [a14_chest])
	_seed(_arenas, "ZiplineSeed", BUILDER.p_at(118.3, 45.8))


# =====================================================================
# C. Main-Path Desert Puzzles + 5 GDD Clusters + Ancient Zipline (Khu 17)
# =====================================================================

func _build_main_puzzles() -> void:
	# 5 Rương Gỗ (rương thường, mặc định KHÔNG khóa) rải ở các điểm khám phá & tiền đồn
	var w_bazaar := _chest(_main_puzzles, "Chest_VillageBazaar", BUILDER.p_at(-78.5, 29.0), 2, false, "Rương Gỗ Chợ Làng", false, [], "", "wood")
	w_bazaar.rotation.y = deg_to_rad(15.0)
	var w_cross := _chest(_main_puzzles, "Chest_Crossroads", BUILDER.p_at(-10.7, 34.1), 2, false, "Rương Gỗ Ngã Tư", false, [], "", "wood")
	w_cross.rotation.y = deg_to_rad(-32.0)
	var w_tent := _chest(_main_puzzles, "Chest_BanditCampTent", BUILDER.p_at(58.5, 64.5), 2, false, "Rương Gỗ Trại Cướp", false, [], "", "wood")
	w_tent.rotation.y = deg_to_rad(-45.0)
	var w_avenue := _chest(_main_puzzles, "Chest_AvenueGuard", BUILDER.p_at(68.0, -7.5), 2, false, "Rương Gỗ Đại Lộ", false, [], "", "wood")
	w_avenue.rotation.y = deg_to_rad(-90.0)
	_chest(_main_puzzles, "Chest_TempleApproach", BUILDER.p_at(22.5, -44.8), 2, false, "Rương Gỗ Tiền Sảnh Đền", false, [], "", "wood")

	# 3. Puzzle03_TempleTorchHieroglyph ((14, -68.5) trên DenCoSaThach, y = 13.0m):
	#    Đền Cổ Pylon Ai Cập cỡ lớn + Câu đố Kiếm & Búa (Đập đá nứt + Chém đứt 2 Trụ Dây Bùa Kiếm -> mở Rương Di Vật trên Bệ Thờ nội điện)
	var p03 := _group(_main_puzzles, "Puzzle03_TempleTorchHieroglyph")
	p03.position = Vector3(14.0, 13.0, -68.5)

	var torch1: Node3D = PYRAMID_TORCH_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	torch1.name = "TempleTorchLeft"
	torch1.position = Vector3(-4.2, 0.0, 7.2)
	_add(p03, torch1)

	var torch2: Node3D = PYRAMID_TORCH_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	torch2.name = "TempleTorchRight"
	torch2.position = Vector3(4.2, 0.0, 7.2)
	_add(p03, torch2)

	var seal_w := DESERT_SWORD_SEAL_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as StaticBody3D
	seal_w.name = "TempleSwordSeal_West"
	seal_w.position = Vector3(-11.2, 0.0, 3.5)
	_add(p03, seal_w)

	var seal_e := DESERT_SWORD_SEAL_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as StaticBody3D
	seal_e.name = "TempleSwordSeal_East"
	seal_e.position = Vector3(11.2, 0.0, 1.0)
	_add(p03, seal_e)

	_blast_rock_pile(p03, "TempleCrackedRock", Vector3(11.2, 0.0, 4.2), Vector3(2.4, 1.9, 2.0), 0.15, 311)

	var v03_pos := Vector3(0.0, 1.40, -3.85)
	_vault_plinth(p03, "TempleSanctum", v03_pos)
	_chest(p03, "Chest_TempleSanctum", v03_pos, 3, true, "Di Vật Đền Cổ", true, [seal_w, seal_e], "Dùng Búa phá đá chắn rồi dùng Kiếm chém đứt 2 Trụ Dây Bùa Cổ hai bên Đền để giải phong ấn!", "gold")
	_seed(p03, "Seed_TempleSanctum", Vector3(1.25, 1.40, -3.85))

	# -----------------------------------------------------------------
	# GDD Cluster 1: Bến gỗ Ao Làng (trang trí thuần túy) & Hồ Ốc Đảo Parkour
	# -----------------------------------------------------------------
	var c1 := _group(_main_puzzles, "Cluster1_AoLangHoOcDao")

	var aolang := _group(c1, "AoLangPuzzle")
	var pier: Node3D = BROKEN_PIER_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	pier.name = "AoLangPier"
	pier.position = Vector3(-87.0, 2.08, 40.5)
	pier.rotation.y = PI * 0.5
	pier.scale = Vector3(1.0, 1.0, 0.56)
	_add(aolang, pier)

	var hoocdao := _group(c1, "HoOcDaoPuzzle")
	var parkour_specs := [
		["OasisParkour_Plank1", OASIS_FLOATING_PLANK_SCENE, Vector3(12.4, 2.62, 38.8), deg_to_rad(-24.0)],
		["OasisParkour_Crates1", OASIS_FLOATING_CRATES_SCENE, Vector3(16.2, 2.28, 39.2), deg_to_rad(32.0)],
		["OasisParkour_Plank2", OASIS_FLOATING_PLANK_SCENE, Vector3(18.8, 2.62, 42.3), deg_to_rad(-58.0)],
	]
	for pk in parkour_specs:
		var p_node := (pk[1] as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as StaticBody3D
		p_node.name = pk[0]
		p_node.position = pk[2]
		p_node.rotation.y = float(pk[3])
		_add(hoocdao, p_node)

	_chest(hoocdao, "OasisIslandChest", Vector3(25.5, 3.0, 48.0), 3, true, "Kho Báu Đảo Ốc Đảo", false, [], "", "gold")
	_seed(hoocdao, "OasisIslandSeed", Vector3(27.1, 3.0, 48.0))

	# -----------------------------------------------------------------
	# GDD Cluster 2: Cồn Cát (Quicksand, Sokoban 7x5 giới hạn viền + chướng ngại đá + Quạt thổi cát)
	# -----------------------------------------------------------------
	var c2 := _group(_main_puzzles, "Cluster2_ConCat")
	# Cát lún: đã bỏ toàn bộ (12/2026)

	var ct := _group(c2, "ConCatTerracePuzzle")
	var ct_y := BUILDER.terrain_height_at(-42.0, 25.0)

	# Viền đá hình chữ nhật thấp (0.58m) bao trọn lưới 7x5 (x in [-49..-35], z in [20..30]):
	# Chặn cứng ray_low (+0.50m) của DesertStepBlock không bị đẩy ra ngoài, nhưng Foxy vẫn nhảy qua thoải mái.
	var border_frame := _group(ct, "ConCatBorderFrame")
	var curb_mat := _make_sandstone_mat(Color(0.80, 0.65, 0.45), false)
	var cap_mat := _make_sandstone_mat(Color(0.64, 0.49, 0.34), true)
	for edge in [
		["BorderNorth", Vector3(-42.0, ct_y + 0.29, 19.79), Vector3(14.84, 0.58, 0.42)],
		["BorderSouth", Vector3(-42.0, ct_y + 0.29, 30.21), Vector3(14.84, 0.58, 0.42)],
		["BorderWest", Vector3(-49.21, ct_y + 0.29, 25.0), Vector3(0.42, 0.58, 10.00)],
		["BorderEast", Vector3(-34.79, ct_y + 0.29, 25.0), Vector3(0.42, 0.58, 10.00)],
	]:
		_add_wall_box(border_frame, edge[0], edge[1], edge[2], curb_mat)
	for corner in [
		["CornerNW", Vector3(-49.21, ct_y + 0.35, 19.79)],
		["CornerNE", Vector3(-34.79, ct_y + 0.35, 19.79)],
		["CornerSW", Vector3(-49.21, ct_y + 0.35, 30.21)],
		["CornerSE", Vector3(-34.79, ct_y + 0.35, 30.21)],
	]:
		_add_wall_box(border_frame, corner[0], corner[1], Vector3(0.62, 0.70, 0.62), cap_mat)

	# 8 chướng ngại vật đá & trụ sa thạch trên các ô lưới 2.0m nhằm tạo mê cung đẩy khối
	var obs_grp := _group(ct, "ConCatObstacles")
	for obs in [
		["Obstacle_Boulder_0_0", BOULDER_SCENE, -48.0, 21.0, 0.78, 0.0],
		["Obstacle_RuinPillar_2_0", RUIN_PILLAR_SCENE, -44.0, 21.0, 0.82, 0.0],
		["Obstacle_Boulder_6_0", BOULDER_SCENE, -36.0, 21.0, 0.78, PI * 0.5],
		["Obstacle_SandstonePillar_3_1", PILLAR_SCENE, -42.0, 23.0, 0.84, 0.0],
		["Obstacle_RuinPillar_0_2", RUIN_PILLAR_SCENE, -48.0, 25.0, 0.82, PI * 0.5],
		["Obstacle_Boulder_2_3", BOULDER_SCENE, -44.0, 27.0, 0.78, PI],
		["Obstacle_SandstonePillar_4_3", PILLAR_SCENE, -40.0, 27.0, 0.84, PI * 0.5],
		["Obstacle_Boulder_0_4", BOULDER_SCENE, -48.0, 29.0, 0.78, -PI * 0.5],
	]:
		var prop := (obs[1] as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
		prop.name = obs[0]
		prop.position = Vector3(float(obs[2]), ct_y, float(obs[3]))
		prop.scale = Vector3.ONE * float(obs[4])
		prop.rotation.y = float(obs[5])
		_add(obs_grp, prop)

	var sock1: Area3D = S_SOCKET_PLATE.new()
	sock1.name = "ConCatSocket_1Cell"
	sock1.position = Vector3(-46.0, ct_y, 23.0)
	sock1.set("required_height_cells", 1)
	sock1.set("max_horizontal_dist", 0.65)
	_add(ct, sock1)
	sock1.call("_ensure_collision_shape")
	sock1.call("_build_visuals")

	var sock2: Area3D = S_SOCKET_PLATE.new()
	sock2.name = "ConCatSocket_2Cell"
	sock2.position = Vector3(-46.0, ct_y, 29.0)
	sock2.set("required_height_cells", 2)
	sock2.set("max_horizontal_dist", 0.65)
	_add(ct, sock2)
	sock2.call("_ensure_collision_shape")
	sock2.call("_build_visuals")

	_set_nodepath_array(sock1, "sibling_sockets", [sock2])
	_set_nodepath_array(sock2, "sibling_sockets", [sock1])

	# 4 đụn cát chỉ dùng Quạt thổi bay (bắt buộc mở đường trước khi đẩy 2 khối về ổ)
	var sand_piles: Array = []
	for sp_def in [
		["ConCatSandPile_1", -44.0, 23.0],
		["ConCatSandPile_2", -42.0, 25.0],
		["ConCatSandPile_3", -46.0, 27.0],
		["ConCatSandPile_4", -38.0, 29.0],
	]:
		sand_piles.append(_blowable_sand_pile(
			ct, sp_def[0], Vector3(float(sp_def[1]), ct_y, float(sp_def[2])),
			0.0, true, Vector3(1.65, 1.65, 1.65), Vector3(0.88, 0.90, 0.92)
		))

	var blk1: AnimatableBody3D = S_STEP_BLOCK.new()
	blk1.name = "ConCatBlock_1Cell"
	blk1.position = Vector3(-38.0, ct_y, 23.0)
	blk1.set("height_cells", 1)
	blk1.set("step_size", 2.0)
	blk1.set("spawn_global_position", blk1.position)
	_add(ct, blk1)
	blk1.call("_rebuild_collision_and_visuals")

	var blk2: AnimatableBody3D = S_STEP_BLOCK.new()
	blk2.name = "ConCatBlock_2Cell"
	blk2.position = Vector3(-38.0, ct_y, 27.0)
	blk2.set("height_cells", 2)
	blk2.set("step_size", 2.0)
	blk2.set("spawn_global_position", blk2.position)
	_add(ct, blk2)
	blk2.call("_rebuild_collision_and_visuals")

	var reset_ped: StaticBody3D = S_RESET_PEDESTAL.new()
	reset_ped.name = "ConCatResetPedestal"
	reset_ped.position = Vector3(-33.0, ct_y, 28.0)
	_add(ct, reset_ped)
	_set_nodepath_array(reset_ped, "target_nodes", [blk1, blk2, sand_piles[0], sand_piles[1], sand_piles[2], sand_piles[3]])
	reset_ped.call("_ensure_collision_shape")
	reset_ped.call("_build_visuals")

	var concat_chest_pos := Vector3(-52.2, ct_y, 25.0)
	_vault_plinth(ct, "ConCatPuzzle", concat_chest_pos)
	_chest(ct, "ConCatPuzzleChest", concat_chest_pos, 3, true, "Rương Sân Cồn Cát", true, [sock1, sock2], "Dùng Quạt thổi bay đụn cát và đẩy 2 khối đá vào đúng ổ để mở khóa rương!", "gold")
	_seed(ct, "ConCatSeed", Vector3(-52.2, ct_y, 23.0))

	# -----------------------------------------------------------------
	# GDD Cluster 3: Sông Nam WaterWheel -> Bridge_SongNam nổi lên + SealedChest bờ Nam
	# -----------------------------------------------------------------
	var c3 := _group(_main_puzzles, "Cluster3_SongNam")
	var ww := _make_water_wheel(c3, "SongNamWaterWheel", Vector3(-30.0, 2.35, 50.8), 0.0, 8.0, 10.0)
	var bridge_sn := _root.get_node_or_null("Bridges/Bridge_SongNam")
	if bridge_sn != null:
		bridge_sn.set_script(S_SOURCE_BRIDGE)
		bridge_sn.set("stay_raised", false)
		bridge_sn.set("submerged_offset", -1.35)
		bridge_sn.set("raise_message", "Bánh xe nước quay — Cầu Sông Nam đã nổi lên!")
		_set_nodepath_array(bridge_sn, "unlock_sources", [ww])
	var sn_chest_pos := BUILDER.p_at(-29.5, 59.8)
	_vault_plinth(c3, "SongNamVault", sn_chest_pos)
	_chest(c3, "Chest_SongNamWheel", sn_chest_pos, 3, true, "Rương Bờ Sông Nam", true, [ww], "Đập Bánh Xe Nước để mở cầu và giải phong ấn!", "silver")

	# -----------------------------------------------------------------
	# GDD Cluster 4: Đập & Máng Nước Tây Bắc (Gun), Đài Lửa Quạt (Fan) & Thác Nước Đền (2 WindChimes)
	# -----------------------------------------------------------------
	var c4 := _group(_main_puzzles, "Cluster4_NorthDamAndFalls")

	# 4a. Cụm Máng Nước 2 Tầng Đan Chéo (1.50m rộng, Tầng Cao 5.72m bằng mặt suối nguồn & Tầng Thấp 3.10m) + Vòng Lặp Phía Bắc + Hang Bắc hướng Nam
	var aq_grp := _group(c4, "AqueductGunPuzzle")
	var sluice := AQUEDUCT_MOD_SLUICE_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as StaticBody3D
	sluice.name = "AqueductSluiceGate"
	sluice.position = Vector3(-47.00, 1.0, -60.00)
	sluice.rotation.y = PI * 0.5
	sluice.set("trough_height", 5.72)
	sluice.set("trough_width", 1.50)
	sluice.set("sluice_half_length", 1.50)
	sluice.set("target_height", 1.65)
	sluice.set("intake_funnel_enabled", true)
	sluice.set("funnel_length", 3.50)
	sluice.set("funnel_wide_width", 3.20)
	sluice.set("start_open", true) # 12/2026: nước chảy sẵn từ đầu – người chơi chỉ xoay máng
	_add(aq_grp, sluice)

	# --- Tầng Cao (5.72m = world 6.72m ngang mặt SongBac_AqueductFeed) ---
	_aq_pillar(aq_grp, "AqueductPillar_E1", Vector3(-51.10, 1.0, -60.00), PI * 0.5, 5.72, 5.20, 0, 3.10, true)
	_aq_rot(aq_grp, "AqueductRotTrough_1", Vector3(-55.80, 1.0, -60.00), [
		_aq_tier_spec(5.72, 1, 0, 1.50, 2.10, "rot1_t0"), # ELBOW_L
	], 0, 1, false) # xoay 1 nấc (đang đổ vào trụ cụt phía Bắc – nước tràn ra cho thấy sai hướng)
	_aq_pillar(aq_grp, "AqueductPillar_DeadN", Vector3(-55.80, 1.0, -63.80), PI, 5.72, 3.40, 2, 0.08, false)
	_aq_pillar(aq_grp, "AqueductPillar_MidE", Vector3(-55.80, 1.0, -55.90), 0.0, 5.72, 4.00, 0, 3.10, true)

	var rot2 := _aq_rot(aq_grp, "AqueductRotTrough_2", Vector3(-55.80, 1.0, -51.80), [
		_aq_tier_spec(5.72, 1, 0, 1.50, 2.10, "rot2_t0"), # ELBOW_L
	], 2, 3, false) # xoay 1 nấc

	_aq_pillar(aq_grp, "AqueductPillar_DeadE", Vector3(-52.00, 1.0, -51.80), PI * 0.5, 5.72, 3.40, 2, 0.08, false)
	_aq_pillar(aq_grp, "AqueductPillar_HighCrossE", Vector3(-60.30, 1.0, -51.80), PI * 0.5, 5.72, 4.80, 0, 3.10, true)

	# --- Nút Giao 2 Tầng Cầu Pont-du-Gard tại Rot3 (face 2 = BẪY: tầng cao thông nhưng tầng thấp chặn!) ---
	_aq_rot(aq_grp, "AqueductRotTrough_3", Vector3(-64.80, 1.0, -51.80), [
		_aq_tier_spec(3.10, 1, 3, 1.50, 2.10, "rot3_t0"), # Tier 0 Low: ELBOW_L base_rot=3 (face 2=E<->S chặn Bắc, face 0=W<->N nhận LowReturn từ Bắc!)
		_aq_tier_spec(5.72, 0, 1, 1.50, 2.10, "rot3_t1"), # Tier 1 High: STRAIGHT base_rot=1 (face 2 & face 0 đều E<->W!)
	], 0, 0, false) # đặt sẵn đúng hướng – bỏ góc bẫy 180° khỏi tuyến chính

	_aq_pillar(aq_grp, "AqueductPillar_2TierBridge", Vector3(-69.10, 1.0, -51.80), PI * 0.5, 5.72, 4.40, 0, 3.10, true, true, 3.10)

	_aq_rot(aq_grp, "Corner_2TierW", Vector3(-73.40, 1.0, -51.80), [
		_aq_tier_spec(3.10, 0, 1, 1.50, 2.10, "c2w_t0"), # Tier 0 Low fixed: STRAIGHT E<->W
		_aq_tier_spec(5.72, 1, 0, 1.50, 2.10, "c2w_t1"), # Tier 1 High fixed: ELBOW_L N<->E rẽ lên phía Bắc!
	], 0, 0, true)

	# --- Vòng Lặp Phía Bắc (lấp đầy sân trống Bắc X[-75..-59], Z[-66..-53]) ---
	_aq_pillar(aq_grp, "AqueductPillar_HighDrop", Vector3(-73.40, 1.0, -56.15), PI, 5.72, 4.50, 1, 3.10, true)

	var drop_basin := AQUEDUCT_MOD_BASIN_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as StaticBody3D
	drop_basin.name = "DropBasin"
	drop_basin.position = Vector3(-73.40, 1.0, -59.50)
	drop_basin.rotation.y = PI * 0.5
	drop_basin.set("basin_mode", 0) # DROP_RECEIVER
	drop_basin.set("basin_height", 3.10)
	drop_basin.set("pool_size", Vector2(3.00, 3.00))
	drop_basin.set("trough_width", 1.50)
	drop_basin.set("exit_arm_length", 2.10)
	_add(aq_grp, drop_basin)

	# --- Tầng Thấp (3.10m): Bể Hứng -> Rot4 -> Nhánh Phụ Bắc (Rương Bạc) hoặc Về Nam tới Rot3 -> Hang Bắc ---
	_aq_pillar(aq_grp, "AqueductPillar_LowFeed", Vector3(-69.10, 1.0, -59.50), PI * 0.5, 3.10, 4.40, 0, 1.25, true)

	var rot4 := _aq_rot(aq_grp, "AqueductRotTrough_4", Vector3(-64.80, 1.0, -59.50), [
		_aq_tier_spec(3.10, 1, 0, 1.50, 2.10, "rot4_t0"), # ELBOW_L: face 2=S<->W (về Rot3), face 3=W<->N (SideSpout)
	], 1, 2, false)

	_aq_pillar(aq_grp, "AqueductPillar_SideSpout", Vector3(-64.80, 1.0, -62.60), PI, 3.10, 2.00, 1, 1.25, false)

	var side_wheel := SONG_NAM_WATER_WHEEL_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as StaticBody3D
	side_wheel.name = "AqueductSideWheel"
	side_wheel.set_script(S_AQUEDUCT_WATER_WHEEL)
	side_wheel.position = Vector3(-64.80, 0.70, -64.80)
	side_wheel.rotation.y = PI * 0.5
	side_wheel.scale = Vector3(0.88, 0.88, 0.88)
	_add(aq_grp, side_wheel)

	var side_pool := AQUEDUCT_MOD_BASIN_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as StaticBody3D
	side_pool.name = "SideWheelPool"
	side_pool.position = Vector3(-64.80, 1.0, -64.80)
	side_pool.set("basin_mode", 1) # WHEEL_POOL
	side_pool.set("basin_height", 1.25)
	side_pool.set("pool_size", Vector2(3.00, 3.00))
	side_pool.set("trough_width", 1.50)
	_add(aq_grp, side_pool)
	side_pool.set("target_wheel_path", side_pool.get_path_to(side_wheel))

	var side_chest_pos := Vector3(-60.40, 1.0, -64.60)
	_vault_plinth(aq_grp, "AqueductSideVault", side_chest_pos)
	_chest(aq_grp, "Chest_AqueductSide", side_chest_pos, 2, false, "Rương Phụ Máng Nước", true, [side_wheel], "Dẫn dòng nước xuống nhánh phụ làm quay bánh xe để mở phong ấn!", "silver")

	_aq_pillar(aq_grp, "AqueductPillar_LowReturn", Vector3(-64.80, 1.0, -55.65), 0.0, 3.10, 3.50, 0, 1.25, true)
	_aq_pillar(aq_grp, "AqueductPillar_LowWest", Vector3(-76.80, 1.0, -51.80), PI * 0.5, 3.10, 2.60, 0, 1.25, false)
	_aq_rot(aq_grp, "Corner_CaveTurn", Vector3(-80.20, 1.0, -51.80), [
		_aq_tier_spec(3.10, 1, 0, 1.50, 2.10, "cave_t0"), # Fixed ELBOW_L N<->E
	], 0, 0, true)
	_aq_pillar(aq_grp, "AqueductPillar_CaveN1", Vector3(-80.20, 1.0, -56.40), PI, 3.10, 5.00, 0, 1.25, true)
	_aq_pillar(aq_grp, "AqueductPillar_CaveSpout2", Vector3(-80.20, 1.0, -61.40), PI, 3.10, 5.00, 1, 1.25, false)

	var cave_wheel := SONG_NAM_WATER_WHEEL_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as StaticBody3D
	cave_wheel.name = "AqueductCaveWaterWheel"
	cave_wheel.set_script(S_AQUEDUCT_WATER_WHEEL)
	cave_wheel.position = Vector3(-80.20, 0.75, -65.00)
	cave_wheel.rotation.y = PI * 0.5
	cave_wheel.scale = Vector3(1.05, 1.05, 1.05)
	_add(aq_grp, cave_wheel)
	_aqueduct_cave_wheel = cave_wheel

	var cave_pool := AQUEDUCT_MOD_BASIN_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as StaticBody3D
	cave_pool.name = "CaveWheelPool"
	cave_pool.position = Vector3(-80.20, 1.0, -65.00)
	cave_pool.set("basin_mode", 1) # WHEEL_POOL
	cave_pool.set("basin_height", 1.25)
	cave_pool.set("pool_size", Vector2(3.20, 3.20))
	cave_pool.set("trough_width", 1.50)
	_add(aq_grp, cave_pool)
	cave_pool.set("target_wheel_path", cave_pool.get_path_to(cave_wheel))

	# Chi tiết phế tích trang trí nhẹ ven vách Bắc để góc Tây Bắc bớt trống nhưng không cản đường đi
	var nw_ruin_p := PILLAR_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as StaticBody3D
	nw_ruin_p.name = "AqueductNorthRuinPillar_W"
	nw_ruin_p.position = Vector3(-76.8, 1.0, -65.4)
	nw_ruin_p.rotation.y = 0.45
	nw_ruin_p.scale = Vector3(0.85, 0.90, 0.85)
	_add(aq_grp, nw_ruin_p)

	# --- Hang Phía Bắc hướng Nam (-86.0, -76.5) + Cổng Đá, Mái Đất Liền & Mờ Camera, Đuốc, Tường Chắn Anti-Softlock & Truyền Động Tời ---

	var cave_gate_pos := Vector3(-86.0, 1.0, -69.8)
	var cave_gate := _root_gate(aq_grp, "AqueductCaveGate", cave_gate_pos, 0.0, 4.8, 4.8, [cave_wheel], false, true, 3.2) # mở rồi giữ mở (12/2026: bỏ tấm thoát hiểm – trong hang chỉ còn 1 công tắc nâng cầu)
	cave_gate.set("open_upward", true)
	cave_gate.set("open_message", "Bánh xe nước quay – cửa Hang Bắc đã mở! Vào hang đứng lên công tắc đá để nâng Cầu Sông Bắc.")
	# Công tắc nâng cầu trong hang (12/2026): cầu Sông Bắc chỉ nổi khi Foxy đứng lên công tắc này
	var bridge_switch := _pressure_switch(aq_grp, "CaveBridgeSwitch", Vector3(-86.0, 1.0, -73.0), false)
	bridge_switch.scale = Vector3(1.35, 1.0, 1.35)
	_cave_bridge_switch = bridge_switch
	_hint_stone(aq_grp, "Hint_CaveBridgeSwitch", Vector3(-88.4, 1.0, -73.6),
		"Công tắc đá trong hang nối xích với Cầu Sông Bắc: đứng lên công tắc để nâng cầu, rồi theo hàng đuốc ra cầu.")
	_enclose_mouth(aq_grp, "AqueductCaveMouth", cave_gate_pos, 0.0, 4.8, 8.5, 4.2, 2.4, true)

	var arch_grp := _group(aq_grp, "AqueductCaveArchway")
	var arch_mat := AqueductMeshKit.make_sandstone_mat()
	_add_wall_box(arch_grp, "ArchJamb_W", Vector3(-88.8, 3.8, -69.6), Vector3(1.2, 5.6, 1.4), arch_mat)
	_add_wall_box(arch_grp, "ArchJamb_E", Vector3(-83.2, 3.8, -69.6), Vector3(1.2, 5.6, 1.4), arch_mat)
	var arch_lintel := _add_wall_box(arch_grp, "ArchLintel", Vector3(-86.0, 6.2, -69.6), Vector3(7.2, 1.1, 1.6), arch_mat)
	for t_spec in [
		["CaveTorch_OutW", Vector3(-88.7, 1.0, -68.4)],
		["CaveTorch_OutE", Vector3(-83.3, 1.0, -68.4)],
		["CaveTorch_InW", Vector3(-88.6, 1.0, -76.0)],
		["CaveTorch_InE", Vector3(-83.4, 1.0, -76.0)],
	]:
		var torch := PYRAMID_TORCH_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as StaticBody3D
		torch.name = String(t_spec[0])
		torch.position = t_spec[1]
		_add(arch_grp, torch)

	var wing_wall := _add_wall_box(aq_grp, "CaveAntiSoftlockWingWall", Vector3(-82.4, 4.2, -66.3), Vector3(1.1, 6.4, 11.6), arch_mat)
	wing_wall.add_to_group(&"bullet_blocker")

	# Cơ cấu truyền động âm tường & ròng rọc giấu trong lanh-tô cổng (không lộ trục giữa sân)
	var winch_grp := _group(aq_grp, "AqueductWheelWinchLink")
	var bronze_mat := _make_sandstone_mat(Color(0.62, 0.45, 0.24), false)
	bronze_mat.metallic = 0.55
	bronze_mat.roughness = 0.35
	AqueductMeshKit.add_box_mesh(winch_grp, "WheelWallSleeve", Vector3(0.28, 0.90, 0.90), Vector3(-81.82, 2.05, -65.0), arch_mat)
	AqueductMeshKit.add_box_mesh(winch_grp, "WheelAxleStub", Vector3(1.65, 0.22, 0.22), Vector3(-81.05, 2.05, -65.0), bronze_mat)
	AqueductMeshKit.add_box_mesh(winch_grp, "ConduitGrate_E", Vector3(0.42, 0.04, 4.40), Vector3(-83.12, 1.02, -67.2), bronze_mat)
	var lintel_recess := AqueductMeshKit.add_box_mesh(winch_grp, "LintelWinchRecess", Vector3(3.80, 0.42, 0.44), Vector3(-86.0, 5.82, -69.75), bronze_mat)
	var pulley_w := AqueductMeshKit.add_box_mesh(winch_grp, "PulleySlot_W", Vector3(0.46, 0.20, 0.42), Vector3(-87.35, 5.66, -69.75), arch_mat)
	var pulley_e := AqueductMeshKit.add_box_mesh(winch_grp, "PulleySlot_E", Vector3(0.46, 0.20, 0.42), Vector3(-84.65, 5.66, -69.75), arch_mat)
	var chain_w := AqueductMeshKit.add_box_mesh(winch_grp, "LiftChain_W", Vector3(0.10, 0.56, 0.10), Vector3(-87.35, 5.36, -69.75), bronze_mat)
	var chain_e := AqueductMeshKit.add_box_mesh(winch_grp, "LiftChain_E", Vector3(0.10, 0.56, 0.10), Vector3(-84.65, 5.36, -69.75), bronze_mat)
	_set_owner_recursive(winch_grp, _root)

	_build_aqueduct_cave_roof(aq_grp, [arch_lintel, lintel_recess, pulley_w, pulley_e, chain_w, chain_e])

	aq_grp.set_script(S_AQUEDUCT_FLOW_CTRL)

	var aq_chest_pos := Vector3(-86.0, 1.0, -77.2)
	_vault_plinth(aq_grp, "AqueductVault", aq_chest_pos)
	var aq_chest := _chest(aq_grp, "Chest_AqueductGunPuzzle", aq_chest_pos, 3, true, "Kho Báu Hang Máng Nước", false, [], "", "gold")
	aq_chest.rotation.y = 0.0
	_seed(aq_grp, "Seed_Aqueduct", Vector3(-86.0, 1.0, -75.0))

	var bridge_sb := _root.get_node_or_null("Bridges/Bridge_SongBac_Upper")
	if bridge_sb != null:
		bridge_sb.set_script(S_SOURCE_BRIDGE)
		bridge_sb.set("stay_raised", true)
		bridge_sb.set("submerged_offset", -1.35)
		bridge_sb.set("raise_message", "Công tắc trong hang đã kéo xích – Cầu Sông Bắc đã nổi lên! Theo hàng đuốc ra cầu.")
		_set_nodepath_array(bridge_sb, "unlock_sources", [bridge_switch])

	# Dẫn đường Lòng chảo: lần đầu xuống chân thang Đông Nam → lia camera: cầu chìm → cửa hang → máng nước
	var tour: Node3D = (load("res://components/puzzle/guide_tour.gd") as GDScript).new()
	tour.name = "BasinGuideTour"
	tour.position = Vector3(-32.0, 1.0, -16.0)
	_add(c4, tour)
	tour.set("radius", 4.5)
	var tour_stops: Array[Vector3] = [Vector3(-19.0, 3.0, -48.0), Vector3(-86.0, 3.0, -69.8), Vector3(-55.8, 5.5, -56.0)]
	var tour_msgs: Array[String] = [
		"Cầu Sông Bắc – lối đi tiếp – đang chìm dưới nước.",
		"Công tắc nâng cầu nằm trong Hang Bắc. Cửa hang chỉ mở khi bánh xe nước trước cửa quay.",
		"Nước đã chảy sẵn trong máng: đánh vào các trụ xoay để xoay máng, dẫn nước tới bánh xe trước cửa hang.",
	]
	tour.set("stops", tour_stops)
	tour.set("messages", tour_msgs)

	# 4b. Đài lửa gió cũ ở góc Tây Nam: đã gộp vào Nghi thức Đài Lửa Gió (_build_fire_ritual) cạnh chân thang Đông Nam.

	# 4c. Quần Thể Khai Quật & Mỏ Cổ Đại (NorthwestBasinExcavation) bao quanh lòng chảo Vùng Trũng Tây Bắc
	_build_northwest_basin_excavation(c4)

	# -----------------------------------------------------------------
	# GDD Cluster 5: Cao Nguyên Tàn Tích (Đã gỡ bỏ 3 RuinsDial, RuinsSanctumChest & AncientZipline)
	# -----------------------------------------------------------------
	_group(_main_puzzles, "Cluster5_RuinsAndZipline")


func _build_northwest_basin_excavation(c4: Node3D) -> void:
	var exc := _group(c4, "NorthwestBasinExcavation")

	# 1. Ba Tháp Trục Cẩu Đá & Giàn Giáo Gỗ Khổng Lồ (desert_quarry_crane.tscn — 5.82 × 9.83 × 6.78m)
	# Mặt trước cần cẩu là +Z cục bộ:
	# - rot_y = PI * 0.5 -> cần cẩu vươn về hướng Đông (+X)
	# - rot_y = PI       -> cần cẩu vươn về hướng Bắc (-Z)
	for crane_spec in [
		["QuarryCrane_West", Vector3(-92.0, 1.0, -35.5), PI * 0.5, 1.05],
		["QuarryCrane_NorthWest", Vector3(-92.0, 1.0, -56.0), PI * 0.5, 1.00],
		["QuarryCrane_South", Vector3(-56.0, 1.0, -14.0), PI, 1.05],
	]:
		var cr := DESERT_QUARRY_CRANE_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
		cr.name = String(crane_spec[0])
		cr.position = crane_spec[1]
		cr.rotation.y = float(crane_spec[2])
		cr.scale = Vector3.ONE * float(crane_spec[3])
		_add(exc, cr)

	# 2. Tuyến Xe Đẩy Tiếp Tế & Đuốc ở 2 đầu cầu thang Đông Nam (Stair_SE) & Đông Bắc (Stair_NE)
	var prop_specs := [
		# Lối vào Đông Nam (Stair_SE chân thang x=-30.5, z in [-19..-13])
		["Cart_SE_Supplies", CART_SUPPLIES_SCENE, Vector3(-36.5, 1.0, -22.2), 0.35, 1.05],
		["Cart_SE_Barrel", CART_BARREL_SCENE, Vector3(-39.8, 1.0, -23.6), -0.25, 1.05],
		["Barrels_SE", BARREL_STACK_SCENE, Vector3(-33.5, 1.0, -21.8), 0.80, 1.05],
		["Fence_SE_North", BROKEN_FENCE_SCENE, Vector3(-36.2, 1.0, -11.4), 0.05, 1.10],
		["Torch_SE_N", PYRAMID_TORCH_SCENE, Vector3(-33.2, 1.0, -13.0), 0.0, 1.0],
		["Torch_SE_S", PYRAMID_TORCH_SCENE, Vector3(-33.2, 1.0, -19.0), 0.0, 1.0],

		# Lối ra Đông Bắc (Stair_NE chân thang x=-39.5, z in [-48..-42])
		["Cart_NE_Empty", CART_EMPTY_SCENE, Vector3(-42.5, 1.0, -39.8), -0.45, 1.05],
		["Crates_NE", RUINED_CRATES_SCENE, Vector3(-45.6, 1.0, -40.8), 0.60, 1.05],
		["SupplyPile_NE", SUPPLY_PILE_SCENE, Vector3(-42.2, 1.0, -48.6), 0.20, 1.10],
		["Torch_NE_S", PYRAMID_TORCH_SCENE, Vector3(-40.2, 1.0, -41.5), 0.0, 1.0],
		["Torch_NE_N", PYRAMID_TORCH_SCENE, Vector3(-40.2, 1.0, -48.2), 0.0, 1.0],

		# 3. Trại Khai Quật Trung Tâm (giữa Arena 02 [-52,-34], Đài Lửa [-72,-22] và Máng Nước [z<=-50])
		["ExcavationTent_Command", TORN_TENT_LARGE_SCENE, Vector3(-65.0, 1.0, -38.5), deg_to_rad(35.0), 1.05],
		["ExcavationTent_Miner1", TORN_TENT_SMALL_SCENE, Vector3(-60.5, 1.0, -44.2), deg_to_rad(-25.0), 1.05],
		["ExcavationTent_Miner2", TORN_TENT_SMALL_SCENE, Vector3(-76.8, 1.0, -38.0), deg_to_rad(75.0), 1.05],
		["ExcavationCampfire", CAMPFIRE_SCENE, Vector3(-70.2, 1.0, -39.5), 0.0, 1.05],
		["CampSupplyPile", SUPPLY_PILE_SCENE, Vector3(-67.8, 1.0, -43.2), 0.50, 1.10],
		["CampBarrels", BARREL_STACK_SCENE, Vector3(-73.8, 1.0, -42.6), -0.40, 1.05],
		["CampPottery", POTTERY_GROUP_SCENE, Vector3(-68.5, 1.0, -36.2), 0.20, 1.15],

		# 4. Khu Phế Tích Nửa Chôn Vùi & Bãi Đá Khai Quật (Tây Nam & Nam)
		["ExcavatedRuinHouse_SW", RUINED_HOUSE_A_SCENE, Vector3(-90.0, 0.45, -21.5), deg_to_rad(65.0), 1.08],
		["ExcavatedRuinHouse_S", RUINED_HOUSE_B_SCENE, Vector3(-45.5, 0.50, -14.2), deg_to_rad(-15.0), 1.05],
		["ExcavatedSarcophagus_W", PYRAMID_SARCOPHAGUS_SCENE, Vector3(-85.5, 0.85, -31.0), deg_to_rad(25.0), 1.15],
		["ExcavatedCanopicJars_W", PYRAMID_CANOPIC_SCENE, Vector3(-84.0, 1.0, -29.2), 0.40, 1.20],
		["QuarryCart_West", CART_SUPPLIES_SCENE, Vector3(-84.5, 1.0, -42.0), deg_to_rad(110.0), 1.05],
		["QuarryCrates_West", RUINED_CRATES_SCENE, Vector3(-86.5, 1.0, -45.5), 0.30, 1.05],
		["QuarryFence_West", BROKEN_FENCE_SCENE, Vector3(-83.5, 1.0, -35.5), PI * 0.5, 1.10],
		["QuarryCart_South", CART_BARREL_SCENE, Vector3(-62.5, 1.0, -13.8), deg_to_rad(-15.0), 1.05],

		# Vành Đai Cột Cổ Đại Khai Quật bao quanh Arena 02 (ngoài bán kính 10.6m) & khu Đài Lửa
		["ArenaRimPillar_NW", RUIN_PILLAR_SCENE, Vector3(-59.8, 1.0, -26.2), 0.25, 1.15],
		["ArenaRimPillar_SW", RUIN_PILLAR_SCENE, Vector3(-59.8, 1.0, -41.8), 1.40, 1.15],
		["ArenaRimPillar_NE", RUIN_PILLAR_SCENE, Vector3(-43.8, 1.0, -26.2), -0.60, 1.15],
		["ArenaRimPillar_SE", RUIN_PILLAR_SCENE, Vector3(-43.8, 1.0, -41.8), 2.10, 1.15],
		["FanRimPillar_N", RUIN_PILLAR_SCENE, Vector3(-76.5, 1.0, -12.5), 0.50, 1.15],
		["FanRimPillar_W", RUIN_PILLAR_SCENE, Vector3(-83.8, 1.0, -25.8), -1.10, 1.15],
		["ExcavationPillar_W1", PILLAR_SCENE, Vector3(-92.5, 1.0, -45.5), 0.40, 1.15],
		["ExcavationPillar_S1", PILLAR_SCENE, Vector3(-68.0, 1.0, -12.5), 1.20, 1.15],

		# 5. Bộ Xương & Hóa Thạch Khổng Lồ Lộ Thiên
		["FossilHornedSkull_W", ARENA_HORNED_SKULL_SCENE, Vector3(-88.0, 1.0, -48.0), deg_to_rad(55.0), 1.65],
		["FossilHornedSkull_S", ARENA_HORNED_SKULL_SCENE, Vector3(-79.5, 1.0, -12.5), deg_to_rad(155.0), 1.55],
		["FossilDryBones_1", ARENA_DRY_BONES_SCENE, Vector3(-86.0, 1.0, -49.8), 0.80, 1.45],
		["FossilDryBones_2", ARENA_DRY_BONES_SCENE, Vector3(-50.5, 1.0, -13.5), -0.50, 1.45],
		["FossilDesertSkull_1", DESERT_SKULL_SCENE, Vector3(-60.2, 1.0, -14.2), 2.40, 1.35],
	]
	for ps in prop_specs:
		var inst := (ps[1] as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
		inst.name = String(ps[0])
		inst.position = ps[2]
		inst.rotation.y = float(ps[3])
		inst.scale = Vector3.ONE * float(ps[4])
		_add(exc, inst)


# =====================================================================
# D. NW Locked Zone & 4 Weapon-Gated Secret Areas
# =====================================================================

func _build_secret_areas() -> void:
	# Mỗi khu vực ẩn chỉ dùng ĐÚNG 1 loại khóa bởi 1 vũ khí duy nhất:
	#   Loại 1: Đống đá BlastRockPile phá bằng Búa
	#   Loại 2: Cổng khóa RootGate + Bia cơ quan bắn bằng Súng

	# Stage 1: Tạm gỡ NWLockedZone (cổng khóa, Sói, rương, hạt giống) trước khi thiết kế lại vùng Tây Bắc ở Stage 3.

	# 2. Secret01_HammerCliffGrotto (Loại 1: Đá chặn BlastRockPile — Búa)
	var s01 := _group(_secret_areas, "Secret01_HammerCliffGrotto")
	var s01_mouth_pos := BUILDER.p_at(-52.5, 70.0)
	_blast_rock_pile(s01, "HammerSeal_S01", s01_mouth_pos, Vector3(5.2, 3.2, 2.2), PI * 0.5, 101)
	_enclose_mouth(s01, "Secret01Mouth", s01_mouth_pos, PI * 0.5, 4.8, 6.0, 4.5, 2.0, false)
	var s01_chest_pos := BUILDER.p_at(-62.0, 70.0)
	_vault_plinth(s01, "Secret01Vault", s01_chest_pos)
	var s01_chest := _chest(s01, "Chest_S01", s01_chest_pos, 6, true, "Bí Mật Hang Búa", false, [], "", "silver")
	s01_chest.rotation.y = PI * 0.5
	_seed(s01, "Seed_S01", BUILDER.p_at(-58.8, 70.0))

	var s01_decor := _group(s01, "GrottoDecor")
	for pd in [
		["InnerPillar_N", -61.5, 65.6, 0.5, 0.92],
		["InnerPillar_S", -61.5, 74.4, -0.3, 0.88],
	]:
		var pil := PILLAR_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
		pil.name = pd[0]
		pil.position = BUILDER.p_at(float(pd[1]), float(pd[2]))
		pil.rotation.y = float(pd[3])
		pil.scale = Vector3.ONE * float(pd[4])
		_add(s01_decor, pil)
	for td in [
		["EntranceTorch_N", -47.5, 67.9],
		["EntranceTorch_S", -47.5, 72.1],
		["InnerTorch_N", -62.5, 66.8],
		["InnerTorch_S", -62.5, 73.2],
	]:
		var torch := PYRAMID_TORCH_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
		torch.name = td[0]
		torch.position = BUILDER.p_at(float(td[1]), float(td[2]))
		_add(s01_decor, torch)
	for rb in [
		["Rubble_NW", -65.5, 66.5, Vector3(0.65, 0.55, 0.65), 0.4],
		["Rubble_SW", -65.5, 73.5, Vector3(0.70, 0.60, 0.65), 1.9],
		["Rubble_NE", -55.8, 65.8, Vector3(0.55, 0.45, 0.55), 2.5],
	]:
		_add_boulder_visual(s01_decor, rb[0], BUILDER.p_at(float(rb[1]), float(rb[2])), rb[3], float(rb[4]))
	for prop in [
		["MinerBones", ARENA_DRY_BONES_SCENE, -57.2, 73.6, deg_to_rad(-35.0)],
		["RelicSpears", ARENA_CROSSED_SPEARS_SCENE, -57.2, 66.4, deg_to_rad(30.0)],
	]:
		var pr := (prop[1] as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
		pr.name = prop[0]
		pr.position = BUILDER.p_at(float(prop[2]), float(prop[3]))
		pr.rotation.y = float(prop[4])
		_add(s01_decor, pr)

	# 3. Secret02_FanBuriedOasisVault (Đấu trường tường cong 0.44m cao 5.60m, kéo dài Tây+Bắc, cổng Nam, lỗ bắn SE)
	var s02 := _group(_secret_areas, "Secret02_FanBuriedOasisVault")
	var s02_center := BUILDER.p_at(-5.75, 27.0)
	var arena_walls := _group(s02, "ArenaWalls")
	arena_walls.position = s02_center
	const S02_R_MID := 6.30
	var c_se := Vector3(1.25, 0.0, 1.00)
	var c_ne := Vector3(1.25, 0.0, -1.00)
	var c_nw := Vector3(-1.25, 0.0, -1.00)
	var c_sw := Vector3(-1.25, 0.0, 1.00)
	var arc_specs := [
		["Wall_SE_Shoulder", ARENA_WALL_CURVED_SHOULDER_SCENE, c_se, 16.25],
		["Wall_SE_BrokenCorner", ARENA_WALL_BROKEN_SCENE, c_se, 45.0],
		["Wall_SE_EastShoulder", ARENA_WALL_CURVED_HALF_SCENE, c_se, 78.75],
		["Wall_NE_EastShoulder", ARENA_WALL_CURVED_HALF_SCENE, c_ne, 101.25],
		["Wall_NE_Corner", ARENA_WALL_CURVED_SCENE, c_ne, 135.0],
		["Wall_NE_NorthShoulder", ARENA_WALL_CURVED_HALF_SCENE, c_ne, 168.75],
		["Wall_NW_NorthShoulder", ARENA_WALL_CURVED_HALF_SCENE, c_nw, 191.25],
		["Wall_NW_Corner", ARENA_WALL_CURVED_SCENE, c_nw, 225.0],
		["Wall_NW_WestShoulder", ARENA_WALL_CURVED_HALF_SCENE, c_nw, 258.75],
		["Wall_SW_WestShoulder", ARENA_WALL_CURVED_HALF_SCENE, c_sw, 281.25],
		["Wall_SW_Corner", ARENA_WALL_CURVED_SCENE, c_sw, 315.0],
		["Wall_SW_Shoulder", ARENA_WALL_CURVED_SHOULDER_SCENE, c_sw, 343.75],
	]
	for spec in arc_specs:
		var ang := deg_to_rad(float(spec[3]))
		var cc: Vector3 = spec[2]
		var seg := (spec[1] as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
		seg.name = spec[0]
		seg.position = cc + Vector3(S02_R_MID * sin(ang), 0.0, S02_R_MID * cos(ang))
		seg.rotation.y = ang
		_add(arena_walls, seg)
	var straight_specs := [
		["Wall_North_Straight", ARENA_WALL_STRAIGHT_EW_SCENE, Vector3(0.0, 0.0, -1.00 - S02_R_MID), PI],
		["Wall_East_Straight", ARENA_WALL_STRAIGHT_NS_SCENE, Vector3(1.25 + S02_R_MID, 0.0, 0.0), PI * 0.5],
		["Wall_West_Straight", ARENA_WALL_STRAIGHT_NS_SCENE, Vector3(-1.25 - S02_R_MID, 0.0, 0.0), -PI * 0.5],
	]
	for st in straight_specs:
		var seg := (st[1] as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
		seg.name = st[0]
		seg.position = st[2]
		seg.rotation.y = st[3]
		_add(arena_walls, seg)
	for sgn in [-1.0, 1.0]:
		var pil := ARENA_WALL_PILLAR_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
		pil.name = "GatePillar_W" if sgn < 0.0 else "GatePillar_E"
		pil.position = Vector3(float(sgn) * 2.45, 0.0, 7.20)
		pil.rotation.y = deg_to_rad(float(sgn) * 8.0)
		_add(arena_walls, pil)
	var s02_props := [
		["Prop_WeaponRack", ARENA_WEAPON_RACK_SCENE, Vector3(-5.8, 0.0, 1.2), deg_to_rad(82.0)],
		["Prop_CrossedSpears", ARENA_CROSSED_SPEARS_SCENE, Vector3(5.6, 0.0, -0.4), deg_to_rad(-105.0)],
		["Prop_HornedSkull", ARENA_HORNED_SKULL_SCENE, Vector3(3.8, 0.0, -4.5), deg_to_rad(-145.0)],
		["Prop_DryBones_SW", ARENA_DRY_BONES_SCENE, Vector3(-3.8, 0.0, 4.2), deg_to_rad(25.0)],
		["Prop_DryBones_NE", ARENA_DRY_BONES_SCENE, Vector3(4.0, 0.0, -2.5), deg_to_rad(-50.0)],
	]
	for pd in s02_props:
		var pr := (pd[1] as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
		pr.name = pd[0]
		pr.position = pd[2]
		pr.rotation.y = pd[3]
		_add(arena_walls, pr)
	var s02_target := _weapon_switch(s02, "GunTarget_S02", BUILDER.p_at(-9.0, 23.5), 2, &"Gun", 0.0)
	s02_target.rotation.y = PI * 0.25
	var s02_gate_pos := BUILDER.p_at(-5.75, 27.0 + 7.22)
	_root_gate(s02, "Gate_S02", s02_gate_pos, 0.0, 4.8, 5.6, [s02_target], true, true)
	var s02_chest := _chest(s02, "Chest_S02", BUILDER.p_at(-5.75, 21.8), 6, false, "Kho Báu Ốc Đảo Kín", false, [], "", "silver")
	s02_chest.rotation.y = 0.0
	_seed(s02, "Seed_S02", BUILDER.p_at(-4.35, 21.8))

	# 4. Secret03_GunLakeTargetIsland (Loại 2: Cổng khóa mở bằng Súng bắn bia cơ quan + Bè/Thùng gỗ Parkour qua Hồ Núi)
	var s03 := _group(_secret_areas, "Secret03_GunLakeTargetIsland")
	var honui_parkour := [
		["HoNuiParkour_Plank1", OASIS_FLOATING_PLANK_SCENE, Vector3(-19.4, 6.62, -62.0), deg_to_rad(55.0)],
		["HoNuiParkour_Crates1", OASIS_FLOATING_CRATES_SCENE, Vector3(-22.5, 6.28, -64.4), deg_to_rad(-28.0)],
		["HoNuiParkour_Plank2", OASIS_FLOATING_PLANK_SCENE, Vector3(-25.2, 6.62, -67.2), deg_to_rad(22.0)],
	]
	for pk in honui_parkour:
		var p_node := (pk[1] as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as StaticBody3D
		p_node.name = pk[0]
		p_node.position = pk[2]
		p_node.rotation.y = float(pk[3])
		_add(s03, p_node)
	var s03_target := _weapon_switch(s03, "GunTarget_S03", BUILDER.p_at(-27.4, -70.8), 2, &"Gun", 0.0)
	s03_target.rotation.y = deg_to_rad(20.0)
	var s03_gate_pos := BUILDER.p_at(-26.0, -73.5)
	_root_gate(s03, "Gate_S03", s03_gate_pos, 0.0, 4.8, 4.4, [s03_target], true, true)
	_enclose_mouth(s03, "Secret03Mouth", s03_gate_pos, 0.0, 4.8, 8.5, 5.0, 2.0, false)
	_chest(s03, "Chest_S03", BUILDER.p_at(-26.2, -77.5), 8, false, "Kho Báu Hồ Núi", false, [], "", "silver")
	_seed(s03, "Seed_S03", BUILDER.p_at(-24.6, -77.5))

	# 5. Secret04_HammerAndFanRuinsCrypt (Loại 1: Đá chặn BlastRockPile cỡ lớn đặt lùi ra ngoài miệng hẻm z=-21.0 — Búa; bên trong dùng bệ nâng tự chạy)
	var s04 := _group(_secret_areas, "Secret04_HammerAndFanRuinsCrypt")
	var s04_mouth_pos := BUILDER.p_at(40.0, -21.0)
	var s04_rock := _blast_rock_pile(s04, "CrackedCryptSeal", s04_mouth_pos, Vector3(7.4, 4.6, 3.6), 0.0, 104)
	s04_rock.set("rock_count", 22)
	_enclose_mouth(s04, "Secret04Mouth", s04_mouth_pos, 0.0, 5.0, 8.5, 5.0, 2.4, false)

	var lift := DESERT_LIFT_PLATFORM_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
	lift.name = "CryptLiftPlatform"
	lift.position = BUILDER.p_at(40.0, -30.0)
	_add(s04, lift)
	lift.set("source", NodePath(""))
	lift.set("rise_height", 5.0)
	lift.set("requires_rider", true)
	lift.set("ride_without_source", true)

	var plinth := DESERT_CRYPT_PLINTH_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as StaticBody3D
	plinth.name = "CryptPlinth"
	plinth.position = BUILDER.p_at(40.0, -34.0)
	_add(s04, plinth)

	_chest(s04, "Chest_S04", BUILDER.p_at(40.0, -34.0, 5.0), 10, true, "Kho Báu Lưỡng Khí", false, [], "", "gold")
	_seed(s04, "Seed_S04", BUILDER.p_at(41.5, -34.0, 5.0))


# =====================================================================
# E. Checkpoints, HintStones, KillZone, Player & HUD
# =====================================================================

# =====================================================================
# Cổng tiến trình tuyến chính (12/2026): mỗi khu xong thử thách mới mở đường đi tiếp; mở thì lia camera + HUD
#   Cổng Làng (Đấu trường 07) → hẻm Ngã Tư xuống Lòng chảo (thổi 3 đụn cát) → cầu Sông Bắc (máng nước, có sẵn)
#   → bậc xuống Tiền đền (Đấu trường 04 + thắp 2 đài lửa bằng Quạt) → cửa Kim Tự Tháp (Quiz 1 + 2, có sẵn)
# Các vị trí cổng nằm đúng chỗ thắt của địa hình (đã kiểm bằng loang ô: chặn đoạn đó là khu sau không tới được).
# =====================================================================

func _build_progression() -> void:
	var g := _group(_gp, "Progression")
	# 1. Cổng Làng: mở sẵn từ đầu (12/2026) – không còn cổng gỗ / đấu trường Ao Làng.

	# 2. Hẻm Ngã Tư → Lòng chảo Tây Bắc (chỗ thắt 4 m ở z -3.2): vách đá phong ấn mặt trời. 2 tượng gương xoay bằng Quạt:
	#    gương bên bờ sông hứng nắng (cột nắng từ trời) → gương giữa hẻm → đĩa mặt trời trên vách → vách hạ xuống.
	var slab: StaticBody3D = (load("res://components/puzzle/sun_seal_slab.gd") as GDScript).new()
	slab.name = "SunSeal_CanyonBasin"
	slab.position = BUILDER.p_at(-22.0, -1.0)
	slab.position.z = -4.8
	slab.set("size", Vector3(4.6, 6.4, 1.2))
	slab.set("disc_height", 1.9)
	slab.set("open_message", "Đĩa mặt trời rực sáng – vách đá đã hạ, đường xuống Lòng chảo Tây Bắc đã mở!")
	_add(g, slab)
	var fan_mirror := load("res://components/puzzle/fan_solar_mirror.gd") as GDScript
	for ms in [
		["SunMirror_Sky", Vector2(-12.4, -1.6), true, 90.0, 24.0],
		["SunMirror_Relay", Vector2(-25.2, -1.6), false, 45.0, 16.0],
	]:
		var v: Vector2 = ms[1]
		var m := SOLAR_MIRROR_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as StaticBody3D
		m.set_script(fan_mirror)
		m.name = String(ms[0])
		m.position = BUILDER.p_at(v.x, v.y)
		m.scale = Vector3.ONE * 1.2
		m.set("is_emitter", bool(ms[2]))
		m.set("beam_angle_deg", float(ms[3]))
		m.set("max_length", float(ms[4]))
		m.set("beam_height", 1.75)
		_add(g, m)
	_hint_stone(g, "Hint_SunSeal", BUILDER.p_at(-19.0, 3.0),
		"Cổng phong ấn mặt trời của đền: dùng Quạt thổi để xoay 2 tượng gương. Gương sát bờ sông hứng nắng – xoay cho tia sáng chiếu ngang sân sang gương phía Tây, rồi rọi chéo vào đĩa mặt trời trên cổng.")
	# Tường đổ nát dọc mép Bắc thềm Tháp Canh + vành cồn cát trên Lòng chảo (không nhảy tắt xuống Lòng chảo được)
	_ruin_wall_line(g, "BasinRimWall", [
		Vector2(-89.0, -6.3), Vector2(-84.0, -5.6), Vector2(-80.0, -5.4), Vector2(-77.0, -5.0), Vector2(-74.5, -4.4),
		Vector2(-72.0, -3.4), Vector2(-69.0, -2.4), Vector2(-66.0, -1.9), Vector2(-64.0, -1.4), Vector2(-62.0, -2.4),
		Vector2(-58.0, -2.9), Vector2(-55.0, -3.4), Vector2(-51.0, -3.4), Vector2(-48.0, -2.4), Vector2(-40.0, -2.4),
		Vector2(-38.0, -1.9), Vector2(-36.0, -0.9), Vector2(-34.0, -0.4), Vector2(-33.0, -0.4),
	])
	# Đền Tháp Canh kéo dài tới mép sông: tường bao phía Bắc, cổng phong ấn ở GIỮA tường (x -24.3..-19.7, thẳng trục bậc lên từ Ngã Tư), bậc xuống phía sau;
	# đoạn cuối men bờ sông tới mép lối nhỏ xuống cầu đá ngầm
	_ruin_wall_line(g, "WatchtowerTempleWall_W", [
		Vector2(-33.0, -0.4), Vector2(-33.0, -4.8), Vector2(-24.85, -4.8),
	])
	_ruin_wall_line(g, "WatchtowerTempleWall_E", [
		Vector2(-19.15, -4.8), Vector2(-11.0, -4.8), Vector2(-9.8, -2.2), Vector2(-9.4, -1.0),
	])

	# Vách cồn cát chặn lối tắt (L.BARRIERS – có tường vô hình): dựng tường đổ nát thật ngay mép giáp đất đi được
	var bw := _group(g, "BarrierRuinWalls")
	for line in [
		["SongNamHead_N", [Vector2(-116.5, 43.8), Vector2(-111.0, 43.8)]],
		["SongNamHead_S", [Vector2(-117.0, 56.2), Vector2(-113.0, 56.2)]],
		["OasisSouth_W", [Vector2(9.8, 57.0), Vector2(9.8, 72.6)]],
		["OasisSouth_E", [Vector2(43.8, 59.4), Vector2(43.8, 70.6)]],
		["OasisNorthShore", [Vector2(18.8, 23.6), Vector2(20.4, 24.2), Vector2(20.6, 27.2), Vector2(41.2, 27.2),
			Vector2(41.2, 33.2), Vector2(45.8, 33.2), Vector2(45.8, 36.6)]],
		["OasisWestPier", [Vector2(10.6, 35.4), Vector2(11.8, 36.3)]],
	]:
		_ruin_wall_line(bw, String(line[0]), line[1], 0.78, false)

	# 3. Thềm phía trên bậc Tiền đền (Đấu trường 12 cũ): tường đổ nát dọc mép thềm – chỉ xuống được qua bậc có cổng
	_ruin_wall_line(g, "TempleTerraceWall", [
		Vector2(-9.5, -35.0), Vector2(7.4, -35.0), Vector2(7.4, -31.4), Vector2(8.0, -31.0),
	])
	_ruin_wall_line(g, "TempleTerraceWall_E", [
		Vector2(17.0, -31.0), Vector2(23.5, -31.0),
	])

	# 4. Bậc xuống Tiền đền (chỗ thắt 8 m giữa bậc z -31): hạ Đấu trường 04 + dùng Quạt thổi lửa từ đài nguồn sang
	#    2 đài lửa hai bên đầu bậc
	var a04 := _arenas.get_node_or_null("Arena04_TempleCourtyard")
	var b_pts := [
		["TempleBrazier_Source", BUILDER.p_at(10.2, -45.6), true, Vector2(8.6, -36.6)],
		["TempleBrazier_West", BUILDER.p_at(8.6, -36.6), false, Vector2(18.6, -36.6)],
		["TempleBrazier_East", BUILDER.p_at(18.6, -36.6), false, Vector2(12.5, -31.0)],
	]
	var braziers: Array[StaticBody3D] = []
	for bs in b_pts:
		var bz := WIND_FLAME_BRAZIER_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as StaticBody3D
		bz.name = String(bs[0])
		bz.position = bs[1]
		var to: Vector2 = bs[3]
		var look := Vector3(to.x, 0.0, to.y) - Vector3((bs[1] as Vector3).x, 0.0, (bs[1] as Vector3).z)
		bz.rotation.y = atan2(-look.x, -look.z)
		bz.set("start_lit", bool(bs[2]))
		_add(g, bz)
		braziers.append(bz)
	for bi in braziers.size():
		if bi > 0:
			braziers[bi].set("prerequisite_brazier", braziers[bi].get_path_to(braziers[bi - 1]))
		if bi < braziers.size() - 1:
			braziers[bi].set("linked_target", braziers[bi].get_path_to(braziers[bi + 1]))
	var g4 := _root_gate(g, "Gate_TempleDescent", BUILDER.p_at(12.5, -31.0), 0.0, 8.8, 5.0, [a04, braziers[2]], true, true, 5.0)
	g4.set("open_message", "Lửa đã thắp – lối xuống Tiền đền đã mở!")

	# Cửa Kim Tự Tháp: 2 hàng đuốc tắt nối 2 ổ khóa với miệng 2 hố câu đố + làn lửa chỉ đường + lia camera khi xuống hố
	var guide := (load("res://components/puzzle/pyramid_quiz_guide.gd") as GDScript).new() as Node3D
	guide.name = "PyramidQuizGuide"
	_add(_quizzes, guide)
	var quiz1 := _quizzes.get_node_or_null("Quiz1")
	var quiz2 := _quizzes.get_node_or_null("Quiz2")
	var trails: Array[NodePath] = []
	var trail_pts := [
		[quiz1, [Vector2(106.0, -10.2), Vector2(99.0, -10.2), Vector2(92.0, -10.2), Vector2(85.0, -10.2), Vector2(79.2, -11.6)]],
		[quiz2, [Vector2(106.0, 2.2), Vector2(99.0, 2.2), Vector2(92.0, 2.2), Vector2(85.0, 2.2), Vector2(79.2, 3.6)]],
	]
	for ti in trail_pts.size():
		var tg := _group(_quizzes, "QuizTorchTrail_%d" % (ti + 1))
		for k in (trail_pts[ti][1] as Array).size():
			var v: Vector2 = trail_pts[ti][1][k]
			var torch := PYRAMID_TORCH_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as StaticBody3D
			torch.name = "TrailTorch_%d" % (k + 1)
			torch.position = BUILDER.p_at(v.x, v.y)
			torch.set("start_lit", false)
			_add(tg, torch)
			if trail_pts[ti][0] != null:
				_set_nodepath_array(torch, "unlock_sources", [trail_pts[ti][0]])
		trails.append(guide.get_path_to(tg))
	var qpaths: Array[NodePath] = []
	for q in [quiz1, quiz2]:
		qpaths.append(guide.get_path_to(q) if q != null else NodePath())
	guide.set("quizzes", qpaths)
	guide.set("trails", trails)
	var door := _quizzes.get_node_or_null("PyramidSealedDoor")
	if door != null:
		guide.set("door", guide.get_path_to(door))
	var pits: Array[Vector3] = [Vector3(74.0, 5.8, -28.0), Vector3(74.0, 5.8, 20.0)]
	guide.set("pit_centers", pits)
	var msgs: Array[String] = ["Đẩy quả cầu theo đường ray tới bệ đỏ – trụ xoay giữa sân đổi hướng các đoạn ray", "Đẩy quả cầu theo đường ray tới bệ đỏ – trụ xoay giữa sân đổi hướng các đoạn ray"]
	guide.set("pit_messages", msgs)


## Nghi thức Đài Lửa Gió – "lửa gọi quái" (FireRitualArena). Tâm bãi (-46, -28) cách chân thang Đông Nam ~16 m.
func _build_fire_ritual() -> void:
	var center := BUILDER.p_at(-46.0, -28.0)
	var a: Area3D = (load("res://components/fire_ritual_arena.gd") as GDScript).new()
	a.name = "BasinFireRitual"
	a.position = center
	a.set("title", "Nghi thức Đài Lửa Gió")
	_add(_arenas, a)
	var cs := CollisionShape3D.new()
	cs.name = "TriggerShape"
	var cyl := CylinderShape3D.new()
	cyl.radius = 11.0
	cyl.height = 8.0
	cs.shape = cyl
	cs.position.y = 4.0
	_add(a, cs)
	var waves: Array[Node3D] = []
	for wi in 3:
		var w := Node3D.new()
		w.name = "Wave%d" % (wi + 1)
		_add(a, w)
		waves.append(w)
	# Đợt 1 (đài thứ 2 bén lửa): bọ cạp + rắn tro + kền kền
	_enemy(waves[0], S_SCORPION, Vector3(-2.5, 0.05, -2.0), 0.0, false)
	_enemy(waves[0], S_SCORPION, Vector3(2.5, 0.05, -2.0), 0.0, false)
	_enemy(waves[0], S_ASH_ADDER, Vector3(-2.8, 0.05, 2.5), PI, false)
	_enemy(waves[0], S_VULTURE, Vector3(0.0, 1.6, 0.0), 0.0, false)
	# Đợt 2: thằn lằn + rắn cát
	_enemy(waves[1], S_SAND_LIZARD, Vector3(-3.2, 0.05, 2.8), PI, false)
	_enemy(waves[1], S_SAND_LIZARD, Vector3(2.8, 0.05, 2.8), PI, false)
	_enemy(waves[1], S_TWIN_LINKER, Vector3(-2.5, 0.05, -2.8), 0.0, false)
	_enemy(waves[1], S_TWIN_LINKER, Vector3(2.5, 0.05, -2.8), 0.0, false)
	_enemy(waves[1], S_ASH_ADDER, Vector3(2.8, 0.05, 2.5), PI, false)
	# Đợt 3 (đài cuối): golem đá + kền kền
	_enemy(waves[2], S_SANDSTONE_GOLEM, Vector3(0.0, 0.05, -1.5), 0.0, false)
	_enemy(waves[2], S_SCORPION, Vector3(-3.0, 0.05, 2.0), PI, false)
	_enemy(waves[2], S_VULTURE, Vector3(-1.6, 1.6, 1.0), 0.0, false)
	_enemy(waves[2], S_VULTURE, Vector3(1.6, 1.6, -1.6), 0.0, false)

	# 4 đài lửa quanh bãi: nguồn ở góc Đông Bắc (gần thang, cháy sẵn – thấy ngay) → Tây Bắc → Tây Nam → Đông Nam
	var b_pts := [
		["RitualBrazier_Source", Vector2(-40.0, -22.5), true],
		["RitualBrazier_2", Vector2(-52.0, -22.5), false],
		["RitualBrazier_3", Vector2(-52.0, -33.5), false],
		["RitualBrazier_4", Vector2(-40.0, -33.5), false],
	]
	var braziers: Array[StaticBody3D] = []
	for bs in b_pts:
		var v: Vector2 = bs[1]
		var bz := WIND_FLAME_BRAZIER_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as StaticBody3D
		bz.name = String(bs[0])
		bz.position = BUILDER.p_at(v.x, v.y)
		var look := Vector3(-46.0 - v.x, 0.0, -28.0 - v.y)
		bz.rotation.y = atan2(-look.x, -look.z)
		bz.scale = Vector3.ONE * 1.25
		bz.set("start_lit", bool(bs[2]))
		bz.set("persist", false)
		_add(a.get_parent(), bz)
		braziers.append(bz)
	var bpaths: Array[NodePath] = []
	for bi in braziers.size():
		if bi > 0:
			braziers[bi].set("prerequisite_brazier", braziers[bi].get_path_to(braziers[bi - 1]))
		if bi < braziers.size() - 1:
			braziers[bi].set("linked_target", braziers[bi].get_path_to(braziers[bi + 1]))
		bpaths.append(a.get_path_to(braziers[bi]))
	a.set("braziers", bpaths)
	# Cột lửa đánh dấu trên đài nguồn (nhìn thấy từ đầu thang)
	var beacon := OmniLight3D.new()
	beacon.name = "SourceBeaconLight"
	beacon.light_color = Color(1.0, 0.62, 0.2)
	beacon.light_energy = 3.0
	beacon.omni_range = 9.0
	beacon.position = Vector3(0.0, 3.2, 0.0)
	_add(braziers[0], beacon)

	var chest_pos := BUILDER.p_at(-46.0, -28.0)
	_vault_plinth(_arenas, "FireRitualVault", chest_pos)
	var chest := _chest(_arenas, "Chest_FireRitual", chest_pos, 6, true, "Rương Đài Lửa Gió", true, [], "", "gold")
	_set_nodepath_array(a, "reward_gates", [chest])
	_seed(_arenas, "Seed_FireRitual", BUILDER.p_at(-44.2, -28.0))
	_hint_stone(_arenas, "Hint_FireRitual", BUILDER.p_at(-37.0, -20.0),
		"Nghi thức Đài Lửa Gió: dùng Quạt thổi lửa từ đài đang cháy sang đài kế tiếp. Mỗi lần lửa bén, một bầy quái kéo tới – hạ hết mới truyền lửa tiếp được. Thắp đủ 4 đài để mở rương.")


## Dãy tường đổ nát (asset arena_wall_straight_ew + trụ arena_wall_gate_pillar, có va chạm thật) chạy theo đường gấp
## khúc `pts` (Vector2 x, z). Mỗi đoạn chia thành các tấm ~2,5 m, đặt trên mặt đất thấp nhất dưới tấm; trụ ở các đỉnh
## và xen giữa mỗi 3 tấm. `scale_y` 0,78 → cao ~4,4 m (Foxy nhảy tối đa ~3 m).
## `on_high_side`: tường dọc MÉP thềm / vách – đặt chân tường theo mặt đất CAO nhất dưới tấm (đủ cao so với mặt thềm);
## false: theo mặt đất thấp nhất (tường dưới chân cồn cát).
func _ruin_wall_line(parent: Node, line_name: String, pts: Array, scale_y := 0.78, on_high_side := true) -> Node3D:
	var grp := _group(parent, line_name)
	var seg_idx := 0
	for i in range(pts.size() - 1):
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var d := b - a
		var length := d.length()
		if length < 0.2:
			continue
		var dir := d / length
		var n := maxi(1, ceili(length / 2.5))
		var seg := length / float(n)
		for k in n:
			var c := a + dir * (float(k) + 0.5) * seg
			var p0 := a + dir * float(k) * seg
			var p1 := a + dir * float(k + 1) * seg
			var nrm := Vector2(-dir.y, dir.x) * 0.7
			var hs := [BUILDER.p_at(c.x, c.y).y, BUILDER.p_at(p0.x, p0.y).y, BUILDER.p_at(p1.x, p1.y).y]
			if on_high_side:
				for q in [c + nrm, c - nrm, p0 + nrm, p0 - nrm, p1 + nrm, p1 - nrm]:
					hs.append(BUILDER.p_at(q.x, q.y).y)
			var gy: float = hs.max() if on_high_side else hs.min()
			var w := ARENA_WALL_STRAIGHT_EW_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
			w.name = "Wall_%d" % seg_idx
			w.position = Vector3(c.x, gy - 0.15, c.y)
			w.rotation.y = atan2(-dir.y, dir.x)
			var sy := scale_y * (1.0 if seg_idx % 3 != 1 else 0.9)
			w.scale = Vector3((seg + 0.2) / 2.58, sy, 1.0)
			_add(grp, w)
			if k > 0 and k % 3 == 0:
				_wall_pillar(grp, "Pillar_%d" % seg_idx, p0, scale_y, gy)
			seg_idx += 1
	for i in pts.size():
		var v: Vector2 = pts[i]
		_wall_pillar(grp, "Corner_%d" % i, v, scale_y, NAN if not on_high_side else _max_ground(v, 0.7))
	return grp


func _max_ground(v: Vector2, r: float) -> float:
	var m := BUILDER.p_at(v.x, v.y).y
	for d in [Vector2(r, 0), Vector2(-r, 0), Vector2(0, r), Vector2(0, -r)]:
		m = maxf(m, BUILDER.p_at(v.x + d.x, v.y + d.y).y)
	return m


func _wall_pillar(parent: Node, pillar_name: String, at: Vector2, scale_y: float, ground_y := NAN) -> void:
	var pl := ARENA_WALL_PILLAR_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
	pl.name = pillar_name
	pl.position = BUILDER.p_at(at.x, at.y, -0.15)
	if not is_nan(ground_y):
		pl.position.y = ground_y - 0.15
	pl.scale = Vector3(1.0, scale_y * 1.08, 1.0)
	_add(parent, pl)


func _build_checkpoints() -> void:
	var g := _group(_gp, "Checkpoints")
	var pts := [
		["Checkpoint_VillageGate", -92.0, 46.2],   # 12/2026: sát điểm xuất phát (-92; 48) – vào màn là kích hoạt ngay
		["Checkpoint_Crossroads", -28.2, 20.0],
		["Checkpoint_Basin", -35.0, -17.0],
		["Checkpoint_Temple", 5.5, -47.5],
		["Checkpoint_Oasis", 53.0, 48.0],
		["Checkpoint_RuinsPlateau", 38.0, 4.0],
		["Checkpoint_PyramidFoot", 96.0, -4.0],
	]
	for p in pts:
		var cp: Node3D = CHECKPOINT_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
		cp.name = p[0]
		cp.position = BUILDER.p_at(p[1], p[2])
		_add(g, cp)


func _build_hint_stones() -> void:
	var g := _group(_gp, "HintStones")
	_hint_stone(g, "Hint_Village", BUILDER.p_at(-86.5, 43.2),
		"Phím [J] quất đuôi để tấn công / kích hoạt cơ quan, [Cách] nhảy, [Shift] lướt né.")
	_hint_stone(g, "Hint_AoLangOasis", BUILDER.p_at(-0.5, 36.8),
		"Hồ Ốc Đảo: Nhảy qua các tấm ván bè và thùng gỗ nổi ở cửa sông Tây Bắc để ra Đảo Giữa Hồ!")
	_hint_stone(g, "Hint_ConCat", BUILDER.p_at(-32.8, 22.5),
		"Cồn Cát: Dùng Quạt thổi bay các đụn cát chắn lối rồi luồn lách đẩy 2 khối đá (1 tầng & 2 tầng) vào đúng ổ trong khung đá! Đánh trụ ngọc để đặt lại.")
	_hint_stone(g, "Hint_Avenue", BUILDER.p_at(66.0, 0.5),
		"Cửa Kim Tự Tháp có 2 ổ khóa lửa. Mỗi hàng đuốc tắt từ cửa dẫn tới 1 hố câu đố (Bắc / Nam) – giải hố nào thì hàng đuốc đó cháy và ổ khóa đó sáng.")
	_hint_stone(g, "Hint_Crossroads", BUILDER.p_at(-26.8, 21.2),
		"Những hang đá nứt cần Búa, đụn cát cần Quạt, và công tắc mắt xa cần Súng. Hãy quay lại khi đã có đủ vũ khí!")
	_hint_stone(g, "Hint_Summit", Vector3(99.5, 7.0, 2.2),
		"Đại Kim Tự Tháp Pharaoh sừng sững phía trước! Hãy bước thẳng vào cửa hầm phía Tây để đối đầu Vệ Thần Lăng Mộ.")
	_hint_stone(g, "Hint_Zipline", BUILDER.p_at(102.5, 44.0),
		"Quảng Trường Sa Mạc: Thanh tẩy quái vật nơi đây để mở cổng trở về bờ Đông Ốc Đảo!")
	_hint_stone(g, "Hint_NWBasin", BUILDER.p_at(-34.0, -15.5),
		"Lòng chảo Tây Bắc: cầu Sông Bắc (phía Đông Bắc) đang chìm. Xoay các máng để dẫn nước tới bánh xe trước Hang Bắc – cửa hang mở – vào hang đứng lên công tắc đá để nâng cầu. Đài lửa gió bên cạnh là thử thách phụ có rương thưởng.")


func _build_kill_zone() -> void:
	var kz: Area3D = S_KILL.new()
	kz.name = "KillZone"
	kz.position = Vector3(40.0, L.VOID_Y - 2.0, 0.0) # y = -6.0m, bao phủ cả phần mở rộng phía Đông
	_add(_gp, kz)

	var cs := CollisionShape3D.new()
	cs.name = "CollisionShape3D"
	var box := BoxShape3D.new()
	box.size = Vector3(440.0, 4.0, 300.0)
	cs.shape = box
	_add(kz, cs)


func _build_player_and_hud() -> void:
	var spawn := Marker3D.new()
	spawn.name = "SpawnPoint"
	spawn.position = BUILDER.p_at(L.SPAWN.x, L.SPAWN.z, 0.3)
	_add(_gp, spawn)

	# HUD: GameHud (thụ động) + HudHost (phía game, ADR 0005) - HUD legacy đã xóa
	var hud := CanvasLayer.new()
	hud.name = "HUD"
	_add(_root, hud)

	var game_hud: Control = HUD_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	game_hud.name = "GameHud"
	_add(hud, game_hud)

	var host := Node.new()
	host.name = "HudHost"
	host.set_script(S_HUD_HOST)
	host.set("hud", game_hud)
	_add(_root, host)

	var player: Node3D = S_PLAYER.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	player.name = "Player"
	player.position = spawn.position
	player.set("max_health", 100)
	# Tắt HUD Nội Tại dựng sẵn của Foxy3D: gauge thứ hai của cluster đã hiển thị Nội Tại
	player.set("show_passive_hud", false)
	_add(_root, player)

	_root.set("player", player)
	_root.set("spawn_point", spawn)
	# HudHost.player gán SAU khi player được tạo - export kiểu Node sẽ pack thành NodePath.
	host.set("player", player)


# =====================================================================
# Helpers Khởi Tạo & Quản Lý Cây Node
# =====================================================================

func _aq_tier_spec(h: float, shape_idx: int, base_rot: int, w := 1.50, arm := 2.10, uid_tag := "") -> AqueductTierSpec:
	var spec: AqueductTierSpec = S_AQUEDUCT_TIER_SPEC.new()
	spec.resource_local_to_scene = true
	if not uid_tag.is_empty():
		spec.resource_name = "AqTierV4_" + uid_tag
		spec.set_scene_unique_id("aqv4_" + uid_tag)
	spec.height = h
	spec.shape = shape_idx as AqueductTierSpec.Shape
	spec.base_rot_steps = base_rot
	spec.trough_width = w
	spec.arm_length = arm
	return spec


func _build_aqueduct_cave_roof(parent: Node, extra_fade_nodes: Array[Node]) -> Node3D:
	var roof := Node3D.new()
	roof.name = "AqueductCaveRoof"
	roof.position = Vector3.ZERO
	roof.set_script(S_CAVE_ROOF_FADER)
	roof.set("roof_mesh_path", NodePath("RoofMesh"))
	roof.set("cave_bounds_min", Vector3(-92.5, -1.0, -83.5))
	roof.set("cave_bounds_max", Vector3(-79.5, 6.5, -68.8))
	roof.set("min_alpha", 0.08)
	roof.set("fade_speed", 4.2)
	_add(parent, roof)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var top_y_at := func(px: float, pz: float) -> float:
		var ty: float = BUILDER.terrain_height_at(px, pz)
		var y_canopy := 11.06 + 0.12 * sin(px * 0.42) * cos(pz * 0.36)
		var d_ellipse := Vector2((px - (-86.0)) / 5.1, (pz - (-76.5)) / 4.7).length() - 1.0
		var dx_door := maxf(0.0, absf(px - (-86.0)) - 3.0)
		var dz_door := maxf(0.0, -75.5 - pz) + maxf(0.0, pz - (-69.4))
		var d_door := Vector2(dx_door, dz_door).length()
		var d_gap := minf(maxf(0.0, d_ellipse * 4.7), d_door)
		if d_gap <= 0.02 or ty < 10.65:
			if d_door <= 0.2 or d_ellipse <= 0.05:
				return y_canopy
		var skirt_t := smoothstep(0.0, 2.2, d_gap)
		return lerpf(y_canopy, ty - 0.14, skirt_t)

	# 1. Mái cát đỉnh hang & phía trên cổng (0.5m grid x in [-94.5..-77.5], z in [-84.5..-69.5])
	const NX := 35
	const NZ := 31
	const X0 := -94.5
	const Z0 := -84.5
	const STEP := 0.5
	var top_pts := PackedVector3Array()
	top_pts.resize(NX * NZ)
	for iz in range(NZ):
		var pz := Z0 + float(iz) * STEP
		for ix in range(NX):
			var px := X0 + float(ix) * STEP
			top_pts[iz * NX + ix] = Vector3(px, top_y_at.call(px, pz), pz)

	var emit_quad := func(a: Vector3, b: Vector3, c: Vector3, d: Vector3, ua: float, ub: float, uc: float, ud: float) -> void:
		var tris := [
			[a, b, c, ua, ub, uc],
			[a, c, d, ua, uc, ud],
		]
		for t in tris:
			for vi in range(3):
				var v: Vector3 = t[vi]
				var te: float = t[vi + 3]
				st.set_color(Color(0.0, 0.0, 0.0, 1.0))
				st.set_uv(Vector2(v.x, v.z))
				st.set_uv2(Vector2(te, 0.0))
				st.add_vertex(v)

	for iz in range(NZ - 1):
		for ix in range(NX - 1):
			var p00 := top_pts[iz * NX + ix]
			var p10 := top_pts[iz * NX + ix + 1]
			var p11 := top_pts[(iz + 1) * NX + ix + 1]
			var p01 := top_pts[(iz + 1) * NX + ix]
			emit_quad.call(p00, p10, p11, p01, 1.0, 1.0, 1.0, 1.0)

	# 2. Vách đá dựng mặt Nam nối từ mép mái trên (z=-69.5) khít xuống ArchLintel (y=6.28m)
	const F_COLS := 17 # x in [-90.0 .. -82.0], step 0.5
	const F_ROWS := 5
	var f_pts := PackedVector3Array()
	var f_edge := PackedFloat32Array()
	f_pts.resize(F_COLS * F_ROWS)
	f_edge.resize(F_COLS * F_ROWS)
	for r in range(F_ROWS):
		var vt := float(r) / float(F_ROWS - 1)
		for cx in range(F_COLS):
			var fx := -90.0 + float(cx) * STEP
			var y_hi: float = top_y_at.call(fx, -69.5)
			var y_lo := 6.28
			var fy := lerpf(y_hi, y_lo, vt)
			var fz := -69.5 + (0.16 + 0.10 * sin(fx * 0.9 + fy * 0.55)) * sin(vt * PI)
			f_pts[r * F_COLS + cx] = Vector3(fx, fy, fz)
			f_edge[r * F_COLS + cx] = 1.0 - vt

	for r in range(F_ROWS - 1):
		for cx in range(F_COLS - 1):
			var i00 := r * F_COLS + cx
			var i10 := r * F_COLS + cx + 1
			var i11 := (r + 1) * F_COLS + cx + 1
			var i01 := (r + 1) * F_COLS + cx
			emit_quad.call(
				f_pts[i00], f_pts[i10], f_pts[i11], f_pts[i01],
				f_edge[i00], f_edge[i10], f_edge[i11], f_edge[i01]
			)

	st.generate_normals()
	var roof_mi := MeshInstance3D.new()
	roof_mi.name = "RoofMesh"
	roof_mi.mesh = st.commit()
	var terrain_mat := ResourceLoader.load(BUILDER.TERRAIN_MAT) as ShaderMaterial
	if terrain_mat != null:
		roof_mi.material_override = terrain_mat
	_add(roof, roof_mi)

	# Collider nóc hang ở y=10.6..11.1m để có thể đứng trên đồi, hoàn toàn phía trên cổng & tia probe rương
	var col_body := StaticBody3D.new()
	col_body.name = "RoofTopCollider"
	col_body.position = Vector3(-86.0, 10.6, -76.2)
	_add(roof, col_body)
	var cs := CollisionShape3D.new()
	cs.name = "CollisionShape3D"
	var box := BoxShape3D.new()
	box.size = Vector3(12.0, 1.0, 13.0)
	cs.shape = box
	_add(col_body, cs)

	_set_nodepath_array(roof, "extra_fade_paths", extra_fade_nodes)
	return roof


func _aq_pillar(
	parent: Node,
	pillar_name: String,
	pos: Vector3,
	yaw: float,
	h: float,
	length_m: float,
	end_mode := 0,
	drop_to := 3.10,
	open_arch := false,
	lower_en := false,
	lower_h := 3.10
) -> StaticBody3D:
	var pil := AQUEDUCT_MOD_PILLAR_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as StaticBody3D
	pil.name = pillar_name
	pil.position = pos
	pil.rotation.y = yaw
	pil.set("trough_height", h)
	pil.set("trough_length", length_m)
	pil.set("trough_width", 1.50)
	pil.set("end_mode", end_mode)
	pil.set("drop_to_height", drop_to)
	pil.set("open_arch_underneath", open_arch)
	pil.set("lower_tier_enabled", lower_en)
	pil.set("lower_tier_height", lower_h)
	_add(parent, pil)
	return pil


func _aq_rot(
	parent: Node,
	rot_name: String,
	pos: Vector3,
	specs: Array,
	cur_face: int,
	tgt_face: int,
	fixed := false
) -> StaticBody3D:
	var r := AQUEDUCT_MOD_HUB_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as StaticBody3D
	r.name = rot_name
	r.position = pos
	var typed_specs: Array[AqueductTierSpec] = []
	for s in specs:
		typed_specs.append(s as AqueductTierSpec)
	r.set("tier_count", typed_specs.size())
	r.set("tiers", typed_specs)
	r.set("is_fixed", fixed)
	r.set("column_radius", 0.72)
	r.set("gear_height", 1.35)
	r.set("current_face", cur_face)
	r.set("target_face", tgt_face)
	_add(parent, r)
	return r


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


func _set_nodepath_array(target: Node, prop: String, nodes: Array) -> void:
	var paths: Array[NodePath] = []
	for item in nodes:
		if item is NodePath:
			paths.append(item)
		elif item is Node:
			paths.append(target.get_path_to(item))
	target.set(prop, paths)


func _set_owner_recursive(node: Node, owner: Node) -> void:
	for c in node.get_children():
		if c.owner == null:
			c.owner = owner
		_set_owner_recursive(c, owner)


func _make_sandstone_mat(tint: Color = Color(0.76, 0.61, 0.42), cliff: bool = false) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	var tex_path := "res://assets/textures/cliff_rock.png" if cliff else "res://assets/textures/desert/sandstone_paving_v3.png"
	if ResourceLoader.exists(tex_path):
		mat.albedo_texture = load(tex_path)
	mat.albedo_color = tint
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3(0.35, 0.35, 0.35)
	mat.roughness = 0.9
	return mat


func _add_wall_box(parent: Node, wall_name: String, pos: Vector3, size: Vector3, mat: Material) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = wall_name
	body.position = pos
	_add(parent, body)

	var mi := MeshInstance3D.new()
	mi.name = "Mesh"
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	_add(body, mi)

	var cs := CollisionShape3D.new()
	cs.name = "CollisionShape3D"
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	_add(body, cs)
	return body


func _get_boulder_mesh() -> Mesh:
	if _boulder_mesh != null:
		return _boulder_mesh
	var inst := BOULDER_SCENE.instantiate()
	var vis := inst.get_node_or_null("Visual") as MeshInstance3D
	if vis != null:
		_boulder_mesh = vis.mesh
	inst.free()
	return _boulder_mesh


func _add_boulder_visual(parent: Node, vis_name: String, pos: Vector3, scale_vec: Vector3, yaw: float = 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = vis_name
	mi.mesh = _get_boulder_mesh()
	mi.position = pos
	mi.rotation.y = yaw
	mi.scale = scale_vec
	_add(parent, mi)
	return mi


func _enclose_mouth(
	parent: Node,
	prefix: String,
	pos: Vector3,
	yaw: float,
	mouth_w: float,
	_wall_h: float = 8.0,
	_flank_len: float = 5.5,
	thick: float = 1.8,
	_add_header: bool = false
) -> Node3D:
	var wrap := Node3D.new()
	wrap.name = "%s_SealWalls" % prefix
	wrap.position = pos
	wrap.rotation.y = yaw
	_add(parent, wrap)

	var is_nw_lock := prefix.begins_with("Lock")
	var is_aq_cave := (prefix == "AqueductCaveMouth")
	var eff_flank_len := 5.6 if is_nw_lock else (4.2 if is_aq_cave else (1.5 if prefix == "NorthDamEastGate" else 2.2))
	var rock_h := 6.2 if is_aq_cave else (3.8 if is_nw_lock else 1.9)
	var col_y := 3.1 if is_aq_cave else (1.4 if is_nw_lock else 0.95)
	var x_off := mouth_w * 0.5 + eff_flank_len * 0.5 + 0.08
	var basis_rot := Basis(Vector3.UP, yaw)

	for sgn in [-1.0, 1.0]:
		var wall := StaticBody3D.new()
		wall.name = "FlankWallL" if sgn < 0.0 else "FlankWallR"
		wall.position = Vector3(sgn * x_off, 0.0, 0.0)
		_add(wrap, wall)

		var cs := CollisionShape3D.new()
		cs.name = "CollisionShape3D"
		var shape := BoxShape3D.new()
		shape.size = Vector3(eff_flank_len, rock_h, thick)
		cs.shape = shape
		cs.position.y = col_y
		_add(wall, cs)

		# Đặt tảng đá trang trí lùi hẳn ra ngoài rìa cổng (tránh chạm trụ cổng), và không chôn vào vách đá cao
		var wp: Vector3 = pos + basis_rot * wall.position
		var ty_flank: float = BUILDER.terrain_height_at(wp.x, wp.z)
		if is_nw_lock or is_aq_cave:
			if ty_flank < pos.y + (3.0 if is_aq_cave else 1.5):
				_add_boulder_visual(wall, "Boulder_0", Vector3(sgn * 0.85, -0.25, 0.0), Vector3(1.0, 1.35, 1.0), 0.0 if sgn < 0.0 else PI)
		else:
			if ty_flank < pos.y + 2.2:
				var bx_scale := 0.62 if prefix == "NorthDamEastGate" else 0.72
				var bx_push := 0.85 if (prefix in ["TempleFallsSealGate", "ZiplineExitSealGate", "GrandGate"]) else (0.55 if prefix == "NorthDamEastGate" else 0.35)
				_add_boulder_visual(wall, "Boulder", Vector3(sgn * bx_push, 0.0, 0.0), Vector3(bx_scale, 0.88, 1.05), 0.0 if sgn < 0.0 else PI)

	if _add_header:
		var header := StaticBody3D.new()
		header.name = "HeaderWall"
		header.position = Vector3(0.0, 6.7, 0.0)
		_add(wrap, header)

		var hcs := CollisionShape3D.new()
		hcs.name = "CollisionShape3D"
		var hbox := BoxShape3D.new()
		hbox.size = Vector3(mouth_w + 1.8, 4.4, thick + 0.6)
		hcs.shape = hbox
		_add(header, hcs)

		if not is_aq_cave:
			for h_idx in range(3):
				var hx := -1.6 + float(h_idx) * 1.6
				_add_boulder_visual(wrap, "HeaderBoulder_%d" % h_idx, Vector3(hx, 5.0, 0.0), Vector3(1.25, 0.85, 1.05), float(h_idx) * 0.9)

	return wrap


func _vault_plinth(parent: Node, vault_name: String, pos: Vector3) -> Node3D:
	var vault := Node3D.new()
	vault.name = "%s_Vault" % vault_name
	vault.position = pos
	_add(parent, vault)

	var plinth := DESERT_VAULT_PLINTH_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as StaticBody3D
	plinth.name = "Plinth"
	plinth.position = Vector3.ZERO
	_add(vault, plinth)

	return vault


func _make_water_wheel(parent: Node, wheel_name: String, pos: Vector3, yaw: float = 0.0, spin_day: float = 5.0, spin_night: float = 7.0) -> StaticBody3D:
	var ww: StaticBody3D = SONG_NAM_WATER_WHEEL_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as StaticBody3D
	ww.name = wheel_name
	ww.position = pos
	ww.rotation.y = yaw
	ww.set("spin_time_day", spin_day)
	ww.set("spin_time_night", spin_night)
	_add(parent, ww)
	return ww


func _make_step_stone(parent: Node, stone_name: String, pos: Vector3, mode: int = 0, source_path: NodePath = NodePath("")) -> Node3D:
	var stone_scene := load(STEPPING_STONE_CYAN_PATH) as PackedScene
	var st: Node3D = stone_scene.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	st.name = stone_name
	st.position = pos
	st.set("mode", mode)
	st.set("submerged_depth", 1.65)
	st.set("rise_height", 0.0)
	if not source_path.is_empty():
		st.set("source", source_path)
	_add(parent, st)
	return st


func _make_geyser(parent: Node, geyser_name: String, pos: Vector3, lift_h: float = 8.0, speed: float = 14.5, always_on: bool = true) -> Node3D:
	var g: Node3D = SAND_GEYSER_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	g.name = geyser_name
	g.position = pos
	g.set("always_on", always_on)
	g.set("lift_height", lift_h)
	g.set("updraft_speed", speed)
	_add(parent, g)
	return g


func _make_quicksand(parent: Node, pit_name: String, pos: Vector3) -> Node3D:
	var qp: Node3D = QUICKSAND_PIT_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	qp.name = pit_name
	qp.position = pos
	_add(parent, qp)
	return qp


func _make_shot_blocker(parent: Node, blocker_name: String, pos: Vector3, size: Vector3) -> StaticBody3D:
	var b := DESERT_SHOT_BLOCKER_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as StaticBody3D
	b.name = blocker_name
	b.position = pos
	b.scale = Vector3(size.x / 1.1, size.y / 2.4, size.z / 1.1)
	_add(parent, b)
	return b


func _blowable_sand_pile(
	parent: Node,
	pile_name: String,
	pos: Vector3,
	yaw: float = 0.0,
	restore: bool = false,
	block_size: Vector3 = Vector3(1.80, 1.80, 1.80),
	visual_scale: Vector3 = Vector3.ONE
) -> StaticBody3D:
	var sp := DESERT_BLOWABLE_SAND_PILE_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as StaticBody3D
	sp.name = pile_name
	sp.position = pos
	sp.rotation.y = yaw
	sp.set("restore_on_reset", restore)
	sp.set("block_size", block_size)
	sp.set("visual_scale", visual_scale)
	if sp.has_method("_ensure_collision_shape"):
		sp.call("_ensure_collision_shape")
	var vis := sp.get_node_or_null("Visuals") as Node3D
	if vis != null:
		vis.scale = visual_scale
	_add(parent, sp)
	return sp


func _blast_rock_pile(parent: Node, pile_name: String, pos: Vector3, size: Vector3, yaw: float = 0.0, rock_seed: int = 77) -> StaticBody3D:
	var br := BLAST_ROCK_PILE_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as StaticBody3D
	br.name = pile_name
	br.position = pos
	br.rotation.y = yaw
	br.set("pile_size", size)
	br.set("random_seed", rock_seed)
	br.set("extra_block_height", 2.5)
	br.set("rock_count", 22)
	_add(parent, br)
	return br


func _root_gate(parent: Node, gate_name: String, pos: Vector3, yaw: float, width: float, height: float, sources: Array, require_all: bool, stay_open: bool, open_depth: float = 4.2) -> Node3D:
	var g: Node3D = DESERT_ROOT_GATE_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	g.name = gate_name
	g.position = pos
	g.rotation.y = yaw
	g.scale = Vector3(maxf(width, 2.8) / 3.8, maxf(height, 3.6) / 4.06, 1.0)
	g.set("open_depth", open_depth)
	g.set("require_all", require_all)
	g.set("stay_open", stay_open)
	_add(parent, g)

	var src_paths: Array[NodePath] = []
	for s in sources:
		if s is NodePath:
			src_paths.append(s)
		elif s is Node:
			src_paths.append(g.get_path_to(s))
	g.set("sources", src_paths)

	return g


func _brazier(parent: Node, brazier_name: String, pos: Vector3) -> StaticBody3D:
	var b: StaticBody3D = DESERT_BRAZIER_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as StaticBody3D
	b.name = brazier_name
	b.position = pos
	_add(parent, b)
	return b


func _day_night_zone(parent: Node, zone_name_node: String, center: Vector3, size: Vector3, label_name: String, start_night: bool = false) -> Area3D:
	var z: Area3D = S_DAY_NIGHT_ZONE.new()
	z.name = zone_name_node
	z.position = center
	z.set("zone_name", label_name)
	z.set("start_night", start_night)
	_add(parent, z)

	var cs := CollisionShape3D.new()
	cs.name = "CollisionShape3D"
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	_add(z, cs)

	return z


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


func _chest(
	parent: Node,
	chest_name: String,
	pos: Vector3,
	amber: int = 10,
	heal: bool = false,
	label: String = "",
	start_locked: bool = false,
	unlock_sources: Array = [],
	locked_hint: String = "",
	chest_tier: String = "silver"
) -> StaticBody3D:
	var tier := chest_tier
	# Rương gỗ mặc định luôn không bị khóa
	var sealed := false if tier == "wood" else (start_locked or (not unlock_sources.is_empty()))
	var pck: PackedScene = WOOD_CHEST_SCENE
	if tier == "gold":
		pck = GOLD_CHEST_LOCKED_SCENE if sealed else GOLD_CHEST_SCENE
	elif tier == "silver":
		pck = SILVER_CHEST_LOCKED_SCENE if sealed else SILVER_CHEST_SCENE

	var c: StaticBody3D = pck.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as StaticBody3D
	c.name = chest_name
	c.position = pos
	c.set("chest_tier", tier)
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


## Hạt mầm Sa mạc đổi thành nguyên liệu (12/2026: tổng nguyên liệu Sa mạc ~175 – xem tools/material_budget.gd)
const SEED_MATERIAL := 1


func _seed(parent: Node, seed_name: String, pos: Vector3) -> Area3D:
	var s: Area3D = S_SEED.make(seed_name, pos)
	s.set("material_amount", SEED_MATERIAL)
	_add(parent, s)
	return s


func _amber(parent: Node, amber_name: String, pos: Vector3, amount: int = 5) -> Area3D:
	var a: Area3D = S_AMBER.new()
	a.name = amber_name
	a.position = pos
	a.set("amount", amount)
	if a.has_method("_build_visuals"):
		a.call("_build_visuals")
	_add(parent, a)
	return a


func _push_boulder(parent: Node, boulder_name: String, pos: Vector3) -> AnimatableBody3D:
	var b := DESERT_PUSH_BOULDER_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as AnimatableBody3D
	b.name = boulder_name
	b.position = pos
	_add(parent, b)
	return b


func _weapon_push_boulder(parent: Node, boulder_name: String, pos: Vector3, weapon: StringName, cells: int = 3, _band_col: Color = Color(0.2, 0.8, 0.9)) -> AnimatableBody3D:
	var b := DESERT_WEAPON_PUSH_BOULDER_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as AnimatableBody3D
	b.name = boulder_name
	b.position = pos
	b.set("weapon", weapon)
	b.set("push_cells", cells)
	_add(parent, b)
	return b


func _pressure_switch(parent: Node, switch_name: String, pos: Vector3, heavy: bool = false) -> Area3D:
	var s := DESERT_PRESSURE_SWITCH_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Area3D
	s.name = switch_name
	s.position = pos
	s.set("heavy_only", heavy)
	if heavy:
		s.scale = Vector3(1.15, 1.0, 1.15)
	_add(parent, s)
	return s


func _weapon_switch(parent: Node, switch_name: String, pos: Vector3, style: int, weapon: StringName, on_time: float = 0.0) -> StaticBody3D:
	var scene: PackedScene
	match style:
		0: scene = DESERT_WEAPON_WINDMILL_SCENE
		1: scene = DESERT_WEAPON_STAKE_SCENE
		_: scene = DESERT_WEAPON_TARGET_SCENE
	var ws := scene.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as StaticBody3D
	ws.name = switch_name
	ws.position = pos
	ws.set("style", style)
	ws.set("weapon", weapon)
	ws.set("on_time", on_time)
	_add(parent, ws)
	return ws


func _hint_stone(parent: Node, stone_name: String, pos: Vector3, text: String) -> Area3D:
	var h: Area3D = DESERT_HINT_STONE_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Area3D
	h.name = stone_name
	h.position = pos
	h.set("text", text)
	_add(parent, h)
	return h


func _enemy(parent: Node, script_res: Script, pos: Vector3, yaw: float = 0.0, active: bool = true) -> Node3D:
	var e: Node3D = script_res.new()
	e.name = "%s_%d" % [script_res.resource_path.get_file().get_basename().to_pascal_case(), parent.get_child_count()]
	e.position = pos
	e.rotation.y = yaw
	e.set("start_active", active)
	_add(parent, e)
	return e
