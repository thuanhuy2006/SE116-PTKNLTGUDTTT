class_name WeaponHolder
extends Node3D

## Điểm cầm vũ khí, là con của BoneAttachment3D bám theo xương `WeaponHolder` của model.
## Xương `WeaponHolder` trong `Foxy.glb` đã định sẵn hướng cầm:
## - +Y: hướng lưỡi vũ khí chĩa ra khỏi nắm tay.
## - ±X: mặt phẳng lưỡi kiếm (cạnh sắc dẫn đầu khi chém).
## Mỗi vũ khí là con của node này và tự đặt transform cục bộ sao cho chuôi nằm đúng nắm tay.
## Muốn chỉnh kiếm trong tay: chỉnh transform của WeaponHolder (cho mọi vũ khí) hoặc của chính vũ khí.

signal weapon_changed(weapon: Node3D)


## Vũ khí đang cầm (con Node3D đầu tiên), null nếu tay không
## (Có nhiều vũ khí cất sẵn thì chỉ vũ khí đang hiện mới tính là đang cầm.)
func get_weapon() -> Node3D:
	for child in get_children():
		if child is Node3D and not child.is_queued_for_deletion() and (child as Node3D).visible:
			return child
	return null


## Thêm một vũ khí vào tay nhưng cất đi (ẩn), để đổi qua lại bằng `switch_to()` mà không phải tạo lại.
## Nếu đã có con tên `weapon_name` thì trả về node đó.
func add_stored(weapon_name: StringName, weapon_scene: PackedScene, local_transform: Transform3D = Transform3D.IDENTITY) -> Node3D:
	var existing := get_node_or_null(NodePath(weapon_name)) as Node3D
	if existing != null:
		return existing
	if weapon_scene == null:
		return null
	var weapon := weapon_scene.instantiate() as Node3D
	if weapon == null:
		push_error("WeaponHolder: scene vũ khí phải có node gốc là Node3D")
		return null
	weapon.name = weapon_name
	weapon.transform = local_transform
	weapon.visible = false
	add_child(weapon)
	return weapon


## Chỉ hiện vũ khí con tên `weapon_name`, ẩn các vũ khí khác. Trả về vũ khí đó (null nếu không có).
func switch_to(weapon_name: StringName) -> Node3D:
	var target := get_node_or_null(NodePath(weapon_name)) as Node3D
	if target == null:
		return null
	for child in get_children():
		if child is Node3D:
			(child as Node3D).visible = child == target
	weapon_changed.emit(target)
	return target


## Thay vũ khí: bỏ vũ khí cũ, tạo vũ khí mới từ `weapon_scene` với transform cục bộ `local_transform`.
## Truyền null để tay không.
func equip(weapon_scene: PackedScene, local_transform: Transform3D = Transform3D.IDENTITY) -> Node3D:
	unequip()
	if weapon_scene == null:
		weapon_changed.emit(null)
		return null
	var weapon := weapon_scene.instantiate() as Node3D
	if weapon == null:
		push_error("WeaponHolder: scene vũ khí phải có node gốc là Node3D")
		return null
	weapon.transform = local_transform
	add_child(weapon)
	weapon_changed.emit(weapon)
	return weapon


func unequip() -> void:
	for child in get_children():
		if child is Node3D:
			remove_child(child)
			child.queue_free()
