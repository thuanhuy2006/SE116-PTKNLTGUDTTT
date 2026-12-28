class_name SandLookout
extends Area3D

## Chỗ ngắm cảnh (đỉnh vách khu 3): Foxy bước vào thì camera lùi xa, ra thì trở lại. `size` = hộp vùng, tâm ở gốc node.

@export var size := Vector3(16, 6, 12)
@export var zoom := 1.4

var _on := false


func _ready() -> void:
	collision_layer = 0
	collision_mask = 1 | 2
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	cs.shape = b
	add_child(cs)


## Hỏi mỗi bước chứ không nghe tín hiệu: Foxy có thể được lốc thả xuống ngay trong vùng, lúc đó camera còn bận
func _physics_process(_delta: float) -> void:
	if SandTravel.busy:
		return
	var f: Foxy3D = null
	for b in get_overlapping_bodies():
		if b is Foxy3D:
			f = b
	if (f != null) == _on:
		return
	_on = f != null
	if f == null:
		f = SandTravel.foxy_of(get_tree())
	if f != null:
		f.set_camera_zoom(zoom if _on else 1.0, 1.4 if _on else 0.8)
