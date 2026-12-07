class_name MountainGameplay
extends RefCounted

## Lắp ghép toàn bộ gameplay NGOÀI TRỜI cho Map 4 v6 (`mountain_region.tscn`):
## - Tầng 1 thêm tuyến khai đá + `Arena01B_MineApproach` + cổng đá `Mine1Gate` chắn họng dốc lên Sân Cửa Mỏ 1.
## - Tầng 3: Xưởng Đá Bàn Lề (`Arena03_ForgeQuarry`) – bãi đánh quái + rương, không còn lối vòng / cầu tắt sang Hang Pha Lê.
## - Tầng 5: trụ bazan `SteppingStones` (`MountainRisingStones`) chìm dưới Sông Dung Nham Thượng, trồi lên khi Ấn 2 khóa.
##   Lối vào Mỏ Dung Nham luôn mở.
## - 3 Ấn Ký ngoài trời (`_build_seals`): mỗi bệ 3 Cọc Cộng Hưởng (1 cọc bị vật che: dây leo – Kiếm, tro – Quạt,
##   chuông xích – Súng), `SealDirector` thắp đĩa trên vách phong ấn Cổng Đại Lò Rèn và mở cổng Mỏ 1 (Ấn 1) / trụ bazan
##   (Ấn 2); đủ 3 ấn vách hạ, cổng mở. Sân Ấn 3 trang trí xưởng rèn cổ đổ nát (`ForgeRuins`).

const L := preload("res://tools/mountain_layout.gd")
const BUILDER := preload("res://tools/mountain_builder.gd")

const HUD_SCENE := preload("res://ui/hud/game_hud.tscn")
const S_HUD_HOST := preload("res://ui/hud/hud_host.gd")
const S_PLAYER := preload("res://entities/player_3d/foxy_3d.tscn")
const S_ARENA := preload("res://components/arena_encounter.gd")
const S_KILL := preload("res://components/kill_zone.gd")
const S_LAVA_HAZARD := preload("res://components/hazards/lava_hazard_zone.gd")
const S_GORGE_MIST := preload("res://components/mountain/gorge_mist.gd")
const S_METEOR_ZONE := preload("res://components/hazards/volcanic_meteor_zone.gd")
const S_CAVE_PORTAL := preload("res://components/mountain_cave_portal.gd")
const S_SEAL_DIRECTOR := preload("res://components/mountain/mountain_seal_director.gd")
const S_SEED := preload("res://components/collectible_seed.gd")
const S_AMBER := preload("res://components/pickups/amber_pickup.gd")

const CAVES_SCENE_PATH := "res://levels/mountain/mountain_caves.tscn"

# Scenes Núi Đá ngoài trời
const CRACKED_BOULDER_SCENE := preload("res://entities/objects/mountain/mountain_cracked_boulder.tscn")
const HINGED_RAMP_SCENE := preload("res://entities/objects/mountain/mountain_hinged_ramp.tscn")
const TOPPLE_PILLAR_SCENE := preload("res://entities/objects/mountain/mountain_topple_pillar.tscn")
const RUNE_GATE_SCENE := preload("res://entities/objects/mountain/mountain_rune_gate.tscn")
const RESONANCE_STAKE_SCENE := preload("res://entities/objects/mountain/mountain_resonance_stake.tscn")
const STEPPING_STONE_SCENE := preload("res://entities/objects/mountain/basalt_stepping_stone.tscn")
const HOLLOW_VINES_SCENE := preload("res://entities/objects/mountain/mountain_hollow_vines.tscn")
const ASH_HEAP_SCENE := preload("res://entities/objects/mountain/mountain_ash_heap.tscn")
const CHAIN_BELL_SCENE := preload("res://entities/objects/mountain/mountain_chain_bell.tscn")
const FORGE_GATE_SCENE := preload("res://entities/objects/mountain/mountain_forge_gate.tscn")
const ANCIENT_TREE_SCENE := preload("res://entities/objects/trees/ancient_tree.tscn")
const S_FORGE_RUIN := preload("res://entities/objects/mountain/forge_ruin_prop.gd")

# Scenes dùng chung
const CHECKPOINT_SCENE := preload("res://assets/models/checkpoint/checkpoint.tscn")
const HINT_STONE_SCENE := preload("res://entities/objects/desert/desert_hint_stone.tscn")
const WEAPON_WINDMILL_SCENE := preload("res://entities/objects/desert/desert_weapon_windmill.tscn")
const WEAPON_TARGET_SCENE := preload("res://entities/objects/desert/desert_weapon_target.tscn")
const WOOD_CHEST_SCENE := preload("res://entities/objects/chests/wood_chest.tscn")
const SILVER_CHEST_SCENE := preload("res://entities/objects/chests/silver_chest.tscn")
const SILVER_CHEST_LOCKED_SCENE := preload("res://entities/objects/chests/silver_chest_locked.tscn")
const GOLD_CHEST_SCENE := preload("res://entities/objects/chests/gold_chest.tscn")
const GOLD_CHEST_LOCKED_SCENE := preload("res://entities/objects/chests/gold_chest_locked.tscn")

