class_name WindVfxHelpers
extends RefCounted

## Tiện ích dựng mesh 3D uốn cong & vật liệu shader gió tự nhiên dùng chung cho:
## - `FanWindWave` (làn gió quạt)
## - `FanTornado` (lốc xoáy Skill E)
## - `DashVFX` (hiệu ứng lướt cho mọi vũ khí)
## - Vòng gió tròn `spawn_fan_circle_wind_burst`

const WIND_FLOW_SHADER := preload("res://assets/shaders/wind_flow.gdshader")
const WIND_GROUND_RING_SHADER := preload("res://assets/shaders/wind_ground_ring.gdshader")


## Mesh đã dựng, dùng chung cho mọi lần tung chiêu (đừng sửa mesh lấy từ đây – đổi nhìn bằng material_override).
## 12/2026: dựng lại mỗi lần làm khựng 16–55 ms trên điện thoại (sóng gió nhát Quạt 3, hố nứt đập Búa…).
const MAX_KEPT := 96
static var _kept := {}


static func cached(key: String) -> ArrayMesh:
	return _kept.get(key)


static func keep(key: String, mesh: ArrayMesh) -> ArrayMesh:
	if _kept.size() >= MAX_KEPT:
		_kept.clear()
	_kept[key] = mesh
	return mesh


static func create_wind_flow_material(params: Dictionary = {}) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = WIND_FLOW_SHADER
	for key in params.keys():
		mat.set_shader_parameter(key, params[key])
	return mat


static func create_ground_ring_material(params: Dictionary = {}) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = WIND_GROUND_RING_SHADER
	for key in params.keys():
		mat.set_shader_parameter(key, params[key])
	return mat


## Dựng dải lụa gió 3D mượt đi qua chuỗi điểm `points`, rộng dần ở giữa và vuốt nhọn hai đầu.
## - `normal_dirs` (tùy chọn): hướng pháp tuyến bề rộng tại mỗi điểm; nếu để trống sẽ xoay theo `side_hint` / tiếp tuyến.
static func build_ribbon_mesh(
	points: PackedVector3Array,
	half_widths: PackedFloat32Array,
	side_dirs: PackedVector3Array = PackedVector3Array(),
	fade_tips: bool = true
) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count := points.size()
	if count < 2:
		return st.commit()

	for i in range(count):
		var u := float(i) / float(count - 1)
		var p := points[i]
		var tangent: Vector3
		if i == 0:
			tangent = points[1] - points[0]
		elif i == count - 1:
			tangent = points[count - 1] - points[count - 2]
		else:
			tangent = points[i + 1] - points[i - 1]
		if tangent.length_squared() < 0.000001:
			tangent = Vector3.FORWARD
		else:
			tangent = tangent.normalized()

		var side := Vector3.UP
		if side_dirs.size() == count and side_dirs[i].length_squared() > 0.0001:
			side = side_dirs[i].normalized()
		else:
			var up_ref := Vector3.UP if absf(tangent.dot(Vector3.UP)) < 0.92 else Vector3.RIGHT
			side = tangent.cross(up_ref).normalized()

		var n := side.cross(tangent).normalized()
		var hw := half_widths[i] if i < half_widths.size() else 0.16
		if fade_tips:
			hw *= lerpf(0.28, 1.0, sin(u * PI))
		var tip_a := sin(u * PI) if fade_tips else 1.0
		var vcol := Color(1.0, 1.0, 1.0, clampf(tip_a, 0.0, 1.0))

		st.set_normal(n)
		st.set_color(vcol)
		st.set_uv(Vector2(u, 0.0))
		st.add_vertex(p - side * hw)

		st.set_normal(n)
		st.set_color(vcol)
		st.set_uv(Vector2(u, 1.0))
		st.add_vertex(p + side * hw)

	for i in range(count - 1):
		var a := i * 2
		var b := a + 1
		var c := a + 2
		var d := a + 3
		st.add_index(a)
		st.add_index(c)
		st.add_index(b)
		st.add_index(b)
		st.add_index(c)
		st.add_index(d)

	return st.commit()


