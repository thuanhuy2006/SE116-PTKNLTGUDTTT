class_name ForestNightGameplay
extends RefCounted

## Cơ chế + quái + câu đố cho map Rừng đêm (blockout) – ForestNightBuilder gọi `build()` sau địa hình / cây / nước.
## Theo Claude Doc "Đặc tả map Rừng đêm (bản làm lại)":
##   - Xuất phát ở checkpoint trong bãi trăng an toàn (không quái, không sương); đi một đoạn ngắn tới LỒNG ĐOM ĐÓM đầu
##     tiên mới nhận đàn đom đóm (FireflySwarm) – chưa có đàn thì không vào được sương
##   - Sương đặc như bóng tối (NightFog solid + tall): không có ánh sáng thì không thấy đường
##   - Lồng đom đóm (FireflyCage) = điểm nạp · đèn lồng (FireflyLamp) = nguồn sáng cố định tốn đom đóm
##   - Gai bóng tối (ShadowBramble) chặn lối trong sương, tan khi vùng sáng các đèn đã thắp phủ kín bề rộng gai
##   - Đom đóm dẫn đường dọc đường chính (FireflyGuide) thay cho chữ gợi ý; nấm phát quang xanh viền lối mòn
##   - P1, P2, P3 chơi được; P4, P6 bản tạm; P5 và miniboss để khung chờ
## Tọa độ: mét thế giới như tools/forest_night_layout.gd. Vị trí lệch khỏi ô đi được thì in cảnh báo.

const SMITH := preload("res://entities/npc/smith/smith_npc.gd")
const L := preload("res://tools/forest_night_layout.gd")

## Quái gắn với ánh sáng (map Rừng đêm)
const S_SHADOW_SPIDER := "res://entities/enemies/forest/shadow_spider.gd"   # F2: phục kích từ sương, không vào ánh sáng
const S_LIGHT_EATER := "res://entities/enemies/forest/light_eater.gd"       # F3: hút đom đóm từ xa rồi ôm chạy
const S_LAMP_SNUFFER := "res://entities/enemies/forest/lamp_snuffer.gd"     # F4: dập đèn lồng

## Sương theo khu: [tên, x0, z0, x1, z1] – khu 0, 1, 3 (Suối gãy – P2), 5, 8, 9, 11 không sương (nghỉ / đánh quái / đấu trường)
const FOGS := [
	["Fog_Z2", 44, 120, 80, 146],
	["Fog_Z4", -2, 42, 64, 90],
	["Fog_Z6", 104, 86, 182, 148],
	["Fog_Z8", 140, 13, 219, 75],   # P5: sóng sương (FogWave), không phải sương thường trực
	["Fog_Z10", 24, 2, 76, 40],
]
const FOG_COLOR := Color(0.3, 0.35, 0.47)

## Lồng đom đóm (điểm nạp): [x, z] – lồng đầu tiên trao đàn đom đóm
## Về checkpoint là MẤT đàn (phải mở lồng lại) → checkpoint đặt ngay cạnh lồng (CP4 – cửa Rừng nấm, CP5); bãi Suối gãy
## (CP2, không sương) không có lồng – lồng nằm ngay đầu bên kia cầu cây đổ, cửa vào Thung lũng sương
## Lồng đom đóm (điểm nạp): [x, z] – lồng đầu tiên trao đàn đom đóm
const CAGES := [[82, 146], [34, 86], [98, 98], [164, 82], [131, 28], [92, 50], [64, 30], [58, 14]]

var b: ForestNightBuilder
var gp: Node3D
var warnings := 0
## Đèn đã đặt: [Vector2(x, z), bán kính sáng]
var _lamps: Array = []


func _init(builder: ForestNightBuilder) -> void:
	b = builder


func build() -> void:
	gp = b._gp
	_firefly_core()
	_checkpoints()
	_zone1_2()
	_zone3()
	_zone4()
	_zone5()
	_zone6()
	_zone7()
	_zone8()
	_zone9_10()
	_zone11()
	_path_glow()   # sau khi đặt đèn – nấm chừa chỗ quanh đèn / gai
	_chests()
	if warnings > 0:
		push_warning("ForestNightGameplay: %d vị trí không nằm trên ô đi được (xem cảnh báo ở trên)" % warnings)


# =====================================================================
# Tiện ích
# =====================================================================

func _ok(x: float, z: float, what: String) -> void:
	var i := clampi(roundi((x + b.V_OX) / b.FS), 0, b._fw - 1)
	var j := clampi(roundi((z + b.V_OZ) / b.FS), 0, b._fd - 1)
	var k: int = b._fk[j * b._fw + i]
	if k != ForestMainBuilder.K_GROUND and k != ForestMainBuilder.K_STAIR:
		warnings += 1
		push_warning("ForestNightGameplay: %s tại (%.1f, %.1f) không nằm trên ô đi được (kind %d)" % [what, x, z, k])


func _enemy(parent: Node, script_path: String, x: float, z: float, yaw := 0.0) -> Node3D:
	_ok(x, z, script_path.get_file())
	return b._enemy(parent, script_path, x, z, yaw, true)


