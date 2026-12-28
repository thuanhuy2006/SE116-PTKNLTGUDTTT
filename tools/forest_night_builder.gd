class_name ForestNightBuilder
extends ForestMainBuilder

## Dựng MAP RỪNG ĐÊM (bản làm lại 12/2026, blockout chơi được) ra levels/forest/forest_night.tscn.
## Sinh từ tools/forest_v2_builder.gd (cùng cách dựng địa hình / cây / nước / trang trí), khác:
##   - bố cục: tools/forest_night_layout.gd (11 khu, đường chữ S, một độ cao)
##   - chỉ ban đêm (NightLock khóa DayNight = đêm khi ở map, trả lại ngày khi rời map; không có phím đổi giờ)
##   - cơ chế chính: đàn đom đóm + sương + đèn lồng + tổ đom đóm (tools/forest_night_gameplay.gd, components/firefly/)
##   - cây thưa hơn (TREE_VIEW / TREE_KEEP), không tia nắng
## Chạy: tools/build_forest_night.gd (File → Run) hoặc dòng lệnh có driver đồ họa (xvfb). KHÔNG đụng forest.tscn.

## Bố cục đang dựng (tools/forest_night_layout.gd = nửa đầu, forest_night_2_layout.gd = nửa sau): đường ra, địa hình, trang trí đều lấy từ đây
const LAYOUTS := [preload("res://tools/forest_night_layout.gd"), preload("res://tools/forest_night_2_layout.gd")]
var L: GDScript

## Gốc lưới: ô (0, 0) bắt đầu ở mét (−V_OX, −V_OZ); lưới VW × VD ô
const V_OX := 12
const V_OZ := 10
const VW := 122
const VD := 94
const K_WATER := 4
## Cây: trồng tới TREE_VIEW_V2 ô quanh chỗ đi được; xác suất giữ cây theo khoảng cách (dày hơn map cũ)
const TREE_VIEW_V2 := 5
const TREE_KEEP_V2 := [1.0, 0.5, 0.28, 0.14, 0.08, 0.05]
## Hàng cây sát lối đi (cách 1 ô) chỉ giữ tỉ lệ này – ô bỏ trống được chặn bằng va chạm vô hình (ForestWall) để rừng
## thưa hơn, không chồng cây (giảm draw call) mà vẫn không đi xuyên vào rừng được
const EDGE_KEEP := 0.5
## Cây ngoài tầm chơi (xa lối đi hơn TREE_VIEW_V2) – 12/2026: bỏ hẳn (ngoài tầm camera, chỉ tốn máy)
const FAR_KEEP := 0.0
## Mặt nước thấp hơn mép bờ (m)
const WATER_DROP := 0.6

const VARIANT_DIR := "res://assets/models/jungle/tree_variants/"
## Ô có cây forest_tree đã trồng
var _tree_cells := {}
## Ô cây sát lối đi (hàng cây thưa còn 50%) – chặn liền bằng hộp va chạm
var _wall_cells: Array[Vector2i] = []
## Ô của các cụm cây giữa bãi (L.CLUMPS)
var _clump_cells := {}
var _landmarks: Array[Vector3] = []
var variant_count := {}
var decor_count := 0

## Ô nước → độ cao bờ (để loang nền cây và đặt mặt nước)
var _bank := {}
## Đường mòn đã làm mượt (tên → PackedVector2Array) – dùng cho đặt đồ / test
var paths := {}
## Đường nước đã làm mượt (tên → PackedVector2Array)
var waters := {}
var _land: PackedVector2Array


func _init(part := 1) -> void:
	L = LAYOUTS[part - 1]


func build(output := "") -> Error:
	if output == "":
		output = L.OUTPUT
	# Không dựng ở chế độ headless: RenderingServer giả không giữ dữ liệu MultiMesh → cỏ, hoa, dương xỉ, nấm… lưu
	# vào forest_night_decor.scn bị rỗng (mất hết decor). Chạy trong editor (File → Run) hoặc có driver đồ họa.
	if DisplayServer.get_name() == "headless":
		push_error("ForestNightBuilder: không chạy được ở chế độ headless (decor MultiMesh sẽ bị rỗng)")
		return ERR_UNAVAILABLE
	_rng.seed = 2611
	_parse_v2()
	# Tường cây mê cung Rừng trăng (đổi ô 2 m thành ô cây trước khi trồng cây)
	_build_fine()
	_root = Node3D.new()
	_root.name = L.ROOT_NAME
	_root.set_script(load(S_LEVEL))
	# đứng đầu cây scene: phải chạy trước mọi thứ đọc file lưu (khu bắt đầu để test – bảng khu nằm trong script)
	var dbg := Node.new()
	dbg.name = "DebugStart"
	dbg.set_script(load("res://components/firefly/night_debug_start.gd"))
	dbg.set("part", L.PART)
	_add(_root, dbg)
	var lock := Node.new()
	lock.name = "NightLock"
	lock.set_script(load("res://components/firefly/night_lock.gd"))
	lock.set("first_part", L.PART == 1)
	_add(_root, lock)
	_build_environment()
	_build_terrain()
	_build_trees()
	_build_water()
	_gp = _group(_root, "Gameplay")
	_notes = _group(_root, "EditorNotes")
	_build_checkpoints()
	_build_bridges()
	# Đom đóm / sương / đèn / tổ + quái + câu đố (khung chờ) – tools/forest_night_gameplay.gd
	ForestNightGameplay.new(self).build()
	_build_decor()
	_zone_notes()

	# HUD: GameHud (thụ động) + HudHost (phía game, ADR 0005) - HUD legacy đã xóa
	var hud := CanvasLayer.new()
	hud.name = "HUD"
	_add(_root, hud)
	var game_hud: Control = load(HUD_SCENE).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	game_hud.name = "GameHud"
	_add(hud, game_hud)
	var host := Node.new()
	host.name = "HudHost"
	host.set_script(load(S_HUD_HOST))
	host.set("hud", game_hud)
	_add(_root, host)

	var spawn := Marker3D.new()
	spawn.name = "SpawnPoint"
	spawn.position = _p(L.SPAWN[0], L.SPAWN[1], 0.3)
	if L.SPAWN.size() > 2:
		spawn.rotation.y = deg_to_rad(L.SPAWN[2])
	_add(_gp, spawn)
	var player: Node3D = load(PLAYER_SCENE).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	player.name = "Player"
	player.position = spawn.position
	player.set("max_health", 100)
	# Tắt HUD Nội Tại dựng sẵn của Foxy3D: gauge thứ hai của cluster đã hiển thị Nội Tại
	player.set("show_passive_hud", false)
	_add(_root, player)
	_root.set("player", player)
	_root.set("spawn_point", spawn)
	# hết máu → Menu; vào lại đứng ở checkpoint gần nhất, giữ tiến trình (xem Level)
	_root.set("restart_on_death", true)
	if L.PART == 2:
		_root.set("arrival_checkpoint", NodePath("Gameplay/Checkpoint05"))
	# HudHost.player gán SAU khi player được tạo - export kiểu Node sẽ pack thành NodePath.
	host.set("player", player)

	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output.get_base_dir()))
	var packed := PackedScene.new()
	_apply_hand_edits()
	var err := packed.pack(_root)
	if err == OK:
		err = ResourceSaver.save(packed, output)
	_root.free()
	if err != OK:
		push_error("Lưu %s thất bại: %s" % [output, error_string(err)])
		return err
	print("Đã dựng %s (%d cây forest_tree)" % [output, tree_count])
	return OK


# =====================================================================
# Lưới ô từ dữ liệu bố cục
# =====================================================================

func _cell(mx: float, mz: float) -> Vector2i:
	return Vector2i(floori((mx + V_OX) / CELL), floori((mz + V_OZ) / CELL))


## Tâm ô (m)
func _center(c: Vector2i) -> Vector2:
	return Vector2(c.x * CELL - V_OX + 1.0, c.y * CELL - V_OZ + 1.0)


