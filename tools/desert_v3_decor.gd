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
const S_OASIS_PALM_CLUSTER := "res://entities/objects/desert/oasis_date_palm_cluster.tscn"
const S_OASIS_SHORE_ROCKS := "res://entities/objects/desert/oasis_shore_rocks.tscn"
const S_BROKEN_FENCE := "res://entities/objects/desert/desert_broken_fence.tscn"
const S_MARKET_STALL := "res://entities/objects/desert/desert_market_stall_stocked.tscn"
const S_MARKET_CANOPY := "res://entities/objects/desert/desert_market_canopy.tscn"
const S_CART_SUPPLIES := "res://entities/objects/desert/desert_cart_supplies.tscn"
const S_CART_BARREL := "res://entities/objects/desert/desert_cart_barrel.tscn"
const S_POTTERY := "res://entities/objects/desert/desert_pottery_group.tscn"
const S_BARREL_STACK := "res://entities/objects/desert/desert_barrel_stack.tscn"
const S_CAMPFIRE := "res://entities/objects/desert/desert_extinguished_campfire.tscn"

# Scenes không va chạm (MultiMesh batch)
const S_GRASS := "res://entities/objects/desert/desert_grass.tscn"
const S_SHRUB := "res://entities/objects/desert/desert_shrub.tscn"
const S_OASIS_REED := "res://entities/objects/desert/oasis_reed_clump.tscn"
const S_OASIS_LILY := "res://entities/objects/desert/oasis_water_lily_patch.tscn"
const S_LOTUS := "res://entities/objects/desert/desert_lotus.tscn"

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
	_scatter_border_blockers(b, rng)
	_scatter_border_ring(b, rng)

	return items


func _scene_radius(path: String, scale_f: float = 1.0) -> float:
	if path.contains("broken_wooden_pier"):
		return 4.3 * scale_f
	if path.contains("ruined_house"):
		return 4.8 * scale_f
	if path.contains("desert_broken_fence"):
		return 1.7 * scale_f
	if path.contains("desert_market_stall") or path.contains("desert_market_canopy"):
		return 2.0 * scale_f
	if path.contains("desert_cart_"):
		return 1.7 * scale_f
	if path.contains("desert_barrel_stack"):
		return 1.5 * scale_f
	if path.contains("desert_pottery_group"):
		return 0.9 * scale_f
	if path.contains("desert_extinguished_campfire"):
		return 1.3 * scale_f
	if path.contains("torn_tent_"):
		return 2.8 * scale_f
	if path.contains("aqueduct_rotatable_trough"):
		return 2.4 * scale_f
	if path.contains("aqueduct_sluice_gate") or path.contains("aqueduct_pillar_straight"):
		return 2.2 * scale_f
	if path.contains("wind_flame_brazier"):
		return 1.2 * scale_f
	if path.contains("oasis_date_palm_cluster"):
		return 2.2 * scale_f
	if path.contains("oasis_shore_rocks"):
		return 1.5 * scale_f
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

	# 1. BUILDINGS (cách 7.0m, riêng Đại Kim Tự Tháp 3x cách vùng hình vuông 46m quanh tâm + hành lang tiền sảnh)
	for bld in L.BUILDINGS:
		var b_pos: Vector3 = bld.get("pos", Vector3.ZERO)
		var b_scene: String = bld.get("scene", "")
		if b_scene.contains("pyramid_stepped_shell"):
			if absf(x - b_pos.x) < 46.0 and absf(z - b_pos.z) < 45.0:
				return false
			if x >= 90.0 and x <= b_pos.x and absf(z - b_pos.z) < 13.0:
				return false
		elif p.distance_to(Vector2(b_pos.x, b_pos.z)) < 7.0:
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

	# 7. Khoảng an toàn Vùng Trũng Tây Bắc Stage 3 (Máng nước, Đài lửa Quạt, Đấu trường trung tâm)
	if x >= -86.0 and x <= -44.0 and z >= -67.5 and z <= -49.0:
		return false
	if p.distance_to(Vector2(-73.0, -22.0)) <= 11.5:
		return false
	if p.distance_to(Vector2(-52.0, -34.0)) <= 10.5:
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

