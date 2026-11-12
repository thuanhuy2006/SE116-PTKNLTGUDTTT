class_name ForestMainBuilder
extends RefCounted

## Dựng màn RỪNG RẬM (bản map lớn v3 – thảo luận 11/2026) ra levels/forest/forest_main.tscn.
## Chạy bằng tools/build_forest_main.gd (File → Run). GHI ĐÈ file – đã chỉnh tay trong scene thì đừng chạy lại.
##
## TỌA ĐỘ: mọi số trong bảng dưới đây là MÉT thế giới (x: tây → đông, z: bắc → nam; camera nhìn từ phía nam),
## khớp với sơ đồ v3. Lưới ô 2 × 2 m: ô bắt đầu ở số chẵn, tâm ô ở số lẻ. Hình chữ nhật [x0, z0, x1, z1) không gồm mép cuối.
## Độ cao `h` tính theo ô (2 m): mặt đất y = 2h + 1. Tầng: −1 = h −2 (suối, hầm), 0 = h 0, 1 = h 2 (+4 m), 2 = h 4, 3 = h 6.
##
## Bố cục (trại ở giữa, các khu tỏa quanh, đường chính đi dần lên phía bắc):
##   1 Bìa rừng → chuông mở cổng rễ → 2 Bãi hoa ong (gò + 3 chuông → rương 1) → bậc lên ★ Trại (tầng 1)
##   → 3 Thung lũng (vành tầng 1, lòng suối tầng −1, kênh nước chia đôi: đá đẩy lên công tắc nâng bậc rễ,
##     lợn húc công tắc mở hốc rương 2, cầu mục ra đảo nhỏ, cối nước → bệ nâng về trại (T1) + mở cổng bắc trại)
##   → hành lang bắc → 4 Rừng trăng (khu ngày đêm: dây leo ban ngày lên gờ, nấm nhún ban đêm lên tán cây,
##     sói đêm canh rương 3 trên tán, gai ngày đêm đâm sói, chuông 3 tầng → bậc rễ ra trụ cao, hồ sen)
##   → cầu treo (gỗ lăn) → 5 Đấu trường tán cổ thụ (3 đợt) → cổng boss; lối tắt T3 nhảy xuống về trại.
##   Khu ẩn: H1 Hang gió lá (Quạt, tây khu 2), H2 Quần đảo vực (Súng, đông khu 3),
##           H3 Hầm rễ (Búa, tây khu 4, tầng −1), H4 Ngọn cổ thụ (Búa, đông đấu trường, tầng 3).
## Phần chưa làm (giai đoạn 2) để chỗ sẵn: sóc trộm (Marker3D tuyến chạy), lồng đom đóm + sương đêm,
## thử thách "Mưa ong", thợ rèn (mô hình tạm), câu đố bên trong khu ẩn.

const OUTPUT := "res://levels/forest/forest_main.tscn"
const TERRAIN_LIB := "res://assets/meshlib/forest_ground_library.meshlib"  ## bản sao forest_library có lớp rêu / đất / lá (tools/build_forest_ground_library.gd)
const PLAYER_SCENE := "res://entities/player_3d/foxy_3d.tscn"
const TREE_SCENE := "res://entities/objects/trees/forest_tree.tscn"
const LOTUS_LEAF_SCENE := "res://assets/models/jungle/lotusleaf/lotus_leaf.tscn"
const ROPE_BRIDGE_SCENE := "res://entities/objects/desert/ancient_rope_bridge.tscn"
const ROOT_STEP_SCENE := "res://components/puzzle/root_step.tscn"
const WATERFALL_SCENE := "res://entities/objects/water/waterfall.tscn"
const RIVER_SCENE := "res://entities/objects/water/river_water.tscn"
const BEDO_SCENE := "res://assets/models/jungle/wood/wood.tscn"
const CHECKPOINT_MODEL := "res://assets/models/checkpoint/checkpoint.tscn"
const SWITCH_MODEL := "res://assets/models/button/tele_platform.tscn"
const BUSH_MESH := "res://assets/models/jungle/bush/tree.tres"

const S_LEVEL := "res://scripts/level.gd"
const S_CYCLE := "res://scripts/day_night_cylce.gd"
const S_CHECKPOINT := "res://components/checkpoint.gd"
const S_KILL := "res://components/kill_zone.gd"
const S_GOAL := "res://components/level_goal.gd"
const S_HINT := "res://components/puzzle/hint_stone.gd"
const S_ZONE := "res://components/day_night_zone.gd"
const S_NIGHT := "res://components/night_spawner.gd"
const S_ARENA := "res://components/arena_encounter.gd"
const S_FIREFLY := "res://components/fireflies.gd"
const S_DNBLOCK := "res://components/puzzle/day_night_block.gd"
const S_GATE := "res://components/puzzle/root_gate.gd"
const S_SWITCH := "res://components/puzzle/pressure_switch.gd"
const S_BELL := "res://components/puzzle/bell.gd"
const S_BELLS := "res://components/puzzle/bell_puzzle.gd"
const S_WHEEL := "res://components/puzzle/water_wheel.gd"
const S_LIFT := "res://components/puzzle/lift_platform.gd"
const S_HEDGEGATE := "res://components/puzzle/hedge_gate.gd"
const S_CUTVINE := "res://components/puzzle/cuttable_vine.gd"
const S_OBSTACLE := "res://components/puzzle/weapon_obstacle.gd"
const S_LOG := "res://components/puzzle/choppable_log.gd"
const S_ROLLING := "res://components/hazards/rolling_log_spawner.gd"
const S_HUD := "res://ui/jungle_hud.gd"
const S_CHEST := "res://components/pickups/treasure_chest.gd"
const S_AMBER := "res://components/pickups/amber_pickup.gd"
const S_FOG := "res://components/puzzle/night_fog.gd"
const S_LANTERN := "res://components/puzzle/firefly_lantern.gd"
const S_BEE_RAIN := "res://components/challenges/bee_rain_challenge.gd"
const S_WSWITCH := "res://components/puzzle/weapon_switch.gd"
const S_SBELL := "res://components/puzzle/shootable_bell.gd"
const S_SQUIRREL := "res://entities/npc/squirrel/squirrel_thief.gd"
const S_RABBIT := "res://entities/enemies/forest/rabbit.gd"
const S_BEE := "res://entities/enemies/forest/bee.gd"
const S_BOAR := "res://entities/enemies/forest/boar.gd"
const S_BEETLE := "res://entities/enemies/forest/armored_beetle.gd"
const S_WOLF := "res://entities/enemies/forest/night_wolf.gd"
const S_SPIDER := "res://entities/enemies/forest/spider.gd"
const S_SHRINE := "res://components/puzzle/sun_moon_shrine.gd"
const S_CLEAR := "res://components/puzzle/enemy_clear_source.gd"
const SPIDER_HINT := "Nhện rừng rung người là sắp phun tơ – trúng tơ thì chạy chậm. Né sang ngang, hoặc lướt áp sát mà chém!"

const CELL := 2.0
## Gốc lưới: ô (0, 0) bắt đầu ở mét (−OX, −OZ)
const OX := 40
const OZ := 16
const W := 138
const D := 92
const BASE_LEVEL := -5
const RAVINE_H := -5
## Cây rừng: forest_tree.tscn (có va chạm sẵn, chỉnh tay được trong editor). Mật độ giảm dần theo khoảng cách (ô)
## tới chỗ đi được: vành 1 kín (chặn lối), vành 2 một cây / 2 × 2 ô, vành 3–5 một cây / 3 × 3 ô,
## vành 6–TREE_VIEW một cây / 4 × 4 ô (cây to che nền). Xa hơn TREE_VIEW (ngoài tầm camera) không trồng.
const TREE_VIEW := 8
## Xác suất giữ cây theo khoảng cách (ô) tới lối đi: chỉ số = khoảng cách (0–1 luôn giữ)
const TREE_KEEP := [1.0, 1.0, 0.8, 0.6, 0.55, 0.5, 0.42, 0.36, 0.3]

## [tên, x0, z0, x1, z1, h] – mặt bằng đi được (m). Thứ tự quan trọng: vùng sau ghi đè vùng trước.
const AREAS := [
	# 1 Bìa rừng (52×40) + hốc bí mật sau vách bụi giả + gờ thấp
	["Z1", 10, 118, 62, 158, 0],
	["Z1_Nook", 2, 138, 10, 146, 0],
	["Z1_Ledge", 46, 142, 58, 152, 1],
	["C12", 30, 112, 42, 120, 0],
	# 2 Bãi hoa ong (62×42) + gò tầng 1 + hốc rương 1
	["Z2", 8, 72, 70, 114, 0],
	["Z2_Go", 44, 88, 66, 104, 2],
	["Z2_Nook", 66, 92, 70, 98, 2],
	["C2H", 70, 84, 76, 92, 0],
	# ★ Trại (38×34, tầng 1)
	["Hub", 80, 68, 118, 102, 2],
	["CH3", 118, 88, 124, 96, 2],
	["T3", 114, 62, 126, 68, 2],
	# 3 Thung lũng (70×62): vành tầng 1 (tây, bắc, đông – không có vành nam), lòng suối tầng −1 (52×44),
	# hang rương 2 khoét vào vách bắc (có mái đá, xem ROOFS)
	["Z3_Rim", 124, 86, 194, 148, 2],
	["Z3_Suoi", 132, 104, 184, 148, -2],
	["Z3_Cave", 174, 98, 180, 104, -2],
	# Lòng suối trên vành (đỉnh thác) trũng 2 m – 2 bờ cao hơn mặt nước, đứng mép bờ không chạm nước
	["Z3_RiverBed", 158, 86, 170, 104, 1],
	# Hành lang bắc
	["Corr", 94, 30, 106, 68, 2],
	# 4 Rừng trăng (66×56): nền tầng 0, gờ tầng 1, tán cây tầng 2, trụ cao (rương phụ)
	["Z4", 10, 8, 76, 64, 0],
	["CorrW", 72, 24, 106, 36, 2],
	["Z4_Ledge", 14, 12, 48, 34, 2],
	# Hõm cuối mê cung khoét vào gờ (đền Nhật Nguyệt + dây leo lên gờ)
	["Z4_Nook", 14, 28, 24, 34, 0],
	["Z4_Canopy", 48, 10, 72, 30, 4],
	["Z4_Pillar", 56, 40, 62, 46, 4],
	# 5 Đấu trường tán cổ thụ (78×56, tầng 2) + cổng boss
	["Z5", 118, 6, 196, 62, 4],
	["Boss", 150, -10, 164, 6, 4],
	# Khu ẩn
	["H1", -36, 72, 0, 112, 0],
	["H1_Pit", -30, 76, -14, 90, -2],
	["H1_Ledge", -36, 100, -26, 112, 2],
	["CH1", 0, 88, 8, 96, 0],
	["H2a", 206, 104, 214, 140, 2],
	["H2b", 226, 106, 236, 130, 2],
	# H3: 3 phòng hầm nối bằng 2 hành lang ngắn
	["H3_R1", -6, 14, 4, 36, -2],
	["H3_C1", -10, 22, -6, 28, -2],
	["H3_R2", -24, 10, -10, 40, -2],
	["H3_C2", -28, 22, -24, 28, -2],
	["H3_R3", -36, 12, -28, 38, -2],
	["H3_In", 4, 24, 8, 30, -2],
	["CH3b", 8, 24, 10, 30, 0],
	# H4: sân ngọn cây + điện thờ phía bắc (cổng rễ mở bởi 3 cọc)
	["H4", 200, 16, 230, 34, 6],
	["H4_C", 218, 12, 222, 16, 6],
	["H4_Shrine", 212, 2, 228, 12, 6],
]

## [x0, z0, x1, z1] – vực (rơi xuống = về checkpoint)
const RAVINES := [
	[158, 104, 170, 136],   # kênh nước chia đôi lòng suối (lòng nước rộng ~10 m – không nhảy qua được)
	[154, 136, 172, 148],   # hồ cuối kênh
	[72, 10, 118, 22],      # vực dưới cầu treo
	[194, 100, 206, 144],   # vực giữa vành thung lũng và quần đảo H2 (lòng vực ~10 m – không nhảy qua được)
	[214, 104, 226, 140],
]

## Đảo trong vực: [x0, z0, x1, z1, h]
const ISLANDS := [
	[162, 140, 166, 144, -2],   # đảo nhỏ cuối kênh (cầu mục)
	[158, 104, 166, 106, -2],   # hốc sau thác (chân thác, sau màn nước)
]

## Bậc thang: [x0, z0, x1, z1, hướng đi lên "N" | "S" | "E" | "W", h thấp nhất]
## Mỗi hàng bậc lên 1 ô (2 m); tầng cách 4 m = 2 hàng.
const STAIRS := [
	[50, 104, 56, 108, "N", 0],     # lên gò bãi hoa ong
	[76, 84, 80, 92, "E", 0],       # lên trại
	[140, 96, 146, 104, "N", -2],   # vành thung lũng ↔ lòng suối (4 hàng)
	[68, 30, 72, 36, "E", 0],       # hành lang tây ↔ nền Rừng trăng
	[4, 24, 8, 30, "E", -2],        # Rừng trăng ↔ hầm rễ H3
	[196, 14, 200, 22, "E", 4],     # đấu trường ↔ ngọn cổ thụ H4
	[-14, 80, -10, 86, "E", -2],    # hố trong hang H1
]

## Nền dưới cây đặt tay (ghi đè độ cao loang): [x0, z0, x1, z1, h]. Ô trong đây vẫn là ô cây (không đi được).
const TREE_GROUND := [
	# Bờ nam thung lũng: thấp bằng lòng suối (không còn vách cao che camera), chỉ có 1 hàng bụi thấp chắn ở mép
	[124, 148, 196, 158, -2],
	# Cao nguyên rừng phía sau bờ nam (vách mới lùi ra z 158 – sau lưng camera)
	[118, 158, 200, 168, 2],
]
## Vùng đi được loang độ cao cho ô cây xung quanh theo độ cao khác độ cao của nó: tên vùng → độ cao loang
## (lòng suối trũng: hàng cây đầu nguồn vẫn ở tầng vành)
const NO_FLOOD := {"Z3_RiverBed": 2}
## Vùng không trồng cây khi dựng (bờ nam thung lũng – chỉ có hàng bụi chắn do _zone3 đặt)
const NO_TREES := [[124, 148, 196, 158]]
## Mái đá trên hang (ô nền thấp nhưng có nắp ở độ cao h – đi trên mái được): [x0, z0, x1, z1, h]
const ROOFS := [[174, 98, 180, 104, 2]]

