extends SkeletonModifier3D
## Uốn đuôi Rồng Đỏ đè lên clip đang phát (đòn QUẬT ĐUÔI – model không có clip riêng). Chỉ chạy lúc `active`.
## `yaw` (rad): cong ngang cả đuôi, + = chóp đuôi lệch ngược chiều kim đồng hồ nhìn từ trên xuống. `drop` (0..1): hạ đuôi sát đất.
## `lift` (rad): vểnh đuôi lên. `points`: vị trí (thế giới) các đốt đuôi sau khi uốn – rồng dùng để tính trúng đòn.

const DROP_ANGLE := 0.33     # gốc đuôi chúc xuống, đốt 5 duỗi ngang lại → nửa ngoài nằm cách đất ~0,7 m

var yaw := 0.0
var drop := 0.0
var lift := 0.0
var points := PackedVector3Array()
var _bones := PackedInt32Array()


func setup(sk: Skeleton3D) -> void:
	for i in range(1, 15):
		_bones.append(sk.find_bone("tail%d" % i))
	_bones.append(sk.find_bone("tail14_end"))


func _process_modification_with_delta(_delta: float) -> void:
	var sk := get_skeleton()
	if sk == null or _bones.has(-1):
		return
	points.resize(_bones.size())
	var n := _bones.size() - 1
	for k in _bones.size():
		var b := _bones[k]
		if k < n:
			# trục xương: x = ngang, z = chúc xuống đất → quay quanh −z là quay ngang, quanh x là ngẩng / chúc
			var pitch := -lift / n
			if k == 0:
				pitch += DROP_ANGLE * drop
			elif k == 4:
				pitch -= DROP_ANGLE * drop
			var q := Quaternion(Vector3.BACK, -yaw / n) * Quaternion(Vector3.RIGHT, pitch)
			sk.set_bone_pose_rotation(b, sk.get_bone_pose_rotation(b) * q)
		points[k] = sk.global_transform * sk.get_bone_global_pose(b).origin
