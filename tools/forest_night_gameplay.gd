class_name ForestNightGameplay
extends RefCounted

## Cơ chế + quái + câu đố cho map Rừng đêm (blockout) – ForestNightBuilder gọi `build()` sau địa hình / cây / nước.
## Theo Claude Doc "Đặc tả map Rừng đêm (bản làm lại)":
##   - Xuất phát ở checkpoint trong bãi trăng an toàn (không quái, không sương); đi một đoạn ngắn tới LỒNG ĐOM ĐÓM đầu
##     tiên mới nhận đàn đom đóm (FireflySwarm) – chưa có đàn thì không vào được sương
##   - Sương đặc như bóng tối (NightFog solid + tall): không có ánh sáng thì không thấy đường
##   - Lồng đom đóm (FireflyCage) = điểm nạp · đèn lồng (FireflyLamp) = nguồn sáng cố định tốn đom đóm
##   - Gai bóng tối (ShadowBramble) chặn lối trong sương, chỉ co rút khi đèn lồng gần đó được thắp → đèn có mục đích
##   - Đom đóm dẫn đường dọc đường chính (FireflyGuide) thay cho chữ gợi ý; nấm phát quang xanh viền lối mòn
##   - P1, P2, P3 chơi được; P4, P6 bản tạm "thắp đủ đèn → gai rút"; P5 và miniboss để khung chờ
## Tọa độ: mét thế giới như tools/forest_night_layout.gd. Vị trí lệch khỏi ô đi được thì in cảnh báo.

const L := preload("res://tools/forest_night_layout.gd")

## Quái gắn với ánh sáng (map Rừng đêm)
const S_SHADOW_SPIDER := "res://entities/enemies/forest/shadow_spider.gd"   # F2: phục kích từ sương, không vào ánh sáng
const S_LIGHT_EATER := "res://entities/enemies/forest/light_eater.gd"       # F3: bị ánh sáng hút, cướp đom đóm
const S_LAMP_SNUFFER := "res://entities/enemies/forest/lamp_snuffer.gd"     # F4: dập đèn lồng

## Sương theo khu: [tên, x0, z0, x1, z1] – khu 0, 1, 3 (Suối gãy – P2), 5, 8, 9, 11 không sương (nghỉ / đánh quái / đấu trường)
const FOGS := [
	["Fog_Z2", 44, 120, 80, 146],
	["Fog_Z4", 18, 48, 64, 88],
	["Fog_Z6", 114, 86, 170, 132],
	["Fog_Z7", 132, 36, 192, 84],
	["Fog_Z10", 24, 2, 76, 40],
]
const FOG_COLOR := Color(0.3, 0.35, 0.47)

## Lồng đom đóm (điểm nạp): [x, z] – lồng đầu tiên trao đàn đom đóm
## Về checkpoint là MẤT đàn (phải mở lồng lại) → checkpoint nằm trong sương đặt ngay cạnh lồng (CP4 – lồng giữa Rừng
## nấm, CP5); bãi Suối gãy
## (CP2, không sương) không có lồng – lồng nằm ngay đầu bên kia cầu cây đổ, cửa vào Thung lũng sương
## Lồng đom đóm (điểm nạp): [x, z] – lồng đầu tiên trao đàn đom đóm
const CAGES := [[82, 146], [34, 86], [98, 98], [142, 110], [174, 60], [147, 50], [131, 36], [92, 50], [64, 30], [58, 14]]

var b: ForestNightBuilder
var gp: Node3D
var warnings := 0


func _init(builder: ForestNightBuilder) -> void:
	b = builder


func build() -> void:
	gp = b._gp
	_firefly_core()
	_path_glow()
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


## Gai bóng tối cắt ngang lối đi tại (x, z), rộng w, theo hướng đi (tx, tz). `lamps` trống = đèn nào soi tới cũng mở
func _bramble(parent: Node3D, n: String, x: float, z: float, w: float, tx: float, tz: float, lamps: Array = []) -> ShadowBramble:
	_ok(x, z, "bramble " + n)
	var br := ShadowBramble.new()
	br.name = n
	br.width = w
	br.position = b._p(x, z) - b._offset(parent)
	br.rotation.y = atan2(-tz, tx) + PI * 0.5   # trục X cục bộ vuông góc hướng đi
	b._add(parent, br)
	var paths: Array[NodePath] = []
	for l: Node in lamps:
		paths.append(br.get_path_to(l))
	br.lamps = paths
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
		var fog := NightFog.new()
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