## Tâm ô có cây đứng giữa bãi (cột cho Lợn rừng đâm) – tọa độ m (số lẻ)
## Mê cung bụi cây trong sương (Rừng trăng): lưới 6 × 4 ô lớn, mỗi ô lớn 6 m (lối 4 m + vách bụi 2 m)
## Hạt 4412: đường giải 16 ô lớn, 14 lần rẽ, 7 ngõ cụt (chọn bằng cách thử hạt)
const MAZE_X0 := 12
const MAZE_Z0 := 40
const MAZE_COLS := 6
const MAZE_ROWS := 4
const MAZE_ENTRY_ROW := 2    # cửa vào ở vách ĐÔNG, hàng này
const MAZE_EXIT_COL := 0     # cửa ra ở vách BẮC, cột này
const MAZE_SEED := 4412
## Vùng sương đêm phủ mê cung (cũng là vùng khóa đổi giờ): x0, z0, x1, z1 (m)
const MAZE_FOG_RECT := Vector4(10, 38, 50, 64)
## Chuông tầng nền (chuông 3 tầng) – dải hõm cuối mê cung
const BELL_TIER0_POS := Vector3(42, 0, 36.5)
const Z4_NOTE := "4 · RỪNG TRĂNG (66×56) – khu ngày đêm · nền / gờ / tán cây · đổi giờ tốn 1 nấc (nạp ở đền)"
const Z4_HINT := "Rừng trăng: đứng lên Đền Nhật Nguyệt để nạp năng lượng rồi bấm Q đổi ngày / đêm. Mỗi lần nạp chỉ đổi được 1 lần."
## Hõm cuối mê cung bị bịt phía đông (chỉ vào được qua mê cung / nhảy từ gờ xuống): ô cây (m, tâm ô)
const MAZE_POCKET_WALL := [[49, 33], [49, 35], [49, 37]]

const PILLAR_TREES := [
	[25, 97], [37, 79],
	[147, 127], [173, 115], [179, 125], [175, 135],
]

## Chiều cao tường bụi làm cổng (thấp để không che Foxy khi đứng phía bắc cổng)
const GATE_HEDGE_H := 3.0

const STAIR_ROT := {"N": 0, "S": 10, "E": 22, "W": 16}
const WALL_ROT := {"south": 0, "north": 10, "west": 22, "east": 16}
const CORNER_ROT := {Vector2i(1, 1): 0, Vector2i(-1, 1): 22, Vector2i(-1, -1): 10, Vector2i(1, -1): 16}
const DIRS := {"south": Vector2i(0, 1), "north": Vector2i(0, -1), "west": Vector2i(-1, 0), "east": Vector2i(1, 0)}

const K_GROUND := 0
const K_TREE := 1
const K_RAVINE := 2
const K_STAIR := 3

var _kind := {}
var _h := {}
var _stair_dir := {}
## Ô có mái (hang): ô → độ cao mái
var _roof := {}
var _no_flood := {}
var _maze_cells := {}
var _maze_path: Array[Vector2i] = []
## Cạnh mở giữa 2 ô lớn của mê cung (key _edge_key)
var _maze_open := {}
var _rng := RandomNumberGenerator.new()
var _terrain: GridMap
var _terrain2: GridMap
var _lib: MeshLibrary
var _root: Node3D
var _gp: Node3D
var _notes: Node3D
var _mats := {}
var tree_count := 0


func build(output := OUTPUT) -> Error:
	_rng.seed = 2611
	_parse()
	_root = Node3D.new()
	_root.name = "ForestMain"
	_root.set_script(load(S_LEVEL))
	_build_environment()
	_build_terrain()
	_build_trees()
	_build_water()
	_gp = _group(_root, "Gameplay")
	_notes = _group(_root, "EditorNotes")
	_build_checkpoints()
	_zone1()
	_zone2()
	_hub()
	_zone3()
	_corridor()
	_zone4()
	_bridge()
	_zone5()
	_hidden_areas()
	_squirrel_routes()
	_decor()

	var hud := CanvasLayer.new()
	hud.name = "HUD"
	hud.set_script(load(S_HUD))
	_add(_root, hud)

	var spawn := Marker3D.new()
	spawn.name = "SpawnPoint"
	spawn.position = _p(37, 153, 0.3)
	_add(_gp, spawn)
	var player: Node3D = load(PLAYER_SCENE).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	player.name = "Player"
	player.position = spawn.position
	player.set("max_health", 20)
	_add(_root, player)
	_root.set("player", player)
	_root.set("spawn_point", spawn)

	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output.get_base_dir()))
	var packed := PackedScene.new()
	var err := packed.pack(_root)
	if err == OK:
		err = ResourceSaver.save(packed, output)
	_root.free()
	if err != OK:
		push_error("Lưu %s thất bại: %s" % [output, error_string(err)])
		return err
	print("Đã dựng %s (%d cây forest_tree)" % [output, tree_count])
	return OK


# =====================================================================
# Bản đồ ô
# =====================================================================

## Mét → chỉ số ô
func _cell(mx: float, mz: float) -> Vector2i:
	return Vector2i(floori((mx + OX) / CELL), floori((mz + OZ) / CELL))


func _rect_cells(x0: int, z0: int, x1: int, z1: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var a := _cell(x0, z0)
	var b := _cell(x1 - 0.01, z1 - 0.01)
	for z in range(a.y, b.y + 1):
		for x in range(a.x, b.x + 1):
			out.append(Vector2i(x, z))
	return out


func _parse() -> void:
	for z in D:
		for x in W:
			_kind[Vector2i(x, z)] = K_TREE
	for a in AREAS:
		for c in _rect_cells(a[1], a[2], a[3], a[4]):
			_kind[c] = K_GROUND
			_h[c] = a[5]
			if NO_FLOOD.has(a[0]):
				_no_flood[c] = NO_FLOOD[a[0]]
			else:
				_no_flood.erase(c)
	for r in RAVINES:
		for c in _rect_cells(r[0], r[1], r[2], r[3]):
			_kind[c] = K_RAVINE
			_h[c] = RAVINE_H
	for r in ISLANDS:
		for c in _rect_cells(r[0], r[1], r[2], r[3]):
			_kind[c] = K_GROUND
			_h[c] = r[4]
	for s in STAIRS:
		var cells := _rect_cells(s[0], s[1], s[2], s[3])
		var a := _cell(s[0], s[1])
		var b := _cell(s[2] - 0.01, s[3] - 0.01)
		for c in cells:
			var i := 0
			match s[4]:
				"N": i = b.y - c.y
				"S": i = c.y - a.y
				"E": i = c.x - a.x
				"W": i = b.x - c.x
			_kind[c] = K_STAIR
			_h[c] = s[5] + i
			_stair_dir[c] = s[4]
	for t in PILLAR_TREES:
		_kind[_cell(t[0], t[1])] = K_TREE
	_build_maze_cells()
	# Nền dưới cây = độ cao ô đi được gần nhất (loang)
	var q: Array[Vector2i] = []
	for c in _kind:
		if _h.has(c) and _kind[c] != K_RAVINE and _kind[c] != K_TREE:
			q.append(c)
	var i := 0
	while i < q.size():
		var c: Vector2i = q[i]
		i += 1
		for dd: Vector2i in DIRS.values():
			var n := c + dd
			if _kind.get(n, -1) == K_TREE and not _h.has(n):
				_h[n] = int(_no_flood.get(c, _h[c])) + (1 if _kind[c] == K_STAIR else 0)
				q.append(n)
	for c in _kind:
		if not _h.has(c):
			_h[c] = 0
	for r in TREE_GROUND:
		for c in _rect_cells(r[0], r[1], r[2], r[3]):
			if _kind.get(c, K_TREE) == K_TREE:
				_h[c] = r[4]
	for r in ROOFS:
		for c in _rect_cells(r[0], r[1], r[2], r[3]):
			_roof[c] = r[4]


## Sinh mê cung (DFS, hạt cố định) → các ô vách thành cây bụi; lưu lời giải (ô lớn) cho đom đóm / sóc
func _build_maze_cells() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = MAZE_SEED
	var open := {}   # cạnh mở giữa 2 ô lớn: key "c1,r1|c2,r2"
	var seen := {}
	var stack: Array[Vector2i] = [Vector2i(MAZE_COLS - 1, MAZE_ENTRY_ROW)]
	seen[stack[0]] = true
	while not stack.is_empty():
		var cur: Vector2i = stack[-1]
		var nbs: Array[Vector2i] = []
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = cur + d
			if n.x >= 0 and n.y >= 0 and n.x < MAZE_COLS and n.y < MAZE_ROWS and not seen.has(n):
				nbs.append(n)
		if nbs.is_empty():
			stack.pop_back()
			continue
		var nx: Vector2i = nbs[rng.randi_range(0, nbs.size() - 1)]
		open[_edge_key(cur, nx)] = true
		seen[nx] = true
		stack.append(nx)
	_maze_open = open
	# Ô vách: vách đông / nam của mỗi ô lớn + vách tây, bắc bao ngoài
	var walls := {}
	for r in MAZE_ROWS:
		for c in MAZE_COLS:
			var x0 := MAZE_X0 + c * 6
			var z0 := MAZE_Z0 + r * 6
			walls[_cell(x0 + 5, z0 + 5)] = true
			for k in [1, 3]:
				if c == MAZE_COLS - 1 or not open.has(_edge_key(Vector2i(c, r), Vector2i(c + 1, r))):
					if not (c == MAZE_COLS - 1 and r == MAZE_ENTRY_ROW):
						walls[_cell(x0 + 5, z0 + k)] = true
				if r == MAZE_ROWS - 1 or not open.has(_edge_key(Vector2i(c, r), Vector2i(c, r + 1))):
					walls[_cell(x0 + k, z0 + 5)] = true
	for r in MAZE_ROWS:
		for k in [1, 3, 5]:
			walls[_cell(MAZE_X0 - 1, MAZE_Z0 + r * 6 + k)] = true
	walls[_cell(MAZE_X0 - 1, MAZE_Z0 - 1)] = true
	for c in MAZE_COLS:
		for k in [1, 3, 5]:
			if not (c == MAZE_EXIT_COL and k != 5):
				walls[_cell(MAZE_X0 + c * 6 + k, MAZE_Z0 - 1)] = true
	for pw in MAZE_POCKET_WALL:
		walls[_cell(pw[0], pw[1])] = true
	for w in walls:
		_kind[w] = K_TREE
		_maze_cells[w] = true
	# Lời giải: BFS từ cửa vào tới ô cửa ra
	var start := Vector2i(MAZE_COLS - 1, MAZE_ENTRY_ROW)
	var goal := Vector2i(MAZE_EXIT_COL, 0)
	var prev := {start: start}
	var q: Array[Vector2i] = [start]
	while not q.is_empty():
		var cur: Vector2i = q.pop_front()
		if cur == goal:
			break
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = cur + d
			if open.has(_edge_key(cur, n)) and not prev.has(n):
				prev[n] = cur
				q.append(n)
	var cur2 := goal
	_maze_path = [cur2]
	while cur2 != start:
		cur2 = prev[cur2]
		_maze_path.push_front(cur2)


## Ngõ cụt của mê cung (ô lớn chỉ có 1 cạnh mở, không phải ô vào / ra), xếp theo khoảng cách xa đường giải
func _maze_dead_ends() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var start := Vector2i(MAZE_COLS - 1, MAZE_ENTRY_ROW)
	var goal := Vector2i(MAZE_EXIT_COL, 0)
	for r in MAZE_ROWS:
		for c in MAZE_COLS:
			var m := Vector2i(c, r)
			if m == start or m == goal:
				continue
			var deg := 0
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				if _maze_open.has(_edge_key(m, m + d)):
					deg += 1
			if deg == 1:
				out.append(m)
	var far := func(m: Vector2i) -> int:
		var best := 99
		for p in _maze_path:
			best = mini(best, absi(p.x - m.x) + absi(p.y - m.y))
		return best
	out.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		var fa: int = far.call(a)
		var fb: int = far.call(b)
		return fa > fb or (fa == fb and (a.y < b.y or (a.y == b.y and a.x < b.x))))
	return out


## Đền Nhật Nguyệt (SunMoonShrine) – đứng lên để nạp năng lượng đổi ngày đêm; bậc thang quay về +Z cục bộ
func _shrine(parent: Node, n: String, pos: Vector3, yaw: float, radius := 1.8) -> Node3D:
	var sh: Node3D = load(S_SHRINE).new()
	sh.name = n
	sh.position = pos - _offset(parent)
	sh.rotation.y = yaw
	sh.set("radius", radius)
	_add(parent, sh)
	_note_at(pos + Vector3(0, 3.2, 0), "Đền Nhật Nguyệt (nạp đổi ngày đêm)")
	return sh


func _edge_key(a: Vector2i, b: Vector2i) -> String:
	var lo := a if (a.x < b.x or (a.x == b.x and a.y < b.y)) else b
	var hi := b if lo == a else a
	return "%d,%d|%d,%d" % [lo.x, lo.y, hi.x, hi.y]


## Lời giải mê cung thành điểm thế giới: ngoài cửa đông → tâm các ô lớn → cửa bắc → ra ngoài
func _maze_world_path() -> PackedVector3Array:
	var pts := PackedVector3Array()
	pts.append(_p(MAZE_X0 + MAZE_COLS * 6 + 3, MAZE_Z0 + MAZE_ENTRY_ROW * 6 + 2))
	for m in _maze_path:
		pts.append(_p(MAZE_X0 + m.x * 6 + 2, MAZE_Z0 + m.y * 6 + 2))
	pts.append(_p(MAZE_X0 + MAZE_EXIT_COL * 6 + 2, MAZE_Z0 - 3))
	return pts


func _walkable(c: Vector2i) -> bool:
	var k: int = _kind.get(c, K_TREE)
	return k == K_GROUND or k == K_STAIR


func _height(c: Vector2i) -> int:
	return _h[c] if _h.has(c) else BASE_LEVEL - 1


func _y(h: int) -> float:
	return h * CELL + 1.0