func _parse_v2() -> void:
	_land = PackedVector2Array(_rough(_smooth(_v2(L.LAND), true), 1.6, 1))
	# 1) Đất liền = cây (mặc định)
	for z in VD:
		for x in VW:
			var c := Vector2i(x, z)
			if Geometry2D.is_point_in_polygon(_center(c), _land):
				_kind[c] = K_TREE
	# 2) Đường mòn
	for p in L.PATHS:
		var pts := PackedVector2Array(_smooth(_v2(p[3]), false))
		paths[p[0]] = pts
		_paint_line(pts, p[2], K_GROUND, p[1])
	# 3) Khu (bãi trống gồ ghề) + vùng chữ nhật
	for zn in L.ZONES:
		var poly := _blob(zn[2], zn[3], zn[4], zn[5], zn[6])
		_paint_poly(poly, K_GROUND, zn[1])
	for r in L.RECTS:
		for c in _rect_cells(r[2], r[3], r[4], r[5]):
			if _kind.has(c):
				_kind[c] = K_GROUND
				_h[c] = r[1]
	# 4) Cụm cây giữa bãi
	for t in L.CLUMPS:
		var cl := _blob(t[0], t[1], t[2], t[2], int(t[0] * 7 + t[1]))
		_paint_poly(cl, K_TREE, -99)
		for c in _poly_cells(cl):
			_clump_cells[c] = true
	# 5) Nước (suối, sông, hồ)
	for w in L.WATERS:
		var pts := PackedVector2Array(_smooth(_v2(w[4]), false))
		waters[w[0]] = pts
		for c in _line_cells(pts, w[3], true):
			_set_water(c, w[1], w[2])
	for lk in L.LAKES:
		var poly := PackedVector2Array(_rough(_smooth(_v2(lk[3]), true), 0.8, 14))
		waters[lk[0]] = poly
		for c in _poly_cells(poly):
			_set_water(c, lk[1], lk[2])
	# Đảo giữa hồ (đất, tô sau nước)
	for il in L.ISLANDS:
		for c in _poly_cells(_blob(il[2], il[3], il[4], il[5], il[6])):
			if _kind.has(c):
				_kind[c] = K_GROUND
				_h[c] = il[1]
				_bank.erase(c)
	# 6) Vực
	for rv in L.RAVINES:
		for c in _poly_cells(PackedVector2Array(_rough(_smooth(_v2(rv), true), 1.0, 2))):
			_kind[c] = K_RAVINE
			_h[c] = RAVINE_H
			_bank.erase(c)
	# 7) Bậc thang (ghi đè) + dọn ô đi được hai bên hàng bậc (để bậc không có gờ lởm chởm)
	for s in L.STAIRS:
		var a := _cell(s[0], s[1])
		var b := _cell(s[2] - 0.01, s[3] - 0.01)
		for c in _rect_cells(s[0], s[1], s[2], s[3]):
			var i := 0
			match s[4]:
				"N": i = b.y - c.y
				"S": i = c.y - a.y
				"E": i = c.x - a.x
				"W": i = b.x - c.x
			_kind[c] = K_STAIR
			_h[c] = s[5] + i
			_stair_dir[c] = s[4]
		var vertical: bool = s[4] in ["N", "S"]
		for k in [1, 2]:
			if vertical:
				for z in range(a.y, b.y + 1):
					_flank(Vector2i(a.x - k, z))
					_flank(Vector2i(b.x + k, z))
			else:
				for x in range(a.x, b.x + 1):
					_flank(Vector2i(x, a.y - k))
					_flank(Vector2i(x, b.y + k))
	for s in L.STAIRS:
		var rows: int = int((s[3] - s[1]) / CELL) if s[4] in ["N", "S"] else int((s[2] - s[0]) / CELL)
		for c: Vector2i in _kind:
			if _kind[c] != K_GROUND:
				continue
			var m := _center(c)
			var side := _stair_side(s, m.x, m.y, 4.0)
			if side < 0:
				_h[c] = mini(_h[c], s[5])
			elif side > 0:
				_h[c] = maxi(_h[c], s[5] + rows)
	# 8) Nền dưới cây: loang từ ô đi được (độ cao ô) và ô nước (độ cao bờ) – nguồn gần nhất thắng
	var q: Array[Vector2i] = []
	for c: Vector2i in _kind:
		if _kind[c] == K_GROUND or _kind[c] == K_STAIR:
			q.append(c)
	var src := {}
	for c: Vector2i in _bank:
		src[c] = _bank[c]
		q.append(c)
	var i := 0
	while i < q.size():
		var c: Vector2i = q[i]
		i += 1
		var v: int = src[c] if src.has(c) else _h[c] + (1 if _kind[c] == K_STAIR else 0)
		for dd: Vector2i in DIRS.values():
			var n := c + dd
			if _kind.get(n, -1) == K_TREE and not _h.has(n):
				_h[n] = v
				q.append(n)
	for c: Vector2i in _kind:
		if not _h.has(c):
			_h[c] = 0
	for tg in L.TREE_GROUND:
		for c in _poly_cells(PackedVector2Array(_v2(tg[1]))):
			if _kind[c] == K_TREE:
				_h[c] = tg[0]


func _set_water(c: Vector2i, bed: int, bank: int) -> void:
	if not _kind.has(c):
		return
	_kind[c] = K_WATER
	_h[c] = bed
	_bank[c] = bank


## Ô đi được ngay cạnh hàng bậc → cây (bậc chỉ rộng đúng hình chữ nhật đã khai báo)
func _flank(c: Vector2i) -> void:
	if _kind.get(c, -1) == K_GROUND:
		_kind[c] = K_TREE
		_h.erase(c)


func _paint_poly(poly: PackedVector2Array, kind: int, h: int) -> void:
	for c in _poly_cells(poly):
		_kind[c] = kind
		if h == -99:
			_h.erase(c)
		else:
			_h[c] = h


func _paint_line(pts: PackedVector2Array, width: float, kind: int, h: int) -> void:
	for c in _line_cells(pts, width):
		_kind[c] = kind
		_h[c] = h


## Ô (đã có trong đất liền) có tâm nằm trong đa giác
func _poly_cells(poly: PackedVector2Array) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for v in poly:
		lo = lo.min(v)
		hi = hi.max(v)
	var a := _cell(lo.x, lo.y)
	var b := _cell(hi.x, hi.y)
	for z in range(a.y, b.y + 1):
		for x in range(a.x, b.x + 1):
			var c := Vector2i(x, z)
			if _kind.has(c) and Geometry2D.is_point_in_polygon(_center(c), poly):
				out.append(c)
	return out


## Ô có tâm cách đường gấp khúc ≤ width / 2
## Nước dùng đầu dòng / cuối dòng phẳng (vuông góc dòng chảy) thay cho đầu tròn: chỗ hai đoạn sông khác độ cao
## gặp nhau (thác) thành một mép vách thẳng ngang dòng, đúng chỗ đặt thác.
func _beyond_cap(m: Vector2, pts: PackedVector2Array, s: int) -> bool:
	var last := pts.size() - 2
	if s == 0:
		var d0 := pts[1] - pts[0]
		if (m - pts[0]).dot(d0) < 0.0:
			return true
	if s == last:
		var d1 := pts[last + 1] - pts[last]
		if (m - pts[last + 1]).dot(d1) > 0.0:
			return true
	return false


func _line_cells(pts: PackedVector2Array, width: float, flat_caps := false) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var r := width / 2.0
	var seen := {}
	for i in pts.size() - 1:
		var p0 := pts[i]
		var p1 := pts[i + 1]
		var a := _cell(minf(p0.x, p1.x) - r, minf(p0.y, p1.y) - r)
		var b := _cell(maxf(p0.x, p1.x) + r, maxf(p0.y, p1.y) + r)
		for z in range(a.y, b.y + 1):
			for x in range(a.x, b.x + 1):
				var c := Vector2i(x, z)
				if seen.has(c) or not _kind.has(c):
					continue
				var m := _center(c)
				if flat_caps and _beyond_cap(m, pts, i):
					continue
				if m.distance_to(Geometry2D.get_closest_point_to_segment(m, p0, p1)) <= r:
					seen[c] = true
					out.append(c)
	return out


func _v2(arr: Array) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for p in arr:
		out.append(Vector2(p[0], p[1]))
	return out


## Catmull-Rom qua các điểm (bước ~1,5 m)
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


## Làm gồ ghề mép đa giác khép kín (nhiễu sin dọc mép, theo pháp tuyến)
func _rough(poly: Array[Vector2], amp: float, seed: int) -> Array[Vector2]:
	var r := RandomNumberGenerator.new()
	r.seed = seed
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


## Bãi trống hình bầu dục gồ ghề
func _blob(cx: float, cz: float, rx: float, rz: float, seed: int) -> PackedVector2Array:
	var r := RandomNumberGenerator.new()
	r.seed = seed * 7919 + 3
	var ph := [r.randf() * TAU, r.randf() * TAU, r.randf() * TAU]
	var out := PackedVector2Array()
	var n := 48
	for i in n:
		var a := TAU * i / n
		var k := 1.0 + 0.11 * (sin(3.0 * a + ph[0]) * 0.6 + sin(5.0 * a + ph[1]) * 0.35 + sin(9.0 * a + ph[2]) * 0.2)
		out.append(Vector2(cx + cos(a) * rx * k, cz + sin(a) * rz * k))
	return out


