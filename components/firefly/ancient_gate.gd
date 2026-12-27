class_name AncientGate
extends StaticBody3D

## CỔNG GAI CỔ (P6 map Rừng đêm) – chặn sân Cổ thụ Mẹ, mặt quay về nam (camera nhìn thẳng vào). Hai trụ rễ lớn + xà rễ, màn dây gai phủ
## kín, trên màn gai có BA KHÓA (búi gai lõi tím). Mỗi khóa nối bằng một RỄ TÍM chạy trên đất tới một đèn (`lamps`, cùng thứ tự với
## `roots` và khóa trái / giữa / phải): thắp đèn → rễ héo dần từ đèn về cổng → khóa đó khô rồi rụng. Đủ ba khóa → màn gai rút xuống đất
## từ giữa ra hai bên, kén đèn chuyển vàng, camera lia qua cổng tới hốc cây. Thắp đèn theo thứ tự nào cũng được.
## Trạng thái lấy từ chính các đèn (đèn tự lưu) – vào lại màn thì khóa đã mở biến mất ngay.
## Mesh dựng sẵn: `tools/build_moth_gate.gd` (dùng chung trụ + dây gai với MothGate, thêm knot.res, lintel.res).

signal lock_broken(index: int)
signal opened

const PILLAR := preload("res://assets/models/forest_night/moth_gate/pillar.res")
const KNOT := preload("res://assets/models/forest_night/moth_gate/knot.res")
const LINTEL := preload("res://assets/models/forest_night/moth_gate/lintel.res")
const ROOT_GLOW := preload("res://assets/shaders/gate_root_glow.gdshader")
const ROOT_SHADER := preload("res://assets/shaders/gate_root.gdshader")
const SUPPORT_FX := preload("res://entities/enemies/support_fx.gd")
## Trụ / dây gai phóng to so với cổng sân Bướm đêm
const PILLAR_K := 1.45
const VINE_K := 1.35
const WITHER := 1.3
## Nụ mắt trên màn gai dịu hơn cổng sân Bướm đêm (không tranh với ba khóa)
const EYE := Color(0.5, 0.45, 0.6)
const KNOT_K := 1.3

@export var width := 13.0
@export var lamps: Array[NodePath] = []
## Rễ: điểm XZ THẾ GIỚI từ đèn → chân khóa
@export var roots: Array[PackedVector2Array] = []
## Vệt héo chạy trên đoạn rễ người chơi xem được trong ngần này giây
@export var root_time := 2.4
## Đèn xa: camera lia tới chỗ rễ còn cách cổng chừng này mét rồi chạy theo vệt héo tới khóa
@export var follow_len := 18.0
## Chỗ camera lia tới lúc cổng mở (hốc cây), toạ độ cục bộ; ZERO = không lia thêm
@export var reveal_point := Vector3.ZERO

var is_open := false
## Khóa đã đứt
var broken: Array[bool] = [false, false, false]
var _shape: CollisionShape3D
var _vines: Array[Node3D] = []
var _order: Array[float] = []
var _knots: Array[Node3D] = []
var _knot_mats: Array[StandardMaterial3D] = []
var _root_nodes: Array[Node3D] = [null, null, null]
var _root_mats: Array = []      # mỗi rễ: [thân, quầng sáng]
var _root_pts: Array[PackedVector3Array] = []
var _root_len: Array[float] = []
var _eye_mat: StandardMaterial3D
var _lamp_mat: StandardMaterial3D
var _lights: Array[OmniLight3D] = []
var _t := 0.0
var _open_t := -1.0
var _arenas: Array[Node] = []      # đấu trường giữ đèn i (null = không có)
var _level: Array[float] = [1.0, 1.0, 1.0]


func _ready() -> void:
	add_to_group("xray_ignore")
	_shape = _box(Vector3(width + 1.6, 7.0, 1.4), Vector3(0, 3.5, 0))
	_build_frame()
	_build_vines()
	_build_knots()
	for i in lamps.size():
		_build_root(i)
	for i in lamps.size():
		var l := get_node_or_null(lamps[i])
		_arenas.append(l.get_node_or_null(l.get("locked_by")) if l and not (l.get("locked_by") as NodePath).is_empty() else null)
		if l == null:
			continue
		if l.get("is_on"):
			_break_now(i)
		else:
			l.connect("lit_up", _on_lamp.bind(i))
	if not broken.has(false):
		_open_now()


func _box(size: Vector3, at: Vector3) -> CollisionShape3D:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.position = at
	add_child(cs)
	return cs