func _checkpoint(n: int, x: float, z: float) -> Node3D:
	_ok(x, z, "checkpoint")
	var cp: Node3D = (load(ForestMainBuilder.CHECKPOINT_MODEL) as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	cp.name = "Checkpoint%02d" % n
	cp.position = b._p(x, z)
	b._add(gp, cp)
	return cp


## Đèn lồng tại (x, z); `corridor_len` > 0: làn sáng chạy từ đèn dọc đường chính về phía trước bấy nhiêu mét
func _lamp(parent: Node3D, n: String, x: float, z: float, corridor_len := 24.0, cost := 4) -> FireflyLamp:
	_ok(x, z, "lamp " + n)
	var l := FireflyLamp.new()
	l.name = n
	l.cost = cost
	l.position = b._p(x, z) - b._offset(parent)
	if corridor_len > 0.0:
		l.corridor = _corridor(x, z, corridor_len)
	b._add(parent, l)
	_lamps.append([Vector2(x, z), l.clear_radius])
	return l


## Dải đường làn sáng: từ chân đèn ra điểm gần nhất trên đường chính rồi theo đường chính về phía trước `length` m
func _corridor(x: float, z: float, length: float) -> PackedVector3Array:
	var route := _route()
	var cum := PackedFloat32Array([0.0])
	for i in range(1, route.size()):
		cum.append(cum[i - 1] + Vector2(route[i].x - route[i - 1].x, route[i].z - route[i - 1].z).length())
	var q := Vector2(x, z)
	var best := INF
	var d0 := 0.0
	for i in route.size() - 1:
		var a := Vector2(route[i].x, route[i].z)
		var c := Vector2(route[i + 1].x, route[i + 1].z)
		var p := Geometry2D.get_closest_point_to_segment(q, a, c)
		if q.distance_to(p) < best:
			best = q.distance_to(p)
			d0 = cum[i] + a.distance_to(p)
	var out := PackedVector3Array([b._p(x, z, 0.0)])
	var d := d0
	while d <= minf(d0 + length, cum[cum.size() - 1]):
		for i in route.size() - 1:
			if d <= cum[i + 1]:
				var seg := cum[i + 1] - cum[i]
				var pt := route[i].lerp(route[i + 1], 0.0 if seg <= 0.0 else (d - cum[i]) / seg)
				out.append(b._p(pt.x, pt.z, 0.0))
				break
		d += 2.0
	return out


## Gai bóng tối cắt ngang lối đi tại (x, z), rộng w, theo hướng đi (tx, tz). Không nối với đèn nào: gai tan khi vùng sáng
## các đèn đã thắp phủ kín bề rộng → builder kiểm tra các đèn đã đặt có đủ sức phủ kín không, thiếu thì cảnh báo (gọi SAU
## khi đặt đèn).
func _bramble(parent: Node3D, n: String, x: float, z: float, w: float, tx: float, tz: float) -> ShadowBramble:
	_ok(x, z, "bramble " + n)
	var br := ShadowBramble.new()
	br.name = n
	br.width = w
	br.position = b._p(x, z) - b._offset(parent)
	br.rotation.y = atan2(-tz, tx) + PI * 0.5   # trục X cục bộ vuông góc hướng đi
	b._add(parent, br)
	var axis := br.transform.basis.x
	for off in ShadowBramble.segment_offsets(w):
		var q := Vector2(x + axis.x * off, z + axis.z * off)
		var ok := false
		for l: Array in _lamps:
			if q.distance_to(l[0]) <= l[1]:
				ok = true
				break
		if not ok:
			warnings += 1
			push_warning("ForestNightGameplay: %s – đoạn gai tại (%.1f, %.1f) không đèn nào phủ tới, gai sẽ không bao giờ tan" % [n, q.x, q.y])
	return br


## Vùng popup gợi ý trên HUD (HintStone không có đá): vào vùng thì hiện, ra thì ẩn
func _hint_zone(parent: Node3D, x: float, z: float, size: float, text: String) -> void:
	var h := b._area("HintZone_%d_%d" % [int(x), int(z)], ForestMainBuilder.S_HINT, Vector3(size, 4, size))
	h.position = b._p(x, z, 2.0) - b._offset(parent)
	h.set("text", text)
	b._add(parent, h)


## Khúc gỗ đổ nằm ngang lối (nhảy qua được, cao ~0,8 m) – dạy nhảy
func _log_obstacle(parent: Node3D, n: String, x: float, z: float, length: float) -> void:
	_ok(x, z, "log")
	var body := StaticBody3D.new()
	body.name = n
	body.position = b._p(x, z) - b._offset(parent)
	b._add(parent, body)
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.8, 0.8, length)
	b._collider(body, bs, Vector3(0, 0.4, 0))
	var mi := b._mesh("Log", b._cyl(0.4, 0.42, length), b._mat("log", Color(0.36, 0.25, 0.16)), Vector3(0, 0.4, 0), Vector3(PI / 2, 0, 0))
	b._add(body, mi)


## Nhóm thưởng ẩn tới khi đèn `lamp` sáng; `fill` đặt rương / Hổ phách vào nhóm
func _reveal(parent: Node3D, lamp: Node3D, x: float, z: float, fill: Callable) -> LightReveal:
	_ok(x, z, "reveal")
	var r := LightReveal.new()
	r.name = "Reveal_%s" % lamp.name
	r.position = b._p(x, z) - b._offset(parent)
	b._add(parent, r)
	fill.call(r)
	r.lamp = r.get_path_to(lamp)
	return r


