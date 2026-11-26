class_name MangroveBuilder
extends RefCounted

## Sinh bộ cây đước cho map Đầm lầy (đảo ③ Rừng Đước) – cùng style cổ thụ xoắn (`gnarled_tree_builder.gd`): thân / rễ là
## ống có MÚI VẶN XOẮN (rãnh sẫm, sống sáng, rêu ở mặt trên), thân bện thêm 2–3 sợi xoắn quanh trục, phủ vỏ cây sơn tay
## `assets/textures/tree_bark_painted.png` chiếu 3 mặt theo tọa độ thế giới (như mọi cây trong game); rêu rủ dưới cành;
## tán lá thẻ billboard của `tree.gdshader` (như `TreeVariantBuilder`, mặt nạ `leaf_round`) màu ô liu trầm theo tông đầm.
## Đơn vị MÉT. Màu đỉnh: bùn rêu sát đất → vỏ sáng dần lên cao.
## Ghi ra `out_dir` (mặc định assets/models/swamp/mangrove/):
##  - mangrove_s / _m / _l.tscn – cây đước 3 cỡ (cao ~4,5 / 7 / 10 m): thân đứng trên CHÙM RỄ CHỐNG TO (mỗi rễ vồng
##    lên rồi cắm dốc xuống, cuối rễ xòe 3 mũi nhọn; rễ phụ vồng ra từ lưng rễ chính – 2 lớp vòm), TÁN PHÂN TẦNG: các
##    tầng cành tỏa quanh thân, mỗi cành đỡ một mâm lá dẹt; mỗi tầng một mesh riêng, tối ở đáy mâm → sáng ở đỉnh nên
##    đọc rõ từng tầng; cây lớn có rễ khí sinh rủ.
##  - root_wall.tscn – module "bức rễ" rộng 4 m, cao ~3,6 m: rễ đứng to nhỏ chen nhau, rễ chống vồng ra hai phía, rễ
##    bện chéo, 2 tầng mâm lá trên đỉnh – `RootBarrier` xếp dọc tuyến làm hàng rễ chắn (va chạm do RootBarrier lo).
##  - root_sprawl.tscn – cụm rễ bò tỏa trên mặt đất + vài viên đá: trang trí chân vách / mép bãi.
##  - root_mound.tscn – ụ rễ giữ Ấn 2 ở đáy hố lũ ③: lồng rễ xoắn vồng lên ôm khoảng trống giữa (chỗ Ấn) + rễ bò tỏa
##    ra đất; root_cage.tscn – hàng rào cọc rễ + dây gỗ quấn kín Ấn 2 (mở khi hạ hết quái đáy hố – `SealCage`);
##    root_dam.tscn – đập rễ chặn thác trên vách bắc hố: bó rễ xoắn đan chéo rộng ~6,4 m, cao ~3,4 m, rêu rủ.
## Không có va chạm. Chạy tools/build_mangroves.gd (File → Run) hoặc headless.

const OUT_DIR := "res://assets/models/swamp/mangrove/"
const BASE_TREE := "res://assets/models/jungle/tree/tree.tscn"
## Vỏ cây sơn tay dùng chung cho mọi cây trong game (cổ thụ xoắn, cây rừng)
const BARK_TEX := "res://assets/textures/tree_bark_painted.png"
const ROCK_TEX := "res://assets/textures/swamp/swamp_rock.jpg"
const LEAF_MASK := "res://assets/textures/leaf_masks/leaf_round.png"

## Thư mục ghi / texture vỏ (đổi được để dựng bản xem thử ra chỗ khác)
static var out_dir := OUT_DIR
static var bark_tex := BARK_TEX

## Màu đỉnh nhân với texture vỏ: bùn rêu sát đất → vỏ; rãnh múi sẫm, sống múi sáng; rêu mặt trên
const MOSS := Color(0.36, 0.4, 0.24)
const BARK_LOW := Color(0.62, 0.58, 0.5)
const BARK_HIGH := Color(0.86, 0.82, 0.76)
const BARK_DARK := Color(0.42, 0.36, 0.3)
const BARK_MOSS := Color(0.46, 0.55, 0.3)
## Lá ô liu trầm (tông đầm – cây rừng tươi hơn)
const LEAF_COLOR := Color(0.25, 0.31, 0.14)
const LEAF_SHADE := Color(0.05, 0.09, 0.04)

## Múi vặn của ống đang dựng (đặt trước mỗi lần gọi `_tube`): độ sâu múi, số vòng xoắn trên cả ống
static var _lobes := 0.0
static var _twist := 0.0

## Cỡ cây: cao thân h, bán kính thân r, độ cao chùm rễ crown, số rễ, tầm rễ (m), cỡ rễ (× r), số rễ phụ, tầng tán
## [[độ cao (× h), số cành, dài cành (m), cỡ mâm], …], cỡ mâm đỉnh, lá mỗi mâm, rễ khí sinh
const TREES := {
	"mangrove_s": {"h": 3.6, "r": 0.2, "crown": 1.4, "roots": 9, "reach": [1.5, 2.3], "root_r": 0.55, "sub": 3,
		"tiers": [[0.62, 3, 1.1, 0.62], [0.85, 3, 0.8, 0.55]], "top": 0.6, "per": 280, "aerial": 0, "moss": 10, "seed": 3},
	"mangrove_m": {"h": 5.8, "r": 0.3, "crown": 2.1, "roots": 12, "reach": [2.3, 3.5], "root_r": 0.55, "sub": 5,
		"tiers": [[0.5, 4, 1.9, 0.85], [0.68, 3, 1.6, 0.78], [0.86, 3, 1.1, 0.68]], "top": 0.75, "per": 300, "aerial": 4, "moss": 24, "seed": 7},
	"mangrove_l": {"h": 8.2, "r": 0.42, "crown": 2.9, "roots": 16, "reach": [3.0, 4.6], "root_r": 0.55, "sub": 7,
		"tiers": [[0.46, 4, 2.6, 1.05], [0.62, 4, 2.2, 0.95], [0.77, 4, 1.8, 0.85], [0.9, 3, 1.2, 0.75]], "top": 0.85,
		"per": 320, "aerial": 8, "moss": 40, "seed": 13},
}
## Biến thể bức rễ (RootBarrier xếp lẫn lộn – không thành hàng rào đều): [tên, seed, dáng tán]
## "low" mâm liền · "tall" một chùm cây vươn cao lệch một bên · "sparse" tán mỏng thấp lượn sóng, rêu rủ nhiều
const WALLS := [["root_wall", 101, "low"], ["root_wall_tall", 131, "tall"], ["root_wall_sparse", 157, "sparse"]]
## Mâm lá chuẩn (bán kính x, y, z) – nhân với cỡ mâm
const PAD := Vector3(1.45, 1.0, 1.45)
const LEAF_SIZE := 0.15
const LEAF_BILLBOARD := 0.09


