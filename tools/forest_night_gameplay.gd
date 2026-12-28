class_name ForestNightGameplay
extends RefCounted

## Cơ chế + quái + câu đố cho map Rừng đêm (blockout) – ForestNightBuilder gọi `build()` sau địa hình / cây / nước.
## Theo Claude Doc "Đặc tả map Rừng đêm (bản làm lại)":
##   - Xuất phát ở checkpoint trong bãi trăng an toàn (không quái, không sương); đi một đoạn ngắn tới LỒNG ĐOM ĐÓM đầu
##     tiên mới nhận đàn đom đóm (FireflySwarm) – chưa có đàn thì không vào được sương
##   - Sương đặc như bóng tối (NightFog solid + tall): không có ánh sáng thì không thấy đường
##   - Lồng đom đóm (FireflyCage) = điểm nạp · đèn lồng (FireflyLamp) = nguồn sáng cố định tốn đom đóm
##   - Gai bóng tối (ShadowBramble) chặn lối trong sương, tan khi vùng sáng các đèn đã thắp phủ kín bề rộng gai
##   - Nấm phát quang xanh viền lối mòn
## Tọa độ: mét thế giới như tools/forest_night_layout.gd. Vị trí lệch khỏi ô đi được thì in cảnh báo.

const MOON_TREE := preload("res://components/firefly/moon_tree.gd")
const ROOT_VEIL := preload("res://components/firefly/root_veil.gd")
const PETAL_LANE := preload("res://components/firefly/petal_lane.gd")
const SMITH := preload("res://entities/npc/smith/smith_npc.gd")

## Quái gắn với ánh sáng (map Rừng đêm)
const S_SHADOW_SPIDER := "res://entities/enemies/forest/shadow_spider.gd"   # F2: phục kích từ sương, không vào ánh sáng
const S_LIGHT_EATER := "res://entities/enemies/forest/light_eater.gd"       # F3: hút đom đóm từ xa rồi ôm chạy
const S_LAMP_SNUFFER := "res://entities/enemies/forest/lamp_snuffer.gd"     # F4: dập đèn lồng

## NGUYÊN LIỆU HỌC CHIÊU (giá trong WeaponSkills.TREES: bão kiếm E 40, sóng chém Hold 50 Hổ phách). Gai cháy nhả viên tự bay về Foxy nên chắc chắn có:
## 2 bụi gai (6) + rương Trại Thợ rèn đủ học BẤT KỲ chiêu nào trong hai; kể cả vơ sạch mọi thứ dọc đường cũng chưa tới 90 nên phải CHỌN một.
## Gai Rừng nấm (3) + rương ở trạm nghỉ bù đủ cho chiêu còn lại, dù trước đó chọn chiêu nào. Đổi giá chiêu / số gai thì tính lại (test: reward_autotest).
const CHEST_SKILL_1 := 45
const CHEST_SKILL_2 := 36
const BRAMBLE_AMBER := 3
const FOG_COLOR := Color(0.3, 0.35, 0.47)

## Bố cục đang dựng: nửa đầu (PART 1) hay nửa sau (PART 2) – sương, lồng, tuyến đường đều lấy từ đây
var L: GDScript
var b: ForestNightBuilder
var gp: Node3D
var warnings := 0
## Đèn đã đặt: [Vector2(x, z), bán kính sáng]
var _lamps: Array = []


func _init(builder: ForestNightBuilder) -> void:
	b = builder
	L = b.L


func build() -> void:
	gp = b._gp
	_firefly_core()
	_checkpoints()
	if L.PART == 1:
		_zone1_2()
		_zone3()
		_zone4()
		_zone5()
		_zone6()
		_rest()
		_moth()
	else:
		var lh := b._group(gp, "Z7_LoiHoa")
		_petal_lane(lh)   # Foxy bước ra ngay trên lối này
		_lane_portal(lh, "Portal_NuaDau", "res://levels/forest/forest_night.tscn", "LaneBack")
		_old_forest()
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
func _lamp(parent: Node3D, n: String, x: float, z: float, corridor_len := 24.0, route := PackedVector3Array()) -> FireflyLamp:
	_ok(x, z, "lamp " + n)
	var l := FireflyLamp.new()
	l.name = n
	l.position = b._p(x, z) - b._offset(parent)
	if corridor_len > 0.0:
		l.corridor = _corridor(x, z, minf(corridor_len, HINT_LEN), route if not route.is_empty() else _route())
	b._add(parent, l)
	_lamps.append([Vector2(x, z), l.burn_radius, 1.95])
	return l


## Dải đường làn sáng: từ chân đèn ra điểm gần nhất trên đường chính rồi theo đường chính về phía trước `length` m
func _corridor(x: float, z: float, length: float, route: PackedVector3Array) -> PackedVector3Array:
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
	br.amber = BRAMBLE_AMBER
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


## Rương học chiêu (rương bạc)
func _skill_chest(parent: Node3D, n: String, x: float, z: float, yaw: float, amount: int, locked := false) -> Node3D:
	_ok(x, z, "chest " + n)
	var c: Node3D = load(ForestMainBuilder.S_CHEST).new()
	c.name = n
	c.position = b._p(x, z) - b._offset(parent)
	c.rotation.y = yaw
	c.set("chest_tier", "silver")
	c.set("amber", amount)
	c.set("start_locked", locked)
	c.set("magnet", true)
	c.set("locked_hint", "Rương của bác thợ rèn – nói chuyện với bác trước đã!")
	b._add(parent, c)
	b._note_at(b._p(x, z, 1.8), "Rương học chiêu (%d Hổ phách)" % amount)
	return c


