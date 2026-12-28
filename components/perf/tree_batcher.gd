class_name TreeBatcher
extends Node3D

## Gộp hình cây (`ForestTree`: thân, tán, bụi) thành MultiMesh – mỗi KIỂU (mesh + vật liệu) vẽ một lần thay vì mỗi cây
## một lần. Đo trên điện thoại thật (12/2026): GPU / trình duyệt tốn theo số lần vẽ – map Rừng ~180 lần vẽ chỉ cho cây
## trong khung hình (ẩn cây: −184 lần vẽ ≈ −8 ms / khung).
## Chỉ gộp cây đang trong khung hình (± `margin`): cây chia theo ô `cell_size` m (dữ liệu từng ô tính sẵn lúc vào màn),
## mỗi khi camera đổi chỗ thì chọn lại các ô nằm trong vùng nhìn rồi ghép bộ đệm MultiMesh. Không gộp cả rừng một lần vì
## MultiMesh vẽ mọi bản sao – GPU điện thoại cũng tốn theo số đỉnh.
## Hệ quả: cây gộp không đổ bóng từ ngoài khung hình và thân cây không mờ đi khi che Foxy (tán lá vốn không mờ) → chỉ
## bật trên điện thoại (cây ở đó không đổ bóng). `Level` gọi `batch_level` lúc vào màn – trước khi vẽ trước shader nên
## bản instancing của vật liệu cây cũng được vẽ trước.

const GROUP := &"tree_batcher"
const FLOATS := 12
## Vùng độ cao (so với Foxy) dùng để khoanh các ô có thể lọt khung hình trước khi thử từng ô với hình chóp nhìn
const Y_BELOW := 22.0
const Y_ABOVE := 14.0
## Xa nhất (m) dọc tia nhìn được tính – sương phủ kín từ ~75 m
const MAX_REACH := 110.0
const MOBILE_MAX_REACH := 85.0
## Thử lại vùng nhìn khi camera dời quá chừng này (m – nhỏ hơn `margin` nên cây mép khung không bị hụt) hoặc sau
## chừng này giây
const MOVE_EPS := 1.5
const RECHECK := 0.5
## Số node hình cây đã gỡ được giải phóng mỗi khung
const GRAVE_PER_FRAME := 30

## Cạnh ô (m). Ô nhỏ → ít cây thừa ngoài khung hình nhưng nhiều ô phải thử hơn.
@export var cell_size := 8.0
## Lề thêm quanh khung hình (m) – lá billboard thò ra ngoài khung bao của mesh
@export var margin := 2.5

var _trees: Array = []
var _parts: Array[MeshInstance3D] = []
var _kinds: Array = []           # mỗi kiểu: {"mesh", "mat", "shadow", "layers", "mmi", "cap"}
var _kind_of := {}               # "mesh id|mat id" -> chỉ số kiểu
var _cell_of := {}               # Vector2i -> chỉ số ô
var _cell_aabb: Array[AABB] = []
var _cell_data: Array = []       # mỗi ô: {kiểu -> PackedFloat32Array (12 số / bản sao)}
var _cell_kind_aabb: Array = []  # mỗi ô: {kiểu -> AABB}
var _shown := PackedInt32Array() # các ô đang gộp
var _batched := true
var _force := true
var _last_cam := Transform3D()
var _last_fov := 0.0
var _t := 0.0
var _gm: Node = null
## Thời gian dựng dữ liệu ô lúc vào màn (ms) / lần chọn lại ô gần nhất (µs) – công cụ đo
var build_ms := 0.0
var refresh_us := 0


## Gộp cây của màn `root` (mỗi node cha chứa cây một bộ gộp). Mặc định chỉ trên điện thoại; `force` để thử trên máy tính.
static func batch_level(root: Node, force := false) -> Array:
	if root == null or (not force and not ForestTree.batching_wanted()):
		return []
	var groups := {}   # node cha -> Array (ForestTree)
	for n in root.find_children("*", "StaticBody3D", true, false):
		if n is ForestTree and (n as Node).is_inside_tree():
			var p := (n as Node).get_parent()
			if not groups.has(p):
				groups[p] = []
			(groups[p] as Array).append(n)
	var out := []
	var script: Script = load("res://components/perf/tree_batcher.gd")   # nạp theo đường dẫn – không cần bộ đệm class_name
	for p in groups:
		var b: Node3D = script.new()
		b.name = "TreeBatcher"
		b.set("_trees", groups[p])
		(p as Node).add_child(b)
		out.append(b)
	return out