## Điểm thế giới (m) trên mặt đất ô chứa nó (+dy)
func _p(mx: float, mz: float, dy := 0.0) -> Vector3:
	var h: int = _h.get(_cell(mx, mz), 0)
	return Vector3(mx, _y(h) + dy, mz)


# =====================================================================
# Địa hình (GridMap forest_library)
# =====================================================================

func _build_terrain() -> void:
	_lib = load(TERRAIN_LIB)
	_terrain = _new_gridmap("Terrain")
	_terrain2 = _new_gridmap("TerrainInnerWalls")
	for c: Vector2i in _stair_dir:
		var item := "stair_small_left" if (c.x + c.y) % 2 == 0 else "stair_small_right"
		_set_cell(_terrain, Vector3i(c.x, _h[c] + 1, c.y), item, STAIR_ROT[_stair_dir[c]], true)
	for c: Vector2i in _kind:
		var floor_item := _pick(["floor_ground_0", "floor_ground_1", "floor_ground_2", "floor_ground_3"], [70, 10, 10, 10])
		_set_cell(_terrain, Vector3i(c.x, _h[c], c.y), floor_item, 0, true)
	for c: Vector2i in _kind:
		_walls(c, _h[c])
	for c: Vector2i in _kind:
		_corners(c, _h[c])
	_build_roofs()
	var under := MeshInstance3D.new()
	under.name = "Underground"
	under.mesh = _box(Vector3(W * CELL + 80, 1, D * CELL + 80))
	under.material_override = _mat("underground", Color(0.12, 0.2, 0.16))
	under.position = Vector3(W - OX, BASE_LEVEL * CELL - 1.0, D - OZ)
	_add(_root, under)


## Mái hang: nền đặt trong GridMap riêng (TerrainRoof) ở độ cao mái – ô bên dưới vẫn là nền hang + vách
func _build_roofs() -> void:
	if _roof.is_empty():
		return
	var g := _new_gridmap("TerrainRoof")
	for c: Vector2i in _roof:
		_set_cell(g, Vector3i(c.x, _roof[c], c.y), "floor_ground_0", 0, true)


func _new_gridmap(n: String) -> GridMap:
	var g := GridMap.new()
	g.name = n
	g.mesh_library = _lib
	g.cell_size = Vector3(CELL, CELL, CELL)
	g.cell_center_y = false
	g.position = Vector3(-OX, 0, -OZ)
	_add(_root, g)
	return g


func _walls(c: Vector2i, h: int) -> void:
	for dn in DIRS:
		var d: Vector2i = DIRS[dn]
		var nc := c + d
		var n := _height(nc)
		if n >= h:
			continue
		var bottom := maxi(n + 1, BASE_LEVEL)
		for y in range(h, bottom - 1, -1):
			var pos := Vector3i(nc.x, y, nc.y)
			var item := _piece(y, h, bottom)
			if _terrain.get_cell_item(pos) == GridMap.INVALID_CELL_ITEM:
				_set_cell(_terrain, pos, item, WALL_ROT[dn])
			elif _kind.get(nc, -1) == K_STAIR and y == _h[nc] + 1:
				continue
			else:
				_set_cell(_terrain2, pos, item, WALL_ROT[dn])


func _corners(c: Vector2i, h: int) -> void:
	for d: Vector2i in CORNER_ROT:
		var a := _height(c + Vector2i(d.x, 0))
		var b := _height(c + Vector2i(0, d.y))
		var e := _height(c + d)
		if a >= h or b >= h or e >= h:
			continue
		var bottom := maxi(maxi(a, maxi(b, e)) + 1, BASE_LEVEL)
		for y in range(h, bottom - 1, -1):
			_set_cell(_terrain, Vector3i(c.x + d.x, y, c.y + d.y), _piece(y, h, bottom) + "_corner", CORNER_ROT[d])


func _piece(y: int, top: int, bottom: int) -> String:
	if top == bottom:
		return "wall_small"
	if y == top:
		return "wall_top"
	if y == bottom:
		return "wall_bottom"
	return "wall_medium"


func _set_cell(g: GridMap, pos: Vector3i, item: String, rot: int, replace := false) -> void:
	var id := _lib.find_item_by_name(item)
	if id < 0:
		return
	if not replace and g.get_cell_item(pos) != GridMap.INVALID_CELL_ITEM:
		return
	g.set_cell_item(pos, id, rot)


func _pick(items: Array, weights: Array) -> String:
	var total := 0
	for w in weights:
		total += w
	var r := _rng.randi_range(0, total - 1)
	for i in items.size():
		r -= weights[i]
		if r < 0:
			return items[i]
	return items[0]


# =====================================================================
# Cây rừng (forest_tree.tscn) – kín sát lối đi, thưa dần ra xa
# =====================================================================

func _build_trees() -> void:
	var forest := _group(_root, "Forest")
	var scene: PackedScene = load(TREE_SCENE)
	var cells: Array[Vector2i] = []
	var no_tree := {}
	for r in NO_TREES:
		for c in _rect_cells(r[0], r[1], r[2], r[3]):
			no_tree[c] = true
	for c: Vector2i in _kind:
		if _kind[c] != K_TREE or no_tree.has(c):
			continue
		if _maze_cells.has(c):
			cells.append(c)
			continue
		var d := _walk_dist(c, TREE_VIEW)
		# Rải ngẫu nhiên (không theo lưới): xác suất giữ cây giảm dần theo khoảng cách tới lối đi
		var keep := false
		if d <= 1:
			keep = true
		elif d <= TREE_VIEW:
			keep = _cell_rand(c) < TREE_KEEP[mini(d, TREE_KEEP.size() - 1)]
		if keep:
			cells.append(c)
	cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or (a.y == b.y and a.x < b.x))
	for c in cells:
		var t: Node3D = scene.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
		t.name = "Tree_%d_%d" % [c.x, c.y]
		t.position = Vector3(c.x * CELL + 1 - OX, _y(_h[c]), c.y * CELL + 1 - OZ)
		var sz: int = _tree_size(c)
		# Vách mê cung: bụi thấp (1,3 m) – không che Foxy, nhìn thấy đỉnh vách trong sương
		if _maze_cells.has(c):
			sz = 0
		# Cây thưa ở xa: dùng cỡ to để tán che kín nền
		if _walk_dist(c, 2) > 2 and sz >= 3:
			sz = 4
		t.set("size", sz)
		# Cây sau hàng thứ nhất Foxy / quái không chạm tới được → tắt vật lý (bỏ khỏi physics server) cho nhẹ
		if _walk_dist(c, 1) > 1:
			t.process_mode = Node.PROCESS_MODE_DISABLED
		_add(forest, t)
	tree_count = cells.size()


func _mm(parent: Node, n: String, mesh: Mesh, mat: Material, xforms: Array, shadow: bool) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = n
	mmi.multimesh = mm
	if mat:
		mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add(parent, mmi)


## Số ngẫu nhiên 0..1 cố định theo ô (dựng lại vẫn ra cùng kết quả)
func _cell_rand(c: Vector2i) -> float:
	var h := hash(Vector2i(c.x * 7919 + 13, c.y * 104729 + 7))
	return float(posmod(h, 10007)) / 10007.0


## Khoảng cách (Chebyshev, ô) tới ô đi được gần nhất, tối đa r (r + 1 = không có)
func _walk_dist(c: Vector2i, r: int) -> int:
	var best := r + 1
	for dz in range(-r, r + 1):
		for dx in range(-r, r + 1):
			if _walkable(c + Vector2i(dx, dz)):
				best = mini(best, maxi(absi(dx), absi(dz)))
	return best


## 0 BUSH, 1 SMALL, 2 MEDIUM, 3 NORMAL, 4 TALL (enum ForestTree.Size).
## Camera nhìn từ phía nam: cây phía nam lối đi phải thấp để không che Foxy – cao dần theo khoảng cách.
## Chỉ hàng cây sát ngay phía nam lối đi (cùng tầng / thấp hơn 1 tầng) mới là bụi; còn lại đều là cây.
func _tree_size(c: Vector2i) -> int:
	var nearest := 99
	for dz in range(1, 6):
		var span := 0 if dz == 1 else 2
		for dx in range(-span, span + 1):
			var w := c + Vector2i(dx, -dz)
			if _walkable(w) and _h[w] >= _h[c] - 1:
				# Lối đi cao hơn chỗ trồng cây → cây "lùn" đi so với tầm nhìn
				var lift := maxi(0, _h[w] - _h[c])
				nearest = mini(nearest, dz + lift)
	match nearest:
		1:
			return 0
		2:
			return 1
		3:
			return 2
		4:
			return 3
	return 4 if _rng.randf() < 0.45 else 3


# =====================================================================
# Nước (trang trí) và môi trường
# =====================================================================

func _build_water() -> void:
	var g := _group(_root, "Water")
	var water := StandardMaterial3D.new()
	water.albedo_color = Color(0.25, 0.6, 0.85, 0.75)
	water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water.roughness = 0.1
	water.metallic_specular = 0.8
	# Kênh + hồ cuối kênh (mặt nước thấp hơn lòng suối 0,5 m)
	for r in [[158, 104, 170, 136], [154, 136, 172, 148]]:
		_water_box(g, "Water_%d_%d" % [r[0], r[1]], r, _y(-2) - 0.5, water)
	# Thác từ vành phía bắc đổ thẳng xuống đầu kênh suối (mép thác = mặt vách z = 105, rộng bằng dòng sông;
	# gốc sông phía dưới ≈ (0, -height, bend_radius) so với thác)
	var fall: Node3D = load(WATERFALL_SCENE).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	fall.name = "Waterfall"
	fall.position = Vector3(164, UPPER_WATER_Y, 105.6)
	_add(g, fall)
	fall.set("width", 12.0)
	fall.set("height", UPPER_WATER_Y - (_y(-2) - 0.45))
	# Sau thác chính có gờ đá + hốc nhỏ (sàn y = -3, x 157–165, z 101–106) giấu phần thưởng (19):
	# phần này thêm tay vào GridMap của forest_main.tscn, builder chưa dựng.
	fall.set("lip_length", 3.0)
	# Suối trên vành: chảy ra từ chân hàng cây phía bắc trong lòng suối trũng (Z3_RiverBed, nền y = _y(1)),
	# nối vào đoạn phẳng của thác (đầu cuối = z thác − lip_length)
	var upper: Node3D = load(RIVER_SCENE).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	upper.name = "RiverUpper"
	upper.position = Vector3(164, UPPER_WATER_Y + 0.03, 86)
	_add(g, upper)
	upper.set("width", 12.0)
	upper.set("length", 105.6 - 3.0 - 86.0)
	upper.set("start_foam", 0.8)
	# Đá kê qua suối (có va chạm) trên cột đá mọc từ lòng suối; rơi xuống lòng suối = KillZone_ThacTren
	var stones := _group(g, "StepStones")
	for st in [["a", 160.1, 94.6, 0.4], ["b", 162.1, 95.3, 1.9], ["c", 164.1, 94.7, 3.1], ["a", 166.0, 95.2, 5.0], ["b", 167.9, 94.8, 0.9]]:
		var s: Node3D = load("res://assets/models/jungle/rock/stepstone_%s.tscn" % st[0]).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
		s.name = "StepStone%d" % (stones.get_child_count() + 1)
		s.position = Vector3(st[1], STEP_STONE_Y, st[2])
		s.rotation.y = st[3]
		_add(stones, s)
	_step_pillars(stones)
	var river: Node3D = load(RIVER_SCENE).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	river.name = "RiverChannel"
	river.position = Vector3(164, _y(-2) - 0.45, 104)
	_add(g, river)
	river.set("width", 10.0)
	river.set("length", 32.0)


## Mặt nước suối trên vành (lòng suối trũng nền y = _y(1) = 3) và đá kê (mặt đá ≈ 4,75 – thấp hơn bờ 5 một chút)
const UPPER_WATER_Y := 3.6
const STEP_STONE_Y := 4.25


## Cột đá dưới mỗi đá kê, mọc từ lòng suối (nền y = _y(1)) lên tới đáy đá
func _step_pillars(stones: Node3D) -> void:
	var names := ["a", "b", "c"]
	var i := 0
	for s in stones.get_children():
		if not String(s.name).begins_with("StepStone"):
			continue
		var p: Node3D = load("res://assets/models/jungle/rock/pillar_%s.tscn" % names[i % 3]).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
		p.name = "StepPillar%d" % (i + 1)
		var h: float = [1.59, 2.05, 1.22][i % 3]
		p.position = Vector3((s as Node3D).position.x, _y(1) - 0.1, (s as Node3D).position.z)
		p.rotation.y = i * 1.7
		p.scale = Vector3(1.7, (STEP_STONE_Y + 0.25 - _y(1)) / h, 1.7)
		_add(stones, p)
		i += 1