# Quái Núi
const E_BAT := preload("res://entities/enemies/mountain/mountain_bat.gd")
const E_MOLE := preload("res://entities/enemies/mountain/mountain_mole.gd")
const E_PANGOLIN := preload("res://entities/enemies/mountain/mountain_pangolin.gd")
const E_BEAST := preload("res://entities/enemies/mountain/mountain_crystal_beast.gd")
const E_CRYSTAL_GOLEM := preload("res://entities/enemies/mountain/mountain_crystal_golem.gd")
const E_LAVA_GOLEM := preload("res://entities/enemies/mountain/mountain_lava_golem.gd")
const E_CRYSTAL_TITAN := preload("res://entities/enemies/mountain/mountain_crystal_titan.gd")
const E_LAVA_TITAN := preload("res://entities/enemies/mountain/mountain_lava_titan.gd")

var _root: Node3D
var _builder: Object
var _gp: Node3D
var _puzzles: Node3D
var _arenas: Node3D
var _secrets: Node3D
var _hazards: Node3D
var _cave_portals: Node3D

## Thời gian một cọc giữ sáng chờ cả cụm (giây)
const SEAL_STAKE_RESET := 6.0


func build(builder: Object, root: Node3D) -> void:
	_builder = builder
	_root = root
	_gp = _group(_root, "Gameplay")
	_puzzles = _group(_gp, "MainPuzzles")
	_cave_portals = _group(_gp, "CavePortals")
	_arenas = _group(_gp, "Arenas")
	_secrets = _group(_gp, "SecretAreas")
	_hazards = _group(_gp, "Hazards")

	_build_puzzles_and_gates()
	_build_seals()
	_build_cave_portals()
	_build_hazards()
	_build_arenas_and_goal()
	_build_secret_areas()
	_build_checkpoints()
	_build_hint_stones()
	_build_kill_zone()
	_build_player_and_hud()
	_set_owner_recursive(_gp, _root)


# =====================================================================
# A. Cơ Quan Búa Ngoài Trời
# =====================================================================

func _build_puzzles_and_gates() -> void:
	# 1. Đá nứt thực hành ngay tại Trạm Khởi Đầu Chân Núi (y=3m)
	var hub_boulder := _cracked_boulder(_puzzles, "HubPracticeBoulder", BUILDER.p_at(-11.0, 156.0), deg_to_rad(30.0))
	var hub_chest := _chest(_puzzles, "Chest_HubPractice", BUILDER.p_at(-14.0, 158.0), 25, true, "Rương Thợ Rèn", true, [hub_boulder], "Đập vỡ tảng đá nứt bằng Búa!", "silver")
	hub_chest.rotation.y = deg_to_rad(-135.0)

	# 2. Cột Đá Đổ ở Tầng 1 bắc qua khe núi Gorge_LowerTopple tới Hang Nhỏ Thác Nước
	var nw_pillar := _topple_pillar(_puzzles, "MountainTopplePillar_NW", BUILDER.p_at(-44.0, 76.6), 0.0, Vector3.ONE * 1.35)
	nw_pillar.set("announce_camera", false)
	nw_pillar.set("shaft_segments", 2)  # thân cột ~16,7 m: đổ xuống vươn hết khe 15 m

	# 2B. Cổng đá (cổng rune) chắn họng dốc lên Sân Cửa Mỏ 1 (Tầng 1 Đông) – không nguồn, chỉ bộ điều phối 3 Ấn mở
	# khi xong Ấn 1. Khe đáy rộng ~3,6 m, cánh cửa rộng 4,9 m / cao 4,3 m (> tầm nhảy ~3 m) → kín khe ở scale 1.
	var m1_gate := _rune_gate(_puzzles, "Mine1Gate", BUILDER.p_at(L.MINE1_GATE_POS.x, L.MINE1_GATE_POS.y), 0.0, [], true)
	m1_gate.set("announce", false)
	# Bia gợi ý ở miệng khe phía Nam cổng (nền phẳng 13 m, lệch Đông khỏi lối đi giữa khe x 21,7..25,3).
	_hint_stone(_puzzles, "Hint_Mine1Gate", BUILDER.p_at(26.0, 73.5),
		"Cổng đá Mỏ 1 bị phong ấn – thắp Ấn Ký ở gốc cổ thụ phía Tây (chém dây leo, đập Búa tụ lực)")


# =====================================================================
# A2. 3 Ấn Ký ngoài trời, Cổng Đại Lò Rèn (vách phong ấn) & bộ điều phối
# =====================================================================

