class_name SwampBuilder
extends RefCounted

## Dựng map Đầm lầy (bản v7 "4 ĐẢO TUYẾN TÍNH") ra `OUTPUT` + địa hình `TERRAIN` theo `SwampLayout`.
## Chạy tools/build_swamp.gd (File → Run) – GHI ĐÈ.
## - Địa hình theo bậc (`TIER_Y`): lớp bậc k = hợp các bãi / lối có bậc ≥ k trong phạm vi số vành của bãi; bãi có vành
##   nở thêm `TERRACE` m mỗi bậc thấp hơn (bờ 2 m). Bậc vách dựng (`STEEP_TIERS` – Đảo Tổ) không có thềm nước nông.
##   Sau khi gộp: khoét (`CARVES` hình elip bậc thang, `DEEPS` lạch sâu), đắp (`RAISES`).
## - HỒ: mỗi ô `LAKE_CELL` m thuộc hồ của đảo gần nhất (+ vùng vẽ `LAKE_PAINT`) → `SwampLakeMap`. Mỗi hồ một
##   `SwampWaterLevel` (`lake_id`, mực nước riêng) + mặt nước `LakeWaterMesh` + KillZone tắt dò (chỉ phát `player_fell`
##   cho lưới an toàn chết đuối). Đập: tường đá dọc ranh giới hai hồ ở chỗ có nước, hở ở cửa đập (`DamGate`).
## - Đảo ① ②: câu đố + đợt quái (`EnemyWave`); cửa ra = `DamGate` mở khi đủ nguồn (`EXITS`).

const L := preload("res://tools/swamp_layout.gd")
const OUTPUT := "res://levels/swamp/swamp.tscn"
const TERRAIN := "res://levels/swamp/swamp_terrain.res"
const SPACING := 0.5
## cỡ miệng cống đá cửa xả ② (`SwampCulvertBuilder` đơn vị gốc)
const DRAIN_CULVERT_SCALE := 0.75
const BANK_IN := 1.2
const EDGE_DROP := 0.3
const SHELF := 2.0
const SHELF_DROP := 0.57
const CLIFF := 2.0
const WOBBLE := 1.0
## Dốc nối hai bậc liền nhau: độ dốc (m cao / m ngang ≈ 19°) và tầm tìm bậc thấp quanh mép
const RAMP_SLOPE := 0.35
const RAMP_REACH := 7.0
## Đáy lạch nước xen giữa rừng đước ③ (`CARVES` có y này = lạch – cây đước đứng giữa nước)
const POOL_Y := 1.8
const ENEMY := {
	"leech": "res://entities/enemies/swamp/swamp_leech.gd",
	"frog": "res://entities/enemies/swamp/swamp_poison_frog.gd",
	"rabbit": "res://entities/enemies/forest/rabbit.gd",
	"scarab": "res://entities/enemies/desert/desert_scarab.gd",
	"beetle": "res://entities/enemies/forest/armored_beetle.gd",
	"boar": "res://entities/enemies/forest/boar.gd",
	"vulture": "res://entities/enemies/desert/desert_vulture.gd",
	"spider": "res://entities/enemies/forest/spider.gd",
	"bee": "res://entities/enemies/forest/bee.gd",
	"golem": "res://entities/enemies/desert/desert_sandstone_golem.gd",
	"wraith": "res://entities/enemies/desert/desert_sandstorm_wraith.gd",
	"croc": "res://entities/enemies/swamp/swamp_mud_croc.gd",
	# kẻ xâm lấn (12/2026): Bọc Bùn (chết thì tách đôi) + Đèn Hồn (hồi máu cho bầy)
	"blob": "res://entities/enemies/swamp/swamp_mire_blob.gd",
	"keeper": "res://entities/enemies/swamp/swamp_lantern_keeper.gd",
	# khắc chế Kiếm + Quạt (12/2026 – cần Súng): Túi Độc Trôi (nổ khi bị chọc) + Bóng Rêu (hóa sương khi bị áp sát)
	"bloat": "res://entities/enemies/swamp/swamp_bloat_drifter.gd",
	"moss": "res://entities/enemies/swamp/swamp_moss_phantom.gd",
	# moveset mới (12/2026): Mẹ Trứng (ném trứng nở Đỉa) + Ảo Ảnh Sương (phân thân, đổi chỗ quanh Foxy)
	"brood": "res://entities/enemies/swamp/swamp_brood_mother.gd",
	"mirage": "res://entities/enemies/swamp/swamp_mirage_wisp.gd",
	# quái bay quấy rối lúc chạy lũ (bay theo độ cao của Foxy – `track_player_height`)
	"flybee": "res://entities/enemies/forest/bee.gd",
	"flyvulture": "res://entities/enemies/desert/desert_vulture.gd",
}

var _root: Node3D
var _gp: Node3D
var _data: ForestTerrainData
var _w := 0
var _d := 0
var _cur := PackedFloat32Array()
var _layers: Array = []
var _hramp := PackedFloat32Array()
var _h := PackedFloat32Array()
var _win_v := PackedFloat32Array()
var _noise := FastNoiseLite.new()
var _rng := RandomNumberGenerator.new()
var _terrain: Node3D
var _nodes := {}
var _boat: Node3D
var _lw := 0
var _ld := 0
var _lake := PackedByteArray()
var _ctrls: Array = []
var _lake_map: Node3D
var _gates: Array = []   # [tên, Vector2 tâm, bề rộng, góc y, cánh chắn]
var _spots: Array = []   # [Vector2, bán kính] – chỗ không đặt cây / lau
var _drains := {}        # tên cửa xả → [mặt cống (x, mực Vừa, z), góc y, chỗ cửa thoát (x, y, z), mực đáy thoát]


func build(output := OUTPUT) -> Error:
	_rng.seed = 3131
	_noise.seed = 77
	_noise.frequency = 0.07
	_root = Node3D.new()
	_root.name = "Swamp"
	_root.set_script(load(ForestMainBuilder.S_LEVEL))
	_build_environment()
	_build_heights()
	_build_lake_ids()
	_compute_gates()
	_build_terrain()
	_gp = _group(_root, "Gameplay")
	_build_lakes()
	_build_dams()
	_build_checkpoints()
	_build_trams()
	_build_props()
	_build_floats()
	_build_raft()
	_build_puzzles()
	_build_pickups()
	_build_waves()
	_build_reveals()
	_build_flood()
	_build_exits()
	_build_nest()
	_build_chests()
	_build_decor()
	# chỉ để test: chọn đảo / câu đố bắt đầu trong Inspector (mặc định "Không")
	var ds := Node.new()
	ds.name = "DebugStart"
	ds.set_script(load("res://components/swamp/swamp_debug_start.gd"))
	_add(_gp, ds)
	# HUD: GameHud (thụ động) + HudHost (phía game, ADR 0005) – như ForestMainBuilder
	var hud := CanvasLayer.new()
	hud.name = "HUD"
	_add(_root, hud)
	var game_hud: Control = load(ForestMainBuilder.HUD_SCENE).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	game_hud.name = "GameHud"
	_add(hud, game_hud)
	var host := Node.new()
	host.name = "HudHost"
	host.set_script(load(ForestMainBuilder.S_HUD_HOST))
	host.set("hud", game_hud)
	_add(_root, host)
	var spawn := Marker3D.new()
	spawn.name = "SpawnPoint"
	# Foxy bắt đầu trên bè (trận bè mở màn)
	spawn.position = Vector3(L.RAFT_START[0], _raft_water() + L.RAFT_DECK + 0.4, L.RAFT_START[1] + 2.0)
	_add(_gp, spawn)
	var player: Node3D = load(ForestMainBuilder.PLAYER_SCENE).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	player.name = "Player"
	player.position = spawn.position
	player.set("max_health", 100)
	# Tắt HUD Nội Tại dựng sẵn của Foxy3D: gauge thứ hai của GameHud đã hiển thị Nội Tại
	player.set("show_passive_hud", false)
	_add(_root, player)
	_root.set("player", player)
	_root.set("spawn_point", spawn)
	# hết máu → Menu; chơi tiếp thì về checkpoint gần nhất, giữ tiến trình (xem Level)
	_root.set("restart_on_death", true)
	_root.set("complete_message", "Hoàn thành khu Đầm lầy! Hệ sinh thái đã hồi sinh.")
	host.set("player", player)
	var packed := PackedScene.new()
	var err := packed.pack(_root)
	if err == OK:
		err = ResourceSaver.save(packed, output)
	_root.free()
	if err != OK:
		push_error("Lưu %s thất bại: %s" % [output, error_string(err)])
		return err
	print("Đã dựng ", output)
	return OK


# ------------------------------------------------------------------ độ cao

func height_at(x: float, z: float) -> float:
	var fx := clampf((x - L.MAP_MIN.x) / SPACING, 0.0, _w - 1.001)
	var fz := clampf((z - L.MAP_MIN.y) / SPACING, 0.0, _d - 1.001)
	var i := int(fx)
	var j := int(fz)
	var tx := fx - i
	var tz := fz - j
	return lerpf(lerpf(_h[j * _w + i], _h[j * _w + i + 1], tx), lerpf(_h[(j + 1) * _w + i], _h[(j + 1) * _w + i + 1], tx), tz)


## Hồ sơ mép một bậc mặt `ty` theo khoảng cách có dấu `v` (> 0 trong đất); `steep` = vách dựng, không thềm
static func profile(v: float, ty: float, steep := false) -> float:
	if steep:
		if v >= 0.0:
			return lerpf(ty - 0.1, ty, smoothstep(0.0, 0.6, v))
		return lerpf(ty - 0.1, L.BED_Y, smoothstep(0.0, 1.2, -v))
	if v >= BANK_IN:
		return ty
	if v >= 0.0:
		return lerpf(ty - EDGE_DROP, ty, smoothstep(0.0, BANK_IN, v))
	var shelf_y := ty - SHELF_DROP
	if -v < SHELF:
		return lerpf(ty - EDGE_DROP, shelf_y, smoothstep(0.0, SHELF * 0.5, -v))
	return lerpf(shelf_y, L.BED_Y, smoothstep(SHELF, SHELF + CLIFF, -v))


func _zone_ring(zn: Array) -> int:
	return int(zn[6]) if zn.size() > 6 else int(zn[1])


func _build_heights() -> void:
	_w = int((L.MAP_MAX.x - L.MAP_MIN.x) / SPACING) + 1
	_d = int((L.MAP_MAX.y - L.MAP_MIN.y) / SPACING) + 1
	var n := _w * _d
	_layers.clear()
	var nt: int = L.TIER_Y.size()
	for k in nt:
		_cur = PackedFloat32Array()
		_cur.resize(n)
		_cur.fill(-30.0)
		for zn in L.ZONES:
			var t := int(zn[1])
			if k <= t and k >= t - _zone_ring(zn):
				var grow := (t - k) * L.TERRACE
				_raster_ellipse(Vector2(zn[2], zn[3]), Vector2(zn[4] + grow, zn[5] + grow))
		for p in L.PATHS:
			var t := int(p[1])
			if k <= t:
				var grow := (t - k) * L.TERRACE
				var pts: Array = p[3]
				for q in range(pts.size() - 1):
					_raster_segment(Vector2(pts[q][0], pts[q][1]), Vector2(pts[q + 1][0], pts[q + 1][1]), float(p[2]) * 0.5 + grow)
		for j in _d:
			for i in _w:
				var idx := j * _w + i
				var v := _cur[idx]
				if v > -8.0 and v < 6.0:
					var x := L.MAP_MIN.x + i * SPACING
					var z := L.MAP_MIN.y + j * SPACING
					var fall := 1.0 - clampf(absf(v) / 6.0, 0.0, 1.0)
					_cur[idx] = maxf(v + _noise.get_noise_2d(x + k * 31.0, z) * WOBBLE * fall, v - 0.6)
		_layers.append(_cur.duplicate())
	_h = PackedFloat32Array()
	_h.resize(n)
	_win_v = PackedFloat32Array()
	_win_v.resize(n)
	for idx in n:
		var best := L.BED_Y
		var bv := -30.0
		for k in nt:
			var v: float = _layers[k][idx]
			var steep: bool = k in L.STEEP_TIERS
			var hk := profile(v, L.TIER_Y[k], steep) if v > -(SHELF + CLIFF + 1.0) else L.BED_Y
			# dốc thoải xuống bậc thấp hơn ngay cạnh (không vách 1 bước phải nhảy)
			var vv := v
			if v < BANK_IN and not steep and k > 0 and L.TIER_Y[k] > L.TIER_Y[0] and _near_lower(idx, k):
				hk = maxf(L.TIER_Y[k] + minf(v - BANK_IN, 0.0) * RAMP_SLOPE, L.BED_Y)
				# dốc nối hai bậc là ĐẤT (phủ rêu như mặt bãi) – không tô bùn mép nước lên cả sườn dốc
				if hk > L.TIER_Y[0] - 0.3:
					vv = 3.0
			if hk > best:
				best = hk
				bv = vv
		_h[idx] = best
		_win_v[idx] = bv
	_apply_carves()


## ② Cửa xả = miệng cống đá (`DrainDebris` + `culvert.tscn`) cắm vào bờ chảo: mặt cống đặt ở MÉP NƯỚC lúc Vừa (dò từ
## điểm trên elip `DRAIN_RING` vào trong chảo), đắp gò bờ ôm lấy cống (đỉnh ngang đá mũ, sườn 2 bên thoải ~22° – vẫn
## đi vòng vành được, thoải dần theo tường cánh xòe 35°); phía ngoài: cửa thoát nhỏ ở mép bờ cao, thác đổ khi thông.
func _apply_drain_berms() -> void:
	var dr: Array = L.DRAIN_RING
	var wy := float(L.LAKES[1][1][1])
	for d in L.DRAINS:
		var a := deg_to_rad(float(d[1]))
		var ring := Vector2(dr[0] + cos(a) * dr[2], dr[1] + sin(a) * dr[3])
		var yaw := atan2(cos(a) * dr[3], sin(a) * dr[2])
		var fwd := Vector2(sin(yaw), cos(yaw))
		var side := Vector2(fwd.y, -fwd.x)
		# mặt cống: mép nước (đất thấp hơn mực Vừa), lùi vào bờ 0,35 m
		var face := ring
		for k in 40:
			if height_at(face.x, face.y) < wy - 0.05:
				break
			face -= fwd * 0.25
		face += fwd * 0.35
		var s := DRAIN_CULVERT_SCALE
		var top := wy + SwampCulvertBuilder.WALL_TOP * s - 0.12
		var hw0 := SwampCulvertBuilder.WALL_W * 0.5 * s
		var rc := _cell_range(face - Vector2(10, 10), face + Vector2(10, 10))
		for j in range(rc.position.y, rc.end.y):
			for i in range(rc.position.x, rc.end.x):
				var p := Vector2(L.MAP_MIN.x + i * SPACING, L.MAP_MIN.y + j * SPACING) - face
				var v := p.dot(fwd)
				var u := absf(p.dot(side))
				# lạch trước miệng cống (giữa 2 tường cánh chĩa về ao, xòe 25°) là nước; ngoài tường cánh: gò hạ dần theo
				# đỉnh tường cánh rồi thoải ra ao
				var wl := SwampCulvertBuilder.WING_LEN * s * cos(deg_to_rad(SwampCulvertBuilder.WING_DEG - 40.0))
				var flare := tan(deg_to_rad(90.0 - SwampCulvertBuilder.WING_DEG))
				var edge := hw0 + clampf(-v, 0.0, wl) * flare
				if v > 9.0 or v < -(wl + 4.0) or (v < -0.15 and u < edge + 0.15):
					continue
				var idx0 := j * _w + i
				# dải dưới lòng cống + sàn đá lát trên nóc (`SwampCulvertBuilder` PAVE_*): giữ thấp dưới mặt nước tới
				# sau vách bịt lòng cống, rồi dốc lên ngang nóc dưới sàn đá – nhìn vào miệng cống không thấy đất chen
				var tl := SwampCulvertBuilder.TUNNEL_LEN * s
				if u < SwampCulvertBuilder.PAVE_W * s - 0.3 and v < tl + 1.2 and v >= -0.15:
					var low := wy - 0.6
					var yy := lerpf(low, top, smoothstep(tl + 0.25, tl + 1.15, v))
					_h[idx0] = yy if v > tl + 0.25 else minf(_h[idx0], low)
					_win_v[idx0] = 3.0 if v > tl + 0.25 else -9.0
					continue
				var dist: float
				var htop := top
				if v >= 0.0:
					dist = maxf(u - hw0, 0.0)
				else:
					dist = Vector2(maxf(u - edge, 0.0), maxf(-v - wl, 0.0)).length()
					# gò cạnh lạch thấp dần theo đỉnh tường cánh (đầu cánh ~0,55 m trên mặt nước)
					htop = lerpf(top, wy + 0.5, clampf(-v / wl, 0.0, 1.0))
				var k := 1.0 - smoothstep(0.0, 3.0, dist)
				k *= 1.0 - smoothstep(6.0, 9.0, v)
				if k <= 0.0:
					continue
				var idx := j * _w + i
				var y := lerpf(_h[idx], htop, k)
				if y > _h[idx]:
					_h[idx] = y
					_win_v[idx] = 3.0
		# cửa thoát phía ngoài: đầu tiên (sau gò) nơi bờ cao bắt đầu đổ xuống
		var q := ring + fwd * 4.0
		var best_y := -100.0
		var out := q
		var drop := false
		for k in 80:
			var h := height_at(q.x, q.y)
			if h > best_y:
				best_y = h
			if h < best_y - 0.9:
				drop = true
				break
			out = q
			q += fwd * 0.25
		# chỉ làm cửa thoát khi bờ ngoài là vách dốc xuống nước (cách 2,5 m đã ngập lúc Vừa) – thoải ra đất liền thì bỏ
		if drop and height_at(out.x + fwd.x * 2.5, out.y + fwd.y * 2.5) > wy - 0.2:
			drop = false
		# miệng cửa thoát ngang vách bờ ngoài, mực nước trong cống thấp hơn mặt bờ 1 m (đỉnh tường cửa thoát ≈ mặt bờ)
		var oy := best_y - 1.0
		for k in 20:
			if height_at(out.x, out.y) < oy - 0.2:
				break
			out += fwd * 0.2
		out -= fwd * 0.25
		# không có bờ đổ xuống nước trong 20 m (phía ngoài là đất liền) → không có cửa thoát
		_drains[d[0]] = [Vector3(face.x, wy, face.y), yaw, Vector3(out.x, oy, out.y) if drop else Vector3.INF, float(L.LAKES[1][1][0])]
		_spots.append([face + fwd * 1.5, 4.0])
		if drop:
			_spots.append([out, 2.0])