func _water_box(parent: Node, n: String, r: Array, top_y: float, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.name = n
	var depth := 6.0
	mi.mesh = _box(Vector3(r[2] - r[0], depth, r[3] - r[1]))
	mi.material_override = mat
	mi.position = Vector3((r[0] + r[2]) / 2.0, top_y - depth / 2.0, (r[1] + r[3]) / 2.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add(parent, mi)


func _build_environment() -> void:
	var env_root := _group(_root, "Environment")
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.position = Vector3(100, 50, 80)
	sun.rotation_degrees = Vector3(-35, 30, 0)
	sun.light_energy = 0.35
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 40.0
	sun.set_script(load(S_CYCLE))
	sun.set("sun", sun)
	sun.set("current_time", 0.5)
	sun.set("handle_input", false)
	_add(env_root, sun)
	var sky := Sky.new()
	sky.sky_material = ProceduralSkyMaterial.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.53
	env.ambient_light_energy = 0.72
	env.fog_enabled = true
	env.fog_light_color = Color(0.55, 0.68, 0.7)
	env.fog_density = 0.0015
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = env
	_add(env_root, we)


func _build_checkpoints() -> void:
	# Trụ checkpoint dùng chung (assets/models/checkpoint/checkpoint.tscn: Area3D + checkpoint.gd + trụ có va chạm
	# + viên đá sáng khi chạm + điểm hồi sinh phía nam trụ). Đặt cạnh lối đi, không chắn đường.
	var cps := [[33, 149], [93, 91], [137, 108], [63, 37], [125, 23]]
	var scene: PackedScene = load(CHECKPOINT_MODEL)
	var i := 1
	for c in cps:
		var cp: Node3D = scene.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
		cp.name = "Checkpoint%02d" % i
		cp.position = _p(c[0], c[1])
		_add(_gp, cp)
		i += 1
	var kill := _area("KillZone", S_KILL, Vector3(W * CELL + 40, 1.5, D * CELL + 40))
	kill.position = Vector3(W - OX, _y(RAVINE_H) + 1.5, D - OZ)
	_add(_gp, kill)


# =====================================================================
# Các khu
# =====================================================================

## 1 Bìa rừng – làm quen: đi, nhảy, combo 3 nhát. Mành dây leo chắn lối (chém 1 nhát). Bí mật: vách bụi giả.
func _zone1() -> void:
	var g := _group(_gp, "Z1_BiaRung")
	_note(36, 136, "1 · BÌA RỪNG (52×40) – làm quen · 5 Thỏ")
	_hint(g, 37, 145, "Thỏ lao tới thì chém liền 3 nhát (chuột trái ×3) – nhát thứ ba đẩy lùi nó.")
	_enemy(g, S_RABBIT, 23, 133)
	_enemy(g, S_RABBIT, 31, 127)
	_enemy(g, S_RABBIT, 49, 129)
	_enemy(g, S_RABBIT, 55, 123)
	_enemy(g, S_RABBIT, 17, 153)
	_log(g, 51, 147, 0.2)
	_log(g, 15, 125, 1.3)
	# (1) Mành dây leo chắn lối sang bãi hoa ong – chém 1 nhát là đứt
	var wall := StaticBody3D.new()
	wall.name = "VineWall_Z1"
	wall.set_script(load("res://components/puzzle/vine_wall.gd"))
	wall.set("width", 12.4)
	wall.position = (_p(30, 115) + _p(42, 115)) / 2.0 - _offset(g)
	_add(g, wall)
	_hint(g, 45, 126, "Vật sáng lên khi lại gần thì tương tác được – chém mành dây leo để mở lối.")
	# (18) Bí mật nhỏ: vách bụi giả (bụi không có va chạm) che hốc phía tây
	for z in [139, 141, 143, 145]:
		_fake_bush(g, Vector3(10.2, _y(0), z))
	_amber(g, 5, 142, "Bí mật (18): hốc sau vách bụi giả", 5)


## 2 Bãi hoa ong – nhảy chém, né. Chuỗi chính: sóc trộm nụ hoa → tổ ong → 3 cọc dây leo hoa → cổng sang trại (+ rương 1).
func _zone2() -> void:
	var g := _group(_gp, "Z2_BaiHoaOng")
	_note(30, 84, "2 · BÃI HOA ONG (62×42) – luyện tập · 6 Ong + 3 Thỏ")
	_hint(g, 36, 109, "Ong bay cao – nhảy lên rồi chém (Space rồi chuột trái). Thấy bóng đỏ dưới đất thì né (chuột phải).")
	for i in 3:
		var a := i * TAU / 3.0
		_enemy(g, S_BEE, 30 + cos(a) * 1.5, 88 + sin(a) * 1.5)
		_enemy(g, S_BEE, 20 + cos(a) * 1.5, 104 + sin(a) * 1.5)
	_enemy(g, S_RABBIT, 15, 95)
	_enemy(g, S_RABBIT, 34, 99)
	_enemy(g, S_RABBIT, 62, 79)
	_log(g, 13, 77, 0.0)
	# (2) Chuỗi câu đố chính (Kiếm): sóc S1 trộm nụ hoa cọc 3 → ném lên tổ ong → chém tổ (3 đợt ong) → nụ hoa rơi
	#     → chém đứt 3 dây leo hoa theo thứ tự bụi hoa (vàng → hồng → xanh) → mở cổng sang trại + hốc rương 1
	var colors := ["yellow", "pink", "blue"]
	var spots := [[59, 91], [47, 93], [53, 99]]   # thứ tự đúng: vàng, hồng, xanh
	var posts: Array = []
	for i in 3:
		var post := StaticBody3D.new()
		post.name = "VinePost%d" % (i + 1)
		post.set_script(load("res://components/puzzle/flower_vine_post.gd"))
		post.set("flower", colors[i])
		post.position = _p(spots[i][0], spots[i][1]) - _offset(g)
		_add(g, post)
		posts.append(post)
	posts[2].set("bloomed", false)
	posts[2].set("closed_text", "Dây leo cọc 3 khép nụ, co cứng – chém không đứt. Con sóc trộm đã lấy mất nụ hoa!")
	var puzzle := Node3D.new()
	puzzle.name = "VinePuzzle_Go"
	puzzle.set_script(load("res://components/puzzle/vine_puzzle.gd"))
	puzzle.position = _p(53, 95) - _offset(g)
	_add(g, puzzle)
	var paths: Array[NodePath] = []
	for p: Node in posts:
		paths.append(puzzle.get_path_to(p))
	puzzle.set("posts", paths)
	# Bụi hoa nở rộ trên gò, trái → phải = thứ tự chém
	var fx := [57.0, 60.5, 64.0]
	for i in 3:
		var f: Node3D = load("res://assets/models/jungle/flower/flower_bush_%s_bloom.tscn" % colors[i]).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
		f.name = "FlowerOrder%d" % (i + 1)
		f.position = _p(fx[i], 101.0) - _offset(g)
		f.scale = Vector3.ONE * 1.6
		_add(g, f)
	_hint(g, 60.5, 98, "Hoa nở từ trái sang phải: vàng → hồng → xanh. Chém đứt dây leo cùng màu theo đúng thứ tự – sai thì dây mọc lại.")
	_gate_line(g, "Gate_Chest1", _p(66, 92), _p(66, 98), [puzzle], true, true)
	_chest(g, 68, 95, "Rương 1", 10)
	# Tổ ong giữ nụ hoa (sóc S1 ném lên – xem _squirrel_routes), treo dưới cây ở góc tây bắc bãi (17, 77)
	var tree: Node3D = load(TREE_SCENE).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	tree.name = "Tree_HiveZ2"
	tree.position = _p(17, 77)
	_add(_root.get_node("Forest"), tree)
	tree.set("size", 3)
	var hive := Node3D.new()
	hive.name = "BeehiveTrap"
	hive.set_script(load("res://components/puzzle/beehive_trap.gd"))
	hive.position = Vector3(17, _p(17, 79).y + 2.7, 79.3) - _offset(g)
	_add(g, hive)
	hive.set("target", hive.get_path_to(posts[2]))
	hive.set("ground_drop", 2.7)
	hive.set("item_color", Color(0.4, 0.55, 1.0))
	hive.set("picked_text", "Đã lấy lại nụ hoa – dây leo cọc 3 nở hoa xanh! Lên gò chém dây leo theo thứ tự hoa.")
	# Cổng bụi gai chặn lối sang trại
	_gate_line(g, "Gate_Trai", _p(75, 84), _p(75, 92), [puzzle], true, true)
	_hint(g, 71, 88, "Bụi gai chặn lối sang trại – chém đứt 3 dây leo hoa trên gò theo thứ tự để mở.")
	_note(40, 86, "(2) Chuỗi chính: sóc trộm nụ hoa → tổ ong (3 đợt ong) → 3 cọc dây leo hoa → cổng sang trại")


## ★ Trại: lửa trại, thợ rèn (mô hình tạm), bệ vũ khí BeDo (jungle/wood). Lối ra: tây (khu 2), đông (khu 3), bắc (cổng rễ – mở bởi cối nước)
func _hub() -> void:
	var g := _group(_gp, "Hub_Trai")
	_note(99, 72, "★ TRẠI (38×34) – lửa trại · thợ rèn · không có quái")
	_campfire(g, 99, 87)
	_blacksmith(g, Vector3(109, _y(2), 79))
	var bedo: Node3D = load(BEDO_SCENE).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	bedo.name = "WeaponPedestal_BeDo"
	bedo.position = _p(89, 79)
	_add(g, bedo)
	_hint(g, 92, 95, "Lửa trại: nghỉ, lưu game, hồi máu. Thợ rèn chỉ nâng cấp vũ khí sau khi bạn qua màn.")


## 3 Thung lũng gỗ đổ – né lợn húc, đánh sau lưng bọ giáp. Kênh nước chia lòng suối làm hai.
func _zone3() -> void:
	var g := _group(_gp, "Z3_ThungLung")
	_note(159, 90, "3 · THUNG LŨNG (70×62) – thử thách · Lợn ×3, Bọ ×4, Thỏ ×5, Ong ×6")
	_hint(g, 136, 92, "Lợn rừng gồng lên (vệt đỏ) thì né sang bên – để nó đâm vào cây sẽ choáng 2 giây!")
	# Bờ tây
	_enemy(g, S_RABBIT, 139, 115)
	_enemy(g, S_RABBIT, 149, 113)
	_enemy(g, S_RABBIT, 141, 133)
	for i in 3:
		var a := i * TAU / 3.0
		_enemy(g, S_BEE, 151 + cos(a) * 1.5, 131 + sin(a) * 1.5)
	_enemy(g, S_BOAR, 139, 143, PI / 2)
	_log(g, 135, 125, 0.4)
	# Bờ đông
	_enemy(g, S_BOAR, 175, 109, PI)
	_enemy(g, S_BOAR, 177, 139, 0.0)
	_enemy(g, S_BEETLE, 179, 119, -PI / 2)
	_enemy(g, S_BEETLE, 177, 146, 0.0)
	_log(g, 181, 145, 0.0)
	_hint(g, 167, 107, "Bọ giáp có mai cứng phía trước – để nó húc hụt rồi vòng ra sau lưng mà chém.")

	# (4) Chém đẩy đá lên công tắc → 5 bậc rễ trồi lên qua kênh
	_add(g, PushBoulder.make("Boulder_Channel", _p(155, 123)))
	var sw := _switch(g, "Switch_Channel", _p(155, 119), 0, 0.0, false)
	for x in [160, 162, 164, 166, 168]:
		var st: Node3D = load(ROOT_STEP_SCENE).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
		st.name = "RootStep_%d" % x
		st.position = Vector3(x, _y(-2), 119)
		_add(g, st)
		st.set("source", st.get_path_to(sw))
		st.set("rise_height", 7.0)
		st.set("linger", 1.0e9)
	_hint(g, 151, 123, "Chém đá để đẩy nó lăn lên công tắc – bậc rễ sẽ trồi lên qua kênh.")

	# (6) Cầu mục ra đảo nhỏ cuối kênh → củ rễ thứ 3 + Hổ phách
	_add(g, CrumbleBridge.make("CrumbleBridge_Islet", Vector3(158, _y(-2) - 0.15, 142), Vector3(6.0, 0.3, 2.0)))
	_amber(g, 165.3, 143.1, "(6) Đảo nhỏ – cầu mục", 5)

	# (19) Bí mật nhỏ: hốc sau thác
	_amber(g, 163, 103, "Bí mật (19): hốc sau thác", 5)
	# Khu ẩn H2 – mắt công tắc trên vách đông (Súng)
	var eye: Node3D = load(S_OBSTACLE).new()
	eye.name = "EyeSwitch_H2_Sung"
	eye.position = _p(193, 121)
	eye.rotation.y = -PI / 2
	eye.set("kind", 2)
	eye.set("size", Vector3(1.0, 2.6, 1.0))
	_add(g, eye)
	_h2_eye = eye
	_zone3_v2(g)


var _root_net: Node3D
var _h2_eye: Node3D
const HUB_NORTH_HINT := "Bụi gai mọc từ một bộ rễ rất lớn… lần theo rễ xuống thung lũng phía đông."

## Hướng rễ vòm (vòm chạy theo trục X cục bộ – gần như quay ngang camera cho dễ thấy dáng vòm)
const Z3_KNOT_YAW := [0.2, -0.35, 0.3]
## Củ rễ nuôi bụi gai cổng bắc trại (tọa độ XZ) và đường gân rễ
const Z3_KNOTS := [Vector2(155, 108.5), Vector2(181, 130), Vector2(163.4, 141.4)]
const Z3_BRANCHES := [
	[Vector2(155, 108.5), Vector2(149, 107.6), Vector2(143.2, 106.6)],
	# bờ đông: gân rễ chạy dọc theo hàng bậc rễ qua kênh (z 119) – dẫn người chơi tới chỗ qua kênh
	[Vector2(181, 130), Vector2(176, 125), Vector2(171, 121.2), Vector2(157.5, 121.2), Vector2(152, 117.5), Vector2(147, 111), Vector2(143.6, 107.2)],
	[Vector2(163.4, 141.4), Vector2(160.5, 142), Vector2(154.5, 142), Vector2(150, 133), Vector2(146.5, 118), Vector2(143.4, 107.6)],
]
const Z3_TRUNK := [Vector2(143, 106.8), Vector2(141.7, 104.5), Vector2(141.7, 96.5), Vector2(140.5, 94.3), Vector2(128, 93.2),
	Vector2(118, 92.2), Vector2(114.6, 90.5), Vector2(114.6, 72), Vector2(113, 70), Vector2(107.5, 69.0), Vector2(106.2, 68.2)]


## Phần khu 3 làm lại (11/2026) – dùng chung cho builder và tools/patch_forest_zone3.gd:
## bộ rễ nuôi bụi gai cổng bắc trại (3 củ rễ), khúc gỗ treo + hang rương 2, đấu trường đỉnh thác,
## chặn mép vành (gờ đá thấp + tường vô hình), hàng bụi chắn bờ nam.
func _zone3_v2(g: Node3D) -> void:
	# (7) Bộ rễ: 3 củ rễ nuôi bụi gai cổng bắc trại – chém đứt cả 3 thì gân rễ khô dần về trại, bụi gai chìm
	var net := Node3D.new()
	net.name = "RootNetwork_HubNorth"
	net.set_script(load("res://components/puzzle/root_network.gd"))
	net.position = _p(143, 107) - _offset(g)
	_add(g, net)
	var kp: Array[NodePath] = []
	for i in Z3_KNOTS.size():
		var v: Vector2 = Z3_KNOTS[i]
		var k := StaticBody3D.new()
		k.name = "RootKnot%d" % (i + 1)
		k.set_script(load("res://components/puzzle/root_knot.gd"))
		k.position = _p(v.x, v.y) - _offset(g)
		k.rotation.y = Z3_KNOT_YAW[i]
		k.set("shape_seed", i + 1)
		k.set("size", 1.05 if i == 2 else 1.3)
		_add(g, k)
		kp.append(net.get_path_to(k))
	net.set("knots", kp)
	var br: Array[PackedVector2Array] = []
	for b in Z3_BRANCHES:
		br.append(PackedVector2Array(b))
	net.set("branches", br)
	net.set("trunk", PackedVector2Array(Z3_TRUNK))
	_root_net = net
	_hint(g, 147, 109, "Rễ to này chạy từ bụi gai cổng bắc trại xuống đây, tỏa ra 3 củ rễ trong thung lũng – chém đứt cả 3.")
	_note(150, 112, "(7) Bộ rễ: 3 củ rễ (chân thác · bờ đông qua bậc rễ · đảo nhỏ) → bụi gai cổng bắc trại héo")

	# (5) Khúc gỗ treo trên công tắc nặng trước hang rương 2 (vách bắc): chém cọc buộc dây
	#     (hoặc dụ Lợn rừng đâm cột giá) → gỗ rơi đè công tắc → bụi gai cửa hang chìm
	var bsw := _switch(g, "Switch_Boar", _p(181, 108), 0, 0.0, true)
	var hl := Node3D.new()
	hl.name = "HangingLog_Chest2"
	hl.set_script(load("res://components/puzzle/hanging_log.gd"))
	hl.position = _p(181, 108) - _offset(g)
	_add(g, hl)
	_gate_line(g, "Gate_Chest2", _p(174, 104.6), _p(180, 104.6), [bsw], true, true)
	_chest(g, 177, 99.6, "Rương 2", 10)
	_hint(g, 176, 108, "Khúc gỗ treo lủng lẳng trên công tắc nặng… chém đứt dây ở cọc buộc – hoặc dụ Lợn rừng đâm vào cột giá.")

	# (20) Đấu trường đỉnh thác: suối trên vành chia đôi bãi, chạm nước là rơi xuống thác
	_enemy(g, S_RABBIT, 149, 91)
	_enemy(g, S_RABBIT, 153, 97)
	for i in 3:
		var a := i * TAU / 3.0 + 0.4
		_enemy(g, S_BEE, 135 + cos(a) * 1.5, 89 + sin(a) * 1.5)
	_enemy(g, S_BEETLE, 175, 92, PI)
	_enemy(g, S_BEETLE, 180, 97, -PI / 2)
	_amber(g, 181, 89, "(20) Đỉnh thác – sau bọ giáp", 10)
	_note(158, 87, "(20) Đỉnh thác: Thỏ ×2, Ong ×3, Bọ giáp ×2 – suối chia đôi bãi")

	# Bờ nam: 1 hàng bụi thấp (forest_tree cỡ BUSH, có va chạm) chắn mép lòng suối
	var forest := _root.get_node("Forest")
	for x in range(133, 184, 2):
		if x > 154 and x < 172:
			continue   # hồ cuối kênh – rơi xuống nước là về checkpoint
		var t: Node3D = load(TREE_SCENE).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
		t.name = "Tree_Bank_%d" % x
		t.position = _p(x, 149)
		_add(forest, t)
		t.set("size", 0)
	# Bụi thấp nhảy qua được → thêm tường vô hình sau hàng bụi
	var bank := StaticBody3D.new()
	bank.name = "BankWall"
	_add(g, bank)
	_collider(bank, _box_shape(Vector3(54.0, 6.0, 0.4)), Vector3(158, _y(-2) + 3.0, 148.4) - _offset(bank))
	# Mép vành: gờ đá thấp + tường vô hình (không nhảy từ vành xuống thung lũng)
	_rim_edges(g, 124, 86, 194, 160)


## Chặn mọi mép vành (tầng 1) nhìn xuống chỗ thấp hơn ≥ 4 m trong hình chữ nhật (m; cả ô vành lẫn ô bên dưới
## phải nằm trong – mép ngoài hình chữ nhật như vực sang H2 không chặn): tường vô hình cao 4,5 m
## + gờ đá thấp (MultiMesh đá rock_a/b/c, cao ≤ 0,9 m). Bỏ qua cạnh giáp bậc thang. Ô có mái (hang) tính là vành.
func _rim_edges(parent: Node3D, x0: int, z0: int, x1: int, z1: int) -> void:
	var a := _cell(x0, z0)
	var b := _cell(x1 - 0.01, z1 - 0.01)
	# Cạnh: key "dir|line" → danh sách chỉ số ô dọc theo cạnh
	var edges := {}
	for cz in range(a.y, b.y + 1):
		for cx in range(a.x, b.x + 1):
			var c := Vector2i(cx, cz)
			if not (_kind.get(c, K_TREE) == K_GROUND and (_h.get(c, 0) >= 2 or _roof.has(c))):
				continue
			var hc: int = _roof.get(c, _h[c])
			for dn in DIRS:
				var nc: Vector2i = c + DIRS[dn]
				if _kind.get(nc, -1) == K_STAIR or nc.x < a.x or nc.x > b.x or nc.y < a.y or nc.y > b.y:
					continue
				var hn: int = _roof.get(nc, _height(nc))
				if hc - hn < 2:
					continue
				var line: int = (cz if dn in ["north", "south"] else cx)
				var along: int = (cx if dn in ["north", "south"] else cz)
				var key := "%s|%d" % [dn, line]
				if not edges.has(key):
					edges[key] = []
				edges[key].append(along)
	var root := Node3D.new()
	root.name = "RimEdge"
	_add(parent, root)
	var body := StaticBody3D.new()
	body.name = "Walls"
	_add(root, body)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3131
	var rocks := {"rock_a": [], "rock_b": [], "rock_c": []}
	var names := rocks.keys()
	var y := _y(2)
	for key: String in edges:
		var bits := key.split("|")
		var dn := bits[0]
		var line := int(bits[1])
		var cells: Array = edges[key]
		cells.sort()
		# Gộp các ô liền nhau thành đoạn
		var runs: Array = []
		var start: int = cells[0]
		var prev: int = cells[0]
		for i in range(1, cells.size() + 1):
			var cur: int = cells[i] if i < cells.size() else 99999
			if cur != prev + 1:
				runs.append([start, prev])
				start = cur
			prev = cur
		var d: Vector2i = DIRS[dn]
		for r in runs:
			# Tọa độ mét của đoạn cạnh (mép ô phía `dn`), lùi vào trong vành 0,25 m
			var lo: float = r[0] * CELL
			var hi: float = (r[1] + 1) * CELL
			var p0: Vector3
			var p1: Vector3
			if dn in ["north", "south"]:
				var ez: float = line * CELL - OZ + (CELL if dn == "south" else 0.0)
				p0 = Vector3(lo - OX, y, ez - d.y * 0.25)
				p1 = Vector3(hi - OX, y, ez - d.y * 0.25)
			else:
				var ex: float = line * CELL - OX + (CELL if dn == "east" else 0.0)
				p0 = Vector3(ex - d.x * 0.25, y, lo - OZ)
				p1 = Vector3(ex - d.x * 0.25, y, hi - OZ)
			var mid := (p0 + p1) / 2.0
			var seg_len := p0.distance_to(p1)
			var size := Vector3(seg_len, 4.5, 0.3) if dn in ["north", "south"] else Vector3(0.3, 4.5, seg_len)
			_collider(body, _box_shape(size), mid + Vector3(0, 2.25, 0) - _offset(body))
			# Gờ đá: mỗi ~1,1 m một hòn, lùi vào 0,55 m
			var n := maxi(int(seg_len / 1.1), 1)
			var inward := Vector3(-d.x, 0, -d.y) * 0.35
			for i in n:
				var p := p0.lerp(p1, (i + 0.5) / n) + inward + Vector3(rng.randf_range(-0.15, 0.15), -0.05, rng.randf_range(-0.15, 0.15))
				var sc := rng.randf_range(1.3, 1.9)
				var xf := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc, sc * rng.randf_range(0.8, 1.0), sc)), p - _offset(root))
				rocks[names[rng.randi() % names.size()]].append(xf)
	for nm: String in rocks:
		if rocks[nm].is_empty():
			continue
		var mesh: Mesh = load("res://assets/models/jungle/rock/%s_mesh.tres" % nm)
		_mm(root, "Lip_" + nm, mesh, null, rocks[nm], true)


