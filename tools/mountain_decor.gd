class_name MountainDecor
extends RefCounted

## Rải cảnh quan Map 4 v6 (Dãy Núi Leo Tầng 260m x 368m, Tree Line y <= 30.5m):
## - Chân núi (3m), Cao Nguyên Thông (13m) & sườn Tầng 1-3: hỗn hợp đầy đủ cây từ map Forest
##   (cây gốc, keo xòe acacia, cây hoa blossom, thông tầng conifer, cây thu autumn) + 3 cổ thụ mốc ancient_tree
## - Thực vật nền từ Forest: cỏ ngắn/cao, hoa dại, bụi xanh/hoa, dương xỉ, thường xuân, nấm đất/gỗ,
##   gốc cây, khúc gỗ đổ, cây khô, lau sậy ven suối & lá súng trên Hồ Đỉnh Thác
## - Trên Tree Line (> 30.5m): đá núi trần, đá phiến tự nhiên & cột bazan sườn dung nham.

const L := preload("res://tools/mountain_layout.gd")

const S_TREE := "res://entities/objects/trees/forest_tree.tscn"
const S_ANCIENT_TREE := "res://entities/objects/trees/ancient_tree.tscn"
const V_CONIFER := preload("res://assets/models/jungle/tree_variants/conifer.tscn")
const V_CONIFER_LITE := preload("res://assets/models/jungle/tree_variants/conifer_lite.tscn")
const V_AUTUMN := preload("res://assets/models/jungle/tree_variants/autumn.tscn")
const V_AUTUMN_LITE := preload("res://assets/models/jungle/tree_variants/autumn_lite.tscn")
const V_ACACIA := preload("res://assets/models/jungle/tree_variants/acacia.tscn")
const V_ACACIA_LITE := preload("res://assets/models/jungle/tree_variants/acacia_lite.tscn")
const V_BLOSSOM := preload("res://assets/models/jungle/tree_variants/blossom.tscn")
const V_BLOSSOM_LITE := preload("res://assets/models/jungle/tree_variants/blossom_lite.tscn")

const S_SLATE_BOULDER := "res://entities/objects/mountain/mountain_slate_boulder.tscn"
const S_BASALT_CLUSTER := "res://entities/objects/mountain/basalt_column_cluster.tscn"
const S_BRAZIER := "res://entities/objects/mountain/mountain_fire_brazier.tscn"
const S_BARREL_STACK := "res://entities/objects/desert/desert_barrel_stack.tscn"
const S_CART_SUPPLIES := "res://entities/objects/desert/desert_cart_supplies.tscn"
const S_RUINED_CRATES := "res://entities/objects/desert/desert_ruined_crates.tscn"

const J := "res://assets/models/jungle/"
const GRASS_SHORT := ["grass/grass_short_a", "grass/grass_short_b"]
const GRASS_TALL := ["grass/grass_tall_a", "grass/grass_tall_b"]
const WILDFLOWERS := [
	"grass/wildflower_yellow", "grass/wildflower_white", "grass/wildflower_pink",
	"grass/wildflower_blue", "grass/clover_a", "grass/clover_flower",
]
const BUSHES_GREEN := ["flower/flower_bush_green_small", "flower/flower_bush_green_large"]
const BUSHES_FLOWER := [
	"flower/flower_bush_red_small", "flower/flower_bush_pink_small", "flower/flower_bush_blue_small",
	"flower/flower_bush_white_small", "flower/flower_bush_yellow_small",
	"flower/flower_bush_pink_large", "flower/flower_bush_white_large",
]
const FERNS := ["flora/fern", "flora/fern_tall"]
const IVY := ["flora/ivy"]
const REEDS := ["grass/reeds"]
const LILY := "flora/lily"
const PEBBLES := ["rock/pebble_a", "rock/pebble_b", "rock/pebble_c"]
## Đá dẹt (chỉ lấy hình, rải dạng non-solid → không va chạm)
const SLABS := ["rock/slab_a", "rock/slab_b"]
const STUMPS := ["stump/stump_small", "stump/stump_medium", "stump/stump_large"]
const LOG := "wood/wood"
const DEAD := ["flora/dead_oak", "flora/dead_small"]
const MUSHROOMS_GROUND := [
	["fly_agaric/small_fly_agaric", 0.3], ["fly_agaric/fly_agaric_bunch", 0.4],
	["chanterelle/cluster_chanterelle", 0.3], ["rosy_bonnet/rosybonnet_bunch", 0.35],
	["champignon/champignon_bunch", 0.3], ["amethyst_deceiver/amethyst_bunch", 0.3],
	["ink_caps/inkcaps_group", 0.42],
]
const MUSHROOMS_WOOD := [
	["turkey_tail/turkeytail_bunch", 0.35], ["oyster/oyster_bunch", 0.35], ["enoki/enoki_bunch", 0.3],
]