## Vùng popup gợi ý trên HUD (HintStone không có đá): vào vùng thì hiện, ra thì ẩn
func _hint_zone(parent: Node3D, x: float, z: float, size: float, text: String, until := NodePath()) -> void:
	var h := b._area("HintZone_%d_%d" % [int(x), int(z)], ForestMainBuilder.S_HINT, Vector3(size, 4, size))
	h.position = b._p(x, z, 2.0) - b._offset(parent)
	h.set("text", text)
	if not until.is_empty():
		h.set("until_path", until)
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
	if L.PART == 2:      # sang nửa sau: đàn theo Foxy, đã nhận ánh trăng của Cây Trăng
		swarm.start_with_swarm = true
		swarm.moon_light = true
	b._add(g, swarm)
	var fogs := b._group(g, "Fog")
	for f in L.FOGS:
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
	for i in L.CAGES.size():
		var p: Array = L.CAGES[i]
		_ok(p[0], p[1], "cage %d" % i)
		var c := FireflyCage.new()
		c.name = "Cage%02d" % (i + 1)
		c.grants_swarm = i == 0 and L.PART == 1
		c.position = b._p(p[0], p[1])
		b._add(cages, c)


## Nấm phát quang ven ĐƯỜNG CHÍNH (màu lạnh, khác màu ấm của đom đóm / đèn / lồng = thứ tương tác được): ngoài sương sáng
## sẵn, trong sương cũng vậy (xem GlowPath). Mỗi cụm: thân (glow_shroom) + ánh sáng hắt ra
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
## Cách nhau dọc đường chính (m): trong sương thật thưa – tìm đường là thử thách (riêng Fog_Z2 = lối tập, vẫn dày); P3 không có cụm nào, chỉ
## còn cây nấm cạnh mỗi đèn; ngoài sương dày để dẫn đường
const GLOW_STEP_FOG := 18.0
const GLOW_STEP_EASY := 8.5
const GLOW_NONE_IN := ["Fog_Z4"]
## Làn sáng khi thắp đèn chỉ gợi hướng rồi tan (m) – không dẫn tới tận đèn kế
const HINT_LEN := 8.0
const GLOW_STEP_OUT := 4.5
## Cây nấm cạnh đèn cách chân đèn (m)
const LAMP_SHROOM_DIST := 1.5
## Nấm cách lồng đom đóm ít nhất bấy nhiêu mét (vùng sáng của lồng 5 m)
const CAGE_SHROOM := 6.6


func _path_glow() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4417
	var per_kind: Array = []      # loại nấm → [[Transform3D, chỉ số cụm], ...]
	for k in GLOW_SHROOMS.size():
		per_kind.append([])
	var clumps := PackedVector3Array()
	for route: Array in L.GLOW_ROUTES:
		clumps = _route_clumps(route, clumps, per_kind, rng)
	_push_from_cages(clumps, per_kind)
	# viền bãi đánh P6: hắt sáng vào bãi (đêm tối, đàn đom đóm cạn giữa trận vẫn phải thấy quái)
	for i in (14 if L.PART == 2 else 0):
		var a := TAU * (i + 0.5) / 14.0
		var q := Vector2(28.5, 27) + Vector2(cos(a) * 17.0, sin(a) * 11.5)
		while not _is_ground(q) and q.distance_to(Vector2(28.5, 27)) > 5.0:
			q = q.move_toward(Vector2(28.5, 27), 0.4)
		q = q.move_toward(Vector2(28.5, 27), 0.9)
		if _glow_free(q, clumps, 3.8):
			var y := b._fine_y(q.x, q.y)
			var ci := clumps.size()
			clumps.append(Vector3(q.x, y, q.y))
			for n in 3:
				per_kind[rng.randi_range(0, GLOW_SHROOMS.size() - 1)].append([Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.9, 1.3)),
					Vector3(q.x + rng.randf_range(-0.5, 0.5), y, q.y + rng.randf_range(-0.5, 0.5))), ci])
	# mỗi đèn MỘT cây nấm lớn đứng cạnh – quầng xanh thấy từ xa trong sương để biết đèn ở đâu
	var first_lamp := clumps.size()
	for l: Array in _lamps:
		var at: Vector2 = l[0]
		var best := Vector2.INF
		# ưu tiên phía sau đèn (bắc) cho khỏi che; trong hốc cây P5 thì phía tây = miệng hốc
		var west: bool = L.PART == 2 and L.WAVE_SHELTERS.any(func(w: Array) -> bool: return Vector2(w[0], w[1]).distance_to(at) < 3.5)
		for deg: float in ([180.0, 160.0, 200.0, 140.0] if west else [235.0, 305.0, 270.0, 200.0, 340.0, 180.0, 0.0, 135.0, 45.0, 90.0]):
			var q := at + Vector2.from_angle(deg_to_rad(deg)) * LAMP_SHROOM_DIST
			if _is_ground(q) and _is_ground(q + (q - at).normalized() * 0.5):
				best = q
				break
		if best == Vector2.INF:
			push_warning("đèn %s không có chỗ đặt nấm" % at)
			best = at + Vector2(-LAMP_SHROOM_DIST, 0)
		var y := b._fine_y(best.x, best.y)
		per_kind[1].append([Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * 1.6), Vector3(best.x, y, best.y)), clumps.size()])
		clumps.append(Vector3(best.x, y, best.y))
	print("Nấm dẫn đường: %d cụm + %d cây cạnh đèn" % [first_lamp, clumps.size() - first_lamp])
	var g := GlowPath.new()
	g.name = "PathGlow"
	g.clumps = clumps
	g.first_lamp = first_lamp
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
	_glow_layer(g, "Glow_Halo", hm, "res://assets/shaders/glow_halo.gdshader", clumps, 0.7, 20)   # sau lớp sương (12)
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