## Có đất bậc thấp hơn (không phải vách dựng) trong vòng `RAMP_REACH` m quanh ô `idx` ở lớp dưới `k`
func _near_lower(idx: int, k: int) -> bool:
	for j in k:
		if j in L.STEEP_TIERS or L.TIER_Y[j] >= L.TIER_Y[k]:
			continue
		if float(_layers[j][idx]) > -RAMP_REACH:
			return true
	return false


## Khoét elip bậc thang (`CARVES`), lạch sâu (`DEEPS`) – chỉ hạ; đắp (`RAISES`) – chỉ nâng
func _apply_carves() -> void:
	for c in L.CARVES:
		var ctr := Vector2(c[0], c[1])
		var rings: Array = c[2]
		var rmax := Vector2(rings[0][0], rings[0][1]) + Vector2(1, 1)
		var rc := _cell_range(ctr - rmax, ctr + rmax)
		for j in range(rc.position.y, rc.end.y):
			for i in range(rc.position.x, rc.end.x):
				var p := Vector2(L.MAP_MIN.x + i * SPACING, L.MAP_MIN.y + j * SPACING) - ctr
				var idx := j * _w + i
				var cur := _h[idx]
				for r in rings:
					var q := Vector2(p.x / float(r[0]), p.y / float(r[1])).length()
					if q < 1.0:
						var inside := (1.0 - q) * minf(float(r[0]), float(r[1]))
						cur = minf(cur, lerpf(cur, float(r[2]), smoothstep(0.0, float(r[3]), inside)))
				if cur < _h[idx]:
					_h[idx] = cur
					_win_v[idx] = 3.0 if cur > L.TIER_Y[0] - 0.3 else -9.0
	for dp in L.DEEPS:
		var lo := Vector2(dp[0], dp[1])
		var hi := Vector2(dp[2], dp[3])
		var rc := _cell_range(lo, hi)
		for j in range(rc.position.y, rc.end.y):
			for i in range(rc.position.x, rc.end.x):
				var p := Vector2(L.MAP_MIN.x + i * SPACING, L.MAP_MIN.y + j * SPACING)
				var inside := minf(minf(p.x - lo.x, hi.x - p.x), minf(p.y - lo.y, hi.y - p.y))
				if inside < 0.0:
					continue
				var idx := j * _w + i
				var y := lerpf(_h[idx], float(dp[5]) if dp.size() > 5 else L.BED_Y, smoothstep(0.0, float(dp[4]), inside))
				if y < _h[idx]:
					_h[idx] = y
					# đáy khô (hố chạy lũ ③): tô như đất – sáng, khác hẳn màu nước dâng
					_win_v[idx] = 3.0 if dp.size() > 6 and bool(dp[6]) else -9.0
	# ④ bờ cao chữ nhật (bãi đấu nhịp triều): đắp, mép dựng 0,6 m
	for lg in L.LEDGES4:
		var lo := Vector2(lg[0], lg[1])
		var hi := Vector2(lg[2], lg[3])
		var rc := _cell_range(lo - Vector2.ONE, hi + Vector2.ONE)
		for j in range(rc.position.y, rc.end.y):
			for i in range(rc.position.x, rc.end.x):
				var p := Vector2(L.MAP_MIN.x + i * SPACING, L.MAP_MIN.y + j * SPACING)
				var inside := minf(minf(p.x - lo.x, hi.x - p.x), minf(p.y - lo.y, hi.y - p.y))
				if inside < 0.0:
					continue
				var idx := j * _w + i
				_h[idx] = maxf(_h[idx], lerpf(_h[idx], float(lg[4]), smoothstep(0.0, 0.6, inside)))
				_win_v[idx] = 3.0
	# dốc / bậc thẳng (lối xuống hố ③): đắp đè
	for rp in L.RAMPS:
		var rc := _cell_range(Vector2(rp[0], rp[1]), Vector2(rp[2], rp[3]))
		for j in range(rc.position.y, rc.end.y):
			for i in range(rc.position.x, rc.end.x):
				var x := L.MAP_MIN.x + i * SPACING
				var z := L.MAP_MIN.y + j * SPACING
				if x < float(rp[0]) or x > float(rp[2]) or z < float(rp[1]) or z > float(rp[3]):
					continue
				var idx := j * _w + i
				var t := (x - float(rp[0])) / (float(rp[2]) - float(rp[0])) if str(rp[6]) == "x" else (z - float(rp[1])) / (float(rp[3]) - float(rp[1]))
				_h[idx] = lerpf(float(rp[4]), float(rp[5]), t)
				_win_v[idx] = 3.0   # lối đi khô (đất)
	# lòng suối trên mép (từ đập rễ tới đầu dốc) + vũng suối: bùn
	var sc := _cell_range(Vector2(L.SPRING_POOL[0] - 5.0, L.SPRING_POOL[1] - 4.0), Vector2(L.SPRING_POOL[0] + 5.0, 191.0))
	for j in range(sc.position.y, sc.end.y):
		for i in range(sc.position.x, sc.end.x):
			var x := L.MAP_MIN.x + i * SPACING
			var z := L.MAP_MIN.y + j * SPACING
			var idx := j * _w + i
			if _in_stream_bed(x, z) and _h[idx] > 3.0:
				_win_v[idx] = -9.0
	_apply_drain_berms()
	for rs in L.RAISES:
		var ctr := Vector2(rs[0], rs[1])
		var r := float(rs[2])
		var rc := _cell_range(ctr - Vector2(r + 1, r + 1), ctr + Vector2(r + 1, r + 1))
		for j in range(rc.position.y, rc.end.y):
			for i in range(rc.position.x, rc.end.x):
				var d := Vector2(L.MAP_MIN.x + i * SPACING, L.MAP_MIN.y + j * SPACING).distance_to(ctr)
				if d < r:
					var idx := j * _w + i
					_h[idx] = maxf(_h[idx], lerpf(_h[idx], float(rs[3]), smoothstep(0.0, 0.6, r - d)))
					_win_v[idx] = 3.0


# ------------------------------------------------------------------ hồ

## Số hồ của ô (x, z) trong lưới hồ (255 = ngoài)
func lake_at(x: float, z: float) -> int:
	var i := int(floor((x - L.MAP_MIN.x) / L.LAKE_CELL))
	var j := int(floor((z - L.MAP_MIN.y) / L.LAKE_CELL))
	if i < 0 or j < 0 or i >= _lw or j >= _ld:
		return 255
	return _lake[j * _lw + i]


func _lake_max(id: int) -> float:
	var lv: Array = L.LAKES[id][1]
	return float(lv.max())


func _build_lake_ids() -> void:
	_lw = int(ceil((L.MAP_MAX.x - L.MAP_MIN.x) / L.LAKE_CELL))
	_ld = int(ceil((L.MAP_MAX.y - L.MAP_MIN.y) / L.LAKE_CELL))
	_lake = PackedByteArray()
	_lake.resize(_lw * _ld)
	for j in _ld:
		for i in _lw:
			var p := Vector2(L.MAP_MIN.x + (i + 0.5) * L.LAKE_CELL, L.MAP_MIN.y + (j + 0.5) * L.LAKE_CELL)
			var best := 0
			var bd := INF
			for k in L.LAKES.size():
				var lk: Array = L.LAKES[k]
				if float(lk[5]) <= 0.0:
					continue
				var c := Vector2(lk[3], lk[4])
				var q := Vector2((p.x - c.x) / float(lk[5]), (p.y - c.y) / float(lk[6])).length()
				var d := (q - 1.0) * sqrt(float(lk[5]) * float(lk[6]))
				if d < bd:
					bd = d
					best = k
			for pt in L.LAKE_PAINT:
				var inside := false
				if pt[1] == "rect":
					inside = p.x >= float(pt[2]) and p.x <= float(pt[4]) and p.y >= float(pt[3]) and p.y <= float(pt[5])
				else:
					inside = Vector2((p.x - float(pt[2])) / float(pt[4]), (p.y - float(pt[3])) / float(pt[5])).length() < 1.0
				if inside:
					best = int(pt[0])
			_lake[j * _lw + i] = best


## Cửa đập: tọa độ cố định hoặc "auto" = chỗ tuyến thuyền đầu tiên sang hồ khác
func _compute_gates() -> void:
	_gates.clear()
	for g in L.GATES:
		if str(g[1]) == "auto":
			var pts: Array = L.FERRIES[0][3]
			var lid0 := lake_at(pts[0][0], pts[0][1])
			var found := false
			for q in range(pts.size() - 1):
				var a := Vector2(pts[q][0], pts[q][1])
				var b := Vector2(pts[q + 1][0], pts[q + 1][1])
				var n := int(a.distance_to(b))
				for s in n:
					var p := a.lerp(b, float(s) / n)
					if lake_at(p.x, p.y) != lid0:
						var dir := (b - a).normalized()
						_gates.append([g[0], p, float(g[3]), atan2(dir.x, dir.y), float(g[5]) if g.size() > 5 else 0.0])
						found = true
						break
				if found:
					break
		else:
			_gates.append([g[0], Vector2(g[1], g[2]), float(g[3]), PI * 0.5 if bool(g[4]) else 0.0, float(g[5]) if g.size() > 5 else 0.0])


func _in_gate(p: Vector2) -> bool:
	for g in _gates:
		if (g[1] as Vector2).distance_to(p) < float(g[2]) * 0.5 + 1.2:
			return true
	return false


func _water_material() -> ShaderMaterial:
	var m: ShaderMaterial = (load("res://assets/materials/flow_water_material.tres") as ShaderMaterial).duplicate()
	m.set_shader_parameter(&"color_shallow", Color(0.36, 0.42, 0.26))
	m.set_shader_parameter(&"color_mid", Color(0.24, 0.31, 0.2))
	m.set_shader_parameter(&"color_deep", Color(0.13, 0.19, 0.14))
	m.set_shader_parameter(&"color_light", Color(0.55, 0.62, 0.42))
	m.set_shader_parameter(&"color_foam", Color(0.7, 0.72, 0.58))
	m.set_shader_parameter(&"color_sky", Color(0.5, 0.56, 0.48))
	m.set_shader_parameter(&"clarity", 0.15)
	m.set_shader_parameter(&"streak_amount", 0.22)
	m.set_shader_parameter(&"meander", 0.9)
	m.set_shader_parameter(&"foam_depth", 0.04)
	m.set_shader_parameter(&"depth_scale", 1.2)
	m.set_shader_parameter(&"flow_speed", 0.25)
	# bọt theo ảnh bọt nước (assets/textures/swamp/water_foam.png) – dải bọt loang sát bờ
	m.set_shader_parameter(&"foam_tex", load("res://assets/textures/swamp/water_foam.png"))
	m.set_shader_parameter(&"foam_tex_shore", 0.5)
	m.set_shader_parameter(&"foam_tex_band", 7.0)
	m.set_shader_parameter(&"foam_tex_scale", 0.2)
	return m


## Bản đồ hồ + mỗi hồ: mặt nước, KillZone (tắt dò), bộ điều khiển mực nước
func _build_lakes() -> void:
	var wg := _group(_root, "Water")
	# đáy bùn NGOÀI khung địa hình (khung viền 4 tấm) – không phủ trong bản đồ: tấm phẳng ở y −1,65 phủ cả bản đồ sẽ che
	# mọi thứ thấp hơn nó (hố chạy lũ đáy −9,5 ở ③)
	var bed := Node3D.new()
	bed.name = "OuterBed"
	_add(wg, bed)
	var bm := StandardMaterial3D.new()
	bm.albedo_color = Color(0.17, 0.16, 0.1)
	bm.roughness = 1.0
	var mn := L.MAP_MIN + Vector2(1, 1)
	var mx := L.MAP_MAX - Vector2(1, 1)
	var m := 200.0
	for r in [Rect2(mn.x - m, mn.y - m, mx.x - mn.x + 2 * m, m), Rect2(mn.x - m, mx.y, mx.x - mn.x + 2 * m, m),
			Rect2(mn.x - m, mn.y, m, mx.y - mn.y), Rect2(mx.x, mn.y, m, mx.y - mn.y)]:
		var mi := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = r.size
		mi.mesh = pm
		mi.material_override = bm
		mi.position = Vector3(r.get_center().x, 0, r.get_center().y)
		bed.add_child(mi)
		mi.owner = _root
	bed.position = Vector3(0, L.BED_Y - 0.05, 0)
	_lake_map = Node3D.new()
	_lake_map.name = "LakeMap"
	_lake_map.set_script(load("res://components/swamp/swamp_lake_map.gd"))
	_lake_map.set("origin", L.MAP_MIN)
	_lake_map.set("cell", L.LAKE_CELL)
	_lake_map.set("width", _lw)
	_lake_map.set("depth", _ld)
	_lake_map.set("ids", _lake)
	_add(_gp, _lake_map)
	var lg := _group(_gp, "Lakes")
	var wmat := _water_material()
	# hồ chạy lũ ③: nước lũ đục, sáng hơn, nhiều bọt + vệt chảy – khác hẳn đáy hố khô
	var flood_mat := _water_material()
	flood_mat.set_shader_parameter(&"color_shallow", Color(0.56, 0.5, 0.33))
	flood_mat.set_shader_parameter(&"color_mid", Color(0.45, 0.4, 0.26))
	flood_mat.set_shader_parameter(&"color_deep", Color(0.31, 0.28, 0.18))
	flood_mat.set_shader_parameter(&"color_light", Color(0.82, 0.78, 0.6))
	flood_mat.set_shader_parameter(&"color_foam", Color(0.94, 0.92, 0.84))
	flood_mat.set_shader_parameter(&"clarity", 0.0)
	flood_mat.set_shader_parameter(&"streak_amount", 0.55)
	flood_mat.set_shader_parameter(&"foam_depth", 0.3)
	flood_mat.set_shader_parameter(&"flow_speed", 1.0)
	flood_mat.set_shader_parameter(&"emission_strength", 0.38)
	flood_mat.set_shader_parameter(&"foam_tex_shore", 0.9)
	flood_mat.set_shader_parameter(&"foam_tex_open", 0.22)
	flood_mat.set_shader_parameter(&"foam_tex_band", 6.0)   # hố khuất nắng: nước lũ vẫn sáng, nổi trên đáy đất
	var ctrl_paths: Array[NodePath] = []
	_ctrls.clear()
	for k in L.LAKES.size():
		var lk: Array = L.LAKES[k]
		var lv: Array = lk[1]
		var y0 := float(lv[int(lk[2])])
		var mesh := MeshInstance3D.new()
		mesh.name = "Water_" + str(lk[0])
		mesh.set_script(load("res://components/swamp/lake_water_mesh.gd"))
		mesh.set("lake_id", k)
		mesh.set("water_material", flood_mat if str(lk[0]) == "Ho_LongHo" else wmat)
		mesh.position.y = y0
		_add(wg, mesh)
		mesh.set("lake_map", mesh.get_path_to(_lake_map))
		var kz := Area3D.new()
		kz.name = "Kill_" + str(lk[0])
		kz.set_script(load("res://components/kill_zone.gd"))
		kz.collision_layer = 0
		kz.collision_mask = 0
		kz.monitoring = false
		kz.position = Vector3(0, -200, 0)
		_add(lg, kz)
		var c := Node3D.new()
		c.name = str(lk[0])
		c.set_script(load("res://components/swamp/swamp_water_level.gd"))
		c.set("levels", lv.duplicate())
		c.set("index", int(lk[2]))
		c.set("lake_id", k)
		_add(lg, c)
		c.set("terrain", c.get_path_to(_terrain))
		c.set("water", c.get_path_to(mesh))
		c.set("kill", c.get_path_to(kz))
		_ctrls.append(c)
		_nodes[str(lk[0])] = c
		ctrl_paths.append(_lake_map.get_path_to(c))
	_lake_map.set("controllers", ctrl_paths)