var b
var rng := RandomNumberGenerator.new()
var noise := FastNoiseLite.new()
var items: Array = []
var _solid_obstacles: Array = []
var _height_cache := {}


func scatter(builder, extra_obstacles: Array = []) -> Array:
	b = builder
	rng.seed = 20261124
	noise.seed = 91
	noise.frequency = 0.065
	items.clear()
	_solid_obstacles.clear()
	_height_cache.clear()
	for obs in extra_obstacles:
		_solid_obstacles.append(obs)

	_place_lava_river_basalt_columns()
	_place_hub_and_quarry_props()
	_place_ancient_landmarks()
	_scatter_mixed_forest()
	_scatter_dead_trees_and_logs()
	_scatter_slate_boulders()
	_scatter_forest_flora()
	_scatter_waterside_and_lake_flora()
	_scatter_ground_edges()
	# Lọc sau khi rải xong (không đổi chuỗi ngẫu nhiên → cảnh quan chỗ khác giữ nguyên)
	items = items.filter(func(it: Array) -> bool: return not _in_mist_pit((it[1] as Transform3D).origin))
	return items


## Nằm dưới hố lấp sương (`L.MIST_PITS`)
func _in_mist_pit(p: Vector3) -> bool:
	for pit: Array in L.MIST_PITS:
		if p.x > pit[1] and p.x < pit[3] and p.z > pit[2] and p.z < pit[4] and p.y < float(pit[5]) - 1.0:
			return true
	return false


func _is_near_cave_portal(x: float, z: float, radius: float = 7.5) -> bool:
	var p := Vector2(x, z)
	for cp: Array in L.EXTERIOR_CAVE_PORTALS:
		var portal_xz := Vector2(float(cp[1]), float(cp[2]))
		if p.distance_to(portal_xz) <= radius:
			return true
		var fwd_rad := deg_to_rad(float(cp[3]))
		var arrive_xz := portal_xz + Vector2(sin(fwd_rad), cos(fwd_rad)) * 3.2
		if p.distance_to(arrive_xz) <= radius * 0.75:
			return true
	return false


func _is_near_bridge_or_stair(x: float, z: float, margin: float = 4.5) -> bool:
	var p := Vector2(x, z)
	for br in L.BRIDGES:
		var seg_a := Vector2(float(br[1]), float(br[2]))
		var seg_b := Vector2(float(br[3]), float(br[4]))
		var d := p.distance_to(Geometry2D.get_closest_point_to_segment(p, seg_a, seg_b))
		if d <= float(br[5]) * 0.5 + margin:
			return true
	for st: Vector3 in L.LAVA_STEPPING_STONES:
		if p.distance_to(Vector2(st.x, st.z)) <= 3.5:
			return true
	for s in L.STAIRS:
		if x >= float(s[0]) - 2.0 and x <= float(s[2]) + 2.0 and z >= float(s[1]) - 2.0 and z <= float(s[3]) + 2.0:
			return true
	return false


