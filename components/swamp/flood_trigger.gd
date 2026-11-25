class_name FloodTrigger
extends Area3D

## Lũ dâng (Đảo Tổ): cổng 3 ấn `gate` đã mở, Foxy bước qua vùng này khi nước Thấp → nước tự dâng lên Cao trong
## `rise_time` giây – leo các bậc lên đỉnh đảo trước khi nước đuổi kịp. Nước lại Thấp thì kích hoạt lại được.

@export var ctrl: NodePath
@export var gate: NodePath
@export var size := Vector3(8, 4, 3)
@export var rise_time := 26.0

var fired := 0


func _ready() -> void:
	collision_layer = 0
	collision_mask = 1 | 2
	monitorable = false
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	cs.shape = b
	cs.position.y = size.y * 0.5
	add_child(cs)
	body_entered.connect(_on_body)


func _on_body(b: Node3D) -> void:
	if not b.is_in_group("player"):
		return
	var g := get_node_or_null(gate)
	var c := get_node_or_null(ctrl)
	if c == null or (g and not bool(g.get("is_open"))):
		return
	if int(c.get("index")) != 0 or bool(c.get("moving")):
		return
	if c.call("set_level", (c.get("levels") as Array).size() - 1, rise_time):
		fired += 1
		get_tree().call_group("hud", "flash_message", "LŨ DÂNG! Leo lên đỉnh Đảo Tổ!", 3.0)