## Đặt các mốc cảnh quan cố định (Cầu cảng Ốc Đảo, Đảo Trung Tâm, Cửa sông, Nhà cổ đổ nát, Hàng cột tàn tích)
func _place_fixed_landmarks(b_in: RefCounted) -> void:
	# Cầu cảng gỗ gãy ở bờ Tây Nam hồ Ốc Đảo mới (tránh đè tuyến Parkour & lộ rõ trên mặt hồ):
	var xf_pier := Transform3D(Basis().rotated(Vector3.UP, deg_to_rad(35.0)), Vector3(8.5, 2.75, 56.5))
	_add_item(S_BROKEN_PIER, xf_pier, true)

	# 1. Trang trí Đảo Trung Tâm OasisCenterIsland (25.5, 48.0) - đặt vành ngoài cách tâm đảo >= 4.7m
	var island_palms := [
		[Vector3(29.3, 3.0, 45.2), 0.4, 0.90],
		[Vector3(22.1, 3.0, 50.8), 2.3, 0.85],
	]
	for ip in island_palms:
		var p_pos: Vector3 = ip[0]
		if _can_place_solid_scene(S_OASIS_PALM_CLUSTER, p_pos.x, p_pos.z, float(ip[2])):
			var py: float = b_in.terrain_height_at(p_pos.x, p_pos.z)
			_add_item(S_OASIS_PALM_CLUSTER, Transform3D(Basis().rotated(Vector3.UP, float(ip[1])).scaled(Vector3.ONE * float(ip[2])), Vector3(p_pos.x, py, p_pos.z)), true)

	var island_rocks := [
		[Vector3(30.6, 2.75, 49.2), 1.1, 0.90],
		[Vector3(25.0, 2.75, 53.4), -0.5, 0.85],
	]
	for ir in island_rocks:
		var r_pos: Vector3 = ir[0]
		if _can_place_solid_scene(S_OASIS_SHORE_ROCKS, r_pos.x, r_pos.z, float(ir[2])):
			_add_item(S_OASIS_SHORE_ROCKS, Transform3D(Basis().rotated(Vector3.UP, float(ir[1])).scaled(Vector3.ONE * float(ir[2])), r_pos), true)

	var island_reeds := [
		[Vector3(30.7, 2.85, 43.4), 0.85],
		[Vector3(31.5, 2.85, 47.0), 0.95],
		[Vector3(28.2, 2.85, 53.2), 0.90],
		[Vector3(21.3, 2.85, 52.8), 0.85],
		[Vector3(20.3, 2.85, 48.2), 0.90],
		[Vector3(26.2, 2.85, 42.2), 0.85],
	]
	for rd in island_reeds:
		var rd_pos: Vector3 = rd[0]
		_add_batched(S_OASIS_REED, rd_pos, float(rd[1]))

	var island_flora := [
		[S_GRASS, Vector3(28.0, 3.0, 44.0), 1.0],
		[S_SHRUB, Vector3(29.8, 3.0, 47.6), 0.85],
		[S_GRASS, Vector3(23.2, 3.0, 52.2), 1.1],
		[S_SHRUB, Vector3(20.8, 3.0, 49.5), 0.8],
		[S_GRASS, Vector3(27.5, 3.0, 51.8), 0.95],
		[S_GRASS, Vector3(23.9, 3.0, 43.2), 1.0],
	]
	for fl in island_flora:
		var f_pos: Vector3 = fl[1]
		var fy: float = b_in.terrain_height_at(f_pos.x, f_pos.z)
		_add_batched(fl[0], Vector3(f_pos.x, fy, f_pos.z), float(fl[2]))

	# 2. Thảm hoa súng nổi trên mặt hồ HoOcDao (tránh tuyến Parkour Tây Bắc)
	var lake_lilies := [
		[8.2, 43.5, 0.95], [9.5, 51.0, 1.05], [13.8, 56.5, 1.00], [19.5, 59.8, 0.90],
		[26.8, 60.5, 1.10], [34.5, 59.0, 0.95], [40.8, 55.2, 1.05], [44.2, 47.5, 0.95],
		[42.5, 39.2, 1.00], [36.0, 34.0, 0.90], [27.2, 33.5, 1.05], [19.0, 34.2, 0.90],
		[19.8, 51.5, 0.95], [35.5, 49.0, 1.00],
	]
	for ll in lake_lilies:
		_add_batched(S_OASIS_LILY, Vector3(float(ll[0]), 2.71, float(ll[1])), float(ll[2]))

	# 3. Cụm đá sa thạch ngập nước ở 2 cửa sông hợp lưu & các mũi bờ hồ HoOcDao
	var shore_rocks := [
		[Vector3(6.2, 2.68, 48.5), 0.6, 0.95],
		[Vector3(16.5, 2.68, 31.2), -0.4, 0.90],
		[Vector3(36.5, 2.68, 31.5), 1.2, 1.05],
		[Vector3(47.2, 2.68, 42.5), 2.1, 1.00],
		[Vector3(43.0, 2.68, 60.2), -1.1, 1.10],
		[Vector3(20.5, 2.68, 63.0), 0.3, 0.95],
	]
	for sr in shore_rocks:
		var s_pos: Vector3 = sr[0]
		var s_scale: float = float(sr[2])
		if _can_place_solid_scene(S_OASIS_SHORE_ROCKS, s_pos.x, s_pos.z, s_scale):
			_add_item(S_OASIS_SHORE_ROCKS, Transform3D(Basis().rotated(Vector3.UP, float(sr[1])).scaled(Vector3.ONE * s_scale), s_pos), true)

	# Nhà cổ đổ nát ở Cao Nguyên Tàn Tích (dãn cách rõ ràng với Dials, Cột tàn tích & Đường mòn)
	var houses := [
		[S_RUINED_HOUSE_A, Vector2(30.5, -14.5), 0.25],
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

	# 4. Cây xanh, xương rồng và bụi cỏ quanh Khu Nghỉ Chân Bắc Hồ (x in [-1, 20], z in [-24, 4], h = 2 / y = 5.0m)
	# Lưu ý: _can_place_solid_scene chỉ kiểm tra _solid_obstacles (Buildings/Gameplay + Solid đã đặt), không bị WALK_CLEAR_CIRCLES chặn.
	var settlement_solids := [
		[S_OASIS_PALM_CLUSTER, 12.5, 2.0, 0.8, 0.85],   # Bờ Nam nhìn ra suối & cầu
		[S_PALM_TWIN, 19.5, -9.2, -0.6, 0.90],          # Góc Đông Nam nhà 1F (dịch khỏi mái hiên, cách tâm nhà 6.82m)
		[S_PALM, -0.9, -18.6, 1.2, 0.95],               # Rìa Tây Bắc sạp hàng (cách tâm sạp 7.32m)
		[S_PALM, 19.9, -19.0, -1.1, 0.90],              # Rìa Đông Bắc giữa nhà 1F (6.51m) & lều nhỏ (5.06m)
		[S_CACTUS_CLUSTER, 16.8, 2.5, 0.4, 0.95],       # Góc Đông Nam bờ cao
		[S_AGAVE, 12.2, -9.8, 0.5, 0.85],               # Cụm agave sân Nam nhà 1F
		[S_AGAVE, 3.5, -17.2, 1.9, 0.85],               # Cụm agave sau sạp hàng Bazaar
		[S_AGAVE, 8.0, -23.0, -0.7, 0.85],              # Cụm agave rìa Bắc bên Tây lối lên North Stair
		[S_AGAVE, 8.5, 2.2, 0.9, 0.90],                 # Cụm agave bờ Nam nhìn xuống thác SongBac_T2
	]
	for ss in settlement_solids:
		var s_path: String = ss[0]
		var sx: float = float(ss[1])
		var sz: float = float(ss[2])
		var s_rot: float = float(ss[3])
		var s_scale: float = float(ss[4])
		if _is_water(sx, sz) or (b_in != null and b_in.has_method("is_near_water") and b_in.is_near_water(sx, sz, 1.8)):
			continue
		var sy: float = b_in.terrain_height_at(sx, sz)
		if sy <= L.VOID_Y + 0.5:
			continue
		if _can_place_solid_scene(s_path, sx, sz, s_scale):
			_add_item(s_path, Transform3D(Basis().rotated(Vector3.UP, s_rot).scaled(Vector3.ONE * s_scale), Vector3(sx, sy, sz)), true)

	_place_aolang_and_village_scenery(b_in)


func _place_aolang_and_village_scenery(b_in: RefCounted) -> void:
	# Cảnh quan trang trí mặt hồ & bờ Ao Làng (lá sen / hoa súng hoàn toàn không tương tác, lau sậy, đá bờ, cọ)
	var aolang_lotuses := [
		[-94.5, 38.2, 1.10],
		[-92.2, 36.4, 0.95],
		[-97.0, 36.8, 1.00],
		[-96.2, 40.5, 0.90],
		[-93.0, 41.2, 1.05],
		[-90.4, 37.0, 0.85],
		[-98.8, 38.6, 0.95],
		[-94.0, 34.2, 0.80],
	]
	for al in aolang_lotuses:
		_add_batched(S_LOTUS, Vector3(float(al[0]), 2.72, float(al[1])), float(al[2]))

	var aolang_lilies := [
		[-99.5, 35.8, 1.00], [-95.8, 33.4, 0.95], [-91.5, 34.0, 1.05], [-88.8, 36.2, 0.90],
		[-90.8, 42.4, 1.00], [-94.8, 43.2, 1.10], [-98.6, 41.5, 0.95], [-100.8, 39.4, 0.90],
		[-96.8, 38.5, 0.85], [-93.5, 39.5, 0.95],
	]
	for ali in aolang_lilies:
		_add_batched(S_OASIS_LILY, Vector3(float(ali[0]), 2.71, float(ali[1])), float(ali[2]))

	var aolang_shore_rocks := [
		[Vector3(-87.6, 2.68, 34.5), 0.7, 0.95],
		[Vector3(-93.8, 2.68, 31.4), -0.4, 1.05],
		[Vector3(-102.6, 2.68, 35.8), 1.4, 1.00],
		[Vector3(-102.2, 2.68, 42.2), 2.3, 0.90],
		[Vector3(-93.2, 2.68, 45.1), -1.1, 1.00],
		[Vector3(-87.5, 2.68, 43.2), 0.3, 0.88],
	]
	for asr in aolang_shore_rocks:
		var r_pos: Vector3 = asr[0]
		var r_sc := float(asr[2])
		if _can_place_solid_scene(S_OASIS_SHORE_ROCKS, r_pos.x, r_pos.z, r_sc):
			_add_item(S_OASIS_SHORE_ROCKS, Transform3D(Basis().rotated(Vector3.UP, float(asr[1])).scaled(Vector3.ONE * r_sc), r_pos), true)

	var aolang_reeds := [
		[Vector3(-88.2, 2.85, 34.0), 0.95], [Vector3(-91.2, 2.85, 32.0), 1.05],
		[Vector3(-94.8, 2.85, 31.2), 0.90], [Vector3(-98.8, 2.85, 32.8), 1.00],
		[Vector3(-102.4, 2.85, 34.8), 0.95], [Vector3(-103.2, 2.85, 38.8), 1.10],
		[Vector3(-102.5, 2.85, 41.2), 0.90], [Vector3(-98.2, 2.85, 43.8), 1.00],
		[Vector3(-95.0, 2.85, 45.2), 1.05], [Vector3(-91.5, 2.85, 44.6), 0.95],
		[Vector3(-88.2, 2.85, 42.6), 0.90], [Vector3(-86.8, 2.85, 37.6), 0.85],
	]
	for ard in aolang_reeds:
		_add_batched(S_OASIS_REED, ard[0], float(ard[1]))

	var village_props := [
		[S_OASIS_PALM_CLUSTER, -104.5, 34.2, 0.8, 0.90],
		[S_PALM_TWIN, -90.5, 30.8, -0.5, 0.92],
		[S_PALM, -86.2, 31.8, 1.4, 0.95],
		[S_OASIS_PALM_CLUSTER, -104.8, 43.8, -1.2, 0.90],
		[S_PALM, -96.5, 46.2, 0.3, 0.90],
		[S_PALM, -82.8, 43.8, -0.8, 0.90],
		[S_MARKET_STALL, -83.2, 27.2, deg_to_rad(18.0), 0.95],
		[S_MARKET_CANOPY, -89.2, 26.8, deg_to_rad(-12.0), 0.95],
		[S_BARREL_STACK, -81.8, 24.4, 0.4, 0.95],
		[S_POTTERY, -86.0, 28.6, 0.8, 1.00],
		[S_POTTERY, -75.2, 25.0, -0.5, 1.00],
		[S_MARKET_CANOPY, -109.5, 28.5, deg_to_rad(95.0), 0.95],
		[S_CART_SUPPLIES, -101.8, 18.2, deg_to_rad(30.0), 0.95],
		[S_CART_BARREL, -78.2, 18.0, deg_to_rad(-18.0), 0.95],
		[S_BARREL_STACK, -109.5, 39.2, -0.8, 0.95],
		[S_CAMPFIRE, -105.5, 37.5, 0.3, 1.00],
		[S_CAMPFIRE, -89.2, 53.2, -0.5, 1.00],
		[S_POTTERY, -77.2, 42.5, 1.1, 1.00],
		[S_POTTERY, -91.2, 52.8, 2.0, 1.00],
		[S_BARREL_STACK, -78.2, 51.2, 1.2, 0.95],
	]
	for vp in village_props:
		var vp_path: String = vp[0]
		var vx: float = float(vp[1])
		var vz: float = float(vp[2])
		var v_rot: float = float(vp[3])
		var v_sc: float = float(vp[4])
		var v2 := Vector2(vx, vz)
		if v2.distance_to(Vector2(-92.0, 48.0)) < 5.5:
			continue
		if v2.distance_to(Vector2(-70.0, 39.8)) < 3.5:
			continue
		if v2.distance_to(Vector2(-86.5, 43.2)) < 3.0:
			continue
		if v2.distance_to(Vector2(-78.5, 29.0)) < 2.8 or v2.distance_to(Vector2(-74.0, 29.5)) < 2.8:
			continue
		if _is_water(vx, vz) or b_in.is_near_water(vx, vz, 1.4):
			continue
		if _is_on_path(vx, vz, 1.6):
			continue
		var vy: float = b_in.terrain_height_at(vx, vz)
		if vy <= L.VOID_Y + 0.5 or not _is_flat_enough(b_in, vx, vz, 0.50):
			continue
		if _can_place_solid_scene(vp_path, vx, vz, v_sc):
			_add_item(vp_path, Transform3D(Basis().rotated(Vector3.UP, v_rot).scaled(Vector3.ONE * v_sc), Vector3(vx, vy, vz)), true)

	var village_plaza_flora := [
		[S_SHRUB, -85.2, 30.8, 0.85], [S_GRASS, -85.9, 31.3, 1.05],
		[S_SHRUB, -91.2, 28.0, 0.80], [S_GRASS, -90.4, 28.5, 1.00],
		[S_SHRUB, -82.5, 42.8, 0.85], [S_GRASS, -83.1, 43.4, 1.05],
		[S_SHRUB, -89.8, 51.8, 0.80], [S_GRASS, -90.5, 52.3, 1.00],
		[S_SHRUB, -104.2, 36.2, 0.85], [S_GRASS, -103.6, 35.6, 1.00],
		[S_SHRUB, -76.8, 40.8, 0.80], [S_GRASS, -76.2, 41.3, 0.95],
	]
	for vpf in village_plaza_flora:
		var vfx: float = float(vpf[1])
		var vfz: float = float(vpf[2])
		if _is_water(vfx, vfz):
			continue
		var vfy: float = b_in.terrain_height_at(vfx, vfz)
		if vfy > L.VOID_Y + 0.5:
			_add_batched(String(vpf[0]), Vector3(vfx, vfy, vfz), float(vpf[3]))

	var settlement_flora := [
		# Cụm sân Nam nhà 1F (quanh ~(12.8, -11.0))
		[S_SHRUB, 12.6, -10.5, 0.85],
		[S_GRASS, 13.5, -9.8, 1.05],
		[S_GRASS, 11.5, -10.3, 0.95],
		# Cụm sau sạp hàng Bazaar (quanh ~(4.2, -15.2))
		[S_SHRUB, 4.2, -15.8, 0.85],
		[S_GRASS, 3.4, -16.1, 1.00],
		[S_GRASS, 4.6, -16.6, 0.95],
		# Cụm rìa Bắc & rìa Đông lều (tránh trục đường (9.5,-19.5)->(14,-25.5))
		[S_SHRUB, 8.4, -23.5, 0.80],
		[S_GRASS, 7.3, -23.3, 1.05],
		[S_SHRUB, 18.6, -22.4, 0.80],
		[S_GRASS, 19.1, -21.2, 0.95],
		# Vành đai bờ Nam & chân các cây cọ (quanh ~(8.5, 2.2) .. (16.8, 2.5))
		[S_SHRUB, 7.8, 1.7, 0.85],
		[S_GRASS, 9.3, 2.5, 1.10],
		[S_GRASS, 11.6, 2.5, 1.05],
		[S_SHRUB, 13.6, 1.6, 0.85],
		[S_GRASS, 15.8, 2.7, 1.00],
		[S_SHRUB, 17.5, 1.8, 0.80],
		[S_GRASS, 18.8, -8.5, 1.00],
		[S_SHRUB, 19.8, -10.3, 0.78],
		[S_GRASS, 19.3, -18.2, 0.95],
		[S_SHRUB, -0.9, -17.4, 0.82],
		[S_GRASS, -0.2, -17.9, 1.00],
	]
	for sf in settlement_flora:
		var f_path: String = sf[0]
		var fx: float = float(sf[1])
		var fz: float = float(sf[2])
		if _is_water(fx, fz):
			continue
		var fy: float = b_in.terrain_height_at(fx, fz)
		if fy <= L.VOID_Y + 0.5:
			continue
		_add_batched(f_path, Vector3(fx, fy, fz), float(sf[3]))

	# 5. Vành đai Đá lớn, Trụ đá tự nhiên, Cây khô & Xương rồng dọc chân vách núi Vùng Trũng Tây Bắc (h = 0, y = 1.0m)
	var basin_perimeter_solids := [
		[S_BOULDER, -95.5, -28.0, 0.4, 1.35],
		[S_BOULDER, -95.0, -42.5, 1.9, 1.40],
		[S_BOULDER, -94.5, -62.5, -0.7, 1.30],
		[S_BOULDER, -83.5, -12.0, 1.2, 1.35],
		[S_BOULDER, -65.0, -11.8, -1.4, 1.25],
		[S_BOULDER, -40.5, -27.5, 0.8, 1.20],
		[S_PILLAR, -95.2, -16.5, 0.3, 1.25],
		[S_PILLAR, -94.8, -50.2, 1.5, 1.30],
		[S_DEAD_TREE, -93.5, -25.0, 0.6, 1.15],
		[S_DEAD_TREE, -91.0, -49.0, -1.1, 1.20],
		[S_DEAD_TREE, -73.0, -12.2, 2.1, 1.10],
		[S_DEAD_TREE, -42.0, -32.0, -0.4, 1.15],
		[S_CACTUS_SAGUARO, -86.5, -13.5, 0.5, 1.10],
		[S_CACTUS_SAGUARO, -93.8, -65.0, -0.8, 1.15],
		[S_CACTUS_CLUSTER, -78.5, -34.0, 1.1, 1.05],
		[S_CACTUS_CLUSTER, -56.0, -45.5, -0.6, 1.05],
		[S_AGAVE, -82.0, -39.0, 0.9, 1.00],
		[S_AGAVE, -62.0, -33.5, -1.2, 1.00],
	]
	for bps in basin_perimeter_solids:
		var bp_path: String = bps[0]
		var bpx: float = float(bps[1])
		var bpz: float = float(bps[2])
		var bp_rot: float = float(bps[3])
		var bp_scale: float = float(bps[4])
		var bpy: float = b_in.terrain_height_at(bpx, bpz)
		if bpy <= L.VOID_Y + 0.5:
			continue
		if _can_place_solid_scene(bp_path, bpx, bpz, bp_scale):
			_add_item(bp_path, Transform3D(Basis().rotated(Vector3.UP, bp_rot).scaled(Vector3.ONE * bp_scale), Vector3(bpx, bpy, bpz)), true)

	var basin_flora := [
		[S_SHRUB, -92.5, -26.5, 1.05], [S_GRASS, -91.2, -27.2, 1.15],
		[S_SHRUB, -88.0, -33.0, 0.95], [S_GRASS, -87.2, -32.0, 1.10],
		[S_SHRUB, -89.5, -46.5, 1.00], [S_GRASS, -88.4, -47.2, 1.10],
		[S_SHRUB, -84.0, -13.5, 0.95], [S_GRASS, -82.5, -13.0, 1.15],
		[S_SHRUB, -71.5, -12.8, 1.00], [S_GRASS, -70.2, -12.5, 1.10],
		[S_SHRUB, -52.0, -13.5, 0.95], [S_GRASS, -53.2, -13.2, 1.10],
		[S_SHRUB, -63.0, -36.5, 0.90], [S_GRASS, -61.8, -37.2, 1.05],
		[S_SHRUB, -75.5, -40.5, 0.95], [S_GRASS, -74.5, -41.2, 1.10],
		[S_SHRUB, -41.5, -29.5, 0.95], [S_GRASS, -40.8, -30.5, 1.10],
	]
	for bf in basin_flora:
		var bfx: float = float(bf[1])
		var bfz: float = float(bf[2])
		var bfy: float = b_in.terrain_height_at(bfx, bfz)
		if bfy <= L.VOID_Y + 0.5:
			continue
		_add_batched(String(bf[0]), Vector3(bfx, bfy, bfz), float(bf[3]))


# =====================================================================
# 3. Oasis Flora Scatter
# =====================================================================

## Rải thực vật Ốc Đảo 2 tầng: Sát mép nước (0.4..2.4m: lau sậy, cỏ, đá bờ) và vành đai màu mỡ (2.4..8.5m: cọ chà là, cọ, agave)
func _scatter_oasis_flora(b_in: RefCounted, rng_in: RandomNumberGenerator) -> void:
	var water_zones := [
		# [x0, x1, z0, z1]
		[-8.0, 60.0, 16.0, 76.0],     # Hồ Ốc Đảo mở rộng 1.5x
		[-114.0, -80.0, 26.0, 52.0],  # Ao Làng (bờ Tây & Bắc mở rộng)
	]

	for wz in water_zones:
		for gz in range(int(wz[2]), int(wz[3]), 2):
			for gx in range(int(wz[0]), int(wz[1]), 2):
				var px := float(gx) + rng_in.randf_range(-0.7, 0.7)
				var pz := float(gz) + rng_in.randf_range(-0.7, 0.7)

				if _is_water(px, pz):
					continue
				if not _is_clear_of_structures(px, pz):
					continue

				# Tầng 1: Sát mép nước (0.4m .. 2.4m) — lau sậy, cỏ & cụm đá bờ nước
				if b_in.is_near_water(px, pz, 2.4):
					if b_in.is_near_water(px, pz, 0.4):
						continue
					if _is_on_path(px, pz, 1.8):
						continue
					var y1: float = b_in.terrain_height_at(px, pz)
					if y1 <= L.VOID_Y + 0.5:
						continue
					var pos1 := Vector3(px, y1, pz)
					if rng_in.randf() < 0.55:
						_add_batched(S_OASIS_REED, pos1, rng_in.randf_range(0.85, 1.25))
					if rng_in.randf() < 0.45:
						_add_batched(S_GRASS, pos1 + Vector3(rng_in.randf_range(-0.35, 0.35), 0, rng_in.randf_range(-0.35, 0.35)), rng_in.randf_range(0.8, 1.25))
					if rng_in.randf() < 0.14 and _is_flat_enough(b_in, px, pz, 0.55):
						var sr_sc := rng_in.randf_range(0.75, 1.1)
						if _can_place_solid_scene(S_OASIS_SHORE_ROCKS, px, pz, sr_sc):
							_add_item(S_OASIS_SHORE_ROCKS, Transform3D(Basis().rotated(Vector3.UP, rng_in.randf() * TAU).scaled(Vector3.ONE * sr_sc), pos1), true)
					continue

				# Tầng 2: Vành đai màu mỡ (2.4m .. 8.5m)
				if not b_in.is_near_water(px, pz, 8.5):
					continue
				if not _is_flat_enough(b_in, px, pz, 0.38):
					continue
				if _is_on_path(px, pz, 2.0):
					continue

				var y: float = b_in.terrain_height_at(px, pz)
				var pos := Vector3(px, y, pz)

				# Cỏ, lau sậy & bụi sa mạc batched
				if rng_in.randf() < 0.65:
					_add_batched(S_GRASS, pos, rng_in.randf_range(0.8, 1.3))
				if rng_in.randf() < 0.22:
					_add_batched(S_OASIS_REED, pos + Vector3(rng_in.randf_range(-0.4, 0.4), 0, rng_in.randf_range(-0.4, 0.4)), rng_in.randf_range(0.8, 1.15))
				if rng_in.randf() < 0.40:
					_add_batched(S_SHRUB, pos + Vector3(rng_in.randf_range(-0.4, 0.4), 0, rng_in.randf_range(-0.4, 0.4)), rng_in.randf_range(0.7, 1.2))

				# Cụm cọ chà là, cây cọ, agave và đá bờ solid
				var roll := rng_in.randf()
				if roll < 0.09:
					var cl_sc := rng_in.randf_range(0.85, 1.15)
					if _can_place_solid_scene(S_OASIS_PALM_CLUSTER, px, pz, cl_sc):
						_add_item(S_OASIS_PALM_CLUSTER, Transform3D(Basis().rotated(Vector3.UP, rng_in.randf() * TAU).scaled(Vector3.ONE * cl_sc), pos), true)
				elif roll < 0.24:
					var palm_scene := S_PALM if rng_in.randf() < 0.6 else S_PALM_TWIN
					var sc := rng_in.randf_range(0.85, 1.25)
					if _can_place_solid_scene(palm_scene, px, pz, sc):
						_add_item(palm_scene, Transform3D(Basis().rotated(Vector3.UP, rng_in.randf() * TAU).scaled(Vector3.ONE * sc), pos), true)
				elif roll < 0.40:
					var sc := rng_in.randf_range(0.8, 1.2)
					if _can_place_solid_scene(S_AGAVE, px, pz, sc):
						_add_item(S_AGAVE, Transform3D(Basis().rotated(Vector3.UP, rng_in.randf() * TAU).scaled(Vector3.ONE * sc), pos), true)
				elif roll < 0.52:
					var rock_scene := S_OASIS_SHORE_ROCKS if rng_in.randf() < 0.45 else S_BOULDER
					var sc := rng_in.randf_range(0.75, 1.2)
					if _can_place_solid_scene(rock_scene, px, pz, sc):
						_add_item(rock_scene, Transform3D(Basis().rotated(Vector3.UP, rng_in.randf() * TAU).scaled(Vector3.ONE * sc), pos), true)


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
			if p2.distance_to(Vector2(27.0, 48.0)) <= 36.0:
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
# 6. Visual Border Blockers & Border Ridge Scatter
# =====================================================================

func _is_blocked_from_border_prop(px: float, pz: float) -> bool:
	var p := Vector2(px, pz)
	if p.distance_to(Vector2(-92.0, 48.0)) < 5.0:
		return true
	if p.distance_to(Vector2(-70.0, 39.8)) < 3.5:
		return true
	for s in L.STAIRS:
		var min_x: float = minf(s[0], s[2]) - 2.5
		var max_x: float = maxf(s[0], s[2]) + 2.5
		var min_z: float = minf(s[1], s[3]) - 2.5
		var max_z: float = maxf(s[1], s[3]) + 2.5
		if px >= min_x and px <= max_x and pz >= min_z and pz <= max_z:
			return true
	for br in L.BRIDGES:
		var a := Vector2(br[1], br[2])
		var b_pt := Vector2(br[3], br[4])
		if p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b_pt)) <= 3.5:
			return true
	return false