func _place_lava_river_basalt_columns() -> void:
	var cols := [
		[16.0, -158.0, 1.35], [36.0, -160.0, 1.35], [36.0, -134.0, 1.25], [16.0, -132.0, 1.15],
		[54.0, -138.0, 1.35], [76.0, -138.0, 1.35],
		[74.0, -118.0, 1.3], [68.0, -96.0, 1.25], [78.0, -76.0, 1.35], [82.0, -44.0, 1.25],
		[84.0, -16.0, 1.3], [84.0, 14.0, 1.3],
	]
	for c in cols:
		var x := float(c[0])
		var z := float(c[1])
		var sc := float(c[2])
		var y: float = b.terrain_height_at(x, z)
		if y <= L.VOID_Y + 0.5:
			continue
		var xf := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * sc), Vector3(x, y, z))
		items.append([S_BASALT_CLUSTER, xf, true])
		_solid_obstacles.append([Vector2(x, z), 2.1 * sc])


func _place_hub_and_quarry_props() -> void:
	var fixed_props := [
		[S_CART_SUPPLIES, -6.0, 144.0, 25.0],
		[S_BARREL_STACK, 8.0, 143.0, -35.0],
		[S_RUINED_CRATES, -25.0, 86.0, 15.0],
		[S_RUINED_CRATES, 15.0, 88.0, -20.0],
		[S_BARREL_STACK, -28.0, -11.0, 20.0],
		[S_BRAZIER, 21.5, 56.5, 0.0],
		[S_BRAZIER, 26.5, 56.5, 0.0],
		[S_BARREL_STACK, 33.0, 1.0, 40.0],
		[S_CART_SUPPLIES, 49.0, -11.0, -60.0],
		# 2 chậu lửa ở chân bậc lên lối Hầm Thợ Rèn (như cổng vào) – không đứng giữa sân quanh checkpoint
		[S_BRAZIER, 16.0, 146.6, 0.0],
		[S_BRAZIER, 16.2, 154.2, 0.0],
		# Lò lửa cũ (4,5; −148,5) nằm đúng tâm cụm cọc Ấn 3 (chỗ đứng đập Búa) → dời sát vách, cạnh giá chuông.
		[S_BRAZIER, 8.5, -150.5, 0.0],
		[S_BRAZIER, 4.5, -139.5, 0.0],
		[S_BRAZIER, 62.0, -150.0, 0.0],
		[S_BRAZIER, 62.0, -142.0, 0.0],
	]
	for p in fixed_props:
		var x := float(p[1])
		var z := float(p[2])
		var y: float = b.terrain_height_at(x, z)
		if y <= L.VOID_Y + 0.5:
			continue
		var xf := Transform3D(Basis(Vector3.UP, deg_to_rad(float(p[3]))), Vector3(x, y, z))
		items.append([String(p[0]), xf, true])
		_solid_obstacles.append([Vector2(x, z), 1.6])


func _place_ancient_landmarks() -> void:
	var specs := [
		[-20.0, 140.0, 0.25, 0.90],
		[22.0, 138.0, -0.35, 0.92],
		[-28.0, 77.0, 0.15, 0.95],
	]
	for sp: Array in specs:
		var x := float(sp[0])
		var z := float(sp[1])
		var yaw := float(sp[2])
		var sc := float(sp[3])
		var y: float = b.terrain_height_at(x, z)
		if y <= L.VOID_Y + 0.5 or y > 30.5:
			continue
		if _is_near_cave_portal(x, z, 7.0) or _is_near_bridge_or_stair(x, z, 4.5) or b.is_near_water(x, z, 4.0):
			continue
		if not _is_clear_of_obstacles(x, z, 3.8):
			continue
		var xf := Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * sc), Vector3(x, y, z))
		items.append([S_ANCIENT_TREE, xf, true])
		_solid_obstacles.append([Vector2(x, z), 3.6 * sc])


