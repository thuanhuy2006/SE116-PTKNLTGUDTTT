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
const S_RUINED_HOUSE_A := "res://entities/objects/desert/ruined_house_a.tscn"
const S_RUINED_HOUSE_B := "res://entities/objects/desert/ruined_house_b.tscn"

# Scenes không va chạm (MultiMesh batch)
const S_GRASS := "res://entities/objects/desert/desert_grass.tscn"
const S_SHRUB := "res://entities/objects/desert/desert_shrub.tscn"

var b   # DesertV3Builder
var rng := RandomNumberGenerator.new()
var items: Array = []
var _solid_positions: Array[Vector2] = []
var _solid_obstacles: Array = [] # [Vector2(x, z), radius: float]


func scatter(builder, extra_obstacles: Array = []) -> Array:
	b = builder
	rng.seed = 20261114
	items.clear()
	_solid_positions.clear()
	_solid_obstacles.clear()
	for obs in extra_obstacles:
		_solid_obstacles.append(obs)

	_place_fixed_landmarks(b)
	_scatter_oasis_flora(b, rng)
	_scatter_canyon_and_ruins(b, rng)
	_scatter_open_dunes(b, rng)
	_scatter_border_ring(b, rng)

	return items


func _scene_radius(path: String, scale_f: float = 1.0) -> float:
	if path.contains("broken_wooden_pier"):
		return 4.3 * scale_f
	if path.contains("ruined_house"):
		return 4.8 * scale_f
	if path.contains("palm_"):
		return 2.8 * scale_f
	if path.contains("sandstone_boulder"):
		return 2.0 * scale_f
	if path.contains("cactus_saguaro") or path.contains("dead_tree"):
		return 1.8 * scale_f
	if path.contains("pillar"):
		return 1.3 * scale_f
	return 1.2 * scale_f


# =====================================================================
# 1. Slope & Structure Clearance Helpers
# =====================================================================

## Kiểm tra độ bằng phẳng của địa hình tại (x, z):
## Lấy mẫu y0 và 4 điểm lân cận cách 1.6m (x±1.6, z) và (x, z±1.6).
## Nếu chênh lệch cao độ abs(yn - y0) > max_diff thì trả về false.
func _is_flat_enough(b_in: RefCounted, x: float, z: float, max_diff: float = 0.42) -> bool:
	var y0: float = b_in.terrain_height_at(x, z)
	if y0 <= L.VOID_Y + 0.5:
		return false
	var neighbors := [
		Vector2(x + 1.6, z),
		Vector2(x - 1.6, z),
		Vector2(x, z + 1.6),
		Vector2(x, z - 1.6)
	]
	for n in neighbors:
		var yn: float = b_in.terrain_height_at(n.x, n.y)
		if yn <= L.VOID_Y + 0.5:
			return false
		if absf(yn - y0) > max_diff:
			return false
	return true