func _route() -> PackedVector3Array:
	var out := PackedVector3Array()
	for p in L.MAIN_ROUTE:
		out.append(b._p(p[0], p[1], 0.0))
	return out


# =====================================================================
# Đàn đom đóm, dẫn đường, sương, lồng
# =====================================================================

func _firefly_core() -> void:
	var g := b._group(gp, "Fireflies")
	var swarm := FireflySwarm.new()
	swarm.name = "FireflySwarm"
	b._add(g, swarm)
	var guide := FireflyGuide.new()
	guide.name = "FireflyGuide"
	guide.route = _route()
	b._add(g, guide)
	var fogs := b._group(g, "Fog")
	for f in FOGS:
		var fog: NightFog = NightFog.new() if f[0] != "Fog_Z8" else FogWave.new()
		if fog is FogWave:
			# hàng đi về ĐÔNG chạy ngược chiều sóng (mất ~3 s) nên chu kỳ dài hơn; hàng đi về TÂY thì ngắn dần
			(fog as FogWave).segments = [[60, 200, 13.0], [45.2, 60, 10.0], [28, 45.2, 13.0], [-50, 28, 8.0]]
		fog.name = f[0]
		fog.rect = Vector4(f[1], f[2], f[3], f[4])
		fog.floor_y = b._y(0)
		fog.density = 0.96
		fog.solid = 0.8
		fog.light_tint = Color(1.0, 0.85, 0.55, 0.22)
		fog.tall = true
		fog.player_radius = 0.0
		fog.fog_color = FOG_COLOR
		fog.harmless = f[0] == "Fog_Z2"   # lối sương hướng dẫn đầu map: không cắn
		b._add(fogs, fog)
	var cages := b._group(g, "Cages")
	for i in CAGES.size():
		var p: Array = CAGES[i]
		_ok(p[0], p[1], "cage %d" % i)
		var c := FireflyCage.new()
		c.name = "Cage%02d" % (i + 1)
		c.grants_swarm = i == 0
		c.position = b._p(p[0], p[1])
		b._add(cages, c)


## Nấm phát quang ven ĐƯỜNG CHÍNH (màu lạnh, khác màu ấm của đom đóm / đèn / lồng = thứ tương tác được): ngoài sương sáng
## sẵn; trong sương ngủ, ánh sáng chạm tới mới thức (xem GlowPath). Mỗi cụm: thân (glow_shroom) + ánh sáng hắt ra
## (glow_cast; điện thoại: glow_pool) + quầng xuyên sương (glow_halo). Không đèn thật, mỗi lớp một MultiMesh cho cả map.
const GLOW_SHROOMS := [
	["res://assets/models/jungle/mushroom/ink_caps/inkcaps_group.glb", 1.1],
	["res://assets/models/jungle/mushroom/ink_caps/ink1_inkcap.glb", 0.75],
	["res://assets/models/jungle/mushroom/rosy_bonnet/rosybonnet_bunch.glb", 0.9],
	["res://assets/models/jungle/mushroom/rosy_bonnet/rosybonnet_small.glb", 0.6],
	["res://assets/models/jungle/mushroom/champignon/champignon_bunch.glb", 0.8],
	["res://assets/models/jungle/mushroom/champignon/champignon_small.glb", 0.55],
]
const GLOW_COLOR := Color(0.35, 0.95, 1.0)
## Bán kính ánh sáng nấm hắt ra (m)
const GLOW_RADIUS := 4.2
## Cách nhau dọc đường chính (m): trong sương thưa (nấm ngủ, thức dần theo ánh sáng), ngoài sương dày hơn để dẫn đường
const GLOW_STEP_FOG := 8.5
const GLOW_STEP_OUT := 4.5


