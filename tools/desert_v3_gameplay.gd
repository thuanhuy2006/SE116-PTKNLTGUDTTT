class_name DesertV3Gameplay
extends RefCounted

## Module lắp ghép toàn bộ gameplay cho Sa Mạc Desert V3 (Task 5):
## - Quizzes: Quiz 1, Quiz 2 (embedded_mode), DayNightZone hố, Đại Cổng Kim Tự Tháp, Đuốc, Controller
## - Arenas: 6 Đấu trường chiến đấu (Arena01..Arena06), Arena06 đỉnh Kim Tự Tháp kích hoạt NextMapPortalGoal
## - MainPuzzles: 3 Câu đố cốt truyện chính (Giếng làng, Tháp canh cổ, Đền cổ sa thạch)
## - SecretAreas: Khu vực khóa Tây Bắc & 4 Khu ẩn vũ khí (Búa, Quạt, Súng, Búa + Quạt)
## - Checkpoints (6 điểm), HintStones (5 cột gợi ý), KillZone (-6m), Player (Foxy3D), HUD (JungleHud)

const L := preload("res://tools/desert_v3_layout.gd")
const BUILDER := preload("res://tools/desert_v3_builder.gd")

const S_LEVEL := preload("res://scripts/level.gd")
const S_HUD := preload("res://ui/jungle_hud.gd")
const S_PLAYER := preload("res://entities/player_3d/foxy_3d.tscn")
const S_GATE_CONTROLLER := preload("res://levels/desert/desert_v3_pyramid_gate_controller.gd")

const QUIZ1_SCENE := preload("res://levels/desert/rail_puzzle/quiz_1.tscn")
const QUIZ2_SCENE := preload("res://levels/desert/rail_puzzle/quiz_2.tscn")
const PURPLE_GATE_SCENE := preload("res://entities/objects/desert/purple_ancient_gate.tscn")
const BOULDER_SCENE := preload("res://entities/objects/desert/sandstone_boulder.tscn")
const PILLAR_SCENE := preload("res://entities/objects/desert/sandstone_pillar.tscn")
const CHECKPOINT_SCENE := preload("res://assets/models/checkpoint/checkpoint.tscn")
const SUN_MOON_TOTEM_SCENE := preload("res://entities/objects/desert/sun_moon_totem.tscn")
const PYRAMID_TORCH_SCENE := preload("res://entities/objects/desert/pyramid_torch.tscn")
const LOTUS_SCENE_PATH := "res://entities/objects/desert/desert_lotus.tscn"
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
const DESERT_PORTAL_GOAL_SCENE := preload("res://entities/objects/desert/desert_portal_goal.tscn")
const DESERT_SHOT_BLOCKER_SCENE := preload("res://entities/objects/desert/desert_shot_blocker.tscn")
const DESERT_CRUMBLE_BRIDGE_SCENE := preload("res://entities/objects/desert/desert_crumble_bridge.tscn")
const DESERT_BLOWABLE_SAND_PILE_SCENE := preload("res://entities/objects/desert/desert_blowable_sand_pile.tscn")
const DESERT_PUSH_BOULDER_SCENE := preload("res://entities/objects/desert/desert_push_boulder.tscn")
const DESERT_WEAPON_PUSH_BOULDER_SCENE := preload("res://entities/objects/desert/desert_weapon_push_boulder.tscn")
const DESERT_VAULT_PLINTH_SCENE := preload("res://entities/objects/desert/desert_vault_plinth.tscn")
const DESERT_WEAPON_WINDMILL_SCENE := preload("res://entities/objects/desert/desert_weapon_windmill.tscn")
const DESERT_WEAPON_STAKE_SCENE := preload("res://entities/objects/desert/desert_weapon_stake.tscn")
const DESERT_WEAPON_TARGET_SCENE := preload("res://entities/objects/desert/desert_weapon_target.tscn")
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

const WOOD_CHEST_SCENE := preload("res://entities/objects/chests/wood_chest.tscn")
const SILVER_CHEST_SCENE := preload("res://entities/objects/chests/silver_chest.tscn")
const SILVER_CHEST_LOCKED_SCENE := preload("res://entities/objects/chests/silver_chest_locked.tscn")
const GOLD_CHEST_SCENE := preload("res://entities/objects/chests/gold_chest.tscn")
const GOLD_CHEST_LOCKED_SCENE := preload("res://entities/objects/chests/gold_chest_locked.tscn")

const S_SAND_GEYSER_SOURCE := true
const S_SOURCE_BRIDGE := preload("res://components/puzzle/source_driven_bridge.gd")
const S_SANDSTORM_BARRIER := preload("res://components/puzzle/sandstorm_barrier.gd")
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
const S_BLAST_ROCK := preload("res://entities/objects/desert/blast_rock_pile.gd")
const S_LIFT := preload("res://components/puzzle/lift_platform.gd")
const S_LOTUS_PATH := "res://entities/objects/day_night_objects/lotus.gd"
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
const S_KILL := preload("res://components/kill_zone.gd")

# Quái
const S_RABBIT := preload("res://entities/enemies/forest/rabbit.gd")
const S_BEE := preload("res://entities/enemies/forest/bee.gd")
const S_BOAR := preload("res://entities/enemies/forest/boar.gd")
const S_BEETLE := preload("res://entities/enemies/forest/armored_beetle.gd")
const S_WOLF := preload("res://entities/enemies/forest/night_wolf.gd")
const S_SPIDER := preload("res://entities/enemies/forest/spider.gd")

var _root: Node3D
var _gp: Node3D
var _quizzes: Node3D
var _arenas: Node3D
var _main_puzzles: Node3D
var _secret_areas: Node3D
var _arena14: Area3D
var _boulder_mesh: Mesh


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

	# DayNightZone cho hố Quiz 1
	_day_night_zone(_quizzes, "Quiz1Zone", Vector3(74.0, 6.8, -28.0), Vector3(28.0, 12.0, 28.0), "Hố Câu Đố 1", false)

	# 2. Quiz 2 Pit (center (74, 20), floor y = 5.8m)
	var quiz2: Node3D = QUIZ2_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	quiz2.name = "Quiz2"
	quiz2.position = Vector3(64.0, 5.81, 9.0)
	quiz2.set("embedded_mode", true)
	_add(_quizzes, quiz2)

	# DayNightZone cho hố Quiz 2
	_day_night_zone(_quizzes, "Quiz2Zone", Vector3(74.0, 6.8, 20.0), Vector3(28.0, 12.0, 28.0), "Hố Câu Đố 2", false)

	# 3. PyramidApproachGrandGate tại (92, -4), y = 7.0m
	var gate_group := _group(_quizzes, "PyramidApproachGrandGate")
	gate_group.position = Vector3(92.0, 7.0, -4.0)

	# Cổng đá vòm tím (rotation.y = PI / 2 để trải ngang trục Z)
	var arch: Node3D = PURPLE_GATE_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	arch.name = "VisualArch"
	arch.rotation.y = PI * 0.5
	_add(gate_group, arch)

	# Rào chắn RootGate bên trong vòm cổng
	var barrier := _root_gate(
		gate_group,
		"PyramidApproachBarrier",
		Vector3.ZERO,
		PI * 0.5,
		3.8,
		4.5,
		[quiz1, quiz2],
		true,
		true,
		4.2
	)

	# Bức màn bão cát cổ đại bao kín 2 cánh Đại Cổng và chu vi chân Kim Tự Tháp (chống đi vòng)
	var sandstorm := S_SANDSTORM_BARRIER.new() as Node3D
	sandstorm.name = "PyramidSandstormBarrier"
	sandstorm.call("build_perimeter", [
		Rect2(0.0, -11.225, 1.0, 16.55),   # Cánh Tây-Bắc từ cột cổng (-2.95) tới z = -19.5 (world -23.5)
		Rect2(0.0, 11.225, 1.0, 16.55),    # Cánh Tây-Nam từ cột cổng (+2.95) tới z = +19.5 (world +15.5)
		Rect2(19.75, -19.5, 39.5, 1.0),    # Mặt Bắc chu vi Kim Tự Tháp
		Rect2(19.75, 19.5, 39.5, 1.0),     # Mặt Nam chu vi Kim Tự Tháp
		Rect2(39.5, 0.0, 1.0, 40.0),       # Mặt Đông chu vi Kim Tự Tháp
	])
	_add(gate_group, sandstorm)

	# 2 Ngọn đuốc Brazier đặt hai bên đại lộ
	var brazier1 := _brazier(_quizzes, "Quiz1SolvedBrazier", BUILDER.p_at(90.0, -10.0))
	var brazier2 := _brazier(_quizzes, "Quiz2SolvedBrazier", BUILDER.p_at(90.0, 2.0))

	# Controller điều khiển mở cổng & tan bão cát
	var ctrl: Node3D = S_GATE_CONTROLLER.new()
	ctrl.name = "PyramidGateController"
	_add(_quizzes, ctrl)
	ctrl.set("quiz1_path", ctrl.get_path_to(quiz1))
	ctrl.set("quiz2_path", ctrl.get_path_to(quiz2))
	ctrl.set("gate_path", ctrl.get_path_to(barrier))
	ctrl.set("sandstorm_path", ctrl.get_path_to(sandstorm))
	ctrl.set("brazier1_path", ctrl.get_path_to(brazier1))
	ctrl.set("brazier2_path", ctrl.get_path_to(brazier2))