func _ready() -> void:
	_gm = get_tree().root.get_node_or_null("GameManager")
	add_to_group(GROUP)
	top_level = true
	global_transform = Transform3D.IDENTITY
	_build()


## Đang gộp? (false = vẽ từng cây như cũ – công cụ đo dùng để so sánh)
func is_batched() -> bool:
	return _batched


func set_batched(on: bool) -> void:
	_batched = on
	for mi in _parts:
		if is_instance_valid(mi):
			mi.visible = not on
	for kd in _kinds:
		(kd["mmi"] as Node3D).visible = false
		kd["cells"] = PackedInt32Array()
	_shown = PackedInt32Array()
	_force = true


## Đổi cạnh ô rồi dựng lại (công cụ đo)
func set_cell_size(s: float) -> void:
	for mi in _parts:
		if is_instance_valid(mi):
			mi.visible = true
	for kd in _kinds:
		(kd["mmi"] as Node).free()
	_parts.clear()
	_kinds.clear()
	_kind_of.clear()
	_cell_of.clear()
	_cell_aabb.clear()
	_cell_data.clear()
	_cell_kind_aabb.clear()
	cell_size = s
	_build()
	set_batched(_batched)


## Ẩn / hiện mọi kiểu gộp của một loại phần cây ("Cylinder" thân, "Icosphere" tán, "Bush" bụi) – công cụ đo
var _hidden_parts := {}


func set_part_hidden(part: String, hidden: bool) -> void:
	if hidden:
		_hidden_parts[part] = true
	else:
		_hidden_parts.erase(part)
	for kd in _kinds:
		if String(kd.get("part", "")) == part:
			(kd["mmi"] as Node3D).visible = not hidden and not (kd["cells"] as PackedInt32Array).is_empty()


## Số ô / số bản sao đang gộp (test, công cụ đo)
func shown_cells() -> PackedInt32Array:
	return _shown


func shown_instances() -> int:
	var n := 0
	for kd in _kinds:
		var mmi := kd["mmi"] as MultiMeshInstance3D
		if mmi.visible:
			n += mmi.multimesh.visible_instance_count
	return n


func kind_count() -> int:
	return _kinds.size()


## Chỉ số ô chứa điểm gốc `p` (−1: không có ô) – test
func cell_index_at(p: Vector3) -> int:
	return int(_cell_of.get(Vector2i(floori(p.x / cell_size), floori(p.z / cell_size)), -1))


func _build() -> void:
	var t0 := Time.get_ticks_usec()
	var sm := get_tree().root.get_node_or_null("SettingsManager")
	for t in _trees:
		var tree := t as Node3D
		if not is_instance_valid(tree) or not tree.is_inside_tree():
			continue
		# cây gộp không đổi theo mức đồ họa nữa (trên điện thoại tán / bóng đã cố định)
		var cb := Callable(tree, "_apply")
		if sm != null and sm.has_signal(&"graphics_changed") and sm.is_connected(&"graphics_changed", cb):
			sm.disconnect(&"graphics_changed", cb)
		# cây đã bỏ node hình lúc vào cây (ForestTree._strip_visuals) → chỉ còn dữ liệu
		var mp: Variant = tree.get(&"mobile_parts")
		if mp is Array and not (mp as Array).is_empty():
			for pd: Array in mp:
				_add_data(pd[0], pd[1], pd[2], String(pd[3]), GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, 1)
			continue
		for m in tree.find_children("*", "MeshInstance3D", true, false):
			var mi := m as MeshInstance3D
			if mi.mesh == null or mi.mesh.get_surface_count() != 1 or not _shown_within(mi, tree):
				continue
			_add_part(mi)
	for k in _kinds.size():
		var kd: Dictionary = _kinds[k]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = kd["mesh"]
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "Kind%d" % k
		mmi.multimesh = mm
		mmi.material_override = kd["mat"]
		mmi.cast_shadow = kd["shadow"]
		mmi.layers = kd["layers"]
		mmi.visible = false
		mmi.add_to_group(&"no_distance_cull")   # DistanceCuller đo theo khung bao lúc thêm vào (đang rỗng)
		mmi.add_to_group(&"xray_ignore")
		add_child(mmi)
		kd["mmi"] = mmi
		kd["cap"] = 0
		kd["cells"] = PackedInt32Array()
	_shown = PackedInt32Array()
	_force = true
	build_ms = (Time.get_ticks_usec() - t0) / 1000.0


