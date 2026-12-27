class_name BrambleBuilder
extends MothGateBuilder

## Dựng mesh cho Gai bóng tối (ShadowBramble – cổng gai mở bằng ánh đèn): 3 kiểu khóm gai cao ~4,8 m, rộng ~2 m, ghép liền thành bức tường gai.
## Mỗi khóm = thân rễ gai xoắn dày mọc từ đất, đan chéo nhau, ngọn cong móc + dây vòng cung nối sang khóm bên + gai nhọn. Rãnh giữa các múi
## xoắn phát sáng tím (độ sáng ở COLOR.a – xem assets/shaders/shadow_bramble.gdshader).
## Chạy `tools/build_bramble.gd` (headless được) → assets/models/forest_night/bramble/briar_*.res. Sửa hình ở đây rồi chạy lại.

const DIR := "res://assets/models/forest_night/bramble/"
const LOW := Color(0.075, 0.05, 0.1)
const HIGH := Color(0.27, 0.17, 0.36)
const TIP := Color(0.62, 0.46, 0.78)


func build() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	for v: Array in [["briar_a", 5], ["briar_b", 23], ["briar_c", 61]]:
		var m := _briar(v[1])
		var err := ResourceSaver.save(m, DIR + v[0] + ".res", ResourceSaver.FLAG_COMPRESS)
		print("%s: %d tam giác %s (%s)" % [v[0], m.surface_get_array_index_len(0) / 3, m.get_aabb().size.snapped(Vector3.ONE * 0.1), error_string(err)])


func _stem_col(u: float, w: float) -> Color:
	var c := LOW.lerp(HIGH, clampf(0.2 + u * 0.8, 0.0, 1.0)) * lerpf(0.55, 1.25, w)
	c.a = pow(1.0 - w, 2.5) * (1.0 - 0.55 * u)
	return c


func _thorn_row(st: SurfaceTool, c: PackedVector3Array, rad: Callable, step: int, long: float) -> void:
	for i in range(2, c.size() - 1, step):
		if rng.randf() < 0.15:
			continue
		var t := (c[i + 1] - c[i - 1]).normalized()
		var o := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.1, 0.9), rng.randf_range(-1, 1))
		o = (o - t * o.dot(t)).normalized()
		var r: float = rad.call(float(i) / c.size())
		var a := HIGH * 0.8
		a.a = 0.0
		var b := TIP
		b.a = 0.0
		_cone(st, c[i] + o * r * 0.6, c[i] + o * (r + rng.randf_range(0.6, 1.0) * long) + t * long * 0.35, maxf(r * 0.42, 0.05), a, b)


func _briar(sd: int) -> ArrayMesh:
	rng.seed = sd
	var st := _st()
	# 3 thân lớn đan chéo: chân tỏa rộng, uốn qua nhau, ngọn cong móc xuống
	for k in 3:
		var side := -1.0 if k % 2 == 0 else 1.0
		var x0: float = [-0.75, 0.7, -0.05][k] + rng.randf_range(-0.12, 0.12)
		var z0: float = [0.28, -0.3, 0.0][k]
		var h: float = [4.7, 4.2, 3.5][k] * rng.randf_range(0.94, 1.06)
		var lean := -side * rng.randf_range(0.75, 1.15)
		var p := [Vector3(x0 + side * 0.25, -0.5, z0 * 1.7), Vector3(x0, h * 0.2, z0), Vector3(x0 + lean * 0.75, h * 0.48, -z0 * 0.9),
			Vector3(x0 + lean * 0.35, h * 0.78, z0 * 0.8), Vector3(x0 - lean * 0.25, h, z0 * 0.2), Vector3(x0 - lean * 0.95, h * 0.97, -z0 * 0.4), Vector3(x0 - lean * 1.25, h * 0.86, -z0 * 0.5)]
		var c := _curve(p, 30)
		var big: float = [0.34, 0.3, 0.24][k]
		var rad := func(u: float) -> float: return lerpf(big, 0.03, pow(u, 1.25)) + 0.2 * exp(-u * 12.0)
		_tube(st, c, rad, 10, 3, 0.2, 1.7, _stem_col)
		_thorn_row(st, c, rad, 2, 0.42)
	# dây vòng cung thấp vắt sang hai bên – khóm cạnh nhau đan vào nhau, không hở chân
	for k in 3:
		var h2: float = [2.5, 1.5, 3.2][k] * rng.randf_range(0.9, 1.1)
		var s: float = [1.55, 1.3, 1.45][k]
		var z: float = [0.45, -0.42, -0.1][k]
		var ox := rng.randf_range(-0.2, 0.2)
		var c2 := _curve([Vector3(-s + ox, -0.3, z), Vector3(-s * 0.7 + ox, h2 * 0.66, z * 0.5), Vector3(ox, h2, -z * 0.5), Vector3(s * 0.7 + ox, h2 * 0.62, z * 0.4), Vector3(s + ox, -0.3, -z)], 22)
		var rad2 := func(u: float) -> float: return 0.15 * (1.3 - 0.5 * sin(u * PI))
		_tube(st, c2, rad2, 7, 3, 0.18, 2.0, _stem_col)
		_thorn_row(st, c2, rad2, 2, 0.34)
	# rễ bò sát đất, giấu chân
	for k in 5:
		var a := TAU * k / 5.0 + rng.randf_range(-0.3, 0.3)
		var d := Vector3(cos(a), 0, sin(a) * 0.8)
		var l := rng.randf_range(0.9, 1.4)
		_tube(st, _curve([d * 0.15 + Vector3(0, 0.5, 0), d * l * 0.5 + Vector3(0, 0.2, 0), d * l + Vector3(0, -0.1, 0)], 7), func(u: float) -> float: return lerpf(0.2, 0.05, u), 6, 3, 0.15, 0.6, _stem_col)
	return _commit([st])