static func build_all() -> Error:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	var bark := _bark_material()
	var leaf := _leaf_material()
	var err := ResourceSaver.save(bark, out_dir + "mangrove_bark.tres")
	if err == OK:
		err = ResourceSaver.save(leaf, out_dir + "mangrove_leaves.tres")
	if err != OK:
		return err
	bark = load(out_dir + "mangrove_bark.tres")
	leaf = load(out_dir + "mangrove_leaves.tres")
	for nm: String in TREES:
		err = _build_tree(nm, TREES[nm], bark, leaf)
		if err != OK:
			return err
	for wv in WALLS:
		if err == OK:
			err = _build_wall(bark, leaf, wv)
	if err == OK:
		err = _build_sprawl(bark)
	if err == OK:
		err = _build_mound(bark)
	if err == OK:
		err = _build_dam(bark)
	if err == OK:
		err = _build_cage(bark)
	return err


# ------------------------------------------------------------------ vật liệu

static func _bark_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(bark_tex)
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3(0.6, 0.4, 0.6)
	m.vertex_color_use_as_albedo = true
	m.roughness = 1.0
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


static func _moss_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 1.0
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


static func _leaf_material() -> ShaderMaterial:
	var base: Node3D = load(BASE_TREE).instantiate()
	var m: ShaderMaterial = (base.get_node("Icosphere") as MeshInstance3D).get_surface_override_material(0).duplicate()
	base.free()
	m.set_shader_parameter("color", LEAF_COLOR)
	m.set_shader_parameter("shade_color", LEAF_SHADE)
	m.set_shader_parameter("tint_variation", 0.22)
	m.set_shader_parameter("alpha", load(LEAF_MASK))
	m.set_shader_parameter("leaves_scale", LEAF_BILLBOARD)
	m.set_shader_parameter("rim_strength", 0.3)
	return m


## Vật liệu lá riêng cho một mesh tán: dải sáng / tối theo chiều cao tán đó
static func _leaf_for(leaf: ShaderMaterial, mesh: Mesh) -> ShaderMaterial:
	var m := leaf.duplicate() as ShaderMaterial
	var ab := mesh.get_aabb()
	m.set_shader_parameter("shade_bottom", ab.position.y)
	m.set_shader_parameter("shade_top", ab.end.y)
	return m


# ------------------------------------------------------------------ hình học

## Ống thon dọc đường `pts` (bán kính `rad`), `sides` cạnh; nắp nhọn ở cuối, nắp phẳng ở đầu. Múi vặn xoắn theo
## `_lobes` / `_twist` (như thân cổ thụ xoắn): rãnh sẫm, sống sáng, mặt trên phủ rêu; màu nền theo độ cao.
static func _tube(st: SurfaceTool, pts: PackedVector3Array, rad: PackedFloat32Array, sides: int, ground := 0.0, tip_len := 1.5) -> void:
	var n := pts.size()
	if n < 2:
		return
	var rings: Array = []
	var cols: Array = []
	var prev_side := Vector3.ZERO
	var phase := float(int(pts[0].x * 97.0 + pts[0].z * 31.0) % 628) / 100.0
	var nlob := 3 + int(absf(pts[0].x * 7.0 + pts[0].z * 3.0)) % 3
	for i in n:
		var fwd := (pts[mini(i + 1, n - 1)] - pts[maxi(i - 1, 0)]).normalized()
		var ref := Vector3.UP if absf(fwd.y) < 0.9 else Vector3.RIGHT
		var side := fwd.cross(ref).normalized()
		if prev_side != Vector3.ZERO:
			# giữ khung xoay liên tục (không lật ống)
			side = (prev_side - fwd * prev_side.dot(fwd)).normalized()
		prev_side = side
		var up := side.cross(fwd).normalized()
		var tt := float(i) / (n - 1)
		var ring := PackedVector3Array()
		var col := PackedColorArray()
		for k in sides:
			var a := TAU * k / sides
			var lob := sin(a * nlob + phase + tt * _twist * TAU) if _lobes > 0.0 else 0.0
			var off := side * cos(a) + up * sin(a)
			var v := pts[i] + off * rad[i] * (1.0 + _lobes * lob + 0.04 * sin(a * 7.0 + i * 1.3))
			ring.append(v)
			var c := _bark_col(v.y, ground)
			if _lobes > 0.0:
				c = c.lerp(BARK_DARK, clampf(-lob * 0.75, 0.0, 1.0)).lerp(BARK_HIGH, clampf(lob - 0.45, 0.0, 1.0) * 0.5)
			if off.y > 0.45:
				c = c.lerp(BARK_MOSS, clampf((off.y - 0.45) * 1.6, 0.0, 1.0) * 0.55)
			col.append(c)
		rings.append(ring)
		cols.append(col)
	for i in n - 1:
		var ra: PackedVector3Array = rings[i]
		var rb: PackedVector3Array = rings[i + 1]
		var ca: PackedColorArray = cols[i]
		var cb: PackedColorArray = cols[i + 1]
		for k in sides:
			var k2 := (k + 1) % sides
			_v(st, ra[k], ca[k]); _v(st, rb[k], cb[k]); _v(st, ra[k2], ca[k2])
			_v(st, ra[k2], ca[k2]); _v(st, rb[k], cb[k]); _v(st, rb[k2], cb[k2])
	# nắp nhọn cuối
	var last: PackedVector3Array = rings[n - 1]
	var lc: PackedColorArray = cols[n - 1]
	var tip := pts[n - 1] + (pts[n - 1] - pts[n - 2]).normalized() * rad[n - 1] * tip_len
	for k in sides:
		_v(st, last[k], lc[k]); _v(st, tip, BARK_DARK); _v(st, last[(k + 1) % sides], lc[(k + 1) % sides])
	# nắp đầu
	var first: PackedVector3Array = rings[0]
	var fc: PackedColorArray = cols[0]
	for k in sides:
		_v(st, first[(k + 1) % sides], fc[(k + 1) % sides]); _v(st, pts[0], fc[k]); _v(st, first[k], fc[k])