# =====================================================================
# Lưới mịn 0,5 m – địa hình liền khối (ForestTerrain), mép khu / vách / bờ nước cong theo bố cục
# =====================================================================

## Khoảng cách đỉnh lưới mịn (m) và số đỉnh mỗi cạnh ô 2 m
const FS := 0.5
const FINE := 4
const TERRAIN_MAT := "res://assets/materials/forest_terrain_mesh_material.tres"
const K_VOID := 255

var _fw := 0
var _fd := 0
## Loại / độ cao (tầng h) / độ cao bờ (nước) / độ đậm đất lộ của từng đỉnh
var _fk := PackedByteArray()
var _fl := PackedInt32Array()
var _fb := PackedInt32Array()
var _fdirt := PackedFloat32Array()
## Độ cao cuối cùng (m) của từng đỉnh
var _fy := PackedFloat32Array()
var _tdata: ForestTerrainData
var _mood: Node


func _build_fine() -> void:
	_fw = VW * FINE + 1
	_fd = VD * FINE + 1
	var n := _fw * _fd
	_fk.resize(n)
	_fl.resize(n)
	_fb.resize(n)
	_fdirt.resize(n)
	_fy.resize(n)
	_fk.fill(K_VOID)
	_fl.fill(0)
	_fb.fill(0)
	_fdirt.fill(0.0)
	# Đất liền
	for j in _fd:
		for i in _fw:
			if Geometry2D.is_point_in_polygon(Vector2(_fx(i), _fz(j)), _land):
				_fk[j * _fw + i] = K_TREE
	for p in L.PATHS:
		_fline(paths[p[0]], p[2], K_GROUND, p[1], 0, true)
	for zn in L.ZONES:
		_fpoly(_blob(zn[2], zn[3], zn[4], zn[5], zn[6]), K_GROUND, zn[1], 0)
	for r in L.RECTS:
		_fpoly(PackedVector2Array([Vector2(r[2], r[3]), Vector2(r[4], r[3]), Vector2(r[4], r[5]), Vector2(r[2], r[5])]), K_GROUND, r[1], 0)
	for t in L.CLUMPS:
		_fpoly(_blob(t[0], t[1], t[2], t[2], int(t[0] * 7 + t[1])), K_TREE, 0, 0)
	for w in L.WATERS:
		_fline(waters[w[0]], w[3], K_WATER, w[1], w[2], false)
	for lk in L.LAKES:
		_fpoly(waters[lk[0]], K_WATER, lk[1], lk[2])
	for il in L.ISLANDS:
		_fpoly(_blob(il[2], il[3], il[4], il[5], il[6]), K_GROUND, il[1], 0)
	for rv in L.RAVINES:
		_fpoly(PackedVector2Array(_rough(_smooth(_v2(rv), true), 1.0, 2)), K_RAVINE, RAVINE_H, 0)
	# Bậc thang: dốc thẳng trong hình chữ nhật (va chạm), bậc đá chỉ để nhìn (_build_stairs). Loang cây hai bên lấy tầng trên.
	var ramp := {}
	for s in L.STAIRS:
		var rows: int = int((s[3] - s[1]) / CELL) if s[4] in ["N", "S"] else int((s[2] - s[0]) / CELL)
		var y0 := _y(s[5])
		var rise := rows * CELL
		for j in range(ceili((s[1] + V_OZ) / FS - 0.01), floori((s[3] + V_OZ) / FS + 0.01) + 1):
			for i in range(ceili((s[0] + V_OX) / FS - 0.01), floori((s[2] + V_OX) / FS + 0.01) + 1):
				var k := j * _fw + i
				if _fk[k] == K_VOID:
					continue
				var t := 0.0
				match s[4]:
					"N": t = (s[3] - _fz(j)) / (s[3] - s[1])
					"S": t = (_fz(j) - s[1]) / (s[3] - s[1])
					"E": t = (_fx(i) - s[0]) / (s[2] - s[0])
					"W": t = (s[2] - _fx(i)) / (s[2] - s[0])
				_fk[k] = K_STAIR
				ramp[k] = y0 + clampf(t, 0.0, 1.0) * rise
				# Tầng (để loang nền cây hai bên): làm tròn lên theo độ cao dốc tại đó
				_fl[k] = ceili((ramp[k] - 1.0) / CELL - 0.01)
		_stair_band(s, rows)
	# Nền dưới cây: loang 8 hướng từ đỉnh đi được / nước (nguồn gần nhất thắng)
	var q := PackedInt32Array()
	var done := PackedByteArray()
	done.resize(n)
	for k in n:
		var kk := _fk[k]
		if kk == K_GROUND or kk == K_STAIR or kk == K_WATER:
			q.append(k)
			done[k] = 1
	var head := 0
	while head < q.size():
		var k := q[head]
		head += 1
		var v: int = _fb[k] if _fk[k] == K_WATER else _fl[k]
		var i := k % _fw
		var j := k / _fw
		for dj in [-1, 0, 1]:
			for di in [-1, 0, 1]:
				var ni: int = i + di
				var nj: int = j + dj
				if ni < 0 or nj < 0 or ni >= _fw or nj >= _fd:
					continue
				var nk := nj * _fw + ni
				if done[nk] == 0 and _fk[nk] == K_TREE:
					done[nk] = 1
					_fl[nk] = v
					q.append(nk)
	for tg in L.TREE_GROUND:
		_fpoly(PackedVector2Array(_v2(tg[1])), -1, tg[0], 0)
	# Độ cao (m)
	for k in n:
		match _fk[k]:
			K_VOID, K_RAVINE:
				_fy[k] = _y(BASE_LEVEL)
			K_STAIR:
				_fy[k] = ramp[k]
			_:
				_fy[k] = _y(_fl[k])
	# Ô cây giữ độ cao cũ theo đỉnh mịn ở tâm ô (cây / vật đặt trên ô dùng đúng mặt đất)
	# 12/2026: địa hình ngoài tầm camera (ô 2 m không thuộc vùng nhìn thấy, kể cả 1 ô lề) → hạ xuống dưới void_y để
	# ForestTerrain không dựng tam giác (bỏ hẳn phần đất không ai nhìn thấy – nhẹ cho Web / Mobile)
	var seen := _visible_cells()
	var culled := 0
	for j in _fd:
		for i in _fw:
			var c := _cell(_fx(i), _fz(j))
			var vis := false
			for dz in [-1, 0, 1]:
				for dx in [-1, 0, 1]:
					if seen.has(c + Vector2i(dx, dz)):
						vis = true
						break
				if vis:
					break
			if not vis:
				_fy[j * _fw + i] = ForestTerrain.VOID_Y - 4.0
				culled += 1
	print("Địa hình: bỏ %d / %d đỉnh ngoài tầm nhìn" % [culled, n])
	_tdata = ForestTerrainData.new()
	_tdata.origin = Vector2(-V_OX, -V_OZ)
	_tdata.spacing = FS
	_tdata.width = _fw
	_tdata.depth = _fd
	_tdata.heights = _fy
	for dc: Array in L.DIRT_CLEAR:
		for j in _fd:
			for i in _fw:
				var dst := Vector2(_fx(i), _fz(j)).distance_to(Vector2(dc[0], dc[1]))
				if dst < dc[3]:
					_fdirt[j * _fw + i] *= smoothstep(float(dc[2]), float(dc[3]), dst)
	_tdata.splat = _splat()


func _fx(i: int) -> float:
	return -V_OX + i * FS


func _fz(j: int) -> float:
	return -V_OZ + j * FS


## Tô đỉnh trong đa giác. kind = −1: chỉ đổi độ cao của đỉnh cây (nền dưới cây đặt tay)
func _fpoly(poly: PackedVector2Array, kind: int, h: int, bank: int) -> void:
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for v in poly:
		lo = lo.min(v)
		hi = hi.max(v)
	for j in range(maxi(0, floori((lo.y + V_OZ) / FS)), mini(_fd, ceili((hi.y + V_OZ) / FS) + 1)):
		for i in range(maxi(0, floori((lo.x + V_OX) / FS)), mini(_fw, ceili((hi.x + V_OX) / FS) + 1)):
			var k := j * _fw + i
			if _fk[k] == K_VOID:
				continue
			if not Geometry2D.is_point_in_polygon(Vector2(_fx(i), _fz(j)), poly):
				continue
			if kind == -1:
				if _fk[k] == K_TREE:
					_fl[k] = h
				continue
			_fk[k] = kind
			_fl[k] = h
			_fb[k] = bank
			if kind != K_GROUND:
				_fdirt[k] = 0.0


