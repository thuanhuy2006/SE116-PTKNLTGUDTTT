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
const CHECKPOINT_SCENE := preload("res://assets/models/checkpoint/checkpoint.tscn")
const SUN_MOON_TOTEM_SCENE := preload("res://entities/objects/desert/sun_moon_totem.tscn")
const PYRAMID_TORCH_SCENE := preload("res://entities/objects/desert/pyramid_torch.tscn")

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
# B. 6 Đấu Trường Chiến Đấu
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
	# Phần thưởng Amber cluster
	_amber(a01, "AmberReward1", Vector3(-1.0, 0.4, 0.0), 5)
	_amber(a01, "AmberReward2", Vector3(1.0, 0.4, 0.0), 5)
	_amber(a01, "AmberReward3", Vector3(0.0, 0.4, 1.2), 5)

	# 2. Arena02_DunesCanyonAmbush ((-24, -10), radius 20m)
	var a02 := _arena(_arenas, "Arena02_DunesCanyonAmbush", BUILDER.p_at(-24.0, -10.0), 20.0, "Hẻm Núi Cát Đỏ")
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
	var a02_gate := _root_gate(_arenas, "CanyonRewardGate", BUILDER.p_at(-24.0, -18.0), 0.0, 4.0, 3.5, [], true, true)
	a02.set("reward_gates", [a02.get_path_to(a02_gate)])
	_chest(_arenas, "Chest_CanyonReward", BUILDER.p_at(-24.0, -21.0), 20, false, "Rương Hẻm Núi Cát")
	_amber(_arenas, "Amber_Canyon1", BUILDER.p_at(-22.0, -21.0), 5)
	_amber(_arenas, "Amber_Canyon2", BUILDER.p_at(-26.0, -21.0), 5)

	# 3. Arena03_OasisBanditCamp ((44, 54), TraiCuopOcDao)
	var a03 := _arena(_arenas, "Arena03_OasisBanditCamp", BUILDER.p_at(44.0, 54.0), 18.0, "Trại Cướp Ốc Đảo")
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
	var a03_gate := _root_gate(_arenas, "BanditVaultGate", BUILDER.p_at(52.0, 54.0), PI * 0.5, 4.0, 3.5, [], true, true)
	a03.set("reward_gates", [a03.get_path_to(a03_gate)])
	_chest(_arenas, "Chest_BanditVault", BUILDER.p_at(56.0, 54.0), 25, true, "Rương Trại Cướp")
	_seed(_arenas, "Seed_BanditCamp", BUILDER.p_at(56.0, 56.0))

	# 4. Arena04_TempleCourtyard ((14, -50), NuiDen approach)
	var a04 := _arena(_arenas, "Arena04_TempleCourtyard", BUILDER.p_at(14.0, -50.0), 18.0, "Tiền Sảnh Đền Cổ")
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
	var a04_gate := _root_gate(_arenas, "TempleApproachGate", BUILDER.p_at(14.0, -58.8), 0.0, 4.5, 3.6, [], true, true)
	a04.set("reward_gates", [a04.get_path_to(a04_gate)])

	# 5. Arena05_RuinsPlateau ((42, -4), CaoNguyenTanTich)
	var a05 := _arena(_arenas, "Arena05_RuinsPlateau", BUILDER.p_at(42.0, -4.0), 20.0, "Cao Nguyên Tàn Tích")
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
	var a05_gate := _root_gate(_arenas, "EastAvenueGate", BUILDER.p_at(58.0, -4.0), PI * 0.5, 4.5, 4.0, [], true, true)
	a05.set("reward_gates", [a05.get_path_to(a05_gate)])

	# 6. Arena06_PyramidSummitBoss ((114, -4) trên đỉnh Kim Tự Tháp y = 15.05m)
	# Tất cả quái và Goal nằm strictly trong [109..119] × [-9..+1] tại y = 15.05m!
	var a06 := _arena(_arenas, "Arena06_PyramidSummitBoss", Vector3(114.0, 15.0, -4.0), 9.0, "Đỉnh Kim Tự Tháp – Hộ Vệ Cổ Đại")
	var w1_06 := a06.get_node("Wave1")
	_enemy(w1_06, S_BEETLE, Vector3(-2.0, 0.05, -2.0), 0.0, false)
	_enemy(w1_06, S_BEETLE, Vector3(2.0, 0.05, -2.0), 0.0, false)
	_enemy(w1_06, S_WOLF, Vector3(-3.0, 0.05, 2.0), PI, false)
	_enemy(w1_06, S_WOLF, Vector3(3.0, 0.05, 2.0), PI, false)

	var w2_06 := a06.get_node("Wave2")
	_enemy(w2_06, S_WOLF, Vector3(-3.0, 0.05, -2.0), 0.0, false)
	_enemy(w2_06, S_WOLF, Vector3(3.0, 0.05, -2.0), 0.0, false)
	_enemy(w2_06, S_BOAR, Vector3(0.0, 0.05, 2.0), PI, false)
	_enemy(w2_06, S_SPIDER, Vector3(-2.0, 0.05, 0.0), 0.0, false)
	_enemy(w2_06, S_SPIDER, Vector3(2.0, 0.05, 0.0), 0.0, false)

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


