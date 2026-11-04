class_name ForestDecorScatter
extends RefCounted

## Rải đồ trang trí lên forest_main theo bố cục map (dùng bởi tools/build_forest_decor.gd):
##   - sát hàng cây : cỏ cao, bụi lá / bụi hoa, cụm nấm, gốc cây, khúc gỗ đổ (có nấm tai mèo / nấm kim châm mọc trên gỗ),
##                    tổ ong treo trên một số cây lớn
##   - chân vách    : đá, cỏ cao, ít nấm
##   - bãi cỏ trống : hoa dại / cỏ ba lá thành từng đám, cỏ ngắn lác đác
##   - mảng đất     : cỏ ngắn viền quanh mép, sỏi
## Dữ liệu: bản đồ trộn forest_main_splat.png (R đất, G lá khô, B chân vách) + vị trí cây, cầu thang, đồ gameplay.
## Đồ có va chạm (đá vừa, gốc cây, khúc gỗ) chỉ đặt sát cây / vách, tránh xa cầu thang và đồ gameplay.
## Không đặt gì lên mặt nước (hồ, sông, đoạn nước trên mép thác); dọc bờ nước rải lau sậy, cỏ cao, đá, sỏi.
## Kết quả: `items` = danh sách [đường dẫn scene/model, Transform3D, có_va_chạm].

const SPLAT := "res://assets/textures/forest_main_splat.png"
const MAT := "res://assets/materials/forest_terrain_material.tres"
const J := "res://assets/models/jungle/"

const GRASS_SHORT := ["grass/grass_short_a", "grass/grass_short_b"]
const GRASS_TALL := ["grass/grass_tall_a", "grass/grass_tall_b"]
const REEDS := ["grass/reeds"]
const WILDFLOWERS := ["grass/wildflower_yellow", "grass/wildflower_white", "grass/wildflower_pink", "grass/wildflower_blue", "grass/clover_a", "grass/clover_flower"]
const BUSHES_GREEN := ["flower/flower_bush_green_small", "flower/flower_bush_green_large"]
const BUSHES_FLOWER := ["flower/flower_bush_red_small", "flower/flower_bush_pink_small", "flower/flower_bush_blue_small", "flower/flower_bush_white_small",
	"flower/flower_bush_red_large", "flower/flower_bush_pink_large", "flower/flower_bush_blue_large", "flower/flower_bush_white_large"]
const PEBBLES := ["rock/pebble_a", "rock/pebble_b", "rock/pebble_c"]
const ROCKS := ["rock/rock_a", "rock/rock_b", "rock/rock_c", "rock/slab_a", "rock/slab_b"]
const PILLARS := ["rock/pillar_a", "rock/pillar_b", "rock/pillar_c"]
const STUMPS := ["stump/stump_small", "stump/stump_medium", "stump/stump_large"]
const LOG := "wood/wood"
const HIVES := ["beehive/beehive_a", "beehive/beehive_b"]
## Nấm mọc trên đất: [model, chiều cao mong muốn (m)]
const MUSHROOMS_GROUND := [["fly_agaric/small_fly_agaric", 0.3], ["fly_agaric/medium_fly_agaric", 0.42], ["fly_agaric/fly_agaric_bunch", 0.4],
	["chanterelle/cluster_chanterelle", 0.3], ["rosy_bonnet/rosybonnet_bunch", 0.35], ["champignon/champignon_bunch", 0.3],
	["amethyst_deceiver/amethyst_bunch", 0.3], ["death_cap/deathcap_bundle", 0.4], ["ink_caps/inkcaps_group", 0.42]]
## Nấm mọc trên gỗ (gốc cây, khúc gỗ)
const MUSHROOMS_WOOD := [["turkey_tail/turkeytail_bunch", 0.35], ["oyster/oyster_bunch", 0.35], ["enoki/enoki_bunch", 0.3]]

var rng := RandomNumberGenerator.new()
var _noise := FastNoiseLite.new()
var _height := {}
var items: Array = []
var _blocked: Array[Vector3] = []
## Vùng có nước (x0, z0, x1, z1, y mặt nước): không đặt đồ trang trí lên trên
var _water: Array = []
## Vùng không đặt đồ có va chạm (x0, z0, x1, z1, y tối đa): mê cung bụi + hõm cuối mê cung ở Rừng trăng (lối 4 m)
const NO_SOLID := [[10, 26, 50, 64, 3.0]]


