extends SceneTree
## Dựng sẵn hình tia sét của Thần Lôi (ThunderVfx, HammerThunderAwaken) → assets/models/fx/thunder/*.res, mỗi kiểu 3 hình.
## Chạy: godot --headless --path . --script res://tools/build_thunder_bolts.gd
## Đơn vị: sky = sét giáng cao 11 m, chân ở gốc · arcs = tia bò mặt đất quanh gốc, bán kính 1 · burst = tia bung quanh gốc,
## bán kính 1, hơi dồn về +Z · chain = vòng tia bán kính 3,5 · link = 1 đoạn (0,0,0) → (0,1,0).

const OUT := "res://assets/models/fx/thunder/"


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var rng := RandomNumberGenerator.new()
	for k in 3:
		rng.seed = 100 + k * 17
		_save("sky_%d" % k, build_bolt(Vector3(rng.randf_range(-1.2, 1.2), 11.0, rng.randf_range(-1.2, 1.2)), Vector3(0, 0.05, 0),
			rng, 1.0, 0.13, 0.22, 5, 2))
		var arcs: Array = []
		for i in 7:
			var ang := TAU * (float(i) + rng.randf_range(-0.35, 0.35)) / 7.0
			var l := rng.randf_range(0.7, 1.35)
			arcs.append_array(build_bolt(Vector3(0, 0.08, 0), Vector3(cos(ang) * l, rng.randf_range(0.03, 0.3), sin(ang) * l),
				rng, 1.0, 0.3, 0.25, 3, 1, 0.85))
		_save("arcs_%d" % k, arcs)
		var burst: Array = []
		for i in 12:
			var dir: Vector3 = _rand_unit(rng)
			dir.y = absf(dir.y) * 0.55
			dir = (dir + Vector3(0, 0, 0.35)).normalized()
			burst.append_array(build_bolt(Vector3.ZERO, dir * rng.randf_range(0.75, 1.2), rng, 1.0, 0.28, 0.3, 3, 1))
		_save("burst_%d" % k, burst)
		var chain: Array = []
		for i in 16:
			if rng.randf() < 0.3:
				continue
			var a0 := TAU * float(i) / 16.0
			var a1 := TAU * float(i + 1) / 16.0
			chain.append_array(build_bolt(Vector3(cos(a0) * 3.5, rng.randf_range(0.15, 0.6), sin(a0) * 3.5),
				Vector3(cos(a1) * 3.5, rng.randf_range(0.15, 0.6), sin(a1) * 3.5), rng, 1.0, 0.3, 0.2, 3, 1, 0.8))
		_save("chain_%d" % k, chain)
	rng.seed = 7
	_save("link", [{"pts": jagged_path(Vector3.ZERO, Vector3.UP, rng, 0.35, 3), "w": 1.0, "a": 1.0}], false)
	quit()


func _save(name: String, bolts: Array, taper := true) -> void:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var idx := PackedInt32Array()
	for b: Dictionary in bolts:
		var pts: PackedVector3Array = b["pts"]
		var m := pts.size()
		for k in m:
			var t := float(k) / float(m - 1)
			var tan := (pts[mini(k + 1, m - 1)] - pts[maxi(k - 1, 0)]).normalized()
			var w := float(b["w"]) * (lerpf(1.0, 0.3, t) if taper else 1.0) * 0.5
			for s in 2:
				v.append(pts[k])
				n.append(tan)
				c.append(Color(1, 1, 1, float(b["a"])))
				uv.append(Vector2(t, float(s)))
				uv2.append(Vector2(-w if s == 0 else w, 0.0))
			if k < m - 1:
				var i := v.size() - 2
				idx.append_array([i, i + 1, i + 3, i, i + 3, i + 2])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_COLOR] = c
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_TEX_UV2] = uv2
	arr[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://assets/shaders/thunder_bolt.gdshader")
	mesh.surface_set_material(0, mat)
	print(name, " lưu ", ResourceSaver.save(mesh, OUT + name + ".res", ResourceSaver.FLAG_COMPRESS), " tam giác ", idx.size() / 3)


## Đường gấp khúc kiểu tia sét giữa a → b (chia đôi trung điểm, mỗi lần lệch vuông góc trục tia rồi giảm nửa biên độ)
static func jagged_path(a: Vector3, b: Vector3, rng: RandomNumberGenerator, roughness: float = 0.22, depth: int = 5) -> PackedVector3Array:
	var pts := PackedVector3Array([a, b])
	var axis := b - a
	var length := axis.length()
	if length < 0.0001:
		return pts
	axis /= length
	var disp := length * roughness
	for _i in range(depth):
		var out := PackedVector3Array()
		for k in range(pts.size() - 1):
			var p0 := pts[k]
			var p1 := pts[k + 1]
			out.append(p0)
			var off := _rand_unit(rng)
			off -= axis * off.dot(axis)
			out.append((p0 + p1) * 0.5 + off * disp * rng.randf_range(0.4, 1.0))
		out.append(pts[pts.size() - 1])
		pts = out
		disp *= 0.52
	return pts


## Tia sét chính + các nhánh rẽ (đệ quy). Trả về mảng Dictionary {pts, w, a}.
static func build_bolt(
	a: Vector3,
	b: Vector3,
	rng: RandomNumberGenerator,
	width: float,
	roughness: float = 0.22,
	branch_chance: float = 0.16,
	depth: int = 5,
	branch_levels: int = 2,
	alpha: float = 1.0
) -> Array:
	var main := jagged_path(a, b, rng, roughness, depth)
	var out: Array = [{"pts": main, "w": width, "a": alpha}]
	if branch_levels <= 0 or main.size() < 5:
		return out
	var axis := (b - a).normalized()
	var total := a.distance_to(b)
	for i in range(2, main.size() - 2):
		if rng.randf() >= branch_chance:
			continue
		var start := main[i]
		var bdir := (axis * 0.8 + _rand_unit(rng) * 0.7).normalized()
		var remaining := total * (1.0 - float(i) / float(main.size() - 1))
		var blen := maxf(0.25, remaining * rng.randf_range(0.28, 0.55))
		var sub := build_bolt(start, start + bdir * blen, rng, width * 0.48, roughness * 1.15, branch_chance * 0.55, maxi(2, depth - 1), branch_levels - 1, alpha * 0.72)
		out.append_array(sub)
	return out


static func _rand_unit(rng: RandomNumberGenerator) -> Vector3:
	var v := Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0))
	return v.normalized() if v.length_squared() > 0.0001 else Vector3.RIGHT