# =====================================================================
# C. 3 Main-Path Desert Puzzles
# =====================================================================

func _build_main_puzzles() -> void:
	# 1. Puzzle01_VillageWellSwitch ((-72, 34) near DesertDryWell)
	var p01 := _group(_main_puzzles, "Puzzle01_VillageWellSwitch")
	p01.position = BUILDER.p_at(-72.0, 34.0)
	var boulder01 := _push_boulder(p01, "PushBoulder01", Vector3(4.0, 0.0, 0.0))
	var switch01 := _pressure_switch(p01, "WellSwitch", Vector3.ZERO, true)
	var gate01 := _root_gate(p01, "VillageSupplyGate", Vector3(-4.0, 0.0, 0.0), PI * 0.5, 3.5, 3.0, [switch01], true, true)
	_chest(p01, "Chest_VillageWell", Vector3(-8.0, 0.0, 0.0), 15, false, "Rương Giếng Làng")
	_seed(p01, "Seed_VillageWell", Vector3(-8.0, 0.0, 2.0))

	# 2. Puzzle02_WatchtowerLightBeam ((-22, 4) on ThapCanhCo, y = 9.0m)
	# Đặt trên phần sân phẳng phía Bắc/Đông của Tháp Canh (tháp chiếm x[-2.8..2.8], z[-2.8..2.8])
	var p02 := _group(_main_puzzles, "Puzzle02_WatchtowerLightBeam")
	p02.position = Vector3(-22.0, 9.0, 4.0)
	_day_night_zone(p02, "WatchtowerZone", Vector3.ZERO, Vector3(24.0, 16.0, 24.0), "Tháp Canh Cổ", false)

	# Trụ Nhật Nguyệt
	var totem02: Node3D = SUN_MOON_TOTEM_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	totem02.name = "WatchtowerTotem"
	totem02.position = Vector3(-4.5, 0.0, -1.5)
	_add(p02, totem02)

	# Gương SolarMirror phát tia (mặc định 0°, xoay 2 lần bằng đuôi -> 90° chiếu về Đông +X)
	var mirror02: Node3D = SOLAR_MIRROR_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	mirror02.name = "WatchtowerSolarMirror"
	mirror02.position = Vector3(-4.5, 0.0, -4.5)
	mirror02.set("is_emitter", true)
	mirror02.set("beam_angle_deg", 0.0)
	_add(p02, mirror02)

	# Obelisk nhận tia
	var obelisk02: Node3D = LIGHT_OBELISK_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	obelisk02.name = "WatchtowerObelisk"
	obelisk02.position = Vector3(4.5, 0.0, -4.5)
	obelisk02.set("require_night", false)
	obelisk02.set("latch_when_lit", true)
	_add(p02, obelisk02)

	# Cổng kho báu Tháp Canh
	var gate02 := _root_gate(p02, "WatchtowerCacheGate", Vector3(4.8, 0.0, -1.5), PI * 0.5, 3.5, 3.0, [obelisk02], true, true)
	_chest(p02, "Chest_Watchtower", Vector3(6.2, 0.0, 0.5), 20, false, "Rương Tháp Canh")
	_seed(p02, "Seed_Watchtower", Vector3(6.2, 0.0, 1.8))

	# 3. Puzzle03_TempleTorchHieroglyph ((14, -64) on DenCoSaThach, y = 13.0m)
	# Sân đền phẳng [-12..12] x [-10..12], tránh SandstoneTemple/BaseCol [-5.8..5.8] x [-4.8..4.8]
	var p03 := _group(_main_puzzles, "Puzzle03_TempleTorchHieroglyph")
	p03.position = Vector3(14.0, 13.0, -64.0)
	_day_night_zone(p03, "TempleZone", Vector3.ZERO, Vector3(32.0, 16.0, 32.0), "Đền Cổ Sa Thạch", false)

	# Trụ Nhật Nguyệt đền (cánh Đông)
	var totem03: Node3D = SUN_MOON_TOTEM_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	totem03.name = "TempleTotem"
	totem03.position = Vector3(8.5, 0.0, 6.0)
	_add(p03, totem03)

	# Trụ Phù Điêu HieroglyphDial (cánh Tây)
	var dial03: Node3D = HIEROGLYPH_DIAL_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	dial03.name = "TempleHieroglyphDial"
	dial03.position = Vector3(-7.5, 0.0, 2.0)
	dial03.set("current_face", 1)
	dial03.set("target_face", 0)
	_add(p03, dial03)

	# 2 Đuốc Kim Tự Tháp 2 bên bậc thềm phía Nam đền
	var torch1: Node3D = PYRAMID_TORCH_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	torch1.name = "TempleTorchLeft"
	torch1.position = Vector3(-5.0, 0.0, 5.5)
	_add(p03, torch1)

	var torch2: Node3D = PYRAMID_TORCH_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	torch2.name = "TempleTorchRight"
	torch2.position = Vector3(5.0, 0.0, 5.5)
	_add(p03, torch2)

	# Gương SolarMirror đền chiếu tia hướng Bắc (-Z, beam_angle_deg = 180.0) về TempleObelisk
	var mirror03: Node3D = SOLAR_MIRROR_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	mirror03.name = "TempleSolarMirror"
	mirror03.position = Vector3(8.5, 0.0, 3.0)
	mirror03.set("is_emitter", true)
	mirror03.set("beam_angle_deg", 180.0)
	_add(p03, mirror03)

	# Obelisk đền (cần ban đêm từ TempleTotem + tia sáng từ TempleSolarMirror)
	var obelisk03: Node3D = LIGHT_OBELISK_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	obelisk03.name = "TempleObelisk"
	obelisk03.position = Vector3(8.5, 0.0, -2.5)
	obelisk03.set("require_night", true)
	obelisk03.set("any_time", false)
	obelisk03.set("latch_when_lit", true)
	_add(p03, obelisk03)

	# Cổng Thần Điện (cánh Đông Bắc, tránh BaseCol và cầu thang Bắc x[-4..4])
	var gate03 := _root_gate(p03, "TempleSanctumGate", Vector3(8.5, 0.0, -5.0), 0.0, 4.0, 3.5, [dial03, obelisk03], true, true)
	_chest(p03, "Chest_TempleSanctum", Vector3(8.5, 0.0, -7.8), 35, true, "Di Vật Đền Cổ")
	_seed(p03, "Seed_TempleSanctum", Vector3(10.0, 0.0, -7.8))


