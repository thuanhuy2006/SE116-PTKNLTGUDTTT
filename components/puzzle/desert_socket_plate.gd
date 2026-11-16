class_name DesertSocketPlate
extends Area3D

## Ổ cắm khối đá sa mạc (Area 3 Terrace 1):
## - Yêu cầu khối đá có đúng chiều cao (required_height_cells: 1 cho 2.0m, 2 cho 4.0m).
## - Thỏa mãn (is_satisfied() -> true) khi khối khớp chiều cao dừng trượt trong bán kính max_horizontal_dist (<= 0.65m).
## - Khi bản thân và tất cả sibling_sockets đều thỏa mãn -> tự động mở linked_gate (RootGate).
## - Cung cấp biến `is_on` để tương thích trực tiếp với hệ thống kiểm tra điều kiện của RootGate.

signal state_changed(occupied: bool)

const _KIT := preload("res://entities/objects/desert/low_poly_kit.gd")
const GLB_1CELL_PATH := "res://assets/models/puzzles/desert/desert_socket_plate_1cell.glb"
const GLB_2CELL_PATH := "res://assets/models/puzzles/desert/desert_socket_plate_2cell.glb"

@export var required_height_cells: int = 1:
	set(val):
		required_height_cells = clampi(val, 1, 2)
		if is_inside_tree():
			_build_visuals()

@export var linked_gate: NodePath
@export var sibling_sockets: Array[NodePath] = []
@export var max_horizontal_dist: float = 0.65

var is_on: bool = false
var _active_glow_mesh: MeshInstance3D
var _active_glow_mesh_inner: MeshInstance3D
var _rune_materials: Array[StandardMaterial3D] = []


func _ready() -> void:
	if not is_in_group(&"desert_socket_plate"):
		add_to_group(&"desert_socket_plate")

	collision_layer = 0
	collision_mask = 1

	_ensure_collision_shape()
	_build_visuals()
	evaluate_socket()


func _physics_process(_delta: float) -> void:
	evaluate_socket()


## Đảm bảo có CollisionShape3D để nhận diện vật thể
func _ensure_collision_shape() -> void:
	var col := get_node_or_null("CollisionShape3D") as CollisionShape3D
	if col == null:
		col = CollisionShape3D.new()
		col.name = "CollisionShape3D"
		add_child(col)

	var box: BoxShape3D
	if col.shape is BoxShape3D:
		box = col.shape as BoxShape3D
	else:
		box = BoxShape3D.new()
		col.shape = box

	box.size = Vector3(1.8, 0.6, 1.8)
	col.position = Vector3(0.0, 0.3, 0.0)


## Dựng đồ họa ổ đá sa mạc (Ưu tiên mô hình 3D Blender GLB)
func _build_visuals() -> void:
	_active_glow_mesh = null
	_active_glow_mesh_inner = null
	_rune_materials.clear()

	var vis := get_node_or_null("Visuals") as Node3D
	if vis == null:
		vis = Node3D.new()
		vis.name = "Visuals"
		add_child(vis)
	else:
		for child in vis.get_children():
			child.queue_free()

	# 1. Thử nạp mô hình 3D chất lượng cao từ Blender (.glb)
	var glb_path := GLB_1CELL_PATH if required_height_cells == 1 else GLB_2CELL_PATH
	if ResourceLoader.exists(glb_path):
		var model_scene := load(glb_path) as PackedScene
		if model_scene:
			var instance := model_scene.instantiate()
			vis.add_child(instance)
			_collect_rune_materials(instance)
			_update_visual_state()
			return

	# 2. Fallback: Dựng đồ họa LowPolyKit dự phòng
	# Khung viền đá sa thạch âm sàn
	_KIT.add_mesh(vis, _KIT.box(Vector3(2.15, 0.12, 2.15), _KIT.C_ROCK_DARK, 0.02, 301), Vector3(0.0, 0.06, 0.0))
	# Lòng ổ đá sẫm màu
	_KIT.add_mesh(vis, _KIT.box(Vector3(1.85, 0.08, 1.85), _KIT.C_ROCK_DEEP, 0.01, 302), Vector3(0.0, 0.04, 0.0))

	# Vòng cổ tự phát sáng thể hiện loại ổ (1 vòng cho khối 1 ô, 2 vòng cho khối 2 ô)
	var rune_mat := _KIT.mat(_KIT.C_RUNE, true)
	if required_height_cells == 1:
		_active_glow_mesh = _KIT.add_mesh(vis, _KIT.box(Vector3(1.40, 0.02, 1.40), _KIT.C_RUNE, 0.0, 303), Vector3(0.0, 0.085, 0.0), Vector3.ZERO, rune_mat)
	else:
		_active_glow_mesh = _KIT.add_mesh(vis, _KIT.box(Vector3(1.50, 0.02, 1.50), _KIT.C_RUNE, 0.0, 304), Vector3(0.0, 0.085, 0.0), Vector3.ZERO, rune_mat)
		var gold_mat := _KIT.mat(_KIT.C_GOLD, true)
		_active_glow_mesh_inner = _KIT.add_mesh(vis, _KIT.box(Vector3(0.95, 0.02, 0.95), _KIT.C_GOLD, 0.0, 305), Vector3(0.0, 0.088, 0.0), Vector3.ZERO, gold_mat)

	_update_visual_state()