# =====================================================================
# B. 14 Đấu Trường Chiến Đấu (Arena01..Arena14)
# =====================================================================

func _build_arenas() -> void:
	# 1. Arena01_SouthValleyPatrol (Valley approach (-48, 42)): Onboarding skirmish
	var a01 := _group(_arenas, "Arena01_SouthValleyPatrol")
	a01.position = BUILDER.p_at(-48.0, 43.0)
	_enemy(a01, S_RABBIT, Vector3(-2.0, 0.05, -2.0), 0.0, true)
	_enemy(a01, S_RABBIT, Vector3(2.0, 0.05, -1.0), PI * 0.5, true)
	_enemy(a01, S_RABBIT, Vector3(0.0, 0.05, 2.0), PI, true)
	_enemy(a01, S_BEE, Vector3(-1.5, 1.6, 1.0), 0.0, true)
	_enemy(a01, S_BEE, Vector3(1.5, 1.6, -1.5), -PI * 0.5, true)
	_amber(a01, "AmberReward1", Vector3(-1.0, 0.4, 0.0), 5)
	_amber(a01, "AmberReward2", Vector3(1.0, 0.4, 0.0), 5)
	_amber(a01, "AmberReward3", Vector3(0.0, 0.4, 1.2), 5)
	var a01_wood := _chest(_arenas, "Chest_SouthValleyPatrol", BUILDER.p_at(-52.5, 46.5), 12, false, "Rương Gỗ Thung Lũng", false, [], "", "wood")
	a01_wood.rotation.y = deg_to_rad(30.0)

	# 2. Arena02_DunesCanyonAmbush ((-24, -10), radius 16m)
	var a02 := _arena(_arenas, "Arena02_DunesCanyonAmbush", BUILDER.p_at(-24.0, -10.0), 16.0, "Hẻm Núi Cát Đỏ")
	var w1_02 := a02.get_node("Wave1")
	_enemy(w1_02, S_RABBIT, Vector3(-4.0, 0.05, -3.0), 0.0, false)
	_enemy(w1_02, S_RABBIT, Vector3(4.0, 0.05, -2.0), PI, false)
	_enemy(w1_02, S_RABBIT, Vector3(0.0, 0.05, 4.0), -PI * 0.5, false)
	_enemy(w1_02, S_SPIDER, Vector3(-3.0, 0.05, 2.0), 0.4, false)
	_enemy(w1_02, S_SPIDER, Vector3(3.0, 0.05, 3.0), -0.4, false)
	var w2_02 := a02.get_node("Wave2")
	_enemy(w2_02, S_BOAR, Vector3(-5.0, 0.05, 0.0), PI * 0.5, false)
	_enemy(w2_02, S_BOAR, Vector3(5.0, 0.05, 0.0), -PI * 0.5, false)
	_enemy(w2_02, S_BEE, Vector3(-2.0, 1.6, -3.0), 0.0, false)
	_enemy(w2_02, S_BEE, Vector3(2.0, 1.6, 3.0), PI, false)
	var a02_chest_pos := BUILDER.p_at(-33.4, -10.0)
	_vault_plinth(_arenas, "CanyonReward", a02_chest_pos)
	var a02_chest := _chest(_arenas, "Chest_CanyonReward", a02_chest_pos, 20, false, "Rương Hẻm Núi Cát", true, [], "", "silver")
	_set_nodepath_array(a02, "reward_gates", [a02_chest])
	_amber(_arenas, "Amber_Canyon1", BUILDER.p_at(-33.4, -11.8), 5)
	_amber(_arenas, "Amber_Canyon2", BUILDER.p_at(-33.4, -8.2), 5)

	# 3. Arena03_OasisBanditCamp ((44, 53), TraiCuopOcDao)
	var a03 := _arena(_arenas, "Arena03_OasisBanditCamp", BUILDER.p_at(44.0, 53.0), 15.0, "Trại Cướp Ốc Đảo")
	var w1_03 := a03.get_node("Wave1")
	_enemy(w1_03, S_BEETLE, Vector3(-3.0, 0.05, -3.0), 0.0, false)
	_enemy(w1_03, S_BEETLE, Vector3(3.0, 0.05, -3.0), 0.0, false)
	_enemy(w1_03, S_RABBIT, Vector3(-4.0, 0.05, 2.0), PI * 0.5, false)
	_enemy(w1_03, S_RABBIT, Vector3(0.0, 0.05, 4.0), PI, false)
	_enemy(w1_03, S_RABBIT, Vector3(4.0, 0.05, 2.0), -PI * 0.5, false)
	var w2_03 := a03.get_node("Wave2")
	_enemy(w2_03, S_BOAR, Vector3(-4.0, 0.05, -1.0), PI * 0.5, false)
	_enemy(w2_03, S_BOAR, Vector3(4.0, 0.05, -1.0), -PI * 0.5, false)
	_enemy(w2_03, S_SPIDER, Vector3(-2.0, 0.05, 3.0), 0.0, false)
	_enemy(w2_03, S_SPIDER, Vector3(2.0, 0.05, 3.0), 0.0, false)
	var a03_chest_pos := BUILDER.p_at(44.0, 40.5)
	_vault_plinth(_arenas, "BanditVault", a03_chest_pos)
	var a03_chest := _chest(_arenas, "Chest_BanditVault", a03_chest_pos, 25, true, "Rương Trại Cướp", true, [], "", "silver")
	_set_nodepath_array(a03, "reward_gates", [a03_chest])
	_seed(_arenas, "Seed_BanditCamp", BUILDER.p_at(45.8, 40.5))

	# 4. Arena04_TempleCourtyard ((14, -49.5), NuiDen approach)
	var a04 := _arena(_arenas, "Arena04_TempleCourtyard", BUILDER.p_at(14.0, -49.5), 12.0, "Tiền Sảnh Đền Cổ")
	var w1_04 := a04.get_node("Wave1")
	_enemy(w1_04, S_SPIDER, Vector3(-3.0, 0.05, -2.0), 0.0, false)
	_enemy(w1_04, S_SPIDER, Vector3(3.0, 0.05, -2.0), 0.0, false)
	_enemy(w1_04, S_BEE, Vector3(-2.0, 1.6, 2.0), PI, false)
	_enemy(w1_04, S_BEE, Vector3(2.0, 1.6, 2.0), PI, false)
	_enemy(w1_04, S_BEE, Vector3(0.0, 1.8, 0.0), 0.0, false)
	var w2_04 := a04.get_node("Wave2")
	_enemy(w2_04, S_BEETLE, Vector3(-3.5, 0.05, -1.0), 0.0, false)
	_enemy(w2_04, S_BEETLE, Vector3(3.5, 0.05, -1.0), 0.0, false)
	_enemy(w2_04, S_WOLF, Vector3(-2.0, 0.05, 3.0), PI, false)
	_enemy(w2_04, S_WOLF, Vector3(2.0, 0.05, 3.0), PI, false)
	var a04_chest_pos := BUILDER.p_at(22.5, -49.5)
	_vault_plinth(_arenas, "TempleCourtyardVault", a04_chest_pos)
	var a04_chest := _chest(_arenas, "Chest_Arena04", a04_chest_pos, 35, true, "Rương Tiền Sảnh Đền", true, [], "", "gold")
	_set_nodepath_array(a04, "reward_gates", [a04_chest])

	# 5. Arena05_RuinsPlateau ((42, -4), CaoNguyenTanTich)
	var a05 := _arena(_arenas, "Arena05_RuinsPlateau", BUILDER.p_at(42.0, -4.0), 14.0, "Cao Nguyên Tàn Tích")
	var w1_05 := a05.get_node("Wave1")
	_enemy(w1_05, S_BOAR, Vector3(-4.0, 0.05, -3.0), PI * 0.5, false)
	_enemy(w1_05, S_BOAR, Vector3(4.0, 0.05, -3.0), -PI * 0.5, false)
	_enemy(w1_05, S_BEETLE, Vector3(-2.0, 0.05, 3.0), 0.0, false)
	_enemy(w1_05, S_BEETLE, Vector3(2.0, 0.05, 3.0), 0.0, false)
	var w2_05 := a05.get_node("Wave2")
	_enemy(w2_05, S_WOLF, Vector3(-3.0, 0.05, -2.0), 0.0, false)
	_enemy(w2_05, S_WOLF, Vector3(3.0, 0.05, -2.0), 0.0, false)
	_enemy(w2_05, S_SPIDER, Vector3(-2.5, 0.05, 3.0), PI, false)
	_enemy(w2_05, S_SPIDER, Vector3(2.5, 0.05, 3.0), PI, false)
	var a05_chest_pos := BUILDER.p_at(33.5, -7.5)
	_vault_plinth(_arenas, "RuinsArenaVault", a05_chest_pos)
	var a05_chest := _chest(_arenas, "Chest_Arena05", a05_chest_pos, 35, true, "Rương Cao Nguyên Tàn Tích", true, [], "", "gold")
	_set_nodepath_array(a05, "reward_gates", [a05_chest])

	# 6. Arena06_PyramidSummitBoss ((114, -4) trên đỉnh Kim Tự Tháp y = 15.05m)
	# Tất cả quái, Vault, Hint và Goal chia vùng tách bạch trên sàn [109..119] × [-9..+1] tại y = 15.05m
	var a06 := _arena(_arenas, "Arena06_PyramidSummitBoss", Vector3(114.0, 15.0, -4.0), 9.0, "Đỉnh Kim Tự Tháp – Hộ Vệ Cổ Đại")
	var w1_06 := a06.get_node("Wave1")
	_enemy(w1_06, S_BEETLE, Vector3(-3.3, 0.05, -0.2), 0.0, false)
	_enemy(w1_06, S_BEETLE, Vector3(-0.3, 0.05, -0.2), 0.0, false)
	_enemy(w1_06, S_WOLF, Vector3(-3.2, 0.05, 2.5), PI, false)
	_enemy(w1_06, S_WOLF, Vector3(-0.2, 0.05, 2.5), PI, false)

	var w2_06 := a06.get_node("Wave2")
	_enemy(w2_06, S_WOLF, Vector3(-3.4, 0.05, 1.1), 0.0, false)
	_enemy(w2_06, S_WOLF, Vector3(-0.3, 0.05, 1.1), 0.0, false)
	var boss_06 := _enemy(w2_06, S_BOAR, Vector3(-1.8, 0.05, 2.5), PI, false)
	boss_06.name = "Boss_DesertGuardianBoar"
	boss_06.scale = Vector3(1.65, 1.65, 1.65)
	boss_06.set("max_hp", 220.0)
	boss_06.set("hp", 220.0)
	_enemy(w2_06, S_SPIDER, Vector3(-2.4, 0.05, 0.2), 0.0, false)
	_enemy(w2_06, S_SPIDER, Vector3(-1.1, 0.05, 0.2), 0.0, false)

	var a06_chest_pos := Vector3(111.5, 15.05, -7.8)
	_vault_plinth(_arenas, "SummitBossVault", a06_chest_pos)
	var a06_chest := _chest(_arenas, "SummitBossChest", a06_chest_pos, 60, true, "Kho Báu Đỉnh Kim Tự Tháp", true, [], "", "gold")
	_set_nodepath_array(a06, "reward_gates", [a06_chest])

	# Điểm đích kết thúc màn NextMapPortalGoal trên đỉnh tháp tại (117, 15.05, -4)
	var goal := DESERT_PORTAL_GOAL_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Area3D
	goal.name = "NextMapPortalGoal"
	goal.position = Vector3(117.0, 15.05, -4.0)
	goal.set("start_active", false)
	_add(_arenas, goal)

	# Kết nối arena cleared -> kích hoạt goal
	a06.connect("cleared", Callable(goal, "activate"), Object.CONNECT_PERSIST)

	# 7. Arena07_ThungLungLang ((-90, 16), ThungLungLang)
	var a07 := _arena(_arenas, "Arena07_ThungLungLang", BUILDER.p_at(-90.0, 16.0), 9.0, "Thung Lũng Làng Bắc")
	var w1_07 := a07.get_node("Wave1")
	_enemy(w1_07, S_RABBIT, Vector3(-2.5, 0.05, -2.5), 0.0, false)
	_enemy(w1_07, S_RABBIT, Vector3(2.5, 0.05, -2.5), PI, false)
	_enemy(w1_07, S_BEETLE, Vector3(0.0, 0.05, 3.0), 0.0, false)
	var w2_07 := a07.get_node("Wave2")
	_enemy(w2_07, S_BOAR, Vector3(-2.5, 0.05, 0.0), PI * 0.5, false)
	_enemy(w2_07, S_SPIDER, Vector3(2.5, 0.05, 1.5), -PI * 0.5, false)
	_enemy(w2_07, S_BEE, Vector3(0.0, 1.6, -2.5), 0.0, false)
	var a07_chest_pos := BUILDER.p_at(-97.3, 16.0)
	_vault_plinth(_arenas, "Arena07Vault", a07_chest_pos)
	var a07_chest := _chest(_arenas, "Chest_Arena07", a07_chest_pos, 20, false, "Rương Thung Lũng Bắc", true, [], "", "silver")
	_set_nodepath_array(a07, "reward_gates", [a07_chest])
	_seed(_arenas, "Seed_Arena07", BUILDER.p_at(-97.3, 17.8))

	# 8. Arena08_BoSongNam ((-24, 64), BoSongNam)
	var a08 := _arena(_arenas, "Arena08_BoSongNam", BUILDER.p_at(-24.0, 64.0), 9.5, "Bờ Sông Nam")
	var w1_08 := a08.get_node("Wave1")
	_enemy(w1_08, S_BEETLE, Vector3(-2.4, 0.05, -2.0), 0.0, false)
	_enemy(w1_08, S_BEETLE, Vector3(3.0, 0.05, -2.0), 0.0, false)
	_enemy(w1_08, S_SPIDER, Vector3(-2.4, 0.05, 2.0), PI, false)
	_enemy(w1_08, S_SPIDER, Vector3(2.5, 0.05, 2.0), PI, false)
	var w2_08 := a08.get_node("Wave2")
	_enemy(w2_08, S_BOAR, Vector3(-2.5, 0.05, 0.0), PI * 0.5, false)
	_enemy(w2_08, S_BOAR, Vector3(3.5, 0.05, 0.0), -PI * 0.5, false)
	_enemy(w2_08, S_WOLF, Vector3(0.0, 0.05, -3.0), 0.0, false)
	_enemy(w2_08, S_BEE, Vector3(-1.5, 1.6, 2.5), PI, false)
	var a08_chest_pos := BUILDER.p_at(-24.0, 71.2)
	_vault_plinth(_arenas, "Arena08Vault", a08_chest_pos)
	var a08_chest := _chest(_arenas, "Chest_Arena08", a08_chest_pos, 25, true, "Rương Bờ Sông Nam", true, [], "", "silver")
	_set_nodepath_array(a08, "reward_gates", [a08_chest])
	_amber(_arenas, "Amber_Arena08", BUILDER.p_at(-22.2, 71.2), 5)

	# 9. Arena09_HoOcDaoMeadow ((28, 21), HoOcDao NE)
	var a09 := _arena(_arenas, "Arena09_HoOcDaoMeadow", BUILDER.p_at(28.0, 21.0), 8.5, "Đồng Cỏ Hồ Ốc Đảo")
	var w1_09 := a09.get_node("Wave1")
	_enemy(w1_09, S_BEE, Vector3(-2.5, 1.6, 1.5), 0.0, false)
	_enemy(w1_09, S_BEE, Vector3(2.5, 1.6, 1.5), PI, false)
	_enemy(w1_09, S_RABBIT, Vector3(-2.0, 0.05, 3.5), 0.0, false)
	_enemy(w1_09, S_RABBIT, Vector3(2.0, 0.05, 3.5), PI, false)
	var w2_09 := a09.get_node("Wave2")
	_enemy(w2_09, S_SPIDER, Vector3(-3.0, 0.05, 1.0), 0.0, false)
	_enemy(w2_09, S_SPIDER, Vector3(3.0, 0.05, 1.0), 0.0, false)
	_enemy(w2_09, S_BEETLE, Vector3(-1.5, 0.05, 3.0), PI, false)
	_enemy(w2_09, S_BEETLE, Vector3(1.5, 0.05, 3.0), PI, false)
	var a09_chest_pos := BUILDER.p_at(28.0, 14.8)
	_vault_plinth(_arenas, "Arena09Vault", a09_chest_pos)
	var a09_chest := _chest(_arenas, "Chest_Arena09", a09_chest_pos, 25, false, "Rương Thảo Nguyên Ốc Đảo", true, [], "", "silver")
	_set_nodepath_array(a09, "reward_gates", [a09_chest])
	_seed(_arenas, "Seed_Arena09", BUILDER.p_at(29.8, 14.8))

	# 10. Arena10_DapNuiBac ((-46, -48), Tây Đập Núi Bắc)
	var a10 := _arena(_arenas, "Arena10_DapNuiBac", BUILDER.p_at(-46.0, -48.0), 8.5, "Sườn Núi Bắc")
	var w1_10 := a10.get_node("Wave1")
	_enemy(w1_10, S_BOAR, Vector3(-2.0, 0.05, -3.0), 0.0, false)
	_enemy(w1_10, S_BOAR, Vector3(2.5, 0.05, -3.0), 0.0, false)
	_enemy(w1_10, S_BEETLE, Vector3(-2.0, 0.05, 3.0), PI, false)
	_enemy(w1_10, S_BEETLE, Vector3(2.5, 0.05, 3.0), PI, false)
	var w2_10 := a10.get_node("Wave2")
	_enemy(w2_10, S_WOLF, Vector3(-2.5, 0.05, -1.5), PI * 0.5, false)
	_enemy(w2_10, S_WOLF, Vector3(2.5, 0.05, -1.5), -PI * 0.5, false)
	_enemy(w2_10, S_SPIDER, Vector3(0.0, 0.05, 3.0), 0.0, false)
	var a10_chest_pos := BUILDER.p_at(-53.1, -48.0)
	_vault_plinth(_arenas, "Arena10Vault", a10_chest_pos)
	var a10_chest := _chest(_arenas, "Chest_Arena10", a10_chest_pos, 30, true, "Rương Đập Núi Bắc", true, [], "", "silver")
	_set_nodepath_array(a10, "reward_gates", [a10_chest])
	_seed(_arenas, "Seed_Arena10", BUILDER.p_at(-53.1, -46.2))

	# 11. Arena11_HoThuongNguon ((-45, -70), Hồ Thượng Nguồn)
	var a11 := _arena(_arenas, "Arena11_HoThuongNguon", BUILDER.p_at(-45.0, -70.0), 8.5, "Hồ Thượng Nguồn")
	var w1_11 := a11.get_node("Wave1")
	_enemy(w1_11, S_SPIDER, Vector3(-3.0, 0.05, -1.5), 0.0, false)
	_enemy(w1_11, S_SPIDER, Vector3(3.0, 0.05, -1.5), 0.0, false)
	_enemy(w1_11, S_BEETLE, Vector3(-2.0, 0.05, 3.0), PI, false)
	_enemy(w1_11, S_BEETLE, Vector3(2.0, 0.05, 3.0), PI, false)
	var w2_11 := a11.get_node("Wave2")
	_enemy(w2_11, S_WOLF, Vector3(-3.0, 0.05, 0.5), PI * 0.5, false)
	_enemy(w2_11, S_WOLF, Vector3(3.0, 0.05, 0.5), -PI * 0.5, false)
	_enemy(w2_11, S_BOAR, Vector3(0.0, 0.05, 2.5), PI, false)
	var a11_chest_pos := BUILDER.p_at(-45.0, -75.6)
	_vault_plinth(_arenas, "Arena11Vault", a11_chest_pos)
	var a11_chest := _chest(_arenas, "Chest_Arena11", a11_chest_pos, 30, false, "Rương Hồ Thượng Nguồn", true, [], "", "silver")
	_set_nodepath_array(a11, "reward_gates", [a11_chest])
	_amber(_arenas, "Amber_Arena11_1", BUILDER.p_at(-46.8, -75.6), 5)
	_amber(_arenas, "Amber_Arena11_2", BUILDER.p_at(-43.2, -75.6), 5)

	# 12. Arena12_ThacNuocDen ((-4, -50), Thác Nước Đền Cổ)
	var a12 := _arena(_arenas, "Arena12_ThacNuocDen", BUILDER.p_at(-4.0, -50.0), 7.5, "Thác Nước Đền Cổ")
	var w1_12 := a12.get_node("Wave1")
	_enemy(w1_12, S_BEE, Vector3(-2.5, 1.6, 0.0), 0.0, false)
	_enemy(w1_12, S_BEE, Vector3(2.5, 1.6, 0.0), PI, false)
	_enemy(w1_12, S_SPIDER, Vector3(-2.0, 0.05, 2.5), PI, false)
	_enemy(w1_12, S_SPIDER, Vector3(2.0, 0.05, 2.5), PI, false)
	var w2_12 := a12.get_node("Wave2")
	_enemy(w2_12, S_BEETLE, Vector3(-2.5, 0.05, 1.0), 0.0, false)
	_enemy(w2_12, S_BEETLE, Vector3(2.5, 0.05, 1.0), 0.0, false)
	_enemy(w2_12, S_WOLF, Vector3(0.0, 0.05, 2.8), PI, false)
	var a12_chest_pos := BUILDER.p_at(-4.0, -56.2)
	_vault_plinth(_arenas, "Arena12Vault", a12_chest_pos)
	var a12_chest := _chest(_arenas, "Chest_Arena12", a12_chest_pos, 35, true, "Rương Thác Nước Đền", true, [], "", "gold")
	_set_nodepath_array(a12, "reward_gates", [a12_chest])
	_amber(_arenas, "Amber_Arena12_1", BUILDER.p_at(-5.8, -56.2), 5)
	_amber(_arenas, "Amber_Arena12_2", BUILDER.p_at(-2.2, -56.2), 5)

	# 13. Arena13_DinhVongCanh ((14, -90), Đỉnh Vọng Cảnh)
	var a13 := _arena(_arenas, "Arena13_DinhVongCanh", BUILDER.p_at(14.0, -90.0), 8.5, "Đỉnh Vọng Cảnh")
	var w1_13 := a13.get_node("Wave1")
	_enemy(w1_13, S_WOLF, Vector3(-3.0, 0.05, -1.5), 0.0, false)
	_enemy(w1_13, S_WOLF, Vector3(3.0, 0.05, -1.5), 0.0, false)
	_enemy(w1_13, S_SPIDER, Vector3(-2.5, 0.05, 2.5), PI, false)
	_enemy(w1_13, S_SPIDER, Vector3(2.5, 0.05, 2.5), PI, false)
	var w2_13 := a13.get_node("Wave2")
	_enemy(w2_13, S_BOAR, Vector3(-3.0, 0.05, 1.0), PI * 0.5, false)
	_enemy(w2_13, S_BOAR, Vector3(3.0, 0.05, 1.0), -PI * 0.5, false)
	_enemy(w2_13, S_BEETLE, Vector3(-2.0, 0.05, 3.0), PI, false)
	_enemy(w2_13, S_WOLF, Vector3(2.0, 0.05, 3.0), PI, false)
	var a13_chest_pos := BUILDER.p_at(14.0, -96.2)
	_vault_plinth(_arenas, "Arena13Vault", a13_chest_pos)
	var a13_chest := _chest(_arenas, "Chest_Arena13", a13_chest_pos, 45, true, "Di Vật Đỉnh Vọng Cảnh", true, [], "", "gold")
	_set_nodepath_array(a13, "reward_gates", [a13_chest])
	_seed(_arenas, "Seed_Arena13", BUILDER.p_at(15.8, -96.2))

	# 14. Arena14_QuangTruongCapTruot ((110, 44), Khu 17 Quảng Trường Cáp Trượt)
	_arena14 = _arena(_arenas, "Arena14_QuangTruongCapTruot", BUILDER.p_at(110.0, 44.0), 10.5, "Quảng Trường Cáp Trượt")
	var w1_14 := _arena14.get_node("Wave1")
	_enemy(w1_14, S_SPIDER, Vector3(-4.0, 0.05, -3.0), 0.0, false)
	_enemy(w1_14, S_SPIDER, Vector3(3.0, 0.05, -3.0), 0.0, false)
	_enemy(w1_14, S_BEETLE, Vector3(-3.0, 0.05, 3.0), PI, false)
	_enemy(w1_14, S_BEETLE, Vector3(3.0, 0.05, 3.0), PI, false)
	var w2_14 := _arena14.get_node("Wave2")
	_enemy(w2_14, S_BOAR, Vector3(-4.0, 0.05, 0.0), PI * 0.5, false)
	_enemy(w2_14, S_BOAR, Vector3(3.5, 0.05, 0.0), -PI * 0.5, false)
	_enemy(w2_14, S_WOLF, Vector3(-1.5, 0.05, -3.5), 0.0, false)
	_enemy(w2_14, S_BEE, Vector3(1.5, 1.6, 3.5), PI, false)
	var a14_chest_pos := BUILDER.p_at(118.3, 44.0)
	_vault_plinth(_arenas, "ZiplineSquareVault", a14_chest_pos)
	var a14_chest := _chest(_arenas, "ZiplineSquareChest", a14_chest_pos, 50, true, "Kho Báu Cáp Trượt", true, [], "", "gold")
	_set_nodepath_array(_arena14, "reward_gates", [a14_chest])
	_seed(_arenas, "ZiplineSeed", BUILDER.p_at(118.3, 45.8))


