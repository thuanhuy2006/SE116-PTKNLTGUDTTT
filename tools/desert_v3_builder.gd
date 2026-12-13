class_name DesertV3Builder
extends RefCounted

## Trình dựng map Sa Mạc V3 hoàn toàn không dùng GridMap (ForestTerrain architecture).
## Dựng địa hình lưới mịn 0.5m (577 × 449 đỉnh), gợn sóng cồn cát tự nhiên, hố Quiz chìm 5.8m,
## hệ thống suối / sông / thác nước / cầu, kiến trúc sa mạc và rải cảnh quan MultiMesh.
##
## File xuất ra:
## - levels/desert/desert_terrain.res (ForestTerrainData nhị phân)
## - levels/desert/desert_decor.scn (MultiMesh batched + Solid scenes)
## - levels/desert/desert.tscn (Scene màn chơi chính)
## - .superpowers/sdd/2026-11-14-desert-region-v3/debug_desert_v3_map.png (Bản đồ chẩn đoán top-down)

const L := preload("res://tools/desert_v3_layout.gd")
const DECOR_BUILDER := preload("res://tools/desert_v3_decor.gd")
const GAMEPLAY_BUILDER := preload("res://tools/desert_v3_gameplay.gd")
const TERRAIN_SCRIPT := preload("res://components/terrain/forest_terrain.gd")
const TERRAIN_DATA_SCRIPT := preload("res://components/terrain/forest_terrain_data.gd")
const DESERT_STAIR_SCRIPT := preload("res://entities/objects/desert/desert_stair.gd")

const OUTPUT := "res://levels/desert/desert.tscn"
const TERRAIN_DATA_PATH := "res://levels/desert/desert_terrain.res"
const DECOR_OUTPUT := "res://levels/desert/desert_decor.scn"
const DEBUG_PNG_PATH := ".superpowers/sdd/2026-11-14-desert-region-v3/debug_desert_v3_map.png"

const TERRAIN_MAT := "res://assets/materials/desert_v3_terrain_material.tres"
const PLAYER_SCENE := "res://entities/player_3d/foxy_3d.tscn"
const S_LEVEL := "res://scripts/level.gd"
const S_CYCLE := "res://scripts/day_night_cylce.gd"
const S_DESERT_AMBIENCE := preload("res://components/desert_ambience.gd")
const S_DESERT_ZONE_FX := preload("res://components/desert_zone_fx.gd")
const S_KILL := preload("res://components/kill_zone.gd")

const FLOW_WATER_SCENE := "res://entities/objects/water/flow_water.tscn"
const FLOW_FALL_SCENE := "res://entities/objects/water/flow_waterfall.tscn"
const LOG_BRIDGE_SCENE := "res://entities/objects/desert/desert_log_bridge.tscn"
const STAIR_SCENE := "res://entities/objects/desert/desert_stair.tscn"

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
var _island_lock := PackedByteArray()
var _cliff_lock := PackedByteArray()
var _ramp := {}
var _tdata: ForestTerrainData
var _root: Node3D

static var _cached_terrain_data: ForestTerrainData


func is_cliff_locked(x: float, z: float) -> bool:
	var i := clampi(roundi((x - L.OX) / L.FS), 0, _fw - 1)
	var j := clampi(roundi((z - L.OZ) / L.FS), 0, _fd - 1)
	var idx := j * _fw + i
	return idx < _cliff_lock.size() and _cliff_lock[idx] == 1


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
	_root.set("restart_on_death", true)
	_root.set("complete_message", "Hoàn thành khu Sa mạc! Hệ sinh thái đã hồi sinh.")

	_build_environment()
	_build_terrain()
	_build_stairs()
	_build_water()
	_build_bridges()
	_build_buildings()
	_build_border_walls()
	_build_gameplay()
	_build_decor()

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

func _build_fine(save_to_disk: bool = true) -> void:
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
	_island_lock.resize(n)
	_island_lock.fill(0)
	_cliff_lock.resize(n)
	_cliff_lock.fill(0)
	_ramp.clear()

	# 1. Đất liền & Dãy đụn cát rìa (seeded trước đường đi & khu vực)
	# Dùng thêm điểm lệch epsilon tránh lỗi ray-casting đúng đỉnh đa giác tạo lỗ thủng K_VOID
	for j in _fd:
		for i in _fw:
			var pos := Vector2(_fx(i), _fz(j))
			if Geometry2D.is_point_in_polygon(pos, _land) or Geometry2D.is_point_in_polygon(pos + Vector2(0.013, 0.017), _land):
				_fk[j * _fw + i] = K_TREE
	for j in range(1, _fd - 1):
		for i in range(1, _fw - 1):
			var k := j * _fw + i
			if _fk[k] != K_VOID:
				continue
			var nb_non_void := 0
			if _fk[k - 1] != K_VOID: nb_non_void += 1
			if _fk[k + 1] != K_VOID: nb_non_void += 1
			if _fk[k - _fw] != K_VOID: nb_non_void += 1
			if _fk[k + _fw] != K_VOID: nb_non_void += 1
			if nb_non_void >= 3:
				_fk[k] = K_TREE
	for rb in L.RIDGE_BLOBS:
		var rpoly := _blob(rb[0], rb[1], rb[2], rb[3], rb[5])
		_seed_ridge_poly(rpoly, rb[4])

	# 2. Các khu vực chính
	for zn in L.ZONES:
		var poly := _blob(zn[2], zn[3], zn[4], zn[5], zn[6])
		_fpoly(poly, K_GROUND, zn[1], 0)

	# Bảo đảm thềm phẳng đủ rộng cho các công trình cao (tránh sụt vách làm lơ lửng puzzle/chime)
	_fill_ground_rect(-32.0, -5.0, -14.0, 9.5, 4, true)    # Thềm Tháp Canh Cổ (h=4, 9.0m) tới sát mép trên cầu thang z=9.5
	_fill_ground_rect(-11.5, -43.0, 18.5, -34.5, 4, false) # Chiếu nghỉ h=4 (9.0m) mở rộng phẳng sang trái nơi đặt Arena 12 sau khi bỏ cầu thang trái
	_fill_ground_rect(-13.5, -56.5, -7.0, -47.0, 3, false) # Đường phẳng h=3 (7.0m) nối đầu cầu Sông Bắc Trên vào chân cầu thang Đông
	_fill_ground_rect(2.5, -59.0, 25.5, -43.0, 5, false)   # Đỉnh cầu thang Đông & Tiền Sảnh Đền Cổ (h=5, 11.0m)
	_fill_ground_rect(-2.0, -79.5, 30.0, -59.5, 6, true)   # Thềm Đền Cổ Sa Thạch mở rộng cho Đền Pylon lớn (h=6, 13.0m)
	_fill_ground_rect(-63.5, 18.0, -27.0, 33.0, 2, false)  # Thềm trên Cồn Cát bên trái cầu thang (h=2, y=5.0m)
	_fill_ground_rect(-27.0, 23.0, -15.5, 33.0, 2, false)  # Thềm trên bên phải cầu thang tới sát vách tường tròn (h=2, y=5.0m)
	_fill_ground_rect(-63.5, 33.0, -11.0, 41.0, 1, false)  # Thềm dưới làm phẳng toàn bộ vùng xanh lá bên phải cầu thang (h=1, y=3.0m)
	_fill_ground_rect(-15.5, 25.0, -11.0, 33.0, 1, false)  # Hành lang thấp sát tường tròn để nối liền vách đá lên trên (h=1, y=3.0m)
	_fill_ground_rect(-76.0, 2.0, -52.0, 8.5, 4, false)    # Lấp liền mạch dải vách CanyonWalls phía Bắc Cổng Làng (h=4, y=9.0m)
	_fill_ground_rect(-63.5, 2.0, -32.5, 9.5, 4, false)    # Đỉnh đồi cát CanyonWalls_S nối phẳng tới mép Tây sân Tháp Canh (h=4, y=9.0m)
	_fill_ground_rect(-63.5, 10.5, -25.8, 18.0, 2, false)  # Hạ nền h=2 sát chân vách z=10.5 tạo vách dốc đứng 4m từ Cổng Làng tới sát cầu thang Tháp Canh
	_fill_ground_rect(-72.0, 18.0, -63.5, 50.0, 1, false)  # Nền phẳng h=1 (3.0m) phía Tây 2 cánh Cổng Làng (chừa sườn dốc mượt z=8.5..18.0)
	_fill_ground_rect(-63.5, 33.0, -45.0, 50.0, 1, false)  # Nền phẳng h=1 (3.0m) phía Đông cánh Nam Cổng Làng tới bờ sông
	_fill_ground_rect(-76.0, 56.0, -38.0, 84.0, 1, false)  # Nền tự nhiên h=1 (3.0m) bao quanh đồi Secret 01 tách biệt
	_fill_ground_rect(-53.0, 64.5, -45.0, 75.5, 2, false)  # Thềm phẳng h=2 (5.0m) trước cửa Secret 01 tới đỉnh Stair_0
	_fill_ground_rect(-1.0, -25.5, 23.5, 6.0, 2, false)    # Thềm phẳng h=2 (5.0m) phía Đông SongBac_T2 tới chân vách Cao nguyên Tàn tích
	_fill_ground_rect(-100.0, -68.0, -39.5, -10.0, 0, false) # Đáy Lòng Chảo Tây-Bắc đồng nhất h=0 (y=1.0m)
	_fill_ground_rect(-95.0, -72.0, -75.0, -66.0, 0, false) # Sân tiếp cận cửa Hang Phía Bắc hướng Nam & Bánh Xe Nước (h=0, y=1.0m)
	_fill_ground_rect(-39.5, -36.0, -32.5, -10.0, 0, false)  # Hành lang lối vào Đông-Nam Lòng Chảo h=0 (y=1.0m) tới chân thang x=-32.5
	_fill_ground_rect(-24.2, -20.8, -18.5, -13.0, 2, false)  # Chiếu nghỉ phẳng h=2 (y=5.0m) góc chữ L nối chân thang dọc (-13.2) với đầu thang ngang (-24.2)
	_fill_ground_rect(-45.5, -64.0, -34.0, -56.0, 3, false)  # Thềm vách đá Đông-Bắc (h=3, y=7.0m) đỡ suối nguồn máng nước tới x=-45.5
	_fill_ground_rect(-32.8, -50.0, -21.0, -40.0, 3, false)  # Chiếu nghỉ đỉnh cầu thang Đông-Bắc nối phẳng Bridge_SongBac_Upper (h=3, y=7.0m) & ôm gọn vai trên cầu thang

	# 3. Đường mòn (đã chia tách theo từng bậc cao độ)
	for p in L.PATHS:
		var pts: PackedVector2Array = paths[p[0]]
		var is_paving: bool = (p[4] == "paving")
		_fline(pts, p[2], K_GROUND, p[1], 0, is_paving)

	# Bảo đảm nền h=3 phẳng cho hố Quiz & móng Kim Tự Tháp 3x với viền Thềm hữu cơ (tránh tràn xuống Quảng Trường h=2)
	_fill_ground_rect(L.QUIZ1_PIT.position.x - 1.5, L.QUIZ1_PIT.position.y - 1.5, L.QUIZ1_PIT.end.x + 1.5, L.QUIZ1_PIT.end.y + 1.5, 3, true)
	_fill_ground_rect(L.QUIZ2_PIT.position.x - 1.5, L.QUIZ2_PIT.position.y - 1.5, L.QUIZ2_PIT.end.x + 1.5, L.QUIZ2_PIT.end.y + 1.5, 3, true)
	_fill_ground_rect(92.0, -45.0, 202.0, 34.5, 3, false)
	_fill_ground_rect(98.0, 36.5, 123.0, 54.0, 2, false)

	# Đánh dấu gạch lát paving hữu cơ cho các khu trung tâm kiến trúc
	_mark_splat_blob(-78, 36, 12, 10, 102, true) # Làng
	_mark_splat_blob(14, -68, 17, 11, 412, true) # Đền Cổ
	_mark_splat_blob(42, -4, 17, 17, 501, true)  # Cao Nguyên Tàn Tích
	_mark_splat_blob(92, -4, 42, 32, 503, true)  # Thềm Kim Tự Tháp - Trung tâm
	_mark_splat_blob(156, -4, 48, 42, 507, true) # Thềm Kim Tự Tháp 3x - Phía Đông
	_mark_splat_blob(74, -26, 20, 19, 505, true) # Thềm Kim Tự Tháp - Cánh Quiz 1
	_mark_splat_blob(74, 18, 20, 19, 506, true)  # Thềm Kim Tự Tháp - Cánh Quiz 2
	_mark_splat_blob(-61.5, 70.0, 5.5, 4.2, 106, true) # Gạch lát sa thạch cổ trong hốc Secret 01

	# Đánh dấu đất nứt dirt cho Trại cướp & hẻm nối
	_mark_splat_blob(64, 56, 15, 13, 303, false) # Trại cướp
	_mark_splat_blob(-51.0, 70.0, 6.5, 4.5, 112, false) # Đất nứt tại thềm trước và cửa Secret 01
	_mark_splat_blob(42.5, 23.5, 5.0, 3.8, 309, false) # Đất nứt chân cầu thang Ốc Đảo -> Cao nguyên Tàn tích
	_mark_splat_blob(8.0, -12.5, 5.2, 4.5, 209, false) # Đất nứt sân trung tâm phía Đông SongBac_T2

	# 4. Nước (suối, sông, hồ)
	for w in L.WATERS:
		var pts: PackedVector2Array = waters[w[0]]
		_fwater_line(pts, w[3], w[1], w[2])

	# Lòng phễu thu hẹp nối từ SongBac_AqueductFeed (-42.0) vào miệng AqueductSluiceGate (-45.5), khóa bờ h=3 ôm sát vách phễu
	var f_i0 := maxi(0, floori((-45.5 - L.OX) / L.FS))
	var f_i1 := mini(_fw - 1, ceili((-42.0 - L.OX) / L.FS))
	var f_j0 := maxi(0, floori((-64.0 - L.OZ) / L.FS))
	var f_j1 := mini(_fd - 1, ceili((-56.0 - L.OZ) / L.FS))
	for j in range(f_j0, f_j1 + 1):
		var pz := _fz(j)
		var dz := absf(pz - (-60.0))
		if dz > 4.0:
			continue
		for i in range(f_i0, f_i1 + 1):
			var px := _fx(i)
			if px < -45.5 or px > -42.0:
				continue
			var k := j * _fw + i
			if _fk[k] == K_VOID:
				continue
			var ft := clampf((px - (-45.5)) / 3.5, 0.0, 1.0)
			var half_w := lerpf(0.62, 1.60, ft)
			if dz <= half_w:
				_fk[k] = K_WATER
				_fl[k] = 2
				_fb[k] = 3
			else:
				_fk[k] = K_GROUND
				_fl[k] = 3
				_fb[k] = 0

	for lk in L.LAKES:
		var poly: PackedVector2Array = waters[lk[0]]
		_fpoly(poly, K_WATER, lk[1], lk[2])

	# Bảo đảm vành đai bờ hồ 5.5m đủ cao >= bank_h (chống hở mép Tây Ao Làng)
	_ensure_lake_banks()
	_ensure_waterfall_banks()
	# Giữ thềm h=4 (y=9.0m) bên trái chiếu nghỉ phẳng tuyệt đối tới x=-8.2 (không bị hành lang bờ sông SongBac_T3 hạ xuống h=3)
	_fill_ground_rect(-8.2, -42.5, 18.5, -35.0, 4, false)
	# 12/2026: đền Tháp Canh kéo dài ra tới mép sông (h=4) – bỏ dải bờ sông h=2 bên hông (hẻm cũ) từ z -5 tới mép
	# lối nhỏ xuống cầu đá ngầm (z -1.3); chỉ đổi ô đất, giữ nguyên ô nước
	_fill_land_rect(-14.6, -5.0, -4.0, -1.3, 4)

	# 4b. Đảo giữa hồ (SAU LAKES để không bị K_WATER đè mất)
	_build_islands()

	# 4c. Vách đá 3 mặt (anti-bypass cliff_lock) bao quanh 4 Secret Zones
	_build_enclosures()

	# 4d. Vách cồn cát chặn lối tắt (BARRIERS): ô đất → cồn cát rìa h=5, nối rìa ngoài nên có tường vô hình bao quanh
	_build_barriers()

	# 5. Bậc thang sa mạc (Tạo chiếu nghỉ 2 đầu & dốc tuyến tính để Foxy leo mượt mà)
	for s in L.STAIRS:
		_stair_band(s)
	for j in _fd:
		var pz := _fz(j)
		if pz < 1.0 or pz > 38.0:
			continue
		for i in _fw:
			var px := _fx(i)
			if px < 6.0 or px > 60.5:
				continue
			if px <= 6.0 + (pz - 11.5) * 0.4:
				continue
			if px < 45.5 and pz > 28.0:
				continue
			var k := j * _fw + i
			if _fk[k] == K_VOID or _fk[k] == K_WATER or _cliff_lock[k] == 1:
				continue
			var z_cliff := 10.0
			if px < 18.0:
				z_cliff = lerpf(11.5, 6.4, clampf((px - 8.0) / 10.0, 0.0, 1.0))
			elif px < 24.0:
				z_cliff = 6.4
			elif px < 28.0:
				z_cliff = lerpf(6.4, 8.5, (px - 24.0) / 4.0)
			elif px < 39.0:
				z_cliff = lerpf(8.5, 10.0, (px - 28.0) / 11.0)
			elif px <= 45.5:
				z_cliff = 10.0
			else:
				z_cliff = lerpf(10.0, 35.0, clampf((px - 45.5) / 14.5, 0.0, 1.0))
			_fk[k] = K_GROUND
			_fb[k] = 0
			if pz <= z_cliff:
				_fl[k] = 2 if px < 24.0 else 3
				if px > 45.5:
					_fpaving[k] = 1.0
			else:
				_fl[k] = 1
	# Tạo vách đá Đông thẳng dọc x = 24.0 (z in [-18.0, 6.4]) quanh cầu thang Ngã Tư -> Cao nguyên Tàn tích
	var east_j0 := maxi(0, floori((-18.0 - L.OZ) / L.FS))
	var east_j1 := mini(_fd - 1, ceili((6.4 - L.OZ) / L.FS))
	var east_i0 := maxi(0, floori((14.0 - L.OX) / L.FS))
	var east_i1 := mini(_fw - 1, ceili((26.5 - L.OX) / L.FS))
	for j in range(east_j0, east_j1 + 1):
		var pz := _fz(j)
		if pz < -18.0 or pz > 6.4:
			continue
		for i in range(east_i0, east_i1 + 1):
			var px := _fx(i)
			if px < 14.0 or px > 26.5:
				continue
			var k := j * _fw + i
			if _fk[k] == K_VOID or _fk[k] == K_WATER or _cliff_lock[k] == 1:
				continue
			_fk[k] = K_GROUND
			_fb[k] = 0
			if px < 24.0:
				_fl[k] = 2
				_fpaving[k] = 0.0
			else:
				_fl[k] = 3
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

	# 7b. Áp dụng chiều cao chính xác vách hốc ẩn & chuyển tiếp mượt 6m bên ngoài
	_apply_enclosure_heights_and_transitions()

	# 8. Sóng cồn cát tự nhiên (Dune Waves) & làm mượt viền núi cát K_TREE
	_apply_dune_waves()
	_smooth_outer_tree_dunes()

	# 8a. Dựng 2 cánh vách đồi đá Cổng Làng sau khi làm mượt sườn dốc xung quanh
	_build_village_gate_pass(true)

	# 8b. Giữ mép bờ hồ 5.5m không bị wind_noise làm tụt dưới mặt nước
	_clamp_lake_banks()

	# 9. Đào phẳng hố Quiz 1 và Quiz 2 chính xác tại y = 5.8m (sau cùng để mép cầu thang khớp tuyệt đối)
	_apply_recess_pits()

	# 9b. Phủ 100% đất nâu (dirt) đồng nhất cho toàn bộ đáy Vùng Trũng Tây-Bắc (h = 0, _fy <= 2.6m)
	var nb_i0 := maxi(0, floori((-110.0 - L.OX) / L.FS))
	var nb_i1 := mini(_fw - 1, ceili((-25.0 - L.OX) / L.FS))
	var nb_j0 := maxi(0, floori((-85.0 - L.OZ) / L.FS))
	var nb_j1 := mini(_fd - 1, ceili((-4.0 - L.OZ) / L.FS))
	for j in range(nb_j0, nb_j1 + 1):
		for i in range(nb_i0, nb_i1 + 1):
			var k := j * _fw + i
			if _fk[k] != K_VOID and _fy[k] <= 2.6:
				_fdirt[k] = 1.0
				_fpaving[k] = 0.0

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
	_cached_terrain_data = _tdata

	if save_to_disk:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(TERRAIN_DATA_PATH.get_base_dir()))
		var save_err := ResourceSaver.save(_tdata, TERRAIN_DATA_PATH)
		if save_err != OK:
			push_error("Lưu ForestTerrainData thất bại: %s" % error_string(save_err))
		else:
			print("✓ Đã lưu ForestTerrainData: %s (%d đỉnh)" % [TERRAIN_DATA_PATH, n])


