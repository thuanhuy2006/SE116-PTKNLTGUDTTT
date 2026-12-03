class_name DistanceCuller
extends Node

## Tối ưu theo khoảng cách (chỉ lúc chơi, không lưu vào scene). Level tự thêm node này khi vào màn.
## - Mesh nhỏ/vừa: đặt `visibility_range_end` theo kích thước → ở xa thì GPU không vẽ (kể cả bóng đổ).
## - OmniLight3D / SpotLight3D: bật `distance_fade` → đèn ở xa mờ dần rồi tắt.
## - CPUParticles3D / GPUParticles3D (lặp lại, không one-shot): ở xa thì không vẽ + dừng cập nhật (process_mode).
## Áp dụng cho cả node sinh ra sau (đuốc, rương, quái…). Bỏ qua node đã tự đặt khoảng cách, node trong nhóm
## "no_distance_cull", và mọi thứ gắn trên Foxy.

const GROUP_SKIP := &"no_distance_cull"
## [cạnh lớn nhất (m), khoảng cách ẩn (m)] – vật lớn hơn mục cuối thì luôn vẽ (địa hình, nước, nhà lớn…)
const MESH_RANGES := [[1.5, 45.0], [4.0, 70.0], [10.0, 110.0], [24.0, 160.0]]
const MESH_MARGIN := 6.0
const LIGHT_FADE_BEGIN := 38.0
const LIGHT_FADE_LENGTH := 12.0
const PARTICLE_RANGE := 45.0
const PARTICLE_HYST := 5.0
const TICK := 0.25

@export var enabled := true

var _particles: Array[GeometryInstance3D] = []
var _hidden: Dictionary = {}   # particle -> true (đang bị ẩn vì ở xa)
var _t := 0.0
var _root: Node


func _ready() -> void:
	_root = get_parent()
	if not enabled or _root == null:
		return
	_scan(_root)
	get_tree().node_added.connect(_on_node_added)


func _exit_tree() -> void:
	if get_tree() and get_tree().node_added.is_connected(_on_node_added):
		get_tree().node_added.disconnect(_on_node_added)


func _on_node_added(n: Node) -> void:
	if n is GeometryInstance3D or n is Light3D:
		_apply.call_deferred(n)   # đợi node gán mesh / vị trí xong


func _scan(n: Node) -> void:
	for c in n.find_children("*", "VisualInstance3D", true, false):
		_apply(c)


func _skip(n: Node) -> bool:
	if not is_instance_valid(n) or not n.is_inside_tree() or not _root.is_ancestor_of(n):
		return true
	var cur := n
	while cur != null and cur != _root:
		if cur.is_in_group(GROUP_SKIP) or cur.is_in_group(&"player"):
			return true
		cur = cur.get_parent()
	return false


func _apply(n: Node) -> void:
	if _skip(n):
		return
	if n is CPUParticles3D or n is GPUParticles3D:
		var one_shot := bool(n.get("one_shot"))
		if not one_shot and not _particles.has(n):
			_particles.append(n)
			var gp := n as GeometryInstance3D
			if gp.visibility_range_end <= 0.0:
				gp.visibility_range_end = PARTICLE_RANGE + PARTICLE_HYST
				gp.visibility_range_end_margin = MESH_MARGIN
		return
	if n is OmniLight3D or n is SpotLight3D:
		var l := n as Light3D
		if not l.distance_fade_enabled:
			l.distance_fade_enabled = true
			l.distance_fade_begin = LIGHT_FADE_BEGIN
			l.distance_fade_length = LIGHT_FADE_LENGTH
			l.distance_fade_shadow = LIGHT_FADE_BEGIN * 0.6
		return
	if n is GeometryInstance3D:
		var g := n as GeometryInstance3D
		if g.visibility_range_end > 0.0 or g.visibility_range_begin > 0.0:
			return
		var aabb := g.get_aabb()
		var s := g.global_basis.get_scale().abs()
		var big := maxf(aabb.size.x * s.x, maxf(aabb.size.y * s.y, aabb.size.z * s.z))
		if big <= 0.0:
			return
		for r in MESH_RANGES:
			if big <= float(r[0]):
				g.visibility_range_end = float(r[1])
				g.visibility_range_end_margin = MESH_MARGIN
				g.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
				return


func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0 or _particles.is_empty():
		return
	_t = TICK
	var p := get_tree().get_first_node_in_group(&"player") as Node3D
	var cam := get_viewport().get_camera_3d()
	# Đo từ điểm camera đang nhìn (lia camera tới chỗ xa thì hạt ở đó chạy lại)
	var ref: Vector3
	if cam != null:
		ref = cam.global_position + (-cam.global_basis.z) * 12.0
	elif p != null:
		ref = p.global_position
	else:
		return
	for i in range(_particles.size() - 1, -1, -1):
		var part := _particles[i]
		if not is_instance_valid(part):
			_particles.remove_at(i)
			_hidden.erase(part)
			continue
		var d := part.global_position.distance_to(ref)
		var far := _hidden.has(part)
		if not far and d > PARTICLE_RANGE + PARTICLE_HYST:
			_hidden[part] = part.process_mode
			part.process_mode = Node.PROCESS_MODE_DISABLED
		elif far and d < PARTICLE_RANGE:
			part.process_mode = _hidden[part]
			_hidden.erase(part)