## Dựng mặt lưỡi liềm cong 3D mượt cho làn gió tiến về +Z (hai cánh uốn lùi về -Z).
static func build_crescent_gust_mesh(
	span_half_angle_deg: float = 68.0,
	radius: float = 1.65,
	sweep_depth: float = 0.95,
	chord_depth: float = 1.05,
	arch_height: float = 0.34,
	arc_segments: int = 28,
	chord_segments: int = 5
) -> ArrayMesh:
	var key := "crescent_gust|%s|%s|%s|%s|%s|%s|%s" % [span_half_angle_deg, radius, sweep_depth, chord_depth, arch_height, arc_segments, chord_segments]
	var kept := cached(key)
	if kept != null:
		return kept
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half_rad := deg_to_rad(span_half_angle_deg)

	for iy in range(chord_segments + 1):
		var v := float(iy) / float(chord_segments) # 0 = mép trước mũi gió, 1 = mép sau đuôi gió
		for ix in range(arc_segments + 1):
			var u := float(ix) / float(arc_segments) # 0..1 từ cánh trái qua phải
			var s := u * 2.0 - 1.0 # -1 .. +1
			var ang := s * half_rad
			var arch := pow(cos(s * PI * 0.5), 0.7)

			var x := sin(ang) * radius * (1.0 + v * 0.14)
			var lead_z := cos(ang) * sweep_depth - sweep_depth
			var z := lead_z - v * chord_depth * lerpf(1.0, 0.55, absf(s))
			var y := sin(v * PI * 0.85) * arch_height * arch - v * 0.12

			var alpha_end := sin(u * PI)
			var n := Vector3(sin(ang) * 0.35, 1.0, 0.35).normalized()
			st.set_normal(n)
			st.set_color(Color(1.0, 1.0, 1.0, clampf(0.35 + 0.65 * alpha_end, 0.0, 1.0)))
			st.set_uv(Vector2(v, u)) # UV.x chạy theo hướng gió lướt về sau -> kéo sợi dọc đuôi gió
			st.add_vertex(Vector3(x, y, z))

	var stride := arc_segments + 1
	for iy in range(chord_segments):
		for ix in range(arc_segments):
			var a := iy * stride + ix
			var b := a + 1
			var c := a + stride
			var d := c + 1
			st.add_index(a)
			st.add_index(c)
			st.add_index(b)
			st.add_index(b)
			st.add_index(c)
			st.add_index(d)

	return keep(key, st.commit())


## Dựng vỏ phễu lốc xoáy cong hình loa mở rộng tự nhiên lên trên (mở 2 đầu, xoắn nhẹ hữu cơ).
static func build_vortex_funnel_mesh(
	height: float = 4.2,
	r_bottom: float = 0.32,
	r_top: float = 2.05,
	flare_power: float = 1.45,
	radial_segments: int = 36,
	height_segments: int = 18,
	twist_turns: float = 1.35,
	ripple_amp: float = 0.07
) -> ArrayMesh:
	var key := "vortex_funnel|%s|%s|%s|%s|%s|%s|%s|%s" % [height, r_bottom, r_top, flare_power, radial_segments, height_segments, twist_turns, ripple_amp]
	var kept := cached(key)
	if kept != null:
		return kept
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	for iy in range(height_segments + 1):
		var v := float(iy) / float(height_segments) # 0 đáy -> 1 đỉnh
		var base_r := lerpf(r_bottom, r_top, pow(v, flare_power))
		var y := v * height
		# Mờ dần chân và đỉnh để phễu hòa vào mặt đất và bầu trời tự nhiên
		var v_alpha := sin(v * PI)
		var vcol := Color(1.0, 1.0, 1.0, clampf(0.25 + 0.75 * v_alpha, 0.0, 1.0))

		for ix in range(radial_segments + 1):
			var u := float(ix) / float(radial_segments)
			var ang := u * TAU
			var organic := sin(ang * 3.0 + v * TAU * twist_turns) * ripple_amp * (0.35 + 0.65 * v)
			var r := maxf(0.08, base_r + organic)
			var pos := Vector3(cos(ang) * r, y, sin(ang) * r)
			var n := Vector3(cos(ang), 0.18, sin(ang)).normalized()

			st.set_normal(n)
			st.set_color(vcol)
			# UV.x uốn chéo theo vòng xoắn để sợi gió chạy xoáy đi lên tự nhiên
			st.set_uv(Vector2(u * 2.0 + v * twist_turns, v))
			st.add_vertex(pos)

	var stride := radial_segments + 1
	for iy in range(height_segments):
		for ix in range(radial_segments):
			var a := iy * stride + ix
			var b := a + 1
			var c := a + stride
			var d := c + 1
			st.add_index(a)
			st.add_index(c)
			st.add_index(b)
			st.add_index(b)
			st.add_index(c)
			st.add_index(d)

	return keep(key, st.commit())


