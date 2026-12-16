class_name MountainBuilder
extends RefCounted

## Trình dựng Map 4 v3 (kiến trúc ForestTerrain 0.5m):
## Mặt cắt Nam (chân núi) -> Núi Giữa (y=11..13m) -> Thung Lũng Sông Xanh & Thác Nước (y=5m)
## -> Dãy Núi Cao Phía Bắc (y=13..39m) với 3 cửa hang lớn & cầu gỗ-đá Desert bắc ngang khe núi.

const L := preload("res://tools/mountain_layout.gd")
const DECOR_BUILDER := preload("res://tools/mountain_decor.gd")
const VISIBILITY := preload("res://tools/mountain_visibility.gd")
const GAMEPLAY_BUILDER := preload("res://tools/mountain_gameplay.gd")
const TERRAIN_SCRIPT := preload("res://components/terrain/forest_terrain.gd")
const TERRAIN_DATA_SCRIPT := preload("res://components/terrain/forest_terrain_data.gd")
const DESERT_STAIR_SCRIPT := preload("res://entities/objects/desert/desert_stair.gd")

const OUTPUT := "res://levels/mountain/mountain_region.tscn"
const TERRAIN_DATA_PATH := "res://levels/mountain/mountain_region_terrain.res"
const SHADOW_MESH_PATH := "res://levels/mountain/mountain_region_shadow.res"
const DECOR_OUTPUT := "res://levels/mountain/mountain_region_decor.scn"
const DEBUG_PNG_PATH := ".superpowers/sdd/2026-11-24-mountain-region/debug_mountain_map.png"

const TERRAIN_MAT := "res://assets/materials/mountain_terrain_material.tres"
const LAVA_MAT := "res://assets/materials/mountain_lava_material.tres"
const WATER_MAT := "res://assets/materials/flow_water_material.tres"
const S_LEVEL := "res://scripts/level.gd"

const FLOW_WATER_SCENE := "res://entities/objects/water/flow_water.tscn"
const FLOW_FALL_SCENE := "res://entities/objects/water/flow_waterfall.tscn"
const STAIR_SCENE := "res://entities/objects/desert/desert_stair.tscn"
const LOG_BRIDGE_SCENE := "res://entities/objects/desert/desert_log_bridge.tscn"
const STEPPING_STONE_SCENE := "res://entities/objects/mountain/basalt_stepping_stone.tscn"
const S_RISING_STONES := "res://components/mountain/mountain_rising_stones.gd"
const CAVE_ARCH_SCENE := "res://entities/objects/mountain/mountain_cave_arch.tscn"

const K_GROUND := 0
const K_TREE := 1
const K_WATER := 2
const K_STAIR := 3
const K_LAVA := 4
const K_VOID := 255

## Hướng đèn mặt trời (trục z = hướng về phía mặt trời)
## Giờ của map lúc dựng: DAY / NIGHT
const TIME_OF_DAY := MountainMood.TimeOfDay.NIGHT
const SUN_BASIS := Basis(
	Vector3(0.81915206, 0, 0.57357645),
	Vector3(0.4698463, 0.57357645, -0.6710101),
	Vector3(-0.32898995, 0.81915206, 0.46984634))

var _rng := RandomNumberGenerator.new()
var _land: PackedVector2Array
var paths := {}
var sloped_paths := {}
var gorges := {}
var lava_rivers := {}
var lava_spans := {}   # tên sông → vectơ tim dòng → mép trái ở từng điểm (sông khai báo bằng mặt cắt)
var fresh_rivers := {}

var _fw := L.FW
var _fd := L.FD
var _fk := PackedByteArray()
var _fl := PackedInt32Array()
var _fb := PackedInt32Array()
var _fdirt := PackedFloat32Array()
var _fpaving := PackedFloat32Array()
var _fbasalt := PackedFloat32Array()
var _fy := PackedFloat32Array()
var _target_y := PackedFloat32Array()
var _has_target_y := PackedByteArray()
var _ridge_seed := PackedByteArray()
var _cliff_lock := PackedByteArray()
var _d_play := PackedInt32Array()
## Vách nam cắt thấp (`_cut_south_cliffs`): độ cao trước khi cắt, ô bị cắt (1)
var _fy_uncut := PackedFloat32Array()
var _south_cut := PackedByteArray()
## Tường vô hình quanh vùng chơi (`_mark_play_bounds`): ô đặt tường → độ cao chỗ đứng cao nhất nhảy tới được ô đó
var _bound_cells := {}
## Mọi ô Foxy tới được (đứng, nhảy ngang qua, rơi xuống) → độ cao chỗ đứng cao nhất bay tới đó (`_flood_bounds`)
var _air_y := {}
## Phần map camera có thể thấy (`_setup_visibility`)
var _vis: VISIBILITY
var _ramp := {}
var _tdata: ForestTerrainData
var _root: Node3D

static var _cached_terrain_data: ForestTerrainData


static func get_terrain_data() -> ForestTerrainData:
	if _cached_terrain_data == null and ResourceLoader.exists(TERRAIN_DATA_PATH):
		_cached_terrain_data = ResourceLoader.load(TERRAIN_DATA_PATH) as ForestTerrainData
	return _cached_terrain_data


static func terrain_height_at(x: float, z: float) -> float:
	var td := get_terrain_data()
	if td != null:
		return td.height_at(x, z)
	return L.approx_height_at(x, z)


static func p_at(x: float, z: float, dy: float = 0.0) -> Vector3:
	return Vector3(x, terrain_height_at(x, z) + dy, z)


func build(output := OUTPUT) -> Error:
	print("--- Khởi chạy MountainBuilder.build() (v5 — Vertical Mountain Ascent) ---")
	_cached_terrain_data = null
	_rng.seed = 20261124

	_parse_layout()
	_build_fine()
	_export_diagnostic_png()
	_setup_visibility()

	_root = Node3D.new()
	_root.name = "MountainRegion"
	_root.set_script(load(S_LEVEL))
	_root.set("play_bounds", _play_rect())

	_build_environment()
	_build_terrain()
	_build_stairs()
	_build_bridges()
	_build_fresh_water_and_falls()
	_build_lava()
	_build_stepping_stones()
	_build_buildings()
	_build_border_walls()
	_build_play_bound_walls()
	_build_gameplay()
	_build_torches()
	_build_decor()
	_prune_props()
	_prune_terrain()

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


func _parse_layout() -> void:
	_land = PackedVector2Array(_rough(_smooth(_v2(L.LAND), true), 2.0, 17))
	for p in L.PATHS:
		paths[p[0]] = PackedVector2Array(_smooth(_v2(p[3]), false))
	for sp in L.SLOPED_PATHS:
		sloped_paths[sp[0]] = _smooth_v3(sp[2], 0.8)
	for g in L.GORGES:
		gorges[g[0]] = PackedVector2Array(_smooth(_v2(g[3]), false))
	for w in L.LAVA_RIVERS:
		if (w[4][0] as Array).size() == 4:
			_parse_lava_sections(String(w[0]), w[4])
		else:
			lava_rivers[w[0]] = PackedVector2Array(_smooth(_v2(w[4]), false))
	for fw_def in L.FRESH_RIVERS:
		fresh_rivers[fw_def[0]] = PackedVector2Array(_smooth(_v2(fw_def[4]), false))


func _build_fine(save_to_disk: bool = true) -> void:
	var n := _fw * _fd
	_fk.resize(n)
	_fl.resize(n)
	_fb.resize(n)
	_fdirt.resize(n)
	_fpaving.resize(n)
	_fbasalt.resize(n)
	_fy.resize(n)
	_target_y.resize(n)
	_has_target_y.resize(n)
	_ridge_seed.resize(n)
	_cliff_lock.resize(n)
	_d_play.resize(n)

	_fk.fill(K_VOID)
	_fl.fill(8)
	_fb.fill(0)
	_fdirt.fill(0.0)
	_fpaving.fill(0.0)
	_fbasalt.fill(0.0)
	_fy.fill(L.VOID_Y)
	_target_y.fill(0.0)
	_has_target_y.fill(0)
	_ridge_seed.fill(0)
	_cliff_lock.fill(0)
	_d_play.fill(9999)
	_ramp.clear()

	# 1. Đất liền, Sống Núi Vừa (50%) & 3 Đại Khối Núi Cao (40%)
	for j in _fd:
		for i in _fw:
			var pos := Vector2(_fx(i), _fz(j))
			if Geometry2D.is_point_in_polygon(pos, _land) or Geometry2D.is_point_in_polygon(pos + Vector2(0.013, 0.017), _land):
				_fk[j * _fw + i] = K_TREE
	for mr in L.MID_RIDGES:
		_seed_ridge_poly(_blob(mr[0], mr[1], mr[2], mr[3], mr[5]), mr[4])
	for rb in L.RIDGE_BLOBS:
		_seed_ridge_poly(_blob(rb[0], rb[1], rb[2], rb[3], rb[5]), rb[4])

	# 2. Các bãi hoạt động chính (Hub, Đấu trường, Sân hang, Nền lò rèn)
	for zn in L.ZONES:
		_fpoly(_blob(zn[2], zn[3], zn[4], zn[5], zn[6]), K_GROUND, zn[1], 0)

	# 3. Đường mòn đất phẳng & Đại lộ đá lát
	for p in L.PATHS:
		_fline(paths[p[0]], p[2], K_GROUND, p[1], 0, (p[4] == "paving"))

	# Đá lát điểm nhấn & bazan tại các bãi ngoài trời v6 (260x368m)
	_mark_splat_blob(0, 152, 13, 11, 101, true, false)        # Trạm thợ rèn Chân Núi
	_mark_splat_blob(53, -96, 8, 6, 501, true, false)         # Thềm Ra Hang Pha Lê
	_mark_splat_blob(12, -112, 13, 10, 502, true, true)       # Cánh Đồng Thiên Thạch
	_mark_splat_blob(-30, -120, 8, 5, 505, true, true)        # Thềm Cửa Mỏ Dung Nham
	_mark_splat_blob(26, -146, 14, 12, 602, true, false)      # Đấu trường Đỉnh Lò Rèn
	_mark_splat_blob(70, -154, 18, 16, 604, true, true)       # Nền Đại Lò Rèn Đỉnh Núi
	# Bãi giữa thiên nhiên: đất nện, chỉ lát đá quanh cơ quan
	for c in L.NATURAL_CLEARINGS:
		_mark_splat_clearing(c[0], c[1], c[2], c[3], c[4])
	for p in L.STONE_PADS:
		_mark_splat_pad(p[0], p[1], p[2], p[3])
	_paint_ne_volcanic_zone()

	# 4. Sông Núi Xanh, Sông Dung Nham & Khe Núi Tự Nhiên (0 hố K_VOID)
	for fw_def in L.FRESH_RIVERS:
		_fwater_line(fresh_rivers[fw_def[0]], fw_def[3], K_WATER, fw_def[1], fw_def[2])
	for w in L.LAVA_RIVERS:
		if lava_spans.has(w[0]):
			_fpoly(_lava_outline(String(w[0])), K_LAVA, w[1], w[2])
		else:
			_fwater_line(lava_rivers[w[0]], w[3], K_LAVA, w[1], w[2], float(w[5]) if w.size() > 5 else -1.0)
	_ensure_liquid_banks()
	_carve_gorges()

	# Chừa vững 2 đầu bờ đất cho cầu gỗ-đá, cầu bản lề, cột đổ & công trình
	_stamp_bridge_and_pad_landings()

	# 5. Thềm cửa hang đặc lưng núi (10 cổng chuyển cảnh sang `mountain_caves.tscn`) & vách thác
	_carve_waterfall_cliffs()

	# 6. Cầu thang kiến trúc & Đường mòn dốc liên tục + Bậc đất cũ mòn
	for s in L.STAIRS:
		_stair_band(s)
	_apply_sloped_paths()
	_stamp_cave_arch_aprons()

	# 7. Dựng địa hình phân hóa sống núi (Ridged Relief) & làm mịn có kiểm soát
	_build_mountain_relief()
	_apply_rock_undulation()
	_cut_south_cliffs()
	_shape_mist_pits()
	_shape_forge_ground()
	_mark_play_bounds()

	# 8. Thống kê tỷ lệ 10% Đồng bằng / 50% Núi vừa / 40% Núi cao
	_log_terrain_area_ratios()

	# Chuyển thành ForestTerrainData
	var splat := _build_splat_bytes()
	_tdata = TERRAIN_DATA_SCRIPT.new()
	_tdata.origin = Vector2(L.OX, L.OZ)
	_tdata.spacing = L.FS
	_tdata.width = _fw
	_tdata.depth = _fd
	_tdata.heights = _fy
	_tdata.splat = splat

	if save_to_disk:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(TERRAIN_DATA_PATH.get_base_dir()))
		var err := ResourceSaver.save(_tdata, TERRAIN_DATA_PATH, ResourceSaver.FLAG_COMPRESS)
		if err != OK:
			push_error("Lưu terrain data thất bại: %s" % error_string(err))
		else:
			_cached_terrain_data = _tdata
			print("✓ Đã lưu %s" % TERRAIN_DATA_PATH)


func _stamp_bridge_and_pad_landings() -> void:
	# Tầng 1: Bờ Nam & Bắc khe LowerTopple (MountainTopplePillar_NW) + Bridge_LowerCreek
	_fill_ground_rect(-49.0, 75.0, -39.0, 82.0, 6, false)
	_fill_ground_rect(-50.0, 54.0, -39.0, 60.0, 6, false)
	_fill_ground_rect(-29.0, 79.0, -22.0, 87.0, 6, false)
	# Tầng 1: Bridge_LowerGorge qua SongNuiXanh + Hẻm núi khép kín trước Mỏ 1 & Hầm Secret01
	_fill_ground_rect(-10.0, 82.0, -3.5, 90.0, 6, false)
	_fill_ground_rect(6.5, 80.0, 14.0, 88.0, 6, false)
	_stamp_mine1_canyon_enclosure()
	_stamp_secret01_choke_canyon()
	# Tầng 3: Bridge_MidPlateau qua Gorge_MidPlateau
	_fill_ground_rect(-1.0, -9.5, 7.0, -0.5, 14, false)
	_fill_ground_rect(19.0, -9.5, 26.0, -0.5, 14, false)
	# Tầng 3: Khe Secret 02
	_fill_ground_rect(56.0, -10.0, 60.5, 0.0, 15, false)
	_fill_ground_rect(75.5, -11.0, 85.0, 1.0, 15, true)
	# Tầng 5: Hai bờ Parkour Sông Dung Nham Thượng (z = -112) & bờ Cột Đổ tắt (z = -106)
	_fill_ground_rect(20.0, -118.0, 25.0, -104.0, 27, false)
	_fill_ground_rect(42.0, -118.0, 49.0, -104.0, 27, false)
	# Tầng 7: Đỉnh Núi, Tiền Sảnh Đại Cổng, Đấu Trường Đỉnh, Bridge_ForgeChasm & Đại Lò Rèn
	_fill_ground_rect(-14.0, -151.0, 10.5, -137.0, 34, true)
	_fill_ground_rect(13.5, -156.0, 39.5, -136.0, 35, true)
	_fill_ground_rect(51.5, -151.0, 57.5, -141.0, 35, true)
	_fill_ground_rect(61.0, -166.0, 83.0, -141.0, 37, true)


func _stamp_mine1_canyon_enclosure() -> void:
	# Dựng hẻm núi hình chữ U tự nhiên nối liền từ bờ sông phía Tây sang dãy núi Đông, chỉ chừa họng dốc đặt cổng đá Mine1Gate
	_fill_ground_rect(21.7, 65.5, 25.3, 71.5, 6, true)
	var sp_pts: PackedVector3Array = sloped_paths.get("Slope_Lower_ToMine1", PackedVector3Array())
	var j0 := maxi(0, floori((46.0 - L.OZ) / L.FS))
	var j1 := mini(_fd - 1, ceili((84.0 - L.OZ) / L.FS))
	var i0 := maxi(0, floori((-4.0 - L.OX) / L.FS))
	var i1 := mini(_fw - 1, ceili((68.0 - L.OX) / L.FS))
	for j in range(j0, j1 + 1):
		var pz := _fz(j)
		var x_river := -6.0 + (pz - 62.0) * 0.35
		for i in range(i0, i1 + 1):
			var k := j * _fw + i
			if _fk[k] == K_VOID or _fk[k] == K_WATER or _fk[k] == K_LAVA or _fk[k] == K_STAIR:
				continue
			var px := _fx(i)
			if px < x_river + 2.5:
				continue
			var wob := sin(px * 0.21) * 1.1 + cos(px * 0.37) * 0.6
			var z_south_limit: float
			if px < 23.5:
				z_south_limit = maxf(72.0, 73.5 + wob)
			elif px < 36.0:
				z_south_limit = lerpf(72.5, 76.0, (px - 23.5) / 12.5) + wob
			else:
				z_south_limit = lerpf(76.0, 84.0, (px - 36.0) / 32.0) + wob
			if pz > z_south_limit:
				continue
			if px <= 15.0 and pz >= 76.5:
				continue
			if Vector2((px - 22.0) / 12.5, (pz - 82.0) / 9.5).length() <= 1.0:
				continue
			if Vector2((px - 24.0) / 8.6, (pz - 59.5) / 5.6).length() <= 1.0:
				continue
			if sp_pts.size() >= 2:
				var p2 := Vector2(px, pz)
				var d_throat := INF
				for s in sp_pts.size() - 1:
					var a2 := Vector2(sp_pts[s].x, sp_pts[s].z)
					var b2 := Vector2(sp_pts[s + 1].x, sp_pts[s + 1].z)
					d_throat = minf(d_throat, p2.distance_to(Geometry2D.get_closest_point_to_segment(p2, a2, b2)))
				if d_throat <= 1.85:
					continue
			var t_north := clampf((66.0 - pz) / 16.0, 0.0, 1.0)
			var t_west := clampf((14.0 - px) / 14.0, 0.0, 1.0)
			var t_east := clampf((px - 34.0) / 28.0, 0.0, 1.0)
			var h_wall := roundi(11.0 + maxf(t_north * 9.0, maxf(t_west * 5.0, t_east * 8.0)))
			_fk[k] = K_TREE
			_fl[k] = maxi(_fl[k], h_wall)
			_ridge_seed[k] = 1
			_cliff_lock[k] = 0


func _stamp_secret01_choke_canyon() -> void:
	# Bao bọc cửa hang Secret01 (37.5, 150) bằng gò đá chữ U, chỉ mở họng hướng Tây nơi đặt Secret01_CrackedBoulder
	var j0 := maxi(0, floori((140.0 - L.OZ) / L.FS))
	var j1 := mini(_fd - 1, ceili((159.0 - L.OZ) / L.FS))
	var i0 := maxi(0, floori((30.0 - L.OX) / L.FS))
	var i1 := mini(_fw - 1, ceili((52.0 - L.OX) / L.FS))
	for j in range(j0, j1 + 1):
		var pz := _fz(j)
		for i in range(i0, i1 + 1):
			var k := j * _fw + i
			if _fk[k] == K_VOID or _fk[k] == K_WATER or _fk[k] == K_LAVA or _fk[k] == K_STAIR:
				continue
			var px := _fx(i)
			var hill_norm := Vector2((px - 41.0) / 10.5, (pz - 149.5) / 9.2).length()
			if hill_norm > 1.0 + sin(px * 0.35 + pz * 0.25) * 0.08:
				continue
			if px <= 38.5 and absf(pz - 150.0) <= 1.85:
				continue
			var h_wall := 6 if (pz > 151.85 and px <= 38.5) else 8
			_fk[k] = K_TREE
			_fl[k] = maxi(_fl[k], h_wall)
			_ridge_seed[k] = 1
			_cliff_lock[k] = 0


func _carve_gorges() -> void:
	for g in L.GORGES:
		var pts: PackedVector2Array = gorges[g[0]]
		var r := float(g[1]) * 0.5
		var h_bed := int(g[2])
		for s in pts.size() - 1:
			var p0 := pts[s]
			var p1 := pts[s + 1]
			var lo := p0.min(p1) - Vector2(r + 2.0, r + 2.0)
			var hi := p0.max(p1) + Vector2(r + 2.0, r + 2.0)
			var i0 := maxi(0, floori((lo.x - L.OX) / L.FS))
			var i1 := mini(_fw - 1, ceili((hi.x - L.OX) / L.FS))
			var j0 := maxi(0, floori((lo.y - L.OZ) / L.FS))
			var j1 := mini(_fd - 1, ceili((hi.y - L.OZ) / L.FS))
			for j in range(j0, j1 + 1):
				for i in range(i0, i1 + 1):
					var k := j * _fw + i
					if _fk[k] == K_VOID or _fk[k] == K_WATER or _fk[k] == K_LAVA:
						continue
					var m := Vector2(_fx(i), _fz(j))
					var d := m.distance_to(Geometry2D.get_closest_point_to_segment(m, p0, p1))
					if d <= r:
						_fk[k] = K_GROUND
						_fl[k] = h_bed
						_cliff_lock[k] = 1
						_fbasalt[k] = maxf(_fbasalt[k], 0.18)


