class_name DesertV3Decor
extends RefCounted

## Rải cảnh quan sa mạc (Desert flora & geology scatter) cho DesertV3Builder.
## Phân nhóm:
## - Vật thể có va chạm (Solid): Cây cọ, xương rồng saguaro/cluster/prickly, agave, cây khô, tảng đá sa thạch, cột đá
##   được lưu thành node StaticBody3D trong Decor/Solid.
## - Cây cỏ nhỏ không va chạm (Batched): Cỏ sa mạc (desert_grass), bụi sa mạc (desert_shrub)
##   được gom vào MultiMeshInstance3D chia theo ô 48m trong Decor/Batched.

const L := preload("res://tools/desert_v3_layout.gd")

# Scenes có va chạm (StaticBody3D)
const S_PALM := "res://entities/objects/desert/palm_tree_3d.tscn"
const S_PALM_TWIN := "res://entities/objects/desert/palm_twin_3d.tscn"
const S_CACTUS_SAGUARO := "res://entities/objects/desert/cactus_saguaro.tscn"
const S_CACTUS_CLUSTER := "res://entities/objects/desert/cactus_cluster.tscn"
const S_CACTUS_PRICKLY := "res://entities/objects/desert/cactus_prickly.tscn"
const S_AGAVE := "res://entities/objects/desert/agave_plant.tscn"
const S_DEAD_TREE := "res://entities/objects/desert/dead_tree.tscn"
const S_BOULDER := "res://entities/objects/desert/sandstone_boulder.tscn"
const S_PILLAR := "res://entities/objects/desert/sandstone_pillar.tscn"
const S_RUIN_PILLAR := "res://entities/objects/desert/ruin_pillar.tscn"
const S_BROKEN_PIER := "res://entities/objects/desert/broken_wooden_pier.tscn"

# Scenes không va chạm (MultiMesh batch)
const S_GRASS := "res://entities/objects/desert/desert_grass.tscn"
const S_SHRUB := "res://entities/objects/desert/desert_shrub.tscn"

var b   # DesertV3Builder
var rng := RandomNumberGenerator.new()
var items: Array = []
var _solid_positions: Array[Vector2] = []


func scatter(builder) -> Array:
	b = builder
	rng.seed = 20261114
	items.clear()
	_solid_positions.clear()

	var w: int = b._fw
	var d: int = b._fd

	# Cầu cảng gỗ gãy ở hồ Ốc Đảo
	_add_item(S_BROKEN_PIER, Transform3D(Basis().rotated(Vector3.UP, 2.1), Vector3(26.0, 0.72, 38.0)), true)

	# Quét lưới theo bước 2.5m để rải cảnh quan
	var step_fine := 5 # 5 * 0.5m = 2.5m
	for j in range(4, d - 4, step_fine):
		for i in range(4, w - 4, step_fine):
			var k := j * w + i
			var kind: int = b._fk[k]
			if kind == b.K_VOID or kind == b.K_WATER:
				continue

			var base_x: float = b._fx(i) + rng.randf_range(-0.9, 0.9)
			var base_z: float = b._fz(j) + rng.randf_range(-0.9, 0.9)

			# Bỏ qua khu vực cấm đặt chướng ngại vật
			if L.is_in_clear_zone(base_x, base_z):
				continue
			if L.is_near_path(base_x, base_z, 1.5):
				continue
			if L.is_in_pit(base_x, base_z) > 0:
				continue
			if b.is_in_water(base_x, base_z):
				continue

			var y: float = b.terrain_height_at(base_x, base_z)
			var pos := Vector3(base_x, y, base_z)

			# Phân vùng theo vị trí địa lý
			var p2 := Vector2(base_x, base_z)
			var dist_oasis := p2.distance_to(Vector2(22.0, 42.0))
			var dist_ruins := p2.distance_to(Vector2(42.0, -4.0))
			var dist_temple := p2.distance_to(Vector2(14.0, -64.0))
			var dist_canyon := p2.distance_to(Vector2(-40.0, -16.0))

			# 1. Khu vực Ốc Đảo (dist <= 36m)
			if dist_oasis <= 36.0:
				_scatter_oasis(pos, dist_oasis)
			# 2. Cao Nguyên Tàn Tích (dist <= 26m)
			elif dist_ruins <= 26.0:
				_scatter_ruins(pos)
			# 3. Lối lên Đền Cổ (dist <= 24m)
			elif dist_temple <= 24.0:
				_scatter_temple_approach(pos)
			# 4. Hẻm Núi Cát (dist <= 24m)
			elif dist_canyon <= 24.0:
				_scatter_canyon(pos)
			# 5. Cồn cát rộng và sườn núi (Open Dunes & Highlands)
			else:
				_scatter_open_dunes(pos, kind)

	return items