## Kiểm tra khoảng cách an toàn với các công trình, bậc thang, cầu, flat pad và đấu trường
func _is_clear_of_structures(x: float, z: float) -> bool:
	var p := Vector2(x, z)

	# 1. BUILDINGS (cách 7.0m, riêng kim tự tháp 22.0m)
	for bld in L.BUILDINGS:
		var b_pos: Vector3 = bld.get("pos", Vector3.ZERO)
		var b_scene: String = bld.get("scene", "")
		var clear_dist: float = 22.0 if b_scene.contains("pyramid_stepped_shell") else 7.0
		if p.distance_to(Vector2(b_pos.x, b_pos.z)) < clear_dist:
			return false

	# 2. STAIRS (hình chữ nhật mở rộng 3.5m bốn phía)
	for s in L.STAIRS:
		var min_x: float = minf(s[0], s[2]) - 3.5
		var max_x: float = maxf(s[0], s[2]) + 3.5
		var min_z: float = minf(s[1], s[3]) - 3.5
		var max_z: float = maxf(s[1], s[3]) + 3.5
		if x >= min_x and x <= max_x and z >= min_z and z <= max_z:
			return false

	# 3. BRIDGES (đoạn thẳng cầu mở rộng 5.0m)
	for br in L.BRIDGES:
		var a := Vector2(br[1], br[2])
		var b_pt := Vector2(br[3], br[4])
		var cp := Geometry2D.get_closest_point_to_segment(p, a, b_pt)
		if p.distance_to(cp) <= 5.0:
			return false

	# 4. FLAT_PADS (mở rộng 2.0m)
	for fp: Rect2 in L.FLAT_PADS:
		if fp.grow(2.0).has_point(p):
			return false

	# 5. ARENAS (nằm ngoài rx + 1.5m, rz + 1.5m của tâm đấu trường)
	var const_map: Dictionary = (L as Script).get_script_constant_map()
	var arenas = const_map.get("ARENAS")
	if arenas == null:
		arenas = [
			[-48.0, 42.0, 14.0, 14.0],
			[-24.0, -10.0, 20.0, 20.0],
			[44.0, 54.0, 18.0, 18.0],
			[14.0, -50.0, 18.0, 18.0],
			[42.0, -4.0, 20.0, 20.0],
			[114.0, -4.0, 12.0, 12.0],
		]
	for a in arenas:
		var ac_x: float = 0.0
		var ac_z: float = 0.0
		var ar_x: float = 12.0
		var ar_z: float = 12.0
		if a is Array:
			if a.size() >= 5 and a[0] is String:
				ac_x = float(a[1])
				ac_z = float(a[2])
				ar_x = float(a[3])
				ar_z = float(a[3])
			elif a.size() >= 4:
				ac_x = a[0]
				ac_z = a[1]
				ar_x = a[2]
				ar_z = a[3]
			elif a.size() >= 3:
				ac_x = a[0]
				ac_z = a[1]
				ar_x = a[2]
				ar_z = a[2]
		elif a is Dictionary:
			var c = a.get("pos", a.get("center", Vector3.ZERO))
			if c is Vector3:
				ac_x = c.x
				ac_z = c.z
			elif c is Vector2:
				ac_x = c.x
				ac_z = c.y
			ar_x = a.get("rx", a.get("radius", 12.0))
			ar_z = a.get("rz", a.get("radius", 12.0))
		var dx := absf(x - ac_x)
		var dz := absf(z - ac_z)
		if dx <= ar_x + 1.5 and dz <= ar_z + 1.5:
			return false

	# 6. Clear zones, islands, zipline corridor, enclosures & pits từ Layout
	if L.is_in_clear_zone(x, z, 1.0):
		return false
	if L.is_in_enclosure_interior(x, z, 1.5):
		return false
	if b != null and b.has_method("is_cliff_locked") and b.is_cliff_locked(x, z):
		return false
	if L.is_in_pit(x, z) > 0:
		return false

	return true


func _is_water(x: float, z: float) -> bool:
	if b != null and b.has_method("is_in_water"):
		return b.is_in_water(x, z)
	if b != null and b.has_method("is_water"):
		return b.is_water(x, z)
	return false


func _is_on_path(x: float, z: float, margin: float = 2.5) -> bool:
	if b != null and b.has_method("is_on_path"):
		return b.is_on_path(x, z, margin)
	return L.is_near_path(x, z, margin)


# =====================================================================
# 2. Fixed Landmarks
# =====================================================================