func _path_glow() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4417
	var per_kind: Array = []      # loại nấm → [[Transform3D, chỉ số cụm], ...]
	for k in GLOW_SHROOMS.size():
		per_kind.append([])
	var clumps := PackedVector3Array()
	_route_clumps(clumps, per_kind, rng)
	print("Nấm dẫn đường: %d cụm" % clumps.size())
	var g := GlowPath.new()
	g.name = "PathGlow"
	g.clumps = clumps
	b._add(gp, g)
	var shroom_shader: Shader = load("res://assets/shaders/glow_shroom.gdshader")
	for k in GLOW_SHROOMS.size():
		var items: Array = per_kind[k]
		if items.is_empty():
			continue
		var path: String = GLOW_SHROOMS[k][0]
		var parts: Array = b._decor_parts(path)
		# chuẩn hóa chiều cao model về `GLOW_SHROOMS[k][1]` m, đáy chạm đất
		var box := AABB()
		for pi in parts.size():
			var bb: AABB = (parts[pi][1] as Transform3D) * (parts[pi][0] as Mesh).get_aabb()
			box = bb if pi == 0 else box.merge(bb)
		var fit := Transform3D(Basis.from_scale(Vector3.ONE * (GLOW_SHROOMS[k][1] / maxf(box.size.y, 0.01))), Vector3.ZERO)
		fit.origin = -Vector3(0, box.position.y, 0) * fit.basis.get_scale().y
		var idx := PackedInt32Array()
		for it in items:
			idx.append(int(it[1]))
		for pi in parts.size():
			var mesh: Mesh = parts[pi][0]
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_custom_data = true
			mm.mesh = mesh
			mm.instance_count = items.size()
			for i in items.size():
				mm.set_instance_transform(i, (items[i][0] as Transform3D) * fit * (parts[pi][1] as Transform3D))
				mm.set_instance_custom_data(i, Color(0, 0, 0, 0))
			var mmi := MultiMeshInstance3D.new()
			mmi.name = "Glow_%s_%d" % [path.get_file().get_basename(), pi]
			mmi.multimesh = mm
			var base: Material = parts[pi][2] if parts[pi][2] else mesh.surface_get_material(0)
			var sm := ShaderMaterial.new()
			sm.shader = shroom_shader
			sm.set_shader_parameter("glow_color", GLOW_COLOR)
			if base is StandardMaterial3D and (base as StandardMaterial3D).albedo_texture:
				sm.set_shader_parameter("albedo_tex", (base as StandardMaterial3D).albedo_texture)
			mmi.material_override = sm
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mmi.set_meta("clump_idx", idx)
			b._add(g, mmi)
	# quầng trên đất (điện thoại) · khối hắt sáng (máy tính) · quầng xuyên sương – mỗi cụm một instance
	var qm := PlaneMesh.new()
	qm.size = Vector2(4.4, 4.4)
	_glow_layer(g, "Glow_GroundPools", qm, "res://assets/shaders/glow_pool.gdshader", clumps, 0.05, 0)
	var bm := BoxMesh.new()
	bm.size = Vector3.ONE * GLOW_RADIUS * 2.0
	var cast := _glow_layer(g, "Glow_Cast", bm, "res://assets/shaders/glow_cast.gdshader", clumps, 0.55, 1)
	(cast.material_override as ShaderMaterial).set_shader_parameter("radius", GLOW_RADIUS)
	var hm := QuadMesh.new()
	hm.size = Vector2(3.6, 3.6)
	_glow_layer(g, "Glow_Halo", hm, "res://assets/shaders/glow_halo.gdshader", clumps, 0.7, 20)   # sau 3 lớp sương (10–12)
	GlowPath.store_transforms(g)


func _glow_layer(g: Node3D, n: String, mesh: Mesh, shader: String, clumps: PackedVector3Array, dy: float, priority: int) -> MultiMeshInstance3D:
	var m := ShaderMaterial.new()
	m.shader = load(shader)
	m.set_shader_parameter("glow_color", GLOW_COLOR)
	m.render_priority = priority
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = clumps.size()
	var idx := PackedInt32Array()
	for i in clumps.size():
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, clumps[i] + Vector3(0, dy, 0)))
		mm.set_instance_custom_data(i, Color(0, 0, 0, 0))
		idx.append(i)
	var mmi := MultiMeshInstance3D.new()
	mmi.name = n
	mmi.multimesh = mm
	mmi.material_override = m
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.set_meta("clump_idx", idx)
	b._add(g, mmi)
	return mmi


## Cụm nấm THƯA, so le hai bên đường chính, trong sương `GLOW_STEP_FOG` m một cụm, ngoài sương `GLOW_STEP_OUT` m; nép sát mép lối
## (dò ngang tới chỗ hết đi được). Giữa bãi rộng không có mép gần: đặt cách tim đường 3 m (trong sương) / 4 m (ngoài).
## Riêng đấu trường Hồ Trăng để trống.
func _route_clumps(clumps: PackedVector3Array, per_kind: Array, rng: RandomNumberGenerator) -> void:
	var side := 1.0
	var since := GLOW_STEP_OUT
	for i in L.MAIN_ROUTE.size() - 1:
		var a := Vector2(L.MAIN_ROUTE[i][0], L.MAIN_ROUTE[i][1])
		var c := Vector2(L.MAIN_ROUTE[i + 1][0], L.MAIN_ROUTE[i + 1][1])
		var dir := (c - a).normalized()
		var nrm := Vector2(-dir.y, dir.x)
		var d := 0.0
		while d < a.distance_to(c):
			var m := a + dir * d
			d += 0.5
			since += 0.5
			var foggy := false
			for f: Array in FOGS:
				if m.x > f[1] and m.x < f[3] and m.y > f[2] and m.y < f[4]:
					foggy = true
			if since < (GLOW_STEP_FOG if foggy else GLOW_STEP_OUT) or m.distance_to(Vector2(118, 22)) < 13.0:
				continue
			for s: float in [side, -side]:
				var edge := 0.0
				while edge < 6.0 and _is_ground(m + nrm * s * (edge + 0.5)):
					edge += 0.5
				var q := m + nrm * s * (maxf(edge - 0.4, 1.2) if edge < 5.0 else (3.0 if foggy else 4.0))
				if not _glow_free(q, clumps, 6.0 if foggy else 3.8):
					continue
				side = -s
				since = 0.0
				var y := b._fine_y(q.x, q.y)
				var ci := clumps.size()
				clumps.append(Vector3(q.x, y, q.y))
				for n in rng.randi_range(2, 3):
					var off := Vector2(rng.randf_range(-0.45, 0.45), rng.randf_range(-0.45, 0.45)) if n > 0 else Vector2.ZERO
					per_kind[rng.randi_range(0, GLOW_SHROOMS.size() - 1)].append([
						Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.85, 1.25)),
							Vector3(q.x + off.x, y, q.y + off.y)), ci])
				break


