class_name LiftPlatform
extends AnimatableBody3D

## Bệ đá nâng: đi lên khi nguồn `source` bật, hạ xuống khi tắt.
## requires_rider: chỉ đi lên khi có Foxy (hoặc Echo) đứng trên bệ.

@export var source: NodePath
@export var rise_height := 6.0
@export var speed := 2.0
@export var requires_rider := true
## Tự nâng khi đứng lên bệ mà không cần nguồn kích hoạt riêng
@export var ride_without_source := false
## Kích thước mặt bệ (để kiểm tra có ai đứng trên)
@export var top_size := Vector2(2.0, 3.0)
@export var top_offset := 0.2

var _base_y := 0.0
var _src: Node


func _ready() -> void:
	sync_to_physics = true
	_base_y = position.y
	_src = get_node_or_null(source)


func _physics_process(delta: float) -> void:
	var on: bool = true if (ride_without_source and _src == null) else (_src != null and bool(_src.get("is_on")))
	if on and requires_rider:
		on = _has_rider()
	var target := _base_y + (rise_height if on else 0.0)
	position.y = move_toward(position.y, target, speed * delta)


func _has_rider() -> bool:
	var top := global_position.y + top_offset
	for n in get_tree().get_nodes_in_group("player") + get_tree().get_nodes_in_group("echo"):
		var p: Vector3 = n.global_position
		if absf(p.x - global_position.x) < top_size.x / 2.0 + 0.3 \
				and absf(p.z - global_position.z) < top_size.y / 2.0 + 0.3 \
				and p.y > top - 0.3 and p.y < top + 0.6:
			return true
	return false
