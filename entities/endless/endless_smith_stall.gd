extends Node3D

## Quầy Bác Thợ Rèn ngoài cổng Bắc của Đấu trường Vô Tận (sau tường vô hình – vùng đánh vẫn phẳng, trống).
## `set_open(true)`: song sắt cổng Bắc hạ xuống, tiếng búa gõ đe, vòng sáng vàng trước cổng, mũi tên kèm chân dung bác khi quầy
## ngoài khung hình. Foxy bước vào vòng → `visited` (sân mở Cửa hàng); đóng Cửa hàng rồi phải ra khỏi vòng mới phát lại.
## Hình dựng bằng code, gộp thành ít lần vẽ; không đèn.

signal visited

const MeshMerge := preload("res://components/perf/mesh_merge.gd")
const SMITH := "res://entities/npc/smith/smith_npc.gd"
const PORTRAIT := preload("res://assets/ui/portraits/smith.png")
const COUNTER_Z := -20.6
const RING_Z := -15.9
const RING_RADIUS := 1.9
## Phải đi xa vòng chừng này mới tính là đã ra ngoài (tránh đứng ở mép mà bật liên tục).
const REARM := 0.7

var is_open := false
## Trận đầu của lượt chơi: mũi tên kèm chữ; các trận sau chỉ còn hình bác
var first_time := false
var view: GuardianArena
var player: Node3D

var _ring: MeshInstance3D
var _smith: Node3D
var _arrow: GuideArrow
var _armed := false
var _tw: Tween
var _t := 0.0


func _ready() -> void:
	_build_counter()
	_smith = (load(SMITH) as GDScript).new()
	_smith.name = "Smith"
	_smith.set("talk_radius", 6.0)
	_smith.position = Vector3(0, 0, COUNTER_Z + 0.1)
	_smith.scale = Vector3.ONE * 1.25
	add_child(_smith)
	# phím T ở đây không nói chuyện: lời của bác nằm trong Cửa hàng
	_smith.set_process_unhandled_input(false)
	for hi: Node3D in _smith.find_children("EyeHi*", "MeshInstance3D", true, false):
		hi.hide()      # chấm sáng trong mắt: xa thế này không thấy, đỡ 2 lần vẽ
	_build_ring()
	_rest(true)


func ring_center() -> Vector3:
	return global_position + Vector3(0, 0, RING_Z)