func _ensure_liquid_banks() -> void:
	for j in _fd:
		for i in _fw:
			var k := j * _fw + i
			var kk := _fk[k]
			if kk != K_LAVA and kk != K_WATER:
				continue
			var bank_h := _fb[k]
			for dj in range(-5, 6):
				var nj: int = j + dj
				if nj < 0 or nj >= _fd:
					continue
				for di in range(-5, 6):
					var ni: int = i + di
					if ni < 0 or ni >= _fw:
						continue
					if di * di + dj * dj > 28:
						continue
					var nk := nj * _fw + ni
					var nkk := _fk[nk]
					if nkk == K_GROUND:
						if not L.is_in_flat_pad(_fx(ni), _fz(nj)):
							_fl[nk] = maxi(_fl[nk], bank_h)
					elif nkk == K_TREE:
						_fl[nk] = maxi(_fl[nk], bank_h)
					if kk == K_LAVA and (nkk == K_GROUND or nkk == K_TREE):
						_fbasalt[nk] = maxf(_fbasalt[nk], 0.58)


func _stamp_cave_arch_aprons() -> void:
	# San phẳng thềm đá trước mặt (+Z của cổng) và dựng vách núi đặc sau lưng từng vòm cửa hang
	var pad_levels := {
		"Portal_Mine1_South": 7,
		"Portal_Mine1_North": 14,
		"Portal_Crystal2_South": 18,
		"Portal_Crystal2_East": 25,
		"Portal_Magma3_South": 29,
		"Portal_Magma3_East": 34,
		"Portal_Secret01": 2,
		"Portal_PocketWaterfall": 6,
		"Portal_PocketMidCliff": 15,
		"Portal_PocketVolcano": 27,
	}
	for cp: Array in L.EXTERIOR_CAVE_PORTALS:
		var pname := String(cp[0])
		var ax := float(cp[1])
		var az := float(cp[2])
		var fwd_rad := deg_to_rad(float(cp[3]))
		var fwd := Vector2(sin(fwd_rad), cos(fwd_rad))
		var perp := Vector2(fwd.y, -fwd.x)
		var h_pad := int(pad_levels.get(pname, 6))
		var front_max := 2.0 if pname == "Portal_Crystal2_South" else 4.5
		var u_front := 1.85 if pname == "Portal_Secret01" else 3.0

		var i0 := maxi(0, floori((ax - 7.5 - L.OX) / L.FS))
		var i1 := mini(_fw - 1, ceili((ax + 7.5 - L.OX) / L.FS))
		var j0 := maxi(0, floori((az - 7.5 - L.OZ) / L.FS))
		var j1 := mini(_fd - 1, ceili((az + 7.5 - L.OZ) / L.FS))
		for j in range(j0, j1 + 1):
			for i in range(i0, i1 + 1):
				var k := j * _fw + i
				if _fk[k] == K_VOID or _fk[k] == K_STAIR or _fk[k] == K_WATER or _fk[k] == K_LAVA:
					continue
				var rel := Vector2(_fx(i) - ax, _fz(j) - az)
				var s := rel.dot(fwd)
				var u := absf(rel.dot(perp))
				if s >= -1.2 and s <= front_max and u <= u_front:
					_fk[k] = K_GROUND
					_fl[k] = h_pad
					_has_target_y[k] = 0
					_fpaving[k] = maxf(_fpaving[k], 0.92)
					_cliff_lock[k] = 0
				elif s >= -6.2 and s < -1.2 and u <= 5.8:
					_fk[k] = K_TREE
					_fl[k] = maxi(_fl[k], h_pad + 6)
					_has_target_y[k] = 0
					_ridge_seed[k] = 1
					_cliff_lock[k] = 1
				elif s >= -3.5 and s <= 0.8 and u > u_front and u <= 5.8:
					_fk[k] = K_TREE
					_fl[k] = maxi(_fl[k], h_pad + 5)
					_has_target_y[k] = 0
					_ridge_seed[k] = 1
					_cliff_lock[k] = 1


func _build_enclosures() -> void:
	for enc in L.ENCLOSURES:
		var fc: Vector2 = enc["floor_center"]
		var rx: float = float(enc["inner_rx"])
		var rz: float = float(enc["inner_rz"])
		var wt: float = float(enc["wall_thick"])
		var h_floor: int = int(enc["h_floor"])
		var h_wall: int = int(enc["h_wall"])
		var mouths: Array = enc.get("mouths", [])
		if mouths.is_empty() and enc.has("mouth_center"):
			mouths = [{"dir": enc["mouth_dir"], "center": enc["mouth_center"], "width": enc["mouth_width"]}]

		var pad := wt + 4.5
		var i0 := maxi(0, floori((fc.x - rx - pad - L.OX) / L.FS))
		var i1 := mini(_fw - 1, ceili((fc.x + rx + pad - L.OX) / L.FS))
		var j0 := maxi(0, floori((fc.y - rz - pad - L.OZ) / L.FS))
		var j1 := mini(_fd - 1, ceili((fc.y + rz + pad - L.OZ) / L.FS))
		for j in range(j0, j1 + 1):
			for i in range(i0, i1 + 1):
				var p := Vector2(_fx(i), _fz(j))
				var rel := p - fc
				var norm := Vector2(rel.x / rx, rel.y / rz).length()
				var k := j * _fw + i
				if norm <= 1.0:
					_fk[k] = K_GROUND
					_fl[k] = h_floor
					continue
				var in_mouth := false
				for m in mouths:
					var m_c: Vector2 = m["center"]
					var m_w: float = float(m["width"])
					var d_str: String = String(m["dir"])
					var dir_v := Vector2(0, 1) if d_str == "S" else (Vector2(0, -1) if d_str == "N" else (Vector2(1, 0) if d_str == "E" else Vector2(-1, 0)))
					var perp := Vector2(-dir_v.y, dir_v.x)
					var m_rel := p - m_c
					if absf(m_rel.dot(perp)) <= m_w * 0.5 and absf(m_rel.dot(dir_v)) <= wt + 4.0:
						in_mouth = true
						break
				if in_mouth:
					_fk[k] = K_GROUND
					_fl[k] = h_floor
					_fpaving[k] = maxf(_fpaving[k], 0.85)
					continue
				var d_out := (norm - 1.0) * minf(rx, rz)
				if d_out <= wt:
					if _fk[k] == K_GROUND and _fl[k] <= h_floor + 1 and norm > 1.02:
						continue
					_fk[k] = K_TREE
					_fl[k] = h_wall
					_ridge_seed[k] = 1
					_cliff_lock[k] = 1


func _apply_enclosure_heights() -> void:
	pass


func _sample_feed_stream_3d(steps: int = 48) -> PackedVector3Array:
	var raw := L.WATERFALL_FEED_STREAM
	var m := raw.size()
	var out := PackedVector3Array()
	if m < 2:
		return out
	out.resize(steps + 1)
	var segs := m - 1
	for idx in range(steps + 1):
		var u := (float(idx) / float(steps)) * float(segs)
		var i1 := mini(int(floor(u)), segs - 1)
		var t := u - float(i1)
		var t2 := t * t
		var t3 := t2 * t
		var p0: Vector3 = raw[maxi(i1 - 1, 0)]
		var p1: Vector3 = raw[i1]
		var p2: Vector3 = raw[mini(i1 + 1, m - 1)]
		var p3: Vector3 = raw[mini(i1 + 2, m - 1)]
		out[idx] = 0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3)
	return out


func _closest_feed_stream_sample(p2: Vector2, feed_pts: PackedVector3Array) -> Vector3:
	var best_d := INF
	var best_y := 34.85
	var best_t := 0.0
	var seg_count := feed_pts.size() - 1
	if seg_count <= 0:
		return Vector3(best_d, best_y, best_t)
	for idx in seg_count:
		var a3 := feed_pts[idx]
		var b3 := feed_pts[idx + 1]
		var a2 := Vector2(a3.x, a3.z)
		var b2 := Vector2(b3.x, b3.z)
		var ab := b2 - a2
		var seg_t := clampf((p2 - a2).dot(ab) / maxf(0.0001, ab.length_squared()), 0.0, 1.0)
		var cp := a2 + ab * seg_t
		var d := p2.distance_to(cp)
		if d < best_d:
			best_d = d
			best_y = lerpf(a3.y, b3.y, seg_t)
			best_t = (float(idx) + seg_t) / float(seg_count)
	return Vector3(best_d, best_y, best_t)


func _carve_waterfall_cliffs() -> void:
	for f in L.WATERFALLS:
		var origin := Vector2(float(f[1]), float(f[2]))
		var half_w := float(f[3]) * 0.5
		var h_top := int(f[4])
		var h_bot := int(f[5])
		var fdir := (f[6] as Vector2).normalized()
		var perp := Vector2(fdir.y, -fdir.x)

		var i0 := maxi(0, floori((origin.x - 10.0 - L.OX) / L.FS))
		var i1 := mini(_fw - 1, ceili((origin.x + 10.0 - L.OX) / L.FS))
		var j0 := maxi(0, floori((origin.y - 10.0 - L.OZ) / L.FS))
		var j1 := mini(_fd - 1, ceili((origin.y + 10.0 - L.OZ) / L.FS))
		for j in range(j0, j1 + 1):
			for i in range(i0, i1 + 1):
				var k := j * _fw + i
				if _fk[k] == K_VOID or _fk[k] == K_STAIR:
					continue
				var rel := Vector2(_fx(i), _fz(j)) - origin
				var s := rel.dot(fdir)
				var u := rel.dot(perp)
				if s >= -4.5 and s <= -0.25 and absf(u) <= half_w + 0.4:
					_fk[k] = K_TREE
					_fl[k] = h_top
					_ridge_seed[k] = 1
					_cliff_lock[k] = 1
				elif s >= -5.5 and s <= -0.35 and absf(u) > half_w + 0.4 and absf(u) <= half_w + 2.4 and _fk[k] != K_WATER:
					_fk[k] = K_TREE
					_fl[k] = maxi(_fl[k], h_top + 1)
					_ridge_seed[k] = 1
					_cliff_lock[k] = 1
				elif s >= 0.55 and s <= 4.2 and absf(u) <= half_w + 1.4:
					_fk[k] = K_WATER
					_fl[k] = maxi(0, h_bot - 2)
					_fb[k] = h_bot
					_cliff_lock[k] = 1

	# Khắc bậc đá & hố hứng dung nham cho ThacDungNham_KheDrop (34.5, -124.0) hướng Nam
	var kd_origin := _khe_drop_lip()
	var kd_i0 := maxi(0, floori((kd_origin.x - 18.0 - L.OX) / L.FS))
	var kd_i1 := mini(_fw - 1, ceili((kd_origin.x + 18.0 - L.OX) / L.FS))
	var kd_j0 := maxi(0, floori((kd_origin.y - 10.0 - L.OZ) / L.FS))
	var kd_j1 := mini(_fd - 1, ceili((kd_origin.y + 10.0 - L.OZ) / L.FS))
	for j in range(kd_j0, kd_j1 + 1):
		for i in range(kd_i0, kd_i1 + 1):
			var k := j * _fw + i
			if _fk[k] == K_VOID or _fk[k] == K_STAIR:
				continue
			var rock := _khe_drop_rock(_fx(i), _fz(j), _fk[k] == K_LAVA)
			if rock > 0.0:
				_fk[k] = K_TREE
				_fl[k] = 31 if rock < 64.4 else 32
				_ridge_seed[k] = 1
				_cliff_lock[k] = 1
			elif absf(_fx(i) - kd_origin.x) <= 7.5 and _fz(j) > kd_origin.y - 0.2 and _fz(j) <= kd_origin.y + 1.5:
				# Chân thác: lòng Sông Thượng ăn sát vách ngưỡng đá
				_fk[k] = K_LAVA
				_fl[k] = 24
				_fb[k] = 27
				_cliff_lock[k] = 1

	var feed_pts := _sample_feed_stream_3d(48)
	var wf_origin := Vector2(float(L.WATERFALLS[0][1]), float(L.WATERFALLS[0][2]))
	var wf_dir := (L.WATERFALLS[0][6] as Vector2).normalized()
	var lk_cx := float(L.HILLTOP_LAKE[1])
	var lk_cz := float(L.HILLTOP_LAKE[2])
	var lk_rx := float(L.HILLTOP_LAKE[3])
	var lk_rz := float(L.HILLTOP_LAKE[4])
	var lk_h_bank := roundi((float(L.HILLTOP_LAKE[5]) + 1.0 - 1.0) * 0.5)
	var lki0 := maxi(0, floori((lk_cx - lk_rx * 1.45 - L.OX) / L.FS))
	var lki1 := mini(_fw - 1, ceili((lk_cx + lk_rx * 1.45 - L.OX) / L.FS))
	var lkj0 := maxi(0, floori((lk_cz - lk_rz * 1.45 - L.OZ) / L.FS))
	var lkj1 := mini(_fd - 1, ceili((lk_cz + lk_rz * 1.45 - L.OZ) / L.FS))
	for j in range(lkj0, lkj1 + 1):
		for i in range(lki0, lki1 + 1):
			var k := j * _fw + i
			if _fk[k] == K_VOID or _fk[k] == K_STAIR or _fk[k] == K_WATER:
				continue
			var px := _fx(i)
			var pz := _fz(j)
			var norm := Vector2((px - lk_cx) / lk_rx, (pz - lk_cz) / lk_rz).length()
			if norm <= 1.38:
				_fk[k] = K_TREE
				_fl[k] = maxi(_fl[k], lk_h_bank)
				_ridge_seed[k] = 1
				_cliff_lock[k] = 1

	var fi0 := maxi(0, floori((lk_cx - 6.0 - L.OX) / L.FS))
	var fi1 := mini(_fw - 1, ceili((wf_origin.x + 9.0 - L.OX) / L.FS))
	var fj0 := maxi(0, floori((lk_cz - 6.0 - L.OZ) / L.FS))
	var fj1 := mini(_fd - 1, ceili((wf_origin.y + 4.0 - L.OZ) / L.FS))
	for j in range(fj0, fj1 + 1):
		for i in range(fi0, fi1 + 1):
			var k := j * _fw + i
			if _fk[k] == K_VOID or _fk[k] == K_STAIR or _fk[k] == K_WATER:
				continue
			var px := _fx(i)
			var pz := _fz(j)
			if Vector2((px - lk_cx) / (lk_rx + 1.0), (pz - lk_cz) / (lk_rz + 1.0)).length() <= 1.0:
				continue
			var p2 := Vector2(px, pz)
			if (p2 - wf_origin).dot(wf_dir) > -0.25:
				continue
			var samp := _closest_feed_stream_sample(p2, feed_pts)
			var hw := lerpf(2.2, 2.8, samp.z)
			if samp.x <= hw + 0.4:
				_fk[k] = K_TREE
				_fl[k] = roundi((samp.y - 1.0) * 0.5)
				_ridge_seed[k] = 1
				_cliff_lock[k] = 1
			elif samp.x <= hw + 2.6:
				_fk[k] = K_TREE
				_fl[k] = maxi(_fl[k], ceili((samp.y + 0.9 - 1.0) * 0.5))
				_ridge_seed[k] = 1
				_cliff_lock[k] = 1


## Giữa mép thác `ThacDungNham_KheDrop`
func _khe_drop_lip() -> Vector2:
	for f: Array in L.LAVA_FALLS:
		if f[0] == "ThacDungNham_KheDrop":
			return f[1]
	return Vector2.ZERO


## Khối đá đỡ thác `ThacDungNham_KheDrop` (hướng nam, rộng bằng lòng Sông Thượng): ngưỡng đá ngay dưới mặt dung nham cho dòng
## tràn qua, hai vai đá ôm hai mép thác và nhô ra trước mặt thác. Trả về độ cao đá, 0 = không thuộc khối này.
func _khe_drop_rock(x: float, z: float, is_lava: bool) -> float:
	const HALF := 7.3        # nửa lòng thác
	const SILL := 2.6        # bề dày ngưỡng đá
	const SHOULDER := 3.6    # bề rộng vai đá
	const JUT := 2.1         # vai đá nhô ra trước mép thác
	var lip := _khe_drop_lip()
	var s := z - lip.y
	var u := absf(x - lip.x)
	if u <= HALF:
		return 63.95 if s >= -SILL and s <= -0.2 else 0.0
	var out := u - HALF
	# Vai đá bo tròn phía trước, mép lồi lõm theo cột bazan
	var front := JUT - out * out * 0.22 + 0.45 * sin(x * 2.3)
	if s < -5.5 or s > front or out > SHOULDER or (is_lava and s < -0.2):
		return 0.0
	return 65.6 + 0.5 * sin(x * 1.7 + z * 0.9) - 0.9 * maxf(0.0, s) - 0.35 * maxf(0.0, out - 1.5)


func _apply_waterfall_cliff_heights() -> void:
	for f in L.WATERFALLS:
		var origin := Vector2(float(f[1]), float(f[2]))
		var half_w := float(f[3]) * 0.5
		var h_top := int(f[4])
		var fdir := (f[6] as Vector2).normalized()
		var perp := Vector2(fdir.y, -fdir.x)

		var i0 := maxi(0, floori((origin.x - 10.0 - L.OX) / L.FS))
		var i1 := mini(_fw - 1, ceili((origin.x + 10.0 - L.OX) / L.FS))
		var j0 := maxi(0, floori((origin.y - 10.0 - L.OZ) / L.FS))
		var j1 := mini(_fd - 1, ceili((origin.y + 10.0 - L.OZ) / L.FS))
		for j in range(j0, j1 + 1):
			for i in range(i0, i1 + 1):
				var k := j * _fw + i
				if _fk[k] != K_TREE or _cliff_lock[k] != 1:
					continue
				var rel := Vector2(_fx(i), _fz(j)) - origin
				var s := rel.dot(fdir)
				var u := rel.dot(perp)
				if s >= -4.5 and s <= -0.25 and absf(u) <= half_w + 0.3:
					_fy[k] = _y(h_top) - 0.6

	var kd_origin := _khe_drop_lip()
	var kd_i0 := maxi(0, floori((kd_origin.x - 18.0 - L.OX) / L.FS))
	var kd_i1 := mini(_fw - 1, ceili((kd_origin.x + 18.0 - L.OX) / L.FS))
	var kd_j0 := maxi(0, floori((kd_origin.y - 10.0 - L.OZ) / L.FS))
	var kd_j1 := mini(_fd - 1, ceili((kd_origin.y + 10.0 - L.OZ) / L.FS))
	for j in range(kd_j0, kd_j1 + 1):
		for i in range(kd_i0, kd_i1 + 1):
			var k := j * _fw + i
			if _fk[k] != K_TREE or _cliff_lock[k] != 1:
				continue
			var rock := _khe_drop_rock(_fx(i), _fz(j), false)
			if rock > 0.0:
				_fy[k] = rock

	var feed_pts := _sample_feed_stream_3d(48)
	var wf_origin := Vector2(float(L.WATERFALLS[0][1]), float(L.WATERFALLS[0][2]))
	var wf_dir := (L.WATERFALLS[0][6] as Vector2).normalized()
	var lk_cx := float(L.HILLTOP_LAKE[1])
	var lk_cz := float(L.HILLTOP_LAKE[2])
	var lk_rx := float(L.HILLTOP_LAKE[3])
	var lk_rz := float(L.HILLTOP_LAKE[4])
	var lk_y_surf := float(L.HILLTOP_LAKE[5])
	var lk_spill_p := Vector2(-11.0, 47.5)
	var lki0 := maxi(0, floori((lk_cx - lk_rx * 1.45 - L.OX) / L.FS))
	var lki1 := mini(_fw - 1, ceili((lk_cx + lk_rx * 1.45 - L.OX) / L.FS))
	var lkj0 := maxi(0, floori((lk_cz - lk_rz * 1.45 - L.OZ) / L.FS))
	var lkj1 := mini(_fd - 1, ceili((lk_cz + lk_rz * 1.45 - L.OZ) / L.FS))
	for j in range(lkj0, lkj1 + 1):
		for i in range(lki0, lki1 + 1):
			var k := j * _fw + i
			if _fk[k] != K_TREE or _cliff_lock[k] != 1:
				continue
			var px := _fx(i)
			var pz := _fz(j)
			var p2 := Vector2(px, pz)
			var norm := Vector2((px - lk_cx) / lk_rx, (pz - lk_cz) / lk_rz).length()
			if norm <= 1.0:
				_fy[k] = lk_y_surf - 1.35 * (1.0 - 0.55 * norm * norm)
			elif norm <= 1.38 and p2.distance_to(lk_spill_p) > 2.8:
				var rim_t := 1.0 - smoothstep(1.0, 1.38, norm)
				_fy[k] = maxf(_fy[k], lk_y_surf + 1.15 * rim_t + 0.35)

	var fi0 := maxi(0, floori((lk_cx - 6.0 - L.OX) / L.FS))
	var fi1 := mini(_fw - 1, ceili((wf_origin.x + 9.0 - L.OX) / L.FS))
	var fj0 := maxi(0, floori((lk_cz - 6.0 - L.OZ) / L.FS))
	var fj1 := mini(_fd - 1, ceili((wf_origin.y + 4.0 - L.OZ) / L.FS))
	for j in range(fj0, fj1 + 1):
		for i in range(fi0, fi1 + 1):
			var k := j * _fw + i
			if _fk[k] != K_TREE or _cliff_lock[k] != 1:
				continue
			var px := _fx(i)
			var pz := _fz(j)
			if Vector2((px - lk_cx) / (lk_rx + 1.0), (pz - lk_cz) / (lk_rz + 1.0)).length() <= 1.0:
				continue
			var p2 := Vector2(px, pz)
			if (p2 - wf_origin).dot(wf_dir) > -0.25:
				continue
			var samp := _closest_feed_stream_sample(p2, feed_pts)
			var hw := lerpf(2.2, 2.8, samp.z)
			if samp.x <= hw + 0.25:
				_fy[k] = samp.y - 1.35
			elif samp.x <= hw + 2.4:
				var bank_t := smoothstep(hw + 0.25, hw + 1.4, samp.x)
				_fy[k] = lerpf(samp.y - 1.35, maxf(_fy[k], samp.y + 1.15), bank_t)


