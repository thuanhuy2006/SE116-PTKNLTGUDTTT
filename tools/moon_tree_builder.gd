class_name MoonTreeBuilder
extends RefCounted

## Tán hoa của Cây Trăng: chùm hoa mọc trên các đầu cành của cổ thụ trụi lá (gnarled_bark.res – cùng gốc tọa độ, đơn vị mét, đặt chồng khít,
## KHÔNG xoay cây). Một mesh duy nhất, mỗi tấm vuông quay về camera mang một đống cánh hoa rời (assets/shaders/moon_blossom.gdshader):
##   VERTEX = tâm tấm · UV = góc tấm · UV2 = (thứ tự nở 0..1, nửa cỡ) · COLOR = (độ sáng theo khối, ngả hồng, pha đung đưa, ô ảnh 0..3 / 3)
## BẢN NHẸ dùng chung máy tính + điện thoại: camera của game khóa hướng (luôn từ phía nam nhìn xuống ~50°) nên tấm hoa nào bị che gần hết ở
## góc đó thì bỏ hẳn (~1.245 → ~680 tấm, nhìn không khác). Hệ quả: nhìn từ phía sau cây trong editor thấy tán rỗng – đúng như vậy.
## Đổi góc camera hoặc làm cảnh quay ra sau cây thì sửa `PITCH` / `YAWS` rồi dựng lại.

const BARK := "res://assets/models/jungle/tree_variants/gnarled_bark.res"
const OUT := "res://assets/models/forest_night/moon_tree/blossoms.res"
## Thân cây liền, không hốc (cùng dáng cành với BARK nên tán hoa vẫn khớp)
const TRUNK_OUT := "res://assets/models/forest_night/moon_tree/trunk.res"
## Hai bó rễ chắn đầu lối mòn cánh hoa (components/firefly/root_veil.gd)
const ROOTS_OUT := "res://assets/models/forest_night/moon_tree/roots_%s.res"
const MIN_Y := 6.0
const CLUMPS := 84
const CLUMP_GAP := 1.55
const CARDS := 15
const MID := Vector3(0, 10.0, 0)
const SUN := Vector3(-0.42, 0.78, 0.46)
## Góc camera để xét tấm nào nhìn thấy được: chúc (độ), lệch ngang (rad)
const PITCH := [35.0, 42.5, 50.0, 57.5, 65.0]
const YAWS := [-0.35, 0.0, 0.35]
## Phần diện tích phải lộ ra ở ít nhất một góc thì mới giữ
const KEEP_SEEN := 0.05
const RES := 0.08


static func build_all() -> void:
	build()
	GnarledTreeBuilder.build_solid(TRUNK_OUT)
	build_roots()


## Mỗi bó: gốc ở (0, 0, 0) mép lối, rễ vồng qua giữa lối (bó trái mọc về +X) rồi cắm xuống đất; hai bó lệch nhau theo Z nên vắt chéo vào nhau
static func build_roots() -> void:
	var g := MothGateBuilder.new()
	var bark := func(u: float, w: float) -> Color:
		return Color(0.6, 0.55, 0.52).lerp(Color(1.0, 0.95, 0.92), clampf(0.2 + u * 0.7, 0.0, 1.0)) * lerpf(0.5, 1.1, w)
	for right: bool in [false, true]:
		g.rng.seed = 77 if right else 31
		var s := -1.0 if right else 1.0
		var st := g._st()
		# [vươn tới, đỉnh vồng, cao, lệch z ở giữa, bán kính gốc]
		for r: Array in [[3.9, 0.45, 2.7, 0.0, 0.34], [3.3, 0.5, 1.75, 0.3, 0.27], [4.3, 0.55, 1.15, -0.3, 0.24], [2.3, 0.4, 3.1, -0.2, 0.2], [2.7, 0.5, 0.7, 0.45, 0.2]]:
			var reach: float = r[0]
			var z0 := g.rng.randf_range(-0.35, 0.35)
			var z1: float = r[3] + (0.18 if right else -0.18)
			var pts := MothGateBuilder._curve([Vector3(-0.35 * s, -0.45, z0), Vector3(0.05 * s, r[2] * 0.55, z0 * 0.8),
				Vector3(reach * r[1] * 0.62 * s, r[2], z1 * 0.6), Vector3(reach * (r[1] + 0.18) * s, r[2] * 0.82, z1),
				Vector3(reach * 0.93 * s, r[2] * 0.25, z1 * 1.5), Vector3(reach * 1.04 * s, -0.4, z1 * 1.7)], 22)
			var rad: float = r[4]
			g._tube(st, pts, func(u: float) -> float: return rad * lerpf(1.0, 0.26, u) + 0.1 * exp(-u * 12.0), 8, 3, 0.13, 1.1, bark)
			# rễ con tẽ ra từ lưng rễ lớn
			var k := g.rng.randi_range(8, 14)
			var a: Vector3 = pts[k]
			var tip := a + Vector3(s * g.rng.randf_range(0.5, 1.0), g.rng.randf_range(0.2, 0.55), g.rng.randf_range(-0.4, 0.4))
			g._tube(st, MothGateBuilder._curve([a, a.lerp(tip, 0.5) + Vector3.UP * 0.18, tip], 7), func(u: float) -> float: return rad * 0.34 * lerpf(1.0, 0.15, u), 5, 0, 0.0, 0.0, bark)
		var m := g._commit([st])
		var out := ROOTS_OUT % ("r" if right else "l")
		print("%s: %d tam giác (%s)" % [out, m.surface_get_array_index_len(0) / 3, error_string(ResourceSaver.save(m, out, ResourceSaver.FLAG_COMPRESS))])