# =====================================================================
# C. Main-Path Desert Puzzles + 5 GDD Clusters + Ancient Zipline (Khu 17)
# =====================================================================

func _build_main_puzzles() -> void:
	# 1. Puzzle01_VillageWellSwitch ((-72.5, 34) tách rõ ràng khỏi Giếng Làng -79.5, 37.5 & Cổng Tháp -62.5, 36)
	var p01 := _group(_main_puzzles, "Puzzle01_VillageWellSwitch")
	p01.position = BUILDER.p_at(-72.5, 34.0)
	_push_boulder(p01, "PushBoulder01", Vector3(3.5, 0.0, 1.5))
	var switch01 := _pressure_switch(p01, "WellSwitch", Vector3.ZERO, true)
	var v01_pos := Vector3(-1.5, 0.0, -4.5)
	_vault_plinth(p01, "VillageSupply", v01_pos)
	_chest(p01, "Chest_VillageWell", v01_pos, 15, false, "Rương Giếng Làng", true, [switch01], "Đẩy tảng đá lên công tắc để giải phong ấn!", "silver")
	_seed(p01, "Seed_VillageWell", Vector3(0.3, 0.0, -4.5))

	# 5 Rương Gỗ (rương thường, mặc định KHÔNG khóa) rải ở các điểm khám phá & tiền đồn
	var w_bazaar := _chest(_main_puzzles, "Chest_VillageBazaar", BUILDER.p_at(-78.5, 29.0), 10, false, "Rương Gỗ Chợ Làng", false, [], "", "wood")
	w_bazaar.rotation.y = deg_to_rad(15.0)
	var w_cross := _chest(_main_puzzles, "Chest_Crossroads", BUILDER.p_at(-10.7, 34.1), 15, false, "Rương Gỗ Ngã Tư", false, [], "", "wood")
	w_cross.rotation.y = deg_to_rad(-32.0)
	var w_tent := _chest(_main_puzzles, "Chest_BanditCampTent", BUILDER.p_at(38.5, 62.5), 15, false, "Rương Gỗ Trại Cướp", false, [], "", "wood")
	w_tent.rotation.y = deg_to_rad(-45.0)
	var w_avenue := _chest(_main_puzzles, "Chest_AvenueGuard", BUILDER.p_at(68.0, -7.5), 15, false, "Rương Gỗ Đại Lộ", false, [], "", "wood")
	w_avenue.rotation.y = deg_to_rad(-90.0)
	_chest(_main_puzzles, "Chest_TempleApproach", BUILDER.p_at(5.0, -39.5), 15, false, "Rương Gỗ Thềm Đền", false, [], "", "wood")

	# 2. Puzzle02_WatchtowerLightBeam ((-22.5, 2.5) trên ThapCanhCo, y = 9.0m)
	# Mirror (-28.5, -2.5) & Obelisk (-16.0, -2.5) thẳng hàng Đông-Tây phía Bắc Tháp Canh trên nền phẳng h=4!
	var p02 := _group(_main_puzzles, "Puzzle02_WatchtowerLightBeam")
	p02.position = Vector3(-22.5, 9.0, 2.5)
	_day_night_zone(p02, "WatchtowerZone", Vector3.ZERO, Vector3(26.0, 16.0, 26.0), "Tháp Canh Cổ", false)

	var totem02: Node3D = SUN_MOON_TOTEM_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	totem02.name = "WatchtowerTotem"
	totem02.position = Vector3(-6.0, 0.0, 0.0)
	_add(p02, totem02)

	var mirror02: Node3D = SOLAR_MIRROR_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	mirror02.name = "WatchtowerSolarMirror"
	mirror02.position = Vector3(-6.0, 0.0, -5.0)
	mirror02.set("is_emitter", true)
	mirror02.set("beam_angle_deg", 0.0)
	_add(p02, mirror02)

	var obelisk02: Node3D = LIGHT_OBELISK_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	obelisk02.name = "WatchtowerObelisk"
	obelisk02.position = Vector3(6.5, 0.0, -5.0)
	obelisk02.set("require_night", false)
	obelisk02.set("latch_when_lit", true)
	_add(p02, obelisk02)

	var v02_pos := Vector3(7.0, 0.0, 1.5)
	_vault_plinth(p02, "WatchtowerCache", v02_pos)
	_chest(p02, "Chest_Watchtower", v02_pos, 20, false, "Rương Tháp Canh", true, [obelisk02], "Chiếu tia sáng vào Bia Ánh Sáng để mở phong ấn!", "silver")
	_seed(p02, "Seed_Watchtower", Vector3(7.0, 0.0, 3.3))

	# 3. Puzzle03_TempleTorchHieroglyph ((14, -68) trên DenCoSaThach, y = 13.0m)
	var p03 := _group(_main_puzzles, "Puzzle03_TempleTorchHieroglyph")
	p03.position = Vector3(14.0, 13.0, -68.0)
	_day_night_zone(p03, "TempleZone", Vector3.ZERO, Vector3(36.0, 16.0, 32.0), "Đền Cổ Sa Thạch", false)

	var totem03: Node3D = SUN_MOON_TOTEM_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	totem03.name = "TempleTotem"
	totem03.position = Vector3(10.5, 0.0, 5.0)
	_add(p03, totem03)

	var dial03: Node3D = HIEROGLYPH_DIAL_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	dial03.name = "TempleHieroglyphDial"
	dial03.position = Vector3(-9.5, 0.0, 0.5)
	dial03.set("current_face", 1)
	dial03.set("target_face", 0)
	_add(p03, dial03)

	var torch1: Node3D = PYRAMID_TORCH_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	torch1.name = "TempleTorchLeft"
	torch1.position = Vector3(-8.0, 0.0, 5.0)
	_add(p03, torch1)

	var torch2: Node3D = PYRAMID_TORCH_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	torch2.name = "TempleTorchRight"
	torch2.position = Vector3(8.0, 0.0, 5.0)
	_add(p03, torch2)

	var mirror03: Node3D = SOLAR_MIRROR_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	mirror03.name = "TempleSolarMirror"
	mirror03.position = Vector3(10.5, 0.0, 1.5)
	mirror03.set("is_emitter", true)
	mirror03.set("beam_angle_deg", 180.0)
	_add(p03, mirror03)

	var obelisk03: Node3D = LIGHT_OBELISK_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	obelisk03.name = "TempleObelisk"
	obelisk03.position = Vector3(10.5, 0.0, -4.0)
	obelisk03.set("require_night", true)
	obelisk03.set("any_time", false)
	obelisk03.set("latch_when_lit", true)
	_add(p03, obelisk03)

	var v03_pos := Vector3(10.5, 0.0, -8.5)
	_vault_plinth(p03, "TempleSanctum", v03_pos)
	_chest(p03, "Chest_TempleSanctum", v03_pos, 40, true, "Di Vật Đền Cổ", true, [dial03, obelisk03], "Giải đĩa ký tự & chiếu sáng Bia Ánh Sáng (ban đêm) để mở phong ấn!", "gold")
	_seed(p03, "Seed_TempleSanctum", Vector3(12.3, 0.0, -8.5))

	# -----------------------------------------------------------------
	# GDD Cluster 1: Ao Làng Pier/Lotus & Hồ Ốc Đảo Tidal/Crumble/Totem
	# -----------------------------------------------------------------
	var c1 := _group(_main_puzzles, "Cluster1_AoLangHoOcDao")

	var aolang := _group(c1, "AoLangPuzzle")
	_day_night_zone(aolang, "AoLangZone", Vector3(-94.5, 3.5, 38.5), Vector3(24.0, 14.0, 20.0), "Ao Làng", false)
	var ao_totem: Node3D = SUN_MOON_TOTEM_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	ao_totem.name = "AoLangSunMoonTotem"
	ao_totem.position = Vector3(-85.5, 3.0, 36.2)
	_add(aolang, ao_totem)

	var pier: Node3D = BROKEN_PIER_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	pier.name = "AoLangPier"
	pier.position = Vector3(-87.0, 2.08, 40.5)
	pier.rotation.y = PI * 0.5
	pier.scale = Vector3(1.0, 1.0, 0.56)
	_add(aolang, pier)

	_make_lotus(aolang, "AoLangLotus_1", Vector3(-89.8, 2.90, 37.2), 2)
	_make_lotus(aolang, "AoLangLotus_2", Vector3(-91.8, 2.90, 35.0), 1)
	_make_lotus(aolang, "AoLangLotus_3", Vector3(-94.2, 2.90, 35.6), 1)
	_make_lotus(aolang, "AoLangLotus_Night", Vector3(-90.2, 2.90, 40.2), 1)
	_chest(aolang, "AoLangIslandChest", Vector3(-94.5, 3.0, 38.5), 25, true, "Rương Đảo Ao Làng", false, [], "", "silver")
	_seed(aolang, "AoLangIslandSeed", Vector3(-95.8, 3.0, 38.5))

	var hoocdao := _group(c1, "HoOcDaoPuzzle")
	_day_night_zone(hoocdao, "HoOcDaoZone", Vector3(18.0, 3.5, 42.0), Vector3(36.0, 16.0, 28.0), "Hồ Ốc Đảo", false)
	var oasis_totem: Node3D = SUN_MOON_TOTEM_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	oasis_totem.name = "OasisSunMoonTotem"
	oasis_totem.position = Vector3(3.2, 3.0, 39.2)
	_add(hoocdao, oasis_totem)

	# West shore -> OasisCenterIsland: W1 neo bờ (ALWAYS_ACTIVE = 0), W2..W4 chìm ban ngày và trồi lên ban đêm (NIGHT_RISE = 1)
	var west_xs := [5.1, 7.3, 9.5, 11.7]
	for idx in range(west_xs.size()):
		if idx == 0:
			_make_step_stone(hoocdao, "OasisStone_W%d" % (idx + 1), Vector3(west_xs[idx], 2.68, 42.0), 0)
		else:
			var w_stone := _make_step_stone(hoocdao, "OasisStone_W%d" % (idx + 1), Vector3(west_xs[idx], 1.28, 42.0), 1)
			w_stone.set("rise_height", 1.6)

	# North shore <-> OasisCenterIsland: NIGHT_RISE (mode = 1)
	var north_zs := [31.6, 33.9, 36.2]
	for idx in range(north_zs.size()):
		_make_step_stone(hoocdao, "OasisStone_N%d" % (idx + 1), Vector3(18.0, 2.68, north_zs[idx]), 1)

	# East shore <-> OasisCenterIsland: CrumbleBridge planks
	var east_xs := [25.0, 27.3, 29.6, 31.9]
	for idx in range(east_xs.size()):
		var cb := DESERT_CRUMBLE_BRIDGE_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as StaticBody3D
		cb.name = "OasisCrumble_E%d" % (idx + 1)
		cb.position = Vector3(east_xs[idx], 2.98, 42.0)
		_add(hoocdao, cb)

	_chest(hoocdao, "OasisIslandChest", Vector3(18.0, 3.0, 42.0), 35, true, "Kho Báu Đảo Ốc Đảo", false, [], "", "gold")
	_seed(hoocdao, "OasisIslandSeed", Vector3(19.6, 3.0, 42.0))

	# -----------------------------------------------------------------
	# GDD Cluster 2: Cồn Cát (Quicksand, Sokoban + Reflector + Gun)
	# -----------------------------------------------------------------
	var c2 := _group(_main_puzzles, "Cluster2_ConCat")
	_make_quicksand(c2, "ConCatQuicksand_1", BUILDER.p_at(-38.0, 34.0, -0.02))
	_make_quicksand(c2, "ConCatQuicksand_2", BUILDER.p_at(-29.0, 30.0, -0.02))

	var ct := _group(c2, "ConCatTerracePuzzle")
	var ct_y := BUILDER.terrain_height_at(-42.0, 25.0)
	var sock1: Area3D = S_SOCKET_PLATE.new()
	sock1.name = "ConCatSocket_1Cell"
	sock1.position = Vector3(-46.5, ct_y, 26.0)
	sock1.set("required_height_cells", 1)
	sock1.set("max_horizontal_dist", 0.65)
	_add(ct, sock1)
	sock1.call("_ensure_collision_shape")
	sock1.call("_build_visuals")

	var sock2: Area3D = S_SOCKET_PLATE.new()
	sock2.name = "ConCatSocket_2Cell"
	sock2.position = Vector3(-46.5, ct_y, 28.5)
	sock2.set("required_height_cells", 2)
	sock2.set("max_horizontal_dist", 0.65)
	_add(ct, sock2)
	sock2.call("_ensure_collision_shape")
	sock2.call("_build_visuals")

	_set_nodepath_array(sock1, "sibling_sockets", [sock2])
	_set_nodepath_array(sock2, "sibling_sockets", [sock1])

	var sand1 := _blowable_sand_pile(ct, "ConCatSandPile_1", Vector3(-44.3, ct_y, 26.0), 0.0, true)
	var sand2 := _blowable_sand_pile(ct, "ConCatSandPile_2", Vector3(-44.3, ct_y, 28.5), 0.0, true)

	var blk1: AnimatableBody3D = S_STEP_BLOCK.new()
	blk1.name = "ConCatBlock_1Cell"
	blk1.position = Vector3(-42.0, ct_y, 26.0)
	blk1.set("height_cells", 1)
	blk1.set("step_size", 2.0)
	blk1.set("spawn_global_position", blk1.position)
	_add(ct, blk1)
	blk1.call("_rebuild_collision_and_visuals")

	var blk2: AnimatableBody3D = S_STEP_BLOCK.new()
	blk2.name = "ConCatBlock_2Cell"
	blk2.position = Vector3(-42.0, ct_y, 28.5)
	blk2.set("height_cells", 2)
	blk2.set("step_size", 2.0)
	blk2.set("spawn_global_position", blk2.position)
	_add(ct, blk2)
	blk2.call("_rebuild_collision_and_visuals")

	var refl: AnimatableBody3D = S_REFLECTOR_BLOCK.new()
	refl.name = "ConCatReflector_SW"
	refl.position = Vector3(-37.5, ct_y, 23.5)
	refl.set("mirror_variant", "SW")
	refl.set("step_size", 2.0)
	refl.set("spawn_global_position", refl.position)
	_add(ct, refl)
	refl.call("_rebuild_collision_and_visuals")

	var gun_popup: Node3D = S_PLATE_TARGET.new()
	gun_popup.name = "ConCatGunPopup"
	gun_popup.position = Vector3(-37.5, ct_y, 27.5)
	gun_popup.set("hidden_y", -2.4)
	gun_popup.set("popped_y", 0.0)
	gun_popup.set("stay_active", true)
	_add(ct, gun_popup)

	var p_area := Area3D.new()
	p_area.name = "PlateArea"
	p_area.collision_layer = 0
	p_area.collision_mask = 1 | 2
	_add(gun_popup, p_area)
	var p_cs := CollisionShape3D.new()
	p_cs.name = "CollisionShape3D"
	var p_cyl := CylinderShape3D.new()
	p_cyl.radius = 1.2
	p_cyl.height = 0.3
	p_cs.shape = p_cyl
	p_cs.position.y = 0.15
	_add(p_area, p_cs)

	var t_pillar := StaticBody3D.new()
	t_pillar.name = "TargetPillar"
	t_pillar.position = Vector3(-4.5, 0.0, -4.0)
	_add(gun_popup, t_pillar)
	var tp_cs := CollisionShape3D.new()
	tp_cs.name = "CollisionShape3D"
	var tp_cyl := CylinderShape3D.new()
	tp_cyl.radius = 0.5
	tp_cyl.height = 3.0
	tp_cs.shape = tp_cyl
	tp_cs.position.y = 1.5
	_add(t_pillar, tp_cs)

	var t_body := AnimatableBody3D.new()
	t_body.name = "TargetBody"
	t_body.collision_layer = 1
	t_body.position.y = -2.4
	_add(t_pillar, t_body)
	var tb_cs := CollisionShape3D.new()
	tb_cs.name = "CollisionShape3D"
	var tb_sph := SphereShape3D.new()
	tb_sph.radius = 0.65
	tb_cs.shape = tb_sph
	tb_cs.position.y = 1.25
	_add(t_body, tb_cs)
	gun_popup.call("ensure_desert_visuals")

	_make_shot_blocker(ct, "ConCatShotBlocker_1", Vector3(-39.6, ct_y, 25.6), Vector3(1.1, 2.4, 1.1))
	_make_shot_blocker(ct, "ConCatShotBlocker_2", Vector3(-40.7, ct_y, 24.9), Vector3(1.1, 2.4, 1.1))

	var reset_ped: StaticBody3D = S_RESET_PEDESTAL.new()
	reset_ped.name = "ConCatResetPedestal"
	reset_ped.position = Vector3(-46.5, ct_y, 31.0)
	_add(ct, reset_ped)
	_set_nodepath_array(reset_ped, "target_nodes", [blk1, blk2, sand1, sand2, refl])
	reset_ped.call("_ensure_collision_shape")
	reset_ped.call("_build_visuals")

	var concat_chest_pos := Vector3(-47.5, ct_y, 22.0)
	_vault_plinth(ct, "ConCatPuzzle", concat_chest_pos)
	_chest(ct, "ConCatPuzzleChest", concat_chest_pos, 40, true, "Rương Sân Cồn Cát", true, [sock1, sock2, gun_popup], "Hoàn thành giải đố Cồn Cát để mở khóa rương!", "gold")
	_seed(ct, "ConCatSeed", Vector3(-45.7, ct_y, 22.0))

	# -----------------------------------------------------------------
	# GDD Cluster 3: Sông Nam WaterWheel -> Bridge_SongNam nổi lên + SealedChest bờ Nam
	# -----------------------------------------------------------------
	var c3 := _group(_main_puzzles, "Cluster3_SongNam")
	var ww := _make_water_wheel(c3, "SongNamWaterWheel", Vector3(-30.0, 2.35, 49.0), 0.0, 8.0, 10.0)
	var bridge_sn := _root.get_node_or_null("Bridges/Bridge_SongNam")
	if bridge_sn != null:
		bridge_sn.set_script(S_SOURCE_BRIDGE)
		bridge_sn.set("stay_raised", false)
		bridge_sn.set("submerged_offset", -1.35)
		bridge_sn.set("raise_message", "Bánh xe nước quay — Cầu Sông Nam đã nổi lên!")
		_set_nodepath_array(bridge_sn, "unlock_sources", [ww])
	var sn_chest_pos := BUILDER.p_at(-29.5, 56.0)
	_vault_plinth(c3, "SongNamVault", sn_chest_pos)
	_chest(c3, "Chest_SongNamWheel", sn_chest_pos, 25, true, "Rương Bờ Sông Nam", true, [ww], "Đập Bánh Xe Nước để mở cầu và giải phong ấn!", "silver")

	# -----------------------------------------------------------------
	# GDD Cluster 4: Đập Núi Bắc (Bridge_SongBac_Upper) & Thác Nước Đền (2 WindChimes)
	# -----------------------------------------------------------------
	var c4 := _group(_main_puzzles, "Cluster4_NorthDamAndFalls")
	var dam := _group(c4, "SuonNuiBac_Dam")
	var dam_sw_w := _pressure_switch(dam, "NorthDamSwitchW", Vector3(-36.5, 7.0, -49.5), true)
	var dam_sw_e := _pressure_switch(dam, "NorthDamSwitchE", Vector3(-34.2, 7.0, -49.5), true)
	_push_boulder(dam, "NorthDamBoulderW", Vector3(-36.5, 7.0, -45.8))
	_push_boulder(dam, "NorthDamBoulderE", Vector3(-34.2, 7.0, -45.8))
	var bridge_sb := _root.get_node_or_null("Bridges/Bridge_SongBac_Upper")
	if bridge_sb != null:
		bridge_sb.set_script(S_SOURCE_BRIDGE)
		bridge_sb.set("stay_raised", true)
		bridge_sb.set("submerged_offset", -1.35)
		bridge_sb.set("raise_message", "Đập Núi Bắc đã mở — Cầu Sông Bắc đã nổi lên!")
		_set_nodepath_array(bridge_sb, "unlock_sources", [dam_sw_w, dam_sw_e])
	var dam_chest_pos := Vector3(-35.2, 7.0, -54.0)
	_vault_plinth(dam, "NorthDamVault", dam_chest_pos)
	_chest(dam, "Chest_NorthDam", dam_chest_pos, 30, true, "Kho Báu Đập Núi Bắc", true, [dam_sw_w, dam_sw_e], "Đẩy cả 2 tảng đá vào công tắc Đập để mở phong ấn!", "silver")

	var falls := _group(c4, "ThacNuocDenPuzzle")
	var chime_w: Node3D = WIND_CHIME_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	chime_w.name = "FallsChimeW"
	chime_w.position = Vector3(-9.0, 11.0, -55.0)
	chime_w.set("chime_id", 1)
	chime_w.set("stay_on", true)
	_add(falls, chime_w)

	var chime_e: Node3D = WIND_CHIME_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	chime_e.name = "FallsChimeE"
	chime_e.position = Vector3(1.0, 11.0, -55.0)
	chime_e.set("chime_id", 2)
	chime_e.set("stay_on", true)
	_add(falls, chime_e)

	var falls_chest_pos := Vector3(-9.2, 11.0, -45.5)
	_vault_plinth(falls, "FallsVault", falls_chest_pos)
	_chest(falls, "Chest_FallsPuzzle", falls_chest_pos, 30, true, "Rương Thác Nước Đền", true, [chime_w, chime_e], "Kích hoạt đủ 2 Chuông Gió để mở khóa kho báu!", "silver")
	var falls_geyser := _make_geyser(falls, "FallsShortcutGeyser", Vector3(-1.5, 11.0, -58.5), 5.5, 13.5, false)
	falls_geyser.set("require_all", true)
	falls_geyser.set("hint_locked", "Kích hoạt đủ 2 Chuông Gió để khơi thông cột gió lên Đền Cổ!")
	_set_nodepath_array(falls_geyser, "unlock_sources", [chime_w, chime_e])

	# -----------------------------------------------------------------
	# GDD Cluster 5: Cao Nguyên Tàn Tích (3 HieroglyphDials) & Khu 17 Ancient Zipline
	# -----------------------------------------------------------------
	var c5 := _group(_main_puzzles, "Cluster5_RuinsAndZipline")
	var dial_pts := [
		["RuinsDial_1", Vector3(37.5, 7.0, -13.0), 1],
		["RuinsDial_2", Vector3(31.0, 7.0, 6.0), 2],
		["RuinsDial_3", Vector3(48.0, 7.0, 3.0), 3],
	]
	var dials: Array = []
	for dinfo in dial_pts:
		var d: Node3D = HIEROGLYPH_DIAL_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
		d.name = dinfo[0]
		d.position = dinfo[1]
		d.set("current_face", dinfo[2])
		d.set("target_face", 0)
		_add(c5, d)
		dials.append(d)

	var ruins_chest_pos := Vector3(51.5, 7.0, -12.0)
	_vault_plinth(c5, "RuinsSanctum", ruins_chest_pos)
	_chest(c5, "RuinsSanctumChest", ruins_chest_pos, 45, true, "Di Vật Cao Nguyên", true, dials, "Xoay đúng 3 Đĩa Ký Tự Tàn Tích để giải phong ấn!", "gold")
	_seed(c5, "RuinsSanctumSeed", Vector3(53.3, 7.0, -12.0))

	# Ancient Zipline từ Đỉnh Kim Tự Tháp SE (113, 15, 2.2) -> Quảng Trường Cáp Trượt (110, 5, 44)
	var zip_launch := Vector3(113.0, 15.0, 2.2)
	var zip_land := BUILDER.p_at(110.0, 44.0)
	var zip_offset := zip_land - zip_launch
	var zipline: Node3D = ANCIENT_ZIPLINE_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	zipline.name = "AncientZipline"
	zipline.position = zip_launch
	zipline.set("end_offset", zip_offset)
	zipline.set("cable_height", 3.8)
	zipline.set("slide_speed", 22.0)
	zipline.set("require_source", NodePath(""))
	var end_pole := zipline.get_node_or_null("EndPole") as Node3D
	if end_pole != null:
		end_pole.position = zip_offset
	_add(c5, zipline)


