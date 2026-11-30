class_name MountainDecor
extends RefCounted

## Rải cảnh quan Map 4 v5 (Dãy Núi Leo Tầng 224m x 320m, Tree Line y <= 30.5m):
## - Chân núi (3m), Cao Nguyên Thông (13m) & sườn Tầng 1-3: rừng thông `conifer_lite` + lá thu `autumn_lite`, cỏ & hoa dại
## - Trên Tree Line (> 30.5m): đá núi trần, đá phiến tự nhiên & cột bazan sườn dung nham
## - Tinh thể pha lê bên trong Hang Pha Lê & Lõi Cộng Hưởng.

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

	_place_lava_river_basalt_columns()
	_place_hub_and_quarry_props()
	_scatter_pine_forest()
	_scatter_slate_boulders()
	_scatter_alpine_foliage()
	return items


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


func _is_near_bridge(x: float, z: float, margin: float = 4.5) -> bool:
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
	return false


func _place_lava_river_basalt_columns() -> void:
	var cols := [
		[16.0, -158.0, 1.35], [36.0, -160.0, 1.35], [36.0, -134.0, 1.25], [16.0, -132.0, 1.15],
		[54.0, -138.0, 1.35], [76.0, -138.0, 1.35],
		[74.0, -118.0, 1.3], [52.0, -96.0, 1.25], [78.0, -76.0, 1.35], [82.0, -44.0, 1.25],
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
		[S_BRAZIER, -3.5, 151.0, 0.0],
		[S_BRAZIER, 3.5, 151.0, 0.0],
		[S_BRAZIER, 4.5, -148.5, 0.0],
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


func _scatter_pine_forest() -> void:
	var placed := 0
	var attempts := 0
	while placed < 170 and attempts < 2600:
		attempts += 1
		var x := rng.randf_range(-116.0, 112.0)
		var z := rng.randf_range(-38.0, 166.0)
		var is_walk: bool = b.is_walkable_ground(x, z)
		var is_slope: bool = b.is_tree_slope(x, z)
		if not is_walk and not is_slope:
			continue
		if _is_near_cave_portal(x, z, 8.5):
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
		if y <= L.VOID_Y + 0.5 or y > 30.5:
			continue
		if not _is_flat_enough(x, z, 1.40 if is_slope else 0.75):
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
		if _is_near_bridge(x, z, 4.0):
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


func _scatter_alpine_foliage() -> void:
	var placed := 0
	var attempts := 0
	while placed < 240 and attempts < 2600:
		attempts += 1
		var x := rng.randf_range(-110.0, 106.0)
		var z := rng.randf_range(-44.0, 164.0)
		if not b.is_walkable_ground(x, z):
			continue
		if _is_near_cave_portal(x, z, 7.0):
			continue
		if _is_near_bridge(x, z, 3.5):
			continue
		if b.is_near_water(x, z, 3.8):
			continue
		var sp: Vector3 = b.get_splat_weights(x, z)
		if sp.x > 0.12 or sp.y > 0.12 or sp.z > 0.15:
			continue
		var y: float = b.terrain_height_at(x, z)
		if y <= L.VOID_Y + 0.5 or y > 30.0:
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