func set_open(open: bool) -> void:
	if open == is_open:
		return
	is_open = open
	_armed = false
	if _tw != null:
		_tw.kill()
	if view != null:
		view.set_north_gate(open)
	_clear_arrow()
	if not open:
		_ring.visible = false
		_rest(true)
		return
	_rest(false)
	_ring.visible = true
	_ring.scale = Vector3(0.01, 1.0, 0.01)
	_arrow = GuideArrow.new()
	_arrow.target = global_position + Vector3(0, 1.0, COUNTER_Z)
	_arrow.badge = PORTRAIT
	_arrow.caption = "Gặp thợ rèn" if first_time else ""
	add_child(_arrow)
	_tw = create_tween()
	_tw.tween_property(_ring, "scale", Vector3.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	for i in 3:
		_tw.tween_callback(Sfx.play.bind(&"weapon_block", -8.0, 0.04, 1.3 + 0.08 * i))
		_tw.tween_interval(0.26)
	_tw.tween_callback(func() -> void: _armed = true)


func _physics_process(delta: float) -> void:
	if not is_open or player == null or not is_instance_valid(player):
		return
	_t += delta
	(_ring.material_override as StandardMaterial3D).albedo_color.a = 0.72 + 0.28 * sin(_t * 4.0)
	var d := Vector2(player.global_position.x - global_position.x, player.global_position.z - global_position.z - RING_Z).length()
	if _armed and d < RING_RADIUS:
		_armed = false
		_clear_arrow()
		visited.emit()
	elif not _armed and d > RING_RADIUS + REARM and (_tw == null or not _tw.is_running()):
		_armed = true


func _clear_arrow() -> void:
	if _arrow != null and is_instance_valid(_arrow):
		_arrow.dismiss()
	_arrow = null


## Đang đánh: bác nghỉ tay (không gõ búa, không tốn khung hình).
func _rest(on: bool) -> void:
	_smith.set_process(not on)


func _build_ring() -> void:
	_ring = MeshInstance3D.new()
	_ring.name = "Ring"
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r: Array in [[RING_RADIUS - 0.26, RING_RADIUS, 1.0], [RING_RADIUS * 0.25, RING_RADIUS - 0.26, 0.45]]:
		for k in 48:
			var q: Array[Vector3] = []
			for c: Vector2 in [Vector2(k, r[0]), Vector2(k, r[1]), Vector2(k + 1, r[1]), Vector2(k + 1, r[0])]:
				q.append(Vector3(cos(TAU * c.x / 48.0), 0, sin(TAU * c.x / 48.0)) * c.y)
			for i: int in [0, 1, 2, 0, 2, 3]:
				st.set_color(Color(1, 1, 1, r[2] if r[2] > 0.5 else (r[2] if i in [1, 2] else 0.0)))
				st.set_normal(Vector3.UP)
				st.add_vertex(q[i])
	_ring.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = Color(1.0, 0.62, 0.08)
	_ring.material_override = m
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring.position = Vector3(0, 0.05, RING_Z)
	_ring.visible = false
	_ring.add_to_group("xray_ignore")
	add_child(_ring)


## Quầy gỗ hai bên, mái bạt sọc đỏ – kem ngả về sau, vài món hàng – mọi khối gộp thành một mesh màu đỉnh.
func _build_counter() -> void:
	var q := Node3D.new()
	q.name = "Counter"
	q.position = Vector3(0, 0, COUNTER_Z)
	add_child(q)
	var wood := Color(0.40, 0.23, 0.12)
	var red := Color(0.70, 0.17, 0.10)
	var cream := Color(0.93, 0.84, 0.62)
	var gold := Color(0.95, 0.70, 0.22)
	var steel := Color(0.72, 0.78, 0.82)
	for s: float in [-1.0, 1.0]:
		_box(q, Vector3(1.5, 0.12, 0.8), Vector3(s * 2.05, 0.95, 0.35), Color(0.55, 0.34, 0.18))
		_box(q, Vector3(1.35, 0.9, 0.65), Vector3(s * 2.05, 0.45, 0.35), wood)
		_box(q, Vector3(1.39, 0.1, 0.69), Vector3(s * 2.05, 0.62, 0.35), wood.darkened(0.35))
		_box(q, Vector3(0.16, 3.3, 0.16), Vector3(s * 2.85, 1.65, -1.3), wood)
	_box(q, Vector3(5.9, 0.16, 0.16), Vector3(0, 3.3, -1.3), wood)
	for i in 8:
		var x := -2.59 + i * 0.74
		_box(q, Vector3(0.74, 0.06, 1.7), Vector3(x, 3.0, -0.75), red if i % 2 == 0 else cream, Vector3(0.62, 0, 0))
		_box(q, Vector3(0.74, 2.6, 0.05), Vector3(x, 1.4, -1.42), Color(0.45, 0.12, 0.08) if i % 2 == 0 else Color(0.62, 0.52, 0.36))
	# khiên
	_part(q, Vis.cyl(0.36, 0.36, 0.1, 16), gold, Vector3(-2.4, 1.36, 0.35), Vector3(1.2, 0, 0))
	_part(q, Vis.cyl(0.29, 0.29, 0.13, 16), Color(0.16, 0.45, 0.42), Vector3(-2.4, 1.365, 0.36), Vector3(1.2, 0, 0))
	_part(q, Vis.sphere(0.09), gold, Vector3(-2.4, 1.39, 0.43))
	# tinh thể
	for c: Array in [[-1.72, 0.17, 0.62, 0.0], [-1.5, 0.12, 0.4, -0.35], [-1.9, 0.1, 0.34, 0.35]]:
		_part(q, Vis.cyl(0.0, c[1], c[2], 6), Color(0.45, 0.80, 0.98), Vector3(c[0], 1.0 + c[2] * 0.5, 0.35), Vector3(0, 0, c[3]))
	# lọ thuốc + kiếm gác chéo
	_part(q, Vis.sphere(0.21), Color(0.85, 0.20, 0.30), Vector3(1.55, 1.2, 0.35))
	_part(q, Vis.cyl(0.07, 0.09, 0.2, 8), Color(0.80, 0.88, 0.90), Vector3(1.55, 1.46, 0.35))
	_part(q, Vis.cyl(0.08, 0.08, 0.08, 8), wood, Vector3(1.55, 1.59, 0.35))
	_box(q, Vector3(0.95, 0.05, 0.15), Vector3(2.45, 1.08, 0.25), steel, Vector3(0, 0.5, 0))
	_box(q, Vector3(0.07, 0.09, 0.4), Vector3(2.03, 1.08, 0.48), gold, Vector3(0, 0.5, 0))
	_box(q, Vector3(0.26, 0.07, 0.08), Vector3(1.9, 1.08, 0.55), wood.darkened(0.3), Vector3(0, 0.5, 0))
	MeshMerge.merge_colors(q)


func _box(p: Node3D, size: Vector3, pos: Vector3, c: Color, rot := Vector3.ZERO) -> void:
	_part(p, Vis.box(size), c, pos, rot)


func _part(p: Node3D, mesh: Mesh, c: Color, pos: Vector3, rot := Vector3.ZERO) -> void:
	Vis.node(p, "P%d" % p.get_child_count(), mesh, Vis.mat(c), pos, rot)
