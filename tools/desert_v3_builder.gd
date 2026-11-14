class_name DesertV3Builder
extends RefCounted

## Trình dựng map Sa Mạc V3 hoàn toàn không dùng GridMap (ForestTerrain architecture).
## Dựng địa hình lưới mịn 0.5m (577 × 449 đỉnh), gợn sóng cồn cát tự nhiên, hố Quiz chìm 5.8m,
## hệ thống suối / sông / thác nước / cầu, kiến trúc sa mạc và rải cảnh quan MultiMesh.
##
## File xuất ra:
## - levels/desert/desert_region_v3_terrain.res (ForestTerrainData nhị phân)
## - levels/desert/desert_region_v3_decor.scn (MultiMesh batched + Solid scenes)
## - levels/desert/desert_region_v3.tscn (Scene màn chơi chính)
## - .superpowers/sdd/2026-11-14-desert-region-v3/debug_desert_v3_map.png (Bản đồ chẩn đoán top-down)

const L := preload("res://tools/desert_v3_layout.gd")
const DECOR_BUILDER := preload("res://tools/desert_v3_decor.gd")
const TERRAIN_SCRIPT := preload("res://components/terrain/forest_terrain.gd")
const TERRAIN_DATA_SCRIPT := preload("res://components/terrain/forest_terrain_data.gd")

const OUTPUT := "res://levels/desert/desert_region_v3.tscn"
const TERRAIN_DATA_PATH := "res://levels/desert/desert_region_v3_terrain.res"
const DECOR_OUTPUT := "res://levels/desert/desert_region_v3_decor.scn"
const DEBUG_PNG_PATH := ".superpowers/sdd/2026-11-14-desert-region-v3/debug_desert_v3_map.png"

const TERRAIN_MAT := "res://assets/materials/desert_v3_terrain_material.tres"
const PLAYER_SCENE := "res://entities/player_3d/foxy_3d.tscn"
const S_LEVEL := "res://scripts/level.gd"
const S_CYCLE := "res://scripts/day_night_cylce.gd"
const S_HUD := "res://ui/jungle_hud.gd"

const FLOW_WATER_SCENE := "res://entities/objects/water/flow_water.tscn"
const FLOW_FALL_SCENE := "res://entities/objects/water/flow_waterfall.tscn"
const ROPE_BRIDGE_SCENE := "res://entities/objects/desert/ancient_rope_bridge.tscn"

const K_GROUND := 0
const K_TREE := 1
const K_WATER := 2
const K_STAIR := 3
const K_VOID := 255

var _rng := RandomNumberGenerator.new()
var _land: PackedVector2Array
var paths := {}
var waters := {}

var _fw := L.FW
var _fd := L.FD
var _fk := PackedByteArray()
var _fl := PackedInt32Array()
var _fb := PackedInt32Array()
var _fdirt := PackedFloat32Array()
var _fpaving := PackedFloat32Array()
var _fy := PackedFloat32Array()
var _ridge_seed := PackedByteArray()
var _ramp := {}
var _tdata: ForestTerrainData
var _root: Node3D

static var _cached_terrain_data: ForestTerrainData


# =====================================================================
# Public Static API cho Task 5
# =====================================================================

static func get_terrain_data() -> ForestTerrainData:
	if _cached_terrain_data == null:
		if ResourceLoader.exists(TERRAIN_DATA_PATH):
			_cached_terrain_data = ResourceLoader.load(TERRAIN_DATA_PATH) as ForestTerrainData
	return _cached_terrain_data


static func terrain_height_at(x: float, z: float) -> float:
	var td := get_terrain_data()
	if td != null:
		return td.height_at(x, z)
	return L.approx_height_at(x, z)


static func p_at(x: float, z: float, dy: float = 0.0) -> Vector3:
	return Vector3(x, terrain_height_at(x, z) + dy, z)


# =====================================================================
# Build Pipeline Chính
# =====================================================================

func build(output := OUTPUT) -> Error:
	print("--- Khởi chạy DesertV3Builder.build() ---")
	_rng.seed = 20261114

	_parse_layout()
	_build_fine()
	_export_diagnostic_png()

	_root = Node3D.new()
	_root.name = "DesertRegionV3"
	_root.set_script(load(S_LEVEL))

	_build_environment()
	_build_terrain()
	_build_stairs()
	_build_water()
	_build_bridges()
	_build_buildings()
	_build_border_walls()
	_build_decor()
	_build_gameplay()

	# Đóng gói và lưu scene
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output.get_base_dir()))
	var packed := PackedScene.new()
	var err := packed.pack(_root)
	if err == OK:
		err = ResourceSaver.save(packed, output)
	_root.free()

	if err != OK:
		push_error("Lưu %s thất bại: %s" % [output, error_string(err)])
		return err

	print("✓ Đã dựng thành công %s!" % output)
	return OK


# =====================================================================
# 1. Tiền xử lý bố cục (Layout Processing)
# =====================================================================

func _parse_layout() -> void:
	_land = PackedVector2Array(_rough(_smooth(_v2(L.LAND), true), 2.0, 11))

	# Làm mượt đường mòn
	for p in L.PATHS:
		paths[p[0]] = PackedVector2Array(_smooth(_v2(p[3]), false))

	# Làm mượt suối sông và hồ
	for w in L.WATERS:
		waters[w[0]] = PackedVector2Array(_smooth(_v2(w[4]), false))

	for lk in L.LAKES:
		waters[lk[0]] = PackedVector2Array(_rough(_smooth(_v2(lk[3]), true), 1.0, 42))


# =====================================================================
# 2. Xây dựng địa hình mịn 0.5m (ForestTerrainData)
# =====================================================================