func _is_ground(q: Vector2) -> bool:
	var i := clampi(roundi((q.x + b.V_OX) / b.FS), 0, b._fw - 1)
	var j := clampi(roundi((q.y + b.V_OZ) / b.FS), 0, b._fd - 1)
	return b._fk[j * b._fw + i] == ForestMainBuilder.K_GROUND


## Chỗ đặt nấm: trên đất đi được, cách cụm khác ≥ `gap` m, cách lồng / đèn ≥ 3 m
func _glow_free(q: Vector2, clumps: PackedVector3Array, gap: float) -> bool:
	if not _is_ground(q):
		return false
	for c in clumps:
		if Vector2(c.x, c.z).distance_to(q) < gap:
			return false
	for c: Array in CAGES:
		if Vector2(c[0], c[1]).distance_to(q) < 3.0:
			return false
	for l: Array in _lamps:
		if q.distance_to(l[0]) < 3.0:
			return false
	return true


func _checkpoints() -> void:
	_checkpoint(1, 146, 157)
	_checkpoint(2, 40, 112)
	_checkpoint(3, 84, 96)
	_checkpoint(4, 101, 93)   # cửa Rừng nấm, cạnh lồng Trại Thợ rèn – trong mê cung không còn lồng nào
	_checkpoint(5, 155, 82)   # trạm nghỉ trước P5, cạnh lồng
	_checkpoint(6, 84, 44)
	var cp := _checkpoint(7, 18, 30)
	# checkpoint trước boss: lưu lại (thoát game giữa trận boss → vào lại ở đây)
	cp.add_to_group(Level.RESUME_GROUP, true)


# =====================================================================
# 1 Bìa rừng trăng – an toàn (không quái, không sương): checkpoint xuất phát → lồng đom đóm đầu tiên
# 2 Lối sương đầu – P1: gai bóng tối chắn lối, thắp đèn bên cạnh → gai rút
# =====================================================================

func _zone1_2() -> void:
	# Bìa rừng: xuất phát an toàn (checkpoint, quái cách xa) → bầy thỏ dạy đánh cơ bản → lồng đom đóm đầu tiên
	# Bãi xuất phát: Sylph đánh thức Foxy, dạy chạy (lời thoại forest_night.arrive) → khúc gỗ đổ dạy nhảy
	var g0 := b._group(gp, "Z0_Start")
	_log_obstacle(g0, "FallenLog", 124, 156.5, 8.0)
	# hướng dẫn nút bấm (chạy / nhảy qua khúc gỗ / chém / lướt) = các bước "guide" trong data/dialogue/forest.json, trigger scene forest_night.tscn
	var g1 := b._group(gp, "Z1_BiaRung")
	_hint_zone(g1, 82, 146, 7.0, "Chém vào lồng để gọi đom đóm")
	_enemy(g1, ForestMainBuilder.S_RABBIT, 93, 153)
	_enemy(g1, ForestMainBuilder.S_RABBIT, 96, 149)
	_enemy(g1, ForestMainBuilder.S_RABBIT, 90, 157)
	b._note(96, 146, "Bầy thỏ dạy đánh cơ bản (cách điểm xuất phát ~15 m, ngoài tầm phát hiện)")
	b._note(82, 141, "Lồng đom đóm đầu tiên – mở lồng mới có đàn đom đóm (chưa có đàn thì không vào được sương)")
	var g2 := b._group(gp, "Z2_LoiSuong")
	# đèn đứng giữa lối, cách gai ~6 m: gặp đèn TRƯỚC gai, chém gai không quét trúng đèn. Sáng rộng hơn đèn thường để phủ hết gai
	var lp1 := _lamp(g2, "Lamp_P1", 56.2, 128.0, 30.0)
	lp1.clear_radius = 9.6
	_lamps[-1][1] = lp1.clear_radius
	_bramble(g2, "Bramble_P1", 51, 124.5, 14.0, -12, -10)
	# lối sương hướng dẫn chỉ có MỘT đèn (không có chỗ tiêu đom đóm khác – đủ đom đóm thắp đèn mở gai)
	b._note(60, 120, "P1 · gai bóng tối chắn lối – thắp đèn cạnh gai (tốn 4 đom đóm) → gai rút")
	# vùng sương đầu tiên KHÔNG có quái – chỉ để làm quen cơ chế thắp đèn


# =====================================================================
# 3 Suối gãy – P2: chặt cây khô (Kiếm) đổ ngang suối làm cầu · lồng nạp ở bờ nam
# =====================================================================

func _zone3() -> void:
	var g := b._group(gp, "Z3_SuoiGay")
	_ok(31.3, 103, "fell tree")
	var t := FellTree.new()
	t.name = "FellTree_P2"
	t.position = b._p(31.3, 102.8) - b._offset(g)
	t.rotation.y = PI   # đổ về hướng bắc (+Z cục bộ → −Z thế giới)
	b._add(g, t)
	b._note(30, 108, "P2 · chém cây khô 3 nhát (Kiếm) → cây đổ ngang suối làm cầu")
	_enemy(g, ForestMainBuilder.S_RABBIT, 22, 110)
	_enemy(g, ForestMainBuilder.S_RABBIT, 34, 106)
	_enemy(g, ForestMainBuilder.S_RABBIT, 16, 104)
	_enemy(g, ForestMainBuilder.S_BOAR, 26, 116, -PI / 2)


