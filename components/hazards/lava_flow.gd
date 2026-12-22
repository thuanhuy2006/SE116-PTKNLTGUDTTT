@tool
class_name LavaFlow
extends Area3D

## Dòng dung nham NỔI trên mặt đá (không phải rãnh nứt) – màn boss Rồng. Dựng theo đường gấp khúc `points`
## (tọa độ cục bộ, y = mặt sàn) rộng `width`, dày `thickness` (gờ dung nham nhô lên khỏi sàn).
## Foxy bước vào (hoặc bị thổi / hất vào) → bị CHÁY kiểu Minecraft: trong dung nham mất `tick_damage` mỗi
## `tick_time` s; ra khỏi rồi vẫn cháy thêm `afterburn` s (lửa trên người, mất `afterburn_damage` mỗi nhịp).
## Sát thương cháy KHÔNG đẩy lùi và không bị khoảng bất tử 1 s chặn (trừ thẳng vào máu, xem `BurnStatus`).

@export var points := PackedVector3Array([Vector3(-6, 0, 0), Vector3(6, 0, 0)]):
	set(v):
		points = v
		_rebuild()
@export var width := 2.2:
	set(v):
		width = v
		_rebuild()
@export var thickness := 0.14
@export var tick_damage := 6
@export var tick_time := 0.5
@export var afterburn := 3.0
@export var afterburn_damage := 3

var _mesh: MeshInstance3D
var _mat: StandardMaterial3D


func _ready() -> void:
	collision_layer = 0
	collision_mask = 1 | 2 | 4
	monitoring = true
	monitorable = false
	add_to_group("lava_hazard")
	_rebuild()


func _rebuild() -> void:
	if not is_inside_tree():
		return
	for c in get_children():
		if c.has_meta("lava_gen"):
			c.free()
	if points.size() < 2:
		return
	_mat = StandardMaterial3D.new()
	var tex := load("res://assets/textures/mountain/lava_rocks_albedo.png") as Texture2D
	_mat.albedo_color = Color(1.0, 0.45, 0.12)
	_mat.albedo_texture = tex
	_mat.emission_enabled = true
	_mat.emission = Color(1.0, 0.38, 0.06)
	_mat.emission_texture = tex
	_mat.emission_energy_multiplier = 2.4
	_mat.uv1_scale = Vector3(0.5, 0.5, 0.5)
	_mat.roughness = 0.6
	_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	var hw := width * 0.5
	var along := 0.0
	for i in points.size() - 1:
		var a := points[i]
		var b := points[i + 1]
		var d := b - a
		d.y = 0.0
		var seg := d.length()
		if seg < 0.01:
			continue
		var side := Vector3(-d.z, 0, d.x).normalized() * hw
		var top := Vector3.UP * thickness
		var v0 := a - side + top
		var v1 := a + side + top
		var v2 := b + side + top
		var v3 := b - side + top
		var u0 := along / 4.0
		var u1 := (along + seg) / 4.0
		_quad(st, v0, v1, v2, v3, Vector2(0, u0), Vector2(1, u0), Vector2(1, u1), Vector2(0, u1))
		# 2 mép gờ
		_quad(st, a - side, v0, v3, b - side, Vector2(0, u0), Vector2(0.1, u0), Vector2(0.1, u1), Vector2(0, u1))
		_quad(st, v1, a + side, b + side, v2, Vector2(0.9, u0), Vector2(1, u0), Vector2(1, u1), Vector2(0.9, u1))
		# vùng chạm: hộp theo đoạn (cao 1,2 m để bắt cả lúc nhảy sát mặt)
		var cs := CollisionShape3D.new()
		cs.set_meta("lava_gen", true)
		var bs := BoxShape3D.new()
		bs.size = Vector3(width * 0.9, 1.2, seg + width * 0.4)
		cs.shape = bs
		var mid := (a + b) * 0.5
		cs.transform = Transform3D(Basis(Vector3.UP, atan2(d.x, d.z)), mid + Vector3.UP * 0.6)
		add_child(cs)
		along += seg
	# đầu tròn 2 đầu dòng cho đỡ cụt
	for p: Vector3 in [points[0], points[points.size() - 1]]:
		var n := 10
		for k in n:
			var t0 := TAU * float(k) / n
			var t1 := TAU * float(k + 1) / n
			var c := p + Vector3.UP * thickness
			st.set_uv(Vector2(0.5, 0.5))
			st.add_vertex(c)
			st.set_uv(Vector2(0.5 + 0.5 * cos(t1), 0.5 + 0.5 * sin(t1)))
			st.add_vertex(c + Vector3(cos(t1), 0, sin(t1)) * hw)
			st.set_uv(Vector2(0.5 + 0.5 * cos(t0), 0.5 + 0.5 * sin(t0)))
			st.add_vertex(c + Vector3(cos(t0), 0, sin(t0)) * hw)
	_mesh = MeshInstance3D.new()
	_mesh.set_meta("lava_gen", true)
	_mesh.mesh = st.commit()
	_mesh.material_override = _mat
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mesh)
	var light := OmniLight3D.new()
	light.set_meta("lava_gen", true)
	light.light_color = Color(1.0, 0.45, 0.15)
	light.light_energy = 1.2
	light.omni_range = maxf(width * 3.0, 6.0)
	light.position = points[points.size() / 2] + Vector3.UP * 1.0
	add_child(light)


func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, ua: Vector2, ub: Vector2, uc: Vector2, ud: Vector2) -> void:
	st.set_uv(ua); st.add_vertex(a)
	st.set_uv(uc); st.add_vertex(c)
	st.set_uv(ub); st.add_vertex(b)
	st.set_uv(ua); st.add_vertex(a)
	st.set_uv(ud); st.add_vertex(d)
	st.set_uv(uc); st.add_vertex(c)


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if _mat:
		_mat.uv1_offset.y -= delta * 0.08
	for b in get_overlapping_bodies():
		if b.is_in_group("player"):
			BurnStatus.ignite(b, tick_damage, tick_time, afterburn, afterburn_damage)
		elif b.is_in_group("enemy") and b.has_method("respawn_to_home"):
			if not b.has_method("can_hazard_respawn") or bool(b.call("can_hazard_respawn")):
				b.call("respawn_to_home", &"lava")


## Điểm `p` (thế giới) có nằm trên dòng dung nham không (tính theo mặt bằng, nới thêm `margin` m). Vùng này không có lớp va chạm nên
## truy vấn vật lý không dò ra – chỗ nào cần tránh dung nham thì gọi hàm này.
func covers(p: Vector3, margin := 0.0) -> bool:
	var q := Vector2(p.x, p.z)
	for i in range(points.size() - 1):
		var a := global_transform * points[i]
		var b := global_transform * points[i + 1]
		var c := Geometry2D.get_closest_point_to_segment(q, Vector2(a.x, a.z), Vector2(b.x, b.z))
		if c.distance_to(q) <= width * 0.5 + margin:
			return true
	return false


static func any_covers(tree: SceneTree, p: Vector3, margin := 0.0) -> bool:
	for n in tree.get_nodes_in_group("lava_hazard"):
		if n is LavaFlow and (n as LavaFlow).covers(p, margin):
			return true
	return false