func _build_seals() -> void:
	# Ấn 1 – hốc Cổ thụ dưới chân đồi Bãi Khai Đá Đông (Tầng 1): dây leo (Kiếm) che cọc A trong hốc; xong → cổng
	# Mỏ 1 mở. Chỉ cần Kiếm + Búa (có từ đầu map). Toạ độ con đo cho cây scale 1, hốc quay +Z của `Seal1_Site`.
	var site := Node3D.new()
	site.name = "Seal1_Site"
	site.position = BUILDER.p_at(L.SEAL1_TREE.x, L.SEAL1_TREE.y)
	site.rotation.y = deg_to_rad(L.SEAL1_TREE_YAW_DEG)
	_add(_puzzles, site)
	var tree := ANCIENT_TREE_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
	tree.name = "AncientTree"
	_add(site, tree)
	var vines := _cover(site, HOLLOW_VINES_SCENE, "HollowVines", Vector3(0.25, 0.0, 2.66))
	var s1a := _resonance_stake(site, "Seal1_Stake_A", Vector3(0.25, -0.15, 1.86), SEAL_STAKE_RESET)
	var s1b := _resonance_stake(site, "Seal1_Stake_B", _site_ground(site, Vector3(0.25 - 2.6, 0.0, 4.8)), SEAL_STAKE_RESET)
	var s1c := _resonance_stake(site, "Seal1_Stake_C", _site_ground(site, Vector3(0.25 + 2.6, 0.0, 4.8)), SEAL_STAKE_RESET)
	_link_stake_partners([s1a, s1b, s1c])
	s1a.set("cover_source", s1a.get_path_to(vines))

	# Ấn 2 – thềm cửa ra Hang Pha Lê (Tầng 5 Đông, chỗ Ấn 1 cũ): tro núi lửa (Quạt) vùi cọc A; xong → trụ bazan trồi.
	var c2 := L.SEAL2_CENTER
	var s2a := _resonance_stake(_puzzles, "Seal2_Stake_A", BUILDER.p_at(c2.x - 2.5, c2.y - 1.5), SEAL_STAKE_RESET)
	var ash := _cover(_puzzles, ASH_HEAP_SCENE, "AshHeap", s2a.position)
	var s2b := _resonance_stake(_puzzles, "Seal2_Stake_B", BUILDER.p_at(c2.x + 2.5, c2.y - 1.5), SEAL_STAKE_RESET)
	var s2c := _resonance_stake(_puzzles, "Seal2_Stake_C", BUILDER.p_at(c2.x, c2.y + 2.5), SEAL_STAKE_RESET)
	_link_stake_partners([s2a, s2b, s2c])
	s2a.set("cover_source", s2a.get_path_to(ash))

	# Ấn 3 – Tiền Sảnh Đỉnh: chuông xích (Súng) chụp cọc A; đủ 3 ấn → Cổng Đại Lò Rèn mở.
	var c3 := L.SEAL3_CENTER
	var s3a := _resonance_stake(_puzzles, "Seal3_Stake_A", BUILDER.p_at(c3.x, c3.y - 2.5), SEAL_STAKE_RESET)
	var bell := _cover(_puzzles, CHAIN_BELL_SCENE, "ChainBell", s3a.position)
	var s3b := _resonance_stake(_puzzles, "Seal3_Stake_B", BUILDER.p_at(c3.x - 2.2, c3.y + 1.5), SEAL_STAKE_RESET)
	var s3c := _resonance_stake(_puzzles, "Seal3_Stake_C", BUILDER.p_at(c3.x + 2.2, c3.y + 1.5), SEAL_STAKE_RESET)
	_link_stake_partners([s3a, s3b, s3c])
	s3a.set("cover_source", s3a.get_path_to(bell))

	_build_forge_ruins()

	# Cổng Đại Lò Rèn (mặt trước quay Nam) + tường vô hình 2 bên → không đi vòng qua cổng.
	var gate := FORGE_GATE_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
	gate.name = "ForgeGate"
	gate.position = BUILDER.p_at(L.FORGE_GATE_POS.x, L.FORGE_GATE_POS.y)
	_add(_puzzles, gate)
	_forge_gate_walls(_puzzles, gate.position.y)

	var stones := _root.get_node_or_null("SteppingStones")
	var m1_gate := _puzzles.get_node_or_null("Mine1Gate")
	var director := Node3D.new()
	director.name = "SealDirector"
	director.set_script(S_SEAL_DIRECTOR)
	director.position = gate.position
	_add(_puzzles, director)
	_set_nodepath_array(director, "seals", [s1a, s2a, s3a])
	_set_nodepath_array(director, "reveals", [m1_gate, stones])
	director.set("forge_gate", director.get_path_to(gate))


## Đồ trang trí xưởng rèn cổ đổ nát quanh sân Ấn 3 (`L.FORGE_RUINS`), mỗi vật đặt trên mặt đất dò bằng `p_at`.
func _build_forge_ruins() -> void:
	var g := _group(_puzzles, "ForgeRuins")
	var counts := {}
	for r: Array in L.FORGE_RUINS:
		var kind := String(r[0])
		counts[kind] = int(counts.get(kind, 0)) + 1
		var prop := StaticBody3D.new()
		prop.set_script(S_FORGE_RUIN)
		prop.name = "%s_%d" % [kind, int(counts[kind])]
		prop.set("kind", kind)
		prop.position = BUILDER.p_at(float(r[1]), float(r[2]))
		prop.rotation.y = deg_to_rad(float(r[3]))
		prop.scale = Vector3.ONE * float(r[4])
		_add(g, prop)


## Vật che cọc A (dây leo / tro / chuông xích)
func _cover(parent: Node, scene: PackedScene, node_name: String, pos: Vector3) -> Node3D:
	var c := scene.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
	c.name = node_name
	c.position = pos
	_add(parent, c)
	return c


## Toạ độ cục bộ trong `site` đặt sát mặt đất (dò địa hình tại điểm thế giới tương ứng).
func _site_ground(site: Node3D, local: Vector3) -> Vector3:
	var w := site.transform * local
	var g := BUILDER.p_at(w.x, w.z)
	return Vector3(local.x, g.y - site.position.y, local.z)