## Đặt các mốc cảnh quan cố định (Cầu cảng Ốc Đảo, Nhà cổ đổ nát, Hàng cột tàn tích)
func _place_fixed_landmarks(b_in: RefCounted) -> void:
	# Cầu cảng gỗ gãy ở bờ Tây Nam hồ Ốc Đảo (tránh đè đá bước & lệch tầm nhìn):
	# HoOcDao tâm (18, 42), đặt lệch xuống bờ Tây Nam (6.5, 51.5), mặt nước y = 2.72m
	var xf_pier := Transform3D(Basis().rotated(Vector3.UP, deg_to_rad(35.0)), Vector3(6.5, 2.75, 51.5))
	_add_item(S_BROKEN_PIER, xf_pier, true)

	# Nhà cổ đổ nát ở Cao Nguyên Tàn Tích (dãn cách rõ ràng với Dials, Cột tàn tích & Đường mòn)
	var houses := [
		[S_RUINED_HOUSE_A, Vector2(30.5, -14.5), 0.25],
		[S_RUINED_HOUSE_B, Vector2(50.5, 9.5), -0.35],
	]
	for h in houses:
		var h_pos: Vector2 = h[1]
		if not _is_flat_enough(b_in, h_pos.x, h_pos.y, 0.55):
			continue
		if _is_on_path(h_pos.x, h_pos.y, 2.5):
			continue
		if _can_place_solid_scene(h[0], h_pos.x, h_pos.y, 1.0):
			var yh: float = b_in.terrain_height_at(h_pos.x, h_pos.y)
			_add_item(h[0], Transform3D(Basis().rotated(Vector3.UP, h[2]), Vector3(h_pos.x, yh, h_pos.y)), true)

	# Hàng cột tàn tích (colonnade) dọc rìa Đại lộ Kim Tự Tháp qua Cao Nguyên Tàn Tích
	var colonnade_pts: Array[Vector2] = [
		Vector2(32.0, -10.5), Vector2(36.0, -10.5), Vector2(40.0, -10.5),
		Vector2(44.0, -10.5),
		Vector2(32.0, 3.5), Vector2(53.5, 1.5),
	]
	for cp in colonnade_pts:
		if not _is_flat_enough(b_in, cp.x, cp.y, 0.55):
			continue
		if _is_on_path(cp.x, cp.y, 2.5):
			continue
		var yp: float = b_in.terrain_height_at(cp.x, cp.y)
		var rot := float(cp.x) * 1.3
		var sc := 0.95 + 0.1 * sin(cp.x + cp.y)
		if not _can_place_solid_scene(S_RUIN_PILLAR, cp.x, cp.y, sc):
			continue
		_add_item(S_RUIN_PILLAR, Transform3D(Basis().rotated(Vector3.UP, rot).scaled(Vector3.ONE * sc), Vector3(cp.x, yp, cp.y)), true)


# =====================================================================
# 3. Oasis Flora Scatter
# =====================================================================

## Rải thực vật Ốc Đảo: Cây cọ, agave, cỏ, bụi trong vành đai màu mỡ 2.4m .. 7.5m quanh mặt nước
func _scatter_oasis_flora(b_in: RefCounted, rng_in: RandomNumberGenerator) -> void:
	var water_zones := [
		# [x0, x1, z0, z1]
		[-8.0, 50.0, 16.0, 68.0],     # Hồ Ốc Đảo
		[-102.0, -78.0, 32.0, 54.0],  # Ao Làng
	]

	for wz in water_zones:
		for gz in range(int(wz[2]), int(wz[3]), 2):
			for gx in range(int(wz[0]), int(wz[1]), 2):
				var px := float(gx) + rng_in.randf_range(-0.7, 0.7)
				var pz := float(gz) + rng_in.randf_range(-0.7, 0.7)

				# Bắt buộc: KHÔNG ở trong nước, KHÔNG ở mép dốc 0..2.4m, và PHẢI gần nước 2.4..7.5m
				if _is_water(px, pz):
					continue
				if b_in.is_near_water(px, pz, 2.4):
					continue
				if not b_in.is_near_water(px, pz, 7.5):
					continue

				if not _is_flat_enough(b_in, px, pz, 0.38):
					continue
				if not _is_clear_of_structures(px, pz):
					continue
				if _is_on_path(px, pz, 2.0):
					continue

				var y: float = b_in.terrain_height_at(px, pz)
				var pos := Vector3(px, y, pz)

				# Cỏ và bụi sa mạc batched
				if rng_in.randf() < 0.65:
					_add_batched(S_GRASS, pos, rng_in.randf_range(0.8, 1.3))
				if rng_in.randf() < 0.40:
					_add_batched(S_SHRUB, pos + Vector3(rng_in.randf_range(-0.4, 0.4), 0, rng_in.randf_range(-0.4, 0.4)), rng_in.randf_range(0.7, 1.2))

				# Cây cọ, agave và tảng đá solid (dùng bán kính thực tránh đâm xuyên tán/thân)
				var roll := rng_in.randf()
				if roll < 0.24:
					var palm_scene := S_PALM if rng_in.randf() < 0.6 else S_PALM_TWIN
					var sc := rng_in.randf_range(0.85, 1.25)
					if _can_place_solid_scene(palm_scene, px, pz, sc):
						_add_item(palm_scene, Transform3D(Basis().rotated(Vector3.UP, rng_in.randf() * TAU).scaled(Vector3.ONE * sc), pos), true)
				elif roll < 0.40:
					var sc := rng_in.randf_range(0.8, 1.2)
					if _can_place_solid_scene(S_AGAVE, px, pz, sc):
						_add_item(S_AGAVE, Transform3D(Basis().rotated(Vector3.UP, rng_in.randf() * TAU).scaled(Vector3.ONE * sc), pos), true)
				elif roll < 0.52:
					var sc := rng_in.randf_range(0.75, 1.3)
					if _can_place_solid_scene(S_BOULDER, px, pz, sc):
						_add_item(S_BOULDER, Transform3D(Basis().rotated(Vector3.UP, rng_in.randf() * TAU).scaled(Vector3.ONE * sc), pos), true)