func _build_fine() -> void:
	var n := _fw * _fd
	_fk.resize(n)
	_fl.resize(n)
	_fb.resize(n)
	_fdirt.resize(n)
	_fpaving.resize(n)
	_fy.resize(n)

	_fk.fill(K_VOID)
	_fl.fill(5) # Mặc định viền ngoài h = 5
	_fb.fill(0)
	_fdirt.fill(0.0)
	_fpaving.fill(0.0)
	_fy.fill(L.VOID_Y)
	_ridge_seed.resize(n)
	_ridge_seed.fill(0)
	_ramp.clear()

	# 1. Đất liền & Dãy đụn cát rìa (seeded trước đường đi & khu vực)
	for j in _fd:
		for i in _fw:
			var pos := Vector2(_fx(i), _fz(j))
			if Geometry2D.is_point_in_polygon(pos, _land):
				_fk[j * _fw + i] = K_TREE
	for rb in L.RIDGE_BLOBS:
		var rpoly := _blob(rb[0], rb[1], rb[2], rb[3], rb[5])
		_seed_ridge_poly(rpoly, rb[4])

	# 2. Đường mòn
	for p in L.PATHS:
		var pts: PackedVector2Array = paths[p[0]]
		var is_paving: bool = (p[4] == "paving")
		_fline(pts, p[2], K_GROUND, p[1], 0, is_paving)

	# 3. Các khu vực chính
	for zn in L.ZONES:
		var poly := _blob(zn[2], zn[3], zn[4], zn[5], zn[6])
		_fpoly(poly, K_GROUND, zn[1], 0)

	# Bảo đảm nền h=3 phẳng cho hố Quiz & móng Kim Tự Tháp với viền Thềm hữu cơ
	_fill_ground_rect(L.QUIZ1_PIT.position.x - 1.5, L.QUIZ1_PIT.position.y - 1.5, L.QUIZ1_PIT.end.x + 1.5, L.QUIZ1_PIT.end.y + 1.5, 3, true)
	_fill_ground_rect(L.QUIZ2_PIT.position.x - 1.5, L.QUIZ2_PIT.position.y - 1.5, L.QUIZ2_PIT.end.x + 1.5, L.QUIZ2_PIT.end.y + 1.5, 3, true)
	_fill_ground_rect(96.0, -22.0, 132.0, 14.0, 3, true)

	# Đánh dấu gạch lát paving hữu cơ cho các khu trung tâm kiến trúc
	_mark_splat_blob(-78, 36, 12, 10, 102, true) # Làng
	_mark_splat_blob(14, -64, 18, 14, 412, true) # Đền Cổ
	_mark_splat_blob(42, -4, 20, 24, 501, true)  # Cao Nguyên Tàn Tích
	_mark_splat_blob(98, -4, 35, 25, 503, true)  # Thềm Kim Tự Tháp - Trung tâm
	_mark_splat_blob(74, -26, 20, 19, 505, true) # Thềm Kim Tự Tháp - Cánh Quiz 1
	_mark_splat_blob(74, 18, 20, 19, 506, true)  # Thềm Kim Tự Tháp - Cánh Quiz 2

	# Đánh dấu đất nứt dirt cho Trại cướp & Hẻm núi
	_mark_splat_blob(44, 54, 15, 13, 303, false) # Trại cướp
	_mark_splat_blob(-40, -16, 26, 10, 402, false) # Hẻm núi

	# 4. Nước (suối, sông, hồ)
	for w in L.WATERS:
		var pts: PackedVector2Array = waters[w[0]]
		_fwater_line(pts, w[3], w[1], w[2])

	for lk in L.LAKES:
		var poly: PackedVector2Array = waters[lk[0]]
		_fpoly(poly, K_WATER, lk[1], lk[2])

	# 5. Bậc thang sa mạc (Tạo dốc tuyến tính để Foxy leo mượt mà)
	for s in L.STAIRS:
		_apply_stair_ramp(s)

	# 6. Loang độ cao cho K_TREE ra ngoài rìa bản đồ
	_flood_fill_tree_heights()

	# 7. Tính độ cao mét cơ sở
	for k in n:
		match _fk[k]:
			K_VOID:
				_fy[k] = L.VOID_Y
			K_STAIR:
				_fy[k] = _ramp[k]
			K_WATER:
				_fy[k] = _y(_fl[k])
			_:
				_fy[k] = _y(_fl[k])

	# 8. Sóng cồn cát tự nhiên (Dune Waves) & làm mượt viền núi cát K_TREE
	_apply_dune_waves()
	_smooth_outer_tree_dunes()

	# 9. Đào phẳng hố Quiz 1 và Quiz 2 chính xác tại y = 5.8m (sau cùng để mép cầu thang khớp tuyệt đối)
	_apply_recess_pits()

	# 10. Tạo bản đồ trộn lớp nền (Splat RGB)
	var splat_bytes := _build_splat_bytes()

	# 11. Lưu dữ liệu địa hình
	_tdata = TERRAIN_DATA_SCRIPT.new()
	_tdata.origin = Vector2(L.OX, L.OZ)
	_tdata.spacing = L.FS
	_tdata.width = _fw
	_tdata.depth = _fd
	_tdata.heights = _fy
	_tdata.splat = splat_bytes

	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(TERRAIN_DATA_PATH.get_base_dir()))
	var save_err := ResourceSaver.save(_tdata, TERRAIN_DATA_PATH)
	if save_err != OK:
		push_error("Lưu ForestTerrainData thất bại: %s" % error_string(save_err))
	else:
		print("✓ Đã lưu ForestTerrainData: %s (%d đỉnh)" % [TERRAIN_DATA_PATH, n])
		_cached_terrain_data = _tdata