## Tô đỉnh cách đường gấp khúc ≤ width / 2 (đường mòn: ghi độ đậm đất lộ theo khoảng cách tới tim đường)
func _fline(pts: PackedVector2Array, width: float, kind: int, h: int, bank: int, dirt: bool) -> void:
	var r := width / 2.0
	for s in pts.size() - 1:
		var p0 := pts[s]
		var p1 := pts[s + 1]
		var lo := p0.min(p1) - Vector2(r, r)
		var hi := p0.max(p1) + Vector2(r, r)
		for j in range(maxi(0, floori((lo.y + V_OZ) / FS)), mini(_fd, ceili((hi.y + V_OZ) / FS) + 1)):
			for i in range(maxi(0, floori((lo.x + V_OX) / FS)), mini(_fw, ceili((hi.x + V_OX) / FS) + 1)):
				var k := j * _fw + i
				if _fk[k] == K_VOID:
					continue
				var m := Vector2(_fx(i), _fz(j))
				if not dirt and _beyond_cap(m, pts, s):
					continue
				var d := m.distance_to(Geometry2D.get_closest_point_to_segment(m, p0, p1))
				if d > r:
					continue
				_fk[k] = kind
				_fl[k] = h
				_fb[k] = bank
				if dirt:
					_fdirt[k] = maxf(_fdirt[k], clampf(1.15 - d / r * 1.1, 0.0, 1.0))


## Bản đồ trộn lớp nền (3 byte / đỉnh): R đất lộ (tim đường mòn, bậc), G lá khô (dưới cây), B rêu (chân / mép vách, bờ nước)
func _splat() -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(_fw * _fd * 3)
	for j in _fd:
		for i in _fw:
			var k := j * _fw + i
			var kind := _fk[k]
			var dirt := _fdirt[k]
			if kind == K_STAIR:
				dirt = 0.7
			var leaves := 1.0 if kind == K_TREE else 0.0
			var moss := 0.0
			# Gần vách (chênh ≥ 1 tầng trong 2 đỉnh) hoặc gần nước → rêu
			for o in [Vector2i(2, 0), Vector2i(-2, 0), Vector2i(0, 2), Vector2i(0, -2), Vector2i(1, 1), Vector2i(-1, -1)]:
				var ni: int = i + o.x
				var nj: int = j + o.y
				if ni < 0 or nj < 0 or ni >= _fw or nj >= _fd:
					continue
				var nk := nj * _fw + ni
				if absf(_fy[nk] - _fy[k]) > 1.0:
					moss = 0.9
				elif _fk[nk] == K_WATER and kind != K_WATER:
					moss = maxf(moss, 0.7)
			out[k * 3] = int(clampf(dirt, 0.0, 1.0) * 255.0)
			out[k * 3 + 1] = int(leaves * 255.0)
			out[k * 3 + 2] = int(moss * 255.0)
	return out


## Độ cao lưới mịn tại đỉnh gần nhất (m)
func _fine_y(mx: float, mz: float) -> float:
	var i := clampi(roundi((mx + V_OX) / FS), 0, _fw - 1)
	var j := clampi(roundi((mz + V_OZ) / FS), 0, _fd - 1)
	return _fy[j * _fw + i]


func _p(mx: float, mz: float, dy := 0.0) -> Vector3:
	return Vector3(mx, _fine_y(mx, mz) + dy, mz)


func _new_gridmap(n: String) -> GridMap:
	var g := GridMap.new()
	g.name = n
	g.mesh_library = _lib
	g.cell_size = Vector3(CELL, CELL, CELL)
	g.cell_center_y = false
	g.position = Vector3(-V_OX, 0, -V_OZ)
	_add(_root, g)
	return g


## Địa hình liền khối (ForestTerrain + dữ liệu .res nhị phân) + bậc thang GridMap đặt lên trên
func _build_terrain() -> void:
	ResourceSaver.save(_tdata, L.TERRAIN, ResourceSaver.FLAG_CHANGE_PATH | ResourceSaver.FLAG_COMPRESS)
	_tdata.take_over_path(L.TERRAIN)
	var t := ForestTerrain.new()
	t.name = "Terrain"
	t.collision = true
	t.data = _tdata
	t.material = load(TERRAIN_MAT)
	_add(_root, t)
	if _mood:
		_mood.set("terrain", t)
	_build_stairs()
	var under := MeshInstance3D.new()
	under.name = "Underground"
	under.mesh = _box(Vector3(VW * CELL + 80, 1, VD * CELL + 80))
	under.material_override = _mat("underground", Color(0.12, 0.2, 0.16))
	under.position = Vector3(VW - V_OX, BASE_LEVEL * CELL - 1.0, VD - V_OZ)
	_add(_root, under)


## Đầu đường mòn tròn có thể lấn qua hàng bậc sang phía bên kia (đường tầng trên thò xuống dưới chân bậc…):
## đỉnh / ô đi được trong dải 4 m ngay trước mép thấp phải ở tầng thấp, sau mép cao phải ở tầng cao.
func _stair_band(s: Array, rows: int) -> void:
	var lo_h: int = s[5]
	var hi_h: int = s[5] + rows
	var x0: float = s[0] - 1.0
	var x1: float = s[2] + 1.0
	var z0: float = s[1] - 1.0
	var z1: float = s[3] + 1.0
	var band := 4.0
	for j in range(maxi(0, floori((z0 - band + V_OZ) / FS)), mini(_fd, ceili((z1 + band + V_OZ) / FS) + 1)):
		for i in range(maxi(0, floori((x0 - band + V_OX) / FS)), mini(_fw, ceili((x1 + band + V_OX) / FS) + 1)):
			var k := j * _fw + i
			if _fk[k] != K_GROUND:
				continue
			var side := _stair_side(s, _fx(i), _fz(j), band)
			if side < 0:
				_fl[k] = mini(_fl[k], lo_h)
			elif side > 0:
				_fl[k] = maxi(_fl[k], hi_h)


## −1: điểm nằm trong dải trước mép thấp của hàng bậc, +1: sau mép cao, 0: ngoài
func _stair_side(s: Array, x: float, z: float, band: float) -> int:
	match s[4]:
		"N", "S":
			if x < s[0] - 1.0 or x > s[2] + 1.0:
				return 0
			var low_z: float = s[3] if s[4] == "N" else s[1]
			var high_z: float = s[1] if s[4] == "N" else s[3]
			var dir := -1.0 if s[4] == "N" else 1.0   # hướng đi lên theo z
			if (z - low_z) * dir < 0.0 and absf(z - low_z) <= band + 0.01 and absf(z - low_z) > 0.01:
				return -1
			if (z - high_z) * dir > 0.0 and absf(z - high_z) <= band + 0.01 and absf(z - high_z) > 0.01:
				return 1
		_:
			if z < s[1] - 1.0 or z > s[3] + 1.0:
				return 0
			var low_x: float = s[0] if s[4] == "E" else s[2]
			var high_x: float = s[2] if s[4] == "E" else s[0]
			var dir := 1.0 if s[4] == "E" else -1.0
			if (x - low_x) * dir < 0.0 and absf(x - low_x) <= band + 0.01 and absf(x - low_x) > 0.01:
				return -1
			if (x - high_x) * dir > 0.0 and absf(x - high_x) <= band + 0.01 and absf(x - high_x) > 0.01:
				return 1
	return 0