## Nấm phát quang xanh lơ viền hai bên lối mòn (đường nối giữa các khu) – lối đi sáng hơn nền một bậc, màu lạnh
## (khác màu ấm của đom đóm / đèn / lồng = thứ tương tác được). Model nấm có sẵn (Ink caps, Rosy bonnet, Champignon –
## assets/models/jungle/mushroom) + vật liệu phát sáng xanh lơ, mỗi cụm có quầng sáng mờ trên đất. Gộp MultiMesh theo
## từng loại (không đèn thật) → vài lần vẽ cho cả map. Nằm dưới sương: chỉ thấy khi có ánh sáng.
const GLOW_SHROOMS := [
	["res://assets/models/jungle/mushroom/ink_caps/inkcaps_group.glb", 1.1],
	["res://assets/models/jungle/mushroom/ink_caps/ink1_inkcap.glb", 0.75],
	["res://assets/models/jungle/mushroom/rosy_bonnet/rosybonnet_bunch.glb", 0.9],
	["res://assets/models/jungle/mushroom/rosy_bonnet/rosybonnet_small.glb", 0.6],
	["res://assets/models/jungle/mushroom/champignon/champignon_bunch.glb", 0.8],
	["res://assets/models/jungle/mushroom/champignon/champignon_small.glb", 0.55],
]
const GLOW_COLOR := Color(0.35, 0.95, 1.0)


func _path_glow() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4417
	var per_kind: Array = []      # loại nấm → [[Transform3D, chỉ số cụm], ...]
	for k in GLOW_SHROOMS.size():
		per_kind.append([])
	var clumps := PackedVector3Array()
	for pd in L.PATHS:
		if String(pd[0]).contains("Pocket"):
			continue
		var pts: PackedVector2Array = b.paths[pd[0]]
		var half: float = pd[2] * 0.5 + 0.5
		var acc := 0.0
		for i in pts.size() - 1:
			var a := pts[i]
			var c := pts[i + 1]
			var seg := a.distance_to(c)
			var dir := (c - a) / maxf(seg, 0.001)
			var nrm := Vector2(-dir.y, dir.x)
			while acc < seg:
				var m := a + dir * acc
				for side in [-1.0, 1.0]:
					var q: Vector2 = m + nrm * side * (half + rng.randf_range(-0.2, 0.6))
					var y := b._fine_y(q.x, q.y)
					var ci := clumps.size()
					clumps.append(Vector3(q.x, y, q.y))
					# cụm 1–2 cây nấm
					for n in rng.randi_range(1, 2):
						var off := Vector2(rng.randf_range(-0.35, 0.35), rng.randf_range(-0.35, 0.35)) if n > 0 else Vector2.ZERO
						per_kind[rng.randi_range(0, GLOW_SHROOMS.size() - 1)].append([
							Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.8, 1.2)),
								Vector3(q.x + off.x, y, q.y + off.y)), ci])
				acc += rng.randf_range(3.2, 4.2)
			acc -= seg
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
	# quầng sáng xanh lơ trên đất dưới mỗi cụm (sáng theo mức thức của cụm)
	var qm := PlaneMesh.new()
	qm.size = Vector2(3.0, 3.0)
	var pm := ShaderMaterial.new()
	pm.shader = load("res://assets/shaders/glow_pool.gdshader")
	pm.set_shader_parameter("glow_color", GLOW_COLOR)
	var pmm := MultiMesh.new()
	pmm.transform_format = MultiMesh.TRANSFORM_3D
	pmm.use_custom_data = true
	pmm.mesh = qm
	pmm.instance_count = clumps.size()
	var pidx := PackedInt32Array()
	for i in clumps.size():
		pmm.set_instance_transform(i, Transform3D(Basis.IDENTITY, clumps[i] + Vector3(0, 0.05, 0)))
		pmm.set_instance_custom_data(i, Color(0, 0, 0, 0))
		pidx.append(i)
	var pmi := MultiMeshInstance3D.new()
	pmi.name = "Glow_GroundPools"
	pmi.multimesh = pmm
	pmi.material_override = pm
	pmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pmi.set_meta("clump_idx", pidx)
	b._add(g, pmi)