## Đập đá dọc ranh giới hai hồ ở chỗ nước của một hồ có thể tràn sang nền hồ kia; hở ở cửa đập
func _build_dams() -> void:
	var g := _group(_gp, "Dams")
	var body := StaticBody3D.new()
	body.name = "DamWalls"
	_add(g, body)
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color(0.42, 0.42, 0.36)
	var tex := load("res://assets/textures/cliff_rock.png") as Texture2D
	if tex:
		stone.albedo_texture = tex
		stone.uv1_triplanar = true
		stone.uv1_scale = Vector3.ONE * 0.3
	var c := L.LAKE_CELL
	# cạnh đứng (giữa ô i và i+1) → tường chạy theo z; cạnh ngang (giữa j và j+1) → theo x
	for axis in 2:
		var runs := {}   # khóa vị trí đường ranh → [đầu, cuối, cao]
		var outer := _lw if axis == 0 else _ld
		var inner := _ld if axis == 0 else _lw
		for a in outer - 1:
			var start := -1
			var top := 0.0
			for b in inner + 1:
				var need := -INF
				if b < inner:
					var i0 := a if axis == 0 else b
					var j0 := b if axis == 0 else a
					var i1 := i0 + (1 if axis == 0 else 0)
					var j1 := j0 + (0 if axis == 0 else 1)
					var ia: int = _lake[j0 * _lw + i0]
					var ib: int = _lake[j1 * _lw + i1]
					if ia != ib and ia < L.LAKES.size() and ib < L.LAKES.size():
						var pa := Vector2(L.MAP_MIN.x + (i0 + 0.5) * c, L.MAP_MIN.y + (j0 + 0.5) * c)
						var pb := Vector2(L.MAP_MIN.x + (i1 + 0.5) * c, L.MAP_MIN.y + (j1 + 0.5) * c)
						var ha := height_at(pa.x, pa.y)
						var hb := height_at(pb.x, pb.y)
						var ma := _lake_max(ia)
						var mb := _lake_max(ib)
						var mid := (pa + pb) * 0.5
						if ((ha < ma and hb < ma) or (hb < mb and ha < mb)) and not _in_gate(mid):
							need = maxf(ma, mb) + 1.2
				if need > -INF:
					if start < 0:
						start = b
						top = need
					top = maxf(top, need)
				elif start >= 0:
					_dam_run(body, stone, axis, a, start, b, top)
					start = -1


func _dam_run(body: StaticBody3D, mat: Material, axis: int, a: int, b0: int, b1: int, top: float) -> void:
	var c := L.LAKE_CELL
	var bottom := L.BED_Y - 0.6
	var h := top - bottom
	var len := (b1 - b0) * c
	var pos: Vector3
	var size: Vector3
	if axis == 0:
		pos = Vector3(L.MAP_MIN.x + (a + 1) * c, bottom + h * 0.5, L.MAP_MIN.y + b0 * c + len * 0.5)
		size = Vector3(1.4, h, len + 1.4)
	else:
		pos = Vector3(L.MAP_MIN.x + b0 * c + len * 0.5, bottom + h * 0.5, L.MAP_MIN.y + (a + 1) * c)
		size = Vector3(len + 1.4, h, 1.4)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	body.add_child(mi)
	mi.owner = _root
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.position = pos
	body.add_child(cs)
	cs.owner = _root
	_spots.append([Vector2(pos.x, pos.z), maxf(size.x, size.z) * 0.5 + 2.0])


# ------------------------------------------------------------------ checkpoint + trạm

func _build_checkpoints() -> void:
	_group(_gp, "Checkpoints")
	var i := 1
	for c in L.CHECKPOINTS:
		var y: float = float(c[2]) if c.size() > 2 else height_at(c[0], c[1])
		_make_checkpoint("Checkpoint_%02d" % i, c[0], c[1], y)
		i += 1


func _lever(parent: Node, nm: String, pos: Vector3, dir: int, ctrl: Node) -> StaticBody3D:
	var n := StaticBody3D.new()
	n.name = nm
	n.set_script(load("res://components/swamp/water_lever.gd"))
	n.set("dir", dir)
	n.position = pos
	_add(parent, n)
	n.set("ctrl", n.get_path_to(ctrl))
	_nodes[nm] = n
	_spots.append([Vector2(pos.x, pos.z), 2.5])
	return n


func _build_trams() -> void:
	var g := _group(_gp, "Trams")
	for t in L.TRAMS:
		var x := float(t[1])
		var z := float(t[2])
		var cp := _make_checkpoint("Tram_" + str(t[0]), x, z, _floor_y(x, z))
		_spots.append([Vector2(x, z), 5.0])
		if int(t[3]) < 0:
			continue
		# trụ điều thủy (WaterPillar – 1 công trình, 2 cần: ▼ hạ bên tây, ▲ dâng bên đông) đứng CẠNH checkpoint (lệch
		# đông 6 m, lùi bắc 3,5 m – không nấp sau cột sáng checkpoint); mặt đất = điểm cao nhất dưới bệ (bệ có chân đá
		# chìm 0,5 m che chỗ đất trũng)
		var px := x + 6.0
		var pz := z - 3.5
		var py := -100.0
		for ox: float in [-2.2, 0.0, 2.2]:
			for oz: float in [-1.2, 0.0, 1.2]:
				py = maxf(py, _floor_y(px + ox, pz + oz))
		var pil := Node3D.new()
		pil.name = "Pillar_" + str(t[0])
		pil.set_script(load("res://components/swamp/water_pillar.gd"))
		pil.position = Vector3(px, py, pz)
		_add(g, pil)
		pil.set("ctrl", pil.get_path_to(_ctrls[int(t[3])]))
		pil.set("has_up", str(t[4]) != "down")
		_spots.append([Vector2(px, pz), 4.5])
		for d in ([-1] if str(t[4]) == "down" else [-1, 1]):
			var off := WaterPillar.LEVER_OFFSET
			var lv := _lever(g, "Lever_%s_%s" % [t[0], "Ha" if d < 0 else "Dang"], Vector3(px + off.x * d, py, pz + off.z), d, _ctrls[int(t[3])])
			lv.set("look", "pillar")
			lv.set("pillar", lv.get_path_to(pil))
			lv.set("locked", true)
			lv.set("station", lv.get_path_to(cp))


# ------------------------------------------------------------------ nhà sàn, cầu tàu

func _build_props() -> void:
	var g := _group(_gp, "Props")
	_group(_gp, "Puzzles")
	for h in L.HOUSES:
		var hs := StaticBody3D.new()
		hs.name = h[0]
		hs.set_script(load("res://components/swamp/stilt_house.gd"))
		hs.set("size", Vector2(h[3], h[4]))
		hs.set("hut", bool(h[6]))
		hs.set("plank_deck", not bool(h[6]))
		if h.size() > 8:
			hs.set("model", load("res://assets/models/swamp/props/%s.tscn" % h[8]))
			hs.set("room_depth", float(h[9]))
		hs.position = Vector3(h[1], float(h[5]), h[2])
		hs.rotation.y = deg_to_rad(float(h[7]))
		# gờ gỗ men vách lòng hồ: cột ngắn (giá đỡ) – cột chạm đáy sẽ thành lồng kẹt người chơi dưới gờ
		hs.set("post_depth", 0.5 if str(h[0]).begins_with("Ledge_") else maxf(0.6, float(h[5]) - minf(L.BED_Y, height_at(h[1], h[2])) + 0.5))
		_add(g, hs)
		_nodes[h[0]] = hs
		_spots.append([Vector2(h[1], h[2]), maxf(float(h[3]), float(h[4])) * 0.5 + 2.0])
	for dk in L.DOCKS:
		var dock := StaticBody3D.new()
		dock.name = dk[0]
		dock.set_script(load("res://components/swamp/swamp_bridge.gd"))
		dock.set("kind", 1)
		dock.set("width", float(dk[4]))
		dock.set("land_a", 2.0)
		dock.set("land_b", 0.0)
		dock.set("a", Vector3(dk[1][0], dk[3], dk[1][1]))
		dock.set("b", Vector3(dk[2][0], dk[3], dk[2][1]))
		_add(g, dock)
		_spots.append([(Vector2(dk[1][0], dk[1][1]) + Vector2(dk[2][0], dk[2][1])) * 0.5, Vector2(dk[1][0], dk[1][1]).distance_to(Vector2(dk[2][0], dk[2][1])) * 0.5 + 3.0])


## Mặt đứng tại (x, z): sàn nhà sàn nếu nằm trên sàn, không thì địa hình
func _floor_y(x: float, z: float) -> float:
	for h in L.HOUSES:
		if absf(x - float(h[1])) < float(h[3]) * 0.5 and absf(z - float(h[2])) < float(h[4]) * 0.5:
			return float(h[5])
	return height_at(x, z)


# ------------------------------------------------------------------ vật nổi

## Mực nước hồ ① lúc vào map (trận bè nằm trên hồ này)
func _raft_water() -> float:
	var lid := lake_at(L.RAFT_START[0], L.RAFT_START[1])
	return float(L.LAKES[lid][1][int(L.LAKES[lid][2])])


## Trận bè mở màn (`Gameplay/RaftStage`, y = mực nước – `RaftLanding` giữ nổi theo hồ): bè + 3 chỗ nấp ếch + cảnh hai
## bờ trôi + KillCountEncounter; `Gameplay/RaftLanding` ở chỗ cập bến (sàn cập bè của bến gỗ `Props/RaftPier`).
func _build_raft() -> void:
	var wy := _raft_water()
	var st := Node3D.new()
	st.name = "RaftStage"
	st.position = Vector3(L.RAFT_START[0], wy, L.RAFT_START[1])
	_add(_gp, st)
	var raft := AnimatableBody3D.new()
	raft.name = "Raft"
	raft.set_script(load("res://components/swamp/swamp_raft.gd"))
	raft.set("size", L.RAFT_SIZE)
	raft.set("deck_y", L.RAFT_DECK)
	_add(st, raft)
	var perch_nodes: Array[Node3D] = []
	var clear := PackedVector3Array()
	for pc in L.RAFT_PERCHES:
		var pr := StaticBody3D.new()
		pr.name = "Perch_%s" % ["Log", "Reeds", "Wreck"][int(pc[2])]
		pr.set_script(load("res://components/swamp/swamp_perch.gd"))
		pr.set("kind", int(pc[2]))
		pr.set("top_y", L.RAFT_DECK)   # ếch đứng ngang tầm Foxy trên bè → đạn Súng (quét quanh độ cao Foxy) trúng được
		pr.position = Vector3(pc[0], 0, pc[1])
		_add(st, pr)
		perch_nodes.append(pr)
		clear.append(Vector3(pc[0], 0, pc[1]))
	var drift := Node3D.new()
	drift.name = "Drift"
	drift.set_script(load("res://components/swamp/swamp_drift.gd"))
	drift.set("span", 70.0)   # gò bờ chỉ quấn vòng trong z 387–457 – không lấn tới các đảo
	drift.set("keep_clear", clear)
	_add(st, drift)
	# bến gỗ: cầu ván trên cọc từ bãi A → cầu dốc → sàn cập bè sát mặt nước
	var pier := StaticBody3D.new()
	pier.name = "RaftPier"
	pier.set_script(load("res://components/swamp/raft_pier.gd"))
	pier.position = Vector3(L.RAFT_PIER[0], L.RAFT_PIER[2], L.RAFT_PIER[1])
	pier.set("drop", float(L.RAFT_PIER[2]) - (wy + L.RAFT_DECK + 0.1))
	_add(_gp.get_node("Props"), pier)
	_nodes["RaftPier"] = pier
	var land := Node3D.new()
	land.name = "RaftLanding"
	land.set_script(load("res://components/swamp/raft_landing.gd"))
	land.position = Vector3(L.RAFT_DOCK[0], wy, L.RAFT_DOCK[1])
	land.set("land_point", Vector3(L.RAFT_LAND[0], height_at(L.RAFT_LAND[0], L.RAFT_LAND[1]), L.RAFT_LAND[1]))
	_add(_gp, land)
	land.set("raft", land.get_path_to(raft))
	land.set("stage", land.get_path_to(st))
	var enc := Node3D.new()
	enc.name = "RaftEncounter"
	enc.set_script(load("res://components/kill_count_encounter.gd"))
	_add(st, enc)
	var perch_paths: Array[NodePath] = []
	for pr in perch_nodes:
		perch_paths.append(enc.get_path_to(pr))
	enc.set("frog_perches", perch_paths)
	enc.set("drift", enc.get_path_to(drift))
	enc.set("dock", enc.get_path_to(land))
	enc.set("raft", enc.get_path_to(raft))
	enc.set("intro_look", Vector3(L.RAFT_START[0], wy, L.RAFT_START[1] - 30.0))
	var wp := PackedVector3Array()
	var lp := PackedVector3Array()
	var hx := L.RAFT_SIZE.x * 0.5
	var hz := L.RAFT_SIZE.y * 0.5
	for z in [-4.0, 0.0, 4.0]:
		for s in [-1, 1]:
			wp.append(Vector3(s * (hx + 1.2), -0.3, z))
			lp.append(Vector3(s * (hx - 1.2), L.RAFT_DECK + 0.1, z))
	for x in [-3.5, 3.5]:
		for s in [-1, 1]:
			wp.append(Vector3(x, -0.3, s * (hz + 1.2)))
			lp.append(Vector3(x, L.RAFT_DECK + 0.1, s * (hz - 1.2)))
	enc.set("water_points", wp)
	enc.set("land_points", lp)
	_nodes["RaftStage"] = st
	# không trang trí trên đường bè chạy vào bến + quanh cầu ván / dốc bùn
	var z0 := float(L.RAFT_PIER[1]) - 2.0
	while z0 <= float(L.RAFT_START[1]) + 8.0:
		_spots.append([Vector2(L.RAFT_START[0], z0), 10.0])
		z0 += 6.0


func _float_node(nm: String, kind: String, pos: Vector3, yaw_deg: float) -> AnimatableBody3D:
	var n := AnimatableBody3D.new()
	n.name = nm
	n.set_script(load("res://components/swamp/floating_prop.gd"))
	n.set("kind", kind)
	var lid := lake_at(pos.x, pos.z)
	var y0 := float(L.LAKES[lid][1][int(L.LAKES[lid][2])]) if lid < L.LAKES.size() else 0.0
	n.position = Vector3(pos.x, y0 + 0.3, pos.z)
	n.rotation.y = deg_to_rad(yaw_deg)
	return n


func _link_float(n: Node) -> void:
	n.set("terrain", n.get_path_to(_terrain))


func _build_floats() -> void:
	var g := _group(_gp, "Floating")
	for f in L.FERRIES:
		var pts := PackedVector2Array()
		for q in f[3]:
			pts.append(Vector2(q[0], q[1]))
		var n := _float_node(f[0], f[1], Vector3(pts[0].x, 0, pts[0].y), float(f[2]))
		n.set("deck", 0.45)
		n.set("route", pts)
		n.set("route_mode", "ferry")
		n.set("route_speed", 3.0)
		n.set("min_float_y", float(f[4]))
		if f[1] == "boat":
			n.set("wreck_tilt", 0.1)
			n.set("wreck_sink", 0.38)
			_boat = n
		_add(g, n)
		_link_float(n)
		_nodes[f[0]] = n
		for q in range(pts.size() - 1):
			for t in 6:
				_spots.append([pts[q].lerp(pts[q + 1], t / 6.0), 7.0])
	for p in L.PONTOONS:
		var n := _float_node(p[0], "pontoon", Vector3(p[1], 0, p[2]), 0.0)
		n.set("deck", 0.45)
		n.set("min_float_y", float(p[3]))
		n.set("max_float_y", float(p[4]))
		_add(g, n)
		_link_float(n)
		_nodes[p[0]] = n
		_spots.append([Vector2(p[1], p[2]), 6.0])
	# ③ → ④ lá sen trôi qua lại (mỗi hàng các lá đi cùng nhịp, cách nhau `gap` m; 2 hàng ngược chiều) – luôn hiện
	var r := 0
	for row in L.LILY_ROWS:
		r += 1
		var z := float(row[0])
		var nl := int(row[5])
		var gap := float(row[6])
		var span := float(row[2]) - float(row[1]) - gap * (nl - 1)
		for k in nl:
			var xa := float(row[1]) + gap * k
			var a := Vector2(xa, z)
			var b := Vector2(xa + span, z)
			if int(row[4]) < 0:
				var t := a
				a = b
				b = t
			var n := _float_node("Pad_%d_%d" % [r, k + 1], "lily", Vector3(a.x, 0, a.y), 0.0)
			# trong editor đặt sẵn ở mực Cao của hồ (lúc người chơi tới đây hồ ③ đã lên Cao) – không nằm vùi dưới đáy
			var lid := lake_at(a.x, a.y)
			if lid < L.LAKES.size():
				n.position.y = float((L.LAKES[lid][1] as Array).max()) + 0.3
			n.set("deck", 0.45)
			n.set("route", PackedVector2Array([a, b]))
			n.set("route_mode", "pingpong")
			n.set("route_speed", float(row[3]))
			n.set("pingpong_pause", 0.7)
			_add(g, n)
			_link_float(n)
			_nodes[n.name] = n
		for gx in range(int(row[1]), int(row[2]) + 1, 4):
			_spots.append([Vector2(gx, z), 3.0])


# ------------------------------------------------------------------ câu đố

