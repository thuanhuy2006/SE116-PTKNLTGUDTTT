class_name DesertStepBlock
extends AnimatableBody3D

## Khối đá đẩy Sokoban Tầng 1 sa mạc (Area 3 Terrace 1):
## - Có 2 loại kích thước: 1 ô (cao 2.0m) và 2 ô (cao 4.0m) dùng làm bậc thang leo trèo.
## - Nhận lực đẩy từ đòn quất đuôi cận chiến (on_tail_hit), trượt đúng 2.0m theo trục lưới.
## - Kiểm tra vật cản và sàn đỡ bằng tia quét vật lý (PhysicsRayQueryParameters3D).
## - Kháng đạn súng (thuộc nhóm no_gun_auto_aim, không bị đẩy bởi đạn súng).

const _KIT := preload("res://entities/objects/desert/low_poly_kit.gd")
const GLB_1CELL_PATH := "res://assets/models/puzzles/desert/desert_step_block_1cell.glb"
const GLB_2CELL_PATH := "res://assets/models/puzzles/desert/desert_step_block_2cell.glb"

@export var height_cells: int = 1:
	set(val):
		height_cells = clampi(val, 1, 2)
		if is_inside_tree():
			_rebuild_collision_and_visuals()

@export var step_size: float = 2.0
@export var move_duration: float = 0.22

var spawn_global_position: Vector3 = Vector3.ZERO
var _is_moving: bool = false
var _target_slide_position: Vector3 = Vector3.ZERO
var _tween: Tween


func _ready() -> void:
	# Lưu vị trí xuất phát ban đầu nếu chưa được gán thủ công
	if spawn_global_position == Vector3.ZERO:
		spawn_global_position = global_position

	# Đăng ký các nhóm nhận diện
	if not is_in_group(&"tail_hittable"):
		add_to_group(&"tail_hittable")
	if not is_in_group(&"desert_step_block"):
		add_to_group(&"desert_step_block")
	if not is_in_group(&"no_gun_auto_aim"):
		add_to_group(&"no_gun_auto_aim")

	# Thiết lập va chạm vật lý
	collision_layer = 1 | 4
	collision_mask = 1
	sync_to_physics = false

	_rebuild_collision_and_visuals()


## Trả về trạng thái đang trượt hay đã dừng
func is_moving() -> bool:
	return _is_moving


## Cập nhật lại hình thể va chạm và mô hình đồ họa theo height_cells
func _rebuild_collision_and_visuals() -> void:
	var total_height := float(height_cells) * 2.0

	# 1. Cập nhật hoặc tạo mới CollisionShape3D
	var col := get_node_or_null("CollisionShape3D") as CollisionShape3D
	if col == null:
		col = CollisionShape3D.new()
		col.name = "CollisionShape3D"
		add_child(col)

	var box_shape: BoxShape3D
	if col.shape is BoxShape3D:
		box_shape = col.shape as BoxShape3D
	else:
		box_shape = BoxShape3D.new()
		col.shape = box_shape

	box_shape.size = Vector3(1.85, total_height, 1.85)
	col.position = Vector3(0.0, total_height * 0.5, 0.0)

	# 2. Dựng mô hình đồ họa LowPolyKit
	_build_visuals()