# =====================================================================
# D. NW Locked Zone & 4 Weapon-Gated Secret Areas
# =====================================================================

func _build_secret_areas() -> void:
	# 1. NW Locked Zone (center (-90, -56), throat (-68, -32))
	var nw := _group(_secret_areas, "NWLockedZone")
	var nw_gate: Node3D = PURPLE_GATE_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	nw_gate.name = "NWGateFrame"
	nw_gate.position = BUILDER.p_at(-71.0, -35.0)
	nw_gate.rotation.y = PI * 0.25
	_add(nw, nw_gate)

	# Vật cản Búa chắn hẻm
	_weapon_obstacle(nw, "NWHammerObstacle", BUILDER.p_at(-71.0, -35.0), 0, Vector3(5.0, 3.0, 2.2), PI * 0.25)

	# Đống đá nổ BlastRockPile ở họng hẻm (-68, -32)
	var blast_pile: Node3D = S_BLAST_ROCK.new()
	blast_pile.name = "NWBlastRockPile"
	blast_pile.position = BUILDER.p_at(-68.0, -32.0)
	blast_pile.set("pile_size", Vector3(6.0, 3.2, 2.6))
	if blast_pile.has_method("_rebuild"):
		blast_pile.call("_rebuild")
	_add(nw, blast_pile)

	# Bên trong khu vực khóa (-90, -56)
	var nw_sanctuary := _group(nw, "Sanctuary")
	nw_sanctuary.position = BUILDER.p_at(-90.0, -56.0)
	_enemy(nw_sanctuary, S_WOLF, Vector3(-2.0, 0.05, 0.0), PI * 0.5, true)
	_enemy(nw_sanctuary, S_WOLF, Vector3(2.0, 0.05, 0.0), -PI * 0.5, true)
	_chest(nw_sanctuary, "Chest_NWLockedZone", Vector3(0.0, 0.0, -2.0), 30, true, "Kho Báu Vùng Khóa")
	_seed(nw_sanctuary, "Seed_NWLockedZone", Vector3(0.0, 0.0, 2.0))

	# 2. Secret01_HammerCliffGrotto ((-58, 72), SuonNuiNam)
	var s01 := _group(_secret_areas, "Secret01_HammerCliffGrotto")
	_weapon_obstacle(s01, "HammerSeal_S01", BUILDER.p_at(-56.0, 62.0), 0, Vector3(3.5, 3.0, 2.0))
	var s01_switch := _weapon_switch(s01, "HammerSwitch_S01", BUILDER.p_at(-57.0, 68.0), 1, &"Hammer", 0.0)
	_root_gate(s01, "Gate_S01", BUILDER.p_at(-57.0, 70.0), 0.0, 3.5, 3.0, [s01_switch], true, true)
	_chest(s01, "Chest_S01", BUILDER.p_at(-58.0, 73.0), 30, true, "Bí Mật Hang Búa")
	_seed(s01, "Seed_S01", BUILDER.p_at(-56.0, 73.0))

	# 3. Secret02_FanBuriedOasisVault ((-2, 24), west of HoOcDao)
	var s02 := _group(_secret_areas, "Secret02_FanBuriedOasisVault")
	# Đụn cát + rào cản Quạt
	var sand_pile02: Node3D = S_BLOWABLE_SAND.new()
	sand_pile02.name = "BlowableSand_S02"
	sand_pile02.position = BUILDER.p_at(-2.0, 19.5)
	if sand_pile02.has_method("_build_visuals"):
		sand_pile02.call("_build_visuals")
	_add(s02, sand_pile02)
	_weapon_obstacle(s02, "FanSeal_S02", BUILDER.p_at(-2.0, 21.5), 1, Vector3(3.5, 2.5, 2.0))

	# Đá đẩy bằng Quạt + công tắc
	_weapon_push_boulder(s02, "FanBoulder_S02", BUILDER.p_at(-2.0, 24.0), &"Fan", 3)
	var s02_switch := _pressure_switch(s02, "PressureSwitch_S02", BUILDER.p_at(-2.0, 28.0), true)
	_root_gate(s02, "Gate_S02", BUILDER.p_at(-2.0, 30.0), 0.0, 3.5, 3.0, [s02_switch], true, true)
	_chest(s02, "Chest_S02", BUILDER.p_at(-2.0, 33.0), 30, false, "Kho Báu Đụn Cát")
	_seed(s02, "Seed_S02", BUILDER.p_at(0.0, 33.0))

	# 4. Secret03_GunLakeTargetIsland ((-26, -78), đảo bắc của HoNui)
	var s03 := _group(_secret_areas, "Secret03_GunLakeTargetIsland")
	var s03_target := _weapon_switch(s03, "GunTarget_S03", BUILDER.p_at(-26.0, -74.0), 2, &"Gun", 0.0)
	_root_gate(s03, "Gate_S03", BUILDER.p_at(-26.0, -76.0), 0.0, 3.5, 3.0, [s03_target], true, true)
	_chest(s03, "Chest_S03", BUILDER.p_at(-26.0, -78.0), 35, false, "Kho Báu Hồ Núi")
	_seed(s03, "Seed_S03", BUILDER.p_at(-24.0, -78.0))

	# 5. Secret04_HammerAndFanRuinsCrypt ((40, -30), bắc CaoNguyenTanTich)
	var s04 := _group(_secret_areas, "Secret04_HammerAndFanRuinsCrypt")
	_weapon_obstacle(s04, "CrackedCryptSeal", BUILDER.p_at(40.0, -25.0), 0, Vector3(3.5, 3.0, 2.0))
	var sand_pile04: Node3D = S_BLOWABLE_SAND.new()
	sand_pile04.name = "BlowableSand_S04"
	sand_pile04.position = BUILDER.p_at(40.0, -28.0)
	if sand_pile04.has_method("_build_visuals"):
		sand_pile04.call("_build_visuals")
	_add(s04, sand_pile04)

	# Công tắc cối gió quạt Fan
	var s04_windmill := _weapon_switch(s04, "FanWindmill_S04", BUILDER.p_at(37.0, -30.0), 0, &"Fan", 15.0)

	# Thang máy LiftPlatform
	var lift: Node3D = S_LIFT.new()
	lift.name = "CryptLiftPlatform"
	lift.position = BUILDER.p_at(40.0, -30.0)
	_add(s04, lift)
	lift.set("source", lift.get_path_to(s04_windmill))
	lift.set("rise_height", 5.0)
	lift.set("requires_rider", true)

	# Bệ đứng nâng của thang máy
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

	# Bệ đá cao sandstone plinth bên cạnh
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

	# Rương và hạt trên đỉnh bệ cao
	_chest(s04, "Chest_S04", BUILDER.p_at(40.0, -34.0, 5.0), 50, true, "Kho Báu Lưỡng Khí")
	_seed(s04, "Seed_S04", BUILDER.p_at(42.0, -34.0, 5.0))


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
	_hint_stone(g, "Hint_Watchtower", BUILDER.p_at(-26.0, 4.0),
		"Tháp Canh Cổ: Đứng trên Trụ Nhật Nguyệt đổi Ngày/Đêm. Xoay Gương để dẫn tia sáng kích hoạt Thạch Trụ!")
	_hint_stone(g, "Hint_Avenue", BUILDER.p_at(66.0, -4.0),
		"Đại Cổng Kim Tự Tháp bị niêm phong. Cần giải cả 2 hố câu đố ray Quiz 1 (Bắc) và Quiz 2 (Nam) để mở cổng!")
	_hint_stone(g, "Hint_Crossroads", BUILDER.p_at(-14.0, 14.0),
		"Những hang đá nứt cần Búa, đụn cát cần Quạt, và công tắc mắt xa cần Súng. Hãy quay lại khi đã có đủ vũ khí!")
	_hint_stone(g, "Hint_Summit", Vector3(111.0, 15.05, -4.0),
		"Hộ Vệ Cổ Đại canh giữ cổng dịch chuyển đỉnh Kim Tự Tháp. Hạ gục toàn bộ hộ vệ để hoàn thành màn chơi!")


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


func _set_owner_recursive(node: Node, owner: Node) -> void:
	for c in node.get_children():
		if c.owner == null:
			c.owner = owner
		_set_owner_recursive(c, owner)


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
