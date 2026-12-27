@tool
class_name ForestTerrain
extends Node3D

## Địa hình liền khối dựng từ ForestTerrainData (lưới độ cao mịn 0,5 m): mặt đất + vách đá cong theo bố cục,
## không còn răng cưa theo ô 2 m như GridMap. Lưới hình và va chạm (HeightMapShape3D) được dựng lúc _ready
## (cả trong editor) – không lưu vào scene, nên file scene nhỏ; muốn đổi hình thì dựng lại bằng builder.
## Vật liệu: forest_terrain_mesh.gdshader (mặt ngang cỏ / đất / lá / rêu theo màu đỉnh, mặt đứng đá + viền cỏ).

const CHUNK := 64
## Đỉnh trên vách lệch ngang ngẫu nhiên (m) cho vách bớt thẳng đều
const CLIFF_JITTER := 0.2
## Độ chênh (m) với đỉnh kề để tính là vách
const CLIFF_STEP := 0.9
const VOID_Y := -8.0
const FULL_SHADER_PATH := "res://assets/shaders/forest_terrain_mesh.gdshader"
const LITE_SHADER_PATH := "res://assets/shaders/forest_terrain_lite.gdshader"
## Shader đầy đủ → bản nhẹ cho điện thoại (cùng tên tham số). Núi thêm 12/2026 (mặt đất Núi ~17 ms / khung trên máy thử).
const LITE_SHADERS := {
	FULL_SHADER_PATH: LITE_SHADER_PATH,
	"res://assets/shaders/desert_terrain_mesh.gdshader": "res://assets/shaders/desert_terrain_lite.gdshader",
	"res://assets/shaders/mountain_terrain_mesh.gdshader": "res://assets/shaders/mountain_terrain_lite.gdshader",
}

@export var data: ForestTerrainData:
	set(v):
		data = v
		if is_node_ready():
			rebuild()
@export var material: Material:
	set(v):
		material = v
		if is_node_ready():
			for c in get_children():
				if c is MeshInstance3D:
					(c as MeshInstance3D).material_override = material
@export var collision := true
## Ô thấp hơn mức này (cả 4 đỉnh) không dựng mesh – đáy vực không thấy được. Map có hố sâu đi được (Đầm lầy ③) hạ xuống.
@export var void_y := VOID_Y

## RID thân va chạm của mọi ForestTerrain đang có trong cây cảnh. HeightMapShape3D trả về mỗi tam giác chạm là
## một kết quả riêng trong intersect_shape → truy vấn hình cầu sát đất (đòn chém, đạn…) bị lấp đầy giới hạn kết quả
## bởi địa hình và bỏ sót vật cần tìm. Các truy vấn đó thêm `ForestTerrain.query_exclude()` vào `exclude`.
static var _body_rids: Array[RID] = []


static func query_exclude() -> Array[RID]:
	return _body_rids


## Mọi ForestTerrain đang trong cây cảnh – `height_any` tra độ cao không cần biết node địa hình nào
static var _all: Array[ForestTerrain] = []


## Độ cao mặt địa hình tại (x, z) theo dữ liệu lưới (không cần va chạm) của địa hình đầu tiên phủ điểm đó; NAN nếu không
## có (ngoài mọi địa hình / lỗ đã cắt ở map Núi). Dùng lúc dựng (ví dụ FlowWater ghi độ sâu nước vào màu đỉnh).
static func height_any(x: float, z: float) -> float:
	for t in _all:
		if not is_instance_valid(t) or t.data == null:
			continue
		var fx := (x - t.global_position.x - t.data.origin.x) / t.data.spacing
		var fz := (z - t.global_position.z - t.data.origin.y) / t.data.spacing
		if fx < 0.0 or fz < 0.0 or fx > t.data.width - 1 or fz > t.data.depth - 1:
			continue
		var h := t.height_at(x, z)
		if not is_nan(h):
			return h
	return NAN


## `height_any` cho nhiều điểm một lượt (cùng kết quả) – tra vị trí / khung địa hình một lần thay vì ở từng điểm
static func heights_any(pts: PackedVector2Array) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(pts.size())
	out.fill(NAN)
	for t in _all:
		if not is_instance_valid(t) or t.data == null:
			continue
		var d := t.data
		var pos := t.global_position
		var size := Vector2(d.width - 1, d.depth - 1) * d.spacing
		for i in pts.size():
			if not is_nan(out[i]):
				continue
			var x := pts[i].x - pos.x
			var z := pts[i].y - pos.z
			var lx := x - d.origin.x
			var lz := z - d.origin.y
			if lx >= 0.0 and lz >= 0.0 and lx <= size.x and lz <= size.y:
				out[i] = d.height_at(x, z) + pos.y
	return out