static func _v(st: SurfaceTool, p: Vector3, c: Color) -> void:
	st.set_color(c)
	st.add_vertex(p)


static func _bark_col(y: float, ground: float) -> Color:
	var t := clampf((y - ground) / 1.0, 0.0, 1.0)
	var c := MOSS.lerp(BARK_LOW, smoothstep(0.0, 1.0, t))
	return c.lerp(BARK_HIGH, clampf((y - ground - 1.0) / 3.0, 0.0, 1.0))


## Rễ có chân xòe: ống chính dọc `path` (bán kính r0 → r1) dừng trước cuối 2 đoạn (đầu bo tròn), rồi
## `prongs` mũi nhọn mọc từ bên trong đầu ống, tiếp đúng hướng ống (không gãy góc, không lộ mối nối), tỏa ngang `spread` m, cắm xuống bùn
static func _root(st: SurfaceTool, path: PackedVector3Array, r0: float, r1: float, prongs: int, spread: float,
		rng: RandomNumberGenerator, sides: int, bulge := 0.1) -> void:
	var n := path.size()
	var s := n - 3
	var main := path.slice(0, s + 1)
	var rs := lerpf(r0, r1, float(s) / float(n - 1))
	_tube(st, main, _taper(s, r0, rs, bulge), sides, 0.0, 0.35)
	var tan := (path[s] - path[s - 1]).normalized()
	# mũi xòe mọc từ BÊN TRONG đầu ống chính (lùi lại 1 đoạn, nhỏ hơn ống) – đầu ống tròn nhọn nằm lẫn trong các mũi
	var q := path[s].lerp(path[s - 1], 0.35)
	var flat := Vector3(tan.x, 0, tan.z)
	if flat.length() < 0.05:
		flat = Vector3(path[n - 1].x - path[0].x, 0, path[n - 1].z - path[0].z)
	flat = flat.normalized()
	var side := flat.cross(Vector3.UP)
	var end := path[n - 1]
	for k in prongs:
		var f := float(k) - float(prongs - 1) * 0.5
		var gg := Vector3(end.x, -0.38, end.z) + side * f * spread * rng.randf_range(0.8, 1.2) + flat * rng.randf_range(0.0, spread * 0.6)
		var L := q.distance_to(gg)
		var sp := _bez(q, q + tan * L * 0.42, gg + Vector3(0, L * 0.4, 0), gg, 6)
		_tube(st, sp, _taper(6, rs * (0.95 if prongs > 1 else 1.0), rs * 0.07, 0.05), maxi(sides - 1, 4), 0.0, 2.2)


static func _bez(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, n: int) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in n + 1:
		var t := float(i) / n
		var u := 1.0 - t
		out.append(p0 * u * u * u + p1 * 3.0 * u * u * t + p2 * 3.0 * u * t * t + p3 * t * t * t)
	return out


static func _taper(n: int, r0: float, r1: float, bulge := 0.0) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for i in n + 1:
		var t := float(i) / n
		out.append(lerpf(r0, r1, t) * (1.0 + bulge * sin(t * PI)))
	return out


## Sợi rêu rủ: dải hẹp lởm chởm treo dưới điểm `p`, dài tới `max_len` m (như cổ thụ xoắn, màu rêu trầm tông đầm)
static func _strand(st: SurfaceTool, p0: Vector3, rng: RandomNumberGenerator, max_len: float) -> void:
	var p := p0 - Vector3(0, 0.05, 0)
	var length := rng.randf_range(0.45, 1.0) * max_len
	var w := rng.randf_range(0.05, 0.12)
	var face := Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized()
	var across := Vector3(-face.z, 0, face.x)
	var prev_l := p - across * w
	var prev_r := p + across * w
	var base_c := Color(0.26, 0.31, 0.16).lerp(Color(0.4, 0.43, 0.28), rng.randf())
	for k in 6:
		var t := (k + 1.0) / 6.0
		var c := p + Vector3(sin(t * 5.0 + p.x) * 0.1, -t * length, cos(t * 4.0 + p.z) * 0.1)
		var ww := w * (1.0 - t * 0.85) * (1.0 + 0.3 * sin(k * 2.7))
		var l := c - across * ww
		var r := c + across * ww
		var ct := base_c.darkened(0.2 * (1.0 - t))
		for q in [prev_l, l, prev_r, prev_r, l, r]:
			_v(st, q, ct)
		prev_l = l
		prev_r = r


static func _commit(st: SurfaceTool) -> ArrayMesh:
	st.index()
	st.generate_normals()
	return st.commit()


static func _save_mesh(m: Mesh, nm: String) -> Mesh:
	ResourceSaver.save(m, out_dir + nm + ".res", ResourceSaver.FLAG_COMPRESS)
	return load(out_dir + nm + ".res")


static func _save_scene(root: Node3D, nm: String) -> Error:
	for c in root.get_children():
		c.owner = root
	var ps := PackedScene.new()
	var err := ps.pack(root)
	root.free()
	if err == OK:
		err = ResourceSaver.save(ps, out_dir + nm + ".tscn")
	return err


# ------------------------------------------------------------------ cây đước