func _checkpoints() -> void:
	_checkpoint(1, 146, 157)
	_checkpoint(2, 40, 112)
	_checkpoint(3, 84, 96)
	_checkpoint(4, 145, 113)   # cạnh lồng giữa Rừng nấm (một lồng dùng chung cho checkpoint và 3 đèn)
	_checkpoint(5, 144, 52)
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
	# hướng dẫn điều khiển = popup HUD ngắn (không dừng game, không khung thoại)
	_hint_zone(g0, 146, 159, 9.0, "Di chuyển: W A S D")
	_hint_zone(g0, 127, 156.5, 7.0, "Nhảy: Space")
	var g1 := b._group(gp, "Z1_BiaRung")
	_hint_zone(g1, 100, 154, 16.0, "Chém: chuột trái (3 nhát liền) · Lướt né: chuột phải")
	_hint_zone(g1, 82, 146, 7.0, "Lồng đom đóm: chém hoặc bấm T để thả – đom đóm soi đường trong sương")
	_enemy(g1, ForestMainBuilder.S_RABBIT, 93, 153)
	_enemy(g1, ForestMainBuilder.S_RABBIT, 96, 149)
	_enemy(g1, ForestMainBuilder.S_RABBIT, 90, 157)
	b._note(96, 146, "Bầy thỏ dạy đánh cơ bản (cách điểm xuất phát ~15 m, ngoài tầm phát hiện)")
	b._note(82, 141, "Lồng đom đóm đầu tiên – mở lồng mới có đàn đom đóm (chưa có đàn thì không vào được sương)")
	var g2 := b._group(gp, "Z2_LoiSuong")
	var lp1 := _lamp(g2, "Lamp_P1", 57.4, 124.6, 30.0)
	_bramble(g2, "Bramble_P1", 51, 124.5, 14.0, -12, -10, [lp1])
	# lối sương hướng dẫn chỉ có MỘT đèn (không có chỗ tiêu đom đóm khác – đủ đom đóm thắp đèn mở gai)
	b._note(60, 120, "P1 · gai bóng tối chắn lối – thắp đèn cạnh gai (tốn 4 đom đóm) → gai rút")
	# vùng sương đầu tiên KHÔNG có quái – chỉ để làm quen cơ chế thắp đèn


# =====================================================================
# 3 Suối gãy – P2: chặt cây khô (Kiếm) đổ ngang suối làm cầu · lồng nạp ở bờ nam
# =====================================================================

func _zone3() -> void:
	var g := b._group(gp, "Z3_SuoiGay")
	_ok(30, 103, "fell tree")
	var t := FellTree.new()
	t.name = "FellTree_P2"
	t.position = b._p(30, 103) - b._offset(g)
	t.rotation.y = PI   # đổ về hướng bắc (+Z cục bộ → −Z thế giới)
	b._add(g, t)
	b._note(30, 108, "P2 · chém cây khô 3 nhát (Kiếm) → cây đổ ngang suối làm cầu")
	_enemy(g, ForestMainBuilder.S_RABBIT, 22, 110)
	_enemy(g, ForestMainBuilder.S_RABBIT, 34, 106)
	_enemy(g, ForestMainBuilder.S_RABBIT, 16, 104)
	_enemy(g, ForestMainBuilder.S_BOAR, 26, 116, -PI / 2)


# =====================================================================
# 4 Thung lũng sương – P3: vào với 8 đom đóm (lồng bờ suối). Đèn A giữa thung lũng = trạm nạp năng lượng (sương dày,
# năng lượng chỉ đủ ~20 s); đèn B cạnh lối ra làm gai rút. Lồng gai giam sóc cạnh đèn B (khung chờ)
# =====================================================================

func _zone4() -> void:
	var g := b._group(gp, "Z4_ThungLung")
	var la := _lamp(g, "Lamp_P3_A", 40, 72, 16.0)
	# đèn A (trạm giữa thung lũng) thắp lên thì hiện rương + Hổ phách (thưởng cho việc thắp đèn không chặn đường)
	_reveal(g, la, 37, 69, func(r: Node3D) -> void:
		b._chest(r, 40, 65, "Rương trong sương", 8)
		b._amber(r, 37, 69, "Hổ phách dưới đèn", 4)
		b._amber(r, 43, 69, "Hổ phách dưới đèn", 4))
	var lb := _lamp(g, "Lamp_P3_B", 50, 58, 22.0)
	_bramble(g, "Bramble_P3", 54.5, 62.5, 10.0, 8, 2, [lb])
	_ok(46, 55, "squirrel cage")
	var cage := b._mesh("SquirrelCage_Placeholder", b._cyl(0.9, 0.9, 1.4), b._mat("thorn", Color(0.35, 0.18, 0.4)), b._p(46, 55, 0.7) - b._offset(g))
	b._add(g, cage)
	b._note(44, 50, "P3 · đèn A = trạm nạp giữa sương dày · đèn B mở gai lối ra · lồng giam sóc (khung chờ)")
	# F2 – nhện bóng tối phục kích từ mép tối quanh vùng sáng của Foxy
	_enemy(g, S_SHADOW_SPIDER, 32, 76)
	_enemy(g, S_SHADOW_SPIDER, 48, 72)
	_enemy(g, S_SHADOW_SPIDER, 30, 62)
	_enemy(g, S_SHADOW_SPIDER, 42, 58)