func _build_puzzles() -> void:
	var pz := _gp.get_node("Puzzles") as Node3D
	# ② cửa xả vành chảo bùn: cần ▼ ở trạm Bãi Bùn không hạ được xuống Thấp tới khi thông đủ
	var ds := Node3D.new()
	ds.name = "DrainSet"
	ds.set_script(load("res://components/swamp/drain_set.gd"))
	var dr: Array = L.DRAIN_RING
	ds.position = Vector3(dr[0], 0, dr[1])
	_add(pz, ds)
	_nodes["DrainSet"] = ds
	for d in L.DRAINS:
		# gốc = mặt miệng cống ngang mực Vừa (`_apply_drain_berms`), +z cục bộ hướng ra ngoài chảo (vào lòng cống)
		var info: Array = _drains[d[0]]
		var db := StaticBody3D.new()
		db.name = d[0]
		db.set_script(load("res://components/swamp/drain_debris.gd"))
		db.position = (info[0] as Vector3) - ds.position
		db.rotation.y = float(info[1])
		db.set("culvert_scale", DRAIN_CULVERT_SCALE)
		var ob := Basis(Vector3.UP, float(info[1])).inverse()
		if (info[2] as Vector3).is_finite():
			db.set("outlet", ob * ((info[2] as Vector3) - (info[0] as Vector3)))
		db.set("outlet_floor", float(info[3]) - (info[0] as Vector3).y)
		ds.add_child(db)
		db.owner = _root
	var lv_ha: Node = _nodes.get("Lever_BaiBun_Ha")
	if lv_ha:
		lv_ha.set("block_level", 0)
		lv_ha.set("block_source", lv_ha.get_path_to(ds))
	# ② → ③ trụ đá giữa cầu phao (cần ▲ hồ ③)
	var lake3: Node = _ctrls[2]
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color(0.46, 0.47, 0.42)
	var tex := load("res://assets/textures/cliff_rock.png") as Texture2D
	if tex:
		stone.albedo_texture = tex
		stone.uv1_triplanar = true
		stone.uv1_scale = Vector3.ONE * 0.4
	for p in L.PILLARS:
		var pil := StaticBody3D.new()
		pil.name = p[0]
		var top := float(p[3])
		var h := top - L.BED_Y
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(1.8, h, 2.6)
		cs.shape = bs
		cs.position.y = -h * 0.5
		pil.add_child(cs)
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = bs.size
		mi.mesh = bm
		mi.material_override = stone
		mi.position.y = -h * 0.5
		pil.add_child(mi)
		pil.position = Vector3(p[1], top, p[2])
		_add(pz, pil)
		var lv := _lever(pz, "Lever_" + str(p[0]), Vector3(p[1], top, p[2]), 1, lake3)
		lv.set("locked", false)
		lv.set("hit_height", float(p[4]))


func _build_pickups() -> void:
	var g := _gp.get_node("Props")
	for pk in L.PICKUPS:
		var gear := Area3D.new()
		gear.name = pk[0]
		gear.set_script(load("res://components/swamp/gauge_gear.gd"))
		gear.set("message", pk[6])
		gear.set("look", pk[5])
		if pk[0] == "Seal_2":
			gear.set("persist", false)   # nhặt Ấn 2 = khởi động chạy lũ (xem GaugeGear.persist)
		if float(pk[1]) < 0.0:
			gear.position = Vector3(0, 0.0, -0.8)
			_add(_boat, gear)
		else:
			var y: float = float(pk[3]) if float(pk[3]) >= 0.0 else _floor_y(pk[1], pk[2])
			gear.position = Vector3(pk[1], y, pk[2])
			_add(g, gear)
		if str(pk[4]) != "":
			gear.set("gauge", gear.get_path_to(_nodes[pk[4]]) if _nodes.has(pk[4]) else NodePath())
		_nodes[pk[0]] = gear
		_spots.append([Vector2(pk[1], pk[2]), 2.5])


# ------------------------------------------------------------------ quái

func _enemy(parent: Node3D, kind: String, pos: Vector3) -> Node3D:
	var e: Node3D = (load(ENEMY[kind]) as Script).new()
	e.name = "%s_%d" % [kind.capitalize(), parent.get_child_count() + 1]
	e.set("start_active", false)
	# KHÔNG thêm node "Visual" chứa model: ForestEnemy tự nạp model (có animation) lúc _ready (trong editor cũng tự
	# dựng hình) – thêm nữa thì mỗi quái có 2 model chồng nhau (một bản đứng im không xoay) → trông dính lẹo
	e.position = pos - parent.position
	parent.add_child(e)
	e.owner = _root
	return e


func _build_waves() -> void:
	var g := _group(_gp, "Waves")
	for wv in L.WAVES:
		var w := Node3D.new()
		w.name = wv[0]
		w.set_script(load("res://components/swamp/enemy_wave.gd"))
		w.position = Vector3(wv[3], float(wv[6]) if wv.size() > 6 else 0.0, wv[4])
		_add(g, w)
		_nodes[wv[0]] = w
		_spots.append([Vector2(wv[3], wv[4]), 22.0])
		var trig: String = wv[1]
		w.set("trigger", trig)
		if L.WAVE_PACE.has(wv[0]):
			var pace: Array = L.WAVE_PACE[wv[0]]
			w.set("first_batch", int(pace[0]))
			w.set("spawn_gap", float(pace[1]))
			w.set("max_alive", int(pace[2]))
		var water_y := 0.0
		match trig:
			"near":
				w.set("radius", float(wv[2]))
				var lid := lake_at(wv[3], wv[4])
				water_y = float(L.LAKES[lid][1][int(L.LAKES[lid][2])])
			"level":
				w.set("ctrl", w.get_path_to(_ctrls[int(wv[2][0])]))
				w.set("level", int(wv[2][1]))
				w.set("level_or_below", wv[0] in L.WAVE_LEVEL_OR_BELOW)
				water_y = float(L.LAKES[int(wv[2][0])][1][int(wv[2][1])])
			"hp_below", "source":
				# nguồn dựng sau (FloodRun) thì `_build_flood` gán lại
				if _nodes.has(wv[2][0]):
					w.set("source", w.get_path_to(_nodes[wv[2][0]]))
				w.set("ratio", float(wv[2][1]))
		for en in wv[5]:
			var x := float(en[1])
			var z := float(en[2])
			var y := _floor_y(x, z)
			if en[0] == "frog":
				y = maxf(y, water_y)
			var e := _enemy(w, en[0], Vector3(x, y + 0.05, z))
			if str(en[0]).begins_with("fly"):
				e.set("track_player_height", true)
				e.set("detect_radius", 40.0)
				e.set("leash_radius", 60.0)
			if en[0] == "croc":
				e.name = "MudCroc_%d" % w.get_child_count()
				e.set("always_up", true)
				_nodes[str(e.name)] = e
			if en.size() > 4:
				e.set_meta("emerge_from", Vector3(en[3], water_y, en[4]))
			_spots.append([Vector2(x, z), 2.0])


## Đồ nhặt chỉ hiện khi quái giữ nó chết (`REVEAL`): quái theo tên node, hoặc đợt quái → quái đầu tiên của đợt
func _build_reveals() -> void:
	for r in L.REVEAL:
		var gear: Node = _nodes.get(r[0])
		var src: Node = _nodes.get(r[1])
		if gear == null or src == null:
			push_warning("REVEAL thiếu %s / %s" % [r[0], r[1]])
			continue
		if not src.has_signal("died"):
			for ch in src.get_children():
				if ch.has_signal("died"):
					src = ch
					break
		gear.set("reveal_on", gear.get_path_to(src))
		gear.set("reveal_offset", Vector3(float(r[2]), 0, 0))


## ③ chạy lũ: lối xuống men vách đông (dốc – chiếu nghỉ 1 đợt 1 – dốc – chiếu nghỉ 2 đợt 2 – khe sườn đá) xuống đáy →
## ụ rễ giữ Ấn 2 (đợt Golem) → nhổ Ấn: ụ rễ héo, thác bị đập rễ chặn trên vách bắc đổ xuống, khe sườn đá sạt lở bịt lối
## cũ, đá thờ đáy hố thành điểm hồi sinh → leo gờ vách tây → cầu mục → cột → vách đông → vách bắc → thoát lên mép bắc
## (rễ chắn chỗ thoát bật ra khi lũ). Mép hố + hẻm có hàng rễ chống đước (chắn thật, không tường vô hình).
func _build_flood() -> void:
	var pz := _gp.get_node("Puzzles") as Node3D
	# đập rễ + ụ rễ: cùng vỏ cây sơn tay với rừng đước (tools/mangrove_builder.gd)
	var rm := StandardMaterial3D.new()
	rm.albedo_color = Color(0.72, 0.66, 0.56)
	var bark := load("res://assets/textures/tree_bark_painted.png") as Texture2D
	if bark:
		rm.albedo_texture = bark
		rm.uv1_triplanar = true
		rm.uv1_world_triplanar = true
		rm.uv1_scale = Vector3(0.6, 0.4, 0.6)
	# đập rễ bện ngang lòng suối (vỡ, rơi xuống)
	var dam := Node3D.new()
	dam.name = "RootDam"
	dam.position = Vector3(L.ROOT_DAM[0], float(L.ROOT_DAM[2]), L.ROOT_DAM[1])
	dam.rotation.y = deg_to_rad(float(L.ROOT_DAM[3]))
	_add(pz, dam)
	# bó rễ xoắn đan chéo (tools/mangrove_builder.gd → root_dam.tscn), cùng vỏ cây với rừng đước
	_add(dam, (load("res://assets/models/swamp/mangrove/root_dam.tscn") as PackedScene).instantiate())
	# va chạm chắn chỗ đập luôn còn (lòng suối phía bắc không phải lối đi – rễ chắn hai bên)
	var dw := StaticBody3D.new()
	dw.name = "DamWall"
	_add(pz, dw)
	var dcs := CollisionShape3D.new()
	var dbs := BoxShape3D.new()
	dbs.size = Vector3(6.4, 5.0, 1.2)
	dcs.shape = dbs
	dcs.position = Vector3(L.ROOT_DAM[0], float(L.ROOT_DAM[2]) + 1.5, L.ROOT_DAM[1])
	_add(dw, dcs)
	# ụ rễ giữ Ấn 2 + gân rễ chạy lên dốc tới đập (héo theo khi nhổ Ấn)
	var mound := Node3D.new()
	mound.name = "SealMound"
	var mx := float(L.SEAL_MOUND[0])
	var mz := float(L.SEAL_MOUND[1])
	var my := height_at(mx, mz)
	mound.position = Vector3(mx, my, mz)
	_add(pz, mound)
	# lồng rễ xoắn ôm Ấn (tools/mangrove_builder.gd → root_mound.tscn) + gân rễ xoắn bò tới chân thác; vật liệu riêng
	# (FloodRun làm héo: đổi màu vật liệu của mọi MeshInstance trong ụ)
	var mm := (load("res://assets/models/swamp/mangrove/mangrove_bark.tres") as StandardMaterial3D).duplicate() as StandardMaterial3D
	var mound_vis: Node3D = (load("res://assets/models/swamp/mangrove/root_mound.tscn") as PackedScene).instantiate()
	# ép thấp thành gốc rễ bò sát đất quanh hàng rào dây gỗ (SealCage) – hàng rào là phần nhìn thấy ôm Ấn
	mound_vis.scale = Vector3(1.3, 0.38, 1.3)
	_add(mound, mound_vis)
	for mi in mound_vis.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_override = mm
	var veins := [Vector3(mx, my, mz), Vector3(L.ROOT_DAM[0] + 0.6, -9.45, 196.0), Vector3(L.ROOT_DAM[0], -9.45, 192.0)]
	var vst := SurfaceTool.new()
	vst.begin(Mesh.PRIMITIVE_TRIANGLES)
	MangroveBuilder._lobes = 0.2
	MangroveBuilder._twist = 2.0
	for k in range(1, veins.size()):
		var va: Vector3 = veins[k - 1] - mound.position
		var vb: Vector3 = veins[k] - mound.position
		var dir := (vb - va).normalized()
		var side := dir.cross(Vector3.UP)
		for sd in [-0.45, 0.45]:
			var o: Vector3 = side * float(sd)
			var path := MangroveBuilder._bez(va + o + dir * 1.6, va.lerp(vb, 0.33) + o * 1.3 + Vector3(0, 0.35, 0),
				va.lerp(vb, 0.66) + o * 0.8 + Vector3(0, 0.2, 0), vb + o * 0.6 + Vector3(0, 0.05, 0), 12)
			MangroveBuilder._tube(vst, path, MangroveBuilder._taper(12, 0.17, 0.11, 0.25), 7)
	var vmi := MeshInstance3D.new()
	vmi.name = "Veins"
	vmi.mesh = MangroveBuilder._commit(vst)
	vmi.material_override = mm
	_add(mound, vmi)
	# vũng suối sau thác bị chặn
	var fwp := load("res://entities/objects/water/flow_water.tscn") as PackedScene
	var pool: Node3D = fwp.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	pool.name = "SpringPool"
	_add(pz, pool)
	var sp: Array = L.SPRING_POOL
	pool.set("points", PackedVector3Array([Vector3(sp[0] - sp[3] * 0.5, sp[2], sp[1]), Vector3(sp[0] + sp[3] * 0.5, sp[2], sp[1])]))
	pool.set("width", float(sp[4]))
	pool.set("flow_speed", 0.15)
	pool.set("material", _water_material())
	# sạt lở bịt khe sườn đá (lối cũ) khi đập vỡ: va chạm tắt sẵn, đá ẩn – FloodRun thả xuống
	var rf := StaticBody3D.new()
	rf.name = "Rockfall_Hem"
	_add(pz, rf)
	var rr: Array = L.ROCKFALL
	var rcs := CollisionShape3D.new()
	var rbs := BoxShape3D.new()
	rbs.size = Vector3(float(rr[2]) - float(rr[0]), 16.0, float(rr[3]) - float(rr[1]))
	rcs.shape = rbs
	rcs.position = Vector3((float(rr[0]) + float(rr[2])) * 0.5, -2.0, (float(rr[1]) + float(rr[3])) * 0.5)
	rcs.disabled = true
	_add(rf, rcs)
	var rocks := Node3D.new()
	rocks.name = "Rocks"
	_add(rf, rocks)
	# đá tảng của map Rừng (assets/models/jungle/rock – mesh) chất đống lấp khe
	var rock_scenes := ["rock_a", "rock_b", "rock_c", "slab_a", "slab_b"]
	for k in 16:
		# chỉ lấy mesh (scene đá có StaticBody – đá ẩn vẫn va chạm, chặn khe trước khi sạt; va chạm sạt lở do hộp `rcs` lo)
		var mi := MeshInstance3D.new()
		mi.mesh = load("res://assets/models/jungle/rock/%s_mesh.tres" % rock_scenes[k % rock_scenes.size()])
		var r := _rng.randf_range(1.0, 1.7)
		var fx := _rng.randf_range(float(rr[0]) + 0.8, float(rr[2]) - 0.6)
		var fz := _rng.randf_range(float(rr[1]) + 0.6, float(rr[3]) - 0.6)
		# chất đống: đáy khe dốc từ −9,5 (tây) lên −4,5 (đông); đá chồng tới ngang mép sườn
		var base := lerpf(-9.5, -4.5, clampf((fx - 222.0) / 8.5, 0.0, 1.0))
		mi.position = Vector3(fx, base + r * 0.4 + (k % 4) * 2.4, fz)
		mi.rotation = Vector3(_rng.randf_range(-0.6, 0.6), _rng.randf() * TAU, _rng.randf_range(-0.6, 0.6))
		mi.scale = Vector3.ONE * r * 2.8
		mi.visible = false
		_add(rocks, mi)
	var lake: Node = _ctrls[4]
	var fr := Node3D.new()
	fr.name = "FloodRun"
	fr.set_script(load("res://components/swamp/flood_run.gd"))
	_add(pz, fr)
	fr.set("ctrl", fr.get_path_to(lake))
	fr.set("source", fr.get_path_to(_nodes["Seal_2"]))
	fr.set("dam_visual", fr.get_path_to(dam))
	fr.set("start_y", float(L.LAKES[4][1][0]))
	fr.set("top_y", float(L.LAKES[4][1][1]))
	var pit: Array = L.DEEPS[1]
	fr.set("pit", Rect2(pit[0], pit[1], float(pit[2]) - float(pit[0]), float(pit[3]) - float(pit[1])))
	fr.set("mound", fr.get_path_to(mound))
	fr.set("rockfall", fr.get_path_to(rf))
	fr.set("fall_top", Vector3(L.FLOOD_FALL[0], L.FLOOD_FALL[1], L.FLOOD_FALL[2]))
	fr.set("fall_width", float(L.FLOOD_FALL[3]))
	var rt := PackedVector3Array()
	for q in L.FLOOD_ROUTE:
		rt.append(Vector3(q[0], q[1], q[2]))
	fr.set("route", rt)
	# ván mục / cầu sụp
	var pg := Node3D.new()
	pg.name = "FloodPlanks"
	_add(pz, pg)
	for r in L.ROTTEN:
		var pl := StaticBody3D.new()
		pl.name = r[0]
		pl.set_script(load("res://components/swamp/rotten_plank.gd"))
		pl.set("size", Vector3(r[3], 0.5 if not bool(r[7]) else 0.3, r[4]))
		pl.set("delay", float(r[6]))
		pl.set("bridge", bool(r[7]))
		pl.position = Vector3(r[1], r[5], r[2])
		_add(pg, pl)
		_nodes[r[0]] = pl
	# mành dây leo chắn gờ 7 (Foxy chạy từ phía nam lên – mặt trước quay về nam)
	var vw := StaticBody3D.new()
	vw.name = "Vine_Flood"
	vw.set_script(load("res://components/puzzle/vine_wall.gd"))
	vw.set("width", float(L.FLOOD_VINE[3]))
	vw.set("height", 2.6)
	vw.set("flowers", PackedStringArray(["green", "yellow"]))
	vw.set("cut_text", "Dây leo đứt!")
	vw.position = Vector3(L.FLOOD_VINE[0], L.FLOOD_VINE[1], L.FLOOD_VINE[2])
	_add(pz, vw)
	_nodes["Vine_Flood"] = vw
	var sg: Array = []
	for su in L.FLOOD_SURGES:
		sg.append([fr.get_path_to(_nodes[su[0]]), float(su[1]), str(su[2])])
	fr.set("surges", sg)
	var stages: Array = []
	for st in L.FLOOD_STONES:
		var y := height_at(float(st[3]), float(st[4]))
		for hh in L.HOUSES:
			if hh[0] == st[1]:
				y = float(hh[5])
		var cp := _make_checkpoint(st[0], float(st[3]), float(st[4]), y)
		stages.append([fr.get_path_to(cp), float(st[2])])
		if str(st[1]) == "":
			fr.set("floor_stage", fr.get_path_to(cp))
	fr.set("stages", stages)
	_nodes["FloodRun"] = fr
	# lồng dây gỗ quấn kín Ấn 2: chặn + khóa nhặt tới khi hạ hết đợt quái đáy hố (rồi nhặt Ấn → nước dâng)
	var seal2: Node3D = _nodes.get("Seal_2")
	var w3: Node = _nodes.get("Wave_RungDuoc_3")
	if seal2 and w3:
		var cage := StaticBody3D.new()
		cage.name = "SealCage"
		cage.set_script(load("res://components/swamp/seal_cage.gd"))
		cage.position = seal2.position - Vector3(0, 0.15, 0)
		_add(pz, cage)
		cage.set("seal", cage.get_path_to(seal2))
		cage.set("open_source", cage.get_path_to(w3))
		_nodes["SealCage"] = cage
	# đợt quái bay quấy rối: chỉ khi đang chạy lũ
	var wb: Node = _nodes.get("Wave_RungDuoc_Bay")
	if wb:
		wb.set("source", wb.get_path_to(fr))
		wb.set("source_prop", "chasing")
		wb.set("title", "Quái bay quấy rối")
	# bụi rễ chắn: bờ bắc (chắn mãi) + đoạn đông bắc (héo khi thoát lũ – lối lên miếu)
	var bg := Node3D.new()
	bg.name = "RootBarriers"
	_add(pz, bg)
	var fences: Array = L.ROOT_BARRIERS.duplicate()
	for sf in L.SHORE_FENCES:
		fences.append([sf[0], _shore_points(sf), "", "", false])
	for rb in fences:
		var b := StaticBody3D.new()
		b.name = rb[0]
		b.set_script(load("res://components/swamp/root_barrier.gd"))
		var pts := PackedVector2Array()
		var gy := PackedFloat32Array()
		for q in rb[1]:
			pts.append(Vector2(q[0], q[1]))
			gy.append(float(rb[5]) if rb.size() > 5 else maxf(height_at(q[0], q[1]), L.TIER_Y[0]))
		b.set("points", pts)
		b.set("ground", gy)
		_add(bg, b)
		if str(rb[2]) != "":
			b.set("open_source", b.get_path_to(_nodes[rb[2]]))
			if str(rb[3]) != "":
				b.set("open_prop", str(rb[3]))
		b.set("announce", bool(rb[4]))
		_nodes[rb[0]] = b
		for k in range(1, pts.size()):
			var n := int(pts[k - 1].distance_to(pts[k]) / 4.0) + 1
			for t in n + 1:
				_spots.append([pts[k - 1].lerp(pts[k], float(t) / n), 2.5])
	# cầu phao lòng hố: ẩn tới khi thoát lũ rồi trồi lên – lối quay về mép nam / ② (`PIT_PONTOONS`)
	var fg := _gp.get_node("Floating")
	for pp in L.PIT_PONTOONS:
		var pn := _float_node(pp[0], "pontoon", Vector3(pp[1], 0, pp[2]), 0.0)
		pn.set("deck", 0.45)
		_add(fg, pn)
		_link_float(pn)
		pn.set("route_source", pn.get_path_to(_nodes["FloodRun"]))
		_nodes[pp[0]] = pn
	# không trồng cây / đồ cao quanh hố + hẻm – nhất là phía nam (che camera); vũng suối
	for gx in range(int(pit[0]), 242, 6):
		for gz in range(int(pit[1]), int(pit[3]) + 11, 6):
			_spots.append([Vector2(gx, gz), 6.0])
	_spots.append([Vector2(sp[0], sp[1]), 5.0])