# =====================================================================
# 4 Thung lũng sương – P3: dạy "đèn là chỗ trú". Thung lũng rộng (bãi 15–25 m) vòng quanh một lõi rừng, ~90 m từ cửa vào
# (nam) tới gai (đông). Cái khó là mất phương hướng: đi từ hòn đảo sáng này sang hòn đảo kia. Lồng chỉ ở cửa vào, 3 đèn trú
# (2 con) + đèn cổng (4 con); thắp đèn 2 còn làm lộ rương.
# =====================================================================

func _zone4() -> void:
	var g := b._group(gp, "Z4_ThungLung")
	_lamp(g, "Lamp_P3_1", 17, 74.5, 22.0, 2)
	var l2 := _lamp(g, "Lamp_P3_2", 15, 55.5, 24.0, 2)
	_lamp(g, "Lamp_P3_3", 38, 48, 24.0, 2)
	# gai đặt ở chỗ lối ra thắt lại (x 60)
	_lamp(g, "Lamp_P3_B", 57.0, 63.8, 22.0)
	_bramble(g, "Bramble_P3", 60, 64.6, 12.0, 1, 0)
	_reveal(g, l2, 8, 59, func(r: Node3D) -> void:
		b._chest(r, 8, 59, "Rương trong sương", 8))
	_ok(41, 80, "amber Z4")
	b._amber(g, 41, 80, "Hổ phách góc đông", 4)
	b._amber(g, 5, 70, "Hổ phách góc tây", 4)
	b._note(36, 66, "P3 · thung lũng rộng: đi từ đảo sáng này sang đảo sáng kia · 3 đèn trú (2 con), đèn cổng (4 con) mở gai")
	# F2 – nhện bóng tối phục kích giữa các đèn, ngoài vùng sáng
	_enemy(g, S_SHADOW_SPIDER, 28, 75)
	_enemy(g, S_SHADOW_SPIDER, 11, 65)
	_enemy(g, S_SHADOW_SPIDER, 26, 54)
	_enemy(g, S_SHADOW_SPIDER, 50, 55)


# =====================================================================
# 5 Trại Thợ rèn (không sương) – nghỉ · lửa trại · thợ rèn trao Bí kíp · lồng nạp
# =====================================================================

func _zone5() -> void:
	var g := b._group(gp, "Z5_ThoRen")
	_ok(88, 90, "campfire")
	b._campfire(g, 88, 90)
	# bác đứng ngay phía bắc đường chính (tuyến đi cách ~4 m); vào trại là bác gọi – call_radius phủ hết bề rộng trại
	_ok(94, 87.5, "blacksmith")
	var sm: Node3D = SMITH.new()
	sm.name = "Smith"
	sm.set("call_line", "forest.smith_night")
	sm.set("call_radius", 14.5)
	sm.set("warm_forge", true)
	sm.set("visual_scale", 1.35)
	sm.position = b._p(94, 87.5) - b._offset(g)
	b._add(g, sm)


# =====================================================================
# 6 Rừng nấm – P4: MÊ CUNG lối 6 m, bốn nhánh dọc ~185 m, vách cây + nấm khổng lồ, 4 ngã rẽ cụt. Lồng chỉ ở cửa vào.
# Đèn 1 sáng sẵn · 3 đèn trú (2 con) · đèn trong hốc cạnh tổ ong (2 con – chỗ nghỉ của chặng cuối, ong không vào ánh đèn)
# · hổ phách ở ngõ cụt giữa mê cung · đèn cổng (4 con) sát gai lối ra.
# =====================================================================