static func build() -> Error:
	var src: ArrayMesh = load(BARK)
	var verts: PackedVector3Array = src.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var pool: Array[Vector3] = []
	for v in verts:
		if v.y > MIN_Y and Vector2(v.x, v.z).length() > 1.8:
			pool.append(v)
	# chọn các đầu cành cách nhau đều; ưu tiên cành xa thân
	var picks: Array[Vector3] = []
	var tries := 0
	while picks.size() < CLUMPS and tries < 60000:
		tries += 1
		var p := pool[rng.randi_range(0, pool.size() - 1)]
		if rng.randf() > clampf(Vector2(p.x, p.z).length() / 9.0, 0.3, 1.0):
			continue
		if picks.all(func(q: Vector3) -> bool: return q.distance_to(p) > CLUMP_GAP):
			picks.append(p)
	var far := 0.0
	for p in picks:
		far = maxf(far, p.length())
	var at := PackedVector3Array()
	var uv2 := PackedVector2Array()
	var cols := PackedColorArray()
	for p in picks:
		var r := rng.randf_range(0.9, 1.5)
		var hue := rng.randf()
		var out := (p - MID).normalized()
		for i in CARDS:
			var dir := Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized()
			var rr := pow(rng.randf(), 0.35)
			# sáng tối theo KHỐI: hướng ra của tấm trong chùm + hướng ra của cả chùm so với ánh trăng
			var n := (dir * rr * 0.75 + out * 0.55).normalized()
			var lit := clampf(0.5 + 0.5 * n.dot(SUN.normalized()), 0.0, 1.0)
			lit = clampf(lit * (0.62 + 0.38 * rr) + rng.randf_range(-0.05, 0.05), 0.0, 1.0)
			at.append(p + dir * r * rr * Vector3(1.0, 0.68, 1.0))
			uv2.append(Vector2(clampf(p.length() / far * 0.8 + rng.randf() * 0.2, 0.0, 1.0), rng.randf_range(0.62, 0.95)))
			cols.append(Color(lit, clampf(hue * 0.75 + rng.randf() * 0.25, 0.0, 1.0), rng.randf(), float(rng.randi_range(0, 3)) / 3.0))
	var seen := _seen(at, uv2)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var kept := 0
	for i in at.size():
		if seen[i] <= KEEP_SEEN:
			continue
		kept += 1
		for q: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
			st.set_uv(q)
			st.set_uv2(uv2[i])
			st.set_color(cols[i])
			st.add_vertex(at[i])
	st.index()
	var mesh := st.commit()
	mesh.custom_aabb = mesh.get_aabb().grow(1.5)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT.get_base_dir()))
	var err := ResourceSaver.save(mesh, OUT, ResourceSaver.FLAG_COMPRESS)
	print("Cây Trăng: %d chùm, giữ %d / %d tấm hoa (%d tam giác) → %s (%s)" % [picks.size(), kept, at.size(), kept * 2, OUT, error_string(err)])
	return err


## Mỗi tấm hoa lộ ra nhiều nhất bao nhiêu phần (0..1) khi nhìn từ các góc camera của game – vẽ thô lên lưới `RES` m, tấm gần camera che tấm xa
static func _seen(at: PackedVector3Array, uv2: PackedVector2Array) -> PackedFloat32Array:
	var best := PackedFloat32Array()
	best.resize(at.size())
	for pitch: float in PITCH:
		for yaw: float in YAWS:
			var cam := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -deg_to_rad(pitch))
			var top := {}
			var area := PackedInt32Array()
			area.resize(at.size())
			for i in at.size():
				var z := at[i].dot(cam.z)
				var r: float = uv2[i].y * 0.8
				var c := Vector2i(roundi(at[i].dot(cam.x) / RES), roundi(at[i].dot(cam.y) / RES))
				var n := ceili(r / RES)
				for y in range(-n, n + 1):
					for x in range(-n, n + 1):
						if (x * x + y * y) * RES * RES > r * r:
							continue
						area[i] += 1
						var key := c + Vector2i(x, y)
						if not top.has(key) or (top[key] as Vector2).y < z:
							top[key] = Vector2(i, z)
			var count := PackedInt32Array()
			count.resize(at.size())
			for o: Vector2 in top.values():
				count[int(o.x)] += 1
			for i in at.size():
				best[i] = maxf(best[i], float(count[i]) / maxf(area[i], 1.0))
	return best