static func _build_tree(nm: String, d: Dictionary, bark: Material, leaf: ShaderMaterial) -> Error:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(d["seed"])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var h: float = d["h"]
	var r: float = d["r"]
	var crown: float = d["crown"]
	var lean := Vector3(rng.randf_range(-0.5, 0.5), 0, rng.randf_range(-0.5, 0.5)) * h * 0.06
	# thân: chân thân lơ lửng giữa chùm rễ (đứng trên rễ), bạnh to ở chỗ rễ tỏa, thon dần, uốn lượn + MÚI VẶN XOẮN
	var y0 := crown * 0.3
	var ph := rng.randf() * TAU
	var trunk := PackedVector3Array()
	for i in 13:
		var t := i / 12.0
		trunk.append(Vector3(sin(t * 2.4 + ph) * h * 0.05 + lean.x * t, lerpf(y0, h, t), cos(t * 1.9 + ph) * h * 0.045 + lean.z * t))
	var tr := PackedFloat32Array()
	for i in 13:
		var t := i / 12.0
		var flare := 1.0 + 0.9 * pow(maxf(0.0, 1.0 - t * 3.2), 2.0)
		tr.append(lerpf(r * 1.12, r * 0.4, t) * flare)
	_lobes = 0.32
	_twist = 2.0
	_tube(st, trunk, tr, 12)
	# 2–3 sợi xoắn bện quanh thân (thân như nhiều sợi vặn vào nhau)
	_lobes = 0.08
	_twist = 0.5
	var strands := 3 if h > 5.0 else 2
	for si in strands:
		var a0 := ph + TAU * si / strands
		var sp := PackedVector3Array()
		var sr := PackedFloat32Array()
		for k in 9:
			var t := k / 8.0 * 0.72
			var ti := t * 12.0
			var c := trunk[int(ti)].lerp(trunk[mini(int(ti) + 1, 12)], ti - floor(ti))
			var rr := lerpf(tr[int(ti)], tr[mini(int(ti) + 1, 12)], ti - floor(ti))
			var a := a0 + t * TAU * 1.1
			sp.append(c + Vector3(cos(a), 0, sin(a)) * rr * 0.9)
			sr.append(rr * lerpf(0.5, 0.2, t / 0.72))
		_tube(st, sp, sr, 7, 0.0, 2.0)
	var trunk_at := func(y: float) -> Vector3:
		var t := clampf((y - y0) / (h - y0), 0.0, 1.0)
		return trunk[int(round(t * 12.0))]
	_lobes = 0.14
	_twist = 0.7
	# rễ chống to: từ thân vồng lên ra ngoài rồi cắm dốc xuống bùn, cuối xòe 3 mũi nhọn; rễ phụ vồng từ lưng rễ chính
	var nr: int = d["roots"]
	var reach: Array = d["reach"]
	var mains: Array = []
	for i in nr:
		var a := TAU * (i + rng.randf_range(-0.3, 0.3)) / nr
		var dir := Vector3(cos(a), 0, sin(a))
		var h0 := crown * rng.randf_range(0.4, 1.0)
		var p0: Vector3 = trunk_at.call(h0) + dir * r * 0.4
		var R := rng.randf_range(float(reach[0]), float(reach[1])) * (0.75 + 0.25 * h0 / crown)
		var g := Vector3(p0.x, 0, p0.z) + dir * R
		var p1 := p0 + dir * R * 0.38 + Vector3(0, crown * 0.32, 0)
		var p2 := g + Vector3(0, h0 * 1.05 + 0.3, 0) - dir * R * 0.04
		var path := _bez(p0, p1, p2, g + Vector3(0, -0.05, 0), 10)
		var rr := r * float(d["root_r"]) * rng.randf_range(0.8, 1.15)
		_root(st, path, rr, rr * 0.55, 3, R * 0.12, rng, 7, 0.12)
		mains.append([path, dir, R, rr])
	for i in int(d["sub"]):
		var m: Array = mains[(i * 7) % mains.size()]
		var path: PackedVector3Array = m[0]
		var dir: Vector3 = m[1]
		var rr: float = m[3] * 0.6
		var p0 := path[rng.randi_range(4, 5)]
		var side := dir.cross(Vector3.UP) * rng.randf_range(-0.6, 0.6)
		var g := Vector3(p0.x, 0, p0.z) + (dir + side).normalized() * float(m[2]) * rng.randf_range(0.55, 0.8)
		var sp := _bez(p0, p0 + (dir + side) * 0.5 + Vector3(0, 0.45, 0), g + Vector3(0, p0.y * 0.9, 0), g + Vector3(0, -0.05, 0), 9)
		_root(st, sp, rr, rr * 0.5, 2, 0.35, rng, 6)
	# tầng cành + mâm lá
	var tiers: Array = d["tiers"]
	var tier_lumps: Array = []
	var hang_from: Array[Vector3] = []
	var hang: Array[Vector3] = []
	var phase := rng.randf() * TAU
	for ti in tiers.size():
		var tier: Array = tiers[ti]
		var lumps: Array = []
		var nb: int = tier[1]
		for j in nb:
			# so le: tầng sau lệch nửa bước góc so với tầng trước; cành dài / ngắn, cao / thấp xen kẽ
			var a := phase + TAU * (j + 0.5 * (ti % 2) + rng.randf_range(-0.12, 0.12)) / nb
			var dir := Vector3(cos(a), 0, sin(a))
			var alt := 1.0 if j % 2 == 0 else -1.0
			var hb := h * float(tier[0]) + alt * 0.22 + rng.randf_range(-0.1, 0.1)
			var p0: Vector3 = trunk_at.call(hb)
			var L := float(tier[2]) * (1.0 if alt > 0.0 else 0.8) * rng.randf_range(0.9, 1.1)
			var tip := p0 + dir * L + Vector3(0, L * 0.35, 0)
			var wob := Vector3(rng.randf_range(-0.3, 0.3), rng.randf_range(-0.15, 0.25), rng.randf_range(-0.3, 0.3)) * L
			var bp := _bez(p0, p0 + dir * L * 0.35 + Vector3(0, 0.15, 0) + wob, tip - dir * L * 0.25 - wob * 0.5, tip, 6)
			_lobes = 0.12
			_twist = 0.9
			_tube(st, bp, _taper(6, r * 0.42 * (1.0 - ti * 0.12), r * 0.14, 0.0), 7)
			for q in [2, 3, 4]:
				hang.append(bp[q])
			var sc := float(tier[3]) * rng.randf_range(0.9, 1.1)
			var pc := tip + Vector3(0, PAD.y * sc * 0.4, 0)
			lumps.append(["ell", pc, PAD * sc * Vector3(1, rng.randf_range(0.85, 1.15), 1)])
			# 2 chùm nhỏ bám mép mâm (vỡ dáng tròn đều – chùm lá gồ ghề)
			for k in 2:
				var oa := a + rng.randf_range(-1.4, 1.4)
				var off := Vector3(cos(oa), 0, sin(oa)) * PAD.x * sc * rng.randf_range(0.55, 0.8) + Vector3(0, PAD.y * sc * rng.randf_range(0.0, 0.45), 0)
				lumps.append(["ell", pc + off, PAD * sc * rng.randf_range(0.5, 0.62)])
			hang_from.append(bp[3])
		tier_lumps.append(lumps)
	var topc := trunk[12] + Vector3(0, PAD.y * float(d["top"]) * 0.6, 0)
	var top_l: Array = [["ell", topc, PAD * float(d["top"]) * Vector3(0.95, 1.1, 0.95)]]
	for k in 3:
		var oa := phase + TAU * k / 3.0
		top_l.append(["ell", topc + Vector3(cos(oa), 0.35, sin(oa)) * PAD.x * float(d["top"]) * 0.55, PAD * float(d["top"]) * 0.55])
	tier_lumps.append(top_l)
	# rễ khí sinh mảnh rủ từ cành tầng dưới
	_lobes = 0.0
	for i in int(d["aerial"]):
		var top: Vector3 = hang_from[i % hang_from.size()] + Vector3(rng.randf_range(-0.3, 0.3), -0.1, rng.randf_range(-0.3, 0.3))
		var bot := Vector3(top.x + rng.randf_range(-0.15, 0.15), rng.randf_range(0.6, 1.8), top.z + rng.randf_range(-0.15, 0.15))
		var ap := _bez(top, top.lerp(bot, 0.33) + Vector3(0.06, 0, 0), top.lerp(bot, 0.66) - Vector3(0.06, 0, 0), bot, 5)
		_tube(st, ap, _taper(5, 0.04, 0.022), 4)
	var trunk_mesh := _save_mesh(_commit(st), nm + "_trunk")
	# rêu rủ dưới cành (như cổ thụ xoắn)
	var ms := SurfaceTool.new()
	ms.begin(Mesh.PRIMITIVE_TRIANGLES)
	hang.shuffle()
	for i in mini(int(d["moss"]), hang.size()):
		_strand(ms, hang[i], rng, h * 0.22)
	var root := Node3D.new()
	root.name = "Mangrove"
	var tm := MeshInstance3D.new()
	tm.name = "Trunk"
	tm.mesh = trunk_mesh
	tm.material_override = bark
	root.add_child(tm)
	if not hang.is_empty() and int(d["moss"]) > 0:
		var mm := MeshInstance3D.new()
		mm.name = "Moss"
		mm.mesh = _save_mesh(_commit(ms), nm + "_moss")
		mm.material_override = _moss_material()
		mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mm)
	# mỗi tầng một mesh lá + vật liệu riêng (tối đáy mâm → sáng đỉnh mâm: các tầng tách nhau rõ)
	var total := 0
	for ti in tier_lumps.size():
		var lumps: Array = tier_lumps[ti]
		var cnt := int(float(d["per"]) * lumps.size() * 0.55)
		total += cnt
		var cmesh := _save_mesh(TreeVariantBuilder._canopy({"lumps": lumps, "leaves": cnt, "leaf": LEAF_SIZE}, rng), "%s_canopy_%d" % [nm, ti])
		var cm := MeshInstance3D.new()
		cm.name = "Canopy_%d" % ti
		cm.mesh = cmesh
		cm.material_override = _leaf_for(leaf, cmesh)
		root.add_child(cm)
	print("Cây đước %s: %d lá, %d tầng tán" % [nm, total, tier_lumps.size()])
	return _save_scene(root, nm)