func _apply_stair_ramp(s: Array) -> void:
	var x0: float = s[0]
	var z0: float = s[1]
	var x1: float = s[2]
	var z1: float = s[3]
	var dir: String = s[4]
	var y_low: float = s[5] if typeof(s[5]) == TYPE_FLOAT else _y(s[5])
	var y_high: float = s[6] if typeof(s[6]) == TYPE_FLOAT else _y(s[6])

	var i_min := maxi(0, floori((x0 - L.OX) / L.FS))
	var i_max := mini(_fw - 1, ceili((x1 - L.OX) / L.FS))
	var j_min := maxi(0, floori((z0 - L.OZ) / L.FS))
	var j_max := mini(_fd - 1, ceili((z1 - L.OZ) / L.FS))

	for j in range(j_min, j_max + 1):
		for i in range(i_min, i_max + 1):
			var k := j * _fw + i
			if _fk[k] == K_VOID:
				continue
			var cur_x := _fx(i)
			var cur_z := _fz(j)
			var t := 0.0
			match dir:
				"N": t = (z1 - cur_z) / maxf(0.001, z1 - z0)
				"S": t = (cur_z - z0) / maxf(0.001, z1 - z0)
				"E": t = (cur_x - x0) / maxf(0.001, x1 - x0)
				"W": t = (x1 - cur_x) / maxf(0.001, x1 - x0)
			t = clampf(t, 0.0, 1.0)
			_fk[k] = K_STAIR
			_ramp[k] = lerpf(y_low, y_high, t)
			_fl[k] = roundi(L.h_from_y(_ramp[k]))
			_fpaving[k] = 1.0


func _flood_fill_tree_heights() -> void:
	var n := _fw * _fd
	var q := PackedInt32Array()
	var dist := PackedInt32Array()
	dist.resize(n)
	dist.fill(-1)

	for k in n:
		var kk := _fk[k]
		if kk == K_GROUND or kk == K_STAIR or kk == K_WATER or (kk == K_TREE and _ridge_seed[k] == 1):
			q.append(k)
			dist[k] = 0

	var head := 0
	var dirs_card := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	var dirs_all := [
		Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
		Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1),
	]
	while head < q.size():
		var k := q[head]
		head += 1
		var v: int = _fb[k] if _fk[k] == K_WATER else _fl[k]
		var d_cur := dist[k]
		var i := k % _fw
		var j := k / _fw
		# Xen kẽ 4-hướng và 8-hướng để tránh sọc Voronoi chéo 45 độ
		var dirs: Array = dirs_card if (d_cur % 3 == 0) else dirs_all
		for o: Vector2i in dirs:
			var ni: int = i + o.x
			var nj: int = j + o.y
			if ni < 0 or nj < 0 or ni >= _fw or nj >= _fd:
				continue
			var nk := nj * _fw + ni
			if dist[nk] < 0 and _fk[nk] == K_TREE:
				dist[nk] = d_cur + 1
				_fl[nk] = v
				q.append(nk)


func _smooth_outer_tree_dunes() -> void:
	var n := _fw * _fd
	var near_playable := PackedByteArray()
	near_playable.resize(n)
	for j in _fd:
		for i in _fw:
			var k := j * _fw + i
			var kk := _fk[k]
			if kk == K_GROUND or kk == K_STAIR or kk == K_WATER:
				for dj in range(-3, 4):
					for di in range(-3, 4):
						var ni: int = i + di
						var nj: int = j + dj
						if ni >= 0 and nj >= 0 and ni < _fw and nj < _fd:
							near_playable[nj * _fw + ni] = 1

	var buf := PackedFloat32Array(_fy)
	for _pass in 4:
		for j in range(1, _fd - 1):
			for i in range(1, _fw - 1):
				var k := j * _fw + i
				if _fk[k] != K_TREE or near_playable[k] == 1:
					continue
				var sum := _fy[k] * 2.0
				var cnt := 2.0
				for nk in [k - 1, k + 1, k - _fw, k + _fw]:
					if _fk[nk] != K_VOID:
						sum += _fy[nk]
						cnt += 1.0
				buf[k] = sum / cnt
		_fy = PackedFloat32Array(buf)


func _apply_dune_waves() -> void:
	var noise := FastNoiseLite.new()
	noise.seed = 4173
	noise.frequency = 0.024
	noise.fractal_octaves = 2

	var n := _fw * _fd
	for j in _fd:
		for i in _fw:
			var k := j * _fw + i
			if _fk[k] != K_GROUND:
				continue

			var x := _fx(i)
			var z := _fz(j)

			# Nếu trong flat pad -> không có sóng dune
			if L.is_in_flat_pad(x, z):
				continue

			# Nếu gần đường mòn hoặc gần nước hoặc gần hố -> giảm/tắt sóng dune
			if L.is_near_path(x, z, 2.5) or is_near_water(x, z, 3.5) or L.is_in_pit(x, z) > 0:
				continue

			# Kiểm tra độ dốc vách đá lân cận
			var max_diff := 0.0
			for di in [-2, 2]:
				var ni: int = clampi(i + di, 0, _fw - 1)
				max_diff = maxf(max_diff, absf(_fy[j * _fw + ni] - _fy[k]))
			for dj in [-2, 2]:
				var nj: int = clampi(j + dj, 0, _fd - 1)
				max_diff = maxf(max_diff, absf(_fy[nj * _fw + i] - _fy[k]))
			if max_diff > 1.2:
				continue

			# Tính sóng cồn cát nhẹ nhàng biên độ ~0.36m
			var d_val := noise.get_noise_2d(x * 0.8 + z * 0.4, -x * 0.4 + z * 0.8) * 0.36
			_fy[k] += d_val


func _apply_recess_pits() -> void:
	# Đào hố phẳng tuyệt đối y = 5.8m cho Quiz 1 và Quiz 2
	_carve_pit_flat(L.QUIZ1_PIT, L.QUIZ1_PIT_Y, L.QUIZ1_STAIR)
	_carve_pit_flat(L.QUIZ2_PIT, L.QUIZ2_PIT_Y, L.QUIZ2_STAIR)


