extends RefCounted

## Đèn điểm chỉ chiếu lên vật đã ĐÁNH DẤU (sàn, đồ đạc của phòng, Foxy, Boss, thân quái) – không chiếu lên hiệu ứng. Renderer
## Compatibility có biến thể shader riêng cho "vật có đèn điểm gần", kể cả vật liệu unshaded: hiệu ứng nào lọt vào tầm một đèn
## cũng phải biên dịch thêm một bản (50–170 ms trên Chrome) dù nhìn không khác gì.
## - Node gốc của màn gọi `join(self)` trong `_enter_tree`, `leave(self)` trong `_exit_tree` (`Level.flash_lights_marked` làm sẵn).
## - Đèn có mặt lúc nạp màn (đuốc, dung nham) chiếu lớp PLACED; đèn sinh ra sau đó (chớp của chiêu) chiếu lớp LAYER. Đèn
##   SettingsManager đã tắt hẳn (mask 0, điện thoại) thì để yên.
## - `mark(vật)` / `mark_under(node)`: nhận cả hai loại đèn; `mark(vật, LAYER)`: chỉ nhận chớp (sàn phòng Hỏa Long – đèn dung
##   nham nằm dưới sàn, mặt trên không nhận được gì mà mỗi điểm ảnh vẫn phải tính).

const LAYER := 1 << 19   # lớp vẽ 20
const PLACED := 1 << 18   # lớp vẽ 19
const GROUP := &"flash_light_marked"
## Đèn đặt sẵn phủ cả sân đánh và luôn trong tầm bật của camera (DistanceCuller tắt đèn xa > 50 m) – vật nằm trong tầm nó
## không bao giờ cần biến thể "không đèn" → ShaderWarmup vẽ một bản thay vì hai (`Level.steady_lights`)
const STEADY_GROUP := &"flash_light_steady"


static func join(level: Node) -> void:
	level.add_to_group(GROUP)
	if not level.get_tree().node_added.is_connected(_on_node_added):
		level.get_tree().node_added.connect(_on_node_added)


static func leave(level: Node) -> void:
	if level.get_tree().node_added.is_connected(_on_node_added):
		level.get_tree().node_added.disconnect(_on_node_added)


static func _on_node_added(n: Node) -> void:
	if (n is OmniLight3D or n is SpotLight3D) and (n as Light3D).light_cull_mask != 0:
		var level := n.get_tree().get_first_node_in_group(GROUP)
		(n as Light3D).light_cull_mask = PLACED if level != null and not level.is_node_ready() else LAYER


static func mark(g: GeometryInstance3D, bits := LAYER | PLACED) -> void:
	g.layers = (g.layers & ~(LAYER | PLACED)) | bits


static func is_marked(g: GeometryInstance3D) -> bool:
	return (g.layers & (LAYER | PLACED)) != 0


## `skinned_only`: chỉ mesh có xương (thân nhân vật – bỏ vũ khí, hiệu ứng gắn kèm)
static func mark_under(node: Node, skinned_only := false, bits := LAYER | PLACED) -> void:
	var list := node.find_children("*", "GeometryInstance3D", true, false)
	if node is GeometryInstance3D:
		list.append(node)
	for g: GeometryInstance3D in list:
		if g is CPUParticles3D or g is GPUParticles3D or g is SpriteBase3D or g is Label3D:
			continue
		if skinned_only and not (g is MeshInstance3D and (g as MeshInstance3D).skin != null):
			continue
		if not _self_lit(g):
			mark(g, bits)


## Mọi vật liệu đều unshaded (tự phát sáng) → đèn chiếu vào không đổi gì, khỏi nhận
static func _self_lit(g: GeometryInstance3D) -> bool:
	var mats: Array[Material] = []
	if g.material_override != null:
		mats.append(g.material_override)
	elif g is MeshInstance3D and (g as MeshInstance3D).mesh != null:
		for i in (g as MeshInstance3D).mesh.get_surface_count():
			mats.append((g as MeshInstance3D).get_active_material(i))
	elif g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh != null and (g as MultiMeshInstance3D).multimesh.mesh != null:
		var mesh := (g as MultiMeshInstance3D).multimesh.mesh
		for i in mesh.get_surface_count():
			mats.append(mesh.surface_get_material(i))
	if mats.is_empty():
		return false
	for m in mats:
		if m is BaseMaterial3D:
			if (m as BaseMaterial3D).shading_mode != BaseMaterial3D.SHADING_MODE_UNSHADED:
				return false
		elif not (m is ShaderMaterial and (m as ShaderMaterial).shader != null and (m as ShaderMaterial).shader.code.contains("unshaded")):
			return false
	return true