## Cụm nấm THƯA, so le hai bên đường chính, trong sương `GLOW_STEP_FOG` m một cụm (P3 không có), ngoài sương `GLOW_STEP_OUT` m; nép sát mép lối
## (dò ngang tới chỗ hết đi được). Giữa bãi rộng không có mép gần: đặt cách tim đường 3 m (trong sương) / 4 m (ngoài).
## Bãi trong `NO_GLOW` (sân đấu) để trống.
func _route_clumps(route: Array, clumps: PackedVector3Array, per_kind: Array, rng: RandomNumberGenerator) -> PackedVector3Array:
	var side := 1.0
	var since := GLOW_STEP_OUT
	for i in route.size() - 1:
		var a := Vector2(route[i][0], route[i][1])
		var c := Vector2(route[i + 1][0], route[i + 1][1])
		var dir := (c - a).normalized()
		var nrm := Vector2(-dir.y, dir.x)
		var d := 0.0
		while d < a.distance_to(c):
			var m := a + dir * d
			d += 0.5
			since += 0.5
			var foggy := false
			var step := GLOW_STEP_OUT
			for f: Array in L.FOGS:
				if m.x > f[1] and m.x < f[3] and m.y > f[2] and m.y < f[4]:
					foggy = true
					step = INF if f[0] in GLOW_NONE_IN else (GLOW_STEP_EASY if f[0] == "Fog_Z2" else GLOW_STEP_FOG)
			if since < step or L.NO_GLOW.any(func(o: Array) -> bool: return m.distance_to(Vector2(o[0], o[1])) < o[2]):
				continue
			for s: float in [side, -side]:
				var edge := 0.0
				while edge < 6.0 and _is_ground(m + nrm * s * (edge + 0.5)):
					edge += 0.5
				var q := m + nrm * s * (maxf(edge - 0.4, 1.2) if edge < 5.0 else (3.0 if foggy else 4.0))
				if L.FOGS.any(func(f: Array) -> bool: return f[0] in GLOW_NONE_IN and q.x > f[1] and q.x < f[3] and q.y > f[2] and q.y < f[4]):
					continue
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
	return clumps


## Cổng đặt vuông góc hướng đi `dir`, đo từ `at` sang hai bên tới vách rồi canh giữa: [tâm, góc quay, khoảng cách hai trụ]
func _fit_gate(at: Vector2, dir: Vector2) -> Array:
	var ax := Vector2(-dir.y, dir.x)
	if ax.x < 0.0:
		ax = -ax
	var e: Array[float] = [0.0, 0.0]
	for k in 2:
		var sg := -1.0 if k == 0 else 1.0
		while e[k] < 9.0 and _is_ground(at + ax * sg * (e[k] + 0.25)):
			e[k] += 0.25
	var c := at + ax * (e[1] - e[0]) * 0.5
	print("  cổng tại (%.1f, %.1f): lối rộng %.1f m" % [c.x, c.y, e[0] + e[1]])
	return [c, atan2(-ax.y, ax.x), e[0] + e[1] + 0.3]


func _is_ground(q: Vector2) -> bool:
	var i := clampi(roundi((q.x + b.V_OX) / b.FS), 0, b._fw - 1)
	var j := clampi(roundi((q.y + b.V_OZ) / b.FS), 0, b._fd - 1)
	return b._fk[j * b._fw + i] == ForestMainBuilder.K_GROUND


## Nấm xanh lọt vào vùng sáng của lồng (5 m) thì ánh xanh lẫn vào ánh vàng, không thấy lồng tỏa sáng → đẩy thẳng ra ngoài `CAGE_SHROOM` m
## (sửa tại chỗ `clumps` + `per_kind`, không đụng tới dãy ngẫu nhiên nên các cụm khác giữ nguyên chỗ)
func _push_from_cages(clumps: PackedVector3Array, per_kind: Array) -> void:
	for i in clumps.size():
		var at := Vector2(clumps[i].x, clumps[i].z)
		for c: Array in L.CAGES:
			var cg := Vector2(c[0], c[1])
			if at.distance_to(cg) >= CAGE_SHROOM:
				continue
			var best := Vector2.INF
			for deg: float in [0, 12, -12, 24, -24, 36, -36, 50, -50, 65, -65, 80, -80, 100, -100, 125, -125, 150, -150, 180]:
				var q := cg + (at - cg).normalized().rotated(deg_to_rad(deg)) * CAGE_SHROOM
				if _is_ground(q) and _lamps.all(func(l: Array) -> bool: return q.distance_to(l[0]) >= 5.0) \
						and range(clumps.size()).all(func(k: int) -> bool: return k == i or Vector2(clumps[k].x, clumps[k].z).distance_to(q) >= 3.8):
					best = q
					break
			if best == Vector2.INF:
				push_warning("cụm nấm (%.1f, %.1f) cạnh lồng không có chỗ dời" % [at.x, at.y])
				break
			var to := Vector3(best.x, b._fine_y(best.x, best.y), best.y)
			var by := to - clumps[i]
			clumps[i] = to
			for items: Array in per_kind:
				for it: Array in items:
					if it[1] == i:
						it[0] = (it[0] as Transform3D).translated(by)
			print("  nấm cạnh lồng (%.1f, %.1f) → (%.1f, %.1f)" % [at.x, at.y, best.x, best.y])
			break