func _zone6() -> void:
	var g := b._group(gp, "Z6_RungNam")
	var l1 := _lamp(g, "Lamp_P4_1", 123.8, 114, 24.0, 2)
	l1.start_lit = true
	_lamp(g, "Lamp_P4_2", 129, 134.5, 38.0, 2)
	_lamp(g, "Lamp_P4_3", 144, 105, 38.0, 2)
	_lamp(g, "Lamp_P4_4", 159, 134.5, 34.0, 2)
	_lamp(g, "Lamp_P4_Moi", 172.5, 115, 0.0, 2)
	_lamp(g, "Lamp_P4_Cong", 148.9, 89.6, 16.0)
	_bramble(g, "Bramble_P4", 149.5, 86.5, 12.0, 4, -7)
	_ok(110.5, 129, "chest Z6 a")
	b._chest(g, 110.5, 129, "Rương ngõ cụt", 8)
	# ngõ cụt giữa mê cung: chỉ có hổ phách, KHÔNG có đèn – muốn giữ đom đóm thì tự thắp các đèn trú trên đường chính
	_ok(141.3, 119, "amber Z6")
	b._amber(g, 141.3, 119, "Hổ phách ngõ cụt", 4)
	b._note(144, 124, "P4 · mê cung 4 nhánh, 4 ngã rẽ cụt · đèn 1 sáng sẵn, ong lẻ ngay ngoài · đèn mồi cạnh tổ ong · đèn cổng mở gai")
	# F3 – ong hút sáng: con đầu lẻ ở khúc quanh cách mép sáng đèn 1 ~12 m: Foxy ra hẳn trong sương mới thấy nó lao tới → 2 con lẻ → tổ 4 con ở
	# nhánh cuối. Trong sương không đặt quái trâu (Bọ giáp tốn ~14 nhát, đàn chỉ sống 12 s)
	var teacher := _enemy(g, S_LIGHT_EATER, 126.5, 131.5)
	teacher.set("flee_speed", 6.2)   # con dạy: vọt đi nhanh (Foxy chạy ~7,4) – phải đuổi thật mới lấy lại được đom đóm
	teacher.set("flee_far", 13.0)
	_enemy(g, S_LIGHT_EATER, 136, 122)
	_enemy(g, S_LIGHT_EATER, 151, 113)
	_enemy(g, S_LIGHT_EATER, 165, 104)
	_enemy(g, S_LIGHT_EATER, 169, 105)
	_enemy(g, S_LIGHT_EATER, 165, 108)
	_enemy(g, S_LIGHT_EATER, 169, 109)
	_giant_mushrooms(g)


## Nấm khổng lồ mọc trong vách mê cung (không phát sáng, không va chạm – vách đã có ForestWall chặn). Chỉ đặt ở vách phía
## bắc / đông / tây lối đi; phía nam bỏ trống để không che Foxy. Mỗi loại nấm một MultiMesh.
func _giant_mushrooms(parent: Node3D) -> void:
	var kinds := ["fly_agaric/large_fly_agaric", "amethyst_deceiver/amethyst_xlarge", "death_cap/deathcap_large"]
	var rng := RandomNumberGenerator.new()
	rng.seed = 6104
	var spots: Array = []
	for pd in L.PATHS:
		if not String(pd[0]).begins_with("Khu6_"):
			continue
		var pts: PackedVector2Array = b.paths[pd[0]]
		for i in range(0, pts.size() - 1, 3):
			var dir := (pts[i + 1] - pts[i]).normalized()
			for s: float in [-1.0, 1.0]:
				var n := Vector2(-dir.y, dir.x) * s
				if n.y > 0.35:
					continue
				var e := 0.5
				while e < 8.0 and _is_ground(pts[i] + n * e):
					e += 0.5
				var q := pts[i] + n * (e + rng.randf_range(0.7, 1.3))
				# lối khác ở ngay phía bắc cây nấm (nấm thành ra nằm phía nam lối đó) → bỏ
				if _is_ground(q) or _is_ground(q + Vector2(0, -2.0)) or _is_ground(q + Vector2(0, -4.0)):
					continue
				var free := true
				for o: Array in spots:
					free = free and (o[0] as Vector2).distance_to(q) > 4.5
				if free:
					spots.append([q, rng.randi_range(0, kinds.size() - 1), rng.randf_range(2.0, 3.2), rng.randf() * TAU])
	var g := b._group(parent, "GiantMushrooms")
	for k in kinds.size():
		var mine := spots.filter(func(o: Array) -> bool: return o[1] == k)
		if mine.is_empty():
			continue
		var parts: Array = b._decor_parts("res://assets/models/jungle/mushroom/%s.glb" % kinds[k])
		var box := AABB()
		for i in parts.size():
			var bb: AABB = (parts[i][1] as Transform3D) * (parts[i][0] as Mesh).get_aabb()
			box = bb if i == 0 else box.merge(bb)
		for i in parts.size():
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = parts[i][0]
			mm.instance_count = mine.size()
			for j in mine.size():
				var o: Array = mine[j]
				var q: Vector2 = o[0]
				var sc: float = o[2] / maxf(box.size.y, 0.01)
				var xf := Transform3D(Basis(Vector3.UP, o[3]).scaled(Vector3.ONE * sc), Vector3(q.x, b._fine_y(q.x, q.y) - 0.1, q.y))
				mm.set_instance_transform(j, xf * Transform3D(Basis.IDENTITY, Vector3(0, -box.position.y, 0)) * (parts[i][1] as Transform3D))
			var mmi := MultiMeshInstance3D.new()
			mmi.name = "Giant_%s_%d" % [String(kinds[k]).get_file(), i]
			mmi.multimesh = mm
			if parts[i][2]:
				mmi.material_override = parts[i][2]
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			b._add(g, mmi)
	print("Nấm khổng lồ: %d cây" % spots.size())


# =====================================================================
# 7 Trạm nghỉ (không sương, không quái): CP5, lồng; đứng đây thấy sóng lăn qua Rừng già
# 8 Rừng già – P5 SÓNG SƯƠNG (FogWave): sương dày, zig-zag bốn hàng, mò từ hốc cây này sang hốc cây kia giữa hai đợt sóng. Mỗi chỗ
# trú = hốc cây chữ C (chắn sóng, mở về tây) + một đèn 2 con: thắp lên thì cả vùng sáng chắn được sóng và là trạm nạp. Chưa
# thắp thì đom đóm vẫn tàn trong hốc. Chu kỳ sóng theo hàng 13 / 10 / 13 / 8 s. Trong khu không có lồng.
# =====================================================================