func _pick_border_blocker_spec(px: float, pz: float, norm_vec: Vector2, rng_in: RandomNumberGenerator) -> Dictionary:
	var roll := rng_in.randf()
	var is_village := (px <= -58.0 and pz >= 8.0 and pz <= 66.0)
	if is_village:
		if roll < 0.55:
			var tx := -norm_vec.y
			var tz := norm_vec.x
			var fence_yaw := atan2(-tz, tx) + rng_in.randf_range(-0.12, 0.12)
			return {"scene": S_BROKEN_FENCE, "rot": fence_yaw, "scale": rng_in.randf_range(0.95, 1.15), "y_off": -0.12}
		if roll < 0.77:
			return {"scene": S_BOULDER, "rot": rng_in.randf() * TAU, "scale": rng_in.randf_range(0.85, 1.20), "y_off": -0.12}
		if roll < 0.90:
			var v_flora_opts := [S_PALM, S_PALM_TWIN, S_AGAVE]
			var v_flora: String = String(v_flora_opts[rng_in.randi() % 3])
			return {"scene": v_flora, "rot": rng_in.randf() * TAU, "scale": rng_in.randf_range(0.85, 1.10), "y_off": -0.05}
		var v_cac := S_CACTUS_CLUSTER if rng_in.randf() < 0.5 else S_CACTUS_PRICKLY
		return {"scene": v_cac, "rot": rng_in.randf() * TAU, "scale": rng_in.randf_range(0.85, 1.15), "y_off": -0.05}

	var is_ruins := ((px >= 25.0 and pz <= 35.0) or (px >= -10.0 and px <= 35.0 and pz <= -40.0))
	if is_ruins:
		if roll < 0.50:
			return {"scene": S_BOULDER, "rot": rng_in.randf() * TAU, "scale": rng_in.randf_range(1.00, 1.55), "y_off": -0.12}
		if roll < 0.75:
			return {"scene": S_RUIN_PILLAR, "rot": rng_in.randf() * TAU, "scale": rng_in.randf_range(0.85, 1.25), "y_off": -0.12}
		if roll < 0.90:
			return {"scene": S_PILLAR, "rot": rng_in.randf() * TAU, "scale": rng_in.randf_range(0.85, 1.15), "y_off": -0.12}
		return {"scene": S_DEAD_TREE, "rot": rng_in.randf() * TAU, "scale": rng_in.randf_range(0.90, 1.20), "y_off": -0.05}

	if roll < 0.52:
		return {"scene": S_BOULDER, "rot": rng_in.randf() * TAU, "scale": rng_in.randf_range(0.95, 1.55), "y_off": -0.12}
	if roll < 0.78:
		var o_cac_opts := [S_CACTUS_SAGUARO, S_CACTUS_CLUSTER, S_CACTUS_PRICKLY]
		var o_cac: String = String(o_cac_opts[rng_in.randi() % 3])
		return {"scene": o_cac, "rot": rng_in.randf() * TAU, "scale": rng_in.randf_range(0.95, 1.35), "y_off": -0.05}
	if roll < 0.90:
		return {"scene": S_DEAD_TREE, "rot": rng_in.randf() * TAU, "scale": rng_in.randf_range(0.90, 1.25), "y_off": -0.05}
	return {"scene": S_PILLAR, "rot": rng_in.randf() * TAU, "scale": rng_in.randf_range(0.85, 1.15), "y_off": -0.12}