# ------------------------------------------------------------------ bức rễ (module 4 m)

static func _build_wall(bark: Material, leaf: ShaderMaterial, wv: Array) -> Error:
	var nm: String = wv[0]
	var prof: String = wv[2]
	var rng := RandomNumberGenerator.new()
	rng.seed = int(wv[1])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w := 4.0
	var top := 3.6
	var hang: Array[Vector3] = []
	_lobes = 0.13
	_twist = 0.8
	# rễ đứng chen nhau (to nhỏ xen kẽ, nghiêng lệch), chân tòe ra trước / sau như rễ chống
	var nv := 22
	for i in nv:
		var x := -w * 0.5 + (i + rng.randf_range(0.1, 0.9)) * w / nv
		var z := rng.randf_range(-0.3, 0.3)
		var t0 := Vector3(x + rng.randf_range(-0.6, 0.6), top + rng.randf_range(-0.2, 0.6), z * 0.5)
		var foot := rng.randf_range(-0.7, 0.7)
		var b0 := Vector3(x + rng.randf_range(-0.3, 0.3), -0.25, z + foot)
		var wob := Vector3(rng.randf_range(-0.3, 0.3), 0, rng.randf_range(-0.15, 0.15))
		var mid2 := t0.lerp(b0, 0.7) - wob
		mid2.z = z
		var path := _bez(t0, t0.lerp(b0, 0.33) + wob, mid2, b0, 10)
		var rr := rng.randf_range(0.06, 0.12) if i % 3 else rng.randf_range(0.14, 0.21)
		if rr > 0.1:
			_root(st, path, rr * 0.75, rr * 1.15, 3, 0.28, rng, 6)
		else:
			_tube(st, path, _taper(10, rr * 0.75, rr * 1.2, 0.1), 6)
		hang.append(path[2])
	# rễ chống vồng ra hai phía (tạo bề dày bụi rễ)
	for i in 10:
		var sgn := 1.0 if i % 2 == 0 else -1.0
		var x := rng.randf_range(-w * 0.5, w * 0.5)
		var h0 := rng.randf_range(1.2, 2.4)
		var p0 := Vector3(x, h0, rng.randf_range(-0.15, 0.15))
		var g := Vector3(x + rng.randf_range(-0.6, 0.6), -0.25, sgn * rng.randf_range(0.8, 1.3))
		var path := _bez(p0, p0 + Vector3(0, 0.35, sgn * 0.45), g + Vector3(0, h0 * 0.9, -sgn * 0.1), g, 8)
		var rr := rng.randf_range(0.08, 0.13)
		_root(st, path, rr, rr * 0.5, 3, 0.25, rng, 6, 0.15)
	# rễ bện chéo
	for i in 6:
		var x0 := rng.randf_range(-w * 0.5, w * 0.5)
		var x1 := clampf(x0 + rng.randf_range(-2.0, 2.0), -w * 0.6, w * 0.6)
		var z := rng.randf_range(-0.3, 0.3)
		var a := Vector3(x0, top * rng.randf_range(0.7, 1.0), z)
		var b := Vector3(x1, -0.2, z + rng.randf_range(-0.2, 0.2))
		var path := _bez(a, a.lerp(b, 0.3) + Vector3(0, 0.3, rng.randf_range(-0.2, 0.2)), a.lerp(b, 0.7) + Vector3(0, 0.4, 0), b, 9)
		var rr := rng.randf_range(0.04, 0.075)
		_tube(st, path, _taper(9, rr, rr * 0.6, 0.15), 5)
	# viền lá trên đỉnh (bụi đước phía trên chùm rễ) – tràn quá mép module để các module nối liền
	# 2 tầng mâm lá: tầng dưới rộng ngang mép rễ, tầng trên lệch so le
	var lumps: Array = []
	match prof:
		"low":
			lumps = [
				["ell", Vector3(-1.2, top + 0.2, 0.25), Vector3(1.25, 0.8, 1.0)],
				["ell", Vector3(1.2, top + 0.15, -0.25), Vector3(1.25, 0.8, 1.0)],
				["ell", Vector3(0.0, top + 1.1, 0.0), Vector3(1.3, 0.85, 0.95)],
				["ell", Vector3(-1.9, top + 1.0, -0.1), Vector3(0.8, 0.6, 0.75)],
				["ell", Vector3(1.9, top + 1.05, 0.15), Vector3(0.8, 0.6, 0.75)],
				["ell", Vector3(-0.6, top + 0.7, 0.6), Vector3(0.6, 0.45, 0.5)],
				["ell", Vector3(0.7, top + 0.6, -0.6), Vector3(0.6, 0.45, 0.5)],
			]
		"tall":
			# một cây con vươn cao lệch trái: thân xoắn + 3 tầng chùm lá
			_lobes = 0.2
			_twist = 1.4
			var sx := rng.randf_range(-1.2, -0.6)
			var stem := _bez(Vector3(sx, top - 1.2, 0), Vector3(sx + 0.3, top + 0.4, 0.2), Vector3(sx - 0.2, top + 1.6, -0.1), Vector3(sx + 0.1, top + 2.8, 0), 8)
			_tube(st, stem, _taper(8, 0.2, 0.08, 0.1), 9)
			for q in [3, 5, 6]:
				hang.append(stem[q])
			lumps = [
				["ell", Vector3(1.1, top + 0.2, -0.2), Vector3(1.3, 0.75, 1.0)],
				["ell", Vector3(sx + 0.2, top + 1.2, 0.3), Vector3(1.4, 0.75, 1.1)],
				["ell", Vector3(sx - 0.3, top + 2.1, -0.2), Vector3(1.1, 0.7, 0.95)],
				["ell", Vector3(sx + 0.1, top + 3.0, 0.0), Vector3(0.85, 0.65, 0.8)],
				["ell", Vector3(1.8, top + 0.9, 0.2), Vector3(0.7, 0.55, 0.7)],
			]
		_:
			# tán mỏng, thấp, lượn sóng (vẫn phủ kín đầu rễ) – rêu rủ nhiều
			lumps = [
				["ell", Vector3(-1.4, top + 0.1, 0.2), Vector3(1.2, 0.5, 0.95)],
				["ell", Vector3(1.3, top - 0.05, -0.15), Vector3(1.2, 0.5, 0.95)],
				["ell", Vector3(0.0, top + 0.35, 0.05), Vector3(1.0, 0.45, 0.8)],
				["ell", Vector3(-2.0, top + 0.5, -0.2), Vector3(0.65, 0.4, 0.6)],
			]
	var roots := _save_mesh(_commit(st), nm + "_roots")
	var nleaf := 1500 if prof == "low" else (1300 if prof == "tall" else 1000)
	var leaves := _save_mesh(TreeVariantBuilder._canopy({"lumps": lumps, "leaves": nleaf, "leaf": LEAF_SIZE}, rng), nm + "_leaves")
	var ms := SurfaceTool.new()
	ms.begin(Mesh.PRIMITIVE_TRIANGLES)
	hang.shuffle()
	for k in mini(10 if prof == "sparse" else 6, hang.size()):
		_strand(ms, hang[k], rng, 1.6)
	var root := Node3D.new()
	root.name = "RootWall"
	var rm := MeshInstance3D.new()
	rm.name = "Roots"
	rm.mesh = roots
	rm.material_override = bark
	root.add_child(rm)
	var lm := MeshInstance3D.new()
	lm.name = "Leaves"
	lm.mesh = leaves
	lm.material_override = _leaf_for(leaf, leaves)
	root.add_child(lm)
	var mm := MeshInstance3D.new()
	mm.name = "Moss"
	mm.mesh = _save_mesh(_commit(ms), nm + "_moss")
	mm.material_override = _moss_material()
	mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mm)
	print("Bức rễ %s: %d tam giác rễ" % [nm, roots.surface_get_array_len(0) / 3])
	return _save_scene(root, nm)


