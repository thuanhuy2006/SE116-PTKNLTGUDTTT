class_name RootStep
extends AnimatableBody3D

## Bệ rễ hẻm vực: trồi lên khi công tắc `source` bật, còn đứng thêm `linger` giây sau khi công tắc tắt
## rồi rút xuống đáy vực (ai đứng trên thì rơi theo). Đặt node ở đúng vị trí mặt bệ KHI ĐÃ TRỒI.
## Sắp tụt thì bệ rung để báo trước.

@export var source: NodePath
## Độ sâu bệ rút xuống (đủ sâu để chìm dưới vùng rơi KillZone)
@export var rise_height := 8.5
@export var rise_speed := 17.0
@export var sink_speed := 9.0
@export var linger := 3.0
## Số hiện trên bệ (khớp với số trên đá cộng hưởng); 0 = không hiện số
@export var number := 1

var _top_y := 0.0
var _src: Node
var _off_time := INF
var _visual: Node3D


func _ready() -> void:
	sync_to_physics = true
	_top_y = position.y
	position.y = _top_y - rise_height
	_src = get_node_or_null(source)
	_visual = get_node_or_null("Visual")
	var lbl := get_node_or_null("Visual/Number") as Label3D
	if lbl:
		lbl.text = str(number)
		lbl.visible = number > 0


func is_up() -> bool:
	return position.y > _top_y - 0.05


func _physics_process(delta: float) -> void:
	var on: bool = _src != null and bool(_src.get("is_on"))
	if on:
		_off_time = 0.0
	else:
		_off_time += delta
	var up := on or _off_time < linger
	var target := _top_y if up else _top_y - rise_height
	position.y = move_toward(position.y, target, (rise_speed if up else sink_speed) * delta)
	# Rung báo trước 0,6 giây cuối
	if _visual:
		var shaking := up and not on and _off_time > linger - 0.6
		_visual.position.x = sin(_off_time * 60.0) * 0.06 if shaking else 0.0