func _exit_tree() -> void:
	_all.erase(self)
	for c in get_children():
		if c is StaticBody3D:
			_body_rids.erase((c as StaticBody3D).get_rid())


func _enter_tree() -> void:
	if not _all.has(self):
		_all.append(self)
	for c in get_children():
		if c is StaticBody3D and not _body_rids.has((c as StaticBody3D).get_rid()):
			_body_rids.append((c as StaticBody3D).get_rid())


func _ready() -> void:
	if not Engine.is_editor_hint() and is_inside_tree():
		_gm = get_tree().root.get_node_or_null("GameManager")
	material = lite_swap(material)
	rebuild()


## Điện thoại: vật liệu mặt đất rừng / đầm lầy / Núi đổi sang shader bản nhẹ (`LITE_SHADERS`, cùng tên tham số). Trả về
## bản sao – file .tres gốc giữ nguyên. Vật liệu khác (Sa mạc) và máy tính / editor: trả lại như cũ.
static var lite_force := -1   # công cụ đo / test: 1 = luôn đổi, 0 = không đổi, −1 = theo thiết bị


static func lite_swap(mat: Material) -> Material:
	var sm := mat as ShaderMaterial
	if sm == null or sm.shader == null or not LITE_SHADERS.has(sm.shader.resource_path) or Engine.is_editor_hint() or lite_force == 0:
		return mat
	if lite_force != 1:
		var tree := Engine.get_main_loop() as SceneTree
		var settings := tree.root.get_node_or_null(^"SettingsManager") if tree != null else null
		if settings == null or not bool(settings.call(&"is_mobile")):
			return mat
	var lite := sm.duplicate() as ShaderMaterial
	lite.shader = load(LITE_SHADERS[sm.shader.resource_path])
	return lite


func rebuild() -> void:
	_pending.clear()
	for c in get_children():
		if c.has_meta("terrain_generated"):
			if c is StaticBody3D:
				_body_rids.erase((c as StaticBody3D).get_rid())
			c.free()
	if data == null or data.width < 2 or data.depth < 2:
		return
	_build_meshes()
	if collision:
		_build_collision()


func height_at(x: float, z: float) -> float:
	return data.height_at(x - global_position.x, z - global_position.z) + global_position.y if data else 0.0


## (12/2026) viết lại cho nhanh – cùng kết quả từng byte với bản cũ: không tạo mảng / Vector2i trong vòng lặp, đọc độ cao
## từ mảng số (không chép Vector3), chỉ số tính sẵn theo hàng. Web điện thoại: dựng địa hình ~3–4 s → ~1 s lúc vào màn.
func _build_meshes() -> void:
	var w := data.width
	var d := data.depth
	var cx := ceili(float(w - 1) / CHUNK)
	var cz := ceili(float(d - 1) / CHUNK)
	_pending.clear()
	var focus := _stream_focus() if _stream_wanted() else []
	var first := true
	var near := []
	for b in cz:
		for a in cx:
			if focus.is_empty() or _chunk_dist(a, b, focus) <= STREAM_RADIUS:
				_make_chunk(a, b)
				first = false
			else:
				near.append(Vector2i(a, b))
	if first and not near.is_empty():   # luôn có ít nhất 1 mảng (vẽ trước shader lấy vật liệu từ đây)
		near.sort_custom(func(p: Vector2i, q: Vector2i) -> bool: return _chunk_dist(p.x, p.y, focus) < _chunk_dist(q.x, q.y, focus))
		var c0: Vector2i = near.pop_front()
		_make_chunk(c0.x, c0.y)
	_pending = near
	var tree := get_tree() if is_inside_tree() else null
	if _gm == null and tree != null:
		_gm = tree.root.get_node_or_null("GameManager")
	if not _pending.is_empty() and tree != null and not tree.process_frame.is_connected(_stream_step):
		tree.process_frame.connect(_stream_step)