func _carve_pit_flat(pit: Rect2, pit_y: float, stair: Array) -> void:
	var x0 := pit.position.x
	var z0 := pit.position.y
	var x1 := pit.end.x
	var z1 := pit.end.y

	var i_min := maxi(0, floori((x0 - L.OX) / L.FS))
	var i_max := mini(_fw - 1, ceili((x1 - L.OX) / L.FS))
	var j_min := maxi(0, floori((z0 - L.OZ) / L.FS))
	var j_max := mini(_fd - 1, ceili((z1 - L.OZ) / L.FS))

	var sx0: float = stair[0]
	var sz0: float = stair[1]
	var sx1: float = stair[2]
	var sz1: float = stair[3]
	var stair_on_south := absf(sz0 - z1) < 0.5
	var stair_on_north := absf(sz1 - z0) < 0.5

	for j in range(j_min, j_max + 1):
		for i in range(i_min, i_max + 1):
			var k := j * _fw + i
			# Bảo toàn dốc cầu thang đã rải tuyến tính bởi _apply_stair_ramp
			if _fk[k] == K_STAIR:
				continue
			var x := _fx(i)
			var z := _fz(j)

			var d_side := minf(x - x0, x1 - x)
			var d_north := z - z0
			var d_south := z1 - z
			# Mở thông miệng cầu thang (x in [sx0..sx1]) không dựng gờ mép 7.0m chắn cửa vào hố
			if x >= sx0 - 0.1 and x <= sx1 + 0.1:
				if stair_on_south and z >= z1 - 1.5:
					d_south = 2.0
				if stair_on_north and z <= z0 + 1.5:
					d_north = 2.0

			var d_edge := minf(d_side, minf(d_north, d_south))
			if d_edge < 0.0:
				continue
			elif d_edge < 1.0:
				var t := d_edge / 1.0
				_fy[k] = lerpf(L.THEM_Y, pit_y, t)
				_fpaving[k] = 1.0
				_fk[k] = K_GROUND
			else:
				_fy[k] = pit_y
				_fpaving[k] = 1.0
				_fk[k] = K_GROUND


func _build_splat_bytes() -> PackedByteArray:
	var n := _fw * _fd
	var out := PackedByteArray()
	out.resize(n * 3)

	for j in _fd:
		for i in _fw:
			var k := j * _fw + i
			var kind := _fk[k]
			var dirt := _fdirt[k]
			var paving := _fpaving[k]
			var wet := 0.0

			if kind == K_STAIR:
				paving = maxf(paving, 0.9)

			# Kiểm tra gần nước hoặc chân vách -> wet sand
			if kind != K_WATER and kind != K_VOID:
				for o in [Vector2i(2, 0), Vector2i(-2, 0), Vector2i(0, 2), Vector2i(0, -2)]:
					var ni: int = i + o.x
					var nj: int = j + o.y
					if ni < 0 or nj < 0 or ni >= _fw or nj >= _fd:
						continue
					var nk := nj * _fw + ni
					if _fk[nk] == K_WATER:
						wet = maxf(wet, 0.85)
					elif _fy[nk] - _fy[k] > 1.2:
						wet = maxf(wet, 0.75)

			out[k * 3 + 0] = clampi(roundi(clampf(dirt, 0.0, 1.0) * 255.0), 0, 255)
			out[k * 3 + 1] = clampi(roundi(clampf(paving, 0.0, 1.0) * 255.0), 0, 255)
			out[k * 3 + 2] = clampi(roundi(clampf(wet, 0.0, 1.0) * 255.0), 0, 255)

	return out


# =====================================================================
# 3. Helpers Lưới và Rasterize
# =====================================================================

func _fx(i: int) -> float:
	return L.OX + i * L.FS


func _fz(j: int) -> float:
	return L.OZ + j * L.FS


func _y(h: int) -> float:
	return L.y_from_h(h)


func _seed_ridge_poly(poly: PackedVector2Array, h: int) -> void:
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for v in poly:
		lo = lo.min(v)
		hi = hi.max(v)
	var j_min := maxi(0, floori((lo.y - L.OZ) / L.FS))
	var j_max := mini(_fd - 1, ceili((hi.y - L.OZ) / L.FS))
	var i_min := maxi(0, floori((lo.x - L.OX) / L.FS))
	var i_max := mini(_fw - 1, ceili((hi.x - L.OX) / L.FS))
	for j in range(j_min, j_max + 1):
		for i in range(i_min, i_max + 1):
			var k := j * _fw + i
			if _fk[k] == K_TREE and Geometry2D.is_point_in_polygon(Vector2(_fx(i), _fz(j)), poly):
				_fl[k] = h
				_ridge_seed[k] = 1


func _fill_ground_rect(x0: float, z0: float, x1: float, z1: float, h: int, paved: bool) -> void:
	var i_min := maxi(0, floori((x0 - L.OX) / L.FS))
	var i_max := mini(_fw - 1, ceili((x1 - L.OX) / L.FS))
	var j_min := maxi(0, floori((z0 - L.OZ) / L.FS))
	var j_max := mini(_fd - 1, ceili((z1 - L.OZ) / L.FS))
	for j in range(j_min, j_max + 1):
		for i in range(i_min, i_max + 1):
			var k := j * _fw + i
			if _fk[k] != K_VOID:
				_fk[k] = K_GROUND
				_fl[k] = h
				if paved:
					_fpaving[k] = 1.0


func _fpoly(poly: PackedVector2Array, kind: int, h: int, bank: int) -> void:
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for v in poly:
		lo = lo.min(v)
		hi = hi.max(v)

	var j_min := maxi(0, floori((lo.y - L.OZ) / L.FS))
	var j_max := mini(_fd - 1, ceili((hi.y - L.OZ) / L.FS))
	var i_min := maxi(0, floori((lo.x - L.OX) / L.FS))
	var i_max := mini(_fw - 1, ceili((hi.x - L.OX) / L.FS))

	for j in range(j_min, j_max + 1):
		for i in range(i_min, i_max + 1):
			var k := j * _fw + i
			if _fk[k] == K_VOID:
				continue
			if Geometry2D.is_point_in_polygon(Vector2(_fx(i), _fz(j)), poly):
				_fk[k] = kind
				_fl[k] = h
				_fb[k] = bank