func _build_islands() -> void:
	for isl in L.ISLANDS:
		var h: int = int(isl[1])
		var cx: float = float(isl[2])
		var cz: float = float(isl[3])
		var rx: float = float(isl[4])
		var rz: float = float(isl[5])
		var seed_val: int = int(isl[6])
		var poly := _blob(cx, cz, rx, rz, seed_val)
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
					_fk[k] = K_GROUND
					_fl[k] = h
					_fb[k] = 0
					_island_lock[k] = 1
					_fdirt[k] = 0.0
					_fpaving[k] = 0.0


func _dist_to_rect(p: Vector2, lo: Vector2, hi: Vector2) -> float:
	var dx := maxf(maxf(lo.x - p.x, p.x - hi.x), 0.0)
	var dz := maxf(maxf(lo.y - p.y, p.y - hi.y), 0.0)
	return sqrt(dx * dx + dz * dz)


func _lake_bounds(lk_name: String) -> Array[Vector2]:
	var poly: PackedVector2Array = waters[lk_name]
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for v in poly:
		lo = lo.min(v)
		hi = hi.max(v)
	return [lo, hi]


func _ensure_lake_banks() -> void:
	for lk in L.LAKES:
		var bounds := _lake_bounds(String(lk[0]))
		var lo: Vector2 = bounds[0]
		var hi: Vector2 = bounds[1]
		var bank_h: int = int(lk[2])
		var i_min := maxi(0, floori((lo.x - 6.0 - L.OX) / L.FS))
		var i_max := mini(_fw - 1, ceili((hi.x + 6.0 - L.OX) / L.FS))
		var j_min := maxi(0, floori((lo.y - 6.0 - L.OZ) / L.FS))
		var j_max := mini(_fd - 1, ceili((hi.y + 6.0 - L.OZ) / L.FS))
		for j in range(j_min, j_max + 1):
			for i in range(i_min, i_max + 1):
				var k := j * _fw + i
				if _fk[k] == K_VOID or _fk[k] == K_WATER:
					continue
				if _dist_to_rect(Vector2(_fx(i), _fz(j)), lo, hi) <= 5.5:
					_fl[k] = maxi(_fl[k], bank_h)


func _fall_flow_dir(fp: Vector2) -> Vector2:
	for w in L.WATERS:
		var r_pts: PackedVector2Array = waters[w[0]]
		if r_pts.size() >= 2:
			if r_pts[r_pts.size() - 1].distance_to(fp) < 2.5:
				return (r_pts[r_pts.size() - 1] - r_pts[r_pts.size() - 2]).normalized()
			elif r_pts[0].distance_to(fp) < 2.5:
				return (r_pts[1] - r_pts[0]).normalized()
	return Vector2(0.0, 1.0)


func _ensure_waterfall_banks() -> void:
	# Kéo dài hai vai đất tầng trên ôm qua mép cong đầu thác (+0.82m), giữ thẳng mép sông & lấp phẳng các hố bên cạnh theo w_fall
	for f in L.FALLS:
		var f_name := String(f[0])
		var fp := Vector2(float(f[1]), float(f[2]))
		var w_fall := float(f[3])
		var top_bank := int(f[4])
		var flow_dir := _fall_flow_dir(fp)
		var right_dir := Vector2(flow_dir.y, -flow_dir.x)
		var r_chute := w_fall * 0.5 - 0.08
		var r_shoulder := r_chute + 1.6
		var across_max := r_chute + 4.0
		var east_max := r_chute + 6.3
		var is_fall2 := (f_name == "Fall_SongBac_2")
		var pad := (east_max + 0.8) if is_fall2 else (across_max + 0.8)
		var i_min := maxi(0, floori((fp.x - pad - L.OX) / L.FS))
		var i_max := mini(_fw - 1, ceili((fp.x + pad - L.OX) / L.FS))
		var j_min := maxi(0, floori((fp.y - pad - L.OZ) / L.FS))
		var j_max := mini(_fd - 1, ceili((fp.y + pad - L.OZ) / L.FS))
		for j in range(j_min, j_max + 1):
			for i in range(i_min, i_max + 1):
				var k := j * _fw + i
				if _fk[k] == K_VOID or _cliff_lock[k] == 1:
					continue
				var px := _fx(i)
				var pz := _fz(j)
				if is_fall2 and px > fp.x + east_max:
					continue
				var d := Vector2(px, pz) - fp
				var along := d.dot(flow_dir)
				var across_signed := d.dot(right_dir)
				var across := absf(across_signed)
				if across < r_chute or along < -5.5:
					continue
				var along_max := -INF
				if is_fall2 and across_signed > 0.0 and across_signed <= east_max:
					var t_east := clampf((across_signed - r_chute) / maxf(east_max - r_chute - 0.6, 0.5), 0.0, 1.0)
					along_max = lerpf(0.82, 3.35, t_east)
				elif across <= across_max:
					var along_tail := -0.2 if is_fall2 else 0.0
					along_max = 0.82 if across <= r_shoulder else lerpf(0.82, along_tail, smoothstep(r_shoulder, across_max, across))
				if along <= along_max:
					_fl[k] = top_bank if _fk[k] == K_TREE else maxi(_fl[k], top_bank)
					_fk[k] = K_GROUND
					_fb[k] = top_bank