## Hành lang bắc – bụi gai ở cửa trại, héo khi chém đứt 3 củ rễ dưới thung lũng (khu 3, giữ mở mãi)
func _corridor() -> void:
	var g := _group(_gp, "Corridor")
	_note(100, 50, "Hành lang bắc – bụi gai héo khi chém đứt 3 củ rễ (khu 3)")
	_gate_line(g, "Gate_HubNorth", _p(94, 67), _p(106, 67), [_root_net], true, true)
	_hint(g, 100, 72, HUB_NORTH_HINT)
	_enemy(g, S_RABBIT, 99, 41)
	_enemy(g, S_RABBIT, 85, 29)
	# Giới thiệu Nhện rừng: 1 con đứng riêng giữa hành lang
	_enemy(g, S_SPIDER, 100, 52, PI)
	_hint(g, 100, 58, SPIDER_HINT)


## 4 Rừng trăng – khu ngày đêm 3 tầng. Đổi ngày / đêm tốn 1 nấc năng lượng, nạp ở Đền Nhật Nguyệt (đứng lên đền):
## đền cửa mê cung → (đêm) mê cung trong sương → đền hõm cuối mê cung → (ngày) dây leo lên gờ → đền trên gờ →
## (đêm) nấm nhún lên tán cây → hạ 2 Sói tinh anh mở cổng đầu cầu treo.
func _zone4() -> void:
	var g := _group(_gp, "Z4_RungTrang")
	_note(43, 4, Z4_NOTE)
	var zone := _area("DayNightZone", S_ZONE, Vector3(66, 24, 56))
	zone.position = Vector3(43, 8, 36)
	_zone4_config(zone)
	_add(g, zone)
	_hint(g, 63, 41, Z4_HINT)
	# Quái ban ngày trên nền
	for i in 3:
		var a := i * TAU / 3.0
		_enemy(g, S_BEE, 61 + cos(a) * 1.5, 55 + sin(a) * 1.5)
	_enemy(g, S_BEETLE, 67, 49, PI)
	_enemy(g, S_BEETLE, 55, 61, 0.0)
	_enemy(g, S_RABBIT, 71, 59)
	_enemy(g, S_RABBIT, 69, 41)
	_enemy(g, S_SPIDER, 54, 45, PI)
	_enemy(g, S_SPIDER, 64, 37, PI)
	_zone4_maze(g)
	_zone4_nook(g)
	# (10) Nấm nhún (đêm) trên gờ, sát tán cây + đền nạp trên gờ
	_add(g, BounceMushroom.make("BounceMushroom_Canopy", _p(45, 21)))
	_add(g, BounceMushroom.make("BounceMushroom_Canopy2", _p(45, 15)))
	_zone4_ledge(g)
	_zone4_wolves(g)
	_chest(g, 65, 13, "Rương 3 (sói canh)", 10)
	var ff := Node3D.new()
	ff.name = "Fireflies"
	ff.set_script(load(S_FIREFLY))
	ff.position = _p(60, 20, 1.2)
	ff.set("count", 18)
	ff.set("spread", 8.0)
	_add(g, ff)

	# (12) Chuông 3 tầng (phụ): tán → gờ → nền (dải hõm cuối mê cung) trong 8 s → bậc rễ ra trụ cao có Hổ phách
	var b1 := _bell(g, "Bell_Tier2", _p(51, 11), Color(0.6, 0.7, 1.0), 1)
	var b2 := _bell(g, "Bell_Tier1", _p(39, 31), Color(0.6, 0.7, 1.0), 2)
	var b3 := _bell(g, "Bell_Tier0", _p(BELL_TIER0_POS.x, BELL_TIER0_POS.z), Color(0.6, 0.7, 1.0), 3)
	var bp := Node3D.new()
	bp.name = "BellPuzzle_Tiers"
	bp.set_script(load(S_BELLS))
	bp.position = _p(45, 30)
	_add(g, bp)
	var paths: Array[NodePath] = [bp.get_path_to(b1), bp.get_path_to(b2), bp.get_path_to(b3)]
	bp.set("bells", paths)
	bp.set("window", 8.0)
	for z in [31, 33, 35, 37, 39]:
		var st: Node3D = load(ROOT_STEP_SCENE).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
		st.name = "RootStep_Pillar%d" % z
		st.position = Vector3(59, _y(4), z)
		_add(g, st)
		st.set("source", st.get_path_to(bp))
		st.set("rise_height", 8.0)
		st.set("linger", 1.0e9)
	_amber(g, 59, 43, "(12) Trụ cao – chuông 3 tầng (tán → gờ → nền trong 8 s)", 10)


## Khu 4: đổi giờ tốn năng lượng (1 nấc), mê cung trong sương là vùng khóa
func _zone4_config(zone: Node) -> void:
	zone.set("zone_name", "Rừng trăng")
	zone.set("use_charges", true)
	zone.set("max_charges", 1)
	var locks: Array[Vector4] = [MAZE_FOG_RECT]
	zone.set("lock_rects", locks)