## Bậc đá trên dốc bậc thang (chỉ để nhìn – va chạm là dốc của địa hình): mỗi bậc cao 0,4 m, sâu 0,4 m
func _build_stairs() -> void:
	var g := _group(_root, "Stairs")
	var rock := StandardMaterial3D.new()
	rock.albedo_texture = load("res://assets/textures/cliff_rock.png")
	rock.uv1_triplanar = true
	rock.uv1_world_triplanar = true
	rock.uv1_scale = Vector3(0.3, 0.3, 0.3)
	rock.albedo_color = Color(0.95, 0.92, 0.85)
	rock.roughness = 0.9
	var top := StandardMaterial3D.new()
	top.albedo_color = Color(0.62, 0.58, 0.5)
	top.albedo_texture = rock.albedo_texture
	top.uv1_triplanar = true
	top.uv1_world_triplanar = true
	top.uv1_scale = Vector3(0.45, 0.45, 0.45)
	top.roughness = 0.95
	var n_st := 0
	for s in L.STAIRS:
		var vertical: bool = s[4] in ["N", "S"]
		var length: float = (s[3] - s[1]) if vertical else (s[2] - s[0])
		var width: float = (s[2] - s[0]) if vertical else (s[3] - s[1])
		var rise := length   # dốc 45°
		var steps := int(round(rise / 0.4))
		var step := length / steps
		var y0 := _y(s[5])
		var root := Node3D.new()
		root.name = "Stair%d" % n_st
		n_st += 1
		root.position = Vector3((s[0] + s[2]) / 2.0, 0, (s[1] + s[3]) / 2.0)
		root.rotation.y = {"N": 0.0, "S": PI, "E": -PI / 2, "W": PI / 2}[s[4]]
		_add(g, root)
		var rng := RandomNumberGenerator.new()
		rng.seed = n_st * 31 + 7
		# Cục bộ: đi lên theo −Z, bậc 0 ở mép thấp (z = +length/2)
		for k in steps:
			var ty := y0 + (k + 1) * rise / steps - 0.2
			var z := length / 2.0 - (k + 0.5) * step
			var h := ty - (y0 - 0.5)
			var w := width + rng.randf_range(-0.3, 0.1)
			var b := _mesh("Step%d" % k, _box(Vector3(w, h, step + 0.06)), rock, Vector3(rng.randf_range(-0.12, 0.12), ty - h / 2.0, z))
			b.rotation.y = rng.randf_range(-0.03, 0.03)
			_add(root, b)
			var cap := _mesh("Cap%d" % k, _box(Vector3(w - 0.1, 0.06, step - 0.04)), top, Vector3(b.position.x, ty + 0.01, z))
			cap.rotation.y = b.rotation.y
			_add(root, cap)


## Vực không có ô → coi như thấp hẳn (vách đổ xuống tận đáy)
func _height(c: Vector2i) -> int:
	if _kind.get(c, -1) == K_RAVINE:
		return BASE_LEVEL - 1
	return _h[c] if _h.has(c) else BASE_LEVEL - 1


func _build_trees() -> void:
	var forest := _group(_root, "Forest")
	var scene: PackedScene = load(TREE_SCENE)
	var cells: Array[Vector2i] = []
	var seen := _visible_cells()
	var dropped := 0
	var bushes: Array[Vector2i] = []
	for c: Vector2i in _kind:
		if _kind[c] != K_TREE:
			continue
		if not seen.has(c):
			dropped += 1
			continue
		var d := _walk_dist(c, TREE_VIEW_V2)
		# Xa lối đi (ngoài tầm chơi nhưng vẫn lọt camera ở mép map): cây to, thưa
		var keep: float = TREE_KEEP_V2[mini(d, TREE_KEEP_V2.size() - 1)] if d <= TREE_VIEW_V2 else FAR_KEEP
		if d <= 1:
			var planted := d == 0 or _cell_rand(c) < EDGE_KEEP
			if planted:
				cells.append(c)
			elif _clump_cells.has(c):
				continue   # giữa bãi trống: không có cây thì không chặn (hộp vô hình giữa bãi – người chơi đi vào là đứng khựng)
			elif _in_fill(c):
				bushes.append(c)
			_wall_cells.append(c)
		elif _cell_rand(c) < keep:
			cells.append(c)
	cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or (a.y == b.y and a.x < b.x))
	for c in cells:
		var m := _center(c)
		var y := _fine_y(m.x, m.y)
		if y <= _y(BASE_LEVEL) + 0.1:
			continue
		var t: Node3D = scene.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
		t.name = "Tree_%d_%d" % [c.x, c.y]
		t.position = Vector3(m.x, y, m.y)
		var sz: int = _tree_size(c)
		if _walk_dist(c, 2) > 2 and sz >= 3:
			sz = 4
		t.set("size", sz)
		if sz != 0:
			var v := _tree_variant(c)
			if v != "":
				# cây cách lối đi > 2 ô dùng bản tán nhẹ (_lite: ít lá hơn, lá to hơn)
				var lite := "_lite" if _walk_dist(c, 2) > 2 else ""
				t.set("variant", load(VARIANT_DIR + v + lite + ".tscn"))
				variant_count[v] = variant_count.get(v, 0) + 1
		if _walk_dist(c, 1) > 1:
			t.process_mode = Node.PROCESS_MODE_DISABLED
		# Cây từ hàng thứ 3 trở ra không đổ bóng (tán lá đổ bóng rất nặng; hàng gần vẫn đổ bóng nên nhìn gần như không đổi)
		if _walk_dist(c, 3) >= 3:
			t.set("cast_shadows", false)
		_add(forest, t)
		_tree_cells[c] = true
		tree_count += 1
	_fill_edges(forest, scene, bushes)
	print("Cây: bỏ %d ô cây ngoài tầm nhìn, kiểu mới %s, %d ô chắn vô hình" % [dropped, variant_count, _wall_cells.size()])
	_build_forest_wall()
	_build_landmarks(forest)


## Mép rừng trong L.FILL_EDGES: ô chặn nào không có cây thì trồng một bụi thấp – chỗ nào bị chặn cũng phải THẤY vật chắn (27/12/2026, góp ý P3: "va
## chạm vô hình"). Bụi 250 tam giác, điện thoại gộp chung MultiMesh. Không ghi vào `_tree_cells` để đồ trang trí rải y như cũ.
func _in_fill(c: Vector2i) -> bool:
	var m := _center(c)
	if not L.FILL_EDGES.any(func(r: Array) -> bool: return m.x >= r[0] and m.y >= r[1] and m.x <= r[2] and m.y <= r[3]):
		return false
	for path: String in L.HAND_EDITS:      # người dùng đã dời cây tới ô này, hoặc đã tự bỏ hộp chặn ở đây
		var v: Variant = L.HAND_EDITS[path]
		if path == "ForestWall@%d,%d" % [m.x, m.y] or (v is Vector3 and path.begins_with("Forest/") and _cell(v.x, v.z) == c):
			return false
	return true


func _fill_edges(forest: Node3D, scene: PackedScene, bushes: Array[Vector2i]) -> void:
	bushes.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or (a.y == b.y and a.x < b.x))
	var list: Array = []
	for c in bushes:      # xê dịch nhẹ cho khỏi thẳng hàng (hộp ForestWall của ô vẫn kín)
		var m := _center(c)
		var r := _cell_rand(Vector2i(c.y, c.x))
		list.append([m.x + (r - 0.5) * 0.6, m.y + (fposmod(r * 7.0, 1.0) - 0.5) * 0.6, 0, "Tree_%d_%d" % [c.x, c.y]])
	for e: Array in L.EXTRA_TREES:
		var c := _cell(e[0], e[1])
		list.append([e[0], e[1], e[2], "Tree_%d_%d" % [c.x, c.y]])
	for e: Array in list:
		var t: Node3D = scene.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
		t.name = e[3]
		t.position = Vector3(e[0], _fine_y(e[0], e[1]), e[1])
		t.set("size", e[2])
		_add(forest, t)
		tree_count += 1


## Hộp va chạm vô hình (1,8 × 6 × 1,8 m) trên mọi ô cây sát lối đi (cả ô có cây lẫn ô bỏ trống) – không đi xuyên vào rừng được
func _build_forest_wall() -> void:
	var body := StaticBody3D.new()
	body.name = "ForestWall"
	body.collision_layer = 1
	body.collision_mask = 0
	_add(_root, body)
	var bs := BoxShape3D.new()
	bs.size = Vector3(CELL * 0.9, 6.0, CELL * 0.9)
	for c in _wall_cells:
		var m := _center(c)
		var cs := CollisionShape3D.new()
		cs.shape = bs
		cs.position = Vector3(m.x, _fine_y(m.x, m.y) + 3.0, m.y)
		body.add_child(cs)
		cs.owner = _root


## Kiểu cây theo vùng TREE_MIX (cố định theo ô – dựng lại vẫn ra như cũ). "" = cây gốc
func _tree_variant(c: Vector2i) -> String:
	var m := _center(c)
	var mix: Dictionary = L.TREE_MIX_DEFAULT
	for r in L.TREE_MIX:
		if m.x >= r[0] and m.y >= r[1] and m.x < r[2] and m.y < r[3]:
			mix = r[4]
			break
	var h := hash(Vector2i(c.x * 31 + 7, c.y * 57 + 3))
	var roll := float(posmod(h, 10007)) / 10007.0
	var acc := 0.0
	for k: String in mix:
		acc += mix[k]
		if roll < acc:
			return k
	return ""