# =====================================================================
# 4. Canyon & Ruins Scatter
# =====================================================================

## Rải cảnh quan Hẻm Núi Cát, Cao Nguyên Tàn Tích và Lối Lên Đền theo bước 4.0m
func _scatter_canyon_and_ruins(b_in: RefCounted, rng_in: RandomNumberGenerator) -> void:
	var regions := [
		# [x0, x1, z0, z1, "canyon"|"ruins"|"temple"]
		[-62.0, -18.0, -32.0, 2.0, "canyon"],    # Hẻm Núi Cát
		[24.0, 58.0, -26.0, 16.0, "ruins"],      # Cao Nguyên Tàn Tích
		[0.0, 28.0, -82.0, -44.0, "temple"],     # Lối lên Đền Cổ Sa Thạch
	]
	var step_curated := 4 # Bước 4.0m giúp cảnh quan rõ ràng, tránh rối mắt

	for reg in regions:
		var reg_type: String = reg[4]
		for gz in range(int(reg[2]), int(reg[3]), step_curated):
			for gx in range(int(reg[0]), int(reg[1]), step_curated):
				var px := float(gx) + rng_in.randf_range(-1.0, 1.0)
				var pz := float(gz) + rng_in.randf_range(-1.0, 1.0)

				if _is_water(px, pz) or b_in.is_near_water(px, pz, 3.0):
					continue
				if not _is_flat_enough(b_in, px, pz, 0.42):
					continue
				if not _is_clear_of_structures(px, pz):
					continue
				if _is_on_path(px, pz, 2.2):
					continue

				var y: float = b_in.terrain_height_at(px, pz)
				var pos := Vector3(px, y, pz)
				var roll := rng_in.randf()

				match reg_type:
					"ruins":
						if roll < 0.18 and _can_place_solid(px, pz, 3.5):
							var pillar_scene := S_RUIN_PILLAR if rng_in.randf() < 0.65 else S_PILLAR
							var rot := rng_in.randf() * TAU
							var sc := rng_in.randf_range(0.9, 1.25)
							_add_item(pillar_scene, Transform3D(Basis().rotated(Vector3.UP, rot).scaled(Vector3.ONE * sc), pos), true)
						elif roll < 0.34 and _can_place_solid(px, pz, 2.8):
							var rot := rng_in.randf() * TAU
							var sc := rng_in.randf_range(0.8, 1.3)
							_add_item(S_BOULDER, Transform3D(Basis().rotated(Vector3.UP, rot).scaled(Vector3.ONE * sc), pos), true)
						elif roll < 0.48:
							_add_batched(S_SHRUB, pos, rng_in.randf_range(0.6, 1.0))
					"temple":
						if roll < 0.16 and _can_place_solid(px, pz, 3.6):
							var pillar_scene := S_RUIN_PILLAR if rng_in.randf() < 0.5 else S_PILLAR
							var rot := rng_in.randf() * TAU
							var sc := rng_in.randf_range(0.9, 1.2)
							_add_item(pillar_scene, Transform3D(Basis().rotated(Vector3.UP, rot).scaled(Vector3.ONE * sc), pos), true)
						elif roll < 0.30 and _can_place_solid(px, pz, 2.8):
							var rot := rng_in.randf() * TAU
							var sc := rng_in.randf_range(0.8, 1.3)
							_add_item(S_BOULDER, Transform3D(Basis().rotated(Vector3.UP, rot).scaled(Vector3.ONE * sc), pos), true)
						elif roll < 0.42:
							_add_batched(S_SHRUB, pos, rng_in.randf_range(0.6, 1.0))
					"canyon":
						if roll < 0.22 and _can_place_solid(px, pz, 3.0):
							var rot := rng_in.randf() * TAU
							var sc := rng_in.randf_range(0.85, 1.35)
							_add_item(S_BOULDER, Transform3D(Basis().rotated(Vector3.UP, rot).scaled(Vector3.ONE * sc), pos), true)
						elif roll < 0.32 and _can_place_solid(px, pz, 3.2):
							var rot := rng_in.randf() * TAU
							var sc := rng_in.randf_range(0.8, 1.1)
							_add_item(S_DEAD_TREE, Transform3D(Basis().rotated(Vector3.UP, rot).scaled(Vector3.ONE * sc), pos), true)
						elif roll < 0.46:
							_add_batched(S_SHRUB, pos, rng_in.randf_range(0.7, 1.1))


