class_name MountainDecor
extends RefCounted

## Rải cảnh quan Map 4 v3:
## - Rừng thông xanh (`conifer_lite`) xen cây lá thu (`autumn_lite`) trên thảm cỏ chân núi, Núi Giữa & thung lũng sông
## - Thảm cỏ dại, cỏ ba lá & bụi hoa nhỏ (`NonSolid`)
## - Đá phiến, cụm cột bazan ven sông dung nham, props tiền đồn trên Núi Giữa & Hub
## - Cụm tinh thể pha lê CHỈ đặt bên trong Hang Pha Lê & Lõi Cộng Hưởng.

const L := preload("res://tools/mountain_layout.gd")

const S_TREE := "res://entities/objects/trees/forest_tree.tscn"
const V_CONIFER := preload("res://assets/models/jungle/tree_variants/conifer_lite.tscn")
const V_AUTUMN := preload("res://assets/models/jungle/tree_variants/autumn_lite.tscn")

const S_SLATE_BOULDER := "res://entities/objects/mountain/mountain_slate_boulder.tscn"
const S_BASALT_CLUSTER := "res://entities/objects/mountain/basalt_column_cluster.tscn"
const S_CRYSTAL_CLUSTER := "res://entities/objects/mountain/mountain_crystal_cluster.tscn"
const S_BRAZIER := "res://entities/objects/desert/desert_brazier.tscn"
const S_BARREL_STACK := "res://entities/objects/desert/desert_barrel_stack.tscn"
const S_CART_SUPPLIES := "res://entities/objects/desert/desert_cart_supplies.tscn"
const S_RUINED_CRATES := "res://entities/objects/desert/desert_ruined_crates.tscn"

const GRASS_SCENES := [
	"res://assets/models/jungle/grass/grass_short_a.tscn",
	"res://assets/models/jungle/grass/grass_short_b.tscn",
	"res://assets/models/jungle/grass/grass_tall_a.tscn",
	"res://assets/models/jungle/grass/clover_flower.tscn",
]
const FLOWER_SCENES := [
	"res://assets/models/jungle/flower/flower_bush_green_small.tscn",
	"res://assets/models/jungle/flower/flower_bush_blue_small.tscn",
]

var b
var rng := RandomNumberGenerator.new()
var items: Array = []
var _solid_obstacles: Array = []


func scatter(builder, extra_obstacles: Array = []) -> Array:
	b = builder
	rng.seed = 20261124
	items.clear()
	_solid_obstacles.clear()
	for obs in extra_obstacles:
		_solid_obstacles.append(obs)

	_place_crystal_cave_decor()
	_place_lava_river_basalt_columns()
	_place_hub_and_quarry_props()
	_scatter_pine_forest()
	_scatter_slate_boulders()
	_scatter_alpine_foliage()
	return items


func _is_inside_any_cave(x: float, z: float, margin: float = 2.5) -> bool:
	if x >= -98.0 - margin and x <= -24.0 + margin and z >= -89.0 - margin and z <= -53.0 + margin:
		return true
	if x >= -18.0 - margin and x <= 6.0 + margin and z >= -55.0 - margin and z <= -32.0 + margin:
		return true
	if x >= -72.0 - margin and x <= -52.0 + margin and z >= 73.0 - margin and z <= 91.0 + margin:
		return true
	if x >= 72.0 - margin and x <= 96.0 + margin and z >= -60.0 - margin and z <= -36.0 + margin:
		return true
	return false


func _is_near_bridge(x: float, z: float, margin: float = 4.5) -> bool:
	var p := Vector2(x, z)
	for br in L.BRIDGES:
		var seg_a := Vector2(float(br[1]), float(br[2]))
		var seg_b := Vector2(float(br[3]), float(br[4]))
		var d := p.distance_to(Geometry2D.get_closest_point_to_segment(p, seg_a, seg_b))
		if d <= float(br[5]) * 0.5 + margin:
			return true
	return false


func _place_crystal_cave_decor() -> void:
	var cave_crystals := [
		Vector3(-92.0, 13.0, -74.0),
		Vector3(-91.5, 13.0, -63.0),
		Vector3(-87.0, 13.0, -76.5),
		Vector3(-73.5, 13.0, -74.5),
		Vector3(-87.0, 13.0, -57.2),
		Vector3(-77.0, 13.0, -57.2),
		Vector3(-56.5, 15.0, -74.0),
		Vector3(-56.5, 15.0, -60.0),
		Vector3(-33.5, 15.0, -74.5),
		Vector3(-33.5, 15.0, -59.5),
	]
	for pos_base: Vector3 in cave_crystals:
		var pos := pos_base
		pos.y = b.terrain_height_at(pos.x, pos.z)
		var sc := rng.randf_range(0.85, 1.18)
		var xf := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * sc), pos)
		items.append([S_CRYSTAL_CLUSTER, xf, true])
		_solid_obstacles.append([Vector2(pos.x, pos.z), 1.3 * sc])