## Cổ thụ mốc: bỏ cây thường quanh gốc, đặt entities/objects/trees/ancient_tree.tscn (hình + va chạm thân / hốc / rễ)
func _build_landmarks(forest: Node3D) -> void:
	var g := _group(_root, "Landmarks")
	var scene: PackedScene = load(GnarledTreeBuilder.ANCIENT_SCENE)
	for lm in L.LANDMARKS:
		var pos := Vector3(lm[0], 0, lm[1])
		var k: float = lm[3]
		for t in forest.get_children():
			if Vector2(t.position.x - pos.x, t.position.z - pos.z).length() < 3.6 * k:
				_tree_cells.erase(_cell(t.position.x, t.position.z))
				t.free()
				tree_count -= 1
		pos.y = _fine_y(pos.x, pos.z)
		var tree: Node3D = scene.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
		tree.name = "Ancient_%d_%d" % [int(pos.x), int(pos.z)]
		tree.position = pos
		tree.rotation.y = lm[2]
		tree.scale = Vector3.ONE * k
		_add(g, tree)
		_landmarks.append(pos)


## Khung nhìn của camera Foxy3D trên mặt đất (m, so với Foxy; camera nhìn từ phía nam, chúc 50°, FOV dọc 40°,
## màn 16:9) + lề: từ VIEW_NORTH phía bắc tới VIEW_SOUTH phía nam; nửa bề ngang nội suy VIEW_HALF_NEAR → VIEW_HALF_FAR.
const VIEW_NORTH := 17.0
const VIEW_SOUTH := 10.0
const VIEW_HALF_NEAR := 14.0
const VIEW_HALF_FAR := 24.0


## Ô cây có thể lọt khung hình khi Foxy đứng ở bất kỳ chỗ nào đi được (ô đất, bậc, nước, cầu)
func _visible_cells() -> Dictionary:
	var spots := {}
	for c: Vector2i in _kind:
		var k: int = _kind[c]
		if k == K_GROUND or k == K_STAIR or k == K_WATER:
			spots[c] = true
	var lines: Array = []
	for b in L.BRIDGES:
		lines.append([Vector2(b[1], b[2]), Vector2(b[3], b[4])])
	for b in L.EXTRA_VIEW_LINES:
		lines.append([Vector2(b[0], b[1]), Vector2(b[2], b[3])])
	for ln in lines:
		var n := int(ln[0].distance_to(ln[1]) / CELL) + 1
		for i in n + 1:
			var m: Vector2 = ln[0].lerp(ln[1], float(i) / n)
			spots[_cell(m.x, m.y)] = true
	var nz := int(VIEW_NORTH / CELL)
	var sz := int(VIEW_SOUTH / CELL)
	var out := {}
	for c: Vector2i in spots:
		for dz in range(-nz, sz + 1):
			# phía bắc (dz < 0) xa camera hơn → rộng hơn
			var t := clampf(float(sz - dz) / float(sz + nz), 0.0, 1.0)
			var half := int(lerpf(VIEW_HALF_NEAR, VIEW_HALF_FAR, t) / CELL)
			for dx in range(-half, half + 1):
				out[c + Vector2i(dx, dz)] = true
	return out


const FLOW_WATER_SCENE := "res://entities/objects/water/flow_water.tscn"
const FLOW_FALL_SCENE := "res://entities/objects/water/flow_waterfall.tscn"


## Sông, suối: FlowWater (dải nước chảy theo đường cong, vệt sáng trôi xuôi dòng, bọt bờ theo độ sâu thật).
## Hồ: FlowWater thẳng, rất chậm, phủ hình bao (phần thừa nằm dưới bờ). Thác: flow_waterfall.tscn (cùng bảng màu).
func _build_water() -> void:
	var g := _group(_root, "Water")
	var scene: PackedScene = load(FLOW_WATER_SCENE)
	for w in L.WATERS:
		var pts: PackedVector2Array = waters[w[0]]
		var y := _y(w[2]) - WATER_DROP
		var fw: Node3D = scene.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
		fw.name = String(w[0])
		_add(g, fw)
		var p3 := PackedVector3Array()
		for v in pts:
			p3.append(Vector3(v.x, y, v.y))
		fw.set("points", p3)
		fw.set("width", w[3] + 1.6)
		fw.set("flow_speed", 1.8 if w[0] == "Creek" else 1.3)
		# bọt ở đầu dòng nếu có thác đổ xuống, ở cuối dòng nếu nước đổ qua thác
		for f in L.FALLS:
			var fp := Vector2(f[1], f[2])
			if fp.distance_to(pts[0]) < 4.0 and absf(_y(f[5]) - WATER_DROP - y) < 0.1:
				fw.set("start_foam", 2.0)
			if fp.distance_to(pts[pts.size() - 1]) < 4.0 and absf(_y(f[4]) - WATER_DROP - y) < 0.1:
				fw.set("end_foam", 0.8)
				fw.set("end_width", f[3] - 0.2)
	for lk in L.LAKES:
		var poly: PackedVector2Array = waters[lk[0]]
		var lo := Vector2(INF, INF)
		var hi := Vector2(-INF, -INF)
		for v in poly:
			lo = lo.min(v)
			hi = hi.max(v)
		var y := _y(lk[2]) - WATER_DROP - 0.02
		var lake: Node3D = scene.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
		lake.name = String(lk[0])
		_add(g, lake)
		var cx := (lo.x + hi.x) / 2.0
		lake.set("points", PackedVector3Array([Vector3(cx, y, lo.y - 1.0), Vector3(cx, y, (lo.y + hi.y) / 2.0), Vector3(cx, y, hi.y + 1.0)]))
		lake.set("width", hi.x - lo.x + 2.0)
		lake.set("flow_speed", 0.2)
	for f in L.FALLS:
		var fall: Node3D = load(FLOW_FALL_SCENE).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
		fall.name = String(f[0])
		var top := _y(f[4]) - WATER_DROP
		var bottom := _y(f[5]) - WATER_DROP
		fall.position = Vector3(f[1], top, f[2])
		_add(g, fall)
		fall.set("width", f[3] - 0.3)
		fall.set("height", top - bottom)
		# đoạn phẳng ngắn, chồng lên cuối dòng phía trên (dòng trên có bọt cuối end_foam che mối nối)
		fall.set("lip_length", 0.6)
		fall.set("flow_speed", 1.3)


## Đồ nhỏ không đổ bóng cho nhẹ
const DECOR_NO_SHADOW := ["grass/", "pebble", "mushroom/", "flora/fern", "flora/ivy", "flora/lily", "flora/dead_small", "_small"]
const DECOR_CHUNK := 48.0