## 2 hộp tường vô hình cao `FORGE_GATE_WALL_HEIGHT` m trên mặt đất cao nhất của đoạn, chân dưới mặt đất
## thấp nhất (đoạn Tây băng qua khe dung nham, đoạn Đông leo lên sườn núi).
func _forge_gate_walls(parent: Node, gate_y: float) -> void:
	var body := StaticBody3D.new()
	body.name = "ForgeGateWalls"
	body.add_to_group("bullet_pass_through", true)
	body.add_to_group("xray_ignore", true)
	_add(parent, body)
	var z := L.FORGE_GATE_POS.y
	var t := L.FORGE_GATE_WALL_THICK
	for i in L.FORGE_GATE_WALLS.size():
		var seg: Vector2 = L.FORGE_GATE_WALLS[i]
		var lo := gate_y
		var hi := gate_y
		var x := seg.x
		while x <= seg.y + 0.01:
			for dz in [-t, 0.0, t]:
				var h := BUILDER.terrain_height_at(x, z + dz)
				lo = minf(lo, h)
				hi = maxf(hi, h)
			x += 0.5
		var bottom := lo - 2.0
		var top := hi + L.FORGE_GATE_WALL_HEIGHT
		var cs := CollisionShape3D.new()
		cs.name = "Wall_%d" % i
		var box := BoxShape3D.new()
		box.size = Vector3(seg.y - seg.x, top - bottom, t)
		cs.shape = box
		cs.position = Vector3((seg.x + seg.y) * 0.5, (top + bottom) * 0.5, z)
		_add(body, cs)


func _build_cave_portals() -> void:
	for cp: Array in L.EXTERIOR_CAVE_PORTALS:
		var pname := String(cp[0])
		var px := float(cp[1])
		var pz := float(cp[2])
		var rot_deg := float(cp[3])
		var target_portal := String(cp[4])
		var msg := String(cp[5])
		var glow_col: Color = cp[6]
		var arrive_dist := 2.6 if pname == "Portal_Crystal2_South" else 3.2

		var portal: Area3D = S_CAVE_PORTAL.new()
		portal.name = pname
		portal.position = BUILDER.p_at(px, pz)
		portal.rotation.y = deg_to_rad(rot_deg)
		portal.set("target_scene", CAVES_SCENE_PATH)
		portal.set("target_portal", target_portal)
		portal.set("transition_message", msg)
		portal.set("glow_color", glow_col)
		portal.set("arrive_distance", arrive_dist)
		_add(_cave_portals, portal)


# =====================================================================
# B. Nguy hiểm Môi trường: Thiên Thạch Núi Cao & Dung Nham Đỉnh -> Sườn Đông
# =====================================================================

