@tool
class_name FlowWater
extends Node3D

## Bản nhẹ của shader nước cho điện thoại (không đọc bộ đệm độ sâu / màn hình – xem flow_water_lite.gdshader)
const FULL_SHADER := preload("res://assets/shaders/flow_water.gdshader")
const LITE_SHADER := preload("res://assets/shaders/flow_water_lite.gdshader")
## Bản nhẹ không trong suốt (vẽ ở lượt đặc, che đáy hồ) – dòng / hồ không dùng mờ đầu – cuối
const OPAQUE_LITE_SHADER := preload("res://assets/shaders/flow_water_opaque_lite.gdshader")
## Cỡ ô lưới (m) khi ghi độ sâu vào màu đỉnh (bản nhẹ) – địa hình lưới 0,5 m
const DEPTH_CELL := 0.75

## Dòng nước chảy theo đường cong (sông, suối) – shader flow_water.gdshader (màu theo độ sâu, bọt bờ,
## vệt sáng trôi xuôi dòng). Không có va chạm.
## `points`: các điểm tim dòng (cục bộ, theo thứ tự xuôi dòng, đã đủ mịn – mỗi đoạn ≤ ~2 m cho cong mượt);
## y của điểm là độ cao mặt nước. Mesh dải dựng lúc _ready (không lưu vào scene); mỗi FlowWater
## giữ một bản vật liệu riêng (width / length_m / tốc độ / bọt khác nhau).

@export var points := PackedVector3Array():
	set(v):
		points = v
		_rebuild()
@export_range(0.5, 40.0, 0.1, "or_greater") var width := 6.0:
	set(v):
		width = v
		_rebuild()
@export_range(0.0, 10.0, 0.1) var flow_speed := 1.4:
	set(v):
		flow_speed = v
		_rebuild()
## Bọt trắng ở đầu dòng (chỗ thác đổ xuống) / cuối dòng (trước khi đổ qua thác), m. 0 = tắt
@export_range(0.0, 6.0, 0.1) var start_foam := 0.0:
	set(v):
		start_foam = v
		_rebuild()
@export_range(0.0, 6.0, 0.1) var end_foam := 0.0:
	set(v):
		end_foam = v
		_rebuild()
## Làm mờ mượt đầu / cuối dải khi nối vào mặt hồ (m). 0 = tắt
@export_range(0.0, 6.0, 0.1) var start_fade := 0.0:
	set(v):
		start_fade = v
		_rebuild()
@export_range(0.0, 6.0, 0.1) var end_fade := 0.0:
	set(v):
		end_fade = v
		_rebuild()
## Bề rộng ở đầu / cuối dòng (m, 0 = như `width`): thu hẹp dần trong `taper_length` m cuối – dùng ở chỗ nối thác
## (mép vách hai bên thác thấp hơn bờ, dải nước rộng hơn lòng sông sẽ lòi ra ngoài vách)
@export var start_width := 0.0:
	set(v):
		start_width = v
		_rebuild()
@export var end_width := 0.0:
	set(v):
		end_width = v
		_rebuild()
@export var taper_length := 2.5
## Vectơ từ tim dòng tới mép trái (nhìn xuôi dòng) ở từng điểm của `points` – dòng loe rộng / bẻ cong gấp mà dải nước
## không gập vào nhau. Để trống = dùng `width`, `start_width`, `end_width`, mặt cắt vuông góc với dòng
@export var left_spans := PackedVector2Array():
	set(v):
		left_spans = v
		_rebuild()
@export var is_lake := false:
	set(v):
		is_lake = v
		_rebuild()
## Vật liệu gốc (flow_water_material.tres) – nhân bản cho từng dòng
@export var material: ShaderMaterial:
	set(v):
		material = v
		_rebuild()

var _mi: MeshInstance3D


func _ready() -> void:
	if _mi == null:
		_mi = get_node_or_null("Water") as MeshInstance3D
	_rebuild()


func _rebuild() -> void:
	# Lúc nạp scene, setter chạy TRƯỚC khi node con đã lưu được thêm vào → không tự tạo "Water" ở đây
	# (tạo sớm sẽ trùng tên với "Water" lưu trong scene cũ → lỗi "incoming node's name clashes"); _ready dựng sau.
	if not is_node_ready():
		return
	if _mi == null:
		_mi = get_node_or_null("Water") as MeshInstance3D
	if _mi == null:
		_mi = MeshInstance3D.new()
		_mi.name = "Water"
		_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_mi)   # không gán owner → không lưu vào scene
	if points.size() < 2:
		_mi.mesh = null
		return
	var m: ShaderMaterial = material.duplicate() if material else null
	lite_swap(m, start_fade <= 0.0 and end_fade <= 0.0)
	var lite := m != null and (m.shader == LITE_SHADER or m.shader == OPAQUE_LITE_SHADER)
	var res := _ribbon(lite)
	_mi.mesh = res[0]
	if m:
		m.set_shader_parameter(&"lite_vertex_depth", bool(res[2]))
		m.set_shader_parameter(&"width", width)
		m.set_shader_parameter(&"length_m", res[1])
		m.set_shader_parameter(&"flow_speed", flow_speed)
		m.set_shader_parameter(&"start_foam", start_foam)
		m.set_shader_parameter(&"end_foam", end_foam)
		m.set_shader_parameter(&"start_fade", start_fade)
		m.set_shader_parameter(&"end_fade", end_fade)
		m.set_shader_parameter(&"bank_slowdown", 0.0)
		m.set_shader_parameter(&"is_lake", is_lake)
		if is_lake:
			m.render_priority = -1
			m.set_shader_parameter(&"ripple_height", 0.012)
			m.set_shader_parameter(&"streak_amount", 0.18)
		_mi.material_override = m