func scatter(level: Node) -> Array:
	rng.seed = 2026
	_noise.seed = 77
	_noise.frequency = 0.06
	items.clear()
	var splat := Image.load_from_file(ProjectSettings.globalize_path(SPLAT))
	var rect: Vector4 = (load(MAT) as ShaderMaterial).get_shader_parameter("splat_rect")
	var terrain: GridMap = level.get_node("Terrain")
	var lib := terrain.mesh_library
	# Cây
	var trees := {}
	var big_trees: Array = []
	var forest := level.get_node_or_null("Forest") as Node3D
	if forest:
		for t in forest.get_children():
			if t is Node3D:
				var p: Vector3 = forest.transform * (t as Node3D).position
				trees[_key(p)] = true
				if int(t.get("size")) >= 3:
					big_trees.append(p)
	# Điểm cần tránh đặt đồ có va chạm: cầu thang + đồ gameplay
	for c in terrain.get_used_cells():
		if lib.get_item_name(terrain.get_cell_item(c)).begins_with("stair"):
			_blocked.append(terrain.transform * terrain.map_to_local(c))
	var gp := level.get_node_or_null("Gameplay")
	if gp:
		for zone in gp.get_children():
			for n in zone.get_children():
				if n is Node3D:
					_blocked.append(_global_pos(n as Node3D))
	_collect_water(level)
	# Ô nền đi được (không có cây)
	var floor_cells := {}
	for c in terrain.get_used_cells():
		if not lib.get_item_name(terrain.get_cell_item(c)).begins_with("floor"):
			continue
		var center := terrain.transform * terrain.map_to_local(c)
		var k := _key(center)
		if trees.has(k):
			continue
		var y := center.y + 1.0
		if not floor_cells.has(k) or floor_cells[k].y < y:
			floor_cells[k] = Vector3(center.x, y, center.z)
	for k: Vector2i in floor_cells:
		var pos: Vector3 = floor_cells[k]
		var near_tree := false
		for dz in range(-1, 2):
			for dx in range(-1, 2):
				if trees.has(k + Vector2i(dx, dz)):
					near_tree = true
		var sx := clampi(int((pos.x - rect.x) / rect.z * splat.get_width()), 0, splat.get_width() - 1)
		var sz := clampi(int((pos.z - rect.y) / rect.w * splat.get_height()), 0, splat.get_height() - 1)
		var s := splat.get_pixel(sx, sz)
		var dirt := s.r
		var wall := s.b
		var n := _noise.get_noise_2d(pos.x, pos.z) * 0.5 + 0.5
		if _in_water(pos, 0.3):
			continue
		var solid_ok := _free(pos, 3.5) and not _no_solid(pos)
		var soft_ok := _free(pos, 1.2)
		if not soft_ok:
			continue
		# Bờ nước: lau sậy, cỏ cao, đá, sỏi dày hơn để dòng nước có bờ tự nhiên
		if _in_water(pos, 2.6):
			_roll(pos, 0.55, REEDS + GRASS_TALL, Vector2i(2, 4), Vector2(1.1, 1.6))
			_roll(pos, 0.35, PEBBLES, Vector2i(2, 4), Vector2(1.3, 2.2))
			if solid_ok:
				_roll(pos, 0.22, ROCKS, Vector2i(1, 2), Vector2(0.8, 1.2), true)
			_mushrooms(pos, 0.04, MUSHROOMS_GROUND)
			continue
		if near_tree:
			_roll(pos, 0.45, GRASS_TALL, Vector2i(2, 4), Vector2(1.3, 1.8))
			_roll(pos, 0.25, BUSHES_GREEN, Vector2i(1, 2), Vector2(1.0, 1.4))
			_roll(pos, 0.14, BUSHES_FLOWER, Vector2i(1, 2), Vector2(1.0, 1.3))
			_mushrooms(pos, 0.14, MUSHROOMS_GROUND)
			if solid_ok:
				if rng.randf() < 0.035:
					_stump(pos)
				elif rng.randf() < 0.025:
					_log(pos)
		elif wall > 0.35:
			if solid_ok:
				_roll(pos, 0.12, ROCKS, Vector2i(1, 2), Vector2(0.9, 1.3), true)
				_roll(pos, 0.025, PILLARS, Vector2i(1, 1), Vector2(0.8, 1.1), true)
			_roll(pos, 0.3, GRASS_TALL, Vector2i(2, 3), Vector2(1.2, 1.6))
			_roll(pos, 0.04, REEDS, Vector2i(1, 2), Vector2(1.0, 1.3))
			_mushrooms(pos, 0.05, MUSHROOMS_GROUND)
		elif dirt > 0.6:
			_roll(pos, 0.1, PEBBLES, Vector2i(2, 4), Vector2(1.2, 2.0))
		elif dirt > 0.25:
			_roll(pos, 0.4, GRASS_SHORT, Vector2i(2, 4), Vector2(1.4, 2.0))
			_roll(pos, 0.12, PEBBLES, Vector2i(1, 3), Vector2(1.2, 2.0))
		else:
			if n > 0.58:
				_roll(pos, 0.5, WILDFLOWERS, Vector2i(3, 6), Vector2(1.2, 1.7))
				_roll(pos, 0.25, GRASS_SHORT, Vector2i(2, 4), Vector2(1.4, 2.0))
			else:
				_roll(pos, 0.15, GRASS_SHORT, Vector2i(1, 3), Vector2(1.4, 2.0))
	_hives(big_trees, floor_cells)
	return items