## ---- Dựng dần (điện thoại, 12/2026): lúc vào màn chỉ dựng mảng mặt đất quanh Foxy / camera (`STREAM_RADIUS`), mảng xa
## dựng khi Foxy / camera lại gần – mỗi mảng là vòng lặp GDScript trên 4.096 ô (~15–40 ms trên điện thoại thử; Hang Núi
## 150 mảng từng tốn ~3,5 s lúc vào màn). Chỉ phần hình – va chạm (HeightMapShape3D) vẫn dựng đủ ngay.
const STREAM_RADIUS := 80.0
## Mảng trong bán kính này dựng ngay trong khung (vừa hồi sinh / camera lia xa); ngoài nó tới STREAM_RADIUS mỗi khung 1 mảng
const STREAM_URGENT := 44.0
## Số khung giữa 2 lần xét mảng cần dựng
const STREAM_EVERY := 3
var _stream_tick := 0
const STREAM_MOVE_EPS := 3.0
const STREAM_TICK := 0.2
static var stream_force := -1   # test: 1 = luôn dựng dần, 0 = không, −1 = theo thiết bị (điện thoại)
var _pending: Array = []        # Vector2i mảng chưa dựng
var _last_stream_focus: Array = []
var _stream_wait_t: float = 0.0
var _gm: Node = null


func _stream_wanted() -> bool:
	if Engine.is_editor_hint() or stream_force == 0 or not is_inside_tree():
		return false
	if stream_force == 1:
		return true
	var tree := get_tree()
	var settings := tree.root.get_node_or_null(^"SettingsManager") if tree != null else null
	return settings != null and bool(settings.call(&"is_mobile"))


## Điểm cần có mặt đất (tọa độ cục bộ của địa hình): Foxy, điểm xuất phát, camera đang dùng và chỗ camera nhìn xuống
func _stream_focus() -> Array:
	var pts := []
	if not is_inside_tree():
		return pts
	var tree := get_tree()
	var lv: Node = self
	while lv != null and lv.get(&"warmup_shaders") == null:
		lv = lv.get_parent()
	var nodes: Array = tree.get_nodes_in_group(&"player")
	if lv != null:
		nodes.append(lv.get(&"player"))
		nodes.append(lv.get(&"spawn_point"))
	for n: Variant in nodes:
		if n is Node3D and is_instance_valid(n) and (n as Node3D).is_inside_tree():
			pts.append(to_local((n as Node3D).global_position))
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam != null:
		pts.append(to_local(cam.global_position))
		var fwd := -cam.global_transform.basis.z
		if fwd.y < -0.05:   # chỗ tia nhìn chạm mặt đất ở độ cao của địa phận (ước lượng theo y của địa hình)
			var t := (global_position.y - cam.global_position.y) / fwd.y
			pts.append(to_local(cam.global_position + fwd * clampf(t, 0.0, 120.0)))
	return pts


func _chunk_dist(a: int, b: int, focus: Array) -> float:
	var sp := data.spacing
	var half := CHUNK * sp * 0.5
	var c := Vector2(data.origin.x + a * CHUNK * sp + half, data.origin.y + b * CHUNK * sp + half)
	var best := INF
	for p: Vector3 in focus:
		best = minf(best, c.distance_to(Vector2(p.x, p.z)))
	return maxf(best - half, 0.0)


func _stream_step() -> void:
	if not is_inside_tree() or data == null:
		return
	if _pending.is_empty():
		get_tree().process_frame.disconnect(_stream_step)
		return
	if is_instance_valid(_gm) and bool(_gm.call(&"is_loading_open")):
		return
	_stream_tick += 1
	if _stream_tick % STREAM_EVERY != 0:   # xét mỗi vài khung (trên điện thoại vòng xét ~0,3 ms)
		return
	var focus := _stream_focus()
	if focus.is_empty():
		return
	var moved := _last_stream_focus.size() != focus.size()
	if not moved:
		for k in focus.size():
			if (focus[k] as Vector3).distance_squared_to(_last_stream_focus[k] as Vector3) > STREAM_MOVE_EPS * STREAM_MOVE_EPS:
				moved = true
				break
	if not moved:
		_stream_wait_t += get_process_delta_time()
		if _stream_wait_t < STREAM_TICK:
			return
	_stream_wait_t = 0.0
	_last_stream_focus = focus
	var best := -1
	var best_d := INF
	var urgent: Array[int] = []
	for i in _pending.size():
		var c: Vector2i = _pending[i]
		var dist := _chunk_dist(c.x, c.y, focus)
		if dist <= STREAM_URGENT:
			urgent.append(i)
		elif dist < best_d:
			best_d = dist
			best = i
	if not urgent.is_empty():
		urgent.reverse()
		for i in urgent:
			var c: Vector2i = _pending[i]
			_pending.remove_at(i)
			_make_chunk(c.x, c.y)
		return
	if best >= 0 and best_d <= STREAM_RADIUS:
		var c: Vector2i = _pending[best]
		_pending.remove_at(best)
		_make_chunk(c.x, c.y)


