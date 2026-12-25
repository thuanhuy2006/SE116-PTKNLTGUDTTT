extends SceneTree
## Dựng hốc cây hình chữ C (WaveShelter – chỗ trú sóng sương P5): godot --headless --path . --script res://tools/build_hollow_trunk.gd
## Ra assets/models/jungle/tree_variants/hollow_trunk.res + hollow_trunk_material.tres (vỏ cây sơn tay như mọi cây trong game).

const OUT := "res://assets/models/jungle/tree_variants/hollow_trunk"
const DARK := Color(0.45, 0.38, 0.32)
const BARK := Color(0.88, 0.84, 0.8)
const MOSS := Color(0.55, 0.78, 0.32)
const HOLLOW := Color(0.16, 0.11, 0.08)
const NA := 56
const NH := 12
const S = preload("res://components/firefly/wave_shelter.gd")

var st := SurfaceTool.new()


func _initialize() -> void:
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var outer := []
	var inner := []
	for i in NA + 1:
		var a := lerpf(S.ARC_NORTH, S.ARC_SOUTH, float(i) / NA)
		var ends := clampf(minf(i, NA - i) / 5.0, 0.0, 1.0)      # hai đầu chữ C vuốt mỏng
		var h: float = S.rim_height(a) * lerpf(0.72, 1.0, ends)
		var o := []
		var n := []
		for j in NH + 1:
			var u := float(j) / NH
			var y := h * u
			var rad := deg_to_rad(a + 7.0 * u)                    # vân xoắn nhẹ
			var lob := sin(deg_to_rad(a) * 9.0 + u * 2.2) * 0.6 + sin(deg_to_rad(a) * 17.0 - u * 1.3) * 0.4
			var flare := pow(1.0 - clampf(y / 1.5, 0.0, 1.0), 2.2)
			var wall: float = S.WALL * lerpf(1.15, 0.6, u) * lerpf(0.4, 1.0, ends)
			var ro: float = S.INNER_R + wall + 0.13 * lob + flare * (0.35 + 0.75 * maxf(lob, 0.0)) * lerpf(0.3, 1.0, ends) - 0.1 * u
			var ri: float = S.INNER_R + 0.07 * sin(deg_to_rad(a) * 13.0 + u * 5.0) - 0.12 * u
			var co := DARK.lerp(BARK, clampf(lob * 0.5 + 0.55, 0.0, 1.0))
			var mossy := clampf((u - 0.72) / 0.28, 0.0, 1.0) * (0.55 + 0.45 * sin(deg_to_rad(a) * 11.0))
			co = co.lerp(MOSS, clampf(mossy, 0.0, 0.85)).lerp(MOSS, flare * 0.35)
			var ci := HOLLOW.lerp(DARK, u * 0.9 + 0.1 * sin(deg_to_rad(a) * 21.0))
			o.append([Vector3(cos(rad) * ro, y - 0.12, sin(rad) * ro), co])
			n.append([Vector3(cos(rad) * ri, y - 0.12, sin(rad) * ri), ci])
		outer.append(o)
		inner.append(n)
	for i in NA:
		for j in NH:
			_quad(outer[i][j], outer[i][j + 1], outer[i + 1][j + 1], outer[i + 1][j])
			_quad(inner[i][j], inner[i + 1][j], inner[i + 1][j + 1], inner[i][j + 1])
		_quad(outer[i][NH], inner[i][NH], inner[i + 1][NH], outer[i + 1][NH])
	for j in NH:
		_quad(outer[0][j], inner[0][j], inner[0][j + 1], outer[0][j + 1])
		_quad(outer[NA][j], outer[NA][j + 1], inner[NA][j + 1], inner[NA][j])
	st.index()
	st.generate_normals()
	var mesh := st.commit()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.albedo_color = Color(2.3, 2.1, 2.0)   # sáng hơn vỏ cây thường: chỗ trú phải nhận ra được trong rừng đêm
	m.albedo_texture = load("res://assets/textures/tree_bark_painted.png")
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3(0.6, 0.4, 0.6)
	m.roughness = 1.0
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	print("hollow trunk ", mesh.surface_get_array_index_len(0) / 3, " tam giác, lưu ", ResourceSaver.save(mesh, OUT + ".res"), " ", ResourceSaver.save(m, OUT + "_material.tres"))
	quit()


func _quad(a: Array, b: Array, c: Array, d: Array) -> void:
	for v: Array in [a, b, c, a, c, d]:
		st.set_color(v[1])
		st.set_smooth_group(0)
		st.add_vertex(v[0])
