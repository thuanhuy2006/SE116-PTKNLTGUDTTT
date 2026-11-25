extends Area3D

## Vùng nhận đạn của lá sen tự do (`FloatingProp.pushable`): đạn Súng trúng → đẩy lá (cha) theo hướng bắn.
## Tách riêng để các vật nổi khác không có `on_shot` (đạn đi xuyên bè / gỗ như cũ).


func on_shot(impact: Vector3) -> void:
	get_parent().call("push_from_shot", impact)