func _mi(mesh: Mesh, parent: Node3D, mats: Array, shadow := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	for i in mats.size():
		mi.set_surface_override_material(i, mats[i])
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _build_frame() -> void:
	var bark := MothGate.bark_material()
	var rock := MothGate.color_material()
	_lamp_mat = MothGate.glow_material(MothGate.C_LOCK)
	var pod := SphereMesh.new()
	pod.radius = 0.36
	pod.height = 1.0
	pod.radial_segments = 10
	pod.rings = 6
	for s: float in [-1.0, 1.0]:
		var piv := Node3D.new()
		piv.position.x = s * width * 0.5
		piv.rotation.y = 0.0 if s < 0.0 else PI
		add_child(piv)
		_mi(PILLAR, piv, [bark, rock], true).scale = Vector3.ONE * PILLAR_K
		var p := _mi(pod, piv, [_lamp_mat])
		p.position = Vector3(1.85, 2.95, 0.05) * PILLAR_K
		var l := OmniLight3D.new()
		l.omni_range = 8.0
		l.light_energy = 2.0
		l.light_color = MothGate.C_LOCK
		l.shadow_enabled = false
		l.position = p.position + Vector3(0, -0.8, 1.2 * -s)
		piv.add_child(l)
		_lights.append(l)
		var cs := CollisionShape3D.new()
		var cy := CylinderShape3D.new()
		cy.radius = 1.1
		cy.height = 7.0
		cs.shape = cy
		cs.position = Vector3(s * width * 0.5, 3.5, 0)
		add_child(cs)
	# xà rễ dựng cho bề rộng 13 m
	_mi(LINTEL, self, [bark], true).scale = Vector3(width / 13.0, 1, 1)


func _build_vines() -> void:
	var vm := MothGate.color_material()
	vm.albedo_color = Color(0.5, 0.46, 0.55)   # màn gai tối lại – ba khóa sáng nổi hẳn lên
	_eye_mat = MothGate.glow_material(EYE)
	var rng := RandomNumberGenerator.new()
	rng.seed = 61
	var inner := width - 1.4
	var n := maxi(4, roundi(inner / 1.35))
	for i in n:
		var u := (i + 0.5) / n
		var v := _mi(MothGate.VINES[i % MothGate.VINES.size()], self, [vm, _eye_mat])
		v.position = Vector3((u - 0.5) * inner, 0, -0.5 if i % 2 == 0 else 0.1)
		v.rotation.y = rng.randf_range(-0.3, 0.3)
		v.scale = Vector3.ONE * VINE_K
		_vines.append(v)
		_order.append(1.0 - absf(u - 0.5) * 2.0)


func _build_knots() -> void:
	var vm := MothGate.color_material()
	for i in 3:
		var core := MothGate.glow_material(Color.WHITE)
		_knot_mats.append(core)
		var k := _mi(KNOT, self, [vm, core])
		k.position = knot_point(i)
		k.rotation = Vector3(0.25, i * 2.1, 0)
		k.scale = Vector3.ONE * KNOT_K
		var l := OmniLight3D.new()
		l.omni_range = 4.5
		l.light_energy = 2.4
		l.light_color = Color(0.85, 0.35, 1.0)
		l.shadow_enabled = false
		l.position = Vector3(0, 0, 1.3).rotated(Vector3.UP, -i * 2.1)
		k.add_child(l)
		_knots.append(k)


## Tâm khóa i (cục bộ): trái – giữa – phải, khóa giữa cao hơn một chút
func knot_point(i: int) -> Vector3:
	return Vector3((i - 1) * width * 0.29, 2.7 if i == 1 else 2.2, 1.5)


## Gân rễ: ống 5 cạnh bò sát đất, lượn nhẹ, kết thúc leo lên khóa
func _build_root(i: int) -> void:
	var m := ShaderMaterial.new()
	m.shader = ROOT_SHADER
	var gm := ShaderMaterial.new()
	gm.shader = ROOT_GLOW
	gm.render_priority = 20   # sau 3 lớp sương (10–12)
	_root_mats.append([m, gm])
	_root_pts.append(PackedVector3Array())
	var src: PackedVector2Array = roots[i] if i < roots.size() else PackedVector2Array()
	if src.size() < 2:
		_root_len.append(0.0)
		return
	var pts := PackedVector3Array()
	var gy := global_position.y
	for k in src.size() - 1:
		var a := src[k]
		var b := src[k + 1]
		var n := maxi(1, ceili(a.distance_to(b) / 0.7))
		for j in n:
			var q := a.lerp(b, float(j) / n)
			pts.append(to_local(Vector3(q.x, gy, q.y)))
	pts.append(to_local(Vector3(src[-1].x, gy, src[-1].y)))
	for pass_i in 3:   # bo tròn góc
		for k in range(1, pts.size() - 1):
			pts[k] = (pts[k - 1] + pts[k] * 2.0 + pts[k + 1]) * 0.25
	for k in range(1, pts.size() - 1):
		var t := (pts[k + 1] - pts[k - 1]).normalized()
		var side := Vector3(-t.z, 0, t.x)
		var ease_end := minf(1.0, minf(k, pts.size() - 1 - k) / 4.0)
		pts[k] += side * (0.42 * sin(k * 0.62 + i) + 0.2 * sin(k * 1.37 + i * 2.0)) * ease_end
		pts[k].y += 0.05 + 0.06 * sin(k * 0.9 + i)
	pts.append(knot_point(i) + Vector3(0, -1.3, 0.5))
	pts.append(knot_point(i))
	var v := PackedVector3Array()
	var nr := PackedVector3Array()
	var uv := PackedVector2Array()
	var ix := PackedInt32Array()
	var rv := PackedVector3Array()   # dải quầng sáng
	var ruv := PackedVector2Array()
	var rix := PackedInt32Array()
	var d := 0.0
	const S := 6
	for k in pts.size():
		if k > 0:
			d += pts[k].distance_to(pts[k - 1])
		var t := (pts[mini(k + 1, pts.size() - 1)] - pts[maxi(k - 1, 0)]).normalized()
		var x := t.cross(Vector3(0.05, 1, 0.1)).normalized()
		var y := x.cross(t)
		var r := lerpf(0.3, 0.46, float(k) / pts.size()) * (1.0 + 0.18 * sin(k * 1.9))
		for s in S + 1:
			var a := TAU * s / S
			var o := x * cos(a) + y * sin(a)
			v.append(pts[k] + o * r)
			nr.append(o)
			uv.append(Vector2(d, float(s) / S))
		var flat := Vector3(-t.z, 0, t.x).normalized() * 0.95
		rv.append_array([pts[k] - flat + Vector3(0, 0.22, 0), pts[k] + flat + Vector3(0, 0.22, 0)])
		ruv.append_array([Vector2(d, 0), Vector2(d, 1)])
		if k > 0:
			var q0 := (k - 1) * 2
			rix.append_array([q0, q0 + 1, q0 + 3, q0, q0 + 3, q0 + 2])
			for s in S:
				var p := (k - 1) * (S + 1) + s
				var q := p + S + 1
				ix.append_array([p, q, q + 1, p, q + 1, p + 1])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = nr
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = ix
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi := _mi(mesh, self, [m])
	mi.name = "Root%d" % (i + 1)
	_root_nodes[i] = mi
	_root_pts[i] = pts
	var ga := []
	ga.resize(Mesh.ARRAY_MAX)
	ga[Mesh.ARRAY_VERTEX] = rv
	ga[Mesh.ARRAY_TEX_UV] = ruv
	ga[Mesh.ARRAY_INDEX] = rix
	var gmesh := ArrayMesh.new()
	gmesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ga)
	var gi := _mi(gmesh, mi, [_root_mats[i][1]])
	gi.name = "Glow"
	gi.add_to_group("no_highlight")
	mi.add_to_group("no_highlight")
	_root_len.append(d)


