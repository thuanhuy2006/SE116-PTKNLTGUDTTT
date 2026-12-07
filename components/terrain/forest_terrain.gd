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


func _exit_tree() -> void:
	for c in get_children():
		if c is StaticBody3D:
			_body_rids.erase((c as StaticBody3D).get_rid())


func _enter_tree() -> void:
	for c in get_children():
		if c is StaticBody3D and not _body_rids.has((c as StaticBody3D).get_rid()):
			_body_rids.append((c as StaticBody3D).get_rid())


func _ready() -> void:
	rebuild()


func rebuild() -> void:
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


func _build_meshes() -> void:
	var w := data.width
	var d := data.depth
	var hs := data.heights
	# Cờ "mép trên vách" và độ lệch ngang của từng đỉnh vách
	var top := PackedByteArray()
	top.resize(w * d)
	var cliff := PackedByteArray()
	cliff.resize(w * d)
	for j in d:
		for i in w:
			var k := j * w + i
			var h := hs[k]
			var hi := false
			var lo := false
			var any := false
			for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var ni: int = i + o.x
				var nj: int = j + o.y
				if ni < 0 or nj < 0 or ni >= w or nj >= d:
					continue
				var diff := h - hs[nj * w + ni]
				if diff > CLIFF_STEP:
					hi = true
				if diff < -0.25:
					lo = true
				if absf(diff) > CLIFF_STEP:
					any = true
			top[k] = 1 if (hi and not lo) else 0
			cliff[k] = 1 if any else 0
	var cx := ceili(float(w - 1) / CHUNK)
	var cz := ceili(float(d - 1) / CHUNK)
	for b in cz:
		for a in cx:
			var mi := _chunk(a * CHUNK, b * CHUNK, mini(CHUNK, w - 1 - a * CHUNK), mini(CHUNK, d - 1 - b * CHUNK), top, cliff)
			if mi:
				mi.name = "TerrainChunk_%d_%d" % [a, b]
				mi.set_meta("terrain_generated", true)
				add_child(mi)


func _chunk(i0: int, j0: int, nw: int, nd: int, top: PackedByteArray, cliff: PackedByteArray) -> MeshInstance3D:
	var w := data.width
	var hs := data.heights
	var sp := data.spacing
	var vw := nw + 1
	var vd := nd + 1
	var verts := PackedVector3Array()
	verts.resize(vw * vd)
	var norms := PackedVector3Array()
	norms.resize(vw * vd)
	var cols := PackedColorArray()
	cols.resize(vw * vd)
	var uv2 := PackedVector2Array()
	uv2.resize(vw * vd)
	var spl := data.splat
	var has_spl := spl.size() >= w * data.depth * 3
	for j in vd:
		for i in vw:
			var gi := i0 + i
			var gj := j0 + j
			var k := gj * w + gi
			var x := data.origin.x + gi * sp
			var z := data.origin.y + gj * sp
			if cliff[k]:
				x += (_hash(gi, gj, 1) - 0.5) * 2.0 * CLIFF_JITTER
				z += (_hash(gi, gj, 2) - 0.5) * 2.0 * CLIFF_JITTER
			var v := j * vw + i
			verts[v] = Vector3(x, hs[k], z)
			norms[v] = Vector3.UP
			if has_spl:
				cols[v] = Color(spl[k * 3] / 255.0, spl[k * 3 + 1] / 255.0, spl[k * 3 + 2] / 255.0)
			else:
				cols[v] = Color.BLACK
			uv2[v] = Vector2(top[k], 0.0)
	var idx := PackedInt32Array()
	idx.resize(nw * nd * 6)
	var n := 0
	for j in nd:
		for i in nw:
			var a := j * vw + i
			var b := a + 1
			var c := a + vw
			var e := c + 1
			# Lỗ (xem ForestTerrainData.heights)
			if is_nan(verts[a].y + verts[b].y + verts[c].y + verts[e].y):
				continue
			# Bỏ ô nằm hẳn dưới vực (không thấy được)
			if verts[a].y <= void_y and verts[b].y <= void_y and verts[c].y <= void_y and verts[e].y <= void_y:
				continue
			# Chọn đường chéo theo hướng chênh ít hơn → mép vách không bị răng cưa chéo
			if absf(verts[a].y - verts[e].y) <= absf(verts[b].y - verts[c].y):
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
		remap.resize(verts.size())
		remap.fill(-1)
		var used := 0
		for q in n:
			if remap[idx[q]] < 0:
				remap[idx[q]] = 0
		for v in verts.size():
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


func _build_collision() -> void:
	var body := StaticBody3D.new()
	body.name = "TerrainBody"
	body.set_meta("terrain_generated", true)
	add_child(body)
	var shape := HeightMapShape3D.new()
	shape.map_width = data.width
	shape.map_depth = data.depth
	var hs := data.heights.duplicate()
	var inv := 1.0 / data.spacing
	for k in hs.size():
		hs[k] *= inv
	shape.map_data = hs
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.scale = Vector3.ONE * data.spacing
	cs.position = Vector3(data.origin.x + (data.width - 1) * data.spacing * 0.5, 0.0,
		data.origin.y + (data.depth - 1) * data.spacing * 0.5)
	body.add_child(cs)
	_body_rids.append(body.get_rid())


static func _hash(i: int, j: int, s: int) -> float:
	var h := hash(Vector3i(i * 73856093, j * 19349663, s * 83492791))
	return float(posmod(h, 10007)) / 10007.0
