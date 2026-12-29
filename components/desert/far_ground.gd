extends Node

## Nền xa của map Sa mạc (địa hình lưới thưa, chỉ để lót): chỉ hiện khi camera lùi xa hơn bình thường (chiêu R của Quạt, vọt khỏi giếng).
## Camera thường không bao giờ thấy nó nên ẩn đi cho đỡ lượt vẽ.

const NEAR := 1.05

@export var ground: NodePath


func _process(_delta: float) -> void:
	var g := get_node_or_null(ground) as Node3D
	if g == null:
		return
	var f := SandTravel.foxy_of(get_tree())
	if f == null or f._cam_base == Vector3.INF:        # camera chưa đổi lần nào
		g.visible = false
		return
	var cam := f.camera_pivot.get_node_or_null("Camera3D") as Camera3D
	g.visible = f.get_camera_zoom() > NEAR or cam != null and cam.position.length() > f._cam_base.length() * NEAR