func _pick_tree_variant(y: float, is_walk: bool) -> PackedScene:
	var r := rng.randf()
	var use_lite := not is_walk
	if y < 9.5:
		# Chân núi: rừng hỗn giao phong phú giống Bìa Rừng / Bãi Hoa
		if r < 0.25:
			return null
		if r < 0.50:
			return V_ACACIA_LITE if use_lite else V_ACACIA
		if r < 0.65:
			return V_BLOSSOM_LITE if use_lite else V_BLOSSOM
		if r < 0.85:
			return V_CONIFER_LITE if use_lite else V_CONIFER
		return V_AUTUMN_LITE if use_lite else V_AUTUMN
	elif y < 20.0:
		# Tầng 1: thông chiếm chủ đạo pha keo, hoa và cây thu
		if r < 0.15:
			return null
		if r < 0.53:
			return V_CONIFER_LITE if use_lite else V_CONIFER
		if r < 0.75:
			return V_AUTUMN_LITE if use_lite else V_AUTUMN
		if r < 0.88:
			return V_ACACIA_LITE if use_lite else V_ACACIA
		return V_BLOSSOM_LITE if use_lite else V_BLOSSOM
	# Tầng 3 cận núi cao: thông + thu + điểm xuyết hoa
	if r < 0.12:
		return null
	if r < 0.60:
		return V_CONIFER_LITE if use_lite else V_CONIFER
	if r < 0.88:
		return V_AUTUMN_LITE if use_lite else V_AUTUMN
	return V_BLOSSOM_LITE if use_lite else V_BLOSSOM


func _scatter_mixed_forest() -> void:
	var placed := 0
	var attempts := 0
	while placed < 230 and attempts < 3600:
		attempts += 1
		var x := rng.randf_range(-116.0, 112.0)
		var z := rng.randf_range(-42.0, 168.0)
		var is_walk: bool = b.is_walkable_ground(x, z)
		var is_slope: bool = b.is_tree_slope(x, z)
		if not is_walk and not is_slope:
			continue
		if _is_near_cave_portal(x, z, 8.5):
			continue
		if _is_near_bridge_or_stair(x, z, 4.5):
			continue
		if b.is_near_water(x, z, 4.5):
			continue
		var sp: Vector3 = b.get_splat_weights(x, z)
		if sp.x > 0.15 or sp.y > 0.15 or sp.z > 0.25:
			continue
		if is_walk and L.is_in_flat_pad(x, z) and rng.randf() < 0.90:
			continue
		var y: float = b.terrain_height_at(x, z)
		if y <= L.VOID_Y + 0.5 or y > 30.5:
			continue
		if not _is_flat_enough(x, z, 1.40 if is_slope else 0.75):
			continue
		if not _is_clear_of_obstacles(x, z, 3.0):
			continue

		var south_of_path: bool = b.is_south_of_walkable(x, z, 8.5)
		var tree_size := 2
		var tree_var: PackedScene = null
		if south_of_path:
			# Mép nam đường đi/đấu trường chỉ đặt bụi thấp (1.3m) để không che camera
			tree_size = 0
		elif is_walk:
			tree_size = 0 if rng.randf() < 0.28 else (1 if rng.randf() < 0.72 else 2)
			if tree_size > 0:
				tree_var = _pick_tree_variant(y, true)
		else:
			var r := rng.randf()
			tree_size = 1 if r < 0.18 else (2 if r < 0.52 else (3 if r < 0.84 else 4))
			tree_var = _pick_tree_variant(y, false)

		var xf := Transform3D(Basis.IDENTITY, Vector3(x, y, z))
		items.append([S_TREE, xf, true, {
			"size": tree_size,
			"variant": tree_var,
			"cast_shadows": is_walk or rng.randf() < 0.35,
		}])
		_solid_obstacles.append([Vector2(x, z), 2.3])
		placed += 1