func _mark_splat_blob(cx: float, cz: float, rx: float, rz: float, seed: int, is_paving: bool) -> void:
	var poly := _blob(cx, cz, rx, rz, seed)
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for v in poly:
		lo = lo.min(v)
		hi = hi.max(v)
	var j_min := maxi(0, floori((lo.y - L.OZ) / L.FS))
	var j_max := mini(_fd - 1, ceili((hi.y - L.OZ) / L.FS))
	var i_min := maxi(0, floori((lo.x - L.OX) / L.FS))
	var i_max := mini(_fw - 1, ceili((hi.x - L.OX) / L.FS))
	var target := _fpaving if is_paving else _fdirt
	for j in range(j_min, j_max + 1):
		for i in range(i_min, i_max + 1):
			var k := j * _fw + i
			if _fk[k] != K_VOID and Geometry2D.is_point_in_polygon(Vector2(_fx(i), _fz(j)), poly):
				target[k] = 1.0


func _fline(pts: PackedVector2Array, width: float, kind: int, h: int, bank: int, is_paving: bool) -> void:
	var r := width * 0.5
	for s in pts.size() - 1:
		var p0 := pts[s]
		var p1 := pts[s + 1]
		var lo := p0.min(p1) - Vector2(r, r)
		var hi := p0.max(p1) + Vector2(r, r)

		var j_min := maxi(0, floori((lo.y - L.OZ) / L.FS))
		var j_max := mini(_fd - 1, ceili((hi.y - L.OZ) / L.FS))
		var i_min := maxi(0, floori((lo.x - L.OX) / L.FS))
		var i_max := mini(_fw - 1, ceili((hi.x - L.OX) / L.FS))

		for j in range(j_min, j_max + 1):
			for i in range(i_min, i_max + 1):
				var k := j * _fw + i
				if _fk[k] == K_VOID:
					continue
				var m := Vector2(_fx(i), _fz(j))
				var d := m.distance_to(Geometry2D.get_closest_point_to_segment(m, p0, p1))
				if d <= r:
					_fk[k] = kind
					_fl[k] = h
					_fb[k] = bank
					var factor := clampf(1.15 - d / r * 1.1, 0.0, 1.0)
					if is_paving:
						_fpaving[k] = maxf(_fpaving[k], factor)
					else:
						_fdirt[k] = maxf(_fdirt[k], factor)


func _fwater_line(pts: PackedVector2Array, width: float, bed: int, bank: int) -> void:
	var r := width * 0.5
	for s in pts.size() - 1:
		var p0 := pts[s]
		var p1 := pts[s + 1]
		var lo := p0.min(p1) - Vector2(r, r)
		var hi := p0.max(p1) + Vector2(r, r)

		var j_min := maxi(0, floori((lo.y - L.OZ) / L.FS))
		var j_max := mini(_fd - 1, ceili((hi.y - L.OZ) / L.FS))
		var i_min := maxi(0, floori((lo.x - L.OX) / L.FS))
		var i_max := mini(_fw - 1, ceili((hi.x - L.OX) / L.FS))

		for j in range(j_min, j_max + 1):
			for i in range(i_min, i_max + 1):
				var k := j * _fw + i
				if _fk[k] == K_VOID:
					continue
				var m := Vector2(_fx(i), _fz(j))
				if m.distance_to(Geometry2D.get_closest_point_to_segment(m, p0, p1)) <= r:
					_fk[k] = K_WATER
					_fl[k] = bed
					_fb[k] = bank


func is_in_water(x: float, z: float) -> bool:
	var i := clampi(roundi((x - L.OX) / L.FS), 0, _fw - 1)
	var j := clampi(roundi((z - L.OZ) / L.FS), 0, _fd - 1)
	return _fk[j * _fw + i] == K_WATER


func is_near_water(x: float, z: float, margin: float) -> bool:
	var p := Vector2(x, z)
	var r_fine := ceili(margin / L.FS)
	var ci := clampi(roundi((x - L.OX) / L.FS), 0, _fw - 1)
	var cj := clampi(roundi((z - L.OZ) / L.FS), 0, _fd - 1)

	for dj in range(-r_fine, r_fine + 1):
		for di in range(-r_fine, r_fine + 1):
			var ni: int = ci + di
			var nj: int = cj + dj
			if ni < 0 or nj < 0 or ni >= _fw or nj >= _fd:
				continue
			if _fk[nj * _fw + ni] == K_WATER:
				if p.distance_to(Vector2(_fx(ni), _fz(nj))) <= margin:
					return true
	return false


# =====================================================================
# 4. Tạo các thành phần Scene Godot
# =====================================================================

func _build_environment() -> void:
	var env_root := _group(_root, "Environment")

	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.transform = Transform3D(
		Basis(
			Vector3(0.81915206, 0, 0.57357645),
			Vector3(0.4698463, 0.57357645, -0.6710101),
			Vector3(-0.32898995, 0.81915206, 0.46984634)
		),
		Vector3(0, 65, 0)
	)
	sun.light_color = Color(1.0, 0.94, 0.82)
	sun.light_energy = 0.72
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 180.0
	sun.set_script(load(S_CYCLE))
	sun.set("sun", sun)
	sun.set("current_time", 0.5)
	sun.set("handle_input", false)
	_add(env_root, sun)

	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.28, 0.58, 0.90)
	sky_mat.sky_horizon_color = Color(0.95, 0.84, 0.66)
	sky_mat.ground_horizon_color = Color(0.88, 0.75, 0.55)
	sky_mat.ground_bottom_color = Color(0.62, 0.48, 0.32)

	var sky := Sky.new()
	sky.sky_material = sky_mat

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.55
	env.ambient_light_energy = 0.82
	env.fog_enabled = true
	env.fog_light_color = Color(0.92, 0.80, 0.62)
	env.fog_density = 0.0006

	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = env
	_add(env_root, we)