# =====================================================================
# D. NW Locked Zone & 4 Weapon-Gated Secret Areas
# =====================================================================

func _build_secret_areas() -> void:
	# Mỗi khu vực ẩn chỉ dùng ĐÚNG 1 loại khóa bởi 1 vũ khí duy nhất:
	#   Loại 1: Đống đá BlastRockPile phá bằng Búa
	#   Loại 2: Cổng khóa RootGate + Bia cơ quan bắn bằng Súng

	# 1. NW Locked Zone (Loại 2: Cổng khóa mở bằng Súng bắn bia cơ quan)
	var nw := _group(_secret_areas, "NWLockedZone")

	var lock_gun := _weapon_switch(nw, "LockGate_Gun", BUILDER.p_at(-73.5, -37.5), 2, &"Gun", 0.0)
	lock_gun.rotation.y = PI * 0.25

	var lock_final_pos := BUILDER.p_at(-79.6, -43.6)
	var nw_gate: Node3D = PURPLE_GATE_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	nw_gate.name = "NWGateFrame"
	nw_gate.position = lock_final_pos
	nw_gate.rotation.y = PI * 0.25
	_add(nw, nw_gate)
	_root_gate(nw, "LockGate_Final", lock_final_pos, PI * 0.25, 5.4, 4.4, [lock_gun], true, true)
	_enclose_mouth(nw, "LockFinalSeal", lock_final_pos, PI * 0.25, 5.4, 9.0, 4.0, 2.0, false)

	# Bên trong khu vực khóa (-90, -56)
	var nw_sanctuary := _group(nw, "Sanctuary")
	nw_sanctuary.position = BUILDER.p_at(-90.0, -56.0)
	_enemy(nw_sanctuary, S_WOLF, Vector3(-2.0, 0.05, 0.0), PI * 0.5, true)
	_enemy(nw_sanctuary, S_WOLF, Vector3(2.0, 0.05, 0.0), -PI * 0.5, true)
	_chest(nw_sanctuary, "Chest_NWLockedZone", Vector3(0.0, 0.0, -2.0), 40, true, "Kho Báu Vùng Khóa", false, [], "", "gold")
	_seed(nw_sanctuary, "Seed_NWLockedZone", Vector3(0.0, 0.0, 2.0))

	# 2. Secret01_HammerCliffGrotto (Loại 1: Đá chặn BlastRockPile — Búa)
	var s01 := _group(_secret_areas, "Secret01_HammerCliffGrotto")
	var s01_mouth_pos := BUILDER.p_at(-52.5, 70.0)
	_blast_rock_pile(s01, "HammerSeal_S01", s01_mouth_pos, Vector3(5.2, 3.6, 2.2), PI * 0.5, 101)
	_enclose_mouth(s01, "Secret01Mouth", s01_mouth_pos, PI * 0.5, 4.8, 8.5, 5.0, 2.0, false)
	var s01_chest := _chest(s01, "Chest_S01", BUILDER.p_at(-62.5, 69.3), 30, true, "Bí Mật Hang Búa", false, [], "", "silver")
	s01_chest.rotation.y = PI * 0.5
	_seed(s01, "Seed_S01", BUILDER.p_at(-62.5, 70.7))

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
	var s02_chest := _chest(s02, "Chest_S02", BUILDER.p_at(-5.75, 21.8), 30, false, "Kho Báu Ốc Đảo Kín", false, [], "", "silver")
	s02_chest.rotation.y = 0.0
	_seed(s02, "Seed_S02", BUILDER.p_at(-4.35, 21.8))

	# 4. Secret03_GunLakeTargetIsland (Loại 2: Cổng khóa mở bằng Súng bắn bia cơ quan)
	var s03 := _group(_secret_areas, "Secret03_GunLakeTargetIsland")
	var s03_target := _weapon_switch(s03, "GunTarget_S03", BUILDER.p_at(-26.0, -71.5), 2, &"Gun", 0.0)
	var s03_gate_pos := BUILDER.p_at(-26.0, -73.5)
	_root_gate(s03, "Gate_S03", s03_gate_pos, 0.0, 4.8, 4.4, [s03_target], true, true)
	_enclose_mouth(s03, "Secret03Mouth", s03_gate_pos, 0.0, 4.8, 8.5, 5.0, 2.0, false)
	_chest(s03, "Chest_S03", BUILDER.p_at(-26.2, -77.5), 35, false, "Kho Báu Hồ Núi", false, [], "", "silver")
	_seed(s03, "Seed_S03", BUILDER.p_at(-24.6, -77.5))

	# 5. Secret04_HammerAndFanRuinsCrypt (Loại 1: Đá chặn BlastRockPile — Búa; bên trong dùng bệ nâng tự chạy)
	var s04 := _group(_secret_areas, "Secret04_HammerAndFanRuinsCrypt")
	var s04_mouth_pos := BUILDER.p_at(40.0, -24.2)
	_blast_rock_pile(s04, "CrackedCryptSeal", s04_mouth_pos, Vector3(5.2, 3.6, 2.2), 0.0, 104)
	_enclose_mouth(s04, "Secret04Mouth", s04_mouth_pos, 0.0, 5.0, 8.5, 5.0, 2.0, false)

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

	_chest(s04, "Chest_S04", BUILDER.p_at(40.0, -34.0, 5.0), 50, true, "Kho Báu Lưỡng Khí", false, [], "", "gold")
	_seed(s04, "Seed_S04", BUILDER.p_at(41.5, -34.0, 5.0))