# ------------------------------------------------------------------ cụm rễ bò trên đất

static func _build_sprawl(bark: Material) -> Error:
	var rng := RandomNumberGenerator.new()
	rng.seed = 202
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_lobes = 0.15
	_twist = 0.7
	# gốc u lồi giữa (khúc gốc vùi nửa dưới bùn) – ống nằm ngang ngắn
	var hub := _bez(Vector3(-0.9, 0.05, -0.1), Vector3(-0.4, 0.55, 0), Vector3(0.4, 0.6, 0.05), Vector3(1.0, 0.1, 0.1), 8)
	_tube(st, hub, _taper(8, 0.28, 0.18, 0.6), 9)
	var nr := 11
	for i in nr:
		var a := TAU * (i + rng.randf_range(-0.3, 0.3)) / nr
		var dir := Vector3(cos(a), 0, sin(a))
		var start := hub[rng.randi_range(2, 6)] + Vector3(0, -0.05, 0)
		var R := rng.randf_range(1.5, 2.8)
		var end := Vector3(start.x, -0.12, start.z) + dir * R
		var apex := rng.randf_range(0.25, 0.5)
		var path := _bez(start, start + dir * R * 0.25 + Vector3(0, apex, 0), end - dir * R * 0.3 + Vector3(0, apex * 0.8, 0), end, 9)
		var rr := rng.randf_range(0.1, 0.16)
		_tube(st, path, _taper(9, rr, rr * 0.4), 6)
		# chân rễ: các nhánh nhỏ tòe ra như ngón
		for k in 2:
			var q := path[rng.randi_range(5, 7)]
			var side := dir.cross(Vector3.UP) * (1.0 if k == 0 else -1.0)
			var g := Vector3(q.x, -0.1, q.z) + side * rng.randf_range(0.25, 0.5) + dir * rng.randf_range(0.1, 0.35)
			_tube(st, _bez(q, q + side * 0.1 + Vector3(0, 0.08, 0), g + Vector3(0, 0.12, 0), g, 4), _taper(4, rr * 0.6, rr * 0.3), 4)
	var roots := _save_mesh(_commit(st), "root_sprawl_roots")
	var root := Node3D.new()
	root.name = "RootSprawl"
	var rm := MeshInstance3D.new()
	rm.name = "Roots"
	rm.mesh = roots
	rm.material_override = bark
	rm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(rm)
	var rock := StandardMaterial3D.new()
	rock.albedo_texture = load(ROCK_TEX)
	rock.albedo_color = Color(0.8, 0.8, 0.72)
	rock.uv1_triplanar = true
	rock.uv1_scale = Vector3.ONE * 0.6
	for i in 4:
		var mi := MeshInstance3D.new()
		mi.name = "Rock_%d" % i
		var sm := SphereMesh.new()
		var r := rng.randf_range(0.15, 0.32)
		sm.radius = r
		sm.height = r * 1.2
		sm.radial_segments = 7
		sm.rings = 4
		mi.mesh = sm
		mi.material_override = rock
		var a := rng.randf() * TAU
		mi.position = Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.9, 2.2) + Vector3(0, r * 0.25, 0)
		mi.rotation = Vector3(rng.randf(), rng.randf() * TAU, rng.randf())
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
	return _save_scene(root, "root_sprawl")


