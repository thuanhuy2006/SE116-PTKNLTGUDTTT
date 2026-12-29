extends RefCounted

## Phần map Núi mà camera có thể đưa vào khung hình: Foxy đứng / nhảy / rơi ở mọi chỗ tới được + các cảnh cắt (3 Ấn).
## MountainBuilder dùng để xóa địa hình, cây, đá không bao giờ lên hình. Chỉ xét khung nhìn, KHÔNG xét vật che (vách bị che
## vẫn giữ – CameraOcclusionController làm mờ vách là thấy phía sau), nên xóa xong không thể lộ lỗ.

## Camera3D của Foxy3D (foxy_3d.tscn): vị trí so với Foxy, góc chúc, FOV
const CAM := Vector3(0.0, 16.2, 12.9)
const CAM_PITCH := 50.0
const CAM_FOV := 40.0
## Màn hình rộng nhất còn được đảm bảo (21:9) và phần dư quanh khung hình (rung camera)
const ASPECT := 2.4
const MARGIN := 1.05
## Foxy nhảy cao hơn chỗ đứng / rơi xuống nước, dung nham, hố sương sâu hơn mép chừng này thì màn đã tối
const JUMP := 3.8
const FALL := 6.0
## Gộp chỗ đứng theo ô vuông (m)
const BUCKET := 3.0

## Mỗi chỗ đặt camera = 4 mặt khung nhìn: pháp tuyến (chung theo hướng nhìn) và mức nhỏ nhất của n · camera
var _normals: Array[PackedVector3Array] = []
var _levels: Array[PackedFloat32Array] = []   # 4 số / chỗ đặt camera, cùng thứ tự `_normals`


## `air`: ô → độ cao lớn nhất Foxy có thể bay ngang qua ô đó (MountainBuilder._air_y); `falls`: ô rơi xuống là về checkpoint
func add_play_area(air: Dictionary, falls: Dictionary, floor_y: PackedFloat32Array, width: int, origin: Vector2, spacing: float) -> void:
	var boxes := {}
	for k: int in air:
		var x := origin.x + (k % width) * spacing
		var z := origin.y + (k / width) * spacing
		var hi: float = air[k]
		var lo := minf(floor_y[k], hi)
		if falls.has(k):
			lo = maxf(lo, hi - FALL)
		var b := Vector2i(floori(x / BUCKET), floori(z / BUCKET))
		var r: Vector2 = boxes.get(b, Vector2(INF, -INF))
		boxes[b] = Vector2(minf(r.x, lo), maxf(r.y, hi))
	add_boxes(boxes)


## `boxes`: ô vuông cạnh `cell` m (Vector2i) → (thấp nhất, cao nhất) chỗ Foxy đứng. `zoom`: camera lùi xa mấy lần (`Foxy3D.set_camera_zoom`)
func add_boxes(boxes: Dictionary, zoom := 1.0, jump := JUMP, cell := BUCKET) -> void:
	var normals := _planes(Basis(Vector3.RIGHT, deg_to_rad(-CAM_PITCH)), CAM_FOV)
	var levels := PackedFloat32Array()
	for b: Vector2i in boxes:
		var r: Vector2 = boxes[b]
		var lo := Vector3(b.x * cell, r.x, b.y * cell) + CAM * zoom
		var hi := Vector3((b.x + 1) * cell, r.y + jump, (b.y + 1) * cell) + CAM * zoom
		for n in normals:
			levels.append(-_max_dot(-n, lo, hi))
	_normals.append(normals)
	_levels.append(levels)


## Camera cố định của cảnh cắt
func add_shot(from: Vector3, look: Vector3, fov: float) -> void:
	var normals := _planes(Basis.looking_at(look - from), fov)
	var levels := PackedFloat32Array()
	for n in normals:
		levels.append(n.dot(from))
	_normals.append(normals)
	_levels.append(levels)


## Hộp lo..hi có thể lọt vào khung hình không
func sees(lo: Vector3, hi: Vector3) -> bool:
	for s in _normals.size():
		var ns := _normals[s]
		var a := _max_dot(ns[0], lo, hi)
		var b := _max_dot(ns[1], lo, hi)
		var c := _max_dot(ns[2], lo, hi)
		var d := _max_dot(ns[3], lo, hi)
		var lv := _levels[s]
		for i in range(0, lv.size(), 4):
			if a >= lv[i] and b >= lv[i + 1] and c >= lv[i + 2] and d >= lv[i + 3]:
				return true
	return false


## Ở cột thẳng đứng (x, z): độ cao lên hình cao nhất nằm dưới `y` và thấp nhất nằm trên `y` (không có = -INF / INF);
## chính `y` lên hình được thì cả hai bằng `y`.
func span_around(x: float, z: float, y: float) -> Vector2:
	var out := Vector2(-INF, INF)
	for s in _normals.size():
		var ns := _normals[s]
		var lv := _levels[s]
		for i in range(0, lv.size(), 4):
			var lo := -INF
			var hi := INF
			for q in 4:
				var n := ns[q]
				var at := (lv[i + q] - n.x * x - n.z * z) / n.y
				if n.y < 0.0:
					hi = minf(hi, at)
				else:
					lo = maxf(lo, at)
			if lo > hi:
				continue
			if hi < y:
				out.x = maxf(out.x, hi)
			elif lo > y:
				out.y = minf(out.y, lo)
			else:
				return Vector2(y, y)
	return out


## Bản chỉ gồm các chỗ đặt camera có thể thấy hộp lo..hi (null = không chỗ nào): xét nhiều vật nhỏ trong hộp đó cho nhanh
func narrowed(lo: Vector3, hi: Vector3) -> RefCounted:
	var out: RefCounted = null
	for s in _normals.size():
		var ns := _normals[s]
		var lv := _levels[s]
		var found := PackedFloat32Array()
		for i in range(0, lv.size(), 4):
			var ok := true
			for q in 4:
				if _max_dot(ns[q], lo, hi) < lv[i + q]:
					ok = false
					break
			if ok:
				found.append_array(lv.slice(i, i + 4))
		if found.is_empty():
			continue
		if out == null:
			out = get_script().new()
		out._normals.append(ns)
		out._levels.append(found)
	return out


## Pháp tuyến (hướng vào trong) của 4 mặt trên, dưới, trái, phải. Giao của chúng nằm hẳn phía trước camera.
func _planes(basis: Basis, fov: float) -> PackedVector3Array:
	var f := -basis.z
	var tv := tan(deg_to_rad(fov * 0.5)) * MARGIN
	var th := tv * ASPECT
	return PackedVector3Array([f * tv - basis.y, f * tv + basis.y, f * th + basis.x, f * th - basis.x])


static func _max_dot(n: Vector3, lo: Vector3, hi: Vector3) -> float:
	return (n.x * hi.x if n.x > 0.0 else n.x * lo.x) + (n.y * hi.y if n.y > 0.0 else n.y * lo.y) \
		+ (n.z * hi.z if n.z > 0.0 else n.z * lo.z)