# =====================================================================
# E. Checkpoints, HintStones, KillZone, Player & HUD
# =====================================================================

func _build_checkpoints() -> void:
	var g := _group(_gp, "Checkpoints")
	var pts := [
		["Checkpoint_VillageGate", -70.0, 39.8],
		["Checkpoint_Crossroads", -28.2, 20.0],
		["Checkpoint_Oasis", 36.0, 48.0],
		["Checkpoint_RuinsPlateau", 38.0, 4.0],
		["Checkpoint_PyramidApproach", 62.0, -4.0],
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
		"Hồ Ốc Đảo: Dùng Trụ Nhật Nguyệt đổi Ngày/Đêm để đá ngọc lam nổi lên. Cầu gỗ mục sẽ sập nhanh khi dẫm lên!")
	_hint_stone(g, "Hint_ConCat", BUILDER.p_at(-39.5, 30.8),
		"Cồn Cát: Thổi bay đụn cát để đẩy khối đá đúng kích thước vào ổ, sau đó đứng lên bệ dẫm và bắn dội qua gương tinh thể!")
	_hint_stone(g, "Hint_Watchtower", BUILDER.p_at(-19.0, 7.5),
		"Tháp Canh Cổ: Đứng trên Trụ Nhật Nguyệt đổi Ngày/Đêm. Xoay Gương để dẫn tia sáng kích hoạt Thạch Trụ!")
	_hint_stone(g, "Hint_Avenue", BUILDER.p_at(66.0, 0.5),
		"Đại Cổng Kim Tự Tháp bị niêm phong. Cần giải cả 2 hố câu đố ray Quiz 1 (Bắc) và Quiz 2 (Nam) để mở cổng!")
	_hint_stone(g, "Hint_Crossroads", BUILDER.p_at(-26.8, 21.2),
		"Những hang đá nứt cần Búa, đụn cát cần Quạt, và công tắc mắt xa cần Súng. Hãy quay lại khi đã có đủ vũ khí!")
	_hint_stone(g, "Hint_Summit", Vector3(109.4, 15.05, 0.4),
		"Hộ Vệ Cổ Đại canh giữ cổng dịch chuyển đỉnh Kim Tự Tháp. Hạ gục toàn bộ hộ vệ để hoàn thành màn chơi! Có cáp trượt Khu 17 ở rìa Đông Nam!")
	_hint_stone(g, "Hint_Zipline", BUILDER.p_at(102.5, 44.0),
		"Quảng Trường Cáp Trượt: Thanh tẩy quái vật nơi đây để mở cổng trở về bờ Đông Ốc Đảo!")


