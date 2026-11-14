class_name ForestV2Decor
extends RefCounted

## Đồ trang trí cho forest_v2 (gọi từ ForestV2Builder._build_decor), rải theo lưới mịn 0,5 m của địa hình:
##   - lối mòn (tim đường đất lộ) : sỏi lác đác
##   - bãi cỏ trống               : đám hoa dại / cỏ ba lá theo nhiễu (Bãi hoa ong nhiều hơn), cỏ ngắn lác đác
##   - mép bãi sát hàng cây        : cỏ cao, dương xỉ, bụi lá / bụi hoa, nấm, thường xuân bò đất
##   - dưới tán (ô cây, ≤ 4 m từ lối): dương xỉ cao, nấm, gốc cây, khúc gỗ đổ (có nấm bám), cây khô ở chỗ trống
##   - chân / mép vách             : đá, sỏi, cỏ cao
##   - bờ nước                     : lau sậy, sỏi; mặt hồ: lá súng
## Đồ có va chạm (đá vừa, gốc cây, khúc gỗ) chỉ đặt trên ô cây (không chắn lối đi). Không đặt gì trên bậc thang, cầu.
## Kết quả: `items` = [[đường dẫn scene/model, Transform3D, có_va_chạm], ...].

const J := "res://assets/models/jungle/"
const GRASS_SHORT := ["grass/grass_short_a", "grass/grass_short_b"]
const GRASS_TALL := ["grass/grass_tall_a", "grass/grass_tall_b"]
const WILDFLOWERS := ["grass/wildflower_yellow", "grass/wildflower_white", "grass/wildflower_pink", "grass/wildflower_blue", "grass/clover_a", "grass/clover_flower"]
const BUSHES_GREEN := ["flower/flower_bush_green_small", "flower/flower_bush_green_large"]
const BUSHES_FLOWER := ["flower/flower_bush_red_small", "flower/flower_bush_pink_small", "flower/flower_bush_blue_small", "flower/flower_bush_white_small",
	"flower/flower_bush_yellow_small", "flower/flower_bush_pink_large", "flower/flower_bush_white_large"]
const PEBBLES := ["rock/pebble_a", "rock/pebble_b", "rock/pebble_c"]
const ROCKS := ["rock/rock_a", "rock/rock_b", "rock/rock_c", "rock/slab_a", "rock/slab_b"]
const STUMPS := ["stump/stump_small", "stump/stump_medium", "stump/stump_large"]
const LOG := "wood/wood"
const FERNS := ["flora/fern", "flora/fern"]
const FERNS_TALL := ["flora/fern_tall"]
const DEAD := ["flora/dead_oak", "flora/dead_small"]
const MUSHROOMS_GROUND := [["fly_agaric/small_fly_agaric", 0.3], ["fly_agaric/fly_agaric_bunch", 0.4],
	["chanterelle/cluster_chanterelle", 0.3], ["rosy_bonnet/rosybonnet_bunch", 0.35], ["champignon/champignon_bunch", 0.3],
	["amethyst_deceiver/amethyst_bunch", 0.3], ["ink_caps/inkcaps_group", 0.42]]
const MUSHROOMS_WOOD := [["turkey_tail/turkeytail_bunch", 0.35], ["oyster/oyster_bunch", 0.35], ["enoki/enoki_bunch", 0.3]]
## Bãi hoa ong: hoa dại dày hơn
const MEADOW := Rect2(4, 66, 54, 32)

var b   # ForestV2Builder
var rng := RandomNumberGenerator.new()
var noise := FastNoiseLite.new()
var items: Array = []
var _height := {}
var _near_tree: PackedByteArray
var _near_walk: PackedByteArray
var _near_water: PackedByteArray
var _cliff: PackedByteArray
var _solid: Array[Vector3] = []


func scatter(builder) -> Array:
	b = builder
	rng.seed = 7311
	noise.seed = 91
	noise.frequency = 0.07
	items.clear()
	var w: int = b._fw
	var d: int = b._fd
	_near_tree = _dist_field(func(k: int) -> bool: return b._fk[k] == b.K_TREE, 8)
	_near_walk = _dist_field(func(k: int) -> bool: return b._fk[k] == b.K_GROUND or b._fk[k] == b.K_STAIR, 10)
	_near_water = _dist_field(func(k: int) -> bool: return b._fk[k] == b.K_WATER, 6)
	_cliff = PackedByteArray()
	_cliff.resize(w * d)
	for j in range(2, d - 2):
		for i in range(2, w - 2):
			var k := j * w + i
			var y: float = b._fy[k]
			for o in [-2, 2, -2 * w, 2 * w]:
				if absf(b._fy[k + o] - y) > 1.5:
					_cliff[k] = 1
					break
	# Bước 1 m (2 đỉnh), lệch ngẫu nhiên trong ô
	for j in range(0, d - 1, 2):
		for i in range(0, w - 1, 2):
			var k := j * w + i
			var kind: int = b._fk[k]
			var x: float = b._fx(i) + rng.randf_range(0.0, 1.0)
			var z: float = b._fz(j) + rng.randf_range(0.0, 1.0)
			if b._near_bridge_or_stair(x, z):
				continue
			if kind == b.K_GROUND:
				_ground(k, x, z)
			elif kind == b.K_TREE:
				_under_trees(k, x, z)
			elif kind == b.K_WATER:
				_water(k, x, z)
	return items