const LAMP_SHELTER_RADIUS := 4.5

func _zone7() -> void:
	var g := b._group(gp, "Z7_TramNghi")
	_hint_zone(g, 162, 72, 7.0, "Sóng sương tới thì nấp vào hốc cây!")
	b._note(158, 80, "Trạm nghỉ – không sương, không quái: CP5 + lồng, nhìn sóng lăn qua phía bắc")
	var z := b._group(gp, "Z8_RungGia")
	for i in L.WAVE_SHELTERS.size():
		var r: Array = L.WAVE_SHELTERS[i]
		_ok(r[0], r[1], "wave shelter %d" % (i + 1))
		var s := WaveShelter.new()
		s.name = "HollowTrunk%02d" % (i + 1)
		s.position = b._p(r[0], r[1]) - b._offset(z)
		b._add(z, s)
		var l := _lamp(z, "Lamp_P5_%d" % (i + 1), r[0] + 1.2, r[1] - 0.6, 18.0, 2)
		l.clear_radius = LAMP_SHELTER_RADIUS
	_lamp(z, "Lamp_P5_Cong", 147.4, 25.2, 0.0)
	_bramble(z, "Bramble_P5", 144.4, 25, 12.0, -1, 0)
	b._note(186, 58, "P5 · sóng sương đông → tây 10 m/s: sương dày → gió hút quang 2 s → sóng → dày lại · 6 hốc cây, mỗi hốc một đèn")
	_enemy(z, S_SHADOW_SPIDER, 184, 53.5)
	_enemy(z, S_SHADOW_SPIDER, 160, 26.5)


# =====================================================================
# 8 Hồ Trăng – đấu trường miniboss Bướm đêm (khung chờ): 4 đèn quanh vành, lồng nạp ở cửa vào
# =====================================================================

func _zone8() -> void:
	var g := b._group(gp, "Z8_HoTrang")
	_lamp(g, "Lamp_Moth_N", 118, 12, 0.0)
	_lamp(g, "Lamp_Moth_E", 129, 22, 0.0)
	_lamp(g, "Lamp_Moth_S", 118, 33, 0.0)
	_lamp(g, "Lamp_Moth_W", 107, 22, 0.0)
	b._note(118, 22, "MINIBOSS BƯỚM ĐÊM (khung chờ) – thắp đèn: bướm lao vào đèn và bị choáng")


# =====================================================================
# 9 Khoảng nghỉ → 10 Mê lộ sương cổ – P6 (bản tạm): 3 đèn sát cổng phủ kín gai → cổng tan
# =====================================================================

func _zone9_10() -> void:
	var g := b._group(gp, "Z10_MeLo")
	# Cổng gai cổ rộng 24 m: đèn bắc / giữa / nam sát cổng, mỗi đèn làm héo phần gai trong vùng sáng của nó – đủ 3 mới kín
	_lamp(g, "Lamp_P6_1", 36, 15, 0.0)
	_lamp(g, "Lamp_P6_2", 36, 31, 0.0)
	_lamp(g, "Lamp_P6_3", 36, 23, 0.0)
	_bramble(g, "Bramble_Boss", 33, 23, 24.0, -1, 0)
	b._note(50, 34, "P6 · 3 đèn sát cổng phủ kín gai → cổng tan; Mắt Dập Đèn tìm tới đèn đã thắp để dập – chém để ngắt")
	# F3 + F4 – ong hút sáng + Mắt Dập Đèn quanh 3 đèn cổng boss
	_enemy(g, ForestMainBuilder.S_WOLF, 64, 22)
	_enemy(g, S_LIGHT_EATER, 68, 18)
	_enemy(g, S_LIGHT_EATER, 50, 30)
	_enemy(g, S_LAMP_SNUFFER, 54, 34)
	_enemy(g, S_LAMP_SNUFFER, 50, 11)
	_enemy(g, ForestMainBuilder.S_BRAMBLE_WARDEN, 40, 24)


# =====================================================================
# 11 Cổ thụ Mẹ – hốc cây = đường hầm một chiều sang màn boss
# =====================================================================

func _zone11() -> void:
	var g := b._group(gp, "Z11_CoThu")
	_ok(12, 18, "tunnel mouth")
	var tunnel := RegionPortal.new()
	tunnel.name = "TreeTunnel_ToBoss"
	tunnel.show_visual = false
	tunnel.radius = 1.3
	tunnel.position = b._p(12, 15.8) - b._offset(g)
	tunnel.target_scene = "res://levels/forest/forest_boss.tscn"
	tunnel.target_portal = "SpawnPoint"
	tunnel.one_way = true
	tunnel.tunnel_size = Vector2(3.4, 6.0)
	tunnel.announce_distance = 18.0
	b._add(g, tunnel)


func _chests() -> void:
	var g := b._group(gp, "Chests")
	_ok(12, 132, "chest Z3")
	b._chest(g, 12, 132, "Rương bên suối", 10)
	_ok(164, 146, "chest Z6")
	b._chest(g, 164, 146, "Rương rừng nấm", 10)
	_ok(151, 50, "chest Z8")
	b._chest(g, 151, 50, "Rương rừng già", 10)