func _key(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / 2.0), floori(p.z / 2.0))


func _global_pos(n: Node3D) -> Vector3:
	var xf := n.transform
	var p := n.get_parent()
	while p:
		if p is Node3D:
			xf = (p as Node3D).transform * xf
		p = p.get_parent()
	return xf.origin


## Mặt nước trong node "Water": hộp nước (MeshInstance3D), sông (width × length theo +Z), thác (đoạn phẳng trên mép)
func _collect_water(level: Node) -> void:
	var w := level.get_node_or_null("Water")
	if w == null:
		return
	for n in w.get_children():
		if not n is Node3D:
			continue
		var p := _global_pos(n as Node3D)
		if n.get("lip_length") != null:
			var hw: float = float(n.get("width")) / 2.0
			_water.append([p.x - hw, p.z - float(n.get("lip_length")), p.x + hw, p.z + 1.0, p.y])
		elif n.get("length") != null:
			var hw: float = float(n.get("width")) / 2.0
			_water.append([p.x - hw, p.z, p.x + hw, p.z + float(n.get("length")), p.y])
		elif n is MeshInstance3D and (n as MeshInstance3D).mesh:
			var a: AABB = (n as MeshInstance3D).get_aabb()
			_water.append([p.x + a.position.x, p.z + a.position.z, p.x + a.end.x, p.z + a.end.z, p.y + a.end.y])


## Ô (tâm ô) nằm trong vùng nước nở rộng thêm `pad` mét (cùng độ cao)
func _in_water(pos: Vector3, pad: float) -> bool:
	for r in _water:
		if absf(pos.y - float(r[4])) < 2.5 and pos.x > r[0] - pad and pos.x < r[2] + pad and pos.z > r[1] - pad and pos.z < r[3] + pad:
			return true
	return false


func _no_solid(pos: Vector3) -> bool:
	for r in NO_SOLID:
		if pos.y < r[4] and pos.x > r[0] and pos.x < r[2] and pos.z > r[1] and pos.z < r[3]:
			return true
	return false


func _free(pos: Vector3, r: float) -> bool:
	for b in _blocked:
		if absf(b.y - pos.y) < 4.0 and Vector2(b.x - pos.x, b.z - pos.z).length() < r:
			return false
	return true


func _add(path: String, xf: Transform3D, solid := false) -> void:
	items.append([path, xf, solid])


func _xf(pos: Vector3, sc: float, rot := -1.0) -> Transform3D:
	var b := Basis(Vector3.UP, rng.randf() * TAU if rot < 0.0 else rot).scaled(Vector3.ONE * sc)
	return Transform3D(b, pos)


## 1 cụm (min..max món cùng loại chụm quanh pos) với xác suất chance
func _roll(pos: Vector3, chance: float, list: Array, cluster := Vector2i(1, 1), sc := Vector2(0.9, 1.2), solid := false) -> void:
	if rng.randf() >= chance:
		return
	var path: String = J + list[rng.randi() % list.size()] + ".tscn"
	var base := pos + Vector3(rng.randf_range(-0.6, 0.6), 0, rng.randf_range(-0.6, 0.6))
	for i in rng.randi_range(cluster.x, cluster.y):
		var off := Vector3(rng.randf_range(-0.7, 0.7), 0, rng.randf_range(-0.7, 0.7)) if not solid else Vector3.ZERO
		_add(path, _xf(base + off, rng.randf_range(sc.x, sc.y)), solid)