func _scatter_oasis(pos: Vector3, dist_oasis: float) -> void:
	# Cận mép nước: cỏ và bụi rải dày
	if dist_oasis < 28.0:
		if rng.randf() < 0.65:
			_add_batched(S_GRASS, pos, rng.randf_range(0.8, 1.3))
		if rng.randf() < 0.40:
			_add_batched(S_SHRUB, pos + Vector3(rng.randf_range(-0.5, 0.5), 0, rng.randf_range(-0.5, 0.5)), rng.randf_range(0.7, 1.2))

	# Cây cọ và agave
	var roll := rng.randf()
	if roll < 0.22 and _can_place_solid(pos.x, pos.z, 3.8):
		var palm_scene := S_PALM if rng.randf() < 0.6 else S_PALM_TWIN
		var rot := rng.randf() * TAU
		var sc := rng.randf_range(0.85, 1.25)
		_add_item(palm_scene, Transform3D(Basis().rotated(Vector3.UP, rot).scaled(Vector3.ONE * sc), pos), true)
	elif roll < 0.38 and _can_place_solid(pos.x, pos.z, 2.2):
		var rot := rng.randf() * TAU
		var sc := rng.randf_range(0.8, 1.2)
		_add_item(S_AGAVE, Transform3D(Basis().rotated(Vector3.UP, rot).scaled(Vector3.ONE * sc), pos), true)
	elif roll < 0.48 and _can_place_solid(pos.x, pos.z, 2.8):
		var rot := rng.randf() * TAU
		var sc := rng.randf_range(0.75, 1.3)
		_add_item(S_BOULDER, Transform3D(Basis().rotated(Vector3.UP, rot).scaled(Vector3.ONE * sc), pos), true)


func _scatter_ruins(pos: Vector3) -> void:
	var roll := rng.randf()
	if roll < 0.18 and _can_place_solid(pos.x, pos.z, 3.2):
		var pillar_scene := S_RUIN_PILLAR if rng.randf() < 0.65 else S_PILLAR
		var rot := rng.randf() * TAU
		var sc := rng.randf_range(0.9, 1.25)
		_add_item(pillar_scene, Transform3D(Basis().rotated(Vector3.UP, rot).scaled(Vector3.ONE * sc), pos), true)
	elif roll < 0.32 and _can_place_solid(pos.x, pos.z, 2.6):
		var rot := rng.randf() * TAU
		var sc := rng.randf_range(0.8, 1.3)
		_add_item(S_BOULDER, Transform3D(Basis().rotated(Vector3.UP, rot).scaled(Vector3.ONE * sc), pos), true)
	elif roll < 0.45:
		_add_batched(S_SHRUB, pos, rng.randf_range(0.6, 1.0))


func _scatter_temple_approach(pos: Vector3) -> void:
	var roll := rng.randf()
	if roll < 0.16 and _can_place_solid(pos.x, pos.z, 3.5):
		var rot := rng.randf() * TAU
		var sc := rng.randf_range(0.9, 1.2)
		_add_item(S_PILLAR, Transform3D(Basis().rotated(Vector3.UP, rot).scaled(Vector3.ONE * sc), pos), true)
	elif roll < 0.28 and _can_place_solid(pos.x, pos.z, 2.8):
		var rot := rng.randf() * TAU
		var sc := rng.randf_range(0.8, 1.3)
		_add_item(S_BOULDER, Transform3D(Basis().rotated(Vector3.UP, rot).scaled(Vector3.ONE * sc), pos), true)
	elif roll < 0.40:
		_add_batched(S_SHRUB, pos, rng.randf_range(0.6, 1.0))