## Khoảng cách (số đỉnh, tối đa cap) tới đỉnh thỏa điều kiện – BFS 4 hướng
func _dist_field(pred: Callable, cap: int) -> PackedByteArray:
	var w: int = b._fw
	var n: int = w * b._fd
	var out := PackedByteArray()
	out.resize(n)
	out.fill(255)
	var q := PackedInt32Array()
	for k in n:
		if pred.call(k):
			out[k] = 0
			q.append(k)
	var head := 0
	while head < q.size():
		var k := q[head]
		head += 1
		var dv := out[k]
		if dv >= cap:
			continue
		for o in [1, -1, w, -w]:
			var nk: int = k + o
			if nk < 0 or nk >= n or out[nk] != 255:
				continue
			out[nk] = dv + 1
			q.append(nk)
	return out


func _pos(x: float, z: float) -> Vector3:
	return Vector3(x, b._tdata.height_at(x, z), z)


func _ground(k: int, x: float, z: float) -> void:
	var p := _pos(x, z)
	if _near_landmark(p, 3.2):
		return
	var dirt: float = b._fdirt[k]
	var nt := _near_tree[k]
	if _near_water[k] <= 3:
		_roll(p, 0.3, ["grass/reeds"], Vector2i(2, 4), Vector2(1.0, 1.5))
		_roll(p, 0.06, PEBBLES, Vector2i(1, 3), Vector2(0.8, 1.4))
		return
	if dirt > 0.55:
		_roll(p, 0.035, PEBBLES, Vector2i(1, 2), Vector2(0.7, 1.2))
		return
	if _cliff[k]:
		_roll(p, 0.12, GRASS_TALL, Vector2i(1, 2))
		_roll(p, 0.1, PEBBLES, Vector2i(1, 3), Vector2(0.8, 1.5))
		return
	if nt <= 4:
		# mép bãi sát hàng cây – dày nhất sát cây, thưa dần ra bãi
		var dens := (1.0 - (nt - 1) * 0.2) * 0.6
		var r := rng.randf() / dens
		if r < 0.22:
			_roll(p, 1.0, GRASS_TALL, Vector2i(1, 3), Vector2(1.0, 1.5))
		elif r < 0.38:
			_roll(p, 1.0, FERNS, Vector2i(1, 2), Vector2(1.0, 1.5))
		elif r < 0.45:
			_roll(p, 1.0, BUSHES_GREEN if rng.randf() < 0.55 else BUSHES_FLOWER, Vector2i(1, 2), Vector2(1.0, 1.4))
		elif r < 0.51:
			_mushrooms(p, MUSHROOMS_GROUND)
		elif r < 0.55:
			_roll(p, 1.0, ["flora/ivy"], Vector2i(1, 1), Vector2(1.0, 1.6))
		elif r < 0.62:
			_roll(p, 1.0, WILDFLOWERS, Vector2i(1, 3), Vector2(1.3, 1.8))
		return
	# bãi cỏ trống: đám hoa theo nhiễu
	var meadow := MEADOW.has_point(Vector2(x, z))
	var nv := noise.get_noise_2d(x, z)
	if nv > (0.12 if meadow else 0.38):
		_roll(p, 0.38 if meadow else 0.18, WILDFLOWERS, Vector2i(1, 4), Vector2(1.3, 1.9))
	elif rng.randf() < 0.08:
		_roll(p, 1.0, GRASS_SHORT, Vector2i(1, 3), Vector2(1.1, 1.6))


func _under_trees(k: int, x: float, z: float) -> void:
	var nw := _near_walk[k]
	if nw > 8:
		return
	var p := _pos(x, z)
	if p.y <= b._y(b.BASE_LEVEL) + 0.2 or _near_landmark(p, 3.2):
		return
	var c: Vector2i = b._cell(x, z)
	var has_tree: bool = b._tree_cells.has(c)
	var r := rng.randf()
	if _cliff[k] and r < 0.05:
		_solid_item(J + ROCKS[rng.randi() % ROCKS.size()] + ".tscn", p, rng.randf_range(1.0, 2.2), 1.6)
		return
	if nw <= 4:
		if r < 0.1:
			_roll(p, 1.0, FERNS_TALL if rng.randf() < 0.5 else FERNS, Vector2i(1, 2), Vector2(0.8, 1.2))
		elif r < 0.14:
			_mushrooms(p, MUSHROOMS_GROUND)
		elif r < 0.17 and not has_tree:
			_stump(p)
		elif r < 0.2 and not has_tree:
			_log(p)
		elif r < 0.26:
			_roll(p, 1.0, GRASS_TALL, Vector2i(1, 3), Vector2(1.0, 1.4))
	elif not has_tree and r < 0.012 and nw >= 4:
		# cây khô ở chỗ trống giữa rừng
		if _free(p, 4.0):
			_add(J + DEAD[rng.randi() % DEAD.size()] + ".tscn", _xf(p - Vector3(0, 0.1, 0), rng.randf_range(0.9, 1.2)))
			_solid.append(p)