func _build_terrain() -> void:
	var terrain: Node3D = TERRAIN_SCRIPT.new()
	terrain.name = "Terrain"
	var ext_data := ResourceLoader.load(TERRAIN_DATA_PATH, "", ResourceLoader.CACHE_MODE_REPLACE) as ForestTerrainData
	terrain.data = ext_data if ext_data != null else _tdata
	terrain.material = load(TERRAIN_MAT)
	terrain.rebuild()
	_add(_root, terrain)


func _build_stairs() -> void:
	var g := _group(_root, "Stairs")
	var stair_mat := StandardMaterial3D.new()
	stair_mat.albedo_color = Color(0.88, 0.80, 0.66)
	stair_mat.roughness = 0.85

	for s in L.STAIRS:
		var x0: float = s[0]
		var z0: float = s[1]
		var x1: float = s[2]
		var z1: float = s[3]
		var dir: String = s[4]
		var y_low: float = s[5] if typeof(s[5]) == TYPE_FLOAT else _y(s[5])
		var y_high: float = s[6] if typeof(s[6]) == TYPE_FLOAT else _y(s[6])

		var length := (z1 - z0) if (dir == "N" or dir == "S") else (x1 - x0)
		var num_steps := maxi(2, int(length / 0.6))
		for step_i in num_steps:
			var t := (step_i + 0.5) / float(num_steps)
			var cur_y := lerpf(y_low, y_high, t) - 0.04
			var mi := MeshInstance3D.new()
			var bm := BoxMesh.new()

			if dir == "N" or dir == "S":
				bm.size = Vector3(absf(x1 - x0), 0.22, length / float(num_steps) * 1.05)
				mi.position = Vector3((x0 + x1) * 0.5, cur_y, lerpf(z0, z1, t if dir == "S" else (1.0 - t)))
			else:
				bm.size = Vector3(length / float(num_steps) * 1.05, 0.22, absf(z1 - z0))
				mi.position = Vector3(lerpf(x0, x1, t if dir == "E" else (1.0 - t)), cur_y, (z0 + z1) * 0.5)

			mi.mesh = bm
			mi.material_override = stair_mat
			_add(g, mi)


func _build_water() -> void:
	var g := _group(_root, "Water")
	var scene: PackedScene = load(FLOW_WATER_SCENE)

	# 1. Suối và nhánh sông
	for w in L.WATERS:
		var pts: PackedVector2Array = waters[w[0]]
		var y_surface: float = _y(w[2]) - 0.28
		var fw: Node3D = scene.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
		fw.name = String(w[0])
		_add(g, fw)

		var p3 := PackedVector3Array()
		for v in pts:
			p3.append(Vector3(v.x, y_surface, v.y))
		fw.set("points", p3)
		fw.set("width", w[3] + 1.2)
		fw.set("flow_speed", 1.2)

	# 2. Hồ (Ao Làng, Hồ Ốc Đảo, Hồ Núi)
	for lk in L.LAKES:
		var poly: PackedVector2Array = waters[lk[0]]
		var lo := Vector2(INF, INF)
		var hi := Vector2(-INF, -INF)
		for v in poly:
			lo = lo.min(v)
			hi = hi.max(v)

		var y_surface: float = _y(lk[2]) - 0.28
		var lake: Node3D = scene.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
		lake.name = String(lk[0])
		_add(g, lake)

		var cx := (lo.x + hi.x) * 0.5
		lake.set("points", PackedVector3Array([
			Vector3(cx, y_surface, lo.y - 1.0),
			Vector3(cx, y_surface, (lo.y + hi.y) * 0.5),
			Vector3(cx, y_surface, hi.y + 1.0)
		]))
		lake.set("width", hi.x - lo.x + 3.0)
		lake.set("flow_speed", 0.15)

	# 3. Thác nước Sông Bắc
	var fall_scene: PackedScene = load(FLOW_FALL_SCENE)
	for f in L.FALLS:
		var fall: Node3D = fall_scene.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
		fall.name = String(f[0])
		var top_y: float = _y(f[4]) - 0.28
		var bot_y: float = _y(f[5]) - 0.28
		fall.position = Vector3(f[1], top_y, f[2])
		fall.set("width", f[3])
		fall.set("height", top_y - bot_y)
		fall.set("lip_length", 0.8)
		fall.set("flow_speed", 1.4)
		_add(g, fall)


func _build_bridges() -> void:
	var g := _group(_root, "Bridges")
	var bridge_scene: PackedScene = load(ROPE_BRIDGE_SCENE)

	for b in L.BRIDGES:
		var x0: float = b[1]
		var z0: float = b[2]
		var x1: float = b[3]
		var z1: float = b[4]
		var w: float = b[5]
		var h_bank: int = b[6]
		var y_deck: float = _y(h_bank) + 0.15

		var a := Vector3(x0, y_deck, z0)
		var e := Vector3(x1, y_deck, z1)
		var delta := e - a
		var span := delta.length()
		var rot := atan2(delta.z, delta.x)

		var bridge: Node3D = bridge_scene.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
		bridge.name = String(b[0])
		bridge.position = a
		bridge.rotation.y = -rot
		bridge.set("span_length", span)
		bridge.set("deck_width", w)
		bridge.set("sag", 0.35)
		bridge.set("landing_length", 1.5)
		bridge.set("random_seed", 20261114)
		_add(g, bridge)