func _stair_band(s: Array) -> void:
	var x0 := float(s[0])
	var z0 := float(s[1])
	var x1 := float(s[2])
	var z1 := float(s[3])
	var dir := String(s[4])
	var hl := int(s[5])
	var hh := int(s[6])
	var vertical := (dir == "N" or dir == "S")
	var px0 := x0 - (0.0 if vertical else 3.0)
	var px1 := x1 + (0.0 if vertical else 3.0)
	var pz0 := z0 - (3.0 if vertical else 0.0)
	var pz1 := z1 + (3.0 if vertical else 0.0)

	var i0 := maxi(0, floori((px0 - L.OX) / L.FS))
	var i1 := mini(_fw - 1, ceili((px1 - L.OX) / L.FS))
	var j0 := maxi(0, floori((pz0 - L.OZ) / L.FS))
	var j1 := mini(_fd - 1, ceili((pz1 - L.OZ) / L.FS))
	for j in range(j0, j1 + 1):
		for i in range(i0, i1 + 1):
			var px := _fx(i)
			var pz := _fz(j)
			var k := j * _fw + i
			var in_stair := px >= x0 and px <= x1 and pz >= z0 and pz <= z1
			if in_stair:
				_fk[k] = K_STAIR
				_fl[k] = hh
				_fpaving[k] = 1.0
				_ramp[k] = [s, 0.0]
			elif _fk[k] == K_GROUND or _fk[k] == K_TREE:
				var at_high: bool
				match dir:
					"N": at_high = pz < z0
					"S": at_high = pz > z1
					"E": at_high = px > x1
					_: at_high = px < x0
				_fk[k] = K_GROUND
				_fl[k] = hh if at_high else hl
				_fpaving[k] = maxf(_fpaving[k], 0.55)


func _apply_stair_ramp(s: Array) -> void:
	var x0 := float(s[0])
	var z0 := float(s[1])
	var x1 := float(s[2])
	var z1 := float(s[3])
	var dir := String(s[4])
	var yl := _y(int(s[5]))
	var yh := _y(int(s[6]))
	var i0 := maxi(0, floori((x0 - L.OX) / L.FS))
	var i1 := mini(_fw - 1, ceili((x1 - L.OX) / L.FS))
	var j0 := maxi(0, floori((z0 - L.OZ) / L.FS))
	var j1 := mini(_fd - 1, ceili((z1 - L.OZ) / L.FS))
	for j in range(j0, j1 + 1):
		for i in range(i0, i1 + 1):
			var k := j * _fw + i
			if _fk[k] != K_STAIR:
				continue
			var t := 0.0
			match dir:
				"N": t = clampf((z1 - _fz(j)) / maxf(0.1, z1 - z0), 0.0, 1.0)
				"S": t = clampf((_fz(j) - z0) / maxf(0.1, z1 - z0), 0.0, 1.0)
				"E": t = clampf((_fx(i) - x0) / maxf(0.1, x1 - x0), 0.0, 1.0)
				"W": t = clampf((x1 - _fx(i)) / maxf(0.1, x1 - x0), 0.0, 1.0)
			_fy[k] = lerpf(yl, yh, t)


func _apply_sloped_paths() -> void:
	for sp in L.SLOPED_PATHS:
		var pts: PackedVector3Array = sloped_paths[sp[0]]
		var width := float(sp[1])
		var kind_str := String(sp[3])
		var r := width * 0.5
		for s in pts.size() - 1:
			var a3 := pts[s]
			var b3 := pts[s + 1]
			var a2 := Vector2(a3.x, a3.z)
			var b2 := Vector2(b3.x, b3.z)
			var ab := b2 - a2
			var ab_len2 := maxf(0.0001, ab.length_squared())
			var lo := a2.min(b2) - Vector2(r + 1.5, r + 1.5)
			var hi := a2.max(b2) + Vector2(r + 1.5, r + 1.5)
			var i0 := maxi(0, floori((lo.x - L.OX) / L.FS))
			var i1 := mini(_fw - 1, ceili((hi.x - L.OX) / L.FS))
			var j0 := maxi(0, floori((lo.y - L.OZ) / L.FS))
			var j1 := mini(_fd - 1, ceili((hi.y - L.OZ) / L.FS))
			for j in range(j0, j1 + 1):
				for i in range(i0, i1 + 1):
					var k := j * _fw + i
					if _fk[k] == K_VOID or _fk[k] == K_WATER or _fk[k] == K_LAVA or _fk[k] == K_STAIR:
						continue
					var m := Vector2(_fx(i), _fz(j))
					var seg_t := clampf((m - a2).dot(ab) / ab_len2, 0.0, 1.0)
					var cp := a2 + ab * seg_t
					var d := m.distance_to(cp)
					if d <= r:
						var y_val := lerpf(a3.y, b3.y, seg_t)
						_fk[k] = K_GROUND
						_target_y[k] = y_val
						_has_target_y[k] = 1
						_fl[k] = roundi((y_val - 1.0) * 0.5)
						_cliff_lock[k] = 0
						var edge := 1.0 - smoothstep(r * 0.55, r, d)
						if kind_str == "paving":
							_fpaving[k] = maxf(_fpaving[k], 1.0)
						elif kind_str == "worn_steps":
							_fdirt[k] = maxf(_fdirt[k], 0.85 * edge)
							_fpaving[k] = maxf(_fpaving[k], 0.45 * edge)
						else:
							_fdirt[k] = maxf(_fdirt[k], edge)


func _build_mountain_relief() -> void:
	var n := _fw * _fd
	var q_h := PackedInt32Array()
	var dist_h := PackedInt32Array()
	dist_h.resize(n)
	dist_h.fill(-1)

	var q_p := PackedInt32Array()
	_d_play.fill(9999)

	for k in n:
		var kk := _fk[k]
		if kk == K_GROUND or kk == K_STAIR or kk == K_WATER or kk == K_LAVA or (kk == K_TREE and _ridge_seed[k] == 1):
			q_h.append(k)
			dist_h[k] = 0
		if kk != K_TREE and kk != K_VOID:
			q_p.append(k)
			_d_play[k] = 0
		elif kk == K_TREE and _cliff_lock[k] == 1:
			q_p.append(k)
			_d_play[k] = 0

	var dirs := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]
	var head := 0
	while head < q_h.size():
		var k := q_h[head]
		head += 1
		var v: int = _fb[k] if (_fk[k] == K_WATER or _fk[k] == K_LAVA) else _fl[k]
		var i := k % _fw
		var j := k / _fw
		for o: Vector2i in dirs:
			var ni := i + o.x
			var nj := j + o.y
			if ni < 0 or nj < 0 or ni >= _fw or nj >= _fd:
				continue
			var nk := nj * _fw + ni
			if dist_h[nk] < 0 and _fk[nk] == K_TREE:
				dist_h[nk] = dist_h[k] + 1
				_fl[nk] = v
				q_h.append(nk)

	head = 0
	while head < q_p.size():
		var k := q_p[head]
		head += 1
		var i := k % _fw
		var j := k / _fw
		var next_d := _d_play[k] + 1
		for o: Vector2i in dirs:
			var ni := i + o.x
			var nj := j + o.y
			if ni < 0 or nj < 0 or ni >= _fw or nj >= _fd:
				continue
			var nk := nj * _fw + ni
			if _fk[nk] == K_VOID:
				continue
			if next_d < _d_play[nk]:
				_d_play[nk] = next_d
				q_p.append(nk)

	for k in n:
		if _fk[k] == K_VOID:
			_fy[k] = L.VOID_Y
		elif _has_target_y[k] == 1:
			_fy[k] = _target_y[k]
		else:
			_fy[k] = _y(_fl[k])

	_apply_enclosure_heights()
	_apply_waterfall_cliff_heights()
	for s in L.STAIRS:
		_apply_stair_ramp(s)

	# Làm mịn có kiểm soát (7 lượt) để giữ sống núi & độ dốc tự nhiên
	var buf := PackedFloat32Array(_fy)
	var offs := [-1, 1, -_fw, _fw, -_fw - 1, -_fw + 1, _fw - 1, _fw + 1]
	for _pass in 7:
		for j in range(1, _fd - 1):
			for i in range(1, _fw - 1):
				var k := j * _fw + i
				if _fk[k] != K_TREE or _cliff_lock[k] == 1:
					continue
				var s := 0.0
				var c := 0.0
				for off: int in offs:
					var nk := k + off
					var nkk := _fk[nk]
					if nkk != K_VOID:
						var ny := _y(_fb[nk]) if (nkk == K_WATER or nkk == K_LAVA) else _fy[nk]
						s += ny
						c += 1.0
				if c > 0.0:
					buf[k] = 0.5 * _fy[k] + 0.5 * (s / c)
		_fy = PackedFloat32Array(buf)

	# Phân hóa địa hình núi bằng Ridged Multi-Octave Noise + Crag Noise
	var ridge_noise := FastNoiseLite.new()
	ridge_noise.seed = 402026
	ridge_noise.frequency = 0.022
	ridge_noise.fractal_octaves = 3
	var crag_noise := FastNoiseLite.new()
	crag_noise.seed = 918273
	crag_noise.frequency = 0.065
	crag_noise.fractal_octaves = 2

	for j in _fd:
		for i in _fw:
			var k := j * _fw + i
			if _fk[k] != K_TREE or _cliff_lock[k] == 1:
				continue
			var d_m := float(_d_play[k]) * L.FS
			var blend := smoothstep(1.5, 8.5, d_m)
			if blend <= 0.001:
				continue
			var px := _fx(i)
			var pz := _fz(j)
			var ridged := pow(1.0 - absf(ridge_noise.get_noise_2d(px, pz)), 1.6)
			var crag := crag_noise.get_noise_2d(px, pz)
			var base_h := _fy[k]
			var delta := 0.0
			if base_h < 8.0:
				delta = crag * 0.75
			elif base_h < 32.0:
				delta = ridged * 4.8 + crag * 1.4 - 1.0
			else:
				delta = ridged * 12.0 + crag * 2.8 - 2.0
			_fy[k] = maxf(1.5, base_h + delta * blend)

	# Bảo vệ bờ nước/dung nham: noise không được làm lõm bờ thấp hơn mặt chất lỏng
	for j in _fd:
		for i in _fw:
			var k := j * _fw + i
			var kk := _fk[k]
			if kk != K_WATER and kk != K_LAVA:
				continue
			var min_bank_y := _y(_fb[k]) - 0.05
			for dj in range(-5, 6):
				var nj: int = j + dj
				if nj < 0 or nj >= _fd:
					continue
				for di in range(-5, 6):
					var ni: int = i + di
					if ni < 0 or ni >= _fw:
						continue
					if di * di + dj * dj > 28:
						continue
					var nk := nj * _fw + ni
					if _fk[nk] == K_TREE and _cliff_lock[nk] == 0:
						_fy[nk] = maxf(_fy[nk], min_bank_y)


## Cắt thấp vách phía nam các vùng `L.SOUTH_CUTS` theo góc nhìn camera: sát mép bãi là gờ đá 1,25 m, ra xa thì dốc lên
## song song tia nhìn, thấp hơn tia 5 m. Hai bên rộng ra 6 m rồi mới cao dần → vách bên không che góc khung hình.
## Không cắt chỗ đi được (kể cả của tầng khác); bờ nước / dung nham giữ cao hơn mặt chất lỏng.
func _cut_south_cliffs() -> void:
	const RIM := 1.25
	const SLOPE := 16.2 / 12.9
	const CLEAR := 5.0
	const SIDE := 6.0
	const SIDE_SLOPE := 1.5
	const ARCH_H := 6.2     # mô đất ôm vòm cửa hang chỉ hạ tới đỉnh vòm
	_fy_uncut = _fy.duplicate()
	_south_cut.resize(_fw * _fd)
	_south_cut.fill(0)
	var walk := _walkable_cells()
	var arch := _arch_mound_cells()
	var max_dj := ceili(24.0 / L.FS)
	var max_di := ceili(20.0 / L.FS)
	for c: Array in L.SOUTH_CUTS:
		for j in range(maxi(0, ceili((c[1] - L.OZ) / L.FS)), mini(_fd - 1, floori((c[3] + 6.0 - L.OZ) / L.FS)) + 1):     # +6 m: dải cỏ đi được ngoài mép bãi
			for i in range(maxi(0, ceili((c[0] - L.OX) / L.FS)), mini(_fw - 1, floori((c[2] - L.OX) / L.FS)) + 1):
				var k := j * _fw + i
				var y := _fy_uncut[k]
				if not walk.has(k) or walk.has(k + _fw) or y < c[4] or y > c[5]:
					continue
				for dj in range(1, max_dj + 1):
					if j + dj >= _fd:
						break
					var rise := maxf(RIM, SLOPE * dj * L.FS - CLEAR)
					for di in range(-max_di, max_di + 1):
						if i + di < 0 or i + di >= _fw:
							continue
						var nk := (j + dj) * _fw + i + di
						var y_max := y + rise + SIDE_SLOPE * maxf(absf(di) * L.FS - SIDE, 0.0)
						if y_max >= _fy[nk] or _fk[nk] != K_TREE or walk.has(nk):
							continue
						if arch.has(nk):
							y_max = maxf(y_max, float(arch[nk]) + ARCH_H)
						if y_max < _fy[nk]:
							_fy[nk] = y_max
							_south_cut[nk] = 1
	# Làm mịn mặt sườn vừa cắt (chỉ lấy trung bình giữa các ô bị cắt → gờ đá giữ nguyên chiều cao)
	for _pass in 5:
		var src := _fy.duplicate()
		for k in _south_cut.size():
			if _south_cut[k] == 0 or arch.has(k):
				continue
			var sum := src[k]
			var n := 1
			for o: int in [-1, 1, -_fw, _fw, -_fw - 1, -_fw + 1, _fw - 1, _fw + 1]:
				if k + o >= 0 and k + o < src.size() and _south_cut[k + o] != 0 and not arch.has(k + o):
					sum += src[k + o]
					n += 1
			_fy[k] = minf(sum / n, _fy_uncut[k])
	for r: Array in L.SOUTH_KEEPS:
		for j in range(ceili((r[1] - L.OZ) / L.FS), floori((r[3] - L.OZ) / L.FS) + 1):
			for i in range(ceili((r[0] - L.OX) / L.FS), floori((r[2] - L.OX) / L.FS) + 1):
				var k := j * _fw + i
				if _south_cut[k] != 0:
					_fy[k] = maxf(_fy[k], minf(r[4], _fy_uncut[k]))
	_raise_south_spurs(walk)
	_keep_liquid_banks()


## Sống núi `L.SOUTH_SPURS`: đỉnh bo tròn cao dần về nam, hai bên dốc đá, nhập vào sườn núi. Độ cao giữ dưới tia nhìn của camera.
func _raise_south_spurs(walk: Dictionary) -> void:
	const CROWN := 0.5      # phần giữa gần phẳng (tỉ lệ nửa rộng)
	for s: Array in L.SOUTH_SPURS:
		for j in range(ceili((s[1] - L.OZ) / L.FS), floori((s[2] - L.OZ) / L.FS) + 1):
			var z := _fz(j)
			var d: float = z - s[1]
			var top: float = lerpf(s[3], s[4], minf(d / 3.5, 1.0)) + s[5] * maxf(d - 3.5, 0.0)
			top += 0.35 * sin(z * 1.3)
			var half: float = lerpf(s[6], s[7], d / (s[2] - s[1]))
			for i in range(ceili((s[0] - s[7] - 2.0 - L.OX) / L.FS), floori((s[0] + s[7] + 2.0 - L.OX) / L.FS) + 1):
				var k := j * _fw + i
				if _south_cut[k] == 0 or walk.has(k):
					continue
				var x := _fx(i)
				var wide := half + 0.7 * sin(z * 0.9 + signf(x - s[0]) * 1.7) * minf(d / 3.0, 1.0)
				var t := absf(x - s[0]) / wide
				if t >= 1.0:
					continue
				var f := 1.0 - 0.12 * minf(t / CROWN, 1.0)
				if t > CROWN:
					f = 0.88 * (1.0 - pow((t - CROWN) / (1.0 - CROWN), 2.2))
				_fy[k] = minf(maxf(_fy[k], lerpf(_fy[k], top, f)), _fy_uncut[k])


## Ô bị cắt trong 3,5 m quanh nước / dung nham: không thấp hơn mặt chất lỏng
func _keep_liquid_banks() -> void:
	var r := ceili(3.5 / L.FS)
	for k in _south_cut.size():
		if _south_cut[k] == 0:
			continue
		var i := k % _fw
		var j := k / _fw
		var bank := -INF
		for dj in range(maxi(-r, -j), mini(r, _fd - 1 - j) + 1):
			for di in range(maxi(-r, -i), mini(r, _fw - 1 - i) + 1):
				var nk := k + dj * _fw + di
				if _fk[nk] == K_WATER or _fk[nk] == K_LAVA:
					bank = maxf(bank, _y(_fb[nk]) + 0.4)
		if bank > _fy[k]:
			_fy[k] = minf(bank, _fy_uncut[k])
			if _fy[k] >= _fy_uncut[k]:
				_south_cut[k] = 0


## Ô → độ cao sân trước vòm, cho phần núi ngay sau / hai bên vòm cửa hang (vòm rộng 8,7 m, sâu 3 m).
## Cửa hang quay đông / tây: vai núi phía nam (cạnh cột vòm) không giữ – cắt thấp để không che người đứng trước cửa.
func _arch_mound_cells() -> Dictionary:
	var out := {}
	for cp: Array in L.EXTERIOR_CAVE_PORTALS:
		var at := Vector2(cp[1], cp[2])
		var yaw := deg_to_rad(float(cp[3]))
		var fwd := Vector2(sin(yaw), cos(yaw))
		var perp := Vector2(fwd.y, -fwd.x)
		var sideways := absf(fwd.x) > 0.5
		var half := 4.6 if sideways else 5.8
		var ci := roundi((at.x - L.OX) / L.FS)
		var cj := roundi((at.y - L.OZ) / L.FS)
		var y := _fy_uncut[cj * _fw + ci]
		for j in range(cj - 16, cj + 17):
			for i in range(ci - 16, ci + 17):
				if i < 0 or j < 0 or i >= _fw or j >= _fd:
					continue
				var rel := Vector2(_fx(i), _fz(j)) - at
				if sideways and rel.y > 2.9 and rel.dot(fwd) > -1.8:
					continue
				if rel.dot(fwd) >= -6.2 and rel.dot(fwd) <= 2.0 and absf(rel.dot(perp)) <= half:
					out[j * _fw + i] = y
	return out