## Xây dựng hình ảnh khối đá sa thạch (Ưu tiên mô hình 3D Blender GLB)
func _build_visuals() -> void:
	var vis := get_node_or_null("Visuals") as Node3D
	if vis == null:
		vis = Node3D.new()
		vis.name = "Visuals"
		add_child(vis)
	else:
		for child in vis.get_children():
			child.queue_free()

	# 1. Thử tải mô hình 3D chất lượng cao từ Blender (.glb)
	var glb_path := GLB_1CELL_PATH if height_cells == 1 else GLB_2CELL_PATH
	if ResourceLoader.exists(glb_path):
		var model_scene := load(glb_path) as PackedScene
		if model_scene:
			var instance := model_scene.instantiate()
			vis.add_child(instance)
			return

	# 2. Fallback: Dựng mô hình đồ họa LowPolyKit dự phòng nếu chưa có GLB
	var total_h := float(height_cells) * 2.0
	var rune_glow_mat := _KIT.mat(_KIT.C_RUNE, true)

	if height_cells == 1:
		# Khối 1 ô (2.0 m)
		# Đế đá vát cạnh
		_KIT.add_mesh(vis, _KIT.box(Vector3(1.92, 0.25, 1.92), _KIT.C_ROCK_DARK, 0.02, 101), Vector3(0.0, 0.125, 0.0))
		# Thân sa thạch chạm khắc
		_KIT.add_mesh(vis, _KIT.box(Vector3(1.80, 1.50, 1.80), _KIT.C_ROCK_HIGH, 0.03, 102), Vector3(0.0, 1.0, 0.0))
		# Nắp đá phẳng để người chơi nhảy lên đứng
		_KIT.add_mesh(vis, _KIT.box(Vector3(1.92, 0.25, 1.92), _KIT.C_ROCK_DARK, 0.02, 103), Vector3(0.0, 1.875, 0.0))
		# 1 vạch cổ ngữ phát sáng ở giữa thân khối
		_KIT.add_mesh(vis, _KIT.box(Vector3(1.84, 0.14, 1.84), _KIT.C_RUNE, 0.0, 104), Vector3(0.0, 1.0, 0.0), Vector3.ZERO, rune_glow_mat)
	else:
		# Khối 2 ô (4.0 m): Trụ đá 2 tầng xếp chồng
		# Tầng dưới
		_KIT.add_mesh(vis, _KIT.box(Vector3(1.92, 0.25, 1.92), _KIT.C_ROCK_DARK, 0.02, 201), Vector3(0.0, 0.125, 0.0))
		_KIT.add_mesh(vis, _KIT.box(Vector3(1.80, 1.65, 1.80), _KIT.C_ROCK_HIGH, 0.03, 202), Vector3(0.0, 1.075, 0.0))
		# Đai đồng nối ở giữa
		_KIT.add_mesh(vis, _KIT.box(Vector3(1.90, 0.20, 1.90), _KIT.C_BRONZE, 0.01, 203), Vector3(0.0, 2.0, 0.0))
		# Tầng trên
		_KIT.add_mesh(vis, _KIT.box(Vector3(1.80, 1.65, 1.80), _KIT.C_ROCK_HIGH, 0.03, 204), Vector3(0.0, 2.925, 0.0))
		# Nắp đá phẳng đỉnh
		_KIT.add_mesh(vis, _KIT.box(Vector3(1.92, 0.25, 1.92), _KIT.C_ROCK_DARK, 0.02, 205), Vector3(0.0, 3.875, 0.0))
		# 2 vạch cổ ngữ phát sáng song song
		_KIT.add_mesh(vis, _KIT.box(Vector3(1.84, 0.14, 1.84), _KIT.C_RUNE, 0.0, 206), Vector3(0.0, 1.075, 0.0), Vector3.ZERO, rune_glow_mat)
		_KIT.add_mesh(vis, _KIT.box(Vector3(1.84, 0.14, 1.84), _KIT.C_RUNE, 0.0, 207), Vector3(0.0, 2.925, 0.0), Vector3.ZERO, rune_glow_mat)


## Kháng đạn súng (GunBullet gọi on_shot nếu có, không kích hoạt on_tail_hit)
func on_shot(_impact_pos: Variant = null) -> void:
	pass


## Nhận đòn đánh (quật đuôi)
func on_tail_hit(source: Variant = null, _from_echo: bool = false) -> void:
	if _is_moving:
		return

	# Kháng đạn súng: Không phản ứng với đạn súng
	if source is Node:
		var node_src := source as Node
		if node_src.is_in_group(&"player_bullet") or node_src.name.begins_with("Bullet") or node_src.name.begins_with("GunBullet"):
			return

	# Xác định vị trí nguồn phát lực đẩy
	var src_pos := Vector3.ZERO
	if source is Node3D:
		src_pos = (source as Node3D).global_position
	elif source is Vector3:
		src_pos = source
	else:
		src_pos = global_position - Vector3(0.0, 0.0, 1.0)

	# Tính hướng đẩy theo trục lưới X hoặc Z
	var diff := global_position - src_pos
	diff.y = 0.0
	var dir := Vector3.ZERO
	if absf(diff.x) >= absf(diff.z):
		dir = Vector3(signf(diff.x), 0.0, 0.0)
	else:
		dir = Vector3(0.0, 0.0, signf(diff.z))

	if dir == Vector3.ZERO:
		dir = Vector3(0.0, 0.0, 1.0)

	var target_pos := global_position + dir * step_size

	# Kiểm tra nếu ô đích bị cản hoặc không có sàn
	if not _can_move_to(target_pos, dir):
		_shake_bump(dir)
		return

	# Bắt đầu dịch chuyển sang ô mới
	_start_slide(target_pos)