func _build_hazards() -> void:
	var khe_hz := Area3D.new()
	khe_hz.name = "LavaHazardZone_KheLoRen"
	khe_hz.position = Vector3(45.5, 63.8, -150.0)
	khe_hz.set_script(S_LAVA_HAZARD)
	khe_hz.set("damage_amount", 15)
	khe_hz.set("safe_return_pos", BUILDER.p_at(35.0, -146.0))
	khe_hz.collision_layer = 0
	khe_hz.collision_mask = 3
	_add(_hazards, khe_hz)
	var khe_cs := CollisionShape3D.new()
	khe_cs.name = "CollisionShape3D"
	var khe_box := BoxShape3D.new()
	khe_box.size = Vector3(9.0, 2.6, 44.0)
	khe_cs.shape = khe_box
	_add(khe_hz, khe_cs)
	var pool_cs := CollisionShape3D.new()
	pool_cs.name = "Col_FallPool"          # bàu dung nham loe rộng trước thác KheDrop
	pool_cs.position = Vector3(-9.5, 0.0, 20.5)
	var pool_box := BoxShape3D.new()
	pool_box.size = Vector3(17.0, 2.6, 11.0)
	pool_cs.shape = pool_box
	_add(khe_hz, pool_cs)

	var upper_hz := Area3D.new()
	upper_hz.name = "LavaHazardZone_Upper"
	upper_hz.position = Vector3(54.0, 52.8, -104.0)
	upper_hz.set_script(S_LAVA_HAZARD)
	upper_hz.set("damage_amount", 15)
	upper_hz.set("safe_return_pos", BUILDER.p_at(50.0, -112.0))
	upper_hz.collision_layer = 0
	upper_hz.collision_mask = 3
	_add(_hazards, upper_hz)
	for col_def: Array in [
		["Col_Parkour", Vector3(-21.0, 0.0, 3.5), Vector3(15.0, 2.8, 45.0)],
		["Col_SouthBend", Vector3(12.0, 0.0, 24.5), Vector3(56.0, 2.8, 15.0)],
		["Col_EastRiver", Vector3(38.0, 0.0, 10.0), Vector3(11.5, 2.8, 72.0)],
	]:
		var u_cs := CollisionShape3D.new()
		u_cs.name = String(col_def[0])
		u_cs.position = col_def[1]
		var u_box := BoxShape3D.new()
		u_box.size = col_def[2]
		u_cs.shape = u_box
		_add(upper_hz, u_cs)

	var flank_hz := Area3D.new()
	flank_hz.name = "LavaHazardZone_EastFlank"
	flank_hz.position = Vector3(95.0, 29.5, -6.0)
	flank_hz.set_script(S_LAVA_HAZARD)
	flank_hz.set("damage_amount", 15)
	flank_hz.set("safe_return_pos", BUILDER.p_at(81.0, -8.5))
	flank_hz.collision_layer = 0
	flank_hz.collision_mask = 3
	_add(_hazards, flank_hz)
	var flank_cs := CollisionShape3D.new()
	flank_cs.name = "CollisionShape3D"
	var flank_box := BoxShape3D.new()
	flank_box.size = Vector3(14.0, 2.4, 62.0)
	flank_cs.shape = flank_box
	_add(flank_hz, flank_cs)

	var meteor_hz := Area3D.new()
	meteor_hz.name = "VolcanicMeteorZone"
	meteor_hz.position = BUILDER.p_at(12.0, -112.0)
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
	met_box.size = Vector3(30.0, 10.0, 24.0)
	met_cs.shape = met_box
	met_cs.position.y = 4.0
	_add(meteor_hz, met_cs)

	var river_hz := Area3D.new()
	river_hz.name = "WaterHazardZone_SongNuiXanh"
	river_hz.set_script(S_LAVA_HAZARD)
	river_hz.set("damage_amount", 0)  # nước không trừ máu, chỉ đưa về checkpoint (dung nham mới trừ)
	river_hz.set("safe_return_pos", BUILDER.p_at(14.0, 84.0))
	river_hz.set("hazard_message", "Rơi xuống sông – đưa về checkpoint gần nhất!")
	river_hz.set("return_to_nearest_checkpoint", true)
	river_hz.set("max_checkpoint_dist", 180.0)
	river_hz.collision_layer = 0
	river_hz.collision_mask = 3
	_add(_hazards, river_hz)
	var river_pts: PackedVector2Array = _builder.fresh_rivers.get("SongNuiXanh", PackedVector2Array())
	for seg_i in river_pts.size() - 1:
		var a: Vector2 = river_pts[seg_i]
		var b: Vector2 = river_pts[seg_i + 1]
		var seg_vec: Vector2 = b - a
		var seg_len: float = seg_vec.length()
		if seg_len < 0.1:
			continue
		var mid: Vector2 = (a + b) * 0.5
		var r_cs := CollisionShape3D.new()
		r_cs.name = "Col_Seg_%d" % seg_i
		r_cs.position = Vector3(mid.x, 10.45, mid.y)
		r_cs.rotation.y = atan2(seg_vec.x, seg_vec.y)
		var r_box := BoxShape3D.new()
		r_box.size = Vector3(6.2, 4.0, seg_len + 0.6)
		r_cs.shape = r_box
		_add(river_hz, r_cs)

	# Đáy khe núi cạn không có lối lên: lấp sương, vừa rơi khỏi miệng hố `MIST_FALL` m → về checkpoint gần nhất
	# đã chạm, không mất máu
	var gorge_hz := Area3D.new()
	gorge_hz.name = "GorgeReturnZone"
	gorge_hz.set_script(S_LAVA_HAZARD)
	gorge_hz.set("damage_amount", 0)
	gorge_hz.set("hazard_message", "Rơi xuống khe núi – đưa về checkpoint gần nhất!")
	gorge_hz.set("return_to_nearest_checkpoint", true)
	gorge_hz.set("max_checkpoint_dist", 180.0)
	gorge_hz.set("reached_checkpoints_only", true)
	gorge_hz.collision_layer = 0
	gorge_hz.collision_mask = 3
	_add(_hazards, gorge_hz)
	for pit: Array in L.MIST_PITS:
		var p_size := Vector2(float(pit[3]) - float(pit[1]), float(pit[4]) - float(pit[2]))
		var p_mid := Vector2(float(pit[1]) + float(pit[3]), float(pit[2]) + float(pit[4])) * 0.5
		var p_top := float(pit[5]) - L.MIST_FALL
		var p_bottom := float(pit[6]) - 3.0
		var p_cs := CollisionShape3D.new()
		p_cs.name = "Col_%s" % pit[0]
		p_cs.position = Vector3(p_mid.x, (p_top + p_bottom) * 0.5, p_mid.y)
		var p_box := BoxShape3D.new()
		p_box.size = Vector3(p_size.x, p_top - p_bottom, p_size.y)
		p_cs.shape = p_box
		_add(gorge_hz, p_cs)
		var mist := S_GORGE_MIST.new()
		mist.name = String(pit[0])
		mist.cells = _pit_cells(pit, p_mid)
		mist.position = Vector3(p_mid.x, float(pit[5]) - L.MIST_DROP, p_mid.y)
		_add(_hazards, mist)


