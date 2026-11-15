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
const LOTUS_SCENE_PATH := "res://entities/objects/day_night_objects/lotus.tscn"
const BROKEN_PIER_SCENE := preload("res://entities/objects/desert/broken_wooden_pier.tscn")
const STEPPING_STONE_CYAN_PATH := "res://entities/objects/desert/stepping_stone_cyan.tscn"
const QUICKSAND_PIT_SCENE := preload("res://entities/objects/desert/quicksand_pit.tscn")
const SAND_GEYSER_SCENE := preload("res://entities/objects/desert/sand_geyser.tscn")
const WIND_CHIME_SCENE := preload("res://entities/objects/desert/wind_chime_totem.tscn")
const ANCIENT_ZIPLINE_SCENE := preload("res://entities/objects/desert/ancient_zipline.tscn")

const S_ROOT_GATE := preload("res://components/puzzle/root_gate.gd")
const S_ARENA := preload("res://components/arena_encounter.gd")
const S_DAY_NIGHT_ZONE := preload("res://components/day_night_zone.gd")
const S_PRESSURE_SWITCH := preload("res://components/puzzle/pressure_switch.gd")
const S_PUSH_BOULDER := preload("res://components/hazards/push_boulder.gd")
const SOLAR_MIRROR_SCENE := preload("res://entities/objects/desert/solar_mirror.tscn")
const LIGHT_OBELISK_SCENE := preload("res://entities/objects/desert/light_obelisk.tscn")
const HIEROGLYPH_DIAL_SCENE := preload("res://entities/objects/desert/hieroglyph_dial.tscn")
const S_WEAPON_OBSTACLE := preload("res://components/puzzle/weapon_obstacle.gd")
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
	_enclose_mouth(gate_group, "GrandGate", Vector3.ZERO, PI * 0.5, 4.2, 7.0, 7.5, 1.8, false)

	# 2 Ngọn đuốc Brazier đặt hai bên đại lộ
	var brazier1 := _brazier(_quizzes, "Quiz1SolvedBrazier", BUILDER.p_at(90.0, -10.0))
	var brazier2 := _brazier(_quizzes, "Quiz2SolvedBrazier", BUILDER.p_at(90.0, 2.0))

	# Controller điều khiển mở cổng
	var ctrl: Node3D = S_GATE_CONTROLLER.new()
	ctrl.name = "PyramidGateController"
	_add(_quizzes, ctrl)
	ctrl.set("quiz1_path", ctrl.get_path_to(quiz1))
	ctrl.set("quiz2_path", ctrl.get_path_to(quiz2))
	ctrl.set("gate_path", ctrl.get_path_to(barrier))
	ctrl.set("brazier1_path", ctrl.get_path_to(brazier1))
	ctrl.set("brazier2_path", ctrl.get_path_to(brazier2))


# =====================================================================
# B. 14 Đấu Trường Chiến Đấu (Arena01..Arena14)
# =====================================================================