func _set_dead(q: float, i: int) -> void:
	for m: ShaderMaterial in _root_mats[i]:
		m.set_shader_parameter("dead", q)


## Điểm thế giới trên rễ i, cách ĐÈN `d` mét
func root_point(i: int, d: float) -> Vector3:
	var pts := _root_pts[i]
	var acc := 0.0
	for k in range(1, pts.size()):
		var seg := pts[k].distance_to(pts[k - 1])
		if acc + seg >= d:
			return to_global(pts[k - 1].lerp(pts[k], (d - acc) / maxf(seg, 0.001)))
		acc += seg
	return global_position


## Đèn vừa sáng: rễ héo từ đèn về cổng. Rễ ngắn (đèn cạnh cổng) thì cả đèn, rễ, cổng nằm trong một khung hình – không lia. Đèn xa: thấy rễ
## bắt đầu héo dưới chân đèn, rồi camera lia tới đoạn cuối và chạy theo vệt héo tới khóa.
func _on_lamp(i: int) -> void:
	if broken[i]:
		return
	broken[i] = true
	var last := not broken.has(false)
	var ln := _root_len[i]
	Sfx.play_3d(&"wood_break", (get_node(lamps[i]) as Node3D).global_position, -4.0, 0.05, 1.3)
	var tw := create_tween()
	if ln <= follow_len + 4.0:
		tw.tween_method(_set_dead.bind(i), -1.0, ln + 0.5, root_time)
		tw.tween_callback(func() -> void:
			if last:
				CameraFocus.show(self, to_global(Vector3(0, 0, 1.5)), 4.4, _break_knot.bind(i, true))
			else:
				_break_knot(i, false))
		return
	var from := ln - follow_len
	tw.tween_method(_set_dead.bind(i), -1.0, minf(12.0, from), 0.9)
	tw.tween_callback(func() -> void:
		CameraFocus.show(self, root_point(i, from + 2.0), root_time + (4.4 if last else 1.8), _follow.bind(i, from, last)))