func _clamp_lake_banks() -> void:
	for lk in L.LAKES:
		var bounds := _lake_bounds(String(lk[0]))
		var lo: Vector2 = bounds[0]
		var hi: Vector2 = bounds[1]
		var bank_y: float = _y(int(lk[2]))
		var i_min := maxi(0, floori((lo.x - 8.0 - L.OX) / L.FS))
		var i_max := mini(_fw - 1, ceili((hi.x + 8.0 - L.OX) / L.FS))
		var j_min := maxi(0, floori((lo.y - 8.0 - L.OZ) / L.FS))
		var j_max := mini(_fd - 1, ceili((hi.y + 8.0 - L.OZ) / L.FS))
		for j in range(j_min, j_max + 1):
			for i in range(i_min, i_max + 1):
				var k := j * _fw + i
				if _fk[k] == K_VOID or _fk[k] == K_WATER or _fk[k] == K_STAIR:
					continue
				var d := _dist_to_rect(Vector2(_fx(i), _fz(j)), lo, hi)
				if d <= 5.5:
					_fy[k] = maxf(_fy[k], bank_y)
				elif d <= 7.5:
					var target_y := lerpf(bank_y, _fy[k], smoothstep(5.5, 7.5, d))
					_fy[k] = maxf(_fy[k], target_y)


func _mouth_dir_vec(dir_str: String) -> Vector2:
	match dir_str:
		"N": return Vector2(0.0, -1.0)
		"S": return Vector2(0.0, 1.0)
		"E": return Vector2(1.0, 0.0)
		"W": return Vector2(-1.0, 0.0)
	return Vector2.ZERO


func _enclosure_dist(rel: Vector2, rx: float, rz: float, seed_f: float) -> float:
	var nx: float = absf(rel.x) / maxf(1.0, rx)
	var nz: float = absf(rel.y) / maxf(1.0, rz)
	var r_lp: float = pow(pow(nx, 2.4) + pow(nz, 2.4), 1.0 / 2.4)
	var ref_r: float = minf(rx, rz)
	var d_rect: float = (r_lp - 1.0) * ref_r
	if d_rect <= 0.0:
		return d_rect
	# Gợn sóng hữu cơ nhẹ trên vách ngoài để phá góc cạnh hộp chữ nhật
	var ang: float = atan2(rel.y, rel.x)
	var w_amp: float = clampf(d_rect, 0.0, 1.0) * 0.35
	var wobble: float = (sin(ang * 3.0 + seed_f) * 0.65 + sin(ang * 5.0 + seed_f * 1.7) * 0.35) * w_amp
	return maxf(0.001, d_rect + wobble)


func _enclosure_wall_y(dir_str: String, rz: float, rel: Vector2, floor_h: float, wall_h: float, enc_id: String = "") -> float:
	if wall_h <= floor_h + 4.5:
		if dir_str != "S" and rel.y > rz * 0.35:
			return lerpf(wall_h, wall_h - 0.4, smoothstep(rz * 0.35, rz * 0.9, rel.y))
		return wall_h
	# Hạ thấp vách phía Nam (trừ khu mở cửa về Nam và Hang Phía Bắc giữ vách Nam cao chắn đạn)
	if dir_str != "S" and rel.y > rz * 0.2:
		if enc_id == "AqueductNorthCave":
			return lerpf(wall_h, floor_h + 5.0, smoothstep(rz * 0.2, rz * 0.85, rel.y))
		return lerpf(wall_h, floor_h + 2.2, smoothstep(rz * 0.2, rz * 0.85, rel.y))
	return wall_h


func _is_near_stair_landing(p: Vector2) -> bool:
	for s in L.STAIRS:
		var sx0: float = float(s[0])
		var sz0: float = float(s[1])
		var sx1: float = float(s[2])
		var sz1: float = float(s[3])
		var dir: String = String(s[4])
		var pad_x: float = 3.0 if (dir == "E" or dir == "W") else 0.5
		var pad_z: float = 3.0 if (dir == "N" or dir == "S") else 0.5
		if p.x >= sx0 - pad_x and p.x <= sx1 + pad_x and p.y >= sz0 - pad_z and p.y <= sz1 + pad_z:
			return true
	return false


func _build_enclosures() -> void:
	# 1. 4 Secret Zones (vách đá bo tròn superellipse + 1 cửa hẹp)
	for enc_idx in L.ENCLOSURES.size():
		var enc: Dictionary = L.ENCLOSURES[enc_idx]
		var enc_id: String = String(enc["id"])
		var fc: Vector2 = enc["floor_center"]
		var rx: float = float(enc["inner_rx"])
		var rz: float = float(enc["inner_rz"])
		var thick: float = float(enc["wall_thick"])
		var h_floor: int = int(enc["h_floor"])
		var h_wall: int = int(enc["h_wall"])
		var floor_h: float = _y(h_floor)
		var wall_h: float = _y(h_wall)
		var dir_str: String = String(enc["mouth_dir"])
		var mc: Vector2 = enc["mouth_center"]
		var m_hw: float = float(enc["mouth_width"]) * 0.5
		var seed_f: float = float(enc_idx) * 2.1 + 0.7

		var m_dir := _mouth_dir_vec(dir_str)
		var m_perp := Vector2(-m_dir.y, m_dir.x)

		var x0 := minf(fc.x - rx - thick - 2.0, mc.x - m_hw - thick) - 1.5
		var x1 := maxf(fc.x + rx + thick + 2.0, mc.x + m_hw + thick) + 1.5
		var z0 := minf(fc.y - rz - thick - 2.0, mc.y - m_hw - thick) - 1.5
		var z1 := maxf(fc.y + rz + thick + 2.0, mc.y + m_hw + thick) + 1.5

		var i_min := maxi(0, floori((x0 - L.OX) / L.FS))
		var i_max := mini(_fw - 1, ceili((x1 - L.OX) / L.FS))
		var j_min := maxi(0, floori((z0 - L.OZ) / L.FS))
		var j_max := mini(_fd - 1, ceili((z1 - L.OZ) / L.FS))

		var outer_front_lim: float = (mc - fc).dot(m_dir) + thick + 1.0
		for j in range(j_min, j_max + 1):
			for i in range(i_min, i_max + 1):
				var k := j * _fw + i
				if _fk[k] == K_VOID:
					continue
				var p := Vector2(_fx(i), _fz(j))
				var rel := p - fc
				var along: float = rel.dot(m_dir)
				var lat: float = absf((p - mc).dot(m_perp))
				var d_eff: float = _enclosure_dist(rel, rx, rz, seed_f)

				var in_mouth: bool = (along >= 0.0 and along <= outer_front_lim and lat <= m_hw)
				var in_inner: bool = (d_eff <= 0.0)
				var in_outer: bool = (d_eff > 0.0 and d_eff <= thick)

				if in_mouth:
					if _fk[k] == K_WATER:
						continue
					_fk[k] = K_GROUND
					_fl[k] = h_floor
					_fb[k] = 0
					_island_lock[k] = 1
					_cliff_lock[k] = 0
				elif in_inner:
					_fk[k] = K_GROUND
					_fl[k] = h_floor
					_fb[k] = 0
					_island_lock[k] = 1
					_cliff_lock[k] = 0
				elif in_outer:
					if enc_id == "Secret03_GunLakeTargetIsland" and _fk[k] == K_WATER and p.y > -71.5:
						continue
					var eff_wall_h := _enclosure_wall_y(dir_str, rz, rel, floor_h, wall_h, enc_id)
					if enc_id == "Secret01_HammerCliffGrotto" or enc_id == "AqueductNorthCave":
						_fk[k] = K_GROUND
						_fl[k] = roundi(L.h_from_y(eff_wall_h))
						_fb[k] = 0
						_ridge_seed[k] = 0
						_cliff_lock[k] = 1
						_island_lock[k] = 0
						_fdirt[k] = 0.0
						_fpaving[k] = 0.0
					else:
						_fk[k] = K_TREE
						_fl[k] = roundi(L.h_from_y(eff_wall_h))
						_fb[k] = 0
						_ridge_seed[k] = 1
						_cliff_lock[k] = 1 if d_eff <= thick * 0.75 else 0
						_island_lock[k] = 0
						_fdirt[k] = 0.0
						_fpaving[k] = 0.0


func _apply_enclosure_heights_and_transitions() -> void:
	var orig_fy := PackedFloat32Array(_fy)
	const SKIRT := 6.0

	# 1. 4 Secret Zones: gán độ cao mét chính xác cho vách + chuyển tiếp mượt ra xung quanh
	for enc_idx in L.ENCLOSURES.size():
		var enc: Dictionary = L.ENCLOSURES[enc_idx]
		var enc_id: String = String(enc["id"])
		var is_steep_cave := (enc_id == "Secret01_HammerCliffGrotto" or enc_id == "AqueductNorthCave")
		var enc_skirt: float = 1.5 if is_steep_cave else SKIRT
		var fc: Vector2 = enc["floor_center"]
		var rx: float = float(enc["inner_rx"])
		var rz: float = float(enc["inner_rz"])
		var thick: float = float(enc["wall_thick"])
		var floor_h: float = _y(int(enc["h_floor"]))
		var wall_h: float = _y(int(enc["h_wall"]))
		var dir_str: String = String(enc["mouth_dir"])
		var mc: Vector2 = enc["mouth_center"]
		var m_hw: float = float(enc["mouth_width"]) * 0.5
		var seed_f: float = float(enc_idx) * 2.1 + 0.7
		var m_dir := _mouth_dir_vec(dir_str)
		var m_perp := Vector2(-m_dir.y, m_dir.x)
		var outer_front_lim: float = (mc - fc).dot(m_dir) + thick + 1.0

		var x0 := minf(fc.x - rx - thick - enc_skirt, mc.x - m_hw - thick - enc_skirt) - 2.0
		var x1 := maxf(fc.x + rx + thick + enc_skirt, mc.x + m_hw + thick + enc_skirt) + 2.0
		var z0 := minf(fc.y - rz - thick - enc_skirt, mc.y - m_hw - thick - enc_skirt) - 2.0
		var z1 := maxf(fc.y + rz + thick + enc_skirt, mc.y + m_hw + thick + enc_skirt) + 2.0

		var i_min := maxi(0, floori((x0 - L.OX) / L.FS))
		var i_max := mini(_fw - 1, ceili((x1 - L.OX) / L.FS))
		var j_min := maxi(0, floori((z0 - L.OZ) / L.FS))
		var j_max := mini(_fd - 1, ceili((z1 - L.OZ) / L.FS))

		for j in range(j_min, j_max + 1):
			for i in range(i_min, i_max + 1):
				var k := j * _fw + i
				if _fk[k] == K_VOID or _fk[k] == K_WATER or _fk[k] == K_STAIR or _island_lock[k] == 1:
					continue
				var p := Vector2(_fx(i), _fz(j))
				if enc_id == "Secret03_GunLakeTargetIsland" and p.y > -71.5 and _fk[k] == K_WATER:
					continue
				var rel := p - fc
				var along: float = rel.dot(m_dir)
				var lat: float = absf((p - mc).dot(m_perp))
				if along >= 0.0 and along <= outer_front_lim + enc_skirt + 1.0 and lat <= m_hw + 0.35:
					continue
				var d_eff: float = _enclosure_dist(rel, rx, rz, seed_f)
				if d_eff <= 0.0 or d_eff > thick + enc_skirt:
					continue
				var eff_wall_h := _enclosure_wall_y(dir_str, rz, rel, floor_h, wall_h, enc_id)
				if d_eff <= thick:
					_fy[k] = eff_wall_h
					if is_steep_cave:
						_cliff_lock[k] = 1
						_fdirt[k] = 0.0
						_fpaving[k] = 0.0
				else:
					if enc_id == "Secret03_GunLakeTargetIsland" and p.y > -71.5:
						continue
					if L.is_near_path(p.x, p.y, 0.25) or _is_near_stair_landing(p):
						continue
					if is_steep_cave:
						_cliff_lock[k] = 1
						_fdirt[k] = 0.0
						_fpaving[k] = 0.0
						_fy[k] = lerpf(eff_wall_h, orig_fy[k], clampf((d_eff - thick) / enc_skirt, 0.0, 1.0))
					else:
						_fy[k] = lerpf(eff_wall_h, orig_fy[k], smoothstep(0.0, SKIRT, d_eff - thick))