func _scatter_canyon(pos: Vector3) -> void:
	var roll := rng.randf()
	if roll < 0.22 and _can_place_solid(pos.x, pos.z, 3.0):
		var rot := rng.randf() * TAU
		var sc := rng.randf_range(0.85, 1.35)
		_add_item(S_BOULDER, Transform3D(Basis().rotated(Vector3.UP, rot).scaled(Vector3.ONE * sc), pos), true)
	elif roll < 0.30 and _can_place_solid(pos.x, pos.z, 3.2):
		var rot := rng.randf() * TAU
		var sc := rng.randf_range(0.8, 1.1)
		_add_item(S_DEAD_TREE, Transform3D(Basis().rotated(Vector3.UP, rot).scaled(Vector3.ONE * sc), pos), true)
	elif roll < 0.45:
		_add_batched(S_SHRUB, pos, rng.randf_range(0.7, 1.1))


func _scatter_open_dunes(pos: Vector3, kind: int) -> void:
	var roll := rng.randf()
	if kind == b.K_TREE: # Vách núi viền ngoài
		if roll < 0.18 and _can_place_solid(pos.x, pos.z, 3.2):
			var rot := rng.randf() * TAU
			var sc := rng.randf_range(1.0, 1.6)
			_add_item(S_BOULDER, Transform3D(Basis().rotated(Vector3.UP, rot).scaled(Vector3.ONE * sc), pos), true)
		elif roll < 0.28 and _can_place_solid(pos.x, pos.z, 3.5):
			var rot := rng.randf() * TAU
			var sc := rng.randf_range(0.9, 1.4)
			_add_item(S_PILLAR, Transform3D(Basis().rotated(Vector3.UP, rot).scaled(Vector3.ONE * sc), pos), true)
		return

	# Cồn cát mở
	if roll < 0.08 and _can_place_solid(pos.x, pos.z, 3.5):
		var rot := rng.randf() * TAU
		var sc := rng.randf_range(0.85, 1.25)
		_add_item(S_CACTUS_SAGUARO, Transform3D(Basis().rotated(Vector3.UP, rot).scaled(Vector3.ONE * sc), pos), true)
	elif roll < 0.15 and _can_place_solid(pos.x, pos.z, 2.8):
		var cactus_scene := S_CACTUS_CLUSTER if rng.randf() < 0.55 else S_CACTUS_PRICKLY
		var rot := rng.randf() * TAU
		var sc := rng.randf_range(0.8, 1.2)
		_add_item(cactus_scene, Transform3D(Basis().rotated(Vector3.UP, rot).scaled(Vector3.ONE * sc), pos), true)
	elif roll < 0.20 and _can_place_solid(pos.x, pos.z, 3.2):
		var rot := rng.randf() * TAU
		var sc := rng.randf_range(0.8, 1.15)
		_add_item(S_DEAD_TREE, Transform3D(Basis().rotated(Vector3.UP, rot).scaled(Vector3.ONE * sc), pos), true)
	elif roll < 0.26 and _can_place_solid(pos.x, pos.z, 2.8):
		var rot := rng.randf() * TAU
		var sc := rng.randf_range(0.75, 1.3)
		_add_item(S_BOULDER, Transform3D(Basis().rotated(Vector3.UP, rot).scaled(Vector3.ONE * sc), pos), true)
	elif roll < 0.40:
		_add_batched(S_SHRUB, pos, rng.randf_range(0.65, 1.1))


func _can_place_solid(x: float, z: float, min_dist: float) -> bool:
	var p := Vector2(x, z)
	for prev in _solid_positions:
		if prev.distance_to(p) < min_dist:
			return false
	return true


func _add_item(path: String, xf: Transform3D, is_solid: bool) -> void:
	items.append([path, xf, is_solid])
	if is_solid:
		_solid_positions.append(Vector2(xf.origin.x, xf.origin.z))


func _add_batched(path: String, pos: Vector3, scale: float) -> void:
	var rot := rng.randf() * TAU
	var xf := Transform3D(Basis().rotated(Vector3.UP, rot).scaled(Vector3.ONE * scale), pos)
	items.append([path, xf, false])