## Kiểm tra vật cản và sàn đỡ ở ô đích
func _can_move_to(target: Vector3, _dir: Vector3) -> bool:
	if not is_inside_tree() or get_world_3d() == null:
		return true
	var space := get_world_3d().direct_space_state
	if space == null:
		return true

	var exclude_rids: Array[RID] = [get_rid()]

	# 1. Tia kiểm tra ở cao độ chân khối (+0.5 m)
	var ray_low := PhysicsRayQueryParameters3D.create(
		global_position + Vector3(0.0, 0.5, 0.0),
		target + Vector3(0.0, 0.5, 0.0),
		1,
		exclude_rids
	)
	var hit_low := space.intersect_ray(ray_low)
	if not hit_low.is_empty():
		return false

	# 2. Tia kiểm tra ở cao độ giữa khối (+1.5 m)
	var ray_mid := PhysicsRayQueryParameters3D.create(
		global_position + Vector3(0.0, 1.5, 0.0),
		target + Vector3(0.0, 1.5, 0.0),
		1,
		exclude_rids
	)
	var hit_mid := space.intersect_ray(ray_mid)
	if not hit_mid.is_empty():
		return false

	# 3. Tia kiểm tra sàn đỡ bên dưới ô đích
	var ray_floor := PhysicsRayQueryParameters3D.create(
		target + Vector3(0.0, 0.5, 0.0),
		target + Vector3(0.0, -0.6, 0.0),
		1,
		exclude_rids
	)
	var hit_floor := space.intersect_ray(ray_floor)
	if hit_floor.is_empty():
		return false

	return true


## Hiệu ứng nảy nhẹ khi đụng vật cản không thể đi tiếp
func _shake_bump(dir: Vector3) -> void:
	if _is_moving:
		return
	_is_moving = true
	var base_pos := global_position
	if _tween and _tween.is_valid():
		_tween.kill()
	_tween = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "global_position", base_pos + dir * 0.12, 0.05)
	_tween.tween_property(self, "global_position", base_pos, 0.07)
	_tween.tween_callback(func():
		global_position = base_pos
		_is_moving = false
	)


## Bắt đầu trượt sang vị trí đích
func _start_slide(target: Vector3) -> void:
	_is_moving = true
	_target_slide_position = target
	if _tween and _tween.is_valid():
		_tween.kill()

	if move_duration <= 0.001:
		global_position = target
		_is_moving = false
		_notify_sockets()
		return

	_tween = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "global_position", target, move_duration)
	_tween.tween_callback(func():
		_is_moving = false
		_notify_sockets()
	)


## Hoàn tất ngay lập tức việc dịch chuyển (dùng cho unit test hoặc chuyển cảnh)
func complete_slide_instantly() -> void:
	if _is_moving:
		if _tween and _tween.is_valid():
			_tween.kill()
			_tween = null
		global_position = _target_slide_position
		_is_moving = false
		_notify_sockets()


## Đưa khối đá trở về vị trí xuất phát ban đầu
func reset_to_spawn() -> void:
	if _tween and _tween.is_valid():
		_tween.kill()
		_tween = null
	_is_moving = false
	global_position = spawn_global_position
	_notify_sockets()


## Thông báo cho các ổ đá kiểm tra lại trạng thái
func _notify_sockets() -> void:
	if is_inside_tree():
		get_tree().call_group(&"desert_socket_plate", "evaluate_socket")