## Bố trí vật chặn hiển thị dọc theo ranh giới InvisibleBoundaryWalls phân theo từng khu vực (giữ hở tầm nhìn ra sa mạc)
func _scatter_border_blockers(b_in: RefCounted, rng_in: RandomNumberGenerator) -> void:
	var w: int = b_in._fw
	var d: int = b_in._fd
	var outer: PackedByteArray = b_in._compute_outer_perimeter_mask()
	var blocker_pts: Array[Vector2] = []

	for j in range(2, d - 2):
		for i in range(2, w - 2):
			var idx := j * w + i
			if outer[idx] != 1 or b_in._fk[idx] != b_in.K_TREE:
				continue
			if not b_in._touches_playable(i, j, outer):
				continue

			var nx := 0.0
			var nz := 0.0
			for dj in range(-1, 2):
				var nj := j + dj
				if nj < 0 or nj >= d:
					continue
				for di in range(-1, 2):
					if di == 0 and dj == 0:
						continue
					var ni := i + di
					if ni < 0 or ni >= w:
						continue
					var nb := nj * w + ni
					if outer[nb] == 0 and b_in._fk[nb] != b_in.K_VOID:
						nx += float(di)
						nz += float(dj)
			var norm_vec := Vector2(nx, nz)
			if norm_vec.length_squared() < 0.001:
				continue
			norm_vec = norm_vec.normalized()

			var off := rng_in.randf_range(0.5, 1.2)
			var px: float = b_in._fx(i) - norm_vec.x * off
			var pz: float = b_in._fz(j) - norm_vec.y * off
			var oi := clampi(roundi((px - L.OX) / L.FS), 0, w - 1)
			var oj := clampi(roundi((pz - L.OZ) / L.FS), 0, d - 1)
			var ok := oj * w + oi
			if b_in._fk[ok] != b_in.K_TREE or outer[ok] != 1:
				continue

			if _is_water(px, pz) or b_in.is_near_water(px, pz, 1.2):
				continue
			if _is_on_path(px, pz, 1.8) or _is_blocked_from_border_prop(px, pz):
				continue
			var y: float = b_in.terrain_height_at(px, pz)
			if y <= L.VOID_Y + 0.5 or not _is_flat_enough(b_in, px, pz, 0.85):
				continue

			var p2 := Vector2(px, pz)
			var min_gap := 3.2 if (px <= -58.0 and pz >= 8.0 and pz <= 66.0) else 3.6
			var too_close := false
			for prev in blocker_pts:
				if prev.distance_to(p2) < min_gap:
					too_close = true
					break
			if too_close:
				continue

			var spec := _pick_border_blocker_spec(px, pz, norm_vec, rng_in)
			var prop_scene: String = spec["scene"]
			var sc: float = float(spec["scale"])
			if not _can_place_solid_scene(prop_scene, px, pz, sc):
				continue

			var pos := Vector3(px, y + float(spec["y_off"]), pz)
			_add_item(prop_scene, Transform3D(Basis().rotated(Vector3.UP, float(spec["rot"])).scaled(Vector3.ONE * sc), pos), true)
			blocker_pts.append(p2)

			if rng_in.randf() < 0.65:
				var bx := px + rng_in.randf_range(-0.9, 0.9)
				var bz := pz + rng_in.randf_range(-0.9, 0.9)
				if not _is_water(bx, bz):
					var by: float = b_in.terrain_height_at(bx, bz)
					if by > L.VOID_Y + 0.5:
						var flora := S_SHRUB if rng_in.randf() < 0.7 else S_GRASS
						_add_batched(flora, Vector3(bx, by, bz), rng_in.randf_range(0.7, 1.1))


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