## Số mảng chưa dựng (test)
func pending_chunks() -> int:
	return _pending.size()


func _make_chunk(a: int, b: int) -> void:
	var w := data.width
	var d := data.depth
	var i0 := a * CHUNK
	var j0 := b * CHUNK
	var nw := mini(CHUNK, w - 1 - i0)
	var nd := mini(CHUNK, d - 1 - j0)
	var flags := _region_flags(i0, j0, nw + 1, nd + 1)
	var mi := _chunk(i0, j0, nw, nd, flags[0], flags[1])
	if mi:
		mi.name = "TerrainChunk_%d_%d" % [a, b]
		mi.set_meta("terrain_generated", true)
		add_child(mi)


## Cờ "mép trên vách" và "đỉnh vách" (lệch ngang) cho các đỉnh i0..i0+vw-1, j0..j0+vd-1 (so với 4 đỉnh kề trên cả lưới)
func _region_flags(i0: int, j0: int, vw: int, vd: int) -> Array:
	var w := data.width
	var d := data.depth
	var hs := data.heights
	var top := PackedByteArray()
	top.resize(vw * vd)
	var cliff := PackedByteArray()
	cliff.resize(vw * vd)
	var step := CLIFF_STEP
	for jj in vd:
		var j := j0 + jj
		var row := j * w
		var up_ok := j + 1 < d
		var dn_ok := j > 0
		for ii in vw:
			var i := i0 + ii
			var k := row + i
			var h := hs[k]
			var hi := false
			var lo := false
			var any := false
			var diff := 0.0
			if i + 1 < w:
				diff = h - hs[k + 1]
				hi = hi or diff > step
				lo = lo or diff < -0.25
				any = any or absf(diff) > step
			if i > 0:
				diff = h - hs[k - 1]
				hi = hi or diff > step
				lo = lo or diff < -0.25
				any = any or absf(diff) > step
			if up_ok:
				diff = h - hs[k + w]
				hi = hi or diff > step
				lo = lo or diff < -0.25
				any = any or absf(diff) > step
			if dn_ok:
				diff = h - hs[k - w]
				hi = hi or diff > step
				lo = lo or diff < -0.25
				any = any or absf(diff) > step
			var v := jj * vw + ii
			if hi and not lo:
				top[v] = 1
			if any:
				cliff[v] = 1
	return [top, cliff]