func _water(k: int, x: float, z: float) -> void:
	# lá súng trên hồ, xa bờ một chút
	var lake: PackedVector2Array = b.waters.get("Lake", PackedVector2Array())
	if lake.is_empty() or not Geometry2D.is_point_in_polygon(Vector2(x, z), lake):
		return
	if _near_walk[k] < 3 and _near_tree[k] < 3:
		return
	if rng.randf() < 0.05:
		var y: float = b._y(0) - b.WATER_DROP + 0.03
		for i in rng.randi_range(1, 3):
			var o := Vector3(rng.randf_range(-1.0, 1.0), 0, rng.randf_range(-1.0, 1.0))
			_add(J + "flora/lily.tscn", _xf(Vector3(x, y, z) + o, rng.randf_range(0.6, 1.1)))


## Gần gốc cổ thụ mốc (bán kính r × tỉ lệ cây) – để trống quanh gốc cho rễ bạnh lộ ra
func _near_landmark(p: Vector3, r: float) -> bool:
	for lm in b.L.LANDMARKS:
		if Vector2(lm[0] - p.x, lm[1] - p.z).length() < r * float(lm[3]):
			return true
	return false


func _free(p: Vector3, r: float) -> bool:
	for s in _solid:
		if Vector2(s.x - p.x, s.z - p.z).length() < r:
			return false
	for s: Vector3 in b._landmarks:
		if Vector2(s.x - p.x, s.z - p.z).length() < 6.0:
			return false
	return true


func _add(path: String, xf: Transform3D, solid := false) -> void:
	items.append([path, xf, solid])


func _xf(pos: Vector3, sc: float, rot := -1.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, rng.randf() * TAU if rot < 0.0 else rot).scaled(Vector3.ONE * sc), pos)


func _roll(pos: Vector3, chance: float, list: Array, cluster := Vector2i(1, 1), sc := Vector2(0.9, 1.2)) -> void:
	if rng.randf() >= chance:
		return
	var path: String = J + list[rng.randi() % list.size()] + ".tscn"
	for i in rng.randi_range(cluster.x, cluster.y):
		var o := Vector3(rng.randf_range(-0.6, 0.6), 0, rng.randf_range(-0.6, 0.6)) if i > 0 else Vector3.ZERO
		var q := pos + o
		q.y = b._tdata.height_at(q.x, q.z)
		_add(path, _xf(q, rng.randf_range(sc.x, sc.y)))


func _solid_item(path: String, p: Vector3, sc: float, r: float) -> void:
	if not _free(p, r):
		return
	_add(path, _xf(p, sc), true)
	_solid.append(p)


func _mushrooms(pos: Vector3, list: Array) -> void:
	var m: Array = list[rng.randi() % list.size()]
	var path: String = J + "mushroom/" + m[0] + ".glb"
	for i in rng.randi_range(1, 3):
		var q := pos + Vector3(rng.randf_range(-0.5, 0.5), 0, rng.randf_range(-0.5, 0.5))
		q.y = b._tdata.height_at(q.x, q.z)
		_add(path, _xf(q, _unit(path) * float(m[1]) * rng.randf_range(1.0, 1.5)))


func _stump(p: Vector3) -> void:
	if not _free(p, 2.5):
		return
	_solid_item(J + STUMPS[rng.randi() % STUMPS.size()] + ".tscn", p, rng.randf_range(0.9, 1.2), 2.5)
	if rng.randf() < 0.6:
		var m: Array = MUSHROOMS_WOOD[rng.randi() % MUSHROOMS_WOOD.size()]
		var a := rng.randf() * TAU
		var path: String = J + "mushroom/" + m[0] + ".glb"
		_add(path, _xf(p + Vector3(cos(a), 0, sin(a)) * 0.55, _unit(path) * float(m[1]) * 1.2))


func _log(p: Vector3) -> void:
	if not _free(p, 3.0):
		return
	var rot := rng.randf() * TAU
	_add(J + LOG + ".tscn", Transform3D(Basis(Vector3.UP, rot), p + Vector3(0, 0.32, 0)), true)
	_solid.append(p)
	if rng.randf() < 0.7:
		var m: Array = MUSHROOMS_WOOD[rng.randi() % MUSHROOMS_WOOD.size()]
		var path: String = J + "mushroom/" + m[0] + ".glb"
		var along := Basis(Vector3.UP, rot) * Vector3(0, 0, rng.randf_range(-0.6, 0.6))
		var side := Basis(Vector3.UP, rot) * Vector3(0.38, 0, 0)
		_add(path, _xf(p + along + side + Vector3(0, 0.15, 0), _unit(path) * float(m[1])))


## Hệ số để model cao đúng 1 m
func _unit(path: String) -> float:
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
		var bb := xf * (mi as MeshInstance3D).get_aabb()
		lo = minf(lo, bb.position.y)
		hi = maxf(hi, bb.end.y)
	inst.free()
	var s := 1.0 / maxf(hi - lo, 0.001)
	_height[path] = s
	return s