## Dải lưới dọc points: 7 đỉnh ngang dòng; UV = (mét ngang dòng, mét xuôi dòng)
## `depth_colors`: ghi độ sâu nước tại từng đỉnh (mặt nước − mặt địa hình, m) vào màu đỉnh – shader nước bản nhẹ
## (điện thoại) không đọc được bộ đệm độ sâu nên lấy độ sâu nội suy từ đây (đường bờ, bọt bờ đúng chỗ). Lúc đó lưới chia
## nhỏ tới ô ≤ `DEPTH_CELL`: bờ là vách dựng đứng, ô to thì độ sâu nội suy từ đỉnh trên bờ ra tận giữa hồ → cả dải
## nước sâu thành bọt trắng. Trả về [mesh, chiều dài, đã ghi độ sâu chưa].
func _ribbon(depth_colors := false) -> Array:
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var gxf := global_transform if is_inside_tree() else transform
	var has_depth := depth_colors
	var n := points.size()
	var total := 0.0
	for i in range(1, n):
		total += Vector2(points[i].x, points[i].z).distance_to(Vector2(points[i - 1].x, points[i - 1].z))
	# mặt cắt tại từng điểm tim dòng: nửa bề rộng (vectơ sang trái) + quãng xuôi dòng
	var halves := PackedVector2Array()
	var dists := PackedFloat32Array()
	var widest := 0.0
	var dist := 0.0
	for i in n:
		if i > 0:
			dist += Vector2(points[i].x, points[i].z).distance_to(Vector2(points[i - 1].x, points[i - 1].z))
		var a := points[maxi(i - 1, 0)]
		var b := points[mini(i + 1, n - 1)]
		var tdir := Vector2(b.x - a.x, b.z - a.z).normalized()
		var left := Vector2(tdir.y, -tdir.x)   # bên trái nhìn xuôi dòng → UV.x = 0
		var w := width
		if start_width > 0.0 and dist < taper_length:
			w = lerpf(start_width, width, smoothstep(0.0, taper_length, dist))
		if end_width > 0.0 and total - dist < taper_length:
			w = lerpf(end_width, w, smoothstep(0.0, taper_length, total - dist))
		var half := left * w * 0.5
		if left_spans.size() == n:
			half = left_spans[i]
		halves.append(half)
		dists.append(dist)
		widest = maxf(widest, half.length() * 2.0)
	var across := 7
	if has_depth:
		across = maxi(across, ceili(widest / DEPTH_CELL) + 1)
	var rows := 0
	for i in n:
		# bản ghi độ sâu: chia nhỏ cả quãng giữa hai điểm tim dòng
		var steps := 1
		if has_depth and i < n - 1:
			steps = maxi(1, ceili((dists[i + 1] - dists[i]) / DEPTH_CELL))
		for s in steps:
			var f := float(s) / steps
			var j := mini(i + 1, n - 1)
			var c := points[i].lerp(points[j], f)
			var half := halves[i].lerp(halves[j], f)
			var along := lerpf(dists[i], dists[j], f)
			rows += 1
			for k in across:
				var u := float(k) / (across - 1)
				var o := half * (1.0 - 2.0 * u)
				var v := Vector3(c.x + o.x, c.y, c.z + o.y)
				verts.append(v)
				uvs.append(Vector2(u * width, along))   # UV.x theo bề rộng gốc để vệt sáng không bị co
				norms.append(Vector3.UP)
	if has_depth:
		var world := gxf * verts
		var flat := PackedVector2Array()
		for wv in world:
			flat.append(Vector2(wv.x, wv.z))
		var ground := ForestTerrain.heights_any(flat)
		for i in world.size():
			var dep := 3.0 if is_nan(ground[i]) else world[i].y - ground[i]   # không có địa hình → coi như sâu
			cols.append(Color(clampf((dep + 2.0) / 8.0, 0.0, 1.0), 0.0, 0.0, 1.0))
	var idx := PackedInt32Array()
	for i in rows - 1:
		for k in across - 1:
			var a := i * across + k
			var c := a + across
			idx.append_array([a, c, a + 1, a + 1, c, c + 1])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_TEX_UV] = uvs
	if has_depth:
		arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return [mesh, dist, has_depth]


## Điện thoại: đổi vật liệu nước dùng shader đầy đủ sang bản nhẹ (cùng tên tham số nên giữ nguyên mọi thông số).
## Trong editor / máy tính giữ nguyên.
## `opaque`: dùng bản không trong suốt (`OPAQUE_LITE_SHADER`) – chỉ khi không cần mờ đầu / cuối dòng
static func lite_swap(m: ShaderMaterial, opaque := false) -> void:
	if m == null or m.shader != FULL_SHADER or Engine.is_editor_hint():
		return
	var tree := Engine.get_main_loop() as SceneTree
	var sm := tree.root.get_node_or_null("SettingsManager") if tree != null else null
	if sm != null and bool(sm.call("is_mobile")):
		m.shader = OPAQUE_LITE_SHADER if opaque else LITE_SHADER