## Chỗ đặt nấm: trên đất đi được, cách cụm khác ≥ `gap` m, cách lồng / đèn ≥ 3 m (rồi `_push_from_cages` dời cụm gần lồng ra)
func _glow_free(q: Vector2, clumps: PackedVector3Array, gap: float) -> bool:
	if absf(q.x - 31.3) < 2.4 and q.y > 84.0 and q.y < 111.5:     # chỗ cây đổ làm cầu P2
		return false
	if not _is_ground(q):
		return false
	for c in clumps:
		if Vector2(c.x, c.z).distance_to(q) < gap:
			return false
	for c: Array in L.CAGES:
		if Vector2(c[0], c[1]).distance_to(q) < 3.0:
			return false
	for l: Array in _lamps:
		if q.distance_to(l[0]) < 5.0:      # quanh đèn chỉ có đúng một cây nấm của nó
			return false
	return true


func _checkpoints() -> void:
	if L.PART == 1:
		_checkpoint(1, 146, 157)
		_checkpoint(2, 40, 112)
		_checkpoint(3, 84, 96)
		_checkpoint(4, 101, 93)   # cửa Rừng nấm, cạnh lồng Trại Thợ rèn – trong mê cung không còn lồng nào
		_checkpoint(5, 155, 82)   # trạm nghỉ trước sân Bướm đêm, cạnh lồng
		return
	_checkpoint(5, 162, 83)   # trạm nghỉ đầu nửa sau: cuối lối mòn cánh hoa, cạnh lồng
	_checkpoint(8, 131, 21.0)   # trạm nghỉ sau Rừng già, cạnh lồng
	_checkpoint(6, 80.5, 36.5)
	var cp := _checkpoint(7, 76, 23)   # gắn lời thoại forest.mother_tree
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
	_hint_zone(g1, 82, 146, 7.0, "Chém vào lồng để gọi đom đóm", ^"../../Fireflies/Cages/Cage01")
	_enemy(g1, ForestMainBuilder.S_RABBIT, 93, 153)
	_enemy(g1, ForestMainBuilder.S_RABBIT, 96, 149)
	_enemy(g1, ForestMainBuilder.S_RABBIT, 90, 157)
	b._note(96, 146, "Bầy thỏ dạy đánh cơ bản (cách điểm xuất phát ~15 m, ngoài tầm phát hiện)")
	b._note(82, 141, "Lồng đom đóm đầu tiên – mở lồng mới có đàn đom đóm (chưa có đàn thì không vào được sương)")
	var g2 := b._group(gp, "Z2_LoiSuong")
	# đèn đứng giữa lối, cách gai ~6 m: gặp đèn TRƯỚC gai, chém gai không quét trúng đèn. Sáng rộng hơn đèn thường để phủ hết gai
	var lp1 := _lamp(g2, "Lamp_P1", 56.2, 128.0, 30.0)
	lp1.burn_radius = 9.6
	_lamps[-1][1] = lp1.burn_radius
	_bramble(g2, "Bramble_P1", 51, 124.5, 14.0, -12, -10)
	# lối sương hướng dẫn chỉ có MỘT đèn (không có chỗ tiêu đom đóm khác – đủ đom đóm thắp đèn mở gai)
	b._note(60, 120, "P1 · gai bóng tối chắn lối – thắp đèn cạnh gai (đứng gần khi còn ánh sáng) → gai rút")
	# vùng sương đầu tiên KHÔNG có quái – chỉ để làm quen cơ chế thắp đèn


# =====================================================================
# 3 Suối gãy – P2: chặt cây khô (Kiếm) đổ ngang suối làm cầu · lồng nạp ở bờ nam
# =====================================================================

func _zone3() -> void:
	var g := b._group(gp, "Z3_SuoiGay")
	_ok(31.3, 109.1, "fell tree")
	var t := FellTree.new()
	t.name = "FellTree_P2"
	t.position = b._p(31.3, 109.1) - b._offset(g)
	t.rotation.y = PI   # đổ về hướng bắc (+Z cục bộ → −Z thế giới)
	b._add(g, t)
	b._note(30, 113, "P2 · chém cây khô 3 nhát (Kiếm) → cây đổ ngang suối làm cầu")
	_enemy(g, ForestMainBuilder.S_RABBIT, 22, 114)
	_enemy(g, ForestMainBuilder.S_RABBIT, 36, 113)
	_enemy(g, ForestMainBuilder.S_RABBIT, 17, 110)
	_enemy(g, ForestMainBuilder.S_BOAR, 26, 119, -PI / 2)


# =====================================================================
# 4 Thung lũng sương – P3: dạy "đèn là chỗ trú". Thung lũng rộng (bãi 15–25 m) vòng quanh một lõi rừng, ~90 m từ cửa vào
# (nam) tới gai (đông). Cái khó là mất phương hướng: đi từ hòn đảo sáng này sang hòn đảo kia. Lồng chỉ ở cửa vào, 3 đèn trú
# (2 con) + đèn cổng (4 con); thắp đèn 2 còn làm lộ rương.
# =====================================================================