func _build_arenas() -> void:
	# 1. Arena01_SouthValleyPatrol (Valley approach (-48, 42)): Onboarding skirmish
	var a01 := _group(_arenas, "Arena01_SouthValleyPatrol")
	a01.position = BUILDER.p_at(-48.0, 42.0)
	_enemy(a01, S_RABBIT, Vector3(-2.0, 0.05, -2.0), 0.0, true)
	_enemy(a01, S_RABBIT, Vector3(2.0, 0.05, -1.0), PI * 0.5, true)
	_enemy(a01, S_RABBIT, Vector3(0.0, 0.05, 2.0), PI, true)
	_enemy(a01, S_BEE, Vector3(-1.5, 1.6, 1.0), 0.0, true)
	_enemy(a01, S_BEE, Vector3(1.5, 1.6, -1.5), -PI * 0.5, true)
	_amber(a01, "AmberReward1", Vector3(-1.0, 0.4, 0.0), 5)
	_amber(a01, "AmberReward2", Vector3(1.0, 0.4, 0.0), 5)
	_amber(a01, "AmberReward3", Vector3(0.0, 0.4, 1.2), 5)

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
	var a02_gate_pos := BUILDER.p_at(-31.5, -10.0)
	var a02_gate := _root_gate(_arenas, "CanyonRewardGate", a02_gate_pos, PI * 0.5, 3.8, 4.2, [], true, true)
	_vault_enclosure(_arenas, "CanyonReward", a02_gate_pos, PI * 0.5, 3.8, -1, 4.4, 3.4, 6.0)
	_set_nodepath_array(a02, "reward_gates", [a02_gate])
	_chest(_arenas, "Chest_CanyonReward", BUILDER.p_at(-33.4, -10.0), 20, false, "Rương Hẻm Núi Cát")
	_amber(_arenas, "Amber_Canyon1", BUILDER.p_at(-33.4, -11.0), 5)
	_amber(_arenas, "Amber_Canyon2", BUILDER.p_at(-33.4, -9.0), 5)

	# 3. Arena03_OasisBanditCamp ((44, 54), TraiCuopOcDao)
	var a03 := _arena(_arenas, "Arena03_OasisBanditCamp", BUILDER.p_at(44.0, 54.0), 15.0, "Trại Cướp Ốc Đảo")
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
	var a03_gate_pos := BUILDER.p_at(44.0, 42.0)
	var a03_gate := _root_gate(_arenas, "BanditVaultGate", a03_gate_pos, 0.0, 3.8, 4.2, [], true, true)
	_vault_enclosure(_arenas, "BanditVault", a03_gate_pos, 0.0, 3.8, -1, 4.4, 3.4, 6.0)
	_set_nodepath_array(a03, "reward_gates", [a03_gate])
	_chest(_arenas, "Chest_BanditVault", BUILDER.p_at(43.4, 40.3), 25, true, "Rương Trại Cướp")
	_seed(_arenas, "Seed_BanditCamp", BUILDER.p_at(44.6, 40.3))

	# 4. Arena04_TempleCourtyard ((14, -50), NuiDen approach)
	var a04 := _arena(_arenas, "Arena04_TempleCourtyard", BUILDER.p_at(14.0, -50.0), 12.0, "Tiền Sảnh Đền Cổ")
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
	var a04_gate_pos := BUILDER.p_at(14.0, -54.2)
	var a04_gate := _root_gate(_arenas, "TempleApproachGate", a04_gate_pos, 0.0, 4.5, 4.2, [], true, true)
	_enclose_mouth(_arenas, "TempleApproachGate", a04_gate_pos, 0.0, 4.5, 8.0, 7.0, 1.8, false)
	_set_nodepath_array(a04, "reward_gates", [a04_gate])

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
	var a05_gate_pos := BUILDER.p_at(56.0, -4.0)
	var a05_gate := _root_gate(_arenas, "EastAvenueGate", a05_gate_pos, PI * 0.5, 4.5, 4.4, [], true, true)
	_enclose_mouth(_arenas, "EastAvenueGate", a05_gate_pos, PI * 0.5, 4.5, 7.5, 9.0, 1.8, false)
	_set_nodepath_array(a05, "reward_gates", [a05_gate])

	# 6. Arena06_PyramidSummitBoss ((114, -4) trên đỉnh Kim Tự Tháp y = 15.05m)
	# Tất cả quái và Goal nằm strictly trong [109..119] × [-9..+1] tại y = 15.05m!
	var a06 := _arena(_arenas, "Arena06_PyramidSummitBoss", Vector3(114.0, 15.0, -4.0), 9.0, "Đỉnh Kim Tự Tháp – Hộ Vệ Cổ Đại")
	var w1_06 := a06.get_node("Wave1")
	_enemy(w1_06, S_BEETLE, Vector3(-2.5, 0.05, -0.5), 0.0, false)
	_enemy(w1_06, S_BEETLE, Vector3(2.0, 0.05, -2.0), 0.0, false)
	_enemy(w1_06, S_WOLF, Vector3(-3.0, 0.05, 2.0), PI, false)
	_enemy(w1_06, S_WOLF, Vector3(3.0, 0.05, 2.0), PI, false)

	var w2_06 := a06.get_node("Wave2")
	_enemy(w2_06, S_WOLF, Vector3(-4.0, 0.05, -0.5), 0.0, false)
	_enemy(w2_06, S_WOLF, Vector3(3.0, 0.05, -2.0), 0.0, false)
	var boss_06 := _enemy(w2_06, S_BOAR, Vector3(0.0, 0.05, 2.0), PI, false)
	boss_06.name = "Boss_DesertGuardianBoar"
	boss_06.scale = Vector3(1.65, 1.65, 1.65)
	boss_06.set("max_hp", 220.0)
	boss_06.set("hp", 220.0)
	_enemy(w2_06, S_SPIDER, Vector3(-2.0, 0.05, 0.0), 0.0, false)
	_enemy(w2_06, S_SPIDER, Vector3(2.0, 0.05, 0.0), 0.0, false)

	var a06_gate_pos := Vector3(111.5, 15.05, -6.2)
	var a06_gate := _root_gate(_arenas, "SummitBossVaultGate", a06_gate_pos, 0.0, 3.4, 4.2, [], true, true)
	_vault_enclosure(_arenas, "SummitBossVault", a06_gate_pos, 0.0, 3.4, -1, 3.8, 3.0, 6.0)
	_set_nodepath_array(a06, "reward_gates", [a06_gate])
	_chest(_arenas, "SummitBossChest", Vector3(111.5, 15.05, -7.8), 50, true, "Kho Báu Đỉnh Kim Tự Tháp")

	# Điểm đích kết thúc màn NextMapPortalGoal trên đỉnh tháp tại (117, 15.05, -4)
	var goal: Area3D = S_GOAL.new()
	goal.name = "NextMapPortalGoal"
	goal.position = Vector3(117.0, 15.05, -4.0)
	goal.set("start_active", false)
	_add(_arenas, goal)

	# Collider cho goal
	var goal_cs := CollisionShape3D.new()
	goal_cs.name = "CollisionShape3D"
	var goal_box := BoxShape3D.new()
	goal_box.size = Vector3(3.0, 3.0, 3.0)
	goal_cs.shape = goal_box
	goal_cs.position.y = 1.5
	_add(goal, goal_cs)

	# Hình ảnh cổng dịch chuyển vàng óng
	var goal_vis := MeshInstance3D.new()
	goal_vis.name = "PortalRing"
	var torus := TorusMesh.new()
	torus.inner_radius = 1.2
	torus.outer_radius = 1.6
	goal_vis.mesh = torus
	goal_vis.position.y = 1.5
	goal_vis.rotation.x = PI * 0.5
	var g_mat := StandardMaterial3D.new()
	g_mat.albedo_color = Color(1.0, 0.85, 0.3)
	g_mat.emission_enabled = true
	g_mat.emission = Color(1.0, 0.85, 0.3)
	g_mat.emission_energy_multiplier = 2.5
	goal_vis.material_override = g_mat
	_add(goal, goal_vis)

	var goal_light := OmniLight3D.new()
	goal_light.name = "PortalLight"
	goal_light.light_color = Color(1.0, 0.85, 0.3)
	goal_light.light_energy = 3.0
	goal_light.omni_range = 8.0
	goal_light.position.y = 1.5
	_add(goal, goal_light)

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
	var a07_gate_pos := BUILDER.p_at(-95.5, 16.0)
	var a07_gate := _root_gate(_arenas, "Arena07VaultGate", a07_gate_pos, PI * 0.5, 3.6, 4.2, [], true, true)
	_vault_enclosure(_arenas, "Arena07Vault", a07_gate_pos, PI * 0.5, 3.6, -1, 4.2, 3.2, 6.0)
	_set_nodepath_array(a07, "reward_gates", [a07_gate])
	_chest(_arenas, "Chest_Arena07", BUILDER.p_at(-97.3, 16.0), 20, false, "Rương Thung Lũng Bắc")
	_seed(_arenas, "Seed_Arena07", BUILDER.p_at(-97.3, 17.0))

	# 8. Arena08_BoSongNam ((-24, 64), BoSongNam)
	var a08 := _arena(_arenas, "Arena08_BoSongNam", BUILDER.p_at(-24.0, 64.0), 9.5, "Bờ Sông Nam")
	var w1_08 := a08.get_node("Wave1")
	_enemy(w1_08, S_BEETLE, Vector3(-3.0, 0.05, -2.0), 0.0, false)
	_enemy(w1_08, S_BEETLE, Vector3(3.0, 0.05, -2.0), 0.0, false)
	_enemy(w1_08, S_SPIDER, Vector3(-2.5, 0.05, 2.0), PI, false)
	_enemy(w1_08, S_SPIDER, Vector3(2.5, 0.05, 2.0), PI, false)
	var w2_08 := a08.get_node("Wave2")
	_enemy(w2_08, S_BOAR, Vector3(-3.5, 0.05, 0.0), PI * 0.5, false)
	_enemy(w2_08, S_BOAR, Vector3(3.5, 0.05, 0.0), -PI * 0.5, false)
	_enemy(w2_08, S_WOLF, Vector3(0.0, 0.05, -3.0), 0.0, false)
	_enemy(w2_08, S_BEE, Vector3(-1.5, 1.6, 2.5), PI, false)
	var a08_gate_pos := BUILDER.p_at(-24.0, 69.5)
	var a08_gate := _root_gate(_arenas, "Arena08VaultGate", a08_gate_pos, 0.0, 3.6, 4.2, [], true, true)
	_vault_enclosure(_arenas, "Arena08Vault", a08_gate_pos, 0.0, 3.6, 1, 4.2, 3.2, 6.0)
	_set_nodepath_array(a08, "reward_gates", [a08_gate])
	_chest(_arenas, "Chest_Arena08", BUILDER.p_at(-24.0, 71.2), 25, true, "Rương Bờ Sông Nam")
	_amber(_arenas, "Amber_Arena08", BUILDER.p_at(-22.8, 71.2), 5)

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
	var a09_gate_pos := BUILDER.p_at(28.0, 16.5)
	var a09_gate := _root_gate(_arenas, "Arena09VaultGate", a09_gate_pos, 0.0, 3.6, 4.2, [], true, true)
	_vault_enclosure(_arenas, "Arena09Vault", a09_gate_pos, 0.0, 3.6, -1, 4.2, 3.2, 6.0)
	_set_nodepath_array(a09, "reward_gates", [a09_gate])
	_chest(_arenas, "Chest_Arena09", BUILDER.p_at(28.0, 14.8), 25, false, "Rương Thảo Nguyên Ốc Đảo")
	_seed(_arenas, "Seed_Arena09", BUILDER.p_at(29.1, 14.8))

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
	var a10_gate_pos := BUILDER.p_at(-51.5, -48.0)
	var a10_gate := _root_gate(_arenas, "Arena10VaultGate", a10_gate_pos, PI * 0.5, 3.6, 4.2, [], true, true)
	_vault_enclosure(_arenas, "Arena10Vault", a10_gate_pos, PI * 0.5, 3.6, -1, 4.2, 3.2, 6.0)
	_set_nodepath_array(a10, "reward_gates", [a10_gate])
	_chest(_arenas, "Chest_Arena10", BUILDER.p_at(-53.1, -48.0), 30, true, "Rương Đập Núi Bắc")
	_seed(_arenas, "Seed_Arena10", BUILDER.p_at(-53.1, -47.0))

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
	var a11_gate_pos := BUILDER.p_at(-45.0, -74.0)
	var a11_gate := _root_gate(_arenas, "Arena11VaultGate", a11_gate_pos, 0.0, 3.6, 4.2, [], true, true)
	_vault_enclosure(_arenas, "Arena11Vault", a11_gate_pos, 0.0, 3.6, -1, 4.2, 3.2, 6.0)
	_set_nodepath_array(a11, "reward_gates", [a11_gate])
	_chest(_arenas, "Chest_Arena11", BUILDER.p_at(-45.0, -75.6), 30, false, "Rương Hồ Thượng Nguồn")
	_amber(_arenas, "Amber_Arena11_1", BUILDER.p_at(-46.0, -75.8), 5)
	_amber(_arenas, "Amber_Arena11_2", BUILDER.p_at(-44.0, -75.8), 5)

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
	var a12_gate_pos := BUILDER.p_at(-4.0, -54.8)
	var a12_gate := _root_gate(_arenas, "Arena12VaultGate", a12_gate_pos, 0.0, 3.2, 4.2, [], true, true)
	_vault_enclosure(_arenas, "Arena12Vault", a12_gate_pos, 0.0, 3.2, -1, 3.6, 2.8, 6.0)
	_set_nodepath_array(a12, "reward_gates", [a12_gate])
	_chest(_arenas, "Chest_Arena12", BUILDER.p_at(-4.0, -56.2), 35, true, "Rương Thác Nước Đền")
	_amber(_arenas, "Amber_Arena12_1", BUILDER.p_at(-4.9, -56.4), 5)
	_amber(_arenas, "Amber_Arena12_2", BUILDER.p_at(-3.1, -56.4), 5)

	# 13. Arena13_DinhVongCanh ((14, -88), Đỉnh Vọng Cảnh)
	var a13 := _arena(_arenas, "Arena13_DinhVongCanh", BUILDER.p_at(14.0, -88.0), 8.5, "Đỉnh Vọng Cảnh")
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
	var a13_gate_pos := BUILDER.p_at(14.0, -92.0)
	var a13_gate := _root_gate(_arenas, "Arena13VaultGate", a13_gate_pos, 0.0, 3.6, 4.2, [], true, true)
	_vault_enclosure(_arenas, "Arena13Vault", a13_gate_pos, 0.0, 3.6, -1, 4.2, 3.2, 6.0)
	_set_nodepath_array(a13, "reward_gates", [a13_gate])
	_chest(_arenas, "Chest_Arena13", BUILDER.p_at(14.0, -93.7), 45, true, "Di Vật Đỉnh Vọng Cảnh")
	_seed(_arenas, "Seed_Arena13", BUILDER.p_at(15.1, -93.7))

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
	var a14_gate_pos := BUILDER.p_at(116.5, 44.0)
	var a14_gate := _root_gate(_arenas, "ZiplineSquareVaultGate", a14_gate_pos, PI * 0.5, 3.6, 4.2, [], true, true)
	_vault_enclosure(_arenas, "ZiplineSquareVault", a14_gate_pos, PI * 0.5, 3.6, 1, 4.0, 3.4, 6.0)
	_set_nodepath_array(_arena14, "reward_gates", [a14_gate])
	_chest(_arenas, "ZiplineSquareChest", BUILDER.p_at(118.3, 44.0), 50, true, "Kho Báu Cáp Trượt")
	_seed(_arenas, "ZiplineSeed", BUILDER.p_at(118.3, 45.1))