# =====================================================================
# 5. Open Dunes Scatter
# =====================================================================

## Rải cảnh quan cồn cát mở: Bước lưới 5.0m, đá chủ yếu là tảng đá (95% boulder), chỉ 5% cột đá ở hẻm núi Bắc
func _scatter_open_dunes(b_in: RefCounted, rng_in: RandomNumberGenerator) -> void:
	var w: int = b_in._fw
	var d: int = b_in._fd
	var step_dunes := 10 # 10 * 0.5m = 5.0m step cho sa mạc thoáng đãng

	for j in range(6, d - 6, step_dunes):
		for i in range(6, w - 6, step_dunes):
			var k := j * w + i
			var kind: int = b_in._fk[k]
			# Chỉ rải trên cồn cát mở (K_GROUND), bỏ qua vực (K_VOID), nước (K_WATER), thang (K_STAIR), sườn viền (K_TREE)
			if kind != b_in.K_GROUND:
				continue

			var px: float = b_in._fx(i) + rng_in.randf_range(-1.2, 1.2)
			var pz: float = b_in._fz(j) + rng_in.randf_range(-1.2, 1.2)

			# Bỏ qua các khu vực đã có rải đồ riêng
			var p2 := Vector2(px, pz)
			if p2.distance_to(Vector2(22.0, 42.0)) <= 32.0:
				continue
			if p2.distance_to(Vector2(42.0, -4.0)) <= 24.0:
				continue
			if p2.distance_to(Vector2(-40.0, -16.0)) <= 22.0:
				continue
			if p2.distance_to(Vector2(14.0, -64.0)) <= 22.0:
				continue

			if _is_water(px, pz) or b_in.is_near_water(px, pz, 3.2):
				continue
			if _is_on_path(px, pz, 3.5):
				continue
			if not _is_flat_enough(b_in, px, pz, 0.40):
				continue
			if not _is_clear_of_structures(px, pz):
				continue

			var y: float = b_in.terrain_height_at(px, pz)
			var pos := Vector3(px, y, pz)
			var roll := rng_in.randf()

			# Nhánh đá (roll < 0.08): 95% tảng đá, chỉ 5% cột đá nếu ở hẻm núi Bắc (px < -20 và pz < -20)
			if roll < 0.08:
				if _can_place_solid(px, pz, 3.2):
					var rock_scene := S_BOULDER
					if px < -20.0 and pz < -20.0 and rng_in.randf() < 0.05:
						rock_scene = S_PILLAR
					var rot := rng_in.randf() * TAU
					var sc := rng_in.randf_range(0.85, 1.35)
					_add_item(rock_scene, Transform3D(Basis().rotated(Vector3.UP, rot).scaled(Vector3.ONE * sc), pos), true)
			elif roll < 0.14 and _can_place_solid(px, pz, 3.5):
				var rot := rng_in.randf() * TAU
				var sc := rng_in.randf_range(0.85, 1.25)
				_add_item(S_CACTUS_SAGUARO, Transform3D(Basis().rotated(Vector3.UP, rot).scaled(Vector3.ONE * sc), pos), true)
			elif roll < 0.20 and _can_place_solid(px, pz, 2.8):
				var cactus_scene := S_CACTUS_CLUSTER if rng_in.randf() < 0.55 else S_CACTUS_PRICKLY
				var rot := rng_in.randf() * TAU
				var sc := rng_in.randf_range(0.8, 1.2)
				_add_item(cactus_scene, Transform3D(Basis().rotated(Vector3.UP, rot).scaled(Vector3.ONE * sc), pos), true)
			elif roll < 0.25 and _can_place_solid(px, pz, 3.2):
				var rot := rng_in.randf() * TAU
				var sc := rng_in.randf_range(0.8, 1.15)
				_add_item(S_DEAD_TREE, Transform3D(Basis().rotated(Vector3.UP, rot).scaled(Vector3.ONE * sc), pos), true)
			elif roll < 0.38:
				_add_batched(S_SHRUB, pos, rng_in.randf_range(0.65, 1.1))