## ④ Đảo Tổ – BÃI ĐẤU NHỊP TRIỀU: Cây Tổ thở theo nhịp triều (`TideTree`), 5 đợt quái ra theo pha triều (`TIDE_WAVES`),
## bờ cao + gò nhỏ + ván neo xích nổi theo triều, rễ khóa chân dốc bến; tinh anh (đợt cuối) rơi Ấn 3 → mặt tượng đá trong
## hốc gốc cây (`SealFace`) nhận 3 Ấn → nước rút khỏi bãi → miệng tượng há thành lối hầm boss.
func _build_nest() -> void:
	var pz := _gp.get_node("Puzzles") as Node3D
	var g := _gp.get_node("Floating") as Node3D
	var lake: Node = _ctrls[3]
	# lá sen ③ → ④: luôn hiện + trôi từ đầu (thấy đường ngay khi tới bờ ③); cửa đập ③ ở bến ④ chặn lên bến tới khi mở
	# mặt tượng đá giữ 3 Ấn + cửa hầm boss (tools/swamp_seal_face_builder.gd)
	var sg := StaticBody3D.new()
	sg.name = "SealFace"
	sg.set_script(load("res://components/swamp/seal_face.gd"))
	sg.position = Vector3(L.SEAL_FACE[0], L.TIER_Y[0], L.SEAL_FACE[1])
	_add(pz, sg)
	var seals: Array[NodePath] = []
	for s in ["Seal_1", "Seal_2", "Seal_3"]:
		seals.append(sg.get_path_to(_nodes[s]))
	sg.set("seals", seals)
	_nodes["SealFace"] = sg
	for dx in [-3.0, 0.0, 3.0]:
		_spots.append([Vector2(L.SEAL_FACE[0] + dx, L.SEAL_FACE[1] + 1.0), 3.0])
	# Cây Tổ: đước lớn trên nền vách dựng + lõi sáng (nhịp triều)
	var tt := Node3D.new()
	tt.name = "TideTree"
	tt.set_script(load("res://components/swamp/tide_tree.gd"))
	var tx := float(L.TIDE_TREE[0])
	var tz := float(L.TIDE_TREE[1])
	tt.position = Vector3(tx, height_at(tx, tz), tz)
	_add(pz, tt)
	var tree: Node3D = (load("res://assets/models/swamp/mangrove/mangrove_l.tscn") as PackedScene).instantiate()
	tree.name = "Tree"
	tree.scale = Vector3.ONE * 2.2
	tree.rotation.y = 0.6
	_add(tt, tree)
	var core := MeshInstance3D.new()
	core.name = "Core"
	var cm := SphereMesh.new()
	cm.radius = 0.75
	cm.height = 1.3
	core.mesh = cm
	var cmat := StandardMaterial3D.new()
	cmat.albedo_color = Color(0.3, 0.7, 0.4)
	cmat.emission_enabled = true
	cmat.emission = Color(0.45, 1.0, 0.55)
	cmat.emission_energy_multiplier = 1.0
	core.material_override = cmat
	core.position = Vector3(0, 2.6, 2.8)
	_add(tt, core)
	var cl := OmniLight3D.new()
	cl.name = "CoreLight"
	cl.omni_range = 9.0
	cl.light_energy = 1.0
	cl.light_color = Color(0.45, 1.0, 0.55)
	cl.position = core.position + Vector3(0, 0, 1.2)
	_add(tt, cl)
	tt.set("ctrl", tt.get_path_to(lake))
	tt.set("terrain", tt.get_path_to(_terrain))
	tt.set("seal_gate", tt.get_path_to(sg))
	tt.set("seal", tt.get_path_to(_nodes["Seal_3"]))
	tt.set("low_y", float(L.LAKES[3][1][1]))
	tt.set("high_y", float(L.LAKES[3][1][2]))
	tt.set("drain_y", float(L.LAKES[3][1][0]))
	var zb: Array = []
	for zn in L.ZONES:
		if zn[0] == "Z4_Basin":
			zb = zn
	tt.set("start_center", Vector2(zb[2], zb[3]))
	tt.set("start_radius", 13.0)
	var ws: Array[NodePath] = []
	for k in L.TIDE_WAVES.size():
		var w: Node = _nodes["Wave_DaoTo_%d" % (k + 1)]
		w.set("source", w.get_path_to(tt))
		w.set("source_prop", "w%d" % (k + 1))
		ws.append(tt.get_path_to(w))
	tt.set("waves", ws)
	tt.set("wave_phases", PackedStringArray(L.TIDE_WAVES))
	(_nodes["Wave_DaoTo_5"] as Node).set("title", "Kẻ canh Cây Tổ")
	var dry: Array[Vector3] = []
	for lg in L.LEDGES4:
		dry.append(Vector3((lg[0] + lg[2]) * 0.5, float(lg[4]), (lg[1] + lg[3]) * 0.5))
	tt.set("dry_spots", dry)
	var cp: Node = _nodes.get("Tram_DaoTo_BoDong")
	if cp:
		tt.set("arena_checkpoint", tt.get_path_to(cp))
	_nodes["TideTree"] = tt
	_spots.append([Vector2(tx, tz), 7.0])
	# gò nhỏ: không trang trí trên đỉnh (chừa chỗ đứng)
	for m in L.MOUNDS4:
		_spots.append([Vector2(m[0], m[1]), float(m[2]) + 0.5])
	for lg in L.LEDGES4:
		for gx in range(int(lg[0]), int(lg[2]) + 1, 3):
			for gz in range(int(lg[1]), int(lg[3]) + 1, 3):
				_spots.append([Vector2(gx, gz), 2.5])
	# ván gỗ neo xích: nổi theo triều tại chỗ (1 tấm mục – đứng lâu thì sụp, nổi lại sau)
	for pk in L.PLANKS4:
		var n := _float_node(pk[0], "pontoon", Vector3(pk[1], 0, pk[2]), deg_to_rad(float(pk[3])))
		n.set("deck", 0.4)
		if bool(pk[4]):
			n.set("rot_time", 1.5)
		n.add_to_group("tide_plank", true)
		_add(g, n)
		_link_float(n)
		_nodes[pk[0]] = n
		_spots.append([Vector2(pk[1], pk[2]), 3.2])
	sg.set("mouth_source", sg.get_path_to(tt))


## Cửa ra mỗi đảo: cửa đập (`DamGate`) mở khi đủ nguồn; thuyền chỉ chạy khi cửa ① mở
func _build_exits() -> void:
	var pz := _gp.get_node("Puzzles") as Node3D
	for gt in _gates:
		var ex: Array = []
		for e in L.EXITS:
			if e[0] == gt[0]:
				ex = e
		var gate := StaticBody3D.new()
		gate.name = gt[0]
		gate.set_script(load("res://components/swamp/dam_gate.gd"))
		gate.set("width", float(gt[2]))
		var p: Vector2 = gt[1]
		var a := lake_at(p.x - sin(float(gt[3])) * 3.0, p.y - cos(float(gt[3])) * 3.0)
		var b := lake_at(p.x + sin(float(gt[3])) * 3.0, p.y + cos(float(gt[3])) * 3.0)
		var top := 6.0
		for k in [a, b]:
			if k < L.LAKES.size():
				top = maxf(top, _lake_max(k) + 1.5)
		# cửa có cánh chắn: song cao hơn chỗ đứng hai bên cửa (cầu tàu / đất) ≥ 4,2 m – nhảy + lướt không vượt qua được
		var nrm := Vector2(sin(float(gt[3])), cos(float(gt[3])))
		var tng := Vector2(nrm.y, -nrm.x)
		if float(gt[4]) > 0.0:
			for side in [-4.0, -2.0, 2.0, 4.0]:
				for t in [-0.4, 0.0, 0.4]:
					var q: Vector2 = p + nrm * side + tng * float(gt[2]) * t
					top = maxf(top, _floor_y(q.x, q.y) + 4.2)
		gate.set("top", top)
		gate.set("wing", float(gt[4]))
		gate.position = Vector3(p.x, 0, p.y)
		gate.rotation.y = float(gt[3])
		_add(pz, gate)
		_nodes[gt[0]] = gate
		_spots.append([p, float(gt[2]) + 3.0])
		if ex.is_empty():
			continue
		gate.set("needs_unlock", bool(ex[1]))
		var srcs: Array[NodePath] = []
		for s in ex[2]:
			if _nodes.has(s):
				srcs.append(gate.get_path_to(_nodes[s]))
		gate.set("sources", srcs)
		if ex.size() > 3 and bool(ex[3]):
			gate.set("start_open", true)
		for gr in L.GATE_RAISE:
			if gr[0] == gt[0]:
				gate.set("raise_ctrl", gate.get_path_to(_ctrls[int(gr[1])]))
				gate.set("raise_to", int(gr[2]))
				gate.set("raise_focus", Vector3(gr[3], gr[4], gr[5]))
	# chìa khóa cống → cửa đập ② (đồ nhặt dựng trước cửa – gán lại đích)
	for pk in L.PICKUPS:
		if _nodes.has(pk[4]) and _nodes.has(pk[0]):
			(_nodes[pk[0]] as Node).set("gauge", (_nodes[pk[0]] as Node).get_path_to(_nodes[pk[4]]))
	if _boat and _nodes.has("Gate_BenCo"):
		var rs: Array[NodePath] = [_boat.get_path_to(_nodes["Gate_BenCo"])]
		_boat.set("route_sources", rs)


func _build_chests() -> void:
	var g := _gp.get_node("Props")
	for c in L.CHESTS:
		var ch := StaticBody3D.new()
		ch.name = c[0]
		ch.set_script(load("res://components/pickups/treasure_chest.gd"))
		ch.set("chest_tier", c[4])
		ch.set("amber", int(c[5]))
		if float(c[1]) < 0.0:
			ch.position = Vector3(-0.95, 0.0, 2.9)
			ch.rotation.y = PI * 0.5
			_add(_boat, ch)
		else:
			var y: float = float(c[3]) if float(c[3]) >= 0.0 else _floor_y(c[1], c[2])
			ch.position = Vector3(c[1], y, c[2])
			ch.rotation.y = PI
			_add(g, ch)
			_spots.append([Vector2(c[1], c[2]), 2.5])


# ------------------------------------------------------------------ cảnh

## Điểm hàng rễ dọc bờ (`SHORE_FENCES`): theo elip, mỗi điểm kéo vào tâm tới chỗ đất cao (≥ mép bậc 3 − 0,3)
func _shore_points(sf: Array) -> Array:
	var out: Array = []
	var a := float(sf[5])
	var c := Vector2(sf[1], sf[2])
	while a >= float(sf[6]) - 0.01:
		var dir := Vector2(cos(deg_to_rad(a)), sin(deg_to_rad(a)))
		var p := c + dir * Vector2(sf[3], sf[4])
		for k in 16:
			if height_at(p.x, p.y) >= L.TIER_Y[2] - 0.3:
				break
			p -= dir * 0.5
		out.append([p.x, p.y])
		a -= float(sf[7])
	out.append(sf[8])
	return out


## Lòng suối cạn trên mép (đập rễ → đầu dốc) + vũng suối sau đập (③)
func _in_stream_bed(x: float, z: float) -> bool:
	var sp: Array = L.SPRING_POOL
	return (absf(x - float(sp[0])) < 1.5 and z > float(sp[1]) and z < 191.0) or Vector2((x - float(sp[0])) / (float(sp[3]) * 0.6), (z - float(sp[1])) / (float(sp[4]) * 0.6)).length() < 1.0


## Đáy hố khô (`DEEPS` cột 7) – vẫn trải cỏ / lá mục cho rõ là đất
func _in_dry_pit(x: float, z: float) -> bool:
	for dp in L.DEEPS:
		if dp.size() > 6 and bool(dp[6]) and x > float(dp[0]) + 0.8 and x < float(dp[2]) - 0.8 and z > float(dp[1]) + 0.8 and z < float(dp[3]) - 0.8:
			return absf(height_at(x, z) - float(dp[5])) < 0.2
	return false


func _is_land(x: float, z: float) -> bool:
	return height_at(x, z) > L.TIER_Y[0] - 0.3


func _near_props(x: float, z: float, r: float) -> bool:
	var p := Vector2(x, z)
	for s in _spots:
		if (s[0] as Vector2).distance_to(p) < float(s[1]) + r:
			return true
	return false


func _near_cp(x: float, z: float, r: float) -> bool:
	for t in L.TRAMS:
		if Vector2(t[1], t[2] + 1.0).distance_to(Vector2(x, z)) < r + 2.5:
			return true
	return Vector2(L.SPAWN[0], L.SPAWN[1]).distance_to(Vector2(x, z)) < r + 2.0