## Vùng chơi = mọi chỗ đi bộ tới được từ các bãi chính; ô đất đầu tiên NGOÀI vùng chơi mà Foxy bước / nhảy tới được thành tường
## vô hình. Nước, dung nham, hố sương để trống (rơi xuống là về checkpoint) nhưng bờ bên kia ngoài vùng chơi thì có tường;
## mặt vách giữa hai tầng cùng là vùng chơi không có tường (vẫn nhảy xuống được).
func _mark_play_bounds() -> void:
	_bound_cells.clear()
	_air_y.clear()
	var core := _play_core()
	var pockets := _small_pockets(core, 130.0)
	_flood_bounds(core, pockets, false)
	_flood_bounds(core, pockets, true)
	# Bãi của tầng trên ở gần: nhảy từ đó bay xa hơn, tường phải cao hơn tầm bay ấy
	const FAR_JUMP := 24.0
	const BLOCK := 8          # ô gộp 4 m
	var tops := {}
	for k: int in core:
		var b := Vector2i(k % _fw / BLOCK, k / _fw / BLOCK)
		tops[b] = maxf(float(tops.get(b, -INF)), _fy[k])
	var reach := ceili(FAR_JUMP / (BLOCK * L.FS))
	for k: int in _bound_cells:
		var b := Vector2i(k % _fw / BLOCK, k / _fw / BLOCK)
		for dz in range(-reach, reach + 1):
			for dx in range(-reach, reach + 1):
				_bound_cells[k] = maxf(float(_bound_cells[k]), float(tops.get(b + Vector2i(dx, dz), -INF)) - 4.0)


## Một lượt loang từ vùng chơi ra ngoài, ghi ô tường vào `_bound_cells`. `over_core`: nhảy từ tầng trên bay ngang qua bãi
## của tầng dưới (đáp lên vách / vòm cửa hang đối diện).
func _flood_bounds(core: Dictionary, pockets: Dictionary, over_core: bool) -> void:
	const JUMP := 3.6          # cao hơn chỗ đứng chừng này thì không với tới
	const MAX_OVER := 17.0     # bay qua nước / dung nham / hố / bãi dưới xa nhất (m)
	const NEAR := 10           # đứng cách chừng này ô (5 m) ở chỗ nhỉnh hơn vẫn nhảy tới
	var from_y := {}           # ô → độ cao chỗ đứng để tính tầm nhảy
	var dist := {}
	var queue := PackedInt32Array()
	for k: int in core:
		var y := _fy[k]
		from_y[k] = y
		# Chỉ ô sát mép mới cần xét chỗ đứng nhỉnh hơn ở gần
		if not (core.has(k - 1) and core.has(k + 1) and core.has(k - _fw) and core.has(k + _fw)):
			for dz in range(-NEAR, NEAR + 1, 2):
				for dx in range(-NEAR, NEAR + 1, 2):
					var n := k + dz * _fw + dx
					if core.has(n) and _fy[n] <= y + 2.0:
						from_y[k] = maxf(float(from_y[k]), _fy[n])
		dist[k] = 0
		queue.append(k)
	var head := 0
	while head < queue.size():
		var k := queue[head]
		head += 1
		var y: float = from_y[k]
		for o: int in [-1, 1, -_fw, _fw, -_fw - 1, -_fw + 1, _fw - 1, _fw + 1]:
			var nk := k + o
			if nk < 0 or nk >= _fy.size() or _fy[nk] - y >= JUMP:
				continue
			var below := core.has(nk)
			if below and not (over_core and _fy[nk] < y - JUMP):
				continue
			if below or _is_fall_cell(nk) or pockets.has(nk) or _between_play(nk, core):
				if dist[k] * L.FS < MAX_OVER and y > float(from_y.get(nk, -INF)) + 0.5:
					from_y[nk] = y
					dist[nk] = int(dist[k]) + 1
					queue.append(nk)
			else:
				_bound_cells[nk] = maxf(float(_bound_cells.get(nk, -INF)), y)
	for k: int in from_y:
		_air_y[k] = maxf(float(_air_y.get(k, -INF)), from_y[k])


## Khung chữ nhật (x, z) bao mọi chỗ Foxy tới được: lọt ra ngoài (đã hết địa hình) thì Level đưa về checkpoint
func _play_rect() -> Rect2:
	var out := Rect2()
	for k: int in _air_y:
		var p := Vector2(_fx(k % _fw), _fz(k / _fw))
		out = out.expand(p) if out.has_area() else Rect2(p, Vector2.ONE * 0.1)
	return out.grow(4.0)


## Mọi chỗ đặt camera trong màn: theo Foxy khắp vùng tới được + 3 cảnh cắt của Ấn (MountainSealDirector)
func _setup_visibility() -> void:
	var falls := {}
	for k: int in _air_y:
		if _is_fall_cell(k):
			falls[k] = true
	_vis = VISIBILITY.new()
	_vis.add_play_area(_air_y, falls, _fy, _fw, Vector2(L.OX, L.OZ), L.FS)
	var gate := L.FORGE_GATE_POS
	_vis.add_shot(gate + Vector3(0.0, 8.5, 18.0), gate + Vector3(0.0, 4.4, 0.15), 45.0)
	var stones := Vector3.ZERO
	for p: Vector3 in L.LAVA_STEPPING_STONES:
		stones += p / L.LAVA_STEPPING_STONES.size()
	for p: Vector3 in [p_at(L.MINE1_GATE_POS.x, L.MINE1_GATE_POS.y), stones]:
		_vis.add_shot(p + Vector3(0.0, 9.0, 12.5), p, 45.0)


## Đỉnh địa hình cần giữ (1): thuộc ô 1 m có thể lọt vào khung hình. `hidden`: đỉnh coi như không có (_hidden_rim)
func _visible_ground(hidden: Dictionary) -> PackedByteArray:
	const B := 2
	const TILE := 32
	var keep := PackedByteArray()
	keep.resize(_fy.size())
	for tj in range(0, _fd - 1, TILE):
		for ti in range(0, _fw - 1, TILE):
			var tile := _ground_box(ti, tj, TILE)
			var near: VISIBILITY = _vis.narrowed(tile.position, tile.end)
			if near == null:
				continue
			for j in range(tj, mini(tj + TILE, _fd - 1), B):
				for i in range(ti, mini(ti + TILE, _fw - 1), B):
					var box := _ground_box(i, j, B, hidden)
					if box.size.y < 0.0 or not near.sees(box.position, box.end):
						continue
					for b in range(j, mini(j + B, _fd - 1) + 1):
						for a in range(i, mini(i + B, _fw - 1) + 1):
							keep[b * _fw + a] = 1
	return keep


## Hộp bao mặt đất của mảng `n` × `n` ô từ đỉnh (i, j), bỏ qua các đỉnh `hidden` (toàn đỉnh bỏ qua: cao < 0)
func _ground_box(i: int, j: int, n: int, hidden := {}) -> AABB:
	var i1 := mini(i + n, _fw - 1)
	var j1 := mini(j + n, _fd - 1)
	var lo := INF
	var hi := -INF
	for b in range(j, j1 + 1):
		for a in range(i, i1 + 1):
			if hidden.has(b * _fw + a):
				continue
			lo = minf(lo, _fy[b * _fw + a])
			hi = maxf(hi, _fy[b * _fw + a])
	if lo > hi:
		return AABB(Vector3.ZERO, Vector3(0.0, -1.0, 0.0))
	var at := Vector3(_fx(i), lo, _fz(j))
	return AABB(at, Vector3(_fx(i1), hi, _fz(j1)) - at)


## Nền thấp ngoài rìa bản đồ (K_VOID) nằm trong góc nhìn nhưng khuất sau núi – mọi chỗ K_VOID trừ chỗ thông với bãi đi được
## trong tầm khung hình mà không bị vách chắn (rìa nam Trạm Thợ Rèn).
func _hidden_rim() -> Dictionary:
	const REACH := 60          # 30 m
	const WALL := 6.0
	var base := _play_core()
	var dist := {}
	var queue := PackedInt32Array()
	for k: int in base:
		base[k] = _fy[k]
		dist[k] = 0
		queue.append(k)
	var head := 0
	while head < queue.size():
		var k := queue[head]
		head += 1
		if dist[k] >= REACH:
			continue
		for o: int in [-1, 1, -_fw, _fw, -_fw - 1, -_fw + 1, _fw - 1, _fw + 1]:
			var nk := k + o
			if nk < 0 or nk >= _fy.size() or absi(nk % _fw - k % _fw) > 1 or dist.has(nk) or _fy[nk] > float(base[k]) + WALL:
				continue
			base[nk] = base[k]
			dist[nk] = int(dist[k]) + 1
			queue.append(nk)
	var out := {}
	for k in _fk.size():
		if _fk[k] == K_VOID and not dist.has(k):
			out[k] = true
	return out


## Lấp khe hở, vết khuyết hẹp hơn ~2 × `r` ô ở mép phần giữ lại rồi nới ra `extra` ô làm viền (đều nằm ngoài khung hình)
func _tidy_outline(keep: PackedByteArray, r: int, extra: int) -> PackedByteArray:
	var out := _grown(keep, r + extra, 1)
	return _grown(out, r, 0)


## Nới vùng có giá trị `v` ra `r` ô (đĩa tròn)
func _grown(mask: PackedByteArray, r: int, v: int) -> PackedByteArray:
	var out := mask.duplicate()
	for j in _fd:
		for i in _fw:
			var k := j * _fw + i
			if mask[k] != v:
				continue
			# Chỉ ô ở mép mới nới được ra ngoài
			if i > 0 and i < _fw - 1 and j > 0 and j < _fd - 1 and mask[k - 1] == v and mask[k + 1] == v \
					and mask[k - _fw] == v and mask[k + _fw] == v:
				continue
			for b in range(maxi(j - r, 0), mini(j + r, _fd - 1) + 1):
				var w := int(sqrt(float(r * r - (b - j) * (b - j)) + 0.5))
				for a in range(maxi(i - w, 0), mini(i + w, _fw - 1) + 1):
					out[b * _fw + a] = v
	return out


## Độ cao mới của phần giữ lại: đỉnh vách vượt quá khung hình hạ xuống ngay trên mép khung, chân vách khuất dưới khung
## nâng lên ngay dưới mép khung → mép cắt liền, không còn cọc / dải đá dựng lởm chởm. Đỉnh lên hình được giữ nguyên.
func _trimmed_heights(keep: PackedByteArray) -> PackedFloat32Array:
	const GAP := 1.0           # phần dư ngoài mép khung hình (m)
	const TILE := 32
	const ROUNDS := 24
	var out := _fy.duplicate()
	var low := PackedFloat32Array()          # khoảng được dời mà vẫn nằm ngoài khung hình
	var high := PackedFloat32Array()
	low.resize(out.size())
	high.resize(out.size())
	var loose := PackedByteArray()           # 1 = đỉnh không lên hình, được phép dời
	loose.resize(out.size())
	for tj in range(0, _fd, TILE):
		for ti in range(0, _fw, TILE):
			var at := Vector3(_fx(ti), -60.0, _fz(tj))
			var near: VISIBILITY = _vis.narrowed(at, at + Vector3(TILE * L.FS, 260.0, TILE * L.FS))
			for j in range(tj, mini(tj + TILE, _fd)):
				for i in range(ti, mini(ti + TILE, _fw)):
					var k := j * _fw + i
					if keep[k] == 0:
						continue
					var span := near.span_around(_fx(i), _fz(j), _fy[k]) if near else Vector2(-INF, INF)
					if span.x == span.y:
						continue
					loose[k] = 1
					low[k] = minf(_fy[k], span.x + GAP)
					high[k] = maxf(_fy[k], span.y - GAP)
	# Dời về gần độ cao của mặt đất lên hình gần nhất
	var order := PackedInt32Array()
	var ref := {}
	for k in keep.size():
		if keep[k] != 0 and loose[k] == 0:
			ref[k] = _fy[k]
			order.append(k)
	var fixed := order.size()
	var head := 0
	while head < order.size():
		var k := order[head]
		head += 1
		for nk: int in [k - 1, k + 1, k - _fw, k + _fw]:
			if nk >= 0 and nk < keep.size() and loose[nk] != 0 and not ref.has(nk):
				ref[nk] = ref[k]
				out[nk] = clampf(ref[k], low[nk], high[nk])
				order.append(nk)
	order = order.slice(fixed)
	for r in ROUNDS:
		var next := out.duplicate()
		for k in order:
			var sum := out[k]
			var n := 1.0
			for nk: int in [k - 1, k + 1, k - _fw, k + _fw]:
				if nk >= 0 and nk < out.size() and loose[nk] != 0:
					sum += out[nk]
					n += 1.0
			next[k] = clampf(sum / n, low[k], high[k])
		out = next
	return out


## Lưới chỉ đổ bóng (không hiện hình): mảng sườn núi gốc đã bị bỏ / hạ thấp mà bóng của nó đổ xuống phần còn lại – thiếu nó
## thì nắng lọt thành mảng ở chân vách. Chỉ cần mặt hướng về mặt trời (chỗ tia từ đất đi ngược lên mặt trời chui ra khỏi núi).
func _build_shadow_mesh(heights: PackedFloat32Array) -> void:
	const STEP := 0.4
	const R := 2
	var sun := SUN_BASIS.z
	var top := 0.0
	for y in _fy:
		top = maxf(top, y)
	var cells := {}
	for j in range(R, _fd - R, 2):
		for i in range(R, _fw - R, 2):
			var k := j * _fw + i
			if is_nan(heights[k]) or heights[k] != _fy[k]:
				continue
			# Chân vách: xét cả mặt vách phía trên
			var wall := heights[k]
			for nk: int in [k - 1, k + 1, k - _fw, k + _fw]:
				if heights[nk] > wall:
					wall = heights[nk]
			var y0 := heights[k] + 0.3
			while y0 <= wall + 0.3:
				var q := _shadow_exit(Vector3(_fx(i), y0, _fz(j)), sun * STEP, top, heights)
				if q >= 0:
					cells[q] = true
				y0 += 3.0
	var quads := {}
	for q: int in cells:
		for b in range(-R, R):
			for a in range(-R, R):
				quads[q + b * _fw + a] = true
	var verts := PackedVector3Array()
	for q: int in quads:
		var p: Array[Vector3] = []
		for o: int in [0, 1, _fw, _fw + 1]:
			p.append(Vector3(_fx((q + o) % _fw), _fy[q + o], _fz((q + o) / _fw)))
		verts.append_array([p[0], p[1], p[3], p[0], p[3], p[2]])
	if verts.is_empty():
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for v in verts:
		st.add_vertex(v)
	st.index()
	ResourceSaver.save(st.commit(), SHADOW_MESH_PATH, ResourceSaver.FLAG_COMPRESS)
	var mi := MeshInstance3D.new()
	mi.name = "TerrainShadow"
	mi.mesh = ResourceLoader.load(SHADOW_MESH_PATH, "", ResourceLoader.CACHE_MODE_REPLACE)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	_add(_root, mi)
	print("Lưới đổ bóng của phần núi đã bỏ: %d tam giác" % (verts.size() / 3))


## Ô đầu tiên mà tia từ `p` về phía mặt trời chui ra khỏi sườn núi GỐC, -1 nếu không bị che hoặc địa hình còn lại vẫn che.
## Chỉ mặt hướng về mặt trời (chỗ tia chui ra) mới đổ bóng – tia chui vào vách rồi gặp chỗ đã bỏ thì nắng lọt qua.
func _shadow_exit(p: Vector3, step: Vector3, top: float, heights: PackedFloat32Array) -> int:
	var inside := false
	var inside_left := false
	var first := -1
	while p.y < top:
		p += step
		var i := roundi((p.x - L.OX) / L.FS)
		var j := roundi((p.z - L.OZ) / L.FS)
		if i < 2 or j < 2 or i >= _fw - 2 or j >= _fd - 2:
			break
		var q := j * _fw + i
		var under_left := p.y < heights[q]
		if inside_left and not under_left and not is_nan(heights[q]):
			return -1
		inside_left = under_left
		var under := p.y < _fy[q]
		if inside and not under and first < 0:
			first = q
		inside = under
	return first


## Xóa địa hình không bao giờ lên hình (độ cao NAN = lỗ: không mesh, không va chạm), hạ phần vách vượt quá khung hình rồi lưu
## lại. Gọi SAU CÙNG – các bước dựng trước đó còn dò độ cao ở cả phần bị xóa.
func _prune_terrain() -> void:
	var hidden := _hidden_rim()
	var keep := _tidy_outline(_visible_ground(hidden), 6, 2)
	for k: int in hidden:
		keep[k] = 0
	var heights := _trimmed_heights(keep)
	var n := 0
	for k in keep.size():
		if keep[k] == 0:
			heights[k] = NAN
			_tdata.splat[k * 3] = 0
			_tdata.splat[k * 3 + 1] = 0
			_tdata.splat[k * 3 + 2] = 0
			n += 1
	_build_shadow_mesh(heights)
	_tdata.heights = heights
	var err := ResourceSaver.save(_tdata, TERRAIN_DATA_PATH, ResourceSaver.FLAG_COMPRESS)
	if err != OK:
		push_error("Lưu terrain data thất bại: %s" % error_string(err))
	print("Xóa địa hình không thấy được: %d / %d đỉnh (%.0f%%)" % [n, keep.size(), 100.0 * n / keep.size()])


## Ô → độ cao nền gốc của vùng chơi: loang từ tâm các bãi (trừ các vực dung nham chỉ để ngắm), dốc ≤ 50°, sườn cỏ lệch nền ≤ 3 m
func _play_core() -> Dictionary:
	var out := {}
	var queue := PackedInt32Array()
	for z: Array in L.ZONES:
		if String(z[0]).begins_with("VucDungNham"):
			continue
		var k := roundi((float(z[3]) - L.OZ) / L.FS) * _fw + roundi((float(z[2]) - L.OX) / L.FS)
		if not out.has(k):
			out[k] = _fy[k]
			queue.append(k)
	var head := 0
	while head < queue.size():
		var k := queue[head]
		head += 1
		for o: int in [-1, 1, -_fw, _fw]:
			var nk := k + o
			if nk < _fw or nk >= _fy.size() - _fw or out.has(nk) or _south_cut[nk] != 0 or _fk[nk] == K_VOID or _is_fall_cell(nk):
				continue
			if absf(_fy[nk] - _fy[k]) > 0.6:
				continue
			if _fk[nk] == K_GROUND or _fk[nk] == K_STAIR:
				out[nk] = _fy[nk]
				queue.append(nk)
			elif absf(_fy[nk] - float(out[k])) <= 3.0:
				out[nk] = out[k]
				queue.append(nk)
	return out


## Nước, dung nham hoặc dưới mặt sương của hố: rơi xuống là về checkpoint
func _is_fall_cell(k: int) -> bool:
	if _fk[k] == K_WATER or _fk[k] == K_LAVA:
		return true
	var x := _fx(k % _fw)
	var z := _fz(k / _fw)
	for pit: Array in L.MIST_PITS:
		if x > pit[1] and x < pit[3] and z > pit[2] and z < pit[4] and _fy[k] < float(pit[5]) - L.MIST_DROP:
			return true
	return false


## Mô đá nhỏ (< `max_area` m²) nằm lọt giữa vùng chơi: nhảy lên được, không cần tường
func _small_pockets(core: Dictionary, max_area: float) -> Dictionary:
	var out := {}
	var seen := {}
	for c: int in core:
		for s: int in [c - 1, c + 1, c - _fw, c + _fw]:
			if s < 0 or s >= _fy.size() or core.has(s) or seen.has(s) or _is_fall_cell(s):
				continue
			var cells := PackedInt32Array([s])
			var closed := true
			seen[s] = true
			var head := 0
			while head < cells.size():
				var k := cells[head]
				head += 1
				if cells.size() * L.FS * L.FS > max_area:
					closed = false
					break
				for o: int in [-1, 1, -_fw, _fw]:
					var nk := k + o
					if nk < 0 or nk >= _fy.size() or _fk[nk] == K_VOID or _is_fall_cell(nk):
						closed = false
					elif not core.has(nk) and not seen.has(nk):
						seen[nk] = true
						cells.append(nk)
			if closed:
				for k in cells:
					out[k] = true
	return out


## Ô nằm trên mặt vách hẹp (≤ 2,5 m mỗi bên) giữa hai chỗ chơi và không cao hơn chỗ cao hơn trong hai chỗ đó
func _between_play(k: int, core: Dictionary) -> bool:
	for o: int in [1, _fw, _fw + 1, _fw - 1]:
		var a := -INF
		var b := -INF
		for r in range(1, 6):
			if a == -INF and core.has(k + o * r):
				a = _fy[k + o * r]
			if b == -INF and core.has(k - o * r):
				b = _fy[k - o * r]
		if a != -INF and b != -INF and _fy[k] <= maxf(a, b) + 0.6:
			return true
	return false


## Mọi ô Foxy đi bộ tới được: nền + bậc thang, loang tiếp qua sườn cỏ thoải (dốc ≤ 50°, lệch nền gốc ≤ 3 m)
func _walkable_cells() -> Dictionary:
	var out := {}     # ô → độ cao nền gốc
	var queue := PackedInt32Array()
	for k in _fk.size():
		if _fk[k] == K_GROUND or _fk[k] == K_STAIR:
			out[k] = _fy[k]
			queue.append(k)
	var head := 0
	while head < queue.size():
		var k := queue[head]
		head += 1
		for o: int in [-1, 1, -_fw, _fw]:
			var nk := k + o
			if nk < 0 or nk >= _fk.size() or out.has(nk) or _fk[nk] != K_TREE:
				continue
			if absf(_fy[nk] - _fy[k]) <= 0.6 and absf(_fy[nk] - float(out[k])) <= 3.0:
				out[nk] = out[k]
				queue.append(nk)
	return out