func _scatter_dead_trees_and_logs() -> void:
	# Cây khô ở vành chuyển tiếp rừng -> núi cao (y = 24..38m)
	var dead_placed := 0
	var attempts := 0
	while dead_placed < 16 and attempts < 500:
		attempts += 1
		var x := rng.randf_range(-108.0, 96.0)
		var z := rng.randf_range(-56.0, 62.0)
		if not b.is_tree_slope(x, z):
			continue
		if _is_near_cave_portal(x, z, 7.5) or _is_near_bridge_or_stair(x, z, 4.0) or b.is_near_water(x, z, 4.0):
			continue
		if b.is_south_of_walkable(x, z, 8.5):
			continue
		var y: float = b.terrain_height_at(x, z)
		if y < 23.0 or y > 38.0:
			continue
		if not _is_flat_enough(x, z, 1.0) or not _is_clear_of_obstacles(x, z, 3.2):
			continue
		var dpath: String = J + String(DEAD[rng.randi() % DEAD.size()]) + ".tscn"
		var sc := rng.randf_range(0.85, 1.20)
		var xf := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * sc), Vector3(x, y - 0.1, z))
		items.append([dpath, xf, true])
		_solid_obstacles.append([Vector2(x, z), 2.2])
		dead_placed += 1

	# Gốc cây & khúc gỗ đổ kèm nấm gỗ ở sườn rừng (ngoài pad đánh)
	var log_placed := 0
	attempts = 0
	while log_placed < 34 and attempts < 900:
		attempts += 1
		var x := rng.randf_range(-108.0, 102.0)
		var z := rng.randf_range(-36.0, 166.0)
		if not b.is_tree_slope(x, z):
			continue
		if _is_near_cave_portal(x, z, 7.0) or _is_near_bridge_or_stair(x, z, 4.0) or b.is_near_water(x, z, 3.5):
			continue
		var y: float = b.terrain_height_at(x, z)
		if y <= L.VOID_Y + 0.5 or y > 30.0:
			continue
		if not _is_flat_enough(x, z, 0.75) or not _is_clear_of_obstacles(x, z, 2.5):
			continue
		var p := Vector3(x, y, z)
		var rot := rng.randf() * TAU
		if rng.randf() < 0.55:
			var st_path: String = J + String(STUMPS[rng.randi() % STUMPS.size()]) + ".tscn"
			var sc := rng.randf_range(0.85, 1.15)
			items.append([st_path, Transform3D(Basis(Vector3.UP, rot).scaled(Vector3.ONE * sc), p), true])
			if rng.randf() < 0.6:
				var m: Array = MUSHROOMS_WOOD[rng.randi() % MUSHROOMS_WOOD.size()]
				var m_path := J + "mushroom/" + String(m[0]) + ".glb"
				var a := rng.randf() * TAU
				items.append([m_path, _xf(p + Vector3(cos(a), 0.0, sin(a)) * 0.55, _unit(m_path) * float(m[1]) * 1.2), false])
		else:
			items.append([J + LOG + ".tscn", Transform3D(Basis(Vector3.UP, rot), p + Vector3(0.0, 0.30, 0.0)), true])
			if rng.randf() < 0.65:
				var m: Array = MUSHROOMS_WOOD[rng.randi() % MUSHROOMS_WOOD.size()]
				var m_path := J + "mushroom/" + String(m[0]) + ".glb"
				var along := Basis(Vector3.UP, rot) * Vector3(0.0, 0.0, rng.randf_range(-0.6, 0.6))
				var side := Basis(Vector3.UP, rot) * Vector3(0.38, 0.0, 0.0)
				items.append([m_path, _xf(p + along + side + Vector3(0.0, 0.15, 0.0), _unit(m_path) * float(m[1])), false])
		_solid_obstacles.append([Vector2(x, z), 2.2])
		log_placed += 1


func _scatter_slate_boulders() -> void:
	var placed := 0
	var attempts := 0
	while placed < 80 and attempts < 1400:
		attempts += 1
		var x := rng.randf_range(-112.0, 110.0)
		var z := rng.randf_range(-166.0, 166.0)
		var is_walk: bool = b.is_walkable_ground(x, z)
		var is_slope: bool = b.is_tree_slope(x, z)
		if not is_walk and not is_slope:
			continue
		if _is_near_cave_portal(x, z, 7.0):
			continue
		if _is_near_bridge_or_stair(x, z, 4.0):
			continue
		if L.is_in_flat_pad(x, z) and rng.randf() < 0.85:
			continue
		if b.is_near_water(x, z, 3.2):
			continue
		var sp: Vector3 = b.get_splat_weights(x, z)
		if sp.x > 0.25 or sp.y > 0.25:
			continue
		var y: float = b.terrain_height_at(x, z)
		if y <= L.VOID_Y + 0.5 or y > 78.0:
			continue
		if not _is_clear_of_obstacles(x, z, 3.4):
			continue
		if not _is_flat_enough(x, z, 1.1 if is_slope else 0.48):
			continue
		var sc := rng.randf_range(0.75, 1.32)
		var xf := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * sc), Vector3(x, y, z))
		items.append([S_SLATE_BOULDER, xf, true])
		_solid_obstacles.append([Vector2(x, z), 1.8 * sc])
		placed += 1