func _on_route(x: float, z: float) -> bool:
	var p := Vector2(x, z)
	for pa in L.PATHS:
		var pts: Array = pa[3]
		for k in range(pts.size() - 1):
			if Geometry2D.get_closest_point_to_segment(p, Vector2(pts[k][0], pts[k][1]), Vector2(pts[k + 1][0], pts[k + 1][1])).distance_to(p) < float(pa[2]) * 0.5 + 0.5:
				return true
	return false


# ------------------------------------------------------------------ ảnh xem nhanh bố cục

## Ảnh từ trên xuống: độ cao theo bậc, hồ tô màu nhạt, đập đỏ sẫm, cửa đập vàng, trạm xanh dương, quái đỏ
func debug_image(scale := 2) -> Image:
	if _h.is_empty():
		_build_heights()
		_build_lake_ids()
		_compute_gates()
	var tints := [Color(0.2, 0.3, 0.5), Color(0.45, 0.3, 0.2), Color(0.2, 0.45, 0.3), Color(0.4, 0.25, 0.45), Color(0.5, 0.5, 0.2)]
	var iw := int((L.MAP_MAX.x - L.MAP_MIN.x) * scale / 2.0)
	var ih := int((L.MAP_MAX.y - L.MAP_MIN.y) * scale / 2.0)
	var img := Image.create(iw, ih, false, Image.FORMAT_RGB8)
	for py in ih:
		for px in iw:
			var x := L.MAP_MIN.x + px * 2.0 / scale
			var z := L.MAP_MIN.y + py * 2.0 / scale
			var h := height_at(x, z)
			var c := Color(0.15, 0.24, 0.26)
			var lid := lake_at(x, z)
			if lid < tints.size():
				c = c.lerp(tints[lid], 0.35)
			if h > 8.0:
				c = Color(0.85, 0.8, 0.6)
			elif h > L.TIER_Y[2] - 0.2:
				c = Color(0.72, 0.7, 0.45)
			elif h > L.TIER_Y[1] - 0.2:
				c = Color(0.5, 0.56, 0.32)
			elif h > L.TIER_Y[0] - 0.2:
				c = Color(0.36, 0.38, 0.24)
			elif h > L.BED_Y + 0.3:
				c = c.lerp(Color(0.3, 0.28, 0.22), 0.5)
			img.set_pixel(px, py, c)
	# ranh giới hồ
	for py in ih:
		for px in iw - 1:
			var x := L.MAP_MIN.x + px * 2.0 / scale
			var z := L.MAP_MIN.y + py * 2.0 / scale
			if lake_at(x, z) != lake_at(x + 2.0 / scale, z) or lake_at(x, z) != lake_at(x, z + 2.0 / scale):
				img.set_pixel(px, py, Color(0.55, 0.15, 0.12))
	for g in _gates:
		_dot(img, g[1], scale, Color(1, 0.85, 0.2), 3)
	for f in L.FERRIES:
		var pts: Array = f[3]
		for k in range(pts.size() - 1):
			for t in 12:
				_dot(img, Vector2(pts[k][0], pts[k][1]).lerp(Vector2(pts[k + 1][0], pts[k + 1][1]), t / 12.0), scale, Color(1, 1, 1), 0)
	for h in L.HOUSES:
		_dot(img, Vector2(h[1], h[2]), scale, Color(0.6, 0.4, 0.25), 2)
	for p in L.PONTOONS:
		_dot(img, Vector2(p[1], p[2]), scale, Color(1, 0.6, 0.2), 2)
	for row in L.LILY_ROWS:
		for gx in range(int(row[1]), int(row[2]) + 1, 2):
			_dot(img, Vector2(gx, row[0]), scale, Color(0.2, 0.7, 0.2), 0)
	for t in L.TRAMS:
		_dot(img, Vector2(t[1], t[2]), scale, Color(0.3, 0.7, 1), 3)
	for wv in L.WAVES:
		for en in wv[5]:
			_dot(img, Vector2(en[1], en[2]), scale, Color(0.95, 0.25, 0.25), 1)
	for pk in L.PICKUPS:
		if float(pk[1]) >= 0.0:
			_dot(img, Vector2(pk[1], pk[2]), scale, Color(0.7, 0.5, 1), 2)
	for c in L.CROCS:
		_dot(img, Vector2(c[0], c[1]), scale, Color(1, 0.1, 0.1), 3)
	return img


func _cell_range(lo: Vector2, hi: Vector2) -> Rect2i:
	var i0 := clampi(int((lo.x - L.MAP_MIN.x) / SPACING), 0, _w - 1)
	var j0 := clampi(int((lo.y - L.MAP_MIN.y) / SPACING), 0, _d - 1)
	var i1 := clampi(int((hi.x - L.MAP_MIN.x) / SPACING) + 1, 0, _w - 1)
	var j1 := clampi(int((hi.y - L.MAP_MIN.y) / SPACING) + 1, 0, _d - 1)
	return Rect2i(i0, j0, i1 - i0 + 1, j1 - j0 + 1)


func _raster_ellipse(c: Vector2, r: Vector2) -> void:
	var m := 16.0
	var rc := _cell_range(c - r - Vector2(m, m), c + r + Vector2(m, m))
	var rmin := minf(r.x, r.y)
	for j in range(rc.position.y, rc.end.y):
		for i in range(rc.position.x, rc.end.x):
			var p := Vector2(L.MAP_MIN.x + i * SPACING, L.MAP_MIN.y + j * SPACING) - c
			var q := Vector2(p.x / r.x, p.y / r.y).length()
			var v := (1.0 - q) * rmin
			var idx := j * _w + i
			if v > _cur[idx]:
				_cur[idx] = v


func _raster_segment(a: Vector2, b: Vector2, hw: float) -> void:
	var m := hw + 16.0
	var rc := _cell_range(Vector2(minf(a.x, b.x), minf(a.y, b.y)) - Vector2(m, m), Vector2(maxf(a.x, b.x), maxf(a.y, b.y)) + Vector2(m, m))
	for j in range(rc.position.y, rc.end.y):
		for i in range(rc.position.x, rc.end.x):
			var p := Vector2(L.MAP_MIN.x + i * SPACING, L.MAP_MIN.y + j * SPACING)
			var v := hw - Geometry2D.get_closest_point_to_segment(p, a, b).distance_to(p)
			var idx := j * _w + i
			if v > _cur[idx]:
				_cur[idx] = v


## Dốc: độ cao nội suy dọc đường gấp khúc từ `y0` tới `y1`, mép như bậc
func _raster_ramp(pts: Array, hw: float, y0: float, y1: float) -> void:
	var segs: Array = []
	var total := 0.0
	for q in range(pts.size() - 1):
		var a := Vector2(pts[q][0], pts[q][1])
		var b := Vector2(pts[q + 1][0], pts[q + 1][1])
		segs.append([a, b, total])
		total += a.distance_to(b)
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for p in pts:
		lo = Vector2(minf(lo.x, p[0]), minf(lo.y, p[1]))
		hi = Vector2(maxf(hi.x, p[0]), maxf(hi.y, p[1]))
	var rc := _cell_range(lo - Vector2(hw + 6, hw + 6), hi + Vector2(hw + 6, hw + 6))
	for j in range(rc.position.y, rc.end.y):
		for i in range(rc.position.x, rc.end.x):
			var p := Vector2(L.MAP_MIN.x + i * SPACING, L.MAP_MIN.y + j * SPACING)
			var bd := INF
			var bt := 0.0
			for sg in segs:
				var a: Vector2 = sg[0]
				var b: Vector2 = sg[1]
				var cp := Geometry2D.get_closest_point_to_segment(p, a, b)
				var dd := cp.distance_to(p)
				if dd < bd:
					bd = dd
					bt = (float(sg[2]) + a.distance_to(cp)) / maxf(total, 0.01)
			var y := lerpf(y0, y1, smoothstep(0.0, 1.0, bt))
			var hh := profile(hw - bd, y) if hw - bd > -(SHELF + CLIFF) else -99.0
			var idx := j * _w + i
			if hh > _hramp[idx]:
				_hramp[idx] = hh



# ------------------------------------------------------------------ địa hình

func _build_terrain() -> void:
	_data = ForestTerrainData.new()
	_data.origin = L.MAP_MIN
	_data.spacing = SPACING
	_data.width = _w
	_data.depth = _d
	var sp := PackedByteArray()
	sp.resize(_w * _d * 3)
	var n2 := FastNoiseLite.new()
	n2.seed = 5
	n2.frequency = 0.15
	var hs := _h.duplicate()
	for j in _d:
		for i in _w:
			var k := j * _w + i
			var x := L.MAP_MIN.x + i * SPACING
			var z := L.MAP_MIN.y + j * SPACING
			var nn := n2.get_noise_2d(x, z)
			var v := _win_v[k]
			if v >= BANK_IN:
				hs[k] = _h[k] + nn * 0.05
			var mud := clampf(1.0 - v / 3.0, 0.0, 1.0)
			# dải rêu ẩm (rêu sẫm ngả nâu – lớp moss) bọc ngoài bùn: chuyển tông bùn → rêu từ từ
			var damp := clampf(1.0 - absf(v - 3.2) / 2.6, 0.0, 1.0)
			var moss := maxf(clampf(0.35 + nn * 0.4, 0.0, 1.0), damp) * (1.0 - mud * 0.6)
			# bèo tảo bám mép nước (vùng bùn ướt), loang theo nhiễu
			var leaf := clampf(mud * 1.2 - 0.75 + nn * 0.6, 0.0, 1.0)
			sp[k * 3] = int(mud * 255.0)
			sp[k * 3 + 1] = int(leaf * 255.0)
			sp[k * 3 + 2] = int(moss * 255.0)
	_data.heights = hs
	_data.splat = sp
	ResourceSaver.save(_data, TERRAIN, ResourceSaver.FLAG_CHANGE_PATH | ResourceSaver.FLAG_COMPRESS)
	_terrain = Node3D.new()
	_terrain.name = "Terrain"
	_terrain.set_script(load("res://components/terrain/forest_terrain.gd"))
	# hố chạy lũ ③ đáy −9,5 phải có mesh (mặc định ô dưới −8 bị bỏ – trước đây thấy mặt nước lòng hố thay cho đáy)
	_terrain.set("void_y", -30.0)
	_terrain.set("data", load(TERRAIN))
	var mat: ShaderMaterial = (load("res://assets/materials/forest_terrain_mesh_material.tres") as ShaderMaterial).duplicate()
	# bộ texture Đầm lầy (ảnh CC0 ambientCG / Poly Haven, xử lý bằng tools/process_swamp_textures.py): nền rêu ·
	# bùn ướt · mầm rêu loang trên bùn · đá vách phủ rêu – màu đã đúng tông nên tint gần trắng
	mat.set_shader_parameter(&"grass_tex", load("res://assets/textures/swamp/swamp_ground.jpg"))
	mat.set_shader_parameter(&"dirt_tex", load("res://assets/textures/swamp/swamp_mud.jpg"))
	mat.set_shader_parameter(&"leaves_tex", load("res://assets/textures/swamp/swamp_mud_moss.png"))
	mat.set_shader_parameter(&"rock_tex", load("res://assets/textures/swamp/swamp_rock.jpg"))
	mat.set_shader_parameter(&"grass_scale", 0.2)
	mat.set_shader_parameter(&"dirt_scale", 0.22)
	mat.set_shader_parameter(&"leaves_scale", 0.22)
	mat.set_shader_parameter(&"rock_scale", Vector2(0.22, 0.22))
	mat.set_shader_parameter(&"grass_tint", Color(1.0, 1.0, 1.0))
	mat.set_shader_parameter(&"grass_dark", 0.85)
	mat.set_shader_parameter(&"grass_light", 1.05)
	mat.set_shader_parameter(&"grass_warm", Color(1.02, 1.0, 0.9))
	mat.set_shader_parameter(&"grass_cool", Color(0.92, 1.0, 0.96))
	mat.set_shader_parameter(&"moss_tint", Color(0.8, 0.76, 0.6))
	mat.set_shader_parameter(&"moss_strength", 0.75)
	mat.set_shader_parameter(&"edge_softness", 0.3)
	mat.set_shader_parameter(&"leaves_strength", 0.7)
	mat.set_shader_parameter(&"dirt_tint", Color(1.0, 1.0, 1.0))
	_terrain.set("material", mat)
	_add(_root, _terrain)






func _make_checkpoint(nm: String, x: float, z: float, y: float) -> Node3D:
	var scene: PackedScene = load(ForestMainBuilder.CHECKPOINT_MODEL)
	var cp: Node3D = scene.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	cp.name = nm
	cp.position = Vector3(x, y, z)
	_add(_gp.get_node("Checkpoints"), cp)
	# điểm hồi sinh (mặc định lệch 2,2 m về nam) phải nằm trên chỗ có sàn / đất cùng độ cao – không rơi ra nước
	if cp.get_node_or_null("RespawnPoint") != null:
		for o in [Vector2(0, 2.2), Vector2(0, -2.2), Vector2(2.2, 0), Vector2(-2.2, 0), Vector2(0, 1.4), Vector2(0, -1.4)]:
			var fy := _floor_y(x + o.x, z + o.y)
			var ok := absf(fy - y) < 0.3
			for k in [Vector2(0.8, 0), Vector2(-0.8, 0), Vector2(0, 0.8), Vector2(0, -0.8)]:
				ok = ok and absf(_floor_y(x + o.x + k.x, z + o.y + k.y) - y) < 0.4
			if ok:
				var mk := Marker3D.new()
				mk.name = "RespawnSafe"
				mk.position = Vector3(o.x, 0.3, o.y)
				_add(cp, mk)
				cp.set("respawn_marker", mk)
				break
	_nodes[nm] = cp
	return cp



# ------------------------------------------------------------------ môi trường

func _build_environment() -> void:
	var env_root := _group(_root, "Environment")
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 40.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.shadow_opacity = 0.7
	sun.light_energy = 0.85
	sun.light_color = Color(0.92, 0.95, 0.82)
	sun.rotation_degrees = Vector3(-55, 30, 0)
	_add(env_root, sun)
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.36, 0.42, 0.38)
	sky_mat.sky_horizon_color = Color(0.55, 0.6, 0.5)
	sky_mat.ground_horizon_color = Color(0.45, 0.5, 0.4)
	sky_mat.ground_bottom_color = Color(0.16, 0.18, 0.13)
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.5, 0.56, 0.45)
	env.ambient_light_energy = 0.5
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.9
	env.tonemap_white = 6.0
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.08
	env.adjustment_saturation = 0.85
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color(0.5, 0.56, 0.46)
	env.fog_density = 0.8
	env.fog_depth_begin = 18.0
	env.fog_depth_end = 70.0
	env.fog_sky_affect = 0.6
	env.glow_enabled = true
	env.glow_hdr_threshold = 1.0
	env.glow_intensity = 0.5
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = env
	_add(env_root, we)