func _build_kill_zone() -> void:
	var kz: Area3D = S_KILL.new()
	kz.name = "KillZone"
	kz.position = Vector3(0.0, L.VOID_Y - 2.0, 0.0) # y = -6.0m
	_add(_gp, kz)

	var cs := CollisionShape3D.new()
	cs.name = "CollisionShape3D"
	var box := BoxShape3D.new()
	box.size = Vector3(360.0, 4.0, 300.0)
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
# Helpers Khởi Tạo & Quản Lý Cây Node
# =====================================================================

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
	var eff_flank_len := 5.6 if is_nw_lock else (1.5 if prefix == "NorthDamEastGate" else 2.2)
	var rock_h := 3.8 if is_nw_lock else 1.9
	var col_y := 1.4 if is_nw_lock else 0.95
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
		if is_nw_lock:
			if ty_flank < pos.y + 1.5:
				_add_boulder_visual(wall, "Boulder_0", Vector3(sgn * 0.85, -0.25, 0.0), Vector3(1.0, 1.35, 1.0), 0.0 if sgn < 0.0 else PI)
		else:
			if ty_flank < pos.y + 2.2:
				var bx_scale := 0.62 if prefix == "NorthDamEastGate" else 0.72
				var bx_push := 0.85 if (prefix in ["TempleFallsSealGate", "ZiplineExitSealGate", "GrandGate"]) else (0.55 if prefix == "NorthDamEastGate" else 0.35)
				_add_boulder_visual(wall, "Boulder", Vector3(sgn * bx_push, 0.0, 0.0), Vector3(bx_scale, 0.88, 1.05), 0.0 if sgn < 0.0 else PI)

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