## (14) Mê cung bụi trong sương đêm: cửa đông / cửa bắc chắn bằng gai sắt (ngày chắn, đêm cuộn lại, không chém được),
## đền nạp trước cửa, 3 lồng đom đóm, 2 nhện đêm + Hổ phách ở ngõ cụt
func _zone4_maze(g: Node3D) -> void:
	_shrine(g, "Shrine_MazeEntry", _p(55, 54), -PI / 2)
	var ent_z := MAZE_Z0 + MAZE_ENTRY_ROW * 6 + 2.0
	var gate_in := ThornHedge.make("ThornGate_MazeIn", _p(MAZE_X0 + MAZE_COLS * 6 - 1, ent_z) - _offset(g), 4.6, PI / 2, 2.6, 1.6)
	gate_in.set("cuttable", false)
	_add(g, gate_in)
	var gate_out := ThornHedge.make("ThornGate_MazeOut", _p(MAZE_X0 + MAZE_EXIT_COL * 6 + 2, MAZE_Z0 - 1) - _offset(g), 4.6, 0.0, 2.6, 1.6)
	gate_out.set("cuttable", false)
	_add(g, gate_out)
	_hint(g, 52, 58, "Gai sắt chắn cửa mê cung – chỉ cuộn lại khi đêm xuống. Trong sương không thấy trời để đổi giờ: chém lồng đom đóm, đàn đom đóm dẫn đường tới đền ở cuối mê cung.")
	var fog: Node3D = load(S_FOG).new()
	fog.name = "NightFog"
	fog.set("rect", MAZE_FOG_RECT)
	fog.set("floor_y", _y(0))
	fog.set("player_radius", 1.2)
	fog.set("density", 1.15)
	_add(g, fog)
	var path := _maze_world_path()
	var lan_in: Node3D = load(S_LANTERN).new()
	lan_in.name = "FireflyLantern_Entry"
	lan_in.position = _p(MAZE_X0 + MAZE_COLS * 6 + 3, MAZE_Z0 + MAZE_ENTRY_ROW * 6 - 1) - _offset(g)
	lan_in.set("path", path)
	_add(g, lan_in)
	# Lồng giữa mê cung (trên đường giải): dẫn tiếp từ đó tới cửa ra
	var mid := _maze_path.size() / 2
	var mc: Vector2i = _maze_path[mid]
	var lan_mid: Node3D = load(S_LANTERN).new()
	lan_mid.name = "FireflyLantern_Mid"
	lan_mid.position = _p(MAZE_X0 + mc.x * 6 + 0.7, MAZE_Z0 + mc.y * 6 + 0.7) - _offset(g)
	var mid_path := PackedVector3Array()
	for i in range(mid + 1, path.size()):
		mid_path.append(path[i])
	lan_mid.set("path", mid_path)
	_add(g, lan_mid)
	var back := PackedVector3Array()
	for i in range(path.size() - 1, -1, -1):
		back.append(path[i])
	var lan_out: Node3D = load(S_LANTERN).new()
	lan_out.name = "FireflyLantern_Exit"
	lan_out.position = _p(11, 35) - _offset(g)
	lan_out.set("path", back)
	_add(g, lan_out)
	var dead := _maze_dead_ends()
	var spiders := Node3D.new()
	spiders.name = "MazeSpiders"
	spiders.set_script(load(S_NIGHT))
	_add(g, spiders)
	for i in dead.size():
		var d: Vector2i = dead[i]
		var cx := MAZE_X0 + d.x * 6 + 2.0
		var cz := MAZE_Z0 + d.y * 6 + 2.0
		if i < 2:
			_enemy(spiders, S_SPIDER, cx, cz, 0.0, false)
		elif i < 5:
			_amber(g, cx, cz, "(14) Ngõ cụt mê cung", 3)
	_note(30, 52, "(14) Mê cung bụi 6×4 – sương đêm, 3 lồng đom đóm, 2 nhện đêm ở ngõ cụt")


## (9) Hõm cuối mê cung: đền nạp + dây leo (ngày) trên vách bắc lên gờ
func _zone4_nook(g: Node3D) -> void:
	_shrine(g, "Shrine_MazeEnd", _p(18, 35), -PI / 2, 1.5)
	# Mép vách thật nằm lùi ra 1 m so với ranh ô (mảnh tường GridMap chiếm nửa ô thấp hơn); bậc rộng cho Foxy3D
	var vine := ClimbVine.make("ClimbVine_Ledge", Vector3(21, _y(2), 29.0) - _offset(g), Vector3(0, 0, 1), _y(2) - _y(0), 2.4)
	vine.step_width = 1.6
	vine.step_offset = 0.35
	_add(g, vine)
	_hint(g, 23, 32, "Ban ngày dây leo mọc bậc lá – nhảy lên từng bậc để lên gờ đá. Nạp năng lượng ở đền rồi đổi sang ngày.")
	_note(18, 30, "(9) Hõm cuối mê cung – đền nạp + dây leo (ngày) lên gờ")


## (10) Đền nạp trên gờ (đổi sang đêm để nấm nhún phát sáng)
func _zone4_ledge(g: Node3D) -> void:
	_shrine(g, "Shrine_Ledge", _p(37, 19), 0.0)
	_hint(g, 41, 25, "Đêm xuống, nấm phát sáng – đáp lên mũ nấm để bật lên tán cây. Nạp năng lượng ở đền rồi đổi sang đêm.")


## (11) Tán cây: 2 Sói tinh anh (luôn có mặt) + cổng bụi đầu cầu treo – hạ cả hai thì mở
func _zone4_wolves(g: Node3D) -> void:
	var wolves := Node3D.new()
	wolves.name = "CanopyWolves"
	_add(g, wolves)
	var w1 := _enemy(wolves, S_WOLF, 55, 21, 0.0)
	var w2 := _enemy(wolves, S_WOLF, 65, 23, 0.0)
	var clear := Node3D.new()
	clear.name = "WolfClear"
	clear.set_script(load(S_CLEAR))
	clear.position = _p(68, 16) - _offset(g)
	_add(g, clear)
	var wp: Array[NodePath] = [clear.get_path_to(w1), clear.get_path_to(w2)]
	clear.set("enemies", wp)
	_gate_line(g, "Gate_WolfBridge", _p(71, 11.5) - _offset(g), _p(71, 20.5) - _offset(g), [clear], true, true)
	_hint(g, 59, 15, "Hai Sói tinh anh chặn đầu cầu treo – hạ cả hai thì cổng bụi mới mở.")
	_note(63, 19, "(11) Tán cây – 2 Sói tinh anh, cổng bụi đầu cầu mở khi hạ hết sói")

	# Khu ẩn H3 – vách đá nứt chắn bậc xuống hầm rễ (Búa)
	var rock: Node3D = load(S_OBSTACLE).new()
	rock.name = "CrackedRock_H3_Bua"
	rock.position = _p(9, 27)
	rock.rotation.y = PI / 2
	rock.set("kind", 0)
	rock.set("size", Vector3(6.2, 2.8, 2.0))
	_add(g, rock)


## Cầu treo 46 m (tầng 2) qua vực, gỗ lăn từ phía đấu trường
func _bridge() -> void:
	var g := _group(_gp, "Bridge")
	_note(95, 12, "Cầu treo cổ (ancient_rope_bridge) – gỗ lăn")
	# Mép vách thật lùi ra 1 m so với ranh ô: tán cây (x < 72) mép ở x = 73, đấu trường (x ≥ 118) mép ở x = 117
	var bridge: Node3D = load(ROPE_BRIDGE_SCENE).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	bridge.name = "AncientRopeBridge"
	bridge.position = Vector3(73, _y(4), 16)
	bridge.set("span_length", 44.0)
	bridge.set("deck_width", 3.4)
	# Võng ít để khúc gỗ lăn (đi thẳng) không lơ lửng giữa cầu
	bridge.set("sag", 0.35)
	bridge.set("tower_height", 3.6)
	bridge.set("random_seed", 2611)
	_add(g, bridge)
	var logs: Node3D = load(S_ROLLING).new()
	logs.name = "RollingLogs_Bridge"
	logs.position = Vector3(116, _y(4), 16)
	logs.set("direction", Vector3(-1, 0, 0))
	logs.set("distance", 44.0)
	logs.set("drop", 0.0)
	logs.set("width", 2.8)
	logs.set("interval", 5.0)
	logs.set("speed", 5.0)
	_add(g, logs)
	_hint(g, 69, 17, "Gỗ lăn trên cầu! Nhảy qua hoặc né đúng lúc.")


## 5 Đấu trường tán cổ thụ – 3 đợt 16 quái. Thắng: mở cổng boss + lối tắt T3 (nhảy xuống về trại)
func _zone5() -> void:
	var g := _group(_gp, "Z5_DauTruong")
	_note(157, 58, "5 · ĐẤU TRƯỜNG TÁN CỔ THỤ (78×56) – 3 đợt: 16 quái")
	var gate_in: Node3D = load(S_HEDGEGATE).new()
	gate_in.name = "Gate_Entry"
	gate_in.position = _p(121, 16)
	gate_in.rotation.y = PI / 2
	gate_in.set("width", 5.0)
	gate_in.set("start_open", true)
	_add(g, gate_in)
	var gate_t3: Node3D = load(S_HEDGEGATE).new()
	gate_t3.name = "Gate_T3"
	gate_t3.position = _p(122, 60.5)
	gate_t3.set("width", 8.4)
	gate_t3.set("label_text", "Lối tắt T3 – mở khi thắng đấu trường")
	_add(g, gate_t3)
	var gate_boss: Node3D = load(S_HEDGEGATE).new()
	gate_boss.name = "Gate_Boss"
	gate_boss.position = _p(157, 5)
	gate_boss.set("width", 14.4)
	gate_boss.set("height", 4.5)
	gate_boss.set("label_text", "Cổng boss – Ký sinh Gai")
	_add(g, gate_boss)

	var arena := _area("Arena", S_ARENA, Vector3(36, 8, 30))
	arena.position = _p(158, 37, 3.0)
	arena.set("title", "Đấu trường tán cổ thụ")
	_add(g, arena)
	var lock: Array[NodePath] = [arena.get_path_to(gate_in)]
	var reward: Array[NodePath] = [arena.get_path_to(gate_t3), arena.get_path_to(gate_boss)]
	arena.set("lock_gates", lock)
	arena.set("reward_gates", reward)
	var w1 := _group(arena, "Wave1")
	for p in [[147, 29], [169, 29], [159, 47]]:
		_enemy(w1, S_RABBIT, p[0], p[1], 0.0, false)
	for i in 3:
		var a := i * TAU / 3.0
		_enemy(w1, S_BEE, 158 + cos(a) * 1.5, 31 + sin(a) * 1.5, 0.0, false)
	var w2 := _group(arena, "Wave2")
	_enemy(w2, S_BOAR, 151, 41, 0.0, false)
	_enemy(w2, S_BOAR, 167, 35, PI, false)
	_enemy(w2, S_RABBIT, 147, 47, 0.0, false)
	_enemy(w2, S_RABBIT, 171, 47, 0.0, false)
	_enemy(w2, S_SPIDER, 159, 31, 0.0, false)
	var w3 := _group(arena, "Wave3")
	_enemy(w3, S_BEETLE, 151, 29, 0.0, false)
	_enemy(w3, S_BEETLE, 167, 29, 0.0, false)
	_enemy(w3, S_BOAR, 159, 45, 0.0, false)
	for i in 3:
		var a := i * TAU / 3.0
		_enemy(w3, S_BEE, 158 + cos(a) * 1.5, 37 + sin(a) * 1.5, 0.0, false)
	# Gốc cây thấp trong đấu trường cho lợn đâm
	for t in [[149, 35], [167, 41], [159, 27]]:
		_stump(g, t[0], t[1])
	_chest(g, 187, 13, "Rương 4", 10)
	_hint(g, 131, 17, "Đấu trường: hạ hết 3 đợt để mở cổng boss và lối tắt về trại.")
	var goal := _area("BossGate_Goal", S_GOAL, Vector3(12, 4, 3))
	goal.position = _p(157, -5, 2.0)
	_add(g, goal)
	_note(157, -6, "→ Màn 1-B: Boss Ký sinh Gai")
	_note(120, 65, "Lối tắt T3: nhảy xuống → trại")
	# Khu ẩn H4 – đá nứt chắn bậc lên ngọn cổ thụ (Búa)
	var rock: Node3D = load(S_OBSTACLE).new()
	rock.name = "CrackedRock_H4_Bua"
	rock.position = _p(195, 18)
	rock.rotation.y = PI / 2
	rock.set("kind", 0)
	rock.set("size", Vector3(8.2, 2.8, 2.0))
	_add(g, rock)


## Khu ẩn: chướng ngại cần vũ khí map sau + câu đố dùng chính vũ khí đó + trận đánh + rương lớn
func _hidden_areas() -> void:
	_hidden_h1()
	_hidden_h2()
	_hidden_h3()
	_hidden_h4()


## H1 Hang gió lá (Quạt): thổi đống lá → quạt đá lăn 3 ô lên công tắc → cổng rễ quanh bệ nâng mở →
## quạt cối gió (12 s) → bệ nâng lên gờ có rương lớn. Hố phía nam: tổ ong tinh nhuệ.
func _hidden_h1() -> void:
	var h1 := _group(_gp, "H1_HangGioLa")
	_note(-18, 96, "H1 · HANG GIÓ LÁ – cần QUẠT · đá quạt → công tắc → cối gió → bệ nâng → rương")
	var leaf: Node3D = load(S_OBSTACLE).new()
	leaf.name = "LeafPile_H1_Quat"
	leaf.position = _p(5, 92)
	leaf.rotation.y = PI / 2
	leaf.set("kind", 1)
	leaf.set("size", Vector3(8.2, 2.2, 2.4))
	_add(h1, leaf)
	_add(h1, WeaponPushBoulder.make_boulder("FanBoulder_H1", _p(-5, 103), &"Fan", 3, Color(0.55, 0.85, 1.0)))
	var sw := _switch(h1, "Switch_H1", _p(-11, 103), 0, 0.0, false)
	_gate_line(h1, "Gate_H1Lift_N", _p(-25, 102), _p(-20, 102), [sw], true, true)
	_gate_line(h1, "Gate_H1Lift_E", _p(-20, 102), _p(-20, 111), [sw], true, true)
	var mill: Node3D = load(S_WSWITCH).new()
	mill.name = "Windmill_H1"
	mill.position = _p(-21, 95)
	mill.set("style", 0)
	mill.set("weapon", &"Fan")
	mill.set("on_time", 12.0)
	_add(h1, mill)
	_lift(h1, "Lift_H1", Vector3(-23.5, _y(0) - 0.2, 107), mill, _y(2) - _y(0))
	_hint(h1, -3, 98, "Đá này quá nặng để chém – thử quạt nó lăn đi!")
	_hint(h1, -17, 99, "Cối gió nối với bệ đá sau cổng rễ. Quạt cho cối quay rồi chạy lên bệ!")
	_chest(h1, -31, 106, "Rương lớn H1", 30)
	for i in 8:
		var a := i * TAU / 8.0
		var bee := _enemy(h1, S_BEE, -22 + cos(a) * 3.0, 83 + sin(a) * 3.0)
		bee.set("max_hp", 3.0)
	_amber(h1, -22, 83, "Tổ ong tinh nhuệ", 10)


