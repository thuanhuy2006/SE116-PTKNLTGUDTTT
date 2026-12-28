@tool
extends Node3D

## LỐI MÒN CÁNH HOA (map Rừng đêm): cánh hoa anh đào rải dọc một lối đi + dải sáng trăng mềm trên đất – người chơi nhìn là biết đi đâu, không cần
## chữ hay mũi tên. Nửa đầu: ẩn tới khi Cây Trăng nở, gió cuốn cánh hoa từ tán cây rải dần ra cuối lối (`reveal`). Nửa sau: rải sẵn, Foxy bước ra
## ngay trên lối này nên hai nửa nối liền nhau. Cánh hoa: 1 MultiMesh (shader moon_petals), dải sáng: 1 mesh màu đỉnh.

const PETAL := preload("res://assets/models/forest_night/moon_tree/petal.png")
const PETAL_SHADER := preload("res://assets/shaders/moon_petals.gdshader")

## Tim lối đi (toạ độ thế giới), theo chiều Foxy đi
@export var points := PackedVector3Array()
@export var half_width := 2.5
@export var count := 260
## Cánh rơi mãi dọc lối (từ tán cây hai bên)
@export var drift := 26
@export var wind := Vector3(0.9, -1.0, 0.35)
## Ẩn tới khi `reveal`; cánh hoa bay ra từ `rise_from` (tán Cây Trăng, toạ độ thế giới)
@export var start_hidden := false
@export var rise_from := Vector3.ZERO
@export var glow := Color(0.62, 0.66, 1.0, 0.34)

var shown := false
var _mat: ShaderMaterial
var _strip_mat: StandardMaterial3D
var _cum := PackedFloat32Array()


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	if points.size() < 2:
		return
	_build()
	if start_hidden and not Engine.is_editor_hint():
		_apply(0.0)
		visible = false
	else:
		show_now()


func show_now() -> void:
	shown = true
	visible = true
	_apply(1.0)


## Gió thổi cánh hoa rải dần dọc lối trong `sec` giây
func reveal(sec := 1.8) -> void:
	if shown:
		return
	shown = true
	visible = true
	var tw := create_tween().set_parallel()
	tw.tween_method(func(v: float) -> void: _mat.set_shader_parameter("gust", v), 0.0, 1.0, sec)
	tw.tween_method(func(v: float) -> void: _mat.set_shader_parameter("show", v), 0.0, 1.0, 1.2).set_delay(sec * 0.6)
	tw.tween_property(_strip_mat, "albedo_color:a", 1.0, sec * 0.8).set_delay(sec * 0.35)


func _apply(v: float) -> void:
	_mat.set_shader_parameter("gust", v)
	_mat.set_shader_parameter("show", v)
	_strip_mat.albedo_color.a = v


func _at(d: float) -> Vector3:
	d = clampf(d, 0.0, _cum[_cum.size() - 1])
	for i in points.size() - 1:
		if d <= _cum[i + 1]:
			return points[i].lerp(points[i + 1], (d - _cum[i]) / maxf(_cum[i + 1] - _cum[i], 0.001))
	return points[points.size() - 1]


func _side(d: float) -> Vector3:
	var t := _at(d + 1.2) - _at(d - 1.2)
	return Vector3(-t.z, 0, t.x).normalized()


func _build() -> void:
	_cum.append(0.0)
	for i in range(1, points.size()):
		_cum.append(_cum[i - 1] + points[i].distance_to(points[i - 1]))
	var total := _cum[_cum.size() - 1]
	var floor_y := points[0].y + 0.06
	# dải sáng: 5 đỉnh ngang, mép trong suốt, hai đầu mờ dần
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := ceili(total)
	var cols: Array[float] = [-1.0, -0.5, 0.0, 0.5, 1.0]
	for r in rows + 1:
		var d := total * r / rows
		var a := smoothstep(0.0, 5.0, d) * (1.0 - smoothstep(total - 4.0, total, d)) * (0.85 + 0.15 * sin(d * 0.9))
		for c in cols:
			var k := 1.0 - c * c
			st.set_color(Color(glow.r * glow.a * a * k, glow.g * glow.a * a * k, glow.b * glow.a * a * k, 1.0))
			var p := _at(d) + _side(d) * c * half_width * 1.35
			st.add_vertex(Vector3(p.x, points[0].y + 0.05, p.z))
	for r in rows:
		for c in cols.size() - 1:
			var i0 := r * cols.size() + c
			for i in [i0, i0 + cols.size(), i0 + 1, i0 + 1, i0 + cols.size(), i0 + cols.size() + 1]:
				st.add_index(i)
	_strip_mat = _strip_material()
	_mesh("Glow", MeshInstance3D.new(), _strip_mat).mesh = st.commit()
	# cánh hoa
	var rng := RandomNumberGenerator.new()
	rng.seed = 97
	_mat = _petal_material()
	_mat.set_shader_parameter("floor_y", floor_y)
	_mat.set_shader_parameter("canopy", rise_from if rise_from != Vector3.ZERO else points[0] + Vector3.UP * 6.0)
	_mat.set_shader_parameter("wind", wind)
	var q := QuadMesh.new()
	q.size = Vector2(0.38, 0.38)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = q
	mm.instance_count = count + drift
	var box := AABB(points[0], Vector3.ZERO)
	for p in points:
		box = box.expand(p)
	for i in count + drift:
		var lying := i < count
		var t := (i + rng.randf()) / count if lying else rng.randf()
		var d := total * t
		var off := clampf(rng.randfn(0.0, 0.52), -1.15, 1.15) * half_width
		var at := _at(d) + _side(d) * off + Vector3.UP * 0.06
		if not lying:
			at = _at(d) + _side(d) * rng.randf_range(-1.6, 1.6) * half_width + Vector3(-wind.x * 3.0, rng.randf_range(4.5, 8.5), -wind.z * 3.0)
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * rng.randf_range(0.7, 1.2)), at))
		mm.set_instance_custom_data(i, Color(t * 0.92 + rng.randf() * 0.08 if lying else rng.randf(), rng.randf(), rng.randf(), 1.0 if lying else 0.0))
	mm.custom_aabb = box.grow(9.0).expand(rise_from if rise_from != Vector3.ZERO else points[0])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	_mesh("Petals", mi, _mat)


func _mesh(n: String, mi: GeometryInstance3D, mat: Material) -> GeometryInstance3D:
	mi.name = n
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.add_to_group("xray_ignore")
	mi.add_to_group("no_highlight")
	add_child(mi)
	return mi


static func _petal_material() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = PETAL_SHADER
	m.set_shader_parameter("tex", PETAL)
	return m


static func _strip_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.disable_fog = true      # cộng sáng + sương = cả tấm hiện viền
	m.render_priority = 4
	return m


## ShaderWarmup: vật liệu vẽ theo cụm
static func warm_instanced_materials() -> Array[Material]:
	return [_petal_material()]