# =====================================================================
# 5 Trại Thợ rèn (không sương) – nghỉ · lửa trại · thợ rèn trao Bí kíp · lồng nạp
# =====================================================================

func _zone5() -> void:
	var g := b._group(gp, "Z5_ThoRen")
	_ok(88, 90, "campfire")
	b._campfire(g, 88, 90)
	_ok(94, 84, "blacksmith")
	b._blacksmith(g, b._p(94, 84))


# =====================================================================
# 6 Rừng nấm phát quang – P4 (bản tạm): thắp đủ 3 đèn quanh lồng giữa → gai lối ra rút · 2 đội bọ + nấm bào tử
# =====================================================================

func _zone6() -> void:
	var g := b._group(gp, "Z6_RungNam")
	var l1 := _lamp(g, "Lamp_P4_1", 128, 106, 12.0)
	var l2 := _lamp(g, "Lamp_P4_2", 144, 122, 0.0)
	var l3 := _lamp(g, "Lamp_P4_3", 156, 100, 16.0)
	_bramble(g, "Bramble_P4", 149.5, 86.5, 12.0, 4, -7, [l1, l2, l3])
	b._note(140, 126, "P4 (bản tạm) · thắp đủ 3 đèn → gai lối ra rút. Bản thật: 4 đá ký hiệu chỉ hiện trong ánh sáng")
	# F3 – ong hút sáng (cướp đom đóm, bị đèn hút) đi cùng bọ giáp
	_enemy(g, ForestMainBuilder.S_BEETLE, 130, 114)
	_enemy(g, S_LIGHT_EATER, 126, 118)
	_enemy(g, S_LIGHT_EATER, 133, 119)
	_enemy(g, ForestMainBuilder.S_BEETLE, 154, 114)
	_enemy(g, S_LIGHT_EATER, 158, 110)
	_enemy(g, S_LIGHT_EATER, 152, 107)


# =====================================================================
# 7 Rừng già – gai chắn lối sang Hồ Trăng, đèn cạnh gai · P5 (khung chờ) · đội hình Sói + Thầy gai + Nhện
# =====================================================================

func _zone7() -> void:
	var g := b._group(gp, "Z7_RungGia")
	_lamp(g, "Lamp_P5_1", 156, 70, 20.0)
	var l52 := _lamp(g, "Lamp_P5_2", 142, 48, 16.0)
	_bramble(g, "Bramble_P5", 138, 43, 10.0, -6, -8, [l52])
	b._note(166, 44, "P5 (khung chờ) · sương trôi theo nhịp gió ~6 s, hốc trú · cây khô chặt làm lối tắt")
	_enemy(g, ForestMainBuilder.S_WOLF, 154, 62)
	_enemy(g, ForestMainBuilder.S_THORN_SEER, 160, 54)
	_enemy(g, ForestMainBuilder.S_SPIDER, 148, 66)
	_enemy(g, ForestMainBuilder.S_WOLF, 168, 52)
	_enemy(g, ForestMainBuilder.S_SICKLE_MANTIS, 162, 68)
	_enemy(g, S_LIGHT_EATER, 150, 58)
	_enemy(g, S_LIGHT_EATER, 164, 60)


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
# 9 Khoảng nghỉ → 10 Mê lộ sương cổ – P6 (bản tạm): thắp đủ 3 đèn → gai chắn cổng Cổ thụ Mẹ rút
# =====================================================================

func _zone9_10() -> void:
	var g := b._group(gp, "Z10_MeLo")
	var a := _lamp(g, "Lamp_P6_1", 36, 13, 0.0)
	var c := _lamp(g, "Lamp_P6_2", 36, 31, 0.0)
	var d := _lamp(g, "Lamp_P6_3", 46, 22, 12.0)
	_bramble(g, "Bramble_Boss", 25, 22, 10.0, -1, 0, [a, c, d])
	b._note(50, 34, "P6 · thắp 3 đèn → gai chắn cổng Cổ thụ Mẹ rút; Mắt Dập Đèn tìm tới đèn đã thắp để dập – chém để ngắt")
	# F3 + F4 – ong hút sáng + Mắt Dập Đèn quanh 3 đèn cổng boss
	_enemy(g, ForestMainBuilder.S_WOLF, 64, 22)
	_enemy(g, S_LIGHT_EATER, 68, 18)
	_enemy(g, S_LIGHT_EATER, 50, 30)
	_enemy(g, S_LAMP_SNUFFER, 54, 34)
	_enemy(g, S_LAMP_SNUFFER, 34, 20)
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
	_ok(184, 30, "chest Z7")
	b._chest(g, 184, 30, "Rương rừng già", 10)
