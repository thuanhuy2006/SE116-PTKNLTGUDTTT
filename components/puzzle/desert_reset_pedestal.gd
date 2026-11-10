class_name DesertResetPedestal
extends StaticBody3D

## Trụ đá thiết lập lại câu đố (Area 3 Terrace 1):
## - Chứa viên ngọc hổ phách cổ đại trên đỉnh.
## - Khi bị quất đuôi cận chiến (on_tail_hit), kích hoạt reset_to_spawn() cho tất cả target_nodes.
## - Nhấp nháy phát sáng viên ngọc hổ phách khi được kích hoạt.
## - Thuộc nhóm tail_hittable và no_gun_auto_aim, collision_layer = 1 | 4.

const _KIT := preload("res://entities/objects/desert/low_poly_kit.gd")
const GLB_PEDESTAL_PATH := "res://assets/models/puzzles/desert/desert_reset_pedestal.glb"
const AMBER_COLOR := Color(1.0, 0.65, 0.12)

@export var target_nodes: Array[NodePath] = []

var _crystal_mat: ShaderMaterial
var _crystal_mat_pbr: StandardMaterial3D
var _flash_tween: Tween


func _ready() -> void:
	if not is_in_group(&"tail_hittable"):
		add_to_group(&"tail_hittable")
	if not is_in_group(&"no_gun_auto_aim"):
		add_to_group(&"no_gun_auto_aim")

	collision_layer = 1 | 4
	collision_mask = 1

	_ensure_collision_shape()
	_build_visuals()


## Đảm bảo có CollisionShape3D hình trụ
func _ensure_collision_shape() -> void:
	var col := get_node_or_null("CollisionShape3D") as CollisionShape3D
	if col == null:
		col = CollisionShape3D.new()
		col.name = "CollisionShape3D"
		add_child(col)

	var cyl: CylinderShape3D
	if col.shape is CylinderShape3D:
		cyl = col.shape as CylinderShape3D
	else:
		cyl = CylinderShape3D.new()
		col.shape = cyl

	cyl.radius = 0.55
	cyl.height = 1.5
	col.position = Vector3(0.0, 0.75, 0.0)


## Dựng đồ họa trụ đá và viên ngọc hổ phách (Ưu tiên mô hình 3D Blender GLB)
func _build_visuals() -> void:
	_crystal_mat = null
	_crystal_mat_pbr = null

	var vis := get_node_or_null("Visuals") as Node3D
	if vis == null:
		vis = Node3D.new()
		vis.name = "Visuals"
		add_child(vis)
	else:
		for child in vis.get_children():
			child.queue_free()

	# 1. Ưu tiên nạp mô hình 3D chất lượng cao từ Blender (.glb)
	if ResourceLoader.exists(GLB_PEDESTAL_PATH):
		var model_scene := load(GLB_PEDESTAL_PATH) as PackedScene
		if model_scene:
			var instance := model_scene.instantiate()
			vis.add_child(instance)
			_setup_crystal_material(instance)
			return

	# 2. Fallback: Dựng đồ họa LowPolyKit dự phòng
	# Chân đế bát giác sa thạch
	_KIT.add_mesh(vis, _KIT.cyl(0.65, 0.75, 0.3, 8, _KIT.C_ROCK_DARK, 0.02, 401), Vector3(0.0, 0.15, 0.0))
	# Cột đá khía rãnh
	_KIT.add_mesh(vis, _KIT.cyl(0.45, 0.50, 0.8, 8, _KIT.C_ROCK_HIGH, 0.02, 402), Vector3(0.0, 0.70, 0.0))
	# Bệ đỡ vàng cổ đại
	_KIT.add_mesh(vis, _KIT.cyl(0.55, 0.35, 0.2, 8, _KIT.C_GOLD, 0.01, 403), Vector3(0.0, 1.15, 0.0))

	# Viên ngọc tinh thể hổ phách 2 chóp ở đỉnh
	_crystal_mat = _KIT.mat(AMBER_COLOR, true)
	_crystal_mat.set_shader_parameter("emission_energy", 2.0)

	# Chóp trên hướng lên
	_KIT.add_mesh(vis, _KIT.cone(0.28, 0.35, 6, AMBER_COLOR, 0.0, 404), Vector3(0.0, 1.45, 0.0), Vector3.ZERO, _crystal_mat)
	# Chóp dưới hướng xuống (xoay 180 độ)
	_KIT.add_mesh(vis, _KIT.cone(0.28, 0.35, 6, AMBER_COLOR, 0.0, 405), Vector3(0.0, 1.25, 0.0), Vector3(PI, 0.0, 0.0), _crystal_mat)


func _setup_crystal_material(root: Node) -> void:
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			if mi.mesh:
				for i in mi.mesh.get_surface_count():
					var mat := mi.mesh.surface_get_material(i)
					if mat is StandardMaterial3D and (mat.resource_name.contains("Amber") or cur.name.contains("Amber") or cur.name.contains("Crystal")):
						var unique_mat := mat.duplicate() as StandardMaterial3D
						unique_mat.emission_enabled = true
						unique_mat.emission_energy_multiplier = 1.2
						mi.set_surface_override_material(i, unique_mat)
						_crystal_mat_pbr = unique_mat
		for child in cur.get_children():
			stack.append(child)


## Kháng đạn súng (GunBullet gọi on_shot nếu có, không kích hoạt on_tail_hit)
func on_shot(_impact_pos: Variant = null) -> void:
	pass


## Nhận đòn quất đuôi để reset câu đố
func on_tail_hit(_source: Variant = null, _from_echo: bool = false) -> void:
	# Gọi reset_to_spawn trên tất cả các node mục tiêu
	for p in target_nodes:
		var n := get_node_or_null(p)
		if n != null and n.has_method("reset_to_spawn"):
			n.reset_to_spawn()

	# Hiệu ứng nháy sáng viên ngọc hổ phách
	_flash_crystal()


## Hiệu ứng nháy sáng viên ngọc hổ phách đỉnh trụ
func _flash_crystal() -> void:
	if _flash_tween and _flash_tween.is_valid():
		_flash_tween.kill()

	_flash_tween = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	if _crystal_mat_pbr:
		_crystal_mat_pbr.emission_energy_multiplier = 5.5
		_flash_tween.tween_property(_crystal_mat_pbr, "emission_energy_multiplier", 1.2, 0.45)
	elif _crystal_mat:
		_crystal_mat.set_shader_parameter("emission_energy", 6.0)
		_flash_tween.tween_method(func(val: float):
			if _crystal_mat:
				_crystal_mat.set_shader_parameter("emission_energy", val)
		, 6.0, 2.0, 0.4)
