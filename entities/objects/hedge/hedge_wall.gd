@tool
class_name HedgeWall
extends StaticBody3D

## Tường bụi cây (model `assets/models/jungle/bushwall/bushwall.tscn` của nhóm, gốc ~10 × 2,5 × 4,6 m) có va chạm.
## Kéo dài / thu ngắn bằng `length`, `height`, `depth` – hình tự co giãn theo, hộp va chạm khớp hình.
## Gốc node ở tâm mặt đất; tường chạy theo trục X cục bộ. Dùng làm vách phía BẮC / ĐÔNG / TÂY của đấu trường
## (tường cao ở phía nam sẽ che Foxy – phía nam dùng `height` ≤ 2 m hoặc cây bụi).

const MODEL := preload("res://assets/models/jungle/bushwall/bushwall.tscn")
## Kích thước model gốc (đo từ Bush.glb trong bushwall.tscn)
const MODEL_SIZE := Vector3(9.97, 5.03, 2.5)
const MODEL_BOTTOM := -0.42

@export var length := 10.0:
	set(v):
		length = v
		_refresh()
@export var height := 4.0:
	set(v):
		height = v
		_refresh()
@export var depth := 2.2:
	set(v):
		depth = v
		_refresh()

var _vis: Node3D
var _shape: CollisionShape3D


func _ready() -> void:
	_refresh()


func _refresh() -> void:
	if not is_inside_tree():
		return
	if _vis == null:
		_vis = MODEL.instantiate()
		_vis.name = "Visual"
		add_child(_vis)
	if _shape == null:
		_shape = CollisionShape3D.new()
		_shape.name = "Shape"
		_shape.shape = BoxShape3D.new()
		add_child(_shape)
	var k := Vector3(length / MODEL_SIZE.x, height / MODEL_SIZE.y, depth / MODEL_SIZE.z)
	_vis.scale = k
	_vis.position.y = -MODEL_BOTTOM * k.y
	(_shape.shape as BoxShape3D).size = Vector3(length, height + 1.0, depth * 0.85)
	_shape.position.y = (height + 1.0) / 2.0
