extends RefCounted

## Đèn chớp của chiêu ở sân Vô Tận chỉ chiếu lên vật đã ĐÁNH DẤU (sàn, Foxy, thân quái). Renderer Compatibility có biến thể
## shader riêng cho "vật có đèn điểm gần", kể cả vật liệu unshaded: hiệu ứng nào lọt vào tầm một đèn chớp cũng phải biên dịch
## thêm một bản (50–170 ms trên Chrome) dù nhìn không khác gì – vẽ trước hết thì màn tải dài thêm ~6 s.
## - Node gốc của màn gọi `join(self)` trong `_enter_tree`, `leave(self)` trong `_exit_tree`: ở giữa, mọi đèn điểm vào cây đều
##   nhận `light_cull_mask` = LAYER (đèn SettingsManager đã tắt hẳn – mask 0, điện thoại – thì để yên).
## - Vật cần sáng lên: `mark(vật)` / `mark_under(node)` (thêm lớp vẽ, giữ lớp cũ – camera thấy như thường).
## Chỉ dùng cho màn KHÔNG đặt sẵn đèn điểm.

const LAYER := 1 << 19   # lớp vẽ 20
const GROUP := &"flash_light_marked"


static func join(level: Node) -> void:
	level.add_to_group(GROUP)
	if not level.get_tree().node_added.is_connected(_on_node_added):
		level.get_tree().node_added.connect(_on_node_added)


static func leave(level: Node) -> void:
	if level.get_tree().node_added.is_connected(_on_node_added):
		level.get_tree().node_added.disconnect(_on_node_added)


static func _on_node_added(n: Node) -> void:
	if (n is OmniLight3D or n is SpotLight3D) and (n as Light3D).light_cull_mask != 0:
		(n as Light3D).light_cull_mask = LAYER


static func mark(g: GeometryInstance3D) -> void:
	g.layers |= LAYER


static func is_marked(g: GeometryInstance3D) -> bool:
	return (g.layers & LAYER) != 0


## `skinned_only`: chỉ mesh có xương (thân nhân vật – bỏ vũ khí, hiệu ứng gắn kèm)
static func mark_under(node: Node, skinned_only := false) -> void:
	for g: GeometryInstance3D in node.find_children("*", "GeometryInstance3D", true, false):
		if g is CPUParticles3D or g is GPUParticles3D:
			continue
		if not skinned_only or (g is MeshInstance3D and (g as MeshInstance3D).skin != null):
			mark(g)