func _build_buildings() -> void:
	var g := _group(_root, "Buildings")
	for b in L.BUILDINGS:
		var scene_path: String = b["scene"]
		var pos: Vector3 = b["pos"]
		var rot_y: float = b["rot_y"]

		var inst: Node3D = (load(scene_path) as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
		inst.name = scene_path.get_file().get_basename()
		inst.position = pos
		inst.rotation.y = rot_y
		_add(g, inst)


func _build_border_walls() -> void:
	var border := _group(_root, "DesertBorder")
	var body := StaticBody3D.new()
	body.name = "InvisibleBoundaryWalls"
	_add(border, body)

	# 4 bức tường vô hình bao quanh ranh giới thế giới
	_add_wall_box(body, "Wall_North", Vector3(0, 25, -112), Vector3(290, 60, 4))
	_add_wall_box(body, "Wall_South", Vector3(0, 25, 112), Vector3(290, 60, 4))
	_add_wall_box(body, "Wall_West", Vector3(-144, 25, 0), Vector3(4, 60, 230))
	_add_wall_box(body, "Wall_East", Vector3(144, 25, 0), Vector3(4, 60, 230))


func _add_wall_box(parent: StaticBody3D, n: String, center: Vector3, size: Vector3) -> void:
	var cs := CollisionShape3D.new()
	cs.name = n
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	cs.position = center
	parent.add_child(cs)


func _build_decor() -> void:
	print("--- Tiến hành rải đồ trang trí DesertV3Decor ---")
	var items: Array = DECOR_BUILDER.new().scatter(self)

	var decor_root := Node3D.new()
	decor_root.name = "Decor"

	var solid_root := Node3D.new()
	solid_root.name = "Solid"
	decor_root.add_child(solid_root)
	solid_root.owner = decor_root

	var batched_root := Node3D.new()
	batched_root.name = "Batched"
	decor_root.add_child(batched_root)
	batched_root.owner = decor_root

	var groups := {}
	var parts_cache := {}
	var n_solid := 0

	for it in items:
		var path: String = it[0]
		var xf: Transform3D = it[1]
		var is_solid: bool = it[2]

		if is_solid:
			var inst: Node3D = (load(path) as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
			inst.name = "%s_%d" % [path.get_file().get_basename(), n_solid]
			inst.transform = xf
			solid_root.add_child(inst)
			inst.owner = decor_root
			n_solid += 1
		else:
			if not parts_cache.has(path):
				parts_cache[path] = _extract_decor_parts(path)
			var ch := Vector2i(floori(xf.origin.x / 48.0), floori(xf.origin.z / 48.0))
			var parts: Array = parts_cache[path]
			for part_idx in parts.size():
				var key := "%s|%d|%d_%d" % [path, part_idx, ch.x, ch.y]
				if not groups.has(key):
					groups[key] = []
				groups[key].append(xf * (parts[part_idx][1] as Transform3D))

	# Tạo MultiMeshInstance3D cho các nhóm cỏ / bụi
	for key: String in groups:
		var bits := key.split("|")
		var path := bits[0]
		var part: Array = parts_cache[path][int(bits[1])]
		var xfs: Array = groups[key]

		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = part[0]
		mm.instance_count = xfs.size()
		for i in xfs.size():
			mm.set_instance_transform(i, xfs[i])

		var mmi := MultiMeshInstance3D.new()
		mmi.name = "%s_%s_%s" % [path.get_file().get_basename(), bits[1], bits[2]]
		mmi.multimesh = mm
		if part[2]:
			mmi.material_override = part[2]
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		batched_root.add_child(mmi)
		mmi.owner = decor_root

	# Đóng gói và lưu decor scene riêng biệt
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DECOR_OUTPUT.get_base_dir()))
	var ps := PackedScene.new()
	ps.pack(decor_root)
	decor_root.free()

	var err := ResourceSaver.save(ps, DECOR_OUTPUT, ResourceSaver.FLAG_COMPRESS)
	if err != OK:
		push_error("Lưu %s thất bại: %s" % [DECOR_OUTPUT, error_string(err)])
	else:
		print("✓ Đã lưu %s (%d solid, %d MultiMesh)" % [DECOR_OUTPUT, n_solid, groups.size()])

	# Instance vào scene chính
	var decor_inst: Node3D = (load(DECOR_OUTPUT) as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	_add(_root, decor_inst)


func _extract_decor_parts(path: String) -> Array:
	var inst: Node3D = (load(path) as PackedScene).instantiate()
	var out: Array = []
	for mi: MeshInstance3D in inst.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null or not mi.visible:
			continue
		var xf := mi.transform
		var p := mi.get_parent()
		while p and p != inst:
			if p is Node3D:
				xf = (p as Node3D).transform * xf
			p = p.get_parent()
		var mat: Material = mi.material_override
		if mat == null and mi.get_surface_override_material_count() > 0:
			mat = mi.get_surface_override_material(0)
		out.append([mi.mesh, xf, mat])
	inst.free()
	return out


func _build_gameplay() -> void:
	var gp := _group(_root, "Gameplay")

	var spawn := Marker3D.new()
	spawn.name = "SpawnPoint"
	spawn.position = L.SPAWN
	_add(gp, spawn)

	var hud := CanvasLayer.new()
	hud.name = "HUD"
	hud.set_script(load(S_HUD))
	_add(_root, hud)

	var player: Node3D = (load(PLAYER_SCENE) as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	player.name = "Player"
	player.position = spawn.position
	player.set("max_health", 20)
	_add(_root, player)

	_root.set("player", player)
	_root.set("spawn_point", spawn)


# =====================================================================
# 5. Xuất ảnh chẩn đoán Top-Down 2D
# =====================================================================

func _export_diagnostic_png() -> void:
	var img := Image.create(_fw, _fd, false, Image.FORMAT_RGBA8)
	var col_sand := Color(0.92, 0.82, 0.55)
	var col_dirt := Color(0.68, 0.44, 0.28)
	var col_paving := Color(0.80, 0.74, 0.65)
	var col_wet := Color(0.55, 0.45, 0.35)
	var col_water := Color(0.22, 0.65, 0.88)
	var col_stair := Color(0.95, 0.62, 0.22)
	var col_void := Color(0.12, 0.12, 0.14)

	for j in _fd:
		for i in _fw:
			var k := j * _fw + i
			var kind := _fk[k]
			var c: Color

			if kind == K_VOID:
				c = col_void
			elif kind == K_WATER:
				c = col_water
			elif kind == K_STAIR:
				c = col_stair
			else:
				var dirt := _fdirt[k]
				var paving := _fpaving[k]
				c = col_sand
				if dirt > 0.1:
					c = c.lerp(col_dirt, clampf(dirt, 0.0, 1.0))
				if paving > 0.1:
					c = c.lerp(col_paving, clampf(paving, 0.0, 1.0))

				# Đổ bóng độ cao
				var shade := 0.65 + 0.35 * clampf((_fy[k] - 1.0) / 14.0, 0.0, 1.0)
				c = Color(c.r * shade, c.g * shade, c.b * shade, 1.0)

			img.set_pixel(i, j, c)

	# Vẽ hố Quiz 1 và Quiz 2
	_draw_rect_outline_on_img(img, L.QUIZ1_PIT, Color(0.1, 0.85, 1.0))
	_draw_rect_outline_on_img(img, L.QUIZ2_PIT, Color(0.1, 0.85, 1.0))

	# Vẽ vị trí Kim Tự Tháp
	_draw_rect_outline_on_img(img, Rect2(98, -21, 32, 34), Color(1.0, 0.85, 0.1))

	# Điểm xuất phát
	var sp_i := clampi(roundi((L.SPAWN.x - L.OX) / L.FS), 0, _fw - 1)
	var sp_j := clampi(roundi((L.SPAWN.z - L.OZ) / L.FS), 0, _fd - 1)
	for dj in range(-2, 3):
		for di in range(-2, 3):
			img.set_pixel(clampi(sp_i + di, 0, _fw - 1), clampi(sp_j + dj, 0, _fd - 1), Color(0.1, 1.0, 0.2))

	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DEBUG_PNG_PATH.get_base_dir()))
	var err := img.save_png(DEBUG_PNG_PATH)
	if err == OK:
		print("✓ Đã lưu ảnh chẩn đoán: %s" % DEBUG_PNG_PATH)
	else:
		push_error("Lưu ảnh chẩn đoán thất bại: %s" % error_string(err))