## Hố lấp sương (`L.MIST_PITS`): đắp sống đá ngăn khe với khu bên dưới (`L.PIT_RIDGES`) rồi khoét đáy hố xuống sâu hơn
## lớp sương. Chạy sau `_fy_uncut` → đồ trang trí chỗ khác không đổi.
func _shape_mist_pits() -> void:
	var noise := FastNoiseLite.new()
	noise.seed = 77
	noise.frequency = 0.16
	for j in _fd:
		for i in _fw:
			var d := pit_ridge_distance(_fx(i), _fz(j))
			if d.x > 5.0:
				continue
			var n := noise.get_noise_2d(_fx(i), _fz(j))
			var y := d.y + n * 1.4 - maxf(d.x - 0.9 - n * 0.8, 0.0) * 4.0
			var k := j * _fw + i
			if y > _fy[k]:
				_fy[k] = y
				_fk[k] = K_TREE
	for pit: Array in L.MIST_PITS:
		var top := float(pit[5]) - L.MIST_DROP
		for j in range(ceili((pit[2] - L.OZ) / L.FS), floori((pit[4] - L.OZ) / L.FS) + 1):
			for i in range(ceili((pit[1] - L.OX) / L.FS), floori((pit[3] - L.OX) / L.FS) + 1):
				var k := j * _fw + i
				if _fy[k] < top:
					_fy[k] = minf(_fy[k], pit[6])


## Quanh Đại Lò Rèn: hạ lưỡi đá mỏng giữa sông dung nham và góc Tây (`L.FORGE_WEST_RIM`) thành bờ đá thấp, dọn phần núi
## nằm trong sảnh lò (`L.FORGE_HALL_RECT`)
func _shape_forge_ground() -> void:
	var r: Array = L.FORGE_WEST_RIM
	for j in range(ceili((r[2] - 8.0 - L.OZ) / L.FS), floori((r[3] - L.OZ) / L.FS) + 1):
		for i in range(ceili((r[0] - L.OX) / L.FS), floori((r[1] - L.OX) / L.FS) + 1):
			var x := _fx(i)
			var z := _fz(j)
			var top: float = r[4] + 0.45 * sin(x * 1.9 + z * 0.8) + 0.3 * sin(z * 2.1)
			var k := j * _fw + i
			_fy[k] = minf(_fy[k], top + maxf(0.0, r[2] - z) * 3.0)
	var hall := L.FORGE_HALL_RECT
	for j in range(ceili((hall.position.y - L.OZ) / L.FS), floori((hall.end.y - L.OZ) / L.FS) + 1):
		for i in range(ceili((hall.position.x - L.OX) / L.FS), floori((hall.end.x - L.OX) / L.FS) + 1):
			_fy[j * _fw + i] = minf(_fy[j * _fw + i], L.CITADEL_POS.y)


## (khoảng cách tới sống đá ngăn hố gần nhất, y đỉnh của nó)
func pit_ridge_distance(x: float, z: float) -> Vector2:
	var best := Vector2(INF, 0.0)
	for r: Array in L.PIT_RIDGES:
		var p := Vector2(x, z)
		var d := p.distance_to(Geometry2D.get_closest_point_to_segment(p, Vector2(r[0], r[1]), Vector2(r[2], r[3])))
		if d < best.x:
			best = Vector2(d, r[4])
	return best


## Ô (hoặc ô sát cạnh) thuộc vách nam đã cắt thấp
func is_south_cut(x: float, z: float) -> bool:
	var i := clampi(roundi((x - L.OX) / L.FS), 1, _fw - 2)
	var j := clampi(roundi((z - L.OZ) / L.FS), 1, _fd - 2)
	for o: int in [0, -1, 1, -_fw, _fw]:
		if _south_cut[j * _fw + i + o] != 0:
			return true
	return false


func _apply_rock_undulation() -> void:
	var noise := FastNoiseLite.new()
	noise.seed = 2026
	noise.frequency = 0.028
	noise.fractal_octaves = 2
	for j in _fd:
		for i in _fw:
			var k := j * _fw + i
			if _fk[k] != K_GROUND or _cliff_lock[k] == 1 or _has_target_y[k] == 1:
				continue
			var x := _fx(i)
			var z := _fz(j)
			if L.is_in_flat_pad(x, z) or is_near_water(x, z, 3.0) or _fpaving[k] > 0.35 or _fdirt[k] > 0.35:
				continue
			var near_cliff := false
			for di in [-2, 2]:
				var ni := clampi(i + di, 0, _fw - 1)
				if absf(_fy[j * _fw + ni] - _fy[k]) > 0.8:
					near_cliff = true
					break
			if near_cliff:
				continue
			_fy[k] += noise.get_noise_2d(x, z) * 0.14


func _log_terrain_area_ratios() -> void:
	var total := 0
	var base := 0
	var lower := 0
	var mid := 0
	var high := 0
	for k in _fw * _fd:
		if _fk[k] == K_VOID:
			continue
		total += 1
		var wy := _fy[k]
		if wy < 7.0:
			base += 1
		elif wy < 27.0:
			lower += 1
		elif wy < 49.0:
			mid += 1
		else:
			high += 1

	if total > 0:
		print("Vertical Mountain Tiers (total=%d): Base(<7m)=%.1f%%, Lower(7-27m)=%.1f%%, Mid(27-49m)=%.1f%%, High/Summit(>=49m)=%.1f%%" % [
			total,
			100.0 * float(base) / float(total),
			100.0 * float(lower) / float(total),
			100.0 * float(mid) / float(total),
			100.0 * float(high) / float(total),
		])


## Splat lưu vào địa hình. Đất (s.r) và đá lát (s.g) được làm mềm (box blur 2 lượt, 1,5 m / 2,5 m) để shader
## có dải chuyển tiếp: mép đá lát → vành đất nện → cỏ. Chỉ làm mềm phần lưu ra – _fdirt / _fpaving (rải đồ trang
## trí, get_splat_weights) giữ nguyên. Ô bậc đất mòn (s.r > 0,5, s.g 0,18..0,68 – shader đọc thành bậc thang)
## giữ nguyên số; ô khác sau khi làm mềm mà rơi vào khoảng mã đó thì hạ s.r xuống 0,49 (shader vẫn tô đất nhờ vành
## quanh đá lát).
func _build_splat_bytes() -> PackedByteArray:
	var n := _fw * _fd
	var worn := PackedByteArray()
	worn.resize(n)
	for k in n:
		worn[k] = 1 if _fdirt[k] > 0.5 and _fpaving[k] > 0.18 and _fpaving[k] < 0.68 else 0
	var dirt := _box_blur(_fdirt, 1)
	var pav := _box_blur(_fpaving, 2)
	var out := PackedByteArray()
	out.resize(n * 3)
	for k in n:
		var r := _fdirt[k]
		var g := _fpaving[k]
		if worn[k] == 0:
			r = maxf(r, dirt[k])
			g = pav[k]
			if r > 0.5 and g > 0.18 and g < 0.68:
				r = 0.49
		out[k * 3 + 0] = clampi(roundi(clampf(r, 0.0, 1.0) * 255.0), 0, 255)
		out[k * 3 + 1] = clampi(roundi(clampf(g, 0.0, 1.0) * 255.0), 0, 255)
		out[k * 3 + 2] = clampi(roundi(clampf(_fbasalt[k], 0.0, 1.0) * 255.0), 0, 255)
	return out


## Box blur 2 lượt (gần Gauss) bán kính `rad` ô trên lưới mịn.
func _box_blur(src: PackedFloat32Array, rad: int) -> PackedFloat32Array:
	var v := src
	var span := float(2 * rad + 1)
	for _pass in 2:
		for axis in 2:
			var o := PackedFloat32Array()
			o.resize(v.size())
			var n := _fw if axis == 0 else _fd
			var m := _fd if axis == 0 else _fw
			var st := 1 if axis == 0 else _fw
			for b in m:
				var base := b * _fw if axis == 0 else b
				var acc := 0.0
				for a in range(-rad, n):
					if a + rad < n:
						acc += v[base + (a + rad) * st]
					if a - rad - 1 >= 0:
						acc -= v[base + (a - rad - 1) * st]
					if a >= 0:
						o[base + a * st] = acc / span
			v = o
	return v


func _fx(i: int) -> float:
	return L.OX + i * L.FS


func _fz(j: int) -> float:
	return L.OZ + j * L.FS


func _y(h: int) -> float:
	return 2.0 * h + 1.0


func _seed_ridge_poly(poly: PackedVector2Array, h: int) -> void:
	for j in _fd:
		for i in _fw:
			var k := j * _fw + i
			if _fk[k] == K_VOID:
				continue
			if Geometry2D.is_point_in_polygon(Vector2(_fx(i), _fz(j)), poly):
				_fl[k] = h
				_ridge_seed[k] = 1


func _fill_ground_rect(x0: float, z0: float, x1: float, z1: float, h: int, paved: bool) -> void:
	var i0 := maxi(0, floori((x0 - L.OX) / L.FS))
	var i1 := mini(_fw - 1, ceili((x1 - L.OX) / L.FS))
	var j0 := maxi(0, floori((z0 - L.OZ) / L.FS))
	var j1 := mini(_fd - 1, ceili((z1 - L.OZ) / L.FS))
	for j in range(j0, j1 + 1):
		for i in range(i0, i1 + 1):
			var k := j * _fw + i
			_fk[k] = K_GROUND
			_fl[k] = h
			if paved:
				_fpaving[k] = 1.0


func _carve_cave_trench_rect(x0: float, z0: float, x1: float, z1: float, kind: int, h_bed: int, h_bank: int) -> void:
	var i0 := maxi(0, floori((x0 - L.OX) / L.FS))
	var i1 := mini(_fw - 1, ceili((x1 - L.OX) / L.FS))
	var j0 := maxi(0, floori((z0 - L.OZ) / L.FS))
	var j1 := mini(_fd - 1, ceili((z1 - L.OZ) / L.FS))
	for j in range(j0, j1 + 1):
		for i in range(i0, i1 + 1):
			var k := j * _fw + i
			if _fk[k] == K_VOID:
				continue
			_fk[k] = kind
			_fl[k] = h_bed
			_fb[k] = h_bank
			_cliff_lock[k] = 1
			if kind == K_LAVA:
				_fbasalt[k] = maxf(_fbasalt[k], 0.88)


func _fpoly(poly: PackedVector2Array, kind: int, h: int, bank: int) -> void:
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for v in poly:
		lo = lo.min(v)
		hi = hi.max(v)
	var i0 := maxi(0, floori((lo.x - L.OX) / L.FS))
	var i1 := mini(_fw - 1, ceili((hi.x - L.OX) / L.FS))
	var j0 := maxi(0, floori((lo.y - L.OZ) / L.FS))
	var j1 := mini(_fd - 1, ceili((hi.y - L.OZ) / L.FS))
	for j in range(j0, j1 + 1):
		for i in range(i0, i1 + 1):
			var k := j * _fw + i
			if _fk[k] == K_VOID:
				continue
			if Geometry2D.is_point_in_polygon(Vector2(_fx(i), _fz(j)), poly):
				_fk[k] = kind
				_fl[k] = h
				_fb[k] = bank


func _mark_splat_blob(cx: float, cz: float, rx: float, rz: float, seed_val: int, is_paving: bool, is_basalt: bool) -> void:
	var poly := _blob(cx, cz, rx, rz, seed_val)
	for j in _fd:
		for i in _fw:
			var k := j * _fw + i
			if _fk[k] == K_VOID:
				continue
			if Geometry2D.is_point_in_polygon(Vector2(_fx(i), _fz(j)), poly):
				if is_paving:
					_fpaving[k] = 1.0
				if is_basalt:
					_fbasalt[k] = maxf(_fbasalt[k], 0.58)


## Bãi đất tự nhiên: độ phủ đất (s.r) giảm dần ra mép, mép lượn theo nhiễu (không phải hình bầu dục đều).
func _mark_splat_clearing(cx: float, cz: float, rx: float, rz: float, seed_val: int) -> void:
	var ns := FastNoiseLite.new()
	ns.seed = seed_val
	ns.frequency = 0.09
	var i0 := maxi(0, floori((cx - rx * 1.6 - L.OX) / L.FS))
	var i1 := mini(_fw - 1, ceili((cx + rx * 1.6 - L.OX) / L.FS))
	var j0 := maxi(0, floori((cz - rz * 1.6 - L.OZ) / L.FS))
	var j1 := mini(_fd - 1, ceili((cz + rz * 1.6 - L.OZ) / L.FS))
	for j in range(j0, j1 + 1):
		for i in range(i0, i1 + 1):
			var k := j * _fw + i
			if _fk[k] == K_VOID:
				continue
			var x := _fx(i)
			var z := _fz(j)
			var q := Vector2((x - cx) / rx, (z - cz) / rz).length() + ns.get_noise_2d(x, z) * 0.55
			if q >= 1.1:
				continue
			var cover := clampf((1.1 - q) * 2.2, 0.0, 1.0) * (0.78 + 0.4 * ns.get_noise_2d(x * 1.7 + 40.0, z * 1.7))
			_fdirt[k] = maxf(_fdirt[k], clampf(cover, 0.0, 1.0))


## Mảng đá lát nhỏ mép lượn (quanh cơ quan trong bãi đất tự nhiên).
func _mark_splat_pad(cx: float, cz: float, radius: float, seed_val: int) -> void:
	var ns := FastNoiseLite.new()
	ns.seed = seed_val
	ns.frequency = 0.18
	var reach := radius + 1.8
	for j in range(maxi(0, floori((cz - reach - L.OZ) / L.FS)), mini(_fd - 1, ceili((cz + reach - L.OZ) / L.FS)) + 1):
		for i in range(maxi(0, floori((cx - reach - L.OX) / L.FS)), mini(_fw - 1, ceili((cx + reach - L.OX) / L.FS)) + 1):
			var k := j * _fw + i
			if _fk[k] == K_VOID:
				continue
			var x := _fx(i)
			var z := _fz(j)
			if Vector2(x - cx, z - cz).length() < radius + ns.get_noise_2d(x, z) * 1.6:
				_fpaving[k] = 1.0


func _paint_ne_volcanic_zone() -> void:
	var summit_peak_poly := _blob(64.0, -154.0, 54.0, 28.0, 731)
	var east_flank_poly := _blob(92.0, -94.0, 26.0, 62.0, 732)
	var north_ridge_poly := _blob(10.0, -152.0, 48.0, 26.0, 733)
	var fall_segs: Array = []
	for f_def in L.LAVA_FALLS:
		if f_def[0] == "ThacDungNham_KheDrop":   # thác rộng: ôm theo mép thác, không loang tròn quanh tâm
			var side := Vector2(float(f_def[3]) * 0.5 - 2.7, 0.0)
			fall_segs.append([f_def[1] - side, f_def[1] + side, 2.7])
			continue
		fall_segs.append([f_def[1], f_def[2], float(f_def[3]) * 0.5])
	var canyon_rivers: Array = []
	for w_def in L.LAVA_RIVERS:
		canyon_rivers.append([lava_rivers[String(w_def[0])], float(w_def[3]) * 0.5])

	for j in _fd:
		for i in _fw:
			var k := j * _fw + i
			if _fk[k] == K_VOID:
				continue
			var px := _fx(i)
			var pz := _fz(j)
			var p2 := Vector2(px, pz)
			var val := 0.0

			# 1. Đỉnh Lò Rèn & sườn núi lửa phía Đông phủ đá cháy đen / bazan nguội (s.b = 0.58)
			if Geometry2D.is_point_in_polygon(p2, summit_peak_poly) or Geometry2D.is_point_in_polygon(p2, east_flank_poly) or Geometry2D.is_point_in_polygon(p2, north_ridge_poly):
				val = maxf(val, 0.58)

			# 2. Viền hẹp đá dung nham ôm sát 3 thác dung nham & lan ra đá cháy nguội
			if px >= 18.0:
				for seg in fall_segs:
					var d_top := p2.distance_to(seg[0])
					var d := p2.distance_to(Geometry2D.get_closest_point_to_segment(p2, seg[0], seg[1]))
					var hw := float(seg[2])
					if d <= hw + 1.5 or d_top <= 3.5:
						val = maxf(val, 0.94)
					elif d <= hw + 3.8:
						val = maxf(val, lerpf(0.94, 0.58, (d - (hw + 1.5)) / 2.3))
					elif d <= hw + 8.5:
						val = maxf(val, 0.58)
					elif d <= hw + 13.0:
						val = maxf(val, lerpf(0.58, 0.0, (d - (hw + 8.5)) / 4.5))

			# 3. Viền hẹp đá dung nham dọc mép sông dung nham từ Đỉnh -> sườn Đông
			if px >= 18.0:
				for cr in canyon_rivers:
					var pts: PackedVector2Array = cr[0]
					var half_w: float = float(cr[1])
					var min_d := INF
					for s_idx in pts.size() - 1:
						var d := p2.distance_to(Geometry2D.get_closest_point_to_segment(p2, pts[s_idx], pts[s_idx + 1]))
						if d < min_d:
							min_d = d
					if min_d <= half_w + 1.8:
						val = maxf(val, 0.94)
					elif min_d <= half_w + 4.0:
						val = maxf(val, lerpf(0.94, 0.58, (min_d - (half_w + 1.8)) / 2.2))
					elif min_d <= half_w + 9.0:
						val = maxf(val, 0.58)
					elif min_d <= half_w + 13.0:
						val = maxf(val, lerpf(0.58, 0.0, (min_d - (half_w + 9.0)) / 4.0))

			# 4. Vành đai đá bazan quanh Mỏ Dung Nham & Cánh Đồng Thiên Thạch
			var e_magma := Vector2((px + 38.0) / 42.0, (pz + 128.0) / 28.0).length()
			if e_magma <= 1.0:
				val = maxf(val, 0.58)
			elif e_magma < 1.35:
				val = maxf(val, 0.58 * (1.0 - smoothstep(1.0, 1.35, e_magma)))

			if val > 0.0:
				_fbasalt[k] = maxf(_fbasalt[k], val)


func _fline(pts: PackedVector2Array, width: float, kind: int, h: int, bank: int, is_paving: bool) -> void:
	var r := width * 0.5
	for s in pts.size() - 1:
		var p0 := pts[s]
		var p1 := pts[s + 1]
		var lo := p0.min(p1) - Vector2(r + 1.0, r + 1.0)
		var hi := p0.max(p1) + Vector2(r + 1.0, r + 1.0)
		var i0 := maxi(0, floori((lo.x - L.OX) / L.FS))
		var i1 := mini(_fw - 1, ceili((hi.x - L.OX) / L.FS))
		var j0 := maxi(0, floori((lo.y - L.OZ) / L.FS))
		var j1 := mini(_fd - 1, ceili((hi.y - L.OZ) / L.FS))
		for j in range(j0, j1 + 1):
			for i in range(i0, i1 + 1):
				var k := j * _fw + i
				if _fk[k] == K_VOID:
					continue
				var m := Vector2(_fx(i), _fz(j))
				var d := m.distance_to(Geometry2D.get_closest_point_to_segment(m, p0, p1))
				if d <= r:
					_fk[k] = kind
					_fl[k] = h
					_fb[k] = bank
					if is_paving:
						_fpaving[k] = maxf(_fpaving[k], 1.0)
					else:
						_fdirt[k] = maxf(_fdirt[k], 1.0 - smoothstep(r * 0.55, r, d))


## `head_r` ≥ 0: bán kính phần bo tròn phía sau điểm đầu dòng (đầu dòng nằm sát chân thác – không khoét vào vách sau thác)
func _fwater_line(pts: PackedVector2Array, width: float, kind: int, bed: int, bank: int, head_r := -1.0) -> void:
	var r := width * 0.5
	for s in pts.size() - 1:
		var p0 := pts[s]
		var p1 := pts[s + 1]
		var lo := p0.min(p1) - Vector2(r + 1.0, r + 1.0)
		var hi := p0.max(p1) + Vector2(r + 1.0, r + 1.0)
		var i0 := maxi(0, floori((lo.x - L.OX) / L.FS))
		var i1 := mini(_fw - 1, ceili((hi.x - L.OX) / L.FS))
		var j0 := maxi(0, floori((lo.y - L.OZ) / L.FS))
		var j1 := mini(_fd - 1, ceili((hi.y - L.OZ) / L.FS))
		for j in range(j0, j1 + 1):
			for i in range(i0, i1 + 1):
				var k := j * _fw + i
				if _fk[k] == K_VOID:
					continue
				var m := Vector2(_fx(i), _fz(j))
				# Sau đầu dòng (kể cả phần bo tròn của các đoạn kế) chỉ khoét trong bán kính `head_r`
				var behind := head_r >= 0.0 and (m - pts[0]).dot(pts[1] - pts[0]) < 0.0 and m.distance_to(pts[0]) < width
				if behind and m.distance_to(pts[0]) > head_r:
					continue
				if m.distance_to(Geometry2D.get_closest_point_to_segment(m, p0, p1)) <= r:
					_fk[k] = kind
					_fl[k] = bed
					_fb[k] = bank