# =====================================================================
# C. Main-Path Desert Puzzles + 5 GDD Clusters + Ancient Zipline (Khu 17)
# =====================================================================

func _build_main_puzzles() -> void:
	# 1. Puzzle01_VillageWellSwitch ((-72, 34) near DesertDryWell)
	var p01 := _group(_main_puzzles, "Puzzle01_VillageWellSwitch")
	p01.position = BUILDER.p_at(-72.0, 34.0)
	_push_boulder(p01, "PushBoulder01", Vector3(4.0, 0.0, 0.0))
	var switch01 := _pressure_switch(p01, "WellSwitch", Vector3.ZERO, true)
	var g01_pos := Vector3(-4.0, 0.0, -0.6)
	_root_gate(p01, "VillageSupplyGate", g01_pos, PI * 0.5, 3.2, 4.2, [switch01], true, true)
	_vault_enclosure(p01, "VillageSupply", g01_pos, PI * 0.5, 3.2, -1, 3.6, 3.2, 6.0)
	_chest(p01, "Chest_VillageWell", Vector3(-5.8, 0.0, -1.2), 15, false, "Rương Giếng Làng")
	_seed(p01, "Seed_VillageWell", Vector3(-5.8, 0.0, 0.2))

	# 2. Puzzle02_WatchtowerLightBeam ((-22, 4) on ThapCanhCo, y = 9.0m)
	# Đặt trên phần sân phẳng phía Bắc/Đông của Tháp Canh (tháp chiếm x[-2.8..2.8], z[-2.8..2.8])
	var p02 := _group(_main_puzzles, "Puzzle02_WatchtowerLightBeam")
	p02.position = Vector3(-22.0, 9.0, 4.0)
	_day_night_zone(p02, "WatchtowerZone", Vector3.ZERO, Vector3(24.0, 16.0, 24.0), "Tháp Canh Cổ", false)

	var totem02: Node3D = SUN_MOON_TOTEM_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	totem02.name = "WatchtowerTotem"
	totem02.position = Vector3(-4.5, 0.0, -1.5)
	_add(p02, totem02)

	var mirror02: Node3D = SOLAR_MIRROR_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	mirror02.name = "WatchtowerSolarMirror"
	mirror02.position = Vector3(-4.5, 0.0, -4.5)
	mirror02.set("is_emitter", true)
	mirror02.set("beam_angle_deg", 0.0)
	_add(p02, mirror02)

	var obelisk02: Node3D = LIGHT_OBELISK_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	obelisk02.name = "WatchtowerObelisk"
	obelisk02.position = Vector3(4.5, 0.0, -4.5)
	obelisk02.set("require_night", false)
	obelisk02.set("latch_when_lit", true)
	_add(p02, obelisk02)

	var g02_pos := Vector3(3.8, 0.0, -0.4)
	_root_gate(p02, "WatchtowerCacheGate", g02_pos, PI * 0.5, 3.4, 4.2, [obelisk02], true, true)
	_vault_enclosure(p02, "WatchtowerCache", g02_pos, PI * 0.5, 3.4, 1, 3.8, 3.0, 6.0)
	_chest(p02, "Chest_Watchtower", Vector3(5.4, 0.0, -0.9), 20, false, "Rương Tháp Canh")
	_seed(p02, "Seed_Watchtower", Vector3(5.4, 0.0, 0.1))

	# 3. Puzzle03_TempleTorchHieroglyph ((14, -64) on DenCoSaThach, y = 13.0m)
	var p03 := _group(_main_puzzles, "Puzzle03_TempleTorchHieroglyph")
	p03.position = Vector3(14.0, 13.0, -64.0)
	_day_night_zone(p03, "TempleZone", Vector3.ZERO, Vector3(32.0, 16.0, 32.0), "Đền Cổ Sa Thạch", false)

	var totem03: Node3D = SUN_MOON_TOTEM_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	totem03.name = "TempleTotem"
	totem03.position = Vector3(8.5, 0.0, 6.0)
	_add(p03, totem03)

	var dial03: Node3D = HIEROGLYPH_DIAL_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	dial03.name = "TempleHieroglyphDial"
	dial03.position = Vector3(-7.5, 0.0, 2.0)
	dial03.set("current_face", 1)
	dial03.set("target_face", 0)
	_add(p03, dial03)

	var torch1: Node3D = PYRAMID_TORCH_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	torch1.name = "TempleTorchLeft"
	torch1.position = Vector3(-5.0, 0.0, 5.5)
	_add(p03, torch1)

	var torch2: Node3D = PYRAMID_TORCH_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	torch2.name = "TempleTorchRight"
	torch2.position = Vector3(5.0, 0.0, 5.5)
	_add(p03, torch2)

	var mirror03: Node3D = SOLAR_MIRROR_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	mirror03.name = "TempleSolarMirror"
	mirror03.position = Vector3(8.5, 0.0, 3.0)
	mirror03.set("is_emitter", true)
	mirror03.set("beam_angle_deg", 180.0)
	_add(p03, mirror03)

	var obelisk03: Node3D = LIGHT_OBELISK_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	obelisk03.name = "TempleObelisk"
	obelisk03.position = Vector3(8.5, 0.0, -2.5)
	obelisk03.set("require_night", true)
	obelisk03.set("any_time", false)
	obelisk03.set("latch_when_lit", true)
	_add(p03, obelisk03)

	var g03_pos := Vector3(8.5, 0.0, -5.0)
	_root_gate(p03, "TempleSanctumGate", g03_pos, 0.0, 4.0, 4.2, [dial03, obelisk03], true, true)
	_vault_enclosure(p03, "TempleSanctum", g03_pos, 0.0, 4.0, -1, 4.4, 3.6, 6.0)
	_chest(p03, "Chest_TempleSanctum", Vector3(7.9, 0.0, -7.2), 35, true, "Di Vật Đền Cổ")
	_seed(p03, "Seed_TempleSanctum", Vector3(9.3, 0.0, -7.2))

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
	_chest(aolang, "AoLangIslandChest", Vector3(-94.5, 3.0, 38.5), 25, true, "Rương Đảo Ao Làng")
	_seed(aolang, "AoLangIslandSeed", Vector3(-95.8, 3.0, 38.5))

	var hoocdao := _group(c1, "HoOcDaoPuzzle")
	_day_night_zone(hoocdao, "HoOcDaoZone", Vector3(18.0, 3.5, 42.0), Vector3(36.0, 16.0, 28.0), "Hồ Ốc Đảo", false)
	var oasis_totem: Node3D = SUN_MOON_TOTEM_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	oasis_totem.name = "OasisSunMoonTotem"
	oasis_totem.position = Vector3(3.2, 3.0, 39.2)
	_add(hoocdao, oasis_totem)

	# West shore -> OasisCenterIsland: W1 neo bờ (ALWAYS_ACTIVE = 0), W2..W4 chìm ban ngày và trồi lên ban đêm (NIGHT_RISE = 1)
	var west_xs := [5.2, 7.6, 10.0, 12.1]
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
		var cb: Node3D = S_CRUMBLE.make("OasisCrumble_E%d" % (idx + 1), Vector3(east_xs[idx], 2.98, 42.0), Vector3(2.0, 0.35, 2.2))
		_add(hoocdao, cb)

	_chest(hoocdao, "OasisIslandChest", Vector3(18.0, 3.0, 42.0), 35, true, "Kho Báu Đảo Ốc Đảo")
	_seed(hoocdao, "OasisIslandSeed", Vector3(19.6, 3.0, 42.0))

	# -----------------------------------------------------------------
	# GDD Cluster 2: Cồn Cát (Geysers, Quicksand, Sokoban + Reflector + Gun)
	# -----------------------------------------------------------------
	var c2 := _group(_main_puzzles, "Cluster2_ConCat")
	_make_geyser(c2, "ConCatGeyser_RidgeLift", BUILDER.p_at(-42.0, 18.8), 6.5, 14.5, true)
	_make_geyser(c2, "ConCatGeyser_SpineBoost", BUILDER.p_at(-34.0, 17.5), 7.0, 14.5, false)
	_make_quicksand(c2, "ConCatQuicksand_1", BUILDER.p_at(-38.0, 34.0, -0.02))
	_make_quicksand(c2, "ConCatQuicksand_2", BUILDER.p_at(-29.0, 30.0, -0.02))

	var ct := _group(c2, "ConCatTerracePuzzle")
	var ct_y := BUILDER.terrain_height_at(-42.0, 25.0)
	var sock1: Area3D = S_SOCKET_PLATE.new()
	sock1.name = "ConCatSocket_1Cell"
	sock1.position = Vector3(-46.0, ct_y, 26.0)
	sock1.set("required_height_cells", 1)
	sock1.set("max_horizontal_dist", 0.65)
	_add(ct, sock1)
	sock1.call("_ensure_collision_shape")
	sock1.call("_build_visuals")

	var sock2: Area3D = S_SOCKET_PLATE.new()
	sock2.name = "ConCatSocket_2Cell"
	sock2.position = Vector3(-46.0, ct_y, 28.5)
	sock2.set("required_height_cells", 2)
	sock2.set("max_horizontal_dist", 0.65)
	_add(ct, sock2)
	sock2.call("_ensure_collision_shape")
	sock2.call("_build_visuals")

	_set_nodepath_array(sock1, "sibling_sockets", [sock2])
	_set_nodepath_array(sock2, "sibling_sockets", [sock1])

	var sand1: StaticBody3D = S_BLOWABLE_SAND.new()
	sand1.name = "ConCatSandPile_1"
	sand1.position = Vector3(-44.0, ct_y, 26.0)
	sand1.set("restore_on_reset", true)
	_add(ct, sand1)
	sand1.call("_build_visuals")

	var sand2: StaticBody3D = S_BLOWABLE_SAND.new()
	sand2.name = "ConCatSandPile_2"
	sand2.position = Vector3(-44.0, ct_y, 28.5)
	sand2.set("restore_on_reset", true)
	_add(ct, sand2)
	sand2.call("_build_visuals")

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
	reset_ped.position = Vector3(-43.2, ct_y, 24.4)
	_add(ct, reset_ped)
	_set_nodepath_array(reset_ped, "target_nodes", [blk1, blk2, sand1, sand2, refl])
	reset_ped.call("_ensure_collision_shape")
	reset_ped.call("_build_visuals")

	var concat_gate_pos := Vector3(-46.0, ct_y, 23.4)
	_root_gate(ct, "ConCatPuzzleGate", concat_gate_pos, 0.0, 3.0, 4.2, [sock1, sock2, gun_popup], true, true)
	_vault_enclosure(ct, "ConCatPuzzle", concat_gate_pos, 0.0, 3.0, -1, 3.4, 3.0, 5.8)
	_chest(ct, "ConCatPuzzleChest", Vector3(-46.5, ct_y, 21.8), 35, true, "Rương Sân Cồn Cát")
	_seed(ct, "ConCatSeed", Vector3(-45.3, ct_y, 21.8))

	# -----------------------------------------------------------------
	# GDD Cluster 3: Sông Nam WaterWheel -> SouthRiverEastGate
	# -----------------------------------------------------------------
	var c3 := _group(_main_puzzles, "Cluster3_SongNam")
	var ww := _make_water_wheel(c3, "SongNamWaterWheel", Vector3(-26.8, 2.35, 48.5), 0.0, 8.0, 10.0)
	var sreg_pos := BUILDER.p_at(-24.0, 53.5)
	_root_gate(c3, "SouthRiverEastGate", sreg_pos, 0.0, 4.2, 4.2, [ww], true, false)
	_enclose_mouth(c3, "SouthRiverEastGate", sreg_pos, 0.0, 4.2, 6.8, 6.5, 1.8, false)

	# -----------------------------------------------------------------
	# GDD Cluster 4: Đập Núi Bắc & Thác Nước Đền (2 WindChimes)
	# -----------------------------------------------------------------
	var c4 := _group(_main_puzzles, "Cluster4_NorthDamAndFalls")
	var dam := _group(c4, "SuonNuiBac_Dam")
	var dam_sw_w := _pressure_switch(dam, "NorthDamSwitchW", Vector3(-35.0, 7.0, -49.5), true)
	var dam_sw_e := _pressure_switch(dam, "NorthDamSwitchE", Vector3(-30.5, 7.0, -49.5), true)
	_push_boulder(dam, "NorthDamBoulderW", Vector3(-35.0, 7.0, -45.5))
	_push_boulder(dam, "NorthDamBoulderE", Vector3(-30.5, 7.0, -45.5))
	var dam_yaw := atan2(12.0, -4.8)
	var dam_gate_pos := BUILDER.p_at(-25.2, -45.5)
	_root_gate(dam, "NorthDamEastGate", dam_gate_pos, dam_yaw, 4.2, 4.2, [dam_sw_w, dam_sw_e], true, true)
	_enclose_mouth(dam, "NorthDamEastGate", dam_gate_pos, dam_yaw, 4.2, 7.0, 6.0, 1.8, false)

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

	var falls_pos := Vector3(3.5, 11.0, -50.0)
	var falls_arch: Node3D = PURPLE_GATE_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	falls_arch.name = "TempleFallsPurpleGate"
	falls_arch.position = falls_pos
	falls_arch.rotation.y = PI * 0.5
	_add(falls, falls_arch)
	_root_gate(falls, "TempleFallsSealGate", falls_pos, PI * 0.5, 4.2, 4.4, [chime_w, chime_e], true, true)
	_enclose_mouth(falls, "TempleFallsSealGate", falls_pos, PI * 0.5, 4.2, 8.0, 7.5, 1.8, false)

	# -----------------------------------------------------------------
	# GDD Cluster 5: Cao Nguyên Tàn Tích (3 HieroglyphDials) & Khu 17 Ancient Zipline
	# -----------------------------------------------------------------
	var c5 := _group(_main_puzzles, "Cluster5_RuinsAndZipline")
	var dial_pts := [
		["RuinsDial_1", Vector3(31.0, 7.0, -12.0), 1],
		["RuinsDial_2", Vector3(31.0, 7.0, 4.0), 2],
		["RuinsDial_3", Vector3(52.0, 7.0, 5.0), 3],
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

	var ruins_gate_pos := Vector3(51.5, 7.0, -10.5)
	_root_gate(c5, "RuinsSanctumGate", ruins_gate_pos, 0.0, 3.8, 4.2, dials, true, true)
	_vault_enclosure(c5, "RuinsSanctum", ruins_gate_pos, 0.0, 3.8, -1, 4.4, 3.6, 6.0)
	_chest(c5, "RuinsSanctumChest", Vector3(50.9, 7.0, -12.6), 40, true, "Di Vật Cao Nguyên")
	_seed(c5, "RuinsSanctumSeed", Vector3(52.3, 7.0, -12.6))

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

	# Cổng thoát Khu 17 mở sau khi dọn Arena14_QuangTruongCapTruot
	var zip_exit_pos := BUILDER.p_at(97.5, 46.0)
	var zip_arch: Node3D = PURPLE_GATE_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	zip_arch.name = "ZiplineExitPurpleGate"
	zip_arch.position = zip_exit_pos
	zip_arch.rotation.y = PI * 0.5
	_add(c5, zip_arch)
	var zip_seal_gate := _root_gate(c5, "ZiplineExitSealGate", zip_exit_pos, PI * 0.5, 4.2, 4.4, [], true, true)
	_enclose_mouth(c5, "ZiplineExitSealGate", zip_exit_pos, PI * 0.5, 4.2, 8.0, 6.5, 1.8, false)
	if _arena14 != null:
		var merged: Array = []
		for p in _arena14.get("reward_gates"):
			merged.append(p)
		merged.append(zip_seal_gate)
		_set_nodepath_array(_arena14, "reward_gates", merged)


# =====================================================================
# D. NW Locked Zone & 4 Weapon-Gated Secret Areas
# =====================================================================

func _build_secret_areas() -> void:
	# 1. NW Locked Zone (center (-90, -56), throat (-68, -32) facing SE (0.707, 0.707))
	var nw := _group(_secret_areas, "NWLockedZone")
	var nw_gate: Node3D = PURPLE_GATE_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	nw_gate.name = "NWGateFrame"
	nw_gate.position = BUILDER.p_at(-71.0, -35.0)
	nw_gate.rotation.y = PI * 0.25
	_add(nw, nw_gate)

	# Giữ NWHammerObstacle & NWBlastRockPile tương thích cũ
	_weapon_obstacle(nw, "NWHammerObstacle", BUILDER.p_at(-71.0, -35.0), 0, Vector3(5.0, 3.0, 2.2), PI * 0.25)

	var blast_pile: Node3D = S_BLAST_ROCK.new()
	blast_pile.name = "NWBlastRockPile"
	blast_pile.position = BUILDER.p_at(-68.0, -32.0)
	blast_pile.set("pile_size", Vector3(6.0, 3.2, 2.6))
	if blast_pile.has_method("_rebuild"):
		blast_pile.call("_rebuild")
	_add(nw, blast_pile)

	# 4 tầng chốt chặn cổ họng NW_LOCKED_CANYON (Hammer -> Fan -> Gun -> Final RootGate) + Tường đá ép sát hẻm núi
	var lock_hammer_pos := BUILDER.p_at(-69.5, -33.5)
	_weapon_obstacle(nw, "LockGate_Hammer", lock_hammer_pos, 0, Vector3(5.2, 3.8, 2.0), PI * 0.25)
	_enclose_mouth(nw, "LockHammerSeal", lock_hammer_pos, PI * 0.25, 5.2, 9.0, 6.0, 2.0, false)

	var lock_fan_pos := BUILDER.p_at(-72.5, -36.5)
	_weapon_obstacle(nw, "LockGate_Fan", lock_fan_pos, 1, Vector3(5.2, 3.8, 2.0), PI * 0.25)
	_enclose_mouth(nw, "LockFanSeal", lock_fan_pos, PI * 0.25, 5.2, 9.0, 6.0, 2.0, false)

	var lock_gun := _weapon_switch(nw, "LockGate_Gun", BUILDER.p_at(-73.8, -35.4, 2.4), 2, &"Gun", 0.0)
	var lock_final_pos := BUILDER.p_at(-75.5, -39.5)
	_root_gate(nw, "LockGate_Final", lock_final_pos, PI * 0.25, 5.2, 4.4, [lock_gun], true, true)
	_enclose_mouth(nw, "LockFinalSeal", lock_final_pos, PI * 0.25, 5.2, 9.0, 6.0, 2.0, false)

	# Bên trong khu vực khóa (-90, -56)
	var nw_sanctuary := _group(nw, "Sanctuary")
	nw_sanctuary.position = BUILDER.p_at(-90.0, -56.0)
	_enemy(nw_sanctuary, S_WOLF, Vector3(-2.0, 0.05, 0.0), PI * 0.5, true)
	_enemy(nw_sanctuary, S_WOLF, Vector3(2.0, 0.05, 0.0), -PI * 0.5, true)
	_chest(nw_sanctuary, "Chest_NWLockedZone", Vector3(0.0, 0.0, -2.0), 30, true, "Kho Báu Vùng Khóa")
	_seed(nw_sanctuary, "Seed_NWLockedZone", Vector3(0.0, 0.0, 2.0))

	# 2. Secret01_HammerCliffGrotto (mouth E at (-49.0, 68.5), floor (-57, 68.5))
	var s01 := _group(_secret_areas, "Secret01_HammerCliffGrotto")
	var s01_mouth_pos := BUILDER.p_at(-49.0, 68.5)
	_weapon_obstacle(s01, "HammerSeal_S01", s01_mouth_pos, 0, Vector3(4.8, 3.8, 2.0), PI * 0.5)
	_enclose_mouth(s01, "Secret01Mouth", s01_mouth_pos, PI * 0.5, 4.8, 8.5, 5.0, 2.0, false)
	var s01_switch := _weapon_switch(s01, "HammerSwitch_S01", BUILDER.p_at(-52.5, 66.5), 1, &"Hammer", 0.0)
	var s01_gate_pos := BUILDER.p_at(-55.5, 68.5)
	_root_gate(s01, "Gate_S01", s01_gate_pos, PI * 0.5, 4.6, 4.2, [s01_switch], true, true)
	_enclose_mouth(s01, "Secret01InnerGate", s01_gate_pos, PI * 0.5, 4.6, 8.5, 4.5, 1.8, false)
	var s01_chest := _chest(s01, "Chest_S01", BUILDER.p_at(-59.5, 67.8), 30, true, "Bí Mật Hang Búa")
	s01_chest.rotation.y = PI * 0.5
	_seed(s01, "Seed_S01", BUILDER.p_at(-59.5, 69.3))

	# 3. Secret02_FanBuriedOasisVault (mouth E at (6.5, 27.5), floor (-1.5, 27.5))
	var s02 := _group(_secret_areas, "Secret02_FanBuriedOasisVault")
	var sand_pile02: Node3D = S_BLOWABLE_SAND.new()
	sand_pile02.name = "BlowableSand_S02"
	sand_pile02.position = BUILDER.p_at(6.8, 27.5)
	sand_pile02.rotation.y = PI * 0.5
	if sand_pile02.has_method("_build_visuals"):
		sand_pile02.call("_build_visuals")
	_add(s02, sand_pile02)
	var s02_mouth_pos := BUILDER.p_at(4.8, 27.5)
	_weapon_obstacle(s02, "FanSeal_S02", s02_mouth_pos, 1, Vector3(4.8, 3.8, 2.0), PI * 0.5)
	_enclose_mouth(s02, "Secret02Mouth", s02_mouth_pos, PI * 0.5, 4.8, 8.5, 5.0, 2.0, false)

	_weapon_push_boulder(s02, "FanBoulder_S02", BUILDER.p_at(2.0, 27.5), &"Fan", 3)
	var s02_switch := _pressure_switch(s02, "PressureSwitch_S02", BUILDER.p_at(-1.0, 27.5), true)
	var s02_gate_pos := BUILDER.p_at(-3.5, 27.5)
	_root_gate(s02, "Gate_S02", s02_gate_pos, PI * 0.5, 4.6, 4.2, [s02_switch], true, true)
	_enclose_mouth(s02, "Secret02InnerGate", s02_gate_pos, PI * 0.5, 4.6, 8.5, 4.5, 1.8, false)
	var s02_chest := _chest(s02, "Chest_S02", BUILDER.p_at(-6.2, 26.8), 30, false, "Kho Báu Đụn Cát")
	s02_chest.rotation.y = PI * 0.5
	_seed(s02, "Seed_S02", BUILDER.p_at(-6.2, 28.2))

	# 4. Secret03_GunLakeTargetIsland (mouth S at (-26.0, -73.0), floor (-25.5, -77.5))
	var s03 := _group(_secret_areas, "Secret03_GunLakeTargetIsland")
	var s03_target := _weapon_switch(s03, "GunTarget_S03", BUILDER.p_at(-26.0, -71.5), 2, &"Gun", 0.0)
	var s03_gate_pos := BUILDER.p_at(-26.0, -73.5)
	_root_gate(s03, "Gate_S03", s03_gate_pos, 0.0, 4.8, 4.4, [s03_target], true, true)
	_enclose_mouth(s03, "Secret03Mouth", s03_gate_pos, 0.0, 4.8, 8.5, 5.0, 2.0, false)
	_chest(s03, "Chest_S03", BUILDER.p_at(-26.2, -77.5), 35, false, "Kho Báu Hồ Núi")
	_seed(s03, "Seed_S03", BUILDER.p_at(-24.6, -77.5))

	# 5. Secret04_HammerAndFanRuinsCrypt (mouth S at (40.0, -24.0), floor (40.0, -30.5))
	var s04 := _group(_secret_areas, "Secret04_HammerAndFanRuinsCrypt")
	var s04_mouth_pos := BUILDER.p_at(40.0, -24.2)
	_weapon_obstacle(s04, "CrackedCryptSeal", s04_mouth_pos, 0, Vector3(5.0, 3.8, 2.0))
	_enclose_mouth(s04, "Secret04Mouth", s04_mouth_pos, 0.0, 5.0, 8.5, 5.0, 2.0, false)
	var sand_pile04: Node3D = S_BLOWABLE_SAND.new()
	sand_pile04.name = "BlowableSand_S04"
	sand_pile04.position = BUILDER.p_at(40.0, -27.5)
	if sand_pile04.has_method("_build_visuals"):
		sand_pile04.call("_build_visuals")
	_add(s04, sand_pile04)

	var s04_windmill := _weapon_switch(s04, "FanWindmill_S04", BUILDER.p_at(37.2, -30.0), 0, &"Fan", 15.0)

	var lift: Node3D = S_LIFT.new()
	lift.name = "CryptLiftPlatform"
	lift.position = BUILDER.p_at(40.0, -30.0)
	_add(s04, lift)
	lift.set("source", lift.get_path_to(s04_windmill))
	lift.set("rise_height", 5.0)
	lift.set("requires_rider", true)

	var lift_mesh := MeshInstance3D.new()
	lift_mesh.name = "PlatformMesh"
	var bm := BoxMesh.new()
	bm.size = Vector3(3.0, 0.4, 3.0)
	lift_mesh.mesh = bm
	var l_mat := StandardMaterial3D.new()
	l_mat.albedo_color = Color(0.72, 0.62, 0.48)
	lift_mesh.material_override = l_mat
	_add(lift, lift_mesh)

	var lift_cs := CollisionShape3D.new()
	lift_cs.name = "CollisionShape3D"
	var l_box := BoxShape3D.new()
	l_box.size = Vector3(3.0, 0.4, 3.0)
	lift_cs.shape = l_box
	_add(lift, lift_cs)

	var plinth := StaticBody3D.new()
	plinth.name = "CryptPlinth"
	plinth.position = BUILDER.p_at(40.0, -34.0)
	_add(s04, plinth)

	var plinth_mesh := MeshInstance3D.new()
	plinth_mesh.name = "Mesh"
	var p_box := BoxMesh.new()
	p_box.size = Vector3(4.0, 5.0, 4.0)
	plinth_mesh.mesh = p_box
	plinth_mesh.position.y = 2.5
	plinth_mesh.material_override = l_mat
	_add(plinth, plinth_mesh)

	var plinth_cs := CollisionShape3D.new()
	var plinth_shape := BoxShape3D.new()
	plinth_shape.size = Vector3(4.0, 5.0, 4.0)
	plinth_cs.shape = plinth_shape
	plinth_cs.position.y = 2.5
	plinth_cs.name = "CollisionShape3D"
	_add(plinth, plinth_cs)

	_chest(s04, "Chest_S04", BUILDER.p_at(40.0, -34.0, 5.0), 50, true, "Kho Báu Lưỡng Khí")
	_seed(s04, "Seed_S04", BUILDER.p_at(41.5, -34.0, 5.0))


# =====================================================================
# E. Checkpoints, HintStones, KillZone, Player & HUD
# =====================================================================

func _build_checkpoints() -> void:
	var g := _group(_gp, "Checkpoints")
	var pts := [
		["Checkpoint_VillageGate", -62.0, 38.0],
		["Checkpoint_Crossroads", -16.0, 18.0],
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
	_hint_stone(g, "Hint_Village", BUILDER.p_at(-84.0, 44.0),
		"Phím [J] quất đuôi để tấn công / kích hoạt cơ quan, [Cách] nhảy, [Shift] lướt né.")
	_hint_stone(g, "Hint_AoLangOasis", BUILDER.p_at(1.5, 42.0),
		"Hồ Ốc Đảo: Dùng Trụ Nhật Nguyệt đổi Ngày/Đêm để đá ngọc lam nổi lên. Cầu gỗ mục sẽ sập nhanh khi dẫm lên!")
	_hint_stone(g, "Hint_ConCat", BUILDER.p_at(-43.0, 29.0),
		"Cồn Cát: Thổi bay đụn cát để đẩy khối đá đúng kích thước vào ổ, sau đó đứng lên bệ dẫm và bắn dội qua gương tinh thể!")
	_hint_stone(g, "Hint_Watchtower", BUILDER.p_at(-26.0, 4.0),
		"Tháp Canh Cổ: Đứng trên Trụ Nhật Nguyệt đổi Ngày/Đêm. Xoay Gương để dẫn tia sáng kích hoạt Thạch Trụ!")
	_hint_stone(g, "Hint_Avenue", BUILDER.p_at(66.0, -4.0),
		"Đại Cổng Kim Tự Tháp bị niêm phong. Cần giải cả 2 hố câu đố ray Quiz 1 (Bắc) và Quiz 2 (Nam) để mở cổng!")
	_hint_stone(g, "Hint_Crossroads", BUILDER.p_at(-14.0, 14.0),
		"Những hang đá nứt cần Búa, đụn cát cần Quạt, và công tắc mắt xa cần Súng. Hãy quay lại khi đã có đủ vũ khí!")
	_hint_stone(g, "Hint_Summit", Vector3(111.0, 15.05, -4.0),
		"Hộ Vệ Cổ Đại canh giữ cổng dịch chuyển đỉnh Kim Tự Tháp. Hạ gục toàn bộ hộ vệ để hoàn thành màn chơi! Có cáp trượt Khu 17 ở rìa Đông Nam!")
	_hint_stone(g, "Hint_Zipline", BUILDER.p_at(107.0, 44.0),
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
	player.set("max_health", 20)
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
	var eff_flank_len := 6.0 if is_nw_lock else (1.6 if prefix == "NorthDamEastGate" else 2.2)
	var rock_h := 3.8 if is_nw_lock else 1.9
	var col_y := 1.4 if is_nw_lock else 0.95
	var x_off := mouth_w * 0.5 + eff_flank_len * 0.5 - 0.15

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

		if is_nw_lock:
			_add_boulder_visual(wall, "Boulder_0", Vector3(-1.35, -0.25, 0.0), Vector3(1.6, 1.6, 1.4))
			_add_boulder_visual(wall, "Boulder_1", Vector3(1.35, -0.25, 0.0), Vector3(1.6, 1.6, 1.4), PI)
		else:
			var bx_scale := 0.72 if prefix == "NorthDamEastGate" else 0.96
			_add_boulder_visual(wall, "Boulder", Vector3.ZERO, Vector3(bx_scale, 0.95, 1.25), 0.0 if sgn < 0.0 else PI)

	return wrap


func _vault_enclosure(
	parent: Node,
	vault_name: String,
	gate_pos: Vector3,
	yaw: float,
	gate_w: float,
	interior_dir: int = -1,
	_inner_w: float = 4.2,
	_inner_d: float = 3.6,
	_wall_h: float = 6.0
) -> Node3D:
	var vault := Node3D.new()
	vault.name = "%s_Vault" % vault_name
	vault.position = gate_pos
	vault.rotation.y = yaw
	_add(parent, vault)

	var s := -1.0 if interior_dir < 0 else 1.0
	var plinth_mat := _make_sandstone_mat(Color(0.76, 0.61, 0.42), false)

	var plinth := StaticBody3D.new()
	plinth.name = "Plinth"
	plinth.position = Vector3(0.0, 0.0, s * 1.7)
	_add(vault, plinth)

	var plinth_mi := MeshInstance3D.new()
	plinth_mi.name = "Mesh"
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.35
	cyl.bottom_radius = 1.45
	cyl.height = 0.08
	plinth_mi.mesh = cyl
	plinth_mi.position.y = 0.02
	plinth_mi.material_override = plinth_mat
	_add(plinth, plinth_mi)

	var plinth_cs := CollisionShape3D.new()
	plinth_cs.name = "CollisionShape3D"
	var plinth_shape := CylinderShape3D.new()
	plinth_shape.radius = 1.4
	plinth_shape.height = 0.08
	plinth_cs.shape = plinth_shape
	plinth_cs.position.y = 0.02
	_add(plinth, plinth_cs)

	for sgn in [-1.0, 1.0]:
		var flank := StaticBody3D.new()
		flank.name = "RockFlankL" if sgn < 0.0 else "RockFlankR"
		flank.position = Vector3(sgn * (gate_w * 0.5 + 0.85), 0.0, s * 0.35)
		_add(vault, flank)

		var cs := CollisionShape3D.new()
		cs.name = "CollisionShape3D"
		var box := BoxShape3D.new()
		box.size = Vector3(1.5, 1.8, 1.5)
		cs.shape = box
		cs.position.y = 0.9
		_add(flank, cs)

		_add_boulder_visual(flank, "Visual", Vector3.ZERO, Vector3(1.25, 0.95, 1.25), PI * 0.5 if sgn < 0.0 else -PI * 0.5)

	return vault


func _make_water_wheel(parent: Node, wheel_name: String, pos: Vector3, yaw: float = 0.0, spin_day: float = 5.0, spin_night: float = 7.0) -> StaticBody3D:
	var ww := StaticBody3D.new()
	ww.name = wheel_name
	ww.set_script(load(S_WATER_WHEEL_PATH))
	ww.position = pos
	ww.rotation.y = yaw
	ww.set("spin_time_day", spin_day)
	ww.set("spin_time_night", spin_night)
	_add(parent, ww)

	var wood_mat := StandardMaterial3D.new()
	wood_mat.albedo_color = Color(0.46, 0.30, 0.16)
	wood_mat.roughness = 0.88

	var stone_mat := _make_sandstone_mat(Color(0.62, 0.50, 0.36), true)

	var vis := Node3D.new()
	vis.name = "Visual"
	_add(ww, vis)

	# Stone support piers along +/- Z so the wheel spins in XY without intersecting piers
	for sgn in [-1.0, 1.0]:
		var post := MeshInstance3D.new()
		post.name = "PierL" if sgn < 0.0 else "PierR"
		var bm := BoxMesh.new()
		bm.size = Vector3(0.7, 2.3, 0.45)
		post.mesh = bm
		post.position = Vector3(0.0, 0.9, sgn * 0.95)
		post.material_override = stone_mat
		_add(vis, post)

	var wheel_node := Node3D.new()
	wheel_node.name = "Wheel"
	wheel_node.position = Vector3(0.0, 1.5, 0.0)
	_add(vis, wheel_node)

	var hub := MeshInstance3D.new()
	hub.name = "Hub"
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.42
	cyl.bottom_radius = 0.42
	cyl.height = 1.6
	hub.mesh = cyl
	hub.rotation.x = PI * 0.5
	hub.material_override = wood_mat
	_add(wheel_node, hub)

	for i in range(6):
		var blade := MeshInstance3D.new()
		blade.name = "Blade_%d" % i
		var bmesh := BoxMesh.new()
		bmesh.size = Vector3(0.24, 2.75, 1.15)
		blade.mesh = bmesh
		blade.rotation.z = float(i) * (PI / 3.0)
		blade.material_override = wood_mat
		_add(wheel_node, blade)

	ww.set("wheel", wheel_node)

	var cs := CollisionShape3D.new()
	cs.name = "CollisionShape3D"
	var shape := CylinderShape3D.new()
	shape.radius = 1.55
	shape.height = 2.4
	cs.shape = shape
	cs.position = Vector3(0.0, 1.3, 0.0)
	_add(ww, cs)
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
	var b := _add_wall_box(parent, blocker_name, pos + Vector3(0.0, size.y * 0.5, 0.0), size, _make_sandstone_mat(Color(0.58, 0.44, 0.30), true))
	b.add_to_group(&"bullet_blocker")
	return b


func _root_gate(parent: Node, gate_name: String, pos: Vector3, yaw: float, width: float, height: float, sources: Array, require_all: bool, stay_open: bool, open_depth: float = 4.2) -> Node3D:
	var g: Node3D = S_ROOT_GATE.new()
	g.name = gate_name
	g.position = pos
	g.rotation.y = yaw
	g.set("open_depth", open_depth)
	g.set("require_all", require_all)
	g.set("stay_open", stay_open)
	_add(parent, g)

	var bars := Node3D.new()
	bars.name = "Bars"
	_add(g, bars)

	var stone_mat := StandardMaterial3D.new()
	if ResourceLoader.exists("res://assets/textures/desert/sandstone_paving_v3.png"):
		stone_mat.albedo_texture = load("res://assets/textures/desert/sandstone_paving_v3.png")
	stone_mat.albedo_color = Color(0.72, 0.56, 0.38)
	stone_mat.uv1_triplanar = true
	stone_mat.uv1_scale = Vector3(0.4, 0.4, 0.4)
	stone_mat.roughness = 0.88

	var pillar_mat := StandardMaterial3D.new()
	if ResourceLoader.exists("res://assets/textures/cliff_rock.png"):
		pillar_mat.albedo_texture = load("res://assets/textures/cliff_rock.png")
	pillar_mat.albedo_color = Color(0.56, 0.42, 0.28)
	pillar_mat.uv1_triplanar = true
	pillar_mat.uv1_scale = Vector3(0.45, 0.45, 0.45)
	pillar_mat.roughness = 0.90

	var rune_mat := StandardMaterial3D.new()
	rune_mat.albedo_color = Color(0.95, 0.68, 0.22)
	rune_mat.emission_enabled = true
	rune_mat.emission = Color(0.95, 0.62, 0.18)
	rune_mat.emission_energy_multiplier = 1.6

	var slab := MeshInstance3D.new()
	slab.name = "Slab"
	var bm := BoxMesh.new()
	bm.size = Vector3(maxf(width - 0.8, 1.2), height - 0.35, 0.36)
	slab.mesh = bm
	slab.position.y = (height - 0.35) * 0.5
	slab.material_override = stone_mat
	_add(bars, slab)

	for sgn in [-1.0, 1.0]:
		var pil := MeshInstance3D.new()
		pil.name = "PillarL" if sgn < 0.0 else "PillarR"
		var pbm := BoxMesh.new()
		pbm.size = Vector3(0.55, height + 0.15, 0.62)
		pil.mesh = pbm
		pil.position = Vector3(sgn * (width * 0.5 - 0.22), (height + 0.15) * 0.5, 0.0)
		pil.material_override = pillar_mat
		_add(bars, pil)

	var lintel := MeshInstance3D.new()
	lintel.name = "Lintel"
	var lbm := BoxMesh.new()
	lbm.size = Vector3(width + 0.3, 0.42, 0.68)
	lintel.mesh = lbm
	lintel.position.y = height - 0.08
	lintel.material_override = pillar_mat
	_add(bars, lintel)

	var rune := MeshInstance3D.new()
	rune.name = "RuneSeal"
	var rbm := BoxMesh.new()
	rbm.size = Vector3(0.55, 0.55, 0.46)
	rune.mesh = rbm
	rune.position.y = height * 0.52
	rune.rotation.z = PI * 0.25
	rune.material_override = rune_mat
	_add(bars, rune)

	var body := StaticBody3D.new()
	body.name = "Body"
	_add(g, body)

	var cs := CollisionShape3D.new()
	cs.name = "CollisionShape3D"
	var shape := BoxShape3D.new()
	shape.size = Vector3(width, height + 2.0, 0.6)
	cs.shape = shape
	cs.position.y = (height + 2.0) * 0.5
	_add(body, cs)

	var src_paths: Array[NodePath] = []
	for s in sources:
		if s is NodePath:
			src_paths.append(s)
		elif s is Node:
			src_paths.append(g.get_path_to(s))
	g.set("sources", src_paths)

	return g


func _brazier(parent: Node, brazier_name: String, pos: Vector3) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.name = brazier_name
	b.position = pos
	_add(parent, b)

	var ped := MeshInstance3D.new()
	ped.name = "Pedestal"
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.55
	cyl.bottom_radius = 0.7
	cyl.height = 1.1
	ped.mesh = cyl
	ped.position.y = 0.55
	var p_mat := StandardMaterial3D.new()
	p_mat.albedo_color = Color(0.78, 0.66, 0.46)
	p_mat.roughness = 0.9
	ped.material_override = p_mat
	_add(b, ped)

	var bowl := MeshInstance3D.new()
	bowl.name = "Bowl"
	var b_mesh := CylinderMesh.new()
	b_mesh.top_radius = 0.65
	b_mesh.bottom_radius = 0.45
	b_mesh.height = 0.35
	bowl.mesh = b_mesh
	bowl.position.y = 1.2
	var b_mat := StandardMaterial3D.new()
	b_mat.albedo_color = Color(0.3, 0.26, 0.22)
	b_mat.metallic = 0.6
	bowl.material_override = b_mat
	_add(b, bowl)

	var flame := MeshInstance3D.new()
	flame.name = "Flame"
	var f_mesh := CylinderMesh.new()
	f_mesh.top_radius = 0.05
	f_mesh.bottom_radius = 0.35
	f_mesh.height = 0.7
	flame.mesh = f_mesh
	flame.position.y = 1.65
	var f_mat := StandardMaterial3D.new()
	f_mat.albedo_color = Color(1.0, 0.6, 0.15)
	f_mat.emission_enabled = true
	f_mat.emission = Color(1.0, 0.6, 0.15)
	f_mat.emission_energy_multiplier = 2.5
	flame.material_override = f_mat
	_add(b, flame)

	var light := OmniLight3D.new()
	light.name = "OmniLight3D"
	light.light_color = Color(1.0, 0.65, 0.25)
	light.light_energy = 0.0 # Bắt đầu tắt theo spec
	light.omni_range = 7.0
	light.position.y = 1.8
	_add(b, light)

	var cs := CollisionShape3D.new()
	var col_shape := CylinderShape3D.new()
	col_shape.radius = 0.65
	col_shape.height = 1.4
	cs.shape = col_shape
	cs.position.y = 0.7
	_add(b, cs)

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


func _chest(parent: Node, chest_name: String, pos: Vector3, amber: int = 10, heal: bool = false, label: String = "") -> StaticBody3D:
	var c: StaticBody3D = S_CHEST.new()
	c.name = chest_name
	c.position = pos
	c.set("amber", amber)
	c.set("heal", heal)
	c.set("label_text", label)
	if c.has_method("_build_visuals"):
		c.call("_build_visuals")
	elif c.has_method("_build"):
		c.call("_build")
	_add(parent, c)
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
	var b: AnimatableBody3D = S_PUSH_BOULDER.make(boulder_name, pos)
	_add(parent, b)
	return b


func _weapon_push_boulder(parent: Node, boulder_name: String, pos: Vector3, weapon: StringName, cells: int = 3, band_col: Color = Color(0.2, 0.8, 0.9)) -> AnimatableBody3D:
	var b: AnimatableBody3D = S_WEAPON_PUSH_BOULDER.make_boulder(boulder_name, pos, weapon, cells, band_col)
	_add(parent, b)
	return b


func _pressure_switch(parent: Node, switch_name: String, pos: Vector3, heavy: bool = false) -> Area3D:
	var s: Area3D = S_PRESSURE_SWITCH.new()
	s.name = switch_name
	s.position = pos
	s.set("heavy_only", heavy)
	_add(parent, s)

	var vis := MeshInstance3D.new()
	vis.name = "Plate"
	var bm := CylinderMesh.new()
	bm.top_radius = 1.0 if heavy else 0.8
	bm.bottom_radius = 1.1 if heavy else 0.9
	bm.height = 0.16
	vis.mesh = bm
	vis.position.y = 0.08
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.4, 0.5, 0.6) if heavy else Color(0.7, 0.6, 0.45)
	vis.material_override = m
	s.set("plate", vis)
	_add(s, vis)

	var cs := CollisionShape3D.new()
	cs.name = "CollisionShape3D"
	var shape := CylinderShape3D.new()
	shape.radius = 1.1 if heavy else 0.9
	shape.height = 0.4
	cs.shape = shape
	cs.position.y = 0.2
	_add(s, cs)

	return s


func _weapon_switch(parent: Node, switch_name: String, pos: Vector3, style: int, weapon: StringName, on_time: float = 0.0) -> StaticBody3D:
	var ws: StaticBody3D = S_WEAPON_SWITCH.new()
	ws.name = switch_name
	ws.position = pos
	ws.set("style", style)
	ws.set("weapon", weapon)
	ws.set("on_time", on_time)
	if ws.has_method("_build"):
		ws.call("_build")
	_add(parent, ws)
	return ws


func _weapon_obstacle(parent: Node, obs_name: String, pos: Vector3, kind: int, size: Vector3, yaw: float = 0.0) -> StaticBody3D:
	var o: StaticBody3D = S_WEAPON_OBSTACLE.new()
	o.name = obs_name
	o.position = pos
	o.rotation.y = yaw
	o.set("kind", kind)
	o.set("size", size)
	if o.has_method("_build"):
		o.call("_build")
	_add(parent, o)
	return o


func _hint_stone(parent: Node, stone_name: String, pos: Vector3, text: String) -> Area3D:
	var h: Area3D = S_HINT.new()
	h.name = stone_name
	h.position = pos
	h.set("text", text)
	_add(parent, h)

	var cs := CollisionShape3D.new()
	cs.name = "CollisionShape3D"
	var s := SphereShape3D.new()
	s.radius = 3.5
	cs.shape = s
	_add(h, cs)

	var vis := MeshInstance3D.new()
	vis.name = "StoneMesh"
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.25
	cyl.bottom_radius = 0.45
	cyl.height = 1.2
	vis.mesh = cyl
	vis.position.y = 0.6
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.4, 0.85, 0.65)
	mat.emission_enabled = true
	mat.emission = Color(0.3, 0.8, 0.6)
	mat.emission_energy_multiplier = 0.6
	vis.material_override = mat
	_add(h, vis)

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