# ------------------------------------------------------------------ ụ rễ (giữ Ấn) + đập rễ (chặn thác) – hố lũ ③

static func _build_mound(bark: Material) -> Error:
	var rng := RandomNumberGenerator.new()
	rng.seed = 303
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_lobes = 0.2
	_twist = 1.1
	# lồng rễ: rễ to vồng từ đất ngoài lên cao rồi quặp vào trong (chừa khoảng trống giữa cho Ấn)
	var n := 11
	for i in n:
		var a := TAU * (i + rng.randf_range(-0.2, 0.2)) / n
		var d := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-d.z, 0, d.x) * rng.randf_range(-0.4, 0.4)
		var r0 := rng.randf_range(2.0, 2.6)
		var top := rng.randf_range(1.7, 2.5)
		var g := d * r0 + Vector3(0, -0.2, 0)
		var path := _bez(g, d * (r0 * 0.85) + side + Vector3(0, top * 0.9, 0), d * 0.9 + side * 0.5 + Vector3(0, top * 1.15, 0),
			d * rng.randf_range(0.45, 0.7) + Vector3(0, top * rng.randf_range(0.6, 0.8), 0), 10)
		var rr := rng.randf_range(0.13, 0.2)
		_tube(st, path, _taper(10, rr * 1.4, rr * 0.35, 0.15), 8, 0.0, 2.0)
	# rễ bò tỏa ra đất (ụ lan ra, nối với gân rễ)
	_lobes = 0.14
	for i in 9:
		var a := TAU * (i + rng.randf_range(-0.3, 0.3)) / 9.0
		var d := Vector3(cos(a), 0, sin(a))
		var p0 := d * 1.8 + Vector3(0, 0.15, 0)
		var e := d * rng.randf_range(3.2, 4.4) + Vector3(0, -0.15, 0)
		var path := _bez(p0, p0 + d * 0.6 + Vector3(0, 0.35, 0), e - d * 0.8 + Vector3(0, 0.25, 0), e, 7)
		_root(st, path, 0.15, 0.08, 3, 0.25, rng, 7, 0.1)
	# gò rễ ở chân (bệ lồi)
	_lobes = 0.25
	_twist = 0.5
	for i in 5:
		var a := TAU * i / 5.0 + 0.3
		var d := Vector3(cos(a), 0, sin(a))
		_tube(st, _bez(d * 2.4 + Vector3(0, -0.1, 0), d * 1.6 + Vector3(0, 0.55, 0), -d * 0.2 + Vector3(0, 0.6, 0), -d * 1.4 + Vector3(0, -0.1, 0), 8),
			_taper(8, 0.32, 0.22, 0.4), 9)
	var roots := _save_mesh(_commit(st), "root_mound_roots")
	var root := Node3D.new()
	root.name = "RootMound"
	var rm := MeshInstance3D.new()
	rm.name = "Roots"
	rm.mesh = roots
	rm.material_override = bark
	root.add_child(rm)
	print("Ụ rễ: %d tam giác" % (roots.surface_get_array_len(0) / 3))
	return _save_scene(root, "root_mound")