## Dựng 2 cánh vách đồi đá tự nhiên nối khít hai bên Cổng Tháp Làng (-63.5, 36.0) để chặn đi vòng:
## pass=false đánh dấu cliff_lock + xóa splat trước bước stair/flood-fill; pass=true áp độ cao mét + sườn dốc SKIRT.
func _build_village_gate_pass(apply_heights: bool) -> void:
	const GATE_X := -63.5
	const HALF_CORE_X := 1.5
	const SKIRT := 1.5
	const NORTH_Z0 := 6.0
	const NORTH_Z1 := 32.0
	const SOUTH_Z0 := 40.0
	const SOUTH_Z1 := 50.0
	var wall_h := _y(5) # 11.0m đồng bộ chiều cao cả 2 cánh Bắc và Nam
	var target_l := 5

	var x0 := GATE_X - HALF_CORE_X - SKIRT
	var x1 := GATE_X + HALF_CORE_X + SKIRT
	var z0 := NORTH_Z0 - SKIRT
	var z1 := SOUTH_Z1 + 1.0
	var i_min := maxi(0, floori((x0 - L.OX) / L.FS))
	var i_max := mini(_fw - 1, ceili((x1 - L.OX) / L.FS))
	var j_min := maxi(0, floori((z0 - L.OZ) / L.FS))
	var j_max := mini(_fd - 1, ceili((z1 - L.OZ) / L.FS))

	var orig_fy := PackedFloat32Array(_fy) if apply_heights else PackedFloat32Array()

	for j in range(j_min, j_max + 1):
		for i in range(i_min, i_max + 1):
			var k := j * _fw + i
			if _fk[k] == K_VOID or _fk[k] == K_WATER or _fk[k] == K_STAIR or _island_lock[k] == 1:
				continue
			var px := _fx(i)
			var pz := _fz(j)
			# Luôn giữ thông thoáng lòng cổng vòm (z in 33.5..38.5)
			if pz >= 33.5 and pz <= 38.5:
				continue

			var is_north := pz <= 36.0
			var wz0 := NORTH_Z0 if is_north else SOUTH_Z0
			var wz1 := NORTH_Z1 if is_north else SOUTH_Z1

			var dx := maxf(0.0, absf(px - GATE_X) - HALF_CORE_X)
			var dz := 0.0
			if pz < wz0:
				dz = wz0 - pz
			elif pz > wz1:
				dz = pz - wz1
			var d := dx + dz

			if not apply_heights:
				if d <= SKIRT + 1.01:
					_fk[k] = K_GROUND
					_cliff_lock[k] = 1
					_fdirt[k] = 0.0
					_fpaving[k] = 0.0
			else:
				if d <= 0.01:
					_fk[k] = K_GROUND
					_fl[k] = target_l
					_fy[k] = wall_h
					_cliff_lock[k] = 1
					_fdirt[k] = 0.0
					_fpaving[k] = 0.0
				elif d <= SKIRT + 0.01:
					_fk[k] = K_GROUND
					var t := clampf(d / SKIRT, 0.0, 1.0)
					_fy[k] = maxf(orig_fy[k], lerpf(wall_h, orig_fy[k], t))
					_cliff_lock[k] = 1
					_fdirt[k] = 0.0
					_fpaving[k] = 0.0
				elif d <= SKIRT + 1.01:
					_cliff_lock[k] = 1
					_fdirt[k] = 0.0
					_fpaving[k] = 0.0


func _stair_band(s: Array) -> void:
	# Bỏ qua cầu thang xuống hố Quiz (dùng tọa độ y thực, xử lý riêng bởi _carve_pit_flat)
	if typeof(s[5]) == TYPE_FLOAT or typeof(s[6]) == TYPE_FLOAT:
		return
	var low_l: int = int(s[5])
	var high_l: int = int(s[6])
	if low_l == high_l:
		return

	var x0: float = float(s[0])
	var z0: float = float(s[1])
	var x1: float = float(s[2])
	var z1: float = float(s[3])
	var dir: String = String(s[4])
	var margin := 0.5
	var landing := 3.5

	var bx0 := x0 - margin - (landing if (dir == "E" or dir == "W") else 0.0)
	var bx1 := x1 + margin + (landing if (dir == "E" or dir == "W") else 0.0)
	var bz0 := z0 - margin - (landing if (dir == "N" or dir == "S") else 0.0)
	var bz1 := z1 + margin + (landing if (dir == "N" or dir == "S") else 0.0)

	var i_min := maxi(0, floori((bx0 - L.OX) / L.FS))
	var i_max := mini(_fw - 1, ceili((bx1 - L.OX) / L.FS))
	var j_min := maxi(0, floori((bz0 - L.OZ) / L.FS))
	var j_max := mini(_fd - 1, ceili((bz1 - L.OZ) / L.FS))

	for j in range(j_min, j_max + 1):
		for i in range(i_min, i_max + 1):
			var k := j * _fw + i
			if _fk[k] == K_VOID or _fk[k] == K_WATER or _fk[k] == K_STAIR or _cliff_lock[k] == 1:
				continue
			var px := _fx(i)
			var pz := _fz(j)

			if dir == "N" or dir == "S":
				if px < x0 - margin or px > x1 + margin:
					continue
				var low_z := z1 if dir == "N" else z0
				var high_z := z0 if dir == "N" else z1
				var step_dir := -1.0 if dir == "N" else 1.0
				var d_low := (pz - low_z) * step_dir
				var d_high := (pz - high_z) * step_dir
				if d_low < 0.0 and d_low >= -landing:
					_fk[k] = K_GROUND
					_fl[k] = low_l
				elif d_high > 0.0 and d_high <= landing:
					_fk[k] = K_GROUND
					_fl[k] = high_l
			else:
				if pz < z0 - margin or pz > z1 + margin:
					continue
				var low_x := x0 if dir == "E" else x1
				var high_x := x1 if dir == "E" else x0
				var step_dir := 1.0 if dir == "E" else -1.0
				var d_low := (px - low_x) * step_dir
				var d_high := (px - high_x) * step_dir
				if d_low < 0.0 and d_low >= -landing:
					_fk[k] = K_GROUND
					_fl[k] = low_l
				elif d_high > 0.0 and d_high <= landing:
					_fk[k] = K_GROUND
					_fl[k] = high_l


func _apply_stair_ramp(s: Array) -> void:
	var x0: float = s[0]
	var z0: float = s[1]
	var x1: float = s[2]
	var z1: float = s[3]
	var dir: String = s[4]
	var is_pit_stair: bool = (typeof(s[5]) == TYPE_FLOAT or typeof(s[6]) == TYPE_FLOAT)
	var y_low: float = s[5] if typeof(s[5]) == TYPE_FLOAT else _y(s[5])
	var y_high: float = s[6] if typeof(s[6]) == TYPE_FLOAT else _y(s[6])
	if absf(y_high - y_low) < 0.05:
		return

	# Mở rộng nhẹ sang hai bên (0.4m) dưới thành vịn để địa hình dưới dầm thang dốc mượt, không gờ sắc
	var side_pad := 0.0 if is_pit_stair else -0.6
	var rx0 := x0 - (side_pad if (dir == "N" or dir == "S") else 0.0)
	var rx1 := x1 + (side_pad if (dir == "N" or dir == "S") else 0.0)
	var rz0 := z0 - (side_pad if (dir == "E" or dir == "W") else 0.0)
	var rz1 := z1 + (side_pad if (dir == "E" or dir == "W") else 0.0)

	var i_min := maxi(0, floori((rx0 - L.OX) / L.FS))
	var i_max := mini(_fw - 1, ceili((rx1 - L.OX) / L.FS))
	var j_min := maxi(0, floori((rz0 - L.OZ) / L.FS))
	var j_max := mini(_fd - 1, ceili((rz1 - L.OZ) / L.FS))

	for j in range(j_min, j_max + 1):
		for i in range(i_min, i_max + 1):
			var k := j * _fw + i
			if _fk[k] == K_VOID or _cliff_lock[k] == 1:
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
	var dist_playable := PackedInt32Array()
	dist_playable.resize(n)
	dist_playable.fill(-1)

	var q := PackedInt32Array()
	for k in n:
		var kk := _fk[k]
		if (kk != K_TREE and kk != K_VOID) or _cliff_lock[k] == 1 or _island_lock[k] == 1:
			dist_playable[k] = 0
			q.append(k)

	var head := 0
	var dirs_all := [
		Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
		Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1),
	]
	while head < q.size():
		var k := q[head]
		head += 1
		var d_cur := dist_playable[k]
		var i := k % _fw
		var j := k / _fw
		for o: Vector2i in dirs_all:
			var ni: int = i + o.x
			var nj: int = j + o.y
			if ni < 0 or nj < 0 or ni >= _fw or nj >= _fd:
				continue
			var nk := nj * _fw + ni
			if dist_playable[nk] < 0 and _fk[nk] != K_VOID:
				dist_playable[nk] = d_cur + 1
				q.append(nk)

	# 36 passes Laplacian smoothing (0.5 * self + 0.5 * avg_8_neighbors) cho vùng đụn cát K_TREE
	var buf := PackedFloat32Array(_fy)
	var neighbor_offsets := [
		-1, 1, -_fw, _fw,
		-_fw - 1, -_fw + 1, _fw - 1, _fw + 1,
	]
	for _pass in 36:
		for j in range(1, _fd - 1):
			for i in range(1, _fw - 1):
				var k := j * _fw + i
				var dp := dist_playable[k]
				if _fk[k] == K_VOID or dp < 1 or _cliff_lock[k] == 1 or _island_lock[k] == 1:
					continue
				var sum_nb := 0.0
				var cnt_nb := 0.0
				for off: int in neighbor_offsets:
					var nk: int = k + off
					if _fk[nk] != K_VOID:
						sum_nb += _fy[nk]
						cnt_nb += 1.0
				if cnt_nb > 0.0:
					var avg_nb := sum_nb / cnt_nb
					var lap := 0.5 * _fy[k] + 0.5 * avg_nb
					var w := clampf(float(dp) / 4.0, 0.0, 1.0)
					buf[k] = lerpf(_fy[k], lap, w)
		_fy = PackedFloat32Array(buf)

	# Sóng đụn cát gió đa tầng mượt mà cho vùng cát ngoài
	var wind_noise := FastNoiseLite.new()
	wind_noise.seed = 9187
	wind_noise.frequency = 0.018
	wind_noise.fractal_octaves = 3
	for j in _fd:
		for i in _fw:
			var k := j * _fw + i
			var dp := dist_playable[k]
			if _fk[k] == K_VOID or dp <= 3 or _cliff_lock[k] == 1 or _island_lock[k] == 1:
				continue
			var w_dune := clampf(float(dp - 3) / 8.0, 0.0, 1.0)
			var x := _fx(i)
			var z := _fz(j)
			var wave := wind_noise.get_noise_2d(x * 0.85 + z * 0.35, -x * 0.35 + z * 0.85) * 0.85
			_fy[k] += wave * w_dune


func _apply_dune_waves() -> void:
	var noise := FastNoiseLite.new()
	noise.seed = 4173
	noise.frequency = 0.024
	noise.fractal_octaves = 2

	for j in _fd:
		for i in _fw:
			var k := j * _fw + i
			if _fk[k] != K_GROUND or _island_lock[k] == 1 or _cliff_lock[k] == 1:
				continue

			var x := _fx(i)
			var z := _fz(j)

			# Nếu trong flat pad -> không có sóng dune
			if L.is_in_flat_pad(x, z):
				continue

			# Nếu gần đường mòn, gần bậc thang, gần nước hoặc gần hố -> tắt sóng dune
			if L.is_near_path(x, z, 2.5) or L.is_in_clear_zone(x, z, 2.0) or is_near_water(x, z, 3.5) or L.is_in_pit(x, z) > 0:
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

			# Chỉ tô wet sand (splat.b) ở lòng nước và bờ sát mặt nước K_WATER
			if kind == K_WATER:
				wet = 1.0
			elif kind != K_VOID and not (_cliff_lock[k] == 1 and _fy[k] > 5.0):
				for o in [Vector2i(2, 0), Vector2i(-2, 0), Vector2i(0, 2), Vector2i(0, -2)]:
					var ni: int = i + o.x
					var nj: int = j + o.y
					if ni < 0 or nj < 0 or ni >= _fw or nj >= _fd:
						continue
					var nk := nj * _fw + ni
					if _fk[nk] == K_WATER:
						wet = maxf(wet, 0.85)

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


## Ô thuộc vách chặn BARRIERS (1) – tính như cồn cát rìa ngoài khi đặt tường vô hình (vách nằm giữa map vẫn có tường)
var _barrier := PackedByteArray()


func _build_barriers() -> void:
	_barrier.resize(_fw * _fd)
	_barrier.fill(0)
	for br in L.BARRIERS:
		var i_min := maxi(0, floori((float(br[0]) - L.OX) / L.FS))
		var i_max := mini(_fw - 1, ceili((float(br[2]) - L.OX) / L.FS))
		var j_min := maxi(0, floori((float(br[1]) - L.OZ) / L.FS))
		var j_max := mini(_fd - 1, ceili((float(br[3]) - L.OZ) / L.FS))
		for j in range(j_min, j_max + 1):
			for i in range(i_min, i_max + 1):
				var k := j * _fw + i
				if _fk[k] == K_VOID or _fk[k] == K_WATER:
					continue
				_fk[k] = K_TREE
				_fl[k] = 5
				_ridge_seed[k] = 1
				_barrier[k] = 1
				_fpaving[k] = 0.0
				_fdirt[k] = 0.0