## Dựng nón khí động học rẽ gió bọc quanh Foxy khi lướt (đầu thuôn tại +Z, mở rộng về -Z).
static func build_speed_cone_mesh(
	cone_length: float = 2.05,
	max_radius: float = 0.88,
	radial_segments: int = 28,
	length_segments: int = 10
) -> ArrayMesh:
	var key := "speed_cone|%s|%s|%s|%s" % [cone_length, max_radius, radial_segments, length_segments]
	var kept := cached(key)
	if kept != null:
		return kept
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	for il in range(length_segments + 1):
		var u := float(il) / float(length_segments) # 0 = mũi trước (+Z), 1 = đuôi sau (-Z)
		var z := lerpf(0.65, 0.65 - cone_length, u)
		var r := max_radius * pow(u, 0.62)
		var alpha := sin(u * PI)
		var vcol := Color(1.0, 1.0, 1.0, clampf(0.2 + 0.8 * alpha, 0.0, 1.0))

		for ir in range(radial_segments + 1):
			var v := float(ir) / float(radial_segments)
			var ang := v * TAU
			var pos := Vector3(cos(ang) * r, sin(ang) * r, z)
			var n := Vector3(cos(ang), sin(ang), 0.35).normalized()
			st.set_normal(n)
			st.set_color(vcol)
			st.set_uv(Vector2(u, v * 2.0))
			st.add_vertex(pos)

	var stride := radial_segments + 1
	for il in range(length_segments):
		for ir in range(radial_segments):
			var a := il * stride + ir
			var b := a + 1
			var c := a + stride
			var d := c + 1
			st.add_index(a)
			st.add_index(b)
			st.add_index(c)
			st.add_index(b)
			st.add_index(d)
			st.add_index(c)

	return keep(key, st.commit())


## Dựng hạt gió / tia tốc độ hình thoi nhọn 2 đầu (mặt kép).
static func build_diamond_fleck_mesh(half_w: float = 0.055, half_l: float = 0.22) -> ArrayMesh:
	var key := "diamond_fleck|%s|%s" % [half_w, half_l]
	var kept := cached(key)
	if kept != null:
		return kept
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := Vector3.UP

	var p_front := Vector3(0.0, 0.0, half_l)
	var p_back := Vector3(0.0, 0.0, -half_l)
	var p_left := Vector3(-half_w, 0.0, 0.0)
	var p_right := Vector3(half_w, 0.0, 0.0)

	st.set_normal(n)
	st.set_color(Color.WHITE)
	st.set_uv(Vector2(0.0, 0.5))
	st.add_vertex(p_front)

	st.set_normal(n)
	st.set_color(Color.WHITE)
	st.set_uv(Vector2(0.5, 1.0))
	st.add_vertex(p_right)

	st.set_normal(n)
	st.set_color(Color.WHITE)
	st.set_uv(Vector2(1.0, 0.5))
	st.add_vertex(p_back)

	st.set_normal(n)
	st.set_color(Color.WHITE)
	st.set_uv(Vector2(0.5, 0.0))
	st.add_vertex(p_left)

	st.add_index(0)
	st.add_index(1)
	st.add_index(2)
	st.add_index(0)
	st.add_index(2)
	st.add_index(3)
	return keep(key, st.commit())