func _follow(i: int, from: float, last: bool) -> void:
	var p := get_tree().get_first_node_in_group("player")
	var piv := p.get("camera_pivot") as Node3D if p and p.has_method("is_focusing") and p.call("is_focusing") else null
	var tw := create_tween()
	tw.tween_method(func(q: float) -> void:
		_set_dead(q, i)
		if piv:
			var to := root_point(i, minf(q + 2.0, _root_len[i] - 3.0))
			to.y = piv.global_position.y
			piv.global_position = piv.global_position.lerp(to, 0.12), from, _root_len[i] + 0.5, root_time)
	tw.tween_callback(_break_knot.bind(i, last))


func _break_knot(i: int, last: bool) -> void:
	var k := _knots[i]
	var m := _knot_mats[i]
	Sfx.play_3d(&"wood_break", k.global_position, 2.0, 0.04, 0.75)
	Sfx.play_3d(&"checkpoint", k.global_position, 0.0, 0.02, 0.9 + 0.12 * broken.count(true))
	SUPPORT_FX.burst(self, k.global_position, MothGate.C_OPEN, 22, 4.0, 0.36)
	var tw := create_tween()
	tw.tween_property(m, "albedo_color", Color(2.4, 1.9, 1.0), 0.12)
	tw.tween_property(m, "albedo_color", Color(0.12, 0.1, 0.12), 0.5)
	tw.parallel().tween_property(k, "scale", Vector3.ONE * KNOT_K * 0.72, 0.5)
	tw.tween_property(k, "position:y", -1.4, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(k.hide)
	# phần rễ leo lên khóa rút hẳn xuống đất
	var rn := _root_nodes[i]
	if rn:
		var t2 := create_tween()
		t2.tween_interval(0.35)
		t2.tween_property(rn, "position:y", -4.2, 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		t2.tween_callback(rn.hide)
	lock_broken.emit(i)
	if last:
		tw.tween_callback(_open)


func _open() -> void:
	if is_open:
		return
	is_open = true
	_open_t = 0.0
	_shape.set_deferred("disabled", true)
	Sfx.play_3d(&"lever_gate", global_position, 2.0, 0.02, 0.6)
	for v in _vines:
		SUPPORT_FX.burst(self, v.global_position + Vector3.UP * 1.6, MothGate.C_OPEN, 8, 2.6, 0.28)
	get_tree().call_group("hud", "flash_message", "Cổng gai cổ đã mở!", 3.0)
	if reveal_point != Vector3.ZERO:
		# xem màn gai rút hết rồi mới lia sang hốc cây
		var tw := create_tween()
		tw.tween_interval(2.6)
		tw.tween_callback(func() -> void: CameraFocus.show(self, to_global(reveal_point), 1.6))
	opened.emit()


func _break_now(i: int) -> void:
	broken[i] = true
	_knots[i].hide()
	if _root_nodes[i]:
		_root_nodes[i].hide()


func _open_now() -> void:
	is_open = true
	_open_t = 99.0
	_shape.disabled = true
	_pose()


func _process(delta: float) -> void:
	_t += delta
	for i in 3:
		if not broken[i]:
			_knot_mats[i].albedo_color = Color(1.9, 1.5, 1.7) * (0.9 + 0.35 * sin(_t * 2.4 + i * 1.3))
	for i in mini(_arenas.size(), 3):
		var ar := _arenas[i]
		if ar == null or broken[i]:
			continue
		var lv := move_toward(_level[i], 0.22 if ar.get("running") else 1.0, delta * 2.0)
		if lv != _level[i]:
			_level[i] = lv
			for m: ShaderMaterial in _root_mats[i]:
				m.set_shader_parameter("level", lv)
	if _open_t >= 0.0:
		_open_t += delta
		_pose()
		if _open_t > 4.0:
			set_process(false)


func _pose() -> void:
	for i in _vines.size():
		var u := 1.0 - clampf((_open_t - 0.25 - (1.0 - _order[i]) * 1.1) / WITHER, 0.0, 1.0)
		u = u * u * (3.0 - 2.0 * u)
		_vines[i].visible = u > 0.01
		_vines[i].scale = Vector3(1.0, maxf(u, 0.01), lerpf(0.6, 1.0, u)) * VINE_K
		_vines[i].position.y = -0.7 * (1.0 - u)
	var g := clampf(_open_t / 1.4, 0.0, 1.0)
	_eye_mat.albedo_color = EYE.lerp(Color(0.25, 0.2, 0.3), g)
	var c := MothGate.C_LOCK.lerp(MothGate.C_OPEN, g)
	_lamp_mat.albedo_color = c
	for l in _lights:
		l.light_color = c