func _fill_land_rect(x0: float, z0: float, x1: float, z1: float, h: int) -> void:
	var i_min := maxi(0, floori((x0 - L.OX) / L.FS))
	var i_max := mini(_fw - 1, ceili((x1 - L.OX) / L.FS))
	var j_min := maxi(0, floori((z0 - L.OZ) / L.FS))
	var j_max := mini(_fd - 1, ceili((z1 - L.OZ) / L.FS))
	for j in range(j_min, j_max + 1):
		for i in range(i_min, i_max + 1):
			var k := j * _fw + i
			if _fk[k] == K_GROUND or _fk[k] == K_TREE:
				_fk[k] = K_GROUND
				_fl[k] = h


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
			if _fk[k] == K_VOID or _cliff_lock[k] == 1:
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


func _beyond_cap(m: Vector2, pts: PackedVector2Array, s: int) -> bool:
	var last := pts.size() - 2
	if s <= 4:
		var d0 := pts[1] - pts[0]
		if m.distance_squared_to(pts[0]) <= 100.0 and (m - pts[0]).dot(d0) < 0.0:
			return true
	if s >= last - 4:
		var d1 := pts[last + 1] - pts[last]
		if m.distance_squared_to(pts[last + 1]) <= 100.0 and (m - pts[last + 1]).dot(d1) > 0.0:
			return true
	return false


func _fwater_line(pts: PackedVector2Array, width: float, bed: int, bank: int) -> void:
	var r := width * 0.5
	var bank_r := r + 3.5

	# 1. Hành lang bờ phẳng (r + 3.5m) ở cao độ bank để tránh cồn cát cao chèn vào lòng sông
	for s in pts.size() - 1:
		var p0 := pts[s]
		var p1 := pts[s + 1]
		var lo := p0.min(p1) - Vector2(bank_r, bank_r)
		var hi := p0.max(p1) + Vector2(bank_r, bank_r)

		var j_min := maxi(0, floori((lo.y - L.OZ) / L.FS))
		var j_max := mini(_fd - 1, ceili((hi.y - L.OZ) / L.FS))
		var i_min := maxi(0, floori((lo.x - L.OX) / L.FS))
		var i_max := mini(_fw - 1, ceili((hi.x - L.OX) / L.FS))

		for j in range(j_min, j_max + 1):
			for i in range(i_min, i_max + 1):
				var k := j * _fw + i
				if _fk[k] == K_VOID or _fk[k] == K_WATER or _fk[k] == K_STAIR:
					continue
				var m := Vector2(_fx(i), _fz(j))
				if _beyond_cap(m, pts, s):
					continue
				if m.distance_to(Geometry2D.get_closest_point_to_segment(m, p0, p1)) <= bank_r:
					_fk[k] = K_GROUND
					_fl[k] = bank

	# 2. Lòng sông K_WATER với hai đầu cắt phẳng (_beyond_cap) tại mép thác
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
				if _beyond_cap(m, pts, s):
					continue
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
	# Chỉnh tay của nhóm (fix_map, 12/2026): bóng 2 tầng, 35 m – 4 tầng / 340 m tốn gấp đôi draw call
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 35.0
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

	# Hệ thống hiệu ứng khí quyển bám người chơi (Gió cát thấp <= 0.8m, bụi nắng, gợn nhiệt dịu & cỏ lăn không va chạm)
	var ambience: Node3D = S_DESERT_AMBIENCE.new()
	ambience.name = "DesertAmbience"
	_add(env_root, ambience)

	# Hệ thống hiệu ứng theo vùng sinh thái (Lửa trại + cột khói + tàn lửa, Sương thác nước, Đốm sáng Ốc Đảo)
	var zone_fx: Node3D = S_DESERT_ZONE_FX.new()
	zone_fx.name = "DesertZoneFX"
	_add(env_root, zone_fx)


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
	var stair_scene := load(STAIR_SCENE) as PackedScene
	if stair_scene == null:
		push_error("Không tìm thấy scene cầu thang: %s" % STAIR_SCENE)
		return

	var n_st := 0
	for s in L.STAIRS:
		var x0: float = float(s[0])
		var z0: float = float(s[1])
		var x1: float = float(s[2])
		var z1: float = float(s[3])
		var dir: String = String(s[4])
		var y_low: float = float(s[5]) if typeof(s[5]) == TYPE_FLOAT else _y(int(s[5]))
		var y_high: float = float(s[6]) if typeof(s[6]) == TYPE_FLOAT else _y(int(s[6]))
		var rise: float = y_high - y_low
		if absf(rise) < 0.05:
			continue

		var vertical: bool = (dir == "N" or dir == "S")
		var length: float = absf(z1 - z0) if vertical else absf(x1 - x0)
		var width: float = absf(x1 - x0) if vertical else absf(z1 - z0)
		var steps: int = maxi(6, int(round(rise / 0.32)))

		var st_root := stair_scene.instantiate() as DESERT_STAIR_SCRIPT
		st_root.name = "Stair_%d" % n_st
		n_st += 1
		st_root.position = Vector3((x0 + x1) * 0.5, y_low, (z0 + z1) * 0.5)
		st_root.rotation.y = {"N": 0.0, "S": PI, "E": -PI * 0.5, "W": PI * 0.5}[dir]
		st_root.stair_width = width
		st_root.stair_length = length
		st_root.stair_height = rise
		st_root.auto_step_count = false
		st_root.step_count = steps
		st_root.has_rails = true
		_add(g, st_root)
		st_root.rebuild()


func _build_water() -> void:
	var g := _group(_root, "Water")
	var scene: PackedScene = load(FLOW_WATER_SCENE)

	# 1. Suối và nhánh sông
	for w in L.WATERS:
		var w_name := String(w[0])
		var pts: PackedVector2Array = waters[w_name]
		var y_surface: float = _y(w[2]) - 0.28
		var fw: Node3D = scene.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
		fw.name = w_name
		_add(g, fw)

		var has_start_fall := (w_name == "SongBac_T2" or w_name == "SongBac_T1")
		var has_end_fall := (w_name == "SongBac_T3" or w_name == "SongBac_T2")
		var has_start_lake := (w_name == "SongNam" or w_name == "SongBac_T3" or w_name == "SongBac_AqueductFeed")
		var has_end_lake := (w_name == "SongNam" or w_name == "SongBac_T1")

		var n_pts := pts.size()
		var p3 := PackedVector3Array()
		for idx in n_pts:
			var v := pts[idx]
			if idx == 0 and n_pts >= 2 and has_start_fall:
				var t0 := (pts[0] - pts[1]).normalized()
				v += t0 * 0.6
			elif idx == n_pts - 1 and n_pts >= 2 and has_end_fall:
				var t1 := (pts[n_pts - 1] - pts[n_pts - 2]).normalized()
				v -= t1 * 0.04
			p3.append(Vector3(v.x, y_surface, v.y))

		fw.set("points", p3)
		fw.set("width", float(w[3]) + 1.4)
		fw.set("flow_speed", 1.2)
		fw.set("start_foam", 1.8 if has_start_fall else 0.0)
		fw.set("end_foam", 0.0)
		fw.set("start_fade", 2.4 if has_start_lake else 0.0)
		fw.set("end_fade", 2.6 if has_end_lake else 0.0)
		_ensure_flow_water_mesh(fw)

	# 2. Hồ (Ao Làng, Hồ Ốc Đảo, Hồ Núi)
	for lk in L.LAKES:
		var poly: PackedVector2Array = waters[lk[0]]
		var lo := Vector2(INF, INF)
		var hi := Vector2(-INF, -INF)
		for v in poly:
			lo = lo.min(v)
			hi = hi.max(v)

		var y_surface: float = _y(lk[2]) - 0.295
		var lake: Node3D = scene.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
		lake.name = String(lk[0])
		_add(g, lake)

		var cx := (lo.x + hi.x) * 0.5
		lake.set("points", PackedVector3Array([
			Vector3(cx, y_surface, lo.y - 0.3),
			Vector3(cx, y_surface, (lo.y + hi.y) * 0.5),
			Vector3(cx, y_surface, hi.y + 0.3)
		]))
		lake.set("width", hi.x - lo.x + 0.6)
		lake.set("flow_speed", 0.15)
		lake.set("start_foam", 0.0)
		lake.set("end_foam", 0.0)
		lake.set("start_fade", 0.0)
		lake.set("end_fade", 0.0)
		lake.set("is_lake", true)
		_ensure_flow_water_mesh(lake, true)

	# 3. Thác nước Sông Bắc
	var fall_scene: PackedScene = load(FLOW_FALL_SCENE)
	for f in L.FALLS:
		var fall: Node3D = fall_scene.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
		fall.name = String(f[0])
		var fp := Vector2(float(f[1]), float(f[2]))
		var top_y: float = _y(int(f[4])) - 0.28
		var bot_y: float = _y(int(f[5])) - 0.28
		var fall_top_y := top_y - 0.008
		fall.position = Vector3(fp.x, fall_top_y, fp.y)

		var flow_dir := _fall_flow_dir(fp)
		fall.rotation.y = atan2(flow_dir.x, flow_dir.y)

		fall.set("width", float(f[3]))
		fall.set("end_width", float(f[3]))
		fall.set("height", fall_top_y - bot_y)
		fall.set("lip_length", 0.08)
		fall.set("flow_speed", 1.2)
		_add(g, fall)
		_ensure_waterfall_mesh(fall)

	_build_water_kill_zone(g)

	# Nguồn nước suối SongBac_AqueductFeed đổ ngang trực tiếp ở y=6.72m vào AqueductSluiceGate (local 5.72m)


func _ensure_flow_water_mesh(fw: Node3D, is_lake: bool = false) -> void:
	if fw.has_method("_rebuild"):
		fw.call("_rebuild")
	var mi := fw.get_node_or_null("Water") as MeshInstance3D
	if mi == null and fw.has_method("_ribbon"):
		var pts_arr: PackedVector3Array = fw.get("points")
		if pts_arr.size() >= 2:
			mi = MeshInstance3D.new()
			mi.name = "Water"
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var res: Array = fw.call("_ribbon")
			mi.mesh = res[0]
			var base_mat: ShaderMaterial = fw.get("material")
			if base_mat != null:
				var m: ShaderMaterial = base_mat.duplicate()
				m.set_shader_parameter(&"width", fw.get("width"))
				m.set_shader_parameter(&"length_m", res[1])
				m.set_shader_parameter(&"flow_speed", fw.get("flow_speed"))
				m.set_shader_parameter(&"start_foam", fw.get("start_foam"))
				m.set_shader_parameter(&"end_foam", fw.get("end_foam"))
				m.set_shader_parameter(&"start_fade", fw.get("start_fade"))
				m.set_shader_parameter(&"end_fade", fw.get("end_fade"))
				mi.material_override = m
			fw.add_child(mi)
			fw.set("_mi", mi)
	if mi != null:
		var mat := mi.material_override as ShaderMaterial
		if mat != null:
			mat.set_shader_parameter(&"bank_slowdown", 0.0)
			mat.set_shader_parameter(&"is_lake", is_lake)
			if is_lake:
				fw.set("is_lake", true)
				mat.render_priority = -1
				mat.set_shader_parameter(&"ripple_height", 0.012)
				mat.set_shader_parameter(&"streak_amount", 0.18)
		# Không gán owner: mesh "Water" do FlowWater tự dựng lúc chạy, lưu vào scene sẽ trùng tên khi nạp
		mi.owner = null