func is_walkable_ground(x: float, z: float) -> bool:
	var i := clampi(roundi((x - L.OX) / L.FS), 0, _fw - 1)
	var j := clampi(roundi((z - L.OZ) / L.FS), 0, _fd - 1)
	return _fk[j * _fw + i] == K_GROUND


func is_tree_slope(x: float, z: float) -> bool:
	var i := clampi(roundi((x - L.OX) / L.FS), 0, _fw - 1)
	var j := clampi(roundi((z - L.OZ) / L.FS), 0, _fd - 1)
	var k := j * _fw + i
	return _fk[k] == K_TREE and _cliff_lock[k] == 0


func get_splat_weights(x: float, z: float) -> Vector3:
	var i := clampi(roundi((x - L.OX) / L.FS), 0, _fw - 1)
	var j := clampi(roundi((z - L.OZ) / L.FS), 0, _fd - 1)
	var k := j * _fw + i
	return Vector3(_fdirt[k], _fpaving[k], _fbasalt[k])


func is_near_water(x: float, z: float, margin: float) -> bool:
	var p := Vector2(x, z)
	var r_fine := ceili(margin / L.FS)
	var ci := clampi(roundi((x - L.OX) / L.FS), 0, _fw - 1)
	var cj := clampi(roundi((z - L.OZ) / L.FS), 0, _fd - 1)
	for dj in range(-r_fine, r_fine + 1):
		for di in range(-r_fine, r_fine + 1):
			var ni := ci + di
			var nj := cj + dj
			if ni < 0 or nj < 0 or ni >= _fw or nj >= _fd:
				continue
			var kk := _fk[nj * _fw + ni]
			if (kk == K_WATER or kk == K_LAVA) and p.distance_to(Vector2(_fx(ni), _fz(nj))) <= margin:
				return true
	return false


func is_near_fresh_water(x: float, z: float, margin: float) -> bool:
	var p := Vector2(x, z)
	var r_fine := ceili(margin / L.FS)
	var ci := clampi(roundi((x - L.OX) / L.FS), 0, _fw - 1)
	var cj := clampi(roundi((z - L.OZ) / L.FS), 0, _fd - 1)
	for dj in range(-r_fine, r_fine + 1):
		for di in range(-r_fine, r_fine + 1):
			var ni := ci + di
			var nj := cj + dj
			if ni < 0 or nj < 0 or ni >= _fw or nj >= _fd:
				continue
			if _fk[nj * _fw + ni] == K_WATER and p.distance_to(Vector2(_fx(ni), _fz(nj))) <= margin:
				return true
	return false


func is_near_lava(x: float, z: float, margin: float) -> bool:
	var p := Vector2(x, z)
	var r_fine := ceili(margin / L.FS)
	var ci := clampi(roundi((x - L.OX) / L.FS), 0, _fw - 1)
	var cj := clampi(roundi((z - L.OZ) / L.FS), 0, _fd - 1)
	for dj in range(-r_fine, r_fine + 1):
		for di in range(-r_fine, r_fine + 1):
			var ni := ci + di
			var nj := cj + dj
			if ni < 0 or nj < 0 or ni >= _fw or nj >= _fd:
				continue
			if _fk[nj * _fw + ni] == K_LAVA and p.distance_to(Vector2(_fx(ni), _fz(nj))) <= margin:
				return true
	return false


func is_south_of_walkable(x: float, z: float, max_dz: float = 8.5) -> bool:
	var y0 := terrain_height_at(x, z)
	var ci := clampi(roundi((x - L.OX) / L.FS), 0, _fw - 1)
	var cj := clampi(roundi((z - L.OZ) / L.FS), 0, _fd - 1)
	var min_dj := ceili(1.5 / L.FS)
	var max_dj := ceili(max_dz / L.FS)
	for dj in range(min_dj, max_dj + 1):
		var nj := cj - dj
		if nj < 0:
			break
		for di in range(-3, 4):
			var ni := ci + di
			if ni < 0 or ni >= _fw:
				continue
			var nk := nj * _fw + ni
			if _fk[nk] == K_GROUND and absf(_fy[nk] - y0) <= 3.5:
				return true
	return false


func _build_environment() -> void:
	var env_root := _group(_root, "Environment")

	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.transform = Transform3D(SUN_BASIS, Vector3(0, 190, 0))
	sun.shadow_enabled = true
	# Camera top-down: chỗ xa nhất trong khung hình cách ~70 m. Để xa hơn là vẽ bóng cả những tầng không lên hình.
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 90.0
	_add(env_root, sun)

	var sky_mat := ProceduralSkyMaterial.new()
	var sky := Sky.new()
	sky.sky_material = sky_mat

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.fog_enabled = true

	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = env
	_add(env_root, we)

	# Màu / độ sáng ngày – đêm nằm trong MountainMood (đổi `time_of_day` ở Inspector là cả map đổi)
	var mood := MountainMood.new()
	mood.name = "Mood"
	mood.time_of_day = TIME_OF_DAY
	_add(env_root, mood)
	MountainMood.apply_to(sun, we, TIME_OF_DAY)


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
		return

	var mat_cap := StandardMaterial3D.new()
	mat_cap.albedo_texture = load("res://assets/textures/mountain/stone_floor_albedo.png")
	# Ảnh đá lát ngả xanh dương: nhân màu ấm để ra đá xám ấm, khớp đá lát của địa hình (natural_ground)
	mat_cap.albedo_color = Color(1.22, 1.12, 0.92)
	mat_cap.roughness = 0.84

	var mat_body := StandardMaterial3D.new()
	mat_body.albedo_texture = load("res://assets/textures/mountain/stone_wall_albedo.png")
	mat_body.albedo_color = Color(1.16, 1.08, 0.92)
	mat_body.roughness = 0.86

	var n_st := 0
	for s in L.STAIRS:
		var x0 := float(s[0])
		var z0 := float(s[1])
		var x1 := float(s[2])
		var z1 := float(s[3])
		var dir := String(s[4])
		var y_low := _y(int(s[5]))
		var y_high := _y(int(s[6]))
		var rise := y_high - y_low
		var vertical := (dir == "N" or dir == "S")
		var length := absf(z1 - z0) if vertical else absf(x1 - x0)
		var width := absf(x1 - x0) if vertical else absf(z1 - z0)
		var steps := maxi(6, int(round(rise / 0.32)))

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
		st_root.cap_material = mat_cap
		st_root.body_material = mat_body
		_add(g, st_root)
		st_root.rebuild()


func _build_bridges() -> void:
	var g := _group(_root, "Bridges")
	var bridge_scene := load(LOG_BRIDGE_SCENE) as PackedScene
	if bridge_scene == null:
		return
	for b in L.BRIDGES:
		var x0 := float(b[1])
		var z0 := float(b[2])
		var x1 := float(b[3])
		var z1 := float(b[4])
		var w := float(b[5])
		var y_base := _y(int(b[6])) - 0.16
		var a := Vector3(x0, y_base, z0)
		var e := Vector3(x1, y_base, z1)
		var delta := e - a
		var span := delta.length()
		var bridge := bridge_scene.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
		bridge.name = String(b[0])
		bridge.position = (a + e) * 0.5
		bridge.rotation.y = atan2(delta.x, delta.z)
		bridge.scale = Vector3(w / 3.4, 1.0, span / 9.0)
		_add(g, bridge)


func _build_fresh_water_and_falls() -> void:
	var g := _group(_root, "FreshWater")
	var water_scene: PackedScene = load(FLOW_WATER_SCENE)
	var water_mat: ShaderMaterial = load(WATER_MAT)
	for fw_def in L.FRESH_RIVERS:
		var w_name := String(fw_def[0])
		var pts: PackedVector2Array = fresh_rivers[w_name]
		var y_surface := _y(int(fw_def[2])) - 0.5
		var fw: Node3D = water_scene.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
		fw.name = w_name
		_add(g, fw)
		var p3 := PackedVector3Array()
		for v in pts:
			p3.append(Vector3(v.x, y_surface, v.y))
		fw.set("material", water_mat)
		fw.set("points", p3)
		fw.set("width", float(fw_def[3]) + 1.2)
		fw.set("start_width", 5.6)
		fw.set("taper_length", 4.0)
		fw.set("flow_speed", 1.15)
		fw.set("start_foam", 1.6)
		fw.set("end_foam", 0.0)
		fw.set("end_fade", 2.5)

	var fall_scene: PackedScene = load(FLOW_FALL_SCENE)
	if fall_scene != null:
		for f in L.WATERFALLS:
			var fall: Node3D = fall_scene.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
			fall.name = String(f[0])
			var top_y := _y(int(f[4])) - 0.28
			var bot_y := _y(int(f[5])) - 0.5
			var fdir := (f[6] as Vector2).normalized()
			fall.position = Vector3(float(f[1]), top_y, float(f[2]))
			fall.rotation.y = atan2(fdir.x, fdir.y)
			fall.set("width", float(f[3]))
			fall.set("height", top_y - bot_y)
			fall.set("lip_length", 0.75)
			fall.set("bend_radius", 1.5)
			fall.set("pool_spread", 2.6)
			fall.set("pool_fill", false)
			fall.set("flow_speed", 1.35)
			var wf_mi := fall.get_node_or_null("Water") as MeshInstance3D
			if wf_mi != null and wf_mi.mesh != null and wf_mi.mesh.material is ShaderMaterial:
				var wf_mat := (wf_mi.mesh.material as ShaderMaterial).duplicate() as ShaderMaterial
				wf_mat.set_shader_parameter(&"color_deep", Color(0.16, 0.38, 0.60, 1.0))
				wf_mat.set_shader_parameter(&"color_mid", Color(0.27, 0.56, 0.74, 1.0))
				wf_mat.set_shader_parameter(&"color_light", Color(0.62, 0.84, 0.94, 1.0))
				wf_mat.set_shader_parameter(&"color_foam", Color(0.95, 0.98, 1.0, 1.0))
				wf_mat.set_shader_parameter(&"emission_strength", 0.07)
				wf_mat.set_shader_parameter(&"up_normal_blend", 0.45)
				wf_mat.set_shader_parameter(&"band_mid", 0.44)
				wf_mat.set_shader_parameter(&"band_light", 0.64)
				wf_mat.set_shader_parameter(&"band_foam", 0.76)
				wf_mat.set_shader_parameter(&"aeration", 0.06)
				wf_mat.set_shader_parameter(&"lip_highlight", 0.22)
				wf_mat.set_shader_parameter(&"base_foam", 0.55)
				fall.set("water_material_override", wf_mat)
			_add(g, fall)
			if fall.has_method("_rebuild"):
				fall.call("_rebuild")
			elif fall.has_method("_update"):
				fall.call("_update")

	_build_hilltop_lake_and_feed_stream(g, water_mat)


func _build_hilltop_lake_and_feed_stream(g: Node3D, base_water_mat: ShaderMaterial) -> void:
	# 1. Hồ nước nhỏ trên đỉnh vách đá RiverGorgeCaveRoof
	var lk := L.HILLTOP_LAKE
	var lk_name := String(lk[0])
	var cx := float(lk[1])
	var cz := float(lk[2])
	var rx := float(lk[3])
	var rz := float(lk[4])
	var y_surf := float(lk[5])
	var rings := 16
	var segs := 48
	var ring_pts: Array = []
	for r_idx in range(rings + 1):
		var rf := float(r_idx) / float(rings)
		var ring := PackedVector3Array()
		ring.resize(segs)
		for a_idx in segs:
			var ang := (float(a_idx) / float(segs)) * TAU
			var rad_scale := 1.0 - (0.05 * sin(ang * 3.0 + 0.6) + 0.03 * cos(ang * 5.0 - 0.7))
			var px := cx + cos(ang) * rx * rad_scale * rf
			var pz := cz + sin(ang) * rz * rad_scale * rf
			ring[a_idx] = Vector3(px, y_surf, pz)
		ring_pts.append(ring)

	var st_lk := SurfaceTool.new()
	st_lk.begin(Mesh.PRIMITIVE_TRIANGLES)
	var dir_out := Vector2(cos(0.322), sin(0.322))
	var perp_out := Vector2(-dir_out.y, dir_out.x)
	for r_idx in rings:
		var r0: PackedVector3Array = ring_pts[r_idx]
		var r1: PackedVector3Array = ring_pts[r_idx + 1]
		for a_idx in segs:
			var a_next := (a_idx + 1) % segs
			var p00 := r0[a_idx]
			var p01 := r0[a_next]
			var p10 := r1[a_idx]
			var p11 := r1[a_next]
			var tris: Array = [[p00, p10, p11]] if r_idx == 0 else [[p00, p10, p11], [p00, p11, p01]]
			for tri in tris:
				for vtx: Vector3 in tri:
					var rel_v := Vector2(vtx.x - cx, vtx.z - cz)
					st_lk.set_uv(Vector2(rel_v.dot(perp_out) + 8.5, rel_v.dot(dir_out) + 8.5))
					st_lk.add_vertex(vtx)
	st_lk.generate_normals()
	var lk_mi := MeshInstance3D.new()
	lk_mi.name = lk_name
	lk_mi.mesh = st_lk.commit()
	lk_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var lk_mat := base_water_mat.duplicate() as ShaderMaterial
	lk_mat.render_priority = -1
	lk_mat.set_shader_parameter(&"is_lake", false)
	lk_mat.set_shader_parameter(&"bank_slowdown", 0.0)
	lk_mat.set_shader_parameter(&"width", 17.0)
	lk_mat.set_shader_parameter(&"length_m", 15.0)
	lk_mat.set_shader_parameter(&"flow_speed", 0.22)
	lk_mat.set_shader_parameter(&"ripple_height", 0.015)
	lk_mat.set_shader_parameter(&"depth_scale", 1.1)
	lk_mat.set_shader_parameter(&"foam_depth", 0.16)
	lk_mat.set_shader_parameter(&"clarity", 0.22)
	lk_mat.set_shader_parameter(&"fresnel", 0.35)
	lk_mat.set_shader_parameter(&"streak_across", 0.22)
	lk_mat.set_shader_parameter(&"streak_along", 0.09)
	lk_mat.set_shader_parameter(&"streak_amount", 0.24)
	lk_mat.set_shader_parameter(&"meander", 0.85)
	lk_mat.set_shader_parameter(&"emission_strength", 0.06)
	lk_mat.set_shader_parameter(&"start_fade", 0.0)
	lk_mat.set_shader_parameter(&"end_fade", 0.0)
	lk_mat.set_shader_parameter(&"start_foam", 0.0)
	lk_mat.set_shader_parameter(&"end_foam", 0.0)
	lk_mi.material_override = lk_mat
	_add(g, lk_mi)

	# 2. Suối tràn cong từ mép Đông Nam hồ đỉnh xuống thẳng đỉnh Thác Núi Bắc
	var stream_pts := _sample_feed_stream_3d(48)
	var n := stream_pts.size()
	if n < 2:
		return
	var v_dist := PackedFloat32Array()
	v_dist.resize(n)
	var total_len := 0.0
	for idx in n:
		if idx > 0:
			total_len += stream_pts[idx].distance_to(stream_pts[idx - 1])
		v_dist[idx] = total_len

	var rows: Array = []
	for idx in n:
		var t := float(idx) / float(n - 1)
		var half_w := lerpf(2.2, 2.8, t)
		var u_offs: Array[float] = [-half_w - 0.3, -half_w, 0.0, half_w, half_w + 0.3]
		var n_offs: Array[float] = [-0.35, 0.0, 0.06, 0.0, -0.35]
		var p_prev := stream_pts[maxi(idx - 1, 0)]
		var p_next := stream_pts[mini(idx + 1, n - 1)]
		var tangent := (p_next - p_prev).normalized()
		var perp3 := Vector3(tangent.z, 0.0, -tangent.x).normalized()
		var out_n := tangent.cross(perp3).normalized()
		if out_n.length_squared() < 0.001:
			out_n = Vector3.UP
		var center := stream_pts[idx]
		var row := PackedVector3Array()
		row.resize(5)
		for c in 5:
			row[c] = center + perp3 * u_offs[c] + out_n * n_offs[c]
		rows.append(row)

	var st_fw := SurfaceTool.new()
	st_fw.begin(Mesh.PRIMITIVE_TRIANGLES)
	for idx in n - 1:
		var t0 := float(idx) / float(n - 1)
		var t1 := float(idx + 1) / float(n - 1)
		var hw0 := lerpf(2.2, 2.8, t0)
		var hw1 := lerpf(2.2, 2.8, t1)
		var u0_arr: Array[float] = [-hw0 - 0.3, -hw0, 0.0, hw0, hw0 + 0.3]
		var u1_arr: Array[float] = [-hw1 - 0.3, -hw1, 0.0, hw1, hw1 + 0.3]
		var v0 := v_dist[idx]
		var v1 := v_dist[idx + 1]
		var r0: PackedVector3Array = rows[idx]
		var r1: PackedVector3Array = rows[idx + 1]
		for c in 4:
			var u00 := 2.7 + u0_arr[c]
			var u10 := 2.7 + u0_arr[c + 1]
			var u01 := 2.7 + u1_arr[c]
			var u11 := 2.7 + u1_arr[c + 1]
			var p00 := r0[c]
			var p10 := r0[c + 1]
			var p01 := r1[c]
			var p11 := r1[c + 1]
			for tri in [
				[[p00, u00, v0], [p10, u10, v0], [p11, u11, v1]],
				[[p00, u00, v0], [p11, u11, v1], [p01, u01, v1]],
			]:
				for vtx in tri:
					st_fw.set_uv(Vector2(float(vtx[1]), float(vtx[2])))
					st_fw.add_vertex(vtx[0])
	st_fw.generate_normals()
	var sw_mi := MeshInstance3D.new()
	sw_mi.name = "SuoiDinhThac"
	sw_mi.mesh = st_fw.commit()
	sw_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sw_mat := base_water_mat.duplicate() as ShaderMaterial
	sw_mat.set_shader_parameter(&"is_lake", false)
	sw_mat.set_shader_parameter(&"bank_slowdown", 0.0)
	sw_mat.set_shader_parameter(&"width", 5.4)
	sw_mat.set_shader_parameter(&"length_m", maxf(1.0, total_len))
	sw_mat.set_shader_parameter(&"flow_speed", 1.25)
	sw_mat.set_shader_parameter(&"ripple_height", 0.025)
	sw_mat.set_shader_parameter(&"depth_scale", 0.85)
	sw_mat.set_shader_parameter(&"foam_depth", 0.15)
	sw_mat.set_shader_parameter(&"clarity", 0.18)
	sw_mat.set_shader_parameter(&"fresnel", 0.35)
	sw_mat.set_shader_parameter(&"streak_amount", 0.42)
	sw_mat.set_shader_parameter(&"emission_strength", 0.06)
	sw_mat.set_shader_parameter(&"start_fade", 2.2)
	sw_mat.set_shader_parameter(&"end_fade", 0.0)
	sw_mat.set_shader_parameter(&"start_foam", 0.0)
	sw_mat.set_shader_parameter(&"end_foam", 0.9)
	sw_mi.material_override = sw_mat
	_add(g, sw_mi)


func _build_cave_interior_water(g: Node3D, base_water_mat: ShaderMaterial) -> void:
	var specs := [
		["SuoiNgam_Mine1", 9.0, 13.0, 24.0, 36.0, 18.55, 0.95, false],
		["SuoiNgam_HangPhaLe", -23.5, -4.5, -52.5, -49.5, 36.55, 0.85, true],
		["SuoiNgam_Secret01", 35.0, 49.0, 128.2, 131.8, 4.45, 0.55, true],
	]
	for sp in specs:
		var mat := base_water_mat.duplicate() as ShaderMaterial
		var w := absf(float(sp[4]) - float(sp[3])) if bool(sp[7]) else absf(float(sp[2]) - float(sp[1]))
		var l := absf(float(sp[2]) - float(sp[1])) if bool(sp[7]) else absf(float(sp[4]) - float(sp[3]))
		mat.set_shader_parameter(&"is_lake", false)
		mat.set_shader_parameter(&"bank_slowdown", 0.0)
		mat.set_shader_parameter(&"width", w)
		mat.set_shader_parameter(&"length_m", l)
		mat.set_shader_parameter(&"flow_speed", float(sp[6]))
		mat.set_shader_parameter(&"depth_scale", 0.85)
		mat.set_shader_parameter(&"foam_depth", 0.14)
		mat.set_shader_parameter(&"clarity", 0.20)
		mat.set_shader_parameter(&"emission_strength", 0.06)
		mat.set_shader_parameter(&"ripple_height", 0.018)
		_add_cave_stream_quad(g, String(sp[0]), float(sp[1]), float(sp[2]), float(sp[3]), float(sp[4]), float(sp[5]), mat, bool(sp[7]))