static func _build_dam(bark: Material) -> Error:
	var rng := RandomNumberGenerator.new()
	rng.seed = 404
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hang: Array[Vector3] = []
	var w := 6.4
	var top := 3.4
	_lobes = 0.22
	_twist = 1.2
	# rễ to đan chéo (kiểu đập bện): nghiêng trái / phải xen kẽ, chân cắm xuống lòng suối
	for i in 9:
		var sgn := 1.0 if i % 2 == 0 else -1.0
		var x0 := -w * 0.5 + (i + rng.randf_range(0.0, 1.0)) * w / 9.0
		var a := Vector3(x0 - sgn * rng.randf_range(0.6, 1.4), -0.3, rng.randf_range(-0.35, 0.35))
		var b := Vector3(x0 + sgn * rng.randf_range(0.4, 1.2), top * rng.randf_range(0.8, 1.05), rng.randf_range(-0.3, 0.3))
		var path := _bez(a, a.lerp(b, 0.33) + Vector3(0, 0, rng.randf_range(-0.3, 0.3)), a.lerp(b, 0.66) + Vector3(sgn * 0.2, 0.2, 0), b, 9)
		var rr := rng.randf_range(0.2, 0.32)
		_tube(st, path, _taper(9, rr * 1.2, rr * 0.55, 0.15), 9, 0.0, 1.6)
		hang.append(path[6])
	# rễ nằm ngang bó đập (2 tầng) + rễ đứng nhỏ chen
	_lobes = 0.16
	_twist = 0.8
	for k in 3:
		var y := 0.6 + k * 1.1
		var path := _bez(Vector3(-w * 0.55, y + rng.randf_range(-0.2, 0.2), 0.1), Vector3(-w * 0.2, y + 0.35, -0.2),
			Vector3(w * 0.2, y - 0.25, 0.2), Vector3(w * 0.55, y + rng.randf_range(-0.2, 0.2), -0.1), 12)
		_tube(st, path, _taper(12, 0.2, 0.16, 0.2), 8)
		hang.append(path[4])
		hang.append(path[9])
	for i in 10:
		var x := rng.randf_range(-w * 0.45, w * 0.45)
		var path := _bez(Vector3(x, -0.2, rng.randf_range(-0.3, 0.3)), Vector3(x + rng.randf_range(-0.4, 0.4), top * 0.4, 0.2),
			Vector3(x + rng.randf_range(-0.4, 0.4), top * 0.75, -0.2), Vector3(x + rng.randf_range(-0.3, 0.3), top * rng.randf_range(0.7, 1.0), 0), 8)
		var rr := rng.randf_range(0.08, 0.13)
		_tube(st, path, _taper(8, rr * 1.2, rr * 0.5, 0.1), 6, 0.0, 2.0)
	var roots := _save_mesh(_commit(st), "root_dam_roots")
	var ms := SurfaceTool.new()
	ms.begin(Mesh.PRIMITIVE_TRIANGLES)
	for q in hang:
		_strand(ms, q, rng, 1.4)
	var root := Node3D.new()
	root.name = "RootDam"
	var rm := MeshInstance3D.new()
	rm.name = "Roots"
	rm.mesh = roots
	rm.material_override = bark
	root.add_child(rm)
	var mm := MeshInstance3D.new()
	mm.name = "Moss"
	mm.mesh = _save_mesh(_commit(ms), "root_dam_moss")
	mm.material_override = _moss_material()
	mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mm)
	print("Đập rễ: %d tam giác" % (roots.surface_get_array_len(0) / 3))
	return _save_scene(root, "root_dam")


## Hàng rào dây gỗ quấn kín Ấn (cao ~2,4 m, bán kính ~1,35 m): vòng cọc rễ xoắn cắm đứng (ngọn vót, chụm nhẹ vào trong)
## + dây gỗ xoắn ốc quấn chéo hai chiều quanh hàng cọc + vòng dây trên đỉnh + gai móc – nhìn xuyên khe thấy Ấn bên trong
## (đọc rõ "bị khóa"). Gốc ở mặt đất, Ấn nằm giữa.
static func _build_cage(bark: Material) -> Error:
	var rng := RandomNumberGenerator.new()
	rng.seed = 515
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hang: Array[Vector3] = []
	var R := 1.35
	var H := 2.4
	# cọc rễ đứng
	_lobes = 0.22
	_twist = 1.6
	var n := 13
	for i in n:
		var a := TAU * (i + rng.randf_range(-0.2, 0.2)) / n
		var h := H * rng.randf_range(0.85, 1.15)
		var r0 := rng.randf_range(0.16, 0.22)
		var pts := PackedVector3Array()
		var rad := PackedFloat32Array()
		var wob := rng.randf_range(-0.12, 0.12)
		for k in 7:
			var t := k / 6.0
			var rr := R * (1.0 - 0.18 * t * t) + (0.2 if k == 0 else 0.0)
			var aa := a + wob * sin(t * 3.0)
			pts.append(Vector3(cos(aa) * rr, -0.3 + (h + 0.3) * t, sin(aa) * rr))
			rad.append(lerpf(r0 * 1.6, r0 * 0.25, pow(t, 1.3)))
		_tube(st, pts, rad, 7, 0.0, 0.6)
		hang.append(pts[4])
	# dây gỗ quấn xoắn ốc hai chiều quanh hàng cọc
	_lobes = 0.12
	_twist = 4.0
	for v in 4:
		var dir := 1.0 if v % 2 == 0 else -1.0
		var a0 := TAU * v / 4.0 + rng.randf() * 0.5
		var pts := PackedVector3Array()
		var m := 34
		for k in m + 1:
			var t := k / float(m)
			var y := 0.1 + t * (H - 0.35)
			var aa := a0 + dir * t * TAU * 1.15
			var rr := R * (1.0 - 0.18 * pow(y / H, 2.0)) + 0.1 + 0.04 * sin(t * 23.0)
			pts.append(Vector3(cos(aa) * rr, y, sin(aa) * rr))
		_tube(st, pts, _taper(m, 0.11, 0.08, 0.0), 6, 0.0, 0.5)
	# vòng dây ngang: chân + đỉnh
	for yy: float in [0.35, H - 0.3]:
		var pts := PackedVector3Array()
		var rr := R * (1.0 - 0.18 * pow(yy / H, 2.0)) + 0.1
		for k in 29:
			var aa := TAU * k / 28.0
			pts.append(Vector3(cos(aa) * rr, yy + 0.07 * sin(aa * 4.0), sin(aa) * rr))
		_tube(st, pts, _taper(28, 0.085, 0.085, 0.0), 6, 0.0, 0.4)
	# gai móc ra ngoài
	_lobes = 0.0
	for i in 16:
		var a := rng.randf() * TAU
		var y := rng.randf_range(0.3, H - 0.3)
		var rr := R * (1.0 - 0.18 * pow(y / H, 2.0)) + 0.1
		var p0 := Vector3(cos(a) * rr, y, sin(a) * rr)
		var d := Vector3(cos(a), rng.randf_range(-0.1, 0.6), sin(a)).normalized()
		_tube(st, PackedVector3Array([p0, p0 + d * 0.3]), PackedFloat32Array([0.05, 0.01]), 4, 0.0, 1.5)
	var roots := _save_mesh(_commit(st), "root_cage_roots")
	var ms := SurfaceTool.new()
	ms.begin(Mesh.PRIMITIVE_TRIANGLES)
	for q in hang:
		_strand(ms, q, rng, 0.9)
	var root := Node3D.new()
	root.name = "RootCage"
	var rm := MeshInstance3D.new()
	rm.name = "Roots"
	rm.mesh = roots
	rm.material_override = bark
	root.add_child(rm)
	var mm := MeshInstance3D.new()
	mm.name = "Moss"
	mm.mesh = _save_mesh(_commit(ms), "root_cage_moss")
	mm.material_override = _moss_material()
	mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mm)
	print("Lồng rễ: %d tam giác" % (roots.surface_get_array_len(0) / 3))
	return _save_scene(root, "root_cage")