func _scatter_forest_flora() -> void:
	var placed := 0
	var attempts := 0
	while placed < 920 and attempts < 7500:
		attempts += 1
		var x := rng.randf_range(-112.0, 108.0)
		var z := rng.randf_range(-44.0, 168.0)
		var is_walk: bool = b.is_walkable_ground(x, z)
		var is_slope: bool = b.is_tree_slope(x, z)
		if not is_walk and not is_slope:
			continue
		if _is_near_cave_portal(x, z, 6.2) or _is_near_bridge_or_stair(x, z, 3.0) or b.is_near_water(x, z, 3.5):
			continue
		var y: float = b.terrain_height_at(x, z)
		if y <= L.VOID_Y + 0.5 or y > 30.5:
			continue
		var sp: Vector3 = b.get_splat_weights(x, z)
		if sp.y > 0.20 or sp.z > 0.25:
			continue
		if not _is_clear_of_obstacles(x, z, 0.9):
			continue

		# Đường mòn đất lộ (sp.x > 0.45): sỏi lác đác
		if sp.x > 0.45:
			if rng.randf() < 0.16 and _is_flat_enough(x, z, 0.5):
				_roll_cluster(Vector3(x, y, z), PEBBLES, Vector2i(1, 2), Vector2(0.75, 1.20))
				placed += 1
			continue

		if not _is_flat_enough(x, z, 0.9 if is_slope else 0.5):
			continue

		var p := Vector3(x, y, z)
		if is_slope:
			# Dưới tán & rìa rừng: dương xỉ, cỏ cao, bụi hoa/xanh, nấm, thường xuân
			var r := rng.randf()
			if r < 0.30:
				_roll_cluster(p, FERNS, Vector2i(1, 2), Vector2(0.85, 1.25))
			elif r < 0.58:
				_roll_cluster(p, GRASS_TALL, Vector2i(1, 3), Vector2(0.95, 1.40))
			elif r < 0.72:
				_roll_cluster(p, BUSHES_GREEN if rng.randf() < 0.58 else BUSHES_FLOWER, Vector2i(1, 2), Vector2(0.95, 1.35))
			elif r < 0.84:
				_mushrooms_at(p)
			elif r < 0.92:
				_roll_cluster(p, IVY, Vector2i(1, 1), Vector2(1.0, 1.5))
			else:
				_roll_cluster(p, PEBBLES, Vector2i(1, 2), Vector2(0.8, 1.3))
			placed += 1
		else:
			# Bãi trống đi được: giữ giữa đấu trường thoáng, rải hoa dại + cỏ + bụi theo cụm nhiễu
			var in_pad: bool = L.is_in_flat_pad(x, z)
			var nv := noise.get_noise_2d(x, z)
			if in_pad and rng.randf() < 0.70:
				continue
			if nv > 0.08:
				_roll_cluster(p, WILDFLOWERS, Vector2i(1, 3), Vector2(1.2, 1.75))
			elif rng.randf() < 0.55:
				_roll_cluster(p, GRASS_SHORT if in_pad else GRASS_TALL, Vector2i(1, 2), Vector2(0.95, 1.4))
			else:
				_roll_cluster(p, BUSHES_FLOWER if rng.randf() < 0.65 else BUSHES_GREEN, Vector2i(1, 1), Vector2(0.95, 1.25))
			placed += 1