func _make_lotus(parent: Node, lotus_name: String, pos: Vector3, active_time: int = 0) -> Node3D:
	var lotus_scene := load(LOTUS_SCENE_PATH) as PackedScene
	var pad: Node3D = lotus_scene.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	pad.name = lotus_name
	pad.set_script(load(S_LOTUS_PATH))
	pad.position = pos
	pad.set("active_time", active_time)
	pad.set("bounce_force", 11.5)
	_add(parent, pad)
	return pad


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
	var br: StaticBody3D = S_BLAST_ROCK.new()
	br.name = pile_name
	br.position = pos
	br.rotation.y = yaw
	br.set("pile_size", size)
	br.set("random_seed", rock_seed)
	br.set("extra_block_height", 2.5)
	br.set("rock_count", 22)
	br.call("_rebuild")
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


func _seed(parent: Node, seed_name: String, pos: Vector3) -> Area3D:
	var s: Area3D = S_SEED.make(seed_name, pos)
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
	if e.get_node_or_null("Visual") == null and "model_path" in e and not String(e.model_path).is_empty() and ResourceLoader.exists(e.model_path):
		var model_scene := load(e.model_path) as PackedScene
		if model_scene:
			var vis := model_scene.instantiate() as Node3D
			vis.name = "Visual"
			var m_scale: float = e.get("model_scale") if "model_scale" in e else 1.0
			var m_offset: Vector3 = e.get("model_offset") if "model_offset" in e else Vector3.ZERO
			vis.scale = Vector3.ONE * m_scale
			vis.position = m_offset
			e.add_child(vis)
	_add(parent, e)
	return e