func _add_part(mi: MeshInstance3D) -> void:
	var mat := mi.material_override
	if mat == null:
		mat = mi.get_surface_override_material(0)
	if mat == null:
		mat = mi.mesh.surface_get_material(0)
	_add_data(mi.mesh, mat, mi.global_transform, String(mi.name), mi.cast_shadow, mi.layers)
	mi.visible = false
	_parts.append(mi)


func _add_data(mesh: Mesh, mat: Material, xf: Transform3D, part: String, shadow: int, layers: int) -> void:
	var key := "%d|%d" % [mesh.get_instance_id(), mat.get_instance_id() if mat else 0]
	var k: int = _kind_of.get(key, -1)
	if k < 0:
		k = _kinds.size()
		_kind_of[key] = k
		_kinds.append({"mesh": mesh, "mat": mat, "shadow": shadow, "layers": layers, "part": part})
	var box: AABB = xf * mesh.get_aabb()
	var c := Vector2i(floori(xf.origin.x / cell_size), floori(xf.origin.z / cell_size))
	var ci: int = _cell_of.get(c, -1)
	if ci < 0:
		ci = _cell_aabb.size()
		_cell_of[c] = ci
		_cell_aabb.append(box)
		_cell_data.append({})
		_cell_kind_aabb.append({})
	else:
		_cell_aabb[ci] = _cell_aabb[ci].merge(box)
	var d: Dictionary = _cell_data[ci]
	var arr: PackedFloat32Array = d.get(k, PackedFloat32Array())
	var b := xf.basis
	var o := xf.origin
	arr.append_array(PackedFloat32Array([b.x.x, b.y.x, b.z.x, o.x, b.x.y, b.y.y, b.z.y, o.y, b.x.z, b.y.z, b.z.z, o.z]))
	d[k] = arr
	var ka: Dictionary = _cell_kind_aabb[ci]
	ka[k] = (ka[k] as AABB).merge(box) if ka.has(k) else box


static func _shown_within(mi: Node, top: Node) -> bool:
	var cur := mi
	while cur != null and cur != top:
		if cur is Node3D and not (cur as Node3D).visible:
			return false
		cur = cur.get_parent()
	return cur == top


func _process(delta: float) -> void:
	# node hình cây đã gỡ lúc vào màn (ForestTree._strip_visuals): giải phóng dần khi màn tải đã đóng
	if not ForestTree.graveyard.is_empty():
		if not (is_instance_valid(_gm) and bool(_gm.call(&"is_loading_open"))):
			ForestTree.drain_graveyard(GRAVE_PER_FRAME)
	if not _batched or _kinds.is_empty():
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null or not cam.is_inside_tree():
		return
	_t -= delta
	var xf := cam.global_transform
	if (
		not _force and _t > 0.0
		and xf.origin.distance_squared_to(_last_cam.origin) < MOVE_EPS * MOVE_EPS
		and xf.basis.z.dot(_last_cam.basis.z) > 0.9995
		and is_equal_approx(cam.fov, _last_fov)
	):
		return
	_force = false
	_t = RECHECK
	_last_cam = xf
	_last_fov = cam.fov
	refresh(cam)


