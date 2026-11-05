class_name ShootableBell
extends Bell

## Chuông treo bên kia vực (khu ẩn H2): chỉ rung khi Súng bắn trúng (`on_shot`). Chém tới được cũng không rung
## (chuông bọc mây – phải bắn). Dùng chung BellPuzzle như chuông thường.


func on_tail_hit(_from: Vector3, _from_echo: bool) -> void:
	get_tree().call_group("hud", "flash_message", "Chuông quá xa – cần Súng để bắn.", 1.5)


func on_shot(from: Vector3) -> void:
	super.on_tail_hit(from, false)
