class_name SwampLakeMap
extends Node3D

## Bản đồ HỒ của map Đầm lầy: mỗi ô `cell` m mang số hồ (0, 1, 2… – 255 = không thuộc hồ nào). Mỗi hồ có mực nước
## riêng (một `SwampWaterLevel` – `controllers[id]`). Vật nổi không gán `ctrl`, lưới an toàn chết đuối, nước dâng / rút
## đều tra hồ theo vị trí. Group `swamp_lake_map`.

@export var origin := Vector2.ZERO
@export var cell := 2.0
@export var width := 0
@export var depth := 0
@export var ids := PackedByteArray()
@export var controllers: Array[NodePath] = []


func _ready() -> void:
	add_to_group("swamp_lake_map")


static func find(tree: SceneTree) -> SwampLakeMap:
	return tree.get_first_node_in_group("swamp_lake_map") as SwampLakeMap if tree else null


func lake_at(x: float, z: float) -> int:
	var i := int(floor((x - origin.x) / cell))
	var j := int(floor((z - origin.y) / cell))
	if i < 0 or j < 0 or i >= width or j >= depth:
		return 255
	return ids[j * width + i]


## Bộ điều khiển mực nước của hồ chứa điểm `p` (null nếu không thuộc hồ nào)
func ctrl_at(p: Vector3) -> Node:
	var id := lake_at(p.x, p.z)
	if id >= controllers.size():
		return null
	return get_node_or_null(controllers[id])