## H2 Quần đảo vực (Súng): bắn mắt công tắc → cầu rễ ra đảo A → bắn 3 chuông trên đảo B theo số →
## cầu rễ ra đảo B → trận 3 lợn rừng → rương lớn.
func _hidden_h2() -> void:
	var h2 := _group(_gp, "H2_QuanDaoVuc")
	_note(216, 100, "H2 · QUẦN ĐẢO VỰC – cần SÚNG · mắt công tắc → cầu rễ → 3 chuông → cầu rễ → lợn rừng")
	for x in [196, 198, 200, 202, 204]:
		_root_step(h2, "RootStep_H2a_%d" % x, Vector3(x, _y(2), 121), _h2_eye)
	var bells: Array = []
	var zs := [118, 112, 124]   # số 1, 2, 3 (đặt lẫn thứ tự để phải nhìn số)
	for i in 3:
		var b := _bell(h2, "ShootBell%d" % (i + 1), _p(229, zs[i]), Color(0.7, 0.85, 1.0), i + 1, S_SBELL)
		b.rotation.y = -PI / 2
		bells.append(b)
	var bp := Node3D.new()
	bp.name = "BellPuzzle_H2"
	bp.set_script(load(S_BELLS))
	bp.position = _p(229, 118)
	_add(h2, bp)
	var paths: Array[NodePath] = []
	for b: Node in bells:
		paths.append(bp.get_path_to(b))
	bp.set("bells", paths)
	bp.set("window", 6.0)
	for x in [216, 218, 220, 222, 224]:
		_root_step(h2, "RootStep_H2b_%d" % x, Vector3(x, _y(2), 118), bp)
	var arena := _area("Arena_H2", S_ARENA, Vector3(10, 6, 22))
	arena.position = _p(231, 118, 2.0)
	arena.set("title", "Đảo lợn rừng")
	_add(h2, arena)
	var w := _group(arena, "Wave1")
	_enemy(w, S_BOAR, 231, 110, PI, false)
	_enemy(w, S_BOAR, 231, 126, 0.0, false)
	var w2 := _group(arena, "Wave2")
	_enemy(w2, S_BOAR, 232, 118, -PI / 2, false)
	_chest(h2, 233, 128, "Rương lớn H2", 30)


## H3 Hầm rễ (Búa): đập vách đá nứt vào hầm → búa đẩy đá 2 ô/nhát lên công tắc → cổng rễ sang phòng bọ giáp →
## đập vách nứt thứ hai → sói đầu đàn canh rương lớn.
func _hidden_h3() -> void:
	var h3 := _group(_gp, "H3_HamRe")
	_note(-16, 6, "H3 · HẦM RỄ (tầng −1) – cần BÚA · đá búa → công tắc → bọ giáp → vách nứt → sói đầu đàn")
	_add(h3, WeaponPushBoulder.make_boulder("HammerBoulder_H3", _p(1, 31), &"Hammer", 2, Color(1.0, 0.5, 0.35)))
	var sw := _switch(h3, "Switch_H3", _p(1, 23), 0, 0.0, false)
	_gate_line(h3, "Gate_H3", _p(-8, 22), _p(-8, 28), [sw], true, true)
	_hint(h3, -1, 34, "Tảng đá mắc kẹt – đập búa (sóng chấn) cho nó lăn lên công tắc.")
	for p in [[-15, 15], [-19, 33], [-13, 27], [-21, 21]]:
		var e := _enemy(h3, S_BEETLE, p[0], p[1], 0.0)
		e.set("max_hp", 9.0)
	var rock: Node3D = load(S_OBSTACLE).new()
	rock.name = "CrackedRock_H3_Inner"
	rock.position = _p(-26, 25)
	rock.rotation.y = PI / 2
	rock.set("kind", 0)
	rock.set("size", Vector3(6.2, 2.8, 2.0))
	_add(h3, rock)
	var wolf := _enemy(h3, S_WOLF, -31, 25, PI / 2)
	wolf.set("max_hp", 26.0)
	_chest(h3, -33, 15, "Rương lớn H3", 30)


## H4 Ngọn cổ thụ (Búa): đập 3 cọc gỗ quanh sân → cổng rễ điện thờ mở → trận tổng hợp 2 đợt → rương lớn nhất.
func _hidden_h4() -> void:
	var h4 := _group(_gp, "H4_NgonCoThu")
	_note(215, -2, "H4 · NGỌN CỔ THỤ (tầng 3) – cần BÚA · 3 cọc → điện thờ → trận tổng hợp → rương lớn nhất")
	var stakes: Array = []
	for p in [[205, 31], [225, 31], [215, 21]]:
		var st: Node3D = load(S_WSWITCH).new()
		st.name = "Stake_%d_%d" % [p[0], p[1]]
		st.position = _p(p[0], p[1])
		st.set("style", 1)
		st.set("weapon", &"Hammer")
		_add(h4, st)
		stakes.append(st)
	_gate_line(h4, "Gate_H4Shrine", _p(218, 14.5), _p(222, 14.5), stakes, true, true)
	_hint(h4, 211, 27, "Ba cọc gỗ giữ cổng rễ điện thờ. Đập búa cho cả ba lún xuống!")
	var arena := _area("Arena_H4", S_ARENA, Vector3(16, 6, 10))
	arena.position = _p(220, 7, 2.0)
	arena.set("title", "Điện thờ ngọn cổ thụ")
	_add(h4, arena)
	var w1 := _group(arena, "Wave1")
	_enemy(w1, S_BEETLE, 215, 5, 0.0, false)
	_enemy(w1, S_BEETLE, 225, 5, 0.0, false)
	_enemy(w1, S_RABBIT, 217, 9, 0.0, false)
	_enemy(w1, S_RABBIT, 223, 9, 0.0, false)
	var w2 := _group(arena, "Wave2")
	_enemy(w2, S_WOLF, 220, 5, 0.0, false)
	_enemy(w2, S_BOAR, 214, 8, 0.0, false)
	_enemy(w2, S_BOAR, 226, 8, PI, false)
	_chest(h4, 220, 3.5, "Rương lớn nhất – H4", 40)


func _root_step(parent: Node, n: String, pos: Vector3, source: Node) -> void:
	var st: Node3D = load(ROOT_STEP_SCENE).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	st.name = n
	st.position = pos
	_add(parent, st)
	st.set("source", st.get_path_to(source))
	st.set("rise_height", 12.0)
	st.set("linger", 1.0e9)


## Sóc trộm: 3 lần gặp (S1 bãi hoa ong, S2 thung lũng, S3 mê cung sương ban đêm → tổ sóc trên tán cây)
func _squirrel_routes() -> void:
	var g := _group(_gp, "Squirrel")
	var s1_pts := [[60, 97], [52, 92], [45, 91], [39, 84], [53, 79], [67, 85], [66, 109], [52, 111]]
	var s2_pts := [[139, 111], [149, 129], [151, 143], [177, 143], [179, 121], [175, 108], [151, 111]]
	var s1 := _squirrel(g, "Squirrel_S1", s1_pts, null, 1, false)
	s1.set("intro_text", "Sóc trộm ngắt mất nụ hoa của cọc dây leo số 3 rồi chạy! Đuổi theo – chém lúc nó dừng lại trêu!")
	var hive_trap := _gp.get_node("Z2_BaiHoaOng/BeehiveTrap")
	s1.set("throw_target", s1.get_path_to(hive_trap))
	s1.set("carry_color", Color(0.4, 0.55, 1.0))
	s1.set("carry_text", "Sóc ngậm nụ hoa chạy về phía tổ ong ở góc bãi! Bám theo xem nó giấu ở đâu.")
	s1.set("throw_text", "Sóc nhét nụ hoa vào tổ ong! Chém tổ ong để lấy lại.")
	var s2 := _squirrel(g, "Squirrel_S2", s2_pts, s1, 2, false)
	s2.set("intro_text", "Lại là con sóc đó! Nó chạy đường vòng – tìm lối tắt chặn đầu nó.")
	# S3: theo lời giải mê cung trong sương → leo gờ → tán cây → tổ
	var s3_pts := _s3_points()
	var s3 := _squirrel(g, "Squirrel_S3", s3_pts, s2, 3, true)
	s3.set("night_only", true)
	s3.set("final_encounter", true)
	s3.set("nest", _p(69, 11))
	s3.set("camp_spot", _p(111, 80))
	s3.set("intro_text", "Sóc trộm lẩn vào sương đêm! Chém lồng đom đóm để thấy đường.")
	_squirrel_nest(g, _p(69, 11))
	_note(60, 100, "S1 · Sóc cướp (1 nhát)")
	_note(139, 114, "S2 · Sóc rượt (2 nhát)")
	_note(55, 50, "S3 · Sóc bắt – ban đêm trong sương (3 nhát)")
	_note(69, 8, "★ Tổ sóc")


## Đường sóc S3: lời giải mê cung → hõm cuối mê cung → leo dây leo lên gờ → nấm → tán cây → tổ
func _s3_points() -> Array:
	var pts: Array = []
	for v in _maze_world_path():
		pts.append([v.x, v.z])
	pts.append_array([[18, 31], [21, 26], [33, 22], [43, 21], [53, 14], [63, 17]])
	return pts


func _squirrel(parent: Node, n: String, pts: Array, req: Node, hits: int, night: bool) -> Node3D:
	var sq: Node3D = load(S_SQUIRREL).new()
	sq.name = n
	var route := PackedVector3Array()
	for pt in pts:
		route.append(_p(pt[0], pt[1]))
	sq.position = route[0]
	_add(parent, sq)
	sq.set("route", route)
	sq.set("hits_required", hits)
	sq.set("night_only", night)
	if req:
		sq.set("requires", sq.get_path_to(req))
	return sq


func _squirrel_nest(parent: Node, pos: Vector3) -> void:
	var nest := Node3D.new()
	nest.name = "SquirrelNest"
	nest.position = pos
	_add(parent, nest)
	var twig := _mat("twig", Color(0.5, 0.36, 0.22))
	for i in 10:
		var a := i * TAU / 10.0
		var l := _mesh("Twig%d" % i, _cyl(0.06, 0.06, 1.3), twig, Vector3(cos(a) * 0.7, 0.25, sin(a) * 0.7))
		l.rotation = Vector3(PI / 2, -a, 0.2)
		_add(nest, l)
	_add(nest, _mesh("Bowl", _sphere(0.75), _mat("nest_bowl", Color(0.42, 0.3, 0.18)), Vector3(0, 0.05, 0)))
	_add(nest, _mesh("Acorns", _sphere(0.18), _mat("acorn", Color(0.65, 0.42, 0.2)), Vector3(0.2, 0.55, 0.1)))


## Hoa, đá trang trí: gom MultiMesh (mỗi màu hoa 1 MultiMesh, đá 1 MultiMesh) thay cho hàng trăm MeshInstance3D
func _decor() -> void:
	var g := _group(_root, "Decor")
	var flowers := [Color(1, 0.85, 0.3), Color(1, 0.55, 0.7), Color(0.75, 0.8, 1.0), Color(1, 1, 1)]
	var fl := [[], [], [], []]
	var rocks: Array = []
	var n := 0
	for c: Vector2i in _kind:
		if _kind[c] != K_GROUND:
			continue
		var r := _rng.randf()
		var base := Vector3(c.x * CELL - OX, _y(_h[c]), c.y * CELL - OZ)
		if r < 0.04:
			fl[n % 4].append(Transform3D(Basis(), base + Vector3(_rng.randf_range(0.4, 1.6), 0.0, _rng.randf_range(0.4, 1.6))))
			n += 1
		elif r < 0.06 and _edge_cell(c):
			var k := _rng.randf_range(0.4, 0.8)
			var b := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(k * 1.3, k * 0.7, k))
			rocks.append(Transform3D(b, base + Vector3(1, 0.1, 1)))
			n += 1
	for i in 4:
		_mm(g, "Flowers%d" % i, _flower_mesh(), _mat("flower%d" % i, flowers[i]), fl[i], false)
	var s := SphereMesh.new()
	s.radius = 0.5
	s.height = 1.0
	s.radial_segments = 6
	s.rings = 3
	_mm(g, "Rocks", s, _mat("rock", Color(0.5, 0.52, 0.5)), rocks, true)


func _edge_cell(c: Vector2i) -> bool:
	for d: Vector2i in DIRS.values():
		if not _walkable(c + d):
			return true
	return false


# =====================================================================
# Đồ vật
# =====================================================================

func _enemy(parent: Node, script_path: String, mx: float, mz: float, yaw := 0.0, active := true) -> Node3D:
	var e: Node3D = load(script_path).new()
	e.name = "%s%d" % [script_path.get_file().get_basename().to_pascal_case(), parent.get_child_count()]
	e.position = _p(mx, mz, 0.05) - _offset(parent)
	e.rotation.y = yaw
	e.set("start_active", active)
	_add(parent, e)
	return e


## Tổng vị trí của các node cha (để đặt con theo tọa độ thế giới; builder không xoay node nhóm)
func _offset(n: Node) -> Vector3:
	var o := Vector3.ZERO
	while n != null and n != _root:
		if n is Node3D:
			o += (n as Node3D).position
		n = n.get_parent()
	return o


func _log(parent: Node, mx: float, mz: float, yaw: float) -> void:
	var l: Node3D = load(S_LOG).new()
	l.name = "Log%d" % parent.get_child_count()
	l.position = _p(mx, mz)
	l.rotation.y = yaw
	_add(parent, l)


## Công tắc dùng chung (assets/models/button/tele_platform.tscn: Area3D + pressure_switch.gd + bệ / nút của nhóm;
## nút lún xuống và sáng xanh khi bị đè). Công tắc nặng (chỉ đá / Lợn rừng đè được) to hơn và có viền sắt.
func _switch(parent: Node, n: String, pos: Vector3, mode: int, pulse: float, heavy: bool) -> Node3D:
	var a: Node3D = load(SWITCH_MODEL).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	a.name = n
	a.position = pos - _offset(parent)
	_add(parent, a)
	a.set("mode", mode)
	a.set("heavy_only", heavy)
	if pulse > 0.0:
		a.set("pulse_time", pulse)
	if heavy:
		a.scale = Vector3.ONE * 1.25
		var rim := _mesh("Rim", _cyl(1.2, 1.2, 0.1), _mat("iron", Color(0.3, 0.3, 0.34)), Vector3(0, 0.04, 0))
		a.add_child(rim)
		rim.owner = _root
	return a