## Chọn lại các ô trong khung hình của `cam` và ghép bộ đệm (đổi gì mới ghép)
func refresh(cam: Camera3D) -> void:
	var t0 := Time.get_ticks_usec()
	var planes := frustum_planes(cam)
	var vis := _candidate_rect(cam)
	var sig := PackedInt32Array()
	# vẽ ô GẦN camera trước (camera nhìn về −Z): lá ở xa nằm sau lá gần bị loại ở bước thử độ sâu, khỏi tô chồng
	var zs := range(vis.position.y, vis.end.y + 1)
	if cam.global_basis.z.z > 0.0 and not get_tree().has_meta(&"no_tree_sort"):   # công cụ đo: `nosort=1`
		zs.reverse()
	for cz: int in zs:
		for cx in range(vis.position.x, vis.end.x + 1):
			var ci: int = _cell_of.get(Vector2i(cx, cz), -1)
			if ci >= 0 and aabb_in_frustum(_cell_aabb[ci], planes, margin):
				sig.append(ci)
	if sig == _shown:
		refresh_us = Time.get_ticks_usec() - t0
		return
	_shown = sig
	# mỗi kiểu: các ô góp bản sao – kiểu nào có danh sách ô y như lần trước thì giữ nguyên bộ đệm (thường chỉ vài
	# kiểu đổi khi khung hình trượt qua một hàng ô; nạp bộ đệm là phần tốn nhất)
	var cells_of := {}   # kiểu -> PackedInt32Array
	for ci in sig:
		for k in (_cell_data[ci] as Dictionary):
			if cells_of.has(k):
				var cl: PackedInt32Array = cells_of[k]
				cl.append(ci)
				cells_of[k] = cl
			else:
				cells_of[k] = PackedInt32Array([ci])
	for k in _kinds.size():
		var kd: Dictionary = _kinds[k]
		var mmi := kd["mmi"] as MultiMeshInstance3D
		var cells: PackedInt32Array = cells_of.get(k, PackedInt32Array())
		if cells == (kd["cells"] as PackedInt32Array):
			continue
		kd["cells"] = cells
		if cells.is_empty():
			mmi.visible = false
			continue
		var arr := PackedFloat32Array()
		var box: AABB = (_cell_kind_aabb[cells[0]] as Dictionary)[k]
		for ci in cells:
			arr.append_array((_cell_data[ci] as Dictionary)[k])
			box = box.merge((_cell_kind_aabb[ci] as Dictionary)[k])
		var n := arr.size() / FLOATS
		var mm := mmi.multimesh
		var cap: int = kd["cap"]
		if n > cap:
			cap = maxi(n + n / 2, 8)
			mm.instance_count = cap
			kd["cap"] = cap
		arr.resize(cap * FLOATS)
		mm.buffer = arr
		mm.visible_instance_count = n
		mmi.custom_aabb = box   # khung bao thật (bản sao thừa = 0) – cũng là khung dùng để chọn đèn chiếu
		mmi.visible = not _hidden_parts.has(String(kd.get("part", "")))
	refresh_us = Time.get_ticks_usec() - t0


## Ô (cx, cz) có thể lọt khung hình: khoanh theo 4 tia góc màn hình cắt 2 mặt phẳng ngang quanh Foxy
func _candidate_rect(cam: Camera3D) -> Rect2i:
	var size := get_viewport().get_visible_rect().size
	var y_ref := cam.global_position.y - 12.0
	var pl := get_tree().get_first_node_in_group(&"player") as Node3D
	if pl != null:
		y_ref = pl.global_position.y
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	var sm := get_tree().root.get_node_or_null("SettingsManager")
	var mob := sm != null and bool(sm.call("is_mobile"))
	var reach := minf(cam.far, MOBILE_MAX_REACH if mob else MAX_REACH)
	for sp: Vector2 in [Vector2.ZERO, Vector2(size.x, 0.0), Vector2(0.0, size.y), size, size * 0.5]:
		var o := cam.project_ray_origin(sp)
		var d := cam.project_ray_normal(sp)
		for y: float in [y_ref - Y_BELOW, y_ref + Y_ABOVE]:
			var t := reach
			if absf(d.y) > 0.001:
				var ty := (y - o.y) / d.y
				if ty >= 0.0:
					t = minf(ty, reach)
			var p := o + d * t
			lo = lo.min(Vector2(p.x, p.z))
			hi = hi.max(Vector2(p.x, p.z))
		lo = lo.min(Vector2(o.x, o.z))
		hi = hi.max(Vector2(o.x, o.z))
	# gốc cây nằm trong ô nhưng tán / khung bao thò ra ngoài ô → nới thêm 1 ô
	var a := Vector2i(floori(lo.x / cell_size) - 1, floori(lo.y / cell_size) - 1)
	var b := Vector2i(floori(hi.x / cell_size) + 1, floori(hi.y / cell_size) + 1)
	return Rect2i(a, b - a)


## 6 mặt phẳng hình chóp nhìn của camera, pháp tuyến quay RA NGOÀI (điểm trong khung hình có khoảng cách âm)
static func frustum_planes(cam: Camera3D) -> Array[Plane]:
	var inside := cam.global_position - cam.global_basis.z * (cam.near + 1.0)
	var out: Array[Plane] = []
	for p: Plane in cam.get_frustum():
		out.append(-p if p.distance_to(inside) > 0.0 else p)
	return out


## Khung `box` có phần nào nằm trong hình chóp (nới `m` mét)?
static func aabb_in_frustum(box: AABB, planes: Array[Plane], m: float) -> bool:
	var a := box.position
	var b := box.end
	for p in planes:
		var n := p.normal
		var v := Vector3(a.x if n.x > 0.0 else b.x, a.y if n.y > 0.0 else b.y, a.z if n.z > 0.0 else b.z)
		if p.distance_to(v) > m:
			return false
	return true