func _draw_rect_outline_on_img(img: Image, rect: Rect2, col: Color) -> void:
	var i0 := clampi(roundi((rect.position.x - L.OX) / L.FS), 0, _fw - 1)
	var i1 := clampi(roundi((rect.end.x - L.OX) / L.FS), 0, _fw - 1)
	var j0 := clampi(roundi((rect.position.y - L.OZ) / L.FS), 0, _fd - 1)
	var j1 := clampi(roundi((rect.end.y - L.OZ) / L.FS), 0, _fd - 1)

	for i in range(i0, i1 + 1):
		img.set_pixel(i, j0, col)
		img.set_pixel(i, j1, col)
	for j in range(j0, j1 + 1):
		img.set_pixel(i0, j, col)
		img.set_pixel(i1, j, col)


# =====================================================================
# 6. Helpers Chung
# =====================================================================

func _group(parent: Node, group_name: String) -> Node3D:
	var g := Node3D.new()
	g.name = group_name
	_add(parent, g)
	return g


func _add(parent: Node, child: Node) -> void:
	parent.add_child(child)
	if parent != _root and _root != null:
		child.owner = _root
	elif parent == _root:
		child.owner = _root


func _v2(arr: Array) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for p in arr:
		out.append(Vector2(p[0], p[1]))
	return out


func _smooth(pts: Array[Vector2], closed: bool, step := 1.5) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var n := pts.size()
	if n < 3 and not closed:
		for i in n - 1:
			var k := maxi(2, int(pts[i].distance_to(pts[i + 1]) / step))
			for j in k:
				out.append(pts[i].lerp(pts[i + 1], float(j) / k))
		out.append(pts[n - 1])
		return out

	var count := n if closed else n - 1
	for i in count:
		var p0: Vector2 = pts[posmod(i - 1, n)] if closed else pts[maxi(i - 1, 0)]
		var p1: Vector2 = pts[i]
		var p2: Vector2 = pts[(i + 1) % n]
		var p3: Vector2 = pts[(i + 2) % n] if closed else pts[mini(i + 2, n - 1)]
		var k := maxi(2, int(p1.distance_to(p2) / step))
		for j in k:
			var t := float(j) / k
			var t2 := t * t
			var t3 := t2 * t
			out.append(0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2
				+ (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3))
	if not closed:
		out.append(pts[n - 1])
	return out


func _rough(poly: Array[Vector2], amp: float, seed_val: int) -> Array[Vector2]:
	var r := RandomNumberGenerator.new()
	r.seed = seed_val
	var ph := [r.randf() * TAU, r.randf() * TAU, r.randf() * TAU]
	var out: Array[Vector2] = []
	var n := poly.size()
	for i in n:
		var a := poly[posmod(i - 1, n)]
		var b := poly[(i + 1) % n]
		var t := (b - a).normalized()
		var nrm := Vector2(-t.y, t.x)
		var s := i * 1.5
		var o := amp * (sin(s * 0.3 + ph[0]) * 0.6 + sin(s * 0.81 + ph[1]) * 0.3 + sin(s * 1.6 + ph[2]) * 0.2)
		out.append(poly[i] + nrm * o)
	return out


func _blob(cx: float, cz: float, rx: float, rz: float, seed_val: int) -> PackedVector2Array:
	var r := RandomNumberGenerator.new()
	r.seed = seed_val * 7919 + 3
	var ph := [r.randf() * TAU, r.randf() * TAU, r.randf() * TAU]
	var out := PackedVector2Array()
	var n := 48
	for i in n:
		var a := TAU * i / n
		var k := 1.0 + 0.11 * (sin(3.0 * a + ph[0]) * 0.6 + sin(5.0 * a + ph[1]) * 0.35 + sin(9.0 * a + ph[2]) * 0.2)
		out.append(Vector2(cx + cos(a) * rx * k, cz + sin(a) * rz * k))
	return out