func _ensure_waterfall_mesh(fall: Node3D) -> void:
	if fall.has_method("_rebuild"):
		fall.call("_rebuild")
	elif fall.has_method("_update"):
		fall.call("_update")
	var w_mi := fall.get_node_or_null("Water") as MeshInstance3D
	var p_mi := fall.get_node_or_null("Pool") as MeshInstance3D
	var f_width: float = float(fall.get("width"))
	var f_height: float = float(fall.get("height"))
	var f_lip: float = float(fall.get("lip_length"))
	var f_bend: float = clampf(float(fall.get("bend_radius")), 0.05, f_height)
	var f_speed: float = float(fall.get("flow_speed"))
	var arc := PI * 0.5 * f_bend
	var total := f_lip + arc + maxf(f_height - f_bend, 0.0)
	if w_mi != null and w_mi.mesh is QuadMesh:
		var qm: QuadMesh = (w_mi.mesh as QuadMesh).duplicate()
		qm.size = Vector2(f_width, total)
		qm.subdivide_depth = clampi(int(total * 6.0), 16, 512)
		var mat := qm.material as ShaderMaterial
		if mat != null:
			mat = mat.duplicate()
			mat.set_shader_parameter(&"width", f_width)
			mat.set_shader_parameter(&"height", f_height)
			mat.set_shader_parameter(&"lip_length", f_lip)
			mat.set_shader_parameter(&"bend_radius", f_bend)
			mat.set_shader_parameter(&"flow_speed", f_speed)
			mat.set_shader_parameter(&"emission_strength", 0.06)
			mat.set_shader_parameter(&"lip_highlight", 0.14)
			mat.set_shader_parameter(&"up_normal_blend", 0.85)
			mat.set_shader_parameter(&"band_mid", 0.44)
			mat.set_shader_parameter(&"band_light", 0.62)
			mat.set_shader_parameter(&"band_foam", 0.74)
			qm.material = mat
		w_mi.mesh = qm
		w_mi.custom_aabb = AABB(
			Vector3(-f_width * 0.5 - 0.1, -f_height - 0.1, -f_lip - 0.1),
			Vector3(f_width + 0.2, f_height + 0.3, f_lip + f_bend + 0.3)
		)
		# không đổi owner: giữ là node con của instance thác (lưu dạng ghi đè) – đổi owner sẽ thành node mới trùng tên
	if p_mi != null and p_mi.mesh is PlaneMesh:
		var spread: float = float(fall.get("pool_spread"))
		p_mi.position = Vector3(0.0, -f_height + 0.08, f_bend)
		var pm: PlaneMesh = (p_mi.mesh as PlaneMesh).duplicate()
		pm.size = Vector2(f_width + spread * 2.0, spread + 0.4)
		pm.center_offset = Vector3(0.0, 0.0, (spread - 0.4) * 0.5)
		var pmat := pm.material as ShaderMaterial
		if pmat != null:
			pmat = pmat.duplicate()
			pmat.set_shader_parameter(&"sheet_width", f_width)
			pmat.set_shader_parameter(&"spread", spread)
			pm.material = pmat
		p_mi.mesh = pm
		# không đổi owner: giữ là node con của instance thác (lưu dạng ghi đè) – đổi owner sẽ thành node mới trùng tên


func _build_bridges() -> void:
	var g := _group(_root, "Bridges")
	var bridge_scene: PackedScene = load(LOG_BRIDGE_SCENE)

	for b in L.BRIDGES:
		var x0: float = float(b[1])
		var z0: float = float(b[2])
		var x1: float = float(b[3])
		var z1: float = float(b[4])
		var w: float = float(b[5])
		var h_bank: int = int(b[6])
		var y_base: float = _y(h_bank) - 0.16

		var a := Vector3(x0, y_base, z0)
		var e := Vector3(x1, y_base, z1)
		var delta := e - a
		var span := delta.length()
		var mid := (a + e) * 0.5

		var bridge: Node3D = bridge_scene.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
		bridge.name = String(b[0])
		bridge.position = mid
		bridge.rotation.y = atan2(delta.x, delta.z)
		bridge.scale = Vector3(w / 3.4, 1.0, span / 9.0)
		_add(g, bridge)


