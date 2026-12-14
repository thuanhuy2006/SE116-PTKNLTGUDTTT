extends RefCounted
## Kiểm tra một chỗ có "ở xa" không: xa cả Foxy lẫn chỗ camera đang nhìn (camera lia tới cổng / phao… thì chỗ đó
## không còn xa). Dùng để cập nhật thưa (mỗi vài bước, cộng dồn thời gian) các vật tự chạy mỗi bước vật lý mà
## người chơi không thấy – mỗi bước vật lý trên web điện thoại đắt gấp ~15–20 lần máy tính.
## Dùng: `const FarCheck := preload("res://components/perf/far_check.gd")` rồi `FarCheck.is_far(self, tâm, bán_kính)`.


## `center` cách Foxy và cách điểm camera nhìn xuống (ngang độ cao `center`) quá `radius` (m, đo trên mặt phẳng XZ).
## Không có Foxy (chưa vào màn, đang chuyển màn) → không xa (cập nhật như thường).
static func is_far(node: Node, center: Vector3, radius: float) -> bool:
	if node == null or not node.is_inside_tree():
		return false
	var pl := node.get_tree().get_first_node_in_group(&"player") as Node3D
	if pl == null or not pl.is_inside_tree():
		return false
	var r2 := radius * radius
	if _dist2(pl.global_position, center) <= r2:
		return false
	var cam := node.get_viewport().get_camera_3d()
	if cam == null:
		return true
	var cp := cam.global_position
	var fwd := -cam.global_transform.basis.z
	var look := cp
	if fwd.y < -0.05:
		look = cp + fwd * ((center.y - cp.y) / fwd.y)
	return _dist2(look, center) > r2 and _dist2(cp, center) > r2


static func _dist2(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length_squared()