# =====================================================================
# 6. Border Ridge Scatter
# =====================================================================

## Rải cảnh quan viền sườn núi (K_TREE): Kiểm tra độ phẳng <= 0.65m để không lơ lửng trên vách đá đứng
func _scatter_border_ring(b_in: RefCounted, rng_in: RandomNumberGenerator) -> void:
	var w: int = b_in._fw
	var d: int = b_in._fd
	var step_border := 10 # 10 * 0.5m = 5.0m step

	for j in range(4, d - 4, step_border):
		for i in range(4, w - 4, step_border):
			var k := j * w + i
			var kind: int = b_in._fk[k]
			if kind != b_in.K_TREE:
				continue

			var px: float = b_in._fx(i) + rng_in.randf_range(-1.2, 1.2)
			var pz: float = b_in._fz(j) + rng_in.randf_range(-1.2, 1.2)

			if _is_water(px, pz) or b_in.is_near_water(px, pz, 2.5):
				continue
			if not _is_flat_enough(b_in, px, pz, 0.65):
				continue
			if not _is_clear_of_structures(px, pz):
				continue
			if _is_on_path(px, pz, 2.5):
				continue

			var y: float = b_in.terrain_height_at(px, pz)
			var pos := Vector3(px, y, pz)
			var roll := rng_in.randf()

			if roll < 0.18 and _can_place_solid(px, pz, 3.8):
				var rot := rng_in.randf() * TAU
				var sc := rng_in.randf_range(1.0, 1.6)
				_add_item(S_BOULDER, Transform3D(Basis().rotated(Vector3.UP, rot).scaled(Vector3.ONE * sc), pos), true)
			elif roll < 0.28 and _can_place_solid(px, pz, 3.8):
				var prop_scene := S_DEAD_TREE if rng_in.randf() < 0.65 else S_PILLAR
				var rot := rng_in.randf() * TAU
				var sc := rng_in.randf_range(0.9, 1.35)
				_add_item(prop_scene, Transform3D(Basis().rotated(Vector3.UP, rot).scaled(Vector3.ONE * sc), pos), true)


# =====================================================================
# Helpers rải đồ
# =====================================================================

func _can_place_solid_r(x: float, z: float, radius: float) -> bool:
	var p := Vector2(x, z)
	for prev in _solid_obstacles:
		if (prev[0] as Vector2).distance_to(p) < float(prev[1]) + radius + 0.45:
			return false
	return true


func _can_place_solid_scene(path: String, x: float, z: float, scale_f: float = 1.0) -> bool:
	return _can_place_solid_r(x, z, _scene_radius(path, scale_f))


func _can_place_solid(x: float, z: float, min_dist: float) -> bool:
	return _can_place_solid_r(x, z, min_dist * 0.55)


func _add_item(path: String, xf: Transform3D, is_solid: bool) -> void:
	items.append([path, xf, is_solid])
	if is_solid:
		var p := Vector2(xf.origin.x, xf.origin.z)
		var sc := maxf(xf.basis.x.length(), xf.basis.z.length())
		_solid_positions.append(p)
		_solid_obstacles.append([p, _scene_radius(path, sc)])


func _add_batched(path: String, pos: Vector3, scale: float) -> void:
	var rot := rng.randf() * TAU
	var xf := Transform3D(Basis().rotated(Vector3.UP, rot).scaled(Vector3.ONE * scale), pos)
	items.append([path, xf, false])