func _collect_rune_materials(root: Node) -> void:
	_rune_materials.clear()
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			if mi.mesh:
				for i in mi.mesh.get_surface_count():
					var mat := mi.mesh.surface_get_material(i)
					if mat is StandardMaterial3D and (mat.resource_name.contains("Runic") or mat.emission_enabled):
						var unique_mat := mat.duplicate() as StandardMaterial3D
						mi.set_surface_override_material(i, unique_mat)
						_rune_materials.append(unique_mat)
		for child in cur.get_children():
			stack.append(child)


## Cập nhật hiệu ứng phát sáng khi có khối đá đặt đúng vị trí
func _update_visual_state() -> void:
	for mat in _rune_materials:
		mat.emission_energy_multiplier = 4.5 if is_on else 0.5

	var energy: float = 3.5 if is_on else 1.0
	if _active_glow_mesh and _active_glow_mesh.material_override is ShaderMaterial:
		(_active_glow_mesh.material_override as ShaderMaterial).set_shader_parameter("emission_energy", energy)
	if _active_glow_mesh_inner and _active_glow_mesh_inner.material_override is ShaderMaterial:
		(_active_glow_mesh_inner.material_override as ShaderMaterial).set_shader_parameter("emission_energy", energy)


## Kiểm tra xem có khối đá nào thỏa mãn yêu cầu của ổ hay không
func is_satisfied() -> bool:
	if not is_inside_tree():
		return false

	var blocks := get_tree().get_nodes_in_group(&"desert_step_block")
	for b in blocks:
		if not (b is DesertStepBlock):
			continue
		var step_block := b as DesertStepBlock
		if step_block.height_cells != required_height_cells:
			continue
		if step_block.is_moving():
			continue

		if absf(step_block.global_position.y - global_position.y) > 1.0:
			continue

		var dist_xz := Vector2(step_block.global_position.x - global_position.x, step_block.global_position.z - global_position.z).length()
		if dist_xz <= max_horizontal_dist:
			return true

	return false


## Đánh giá lại trạng thái và kích hoạt cổng nếu đủ điều kiện
func evaluate_socket() -> void:
	var satisfied := is_satisfied()
	if satisfied != is_on:
		is_on = satisfied
		state_changed.emit(is_on)
		_update_visual_state()

	if is_on and _all_sockets_satisfied():
		_open_linked_gate()


## Kiểm tra tất cả các ổ anh em liên kết
func _all_sockets_satisfied() -> bool:
	for p in sibling_sockets:
		var n := get_node_or_null(p)
		if n == null:
			continue
		if n.has_method("is_satisfied") and not n.is_satisfied():
			return false
	return true


## Mở cổng liên kết (RootGate)
func _open_linked_gate() -> void:
	if linked_gate.is_empty():
		return
	var gate := get_node_or_null(linked_gate)
	if gate != null:
		if gate.get("is_open") == true:
			return
		if gate.has_method("open"):
			gate.open()