func _zone4() -> void:
	var g := b._group(gp, "Z4_ThungLung")
	_lamp(g, "Lamp_P3_1", 17, 74.5, 22.0)
	var l2 := _lamp(g, "Lamp_P3_2", 15, 55.5, 24.0)
	_lamp(g, "Lamp_P3_3", 38, 48, 24.0)
	# gai đặt ở chỗ lối ra thắt lại (x 60)
	_lamp(g, "Lamp_P3_B", 57.0, 63.8, 22.0)
	_bramble(g, "Bramble_P3", 60, 64.6, 12.0, 1, 0)
	_reveal(g, l2, 8, 59, func(r: Node3D) -> void:
		b._chest(r, 8, 59, "Rương trong sương", 5))
	_ok(41, 80, "amber Z4")
	b._amber(g, 41, 80, "Hổ phách góc đông", 3)
	b._amber(g, 5, 70, "Hổ phách góc tây", 3)
	b._note(36, 66, "P3 · thung lũng rộng: đi từ đảo sáng này sang đảo sáng kia · 3 đèn trú, đèn cổng mở gai")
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
	sm.set("reward_text", "Nhận được Bí kíp Hộ Vệ!  Mở rương cạnh bác để lấy Hổ phách")
	sm.position = b._p(94, 87.5) - b._offset(g)
	b._add(g, sm)
	# phần thưởng của Thung lũng sương: bác trao Bí kíp → rương mở khóa → tự chọn học một chiêu (trại là chỗ an toàn: KHÔNG đặt quái)
	var ch := _skill_chest(g, "Chest_HocChieu1", 98.6, 87.6, 0.0, CHEST_SKILL_1, true)
	sm.set("gift_chest", sm.get_path_to(ch))


# =====================================================================
# 6 Rừng nấm – P4: MÊ CUNG lối 6 m, bốn nhánh dọc ~185 m, vách cây + nấm khổng lồ, 4 ngã rẽ cụt. Lồng chỉ ở cửa vào.
# Đèn 1 sáng sẵn · 3 đèn trú (2 con) · đèn trong hốc cạnh tổ ong (2 con – chỗ nghỉ của chặng cuối, ong không vào ánh đèn)
# · hổ phách ở ngõ cụt giữa mê cung · đèn cổng (4 con) sát gai lối ra.
# =====================================================================

func _zone6() -> void:
	var g := b._group(gp, "Z6_RungNam")
	var l1 := _lamp(g, "Lamp_P4_1", 123.8, 114, 24.0)
	l1.start_lit = true
	_lamp(g, "Lamp_P4_2", 129, 134.5, 38.0)
	_lamp(g, "Lamp_P4_3", 144, 105, 38.0)
	_lamp(g, "Lamp_P4_4", 159, 134.5, 34.0)
	_lamp(g, "Lamp_P4_Moi", 172.5, 115, 0.0)
	_lamp(g, "Lamp_P4_Cong", 148.9, 89.6, 16.0)
	_bramble(g, "Bramble_P4", 149.5, 86.5, 12.0, 4, -7)
	_ok(110.5, 129, "chest Z6 a")
	b._chest(g, 110.5, 129, "Rương ngõ cụt", 5)
	# ngõ cụt giữa mê cung: hổ phách + một đèn nhỏ (24/12/2026 – ánh sáng còn 10 s: đi chậm mà rẽ nhầm vào đây là tới đèn 3 vừa tắt sáng)
	var cut := _lamp(g, "Lamp_P4_Cut", 140.6, 119.6, 0.0)
	cut.clear_radius = 3.8
	_lamps[-1][2] = 1.5
	_ok(142.8, 118.4, "amber Z6")
	b._amber(g, 142.8, 118.4, "Hổ phách ngõ cụt", 3)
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
# 7 Trạm nghỉ sau Rừng nấm (không sương, không quái): CP5 + lồng · cũng là trạm nghỉ trước Bướm đêm
# =====================================================================

func _rest() -> void:
	var g := b._group(gp, "Z7_TramNghi")
	# phần thưởng của Rừng nấm: đủ học nốt chiêu còn lại trước khi vào sân Bướm đêm
	_skill_chest(g, "Chest_HocChieu2", 159.6, 76.4, 0.0, CHEST_SKILL_2)


# =====================================================================
# NỬA SAU – trạm nghỉ đầu map (không sương, không quái): CP5, lồng; đứng đây thấy sóng lăn qua Rừng già
# Rừng già – P5 SÓNG SƯƠNG (FogWave): sương dày, zig-zag bốn hàng, mò từ hốc cây này sang hốc cây kia giữa hai đợt sóng. Mỗi chỗ
# trú = hốc cây chữ C (chắn sóng, mở về tây) + một đèn 2 con: thắp lên thì cả vùng sáng chắn được sóng và là trạm nạp. Chưa
# thắp thì đom đóm vẫn tàn trong hốc. Chu kỳ sóng theo hàng 13 / 10 / 13 / 8 s. Trong khu không có lồng.
# =====================================================================

const LAMP_SHELTER_RADIUS := 5.0

