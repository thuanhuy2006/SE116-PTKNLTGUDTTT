class_name DrainSet
extends Node3D

## Nhóm cửa xả của chảo bùn (đảo ②): các `DrainDebris` con. `is_on` khi thông hết – nguồn cho cần gạt hạ nước
## (`WaterLever.block_source`) và cho cửa ra. Đang ở vành chảo (Foxy trong `radius` m quanh node) thì HUD hiện
## "Cửa xả x / n" (group `challenge`). Thông cửa cuối → HUD báo, có thể hạ nước tiếp.

@export var radius := 26.0

var is_on := false
var running := false


func _ready() -> void:
	add_to_group("challenge")
	for d in _drains():
		d.cleared.connect(_on_cleared.bind(d))


func _drains() -> Array:
	return get_children().filter(func(c: Node) -> bool: return c is DrainDebris)


func count_open() -> int:
	return _drains().filter(func(d: DrainDebris) -> bool: return d.is_on).size()


func status_text() -> String:
	return "Cửa xả thông %d / %d" % [count_open(), _drains().size()]


## Lời báo khi cần gạt bị chặn
func blocked_text() -> String:
	return "Cửa xả còn tắc (%d / %d) – bắn bè rác chặn các cửa xả quanh vành chảo." % [count_open(), _drains().size()]


func _physics_process(_delta: float) -> void:
	var p := get_tree().get_first_node_in_group("player") as Node3D
	running = not is_on and p != null and Vector2(p.global_position.x - global_position.x, p.global_position.z - global_position.z).length() < radius


func _on_cleared(d: DrainDebris) -> void:
	var n := count_open()
	var total := _drains().size()
	if n >= total:
		is_on = true
		running = false
	if d.restored:
		return
	if is_on:
		get_tree().call_group("hud", "flash_message", "Thông đủ %d cửa xả – gạt cần ở trạm để xả cạn chảo bùn!" % total, 3.0)
	else:
		get_tree().call_group("hud", "flash_message", "Cửa xả thông %d / %d" % [n, total], 1.8)