func _place_lava_river_basalt_columns() -> void:
	var cols := [
		[130.0, -50.0, 1.35], [158.0, -52.0, 1.35], [158.0, -16.0, 1.25], [134.0, -12.0, 1.15],
		[200.0, -27.0, 1.35], [179.0, -27.0, 1.35],
		[178.0, -18.0, 1.3], [146.0, -4.0, 1.25], [166.0, 10.0, 1.35], [124.0, 18.0, 1.25],
		[150.0, 28.0, 1.3], [114.0, 44.0, 1.3], [144.0, 50.0, 1.25], [184.0, -4.0, 1.35],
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
		[S_CART_SUPPLIES, -104.0, 48.0, 25.0],
		[S_BARREL_STACK, -86.0, 46.0, -35.0],
		[S_RUINED_CRATES, -95.0, 14.0, 15.0],
		[S_BARREL_STACK, -33.0, 9.0, 20.0],   # Núi Giữa gần đầu cầu Bắc
		[S_BRAZIER, -30.5, 3.0, 0.0],         # Đuốc 2 bên đầu cầu Bridge_MidToNorth
		[S_BRAZIER, -25.5, 3.0, 0.0],
		[S_BARREL_STACK, 10.0, 62.0, 40.0],
		[S_CART_SUPPLIES, 26.0, 48.0, -60.0],
		[S_BRAZIER, -95.0, 57.0, 0.0],
		[S_BRAZIER, -89.0, 57.0, 0.0],
		[S_BRAZIER, 120.0, -30.5, 0.0],
		[S_BRAZIER, 120.0, -21.5, 0.0],
		[S_BRAZIER, 183.0, -42.0, 0.0],
		[S_BRAZIER, 183.0, -30.0, 0.0],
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


func _scatter_pine_forest() -> void:
	var placed := 0
	var attempts := 0
	while placed < 115 and attempts < 1400:
		attempts += 1
		var x := rng.randf_range(-132.0, 130.0)
		var z := rng.randf_range(-88.0, 92.0)
		var is_walk: bool = b.is_walkable_ground(x, z)
		var is_slope: bool = b.is_tree_slope(x, z)
		if not is_walk and not is_slope:
			continue
		if _is_inside_any_cave(x, z, 3.5):
			continue
		if _is_near_bridge(x, z, 4.5):
			continue
		if b.is_near_water(x, z, 4.5):
			continue
		var sp: Vector3 = b.get_splat_weights(x, z)
		if sp.x > 0.15 or sp.y > 0.15 or sp.z > 0.25:
			continue
		if is_walk and L.is_in_flat_pad(x, z) and rng.randf() < 0.90:
			continue
		var y: float = b.terrain_height_at(x, z)
		if y <= L.VOID_Y + 0.5 or y > 24.5:
			continue
		if not _is_flat_enough(x, z, 1.35 if is_slope else 0.75):
			continue
		if not _is_clear_of_obstacles(x, z, 3.2):
			continue

		var tree_size := 2
		if is_walk:
			tree_size = 0 if rng.randf() < 0.30 else (1 if rng.randf() < 0.75 else 2)
		else:
			var r := rng.randf()
			tree_size = 1 if r < 0.18 else (2 if r < 0.52 else (3 if r < 0.84 else 4))

		var tree_var: PackedScene = V_AUTUMN if rng.randf() < 0.16 else V_CONIFER
		var xf := Transform3D(Basis.IDENTITY, Vector3(x, y, z))
		items.append([S_TREE, xf, true, {
			"size": tree_size,
			"variant": tree_var,
			"cast_shadows": is_walk or rng.randf() < 0.35,
		}])
		_solid_obstacles.append([Vector2(x, z), 2.4])
		placed += 1


func _scatter_slate_boulders() -> void:
	var placed := 0
	var attempts := 0
	while placed < 46 and attempts < 600:
		attempts += 1
		var x := rng.randf_range(-124.0, 200.0)
		var z := rng.randf_range(-90.0, 86.0)
		if not b.is_walkable_ground(x, z):
			continue
		if _is_inside_any_cave(x, z, 1.0):
			continue
		if _is_near_bridge(x, z, 4.0):
			continue
		if L.is_in_flat_pad(x, z) and rng.randf() < 0.85:
			continue
		if b.is_near_water(x, z, 3.2):
			continue
		var sp: Vector3 = b.get_splat_weights(x, z)
		if sp.x > 0.25:
			continue
		if not _is_clear_of_obstacles(x, z, 3.4):
			continue
		if not _is_flat_enough(x, z, 0.48):
			continue
		var y: float = b.terrain_height_at(x, z)
		var sc := rng.randf_range(0.75, 1.32)
		var xf := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * sc), Vector3(x, y, z))
		items.append([S_SLATE_BOULDER, xf, true])
		_solid_obstacles.append([Vector2(x, z), 1.8 * sc])
		placed += 1


func _scatter_alpine_foliage() -> void:
	var placed := 0
	var attempts := 0
	while placed < 185 and attempts < 1600:
		attempts += 1
		var x := rng.randf_range(-128.0, 125.0)
		var z := rng.randf_range(-86.0, 92.0)
		if not b.is_walkable_ground(x, z):
			continue
		if _is_inside_any_cave(x, z, 2.0):
			continue
		if _is_near_bridge(x, z, 3.5):
			continue
		if b.is_near_water(x, z, 3.8):
			continue
		var sp: Vector3 = b.get_splat_weights(x, z)
		if sp.x > 0.12 or sp.y > 0.12 or sp.z > 0.15:
			continue
		var y: float = b.terrain_height_at(x, z)
		if y <= L.VOID_Y + 0.5 or y > 23.8:
			continue
		if not _is_flat_enough(x, z, 0.5):
			continue
		if not _is_clear_of_obstacles(x, z, 1.2):
			continue
		var scene_path: String = FLOWER_SCENES[rng.randi() % FLOWER_SCENES.size()] if rng.randf() < 0.22 else GRASS_SCENES[rng.randi() % GRASS_SCENES.size()]
		var sc := rng.randf_range(0.85, 1.35)
		var xf := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * sc), Vector3(x, y, z))
		items.append([scene_path, xf, false])
		placed += 1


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