## Môi trường rừng rậm âm u: nắng dịu từ trên cao + bóng cây thật, ánh sáng môi trường xanh lam lục tối (bóng sâu, mát),
## tone mapping Filmic tối hơn, tương phản cao, bão hòa thấp, sương xa xanh lam xám (hàng cây xa chìm dần). Hạt bay quanh Foxy: ForestAmbience.
func _build_environment() -> void:
	var env_root := _group(_root, "Environment")
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.position = Vector3(100, 50, 80)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 35.0
	sun.shadow_blur = 1.5
	# độ đậm bóng 90% (chỉnh tay trong editor 11/2026)
	sun.shadow_opacity = 0.9
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.set_script(load(S_CYCLE))
	sun.set("sun", sun)
	sun.set("current_time", 0.0)
	sun.set("moon_energy", 0.36)
	sun.set("moon_color", Color(0.55, 0.66, 1.0))
	sun.set("handle_input", false)
	sun.set("max_sun_energy", 1.15)
	sun.set("max_sun_elevation", 48.0)
	sun.set("sun_yaw_degrees", 35.0)
	_add(env_root, sun)
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.3, 0.46, 0.58)
	sky_mat.sky_horizon_color = Color(0.5, 0.62, 0.6)
	sky_mat.ground_horizon_color = Color(0.5, 0.6, 0.5)
	sky_mat.ground_bottom_color = Color(0.18, 0.26, 0.18)
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	# Tông ban ngày (âm u, mát). Ban đêm ForestMood chuyển dần sang tông tím xanh, sương thấp.
	env.ambient_light_color = Color(0.36, 0.5, 0.5)
	env.ambient_light_energy = 0.4
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.82
	env.tonemap_white = 6.0
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.12
	env.adjustment_saturation = 0.92
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color(0.36, 0.5, 0.5)
	env.fog_density = 0.7
	env.fog_depth_begin = 20.0
	env.fog_depth_end = 75.0
	env.fog_depth_curve = 1.4
	env.fog_sky_affect = 0.4
	# Glow nhẹ: chỉ vùng rất sáng (HDR > 1: nắng gắt trên lá, nước, checkpoint, nấm phát sáng) mới lan sáng
	env.glow_enabled = true
	env.glow_hdr_threshold = 1.0
	env.glow_hdr_scale = 1.5
	env.glow_intensity = 0.55
	env.glow_strength = 1.0
	env.glow_bloom = 0.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = env
	_add(env_root, we)
	var amb := Node3D.new()
	amb.name = "ForestAmbience"
	amb.set_script(load("res://components/forest_ambience.gd"))
	amb.set("leaf_count", 0)   # không có lá rơi trên màn hình, chỉ còn đốm sáng lơ lửng
	_add(env_root, amb)
	# Tông ngày (âm u, mát) ↔ đêm (tím xanh, sương thấp bám mặt đất quanh Foxy), tia nắng ban ngày
	var mood := Node.new()
	mood.name = "ForestMood"
	mood.set_script(load("res://components/forest_mood.gd"))
	mood.set("environment", we)
	mood.set("sun", sun)
	mood.set("night_tone", {
		"fog": Color(0.12, 0.15, 0.25), "fog_density": 0.82, "fog_end": 52.0, "height_density": 0.45,
		"ambient": Color(0.34, 0.41, 0.7), "ambient_energy": 0.36, "saturation": 0.68, "contrast": 1.16,
	})
	_add(env_root, mood)
	_mood = mood
	# Tia nắng xiên ở các bãi trống / cổ thụ
	var shafts := _group(env_root, "LightShafts")
	for sh in L.SHAFTS:
		var c := Node3D.new()
		c.name = "Shafts_%d_%d" % [sh[0], sh[1]]
		c.set_script(load("res://components/light_shafts.gd"))
		c.position = Vector3(sh[0], _fine_y(sh[0], sh[1]), sh[1])
		c.set("count", sh[2])
		c.set("radius", sh[3])
		c.set("seed", sh[4])
		_add(shafts, c)


## Áp lại các chỉnh tay trong editor (ForestNightLayout.HAND_EDITS)
func _apply_hand_edits() -> void:
	for path: String in L.HAND_EDITS:
		var n: Node3D
		if path.contains("@"):     # con không tên của nhóm: tìm theo vị trí x,z
			var at := path.get_slice("@", 1).split_floats(",")
			for c: Node3D in _root.get_node(path.get_slice("@", 0)).get_children():
				if absf(c.position.x - at[0]) < 0.1 and absf(c.position.z - at[1]) < 0.1:
					n = c
		else:
			n = _root.get_node_or_null(path) as Node3D
		if n == null:
			push_warning("HAND_EDITS: không còn node %s" % path)
		elif L.HAND_EDITS[path] == null:
			n.get_parent().remove_child(n)
			n.free()
		elif L.HAND_EDITS[path] is String:
			(n as ForestTree).variant = null
			(n as ForestTree).size = ForestTree.Size.BUSH
		elif L.HAND_EDITS[path] is int:
			(n as ForestTree).size = L.HAND_EDITS[path]
		else:
			n.position = L.HAND_EDITS[path]
			# cây ở sâu trong rừng được tắt va chạm; dời tay ra sát lối đi thì bật lại, không thì đi xuyên qua cây (từng lọt ra ngoài map ở bờ suối P3)
			if n is ForestTree and _walk_dist(_cell(n.position.x, n.position.z), 1) <= 1:
				n.process_mode = Node.PROCESS_MODE_INHERIT


func _in_fog_rect(p: Vector3) -> bool:
	for f: Array in L.FOGS:
		if p.x >= f[1] and p.x <= f[3] and p.z >= f[2] and p.z <= f[4]:
			return true
	return false


