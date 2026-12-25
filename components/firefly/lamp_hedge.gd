class_name LampHedge
extends HedgeGate

## Bụi cây chắn đường tắt của nhánh sương P6 (map Rừng đêm): phía ngoài trông như bụi thường – KHÔNG dùng gai tím ở đây (người chơi mới vào
## thấy tường gai tưởng là đích, lạc hướng). `lamp` sáng thì bụi rẽ xuống đất.

@export var lamp: NodePath


func _ready() -> void:
	super()
	var l := get_node_or_null(lamp)
	if l == null:
		return
	if l.get("is_on"):
		_set_open(true, true)
	else:
		l.connect("lit_up", func() -> void: open(false))