func _scatter_waterside_and_lake_flora() -> void:
	# 1. Lau sậy, dương xỉ, sỏi dọc bờ Sông Núi Xanh
	var placed := 0
	var attempts := 0
	while placed < 85 and attempts < 1400:
		attempts += 1
		var x := rng.randf_range(-16.0, 96.0)
		var z := rng.randf_range(58.0, 138.0)
		if not b.is_walkable_ground(x, z) and not b.is_tree_slope(x, z):
			continue
		if _is_near_bridge_or_stair(x, z, 3.2):
			continue
		if not b.is_near_fresh_water(x, z, 2.8) or b.is_near_fresh_water(x, z, 0.8):
			continue
		var y: float = b.terrain_height_at(x, z)
		if y <= L.VOID_Y + 0.5 or y > 20.0:
			continue
		var p := Vector3(x, y, z)
		var r := rng.randf()
		if r < 0.55:
			_roll_cluster(p, REEDS, Vector2i(2, 4), Vector2(1.0, 1.45))
		elif r < 0.80:
			_roll_cluster(p, FERNS, Vector2i(1, 2), Vector2(0.9, 1.25))
		else:
			_roll_cluster(p, PEBBLES, Vector2i(1, 3), Vector2(0.8, 1.35))
		placed += 1

	# 2. Lá súng nổi trên mặt Hồ Đỉnh Thác (HoDinhThac)
	var lk := L.HILLTOP_LAKE
	var cx := float(lk[1])
	var cz := float(lk[2])
	var rx := float(lk[3]) * 0.72
	var rz := float(lk[4]) * 0.72
	var y_surf := float(lk[5]) + 0.03
	for _i in 14:
		var ang := rng.randf() * TAU
		var rad := sqrt(rng.randf())
		var px := cx + cos(ang) * rx * rad
		var pz := cz + sin(ang) * rz * rad
		items.append([J + LILY + ".tscn", _xf(Vector3(px, y_surf, pz), rng.randf_range(0.65, 1.05)), false])


## Mép đất / đá lát / đường mòn: bụi cỏ thấp + sỏi phía cỏ, sỏi + đá dẹt lún phía đất → mép có độ nổi thay vì
## chỉ là vạch màu. Giữa bãi đất lác đác đá dẹt. RNG riêng (rải sau cùng) → mọi thứ rải trước giữ nguyên chỗ.
func _scatter_ground_edges() -> void:
	var er := RandomNumberGenerator.new()
	er.seed = 20261209
	var saved := rng
	rng = er
	var step := 1.0
	var z := -160.0
	while z < 168.0:
		var x := -112.0
		while x < 108.0:
			_ground_edge_at(x + er.randf_range(-0.4, 0.4), z + er.randf_range(-0.4, 0.4))
			x += step
		z += step
	rng = saved


func _ground_edge_at(x: float, z: float) -> void:
	if not b.is_walkable_ground(x, z):
		return
	var sp: Vector3 = b.get_splat_weights(x, z)
	if sp.z > 0.25:
		return
	var e := maxf(sp.x, sp.y)
	var dx := absf(_ground_cover(x + 1.0, z) - _ground_cover(x - 1.0, z))
	var dz := absf(_ground_cover(x, z + 1.0) - _ground_cover(x, z - 1.0))
	var is_edge := maxf(dx, dz) > 0.5 or (e > 0.15 and e < 0.75)
	var inner := not is_edge and sp.x > 0.7 and sp.y < 0.2
	if not is_edge and not inner:
		return
	if rng.randf() > (0.17 if is_edge else 0.012):
		return
	if _is_near_cave_portal(x, z, 5.0) or _is_near_bridge_or_stair(x, z, 1.5) or b.is_near_water(x, z, 2.0):
		return
	var y: float = b.terrain_height_at(x, z)
	if y <= L.VOID_Y + 0.5 or y > 40.0 or not _is_flat_enough(x, z, 0.45):
		return
	var p := Vector3(x, y, z)
	if inner or (e >= 0.45 and rng.randf() < 0.4):
		# Đá dẹt lún nửa chừng vào đất
		var sc := rng.randf_range(0.45, 0.8) if not inner else rng.randf_range(0.6, 1.0)
		items.append([J + String(SLABS[rng.randi() % SLABS.size()]) + ".tscn", _xf(p + Vector3(0.0, -0.16 * sc, 0.0), sc), false])
	elif e >= 0.45:
		_roll_cluster(p, PEBBLES, Vector2i(1, 3), Vector2(0.6, 1.0))
	elif rng.randf() < 0.65:
		_roll_cluster(p, GRASS_SHORT, Vector2i(1, 3), Vector2(0.8, 1.2))
	else:
		_roll_cluster(p, PEBBLES, Vector2i(1, 2), Vector2(0.6, 0.95))


