@tool
class_name GorgeMist
extends Node3D

const MistLite := preload("res://components/fx/mist_lite.gd")

## Biển sương lấp một hố / khe núi (map Núi): nhiều tấm sương ngang xếp chồng, dùng chung shader sương Đầm lầy
## (`swamp_mist.gdshader`). Lớp trên mỏng, thấy từng đám trôi; càng xuống càng đặc, lớp đáy kín hẳn → không thấy đáy hố.
## Gốc node ở MẶT TRÊN lớp sương; sương phủ đúng các ô `cells` (builder dò địa hình), chỗ chạm vách tự mờ mềm.
## Chỉ là hình, không va chạm (vùng rơi là LavaHazardZone riêng).

## Tâm các ô vuông `cell_size` m có sương (x, z tính từ gốc node)
@export var cells := PackedVector2Array():
	set(v):
		cells = v
		_rebuild()
@export var cell_size := 2.0
## Từ lớp trên cùng tới lớp đáy (m)
@export var thickness := 5.0:
	set(v):
		thickness = v
		_rebuild()
@export_range(2, 10) var layers := 5:
	set(v):
		layers = v
		_rebuild()
## Độ đặc lớp trên cùng; các lớp dưới tăng dần tới 1
@export_range(0.0, 1.0) var top_density := 0.7:
	set(v):
		top_density = v
		_rebuild()
@export var color := Color(0.82, 0.89, 0.96):
	set(v):
		color = v
		_rebuild()

## Nhân vào `color` theo giờ của map (MountainMood) – không lưu vào scene
var _tint := Color.WHITE


func _enter_tree() -> void:
	add_to_group(&"gorge_mist")


func _ready() -> void:
	var mood := get_tree().get_first_node_in_group(&"fixed_time")
	if mood != null and mood.has_method(&"mist_tint"):
		_tint = mood.call(&"mist_tint")
	_rebuild()


func set_tint(c: Color) -> void:
	if c != _tint:
		_tint = c
		_rebuild()


func _rebuild() -> void:
	if not is_node_ready():
		return
	for c in get_children():
		remove_child(c)
		c.queue_free()
	if cells.is_empty():
		return
	var mesh := _build_mesh()
	for i in layers:
		var k := float(i) / float(layers - 1)
		var m := ShaderMaterial.new()
		m.shader = MistLite.shader()   # điện thoại: bản nhẹ không đọc bộ đệm độ sâu
		MistLite.setup(m)
		# lớp dưới hơi sẫm hơn → nhìn ra chiều sâu
		m.set_shader_parameter("color", (color * _tint).darkened(0.55 * k))
		m.set_shader_parameter("density", lerpf(top_density, 1.0, k))
		m.set_shader_parameter("fill", pow(k, 6.0))
		m.set_shader_parameter("edge_fade", 0.0)
		m.set_shader_parameter("scale", 0.1 - 0.03 * k)
		m.set_shader_parameter("speed", 0.03 - 0.015 * k)
		m.set_shader_parameter("soft_depth", 1.6)
		m.set_shader_parameter("clear_radius", 0.01)
		m.render_priority = -i     # lớp dưới vẽ trước
		var mi := MeshInstance3D.new()
		mi.name = "Layer%d" % i
		mi.mesh = mesh
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position.y = -thickness * k
		add_child(mi)


func _build_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	var lite := MistLite.wanted() and is_inside_tree()
	var h := cell_size * 0.5
	for c in cells:
		for o: Vector2 in [Vector2(-h, -h), Vector2(h, -h), Vector2(h, h), Vector2(-h, -h), Vector2(h, h), Vector2(-h, h)]:
			if lite:   # bản nhẹ: độ cao mặt đất dưới đỉnh (UV2.x) thay cho đọc bộ đệm độ sâu
				st.set_uv2(MistLite.ground_uv2(global_transform * Vector3(c.x + o.x, 0.0, c.y + o.y)))
			st.add_vertex(Vector3(c.x + o.x, 0.0, c.y + o.y))
	return st.commit()