## Các ô 2 m (so với `mid`) trong khung hố có địa hình thấp hơn mặt sương ở tâm hoặc mép ô
func _pit_cells(pit: Array, mid: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	var top := float(pit[5]) - L.MIST_DROP
	var x := float(pit[1]) + 1.0
	while x < float(pit[3]):
		var z := float(pit[2]) + 1.0
		while z < float(pit[4]):
			for o: Vector2 in [Vector2.ZERO, Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				if _builder.terrain_height_at(x + o.x, z + o.y) < top:
					out.append(Vector2(x, z) - mid)
					break
			z += 2.0
		x += 2.0
	return out


# =====================================================================
# C. 7 Đấu Trường Ngoài Trời
# =====================================================================

func _build_arenas_and_goal() -> void:
	# 1. Arena01_QuarrySkirmish — Cao Nguyên Thông Xanh Tầng 1 (-16, 88, y=13m)
	var a01 := _arena(_arenas, "Arena01_QuarrySkirmish", BUILDER.p_at(-16.0, 88.0), 10.5, "Cao Nguyên Thông Xanh", 1)
	var w1_01 := a01.get_node("Wave1")
	_enemy(w1_01, E_BAT, Vector3(-2.4, 1.6, -2.0), 0.0, false)
	_enemy(w1_01, E_BAT, Vector3(2.4, 1.6, -1.5), 0.0, false)
	_enemy(w1_01, E_PANGOLIN, Vector3(0.0, 0.05, 2.5), PI, false)
	_enemy(w1_01, E_MOLE, Vector3(2.0, 0.05, 1.0), -PI * 0.5, false)
	var a01_chest := _chest(_arenas, "Chest_Arena01", BUILDER.p_at(-25.0, 90.0), 20, false, "Rương Cao Nguyên Thông", true, [], "", "wood")
	_set_nodepath_array(a01, "reward_gates", [a01_chest])

	# 1B. Arena01B_MineApproach — Bãi Khai Đá Đông trước Mỏ 1 (22, 82, y=13m)
	var a01b := _arena(_arenas, "Arena01B_MineApproach", BUILDER.p_at(22.0, 82.0), 9.8, "Bãi Khai Đá Đông")
	var w1_01b := a01b.get_node("Wave1")
	_enemy(w1_01b, E_BAT, Vector3(-2.5, 1.6, -2.0), 0.0, false)
	_enemy(w1_01b, E_MOLE, Vector3(2.5, 0.05, -2.0), 0.0, false)
	_enemy(w1_01b, E_PANGOLIN, Vector3(0.0, 0.05, 2.4), PI, false)
	var w2_01b := a01b.get_node("Wave2")
	_enemy(w2_01b, E_PANGOLIN, Vector3(-2.0, 0.05, -1.5), 0.0, false)
	_enemy(w2_01b, E_BEAST, Vector3(2.5, 0.05, 1.8), PI, false)
	var a01b_chest := _chest(_arenas, "Chest_Arena01B", BUILDER.p_at(31.0, 84.0), 25, true, "Rương Bãi Khai Đá", true, [], "", "silver")
	_set_nodepath_array(a01b, "reward_gates", [a01b_chest])

	# 2. Arena02_MidPlateau — Cao Nguyên Giữa Núi Tầng 3 (-18, -2, y=29m)
	var a02 := _arena(_arenas, "Arena02_MidPlateau", BUILDER.p_at(-18.0, -2.0), 10.5, "Cao Nguyên Giữa Núi")
	var w1_02 := a02.get_node("Wave1")
	_enemy(w1_02, E_PANGOLIN, Vector3(-2.5, 0.05, 0.0), PI * 0.5, false)
	_enemy(w1_02, E_MOLE, Vector3(2.0, 0.05, -2.4), 0.0, false)
	_enemy(w1_02, E_BAT, Vector3(0.0, 1.6, -1.5), 0.0, false)
	var w2_02 := a02.get_node("Wave2")
	_enemy(w2_02, E_PANGOLIN, Vector3(-2.2, 0.05, -1.8), 0.0, false)
	_enemy(w2_02, E_BEAST, Vector3(2.8, 0.05, 2.0), PI, false)

	# 3. Arena03_ForgeQuarry — Xưởng Đá Bàn Lề Tầng 3 (36, -5, y=31m)
	var a03 := _arena(_arenas, "Arena03_ForgeQuarry", BUILDER.p_at(36.0, -5.0), 9.8, "Xưởng Đá Bàn Lề")
	var w1_03 := a03.get_node("Wave1")
	_enemy(w1_03, E_PANGOLIN, Vector3(-2.6, 0.05, -2.0), 0.0, false)
	_enemy(w1_03, E_MOLE, Vector3(2.6, 0.05, -2.0), 0.0, false)
	_enemy(w1_03, E_BEAST, Vector3(0.0, 0.05, 2.8), PI, false)
	var w2_03 := a03.get_node("Wave2")
	_enemy(w2_03, E_CRYSTAL_GOLEM, Vector3(0.0, 0.05, -1.5), 0.0, false)
	_enemy(w2_03, E_BEAST, Vector3(-3.2, 0.05, 2.0), PI, false)
	_enemy(w2_03, E_BAT, Vector3(3.0, 1.6, 1.0), -PI * 0.5, false)
	var a03_chest := _chest(_arenas, "Chest_Arena03", BUILDER.p_at(52.0, -10.0), 30, true, "Rương Xưởng Đá", true, [], "", "silver")
	_set_nodepath_array(a03, "reward_gates", [a03_chest])

	# 4. Arena04_CrystalMouth — Sân Trước Hang Pha Lê (-14, -36, y=35m)
	var a04 := _arena(_arenas, "Arena04_CrystalMouth", BUILDER.p_at(-14.0, -36.0), 10.0, "Sân Cửa Hang Pha Lê")
	var w1_04 := a04.get_node("Wave1")
	_enemy(w1_04, E_PANGOLIN, Vector3(-2.5, 0.05, -2.0), 0.0, false)
	_enemy(w1_04, E_PANGOLIN, Vector3(2.5, 0.05, -2.0), 0.0, false)
	_enemy(w1_04, E_BEAST, Vector3(0.0, 0.05, 2.6), PI, false)
	var w2_04 := a04.get_node("Wave2")
	_enemy(w2_04, E_CRYSTAL_GOLEM, Vector3(0.0, 0.05, -1.8), 0.0, false)
	_enemy(w2_04, E_MOLE, Vector3(-3.0, 0.05, 2.0), PI, false)
	_enemy(w2_04, E_MOLE, Vector3(3.0, 0.05, 2.0), PI, false)
	var a04_chest := _chest(_arenas, "Chest_Arena04", BUILDER.p_at(-4.0, -36.0), 25, true, "Rương Sân Hang Pha Lê", true, [], "", "silver")
	_set_nodepath_array(a04, "reward_gates", [a04_chest])

	# 5. Arena05_MeteorRidge — Cánh Đồng Thiên Thạch Tầng 5 (12, -112, y=55m)
	var a05 := _arena(_arenas, "Arena05_MeteorRidge", BUILDER.p_at(12.0, -112.0), 10.5, "Cánh Đồng Thiên Thạch")
	var w1_05 := a05.get_node("Wave1")
	_enemy(w1_05, E_LAVA_TITAN, Vector3(0.0, 0.05, -2.0), 0.0, false)
	_enemy(w1_05, E_BAT, Vector3(-3.0, 1.6, 2.0), PI, false)
	_enemy(w1_05, E_BAT, Vector3(3.0, 1.6, 2.0), PI, false)
	var w2_05 := a05.get_node("Wave2")
	_enemy(w2_05, E_LAVA_GOLEM, Vector3(-2.5, 0.05, -1.5), 0.0, false)
	_enemy(w2_05, E_BEAST, Vector3(2.8, 0.05, 2.0), PI, false)
	_enemy(w2_05, E_PANGOLIN, Vector3(0.0, 0.05, 2.6), PI, false)

	# 6. Arena06_SummitClimax — Đấu Trường Đỉnh Núi (26, -146, y=71m)
	var a06 := _arena(_arenas, "Arena06_SummitClimax", BUILDER.p_at(26.0, -146.0), 11.5, "Đấu Trường Đỉnh Núi")
	var w1_06 := a06.get_node("Wave1")
	_enemy(w1_06, E_LAVA_GOLEM, Vector3(-3.0, 0.05, -2.5), 0.0, false)
	_enemy(w1_06, E_PANGOLIN, Vector3(3.0, 0.05, -2.5), 0.0, false)
	_enemy(w1_06, E_BEAST, Vector3(-3.2, 0.05, 3.0), PI, false)
	_enemy(w1_06, E_BEAST, Vector3(3.2, 0.05, 3.0), PI, false)
	var w2_06 := a06.get_node("Wave2")
	_enemy(w2_06, E_LAVA_TITAN, Vector3(0.0, 0.05, -2.0), 0.0, false)
	_enemy(w2_06, E_CRYSTAL_TITAN, Vector3(-3.2, 0.05, 1.5), PI * 0.5, false)
	_enemy(w2_06, E_LAVA_GOLEM, Vector3(3.2, 0.05, 1.5), -PI * 0.5, false)

	# Rương thưởng đấu trường đỉnh – phía Nam tuyến Cổng Đại Lò Rèn
	var final_chest := _chest(_arenas, "Chest_CalderaGold", BUILDER.p_at(80.0, -146.0), 50, true, "Kho Báu Đỉnh Núi", true, [], "", "gold")
	_set_nodepath_array(a06, "reward_gates", [final_chest])


# =====================================================================
# D. Khu Ẩn Ngoài Trời (`Secret01` cửa hang & `Secret02` Đảo Đông)
# =====================================================================

func _build_secret_areas() -> void:
	# 1. Tảng đá nứt cỡ lớn ngoài trời chặn kín cửa vòm Hang Secret 01 (33.5, 150)
	var s1 := _group(_secrets, "Secret01_ExternalApproach")
	var s1_boulder := _cracked_boulder(s1, "Secret01_CrackedBoulder", BUILDER.p_at(33.5, 150.0, -0.10), PI * 0.5)
	s1_boulder.scale = Vector3(2.25, 2.55, 1.85)
	_root.set_editable_instance(s1_boulder, true)
	var s1_vis := s1_boulder.get_node_or_null("Visual") as Node3D
	if s1_vis != null:
		s1_vis.position.y = -0.52
	_attach_anti_jump_col(s1_boulder, "AntiJumpCol", Vector3(3.4, 3.6, 1.5), Vector3(0.0, 2.2, 0.0))

	# 2. Secret02_HammerAndGunChasmTarget (Tầng 3 Đông)
	var s2 := _group(_secrets, "Secret02_HammerAndGunChasmTarget")
	var s2_ramp := _hinged_ramp(s2, "Secret02_HingedRamp", Vector3(72.15, 31.0, -5.0), PI * 0.5, Vector3.ONE * 1.35, 9.0, 0.0)
	s2_ramp.set("deck_segments", 2)
	var s2_pts: Array[Vector2] = [
		Vector2(93.5, -17.0),
		Vector2(98.0, -5.0),
		Vector2(94.0, 7.0),
	]
	var s2_targets: Array = []
	for i in s2_pts.size():
		var xz: Vector2 = s2_pts[i]
		_lava_target_pillar(s2, "Secret02_TargetPillar_%d" % (i + 1), xz, 27.0, 31.16, 1.25)
		var tgt := _weapon_switch(s2, "Secret02_GunTarget_%d" % (i + 1), Vector3(xz.x, 31.16, xz.y), 2, &"Gun", 0.0)
		tgt.rotation.y = atan2(78.0 - xz.x, -5.0 - xz.y)
		tgt.scale = Vector3.ONE * 1.15
		s2_targets.append(tgt)
	_chest(s2, "Chest_Secret02", BUILDER.p_at(81.5, -5.0), 45, true, "Kho Báu Đảo Đông", true, s2_targets, "Dùng Súng bắn hạ đủ 3 bia đá phía bên dung nham để mở khóa!", "gold")
	_seed(s2, "Seed_Secret02", BUILDER.p_at(81.5, -2.5))


# =====================================================================
# E. Checkpoints, HintStones, KillZone, Player & HUD
# =====================================================================

func _build_checkpoints() -> void:
	var g := _group(_gp, "Checkpoints")
	var pts := [
		["Checkpoint_Hub", 0.0, 150.0],
		# Lùi về Nam (14; 84 → 13; 87): chỗ cũ chỉ cách cọc C của Ấn 1 2,7 m – trụ sáng trông như cọc thứ 4.
		["Checkpoint_LowerQuarry", 13.0, 87.0],
		["Checkpoint_MidMountain", -18.0, 0.0],
		["Checkpoint_CrystalMouth", -14.0, -33.0],
		["Checkpoint_AlpineRidge", 53.0, -94.0],
		["Checkpoint_CalderaGate", -2.0, -139.5],
	]
	for p in pts:
		var cp: Node3D = CHECKPOINT_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
		cp.name = String(p[0])
		cp.position = BUILDER.p_at(float(p[1]), float(p[2]))
		_add(g, cp)


func _build_hint_stones() -> void:
	var g := _group(_gp, "HintStones")
	_hint_stone(g, "Hint_HubHammer", BUILDER.p_at(8.0, 154.0),
		"Chân Núi Thông Đá: Nhấn [4] cầm Búa. Thắp 3 Ấn Ký trên núi để phá phong ấn và mở Cổng Đại Lò Rèn!")
	_hint_stone(g, "Hint_LavaParkour", BUILDER.p_at(46.0, -110.0),
		"Sông Dung Nham Thượng: Nhảy + Lướt qua các trụ đá bazan sang Cánh Đồng Thiên Thạch tiến về cửa Hầm Mỏ Dung Nham!")


func _build_kill_zone() -> void:
	var kz: Area3D = S_KILL.new()
	kz.name = "KillZone"
	kz.position = Vector3(0.0, L.VOID_Y - 2.0, 0.0)
	_add(_gp, kz)

	var cs := CollisionShape3D.new()
	cs.name = "CollisionShape3D"
	var box := BoxShape3D.new()
	box.size = Vector3(380.0, 4.0, 460.0)
	cs.shape = box
	_add(kz, cs)


func _build_player_and_hud() -> void:
	var spawn := Marker3D.new()
	spawn.name = "SpawnPoint"
	spawn.position = BUILDER.p_at(L.SPAWN.x, L.SPAWN.z, 0.3)
	_add(_gp, spawn)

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
	player.set("show_passive_hud", false)
	_add(_root, player)

	_root.set("player", player)
	_root.set("spawn_point", spawn)
	host.set("player", player)


# =====================================================================
# F. Helpers
# =====================================================================

func _attach_anti_jump_col(parent: Node3D, col_name: String, world_size: Vector3, world_offset: Vector3) -> void:
	var sc := Vector3(maxf(0.01, parent.scale.x), maxf(0.01, parent.scale.y), maxf(0.01, parent.scale.z))
	var cs := CollisionShape3D.new()
	cs.name = col_name
	var box := BoxShape3D.new()
	box.size = Vector3(world_size.x / sc.x, world_size.y / sc.y, world_size.z / sc.z)
	cs.shape = box
	cs.position = Vector3(world_offset.x / sc.x, world_offset.y / sc.y, world_offset.z / sc.z)
	_add(parent, cs)


func _lava_target_pillar(parent: Node, node_name: String, xz: Vector2, base_y: float = 27.0, top_y: float = 31.16, rad_scale: float = 1.25) -> StaticBody3D:
	var pillar := STEPPING_STONE_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as StaticBody3D
	pillar.name = node_name
	var sy := maxf(0.5, (top_y - base_y) / 0.8)
	pillar.position = Vector3(xz.x, base_y, xz.y)
	pillar.scale = Vector3(rad_scale, sy, rad_scale)
	pillar.add_to_group("bullet_pass_through", true)
	_add(parent, pillar)
	return pillar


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


func _arena(parent: Node, arena_name: String, pos: Vector3, radius: float, title: String, wave_count: int = 2) -> Area3D:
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
	if wave_count >= 2:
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