func _ground_cover(x: float, z: float) -> float:
	var sp: Vector3 = b.get_splat_weights(x, z)
	return maxf(sp.x, sp.y)


func _roll_cluster(pos: Vector3, list: Array, cluster: Vector2i, sc: Vector2) -> void:
	var path: String = J + String(list[rng.randi() % list.size()]) + ".tscn"
	for i in rng.randi_range(cluster.x, cluster.y):
		var o := Vector3(rng.randf_range(-0.55, 0.55), 0.0, rng.randf_range(-0.55, 0.55)) if i > 0 else Vector3.ZERO
		var q := pos + o
		var qy: float = b.terrain_height_at(q.x, q.z)
		if qy <= L.VOID_Y + 0.5:
			continue
		q.y = qy
		items.append([path, _xf(q, rng.randf_range(sc.x, sc.y)), false])


func _mushrooms_at(pos: Vector3) -> void:
	var m: Array = MUSHROOMS_GROUND[rng.randi() % MUSHROOMS_GROUND.size()]
	var path: String = J + "mushroom/" + String(m[0]) + ".glb"
	for _i in rng.randi_range(1, 3):
		var q := pos + Vector3(rng.randf_range(-0.45, 0.45), 0.0, rng.randf_range(-0.45, 0.45))
		var qy: float = b.terrain_height_at(q.x, q.z)
		if qy <= L.VOID_Y + 0.5:
			continue
		q.y = qy
		items.append([path, _xf(q, _unit(path) * float(m[1]) * rng.randf_range(1.0, 1.45)), false])


func _xf(pos: Vector3, sc: float, rot: float = -1.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, rng.randf() * TAU if rot < 0.0 else rot).scaled(Vector3.ONE * sc), pos)


## Hệ số để model .glb nấm cao đúng 1 m
func _unit(path: String) -> float:
	if _height_cache.has(path):
		return _height_cache[path]
	var inst := (load(path) as PackedScene).instantiate() as Node3D
	var lo := INF
	var hi := -INF
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		var xf := (mi as Node3D).transform
		var p := mi.get_parent()
		while p != null and p != inst:
			if p is Node3D:
				xf = (p as Node3D).transform * xf
			p = p.get_parent()
		var bb := xf * (mi as MeshInstance3D).get_aabb()
		lo = minf(lo, bb.position.y)
		hi = maxf(hi, bb.end.y)
	inst.free()
	var s := 1.0 / maxf(hi - lo, 0.001)
	_height_cache[path] = s
	return s


func _is_clear_of_obstacles(x: float, z: float, min_dist: float) -> bool:
	var p := Vector2(x, z)
	for obs in _solid_obstacles:
		var c: Vector2 = obs[0]
		var r: float = float(obs[1])
		if p.distance_to(c) < r + min_dist:
			return false
	return true


func _is_flat_enough(x: float, z: float, max_diff: float) -> bool:
	var y0: float = b.terrain_height_at(x, z)
	if y0 <= L.VOID_Y + 0.5:
		return false
	for off in [Vector2(1.5, 0), Vector2(-1.5, 0), Vector2(0, 1.5), Vector2(0, -1.5)]:
		var yn: float = b.terrain_height_at(x + off.x, z + off.y)
		if yn <= L.VOID_Y + 0.5 or absf(yn - y0) > max_diff:
			return false
	return true