func _build_cave_interior_lava(g: Node3D, base_lava_mat: ShaderMaterial) -> void:
	var mat := base_lava_mat.duplicate() as ShaderMaterial
	mat.set_shader_parameter(&"is_lake", false)
	mat.set_shader_parameter(&"bank_slowdown", 0.0)
	mat.set_shader_parameter(&"width", 3.6)
	mat.set_shader_parameter(&"length_m", 13.0)
	mat.set_shader_parameter(&"flow_speed", 0.45)
	mat.set_shader_parameter(&"ripple_height", 0.015)
	_add_cave_stream_quad(g, "KheDungNham_HangDong", -30.5, -17.5, -116.3, -112.7, 58.25, mat, true)


func _add_cave_stream_quad(
	g: Node3D, s_name: String,
	x0: float, x1: float, z0: float, z1: float, y_surf: float,
	mat: ShaderMaterial, flow_along_x: bool
) -> void:
	var nx := 12
	var nz := 4
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for iz in nz:
		var fz0 := float(iz) / float(nz)
		var fz1 := float(iz + 1) / float(nz)
		var pz0 := lerpf(z0, z1, fz0)
		var pz1 := lerpf(z0, z1, fz1)
		for ix in nx:
			var fx0 := float(ix) / float(nx)
			var fx1 := float(ix + 1) / float(nx)
			var px0 := lerpf(x0, x1, fx0)
			var px1 := lerpf(x0, x1, fx1)
			var p00 := Vector3(px0, y_surf, pz0)
			var p10 := Vector3(px1, y_surf, pz0)
			var p11 := Vector3(px1, y_surf, pz1)
			var p01 := Vector3(px0, y_surf, pz1)
			for tri in [[p00, p10, p11], [p00, p11, p01]]:
				for v: Vector3 in tri:
					var uv := Vector2(v.z - z0, v.x - x0) if flow_along_x else Vector2(v.x - x0, v.z - z0)
					st.set_uv(uv)
					st.add_vertex(v)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = s_name
	mi.mesh = st.commit()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.material_override = mat
	_add(g, mi)


func _build_lava() -> void:
	var g := _group(_root, "LavaRivers")
	var scene: PackedScene = load(FLOW_WATER_SCENE)
	var lava_mat: ShaderMaterial = load(LAVA_MAT)

	var stream_tapers := {
		"SongDungNham_Thuong": [0.0, 0.0, 0.0],
		"SongDungNham_Dong": [5.4, 7.6, 0.0],
		"SongDungNham_HaLuu": [7.6, 0.0, 2.2],
	}
	for w in L.LAVA_RIVERS:
		var w_name := String(w[0])
		var y_surface := _y(int(w[2])) - 0.6
		var tap: Array = stream_tapers.get(w_name, [0.0, 0.0, 0.0])
		_add_lava_stream_node(g, scene, lava_mat, w_name, lava_rivers[w_name], y_surface, float(w[3]) + 1.4, 0.50, 1.2, float(tap[0]), float(tap[1]), float(tap[2]))
		if lava_spans.has(w_name):
			var spans := PackedVector2Array()
			for v: Vector2 in lava_spans[w_name]:
				spans.append(v + v.normalized() * 0.7)   # lấn vào bờ như `rộng + 1,4` của các sông khác
			g.get_node(w_name).set("left_spans", spans)
	_build_curved_lava_falls(g, lava_mat)


func _add_lava_stream_node(
	g: Node3D, scene: PackedScene, lava_mat: ShaderMaterial,
	w_name: String, pts: PackedVector2Array, y_surface: float,
	w_width: float, flow_spd: float, foam: float,
	start_w: float = 0.0, end_w: float = 0.0, end_fade: float = 0.0
) -> void:
	var fw: Node3D = scene.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	fw.name = w_name
	_add(g, fw)
	var p3 := PackedVector3Array()
	for v in pts:
		p3.append(Vector3(v.x, y_surface, v.y))
	fw.set("material", lava_mat)
	fw.set("points", p3)
	fw.set("width", w_width)
	fw.set("start_width", start_w)
	fw.set("end_width", end_w)
	fw.set("taper_length", 5.0)
	fw.set("flow_speed", flow_spd)
	fw.set("start_foam", foam)
	fw.set("end_foam", foam)
	fw.set("end_fade", end_fade)


func _build_curved_lava_falls(g: Node3D, base_lava_mat: ShaderMaterial) -> void:
	for f_def in L.LAVA_FALLS:
		var f_name := String(f_def[0])
		if f_name == "ThacDungNham_KheDrop":
			_build_lava_flow_waterfall(g, f_def)
			continue
		var top_xz: Vector2 = f_def[1]
		var bot_xz: Vector2 = f_def[2]
		var w := float(f_def[3])
		var half_w := w * 0.5
		var y_top := float(f_def[4])
		var y_bot := float(f_def[5])
		var lip_len := float(f_def[6])
		var free_fall: bool = f_def.size() > 7 and bool(f_def[7])

		var horiz := top_xz.distance_to(bot_xz)
		if horiz < 0.5:
			continue
		var dir := (bot_xz - top_xz).normalized()
		var perp := Vector2(dir.y, -dir.x)

		var steps := 56
		var n := steps + 1
		var total_h := lip_len + horiz
		var xz_arr := PackedVector2Array()
		var y_arr := PackedFloat32Array()
		xz_arr.resize(n)
		y_arr.resize(n)

		for idx in n:
			var u := float(idx) / float(steps)
			var s := u * total_h - lip_len
			xz_arr[idx] = top_xz + dir * s
			if s <= 0.0:
				y_arr[idx] = y_top
			else:
				var t := clampf(s / horiz, 0.0, 1.0)
				if free_fall:
					var drop_curve := pow(t, 1.95)
					y_arr[idx] = lerpf(y_top, y_bot - 1.35, drop_curve)
				else:
					var lip_bend := smoothstep(0.0, 0.14, t)
					var drop_curve := pow(t, 1.45)
					y_arr[idx] = lerpf(y_top, y_bot - 1.35, clampf(0.12 * lip_bend + 0.88 * drop_curve, 0.0, 1.0))

		# Đẩy thác tách khỏi mép vách đá theo phương ngang & giữ mặt trên cao hơn vách tối thiểu 0.55m (trừ thác rơi tự do từ máng)
		if not free_fall:
			for idx in range(1, n - 4):
				var s := (float(idx) / float(steps)) * total_h - lip_len
				if s <= 0.0:
					continue
				var p_c := xz_arr[idx]
				var max_ty := maxf(terrain_height_at(p_c.x, p_c.y), maxf(
					terrain_height_at(p_c.x - perp.x * half_w, p_c.y - perp.y * half_w),
					terrain_height_at(p_c.x + perp.x * half_w, p_c.y + perp.y * half_w)
				))
				if y_arr[idx] < max_ty + 0.55:
					var push := clampf((max_ty + 0.55 - y_arr[idx]) * 0.22, 0.0, 2.2)
					xz_arr[idx] += dir * push
					var p_pushed := xz_arr[idx]
					var pushed_ty := maxf(terrain_height_at(p_pushed.x, p_pushed.y), maxf(
						terrain_height_at(p_pushed.x - perp.x * half_w, p_pushed.y - perp.y * half_w),
						terrain_height_at(p_pushed.x + perp.x * half_w, p_pushed.y + perp.y * half_w)
					))
					y_arr[idx] = clampf(maxf(y_arr[idx], pushed_ty + 0.55), y_bot - 1.35, y_top + 0.3)

		# Bảo toàn dốc đi xuống & làm mượt 4 lượt để thác cong tự nhiên, không khấc
		for idx in range(1, n):
			if y_arr[idx] > y_arr[idx - 1]:
				y_arr[idx] = y_arr[idx - 1]
		var y_buf := PackedFloat32Array(y_arr)
		var xz_buf := PackedVector2Array(xz_arr)
		for _pass in 4:
			for idx in range(1, n - 1):
				y_buf[idx] = 0.25 * y_arr[idx - 1] + 0.5 * y_arr[idx] + 0.25 * y_arr[idx + 1]
				xz_buf[idx] = xz_arr[idx - 1] * 0.25 + xz_arr[idx] * 0.5 + xz_arr[idx + 1] * 0.25
			y_arr = PackedFloat32Array(y_buf)
			xz_arr = PackedVector2Array(xz_buf)
		y_arr[0] = maxf(y_arr[0], y_top)
		y_arr[n - 1] = y_bot - 1.35
		for idx in range(1, n):
			if y_arr[idx] > y_arr[idx - 1]:
				y_arr[idx] = y_arr[idx - 1]

		var v_dist := PackedFloat32Array()
		v_dist.resize(n)
		var total_len := 0.0
		for idx in n:
			if idx > 0:
				var p0 := Vector3(xz_arr[idx - 1].x, y_arr[idx - 1], xz_arr[idx - 1].y)
				var p1 := Vector3(xz_arr[idx].x, y_arr[idx], xz_arr[idx].y)
				total_len += p1.distance_to(p0)
			v_dist[idx] = total_len

		# Mặt cắt 7 cột cong tròn theo pháp tuyến 3D out_n & thu/mở bề rộng tự nhiên từ đỉnh xuống chân thác
		var u_fracs: Array[float] = [-1.06, -1.0, -0.5, 0.0, 0.5, 1.0, 1.06]
		var y_offs: Array[float] = [-0.42, -0.05, 0.14, 0.22, 0.14, -0.05, -0.42]
		var perp3 := Vector3(perp.x, 0.0, perp.y)
		var rows: Array = []
		for idx in n:
			var u_fall := float(idx) / float(maxi(n - 1, 1))
			var w_scale := lerpf(0.88, 1.0, smoothstep(0.0, 0.35, u_fall))
			w_scale = lerpf(w_scale, 1.18, smoothstep(0.55, 1.0, u_fall))
			var row_hw := half_w * w_scale
			var c_xz := xz_arr[idx]
			var cy := y_arr[idx]
			var i_prev := maxi(idx - 1, 0)
			var i_next := mini(idx + 1, n - 1)
			var p_prev := Vector3(xz_arr[i_prev].x, y_arr[i_prev], xz_arr[i_prev].y)
			var p_next := Vector3(xz_arr[i_next].x, y_arr[i_next], xz_arr[i_next].y)
			var tangent := (p_next - p_prev).normalized()
			var out_n := tangent.cross(perp3).normalized()
			if out_n.length_squared() < 0.001:
				out_n = Vector3.UP
			var center := Vector3(c_xz.x, cy, c_xz.y)
			var row := PackedVector3Array()
			row.resize(7)
			for c in 7:
				row[c] = center + perp3 * (u_fracs[c] * row_hw) + out_n * y_offs[c]
			rows.append(row)

		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var full_w := w * 1.06
		for idx in n - 1:
			var v0 := v_dist[idx]
			var v1 := v_dist[idx + 1]
			var r0: PackedVector3Array = rows[idx]
			var r1: PackedVector3Array = rows[idx + 1]
			for c in 6:
				var u0 := (u_fracs[c] + 1.06) * half_w
				var u1 := (u_fracs[c + 1] + 1.06) * half_w
				var p00 := r0[c]
				var p10 := r0[c + 1]
				var p01 := r1[c]
				var p11 := r1[c + 1]
				for tri in [
					[[p00, u0, v0], [p11, u1, v1], [p10, u1, v0]],
					[[p00, u0, v0], [p01, u0, v1], [p11, u1, v1]],
				]:
					for vtx in tri:
						st.set_uv(Vector2(float(vtx[1]), float(vtx[2])))
						st.add_vertex(vtx[0])

		st.generate_normals()
		var mi := MeshInstance3D.new()
		mi.name = f_name
		mi.mesh = st.commit()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mat := base_lava_mat.duplicate() as ShaderMaterial
		mat.render_priority = 1
		mat.set_shader_parameter(&"width", full_w)
		mat.set_shader_parameter(&"length_m", maxf(1.0, total_len))
		mat.set_shader_parameter(&"flow_speed", 1.15)
		mat.set_shader_parameter(&"start_foam", 1.4)
		mat.set_shader_parameter(&"end_foam", 2.2)
		mat.set_shader_parameter(&"start_fade", 1.1)
		mat.set_shader_parameter(&"end_fade", 1.8)
		mat.set_shader_parameter(&"ripple_height", 0.0)
		mi.material_override = mat
		_add(g, mi)


func _build_lava_flow_waterfall(g: Node3D, f_def: Array) -> void:
	var fall_scene: PackedScene = load(FLOW_FALL_SCENE)
	if fall_scene == null:
		return
	var fall: Node3D = fall_scene.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	fall.name = String(f_def[0])
	var top_xz: Vector2 = f_def[1]
	var bot_xz: Vector2 = f_def[2]
	var w := float(f_def[3])
	var y_top := float(f_def[4])
	var y_bot := float(f_def[5])
	var lip_len := float(f_def[6])
	var dir := (bot_xz - top_xz).normalized()
	if dir.length_squared() < 0.001:
		dir = Vector2(0.0, 1.0)

	fall.position = Vector3(top_xz.x, y_top, top_xz.y)
	fall.rotation.y = atan2(dir.x, dir.y)
	fall.set("width", w)
	fall.set("height", y_top - y_bot)
	fall.set("lip_length", lip_len)
	fall.set("bend_radius", 1.15)
	fall.set("flow_speed", 0.85)
	fall.set("gravity", 2.4)
	fall.set("pool_spread", 3.2)
	fall.set("pool_fill", false)
	fall.set("splash_enabled", true)

	var wf_mi := fall.get_node_or_null("Water") as MeshInstance3D
	if wf_mi != null and wf_mi.mesh != null and wf_mi.mesh.material is ShaderMaterial:
		var wf_mat := (wf_mi.mesh.material as ShaderMaterial).duplicate() as ShaderMaterial
		wf_mat.set_shader_parameter(&"color_deep", Color(0.50, 0.05, 0.008, 1.0))
		wf_mat.set_shader_parameter(&"color_mid", Color(0.84, 0.22, 0.018, 1.0))
		wf_mat.set_shader_parameter(&"color_light", Color(0.98, 0.54, 0.04, 1.0))
		wf_mat.set_shader_parameter(&"color_foam", Color(1.0, 0.80, 0.16, 1.0))
		wf_mat.set_shader_parameter(&"emission_strength", 0.72)
		wf_mat.set_shader_parameter(&"up_normal_blend", 0.55)
		wf_mat.set_shader_parameter(&"streak_across", 0.32)
		wf_mat.set_shader_parameter(&"streak_along", 0.16)
		wf_mat.set_shader_parameter(&"band_mid", 0.36)
		wf_mat.set_shader_parameter(&"band_light", 0.62)
		wf_mat.set_shader_parameter(&"band_foam", 0.80)
		wf_mat.set_shader_parameter(&"aeration", 0.08)
		wf_mat.set_shader_parameter(&"lip_highlight", 0.16)
		wf_mat.set_shader_parameter(&"base_foam", 0.60)
		wf_mat.set_shader_parameter(&"edge_ragged", 0.14)
		wf_mat.set_shader_parameter(&"lip_fade", 1.2)
		fall.set("water_material_override", wf_mat)

	var pool_mi := fall.get_node_or_null("Pool") as MeshInstance3D
	if pool_mi != null and pool_mi.mesh != null and pool_mi.mesh.material is ShaderMaterial:
		var pool_mat := (pool_mi.mesh.material as ShaderMaterial).duplicate() as ShaderMaterial
		pool_mat.set_shader_parameter(&"color_deep", Color(0.45, 0.04, 0.008, 1.0))
		pool_mat.set_shader_parameter(&"color_mid", Color(0.84, 0.22, 0.018, 1.0))
		pool_mat.set_shader_parameter(&"color_light", Color(0.98, 0.54, 0.04, 1.0))
		pool_mat.set_shader_parameter(&"color_foam", Color(1.0, 0.78, 0.16, 1.0))
		pool_mat.set_shader_parameter(&"emission_strength", 0.72)
		pool_mat.set_shader_parameter(&"wave_spacing", 0.75)
		pool_mat.set_shader_parameter(&"wave_speed", 0.42)
		pool_mat.set_shader_parameter(&"wave_thickness", 0.36)
		pool_mat.set_shader_parameter(&"wave_height", 0.045)
		pool_mat.set_shader_parameter(&"impact_foam", 0.45)
		fall.set("pool_material_override", pool_mat)

	var spark_grad := Gradient.new()
	spark_grad.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	spark_grad.colors = PackedColorArray([Color.html("#FFEB59"), Color.html("#FF610A"), Color.html("#A60F0300")])
	var splash := fall.get_node_or_null("Splash") as CPUParticles3D
	if splash != null:
		splash.color_ramp = spark_grad
		splash.initial_velocity_min = 1.2
		splash.initial_velocity_max = 2.8
	var lip_spray := fall.get_node_or_null("LipSpray") as CPUParticles3D
	if lip_spray != null:
		lip_spray.color_ramp = spark_grad
	var mist_grad := Gradient.new()
	mist_grad.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	mist_grad.colors = PackedColorArray([Color.html("#FF7A1A00"), Color.html("#D93D0D42"), Color.html("#2E1A1400")])
	var mist := fall.get_node_or_null("Mist") as CPUParticles3D
	if mist != null:
		mist.color_ramp = mist_grad
		mist.scale_amount_min = 0.9
		mist.scale_amount_max = 1.8
		mist.gravity = Vector3(0.0, 0.55, 0.0)

	_add(g, fall)
	if fall.has_method("_update"):
		fall.call("_update")


func _build_stepping_stones() -> void:
	if L.LAVA_STEPPING_STONES.is_empty():
		return
	var g := _group(_root, "SteppingStones")
	# Ấn 2: trụ nằm chìm dưới dung nham tới khi bộ điều phối 3 Ấn gọi `reveal`.
	g.set_script(load(S_RISING_STONES))
	var stone_scene := load(STEPPING_STONE_SCENE) as PackedScene
	for i in L.LAVA_STEPPING_STONES.size():
		var st := stone_scene.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as StaticBody3D
		st.name = "BasaltSteppingStone_%d" % i
		st.position = L.LAVA_STEPPING_STONES[i]
		st.rotation.y = float(i) * 0.7
		_add(g, st)


