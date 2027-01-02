class_name ViewZone
extends Area3D

## Vùng chỉnh tầm nhìn (hố chạy lũ đảo ③): Foxy ở trong → camera chúc dốc thêm `tilt` độ (vách phía nam hố sâu không
## che Foxy – `Foxy3D.set_camera_tilt`) và rơi không mất máu (`no_fall_damage`, nhảy thẳng từ mép xuống đáy). Ra khỏi
## vùng thì trả lại như cũ. Hộp `size` tâm ở gốc node.

@export var size := Vector3(30, 20, 36)
@export var tilt := 16.0
@export var no_fall := true
## Camera lùi xa mấy lần (1 = giữ nguyên) – thềm Kim Tự Tháp map Sa mạc dùng để thấy cả mặt tiền
@export var zoom := 1.0

var _inside := false


func _ready() -> void:
	collision_layer = 0
	collision_mask = 1 | 2
	monitoring = true
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	add_child(cs)
	body_entered.connect(_on_enter)
	body_exited.connect(_on_exit)


func _on_enter(b: Node3D) -> void:
	if _inside or not b.is_in_group("player"):
		return
	_inside = true
	if b.has_method("set_camera_tilt"):
		b.call("set_camera_tilt", tilt, 0.9)
	if zoom != 1.0 and b.has_method("set_camera_zoom"):
		b.call("set_camera_zoom", zoom, 1.4)
	if no_fall and "no_fall_damage" in b:
		b.set("no_fall_damage", int(b.get("no_fall_damage")) + 1)


func _on_exit(b: Node3D) -> void:
	if not _inside or not b.is_in_group("player"):
		return
	_inside = false
	if b.has_method("set_camera_tilt"):
		b.call("set_camera_tilt", 0.0, 0.9)
	if zoom != 1.0 and b.has_method("set_camera_zoom"):
		b.call("set_camera_zoom", 1.0, 1.0)
	if no_fall and "no_fall_damage" in b:
		b.set("no_fall_damage", maxi(int(b.get("no_fall_damage")) - 1, 0))