func _build_decor() -> void:
	var g := _group(_root, "Decor")
	var sc := {
		"reeds": load("res://assets/models/jungle/grass/reeds.tscn"),
		"dead_oak": load("res://assets/models/jungle/flora/dead_oak.tscn"),
		"dead_small": load("res://assets/models/jungle/flora/dead_small.tscn"),
		"gnarled": load("res://assets/models/jungle/tree_variants/gnarled.tscn"),
		"stump": load("res://assets/models/jungle/stump/stump_large.tscn"),
		"lily": load("res://assets/models/jungle/flora/lily.tscn"),
		"lotus": load("res://assets/models/jungle/lotusleaf/lotus_leaf.tscn"),
		"log": load("res://assets/models/swamp/props/drift_log.tscn"),
		"fern": load("res://assets/models/jungle/flora/fern_tall.tscn"),
		"mg_s": load("res://assets/models/swamp/mangrove/mangrove_s.tscn"),
		"mg_m": load("res://assets/models/swamp/mangrove/mangrove_m.tscn"),
		"mg_l": load("res://assets/models/swamp/mangrove/mangrove_l.tscn"),
		"sprawl": load("res://assets/models/swamp/mangrove/root_sprawl.tscn"),
		"nipa_l": load("res://assets/models/swamp/props/nipa_palm_l.tscn"),
		"nipa_s": load("res://assets/models/swamp/props/nipa_palm_s.tscn"),
		"bones_a": load("res://assets/models/swamp/props/bone_pile_a.tscn"),
		"bones_b": load("res://assets/models/swamp/props/bone_pile_b.tscn"),
		"bones_s": load("res://assets/models/swamp/props/bones_small.tscn"),
		"fish": load("res://assets/models/swamp/props/fish_bones.tscn"),
	}
	# cây chết / cổ thụ xoắn đứng trong nước sâu – không đứng ngay phía nam chỗ đất (che Foxy)
	var trees := 0
	var tries := 0
	while trees < 140 and tries < 12000:
		tries += 1
		var x := _rng.randf_range(L.MAP_MIN.x + 4, L.MAP_MAX.x - 4)
		var z := _rng.randf_range(L.MAP_MIN.y + 4, L.MAP_MAX.y - 4)
		if height_at(x, z) > L.BED_Y + 0.3 or _near_props(x, z, 3.0) or lake_at(x, z) == 2 or _near_mangrove_isle(x, z):
			continue   # đảo ③ Rừng Đước: rừng đước trên bờ (`_build_mangroves`), không cây chết dưới nước
		var blocked := false
		for dz in range(2, 14, 2):
			for dx in [-3.0, 0.0, 3.0]:
				if _is_land(x + dx, z - dz):
					blocked = true
		var near_land := false
		for a in 8:
			var o := Vector2(cos(a * TAU / 8.0), sin(a * TAU / 8.0)) * 7.0
			if _is_land(x + o.x, z + o.y):
				near_land = true
		if blocked or not near_land and _rng.randf() < 0.7:
			continue
		var pick := _rng.randf()
		var key := "dead_oak" if pick < 0.45 else ("gnarled" if pick < 0.75 else "dead_small")
		var n: Node3D = (sc[key] as PackedScene).instantiate()
		n.position = Vector3(x, L.BED_Y, z)
		n.rotation.y = _rng.randf() * TAU
		match key:
			"dead_oak":
				n.scale = Vector3.ONE * _rng.randf_range(3.0, 4.2)
			"gnarled":
				n.scale = Vector3.ONE * _rng.randf_range(0.55, 0.8)
			_:
				n.scale = Vector3.ONE * _rng.randf_range(2.6, 3.4)
		_add(g, n)
		trees += 1
	# lau sậy ở mép các bậc (vùng thềm / mép)
	var reeds := 0
	var x0 := L.MAP_MIN.x
	while x0 < L.MAP_MAX.x and reeds < 700:
		var z0 := L.MAP_MIN.y
		while z0 < L.MAP_MAX.y and reeds < 700:
			var x := x0 + _rng.randf_range(-0.8, 0.8)
			var z := z0 + _rng.randf_range(-0.8, 0.8)
			var h := height_at(x, z)
			for ty in L.TIER_Y:
				if h > ty - SHELF_DROP - 0.1 and h < ty - 0.15 and _rng.randf() < 0.4 and not _near_props(x, z, 1.0) and not _near_cp(x, z, 3.0):
					var r: Node3D = (sc["reeds"] as PackedScene).instantiate()
					r.position = Vector3(x, h - 0.1, z)
					r.rotation.y = _rng.randf() * TAU
					r.scale = Vector3.ONE * _rng.randf_range(1.1, 1.8)
					_add(g, r)
					reeds += 1
					break
			z0 += 2.2
		x0 += 2.2
	_build_borders(g, sc)
	_build_mangroves(g, sc)
	_build_swamp_props(g, sc)
	_build_atmospheres(g)
	_build_fungi(g, sc)
	_build_ground_decor(g)
	# gốc cây + dương xỉ trên mặt bậc (thấp) – không vào lõi bãi (chỗ đánh quái)
	tries = 0
	var low := 0
	while low < 140 and tries < 6000:
		tries += 1
		var x := _rng.randf_range(L.MAP_MIN.x, L.MAP_MAX.x)
		var z := _rng.randf_range(L.MAP_MIN.y, L.DECOR_MAX_Z)
		var h := height_at(x, z)
		var on_tier := false
		for ty in L.TIER_Y:
			if absf(h - ty) < 0.08:
				on_tier = true
		if not on_tier or _near_props(x, z, 2.0) or _near_cp(x, z, 3.0) or _on_route(x, z) or _in_zone_core(x, z):
			continue
		var key := "stump" if _rng.randf() < 0.3 and h < L.TIER_Y[2] - 0.5 else "fern"
		var n: Node3D = (sc[key] as PackedScene).instantiate()
		n.position = Vector3(x, h, z)
		n.rotation.y = _rng.randf() * TAU
		n.scale = Vector3.ONE * (_rng.randf_range(0.6, 0.9) if key == "stump" else _rng.randf_range(1.0, 1.5))
		_add(g, n)
		low += 1
	# lá súng trang trí nổi theo mặt nước – mỗi hồ một node (theo mực nước của hồ đó)
	var holders := {}
	tries = 0
	var lilies := 0
	while lilies < 260 and tries < 8000:
		tries += 1
		var x := _rng.randf_range(L.MAP_MIN.x, L.MAP_MAX.x)
		var z := _rng.randf_range(L.MAP_MIN.y, L.DECOR_MAX_Z)
		var lid := lake_at(x, z)
		if lid >= L.LAKES.size() or height_at(x, z) > L.BED_Y + 0.2 or _near_props(x, z, 2.0):
			continue
		if not holders.has(lid):
			var hn := Node3D.new()
			hn.name = "LilyDecor_%d" % lid
			hn.add_to_group("water_follow", true)
			hn.add_to_group("bullet_pass_through", true)   # lá sen trang trí có thân va chạm – không chắn đạn Súng
			hn.position = Vector3(x, float(L.LAKES[lid][1][int(L.LAKES[lid][2])]), z)
			_add(g, hn)
			holders[lid] = hn
		var holder: Node3D = holders[lid]
		# mặt nước: lá súng (nhiều nhất), lá sen to, khúc gỗ trôi (đồ map Rừng)
		var pk := _rng.randf()
		var key := "lily" if pk < 0.72 else ("lotus" if pk < 0.9 else "log")
		var l: Node3D = _log_node(sc) if key == "log" else (sc[key] as PackedScene).instantiate()
		l.position = Vector3(x - holder.position.x, 0.02 if key != "log" else -0.12, z - holder.position.z)
		l.rotation.y = _rng.randf() * TAU
		match key:
			"lotus":
				l.scale = Vector3.ONE * _rng.randf_range(0.7, 1.1)
			"log":
				l.scale = Vector3.ONE * _rng.randf_range(0.7, 1.0)
				l.rotation.z = _rng.randf_range(-0.12, 0.12)
			_:
				l.scale = Vector3.ONE * _rng.randf_range(0.8, 1.4)
		_add(holder, l)
		lilies += 1


## Độ "vào sâu" trong bãi gần nhất: 0 = tâm bãi, ≥ 1 = ngoài mép (elip của `ZONES`)
func _zone_q(x: float, z: float) -> float:
	var q := 9.0
	for zn in L.ZONES:
		q = minf(q, Vector2((x - float(zn[2])) / float(zn[4]), (z - float(zn[3])) / float(zn[5])).length())
	return q


func _scatter(parent: Node3D, nm: String, mesh: Mesh, mat: Material, items: PackedFloat32Array) -> void:
	var sc := Node3D.new()
	sc.name = nm
	sc.set_script(load("res://components/swamp/swamp_scatter.gd"))
	sc.set("mesh", mesh)
	sc.set("material", mat)
	sc.set("items", items)
	_add(parent, sc)


func _push(arr: PackedFloat32Array, p: Vector3, yaw: float, sc: Vector3, col: Color) -> void:
	arr.append_array(PackedFloat32Array([p.x, p.y, p.z, yaw, sc.x, sc.y, sc.z, col.r, col.g, col.b]))


## Cành khô nhỏ: 1 thân + 2 nhánh, nằm sát đất (mesh dựng bằng SurfaceTool, màu đỉnh nâu)
func _twig_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var parts := [[Vector3(-0.45, 0.03, 0), Vector3(0.45, 0.03, 0), 0.03], [Vector3(-0.05, 0.03, 0), Vector3(0.2, 0.03, 0.22), 0.018], [Vector3(0.2, 0.03, 0), Vector3(0.4, 0.03, -0.16), 0.015]]
	for pt in parts:
		var a: Vector3 = pt[0]
		var b: Vector3 = pt[1]
		var r: float = pt[2]
		var d := (b - a).normalized()
		var side := d.cross(Vector3.UP).normalized() * r
		var up := Vector3.UP * r
		var quad := [[side, up], [up, -side], [-side, -up], [-up, side]]
		for q in quad:
			var o0: Vector3 = q[0]
			var o1: Vector3 = q[1]
			var nrm := (o0 + o1).normalized()
			for v in [a + o0, b + o0, b + o1, a + o0, b + o1, a + o1]:
				st.set_color(Color(0.36, 0.28, 0.19))
				st.set_normal(nrm)
				st.add_vertex(v)
	return st.commit()


## Lớp chi tiết trên mặt rêu: cỏ đầm (thấp ở giữa bãi, dày + cao dần ra mép), lá mục, cành khô, vũng nước đọng.
## Chỉ đặt trên đất khô (trên mặt nước thấp nhất), mặt không dốc; không đặt trên sàn gỗ.
func _build_ground_decor(g: Node3D) -> void:
	var dg := _group(g, "Ground")
	var grass_mat := ShaderMaterial.new()
	grass_mat.shader = load("res://assets/shaders/swamp_grass.gdshader")
	var meshes := {
		"short_a": (load("res://assets/models/jungle/grass/grass_short_a_mesh.tres") as Mesh),
		"short_b": (load("res://assets/models/jungle/grass/grass_short_b_mesh.tres") as Mesh),
		"tall_a": (load("res://assets/models/jungle/grass/grass_tall_a_mesh.tres") as Mesh),
	}
	var arrs := {"short_a": PackedFloat32Array(), "short_b": PackedFloat32Array(), "tall_a": PackedFloat32Array()}
	var litter := PackedFloat32Array()
	var twigs := PackedFloat32Array()
	var puddles := PackedFloat32Array()
	var rng := RandomNumberGenerator.new()
	rng.seed = 911
	var step := 1.3
	var x := L.MAP_MIN.x
	while x < L.MAP_MAX.x:
		var z := L.MAP_MIN.y
		while z < L.MAP_MAX.y:
			var px := x + rng.randf_range(-0.6, 0.6)
			var pz := z + rng.randf_range(-0.6, 0.6)
			z += step
			var h := height_at(px, pz)
			if h < L.TIER_Y[0] - 0.2 and not _in_dry_pit(px, pz):
				continue
			if _in_mangrove_pool(px, pz):
				continue   # lạch nước giữa rừng đước ③ (ngập khi hồ ③ Cao)
			var slope := maxf(absf(height_at(px + 0.6, pz) - h), absf(height_at(px, pz + 0.6) - h)) / 0.6
			if slope > 0.5 or absf(_floor_y(px, pz) - h) > 0.05:
				continue
			var q := _zone_q(px, pz)
			var edge := clampf((q - 0.55) / 0.45, 0.0, 1.0)   # 0 giữa bãi → 1 mép bãi
			var p := Vector3(px, h - 0.02, pz)
			var shade := rng.randf_range(0.85, 1.1)
			var col := Color(shade, shade * rng.randf_range(0.95, 1.03), shade * rng.randf_range(0.85, 1.0))
			var r := rng.randf()
			if r < 0.3 + edge * 0.45:
				var key := "tall_a" if edge > 0.5 and rng.randf() < 0.45 else ("short_a" if rng.randf() < 0.55 else "short_b")
				var s := rng.randf_range(0.8, 1.25) * (1.0 + edge * 0.2)
				_push(arrs[key], p, rng.randf() * TAU, Vector3(s, s * rng.randf_range(0.85, 1.2), s), col)
			elif r < 0.42 + edge * 0.45:
				var s := rng.randf_range(0.7, 1.4)
				var lc := Color(rng.randf_range(0.4, 0.5), rng.randf_range(0.36, 0.43), rng.randf_range(0.2, 0.3))
				_push(litter, p + Vector3(0, 0.035, 0), rng.randf() * TAU, Vector3(s, 1, s), lc)
			elif r < 0.455 + edge * 0.45:
				var s := rng.randf_range(0.7, 1.3)
				_push(twigs, p, rng.randf() * TAU, Vector3(s, s, s), Color(rng.randf_range(0.8, 1.1), 1, 1))
		x += step
	# vũng nước đọng: chỗ phẳng trong bãi (không ở mép), vài vũng mỗi bãi
	for zn in L.ZONES:
		var n := int(float(zn[4]) * float(zn[5]) / 70.0)
		var placed := 0
		for t in n * 6:
			if placed >= n:
				break
			var a := rng.randf() * TAU
			var rr := sqrt(rng.randf()) * 0.75
			var px := float(zn[2]) + cos(a) * rr * float(zn[4])
			var pz := float(zn[3]) + sin(a) * rr * float(zn[5])
			var h := height_at(px, pz)
			if h < L.TIER_Y[0] - 0.1 or _near_cp(px, pz, 2.0) or absf(_floor_y(px, pz) - h) > 0.05 or _in_stream_bed(px, pz) or lake_at(px, pz) == 4:
				continue
			var flat := true
			for o in [Vector2(1.5, 0), Vector2(-1.5, 0), Vector2(0, 1.5), Vector2(0, -1.5)]:
				flat = flat and absf(height_at(px + o.x, pz + o.y) - h) < 0.12
			if not flat:
				continue
			var sx := rng.randf_range(1.4, 3.2)
			_push(puddles, Vector3(px, h + 0.03, pz), rng.randf() * TAU, Vector3(sx, 1, sx * rng.randf_range(0.6, 1.0)), Color(rng.randf(), 1, 1))
			placed += 1
	for key in arrs:
		_scatter(dg, "Grass_" + str(key), meshes[key], grass_mat, arrs[key])
	var leaf_mat := ShaderMaterial.new()
	leaf_mat.shader = load("res://assets/shaders/swamp_litter.gdshader")
	leaf_mat.set_shader_parameter(&"leaves_tex", load("res://assets/textures/ground_leaves.png"))
	var plane := PlaneMesh.new()
	plane.size = Vector2(1, 1)
	_scatter(dg, "Litter", plane, leaf_mat, litter)
	var twig_mat := StandardMaterial3D.new()
	twig_mat.vertex_color_use_as_albedo = true
	twig_mat.roughness = 1.0
	_scatter(dg, "Twigs", _twig_mesh(), twig_mat, twigs)
	var pud_mat := ShaderMaterial.new()
	pud_mat.shader = load("res://assets/shaders/swamp_puddle.gdshader")
	_scatter(dg, "Puddles", plane, pud_mat, puddles)
	print("Trang trí mặt đất: cỏ %d, lá mục %d, cành %d, vũng %d" % [(arrs["short_a"].size() + arrs["short_b"].size() + arrs["tall_a"].size()) / 10, litter.size() / 10, twigs.size() / 10, puddles.size() / 10])


## Trong lõi một bãi (elip thu 0,8) – giữ trống cho trận đánh
func _in_zone_core(x: float, z: float) -> bool:
	for zn in L.ZONES:
		if Vector2((x - float(zn[2])) / (float(zn[4]) * 0.8), (z - float(zn[3])) / (float(zn[5]) * 0.8)).length() < 1.0:
			return true
	return false


## Viền trang trí quanh bãi (`BORDERS`), chừa lối hở; nửa bắc cây cao, nửa nam (phía camera) chỉ đồ thấp ≤ 2 m.
## Cụm ngăn bãi (`CLUSTERS`). Chỉ trang trí – mép bãi đã là nước / vách.
func _build_borders(g: Node3D, sc: Dictionary) -> void:
	for bd in L.BORDERS:
		var c := Vector2(bd[0], bd[1])
		var rx := float(bd[2]) + 1.6
		var rz := float(bd[3]) + 1.6
		var per := PI * (3.0 * (rx + rz) - sqrt((3.0 * rx + rz) * (rx + 3.0 * rz)))
		var n := int(per / 3.2)
		for i in n:
			var ang := TAU * (i + _rng.randf_range(-0.25, 0.25)) / n
			var deg := rad_to_deg(ang)
			var gap := false
			for op in bd[4]:
				if absf(wrapf(deg - float(op[0]), -180.0, 180.0)) < float(op[1]) * 0.5:
					gap = true
			if gap:
				continue
			var mangrove := c.distance_to(Vector2(L.MANGROVE_ISLAND[0], L.MANGROVE_ISLAND[1])) < 1.0
			# vành đảo ③: bỏ bớt + lệch ra vào ngẫu nhiên – thành cụm thưa dày xen kẽ, không thành hàng rào
			var jr := _rng.randf_range(-2.2, 2.6) if mangrove else 0.0
			if mangrove and _rng.randf() < 0.3:
				continue
			var x := c.x + cos(ang) * (rx + jr)
			var z := c.y + sin(ang) * (rz + jr)
			var h := height_at(x, z)
			if h < L.BED_Y + 0.6 or _near_props(x, z, 0.5) or _near_cp(x, z, 2.0) or _on_route(x, z):
				continue
			var south := sin(ang) > 0.2
			var key: String
			if south:
				key = "fern" if _rng.randf() < 0.6 else ("sprawl" if mangrove else "stump")
			elif mangrove:
				var pk := _rng.randf()
				key = "mg_m" if pk < 0.45 else ("mg_l" if pk < 0.75 else "mg_s")
			else:
				var pk := _rng.randf()
				key = "dead_small" if pk < 0.4 else ("dead_oak" if pk < 0.7 else "fern")
			var nd: Node3D = (sc[key] as PackedScene).instantiate()
			nd.position = Vector3(x, h, z)
			nd.rotation.y = _rng.randf() * TAU
			match key:
				"dead_oak":
					nd.scale = Vector3.ONE * _rng.randf_range(2.2, 3.0)
				"dead_small":
					nd.scale = Vector3.ONE * _rng.randf_range(1.8, 2.6)
				"stump":
					nd.scale = Vector3.ONE * _rng.randf_range(0.5, 0.75)
				"mg_s", "mg_m", "mg_l":
					nd.scale = Vector3.ONE * _rng.randf_range(0.6, 1.2)
					nd.rotation.x = _rng.randf_range(-0.07, 0.07)
					nd.rotation.z = _rng.randf_range(-0.07, 0.07)
				"sprawl":
					nd.scale = Vector3.ONE * _rng.randf_range(0.7, 1.0)
				_:
					nd.scale = Vector3.ONE * _rng.randf_range(1.2, 1.7)
			_add(g, nd)
	for cl in L.CLUSTERS:
		var c := Vector2(cl[0], cl[1])
		var r := float(cl[2])
		for i in int(r * 2.5):
			var o := Vector2.from_angle(_rng.randf() * TAU) * sqrt(_rng.randf()) * r
			var x := c.x + o.x
			var z := c.y + o.y
			if _near_props(x, z, 0.5) or _on_route(x, z):
				continue
			var key := "dead_oak" if i % 3 == 0 else ("fern" if i % 3 == 1 else "dead_small")
			var mg := _near_mangrove_isle(x, z)
			if mg:
				key = "mg_m" if i % 3 == 0 else ("fern" if i % 3 == 1 else "sprawl")
			var nd: Node3D = (sc[key] as PackedScene).instantiate()
			nd.position = Vector3(x, height_at(x, z), z)
			nd.rotation.y = _rng.randf() * TAU
			nd.scale = Vector3.ONE * (_rng.randf_range(2.2, 3.0) if key != "fern" else 1.5)
			if mg and key != "fern":
				nd.scale = Vector3.ONE * _rng.randf_range(0.85, 1.1)
			_add(g, nd)