func _build_buildings() -> void:
	var g := _group(_root, "Buildings")
	for b in L.BUILDINGS:
		var scene_path: String
		var pos: Vector3
		var rot_y: float
		var b_scale: float = 1.0
		if b is Dictionary:
			scene_path = b["scene"]
			pos = b["pos"]
			rot_y = float(b["rot_y"])
			b_scale = float(b.get("scale", 1.0))
		else:
			var b_id: String = String(b[0])
			scene_path = b_id if b_id.begins_with("res://") else ("res://entities/objects/desert/%s.tscn" % b_id)
			pos = b[1]
			rot_y = deg_to_rad(float(b[2]))

		var base_name := scene_path.get_file().get_basename()
		var ty := terrain_height_at(pos.x, pos.z)
		if base_name != "pyramid_stepped_shell" and absf(ty - pos.y) < 1.2:
			pos.y = ty

		var inst: Node3D = (load(scene_path) as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
		inst.name = base_name
		inst.position = pos
		inst.rotation.y = rot_y
		if not is_equal_approx(b_scale, 1.0):
			inst.scale = Vector3.ONE * b_scale
		_add(g, inst)


func _build_border_walls() -> void:
	## Đặt tường vô hình dọc ranh giới giữa địa hình chơi được và cồn cát rìa ngoài (không chặn đảo K_TREE bên trong).
	const WALL_H := 30.0
	const WALL_CY := 12.0
	const WALL_THICK := 1.2
	const KEEPOUT_RAD := 1.4

	var border := _group(_root, "DesertBorder")
	var body := StaticBody3D.new()
	body.name = "InvisibleBoundaryWalls"
	_add(border, body)

	var outer := _wall_mask()
	var loops := _extract_wall_loops(outer)
	var keepout_pts := _wall_keepout_points()
	var seg_idx := 0
	for raw_loop in loops:
		var mn: Vector2 = raw_loop[0]
		var mx: Vector2 = raw_loop[0]
		for p: Vector2 in raw_loop:
			mn = Vector2(minf(mn.x, p.x), minf(mn.y, p.y))
			mx = Vector2(maxf(mx.x, p.x), maxf(mx.y, p.y))
		var bbox_sz := mx - mn
		var bbox_span := maxf(bbox_sz.x, bbox_sz.y)
		if bbox_sz.x * bbox_sz.y < 4.0:
			continue
		var max_in := 1.8 if bbox_span > 80.0 else 1.2
		var max_out := 12.0 if bbox_span > 80.0 else 3.2
		var is_outer := bbox_span > 80.0
		var water_flags := _compute_water_boundary_flags(raw_loop, outer) if is_outer else PackedByteArray()
		var simp := _simplify_wall_loop(raw_loop, max_in, max_out, keepout_pts, KEEPOUT_RAD, water_flags)
		simp = _sharpen_wall_corners(simp, outer, is_outer, keepout_pts, KEEPOUT_RAD)
		simp = _merge_collinear_wall_edges(simp, outer, is_outer, keepout_pts, KEEPOUT_RAD)
		simp = _sharpen_wall_corners(simp, outer, is_outer, keepout_pts, KEEPOUT_RAD)
		simp = _merge_collinear_wall_edges(simp, outer, is_outer, keepout_pts, KEEPOUT_RAD)
		var n := simp.size()
		if n < 3:
			var bsz := Vector2(maxf(bbox_sz.x, WALL_THICK), maxf(bbox_sz.y, WALL_THICK))
			var bmid := (mn + mx) * 0.5
			_add_wall_box(body, "Wall_Seg_%d" % seg_idx, Vector3(bmid.x, WALL_CY, bmid.y), Vector3(bsz.x, WALL_H, bsz.y))
			seg_idx += 1
			continue
		for k in n:
			var a: Vector2 = simp[k]
			var b: Vector2 = simp[(k + 1) % n]
			var seg := b - a
			var seg_len := seg.length()
			if seg_len < 0.05:
				continue
			var t := seg / seg_len
			var n_out := Vector2(t.y, -t.x)
			var prev_pt: Vector2 = simp[(k - 1 + n) % n]
			var next_pt: Vector2 = simp[(k + 2) % n]
			var prev_seg := a - prev_pt
			var next_seg := next_pt - b
			var ext_a := 0.0
			if prev_seg.length_squared() > 0.0001:
				var prev_t := prev_seg.normalized()
				if prev_t.x * t.y - prev_t.y * t.x > 0.01:
					var cos_a := clampf(prev_t.dot(t), -0.85, 0.999)
					var tan_ha := sqrt((1.0 - cos_a) / maxf(1.0 + cos_a, 0.08))
					ext_a = clampf(WALL_THICK * 0.5 * tan_ha, WALL_THICK * 0.5, WALL_THICK * 1.5)
			var ext_b := 0.0
			if next_seg.length_squared() > 0.0001:
				var next_t := next_seg.normalized()
				if t.x * next_t.y - t.y * next_t.x > 0.01:
					var cos_b := clampf(t.dot(next_t), -0.85, 0.999)
					var tan_hb := sqrt((1.0 - cos_b) / maxf(1.0 + cos_b, 0.08))
					ext_b = clampf(WALL_THICK * 0.5 * tan_hb, WALL_THICK * 0.5, WALL_THICK * 1.5)
			var a2 := a - t * ext_a
			var b2 := b + t * ext_b
			var mid := (a2 + b2) * 0.5 + n_out * (WALL_THICK * 0.5)
			var box_len := a2.distance_to(b2)
			var yaw := atan2(-t.y, t.x)
			# Chừa trống lối vào cổng Boss Kim Tự Tháp (z in -8.2..+0.2, tâm -4.0): kéo hai tường mặt Tây ôm sát chân Kim Tự Tháp (x=118.6) ăn vào 2 trụ cổng ColPylonNorth/South
			if absf(mid.x - 119.25) < 2.5 and absf(t.y) > 0.95:
				const PYR_WALL_X := 118.6
				var z_min := minf(a2.y, b2.y)
				var z_max := maxf(a2.y, b2.y)
				if z_max > -8.2 and z_min < 0.2:
					if z_min < -8.2:
						_add_wall_box(body, "Wall_Seg_%d" % seg_idx, Vector3(PYR_WALL_X, WALL_CY, 0.5 * (z_min + -8.2)), Vector3(WALL_THICK, WALL_H, -8.2 - z_min))
						seg_idx += 1
					if z_max > 0.2:
						_add_wall_box(body, "Wall_Seg_%d" % seg_idx, Vector3(PYR_WALL_X, WALL_CY, 0.5 * (0.2 + z_max)), Vector3(WALL_THICK, WALL_H, z_max - 0.2))
						seg_idx += 1
					continue
			_add_wall_box(body, "Wall_Seg_%d" % seg_idx, Vector3(mid.x, WALL_CY, mid.y), Vector3(box_len, WALL_H, WALL_THICK), yaw)
			seg_idx += 1

	# Chặn đồi cát CanyonWalls_S / CanyonWalls_SW phía Tây đền Tháp Canh và phía Bắc Làng (vành ngoài, giữ trống lòng đồi để không đụng autotest basin_rim_wall)
	_add_wall_box(body, "Wall_CanyonDune_E", Vector3(-32.2, WALL_CY, 4.6), Vector3(1.0, WALL_H, 10.0))
	_add_wall_box(body, "Wall_CanyonDune_S", Vector3(-48.0, WALL_CY, 9.2), Vector3(32.6, WALL_H, 1.0))
	_add_wall_box(body, "Wall_CanyonDune_VillageN", Vector3(-94.5, WALL_CY, 10.2), Vector3(63.0, WALL_H, 1.0))

	# Khung tường an toàn ngoài cùng (fallback nếu người chơi vượt khỏi lưới)
	var min_x: float = L.OX
	var max_x: float = L.OX + L.VW * L.CELL
	var min_z: float = L.OZ
	var max_z: float = L.OZ + L.VD * L.CELL
	var cx: float = 0.5 * (min_x + max_x)
	var cz: float = 0.5 * (min_z + max_z)
	var span_x: float = (max_x - min_x) + 4.0
	var span_z: float = (max_z - min_z) + 6.0
	_add_wall_box(body, "Wall_North", Vector3(cx, WALL_CY, min_z), Vector3(span_x, WALL_H, 4))
	_add_wall_box(body, "Wall_South", Vector3(cx, WALL_CY, max_z), Vector3(span_x, WALL_H, 4))
	_add_wall_box(body, "Wall_West", Vector3(min_x, WALL_CY, cz), Vector3(4, WALL_H, span_z))
	_add_wall_box(body, "Wall_East", Vector3(max_x, WALL_CY, cz), Vector3(4, WALL_H, span_z))
	print("  [BorderWalls] %d segments (%d loops) + 7 fixed = %d total (height=%.0fm)" % [seg_idx, loops.size(), body.get_child_count(), WALL_H])


func _extract_wall_loops(outer: PackedByteArray) -> Array:
	var stride := _fw + 1
	var adj := {}
	for j in range(_fd):
		var row_base := j * _fw
		for i in range(_fw):
			if outer[row_base + i] != 0:
				continue
			# Cạnh có hướng sao cho miền chơi được (0) luôn ở bên trái, miền cấm (1) ở bên phải
			if j > 0 and outer[(j - 1) * _fw + i] == 1:
				var u0 := j * stride + i
				var v0 := j * stride + (i + 1)
				_push_adj_edge(adj, u0, v0)
			if i + 1 < _fw and outer[row_base + i + 1] == 1:
				var u1 := j * stride + (i + 1)
				var v1 := (j + 1) * stride + (i + 1)
				_push_adj_edge(adj, u1, v1)
			if j + 1 < _fd and outer[(j + 1) * _fw + i] == 1:
				var u2 := (j + 1) * stride + (i + 1)
				var v2 := (j + 1) * stride + i
				_push_adj_edge(adj, u2, v2)
			if i > 0 and outer[row_base + i - 1] == 1:
				var u3 := (j + 1) * stride + i
				var v3 := j * stride + i
				_push_adj_edge(adj, u3, v3)

	var loops: Array = []
	var start_keys := adj.keys()
	for sk in start_keys:
		while adj.has(sk):
			var arr: Array = adj[sk]
			if arr.is_empty():
				adj.erase(sk)
				break
			var cur: int = int(sk)
			var nxt: int = int(arr.pop_front())
			if arr.is_empty():
				adj.erase(sk)
			var raw_vks: Array[int] = [cur]
			var prev_dir := _vk_dir(cur, nxt, stride)
			while nxt != int(sk):
				raw_vks.append(nxt)
				if not adj.has(nxt):
					break
				var cand_arr: Array = adj[nxt]
				if cand_arr.is_empty():
					adj.erase(nxt)
					break
				var pick_idx := 0
				if cand_arr.size() > 1:
					var best_turn := -INF
					for ci in cand_arr.size():
						var cdir := _vk_dir(nxt, int(cand_arr[ci]), stride)
						var turn := prev_dir.x * cdir.y - prev_dir.y * cdir.x
						if turn > best_turn:
							best_turn = turn
							pick_idx = ci
				var chosen: int = int(cand_arr[pick_idx])
				cand_arr.remove_at(pick_idx)
				if cand_arr.is_empty():
					adj.erase(nxt)
				prev_dir = _vk_dir(nxt, chosen, stride)
				cur = nxt
				nxt = chosen

			var pts := _collapse_collinear_vks(raw_vks, stride)
			if pts.size() >= 3:
				loops.append(pts)
	return loops


func _push_adj_edge(adj: Dictionary, u: int, v: int) -> void:
	if not adj.has(u):
		adj[u] = [v]
	else:
		(adj[u] as Array).append(v)


func _vk_dir(u: int, v: int, stride: int) -> Vector2:
	var dx := (v % stride) - (u % stride)
	var dz := (v / stride) - (u / stride)
	return Vector2(float(dx), float(dz)).normalized()


func _collapse_collinear_vks(vks: Array[int], stride: int) -> Array[Vector2]:
	var raw: Array[Vector2] = []
	for vk in vks:
		var vx := vk % stride
		var vz := vk / stride
		raw.append(Vector2(L.OX + (float(vx) - 0.5) * L.FS, L.OZ + (float(vz) - 0.5) * L.FS))
	var out: Array[Vector2] = []
	var n := raw.size()
	for i in n:
		var p_prev: Vector2 = raw[(i - 1 + n) % n]
		var p_cur: Vector2 = raw[i]
		var p_next: Vector2 = raw[(i + 1) % n]
		var d1 := (p_cur - p_prev).normalized()
		var d2 := (p_next - p_cur).normalized()
		if absf(d1.x * d2.y - d1.y * d2.x) > 0.001 or d1.dot(d2) < 0.0:
			out.append(p_cur)
	return out


func _wall_keepout_points() -> Array[Vector2]:
	var pts: Array[Vector2] = [
		Vector2(L.SPAWN.x, L.SPAWN.z),
		(L.QUIZ1_PIT as Rect2).get_center(),
		(L.QUIZ2_PIT as Rect2).get_center(),
		Vector2(105.0, -4.0),
		Vector2(113.2, -4.0),
		Vector2(115.0, -4.0),
		Vector2(118.3, 44.0),
		Vector2(-86.0, -76.5),
		Vector2(-86.0, -70.5),
	]
	for ar in L.ARENAS:
		pts.append(Vector2(float(ar[1]), float(ar[2])))
	for isl in L.ISLANDS:
		pts.append(Vector2(float(isl[2]), float(isl[3])))
	for st in L.STAIRS:
		pts.append(Vector2((float(st[0]) + float(st[2])) * 0.5, (float(st[1]) + float(st[3])) * 0.5))
	for br in L.BRIDGES:
		pts.append(Vector2((float(br[1]) + float(br[3])) * 0.5, (float(br[2]) + float(br[4])) * 0.5))
	for sk_key in L.SECRETS.keys():
		var sp: Vector3 = L.SECRETS[sk_key]
		pts.append(Vector2(sp.x, sp.z))
	for pd in L.PATHS:
		var arr: Array = pd[3]
		for pt in arr:
			pts.append(Vector2(float(pt[0]), float(pt[1])))
	return pts


func _compute_water_boundary_flags(pts: Array[Vector2], outer: PackedByteArray) -> PackedByteArray:
	var flags := PackedByteArray()
	flags.resize(pts.size())
	for k in pts.size():
		var p: Vector2 = pts[k]
		var cx := clampi(roundi((p.x - L.OX) / L.FS), 0, _fw - 1)
		var cz := clampi(roundi((p.y - L.OZ) / L.FS), 0, _fd - 1)
		var has_water := false
		var has_dry_playable := false
		for dj in range(-5, 6):
			var nj := cz + dj
			if nj < 0 or nj >= _fd:
				continue
			var rb := nj * _fw
			for di in range(-5, 6):
				var ni := cx + di
				if ni < 0 or ni >= _fw:
					continue
				var idx := rb + ni
				if outer[idx] == 0:
					var kd := _fk[idx]
					if kd == K_WATER:
						has_water = true
					elif kd != K_VOID:
						has_dry_playable = true
						break
			if has_dry_playable:
				break
		flags[k] = 1 if (has_water and not has_dry_playable) else 0
	return flags


func _seg_hits_dry_playable(a: Vector2, b: Vector2, outer: PackedByteArray, pad: float = 0.25) -> bool:
	var seg := b - a
	var length := seg.length()
	if length < 2.6:
		return false
	var steps := maxi(3, ceili(length / 1.0))
	var pad_cells := 0 if pad <= 0.25 else maxi(1, ceili(pad / L.FS))
	for s in range(1, steps):
		var t := float(s) / float(steps)
		var p := a.lerp(b, t)
		if p.distance_to(a) < 1.1 or p.distance_to(b) < 1.1:
			continue
		var cx := clampi(roundi((p.x - L.OX) / L.FS), 0, _fw - 1)
		var cz := clampi(roundi((p.y - L.OZ) / L.FS), 0, _fd - 1)
		for dj in range(-pad_cells, pad_cells + 1):
			var nj := cz + dj
			if nj < 0 or nj >= _fd:
				continue
			var rb := nj * _fw
			for di in range(-pad_cells, pad_cells + 1):
				var ni := cx + di
				if ni < 0 or ni >= _fw:
					continue
				var idx := rb + ni
				if outer[idx] == 0:
					var kd := _fk[idx]
					if kd != K_VOID and kd != K_WATER:
						return true
	return false


func _seg_clear_keepout(a: Vector2, b: Vector2, keepout_pts: Array[Vector2], keepout_rad: float) -> bool:
	if keepout_pts.is_empty():
		return true
	var mn_x := minf(a.x, b.x) - keepout_rad
	var mx_x := maxf(a.x, b.x) + keepout_rad
	var mn_y := minf(a.y, b.y) - keepout_rad
	var mx_y := maxf(a.y, b.y) + keepout_rad
	var ab := b - a
	var ab_len2 := maxf(ab.length_squared(), 0.0001)
	for kp in keepout_pts:
		if kp.x < mn_x or kp.x > mx_x or kp.y < mn_y or kp.y > mx_y:
			continue
		var proj := clampf((kp - a).dot(ab) / ab_len2, 0.0, 1.0)
		if kp.distance_to(a + ab * proj) < keepout_rad:
			return false
	return true


func _is_pyr_protected(p: Vector2) -> bool:
	return p.x >= 116.5 and p.y >= -45.0 and p.y <= 38.0


func _simplify_wall_loop(pts: Array[Vector2], max_inward: float, max_outward: float, keepout_pts: Array[Vector2] = [], keepout_rad: float = 1.4, water_flags: PackedByteArray = PackedByteArray()) -> Array[Vector2]:
	var n := pts.size()
	if n <= 3:
		return pts
	var use_w := water_flags.size() == n
	var idx1 := 1
	var best_d2 := -1.0
	var p0: Vector2 = pts[0]
	for k in range(1, n):
		var d2 := p0.distance_squared_to(pts[k])
		if d2 > best_d2:
			best_d2 = d2
			idx1 = k

	var c1: Array[Vector2] = []
	var w1 := PackedByteArray()
	for k in range(0, idx1 + 1):
		c1.append(pts[k])
		if use_w:
			w1.append(water_flags[k])
	var c2: Array[Vector2] = []
	var w2 := PackedByteArray()
	for k in range(idx1, n):
		c2.append(pts[k])
		if use_w:
			w2.append(water_flags[k])
	c2.append(pts[0])
	if use_w:
		w2.append(water_flags[0])

	var s1 := _rdp_asymmetric(c1, 0, c1.size() - 1, max_inward, max_outward, keepout_pts, keepout_rad, w1)
	var s2 := _rdp_asymmetric(c2, 0, c2.size() - 1, max_inward, max_outward, keepout_pts, keepout_rad, w2)

	var out: Array[Vector2] = []
	for k in range(0, s1.size() - 1):
		out.append(s1[k])
	for k in range(0, s2.size() - 1):
		out.append(s2[k])
	return out


func _rdp_asymmetric(chain: Array[Vector2], i0: int, i1: int, max_inward: float, max_outward: float, keepout_pts: Array[Vector2], keepout_rad: float, wflags: PackedByteArray = PackedByteArray()) -> Array[Vector2]:
	var a: Vector2 = chain[i0]
	var b: Vector2 = chain[i1]
	if i1 - i0 <= 1:
		return [a, b]
	var use_w := wflags.size() == chain.size()
	var best_k := -1
	var best_err := 0.0
	for k in range(i0 + 1, i1):
		var is_w := use_w and wflags[k] == 1
		var m_in := 2.2 if is_w else max_inward
		var m_out := 28.0 if is_w else max_outward
		var err := _seg_point_err(a, b, chain[k], m_in, m_out)
		if err > best_err:
			best_err = err
			best_k = k
	var must_split := best_err > 1.0 and best_k != -1
	if not must_split and a.x >= 117.0 and b.x >= 117.0 and minf(a.y, b.y) < 34.0 and maxf(a.y, b.y) > 36.0:
		must_split = true
		if best_k == -1:
			best_k = (i0 + i1) / 2
	if not must_split and not _seg_clear_keepout(a, b, keepout_pts, keepout_rad):
		must_split = true
		if best_k == -1:
			best_k = (i0 + i1) / 2
	if must_split and best_k != -1:
		var left := _rdp_asymmetric(chain, i0, best_k, max_inward, max_outward, keepout_pts, keepout_rad, wflags)
		var right := _rdp_asymmetric(chain, best_k, i1, max_inward, max_outward, keepout_pts, keepout_rad, wflags)
		var merged: Array[Vector2] = []
		for p in left:
			merged.append(p)
		for ri in range(1, right.size()):
			merged.append(right[ri])
		return merged
	return [a, b]


func _sharpen_wall_corners(pts_in: Array[Vector2], outer: PackedByteArray, is_outer: bool, keepout_pts: Array[Vector2], keepout_rad: float) -> Array[Vector2]:
	## Gom cụm 1..6 cạnh bo tròn ngoài thành 1 góc giao sắc nét (~90°) nằm hẳn phía ngoài vùng chơi được (không bóp góc chữ U).
	var pts := pts_in.duplicate()
	if pts.size() < 5:
		return pts
	var max_ext := 18.0 if is_outer else 8.0
	var min_x := float(L.OX) + 2.5
	var max_x := float(L.OX + L.VW * L.CELL) - 2.5
	var min_z := float(L.OZ) + 2.5
	var max_z := float(L.OZ + L.VD * L.CELL) - 2.5

	var changed := true
	while changed and pts.size() >= 5:
		changed = false
		var n := pts.size()
		for i in range(n):
			var idx_prev := (i - 1 + n) % n
			var p_prev: Vector2 = pts[idx_prev]
			var p_i: Vector2 = pts[i]
			var ea := p_i - p_prev
			if ea.length() < 0.2:
				continue
			var ta := ea.normalized()
			var na_out := Vector2(ta.y, -ta.x)

			var collapsed := false
			for m in range(1, mini(7, n - 3)):
				var j := (i + m) % n
				var idx_next := (j + 1) % n
				var p_j: Vector2 = pts[j]
				var p_next: Vector2 = pts[idx_next]
				var eb := p_next - p_j
				if eb.length() < 0.2:
					continue
				var tb := eb.normalized()
				var denom := ta.x * tb.y - ta.y * tb.x
				# Chỉ gộp góc lồi (~20°..107°), tuyệt đối không gộp góc quay đầu 180° (chữ U)
				if denom <= 0.30 or ta.dot(tb) < -0.30:
					continue
				var d := p_j - p_i
				var u := (d.x * tb.y - d.y * tb.x) / denom
				var v := (ta.x * d.y - ta.y * d.x) / denom
				if u <= 0.05 or v <= 0.05 or u > max_ext or v > max_ext:
					continue
				var corner := p_i + ta * u
				if corner.x < min_x or corner.x > max_x or corner.y < min_z or corner.y > max_z:
					continue
				if is_outer:
					var prot := false
					for step_k in range(-1, m + 2):
						if _is_pyr_protected(pts[(i + step_k + n) % n]):
							prot = true
							break
					if prot or _is_pyr_protected(corner):
						continue
				var nb_out := Vector2(tb.y, -tb.x)
				var inside_ok := true
				for step_k in range(0, m + 1):
					var q: Vector2 = pts[(i + step_k) % n]
					if (q - p_prev).dot(na_out) > 0.15 or (q - corner).dot(nb_out) > 0.15:
						inside_ok = false
						break
				if not inside_ok:
					continue
				if not _seg_clear_keepout(p_prev, corner, keepout_pts, keepout_rad) or not _seg_clear_keepout(corner, p_next, keepout_pts, keepout_rad):
					continue
				if _seg_hits_dry_playable(p_i, corner, outer, 0.25) or _seg_hits_dry_playable(corner, p_j, outer, 0.25):
					continue

				# Thay thế các đỉnh p_i..p_j bằng đúng 1 đỉnh góc corner
				var remove_set := {}
				for step_k in range(1, m + 1):
					remove_set[(i + step_k) % n] = true
				var next_pts: Array[Vector2] = []
				for idx_all in range(n):
					if idx_all == i:
						next_pts.append(corner)
					elif not remove_set.has(idx_all):
						next_pts.append(pts[idx_all])
				pts = next_pts
				changed = true
				collapsed = true
				break
			if collapsed:
				break
	return pts


func _merge_collinear_wall_edges(pts_in: Array[Vector2], outer: PackedByteArray, is_outer: bool, keepout_pts: Array[Vector2], keepout_rad: float) -> Array[Vector2]:
	var pts := pts_in.duplicate()
	var changed := true
	while changed and pts.size() > 4:
		changed = false
		var wflags := _compute_water_boundary_flags(pts, outer) if is_outer else PackedByteArray()
		var n := pts.size()
		for i in range(n):
			var a: Vector2 = pts[(i - 1 + n) % n]
			var p: Vector2 = pts[i]
			var b: Vector2 = pts[(i + 1) % n]
			if is_outer and (_is_pyr_protected(a) or _is_pyr_protected(p) or _is_pyr_protected(b)):
				continue
			var d0 := p - a
			var d1 := b - p
			if d0.length() < 0.05 or d1.length() < 0.05:
				continue
			var t0 := d0.normalized()
			var t1 := d1.normalized()
			var is_w := is_outer and wflags.size() == n and wflags[i] == 1
			var max_cross := 0.45 if is_w else 0.28
			var min_dot := 0.84 if is_w else 0.90
			if absf(t0.x * t1.y - t0.y * t1.x) > max_cross or t0.dot(t1) < min_dot:
				continue
			var m_in := 2.2 if is_w else (1.6 if is_outer else 1.1)
			var m_out := 26.0 if is_w else (12.0 if is_outer else 3.0)
			var err := _seg_point_err(a, b, p, m_in, m_out)
			if err > 1.0:
				continue
			if not _seg_clear_keepout(a, b, keepout_pts, keepout_rad):
				continue
			if _seg_hits_dry_playable(a, b, outer, 0.0):
				continue
			pts.remove_at(i)
			changed = true
			break
	return pts


func _seg_point_err(a: Vector2, b: Vector2, p: Vector2, max_inward: float, max_outward: float) -> float:
	var ab := b - a
	var ab_len := ab.length()
	if ab_len < 0.001:
		return p.distance_to(a) / max_inward
	var t := ab / ab_len
	var u := (p - a).dot(t)
	if u < -0.05 or u > ab_len + 0.05:
		return minf(p.distance_to(a), p.distance_to(b)) / max_inward
	var n_out := Vector2(t.y, -t.x)
	var s := (p - a).dot(n_out)
	return (s / max_inward) if s > 0.0 else (-s / max_outward)


## Vùng đặt tường vô hình: cồn cát rìa ngoài + vách chặn BARRIERS + toàn bộ vùng từ mặt Tây Kim Tự Tháp trở về sau
func _wall_mask() -> PackedByteArray:
	var outer := _compute_outer_perimeter_mask()
	if _barrier.size() == outer.size():
		for k in outer.size():
			if _barrier[k] == 1:
				outer[k] = 1
	# Chặn phía trên (Bắc), phía sau và phía phải (Đông) Kim Tự Tháp ngay sát mặt trái (Tây) Kim Tự Tháp:
	# x >= 119.0 (z <= 35.0, ăn sâu 1 m vào thân ColWingNorth/South 118..131 nên kín khít 2 bên mặt Tây và không đè P_RuinsToTerrace[4] ở 118),
	# và x >= 122.0 (z > 35.0, bịt dải Đông Nam sau Quảng Trường Cáp Trượt, giữ thoáng ZiplineSquareChest ở 118.3).
	for j in range(_fd):
		var limit_x := 119.0 if _fz(j) <= 35.0 else 122.0
		var row_base := j * _fw
		for i in range(_fw):
			if _fx(i) >= limit_x:
				outer[row_base + i] = 1
	return outer


func _compute_outer_perimeter_mask() -> PackedByteArray:
	## Flood-fill 4 hướng từ mép lưới mịn qua K_VOID và K_TREE để đánh dấu cồn cát rìa ngoài.
	var total := _fw * _fd
	var outer := PackedByteArray()
	outer.resize(total)
	var queue := PackedInt32Array()
	queue.resize(total)
	var head := 0
	var tail := 0

	for j in range(_fd):
		for i in range(_fw):
			if i > 0 and i < _fw - 1 and j > 0 and j < _fd - 1:
				continue
			var idx := j * _fw + i
			var kind := _fk[idx]
			if (kind == K_VOID or kind == K_TREE) and outer[idx] == 0:
				outer[idx] = 1
				queue[tail] = idx
				tail += 1

	const DIRS := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	while head < tail:
		var idx := queue[head]
		head += 1
		var ci := idx % _fw
		var cj := idx / _fw
		for d: Vector2i in DIRS:
			var ni := ci + d.x
			var nj := cj + d.y
			if ni < 0 or ni >= _fw or nj < 0 or nj >= _fd:
				continue
			var nb := nj * _fw + ni
			if outer[nb] == 0 and (_fk[nb] == K_VOID or _fk[nb] == K_TREE):
				outer[nb] = 1
				queue[tail] = nb
				tail += 1
	return outer


func _touches_playable(i: int, j: int, outer: PackedByteArray) -> bool:
	## Kiểm tra 8 ô lân cận xem ô rìa ngoài có chạm địa hình chơi được hoặc K_TREE nội địa hay không.
	for dj in range(-1, 2):
		var nj := j + dj
		if nj < 0 or nj >= _fd:
			continue
		var row_base := nj * _fw
		for di in range(-1, 2):
			if di == 0 and dj == 0:
				continue
			var ni := i + di
			if ni < 0 or ni >= _fw:
				continue
			var nb := row_base + ni
			if outer[nb] == 0 and _fk[nb] != K_VOID:
				return true
	return false


func _build_water_kill_zone(parent: Node3D) -> void:
	## Tạo WaterKillZone (instant_respawn) từ các ô K_WATER thu vào 1 ô (0.5m) và hạ đỉnh xuống dưới bờ/cầu/sen/thùng nổi.
	var kz := Area3D.new()
	kz.name = "WaterKillZone"
	kz.set_script(S_KILL)
	kz.set("instant_respawn", true)
	kz.collision_layer = 0
	kz.collision_mask = 3
	kz.monitoring = true
	kz.monitorable = false
	_add(parent, kz)

	var shape_idx := 0
	for j in range(1, _fd - 1):
		var run_start := -1
		var run_fl := 0
		var run_fb := 0
		for i in range(1, _fw):
			var valid := i < _fw - 1 and _is_inner_water_cell(i, j)
			var idx := j * _fw + i
			var fl := _fl[idx] if valid else 0
			var fb := _fb[idx] if valid else 0
			if valid and run_start != -1 and fl == run_fl and fb == run_fb:
				continue
			if run_start != -1:
				shape_idx = _emit_water_kill_run(kz, shape_idx, j, run_start, i - 1, run_fl, run_fb)
				run_start = -1
			if valid:
				run_start = i
				run_fl = fl
				run_fb = fb


func _is_inner_water_cell(i: int, j: int) -> bool:
	## Chỉ nhận ô nước mà cả 8 ô xung quanh đều là K_WATER để chừa mép bờ và các đảo nổi.
	for dj in range(-1, 2):
		var row_base := (j + dj) * _fw
		for di in range(-1, 2):
			if _fk[row_base + i + di] != K_WATER:
				return false
	return true


func _emit_water_kill_run(kz: Area3D, shape_idx: int, j: int, i0: int, i1: int, fl: int, fb: int) -> int:
	var top_y: float = _y(fb) - 0.28 - 0.55
	var bot_y: float = _y(fl) - 0.8
	var h := top_y - bot_y
	if h < 0.2:
		return shape_idx
	var cx := 0.5 * (_fx(i0) + _fx(i1))
	var cy := 0.5 * (top_y + bot_y)
	var cz := _fz(j)
	var sx := float(i1 - i0 + 1) * L.FS
	_add_wall_box(kz, "WaterKill_%d" % shape_idx, Vector3(cx, cy, cz), Vector3(sx, h, L.FS))
	return shape_idx + 1


func _add_wall_box(parent: Node3D, n: String, center: Vector3, size: Vector3, rot_y: float = 0.0) -> void:
	## Tạo CollisionShape3D dạng hộp (gán owner=_root để PackedScene lưu được).
	var cs := CollisionShape3D.new()
	cs.name = n
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	cs.position = center
	if absf(rot_y) > 0.0001:
		cs.rotation.y = rot_y
	_add(parent, cs)


func _collect_obstacle_circles_rec(node: Node, parent_xf: Transform3D, out: Array) -> void:
	for ch in node.get_children():
		if not (ch is Node3D):
			continue
		var n3 := ch as Node3D
		var wxf := parent_xf * n3.transform
		var nm := String(n3.name)
		if nm.begins_with("Checkpoint_") or nm.ends_with("Zone") or nm.begins_with("Arena"):
			if n3.get_child_count() > 0:
				_collect_obstacle_circles_rec(n3, wxf, out)
			continue
		# Tính footprint thực tế theo CollisionShape3D không phải Area3D hoặc MeshInstance3D nhỏ
		var is_leaf := (n3.get_script() != null or n3.scene_file_path != "" or nm.begins_with("FlankWall") or nm.begins_with("RockFlank") or nm == "Plinth" or nm == "AncientZipline")
		if is_leaf:
			var rad := 1.4
			var sc_xz := maxf(absf(wxf.basis.x.length()), absf(wxf.basis.z.length()))
			for c in n3.find_children("*", "CollisionShape3D", true, false):
				var cs := c as CollisionShape3D
				if cs.shape == null or (cs.get_parent() is Area3D):
					continue
				if cs.shape is BoxShape3D:
					var bs := (cs.shape as BoxShape3D).size
					rad = maxf(rad, maxf(bs.x, bs.z) * 0.55 * sc_xz)
				elif cs.shape is CylinderShape3D:
					rad = maxf(rad, ((cs.shape as CylinderShape3D).radius + 0.3) * sc_xz)
				elif cs.shape is SphereShape3D:
					rad = maxf(rad, ((cs.shape as SphereShape3D).radius + 0.3) * sc_xz)
			for c in n3.find_children("*", "MeshInstance3D", true, false):
				var mi := c as MeshInstance3D
				if mi.mesh != null and mi.visible:
					var ma := mi.get_aabb().size
					if ma.x < 18.0 and ma.z < 18.0:
						rad = maxf(rad, maxf(ma.x, ma.z) * 0.52 * sc_xz)
			out.append([Vector2(wxf.origin.x, wxf.origin.z), minf(rad, 9.0)])
		elif n3.get_child_count() > 0:
			_collect_obstacle_circles_rec(n3, wxf, out)


func _collect_placed_obstacles() -> Array:
	var out: Array = []
	for grp_name in ["Buildings", "Gameplay"]:
		var grp := _root.get_node_or_null(grp_name)
		if grp is Node3D:
			_collect_obstacle_circles_rec(grp, (grp as Node3D).transform, out)
	return out


func _build_decor() -> void:
	print("--- Tiến hành rải đồ trang trí DesertV3Decor ---")
	var placed := _collect_placed_obstacles()
	var items: Array = DECOR_BUILDER.new().scatter(self, placed)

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

	# Instance vào scene chính (đặt trước Gameplay để giữ thứ tự cây scene sạch)
	var decor_inst: Node3D = (load(DECOR_OUTPUT) as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	_add(_root, decor_inst)
	var gp_node := _root.get_node_or_null("Gameplay")
	if gp_node != null:
		_root.move_child(decor_inst, gp_node.get_index())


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
	print("--- Tiến hành dựng gameplay DesertV3Gameplay ---")
	GAMEPLAY_BUILDER.new().build(self, _root)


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

	# Vẽ vị trí Đại Kim Tự Tháp 3x (76m x 76m quanh PYRAMID_POS = (156, 7, -4))
	_draw_rect_outline_on_img(img, Rect2(118, -42, 76, 76), Color(1.0, 0.85, 0.1))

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


func _set_owner_recursive(node: Node, owner_node: Node) -> void:
	for c in node.get_children():
		if c.owner == null:
			c.owner = owner_node
		_set_owner_recursive(c, owner_node)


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