func _chunk(i0: int, j0: int, nw: int, nd: int, top: PackedByteArray, cliff: PackedByteArray) -> MeshInstance3D:
	var w := data.width
	var hs := data.heights
	var sp := data.spacing
	var ox := data.origin.x
	var oz := data.origin.y
	var vw := nw + 1
	var vd := nd + 1
	var nv := vw * vd
	var verts := PackedVector3Array()
	verts.resize(nv)
	var ys := PackedFloat32Array()
	ys.resize(nv)
	var norms := PackedVector3Array()
	norms.resize(nv)
	norms.fill(Vector3.UP)
	var cols := PackedColorArray()
	cols.resize(nv)
	var uv2 := PackedVector2Array()
	uv2.resize(nv)
	var spl := data.splat
	var has_spl := spl.size() >= w * data.depth * 3
	if not has_spl:
		cols.fill(Color.BLACK)
	var jit := 2.0 * CLIFF_JITTER
	for j in vd:
		var gj := j0 + j
		var z0 := oz + gj * sp
		var krow := gj * w + i0
		var vrow := j * vw
		for i in vw:
			var gi := i0 + i
			var k := krow + i
			var x := ox + gi * sp
			var z := z0
			var v := vrow + i
			if cliff[v]:
				x += (_hash(gi, gj, 1) - 0.5) * jit
				z += (_hash(gi, gj, 2) - 0.5) * jit
			var y := hs[k]
			verts[v] = Vector3(x, y, z)
			ys[v] = y
			if has_spl:
				var k3 := k * 3
				cols[v] = Color(spl[k3] / 255.0, spl[k3 + 1] / 255.0, spl[k3 + 2] / 255.0)
			if top[v]:
				uv2[v] = Vector2(1.0, 0.0)
	var idx := PackedInt32Array()
	idx.resize(nw * nd * 6)
	var n := 0
	var vy := void_y
	for j in nd:
		var arow := j * vw
		for i in nw:
			var a := arow + i
			var b := a + 1
			var c := a + vw
			var e := c + 1
			var ya := ys[a]
			var yb := ys[b]
			var yc := ys[c]
			var ye := ys[e]
			# Lỗ (xem ForestTerrainData.heights)
			if is_nan(ya + yb + yc + ye):
				continue
			# Bỏ ô nằm hẳn dưới vực (không thấy được)
			if ya <= vy and yb <= vy and yc <= vy and ye <= vy:
				continue
			# Chọn đường chéo theo hướng chênh ít hơn → mép vách không bị răng cưa chéo
			if absf(ya - ye) <= absf(yb - yc):
				idx[n] = a; idx[n + 1] = b; idx[n + 2] = e
				idx[n + 3] = a; idx[n + 4] = e; idx[n + 5] = c
			else:
				idx[n] = a; idx[n + 1] = b; idx[n + 2] = c
				idx[n + 3] = b; idx[n + 4] = e; idx[n + 5] = c
			n += 6
	if n == 0:
		return null
	idx.resize(n)
	if n < nw * nd * 6:
		# Chỉ giữ đỉnh có dùng (đỉnh NAN còn làm hỏng khung bao của mesh)
		var remap := PackedInt32Array()
		remap.resize(nv)
		remap.fill(-1)
		var used := 0
		for q in n:
			remap[idx[q]] = 0
		for v in nv:
			if remap[v] < 0:
				continue
			remap[v] = used
			verts[used] = verts[v]
			cols[used] = cols[v]
			uv2[used] = uv2[v]
			used += 1
		verts.resize(used)
		norms.resize(used)
		cols.resize(used)
		uv2.resize(used)
		for q in n:
			idx[q] = remap[idx[q]]
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_TEX_UV2] = uv2
	arr[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	return mi


## Đo: false = lưới va chạm chữ nhật như trước (PerfBench `rectcol=1`)
static var square_collision := true


func _build_collision() -> void:
	var body := StaticBody3D.new()
	body.name = "TerrainBody"
	body.set_meta("terrain_generated", true)
	add_child(body)
	# Jolt chỉ dựng heightmap thật (HeightFieldShape) khi lưới VUÔNG – lưới chữ nhật bị đổi thành lưới tam giác, dựng chậm
	# 20–25 lần (web điện thoại: 2,5–3,9 s lúc vào màn) và dò va chạm cũng chậm hơn. Đệm thêm hàng / cột NaN (lỗ – không
	# có va chạm) cho vuông; vùng thật giữ nguyên.
	var w := data.width
	var d := data.depth
	if not square_collision and w != d:
		var rs := HeightMapShape3D.new()
		rs.map_width = w
		rs.map_depth = d
		var rh := data.heights.duplicate()
		var rinv := 1.0 / data.spacing
		for k in rh.size():
			rh[k] *= rinv
		rs.map_data = rh
		var rcs := CollisionShape3D.new()
		rcs.shape = rs
		rcs.scale = Vector3.ONE * data.spacing
		rcs.position = Vector3(data.origin.x + (w - 1) * data.spacing * 0.5, 0.0, data.origin.y + (d - 1) * data.spacing * 0.5)
		body.add_child(rcs)
		_body_rids.append(body.get_rid())
		return
	var n := maxi(w, d)
	var hs: PackedFloat32Array
	if data.collision_size == n and data.collision_heights.size() == n * n:
		hs = data.collision_heights
	else:
		hs = PackedFloat32Array()
		if w == d:
			hs = data.heights.duplicate()
		else:
			var pad_row := PackedFloat32Array()
			pad_row.resize(n - w)
			pad_row.fill(NAN)
			for j in d:
				hs.append_array(data.heights.slice(j * w, j * w + w))
				if n > w:
					hs.append_array(pad_row)
			if n > d:
				var tail := PackedFloat32Array()
				tail.resize((n - d) * n)
				tail.fill(NAN)
				hs.append_array(tail)
		var inv := 1.0 / data.spacing
		for k in hs.size():
			hs[k] *= inv
	var shape := HeightMapShape3D.new()
	shape.map_width = n
	shape.map_depth = n
	shape.map_data = hs
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.scale = Vector3.ONE * data.spacing
	cs.position = Vector3(data.origin.x + (n - 1) * data.spacing * 0.5, 0.0,
		data.origin.y + (n - 1) * data.spacing * 0.5)
	body.add_child(cs)
	_body_rids.append(body.get_rid())


static func _hash(i: int, j: int, s: int) -> float:
	var h := hash(Vector3i(i * 73856093, j * 19349663, s * 83492791))
	return float(posmod(h, 10007)) / 10007.0
