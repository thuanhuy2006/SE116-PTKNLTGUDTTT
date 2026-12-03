class_name DialogueTrigger
extends Area3D

## Vùng kích hoạt lời thoại đặt tay trong màn (ngoài các trigger khai báo trong data/dialogue/<map>.json).
## Foxy bước vào → DialogueManager.start(`dialogue_id`) (khung chặn hay lời nhắc tùy mục trong JSON).

@export var dialogue_id := ""
@export var radius := 4.0


func _ready() -> void:
	collision_layer = 0
	collision_mask = 0xFFFF
	monitorable = false
	if get_child_count() == 0:
		var cs := CollisionShape3D.new()
		var sh := SphereShape3D.new()
		sh.radius = radius
		cs.shape = sh
		add_child(cs)
	body_entered.connect(func(b: Node3D) -> void:
		if b.is_in_group(&"player") and dialogue_id != "":
			var dm := get_node_or_null("/root/DialogueManager")
			if dm:
				dm.call("start", dialogue_id))