func _old_forest() -> void:
	var g := b._group(gp, "Z7_TramNghi")
	_hint_zone(g, 162, 72, 7.0, "Sóng sương tới thì nấp vào hốc cây!")
	var z := b._group(gp, "Z8_RungGia")
	for i: int in L.WAVE_SHELTERS.size():
		var r: Array = L.WAVE_SHELTERS[i]
		_ok(r[0], r[1], "wave shelter %d" % (i + 1))
		var s := WaveShelter.new()
		s.name = "HollowTrunk%02d" % (i + 1)
		s.position = b._p(r[0], r[1]) - b._offset(z)
		b._add(z, s)
		var l := _lamp(z, "Lamp_P5_%d" % (i + 1), r[0] + 1.2, r[1] - 0.6, 18.0)
		l.clear_radius = LAMP_SHELTER_RADIUS
		l.light_range = 3.0      # chui vào hốc là với tới đèn
		_lamps[-1][2] = 1.2      # vòng nấm gọn trong lòng hốc cây
	_lamp(z, "Lamp_P5_Cong", 147.4, 25.2, 0.0)
	_bramble(z, "Bramble_P5", 144.4, 25, 12.0, -1, 0)
	b._note(186, 58, "P5 · sóng sương đông → tây 10 m/s: sương dày → gió hút quang 2 s → sóng → dày lại · 6 hốc cây, mỗi hốc một đèn")
	_enemy(z, S_SHADOW_SPIDER, 184, 53.5)
	_enemy(z, S_SHADOW_SPIDER, 160, 26.5)


# =====================================================================
# 8 Hồ Trăng – miniboss Bướm đêm (MothArena): giữ 4 đèn quanh vành = 4 trạm nạp; trạm nghỉ ngay phía nam (CP5 + lồng)
# 9 Cây Trăng – cây khô ngay sau cổng gai Gate_Out; hạ bướm xong là cây nở hoa, gai héo, rễ rẽ ra lộ lối mòn cánh hoa đi sang nửa sau (hồ là phông nền sau cây)
# =====================================================================

func _moth() -> void:
	var g := b._group(gp, "Z8_HoTrang")
	var c := Vector2(L.MOTH[0], L.MOTH[1])
	var ar := MothArena.new()
	ar.name = "MothArena"
	ar.position = b._p(c.x, c.y) - b._offset(g)
	b._add(g, ar)
	var lp: Array[NodePath] = []
	# đèn đầu tiên = đèn bị dập ở cảnh mở màn (bắc – nằm giữa khung hình khi Foxy vào sân)
	for q: Array in [["N", 0, -10], ["E", 11, 0], ["S", 0, 11], ["W", -11, 0]]:
		var l := _lamp(g, "Lamp_Moth_" + q[0], c.x + q[1], c.y + q[2], 0.0)
		l.no_save = true
		l.violet_off = true      # tắt = tím mờ, sáng = vàng: liếc là biết đèn nào phải thắp lại
		_lamps.pop_back()        # không đặt nấm cạnh đèn trong sân: quầng xanh làm đèn tắt trông như đang sáng
		lp.append(NodePath("../" + String(l.name)))
	ar.lamps = lp
	var gates: Array[NodePath] = []
	var out: MothGate
	for q: Array in L.MOTH_GATES:
		var fit := _fit_gate(Vector2(q[1], q[2]), Vector2(q[3], q[4]).normalized())
		var mg := MothGate.new()
		mg.name = q[0]
		mg.position = b._p(fit[0].x, fit[0].y) - b._offset(g)
		mg.rotation.y = fit[1]
		mg.width = fit[2]
		mg.start_closed = q[5]
		b._add(g, mg)
		if mg.start_closed:
			out = mg
		else:
			gates.append(NodePath("../" + String(mg.name)))
	ar.gates = gates
	_moon_tree(ar, out)


## Đi hết lối mòn thì sang nửa kia. `one_way` = màn vừa rời được giải phóng (điện thoại không giữ hai nửa cùng lúc), quay lại thì nạp mới – mọi thứ đã
## làm đều nằm trong file lưu nên vẫn y nguyên
func _lane_portal(g: Node3D, n: String, scene: String, target: String) -> RegionPortal:
	var pt := RegionPortal.new()
	pt.name = n
	pt.plain = true
	pt.one_way = true
	pt.radius = L.LANE_END[2]
	pt.position = b._p(L.LANE_END[0], L.LANE_END[1]) - b._offset(g)
	pt.target_scene = scene
	pt.target_portal = target
	b._add(g, pt)
	return pt


func _petal_lane(g: Node3D) -> Node3D:
	var lane: Node3D = PETAL_LANE.new()
	lane.name = "PetalLane"
	var pts := PackedVector3Array()
	for q: Array in L.PETAL_LANE:
		pts.append(b._p(q[0], q[1], 0.0))
	lane.set("points", pts)
	lane.top_level = true
	b._add(g, lane)
	return lane