func _mushroom_xf(m: Array, pos: Vector3, mul := 1.0) -> Transform3D:
	var path: String = J + "mushroom/" + m[0] + ".glb"
	return _xf(pos, _unit_height(path) * float(m[1]) * mul * rng.randf_range(0.8, 1.2))


func _mushrooms(pos: Vector3, chance: float, list: Array) -> void:
	if rng.randf() >= chance:
		return
	var m: Array = list[rng.randi() % list.size()]
	var path: String = J + "mushroom/" + m[0] + ".glb"
	var base := pos + Vector3(rng.randf_range(-0.6, 0.6), 0, rng.randf_range(-0.6, 0.6))
	for i in rng.randi_range(1, 3):
		_add(path, _mushroom_xf(m, base + Vector3(rng.randf_range(-0.5, 0.5), 0, rng.randf_range(-0.5, 0.5)), 1.4))


func _stump(pos: Vector3) -> void:
	var path: String = J + STUMPS[rng.randi() % STUMPS.size()] + ".tscn"
	_add(path, _xf(pos, rng.randf_range(0.9, 1.2)), true)
	# Nấm mọc bám chân gốc cây
	if rng.randf() < 0.6:
		var m: Array = MUSHROOMS_WOOD[rng.randi() % MUSHROOMS_WOOD.size()]
		var a := rng.randf() * TAU
		_add(J + "mushroom/" + m[0] + ".glb", _mushroom_xf(m, pos + Vector3(cos(a), 0, sin(a)) * 0.55, 1.2))


func _log(pos: Vector3) -> void:
	var rot := rng.randf() * TAU
	# Khúc gỗ wood.tscn: trụ bán kính 0,4 m nằm dọc trục Z → nâng lên cho nằm trên đất
	_add(J + LOG + ".tscn", Transform3D(Basis(Vector3.UP, rot), pos + Vector3(0, 0.32, 0)), true)
	if rng.randf() < 0.7:
		var m: Array = MUSHROOMS_WOOD[rng.randi() % MUSHROOMS_WOOD.size()]
		var along := Basis(Vector3.UP, rot) * Vector3(0, 0, rng.randf_range(-0.6, 0.6))
		var side := Basis(Vector3.UP, rot) * Vector3(0.38, 0, 0)
		_add(J + "mushroom/" + m[0] + ".glb", _mushroom_xf(m, pos + along + side + Vector3(0, 0.15, 0), 1.0))


## Tổ ong treo trên một số cây lớn sát lối đi (khoảng 1 tổ / 25 cây đủ điều kiện, tối đa 14 tổ)
func _hives(big_trees: Array, floor_cells: Dictionary) -> void:
	var cands: Array = []
	for p: Vector3 in big_trees:
		var k := _key(p)
		# Phía nam cây có ô đi được (tổ treo về phía camera)
		if floor_cells.has(k + Vector2i(0, 1)) and _free(p, 3.0):
			cands.append(p)
	cands.shuffle()
	var n := mini(14, cands.size() / 25 + 1)
	for i in n:
		var p: Vector3 = cands[i]
		var path: String = J + HIVES[rng.randi() % HIVES.size()] + ".tscn"
		_add(path, Transform3D(Basis(Vector3.UP, rng.randf_range(-0.4, 0.4)), p + Vector3(0, rng.randf_range(2.8, 3.4), 0.85)))


## Hệ số để model cao đúng 1 m
func _unit_height(path: String) -> float:
	if _height.has(path):
		return _height[path]
	var inst: Node3D = (load(path) as PackedScene).instantiate()
	var lo := INF
	var hi := -INF
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		var xf := (mi as Node3D).transform
		var p := mi.get_parent()
		while p and p != inst:
			if p is Node3D:
				xf = (p as Node3D).transform * xf
			p = p.get_parent()
		var b := xf * (mi as MeshInstance3D).get_aabb()
		lo = minf(lo, b.position.y)
		hi = maxf(hi, b.end.y)
	inst.free()
	var s := 1.0 / maxf(hi - lo, 0.001)
	_height[path] = s
	return s