func _build_buildings() -> void:
	var g := _group(_root, "Buildings")
	for b in L.BUILDINGS:
		var b_id := String(b[0])
		var scene_path := "res://entities/objects/mountain/%s.tscn" % b_id
		var pos: Vector3 = b[1]
		var rot_y := deg_to_rad(float(b[2]))
		var sc := float(b[3])
		var ty := terrain_height_at(pos.x, pos.z)
		if absf(ty - pos.y) < 1.2:
			pos.y = ty
		var inst: Node3D = (load(scene_path) as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
		inst.name = "%s_%d" % [b_id.to_pascal_case(), g.get_child_count()]
		inst.position = pos
		inst.rotation.y = rot_y
		if not is_equal_approx(sc, 1.0):
			inst.scale = Vector3.ONE * sc
		_add(g, inst)

	var arch_scene := load(CAVE_ARCH_SCENE) as PackedScene
	if arch_scene != null:
		for i in L.CAVE_ARCHES.size():
			var ca: Array = L.CAVE_ARCHES[i]
			var ax := float(ca[0])
			var az := float(ca[1])
			var arch := arch_scene.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
			arch.name = "MountainCaveArch_%d" % i
			arch.position = Vector3(ax, terrain_height_at(ax, az), az)
			arch.rotation.y = deg_to_rad(float(ca[2]))
			_add(g, arch)


func _build_border_walls() -> void:
	var border := _group(_root, "MountainBorder")
	var body := StaticBody3D.new()
	body.name = "InvisibleBoundaryWalls"
	_add(border, body)
	var min_x := L.OX
	var max_x := L.OX + L.VW * L.CELL
	var min_z := L.OZ
	var max_z := L.OZ + L.VD * L.CELL
	var cx := 0.5 * (min_x + max_x)
	var cz := 0.5 * (min_z + max_z)
	_add_wall_box(body, "Wall_North", Vector3(cx, 70, min_z), Vector3((max_x - min_x) + 4.0, 180, 4))
	_add_wall_box(body, "Wall_South", Vector3(cx, 70, max_z), Vector3((max_x - min_x) + 4.0, 180, 4))
	_add_wall_box(body, "Wall_West", Vector3(min_x, 70, cz), Vector3(4, 180, (max_z - min_z) + 6.0))
	_add_wall_box(body, "Wall_East", Vector3(max_x, 70, cz), Vector3(4, 180, (max_z - min_z) + 6.0))


func _add_wall_box(parent: Node3D, n: String, center: Vector3, size: Vector3) -> void:
	var cs := CollisionShape3D.new()
	cs.name = n
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	cs.position = center
	_add(parent, cs)


## Tường vô hình quanh vùng chơi (`_bound_cells`): gộp các ô liền nhau thành hộp dài; đạn Súng bay xuyên qua.
## Hộp sát ô tường, không lấn vào lối hẹp (cổng Mỏ 1); khe chéo giữa hai hộp ≤ 0,3 m – Foxy không lọt.
func _build_play_bound_walls() -> void:
	const ABOVE := 12.0
	var body := StaticBody3D.new()
	body.name = "PlayAreaBoundary"
	_add(_root.get_node("MountainBorder"), body)
	body.add_to_group("bullet_pass_through", true)
	var left := _bound_cells.duplicate()
	var keys := _bound_cells.keys()
	keys.sort()
	for k: int in keys:
		if not left.has(k):
			continue
		var step := 1
		var run := _bound_run(left, k, 1)
		var run_z := _bound_run(left, k, _fw)
		if run_z > run:
			step = _fw
			run = run_z
		var lo := INF
		var hi := -INF
		for n in run:
			var c := k + n * step
			lo = minf(lo, minf(_fy[c], float(left[c])))
			hi = maxf(hi, maxf(_fy[c], float(left[c])))
			left.erase(c)
		lo -= 1.0
		hi += ABOVE
		var length := (run - 1) * L.FS
		var along_x := step == 1
		var mid := Vector3(_fx(k % _fw), (lo + hi) * 0.5, _fz(k / _fw)) + (Vector3(length, 0, 0) if along_x else Vector3(0, 0, length)) * 0.5
		_add_wall_box(body, "Bound_%04d" % body.get_child_count(), mid, Vector3(length + 0.2, hi - lo, 0.7) if along_x else Vector3(0.7, hi - lo, length + 0.2))


## Số ô tường liền nhau từ `k` theo bước `step`, độ cao chỗ đứng lệch ≤ 4 m
func _bound_run(cells: Dictionary, k: int, step: int) -> int:
	var n := 1
	while cells.has(k + n * step) and absf(float(cells[k + n * step]) - float(cells[k])) < 4.0:
		n += 1
	return n


func _build_gameplay() -> void:
	print("--- Tiến hành dựng gameplay MountainGameplay ---")
	GAMEPLAY_BUILDER.new().build(self, _root)


func _collect_placed_xf_rec(node: Node, parent_xf: Transform3D, out: Array) -> void:
	for ch in node.get_children():
		if not (ch is Node3D):
			continue
		var n3 := ch as Node3D
		var wxf := parent_xf * n3.transform
		# Vật trang trí xưởng rèn đổ nát (`MountainForgeRuinProp`) dựng hình lúc `_ready` nên chưa có con lúc dựng.
		if n3.scene_file_path != "" or n3.is_in_group(&"forge_ruin"):
			out.append([Vector2(wxf.origin.x, wxf.origin.z), 3.0])
		elif n3.get_child_count() > 0:
			_collect_placed_xf_rec(n3, wxf, out)


const DECOR_NO_SHADOW := ["grass/", "pebble", "mushroom/", "flora/fern", "flora/ivy", "flora/lily", "flora/dead_small", "_small"]
const DECOR_CHUNK := 48.0


func _extract_decor_parts(path: String) -> Array:
	var res := ResourceLoader.load(path)
	if not (res is PackedScene):
		return []
	var inst := (res as PackedScene).instantiate() as Node3D
	if inst == null:
		return []
	var out: Array = []
	for ch in inst.find_children("*", "MeshInstance3D", true, false):
		var mi := ch as MeshInstance3D
		if mi == null or mi.mesh == null or not mi.visible:
			continue
		var xf := mi.transform
		var p := mi.get_parent()
		while p != null and p != inst:
			if p is Node3D:
				xf = (p as Node3D).transform * xf
			p = p.get_parent()
		var mat: Material = mi.material_override
		if mat == null and mi.get_surface_override_material_count() > 0:
			mat = mi.get_surface_override_material(0)
		out.append([mi.mesh, xf, mat])
	inst.free()
	return out


## Đuốc trang trí theo `MountainLayout.TORCHES` (nhóm `Torches` – sửa / xoá từng cây trong editor được)
func _build_torches() -> void:
	var g := _group(_root, "Torches")
	var count := {}
	for t: Array in L.TORCHES:
		var kind := String(t[0])
		var x := float(t[1])
		var z := float(t[2])
		var lo := terrain_height_at(x, z)
		var hi := lo
		for o: Vector2 in [Vector2(0.5, 0.0), Vector2(-0.5, 0.0), Vector2(0.0, 0.5), Vector2(0.0, -0.5)]:
			var h := terrain_height_at(x + o.x, z + o.y)
			lo = minf(lo, h)
			hi = maxf(hi, h)
		if hi - lo > 0.75:
			push_warning("Đuốc %s (%.1f; %.1f) đứng trên chỗ dốc %.2f m" % [kind, x, z, hi - lo])
		count[kind] = int(count.get(kind, 0)) + 1
		var inst := (load("res://entities/objects/mountain/mountain_torch_%s.tscn" % kind) as PackedScene).instantiate() as Node3D
		inst.name = "Torch_%s_%02d" % [kind, count[kind]]
		inst.position = Vector3(x, minf(terrain_height_at(x, z), lo + 0.15), z)
		inst.rotation.y = deg_to_rad(float(t[3]))
		_add(g, inst)


func _on_torch(x: float, z: float) -> bool:
	for t: Array in L.TORCHES:
		if Vector2(x - float(t[1]), z - float(t[2])).length() < 1.5:
			return true
	return false


func _build_decor() -> void:
	print("--- Tiến hành rải cảnh quan MountainDecor ---")
	var placed: Array = []
	for grp_name in ["Buildings", "Gameplay", "SteppingStones", "Bridges"]:
		var grp := _root.get_node_or_null(grp_name)
		if grp is Node3D:
			_collect_placed_xf_rec(grp, (grp as Node3D).transform, placed)

	# Rải theo địa hình CHƯA cắt vách nam (giữ nguyên cảnh quan cả map) rồi bỏ đồ nằm trên phần bị cắt
	var cut_data := get_terrain_data()
	var cut_fy := _fy
	_cached_terrain_data = cut_data.duplicate()
	_cached_terrain_data.heights = _fy_uncut
	_fy = _fy_uncut
	var items: Array = DECOR_BUILDER.new().scatter(self, placed)
	_cached_terrain_data = cut_data
	_fy = cut_fy
	items = items.filter(func(it: Array) -> bool:
		var o := (it[1] as Transform3D).origin
		return not is_south_cut(o.x, o.z) and pit_ridge_distance(o.x, o.z).x > 4.5 and not _on_torch(o.x, o.z))
	var sizes := {}
	var scattered := items.size()
	items = items.filter(_decor_visible.bind(sizes))
	print("Bỏ cảnh quan không thấy được: %d / %d" % [scattered - items.size(), scattered])
	var decor_root := Node3D.new()
	decor_root.name = "Decor"
	var solid_root := Node3D.new()
	solid_root.name = "Solid"
	decor_root.add_child(solid_root)
	solid_root.owner = decor_root

	var is_headless := DisplayServer.get_name() == "headless"
	var batched_root := Node3D.new()
	batched_root.name = "NonSolid" if is_headless else "Batched"
	decor_root.add_child(batched_root)
	batched_root.owner = decor_root
	if is_headless:
		push_warning("Đang chạy headless — dùng fallback Decor/NonSolid; chạy không --headless để gộp MultiMesh Decor/Batched.")

	var groups := {}
	var parts_cache := {}
	var n_solid := 0
	var n_nonsolid := 0

	for i in items.size():
		var it: Array = items[i]
		var scene_path := String(it[0])
		var xf: Transform3D = it[1]
		var is_solid := bool(it[2])
		if is_solid or is_headless:
			var inst := (load(scene_path) as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
			inst.name = "%s_%d" % [scene_path.get_file().get_basename(), i]
			inst.transform = xf
			if it.size() >= 4 and it[3] is Dictionary:
				var props: Dictionary = it[3]
				for pk in props.keys():
					inst.set(String(pk), props[pk])
			var parent_grp: Node3D = solid_root if is_solid else batched_root
			parent_grp.add_child(inst)
			inst.owner = decor_root
			if is_solid:
				n_solid += 1
			else:
				n_nonsolid += 1
			continue

		if not parts_cache.has(scene_path):
			parts_cache[scene_path] = _extract_decor_parts(scene_path)
		var ch := Vector2i(floori(xf.origin.x / DECOR_CHUNK), floori(xf.origin.z / DECOR_CHUNK))
		var parts: Array = parts_cache[scene_path]
		for part_idx in parts.size():
			var key := "%s|%d|%d_%d" % [scene_path, part_idx, ch.x, ch.y]
			if not groups.has(key):
				groups[key] = []
			groups[key].append(xf * (parts[part_idx][1] as Transform3D))
		n_nonsolid += 1

	if not is_headless:
		for key: String in groups:
			var bits := key.split("|")
			var scene_path := bits[0]
			var part: Array = parts_cache[scene_path][int(bits[1])]
			var xfs: Array = groups[key]
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = part[0]
			mm.instance_count = xfs.size()
			for idx in xfs.size():
				mm.set_instance_transform(idx, xfs[idx])
			var mmi := MultiMeshInstance3D.new()
			mmi.name = "%s_%s_%s" % [scene_path.get_file().get_basename(), bits[1], bits[2]]
			mmi.multimesh = mm
			if part[2] != null:
				mmi.material_override = part[2]
			var shadow := true
			for k in DECOR_NO_SHADOW:
				if scene_path.contains(k):
					shadow = false
					break
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			batched_root.add_child(mmi)
			mmi.owner = decor_root

	print("MountainDecor: %d solid, %d non-solid (%d MultiMesh)" % [n_solid, n_nonsolid, groups.size()])

	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DECOR_OUTPUT.get_base_dir()))
	var ps := PackedScene.new()
	ps.pack(decor_root)
	decor_root.free()
	ResourceSaver.save(ps, DECOR_OUTPUT, ResourceSaver.FLAG_COMPRESS)

	var decor_inst: Node3D = (load(DECOR_OUTPUT) as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	_add(_root, decor_inst)
	var gp_node := _root.get_node_or_null("Gameplay")
	if gp_node != null:
		_root.move_child(decor_inst, gp_node.get_index())


## Bỏ mặt nước, dung nham, công trình nằm hẳn ngoài tầm nhìn (hồ + suối trên đỉnh thác Chân Núi)
func _prune_props() -> void:
	for grp_name in ["Buildings", "FreshWater", "LavaRivers", "Stairs", "Bridges"]:
		for n: Node3D in _root.get_node(grp_name).get_children():
			if n is FlowWater and not n.get("is_lake"):
				_trim_stream(n)
				continue
			var meshes := n.find_children("*", "MeshInstance3D", true, false)
			if n is MeshInstance3D:
				meshes.append(n)
			var box := AABB()
			for mi: MeshInstance3D in meshes:
				if mi.mesh == null:
					continue
				var xf := Transform3D.IDENTITY
				var p: Node = mi
				while p is Node3D and p != _root:
					xf = (p as Node3D).transform * xf
					p = p.get_parent()
				var part := xf * mi.mesh.get_aabb()
				box = part if not box.has_surface() else box.merge(part)
			if n is MeshInstance3D and grp_name == "LavaRivers" and _vis.sees(box.position, box.end):
				(n as MeshInstance3D).mesh = _trimmed_mesh(n as MeshInstance3D)
			# Hình dựng lúc chạy (FlowWater) thì không có khung bao – giữ
			if box.has_surface() and not _vis.sees(box.position, box.end):
				print("Bỏ %s/%s (không thấy được)" % [grp_name, n.name])
				n.free()


## Mesh thác dung nham chỉ còn các tam giác có thể lọt vào khung hình (đoạn giữa hai tầng chảy lơ lửng ngoài hình)
func _trimmed_mesh(mi: MeshInstance3D) -> Mesh:
	var src := mi.mesh as ArrayMesh
	if src == null or src.get_surface_count() != 1:
		return mi.mesh
	var arr := src.surface_get_arrays(0)
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var idx := PackedInt32Array()
	if arr[Mesh.ARRAY_INDEX] != null:
		idx = arr[Mesh.ARRAY_INDEX]
	else:
		idx = PackedInt32Array(range(verts.size()))
	var left := PackedInt32Array()
	for t in range(0, idx.size(), 3):
		var box := AABB(mi.transform * verts[idx[t]], Vector3.ZERO)
		box = box.expand(mi.transform * verts[idx[t + 1]]).expand(mi.transform * verts[idx[t + 2]])
		if _vis.sees(box.position, box.end):
			left.append_array([idx[t], idx[t + 1], idx[t + 2]])
	if left.size() == idx.size() or left.is_empty():
		return mi.mesh
	print("Cắt %s: %d / %d tam giác" % [mi.name, left.size() / 3, idx.size() / 3])
	arr[Mesh.ARRAY_INDEX] = left
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	out.surface_set_material(0, src.surface_get_material(0))
	return out


## Cắt hai đầu dòng chảy (FlowWater) nằm ngoài khung hình – đất quanh đó đã bỏ; cả dòng không thấy được thì bỏ luôn
func _trim_stream(n: Node3D) -> void:
	var pts: PackedVector3Array = n.get("points")
	var half := Vector3(1.0, 0.0, 1.0) * float(n.get("width")) * 0.5
	var first := -1
	var last := -1
	for i in pts.size():
		var p := n.position + pts[i]
		if _vis.sees(p - half, p + half):
			last = i
			if first < 0:
				first = i
	if first < 0:
		print("Bỏ %s (không thấy được)" % n.name)
		n.free()
		return
	if first > 0:
		n.set("start_width", 0.0)
		n.set("start_foam", 0.0)
	if last < pts.size() - 1:
		n.set("end_width", 0.0)
		n.set("end_foam", 0.0)
		n.set("end_fade", 0.0)
	if last - first + 1 < pts.size():
		print("Cắt %s: %d / %d điểm" % [n.name, last - first + 1, pts.size()])
		n.set("points", pts.slice(first, last + 1))
		var spans: PackedVector2Array = n.get("left_spans")
		if spans.size() == pts.size():
			n.set("left_spans", spans.slice(first, last + 1))


## Món cảnh quan có thể lọt vào khung hình không (`sizes`: khung bao từng loại, tính một lần)
func _decor_visible(it: Array, sizes: Dictionary) -> bool:
	const TREE_BOX := AABB(Vector3(-3.5, 0.0, -3.5), Vector3(7.0, 7.5, 7.0))   # ForestTree cỡ lớn nhất (hình dựng lúc chạy)
	var path := String(it[0])
	if not sizes.has(path):
		var box := AABB()
		for part: Array in _extract_decor_parts(path):
			box = box.merge((part[1] as Transform3D) * (part[0] as Mesh).get_aabb())
		sizes[path] = TREE_BOX if path.ends_with("forest_tree.tscn") else box
	var world: AABB = (it[1] as Transform3D) * (sizes[path] as AABB)
	if not _vis.sees(world.position, world.end):
		return false
	# Gốc nằm trên mép khung hình: đất dưới gốc đã bị hạ / bỏ, cây chỉ còn lơ lửng ngoài hình
	var at := (it[1] as Transform3D).origin
	return is_finite(_vis.span_around(at.x, at.z, at.y).y)


func _export_diagnostic_png() -> void:
	var img := Image.create(_fw, _fd, false, Image.FORMAT_RGBA8)
	for j in _fd:
		for i in _fw:
			var k := j * _fw + i
			var kind := _fk[k]
			var c: Color
			if kind == K_VOID:
				c = Color(0.08, 0.08, 0.10)
			elif kind == K_WATER:
				c = Color(0.16, 0.58, 0.96)
			elif kind == K_LAVA:
				c = Color(0.98, 0.42, 0.08)
			elif kind == K_STAIR:
				c = Color(0.95, 0.85, 0.25)
			else:
				var wy := _fy[k]
				if wy < 7.0:
					c = Color(0.32, 0.72, 0.30)
				elif wy < 27.0:
					c = Color(0.24, 0.56, 0.25)
				elif wy < 49.0:
					c = Color(0.42, 0.48, 0.44)
				else:
					c = Color(0.54, 0.56, 0.62)
				if _fdirt[k] > 0.50 and _fpaving[k] > 0.18 and _fpaving[k] < 0.65:
					c = c.lerp(Color(0.72, 0.55, 0.32), _fdirt[k])
				elif _fdirt[k] > 0.1:
					c = c.lerp(Color(0.58, 0.36, 0.22), _fdirt[k])
				if _fpaving[k] >= 0.65:
					c = c.lerp(Color(0.76, 0.78, 0.84), _fpaving[k])
				if _fbasalt[k] > 0.70:
					c = c.lerp(Color(0.56, 0.22, 0.12), clampf((_fbasalt[k] - 0.66) / 0.28, 0.0, 1.0))
				elif _fbasalt[k] > 0.1:
					c = c.lerp(Color(0.20, 0.22, 0.26), clampf(_fbasalt[k] / 0.58, 0.0, 1.0))
				var shade := 0.44 + 0.56 * clampf((wy - 3.0) / 98.0, 0.0, 1.0)
				c = Color(c.r * shade, c.g * shade, c.b * shade, 1.0)
				if i > 0 and j > 0 and kind == K_TREE:
					var b0 := floori(wy / 5.0)
					var bx := floori(_fy[k - 1] / 5.0)
					var bz := floori(_fy[k - _fw] / 5.0)
					if b0 != bx or b0 != bz:
						c = c.darkened(0.22)
			img.set_pixel(i, j, c)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DEBUG_PNG_PATH.get_base_dir()))
	img.save_png(DEBUG_PNG_PATH)
	print("✓ Đã lưu ảnh chẩn đoán: %s" % DEBUG_PNG_PATH)


func _smooth_v3(raw_arr: Array, step := 0.8) -> PackedVector3Array:
	var pts: Array[Vector3] = []
	for p in raw_arr:
		pts.append(Vector3(float(p[0]), float(p[2]), float(p[1])))
	var out := PackedVector3Array()
	var n := pts.size()
	if n == 0:
		return out
	if n == 1:
		out.append(pts[0])
		return out
	for i in n - 1:
		var p0 := pts[maxi(i - 1, 0)]
		var p1 := pts[i]
		var p2 := pts[i + 1]
		var p3 := pts[mini(i + 2, n - 1)]
		var seg_len := Vector2(p1.x, p1.z).distance_to(Vector2(p2.x, p2.z))
		var k := maxi(2, int(seg_len / step))
		for j in k:
			var t := float(j) / float(k)
			var t2 := t * t
			var t3 := t2 * t
			var vxz := 0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3)
			vxz.y = lerpf(p1.y, p2.y, smoothstep(0.0, 1.0, t))
			out.append(vxz)
	out.append(pts[n - 1])
	return out


func _group(parent: Node, group_name: String) -> Node3D:
	var g := Node3D.new()
	g.name = group_name
	_add(parent, g)
	return g


func _add(parent: Node, child: Node) -> void:
	parent.add_child(child)
	if _root != null:
		child.owner = _root


## Sông khai báo bằng các mặt cắt [x trái, z trái, x phải, z phải]: nối hai mép bằng Catmull-Rom → tim dòng + vectơ tới mép trái
func _parse_lava_sections(river: String, sections: Array) -> void:
	const STEP := 1.0
	var cut: Array[Vector4] = []
	for s: Array in sections:
		cut.append(Vector4(s[0], s[1], s[2], s[3]))
	var mid := PackedVector2Array()
	var span := PackedVector2Array()
	var n := cut.size()
	for i in n - 1:
		var p0 := cut[maxi(i - 1, 0)]
		var p1 := cut[i]
		var p2 := cut[i + 1]
		var p3 := cut[mini(i + 2, n - 1)]
		var steps := maxi(2, int((p2 - p1).length() / STEP))
		for j in steps + (1 if i == n - 2 else 0):
			var t := float(j) / steps
			var v := 0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t * t + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t * t * t)
			mid.append(Vector2(v.x + v.z, v.y + v.w) * 0.5)
			span.append(Vector2(v.x - v.z, v.y - v.w) * 0.5)
	lava_rivers[river] = mid
	lava_spans[river] = span


## Viền lòng sông khai báo bằng mặt cắt
func _lava_outline(river: String) -> PackedVector2Array:
	var mid: PackedVector2Array = lava_rivers[river]
	var span: PackedVector2Array = lava_spans[river]
	var out := PackedVector2Array()
	for i in mid.size():
		out.append(mid[i] + span[i])
	for i in range(mid.size() - 1, -1, -1):
		out.append(mid[i] - span[i])
	return out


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
			out.append(0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3))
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