func _moon_tree(ar: Node3D, gate: MothGate) -> void:
	var g := b._group(gp, "Z9_CayTrang")
	var x: float = L.MOON_TREE[0]
	var z: float = L.MOON_TREE[1]
	var k: float = L.MOON_TREE[2]
	var mt: Node3D = MOON_TREE.new()
	mt.name = "MoonTree"
	mt.position = b._p(x, z) - b._offset(g)
	b._add(g, mt)
	var tree: Node3D = (load(GnarledTreeBuilder.ANCIENT_SCENE) as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	tree.name = "Tree"
	tree.scale = Vector3.ONE * k
	b._add(mt, tree)
	# lối mòn cánh hoa: rễ chắn đầu lối, đi gần hết lối thì sang nửa sau (không chui hốc cây – hình ảnh đó dành cho Cổ thụ Mẹ)
	var veil: Node3D = ROOT_VEIL.new()
	veil.name = "RootVeil"
	veil.position = b._p(L.ROOT_VEIL[0], L.ROOT_VEIL[1]) - b._offset(g)
	veil.rotation.y = atan2(-float(L.ROOT_VEIL[2]), -float(L.ROOT_VEIL[3]))
	veil.set("width", L.ROOT_VEIL[4])
	b._add(g, veil)
	var lane := _petal_lane(g)
	lane.set("start_hidden", true)
	lane.set("rise_from", b._p(x, z) + Vector3(-2.0, 8.5, 0))
	var tunnel := _lane_portal(g, "Portal_NuaSau", "res://levels/forest/forest_night_2.tscn", "SpawnPoint")
	tunnel.enabled = false
	var back := Marker3D.new()      # từ nửa sau quay về thì đứng ở đây
	back.name = "LaneBack"
	back.position = b._p(L.LANE_BACK[0], L.LANE_BACK[1], 0.3) - b._offset(g)
	back.rotation.y = deg_to_rad(L.LANE_BACK[2])
	b._add(g, back)
	mt.set("arena", mt.get_path_to(ar))
	mt.set("portal", mt.get_path_to(tunnel))
	mt.set("gate", mt.get_path_to(gate))
	mt.set("veil", mt.get_path_to(veil))
	mt.set("lane", mt.get_path_to(lane))
	var lake := Rect2(b.waters["MoonLake"][0], Vector2.ZERO)
	for q: Vector2 in b.waters["MoonLake"]:
		lake = lake.expand(q)
	mt.set("lake_at", lake.get_center() - Vector2(x, z))
	mt.set("lake_size", lake.size)
	mt.set("water_drop", ForestNightBuilder.WATER_DROP)


# =====================================================================
# 10 Sân Cổng gai cổ – P6: ba khóa gai trên cổng, mỗi khóa một rễ tím tới một đèn (thứ tự tự do)
#   đèn 1 ngay trước cổng · đèn 2 cuối nhánh sương ba chặng (ong hút sáng, nhện bóng; cần 8 đom đóm) · đèn 3 giữa bãi đánh (3 đợt)
# =====================================================================

func _zone9_10() -> void:
	var g := b._group(gp, "Z10_CongGai")
	var l1 := _lamp(g, "Lamp_P6_1", 77.0, 42.3, 0.0)
	# nhánh sương: ba đèn trú (2 con) – cái đầu ngay cửa sương, cách nhau ≤ 30 m; đèn lớn 4 con – bị ong cướp một lần vẫn đủ thắp
	var br := PackedVector3Array()
	for q: Array in L.P6_BRANCH:
		br.append(b._p(q[0], q[1], 0.0))
	_lamp(g, "Lamp_P6_Tru1", 50.4, 25.0, 28.0, br)
	_lamp(g, "Lamp_P6_Tru2", 49.2, -3.4, 28.0, br)
	_lamp(g, "Lamp_P6_Tru3", 21.4, 3.4, 22.0, br)
	var l2 := _lamp(g, "Lamp_P6_2", 44, 8.4, 0.0)
	var l3 := _lamp(g, "Lamp_P6_3", 28.5, 27.0, 0.0)
	# đường tắt về sân cổng: ngoài nhìn là bụi cây thường, đèn lớn sáng thì rẽ ra
	var hg := LampHedge.new()
	hg.name = "Hedge_P6_Tat"
	hg.width = 6.4
	hg.height = 2.6
	hg.depth = 2.0
	hg.position = b._p(49.0, 10.2) - b._offset(g)
	hg.rotation.y = PI * 0.5
	b._add(g, hg)
	hg.lamp = hg.get_path_to(l2)
	var fit := _fit_gate(Vector2(70, 28.5), Vector2(0, -1))
	var gate := AncientGate.new()
	gate.name = "Gate_Ancient"
	gate.position = b._p(fit[0].x, fit[0].y) - b._offset(g)
	gate.width = fit[2]
	gate.reveal_point = Vector3(70 - fit[0].x, 0, 19.5 - fit[0].y)
	b._add(g, gate)
	# khóa trái ← nhánh sương, giữa ← bãi đánh (hai rễ từ phía tây không cắt nhau), phải ← đèn cạnh cổng
	gate.lamps = [gate.get_path_to(l2), gate.get_path_to(l3), gate.get_path_to(l1)] as Array[NodePath]
	var kx: float = fit[2] * 0.29
	var gx: float = fit[0].x
	var gz: float = fit[0].y + 1.9
	gate.roots = [
		# chạy ĐÚNG lối đi của nhánh sương (la bàn) – không cắt qua đường tắt
		PackedVector2Array([Vector2(43, 9.2), Vector2(32, 10), Vector2(26.6, 9.6), Vector2(24.4, 4), Vector2(26.4, -0.8), Vector2(38, -1), Vector2(50, -0.8), Vector2(51, 6), Vector2(51.4, 24),
			Vector2(53, 29.2), Vector2(60, 33.6), Vector2(64, 33), Vector2(gx - kx, gz)]),
		PackedVector2Array([Vector2(30, 28), Vector2(42, 33), Vector2(52, 37.2), Vector2(60, 39), Vector2(66.5, 37), Vector2(gx, gz)]),
		PackedVector2Array([Vector2(76.6, 41.4), Vector2(75.4, 37), Vector2(gx + kx, gz)]),
	] as Array[PackedVector2Array]
	# chặng 1: một ong + một nhện · chặng 2: hai ong · chặng 3: hai ong + hai nhện quanh đèn lớn
	_enemy(g, S_LIGHT_EATER, 52, 12)
	_enemy(g, S_SHADOW_SPIDER, 52, 2)
	_enemy(g, S_LIGHT_EATER, 36, -2.2)
	_enemy(g, S_LIGHT_EATER, 27, -1.5)
	_enemy(g, S_LIGHT_EATER, 39, 7.5)
	_enemy(g, S_LIGHT_EATER, 45, 11.5)
	_enemy(g, S_SHADOW_SPIDER, 38.5, 11)
	_enemy(g, S_SHADOW_SPIDER, 45.5, 6.5)
	_ok(41.5, 12.2, "chest P6")
	b._chest(g, 41.5, 12.2, "Rương trong sương", 6)
	_p6_arena(g, l3)
	b._note(70, 42, "P6 · mỗi đèn làm héo một khóa trên cổng; đủ 3 → cổng mở. Tây: bãi đánh · Bắc bãi đánh: nhánh sương")


## Bãi đánh 34 × 23 m: không sương, đèn 3 giữa bãi (rễ trồi đánh được mọi hướng) bị bụi gai 3 lớp quấn (LampThorns – mỗi đợt rụng một lớp, đợt 2–3 phóng rễ trồi). Bài học: đừng chém bừa – chờ hở rồi đánh (cần cho Elderroot)
func _p6_arena(g: Node3D, lamp: FireflyLamp) -> void:
	var fit := _fit_gate(Vector2(49, 34.8), Vector2(-0.93, -0.36).normalized())
	var mg := MothGate.new()
	mg.name = "Gate_BaiDanh"
	mg.position = b._p(fit[0].x, fit[0].y) - b._offset(g)
	mg.rotation.y = fit[1]
	mg.width = fit[2]
	b._add(g, mg)
	var ar: Node3D = b._area("Arena_P6", ForestMainBuilder.S_ARENA, Vector3(24, 6, 15))
	ar.position = b._p(27.5, 28.5, 2.0) - b._offset(g)
	ar.set("title", "Bãi gai")
	ar.set("clear_text", "Gai quanh đèn đã rút!")
	b._add(g, ar)
	ar.set("lock_gates", [ar.get_path_to(mg)] as Array[NodePath])
	# đợt 1 học Thầy Gai (chưa có rễ) · đợt 2 quái quen + rễ trồi · đợt 3 gộp lại
	var waves := [
		[[ForestMainBuilder.S_BRAMBLE_WARDEN, 34, 23]],
		[[ForestMainBuilder.S_RABBIT, 22, 21], [ForestMainBuilder.S_RABBIT, 35, 21], [ForestMainBuilder.S_BOAR, 15, 30]],
		[[ForestMainBuilder.S_BRAMBLE_WARDEN, 23, 23], [ForestMainBuilder.S_RABBIT, 35, 21]],
	]
	for i in waves.size():
		var w := b._group(ar, "Wave%d" % (i + 1))
		for q: Array in waves[i]:
			_ok(q[1], q[2], "P6 wave %d" % (i + 1))
			var e := _enemy(w, q[0], q[1], q[2])
			e.set("start_active", false)
			if q[0] == ForestMainBuilder.S_BOAR:
				e.set_meta("spawn_delay", 2.0)
	lamp.locked_by = lamp.get_path_to(ar)
	var th := LampThorns.new()
	th.name = "LampThorns"
	th.position = lamp.position
	b._add(g, th)
	th.source = th.get_path_to(ar)
	th.lamp = th.get_path_to(lamp)
	# trăng lọt xuống giữa bãi: quái rừng màu tối, nấm chỉ soi được viền
	for x: float in [22.0, 35.0]:
		var ml := OmniLight3D.new()
		ml.name = "MoonPool_%d" % int(x)
		ml.position = b._p(x, 28, 6.5) - b._offset(g)
		ml.omni_range = 15.0
		ml.omni_attenuation = 0.7
		ml.light_energy = 1.3
		ml.light_color = Color(0.62, 0.78, 1.0)
		ml.shadow_enabled = false
		b._add(g, ml)


# =====================================================================
# 11 Cổ thụ Mẹ – hốc cây = đường hầm một chiều sang màn boss
# =====================================================================

func _zone11() -> void:
	var g := b._group(gp, "Z11_CoThu")
	_ok(70, 19.5, "tunnel mouth")
	var tunnel := RegionPortal.new()
	tunnel.name = "TreeTunnel_ToBoss"
	tunnel.show_visual = false
	tunnel.radius = 1.3
	tunnel.position = b._p(70, 17.1) - b._offset(g)
	tunnel.target_scene = "res://levels/forest/forest_boss.tscn"
	tunnel.target_portal = "SpawnPoint"
	tunnel.one_way = true
	tunnel.tunnel_size = Vector2(2.8, 5.0)
	tunnel.announce_distance = 0.0   # Cổng gai cổ mở thì camera đã lia tới hốc
	b._add(g, tunnel)


func _chests() -> void:
	var g := b._group(gp, "Chests")
	if L.PART == 2:
		_ok(151, 50, "chest Z8")
		b._chest(g, 151, 50, "Rương rừng già", 6)
		return
	_ok(12, 132, "chest Z3")
	b._chest(g, 12, 132, "Rương bên suối", 6)
	_ok(164, 146, "chest Z6")
	b._chest(g, 164, 146, "Rương rừng nấm", 6)