## Đồ trang trí (tools/forest_v2_decor.gd) → scene riêng L.DECOR (nhị phân), instance "Decor":
## đồ không va chạm gộp MultiMesh theo ô 32 m, đồ có va chạm (đá, gốc cây, khúc gỗ) giữ scene.
## Cần renderer khi dựng (MultiMesh chạy headless không lưu được dữ liệu) – chạy trong editor là được.
func _build_decor() -> void:
	# trong sương bỏ gốc cây trang trí: dễ lẫn với vật có tác dụng (đèn, lồng)
	var items: Array = ForestV2Decor.new().scatter(self).filter(func(it: Array) -> bool:
		var at := (it[1] as Transform3D).origin
		# quanh cây chặt P2 và chỗ ngọn cây đập xuống: trống cho dễ nhận ra
		if absf(at.x - 31.3) < 3.6 and at.z > 86.5 and at.z < 112.0:
			return false
		return not (String(it[0]).contains("/stump/") and _in_fog_rect(at)))
	var root := Node3D.new()
	root.name = "Decor"
	var solid_root := Node3D.new()
	solid_root.name = "Solid"
	root.add_child(solid_root)
	solid_root.owner = root
	var mm_root := Node3D.new()
	mm_root.name = "Batched"
	root.add_child(mm_root)
	mm_root.owner = root
	var groups := {}
	var parts_cache := {}
	var n_solid := 0
	for it in items:
		var path: String = it[0]
		var xf: Transform3D = it[1]
		if it[2]:
			var inst: Node3D = (load(path) as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
			inst.name = "%s_%d" % [path.get_file().get_basename(), n_solid]
			inst.transform = xf
			solid_root.add_child(inst)
			inst.owner = root
			n_solid += 1
			continue
		if not parts_cache.has(path):
			parts_cache[path] = _decor_parts(path)
		var ch := Vector2i(floori(xf.origin.x / DECOR_CHUNK), floori(xf.origin.z / DECOR_CHUNK))
		var parts: Array = parts_cache[path]
		for i in parts.size():
			var key := "%s|%d|%d_%d" % [path, i, ch.x, ch.y]
			if not groups.has(key):
				groups[key] = []
			groups[key].append(xf * (parts[i][1] as Transform3D))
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
		var shadow := true
		for k in DECOR_NO_SHADOW:
			if path.contains(k):
				shadow = false
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mm_root.add_child(mmi)
		mmi.owner = root
	var ps := PackedScene.new()
	ps.pack(root)
	root.free()
	ResourceSaver.save(ps, L.DECOR, ResourceSaver.FLAG_COMPRESS)
	ps.take_over_path(L.DECOR)
	var inst: Node3D = ps.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	_add(_root, inst)
	decor_count = items.size()
	print("Trang trí: %d món (%d có va chạm), %d MultiMesh" % [items.size(), n_solid, groups.size()])


## Các mesh trong model: [[Mesh, Transform3D cục bộ, material_override hoặc null], ...]
func _decor_parts(path: String) -> Array:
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


## Gần bậc thang (1,5 m) hoặc cầu (3 m) – không đặt đồ trang trí
func _near_bridge_or_stair(x: float, z: float) -> bool:
	for s in L.STAIRS:
		if x > s[0] - 1.5 and x < s[2] + 1.5 and z > s[1] - 1.5 and z < s[3] + 1.5:
			return true
	for br in L.BRIDGES:
		var m := Vector2(x, z)
		if m.distance_to(Geometry2D.get_closest_point_to_segment(m, Vector2(br[1], br[2]), Vector2(br[3], br[4]))) < br[5] / 2.0 + 1.5:
			return true
	for ln in L.EXTRA_VIEW_LINES:
		var m := Vector2(x, z)
		if m.distance_to(Geometry2D.get_closest_point_to_segment(m, Vector2(ln[0], ln[1]), Vector2(ln[2], ln[3]))) < 3.0:
			return true
	return false


## Cầu gỗ bắc qua nước (deck có va chạm)
func _build_bridges() -> void:
	var g := _group(_gp, "Bridges")
	for b in L.BRIDGES:
		var a := Vector3(b[1], _y(b[6]) + 0.05, b[2])
		var e := Vector3(b[3], _y(b[6]) + 0.05, b[4])
		# Kéo dài 1 m mỗi đầu để chân cầu gác lên bờ cong
		var ext := (e - a).normalized()
		a -= ext
		e += ext
		_log_bridge(g, String(b[0]), a, e, b[5])


func _log_bridge(parent: Node, n: String, a: Vector3, b: Vector3, width: float) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = n
	body.position = (a + b) / 2.0 - _offset(parent)
	var along := b - a
	body.rotation.y = atan2(along.x, along.z)
	_add(parent, body)
	var length := along.length()
	_collider(body, _box_shape(Vector3(width, 0.3, length)), Vector3(0, -0.1, 0))
	var wood := _mat("bridge_wood", Color(0.5, 0.36, 0.22))
	var dark := _mat("bridge_log", Color(0.36, 0.25, 0.15))
	var n_planks := int(length / 0.7)
	for i in n_planks:
		var z := -length / 2.0 + (i + 0.5) * length / n_planks
		var pl := _mesh("Plank%d" % i, _box(Vector3(width * (0.92 + 0.08 * sin(i * 2.3)), 0.16, 0.6)), wood, Vector3(0, -0.02, z))
		pl.rotation.y = sin(i * 1.7) * 0.04
		_add(body, pl)
	for side in [-1, 1]:
		var lg := _mesh("Log%d" % side, _cyl(0.22, 0.22, length + 0.8), dark, Vector3(side * width / 2.0, 0.05, 0), Vector3(PI / 2, 0, 0))
		_add(body, lg)
	return body


func _build_checkpoints() -> void:
	var kill := _area("KillZone", S_KILL, Vector3(VW * CELL + 40, 1.5, VD * CELL + 40))
	kill.position = Vector3(VW - V_OX, _y(RAVINE_H) + 1.5, VD - V_OZ)
	_add(_gp, kill)
	_build_water_kill()
	_build_edge_walls()


## Rơi xuống nước (suối, sông, hồ) = về checkpoint: mỗi dòng / hồ một KillZone (group "kill_zone" – Level tự nối) là tấm
## mỏng nằm dưới mặt nước `WATER_KILL_DEPTH` m – Foxy lội sát bờ (nông) hay đi trên cầu / đá kê không chạm, lọt xuống
## lòng nước mới chạm. Dòng: lăng trụ lồi theo từng đoạn tim dòng + trụ tròn ở mỗi khớp (kín chỗ uốn); hồ: chia tam giác.
const WATER_KILL_DEPTH := 0.45
const WATER_KILL_THICK := 0.5

func _build_water_kill() -> void:
	var g := _group(_gp, "WaterKill")
	for w in L.WATERS:
		var pts: PackedVector2Array = waters[w[0]]
		var top := _y(w[2]) - WATER_DROP - WATER_KILL_DEPTH
		var kz := _kill_area("WaterKill_%s" % w[0], g)
		var half: float = (w[3] + 1.2) * 0.5
		for i in pts.size() - 1:
			var a2 := pts[i]
			var b2 := pts[i + 1]
			var d := (b2 - a2)
			if d.length() < 0.01:
				continue
			var n := Vector2(-d.y, d.x).normalized() * half
			_kill_prism(kz, PackedVector2Array([a2 + n, b2 + n, b2 - n, a2 - n]), top)
		for v in pts:
			var cs := CollisionShape3D.new()
			var cyl := CylinderShape3D.new()
			cyl.radius = half
			cyl.height = WATER_KILL_THICK
			cs.shape = cyl
			cs.position = Vector3(v.x, top - WATER_KILL_THICK * 0.5, v.y)
			kz.add_child(cs)
			cs.owner = _root
	for lk in L.LAKES:
		var poly: PackedVector2Array = waters[lk[0]]
		var top := _y(lk[2]) - WATER_DROP - WATER_KILL_DEPTH
		var kz := _kill_area("WaterKill_%s" % lk[0], g)
		var tri := Geometry2D.triangulate_polygon(poly)
		for i in range(0, tri.size(), 3):
			_kill_prism(kz, PackedVector2Array([poly[tri[i]], poly[tri[i + 1]], poly[tri[i + 2]]]), top)


func _kill_area(n: String, parent: Node) -> Area3D:
	var a := Area3D.new()
	a.name = n
	a.set_script(load(S_KILL))
	a.collision_layer = 0
	a.collision_mask = 1 | 2
	a.monitorable = false
	_add(parent, a)
	return a


func _kill_prism(kz: Area3D, poly: PackedVector2Array, top: float) -> void:
	var pts := PackedVector3Array()
	for v in poly:
		pts.append(Vector3(v.x, top, v.y))
		pts.append(Vector3(v.x, top - WATER_KILL_THICK, v.y))
	var sh := ConvexPolygonShape3D.new()
	sh.points = pts
	var cs := CollisionShape3D.new()
	cs.shape = sh
	kz.add_child(cs)
	cs.owner = _root


## Mép bản đồ (viền đảo – ngoài là vách rơi xuống vực): tường vô hình cao `EDGE_WALL_H` lùi vào trong 1 m theo cả viền,
## không cho đi / nhảy ra khỏi bản đồ ở bất cứ đâu (kể cả dải đất giữa suối – hồ – sông phía nam Thung lũng)
const EDGE_WALL_H := 8.0

func _build_edge_walls() -> void:
	var body := StaticBody3D.new()
	body.name = "EdgeWalls"
	body.collision_layer = 1
	body.collision_mask = 0
	_add(_gp, body)
	var polys := Geometry2D.offset_polygon(_land, -1.0)
	var ring: PackedVector2Array = polys[0] if polys.size() > 0 else _land
	for i in ring.size():
		var a2 := ring[i]
		var b2 := ring[(i + 1) % ring.size()]
		var d := b2 - a2
		if d.length() < 0.05:
			continue
		var mid := (a2 + b2) * 0.5
		var ground := maxf(_fine_y(a2.x, a2.y), _fine_y(b2.x, b2.y))
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(d.length() + 0.3, EDGE_WALL_H, 0.6)
		cs.shape = bs
		cs.transform = Transform3D(Basis(Vector3.UP, atan2(-d.y, d.x)), Vector3(mid.x, ground + EDGE_WALL_H * 0.5 - 2.0, mid.y))
		body.add_child(cs)
		cs.owner = _root


func _zone_notes() -> void:
	for n: Array in ([[92, 146, "1 · BÌA RỪNG TRĂNG"], [60, 126, "2 · LỐI SƯƠNG ĐẦU – P1"], [31, 112, "3 · SUỐI GÃY – P2"], [40, 60, "4 · THUNG LŨNG SƯƠNG – P3"],
			[89, 84, "5 · TRẠI THỢ RÈN – nghỉ, Bí kíp, rương học chiêu"], [142, 100, "6 · RỪNG NẤM PHÁT QUANG – P4"], [158, 84, "7 · TRẠM NGHỈ – rương học chiêu thứ hai"],
			[166, 40, "8 · HỒ TRĂNG – miniboss Bướm đêm"], [166, 24, "9 · CÂY TRĂNG – lối mòn cánh hoa sang nửa sau (forest_night_2.tscn)"]] if L.PART == 1 else
			[[158, 84, "7 · TRẠM NGHỈ – cuối lối mòn cánh hoa (Foxy đi vào từ phía đông)"], [160, 52, "RỪNG GIÀ – P5 sóng sương"], [130, 30, "TRẠM NGHỈ – không sương"],
			[100, 22, "BÃI TRỐNG (sân Bướm đêm cũ) – để dành nội dung mới"], [88, 40, "10 · SÂN CỔNG GAI CỔ – P6"], [80, 18, "11 · CỔ THỤ MẸ – hốc cây = đường hầm sang màn boss"]]):
		_note(n[0], n[1], n[2])


# =====================================================================
# Ảnh xem nhanh lưới ô (4 px / ô)
# =====================================================================

func debug_png(path: String) -> void:
	var img := Image.create(_fw, _fd, false, Image.FORMAT_RGB8)
	for j in _fd:
		for i in _fw:
			var k := j * _fw + i
			var y := _fy[k]
			var col: Color
			match _fk[k]:
				K_VOID:
					col = Color(0.93, 0.89, 0.77)
				K_RAVINE:
					col = Color(0.25, 0.25, 0.3)
				K_TREE:
					col = Color(0.18, 0.36, 0.16).lightened(y * 0.02)
				K_GROUND:
					col = Color(0.62, 0.72, 0.36).lightened(y * 0.025).lerp(Color(0.6, 0.45, 0.3), _fdirt[k] * 0.5)
				K_STAIR:
					col = Color(0.62, 0.45, 0.28)
				K_WATER:
					col = Color(0.3, 0.6, 0.85)
			if i + 1 < _fw and absf(_fy[k + 1] - y) > 1.0 or j + 1 < _fd and absf(_fy[k + _fw] - y) > 1.0:
				col = Color(0.1, 0.07, 0.05)
			img.set_pixel(i, j, col)
	img.save_png(path)