## Trong / sát đảo ③ (elip `LAKES` ③ × 1,5) – chỉ dùng cây đước, không cây chết
func _near_mangrove_isle(x: float, z: float) -> bool:
	var lk: Array = L.LAKES[2]
	return Vector2((x - float(lk[3])) / float(lk[5]), (z - float(lk[4])) / float(lk[6])).length() < 1.5


## Rừng đước đảo ③: rải dày cây đước trong các vùng kín (`MANGROVE_FILL` – ngoài hàng rễ, không đi tới), chân cây có
## cụm rễ bò; thêm cụm rễ bò `ROOT_SPRAWLS`
func _build_mangroves(g: Node3D, sc: Dictionary) -> void:
	var mg := Node3D.new()
	mg.name = "Mangroves"
	_add(g, mg)
	var fence_pts: Array[Vector2] = []
	for b in _gp.get_node("Puzzles/RootBarriers").get_children():
		var pts: PackedVector2Array = b.get("points")
		for k in range(1, pts.size()):
			var n := int(pts[k - 1].distance_to(pts[k]) / 1.5) + 1
			for t in n + 1:
				fence_pts.append(pts[k - 1].lerp(pts[k], float(t) / n))
	var near_fence := func(p: Vector2, r: float) -> bool:
		for q in fence_pts:
			if q.distance_to(p) < r:
				return true
		return false
	# cây đứng GIỮA LẠCH NƯỚC (`CARVES` đáy 3,0 trong dải đước): chùm rễ chống cắm xuống nước
	var count := 0
	for c in L.CARVES:
		var ring: Array = c[2][0]
		if not is_equal_approx(float(ring[2]), POOL_Y):
			continue
		var nt := _rng.randi_range(2, 3)
		for ti in nt:
			var o := Vector2.from_angle(TAU * (ti + _rng.randf_range(-0.3, 0.3)) / nt) * Vector2(float(ring[0]), float(ring[1])) * _rng.randf_range(0.25, 0.6)
			var px := float(c[0]) + o.x
			var pz := float(c[1]) + o.y
			if near_fence.call(Vector2(px, pz), 2.2):
				continue
			var key := "mg_m" if _rng.randf() < 0.6 else ("mg_l" if _rng.randf() < 0.5 else "mg_s")
			var n: Node3D = (sc[key] as PackedScene).instantiate()
			n.position = Vector3(px, height_at(px, pz), pz)
			n.rotation = Vector3(_rng.randf_range(-0.06, 0.06), _rng.randf() * TAU, _rng.randf_range(-0.06, 0.06))
			n.scale = Vector3.ONE * _rng.randf_range(0.7, 1.1)
			_add(mg, n)
			count += 1
	# rải theo CỤM trên đất (cụm dày xen khoảng thưa / lạch nước), cỡ + loại + độ nghiêng khác nhau – không thành hàng đều
	for f in L.MANGROVE_FILL:
		var area := (float(f[2]) - float(f[0])) * (float(f[3]) - float(f[1]))
		var clumps := int(area / 60.0)
		for ci in clumps:
			var cx := _rng.randf_range(float(f[0]), float(f[2]))
			var cz := _rng.randf_range(float(f[1]), float(f[3]))
			var nt := _rng.randi_range(1, 3)
			for ti in nt:
				var o := Vector2.from_angle(_rng.randf() * TAU) * sqrt(_rng.randf()) * 3.2
				var px := clampf(cx + o.x, float(f[0]), float(f[2]))
				var pz := clampf(cz + o.y, float(f[1]), float(f[3]))
				var h := height_at(px, pz)
				# đất cao hoặc lòng lạch nước (đáy 3,0) – cây đứng giữa nước
				if h < L.TIER_Y[2] - 1.7 or near_fence.call(Vector2(px, pz), 2.2) or _near_cp(px, pz, 3.0):
					continue
				var pk := _rng.randf()
				var key := "mg_l" if pk < 0.2 else ("mg_m" if pk < 0.6 else "mg_s")
				var n: Node3D = (sc[key] as PackedScene).instantiate()
				n.position = Vector3(px, h, pz)
				n.rotation = Vector3(_rng.randf_range(-0.08, 0.08), _rng.randf() * TAU, _rng.randf_range(-0.08, 0.08))
				n.scale = Vector3.ONE * _rng.randf_range(0.6, 1.15)
				_add(mg, n)
				count += 1
				if h > L.TIER_Y[2] - 0.4 and _rng.randf() < 0.3:
					var sp: Node3D = (sc["sprawl"] as PackedScene).instantiate()
					sp.position = Vector3(px + _rng.randf_range(-2.0, 2.0), h, pz + _rng.randf_range(-2.0, 2.0))
					sp.rotation.y = _rng.randf() * TAU
					sp.scale = Vector3.ONE * _rng.randf_range(0.8, 1.1)
					_add(mg, sp)
	for rs in L.ROOT_SPRAWLS:
		var s: Node3D = (sc["sprawl"] as PackedScene).instantiate()
		s.position = Vector3(rs[0], height_at(rs[0], rs[1]), rs[1])
		s.rotation.y = _rng.randf() * TAU
		s.scale = Vector3.ONE * float(rs[2])
		_add(mg, s)
	print("Rừng đước ③: %d cây" % count)


## Đồ trang trí đặt tay `SWAMP_PROPS` (dừa nước, xương) – đứng trên mặt đất (kể cả đáy hồ / đáy hố)
func _build_swamp_props(g: Node3D, sc: Dictionary) -> void:
	var pg := Node3D.new()
	pg.name = "Props"
	_add(g, pg)
	for p in L.SWAMP_PROPS:
		var n: Node3D = (sc[p[0]] as PackedScene).instantiate()
		n.name = "%s_%d" % [p[0], pg.get_child_count()]
		var y := float(p[5]) if p.size() > 5 else height_at(p[1], p[2]) - (0.05 if String(p[0]).begins_with("nipa") else 0.0)
		n.position = Vector3(p[1], y, p[2])
		n.rotation.y = deg_to_rad(float(p[3]))
		n.scale = Vector3.ONE * float(p[4])
		_add(pg, n)


## Không khí đầm lầy (`MangroveAtmosphere`, mỗi đảo một node `Decor/Atmosphere_<hồ>`): sương là là trên nước sát bờ,
## bọt khí sủi ở chỗ nước nông quanh đảo. Đảo ③ Rừng Đước (`ATMOS_AREA`) thêm: sương trong dải rừng kín + đáy hố, bào tử,
## sương nền dày hơn khi Foxy ở trong đảo, tia nắng xuyên tán (`ATMOS_SHAFTS`).
func _build_atmospheres(g: Node3D) -> void:
	for li in L.LAKES.size():
		var lk: Array = L.LAKES[li]
		if int(lk[3]) < 0:
			continue   # hồ lòng hố ③ – sương hố do node ③ lo
		var mangrove := li == 2
		var a: Rect2 = L.ATMOS_AREA if mangrove else Rect2(float(lk[3]) - float(lk[5]) - 12.0, float(lk[4]) - float(lk[6]) - 12.0,
			(float(lk[5]) + 12.0) * 2.0, (float(lk[6]) + 12.0) * 2.0)
		var levels: Array = lk[1]
		_build_atmosphere(g, li, str(lk[0]), a, float(levels[levels.size() - 1]), mangrove)


func _build_atmosphere(g: Node3D, lake_id: int, lake_name: String, a: Rect2, top: float, mangrove: bool) -> void:
	var at := Node3D.new()
	at.name = "MangroveAtmosphere" if mangrove else "Atmosphere_%s" % lake_name
	at.set_script(load("res://components/swamp/mangrove_atmosphere.gd"))
	_add(g, at)
	at.set("area", a)
	at.set("lake", NodePath("../../Gameplay/Lakes/%s" % lake_name))
	at.set("spores", mangrove)
	at.set("mist_density", 0.6 if mangrove else 0.36)
	if mangrove:
		at.set("pit_lake", NodePath("../../Gameplay/Lakes/Ho_LongHo"))
		at.set("world_env", NodePath("../../Environment/WorldEnvironment"))
	var rng := RandomNumberGenerator.new()
	rng.seed = 77 + lake_id
	# chỗ nước nông sát bờ (≤ 8 m tới đất cao hơn mực nước cao nhất) + lạch: bọt khí; một phần thành chỗ sương
	var land := top - 0.3
	var bubbles := PackedVector3Array()
	var mist := PackedVector3Array()
	var x := a.position.x
	while x < a.end.x:
		var z := a.position.y
		while z < a.end.y:
			var px := x + rng.randf_range(-1.0, 1.0)
			var pz := z + rng.randf_range(-1.0, 1.0)
			z += 2.5
			var h := height_at(px, pz)
			if lake_at(px, pz) != lake_id or h > land:
				continue
			var near := false
			for k in 8:
				var o := Vector2.from_angle(k * TAU / 8.0) * 8.0
				if height_at(px + o.x, pz + o.y) > land:
					near = true
					break
			if near:
				bubbles.append(Vector3(px, h, pz))
		x += 2.5
	for b in bubbles:
		var far := true
		for m in mist:
			if Vector2(m.x - b.x, m.z - b.z).length() < (9.0 if mangrove else 11.0):
				far = false
				break
		if far and rng.randf() < 0.5:
			mist.append(b)
	var pit := PackedVector3Array()
	if mangrove:
		# sương trong dải rừng kín (trên đất / lạch) + đáy hố
		for f in L.MANGROVE_FILL:
			var fx := float(f[0]) + 4.0
			while fx < float(f[2]):
				var fz := float(f[1]) + 4.0
				while fz < float(f[3]):
					mist.append(Vector3(fx, height_at(fx, fz), fz))
					fz += 9.0
				fx += 8.0
		for q in L.ATMOS_PIT_MIST:
			pit.append(Vector3(q[0], height_at(q[0], q[1]), q[1]))
		for sh in L.ATMOS_SHAFTS:
			var ls := Node3D.new()
			ls.name = "Shafts_%d" % at.get_child_count()
			ls.set_script(load("res://components/light_shafts.gd"))
			ls.position = Vector3(sh[0], height_at(sh[0], sh[1]), sh[1])
			ls.set("count", int(sh[2]))
			ls.set("radius", float(sh[3]))
			ls.set("length", float(sh[4]))
			ls.set("seed", at.get_child_count() + 3)
			_add(at, ls)
	at.set("bubble_spots", bubbles)
	at.set("mist_spots", mist)
	at.set("pit_spots", pit)
	print("Không khí %s: %d chỗ bọt khí, %d tấm sương, %d sương hố" % [lake_name, bubbles.size(), mist.size(), pit.size()])


const FUNGI_WOOD := [["turkey_tail/turkeytail_bunch", 0.35], ["oyster/oyster_bunch", 0.35], ["enoki/enoki_bunch", 0.3]]
const FUNGI_GROUND := [["ink_caps/inkcaps_group", 0.42], ["amethyst_deceiver/amethyst_bunch", 0.3], ["champignon/champignon_bunch", 0.3],
	["rosy_bonnet/rosybonnet_bunch", 0.35]]
var _unit_h := {}


## Nấm + khúc gỗ mục (đồ map Rừng, assets/models/jungle): nấm bám gốc cây đước / cụm rễ bò / khúc gỗ; khúc gỗ nằm ở mép
## bắc các bãi (không đứng phía nam lối đi), nấm đất lác đác ven bãi. Không va chạm.
func _build_fungi(g: Node3D, sc: Dictionary) -> void:
	var fg := Node3D.new()
	fg.name = "Fungi"
	_add(g, fg)
	var n := 0
	# gốc đước / cụm rễ bò ở đảo ③
	var mg := g.get_node_or_null("Mangroves")
	if mg:
		for t in mg.get_children():
			if _rng.randf() < 0.75:
				var a := _rng.randf() * TAU
				var r := 0.9 * (t as Node3D).scale.x
				var q := (t as Node3D).position + Vector3(cos(a) * r, 0, sin(a) * r)
				if height_at(q.x, q.z) > POOL_Y + 0.3:
					q.y = height_at(q.x, q.z)
					_fungus(fg, FUNGI_WOOD, q)
					n += 1
	# khúc gỗ mục + nấm ở vành bắc các bãi (BORDERS, góc phía bắc)
	for bd in L.BORDERS:
		var c := Vector2(bd[0], bd[1])
		for k in 3:
			var ang := deg_to_rad(_rng.randf_range(-160.0, -20.0))
			var x := c.x + cos(ang) * (float(bd[2]) - 1.5)
			var z := c.y + sin(ang) * (float(bd[3]) - 1.5)
			var h := height_at(x, z)
			if h < L.TIER_Y[0] - 0.2 or _near_props(x, z, 1.5) or _near_cp(x, z, 3.0) or _on_route(x, z):
				continue
			var lg := _log_node(sc)
			var rot := _rng.randf() * TAU
			lg.position = Vector3(x, h + 0.25, z)
			lg.rotation.y = rot
			lg.scale = Vector3.ONE * _rng.randf_range(0.8, 1.1)
			_add(fg, lg)
			var side := Basis(Vector3.UP, rot) * Vector3(0.36, 0.12, _rng.randf_range(-0.5, 0.5))
			_fungus(fg, FUNGI_WOOD, lg.position + side)
			if _rng.randf() < 0.6:
				var q := Vector3(x + _rng.randf_range(-1.5, 1.5), 0, z - _rng.randf_range(0.5, 1.5))
				q.y = height_at(q.x, q.z)
				_fungus(fg, FUNGI_GROUND, q)
			n += 1
	print("Nấm + gỗ mục: %d cụm" % n)


## Khúc gỗ map Rừng không va chạm (`props/drift_log.tscn` = wood.glb + vật liệu của wood.tscn, bỏ thân va chạm) – đồ
## trang trí đầm không chặn đường / không nổi đỡ người chơi
func _log_node(sc: Dictionary) -> Node3D:
	return (sc["log"] as PackedScene).instantiate()


func _fungus(parent: Node3D, list: Array, pos: Vector3) -> void:
	var m: Array = list[_rng.randi() % list.size()]
	var path := "res://assets/models/jungle/mushroom/%s.glb" % m[0]
	var inst: Node3D = (load(path) as PackedScene).instantiate()
	inst.position = pos
	inst.rotation.y = _rng.randf() * TAU
	inst.scale = Vector3.ONE * _unit(path) * float(m[1]) * _rng.randf_range(1.0, 1.4)
	_add(parent, inst)


## Hệ số để model cao đúng 1 m (như ForestV2Decor._unit)
func _unit(path: String) -> float:
	if _unit_h.has(path):
		return _unit_h[path]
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
	_unit_h[path] = 1.0 / maxf(hi - lo, 0.001)
	return _unit_h[path]


## Trong lạch nước xen rừng đước ③ (`CARVES` đáy `POOL_Y`, nới thêm 0,6 m bờ dốc)
func _in_mangrove_pool(x: float, z: float) -> bool:
	for c in L.CARVES:
		var ring: Array = c[2][0]
		if is_equal_approx(float(ring[2]), POOL_Y):
			var q := Vector2((x - float(c[0])) / (float(ring[0]) + 0.6), (z - float(c[1])) / (float(ring[1]) + 0.6))
			if q.length() < 1.0:
				return true
	return false


func _dot(img: Image, p: Vector2, scale: int, col: Color, r: int) -> void:
	var px := int((p.x - L.MAP_MIN.x) * scale / 2.0)
	var py := int((p.y - L.MAP_MIN.y) * scale / 2.0)
	for dx in range(-r, r + 1):
		for dy in range(-r, r + 1):
			if px + dx >= 0 and py + dy >= 0 and px + dx < img.get_width() and py + dy < img.get_height():
				img.set_pixel(px + dx, py + dy, col)


# ------------------------------------------------------------------ tiện ích

func _group(parent: Node, n: String) -> Node3D:
	var g := Node3D.new()
	g.name = n
	_add(parent, g)
	return g


func _add(parent: Node, n: Node) -> void:
	parent.add_child(n)
	n.owner = _root
	_own(n)


func _own(n: Node) -> void:
	if n.scene_file_path != "":
		return
	for c in n.get_children():
		c.owner = _root
		_own(c)