## Cổng chắn theo đoạn a → b: tường bụi (RootGate) – đủ điều kiện thì chìm xuống đất
func _gate_line(parent: Node, n: String, a: Vector3, b: Vector3, sources: Array, require_all: bool, stay_open: bool) -> Node3D:
	var g := Node3D.new()
	g.name = n
	g.set_script(load(S_GATE))
	g.position = (a + b) / 2.0
	var along := b - a
	along.y = 0.0
	var length := along.length()
	g.rotation.y = atan2(along.x, along.z)
	_add(parent, g)
	var bars := Node3D.new()
	bars.name = "Bars"
	_add(g, bars)
	# Hình: tường bụi (model bushwall qua HedgeWall, chỉ để nhìn – va chạm do Body bên dưới). Mở cổng thì chìm xuống.
	var hedge: StaticBody3D = load("res://entities/objects/hedge/hedge_wall.gd").new()
	hedge.name = "Hedge"
	hedge.rotation.y = PI / 2   # HedgeWall chạy theo trục X cục bộ, cổng chạy theo trục Z
	hedge.collision_layer = 0
	hedge.collision_mask = 0
	hedge.set("length", length + 0.4)
	hedge.set("height", GATE_HEDGE_H)
	hedge.set("depth", 1.8)
	_add(bars, hedge)
	g.set("open_depth", GATE_HEDGE_H + 1.2)
	var body := StaticBody3D.new()
	body.name = "Body"
	_add(g, body)
	_collider(body, _box_shape(Vector3(0.6, 6.0, length)), Vector3(0, 3.0, 0))
	var paths: Array[NodePath] = []
	for src: Node in sources:
		paths.append(g.get_path_to(src))
	g.set("sources", paths)
	g.set("require_all", require_all)
	g.set("stay_open", stay_open)
	return g


func _bell(parent: Node, n: String, pos: Vector3, color: Color, number: int, script_path := S_BELL) -> Node3D:
	var b := StaticBody3D.new()
	b.name = n
	b.position = pos
	b.set_script(load(script_path))
	_add(parent, b)
	var wood := _mat("wood", Color(0.4, 0.27, 0.15))
	_add(b, _mesh("Post", _box(Vector3(0.3, 3.0, 0.3)), wood, Vector3(-0.8, 1.5, 0)))
	_add(b, _mesh("Beam", _box(Vector3(1.4, 0.25, 0.3)), wood, Vector3(-0.2, 2.9, 0)))
	var bell := _mesh("BellMesh", _cyl(0.25, 0.6, 1.0), null, Vector3(0, 2.2, 0))
	_add(b, bell)
	_collider(b, CylinderShape3D.new(), Vector3(0, 1.3, 0))
	var cs: CylinderShape3D = b.get_child(b.get_child_count() - 1).shape
	cs.radius = 0.7
	cs.height = 2.6
	b.set("bell_mesh", bell)
	b.set("color", color)
	var lbl := Label3D.new()
	lbl.name = "Number"
	lbl.text = str(number)
	lbl.font_size = 96
	lbl.outline_size = 16
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.position = Vector3(0, 3.6, 0)
	_add(b, lbl)
	return b


func _water_wheel(parent: Node, n: String, pos: Vector3) -> Node3D:
	var w := StaticBody3D.new()
	w.name = n
	w.position = pos
	w.set_script(load(S_WHEEL))
	_add(parent, w)
	var cs := CylinderShape3D.new()
	cs.radius = 1.6
	cs.height = 1.0
	_collider(w, cs, Vector3(0, 1.8, 0), Vector3(0, 0, PI / 2))
	var wheel := Node3D.new()
	wheel.name = "Wheel"
	wheel.position = Vector3(0, 1.8, 0)
	wheel.rotation.y = PI / 2
	_add(w, wheel)
	for i in 8:
		var a := TAU * i / 8.0
		var paddle := _mesh("Paddle%d" % i, _box(Vector3(0.25, 1.6, 0.8)), _mat("wood", Color(0.4, 0.27, 0.15)), Vector3(cos(a) * 0.9, sin(a) * 0.9, 0))
		paddle.rotation.z = a
		_add(wheel, paddle)
	_add(wheel, _mesh("Hub", _cyl(0.35, 0.35, 0.9), _mat("stone", Color(0.55, 0.5, 0.42)), Vector3.ZERO, Vector3(PI / 2, 0, 0)))
	w.set("wheel", wheel)
	return w


func _lift(parent: Node, n: String, pos: Vector3, source: Node, rise: float) -> void:
	var l := AnimatableBody3D.new()
	l.name = n
	l.position = pos
	l.set_script(load(S_LIFT))
	_add(parent, l)
	_collider(l, _box_shape(Vector3(3.0, 0.4, 3.0)), Vector3.ZERO)
	_add(l, _mesh("Slab", _box(Vector3(3.0, 0.4, 3.0)), _mat("stone", Color(0.55, 0.5, 0.42)), Vector3.ZERO))
	_add(l, _mesh("Roots", _box(Vector3(2.0, rise, 1.4)), _mat("root", Color(0.45, 0.28, 0.15)), Vector3(0, -rise / 2.0 - 0.2, 0)))
	l.set("source", l.get_path_to(source))
	l.set("rise_height", rise)
	l.set("speed", 3.0)
	l.set("top_size", Vector2(3.0, 3.0))


func _stump(parent: Node, mx: float, mz: float) -> void:
	var st := StaticBody3D.new()
	st.name = "Stump_%d_%d" % [int(mx), int(mz)]
	st.position = _p(mx, mz)
	_add(parent, st)
	var cs := CylinderShape3D.new()
	cs.radius = 0.75
	cs.height = 2.0
	_collider(st, cs, Vector3(0, 1.0, 0))
	_add(st, _mesh("Wood", _cyl(0.65, 0.85, 1.6), _mat("stump", Color(0.42, 0.3, 0.2)), Vector3(0, 0.8, 0)))


func _chest(parent: Node, mx: float, mz: float, text: String, amount := 10) -> void:
	var c: Node3D = load(S_CHEST).new()
	c.name = "Chest_%d_%d" % [int(mx), int(mz)]
	c.position = _p(mx, mz) - _offset(parent)
	c.set("amber", amount)
	c.set("heal", amount >= 25)
	c.set("label_text", text)
	_add(parent, c)
	_note_at(_p(mx, mz, 1.8), "%s (%d Hổ phách)" % [text, amount])


## Hổ phách đặt sẵn (thưởng khám phá)
func _amber(parent: Node, mx: float, mz: float, text: String, amount := 5) -> void:
	var a: Node3D = load(S_AMBER).new()
	a.name = "Amber_%d_%d" % [int(mx), int(mz)]
	a.position = _p(mx, mz) - _offset(parent)
	a.set("amount", amount)
	_add(parent, a)
	_note_at(_p(mx, mz, 1.8), "%s (+%d)" % [text, amount])


func _fake_bush(parent: Node, pos: Vector3) -> void:
	var mesh: Mesh = load(BUSH_MESH)
	var mi := _mesh("FakeBush_%d" % int(pos.z), mesh, null, pos - _offset(parent))
	mi.rotation.y = _rng.randf() * TAU
	mi.scale = Vector3.ONE * 1.2
	_add(parent, mi)


func _flower_clump(parent: Node, pos: Vector3, c: Color) -> void:
	var g := Node3D.new()
	g.name = "FlowerHint%d" % parent.get_child_count()
	g.position = pos - _offset(parent)
	_add(parent, g)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = c
	mat.emission_enabled = true
	mat.emission = c
	mat.emission_energy_multiplier = 0.4
	for i in 5:
		var a := i * TAU / 5.0
		var f := _mesh("F%d" % i, _sphere(0.22), mat, Vector3(cos(a) * 0.45, 0.25, sin(a) * 0.45))
		_add(g, f)


func _campfire(parent: Node, mx: float, mz: float) -> void:
	var f := Node3D.new()
	f.name = "Campfire"
	f.position = _p(mx, mz) - _offset(parent)
	f.add_to_group("campfire", true)
	_add(parent, f)
	for i in 8:
		var a := i * TAU / 8.0
		var s := _mesh("Stone%d" % i, _sphere(0.22), _mat("rock", Color(0.5, 0.52, 0.5)), Vector3(cos(a) * 0.75, 0.12, sin(a) * 0.75))
		_add(f, s)
	for i in 3:
		var l := _mesh("Wood%d" % i, _cyl(0.09, 0.09, 1.0), _mat("log", Color(0.45, 0.3, 0.17)), Vector3(0, 0.2, 0))
		l.rotation = Vector3(PI / 2, i * PI / 3.0, 0.25)
		_add(f, l)
	for i in 3:
		var m := StandardMaterial3D.new()
		m.albedo_color = [Color(1, 0.45, 0.1), Color(1, 0.7, 0.2), Color(1, 0.95, 0.6)][i]
		m.emission_enabled = true
		m.emission = m.albedo_color
		m.emission_energy_multiplier = 2.0
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		var h := 0.9 - i * 0.2
		_add(f, _mesh("Flame%d" % i, _cyl(0.0, 0.22 - i * 0.05, h), m, Vector3(0, 0.3 + h / 2.0, 0)))
	var light := OmniLight3D.new()
	light.name = "Light"
	light.light_color = Color(1, 0.65, 0.3)
	light.light_energy = 1.6
	light.omni_range = 8.0
	light.position.y = 1.2
	_add(f, light)
	_note_at(f.position + Vector3(0, 2.2, 0), "Lửa trại (chưa có chức năng nghỉ / lưu)")


## Thợ rèn – mô hình tạm (thân tròn + đe), chờ model NPC
func _blacksmith(parent: Node, pos: Vector3) -> void:
	var g := StaticBody3D.new()
	g.name = "Blacksmith_NPC"
	g.position = pos - _offset(parent)
	g.add_to_group("npc", true)
	_add(parent, g)
	var cs := CapsuleShape3D.new()
	cs.radius = 0.6
	cs.height = 1.8
	_collider(g, cs, Vector3(0, 0.9, 0))
	_add(g, _mesh("Body", _cyl(0.55, 0.65, 1.3), _mat("npc_body", Color(0.45, 0.42, 0.5)), Vector3(0, 0.65, 0)))
	_add(g, _mesh("Head", _sphere(0.45), _mat("npc_head", Color(0.6, 0.58, 0.62)), Vector3(0, 1.55, 0)))
	_add(g, _mesh("Apron", _box(Vector3(0.8, 0.9, 0.1)), _mat("npc_apron", Color(0.5, 0.33, 0.2)), Vector3(0, 0.75, 0.55)))
	_add(g, _mesh("Anvil", _box(Vector3(1.0, 0.6, 0.5)), _mat("iron", Color(0.3, 0.3, 0.34)), Vector3(1.4, 0.3, 0.3)))
	var lbl := Label3D.new()
	lbl.name = "Name"
	lbl.text = "Thợ rèn"
	lbl.font_size = 64
	lbl.outline_size = 12
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.position = Vector3(0, 2.5, 0)
	_add(g, lbl)


func _hint(parent: Node, mx: float, mz: float, text: String) -> void:
	var h := _area("Hint_%d_%d" % [int(mx), int(mz)], S_HINT, Vector3(5, 4, 5))
	h.position = _p(mx, mz, 2.0) - _offset(parent)
	h.set("text", text)
	_add(parent, h)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.5, 0.9, 0.7)
	m.emission_enabled = true
	m.emission = Color(0.4, 0.9, 0.7)
	m.emission_energy_multiplier = 0.6
	_add(h, _mesh("Stone", _cyl(0.25, 0.45, 1.2), m, Vector3(0, -1.4, 0)))


func _note(mx: float, mz: float, text: String) -> void:
	_note_at(_p(mx, mz, 3.0), text)


func _note_at(pos: Vector3, text: String) -> void:
	var l := Label3D.new()
	l.name = "Note%d" % _notes.get_child_count()
	l.text = text
	l.position = pos
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.font_size = 48
	l.outline_size = 12
	l.pixel_size = 0.01
	l.modulate = Color(1, 0.95, 0.6)
	l.no_depth_test = true
	_add(_notes, l)


# =====================================================================
# Hỗ trợ
# =====================================================================

func _group(parent: Node, n: String) -> Node3D:
	var g := Node3D.new()
	g.name = n
	_add(parent, g)
	return g


func _area(n: String, script_path: String, size: Vector3) -> Area3D:
	var a := Area3D.new()
	a.name = n
	a.set_script(load(script_path))
	var cs := CollisionShape3D.new()
	cs.name = "Shape"
	cs.shape = _box_shape(size)
	a.add_child(cs)
	return a


func _collider(body: Node, shape: Shape3D, pos: Vector3, rot := Vector3.ZERO) -> void:
	var cs := CollisionShape3D.new()
	cs.name = "Shape%d" % body.get_child_count()
	cs.shape = shape
	cs.position = pos
	cs.rotation = rot
	_add(body, cs)


func _mesh(n: String, mesh: Mesh, mat: Material, pos: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = n
	mi.mesh = mesh
	mi.position = pos
	mi.rotation = rot
	if mat:
		mi.material_override = mat
	return mi


func _add(parent: Node, node: Node) -> void:
	if node.get_parent() == null:
		parent.add_child(node)
	_own(node)


func _own(node: Node) -> void:
	if node != _root:
		node.owner = _root
	if node.scene_file_path != "" and node != _root:
		return   # con của scene instance giữ nguyên
	for c in node.get_children():
		_own(c)


func _mat(key: String, c: Color) -> StandardMaterial3D:
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		_mats[key] = m
	return _mats[key]


func _box(s: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = s
	return b


func _sphere(r: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 8
	s.rings = 4
	return s


func _cyl(top: float, bottom: float, h: float) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = top
	m.bottom_radius = bottom
	m.height = h
	m.radial_segments = 8
	return m


func _box_shape(size: Vector3) -> BoxShape3D:
	var s := BoxShape3D.new()
	s.size = size
	return s


var _flower: Mesh
func _flower_mesh() -> Mesh:
	if _flower == null:
		var s := SphereMesh.new()
		s.radius = 0.12
		s.height = 0.16
		s.radial_segments = 6
		s.rings = 3
		_flower = s
	return _flower
